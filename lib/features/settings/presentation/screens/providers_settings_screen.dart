import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/design_system/pocket_controls.dart';
import '../../../../core/design_system/pocket_design_tokens.dart';
import '../../../../core/providers.dart';
import '../../../../core/utils/url_validator.dart';
import '../../../../design_system/design_system.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../../services/chatgpt_auth_service.dart';
import '../../../../services/network_policy_service.dart';
import '../../../../services/ollama_service.dart';
import '../../../../services/openai_compatible_inference_service.dart';
import '../../../../services/openai_server_service.dart';
import '../../../../services/remote_provider_registry.dart';
import '../../../../services/remote_usage.dart';
import '../../../chat/presentation/providers/models_provider.dart';
import '../../../code/domain/code_models.dart';
import '../../../model_browser/presentation/widgets/company_logo_badge.dart';
import '../../../code/presentation/widgets/agent_folder_dialog.dart';
import '../../../code/presentation/widgets/device_setup_sheet.dart';
import '../../../code/providers/code_providers.dart';
import '../../../connected_apps/connected_apps_provider.dart';
import '../widgets/model_settings_dialog.dart';
import '../widgets/connect_device_sheet.dart';

enum _ProviderFilterTab { connected, notConnected }

/// Unified Providers hub: ChatGPT, Coding Agents (with folder, dynamic
/// backend models & reasoning effort), Ollama, custom OpenAI-compatible
/// endpoints, and the local OpenAI-compatible API server.
class ProvidersSettingsScreen extends ConsumerStatefulWidget {
  const ProvidersSettingsScreen({super.key});

  @override
  ConsumerState<ProvidersSettingsScreen> createState() =>
      _ProvidersSettingsScreenState();
}

class _ProvidersSettingsScreenState
    extends ConsumerState<ProvidersSettingsScreen> {
  _ProviderFilterTab _tab = _ProviderFilterTab.connected;
  bool _isRefreshing = false;
  final Set<CodeEngineKind> _probingAgents = <CodeEngineKind>{};

  final TextEditingController _ollamaUrlController = TextEditingController();
  final TextEditingController _serverPortController =
      TextEditingController(text: '8080');
  final TextEditingController _serverOriginsController =
      TextEditingController();
  final TextEditingController _serverClientsController =
      TextEditingController();
  List<RemoteProviderConfig> _remoteProviders = const [];
  bool _serverLocalhostOnly = true;

  /// True until the first bridge refresh lists the paired device's agents.
  bool _loadingAgents = true;

  @override
  void initState() {
    super.initState();
    final storage = ref.read(storageServiceProvider);
    final urlVal = storage.getSetting(
      AppConstants.ollamaBaseUrlKey,
      defaultValue: AppConstants.defaultOllamaBaseUrl,
    );
    _ollamaUrlController.text =
        urlVal is String ? urlVal : AppConstants.defaultOllamaBaseUrl;
    final savedOrigins = storage.getSetting(
      AppConstants.openAiServerAllowedOriginsKey,
      defaultValue: '',
    );
    if (savedOrigins is String) {
      _serverOriginsController.text = savedOrigins;
    }
    final savedClients = storage.getSetting(
      AppConstants.openAiServerAllowedClientsKey,
      defaultValue: '',
    );
    if (savedClients is String) {
      _serverClientsController.text = savedClients;
    }
    _loadRemoteProviders();
    Future.microtask(() async {
      await _refreshBridgeDevices();
      if (mounted) setState(() => _loadingAgents = false);
    });
  }

  @override
  void dispose() {
    _ollamaUrlController.dispose();
    _serverPortController.dispose();
    _serverOriginsController.dispose();
    _serverClientsController.dispose();
    super.dispose();
  }

  Future<void> _loadRemoteProviders() async {
    final providers = await ref.read(remoteProviderRegistryProvider).load();
    if (!mounted) return;
    setState(() {
      // Paired computers have their own page.
      _remoteProviders = [
        for (final provider in providers)
          if (!provider.paired) provider,
      ];
    });
  }

  Future<void> _refreshBridgeDevices() async {
    try {
      await ref.read(codeDevicesProvider.notifier).refreshAll();
    } catch (_) {}
  }

  Future<void> _refreshAll() async {
    if (_isRefreshing) return;
    setState(() => _isRefreshing = true);
    ref.invalidate(ollamaConnectionProvider);
    ref.invalidate(modelsProvider);
    ref.invalidate(networkModelsProvider);
    ref.invalidate(unifiedModelsProvider);
    ref.invalidate(chatGptAccountProvider);
    await Future.wait([
      _refreshBridgeDevices(),
      _loadRemoteProviders(),
    ]);
    if (mounted) setState(() => _isRefreshing = false);
  }

  /// Asks the agent for its models; returns why it failed, or null.
  Future<String?> _probeAgent(CodeEngineKind kind) async {
    if (_probingAgents.contains(kind)) return null;
    setState(() => _probingAgents.add(kind));
    try {
      final result = await ref
          .read(codeSessionsProvider.notifier)
          .probeCloudAgentBackend(kind);
      return result.error;
    } finally {
      if (mounted) {
        setState(() => _probingAgents.remove(kind));
      }
    }
  }

  Future<void> _updateOllamaEndpoint(String newUrl) async {
    final l10n = AppLocalizations.of(context);
    final storage = ref.read(storageServiceProvider);
    final normalizedUrl = newUrl.trim();
    if (!UrlValidator.isHttpUrlString(normalizedUrl)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsProvidersInvalidUrl)),
      );
      return;
    }
    final uri = Uri.parse(normalizedUrl);
    final isLoopback = NetworkPolicyService().isLoopback(uri);

    if (!isLoopback) {
      final confirmed = await showGlassDialog<bool>(
        context: context,
        builder: (dialogCtx) => GlassDialog.alert(
          icon: AppIcon(
            AppIcons.warningAmberRounded,
            color: Theme.of(dialogCtx).colorScheme.error,
          ),
          title: Text(l10n.settingsProvidersRemoteWarningTitle),
          content: Text(
            l10n.settingsProvidersRemoteWarningBody(normalizedUrl),
          ),
          actions: [
            PocketActionButton(
              label: l10n.cancel,
              variant: PocketButtonVariant.secondary,
              onPressed: () => Navigator.pop(dialogCtx, false),
            ),
            PocketActionButton(
              label: l10n.settingsProvidersTrustAndSave,
              onPressed: () => Navigator.pop(dialogCtx, true),
            ),
          ],
        ),
      );
      if (confirmed != true) {
        final saved = storage.getSetting(
          AppConstants.ollamaBaseUrlKey,
          defaultValue: AppConstants.defaultOllamaBaseUrl,
        );
        _ollamaUrlController.text =
            saved is String ? saved : AppConstants.defaultOllamaBaseUrl;
        return;
      }
    }

    ref.read(ollamaServiceProvider).updateBaseUrl(normalizedUrl);
    await storage.saveSetting(AppConstants.ollamaBaseUrlKey, normalizedUrl);
    ref.invalidate(ollamaConnectionProvider);
    ref.invalidate(modelsProvider);
    ref.invalidate(networkModelsProvider);
    ref.invalidate(unifiedModelsProvider);
    if (mounted) {
      setState(() {});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.settingsProvidersOllamaUpdated(normalizedUrl)),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showRemoteProviderDialog({
    RemoteProviderConfig? existing,
  }) async {
    final name = TextEditingController(text: existing?.name ?? '');
    final baseUrl = TextEditingController(text: existing?.baseUrl ?? '');
    final apiKey = TextEditingController(text: existing?.apiKey ?? '');
    final modelId = TextEditingController(text: existing?.modelId ?? '');
    final headers = TextEditingController(
      text: existing == null || existing.customHeaders.isEmpty
          ? ''
          : const JsonEncoder.withIndent('  ').convert(existing.customHeaders),
    );
    final contextLength = TextEditingController(
      text: existing?.contextLength?.toString() ?? '',
    );
    final inputPrice = TextEditingController(
      text: existing?.inputPricePerMillion?.toString() ?? '',
    );
    final outputPrice = TextEditingController(
      text: existing?.outputPricePerMillion?.toString() ?? '',
    );
    var supportsVision = existing?.supportsVision ?? false;
    var supportsTools = existing?.supportsTools ?? false;
    var streaming = existing?.streaming ?? true;

    try {
      await showGlassDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final l10n = AppLocalizations.of(dialogContext);
            final border = OutlineInputBorder(
              borderRadius: BorderRadius.circular(28),
            );
            return GlassDialog.alert(
              title: Text(
                existing == null
                    ? l10n.settingsProvidersAddOpenAiCompatible
                    : l10n.settingsProvidersEditProvider,
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: name,
                        decoration: InputDecoration(
                          labelText: l10n.settingsProvidersNameLabel,
                          border: border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: baseUrl,
                        decoration: InputDecoration(
                          labelText: l10n.settingsProvidersBaseUrlLabel,
                          hintText: 'http://127.0.0.1:1234',
                          border: border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: apiKey,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: l10n.settingsProvidersApiKeyOptional,
                          border: border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: modelId,
                        decoration: InputDecoration(
                          labelText: l10n.settingsProvidersModelIdLabel,
                          border: border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: contextLength,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText:
                              l10n.settingsProvidersContextLengthOptional,
                          border: border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: inputPrice,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.providerInputPriceLabel,
                          border: border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: outputPrice,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: l10n.providerOutputPriceLabel,
                          border: border,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: headers,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText:
                              l10n.settingsProvidersCustomHeadersOptional,
                          hintText: '{"X-Project": "local"}',
                          border: border,
                        ),
                      ),
                      LiquidGlassToggleListTile(
                        style: _monochromeToggleStyle(
                          Theme.of(dialogContext).colorScheme,
                        ),
                        title: Text(l10n.settingsProvidersStreaming),
                        value: streaming,
                        onChanged: (value) =>
                            setDialogState(() => streaming = value),
                      ),
                      LiquidGlassToggleListTile(
                        style: _monochromeToggleStyle(
                          Theme.of(dialogContext).colorScheme,
                        ),
                        title: Text(l10n.computersVision),
                        value: supportsVision,
                        onChanged: (value) =>
                            setDialogState(() => supportsVision = value),
                      ),
                      LiquidGlassToggleListTile(
                        style: _monochromeToggleStyle(
                          Theme.of(dialogContext).colorScheme,
                        ),
                        title: Text(l10n.computersTools),
                        value: supportsTools,
                        onChanged: (value) =>
                            setDialogState(() => supportsTools = value),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                PocketActionButton(
                  label: l10n.cancel,
                  variant: PocketButtonVariant.secondary,
                  onPressed: () => Navigator.pop(dialogContext),
                ),
                PocketActionButton(
                  label: l10n.settingsProvidersTestAndSave,
                  onPressed: () async {
                    try {
                      final uri = Uri.tryParse(baseUrl.text.trim());
                      if (name.text.trim().isEmpty ||
                          modelId.text.trim().isEmpty ||
                          uri == null ||
                          !UrlValidator.isHttpUrlString(baseUrl.text.trim())) {
                        throw FormatException(
                          l10n.settingsProvidersRequiredFieldsError,
                        );
                      }
                      final parsedHeaders = headers.text.trim().isEmpty
                          ? const <String, String>{}
                          : Map<String, String>.from(
                              jsonDecode(headers.text) as Map,
                            );
                      final typedContext = contextLength.text.trim();
                      final parsedContext = int.tryParse(typedContext);
                      if (typedContext.isNotEmpty &&
                          (parsedContext == null || parsedContext < 512)) {
                        throw FormatException(
                          l10n.settingsProvidersContextMinError,
                        );
                      }
                      final double? parsedInputPrice;
                      final double? parsedOutputPrice;
                      try {
                        parsedInputPrice =
                            parseTokenPricePerMillion(inputPrice.text);
                        parsedOutputPrice =
                            parseTokenPricePerMillion(outputPrice.text);
                      } on FormatException {
                        throw FormatException(l10n.providerPriceInvalidError);
                      }
                      if (!NetworkPolicyService().isLoopback(uri)) {
                        final trusted = await showGlassDialog<bool>(
                          context: dialogContext,
                          builder: (ctx) => GlassDialog.alert(
                            title: Text(
                              l10n.settingsProvidersConfirmTransferTitle,
                            ),
                            content: Text(
                              l10n.settingsProvidersConfirmTransferBody(
                                uri.host,
                              ),
                            ),
                            actions: [
                              PocketActionButton(
                                label: l10n.cancel,
                                variant: PocketButtonVariant.secondary,
                                onPressed: () => Navigator.pop(ctx, false),
                              ),
                              PocketActionButton(
                                label: l10n.settingsProvidersTrustAndTest,
                                onPressed: () => Navigator.pop(ctx, true),
                              ),
                            ],
                          ),
                        );
                        if (trusted != true) return;
                      }
                      final id = existing?.id ??
                          name.text
                              .trim()
                              .toLowerCase()
                              .replaceAll(RegExp(r'[^a-z0-9]+'), '-');
                      final config = RemoteProviderConfig(
                        id: id,
                        name: name.text.trim(),
                        baseUrl: baseUrl.text.trim(),
                        apiKey: apiKey.text.trim(),
                        modelId: modelId.text.trim(),
                        customHeaders: parsedHeaders,
                        contextLength: parsedContext,
                        supportsVision: supportsVision,
                        supportsTools: supportsTools,
                        streaming: streaming,
                        inputPricePerMillion: parsedInputPrice,
                        outputPricePerMillion: parsedOutputPrice,
                      );
                      final models = await OpenAiCompatibleInferenceService(
                        config,
                      ).listModels();
                      if (!models.any(
                        (model) => model.id == config.selectionId,
                      )) {
                        throw FormatException(
                          l10n.settingsProvidersModelNotReported(
                            config.modelId,
                          ),
                        );
                      }
                      await ref
                          .read(remoteProviderRegistryProvider)
                          .save(config);
                      ref.invalidate(networkModelsProvider);
                      ref.invalidate(unifiedModelsProvider);
                      await _loadRemoteProviders();
                      if (dialogContext.mounted) Navigator.pop(dialogContext);
                    } catch (error) {
                      if (!dialogContext.mounted) return;
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(
                          content: Text(
                            l10n.settingsProvidersValidationFailed('$error'),
                          ),
                          backgroundColor:
                              Theme.of(dialogContext).colorScheme.error,
                        ),
                      );
                    }
                  },
                ),
              ],
            );
          },
        ),
      );
    } finally {
      name.dispose();
      baseUrl.dispose();
      apiKey.dispose();
      modelId.dispose();
      headers.dispose();
      contextLength.dispose();
      inputPrice.dispose();
      outputPrice.dispose();
    }
  }

  Future<void> _toggleLocalApiServer(bool enabled) async {
    final l10n = AppLocalizations.of(context);
    final server = ref.read(openAiServerServiceProvider);
    if (!enabled) {
      await server.stopServer();
      if (mounted) setState(() {});
      return;
    }
    final port = int.tryParse(_serverPortController.text);
    if (port == null || port < 0 || port > 65535) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.settingsProvidersInvalidPort)),
      );
      return;
    }
    final Set<String> allowedOrigins;
    final List<ClientRange> allowedClients;
    try {
      allowedOrigins = parseAllowedOrigins(_serverOriginsController.text);
      allowedClients = parseAllowedClients(_serverClientsController.text);
    } on FormatException catch (error) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
      return;
    }
    if (!_serverLocalhostOnly && allowedClients.isEmpty) {
      final confirmed = await showGlassDialog<bool>(
        context: context,
        builder: (ctx) => GlassDialog.alert(
          title: Text(l10n.settingsProvidersExposeApiTitle),
          content: Text(l10n.settingsProvidersExposeApiBody),
          actions: [
            PocketActionButton(
              label: l10n.cancel,
              variant: PocketButtonVariant.secondary,
              onPressed: () => Navigator.pop(ctx, false),
            ),
            PocketActionButton(
              label: l10n.settingsProvidersExposeWithKey,
              onPressed: () => Navigator.pop(ctx, true),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }
    try {
      await server.startServer(
        OpenAiServerConfig(
          enabled: true,
          port: port,
          localhostOnly: _serverLocalhostOnly,
          allowedOrigins: allowedOrigins,
          allowedClients: allowedClients,
        ),
      );
      await ref.read(storageServiceProvider).saveSetting(
            AppConstants.openAiServerAllowedOriginsKey,
            allowedOrigins.join(','),
          );
      await ref.read(storageServiceProvider).saveSetting(
            AppConstants.openAiServerAllowedClientsKey,
            _serverClientsController.text.trim(),
          );
      if (mounted) setState(() {});
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.settingsProvidersLocalApiStartFailed(
              error is StateError ? error.message : '$error',
            ),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _pickAgentModel(
    CodeEngineKind kind,
    List<AgentModelOption> models,
    String? currentModelId,
  ) async {
    final l10n = AppLocalizations.of(context);
    String? probeError;
    if (models.isEmpty) {
      probeError = await _probeAgent(kind);
      if (!mounted) return;
      models = ref.read(cachedAgentModelsProvider)[kind.wireId] ?? const [];
    }
    if (!mounted) return;
    if (models.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            probeError ??
                l10n.settingsProvidersNoModelsReported(kind.displayName),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final picked = await showGlassSheet<AgentModelOption>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => _AgentModelSheet(
        kind: kind,
        models: models,
        currentModelId: currentModelId,
      ),
    );

    if (picked == null || !mounted) return;
    await ref.read(agentDefaultsProvider.notifier).updateDefaults(kind, (cur) {
      final levels = picked.reasoningLevels.isNotEmpty
          ? picked.reasoningLevels
          : cur.reasoningLevels;
      final nextReasoning = (picked.defaultReasoning != null &&
              levels.contains(picked.defaultReasoning))
          ? picked.defaultReasoning
          : (cur.reasoningLevel != null && levels.contains(cur.reasoningLevel)
              ? cur.reasoningLevel
              : (levels.isNotEmpty ? levels.first : null));
      return cur.copyWith(
        modelId: picked.id,
        reasoningLevel: nextReasoning,
        clearReasoningLevel: nextReasoning == null,
        reasoningLevels: levels,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final storage = ref.watch(storageServiceProvider);
    final strictOfflineVal = storage.getSetting(
      AppConstants.strictOfflineModeKey,
      defaultValue: false,
    );
    final strictOffline = strictOfflineVal is bool ? strictOfflineVal : false;
    final defaultModel =
        (storage.getSetting(AppConstants.defaultModelKey) as String?) ?? '';

    final chatGptAsync = ref.watch(chatGptAccountProvider);
    final chatGptSignedIn = chatGptAsync.value?.signedIn == true;

    final ollamaAsync = ref.watch(ollamaConnectionProvider);
    final ollamaConnected = ollamaAsync.asData?.value.isConnected == true;

    final devicesState = ref.watch(codeDevicesProvider);
    final activeDevice = devicesState.activeDevice;
    final bridgeConnected = activeDevice != null && activeDevice.isConnected;
    final liveAgents = devicesState.agentsFor(activeDevice?.id);
    final cachedModelsByAgent = ref.watch(cachedAgentModelsProvider);
    final agentDefaultsByEngine = ref.watch(agentDefaultsProvider);

    BridgeAgentDescriptor? descriptorFor(CodeEngineKind kind) {
      for (final a in liveAgents) {
        if (a.engine == kind) return a;
      }
      return null;
    }

    final cloudEngines =
        CodeEngineKind.values.where((k) => k.isCloud).toList(growable: false);
    final connectedAgents = <CodeEngineKind>[];
    final disconnectedAgents = <CodeEngineKind>[];
    for (final kind in cloudEngines) {
      final desc = descriptorFor(kind);
      if (bridgeConnected &&
          desc != null &&
          desc.availability == BridgeAgentAvailability.ready) {
        connectedAgents.add(kind);
      } else {
        disconnectedAgents.add(kind);
      }
    }

    final localApiServer = ref.watch(openAiServerServiceProvider);
    final connectedApps =
        ref.watch(connectedAppsProvider).asData?.value ?? const [];

    final connectedCount = (chatGptSignedIn ? 1 : 0) +
        (ollamaConnected ? 1 : 0) +
        _remoteProviders.length +
        connectedAgents.length;
    final disconnectedCount = (chatGptSignedIn ? 0 : 1) +
        (ollamaConnected ? 0 : 1) +
        disconnectedAgents.length;

    final l10n = AppLocalizations.of(context);
    final toggleStyle = _monochromeToggleStyle(colors);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: LiquidGlassDetachedAppBar(
        title: l10n.settingsProvidersTitle,
        onBack: () => Navigator.pop(context),
        groupActions: false,
        actions: [
          AppIconButton(
            tooltip: l10n.settingsProvidersAddTooltip,
            onPressed: strictOffline ? null : () => _showRemoteProviderDialog(),
            icon: AppIcons.add,
            size: 19,
            color: strictOffline
                ? colors.onSurface.withValues(alpha: 0.35)
                : colors.onSurface,
          ),
          IconButton(
            tooltip: l10n.settingsProvidersRefreshTooltip,
            onPressed: _isRefreshing ? null : _refreshAll,
            icon: _isRefreshing
                ? SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: colors.onSurface,
                    ),
                  )
                : AppIcon(
                    AppIcons.refresh,
                    size: 19,
                    color: colors.onSurface,
                  ),
          ),
        ],
      ),
      body: AppBarFade(
          child: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          LiquidGlassDetachedAppBar.bodyInset(context) + 12,
          16,
          36,
        ),
        children: [
          GlassPanel(
            radius: 22,
            shadow: false,
            child: Material(
              type: MaterialType.transparency,
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(22),
                ),
                leading: Icon(
                  LucideIcons.monitor,
                  size: 20,
                  color: colors.onSurface,
                ),
                title: Text(
                  l10n.computersTitle,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                trailing: Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: colors.onSurfaceVariant,
                ),
                onTap: () => context.push('/settings/computers'),
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Pill segmented slider: Connected | Not connected
          PocketGlassSegmentedControl<_ProviderFilterTab>(
            selected: _tab,
            onChanged: (next) => setState(() => _tab = next),
            options: [
              PocketSegmentOption(
                value: _ProviderFilterTab.connected,
                label: l10n.settingsProvidersConnectedCount(connectedCount),
              ),
              PocketSegmentOption(
                value: _ProviderFilterTab.notConnected,
                label:
                    l10n.settingsProvidersNotConnectedCount(disconnectedCount),
              ),
            ],
          ),
          const SizedBox(height: 18),

          if (_tab == _ProviderFilterTab.connected) ...[
            // 1. Connected ChatGPT
            if (chatGptSignedIn) ...[
              _ChatGptProviderCard(strictOffline: strictOffline),
              const SizedBox(height: 16),
            ],

            // 2. Connected Coding Agents (with folder, model, reasoning)
            if (connectedAgents.isEmpty &&
                _loadingAgents &&
                activeDevice != null) ...[
              _SectionHeading(title: l10n.settingsProvidersCodingAgents),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: colors.onSurface,
                      semanticsLabel: l10n.settingsProvidersLoadingAgents,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (connectedAgents.isNotEmpty) ...[
              _SectionHeading(title: l10n.settingsProvidersCodingAgents),
              for (final kind in connectedAgents) ...[
                _ConnectedAgentCard(
                  kind: kind,
                  descriptor: descriptorFor(kind),
                  device: activeDevice,
                  models: cachedModelsByAgent[kind.wireId] ?? const [],
                  defaults: agentDefaultsByEngine[kind.wireId] ??
                      const AgentProviderDefaults(),
                  probing: _probingAgents.contains(kind),
                  strictOffline: strictOffline,
                  onRefreshModels: () async {
                    final error = await _probeAgent(kind);
                    if (error == null || !mounted) return;
                    ScaffoldMessenger.of(this.context)
                        .showSnackBar(SnackBar(content: Text(error)));
                  },
                  onEditFolder: (cur) =>
                      editAgentFolder(context, ref, kind, cur),
                  onPickModel: (models, currentId) =>
                      _pickAgentModel(kind, models, currentId),
                  onPickReasoning: (level) async {
                    await ref
                        .read(agentDefaultsProvider.notifier)
                        .updateDefaults(
                          kind,
                          (cur) => cur.copyWith(reasoningLevel: level),
                        );
                  },
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 6),
            ],

            // 3. Connected Ollama (URL + detected models)
            if (ollamaConnected) ...[
              _buildOllamaCard(
                context: context,
                ollamaAsync: ollamaAsync,
                defaultModel: defaultModel,
                showModelStoreAction: true,
              ),
              const SizedBox(height: 16),
            ],

            // 4. Connected custom OpenAI-compatible providers
            if (_remoteProviders.isNotEmpty) ...[
              _SectionHeading(
                title: l10n.settingsProvidersOpenAiCompatible,
                trailing: PocketActionButton(
                  label: l10n.connectorsAdd,
                  icon: LucideIcons.plus,
                  variant: PocketButtonVariant.secondary,
                  height: 34,
                  onPressed:
                      strictOffline ? null : () => _showRemoteProviderDialog(),
                ),
              ),
              GlassPanel(
                radius: 26,
                density: GlassDensity.regular,
                shadow: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      for (final provider in _remoteProviders)
                        ListTile(
                          leading: Icon(
                            LucideIcons.globe,
                            size: 20,
                            color: colors.onSurface,
                          ),
                          title: Text(
                            provider.name,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${provider.modelId} · ${provider.baseUrl}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                          onTap: strictOffline
                              ? null
                              : () => _showRemoteProviderDialog(
                                    existing: provider,
                                  ),
                          trailing: AppIconButton(
                            tooltip: l10n.settingsProvidersDeleteTooltip,
                            icon: AppIcons.deleteOutlineRounded,
                            color: colors.error,
                            onPressed: () async {
                              await ref
                                  .read(remoteProviderRegistryProvider)
                                  .delete(provider.id);
                              ref.invalidate(networkModelsProvider);
                              ref.invalidate(unifiedModelsProvider);
                              await _loadRemoteProviders();
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],
          ] else ...[
            // ── NOT CONNECTED TAB ──
            if (!chatGptSignedIn) ...[
              _ChatGptProviderCard(strictOffline: strictOffline),
              const SizedBox(height: 14),
            ],

            if (!ollamaConnected) ...[
              _buildOllamaCard(
                context: context,
                ollamaAsync: ollamaAsync,
                defaultModel: defaultModel,
              ),
              const SizedBox(height: 18),
            ],

            if (disconnectedAgents.isNotEmpty) ...[
              _SectionHeading(
                title: l10n.settingsProvidersCodingAgents,
                trailing: !bridgeConnected
                    ? PocketActionButton(
                        label: l10n.settingsProvidersConnectBridge,
                        icon: LucideIcons.terminal,
                        variant: PocketButtonVariant.secondary,
                        height: 34,
                        onPressed: () => showConnectDeviceSheet(context, ref),
                      )
                    : null,
              ),
              GlassPanel(
                radius: 26,
                density: GlassDensity.regular,
                shadow: true,
                child: Material(
                  type: MaterialType.transparency,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (final kind in disconnectedAgents)
                          _DisconnectedAgentRow(
                            kind: kind,
                            descriptor: descriptorFor(kind),
                            bridgeConnected: bridgeConnected,
                            onSetup: () {
                              HapticFeedback.selectionClick();
                              if (!bridgeConnected) {
                                showConnectDeviceSheet(context, ref);
                              } else {
                                context.push('/code');
                              }
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ],

            _SectionHeading(title: l10n.settingsProvidersOpenAiCompatible),
            GlassPanel(
              radius: 26,
              density: GlassDensity.regular,
              shadow: true,
              child: Material(
                type: MaterialType.transparency,
                child: ListTile(
                  leading: Icon(
                    LucideIcons.plus,
                    size: 20,
                    color: colors.onSurface,
                  ),
                  title: Text(
                    l10n.settingsProvidersAddOpenAiCompatible,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: AppIcon(
                    AppIcons.chevronRight,
                    color: colors.onSurfaceVariant,
                  ),
                  onTap:
                      strictOffline ? null : () => _showRemoteProviderDialog(),
                ),
              ),
            ),
            const SizedBox(height: 18),
          ],

          // ── Local OpenAI-compatible API Server (moved from Privacy & Network) ──
          _SectionHeading(title: l10n.settingsProvidersLocalApiSection),
          _buildLocalApiCard(context, localApiServer, toggleStyle),
          if (connectedApps.isNotEmpty) ...[
            const SizedBox(height: 18),
            _SectionHeading(title: l10n.connectedApps),
            GlassPanel(
              radius: 26,
              density: GlassDensity.regular,
              shadow: true,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: [
                    for (final app in connectedApps)
                      ListTile(
                        title: Text(app.label),
                        trailing: AppIconButton(
                          icon: AppIcons.close,
                          tooltip: l10n.connectedAppRemove(app.label),
                          onPressed: () => ref
                              .read(connectedAppsProvider.notifier)
                              .remove(app.package),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ],
      )),
    );
  }

  Widget _buildOllamaCard({
    required BuildContext context,
    required AsyncValue<OllamaConnectionSnapshot> ollamaAsync,
    required String defaultModel,
    bool showModelStoreAction = false,
  }) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final storage = ref.read(storageServiceProvider);
    final currentUrl = _ollamaUrlController.text.trim().isEmpty
        ? AppConstants.defaultOllamaBaseUrl
        : _ollamaUrlController.text.trim();
    final parsedUri = Uri.tryParse(currentUrl) ??
        Uri.parse(AppConstants.defaultOllamaBaseUrl);
    final isLocal = NetworkPolicyService().isLoopback(parsedUri);

    return GlassPanel(
      radius: 26,
      density: GlassDensity.regular,
      shadow: true,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _ProviderLogoBox(
                    child: Icon(
                      LucideIcons.server,
                      size: 18,
                      color: colors.onSurface,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Ollama',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isLocal
                              ? l10n.settingsProvidersOnDevice
                              : l10n.settingsProvidersNetworkHost,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ollamaAsync.when(
                    data: (conn) => _StatusPill(
                      label: conn.isConnected
                          ? l10n.computersConnected
                          : l10n.settingsProvidersDisconnected,
                      active: conn.isConnected,
                    ),
                    loading: () => const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    error: (_, __) => _StatusPill(
                      label: l10n.errorLogError,
                      active: false,
                    ),
                  ),
                ],
              ),
              if (showModelStoreAction) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: PocketActionButton(
                    label: l10n.settingsProvidersModelStore,
                    icon: LucideIcons.store,
                    variant: PocketButtonVariant.secondary,
                    height: 34,
                    onPressed: () => context.push('/settings/model-catalog'),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ollamaUrlController,
                      autocorrect: false,
                      keyboardType: TextInputType.url,
                      decoration: InputDecoration(
                        labelText: l10n.settingsProvidersBaseUrlLabel,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      onSubmitted: _updateOllamaEndpoint,
                    ),
                  ),
                  const SizedBox(width: 8),
                  PocketActionButton(
                    label: l10n.projectSave,
                    height: 40,
                    onPressed: () =>
                        _updateOllamaEndpoint(_ollamaUrlController.text),
                  ),
                ],
              ),
              ollamaAsync.when(
                data: (connection) {
                  if (!connection.isConnected) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: PocketActionButton(
                          label: l10n.settingsProvidersRetryConnection,
                          icon: LucideIcons.refreshCw,
                          height: 42,
                          onPressed: _refreshAll,
                        ),
                      ),
                    );
                  }
                  if (connection.models.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        l10n.settingsProvidersNoOllamaModels,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: RadioGroup<String>(
                      groupValue: defaultModel,
                      onChanged: (val) {
                        if (val == null) return;
                        HapticFeedback.selectionClick();
                        storage.saveSetting(AppConstants.defaultModelKey, val);
                        setState(() {});
                      },
                      child: Column(
                        children: [
                          for (final model in connection.models)
                            () {
                              final userVision = OllamaVisionOverride.isEnabled(
                                storage,
                                model.name,
                              );
                              final sizeText =
                                  '${(model.size / 1024 / 1024 / 1024).toStringAsFixed(1)} GB';
                              return ListTile(
                                contentPadding: EdgeInsets.zero,
                                title: Text(
                                  model.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  userVision
                                      ? '$sizeText · ${l10n.ollamaVisionBadge}'
                                      : sizeText,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Radio<String>(
                                      value: model.name,
                                      activeColor: colors.onSurface,
                                    ),
                                    AppIconButton(
                                      icon: AppIcons.edit,
                                      tooltip: l10n
                                          .settingsProvidersModelSettingsTooltip,
                                      size: 18,
                                      color: colors.onSurface,
                                      onPressed: () async {
                                        HapticFeedback.lightImpact();
                                        await showGlassDialog<void>(
                                          context: context,
                                          builder: (ctx) => ModelSettingsDialog(
                                            modelName: model.name,
                                            isOllamaModel: true,
                                          ),
                                        );
                                        if (mounted) setState(() {});
                                      },
                                    ),
                                    AppIconButton(
                                      icon: AppIcons.deleteOutline,
                                      tooltip: l10n
                                          .settingsProvidersDeleteModelTooltip,
                                      size: 18,
                                      color: colors.error,
                                      onPressed: () async {
                                        HapticFeedback.mediumImpact();
                                        await ref
                                            .read(ollamaServiceProvider)
                                            .deleteModel(model.name);
                                        _refreshAll();
                                      },
                                    ),
                                  ],
                                ),
                              );
                            }(),
                        ],
                      ),
                    ),
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    '$e',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLocalApiCard(
    BuildContext context,
    OpenAiServerService localApiServer,
    LiquidGlassToggleStyle toggleStyle,
  ) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    return GlassPanel(
      radius: 26,
      density: GlassDensity.regular,
      shadow: true,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LiquidGlassToggleListTile(
                contentPadding: EdgeInsets.zero,
                style: toggleStyle,
                secondary: AppIcon(
                  AppIcons.apiRounded,
                  color: colors.onSurface,
                ),
                title: Text(l10n.settingsProvidersLocalApiServer),
                subtitle: localApiServer.isRunning
                    ? Text(
                        '${_serverLocalhostOnly ? "127.0.0.1" : "0.0.0.0"}:${localApiServer.boundPort}',
                      )
                    : null,
                value: localApiServer.isRunning,
                onChanged: _toggleLocalApiServer,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _serverPortController,
                      enabled: !localApiServer.isRunning,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.settingsProvidersPortLabel,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LiquidGlassToggleListTile(
                      contentPadding: EdgeInsets.zero,
                      style: toggleStyle,
                      title: Text(l10n.settingsProvidersLocalhostOnly),
                      value: _serverLocalhostOnly,
                      onChanged: localApiServer.isRunning
                          ? null
                          : (value) =>
                              setState(() => _serverLocalhostOnly = value),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _serverOriginsController,
                enabled: !localApiServer.isRunning,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(
                  labelText: l10n.settingsProvidersAllowedOrigins,
                  hintText: 'http://localhost:5173',
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
              ),
              if (!_serverLocalhostOnly) ...[
                const SizedBox(height: 10),
                TextField(
                  controller: _serverClientsController,
                  enabled: !localApiServer.isRunning,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    labelText: l10n.serverAllowedDevices,
                    hintText: '192.168.1.20, 192.168.1.0/24',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(28),
                    ),
                  ),
                ),
              ],
              if (localApiServer.isRunning &&
                  !localApiServer.config.localhostOnly) ...[
                const SizedBox(height: 12),
                PocketActionButton(
                  label: l10n.connectDeviceTitle,
                  icon: LucideIcons.qrCode,
                  onPressed: () => showServerConnectSheet(context),
                ),
              ],
              if (localApiServer.isRunning &&
                  localApiServer.activeApiKey != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: AppIcon(
                      AppIcons.keyRounded,
                      color: colors.onSurface,
                    ),
                    title: Text(l10n.settingsProvidersServerApiKey),
                    trailing: PocketActionButton(
                      label: l10n.settingsCopy,
                      icon: LucideIcons.copy,
                      variant: PocketButtonVariant.secondary,
                      height: 34,
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: localApiServer.activeApiKey!),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.settingsProvidersApiKeyCopied),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

LiquidGlassToggleStyle _monochromeToggleStyle(ColorScheme colors) =>
    LiquidGlassToggleStyle.compact.copyWith(
      activeColor: colors.onSurface,
      thumbColor: colors.surface,
      glyphOnColor: colors.surface,
    );

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 0, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _ProviderLogoBox extends StatelessWidget {
  const _ProviderLogoBox({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(12),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens = PocketDesignTokens.of(context);
    final fg = active ? tokens.success : colors.onSurfaceVariant;
    final bg = active
        ? tokens.success.withValues(alpha: 0.14)
        : colors.onSurface.withValues(alpha: 0.08);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ConnectedAgentCard extends StatelessWidget {
  const _ConnectedAgentCard({
    required this.kind,
    required this.descriptor,
    required this.device,
    required this.models,
    required this.defaults,
    required this.probing,
    required this.strictOffline,
    required this.onRefreshModels,
    required this.onEditFolder,
    required this.onPickModel,
    required this.onPickReasoning,
  });

  final CodeEngineKind kind;
  final BridgeAgentDescriptor? descriptor;
  final BridgeDevice? device;
  final List<AgentModelOption> models;
  final AgentProviderDefaults defaults;
  final bool probing;
  final bool strictOffline;
  final VoidCallback onRefreshModels;
  final ValueChanged<String> onEditFolder;
  final void Function(List<AgentModelOption> models, String? currentModelId)
      onPickModel;
  final ValueChanged<String> onPickReasoning;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final folder = (defaults.workingFolder?.isNotEmpty == true)
        ? defaults.workingFolder!
        : ((device?.workspaceRoot?.isNotEmpty == true)
            ? device!.workspaceRoot!
            : '~');

    final selectedModel =
        models.where((m) => m.id == defaults.modelId).firstOrNull ??
            (models.isNotEmpty ? models.first : null);
    final modelLabel = selectedModel?.name ??
        (defaults.modelId?.isNotEmpty == true
            ? defaults.modelId!
            : l10n.settingsProvidersModelAuto);

    final reasoningLevels =
        selectedModel != null && selectedModel.reasoningLevels.isNotEmpty
            ? selectedModel.reasoningLevels
            : defaults.reasoningLevels;
    final activeReasoning = (defaults.reasoningLevel != null &&
            reasoningLevels.contains(defaults.reasoningLevel))
        ? defaults.reasoningLevel!
        : (selectedModel?.defaultReasoning != null &&
                reasoningLevels.contains(selectedModel!.defaultReasoning)
            ? selectedModel.defaultReasoning!
            : (reasoningLevels.isNotEmpty ? reasoningLevels.first : null));

    return GlassPanel(
      radius: 26,
      density: GlassDensity.regular,
      shadow: true,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _AgentLogoAvatar(kind: kind),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          kind.displayName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (descriptor?.version != null)
                          Text(
                            descriptor!.version!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  _StatusPill(label: l10n.computersConnected, active: true),
                  const SizedBox(width: 6),
                  IconButton(
                    tooltip: l10n.settingsProvidersSyncModelsTooltip,
                    onPressed:
                        (probing || strictOffline) ? null : onRefreshModels,
                    icon: probing
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colors.onSurface,
                            ),
                          )
                        : Icon(
                            LucideIcons.refreshCw,
                            size: 16,
                            color: colors.onSurfaceVariant,
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // Working folder selector
              _AgentFieldRow(
                icon: LucideIcons.folder,
                label: l10n.settingsProvidersFolderLabel,
                value: folder,
                monospace: true,
                onTap: () => onEditFolder(folder),
              ),
              const SizedBox(height: 8),
              // Backend model selector
              _AgentFieldRow(
                icon: LucideIcons.cpu,
                label: l10n.historyModelLabel,
                value: modelLabel,
                onTap: strictOffline
                    ? null
                    : () => onPickModel(
                          models,
                          selectedModel?.id ?? defaults.modelId,
                        ),
              ),
              if (reasoningLevels.length >= 2 && activeReasoning != null) ...[
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.only(left: 2, bottom: 6),
                  child: Text(
                    l10n.settingsProvidersReasoningEffort,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                // One segmented control for every agent, whatever its count.
                PocketGlassSegmentedControl<String>(
                  height: 40,
                  selected: activeReasoning,
                  onChanged: onPickReasoning,
                  options: [
                    for (final level in reasoningLevels)
                      PocketSegmentOption(
                        value: level,
                        label: _formatReasoningLabel(level),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _formatReasoningLabel(String raw) => formatReasoningLevel(raw);
}

class _AgentFieldRow extends StatelessWidget {
  const _AgentFieldRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.monospace = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;
  final bool monospace;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return Material(
      color: isDark
          ? colors.onSurface.withValues(alpha: 0.06)
          : colors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 16, color: colors.onSurfaceVariant),
              const SizedBox(width: 8),
              Text(
                label,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFamily: monospace ? 'CascadiaMono' : null,
                    fontSize: monospace ? 12.5 : null,
                    color: colors.onSurface,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              AppIcon(
                AppIcons.chevronRight,
                size: 16,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DisconnectedAgentRow extends StatelessWidget {
  const _DisconnectedAgentRow({
    required this.kind,
    required this.descriptor,
    required this.bridgeConnected,
    required this.onSetup,
  });

  final CodeEngineKind kind;
  final BridgeAgentDescriptor? descriptor;
  final bool bridgeConnected;
  final VoidCallback onSetup;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final statusLabel = !bridgeConnected
        ? l10n.settingsProvidersBridgeOffline
        : (descriptor?.availability.badgeLabel ??
            l10n.settingsProvidersNotInstalled);
    return ListTile(
      leading: _AgentLogoAvatar(kind: kind),
      title: Text(
        kind.displayName,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        statusLabel,
        style: theme.textTheme.labelSmall?.copyWith(
          color: colors.onSurfaceVariant,
        ),
      ),
      trailing: PocketActionButton(
        label: bridgeConnected
            ? l10n.settingsProvidersSetup
            : l10n.computersConnect,
        variant: PocketButtonVariant.secondary,
        height: 34,
        onPressed: onSetup,
      ),
    );
  }
}

class _AgentLogoAvatar extends StatelessWidget {
  const _AgentLogoAvatar({required this.kind});

  final CodeEngineKind kind;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final asset = kind.logoAsset;
    if (asset == null) {
      return _ProviderLogoBox(
        child: Icon(LucideIcons.cpu, size: 18, color: colors.onSurface),
      );
    }
    final padded = kind == CodeEngineKind.agy ||
        kind == CodeEngineKind.gemini ||
        kind == CodeEngineKind.qwen;
    return _BrandLogoAvatar(assetPath: asset, padded: padded);
  }
}

/// Renders an official PNG brand/agent logo untinted (never `color:`/`srcIn`,
/// because bundled PNGs such as `openai.png`, `anthropic.png`, and
/// `opencode.png` have opaque backgrounds) inside a crisp rounded frame.
class _BrandLogoAvatar extends StatelessWidget {
  const _BrandLogoAvatar({
    required this.assetPath,
    this.padded = false,
    this.fallbackIcon = LucideIcons.cpu,
  });

  final String assetPath;
  final bool padded;
  final IconData fallbackIcon;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final img = Image.asset(
      assetPath,
      width: padded ? 26 : 38,
      height: padded ? 26 : 38,
      fit: padded ? BoxFit.contain : BoxFit.cover,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, __, ___) => Icon(
        fallbackIcon,
        size: 18,
        color: colors.onSurface,
      ),
    );
    return Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: colors.onSurface.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(11),
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child:
          padded ? Padding(padding: const EdgeInsets.all(5), child: img) : img,
    );
  }
}

class _ChatGptProviderCard extends ConsumerStatefulWidget {
  const _ChatGptProviderCard({required this.strictOffline});

  final bool strictOffline;

  @override
  ConsumerState<_ChatGptProviderCard> createState() =>
      _ChatGptProviderCardState();
}

class _ChatGptProviderCardState extends ConsumerState<_ChatGptProviderCard>
    with WidgetsBindingObserver {
  bool _busy = false;
  Future<void> Function()? _cancelPending;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;
  Completer<void>? _resumedCompleter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lifecycleState =
        WidgetsBinding.instance.lifecycleState ?? AppLifecycleState.resumed;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    if (state == AppLifecycleState.resumed) {
      final pending = _resumedCompleter;
      if (pending != null && !pending.isCompleted) {
        pending.complete();
      }
    }
  }

  Future<void> _waitForForeground() async {
    final current = WidgetsBinding.instance.lifecycleState ?? _lifecycleState;
    if (current != AppLifecycleState.resumed) {
      final completer = Completer<void>();
      _resumedCompleter = completer;
      try {
        await completer.future.timeout(const Duration(seconds: 90));
      } catch (_) {}
      if (identical(_resumedCompleter, completer)) {
        _resumedCompleter = null;
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final pending = _resumedCompleter;
    if (pending != null && !pending.isCompleted) {
      pending.complete();
    }
    final cancel = _cancelPending;
    if (cancel != null) {
      cancel();
    }
    super.dispose();
  }

  Future<void> _signIn() async {
    if (_busy || widget.strictOffline) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      final auth = ref.read(chatGptAuthServiceProvider);
      final flow = await auth.beginLoopbackSignIn(
        waitForForeground: _waitForForeground,
      );
      _cancelPending = flow.cancel;
      try {
        await ref.read(externalNavigationServiceProvider).openHttpUrl(
              flow.authorizeUri,
              trigger: 'chatgpt_oauth_sign_in',
              preferInAppBrowser: true,
            );
      } catch (e) {
        await flow.cancel();
        rethrow;
      }
      await flow.completion;
      _cancelPending = null;
      ref.invalidate(chatGptAccountProvider);
      ref.invalidate(networkModelsProvider);
      ref.invalidate(unifiedModelsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.settingsProvidersChatGptSignedIn),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (err) {
      _cancelPending = null;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            err is ChatGptSignInException
                ? err.message
                : l10n.settingsProvidersChatGptSignInFailed('$err'),
          ),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signOut() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(chatGptAuthServiceProvider).signOut();
      ref.invalidate(chatGptAccountProvider);
      ref.invalidate(networkModelsProvider);
      ref.invalidate(unifiedModelsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.settingsProvidersChatGptSignedOut),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final account = ref.watch(chatGptAccountProvider).value;
    final signedIn = account?.signedIn == true;

    return GlassPanel(
      radius: 26,
      density: GlassDensity.regular,
      shadow: true,
      child: Material(
        type: MaterialType.transparency,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const _BrandLogoAvatar(
                    assetPath: 'assets/agent_logos/openai.png',
                    fallbackIcon: LucideIcons.sparkles,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ChatGPT',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (signedIn && account?.accountLabel != null)
                          Text(
                            account!.accountLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (signedIn)
                    _StatusPill(
                      label: l10n.settingsProvidersSignedIn,
                      active: true,
                    )
                  else
                    PocketActionButton(
                      label: widget.strictOffline
                          ? l10n.settingsBadgeOffline
                          : l10n.cloudContinue,
                      icon: LucideIcons.logIn,
                      variant: widget.strictOffline
                          ? PocketButtonVariant.secondary
                          : PocketButtonVariant.primary,
                      height: 36,
                      loading: _busy,
                      onPressed:
                          (widget.strictOffline || _busy) ? null : _signIn,
                    ),
                ],
              ),
              if (signedIn) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: PocketActionButton(
                        label: l10n.chatGptManageUsage,
                        icon: LucideIcons.externalLink,
                        variant: PocketButtonVariant.secondary,
                        height: 38,
                        onPressed: () {
                          ref
                              .read(externalNavigationServiceProvider)
                              .openHttpUrl(
                                Uri.parse(ChatGptAuthService.manageUsageUrl),
                                trigger: 'chatgpt_manage_usage',
                              );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: PocketActionButton(
                        label: l10n.chatGptSignOut,
                        icon: LucideIcons.logOut,
                        variant: PocketButtonVariant.danger,
                        height: 38,
                        loading: _busy,
                        onPressed: _busy ? null : _signOut,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Model list for one coding agent: the agent's logo in the header, each
/// model with its maker's logo, and the effort levels the model supports.
class _AgentModelSheet extends StatelessWidget {
  const _AgentModelSheet({
    required this.kind,
    required this.models,
    required this.currentModelId,
  });

  final CodeEngineKind kind;
  final List<AgentModelOption> models;
  final String? currentModelId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.78,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 6, 14, 12),
            child: Row(
              children: [
                _AgentLogoAvatar(kind: kind),
                const SizedBox(width: 12),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      kind.displayName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                      ),
                    ),
                  ),
                ),
                GlassCloseCircleButton(
                  tooltip: l10n.errorLogClose,
                  size: 40,
                  onTap: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 18),
              itemCount: models.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6),
              itemBuilder: (ctx, i) {
                final m = models[i];
                final selected = m.id == currentModelId;
                final detail = [
                  if (m.description != null && m.description!.isNotEmpty)
                    m.description!
                  else if (m.name != m.id)
                    m.id,
                  if (m.reasoningLevels.isNotEmpty)
                    l10n.settingsProvidersReasoningLevels(
                      m.reasoningLevels.join(', '),
                    ),
                ].join(' · ');
                return Material(
                  color: selected
                      ? (isDark
                          ? colors.onSurface.withValues(alpha: 0.12)
                          : colors.surfaceBright.withValues(alpha: 0.92))
                      : colors.surfaceBright
                          .withValues(alpha: isDark ? 0.06 : 0.34),
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      Navigator.pop(ctx, m);
                    },
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
                      child: Row(
                        children: [
                          CompanyLogoBadge(
                            modelName: m.name,
                            modelId: m.id,
                            source: kind.wireId,
                            size: 42,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  m.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                if (detail.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    detail,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            size: 22,
                            color: selected
                                ? colors.onSurface
                                : colors.outlineVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
