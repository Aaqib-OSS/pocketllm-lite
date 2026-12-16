import 'dart:async';
import 'dart:math' as math;

import '../features/chat/domain/models/chat_message.dart';
import '../features/chat/domain/models/handoff_snapshot.dart';
import 'context_budget_manager.dart';
import 'token_counter.dart';

/// Outcome of a context compaction pass (inspired by Google AI Edge Gallery's
/// ContextCompactor contract).
enum CompactionStatus {
  /// Context usage was within the active threshold; no compaction ran.
  notNeeded,

  /// Older turns were summarized and replaced with a compact rolling summary.
  compacted,

  /// Summarization failed or was unavailable; fell back to dropping oldest turns.
  truncatedFallback,

  /// Context could not be compacted within the active window.
  failed,
}

/// Live compaction lifecycle event emitted to the UI ("Compacting context…",
/// then before/after token counts once settled).
class CompactionEvent {
  final bool isRunning;
  final CompactionStatus? status;
  final int tokensBefore;
  final int tokensAfter;
  final int omittedCount;
  final String? notice;

  const CompactionEvent({
    required this.isRunning,
    this.status,
    required this.tokensBefore,
    this.tokensAfter = 0,
    this.omittedCount = 0,
    this.notice,
  });

  const CompactionEvent.started({required this.tokensBefore})
      : isRunning = true,
        status = null,
        tokensAfter = tokensBefore,
        omittedCount = 0,
        notice = 'Compacting conversation context…';
}

/// Persisted checkpoint for rolling-merge compaction so subsequent compaction
/// passes only summarize new delta turns and merge them into [summary] instead
/// of re-summarizing old history from scratch.
///
/// [summary] is the text injected into the prompt. [snapshot] is the
/// structured hand-off snapshot behind it. It is null for checkpoints written
/// before snapshots existed; [effectiveSnapshot] migrates those without loss.
/// Old app versions ignore the `snapshot` key and keep reading [summary].
class CompactionCheckpoint {
  /// Storage schema written when a [snapshot] is present.
  static const int snapshotSchemaVersion = HandoffSnapshot.schemaVersion;

  final String summary;
  final int compactedMessageCount;
  final int summaryTokens;
  final DateTime updatedAt;
  final HandoffSnapshot? snapshot;

  const CompactionCheckpoint({
    required this.summary,
    required this.compactedMessageCount,
    this.summaryTokens = 0,
    required this.updatedAt,
    this.snapshot,
  });

  /// The structured snapshot, migrating an old plain or v1 JSON [summary] into
  /// `progress` when no snapshot was stored.
  HandoffSnapshot get effectiveSnapshot =>
      snapshot ??
      HandoffSnapshot.fromLegacySummary(summary, updatedAt: updatedAt);

  CompactionCheckpoint copyWith({
    String? summary,
    int? compactedMessageCount,
    int? summaryTokens,
    DateTime? updatedAt,
    HandoffSnapshot? snapshot,
  }) =>
      CompactionCheckpoint(
        summary: summary ?? this.summary,
        compactedMessageCount:
            compactedMessageCount ?? this.compactedMessageCount,
        summaryTokens: summaryTokens ?? this.summaryTokens,
        updatedAt: updatedAt ?? this.updatedAt,
        snapshot: snapshot ?? this.snapshot,
      );

  /// This checkpoint after the user rewrote one snapshot section. The section
  /// is flagged as user-edited so compaction never overwrites it, and
  /// [summary] is re-rendered within [maxTokens]. The compacted turn count is
  /// kept, so the earlier turns are not summarized again.
  CompactionCheckpoint applyUserEdit(
    HandoffField field,
    List<String> items, {
    required int maxTokens,
    int Function(String text)? estimateTokens,
    DateTime? now,
  }) {
    final stamp = (now ?? DateTime.now()).toUtc();
    final edited = effectiveSnapshot.withUserField(
      field,
      items,
      updatedAt: stamp,
    );
    final rendered = edited.renderForPrompt(
      maxTokens: maxTokens,
      estimateTokens: estimateTokens,
    );
    return CompactionCheckpoint(
      summary: rendered,
      compactedMessageCount: compactedMessageCount,
      summaryTokens: estimateTokens?.call(rendered) ?? 0,
      updatedAt: stamp,
      snapshot: edited,
    );
  }

  Map<String, dynamic> toJson() => {
        'summary': summary,
        'compactedMessageCount': compactedMessageCount,
        'summaryTokens': summaryTokens,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
        if (snapshot != null) 'schema': snapshotSchemaVersion,
        if (snapshot != null) 'snapshot': snapshot!.toJson(),
      };

  static CompactionCheckpoint? fromRaw(Object? raw) {
    if (raw is String && raw.trim().isNotEmpty) {
      return CompactionCheckpoint(
        summary: raw.trim(),
        compactedMessageCount: 0,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
    }
    if (raw is Map) {
      final rawSummary = raw['summary'];
      final summary = rawSummary is String ? rawSummary.trim() : '';
      final snapshot = HandoffSnapshot.fromJson(raw['snapshot']);
      // A snapshot the user emptied by hand has no summary text but still
      // carries their edit flags, so it must survive loading.
      if (summary.isEmpty && snapshot == null) return null;
      final rawUpdatedAt = raw['updatedAt'];
      return CompactionCheckpoint(
        summary: summary,
        compactedMessageCount:
            (raw['compactedMessageCount'] as num?)?.toInt() ?? 0,
        summaryTokens: (raw['summaryTokens'] as num?)?.toInt() ?? 0,
        updatedAt:
            (rawUpdatedAt is String ? DateTime.tryParse(rawUpdatedAt) : null) ??
                DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
        snapshot: snapshot,
      );
    }
    return null;
  }
}

/// Full result returned by a [ContextCompactor].
class CompactionResult {
  final CompactionStatus status;
  final List<ChatMessage> fittedMessages;
  final String? rollingSummary;
  final int tokensBefore;
  final int tokensAfter;
  final int remainingBudget;
  final int omittedMessageCount;
  final int compactedMessageCount;
  final String? notice;

  /// True when usage exceeded the proactive threshold while still fitting, so
  /// the caller can schedule compaction after the reply finishes.
  final bool proactiveRecommended;

  const CompactionResult({
    required this.status,
    required this.fittedMessages,
    required this.tokensBefore,
    required this.tokensAfter,
    required this.remainingBudget,
    this.rollingSummary,
    this.omittedMessageCount = 0,
    this.compactedMessageCount = 0,
    this.notice,
    this.proactiveRecommended = false,
  });

  bool get didCompact =>
      status == CompactionStatus.compacted ||
      status == CompactionStatus.truncatedFallback;
}

/// Input parameters for a compaction attempt.
class CompactionRequest {
  final List<ChatMessage> messages;
  final int maxContextTokens;
  final String? conversationId;
  final String? systemPrompt;
  final String? documentContext;
  final String? memoryContext;
  final String? modelId;
  final String? rollingSummary;
  final int previouslyCompactedCount;
  final int? responseReservationTokens;
  final int toolSchemaCount;
  final bool force;

  /// When false, summarize only on overflow or [force]; crossing the 75%
  /// threshold while still fitting reports [CompactionResult.proactiveRecommended]
  /// without invoking the summarizer.
  final bool allowProactive;
  final TokenCounter? tokenCounter;

  const CompactionRequest({
    required this.messages,
    required this.maxContextTokens,
    this.conversationId,
    this.systemPrompt,
    this.documentContext,
    this.memoryContext,
    this.modelId,
    this.rollingSummary,
    this.previouslyCompactedCount = 0,
    this.responseReservationTokens,
    this.toolSchemaCount = 0,
    this.force = false,
    this.allowProactive = true,
    this.tokenCounter,
  });
}

/// Single compaction contract implemented by summarization, truncation, and
/// chained fallback compactors.
abstract class ContextCompactor {
  Future<CompactionResult> compact(
    CompactionRequest request, {
    ConversationSummarizer? summarizer,
    void Function(CompactionEvent event)? onEvent,
  });
}

/// Primary compactor: triggers when estimated prompt usage exceeds
/// [thresholdRatio] (default 75%) of the active window (or on overflow /
/// [CompactionRequest.force]), asks the model to summarize older turns into a
/// bounded rolling summary (~1000 words / 1350 tokens max, min 16 tokens), and
/// resets the history prefix with that summary.
///
/// Guarded by a per-conversation mutex so concurrent calls never race on the
/// same session summary.
class SummarizationContextCompactor implements ContextCompactor {
  static const double defaultThresholdRatio = 0.75;
  static const int maxSummaryWords = 1000;
  static const int maxSummaryTokens = 1350;
  static const int minSummaryChars = 16;

  final ContextBudgetManager _budgetManager;
  final double thresholdRatio;
  final Map<String, Future<void>> _locks = {};

  SummarizationContextCompactor({
    ContextBudgetManager? budgetManager,
    this.thresholdRatio = defaultThresholdRatio,
  }) : _budgetManager = budgetManager ?? ContextBudgetManager();

  @override
  Future<CompactionResult> compact(
    CompactionRequest request, {
    ConversationSummarizer? summarizer,
    void Function(CompactionEvent event)? onEvent,
  }) async {
    final lockKey = request.conversationId ?? '__default__';
    final previous = _locks[lockKey];
    final gate = Completer<void>();
    _locks[lockKey] = gate.future;
    if (previous != null) {
      await previous.catchError((_) {});
    }

    var started = false;
    var finished = false;
    var startedTokens = 0;
    final wrappedOnEvent = onEvent == null
        ? null
        : (CompactionEvent event) {
            if (event.isRunning) {
              started = true;
              startedTokens = event.tokensBefore;
            } else {
              finished = true;
            }
            onEvent(event);
          };

    try {
      return await _compactLocked(request, summarizer, wrappedOnEvent);
    } finally {
      if (started && !finished) {
        onEvent?.call(
          CompactionEvent(
            isRunning: false,
            status: CompactionStatus.failed,
            tokensBefore: startedTokens,
            tokensAfter: startedTokens,
          ),
        );
      }
      gate.complete();
      if (identical(_locks[lockKey], gate.future)) {
        _locks.remove(lockKey);
      }
    }
  }

  Future<CompactionResult> _compactLocked(
    CompactionRequest request,
    ConversationSummarizer? summarizer,
    void Function(CompactionEvent event)? onEvent,
  ) async {
    final counter = request.tokenCounter ??
        TokenCounter.estimateOnly(modelId: request.modelId);

    // When a rolling checkpoint already covers the oldest prefix, skip those
    // turns so we never re-summarize or double-count old history.
    final hasCheckpoint = request.rollingSummary?.trim().isNotEmpty == true &&
        request.previouslyCompactedCount > 0 &&
        request.previouslyCompactedCount < request.messages.length;
    final baseCompactedCount =
        hasCheckpoint ? request.previouslyCompactedCount : 0;
    final activeMessages = hasCheckpoint
        ? request.messages.skip(baseCompactedCount).toList(growable: false)
        : request.messages;

    final totalBefore = _estimateTotalTokens(request, activeMessages, counter);
    final initial = _budgetManager.fitContext(
      messages: activeMessages,
      maxContextTokens: request.maxContextTokens,
      systemPrompt: request.systemPrompt,
      documentContext: request.documentContext,
      memoryContext: request.memoryContext,
      modelId: request.modelId,
      rollingSummary: request.rollingSummary,
      responseReservationTokens: request.responseReservationTokens,
      tokenCounter: counter,
    );

    final thresholdTokens = (request.maxContextTokens * thresholdRatio).round();
    final needsProactiveCompaction =
        activeMessages.length >= 4 && totalBefore > thresholdTokens;
    final needsCompaction = request.force ||
        initial.omittedMessageCount > 0 ||
        (request.allowProactive && needsProactiveCompaction);

    if (!needsCompaction) {
      final fitted = hasCheckpoint
          ? _prependRollingSummary(
              initial.fittedMessages,
              request.rollingSummary!.trim(),
              request.messages[baseCompactedCount - 1].timestamp,
            )
          : initial.fittedMessages;
      return CompactionResult(
        status: CompactionStatus.notNeeded,
        fittedMessages: fitted,
        rollingSummary: initial.rollingSummary,
        tokensBefore: totalBefore,
        tokensAfter: initial.totalTokensUsed,
        remainingBudget: initial.remainingBudget,
        omittedMessageCount: baseCompactedCount,
        compactedMessageCount: baseCompactedCount,
        proactiveRecommended: needsProactiveCompaction,
      );
    }

    if (summarizer == null) {
      throw const ContextSummaryError(
        'No conversation summarizer is configured.',
      );
    }

    // Decide which newly aged-out delta turns to fold into the rolling summary.
    final deltaCount = initial.omittedMessageCount > 0
        ? initial.omittedMessageCount
        : (activeMessages.length <= 1
            ? 0
            : (activeMessages.length - 2).clamp(1, activeMessages.length - 1));
    if (deltaCount <= 0) {
      final fitted = hasCheckpoint
          ? _prependRollingSummary(
              initial.fittedMessages,
              request.rollingSummary!.trim(),
              request.messages[baseCompactedCount - 1].timestamp,
            )
          : initial.fittedMessages;
      return CompactionResult(
        status: CompactionStatus.notNeeded,
        fittedMessages: fitted,
        rollingSummary: initial.rollingSummary,
        tokensBefore: totalBefore,
        tokensAfter: initial.totalTokensUsed,
        remainingBudget: initial.remainingBudget,
        omittedMessageCount: baseCompactedCount,
        compactedMessageCount: baseCompactedCount,
      );
    }

    onEvent?.call(CompactionEvent.started(tokensBefore: totalBefore));

    final deltaOlderMessages =
        activeMessages.take(deltaCount).toList(growable: false);
    var remainingRecent =
        activeMessages.skip(deltaCount).toList(growable: false);
    var totalDeltaCount = deltaCount;
    var lastCompactedTimestamp = deltaOlderMessages.last.timestamp;

    final rawSummary =
        (await summarizer(deltaOlderMessages, request.rollingSummary)).trim();
    if (rawSummary.length < minSummaryChars) {
      throw const ContextSummaryError(
        'The local summarizer returned an empty or too-short summary.',
      );
    }

    var boundedSummary = await _capSummary(
      rawSummary,
      counter: counter,
      modelId: request.modelId,
    );
    await counter.warmUp(
      [TokenCounter.formatRollingSummary(boundedSummary)],
      modelId: request.modelId,
    );

    // Re-fit only the uncompacted recent turns with the merged rolling summary.
    var refitted = _budgetManager.fitContext(
      messages: remainingRecent,
      maxContextTokens: request.maxContextTokens,
      systemPrompt: request.systemPrompt,
      documentContext: request.documentContext,
      memoryContext: request.memoryContext,
      modelId: request.modelId,
      rollingSummary: boundedSummary,
      responseReservationTokens: request.responseReservationTokens,
      tokenCounter: counter,
    );

    // If the new summary grew enough to push additional recent turns out of the
    // window, fold those newly omitted turns into the summary so no message is
    // both dropped and unsummarized, and none is summarized twice.
    if (refitted.omittedMessageCount > 0 && remainingRecent.length > 1) {
      final extraCount = refitted.omittedMessageCount;
      final extraOlder =
          remainingRecent.take(extraCount).toList(growable: false);
      remainingRecent =
          remainingRecent.skip(extraCount).toList(growable: false);
      final prevSummaryMsgTokens = counter.countRollingSummarySync(
        boundedSummary,
        modelId: request.modelId,
      );
      final mergedRaw = (await summarizer(extraOlder, boundedSummary)).trim();
      if (mergedRaw.length < minSummaryChars) {
        throw const ContextSummaryError(
          'The local summarizer returned an empty or too-short summary.',
        );
      }
      boundedSummary = await _capSummaryToMessageBudget(
        mergedRaw,
        counter: counter,
        modelId: request.modelId,
        maxMessageTokens: prevSummaryMsgTokens,
      );
      await counter.warmUp(
        [TokenCounter.formatRollingSummary(boundedSummary)],
        modelId: request.modelId,
      );
      totalDeltaCount += extraCount;
      lastCompactedTimestamp = extraOlder.last.timestamp;
      refitted = _budgetManager.fitContext(
        messages: remainingRecent,
        maxContextTokens: request.maxContextTokens,
        systemPrompt: request.systemPrompt,
        documentContext: request.documentContext,
        memoryContext: request.memoryContext,
        modelId: request.modelId,
        rollingSummary: boundedSummary,
        responseReservationTokens: request.responseReservationTokens,
        tokenCounter: counter,
      );
    }

    final withSummaryMessage = _prependRollingSummary(
      refitted.fittedMessages,
      boundedSummary,
      lastCompactedTimestamp,
    );

    final afterTokens = refitted.totalTokensUsed;
    final newCompactedCount = baseCompactedCount + totalDeltaCount;
    final totalOmitted = newCompactedCount + refitted.omittedMessageCount;
    final notice =
        'Compacted $totalDeltaCount earlier turns ($totalBefore → $afterTokens tokens).';

    onEvent?.call(
      CompactionEvent(
        isRunning: false,
        status: CompactionStatus.compacted,
        tokensBefore: totalBefore,
        tokensAfter: afterTokens,
        omittedCount: totalOmitted,
        notice: notice,
      ),
    );

    return CompactionResult(
      status: CompactionStatus.compacted,
      fittedMessages: withSummaryMessage,
      rollingSummary: boundedSummary,
      tokensBefore: totalBefore,
      tokensAfter: afterTokens,
      remainingBudget: refitted.remainingBudget,
      omittedMessageCount: totalOmitted,
      compactedMessageCount: newCompactedCount,
      notice: notice,
    );
  }

  List<ChatMessage> _prependRollingSummary(
    List<ChatMessage> fitted,
    String summary,
    DateTime timestamp,
  ) {
    if (fitted.isNotEmpty &&
        TokenCounter.isRollingSummaryMessage(
          fitted.first.role,
          fitted.first.content,
        )) {
      return fitted;
    }
    return [
      ChatMessage(
        role: 'system',
        content: TokenCounter.formatRollingSummary(summary),
        timestamp: timestamp,
      ),
      ...fitted,
    ];
  }

  int _estimateTotalTokens(
    CompactionRequest request,
    List<ChatMessage> activeMessages,
    TokenCounter counter,
  ) {
    var total = counter.countSync(
          request.systemPrompt ?? '',
          modelId: request.modelId,
        ) +
        counter.countSync(
          request.documentContext ?? '',
          modelId: request.modelId,
        ) +
        counter.countSync(
          request.memoryContext ?? '',
          modelId: request.modelId,
        ) +
        counter.countRollingSummarySync(
          request.rollingSummary,
          modelId: request.modelId,
        ) +
        request.toolSchemaCount * 64;
    for (final m in activeMessages) {
      total += counter.countMessageSync(
        m.content,
        imageCount: m.images?.length ?? 0,
        modelId: request.modelId,
      );
    }
    return total;
  }

  Future<String> _capSummary(
    String summary, {
    required TokenCounter counter,
    String? modelId,
    int maxTokens = maxSummaryTokens,
  }) async {
    var result = summary.trim();
    final words = result.split(RegExp(r'\s+'));
    if (words.length > maxSummaryWords) {
      result = words.take(maxSummaryWords).join(' ');
    }
    while (await counter.count(result, modelId: modelId) > maxTokens &&
        result.length > 256) {
      result = result.substring(0, (result.length * 0.85).round()).trimRight();
    }
    return result;
  }

  Future<String> _capSummaryToMessageBudget(
    String summary, {
    required TokenCounter counter,
    required int maxMessageTokens,
    String? modelId,
  }) async {
    var result = await _capSummary(
      summary,
      counter: counter,
      modelId: modelId,
    );
    while (result.length > minSummaryChars) {
      final formatted = TokenCounter.formatRollingSummary(result);
      final msgTokens = await counter.countMessage(formatted, modelId: modelId);
      if (msgTokens <= maxMessageTokens) break;
      final nextLen = math.max(minSummaryChars, (result.length * 0.85).round());
      if (nextLen >= result.length) break;
      result = result.substring(0, nextLen).trimRight();
    }
    return result;
  }
}

/// Fallback compactor: drops oldest messages while budgeting ~64 tokens per
/// tool schema so the newest turns and system prompt always fit.
class TruncationContextCompactor implements ContextCompactor {
  final ContextBudgetManager _budgetManager;

  TruncationContextCompactor({ContextBudgetManager? budgetManager})
      : _budgetManager = budgetManager ?? ContextBudgetManager();

  @override
  Future<CompactionResult> compact(
    CompactionRequest request, {
    ConversationSummarizer? summarizer,
    void Function(CompactionEvent event)? onEvent,
  }) async {
    final counter = request.tokenCounter ??
        TokenCounter.estimateOnly(modelId: request.modelId);
    final toolReserve = request.toolSchemaCount * 64;
    final effectiveWindow = (request.maxContextTokens - toolReserve)
        .clamp(256, request.maxContextTokens);

    final hasCheckpoint = request.rollingSummary?.trim().isNotEmpty == true &&
        request.previouslyCompactedCount > 0 &&
        request.previouslyCompactedCount < request.messages.length;
    final baseCompactedCount =
        hasCheckpoint ? request.previouslyCompactedCount : 0;
    final activeMessages = hasCheckpoint
        ? request.messages.skip(baseCompactedCount).toList(growable: false)
        : request.messages;

    var totalBefore = counter.countSync(
          request.systemPrompt ?? '',
          modelId: request.modelId,
        ) +
        counter.countRollingSummarySync(
          request.rollingSummary,
          modelId: request.modelId,
        ) +
        toolReserve;
    for (final m in activeMessages) {
      totalBefore += counter.countMessageSync(
        m.content,
        imageCount: m.images?.length ?? 0,
        modelId: request.modelId,
      );
    }

    final fitted = _budgetManager.fitContext(
      messages: activeMessages,
      maxContextTokens: effectiveWindow,
      systemPrompt: request.systemPrompt,
      documentContext: request.documentContext,
      memoryContext: request.memoryContext,
      modelId: request.modelId,
      rollingSummary: request.rollingSummary,
      responseReservationTokens: request.responseReservationTokens,
      tokenCounter: counter,
    );

    var fittedMessages = fitted.fittedMessages;
    if (hasCheckpoint &&
        (fittedMessages.isEmpty ||
            !TokenCounter.isRollingSummaryMessage(
              fittedMessages.first.role,
              fittedMessages.first.content,
            ))) {
      fittedMessages = [
        ChatMessage(
          role: 'system',
          content: TokenCounter.formatRollingSummary(request.rollingSummary!),
          timestamp: request.messages[baseCompactedCount - 1].timestamp,
        ),
        ...fittedMessages,
      ];
    }

    final totalOmitted = baseCompactedCount + fitted.omittedMessageCount;
    final status = fitted.omittedMessageCount > 0
        ? CompactionStatus.truncatedFallback
        : CompactionStatus.notNeeded;
    final notice = fitted.omittedMessageCount > 0
        ? 'Trimmed ${fitted.omittedMessageCount} older turns to fit context ($totalBefore → ${fitted.totalTokensUsed} tokens).'
        : null;

    if (status == CompactionStatus.truncatedFallback) {
      onEvent?.call(
        CompactionEvent(
          isRunning: false,
          status: status,
          tokensBefore: totalBefore,
          tokensAfter: fitted.totalTokensUsed,
          omittedCount: totalOmitted,
          notice: notice,
        ),
      );
    }

    return CompactionResult(
      status: status,
      fittedMessages: fittedMessages,
      rollingSummary: fitted.rollingSummary,
      tokensBefore: totalBefore,
      tokensAfter: fitted.totalTokensUsed,
      remainingBudget: fitted.remainingBudget,
      omittedMessageCount: totalOmitted,
      compactedMessageCount: baseCompactedCount,
      notice: notice,
    );
  }
}

/// Runs [primary] (summarization at ~75%) and falls back cleanly to [fallback]
/// (oldest-turn truncation) on any summarization error.
class ChainedContextCompactor implements ContextCompactor {
  final ContextCompactor primary;
  final ContextCompactor fallback;

  ChainedContextCompactor({
    ContextCompactor? primary,
    ContextCompactor? fallback,
    ContextBudgetManager? budgetManager,
  })  : primary = primary ??
            SummarizationContextCompactor(budgetManager: budgetManager),
        fallback = fallback ??
            TruncationContextCompactor(budgetManager: budgetManager);

  @override
  Future<CompactionResult> compact(
    CompactionRequest request, {
    ConversationSummarizer? summarizer,
    void Function(CompactionEvent event)? onEvent,
  }) async {
    try {
      return await primary.compact(
        request,
        summarizer: summarizer,
        onEvent: onEvent,
      );
    } on ContextWindowError {
      rethrow;
    } catch (_) {
      return fallback.compact(
        request,
        summarizer: null,
        onEvent: onEvent,
      );
    }
  }
}
