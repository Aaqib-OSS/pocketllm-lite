import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/localization/app_locale.dart';
import '../../core/providers.dart';
import '../../core/theme/theme_provider.dart';
import '../../services/error_log_service.dart';
import '../../services/local_memory_service.dart';
import '../../services/network_gateway.dart';
import '../../services/rag_service.dart';
import '../../services/reply_run_log.dart';
import '../chat/presentation/providers/chat_provider.dart';
import '../chat/presentation/providers/models_provider.dart';
import '../code/providers/code_providers.dart';
import '../profile/presentation/providers/profile_provider.dart';
import '../settings/presentation/providers/appearance_provider.dart';
import '../settings/presentation/providers/voice_settings_provider.dart';
import 'data/cloud_account_store.dart';
import 'data/cloud_collections.dart';
import 'data/cloud_connection.dart';
import 'data/cloud_error.dart';
import 'data/cloud_item.dart';
import 'data/cloud_sync_engine.dart';
import 'data/cloud_sync_state.dart';
import 'data/cloud_vault.dart';
import 'data/cloud_vault_store.dart';
import 'data/supabase_client.dart';

enum CloudStage { loading, disconnected, signedOut, signedIn }

class CloudBackupState {
  const CloudBackupState({
    this.stage = CloudStage.loading,
    this.connection,
    this.automatic = true,
    this.syncing = false,
    this.step,
    this.restoring = false,
    this.lastSync,
    this.error,
    this.missing = 0,
    this.vaultLocked = false,
    this.filesTooLarge = 0,
  });

  final CloudStage stage;
  final CloudConnection? connection;
  final bool automatic;
  final bool syncing;

  /// The table being worked on, while [syncing].
  final String? step;
  final bool restoring;
  final DateTime? lastSync;
  final CloudErrorKind? error;

  /// How many items disappeared here, when [error] is a mass delete.
  final int missing;
  final bool vaultLocked;
  final int filesTooLarge;

  /// How long a project may stay out of reach before that counts as stopped.
  /// Shorter gaps are ordinary: no signal, or a night without the app.
  static const _outOfReach = Duration(days: 2);

  /// Whether backups that used to work have stopped and will not start again
  /// by themselves.
  bool isStopped([DateTime? now]) {
    final kind = error;
    final last = lastSync;
    if (kind == null || last == null || kind == CloudErrorKind.blocked) {
      return false;
    }
    return CloudError(kind).needsUser ||
        (now ?? DateTime.now()).difference(last) > _outOfReach;
  }

  CloudBackupState copyWith({
    CloudStage? stage,
    CloudConnection? connection,
    bool? automatic,
    bool? syncing,
    String? Function()? step,
    bool? restoring,
    DateTime? lastSync,
    CloudErrorKind? Function()? error,
    int? missing,
    bool? vaultLocked,
    int? filesTooLarge,
  }) =>
      CloudBackupState(
        stage: stage ?? this.stage,
        connection: connection ?? this.connection,
        automatic: automatic ?? this.automatic,
        syncing: syncing ?? this.syncing,
        step: step == null ? this.step : step(),
        restoring: restoring ?? this.restoring,
        lastSync: lastSync ?? this.lastSync,
        error: error == null ? this.error : error(),
        missing: missing ?? this.missing,
        vaultLocked: vaultLocked ?? this.vaultLocked,
        filesTooLarge: filesTooLarge ?? this.filesTooLarge,
      );
}

final cloudAccountStoreProvider =
    Provider<CloudAccountStore>((ref) => const CloudAccountStore());

final cloudNetworkProvider =
    Provider<NetworkGateway>((ref) => NetworkGateway());

final cloudBackupProvider =
    NotifierProvider<CloudBackupController, CloudBackupState>(
  CloudBackupController.new,
);

class CloudBackupController extends Notifier<CloudBackupState> {
  static const _quietTime = Duration(seconds: 15);
  static const _checkEvery = Duration(minutes: 5);
  static const _retryAfter = [
    Duration(seconds: 30),
    Duration(minutes: 2),
    Duration(minutes: 10),
    Duration(minutes: 30),
  ];

  late CloudSyncState _sync;
  SupabaseClient? _client;
  CloudSyncEngine? _engine;
  CloudVault? _vault;
  Future<bool>? _running;
  StreamSubscription<void>? _changes;
  Timer? _next;
  Timer? _check;
  int _failures = 0;
  bool _changedWhileRunning = false;

  /// Held in memory after a login that found locked keys, so unlocking them
  /// can store them under the current password.
  String? _password;

  CloudAccountStore get _account => ref.read(cloudAccountStoreProvider);

  @override
  CloudBackupState build() {
    ref.onDispose(() {
      _next?.cancel();
      _check?.cancel();
      _changes?.cancel();
      _engine?.cancel();
    });
    return const CloudBackupState();
  }

  Future<void>? _loading;

  /// Reads the saved connection and login. Safe to call more than once.
  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    CloudConnection? connection;
    CloudSession? session;
    try {
      _sync = await CloudSyncState.open();
      connection = await _account.readConnection();
      session = await _account.readSession();
    } catch (error) {
      debugPrint('Cloud backup is unavailable: $error');
      state = state.copyWith(stage: CloudStage.disconnected);
      return;
    }
    state = state.copyWith(
      stage: connection == null
          ? CloudStage.disconnected
          : session == null
              ? CloudStage.signedOut
              : CloudStage.signedIn,
      connection: connection,
      automatic: _sync.automatic,
      lastSync: _sync.lastSync,
      error: () => _sync.loginEnded ? CloudErrorKind.sessionExpired : null,
    );
    if (connection == null) return;
    _client = _newClient(connection, session);
    if (session != null) await _startWatching();
  }

  SupabaseClient _newClient(CloudConnection connection,
          [CloudSession? session]) =>
      SupabaseClient(
        connection: connection,
        network: ref.read(cloudNetworkProvider),
        session: session,
        onSession: _account.writeSession,
      );

  // ── Connecting a project ──────────────────────────────────────────────────

  static Future<String> loadSql() =>
      rootBundle.loadString('assets/blorple_supabase.sql');

  /// Connects a project whose tables were created by hand.
  Future<void> connect(String url, String key) async {
    await load();
    await _useConnection(CloudConnection(
      url: CloudConnection.parseUrl(url),
      key: CloudConnection.parseKey(key),
    ));
  }

  /// Creates the tables with a Supabase access token, then connects. The token
  /// is used here once and never saved.
  Future<void> setUp(
    String url,
    String accessToken, {
    required bool skipEmailConfirmation,
  }) async {
    await load();
    await _useConnection(
      await SupabaseSetup(network: ref.read(cloudNetworkProvider)).run(
        url: CloudConnection.parseUrl(url),
        accessToken: accessToken,
        sql: await loadSql(),
        skipEmailConfirmation: skipEmailConfirmation,
      ),
      // The API needs a moment to notice new tables.
      attempts: 6,
    );
  }

  Future<void> _useConnection(CloudConnection connection,
      {int attempts = 1}) async {
    final client = _newClient(connection);
    await client.checkProject();
    for (var left = attempts - 1;; left--) {
      try {
        await client.checkSchema();
        break;
      } on CloudError catch (error) {
        if (error.kind != CloudErrorKind.setupMissing || left <= 0) rethrow;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    await _account.writeConnection(connection);
    _client = client;
    state = CloudBackupState(
      stage: CloudStage.signedOut,
      connection: connection,
      automatic: _sync.automatic,
    );
  }

  // ── Account ───────────────────────────────────────────────────────────────

  /// Logs in, or creates the account first. Throws
  /// [CloudErrorKind.otherAccount] when this phone was backed up to a
  /// different account and [mergeAccounts] is false, before any data moves.
  Future<void> logIn(
    String email,
    String password, {
    bool create = false,
    bool mergeAccounts = false,
  }) async {
    final client = _client!;
    final address = email.trim();
    if (create) {
      await client.signUp(address, password);
    } else {
      await client.signIn(address, password);
    }
    final account = '${client.connection.url.host}/${client.session!.userId}';
    try {
      final previous = _sync.account;
      if (previous != null && previous != account && !mergeAccounts) {
        throw const CloudError(CloudErrorKind.otherAccount);
      }
      await client.checkSchema();
      if (previous != null && previous != account) {
        // A saved key from the other account does not fit this one.
        await _account.clearVaultKey();
      }
      await _sync.bind(account);
      await _sync.setLoginEnded(false);
      var locked = false;
      try {
        _vault = await _vaults.open(password);
        _password = null;
      } on CloudError catch (error) {
        if (error.kind != CloudErrorKind.vaultLocked) rethrow;
        locked = true;
        _vault = null;
        _password = password;
      }
      final connection = client.connection.withEmail(address);
      await _account.writeConnection(connection);
      state = CloudBackupState(
        stage: CloudStage.signedIn,
        connection: connection,
        automatic: _sync.automatic,
        lastSync: _sync.lastSync,
        vaultLocked: locked,
      );
    } catch (_) {
      await client.signOut();
      await _account.clearSession();
      rethrow;
    }
    await _startWatching(syncNow: false);
  }

  CloudVaultStore get _vaults => CloudVaultStore(_client!, _account, _sync);

  /// Opens keys that were locked with an older password.
  Future<void> unlockVault(String oldPassword) async {
    final current = _password;
    _vault = current == null
        ? await _vaults.unlock(oldPassword)
        : await _vaults.unlockAndRewrap(oldPassword, current);
    _password = null;
    state = state.copyWith(vaultLocked: false);
    unawaited(syncNow());
  }

  /// Whether the current password is known, which starting over needs.
  bool get canReplaceVault => _password != null;

  Future<void> replaceVault() async {
    _vault = await _vaults.replace(_password!);
    _password = null;
    state = state.copyWith(vaultLocked: false);
    unawaited(syncNow());
  }

  /// Ends the login on this phone. The connection stays, so logging in again
  /// needs only the password, and nothing on the phone is deleted.
  Future<void> signOut() async {
    await _stop();
    await _client?.signOut();
    await _account.clearSession();
    await _account.clearVaultKey();
    await _sync.setLoginEnded(false);
    state = CloudBackupState(
      stage: CloudStage.signedOut,
      connection: state.connection,
      automatic: _sync.automatic,
    );
  }

  /// Forgets the project on this phone. The backup itself is not touched.
  Future<void> disconnect() async {
    await signOut();
    await _account.clearAll();
    await _sync.reset();
    _client = null;
    state = CloudBackupState(
      stage: CloudStage.disconnected,
      automatic: _sync.automatic,
    );
  }

  Future<void> _stop() async {
    _next?.cancel();
    _check?.cancel();
    await _changes?.cancel();
    _changes = null;
    _engine?.cancel();
    await _running;
    // A finishing run may have planned the next one.
    _next?.cancel();
    _vault = null;
    _password = null;
    _failures = 0;
  }

  // ── Syncing ───────────────────────────────────────────────────────────────

  Future<void> setAutomatic(bool value) async {
    await _sync.setAutomatic(value);
    state = state.copyWith(automatic: value);
    if (value) {
      unawaited(_run('automatic'));
    } else {
      _next?.cancel();
    }
  }

  Future<void> _startWatching({bool syncNow = true}) async {
    await ReplyRunLog.open();
    await _changes?.cancel();
    _changes = ref
        .read(storageServiceProvider)
        .watchForBackup(isBackedUpSetting)
        .listen((_) {
      if (_running != null) {
        _changedWhileRunning = true;
      } else {
        _schedule(_quietTime);
      }
    });
    _check?.cancel();
    _check = Timer.periodic(_checkEvery, (_) => _automaticRun());
    if (syncNow) _schedule(const Duration(seconds: 3));
  }

  void _schedule(Duration after) {
    if (!state.automatic || state.stage != CloudStage.signedIn) return;
    _next?.cancel();
    _next = Timer(after, _automaticRun);
  }

  void _automaticRun() {
    if (!state.automatic || state.stage != CloudStage.signedIn) return;
    // Waits for the user's decision instead of asking the same thing again.
    if (state.error == CloudErrorKind.massDelete) return;
    unawaited(_run('automatic'));
  }

  /// Called when the app comes to the front or leaves it.
  void onAppResumed() {
    final last = state.lastSync;
    if (last == null ||
        DateTime.now().toUtc().difference(last) > const Duration(minutes: 1)) {
      _automaticRun();
    }
  }

  void onAppPaused() {
    if (_next?.isActive ?? false) _automaticRun();
  }

  /// Whether to tell the user now that backups stopped: once per problem, not
  /// at every retry or app start.
  bool takeStopNotice() {
    if (state.syncing || !state.isStopped()) return false;
    final kind = state.error!.name;
    if (_sync.noticed == kind) return false;
    unawaited(_sync.setNoticed(kind));
    return true;
  }

  /// Runs a sync the user asked for. Returns whether it finished.
  Future<bool> syncNow({bool allowMassDelete = false}) =>
      _run('manual', allowMassDelete: allowMassDelete);

  /// Brings back what disappeared from this phone, then syncs.
  Future<bool> restoreMissing() => _run('manual', restoreMissing: true);

  Future<bool> _run(
    String trigger, {
    bool allowMassDelete = false,
    bool restoreMissing = false,
  }) async {
    final running = _running;
    if (running != null) {
      if (trigger == 'automatic') return running;
      await running;
      return _run(trigger,
          allowMassDelete: allowMassDelete, restoreMissing: restoreMissing);
    }
    if (state.stage != CloudStage.signedIn) return false;
    _next?.cancel();
    final run = _syncOnce(trigger, allowMassDelete, restoreMissing);
    _running = run;
    final done = await run;
    _running = null;
    if (!ref.mounted) return done;
    if (_changedWhileRunning) {
      _changedWhileRunning = false;
      if (done) _schedule(_quietTime);
    }
    return done;
  }

  Future<bool> _syncOnce(
    String trigger,
    bool allowMassDelete,
    bool restoreMissing,
  ) async {
    final previousError = state.error;
    final started = DateTime.now().toUtc();
    final job = <String, dynamic>{
      'id': const Uuid().v7(),
      'type': 'cloud_sync',
      'trigger': trigger,
      'attempt': _failures + 1,
      'startedAt': started.toIso8601String(),
    };
    state = state.copyWith(
      syncing: true,
      restoring: false,
      step: () => null,
      error: () => null,
      missing: 0,
    );
    CloudError? failure;
    CloudSyncReport? report;
    var tooLarge = 0;
    try {
      final client = _client!;
      await client.checkSchema();
      _vault ??= await _vaults.openSaved();
      final collections = await _collections(client);
      final engine = _engine = CloudSyncEngine(
        client: client,
        state: _sync,
        collections: collections,
        onStep: (table, restoring) => state = state.copyWith(
          step: () => table,
          restoring: restoring,
        ),
        onApplied: _onApplied,
      );
      if (restoreMissing) await engine.keepMissing();
      report = await engine.run(allowMassDelete: allowMassDelete);
      tooLarge =
          report.tooLarge + collections.whereType<CloudFiles>().first.tooLarge;
      final changed = report.uploaded + report.restored + report.deleted > 0;
      if (changed || trigger == 'manual') {
        await _sync.saveJob(_finish(job, started, 'completed', report));
        await engine.pushOnly('blorple_jobs');
      }
      await _sync.setLastSync(DateTime.now());
      await _sync.setNoticed(null);
    } on CloudError catch (error) {
      failure = error;
    } catch (error, stack) {
      failure = CloudError(CloudErrorKind.server, '${error.runtimeType}');
      await ref.read(errorLogServiceProvider).logError(
            category: ErrorCategory.storage,
            message: 'Cloud backup stopped',
            details: redactSecrets('$error'),
            stackTrace: '$stack',
          );
    }
    _engine = null;
    if (report != null) await _refreshApp(report.touched);
    if (failure == null) {
      _failures = 0;
      state = state.copyWith(
        syncing: false,
        step: () => null,
        lastSync: _sync.lastSync,
        vaultLocked: _vault == null,
        filesTooLarge: tooLarge,
      );
      return true;
    }
    if (failure.kind != CloudErrorKind.cancelled) {
      await _sync.saveJob({
        ..._finish(job, started, 'failed', report),
        'reason': failure.kind.name,
        if (failure.detail != null)
          'errorMessage': redactSecrets(failure.detail!),
      });
    }
    if (!ref.mounted) return false;
    if (failure.kind != CloudErrorKind.cancelled &&
        failure.kind != previousError) {
      // Once per problem, not once per retry.
      await ref.read(errorLogServiceProvider).logWarning(
            category: ErrorCategory.network,
            message: 'Cloud backup stopped: ${failure.kind.name}',
            details: redactSecrets(failure.detail ?? ''),
          );
    }
    if (failure.kind == CloudErrorKind.sessionExpired) {
      await _sync.setLoginEnded(true);
      // The vault key stays, so a changed password can be handled at login.
      await _account.clearSession();
      _client?.session = null;
      _check?.cancel();
      await _changes?.cancel();
      _changes = null;
    }
    state = state.copyWith(
      stage: failure.kind == CloudErrorKind.sessionExpired
          ? CloudStage.signedOut
          : null,
      syncing: false,
      step: () => null,
      error: () =>
          failure!.kind == CloudErrorKind.cancelled ? null : failure.kind,
      missing: failure.kind == CloudErrorKind.massDelete
          ? int.tryParse(failure.detail ?? '') ?? 0
          : 0,
    );
    if (failure.isTemporary) {
      _schedule(_retryAfter[_failures.clamp(0, _retryAfter.length - 1)]);
      _failures++;
    }
    return false;
  }

  Map<String, dynamic> _finish(
    Map<String, dynamic> job,
    DateTime started,
    String result,
    CloudSyncReport? report,
  ) {
    final finished = DateTime.now().toUtc();
    return {
      ...job,
      'state': result,
      'finishedAt': finished.toIso8601String(),
      'durationMs': finished.difference(started).inMilliseconds,
      if (report != null) ...{
        'uploaded': report.uploaded,
        'restored': report.restored,
        'deleted': report.deleted,
        'copies': report.copies,
        'unreadable': report.unreadable,
        'waiting': report.waiting.length,
      },
    };
  }

  Future<List<CloudCollection>> _collections(SupabaseClient client) async {
    final storage = ref.read(storageServiceProvider);
    var version = '';
    try {
      version = (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      // Not available in tests.
    }
    Object? setting(String key) => storage.getSetting(key);
    return buildCloudCollections(
      storage: storage,
      documents: ref.read(vectorStoreServiceProvider),
      errors: ref.read(errorLogServiceProvider),
      tasks: ref.read(backgroundTaskServiceProvider),
      secure: const FlutterSecureStorage(),
      documentsDirectory: await getApplicationDocumentsDirectory(),
      client: client,
      vault: _vault,
      isChatBusy: (id) {
        final chat = ref.read(chatProvider);
        return chat.isGenerating && chat.currentSessionId == id;
      },
      isCodeBusy: () => ref.read(codeSessionsProvider).isGenerating,
      deviceId: _sync.deviceId,
      device: {
        'platform': Platform.operatingSystem,
        'osVersion': Platform.operatingSystemVersion,
        'appVersion': version,
        // Listed for reading. Each phone keeps its own.
        'settings': {
          for (final key in const [
            AppConstants.localContextLengthKey,
            AppConstants.localKvCacheTypeKey,
            AppConstants.localComputeDeviceKey,
            AppConstants.performancePresetKey,
            AppConstants.toolConfigKey,
            AppConstants.strictOfflineModeKey,
          ])
            if (setting(key) != null) key: setting(key),
        },
      },
      syncJobs: () => _sync.jobs,
    );
  }

  /// Screens keep their own copy of some data. Replacing it right away keeps
  /// an older copy from being saved over what was just restored.
  void _onApplied(String table, String id) {
    final storage = ref.read(storageServiceProvider);
    switch (table) {
      case 'blorple_chats':
        final chat = ref.read(chatProvider);
        if (chat.currentSessionId != id) return;
        final restored = storage.getChatSession(id);
        final notifier = ref.read(chatProvider.notifier);
        restored == null ? notifier.newChat() : notifier.loadSession(restored);
      case 'blorple_code_sessions':
        ref.read(codeSessionsProvider.notifier).reloadFromStorage();
      case 'blorple_memories':
        unawaited(LocalMemoryService().init(storage));
    }
  }

  Future<void> _refreshApp(Set<String> touched) async {
    if (!ref.mounted) return;
    if (touched.contains('blorple_profile')) ref.invalidate(profileProvider);
    if (touched.contains('blorple_settings')) {
      ref
        ..invalidate(appearanceProvider)
        ..invalidate(voiceSettingsProvider)
        ..invalidate(themeProvider)
        ..invalidate(appLocaleProvider)
        ..invalidate(codeDevicesProvider)
        ..invalidate(agentDefaultsProvider)
        ..invalidate(networkModelsProvider);
    }
    if (touched.contains('blorple_automations')) {
      try {
        await ref
            .read(automationSchedulerProvider)
            .syncAll(ref.read(storageServiceProvider).getAutomations());
      } catch (error) {
        debugPrint('Automation schedules were not refreshed: $error');
      }
    }
  }
}
