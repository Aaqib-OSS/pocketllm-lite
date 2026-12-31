class AppConstants {
  /// Whether the last normal chat had web search on. New chats start the same.
  static const String webSearchEnabledKey = 'web_search_enabled_v1';

  /// A drawable: the notification plugin cannot use mipmap icons.
  static const String notificationIcon = 'ic_launcher_monochrome';

  /// Display language: `system` or a language code from lib/l10n.
  static const String appLocaleKey = 'app_locale';

  /// Comma-separated browser origins allowed to call the local API server.
  static const String openAiServerAllowedOriginsKey =
      'openai_server_allowed_origins';

  /// Comma-separated addresses and ranges that may use the local API server.
  static const String openAiServerAllowedClientsKey =
      'openai_server_allowed_clients';

  static const String appName = 'Blorple';
  static const String defaultOllamaBaseUrl = 'http://127.0.0.1:11434';

  // Hive Boxes
  static const String chatBoxName = 'chats';
  static const String settingsBoxName = 'settings';
  static const String systemPromptsBoxName = 'system_prompts';
  static const String activityLogBoxName = 'activity_logs';
  static const String errorLogBoxName = 'error_logs';
  static const String personasBoxName = 'chat_personas';
  static const String skillsBoxName = 'skills';
  static const String backgroundTasksBoxName = 'background_tasks_v1';
  static const String projectsBoxName = 'projects_v1';
  static const String automationsBoxName = 'automations_v1';
  static const String lorebooksBoxName = 'lorebooks_v1';
  static const String ragConnectionsBoxName = 'rag_connections_v1';
  static const String lorebookSyncPrefixKey = 'lorebook_v1_';
  static const String transcriptsBoxName = 'transcripts_v1';
  static const String recordsBoxName = 'records_v1';

  /// The reply an on-device model is writing right now.
  static const String pendingReplyKey = 'pending_generation';

  /// Set when the one-time repairs of the stored chats are done.
  static const String chatsTidiedKey = 'chats_tidied_v1';
  static const String transcriptSyncPrefixKey = 'transcript_v1_';

  // Keys
  static const String isFirstLaunchKey = 'is_first_launch';
  static const String cinematicOnboardingCompletedKey =
      'cinematic_onboarding_v1_completed';
  static const String healthPersonaSeededKey = 'health_persona_seeded_v1';
  static const String ollamaBaseUrlKey = 'ollama_base_url';
  static const String themeModeKey = 'theme_mode';
  static const String autoSaveChatsKey = 'auto_save_chats';
  static const String hapticFeedbackKey = 'haptic_feedback';
  static const String defaultModelKey = 'default_model';
  static const String userMsgColorKey = 'user_msg_color';
  static const String aiMsgColorKey = 'ai_msg_color';
  static const String bubbleRadiusKey = 'bubble_radius';
  static const String fontSizeKey = 'font_size';
  static const String pinnedChatsKey = 'pinned_chats';
  static const String archivedChatsKey = 'archived_chats';
  static const String chatTagsKey = 'chat_tags';
  static const String chatGptReasoningLevelKey = 'chatgpt_reasoning_level';

  /// Chat id to the MCP servers switched off in that chat.
  static const String chatConnectorsOffKey = 'chat_connectors_off';
  static const String messageTemplatesKey = 'message_templates';
  static const String chatDraftsKey = 'chat_drafts';
  static const String starredMessagesKey = 'starred_messages';
  static const String profileNameKey = 'profile_name';
  static const String profileBioKey = 'profile_bio';
  static const String profileAvatarColorKey = 'profile_avatar_color';
  static const String profileAvatarImageKey = 'profile_avatar_image';
  static const String profileAvatarSvgKey = 'profile_avatar_svg';
  static const String profileInkfolkConfigKey = 'profile_inkfolk_config';

  // Model Settings
  static const String modelSettingsPrefixKey = 'model_settings_';
  static const String localContextLengthKey = 'local_context_length_v1';
  static const String localKvCacheTypeKey = 'local_kv_cache_type_v1';
  static const String localComputeDeviceKey = 'local_compute_device_v1';
  static const String performancePresetKey = 'performance_preset_v1';
  static const String liteSuggestionDismissedKey =
      'lite_preset_suggestion_dismissed_v1';
  static const String mcpToolServersKey = 'mcp_tool_servers_v1';
  static const String neuralTtsModelIdKey = 'neural_tts_model_id_v1';
  static const String neuralTtsVoiceKey = 'neural_tts_voice_v1';
  static const String voiceAutoReadKey = 'voice_auto_read_v1';
  static const String voiceSelectionKey = 'voice_selection_v1';
  static const String voiceSpeedKey = 'voice_speed_v1';
  static const String remoteUsageLedgerKey = 'remote_usage_ledger_v1';
  static const String toolRouterModelIdKey = 'tool_router_model_id_v1';

  // Tavily API Key
  static const String tavilyApiKeyKey = 'tavily_api_key';

  // Network & Privacy Control Keys
  static const String autoUpdateCheckKey = 'auto_update_check';
  static const String onlineModelBrowsingKey = 'online_model_browsing';
  static const String strictOfflineModeKey = 'strict_offline_mode';
  static const String tavilySearchEnabledKey = 'tavily_search_enabled';
  static const String githubSkillsEnabledKey = 'github_skills_enabled';
  static const String mlKitAllowedKey = 'mlkit_allowed';
  static const String autoMemoryExtractionKey = 'auto_memory_extraction';
  static const String networkAuditLogKey = 'network_audit_log_v1';
  static const String chatDiagnosticsKey = 'chat_diagnostics_v1';
  static const String localMemoryRecordsKey = 'local_memory_records_v2';
  static const String rollingSummaryPrefixKey =
      'rolling_conversation_summary_v1_';
  static const String modelManifestRegistryKey = 'model_manifest_registry_v1';
  static const String localNotesKey = 'local_notes_v1';
  static const String ragRetrievalModeKey = 'rag_retrieval_mode_v1';
  static const String ragEmbeddingModelKey = 'rag_embedding_model_v1';
  static const String ragQueryRewriteEnabledKey =
      'rag_query_rewrite_enabled_v1';
  static const String ragHydeEnabledKey = 'rag_hyde_enabled_v1';
  static const String ragRerankingEnabledKey = 'rag_reranking_enabled_v1';
  static const String ragConnectionsEnabledKey = 'rag_connections_enabled_v1';
  static const String ragSourceFilterKey = 'rag_source_filter_v1';
  static const String speechModelKey = 'speech_model_id';
  static const String audioLanguageKey = 'audio_language_v1';

  // New Appearance Keys
  static const String chatPaddingKey = 'chat_padding';
  static const String showAvatarsKey = 'show_avatars';
  static const String animatedIconsKey = 'animated_icons';
  static const String asciiAnimationsKey = 'ascii_animations';
  static const String bubbleElevationKey =
      'bubble_elevation'; // Use boolean or double?
  static const String msgOpacityKey = 'msg_opacity';
  static const String customBgColorKey = 'custom_bg_color'; // Optional

  // How reasoning and tool use are shown in chat: auto, simple or detailed.
  static const String traceStyleKey = 'trace_style_v1';

  // Tools, Local App Connectors & Telemetry
  static const String runtimeContextEnabledKey = 'runtime_context_enabled_v1';
  static const String onDemandToolsEnabledKey = 'on_demand_tools_enabled_v1';
  static const String toolConfigKey = 'tool_config_v2';
  static const String appConnectorCapsKey = 'app_connector_caps_v1';

  // Prompt Enhancer
  static const String promptEnhancerModelKey = 'prompt_enhancer_model';

  // Versioned "What's New" Spotlight Tour
  static const String lastSeenTourVersionKey = 'last_seen_tour_version_v1';

  // Code Mode & Multi-Shell Local Bridge
  static const String codeDevicesKey = 'code_bridge_devices_v1';
  static const String codeSessionsKey = 'code_sessions_v1';
  static const String activeCodeDeviceIdKey = 'code_active_device_id_v1';
  static const String defaultCodePermissionModeKey =
      'code_default_permission_mode_v1';

  /// Followed by the device ID. Read from the device again, so not backed up.
  static const String codeUsagePrefixKey = 'code_usage_v1_';
  static const String cloudAgentConsentsKey = 'cloud_agent_consents_v1';
  static const String cloudAgentCatalogCacheKey =
      'cloud_agent_catalog_cache_v1';
  static const String cloudAgentDefaultsKey = 'cloud_agent_defaults_v1';
  static const String selectedReasoningLevelKey = 'selected_reasoning_level_v1';

  // Sign in with ChatGPT (open-source local apps)
  static const String chatGptHostIdKey = 'chatgpt_siwc_host_id_v1';
  static const String chatGptEnabledKey = 'chatgpt_siwc_enabled_v1';
  static const String chatGptAccountMetaKey = 'chatgpt_siwc_account_meta_v1';

  // Fixed System Prompt for Enhancer
  static const String promptEnhancerSystemPrompt =
      '''You are an expert prompt engineer. Improve the user's prompt while preserving its intent. Make requirements specific, structured, and testable; add only context that is clearly implied; use delimiters such as headings where useful; and request concise verification rationale when appropriate without asking for hidden chain-of-thought. Output only the enhanced prompt, with no introduction or commentary.''';

  // Security Limits
  static const int maxInputLength = 50000;
  static const Duration apiConnectionTimeout = Duration(seconds: 120);
  static const Duration apiGenerationTimeout = Duration(seconds: 180);
  static const int maxTextFileAttachmentBytes = 200 * 1024;
}
