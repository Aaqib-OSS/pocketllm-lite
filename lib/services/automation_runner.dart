import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../core/constants/app_constants.dart';
import '../core/presets/performance_preset.dart';
import '../features/automations/domain/automation.dart';
import '../features/chat/domain/models/chat_message.dart';
import '../features/chat/domain/models/chat_persona.dart';
import '../features/chat/domain/models/chat_session.dart';
import '../features/projects/domain/project.dart';
import 'automation_checker.dart';
import 'automation_scheduler.dart';
import 'generation_pipeline.dart';
import 'inference_service.dart';
import 'storage_service.dart';
import 'thermal_guard.dart';

class AutomationRunOutcome {
  final bool ranModel;
  final bool unchanged;
  final bool blocked;
  final String? chatSessionId;
  final String? message;

  const AutomationRunOutcome({
    this.ranModel = false,
    this.unchanged = false,
    this.blocked = false,
    this.chatSessionId,
    this.message,
  });
}

/// Coordinates automation CRUD, WorkManager scheduling, manual checks, and
/// foreground-only model execution.
///
/// The model is NEVER loaded or called in a background job; [runInForeground]
/// and [runPendingIfOpen] execute only while the app is open.
class AutomationService {
  final StorageService _storage;
  final AutomationChecker _checker;
  final AutomationScheduler _scheduler;
  final AutomationNotifier _notifier;
  final GenerationPipeline? _pipeline;
  final String? Function()? _fallbackModelProvider;
  final bool Function()? _isChatBusyProvider;
  final PerformancePreset Function()? _presetProvider;
  final Future<String?> Function()? _readThermalState;
  final Uuid _uuid;

  final Set<String> _runningIds = <String>{};
  final ValueNotifier<Set<String>> runningIdsListenable =
      ValueNotifier<Set<String>>(const <String>{});

  AutomationService({
    required StorageService storage,
    required AutomationChecker checker,
    required AutomationScheduler scheduler,
    required AutomationNotifier notifier,
    GenerationPipeline? pipeline,
    String? Function()? fallbackModelProvider,
    bool Function()? isChatBusyProvider,
    PerformancePreset Function()? presetProvider,
    Future<String?> Function()? readThermalState,
    Uuid uuid = const Uuid(),
  })  : _storage = storage,
        _checker = checker,
        _scheduler = scheduler,
        _notifier = notifier,
        _pipeline = pipeline,
        _fallbackModelProvider = fallbackModelProvider,
        _isChatBusyProvider = isChatBusyProvider,
        _presetProvider = presetProvider,
        _readThermalState = readThermalState,
        _uuid = uuid;

  List<Automation> listAutomations() => _storage.getAutomations();

  Automation? getAutomation(String id) => _storage.getAutomation(id);

  bool isRunning(String automationId) => _runningIds.contains(automationId);

  Future<void> syncSchedules() => _scheduler.syncAll(listAutomations());

  Future<Automation> createAutomation({
    required String name,
    required String personaId,
    String? projectId,
    required AutomationSource source,
    AutomationSchedule schedule = const AutomationSchedule(),
    bool enabled = true,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Automation name cannot be empty.');
    }
    _validateSource(source, projectId);
    final now = DateTime.now().toUtc();
    final automation = Automation(
      id: _uuid.v4(),
      name: trimmedName,
      personaId: personaId,
      projectId:
          projectId != null && projectId.trim().isNotEmpty ? projectId : null,
      source: source.sanitizedForBackup(),
      schedule: schedule,
      enabled: enabled,
      createdAt: now,
      updatedAt: now,
    );
    await _storage.saveAutomation(automation);
    if (enabled) {
      await _notifier.requestPermissionIfNeeded();
      await _scheduler.scheduleAutomation(automation);
    }
    return _storage.getAutomation(automation.id) ?? automation;
  }

  Future<Automation> updateAutomation(Automation automation) async {
    final trimmedName = automation.name.trim();
    if (trimmedName.isEmpty) {
      throw ArgumentError('Automation name cannot be empty.');
    }
    _validateSource(automation.source, automation.projectId);
    final existing = _storage.getAutomation(automation.id);
    final sourceChanged = existing != null &&
        (existing.source.type != automation.source.type ||
            existing.source.url != automation.source.url ||
            existing.source.projectId != automation.source.projectId ||
            existing.source.noteId != automation.source.noteId);

    final updated = automation.copyWith(
      name: trimmedName,
      source: automation.source.sanitizedForBackup(),
      // Reset cached fingerprints if the watched target itself changed.
      lastHash: sourceChanged ? null : automation.lastHash,
      lastEtag: sourceChanged ? null : automation.lastEtag,
      lastModified: sourceChanged ? null : automation.lastModified,
      seenItemIds: sourceChanged ? const [] : automation.seenItemIds,
      pendingRun: sourceChanged ? null : automation.pendingRun,
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveAutomation(updated);
    if (updated.enabled) {
      await _scheduler.scheduleAutomation(updated);
    } else {
      await _scheduler.cancelAutomation(updated.id);
    }
    return _storage.getAutomation(updated.id) ?? updated;
  }

  Future<Automation?> setEnabled(String id, bool enabled) async {
    final current = _storage.getAutomation(id);
    if (current == null) return null;
    final updated = current.copyWith(
      enabled: enabled,
      updatedAt: DateTime.now().toUtc(),
    );
    await _storage.saveAutomation(updated);
    if (enabled) {
      await _notifier.requestPermissionIfNeeded();
      await _scheduler.scheduleAutomation(updated);
    } else {
      await _scheduler.cancelAutomation(updated.id);
    }
    return updated;
  }

  Future<void> deleteAutomation(String id) async {
    await _scheduler.cancelAutomation(id);
    await _storage.deleteAutomationRecord(id);
  }

  /// Checks a single automation for changes without invoking any model.
  Future<AutomationCheckOutcome> checkNow(
    String id, {
    bool notifyIfChanged = false,
  }) async {
    final current = _storage.getAutomation(id);
    if (current == null) {
      return AutomationCheckOutcome.error('Automation not found.');
    }
    final outcome = await _checker.check(current);
    final updated = _checker.applyCheckOutcome(current, outcome);
    await _storage.saveAutomation(updated, log: false);
    if (notifyIfChanged &&
        outcome.status == AutomationCheckStatus.changed &&
        updated.pendingRun != null) {
      await _notifier.notifyChangesDetected(
        automation: updated,
        changeCount: updated.pendingRun!.changeCount,
      );
    }
    return outcome;
  }

  /// Checks all enabled automations (no model loaded).
  Future<int> checkAllEnabled() async {
    var changesFound = 0;
    for (final automation in listAutomations()) {
      if (!automation.enabled) continue;
      final outcome = await checkNow(automation.id);
      if (outcome.status == AutomationCheckStatus.changed) {
        changesFound += outcome.changeCount;
      }
    }
    return changesFound;
  }

  /// Runs pending changes in the foreground (app open). Checks first if there
  /// is no pending change; never spends model tokens when nothing changed.
  Future<AutomationRunOutcome> runInForeground(
    String id, {
    bool checkIfNoPending = true,
  }) async {
    if (_runningIds.contains(id)) {
      return const AutomationRunOutcome(message: 'Already running.');
    }
    final pipeline = _pipeline;
    if (pipeline == null) {
      return const AutomationRunOutcome(
        message: 'Model pipeline is unavailable.',
      );
    }

    _setRunning(id, true);
    try {
      var automation = _storage.getAutomation(id);
      if (automation == null) {
        return const AutomationRunOutcome(message: 'Automation not found.');
      }

      if (!automation.hasPendingRun && checkIfNoPending) {
        final checkOutcome = await checkNow(id);
        automation = _storage.getAutomation(id) ?? automation;
        if (checkOutcome.status == AutomationCheckStatus.unchanged) {
          return const AutomationRunOutcome(
            unchanged: true,
            message: 'No changes detected.',
          );
        }
        if (checkOutcome.status == AutomationCheckStatus.blocked) {
          return AutomationRunOutcome(
            blocked: true,
            message: checkOutcome.errorMessage,
          );
        }
        if (checkOutcome.status == AutomationCheckStatus.error) {
          return AutomationRunOutcome(message: checkOutcome.errorMessage);
        }
      }

      final pending = automation.pendingRun;
      if (pending == null) {
        return const AutomationRunOutcome(
          unchanged: true,
          message: 'No changes detected.',
        );
      }

      final persona = _resolvePersona(automation.personaId);
      final project = automation.projectId == null
          ? null
          : _storage.getProject(automation.projectId!);
      final modelId = _resolveModelId(persona: persona, project: project);
      if (modelId == null || modelId.trim().isEmpty) {
        final msg = 'Select a model in Settings or on the persona first.';
        await _recordRunError(automation, msg);
        return AutomationRunOutcome(message: msg);
      }

      final preset = _presetProvider?.call() ?? PerformancePreset.standard;
      if (_readThermalState != null) {
        final preFlight = await evaluateThermalPreFlight(
          preset: preset,
          readThermalState: _readThermalState,
        );
        if (preFlight.blocked) {
          final msg = preFlight.message ?? thermalStopMessage;
          await _recordRunError(automation, msg);
          return AutomationRunOutcome(message: msg);
        }
      }

      final userPrompt = buildPromptForPendingRun(automation, pending);
      final chatId = _uuid.v4();
      final now = DateTime.now().toUtc();

      final result = await pipeline.complete(
        ChatRequest(
          modelId: modelId,
          systemPrompt: persona?.systemPrompt,
          temperature: persona?.temperature ?? 0.7,
          maxTokens: preset.maxOutputTokens ?? 768,
          messages: [
            ChatRequestMessage(role: 'user', content: userPrompt),
          ],
        ),
        options: GenerationOptions(
          conversationId: chatId,
          enableTools: false,
          enableMemory: false,
          enableMemoryExtraction: false,
          enableBackgroundCompaction: false,
          projectMemory: project?.memory,
          performancePreset: preset,
        ),
      );

      final replyText = result.text.trim().isEmpty
          ? 'Completed without text output.'
          : result.text.trim();

      final session = ChatSession(
        id: chatId,
        title: automation.name,
        model: modelId,
        messages: [
          ChatMessage(
            role: 'user',
            content: userPrompt,
            timestamp: now,
          ),
          ChatMessage(
            role: 'assistant',
            content: replyText,
            timestamp: DateTime.now().toUtc(),
            avatarSeed: persona?.avatarSeed,
          ),
        ],
        createdAt: now,
        systemPrompt: persona?.systemPrompt,
        temperature: persona?.temperature,
        projectId: automation.projectId,
      );
      await _storage.saveChatSession(session);

      final preview = replyText.length > 160
          ? '${replyText.substring(0, 160).trimRight()}…'
          : replyText;
      final completedAt = DateTime.now().toUtc();
      final history = [
        AutomationHistoryEntry(
          id: _uuid.v4(),
          timestamp: completedAt,
          kind: AutomationHistoryKind.ran,
          changeCount: pending.changeCount,
          message: preview,
          chatSessionId: chatId,
        ),
        ...automation.history,
      ];
      final updated = automation.copyWith(
        pendingRun: null,
        lastRunAt: completedAt,
        lastResult: AutomationRunResult(
          status: AutomationRunStatus.completed,
          summary: preview,
          changeCount: pending.changeCount,
          chatSessionId: chatId,
          updatedAt: completedAt,
        ),
        history: history,
        updatedAt: completedAt,
      );
      await _storage.saveAutomation(updated, log: false);

      return AutomationRunOutcome(
        ranModel: true,
        chatSessionId: chatId,
        message: preview,
      );
    } catch (error) {
      final current = _storage.getAutomation(id);
      final msg = error.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      if (current != null) {
        await _recordRunError(current, msg);
      }
      return AutomationRunOutcome(message: msg);
    } finally {
      _setRunning(id, false);
    }
  }

  /// Runs queued automations whose `autoRunWhenOpen` toggle is enabled.
  /// Safe to call on app start and resume; skips while chat is generating.
  Future<int> runPendingWhenOpen() async {
    if (_isChatBusyProvider?.call() == true) return 0;
    var ranCount = 0;
    final candidates = listAutomations()
        .where(
          (a) => a.enabled && a.hasPendingRun && a.schedule.autoRunWhenOpen,
        )
        .toList(growable: false);
    for (final automation in candidates) {
      if (_isChatBusyProvider?.call() == true) break;
      final outcome = await runInForeground(
        automation.id,
        checkIfNoPending: false,
      );
      if (outcome.ranModel) ranCount++;
    }
    return ranCount;
  }

  static String buildPromptForPendingRun(
    Automation automation,
    AutomationPendingRun pending,
  ) {
    final instruction = automation.source.prompt?.trim();
    final header = instruction != null && instruction.isNotEmpty
        ? instruction
        : 'Summarize the following changes clearly and concisely.';
    final buffer = StringBuffer()
      ..writeln(header)
      ..writeln()
      ..writeln('Automation: ${automation.name}');
    if (pending.changeSummary.isNotEmpty) {
      buffer.writeln('Changes: ${pending.changeSummary}');
    }
    buffer
      ..writeln()
      ..writeln(pending.payloadText);
    return buffer.toString().trim();
  }

  ChatPersona? _resolvePersona(String personaId) {
    final personas = _storage.getPersonas();
    for (final persona in personas) {
      if (persona.id == personaId) return persona;
    }
    return personas.isNotEmpty ? personas.first : null;
  }

  String? _resolveModelId({ChatPersona? persona, Project? project}) {
    final candidates = <Object?>[
      persona?.modelId,
      project?.modelId,
      _storage.getSetting(AppConstants.defaultModelKey),
      _fallbackModelProvider?.call(),
    ];
    for (final candidate in candidates) {
      if (candidate is String && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return null;
  }

  Future<void> _recordRunError(Automation automation, String message) async {
    final now = DateTime.now().toUtc();
    final history = [
      AutomationHistoryEntry(
        id: _uuid.v4(),
        timestamp: now,
        kind: AutomationHistoryKind.error,
        message: message,
      ),
      ...automation.history,
    ];
    await _storage.saveAutomation(
      automation.copyWith(
        lastResult: AutomationRunResult(
          status: AutomationRunStatus.error,
          errorMessage: message,
          updatedAt: now,
        ),
        history: history,
        updatedAt: now,
      ),
      log: false,
    );
  }

  void _validateSource(AutomationSource source, String? fallbackProjectId) {
    switch (source.type) {
      case AutomationSourceType.url:
      case AutomationSourceType.rssFeed:
        final raw = source.url?.trim() ?? '';
        final uri = Uri.tryParse(raw);
        if (uri == null ||
            !uri.hasScheme ||
            uri.host.isEmpty ||
            (uri.scheme != 'https' && uri.scheme != 'http')) {
          throw ArgumentError('Enter a valid http:// or https:// URL.');
        }
        break;
      case AutomationSourceType.projectFiles:
        final projectId = source.projectId ?? fallbackProjectId;
        if (projectId == null || projectId.trim().isEmpty) {
          throw ArgumentError('Select a project to watch.');
        }
        break;
      case AutomationSourceType.notes:
        break;
    }
  }

  void _setRunning(String id, bool running) {
    if (running) {
      _runningIds.add(id);
    } else {
      _runningIds.remove(id);
    }
    runningIdsListenable.value = Set<String>.unmodifiable(_runningIds);
  }

  void dispose() {
    runningIdsListenable.dispose();
  }
}
