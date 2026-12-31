// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Blorple';

  @override
  String get enableTools => 'Herramientas de Agente Nativas';

  @override
  String get enableRag => 'Base de Conocimiento (RAG)';

  @override
  String get temperature => 'Temperatura';

  @override
  String get topP => 'Top P';

  @override
  String get systemPrompt => 'Fórmula del Sistema';

  @override
  String get cancel => 'Cancelar';

  @override
  String get deleteMessage => 'Eliminar Mensaje';

  @override
  String get clearChat => 'Limpiar Conversación';

  @override
  String get settings => 'Ajustes';

  @override
  String get benchmarks => 'Rendimiento';

  @override
  String get history => 'Historial';

  @override
  String get chat => 'Chat';

  @override
  String get language => 'Idioma';

  @override
  String get languageSystemDefault => 'Idioma del dispositivo';

  @override
  String get languageUnreviewed => 'Traducción aún no revisada';

  @override
  String get languageCoverageNote =>
      'Por ahora solo una parte de la app está traducida. Lo que no tiene traducción se muestra en inglés.';

  @override
  String get modelSetupTitle => 'Consigue tu primer modelo';

  @override
  String get chatInputAttachImageTitle => 'Adjuntar imagen';

  @override
  String get chatInputCamera => 'Cámara';

  @override
  String get chatInputGallery => 'Galería';

  @override
  String get chatInputFileTooLarge =>
      'Archivo demasiado grande. Límite de 200KB.';

  @override
  String chatInputMessageTooLong(int maxLength) {
    return 'Mensaje demasiado largo. Limita el texto a $maxLength caracteres.';
  }

  @override
  String get chatInputNoImageCapability =>
      'El modelo seleccionado no tiene capacidad de entrada de imágenes verificada.';

  @override
  String get chatInputOllamaNotConnectedTitle => 'Ollama no conectado';

  @override
  String get chatInputOllamaNotConnectedBody =>
      'Asegúrate de que Ollama esté en ejecución y conectado. Revisa la configuración e inténtalo de nuevo.';

  @override
  String get chatInputSetupGuide => 'Guía de configuración';

  @override
  String get chatInputCannotEnhance =>
      'No se puede mejorar el mensaje: Ollama no está conectado';

  @override
  String get chatInputSelectEnhancer =>
      'Selecciona primero un modelo de mejora de prompts en Ajustes.';

  @override
  String get chatInputPromptEnhanced => '¡Prompt mejorado!';

  @override
  String get chatInputEnhancementFailed =>
      'Error al mejorar: revisa el modelo seleccionado y el entorno de ejecución';

  @override
  String get chatInputTavilyKeyTitle => 'Se requiere la clave API de Tavily';

  @override
  String get chatInputTavilyKeyBody =>
      'La búsqueda web requiere una clave API de Tavily. Ve a Ajustes para configurarla.';

  @override
  String get chatInputWebSearchUnavailableTitle => 'Búsqueda web no disponible';

  @override
  String get chatInputWebSearchUnavailableBody =>
      'Todos los proveedores de búsqueda web están desactivados. Abre Ajustes › Búsqueda web para activar uno gratuito o añadir una clave.';

  @override
  String get chatInputAddImage => 'Añadir imagen';

  @override
  String get chatInputChooseImageSource =>
      'Elige una imagen de la cámara o la galería';

  @override
  String get chatInputNoVisionSupport =>
      'No disponible: el modelo seleccionado no admite visión de forma verificada';

  @override
  String get chatInputAttachTextFile => 'Adjuntar archivo de texto';

  @override
  String get chatInputUsePromptTemplate => 'Usar plantilla de prompt';

  @override
  String get chatInputEnhancePrompt => 'Mejorar prompt';

  @override
  String get chatInputSelectEnhancerHint =>
      'Selecciona primero un modelo mejorador en Ajustes';

  @override
  String get chatInputEditingMessage => 'Editando mensaje';

  @override
  String chatInputAttachedFile(String name) {
    return 'Archivo adjunto $name';
  }

  @override
  String get chatInputHintEnhancing => 'Mejorando el prompt...';

  @override
  String get chatInputHintMessage => 'Mensaje para Blorple...';

  @override
  String get chatInputSelectPersona => 'Seleccionar persona';

  @override
  String chatInputActivePersona(String name) {
    return 'Persona activa: $name';
  }

  @override
  String get chatInputMoreActions => 'Más acciones para el mensaje';

  @override
  String get chatInputAddImageTitle => 'Añadir imagen';

  @override
  String get chatInputImageNotVerified =>
      'No se ha verificado la entrada de imágenes para este modelo';

  @override
  String get chatInputAttachFile => 'Adjuntar archivo';

  @override
  String get chatInputTemplates => 'Plantillas';

  @override
  String get chatInputListening => 'Escuchando...';

  @override
  String get chatInputVoiceInput => 'Entrada de voz';

  @override
  String get chatInputWebSearchEnabled => 'Búsqueda web activada';

  @override
  String get chatInputWebSearchDisabled => 'Búsqueda web desactivada';

  @override
  String get chatInputStopGenerating => 'Detener generación';

  @override
  String get chatInputSendShortcut => 'Enviar (Ctrl/⌘ + Enter)';

  @override
  String get chatInputAiLimitationsLabel => 'Sobre las limitaciones de la IA';

  @override
  String get chatInputAiLimitationsTitle => 'Limitaciones de la IA';

  @override
  String get chatInputAiLimitationsBody =>
      'Blorple puede ejecutar modelos compatibles en tu dispositivo o usar los endpoints que configures. Los modelos pueden cometer errores o inventar datos. Verifica lo importante.';

  @override
  String get chatInputGotIt => 'Entendido';

  @override
  String get chatInputAiDisclaimer =>
      'La IA puede cometer errores. Verifica la información importante.';

  @override
  String get chatInputSelectAiPersona => 'Seleccionar persona de IA';

  @override
  String get chatInputManage => 'Gestionar';

  @override
  String get chatMenuMoreOptions => 'Más opciones';

  @override
  String get chatMenuVoice => 'Conversación por voz';

  @override
  String get chatMenuMedia => 'Multimedia en este chat';

  @override
  String get chatMenuAppSettings => 'Ajustes de la app';

  @override
  String get chatMenuUnload => 'Liberar modelo de la memoria';

  @override
  String get chatBodyScrollToBottom => 'Desplazarse al final';

  @override
  String get chatBodyNoModelReady => 'No hay ningún modelo listo';

  @override
  String get chatBodyDisconnectedBody =>
      'Descarga un modelo para el dispositivo o conecta un servidor compatible con Ollama u OpenAI.';

  @override
  String get chatBodyGetModel => 'Obtener un modelo';

  @override
  String get chatBodyConnectServer => 'Conectar un servidor';

  @override
  String get chatBodySetupGuide => 'Guía de configuración';

  @override
  String get chatBodyRemoteModel => 'Modelo remoto';

  @override
  String chatBodyGreetingNamed(String name) {
    return 'Hola $name, ¿qué tienes en mente?';
  }

  @override
  String get chatBodyGreeting => 'Hola, ¿qué tienes en mente?';

  @override
  String get chatBodyOnThisPhone => 'En este teléfono';

  @override
  String get chatBodyYourServer => 'Tu servidor';

  @override
  String get chatBodyLoadingModel => '*Cargando modelo, espera...*';

  @override
  String get historySearchHint => 'Buscar chats...';

  @override
  String historySelectedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count seleccionados',
      one: '$count seleccionado',
    );
    return '$_temp0';
  }

  @override
  String get historyTitle => 'Historial de chats';

  @override
  String get historyCancelSelection => 'Cancelar selección';

  @override
  String get historyTagSelected => 'Etiquetar chats seleccionados';

  @override
  String get historyArchiveSelected => 'Archivar chats seleccionados';

  @override
  String get historyExportSelected => 'Exportar chats seleccionados';

  @override
  String get historyDeleteSelected => 'Eliminar chats seleccionados';

  @override
  String get historySearchChats => 'Buscar chats';

  @override
  String get historyFilterChats => 'Filtrar chats';

  @override
  String get historyArchivedChats => 'Chats archivados';

  @override
  String get historyManageChats => 'Gestionar chats';

  @override
  String get historyDeselectAll => 'Deseleccionar todo';

  @override
  String get historySelectAll => 'Seleccionar todo';

  @override
  String historyModelFilter(String model) {
    return 'Modelo: $model';
  }

  @override
  String historyTagFilter(String tag) {
    return 'Etiqueta: $tag';
  }

  @override
  String historyAfterFilter(String date) {
    return 'Después de: $date';
  }

  @override
  String get historyNoResultsTitle => 'No se encontraron resultados';

  @override
  String get historyNoResultsSubtitle =>
      'Intenta ajustar la búsqueda o los filtros';

  @override
  String get historyNoChatTitle => 'No hay historial de chats';

  @override
  String get historyNoChatSubtitle => 'Inicia una conversación para empezar';

  @override
  String get historyStartNewChat => 'Iniciar nuevo chat';

  @override
  String get historyNoActiveTitle => 'No hay chats activos';

  @override
  String get historyNoActiveSubtitle => 'Todos tus chats están archivados';

  @override
  String get historyViewArchived => 'Ver archivados';

  @override
  String get historyPinned => 'Fijados';

  @override
  String get historyRecent => 'Recientes';

  @override
  String get historyNewChat => 'Nuevo chat';

  @override
  String get historyFilterTitle => 'Filtrar chats';

  @override
  String get historyDateRange => 'Rango de fechas';

  @override
  String get historyAnytime => 'Cualquier momento';

  @override
  String get historyLast7Days => 'Últimos 7 días';

  @override
  String get historyLast30Days => 'Últimos 30 días';

  @override
  String get historyModelLabel => 'Modelo';

  @override
  String get historyAllModels => 'Todos los modelos';

  @override
  String get historyTagLabel => 'Etiqueta';

  @override
  String get historyAllTags => 'Todas las etiquetas';

  @override
  String get historyApply => 'Aplicar';

  @override
  String get historyChatOptions => 'Opciones del chat';

  @override
  String get historyUnpinChat => 'Desfijar chat';

  @override
  String get historyPinChat => 'Fijar chat';

  @override
  String get historyChatUnpinned => 'Chat desfijado';

  @override
  String get historyChatPinned => 'Chat fijado';

  @override
  String get historyArchiveChat => 'Archivar chat';

  @override
  String get historyChatArchived => 'Chat archivado';

  @override
  String get historyManageTags => 'Gestionar etiquetas';

  @override
  String get historyRenameChat => 'Renombrar chat';

  @override
  String get historyDeleteChat => 'Eliminar chat';

  @override
  String get historyChatTitleLabel => 'Título del chat';

  @override
  String get historySave => 'Guardar';

  @override
  String get historyDeleteChatTitle => '¿Eliminar chat?';

  @override
  String get historyDeleteChatBody => 'Este chat se eliminará permanentemente.';

  @override
  String get historyDelete => 'Eliminar';

  @override
  String get historyChatDeleted => '¡Chat eliminado!';

  @override
  String get historyDeleteSelectedTitle => '¿Eliminar seleccionados?';

  @override
  String historyDeleteSelectedBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Eliminar $count chats? Esta acción no se puede deshacer.',
      one: '¿Eliminar $count chat? Esta acción no se puede deshacer.',
    );
    return '$_temp0';
  }

  @override
  String get historyDeleteAll => 'Eliminar todo';

  @override
  String get historyChatsDeleted => '¡Chats eliminados correctamente!';

  @override
  String get historySelectedChatsArchived => 'Chats seleccionados archivados';

  @override
  String get historyTagSelectedTitle => 'Etiquetar chats seleccionados';

  @override
  String get historyTagNameLabel => 'Nombre de la etiqueta';

  @override
  String get historySuggestions => 'Sugerencias';

  @override
  String get historyRemoveTag => 'Quitar etiqueta';

  @override
  String get historyAddTag => 'Añadir etiqueta';

  @override
  String historyTagAdded(String tag) {
    return 'Etiqueta \"$tag\" añadida a los chats';
  }

  @override
  String historyTagRemoved(String tag) {
    return 'Etiqueta \"$tag\" eliminada de los chats';
  }

  @override
  String get historyOpenChat => 'Abrir chat';

  @override
  String get onboardingWelcomeTitle => 'Bienvenido a Blorple';

  @override
  String get onboardingWelcomeBody =>
      'Un asistente que funciona primero en local, con controles de red claros.\n\nEjecuta modelos en este teléfono o conecta un servidor Ollama o compatible con OpenAI de tu elección. Las funciones opcionales en línea siguen bajo tu control.';

  @override
  String get onboardingSetupTitle => 'Configuración y chat';

  @override
  String get onboardingSetupBody =>
      'Elige un modelo verificado para el dispositivo o conecta a un servidor Ollama en un equipo de confianza. Las compilaciones para Android/Termux son experimentales y Ollama no las admite oficialmente.\n\nPersonaliza tu experiencia con distintos modelos, mensajes del sistema y temas.';

  @override
  String get onboardingPrivacyTitle => 'Privacidad y controles de conexión';

  @override
  String get onboardingPrivacyBody =>
      'Configura los permisos de red según tus estándares de privacidad. Todos los ajustes se pueden cambiar más tarde.';

  @override
  String get onboardingAutoUpdateTitle =>
      '¿Buscar actualizaciones en GitHub automáticamente?';

  @override
  String get onboardingAutoUpdateBody =>
      'Se conecta a api.github.com para buscar nuevas versiones. (Predeterminado: desactivado)';

  @override
  String get onboardingOnlineModelsTitle =>
      '¿Permitir la búsqueda opcional de modelos en línea?';

  @override
  String get onboardingOnlineModelsBody =>
      'Permite buscar en Hugging Face modelos GGUF descargables.';

  @override
  String get onboardingStrictOfflineTitle =>
      'Activar modo sin conexión estricto';

  @override
  String get onboardingStrictOfflineBody =>
      'Bloquea todas las llamadas de red que no sean loopback a nivel de aplicación.';

  @override
  String get onboardingGetStarted => 'Empezar';

  @override
  String get onboardingNext => 'Siguiente';

  @override
  String get setupTitle => 'Obtén tu primer modelo';

  @override
  String get setupIntro =>
      'Un modelo es la IA en sí. Ejecuta uno en este teléfono o conecta un servidor que controles. Puedes cambiarlo en cualquier momento.';

  @override
  String get setupNoFitMessage =>
      'Ningún modelo del catálogo se ajusta a la memoria y el almacenamiento detectados en este dispositivo. Todavía puedes usar tu propio servidor o importar un archivo GGUF.';

  @override
  String setupCatalogError(String error) {
    return 'No se pudo cargar el catálogo de modelos: $error';
  }

  @override
  String setupDownloadTitle(String name) {
    return '¿Descargar $name?';
  }

  @override
  String setupDownloadBody(int sizeMb, String license) {
    return '$sizeMb MB de Hugging Face, verificados con el tamaño publicado y SHA-256, y guardados de forma privada en este teléfono. Usa Wi-Fi si tienes una conexión con límite de datos.\n\nLicencia: $license.';
  }

  @override
  String get setupLicenseNotSupplied =>
      'no indicada en los metadatos del catálogo';

  @override
  String get setupDiscoveryOffTitle =>
      'La búsqueda de modelos está desactivada';

  @override
  String get setupDiscoveryOffBody =>
      'El modo sin conexión estricto o el interruptor de búsqueda de modelos en línea está activado, por lo que no se contactará al catálogo. Vuelve un paso para cambiarlo, importa un archivo GGUF o usa tu propio servidor más abajo.';

  @override
  String get setupFindTitle => 'Encuentra un modelo para este teléfono';

  @override
  String get setupFindBody =>
      'Blorple comprueba tu memoria y almacenamiento libres y muestra los modelos que deberían caber. Al elegir uno se descarga de Hugging Face; no se envían datos personales.';

  @override
  String get setupFindModels => 'Buscar modelos';

  @override
  String get setupCheckingDevice => 'Comprobando el dispositivo y el catálogo…';

  @override
  String get setupCouldNotLoad => 'No se pudieron cargar los modelos';

  @override
  String get setupUnknownError => 'Error desconocido.';

  @override
  String get setupTryAgain => 'Reintentar';

  @override
  String get setupHeadsUp => 'Ten en cuenta';

  @override
  String setupDownloading(String name) {
    return 'Descargando $name';
  }

  @override
  String get setupModelGeneric => 'modelo';

  @override
  String get setupProgressStarting => 'Iniciando…';

  @override
  String setupProgress(
      String phase, String percent, String downloaded, String total) {
    return '$phase · $percent% · $downloaded de $total MB';
  }

  @override
  String get setupCancelDownload => 'Cancelar descarga';

  @override
  String setupInstalled(String name) {
    return '$name está listo';
  }

  @override
  String get setupModelFallbackTitle => 'Modelo';

  @override
  String get setupInstalledBody =>
      'Está instalado y configurado como predeterminado. Pulsa Empezar para abrir el chat. La primera respuesta carga el modelo y puede tardar un momento.';

  @override
  String get setupUnknown => 'desconocido';

  @override
  String setupSizeMb(String sizeMb) {
    return '$sizeMb MB';
  }

  @override
  String setupSizeGb(String sizeGb) {
    return '$sizeGb GB';
  }

  @override
  String setupModelSubtitle(String size, String license, String badge) {
    return '$size · $license · $badge, todavía no probado en este dispositivo';
  }

  @override
  String setupDownloadModelTooltip(String name) {
    return 'Descargar $name';
  }

  @override
  String get setupOtherWays => 'Otras formas de empezar';

  @override
  String get setupOwnServerTitle =>
      'Usar mi propio servidor Ollama o compatible';

  @override
  String get setupOwnServerSubtitle =>
      'Configura la dirección en Privacidad y red';

  @override
  String get setupImportGguf => 'Importar un archivo GGUF que ya tengo';

  @override
  String get setupDecideLater => 'Decidir más tarde';

  @override
  String get setupDecideLaterSubtitle =>
      'El chat te guiará cuando necesites un modelo';

  @override
  String setupDownloadFailed(String error) {
    return 'La descarga no se completó: $error. No se instaló nada; puedes reintentarlo o elegir otro modelo.';
  }

  @override
  String get setupDownload => 'Descargar';

  @override
  String setupDeviceSummary(
      String totalRam, String freeRam, String freeStorage) {
    return 'Este dispositivo: $totalRam RAM ($freeRam libres), $freeStorage de almacenamiento libre.';
  }

  @override
  String get setupPhaseDownloading => 'Descargando';

  @override
  String get skillDetailsTitle => 'Detalles de la habilidad';

  @override
  String get skillNotFound => 'Habilidad no encontrada';

  @override
  String get skillDescription => 'Descripción';

  @override
  String get skillSource => 'Fuente';

  @override
  String get skillActive => 'Activa y en ejecución';

  @override
  String get skillDisabled => 'Desactivada / en pausa';

  @override
  String get skillInstructions => 'Instrucciones de la habilidad';

  @override
  String get cloudAgentEngineTitle => 'Motor de código';

  @override
  String get cloudAgentLeavesPhone => 'Sale de este teléfono';

  @override
  String get cloudAgentLocalTitle => 'Local (En el dispositivo)';

  @override
  String get cloudAgentBridgeUpdateTitle => 'Actualiza el puente a v1.1.0+';

  @override
  String get cloudAgentEgressFilterTitle => 'Filtro de salida (mejor esfuerzo)';

  @override
  String get cloudAgentConsentConfirm => 'Entiendo';

  @override
  String get cloudAgentKeepLocal => 'Solo local';

  @override
  String get chatGptContinueButton => 'Continuar con ChatGPT';

  @override
  String get chatGptUsingPlanBadge => 'Usando plan de ChatGPT';

  @override
  String get chatGptManageUsage => 'Administrar uso';

  @override
  String get chatGptSignOut => 'Cerrar sesión';

  @override
  String get backgroundTasksAgentCommands => 'Comandos del agente';

  @override
  String get backgroundTasksStop => 'Detener';

  @override
  String get backgroundTasksStopTurn => 'Detener turno';

  @override
  String get backgroundTasksStopTurnTitle => '¿Detener turno del agente?';

  @override
  String backgroundTasksStopTurnBody(String agent) {
    return 'Esto detiene el turno actual de $agent, no solo este comando.';
  }

  @override
  String get backgroundTasksManagedByClaude =>
      'En segundo plano (gestionado por Claude)';

  @override
  String get backgroundTasksInterrupted => 'Interrumpido';

  @override
  String get backgroundTasksUnknown => 'Estado desconocido';

  @override
  String get backgroundTasksOpenInChat => 'Abrir en el chat';

  @override
  String get backgroundTasksOutputTruncated =>
      'Mostrando los últimos 512 KiB de salida.';

  @override
  String get bridgeStartButton => 'Iniciar puente';

  @override
  String get bridgeStartCopied => 'Copiado `blorple start`';

  @override
  String get bridgeUpdateRunCommand =>
      'Actualizar puente: ejecuta `blorple update`';

  @override
  String get bridgeUpdateUseSetup =>
      'Actualizar puente: ejecuta otra vez el comando de instalación (`blorple update` no funciona en esta versión)';

  @override
  String get bridgeUpdateCopyButton => 'Copiar comando';

  @override
  String get bridgeUpdateCopied => 'Comando de actualización copiado';

  @override
  String get bridgeCommandsDocTitle => 'Comandos del puente (blorple)';

  @override
  String get liteModeTitle => 'Modo ligero';

  @override
  String get liteSuggestionTitle => 'Probar el modo ligero';

  @override
  String get liteSuggestionTurnOn => 'Activar';

  @override
  String get liteSuggestionDismiss => 'Ahora no';

  @override
  String liteOfferSmallestModel(String model) {
    return 'No hay ningún modelo local instalado. ¿Obtener $model?';
  }

  @override
  String get liteOfferDownloadAction => 'Obtener';

  @override
  String get handoffSnapshotTitle => 'Resumen';

  @override
  String get handoffGoal => 'Objetivo';

  @override
  String get handoffConstraints => 'Restricciones';

  @override
  String get handoffDecisions => 'Decisiones';

  @override
  String get handoffProgress => 'Progreso';

  @override
  String get handoffOpenQuestions => 'Preguntas abiertas';

  @override
  String get handoffSave => 'Guardar';

  @override
  String get loadToolsWhenNeededTitle =>
      'Cargar herramientas cuando se necesiten';

  @override
  String get mcpToolPinnedBadge => 'Fijada';

  @override
  String contextToolTokensSaved(String tokens) {
    return '$tokens tokens de herramientas ahorrados';
  }

  @override
  String get projectsTitle => 'Proyectos';

  @override
  String get projectNew => 'Nuevo proyecto';

  @override
  String get projectEdit => 'Editar proyecto';

  @override
  String get projectDelete => 'Eliminar proyecto';

  @override
  String get projectDeleteTitle => '¿Eliminar proyecto?';

  @override
  String get projectDeleteChats => 'Eliminar chats';

  @override
  String get projectDeleteFiles => 'Eliminar archivos';

  @override
  String get projectTabChats => 'Chats';

  @override
  String get projectTabFiles => 'Archivos';

  @override
  String get projectTabMemory => 'Memoria';

  @override
  String get projectNewChat => 'Nuevo chat en proyecto';

  @override
  String get projectMoveChat => 'Mover a proyecto';

  @override
  String get projectNoneOption => 'Sin proyecto';

  @override
  String get projectNameLabel => 'Nombre del proyecto';

  @override
  String get projectPersonaLabel => 'Persona';

  @override
  String get projectModelLabel => 'Modelo predeterminado';

  @override
  String get projectNoDefault => 'Predeterminado';

  @override
  String get projectRerollAvatar => 'Cambiar avatar';

  @override
  String get projectAddFile => 'Añadir archivo';

  @override
  String get projectAssignExistingFile => 'Vincular archivo';

  @override
  String get projectRemoveFromProject => 'Quitar del proyecto';

  @override
  String get projectNoChats => 'Aún no hay chats';

  @override
  String get projectNoFiles => 'Aún no hay archivos';

  @override
  String get projectMemoryHint => 'Memoria del proyecto…';

  @override
  String get projectSave => 'Guardar';

  @override
  String get projectCreate => 'Crear';

  @override
  String get automationsTitle => 'Automatizaciones';

  @override
  String get automationNew => 'Nueva automatización';

  @override
  String get automationEdit => 'Editar automatización';

  @override
  String get automationDelete => 'Eliminar automatización';

  @override
  String get automationDeleteTitle => '¿Eliminar automatización?';

  @override
  String get automationEmpty => 'Aún no hay automatizaciones';

  @override
  String get automationNameLabel => 'Nombre';

  @override
  String get automationSourceLabel => 'Fuente';

  @override
  String get automationSourceUrl => 'URL';

  @override
  String get automationSourceRss => 'Feed';

  @override
  String get automationSourceProjectFiles => 'Archivos de proyecto';

  @override
  String get automationSourceNotes => 'Notas';

  @override
  String get automationUrlLabel => 'URL';

  @override
  String get automationAllNotes => 'Todas las notas';

  @override
  String get automationNoteLabel => 'Nota';

  @override
  String get automationPromptLabel => 'Instrucción';

  @override
  String get automationScheduleLabel => 'Horario';

  @override
  String get automationScheduleHourly => '1h';

  @override
  String get automationScheduleSixHours => '6h';

  @override
  String get automationScheduleDaily => 'Diario';

  @override
  String get automationWifiOnly => 'Solo con Wi-Fi';

  @override
  String get automationAutoRun => 'Ejecutar al abrir';

  @override
  String get automationCheckNow => 'Comprobar';

  @override
  String get automationRunNow => 'Ejecutar';

  @override
  String get automationOpenChat => 'Abrir chat';

  @override
  String get automationHistory => 'Historial';

  @override
  String get automationNoHistory => 'Sin comprobaciones';

  @override
  String automationStatusQueued(int count) {
    return '$count en cola';
  }

  @override
  String get automationStatusUnchanged => 'Sin cambios';

  @override
  String get automationStatusBlocked => 'Sin conexión';

  @override
  String get automationStatusError => 'Error';

  @override
  String get automationStatusDone => 'Listo';

  @override
  String get errorLogTitle => 'Registro de errores';

  @override
  String get errorLogExport => 'Exportar registro';

  @override
  String get errorLogClearTooltip => 'Borrar registro';

  @override
  String get errorLogClearTitle => '¿Borrar el registro de errores?';

  @override
  String get errorLogClearDescription =>
      'Se eliminarán todas las entradas de diagnóstico guardadas.';

  @override
  String get errorLogClear => 'Borrar';

  @override
  String get errorLogCleared => 'Registro de errores borrado';

  @override
  String get errorLogSeverity => 'Gravedad';

  @override
  String get errorLogCategory => 'Categoría';

  @override
  String get errorLogAllSeverities => 'Todos';

  @override
  String get errorLogAllCategories => 'Todas';

  @override
  String get errorLogEmpty => 'No hay errores registrados';

  @override
  String get errorLogEmptyHint =>
      'Si algo requiere tu atención, aquí verás la información de diagnóstico.';

  @override
  String get errorLogAll => 'Todo';

  @override
  String get errorLogTime => 'Hora';

  @override
  String get errorLogDetails => 'Detalles';

  @override
  String get errorLogSuggestedFix => 'Solución sugerida';

  @override
  String get errorLogStackTrace => 'Traza de la pila';

  @override
  String get errorLogClose => 'Cerrar';

  @override
  String get errorLogInfo => 'Información';

  @override
  String get errorLogWarning => 'Advertencia';

  @override
  String get errorLogError => 'Error';

  @override
  String get errorLogCritical => 'Crítico';

  @override
  String get errorLogConnection => 'Conexión';

  @override
  String get errorLogModelLoading => 'Carga del modelo';

  @override
  String get errorLogInference => 'Inferencia';

  @override
  String get errorLogStorage => 'Almacenamiento';

  @override
  String get errorLogNetwork => 'Red';

  @override
  String get errorLogPermission => 'Permiso';

  @override
  String get reportBugTitle => 'Informar de un error';

  @override
  String get reportBugPrompt => '¿Qué ha pasado?';

  @override
  String get reportBugOpenGithub => 'Abrir incidencia en GitHub';

  @override
  String get reportBugShareLog => 'Compartir con el registro de errores';

  @override
  String get cloudTitle => 'Copia en Supabase';

  @override
  String get cloudQuestion => '¿Tienes un proyecto de Supabase?';

  @override
  String get cloudYesConnect => 'Sí, conectarlo';

  @override
  String get cloudCreateProject => 'Crear un proyecto gratis';

  @override
  String get cloudAutomatic => 'Automático';

  @override
  String get cloudByHand => 'A mano';

  @override
  String get cloudProjectUrl => 'URL del proyecto';

  @override
  String get cloudPublishableKey => 'Clave publicable';

  @override
  String get cloudCopySql => 'Copiar el SQL';

  @override
  String get cloudSqlCopied => 'SQL copiado';

  @override
  String get cloudOpenSqlEditor => 'Abrir el editor SQL';

  @override
  String get cloudAccessToken => 'Token de acceso';

  @override
  String get cloudTokenNote =>
      'Se usa una vez para configurar. Nunca se guarda.';

  @override
  String get cloudCreateToken => 'Crear un token';

  @override
  String get cloudSkipConfirmation => 'Omitir la confirmación por correo';

  @override
  String get cloudConnect => 'Conectar';

  @override
  String get cloudLogIn => 'Iniciar sesión';

  @override
  String get cloudSignUp => 'Registrarse';

  @override
  String get cloudEmail => 'Correo';

  @override
  String get cloudPassword => 'Contraseña';

  @override
  String get cloudOtherProject => 'Usar otro proyecto';

  @override
  String get cloudChecking => 'Buscando cambios';

  @override
  String cloudRestoring(String what) {
    return 'Restaurando: $what';
  }

  @override
  String cloudBackingUp(String what) {
    return 'Guardando: $what';
  }

  @override
  String get cloudStopped => 'Detenida';

  @override
  String get cloudStoppedNotice =>
      'Tu copia de seguridad en Supabase se ha detenido.';

  @override
  String get cloudStoppedOpen => 'Abrir';

  @override
  String get cloudNotYet => 'Aún sin copia';

  @override
  String cloudBackedUp(String when) {
    return 'Copia del $when';
  }

  @override
  String get cloudBringBack => 'Recuperarlos';

  @override
  String get cloudDeleteToo => 'Eliminarlos también de la copia';

  @override
  String cloudFilesTooLarge(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count archivos son demasiado grandes para la copia',
      one: '1 archivo es demasiado grande para la copia',
    );
    return '$_temp0';
  }

  @override
  String get cloudContinue => 'Continuar';

  @override
  String get cloudBackUpNow => 'Hacer copia ahora';

  @override
  String get cloudAutomaticBackup => 'Copia automática';

  @override
  String get cloudUnlockKeys => 'Desbloquear claves API guardadas';

  @override
  String get cloudViewData => 'Ver tus datos en Supabase';

  @override
  String get cloudSignOut => 'Cerrar sesión';

  @override
  String get cloudSignOutMessage =>
      'Tus chats se quedan en este teléfono. El proyecto de Supabase queda guardado, así que solo necesitarás tu contraseña para volver a entrar.';

  @override
  String get cloudDisconnect => 'Desconectar proyecto';

  @override
  String get cloudDisconnectMessage =>
      'Este teléfono olvida el proyecto. Tu copia y todo lo que hay en el teléfono se conservan.';

  @override
  String get cloudCancel => 'Cancelar';

  @override
  String get cloudDelete => 'Eliminar';

  @override
  String cloudMassDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '¿Eliminar $count elementos de la copia?',
      one: '¿Eliminar 1 elemento de la copia?',
    );
    return '$_temp0';
  }

  @override
  String get cloudMassDeleteMessage =>
      'Ya no están en este teléfono. Después de esto no se podrán recuperar.';

  @override
  String get cloudOtherAccountTitle => 'Otra cuenta';

  @override
  String get cloudOtherAccountMessage =>
      'Este teléfono tenía su copia en otra cuenta. Continúa para añadir todo lo de este teléfono a la cuenta que acabas de usar.';

  @override
  String get cloudUnlock => 'Desbloquear';

  @override
  String get cloudOldPassword => 'Contraseña anterior';

  @override
  String get cloudReplaceKeys => 'Empezar con claves nuevas';

  @override
  String get cloudReplaceKeysMessage =>
      'Se eliminan las claves API guardadas con la contraseña anterior. Las de este teléfono se guardan de nuevo.';

  @override
  String get cloudStepChats => 'Chats';

  @override
  String get cloudStepCode => 'Sesiones de Code';

  @override
  String get cloudStepDocuments => 'Documentos';

  @override
  String get cloudStepFiles => 'Archivos';

  @override
  String get cloudStepSettings => 'Ajustes';

  @override
  String get cloudStepOther => 'Todo lo demás';

  @override
  String get cloudErrorUrl =>
      'Esa no es la dirección de un proyecto de Supabase.';

  @override
  String get cloudErrorKey =>
      'Esa clave no es de este proyecto. Usa la clave publicable.';

  @override
  String get cloudErrorSecretKey =>
      'Esa es una clave secreta. Da acceso total a tu proyecto, así que Blorple no la acepta. Usa la clave publicable.';

  @override
  String get cloudErrorUnreachable =>
      'Tu proyecto de Supabase no respondió. Revisa tu conexión.';

  @override
  String get cloudErrorBlocked =>
      'El modo sin conexión estricto lo está bloqueando. Desactívalo en Privacidad y red.';

  @override
  String get cloudErrorPaused =>
      'Tu proyecto de Supabase está en pausa. Ábrelo en el panel de Supabase para reactivarlo.';

  @override
  String get cloudErrorSetup =>
      'Faltan las tablas de Blorple. Ejecuta el SQL en tu proyecto e inténtalo de nuevo.';

  @override
  String get cloudErrorUpdate =>
      'Esta copia se hizo con una versión más nueva. Actualiza Blorple.';

  @override
  String get cloudErrorToken =>
      'Supabase rechazó ese token. Necesita acceso a la base de datos, la autenticación y las claves API de este proyecto.';

  @override
  String get cloudErrorPassword => 'Correo o contraseña incorrectos.';

  @override
  String get cloudErrorEmailTaken =>
      'Este correo ya tiene una cuenta. Inicia sesión.';

  @override
  String get cloudErrorEmail => 'Revisa la dirección de correo.';

  @override
  String get cloudErrorConfirm =>
      'Confirma primero tu correo y luego inicia sesión. Para omitirlo, desactiva “Confirm email” en los ajustes de autenticación del proyecto.';

  @override
  String get cloudErrorWeak => 'Elige una contraseña más larga.';

  @override
  String get cloudErrorSignups =>
      'Los registros están desactivados en los ajustes de autenticación del proyecto.';

  @override
  String get cloudErrorSession => 'Vuelve a iniciar sesión.';

  @override
  String get cloudErrorFull => 'Tu proyecto de Supabase no tiene más espacio.';

  @override
  String get cloudErrorRate =>
      'Supabase está ocupado. Blorple lo intentará de nuevo en breve.';

  @override
  String get cloudErrorVault =>
      'Estas claves se bloquearon con una contraseña anterior.';

  @override
  String get cloudErrorMassDelete =>
      'Muchos elementos ya no están en este teléfono. Aún no se ha eliminado nada de la copia.';

  @override
  String get cloudErrorServer =>
      'Algo falló en tu proyecto de Supabase. Los detalles están en el registro de errores y en Supabase.';

  @override
  String get showPassword => 'Mostrar';

  @override
  String get hidePassword => 'Ocultar';

  @override
  String get connectorsSheetTitle => 'Conectores';

  @override
  String get connectorsAdd => 'Añadir';

  @override
  String get connectorsOffline =>
      'El modo sin conexión estricto está activado.';

  @override
  String get connectorOther => 'Otro servidor MCP';

  @override
  String get connectorSignIn => 'Iniciar sesión';

  @override
  String get connectorSignOut => 'Cerrar sesión';

  @override
  String get connectorConnect => 'Conectar';

  @override
  String get connectorDismiss => 'Descartar';

  @override
  String get connectorGetToken => 'Obtener un token';

  @override
  String get connectorReads => 'Leer sin preguntar';

  @override
  String connectorNeedsSignIn(String name) {
    return '$name necesita que inicies sesión';
  }

  @override
  String connectorNotConnected(String name) {
    return '$name no está conectado';
  }

  @override
  String connectorToolCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count herramientas',
      one: '1 herramienta',
    );
    return '$_temp0';
  }

  @override
  String get connectorsConnectService => 'Conectar un servicio';

  @override
  String get connectorFolders => 'Carpetas del teléfono';

  @override
  String get connectorFolderAdd => 'Carpeta del teléfono';

  @override
  String get connectorFolderRemove => 'Quitar carpeta';

  @override
  String get connectorFolderMissing => 'No encontrada';

  @override
  String get mcpProgramTitle => 'Programa en tu dispositivo';

  @override
  String get mcpProgramCommand => 'Comando o configuración JSON';

  @override
  String get mcpProgramName => 'Nombre';

  @override
  String get mcpProgramVariables => 'Variables';

  @override
  String get mcpProgramDevice => 'Dispositivo';

  @override
  String get mcpProgramReview => 'Revisar';

  @override
  String get mcpProgramRemove => 'Quitar';

  @override
  String get mcpProgramBack => 'Atrás';

  @override
  String get mcpProgramRun => 'Aprobar y ejecutar';

  @override
  String get mcpProgramStarting => 'Iniciando…';

  @override
  String get mcpProgramDone => 'Listo';

  @override
  String get mcpProgramPair => 'Conectar un dispositivo';

  @override
  String get mcpProgramNeedsDevice =>
      'Necesita Termux o un ordenador conectado en Code.';

  @override
  String mcpProgramRunTitle(String device) {
    return '¿Ejecutar esto en $device?';
  }

  @override
  String mcpProgramWarning(String device) {
    return 'Puede leer archivos y conectarse a Internet con tu usuario en $device. Ejecuta solo programas de confianza.';
  }

  @override
  String get usageTitle => 'Uso';

  @override
  String get usageRefresh => 'Actualizar uso';

  @override
  String get usageLimitsTab => 'Límites';

  @override
  String get usageModelsTab => 'Por modelo';

  @override
  String get usageNoDevice => 'Ningún dispositivo conectado';

  @override
  String get usageConnectDevice => 'Conectar dispositivo';

  @override
  String get usageNoAgents => 'No hay agentes de código en este dispositivo';

  @override
  String get usageNoTokens => 'No se usaron tokens en este periodo';

  @override
  String get usageToday => 'Hoy';

  @override
  String usageDays(int count) {
    return '$count días';
  }

  @override
  String usageHours(int count) {
    return '$count horas';
  }

  @override
  String get usageDaily => 'Diario';

  @override
  String get usageWeekly => 'Semanal';

  @override
  String get usageMonthly => 'Mensual';

  @override
  String get usageLimit => 'Límite';

  @override
  String usageLeft(int percent) {
    return 'Queda $percent%';
  }

  @override
  String usageResetsIn(String time) {
    return 'Se restablece en $time';
  }

  @override
  String get usageHasReset => 'Ya se restableció. Actualiza para comprobarlo.';

  @override
  String usageChecked(String time) {
    return 'Comprobado $time';
  }

  @override
  String get usageJustNow => 'ahora mismo';

  @override
  String usageAgo(String time) {
    return 'hace $time';
  }

  @override
  String usageSpanDaysHours(int days, int hours) {
    return '$days d $hours h';
  }

  @override
  String usageSpanDays(int days) {
    return '$days d';
  }

  @override
  String usageSpanHoursMinutes(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String usageSpanHours(int hours) {
    return '$hours h';
  }

  @override
  String usageSpanMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String usageTokens(String count) {
    return '$count tokens';
  }

  @override
  String usageInput(String count) {
    return '$count entrada';
  }

  @override
  String usageOutput(String count) {
    return '$count salida';
  }

  @override
  String usageCached(String count) {
    return '$count en caché';
  }

  @override
  String get usageNoPlan => 'Este inicio de sesión no tiene límites de plan';

  @override
  String get usageNotReported => 'No informa de sus límites';

  @override
  String get usageSignIn => 'Inicia sesión en este agente para ver sus límites';

  @override
  String usageNoModelCounts(String name) {
    return '$name no informa de tokens por modelo';
  }

  @override
  String get usageStrictOffline =>
      'El modo sin conexión estricto está activado; no se comprueban los límites';

  @override
  String usageUnreachable(String name) {
    return 'No se pudo conectar con $name';
  }

  @override
  String get usageUpdateBridge => 'Actualiza el puente para ver el uso';

  @override
  String get serverAllowedDevices => 'Dispositivos permitidos';

  @override
  String get connectDeviceTitle => 'Conectar un dispositivo';

  @override
  String get connectDeviceScanHint =>
      'Escanéalo para chatear desde el navegador de otro dispositivo';

  @override
  String get connectDeviceNotEncrypted => 'El tráfico en tu red no va cifrado';

  @override
  String get connectDeviceQrLabel => 'Código QR con la dirección y la clave';

  @override
  String get connectDeviceAddress => 'Dirección';

  @override
  String get connectDeviceKey => 'Clave API';

  @override
  String get connectDeviceVariables => 'Variables';

  @override
  String get connectDeviceCopySettings => 'Copiar ajustes';

  @override
  String get connectDeviceCopied => 'Copiado';

  @override
  String get connectDeviceRecent => 'Dispositivos recientes';

  @override
  String get connectDeviceBlocked => 'Bloqueado';

  @override
  String get connectDeviceNoNetwork => 'Conéctate primero a una red Wi-Fi';

  @override
  String get replySettingsTitle => 'Ajustes de respuesta';

  @override
  String get replySettingsAdvanced => 'Avanzado';

  @override
  String get replySettingsReset => 'Restablecer';

  @override
  String get replySettingsMinP => 'Min-P';

  @override
  String get replySettingsTopK => 'Top-K';

  @override
  String get replySettingsRepeatPenalty => 'Penalización de repetición';

  @override
  String get replySettingsPresencePenalty => 'Penalización de presencia';

  @override
  String get replySettingsFrequencyPenalty => 'Penalización de frecuencia';

  @override
  String get replySettingsSeed => 'Semilla';

  @override
  String get replySettingsMaxTokens => 'Tokens máximos';

  @override
  String get replySettingsApply => 'Aplicar';

  @override
  String get chatTemplateLabel => 'Plantilla de chat';

  @override
  String get chatTemplateFromFile => 'Del archivo';

  @override
  String get chatTemplateChatMl => 'ChatML';

  @override
  String get chatTemplateLlama3 => 'Llama 3';

  @override
  String get chatTemplateMistral => 'Mistral';

  @override
  String get chatTemplateGemma => 'Gemma';

  @override
  String get chatTemplatePhi => 'Phi';

  @override
  String get chatTemplateAlpaca => 'Alpaca';

  @override
  String get chatTemplatePlain => 'Completado simple';

  @override
  String get chatTemplateOverrideWarning =>
      'Plantilla incorrecta, peores respuestas.';

  @override
  String get lorebooksTitle => 'Libros de lore';

  @override
  String get lorebooksEmpty => 'Aún no hay libros de lore';

  @override
  String get lorebooksCreate => 'Crear libro de lore';

  @override
  String get lorebooksImport => 'Importar libro de lore';

  @override
  String get lorebooksEdit => 'Editar libro de lore';

  @override
  String get lorebooksDelete => 'Eliminar libro de lore';

  @override
  String get lorebooksDeleteTitle => '¿Eliminar libro de lore?';

  @override
  String lorebooksDeleteMessage(String name) {
    return '¿Eliminar «$name» y todas sus entradas?';
  }

  @override
  String get lorebooksNameLabel => 'Nombre';

  @override
  String get lorebooksScanDepth => 'Profundidad de búsqueda';

  @override
  String get lorebooksBudgetPercent => 'Límite de tokens';

  @override
  String get lorebooksRecursive => 'Búsqueda recursiva';

  @override
  String lorebooksEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entradas',
      one: '1 entrada',
    );
    return '$_temp0';
  }

  @override
  String get lorebooksEntriesEmpty => 'Aún no hay entradas';

  @override
  String get lorebooksAddEntry => 'Añadir entrada';

  @override
  String get lorebooksEditEntry => 'Editar entrada';

  @override
  String get lorebooksDeleteEntryTitle => '¿Eliminar entrada?';

  @override
  String get lorebooksDeleteEntryMessage =>
      '¿Quitar esta entrada del libro de lore?';

  @override
  String get lorebooksEntryKeys => 'Claves';

  @override
  String get lorebooksEntryContent => 'Texto';

  @override
  String get lorebooksEntryConstant => 'Siempre activa';

  @override
  String get lorebooksEntryOrder => 'Orden';

  @override
  String get lorebooksEntryTitle => 'Título';

  @override
  String get lorebooksEntrySecondaryKeys => 'Claves secundarias';

  @override
  String get lorebooksEntrySelectiveLogic => 'Lógica secundaria';

  @override
  String get lorebooksEntryCaseSensitive => 'Distinguir mayúsculas';

  @override
  String get lorebooksEntryMatchWholeWords => 'Palabras completas';

  @override
  String get lorebooksLogicAndAny => 'Y CUALQUIERA';

  @override
  String get lorebooksLogicAndAll => 'Y TODAS';

  @override
  String get lorebooksLogicNotAny => 'NINGUNA';

  @override
  String get lorebooksLogicNotAll => 'NO TODAS';

  @override
  String lorebooksImported(String name) {
    return '«$name» importado';
  }

  @override
  String get lorebooksLinkedSection => 'Libros de lore vinculados';

  @override
  String get lorebooksManage => 'Gestionar libros de lore';

  @override
  String get lorebooksSave => 'Guardar';

  @override
  String get lorebooksDeleteAction => 'Eliminar';

  @override
  String get ragSearchOptionsTitle => 'Opciones de búsqueda';

  @override
  String get ragSearchSourcesLabel => 'Fuentes de búsqueda';

  @override
  String get ragSourceDocuments => 'Documentos';

  @override
  String get ragSourceMemories => 'Recuerdos';

  @override
  String get ragSourceBoth => 'Ambos';

  @override
  String get ragQueryRewriteTitle => 'Reescritura de consultas';

  @override
  String get ragHydeTitle => 'Respuesta hipotética (HyDE)';

  @override
  String get ragListwiseRerankTitle => 'Reordenación por lista';

  @override
  String get ragReindexDocuments => 'Reindexar documentos';

  @override
  String get ragReindexDocument => 'Reindexar';

  @override
  String ragReindexDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Se reindexaron $count documentos',
      one: 'Se reindexó 1 documento',
      zero: 'Todos los documentos están al día',
    );
    return '$_temp0';
  }

  @override
  String get ragNeedsReview => 'Requiere revisión';

  @override
  String get ragOcrConfidenceSection => 'Confianza OCR por página';

  @override
  String ragOcrPageConfidence(int page, int percent) {
    return 'Página $page: $percent%';
  }

  @override
  String get ragOcrConfidenceUnavailable =>
      'No se informó la confianza OCR por página.';

  @override
  String ragPagesWithoutTextCount(int count) {
    return '$count sin texto';
  }

  @override
  String get personaGreeting => 'Saludo';

  @override
  String get characterCardTooLarge => 'Esta tarjeta ocupa más de 8 MB.';

  @override
  String get characterCardNotInPicture =>
      'Esta imagen no contiene ningún personaje. Usa el PNG original, no una captura ni una copia comprimida.';

  @override
  String get characterCardNotACard =>
      'Este archivo no es una tarjeta de personaje.';

  @override
  String get characterCardNoName =>
      'Esta tarjeta no tiene nombre de personaje.';

  @override
  String ragPagesWithoutText(String pages) {
    return 'Páginas sin texto: $pages';
  }

  @override
  String get ragIndexingCancelled => 'Indexación del documento cancelada.';

  @override
  String get ragFileAdded =>
      'Archivo añadido. El chat abierto está en un proyecto. Para usar el archivo ahí, toca «Vincular archivo» en el proyecto.';

  @override
  String get ragFileAddedToProject =>
      'Archivo añadido. Los chats nuevos de este proyecto lo usan.';

  @override
  String get ragFileAddedToChat => 'Archivo añadido. El chat abierto lo usa.';

  @override
  String get ragCancelIndexing => 'Cancelar';

  @override
  String get ragEditMemoryTitle => 'Editar recuerdo';

  @override
  String get ragSaveChanges => 'Guardar';

  @override
  String get replyVersionPrevious => 'Versión anterior';

  @override
  String get replyVersionNext => 'Versión siguiente';

  @override
  String replyVersionCounter(int current, int total) {
    return 'Versión $current de $total';
  }

  @override
  String get replyRegenerate => 'Regenerar';

  @override
  String get replyDeleteVersion => 'Eliminar esta versión';

  @override
  String get replyMoreActions => 'Más acciones de respuesta';

  @override
  String get temporaryChat => 'Chat temporal';

  @override
  String get temporaryChatBadge => 'Temporal';

  @override
  String get temporaryChatTurnOff => 'Salir del chat temporal';

  @override
  String get temporaryChatEmptyHint =>
      'No se guarda en el historial ni en la memoria.';

  @override
  String get temporaryChatKeep => 'Guardar chat';

  @override
  String get temporaryChatLeaveTitle => '¿Salir del chat temporal?';

  @override
  String get temporaryChatLeaveBody =>
      'Este chat no está guardado. ¿Quieres conservarlo en el historial o eliminarlo?';

  @override
  String get temporaryChatDelete => 'Eliminar';

  @override
  String get modelFitFilterChip => 'Cabe en tu teléfono';

  @override
  String get modelFitSortOption => 'Cabe en tu teléfono';

  @override
  String get modelFitBadgeFits => 'Cabe (est.)';

  @override
  String get modelFitBadgeTight => 'Justo (est.)';

  @override
  String get modelFitBadgeTooLarge => 'Muy grande (est.)';

  @override
  String get modelFitBadgeUnknown => 'Desconocido';

  @override
  String get modelFitEstimateNote =>
      'Estimación según el tamaño del archivo y la RAM del teléfono.';

  @override
  String get storageTitle => 'Almacenamiento';

  @override
  String get storageFreeSpace => 'Espacio libre';

  @override
  String get storageFreeSpaceUnknown => 'Desconocido';

  @override
  String get storageModelsUsed => 'Modelos';

  @override
  String get storageLeftoversSection => 'Descargas parciales sobrantes';

  @override
  String get storageInstalledSection => 'Modelos instalados';

  @override
  String get storageNoModels => 'No hay modelos guardados';

  @override
  String get storageQuantUnknown => 'Cuantización desconocida';

  @override
  String get storageVerified => 'Verificado';

  @override
  String get storageHashAvailable => 'Sin comprobar';

  @override
  String get storageNoHashKnown => 'Sin hash conocido';

  @override
  String get storageChecksumMismatch => 'Suma de comprobación distinta';

  @override
  String get storageVerifyFile => 'Verificar archivo';

  @override
  String get storageVerifying => 'Verificando…';

  @override
  String get storageVerifyPassed => 'SHA-256 verificado';

  @override
  String get storageVerifyFailed =>
      'El SHA-256 no coincide: el archivo puede estar incompleto o dañado';

  @override
  String get storageVerifyNoHash =>
      'No se conoce un hash SHA-256 de confianza para este archivo';

  @override
  String storageVerifyError(String error) {
    return 'Error al verificar: $error';
  }

  @override
  String storageDeleteModelTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String storageDeleteModelBody(String size) {
    return 'Libera $size del almacenamiento del dispositivo.';
  }

  @override
  String get storageDeleteLeftoverTitle => '¿Eliminar archivo parcial?';

  @override
  String storageDeleteLeftoverBody(String name, String size) {
    return 'Elimina el archivo sobrante $name ($size).';
  }

  @override
  String get storageDeleteAllLeftovers => 'Limpiar todo';

  @override
  String get storageDeleteAllLeftoversTitle =>
      '¿Eliminar todos los archivos parciales sobrantes?';

  @override
  String storageDeleteAllLeftoversBody(int count, String size) {
    return 'Elimina $count archivos parciales sobrantes ($size).';
  }

  @override
  String get storageDeleteAction => 'Eliminar';

  @override
  String storageDeletedMessage(String name) {
    return '$name eliminado';
  }

  @override
  String get abiUnsupportedTitle => 'Modelos en el dispositivo no disponibles';

  @override
  String abiUnsupportedBody(String abi) {
    return 'Este teléfono ($abi) no incluye un motor de modelos local. Usa un proveedor remoto como Ollama o un servidor compatible con OpenAI.';
  }

  @override
  String get abiOpenProvidersAction => 'Abrir proveedores';

  @override
  String get ollamaTreatAsVisionTitle => 'Tratar como modelo de visión';

  @override
  String get ollamaVisionSetByYou => 'Configurado por ti';

  @override
  String get ollamaVisionSetByYouNotice =>
      'Visión activada por ti (no verificada por Ollama).';

  @override
  String get ollamaVisionBadge => 'Visión · Configurado por ti';

  @override
  String get ragIndexAgain => 'Indexar de nuevo';

  @override
  String ragDocumentsNeedReindex(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count documentos necesitan indexarse de nuevo',
      one: '1 documento necesita indexarse de nuevo',
    );
    return '$_temp0';
  }

  @override
  String get ragEmbedderMissingNotice =>
      'El modelo de incrustación no está instalado. Se buscará por palabras clave hasta que se descargue.';

  @override
  String ragEmbedderBrokenNotice(String error) {
    return 'El modelo de incrustación no pudo ejecutarse ($error). Se buscará por palabras clave.';
  }

  @override
  String get ragConnectionsTitle => 'Conexiones';

  @override
  String ragConnectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conexiones',
      one: '1 conexión',
    );
    return '$_temp0';
  }

  @override
  String ragConnectionsFull(int count) {
    return '$count conexiones (límite alcanzado)';
  }

  @override
  String get ragConnectionsWaiting => 'Empieza tras la próxima respuesta';

  @override
  String get ragConnectionsNeedModel =>
      'Requiere un modelo de chat en este dispositivo';

  @override
  String get voiceTitle => 'Voz';

  @override
  String get voiceReadRepliesAloud => 'Leer respuestas en voz alta';

  @override
  String get voicePickerLabel => 'Voz';

  @override
  String get voiceAutomatic => 'Automática';

  @override
  String get voiceNeedsInternet => 'Necesita internet';

  @override
  String get voiceNeuralGroup => 'Voces neuronales';

  @override
  String get voiceSpeedLabel => 'Velocidad';

  @override
  String get voiceListen => 'Escuchar';

  @override
  String get voiceStop => 'Detener';

  @override
  String get voiceReadAloudTooltip => 'Leer en voz alta';

  @override
  String get voiceStopReadingTooltip => 'Detener lectura';

  @override
  String get voiceSampleSentence =>
      'Así es como Blorple lee las respuestas en voz alta.';

  @override
  String get providerInputPriceLabel => 'Entrada, USD por 1M de tokens';

  @override
  String get providerOutputPriceLabel => 'Salida, USD por 1M de tokens';

  @override
  String get providerPriceInvalidError =>
      'Introduce un precio válido no negativo.';

  @override
  String get usageRemoteProviders => 'Proveedores remotos';

  @override
  String get usageMonthLabel => 'Mes';

  @override
  String usageTokensInOut(String input, String output) {
    return '$input entrada · $output salida';
  }

  @override
  String usageAboutCost(String amount) {
    return 'unos $amount';
  }

  @override
  String usageRepliesWithoutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count respuestas sin conteo',
      one: '1 respuesta sin conteo',
    );
    return '$_temp0';
  }

  @override
  String get usageClearAction => 'Borrar';

  @override
  String get usageClearTitle => '¿Borrar uso remoto?';

  @override
  String get usageClearBody =>
      'Elimina de este teléfono los conteos de tokens y costos registrados de proveedores remotos.';

  @override
  String get audioWorkspace => 'Espacio de audio';

  @override
  String get audioSource => 'Grabación';

  @override
  String get audioRecord => 'Grabar';

  @override
  String get audioUpload => 'Elegir un archivo';

  @override
  String get audioResume => 'Reanudar';

  @override
  String get audioPause => 'Pausar';

  @override
  String get audioPlay => 'Reproducir';

  @override
  String get audioStopSave => 'Detener y guardar';

  @override
  String get audioDiscard => 'Cancelar y eliminar';

  @override
  String get audioRename => 'Cambiar nombre';

  @override
  String get audioReplace => 'Elegir otra';

  @override
  String get transcribe => 'Transcribir';

  @override
  String get transcriptLanguage => 'Idioma hablado';

  @override
  String get transcriptLanguageAuto => 'Detectar automáticamente';

  @override
  String get transcriptModel => 'Modelo de voz';

  @override
  String get transcriptModelSetup => 'Descargar un modelo de voz';

  @override
  String transcriptModelWhy(String model) {
    return '$model convierte la voz en texto en este teléfono. La grabación nunca se sube.';
  }

  @override
  String get transcripts => 'Transcripciones';

  @override
  String get transcriptGone => 'Esta transcripción se eliminó.';

  @override
  String get transcriptReading => 'Leyendo la grabación';

  @override
  String transcriptProgress(String done, String total) {
    return '$done de $total';
  }

  @override
  String transcriptStoppedAt(String time) {
    return 'Detenida en $time';
  }

  @override
  String get transcriptContinue => 'Continuar';

  @override
  String get transcriptBusy => 'Ya se está transcribiendo otra grabación.';

  @override
  String get transcriptProblemMissing =>
      'La grabación ya no está en este teléfono. El texto se conserva.';

  @override
  String get transcriptProblemNoSound => 'Este archivo no tiene sonido.';

  @override
  String get transcriptProblemUnsupported =>
      'Este teléfono no puede leer este tipo de archivo de audio.';

  @override
  String get transcriptProblemTooLong =>
      'Las grabaciones pueden durar hasta 4 horas.';

  @override
  String get transcriptProblemBroken => 'Este archivo de audio está dañado.';

  @override
  String get transcriptProblemNoSpeech =>
      'No se encontró voz en esta grabación.';

  @override
  String get transcriptProblemNoModel =>
      'El modelo de voz no está en este teléfono.';

  @override
  String get transcriptProblemReplyRunning =>
      'Espera a que termine la respuesta del chat y continúa.';

  @override
  String get transcriptProblemLowMemory =>
      'No hay memoria libre suficiente para este modelo de voz. Cierra otras apps o elige uno más pequeño.';

  @override
  String get transcriptProblemEngine =>
      'El modelo de voz falló. Se conserva lo leído hasta ahora.';

  @override
  String get transcriptNotUnderstood => 'No se entendió';

  @override
  String get transcriptSpeakerChange => 'Cambio de voz (suposición)';

  @override
  String get transcriptGuessSpeakers => 'Suponer cambios de voz';

  @override
  String get transcriptHideSpeakers => 'Ocultar cambios de voz';

  @override
  String get transcriptSearch => 'Buscar en el texto';

  @override
  String get transcriptEdit => 'Editar texto';

  @override
  String get transcriptEditDone => 'Terminar edición';

  @override
  String get transcriptMore => 'Más';

  @override
  String get transcriptCopy => 'Copiar';

  @override
  String get transcriptCopied => 'Copiado';

  @override
  String get transcriptShare => 'Compartir';

  @override
  String get transcriptSaveFile => 'Guardar como archivo';

  @override
  String get transcriptFormatText => 'Texto';

  @override
  String get transcriptFormatSubtitles => 'Subtítulos (SRT)';

  @override
  String get transcriptAgain => 'Transcribir de nuevo';

  @override
  String get transcriptAgainMessage =>
      'El texto se escribe de nuevo y se pierden tus cambios.';

  @override
  String get transcriptDelete => 'Eliminar';

  @override
  String get transcriptDeleteMessage =>
      'El texto y la grabación se eliminan de este teléfono.';

  @override
  String get transcriptDeleteKnowledge =>
      '¿Eliminarla también de la base de conocimiento?';

  @override
  String get transcriptKeep => 'Conservar';

  @override
  String get transcriptNotes => 'Notas';

  @override
  String get transcriptNotesCreate => 'Crear notas';

  @override
  String get transcriptNotesAgain => 'Escribir las notas de nuevo';

  @override
  String get transcriptNotesActions => 'Tareas';

  @override
  String transcriptNotesPart(int part, int parts) {
    return 'Escribiendo notas, parte $part de $parts';
  }

  @override
  String get transcriptNotesFailed => 'No se pudieron escribir las notas.';

  @override
  String get transcriptNotesNoModel => 'Elige primero un modelo de chat.';

  @override
  String transcriptNotesRemote(String model) {
    return '¿Enviar el texto a $model?';
  }

  @override
  String get transcriptNotesRemoteMessage =>
      'Este modelo no se ejecuta en este teléfono. Toda la transcripción saldrá de él.';

  @override
  String get transcriptNotesSend => 'Enviar';

  @override
  String get transcriptKnowledgeAdd => 'Añadir al conocimiento';

  @override
  String get transcriptKnowledgeUpdate => 'Actualizar en el conocimiento';

  @override
  String get transcriptKnowledgeAdded => 'Añadida a la base de conocimiento';

  @override
  String get transcriptBack10 => 'Retroceder 10 segundos';

  @override
  String get transcriptForward10 => 'Avanzar 10 segundos';

  @override
  String transcriptOpenAt(String time) {
    return 'Abrir la grabación en $time';
  }

  @override
  String get transcriptSave => 'Guardar';

  @override
  String get computersTitle => 'Ordenadores';

  @override
  String get computersEmpty => 'Aún no hay ordenadores';

  @override
  String get computersEmptyHint =>
      'Ejecuta «blorple share-models» en tu ordenador y escanea su código';

  @override
  String get computersScan => 'Escanear un código';

  @override
  String get computersPaste => 'Pegar un enlace';

  @override
  String get computersFind => 'Buscar en esta red';

  @override
  String get computersStop => 'Detener';

  @override
  String get computersFound => 'En esta red';

  @override
  String get computersNoneFound => 'No se encontró ningún servidor de modelos';

  @override
  String get computersConnected => 'Conectado';

  @override
  String get computersUnreachable => 'No disponible';

  @override
  String get computersPairAgain => 'Vincular de nuevo';

  @override
  String get computersPair => 'Vincular';

  @override
  String get computersPaired => 'Vinculado';

  @override
  String get computersNoCode => 'No hay ningún código QR en esta foto';

  @override
  String get computersWrongCode => 'Este código no es de un ordenador';

  @override
  String get computersOtherCode => 'Este código es de otro ordenador';

  @override
  String get computersLink => 'Enlace';

  @override
  String computersEncrypted(String fingerprint) {
    return 'Cifrado · $fingerprint';
  }

  @override
  String get computersNotEncrypted =>
      'Sin cifrar: otras personas en esta red podrían leer tus mensajes';

  @override
  String computersModelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count modelos',
      one: '1 modelo',
      zero: 'Sin modelos',
    );
    return '$_temp0';
  }

  @override
  String get computersName => 'Nombre';

  @override
  String get computersFallback => 'Si no responde';

  @override
  String get computersFallbackNone => 'Mostrar un aviso';

  @override
  String get computersVision => 'Compatible con imágenes';

  @override
  String get computersTools => 'Compatible con herramientas';

  @override
  String get computersRemove => 'Eliminar';

  @override
  String computersRemoveTitle(String name) {
    return '¿Eliminar $name?';
  }

  @override
  String get computersRemoveBody =>
      'Se borrará su clave de este teléfono. Para volver a usarlo, vincúlalo de nuevo.';

  @override
  String computersAnsweredHere(String computer, String model) {
    return '$computer no estaba disponible. Respondió $model en este teléfono.';
  }

  @override
  String get computersConnect => 'Conectar';

  @override
  String get computersRefused =>
      'Rechazado. Obtén un código nuevo en ese ordenador.';

  @override
  String get computersRetry => 'Reintentar';

  @override
  String get settingsCopy => 'Copiar';

  @override
  String get settingsNone => 'Ninguno';

  @override
  String settingsErrorPrefix(String error) {
    return 'Error: $error';
  }

  @override
  String get settingsProvidersTitle => 'Proveedores';

  @override
  String get settingsProvidersAddTooltip => 'Añadir proveedor';

  @override
  String get settingsProvidersRefreshTooltip => 'Actualizar proveedores';

  @override
  String get settingsProvidersInvalidUrl =>
      'Introduce una URL HTTP o HTTPS válida.';

  @override
  String get settingsProvidersRemoteWarningTitle => 'Aviso de endpoint remoto';

  @override
  String settingsProvidersRemoteWarningBody(String url) {
    return 'Los mensajes y prompts del chat se enviarán a $url. Continúa solo si confías en este servidor.';
  }

  @override
  String get settingsProvidersTrustAndSave => 'Confiar y guardar';

  @override
  String settingsProvidersOllamaUpdated(String url) {
    return 'Endpoint de Ollama actualizado a $url';
  }

  @override
  String get settingsProvidersAddOpenAiCompatible =>
      'Añadir proveedor compatible con OpenAI';

  @override
  String get settingsProvidersEditProvider => 'Editar proveedor';

  @override
  String get settingsProvidersNameLabel => 'Nombre del proveedor';

  @override
  String get settingsProvidersBaseUrlLabel => 'URL base';

  @override
  String get settingsProvidersApiKeyOptional => 'Clave API (opcional)';

  @override
  String get settingsProvidersModelIdLabel => 'ID del modelo';

  @override
  String get settingsProvidersContextLengthOptional =>
      'Longitud de contexto (opcional)';

  @override
  String get settingsProvidersCustomHeadersOptional =>
      'Encabezados personalizados (JSON, opcional)';

  @override
  String get settingsProvidersStreaming => 'Streaming';

  @override
  String get settingsProvidersTestAndSave => 'Probar y guardar';

  @override
  String get settingsProvidersRequiredFieldsError =>
      'Se requieren el nombre, la URL base HTTP(S) y el ID del modelo.';

  @override
  String get settingsProvidersContextMinError =>
      'La longitud de contexto debe ser al menos 512.';

  @override
  String get settingsProvidersConfirmTransferTitle =>
      'Confirmar transferencia remota de datos';

  @override
  String settingsProvidersConfirmTransferBody(String host) {
    return 'Los prompts, archivos adjuntos y parámetros del modelo pueden enviarse a $host. Continúa solo si confías en este operador.';
  }

  @override
  String get settingsProvidersTrustAndTest => 'Confiar y probar';

  @override
  String settingsProvidersModelNotReported(String modelId) {
    return 'El endpoint no informó del modelo $modelId.';
  }

  @override
  String settingsProvidersValidationFailed(String error) {
    return 'Error al validar el proveedor: $error';
  }

  @override
  String get settingsProvidersInvalidPort =>
      'Introduce un puerto TCP válido (0-65535).';

  @override
  String get settingsProvidersExposeApiTitle =>
      '¿Exponer la API en la red local?';

  @override
  String get settingsProvidersExposeApiBody =>
      'Otros dispositivos de esta red podrán acceder a Blorple en este puerto mediante HTTP sin cifrar. Úsalo solo en una red de confianza y mantén privada tu clave API.';

  @override
  String get settingsProvidersExposeWithKey => 'Exponer con clave API';

  @override
  String settingsProvidersLocalApiStartFailed(String error) {
    return 'No se pudo iniciar el servidor API local: $error';
  }

  @override
  String settingsProvidersAgentFolderTitle(String agent) {
    return 'Carpeta de $agent';
  }

  @override
  String get settingsProvidersWorkingFolderLabel => 'Carpeta de trabajo';

  @override
  String settingsProvidersNoModelsReported(String agent) {
    return '$agent aún no ha informado de ningún modelo.';
  }

  @override
  String settingsProvidersConnectedCount(int count) {
    return 'Conectados ($count)';
  }

  @override
  String settingsProvidersNotConnectedCount(int count) {
    return 'Sin conectar ($count)';
  }

  @override
  String get settingsProvidersCodingAgents => 'Agentes de código';

  @override
  String get settingsProvidersLoadingAgents => 'Cargando agentes de código';

  @override
  String get settingsProvidersOpenAiCompatible => 'Compatible con OpenAI';

  @override
  String get settingsProvidersDeleteTooltip => 'Eliminar proveedor';

  @override
  String get settingsProvidersConnectBridge => 'Conectar puente';

  @override
  String get settingsProvidersLocalApiSection =>
      'API local compatible con OpenAI';

  @override
  String get settingsProvidersOnDevice => 'En el dispositivo';

  @override
  String get settingsProvidersNetworkHost => 'Host de red';

  @override
  String get settingsProvidersDisconnected => 'Desconectado';

  @override
  String get settingsProvidersModelStore => 'Tienda de modelos';

  @override
  String get settingsProvidersRetryConnection => 'Reintentar conexión';

  @override
  String get settingsProvidersNoOllamaModels =>
      'No se encontraron modelos de Ollama.';

  @override
  String get settingsProvidersModelSettingsTooltip => 'Ajustes del modelo';

  @override
  String get settingsProvidersDeleteModelTooltip => 'Eliminar modelo';

  @override
  String get connectedApps => 'Apps conectadas';

  @override
  String connectedAppRemove(String app) {
    return 'Quitar $app';
  }

  @override
  String get settingsProvidersLocalApiServer => 'Servidor API local';

  @override
  String get settingsProvidersPortLabel => 'Puerto';

  @override
  String get settingsProvidersLocalhostOnly => 'Solo localhost';

  @override
  String get settingsProvidersAllowedOrigins =>
      'Orígenes de navegador permitidos';

  @override
  String get settingsProvidersServerApiKey => 'Clave API del servidor';

  @override
  String get settingsProvidersApiKeyCopied => 'Clave API copiada';

  @override
  String get settingsProvidersModelAuto => 'Automático';

  @override
  String get settingsProvidersSyncModelsTooltip =>
      'Sincronizar modelos desde el backend';

  @override
  String get settingsProvidersFolderLabel => 'Carpeta';

  @override
  String get settingsProvidersReasoningEffort => 'Nivel de razonamiento';

  @override
  String get settingsProvidersBridgeOffline => 'Puente sin conexión';

  @override
  String get settingsProvidersNotInstalled => 'No instalado';

  @override
  String get settingsProvidersSetup => 'Configurar';

  @override
  String get settingsProvidersChatGptSignedIn =>
      'Sesión iniciada · Usando plan de ChatGPT';

  @override
  String settingsProvidersChatGptSignInFailed(String error) {
    return 'Error al iniciar sesión en ChatGPT: $error';
  }

  @override
  String get settingsProvidersChatGptSignedOut => 'Sesión cerrada en ChatGPT';

  @override
  String get settingsProvidersSignedIn => 'Sesión iniciada';

  @override
  String settingsProvidersReasoningLevels(String levels) {
    return 'Razonamiento: $levels';
  }

  @override
  String get settingsPromptsTemplatesTitle => 'Prompts y plantillas';

  @override
  String get settingsManageAiPersonas => 'Gestionar personas de IA';

  @override
  String get settingsManageAgentSkills => 'Gestionar habilidades de agente';

  @override
  String get settingsManageSystemPrompts => 'Gestionar prompts del sistema';

  @override
  String get settingsMessageTemplates => 'Plantillas de mensajes';

  @override
  String get settingsPromptEnhancer => 'Mejorador de prompts';

  @override
  String get settingsEnhancerModel => 'Modelo mejorador';

  @override
  String get settingsViewEnhancerPrompt => 'Ver prompt del mejorador';

  @override
  String get settingsNoVerifiedModelsAvailable =>
      'No hay modelos locales verificados, de Ollama ni remotos configurados disponibles.';

  @override
  String get settingsNoneDisabled => 'Ninguno (desactivado)';

  @override
  String get settingsEnhancerSystemPromptTitle =>
      'Prompt del sistema del mejorador';

  @override
  String get settingsEnhancerPromptIntro =>
      'Este prompt indica a la IA cómo mejorar tus prompts:';

  @override
  String get settingsEnhancerPromptNote =>
      'Este prompt está optimizado para obtener mejores resultados. La edición está desactivada para mantener una calidad constante.';

  @override
  String get settingsKnowledgeBase => 'Base de conocimiento';

  @override
  String get settingsWebSearchProviders => 'Proveedores de búsqueda web';

  @override
  String get settingsChatsDataTitle => 'Chats y datos';

  @override
  String get settingsAutoSaveChats => 'Guardar chats automáticamente';

  @override
  String get settingsExportData => 'Exportar datos';

  @override
  String get settingsImportData => 'Importar datos';

  @override
  String get settingsStarredMessages => 'Mensajes destacados';

  @override
  String get settingsMediaGallery => 'Galería multimedia';

  @override
  String get settingsTagManagement => 'Gestión de etiquetas';

  @override
  String get settingsClearAllHistory => 'Borrar todo el historial';

  @override
  String get settingsClearAllHistoryTitle => '¿Borrar todo el historial?';

  @override
  String get settingsClearAllHistoryBody =>
      'Todos los chats locales se eliminarán permanentemente. Esta acción no se puede deshacer.';

  @override
  String get settingsClearPermanently => 'Borrar permanentemente';

  @override
  String get settingsHistoryCleared => 'Historial borrado';

  @override
  String get settingsTurnOffAutoUpdatesTitle =>
      '¿Desactivar actualizaciones automáticas?';

  @override
  String get settingsTurnOffAutoUpdatesBody =>
      'Blorple dejará de detectar automáticamente nuevas actualizaciones en GitHub. Tendrás que comprobarlas manualmente.';

  @override
  String get settingsTurnOff => 'Desactivar';

  @override
  String get settingsKeepOn => 'Mantener activado';

  @override
  String settingsUpdateCheckError(String error) {
    return 'Error al buscar actualizaciones: $error';
  }

  @override
  String settingsVersion(String version) {
    return 'Versión $version';
  }

  @override
  String get settingsLatestVersion => 'Ya tienes la última versión.';

  @override
  String get settingsSystemUpdatesTitle => 'Sistema y actualizaciones';

  @override
  String get settingsInferenceBenchmark => 'Prueba de inferencia';

  @override
  String get settingsDiagnostics => 'Diagnósticos';

  @override
  String get settingsUserDisplayProfile => 'Perfil de usuario';

  @override
  String get settingsActivityHistoryLog => 'Registro de actividad';

  @override
  String get settingsUsageStatistics => 'Estadísticas de uso';

  @override
  String get settingsDebugErrorLog => 'Registro de errores de depuración';

  @override
  String get settingsUpdatesSection => 'Actualizaciones';

  @override
  String get settingsAutoCheckUpdates =>
      'Buscar actualizaciones automáticamente';

  @override
  String get settingsCheckUpdatesNow => 'Buscar actualizaciones ahora';

  @override
  String get settingsViewReleasesGithub => 'Ver versiones en GitHub';

  @override
  String get settingsBenchmarkTitle => 'Prueba de rendimiento';

  @override
  String get settingsBenchmarkShareTooltip => 'Compartir resultado';

  @override
  String get settingsBenchmarkClearHistoryTooltip => 'Borrar historial';

  @override
  String get settingsBenchmarkClearHistoryTitle =>
      '¿Borrar historial de pruebas?';

  @override
  String get settingsBenchmarkClearHistoryBody =>
      'Se eliminarán todos los registros locales de rendimiento anteriores.';

  @override
  String get settingsBenchmarkTargetModel => 'Modelo objetivo de la prueba';

  @override
  String get settingsBenchmarkNoModels =>
      'No hay modelos descargados ni conectados. Ve al catálogo para descargar un modelo o inicia Ollama para realizar una prueba.';

  @override
  String settingsBenchmarkRuntimeNote(String backend) {
    return 'Entorno: $backend. El comportamiento de red sigue el endpoint configurado y la política de modo sin conexión estricto.';
  }

  @override
  String settingsBenchmarkLoadModelsError(String error) {
    return 'Error al cargar modelos: $error';
  }

  @override
  String get settingsBenchmarkScenario => 'Escenario de prueba';

  @override
  String get settingsBenchmarkQuickTest => 'Prueba rápida';

  @override
  String get settingsBenchmarkComplexReasoning => 'Razonamiento complejo';

  @override
  String get settingsBenchmarkCustomPrompt => 'Prompt personalizado';

  @override
  String get settingsBenchmarkCustomPromptHint =>
      'Escribe un prompt de prueba personalizado...';

  @override
  String get settingsBenchmarkStartTest => 'Iniciar prueba de rendimiento';

  @override
  String get settingsBenchmarkCompare => 'Comparar CPU y GPU';

  @override
  String get settingsBenchmarkProcessorTest => 'Procesadores';

  @override
  String settingsBenchmarkProcessorDetail(
      String firstWord, String ready, String memory) {
    return 'Primera palabra $firstWord s · listo en $ready s · $memory GB';
  }

  @override
  String settingsBenchmarkRanOn(String processor) {
    return 'Se ejecutó en la $processor';
  }

  @override
  String get settingsBenchmarkWrongAnswer => 'Respuesta incorrecta';

  @override
  String get settingsBenchmarkDidNotRun => 'No se ejecutó';

  @override
  String get settingsBenchmarkSelectModelFirst =>
      'Selecciona o descarga un modelo primero.';

  @override
  String get settingsBenchmarkConnecting => 'Conectando con el modelo...';

  @override
  String get settingsBenchmarkMeasuringTtft =>
      'Ejecutando prompt de prueba (midiendo TTFT)...';

  @override
  String get settingsBenchmarkGenerating => 'Generando tokens...';

  @override
  String get settingsBenchmarkCompleted => '¡Completado!';

  @override
  String get settingsBenchmarkLiveSpeed => 'Velocidad en vivo';

  @override
  String settingsBenchmarkApproxTokens(int count) {
    return '~$count tokens';
  }

  @override
  String get settingsBenchmarkApproxLiveTokens => 'Tokens aprox. en vivo';

  @override
  String get settingsBenchmarkElapsedTime => 'Tiempo transcurrido';

  @override
  String get settingsBenchmarkLatestResults => 'Últimos resultados';

  @override
  String get settingsBenchmarkGenerationSpeed => 'Velocidad de generación';

  @override
  String get settingsBenchmarkTimeToFirstToken => 'Tiempo al primer token';

  @override
  String get settingsBenchmarkEstimatedOutput => 'Tamaño estimado de salida';

  @override
  String get settingsBenchmarkMeasuredOutput => 'Tamaño medido de salida';

  @override
  String get settingsBenchmarkTotalDuration => 'Duración total';

  @override
  String get settingsBenchmarkCopyReport => 'Copiar informe de compatibilidad';

  @override
  String get settingsBenchmarkCopyReportNote =>
      'Copia los datos de hardware y estas cifras de velocidad al portapapeles. No se incluyen prompts ni respuestas y no se sube nada; pégalo en un informe de GitHub si lo deseas.';

  @override
  String get settingsBenchmarkHistory => 'Historial de pruebas';

  @override
  String get settingsBenchmarkNoPastRuns => 'Sin ejecuciones anteriores';

  @override
  String settingsBenchmarkHistoryModel(String model, String promptType) {
    return 'Modelo: $model ($promptType)';
  }

  @override
  String settingsBenchmarkHistoryDate(String date) {
    return 'Fecha: $date';
  }

  @override
  String settingsBenchmarkHistoryBackend(String backend, String device) {
    return 'Backend: $backend · Dispositivo: $device';
  }

  @override
  String settingsBenchmarkHistoryThermal(
      String backend, String device, String thermal) {
    return 'Backend: $backend · Dispositivo: $device · Térmico: $thermal';
  }

  @override
  String get settingsBenchmarkTokenCountEstimated =>
      'El conteo de tokens es estimado.';

  @override
  String get settingsBenchmarkReportCopied =>
      'Informe copiado. No se subió nada; pégalo en un informe de compatibilidad en GitHub si quieres compartirlo.';

  @override
  String settingsBenchmarkReportFailed(String error) {
    return 'No se pudo generar el informe: $error';
  }

  @override
  String get settingsSystem => 'Sistema';

  @override
  String get settingsFormatCsv => 'CSV (Excel/Hojas de cálculo)';

  @override
  String settingsExportFailed(String error) {
    return 'Error al exportar: $error';
  }

  @override
  String get settingsTopK => 'Top K';

  @override
  String get settingsTopPHint =>
      'Controla la diversidad mediante muestreo de núcleo.';

  @override
  String get settingsActivityTitle => 'Registro de actividad';

  @override
  String get settingsActivityExportTitle => 'Exportar registros de actividad';

  @override
  String get settingsActivityFormatJson => 'JSON (datos sin procesar)';

  @override
  String get settingsActivityExportCsvSubject => 'Registros de actividad (CSV)';

  @override
  String get settingsActivityExportJsonSubject =>
      'Registros de actividad (JSON)';

  @override
  String get settingsActivityExportShareText =>
      'Registros de actividad de Blorple';

  @override
  String get settingsActivityExportTooltip => 'Exportar registros';

  @override
  String get settingsActivityClearTooltip => 'Borrar registros';

  @override
  String get settingsActivitySearchHint => 'Buscar registros...';

  @override
  String get settingsActivityFilterPrompts => 'Prompts';

  @override
  String get settingsActivityEmpty => 'Aún no hay registros de actividad';

  @override
  String get settingsActivityNoMatches =>
      'No se encontraron registros coincidentes';

  @override
  String get settingsActivityCopied =>
      'Detalles del registro copiados al portapapeles';

  @override
  String get settingsActivityYesterday => 'Ayer';

  @override
  String get settingsActivityClearTitle => '¿Borrar registro de actividad?';

  @override
  String get settingsActivityClearBody =>
      'Esto eliminará permanentemente todo tu historial de actividad. Esta acción no se puede deshacer.';

  @override
  String get settingsPromptLabTitle => 'Laboratorio de prompts';

  @override
  String settingsPromptLabTokensEstimated(int count) {
    return '$count tokens de salida estimados';
  }

  @override
  String settingsPromptLabTokensMeasured(int count) {
    return '$count tokens de salida medidos';
  }

  @override
  String get settingsPromptLabTokensUnavailable =>
      'conteo de tokens de salida no disponible';

  @override
  String settingsPromptLabRateEstimated(String rate) {
    return '$rate tokens/s (conteo estimado)';
  }

  @override
  String settingsPromptLabRate(String rate) {
    return '$rate tokens/s';
  }

  @override
  String get settingsPromptLabSpeedUnavailable =>
      'velocidad de tokens no disponible';

  @override
  String settingsPromptLabResultHeader(
      String model,
      int latencyMs,
      String tokens,
      String rate,
      String temperature,
      String topP,
      int topK,
      int maxTokens) {
    return 'Modelo: $model\nLatencia: $latencyMs ms\nMétricas: $tokens · $rate\nParámetros aplicados: temperature $temperature, top_p $topP, top_k $topK, max_tokens $maxTokens';
  }

  @override
  String settingsPromptLabFailed(String error) {
    return 'Error en el experimento: $error';
  }

  @override
  String settingsPromptLabLoadError(String error) {
    return 'No se pudieron cargar los modelos: $error';
  }

  @override
  String get settingsPromptLabNoModel => 'No hay ningún modelo ejecutable';

  @override
  String get settingsPromptLabModelHeader => 'MODELO';

  @override
  String get settingsPromptLabSelectModel => 'Seleccionar modelo';

  @override
  String get settingsPromptLabSystemPrompt => 'Prompt del sistema';

  @override
  String get settingsPromptLabUserPrompt => 'Plantilla de prompt del usuario';

  @override
  String settingsPromptLabTopicHelper(String placeholder) {
    return 'Usa $placeholder para insertar la variable de abajo.';
  }

  @override
  String get settingsPromptLabVariableValue => 'Valor de la variable';

  @override
  String get settingsPromptLabTempHint =>
      'Valores más altos aumentan la creatividad y variedad.';

  @override
  String get settingsPromptLabTopKHint =>
      'Limita la selección de tokens a los K mejores candidatos.';

  @override
  String get settingsPromptLabRunning => 'Ejecutando…';

  @override
  String get settingsPromptLabRun => 'Ejecutar experimento';

  @override
  String get settingsPromptLabOutput => 'Resultado del experimento';

  @override
  String get settingsAppearanceTitle => 'Apariencia y temas';

  @override
  String get settingsAppearanceTheme => 'Tema';

  @override
  String get settingsAppearanceUserBubbleColor =>
      'Color de burbuja del usuario';

  @override
  String get settingsAppearanceTypographyLayout => 'Tipografía y diseño';

  @override
  String get settingsAppearanceFontSize => 'Tamaño de fuente';

  @override
  String get settingsAppearanceBubbleRadius => 'Radio de burbuja';

  @override
  String get settingsAppearancePadding => 'Espaciado';

  @override
  String get settingsAppearanceBehavior => 'Comportamiento';

  @override
  String get settingsAppearanceHapticFeedback => 'Respuesta háptica';

  @override
  String get settingsAppearanceShowAvatars => 'Mostrar avatares';

  @override
  String get settingsAppearanceAnimatedIcons => 'Iconos animados';

  @override
  String get settingsAppearanceAsciiAnimations => 'Animaciones ASCII';

  @override
  String get settingsAppearancePreviewUser =>
      '¡Hola! ¿Cómo se ve el nuevo diseño?';

  @override
  String get settingsAppearancePreviewAi =>
      'Liquid Glass limpio con vista previa instantánea.';

  @override
  String settingsAppearancePresetSemantic(String name) {
    return 'Preajuste $name';
  }

  @override
  String get settingsAppearanceLight => 'Claro';

  @override
  String get settingsAppearanceDark => 'Oscuro';

  @override
  String settingsAppearanceThemeSemantic(String theme) {
    return 'Tema $theme';
  }

  @override
  String get settingsPresetOceanMist => 'Bruma oceánica';

  @override
  String get settingsPresetSageStone => 'Salvia y piedra';

  @override
  String get settingsPresetSandstone => 'Arenisca';

  @override
  String get settingsPresetArcticBlue => 'Azul ártico';

  @override
  String get settingsPresetButtercream => 'Crema';

  @override
  String get settingsPresetEucalyptus => 'Eucalipto';

  @override
  String get settingsPresetTerracotta => 'Terracota';

  @override
  String get settingsPresetWarmLinen => 'Lino cálido';

  @override
  String get settingsPresetSeafoam => 'Espuma marina';

  @override
  String get settingsPresetSoftGraphite => 'Grafito suave';

  @override
  String get settingsBadgeLan => 'LAN';

  @override
  String get settingsBadgeApp => 'App';

  @override
  String get settingsBadgeInternet => 'Internet';

  @override
  String get settingsConnectorsToolsTab => 'Herramientas';

  @override
  String get settingsConnectorsAppPermissionsTab => 'Permisos de apps';

  @override
  String get settingsToolsContextDevice => 'Contexto y dispositivo';

  @override
  String get settingsToolsProductivityKnowledge =>
      'Productividad y conocimiento';

  @override
  String get settingsToolsLocalFolderVault =>
      'Carpeta local / Bóveda de conocimiento';

  @override
  String get settingsToolsAgentsAutomation => 'Agentes y automatización';

  @override
  String get settingsToolsLinksLocalNetwork => 'Enlaces y red local';

  @override
  String get settingsToolsLocalApiLan => 'API local / Endpoints LAN';

  @override
  String get settingsToolsLoopbackBlocked =>
      'Solo loopback · bloqueado por modo sin conexión estricto';

  @override
  String get settingsToolsAlwaysOnTelemetry =>
      'Fecha, hora y telemetría siempre activas';

  @override
  String settingsToolsTelemetryPreview(
      String date, String time, String battery, String thermal) {
    return '$date · $time · $battery% batería · $thermal';
  }

  @override
  String settingsToolsScopedPersonas(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count personas',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get settingsAppPermsBanner =>
      'Blorple detecta las apps predeterminadas reales de tu teléfono. Toca cualquier app para configurar permisos de lectura y escritura, conceder permisos del sistema o desbloquear los ajustes restringidos de Android.';

  @override
  String get settingsAppPermsDefaultApp => 'App predeterminada';

  @override
  String settingsAppPermsNotFound(String appType) {
    return 'No se encontró ninguna app para $appType';
  }

  @override
  String get settingsPromptCreated => 'Prompt creado';

  @override
  String get settingsPromptUpdated => 'Prompt actualizado';

  @override
  String get settingsPromptDeleteTitle => '¿Eliminar prompt?';

  @override
  String settingsPromptDeleteBody(String title) {
    return '¿Seguro que quieres eliminar \"$title\"?';
  }

  @override
  String get settingsPromptNewTitle => 'Nuevo prompt del sistema';

  @override
  String get settingsPromptEditTitle => 'Editar prompt';

  @override
  String get settingsPromptDeleteTooltip => 'Eliminar prompt';

  @override
  String get settingsPromptDetailsHeader => 'Detalles del prompt';

  @override
  String get settingsPromptTitleHint =>
      'p. ej., Experto en Python, Escritor creativo';

  @override
  String get settingsPromptTitleRequired => 'Introduce un título';

  @override
  String get settingsPromptInstructionsHeader => 'Instrucciones';

  @override
  String get settingsPromptInstructionsSubtitle =>
      'Define la persona y las reglas para el modelo de IA.';

  @override
  String get settingsPromptContentHint => 'Eres un asistente útil que...';

  @override
  String get settingsPromptContentRequired =>
      'Introduce el contenido del prompt';

  @override
  String get settingsPrivacyTitle => 'Centro de privacidad y red';

  @override
  String get settingsPrivacyStrictOfflineActive =>
      'Modo sin conexión estricto activo';

  @override
  String get settingsPrivacyLocalFirstActive =>
      'Inferencia local primero activa';

  @override
  String get settingsPrivacyStrictOffline => 'Modo sin conexión estricto';

  @override
  String get settingsPrivacyExternalSection =>
      'Conexiones y servicios externos';

  @override
  String get settingsPrivacyAutoGithubUpdate =>
      'Comprobación automática de actualizaciones en GitHub';

  @override
  String get settingsPrivacyTurnOffUpdatesBody =>
      'Blorple dejará de detectar automáticamente nuevas versiones en GitHub. Tendrás que comprobarlas manualmente.';

  @override
  String get settingsPrivacyHfDiscovery =>
      'Descubrimiento de modelos en Hugging Face';

  @override
  String get settingsPrivacyWebSearch => 'Búsqueda web';

  @override
  String get settingsPrivacyGithubSkills =>
      'Instalación de habilidades de GitHub';

  @override
  String get settingsPrivacyBundledFonts => 'Fuentes locales incluidas';

  @override
  String get settingsPrivacyOfflineOnly => 'Solo sin conexión';

  @override
  String get settingsNetworkAuditTitle => 'Registro de auditoría de red';

  @override
  String get settingsShare => 'Compartir';

  @override
  String get settingsCopiedToClipboard => 'Copiado al portapapeles';

  @override
  String get settingsDiagnosticsCopied => 'Diagnósticos copiados';

  @override
  String get settingsDiagnosticsShareSubject => 'Diagnósticos de Blorple';

  @override
  String get settingsDiagnosticsClearTitle => '¿Borrar diagnósticos?';

  @override
  String get settingsDiagnosticsClearBody =>
      'Elimina todos los diagnósticos de turno guardados en este dispositivo.';

  @override
  String get settingsDiagnosticsCleared => 'Diagnósticos borrados';

  @override
  String get settingsDiagnosticsEmpty => 'Aún no hay diagnósticos';

  @override
  String settingsDiagnosticsTokensInOut(String input, String output) {
    return '$input entrada / $output salida';
  }

  @override
  String settingsDiagnosticsMsgCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count msgs',
      one: '1 msg',
    );
    return '$_temp0';
  }

  @override
  String get settingsDiagnosticsDropped => 'Descartados';

  @override
  String get settingsDiagnosticsCompacted => 'Compactados';

  @override
  String settingsDiagnosticsDroppedCount(int count) {
    return 'Descartados $count';
  }

  @override
  String settingsDiagnosticsCompactedCount(int count) {
    return 'Compactados $count';
  }

  @override
  String settingsDiagnosticsTemplate(String template) {
    return 'Plantilla $template';
  }

  @override
  String settingsDiagnosticsThermal(String thermal) {
    return 'Térmico $thermal';
  }

  @override
  String get settingsNotesDeleteTitle => '¿Eliminar nota?';

  @override
  String settingsNotesDeleteBody(String title) {
    return '\"$title\" se eliminará de este dispositivo.';
  }

  @override
  String get settingsNotesEmpty => 'Aún no hay notas';

  @override
  String get settingsNotesActionsTooltip => 'Acciones de la nota';

  @override
  String get settingsNotesCopied => 'Nota copiada.';

  @override
  String get settingsNotesCopyText => 'Copiar texto';

  @override
  String get settingsNotesRequiredError =>
      'La nota necesita un título y algo de texto.';

  @override
  String get settingsNotesEditTitle => 'Editar nota';

  @override
  String get settingsPromptsLibraryTitle => 'Biblioteca de prompts del sistema';

  @override
  String get settingsPromptsAddTooltip => 'Añadir nuevo prompt';

  @override
  String get settingsPromptsEmptyTitle => 'Aún no hay prompts guardados';

  @override
  String get settingsPromptsEmptyBody =>
      'Crea prompts del sistema personalizados para\nreutilizarlos en tus chats.';

  @override
  String get settingsPromptsCreateButton => 'Crear prompt';

  @override
  String get settingsStrictOfflineShort => 'Sin conexión estricto';

  @override
  String get settingsRefresh => 'Actualizar';

  @override
  String get settingsDocsTitle => 'Documentación';

  @override
  String get settingsDocsTermuxMarkdown =>
      '# Guía de configuración de Termux\n\n## Qué es Termux\nTermux ofrece una terminal de Android y un entorno de paquetes de Linux sin necesidad de root. Es una aplicación avanzada mantenida por separado; Blorple no la instala, actualiza ni controla.\n\n## Instalar desde una fuente oficial\n\n- Usa la [ficha de Termux en F-Droid](https://f-droid.org/packages/com.termux/) o las [versiones oficiales en GitHub](https://github.com/termux/termux-app/releases).\n- Sigue las notas de la versión actual en lugar de un nombre de archivo APK copiado de esta guía.\n- Instala Termux y todos sus complementos desde la misma fuente. Sus claves de firma difieren entre fuentes y las instalaciones mixtas son incompatibles.\n- Se requiere Android 7 o superior para el soporte actual de paquetes.\n\n## Configuración inicial\n\nActualiza el índice de paquetes tras la instalación:\n\n```bash\npkg update\npkg upgrade\n```\n\nSolicita acceso al almacenamiento compartido solo si lo necesitas:\n\n```bash\ntermux-setup-storage\n```\n\nEsto concede a Termux acceso al almacenamiento compartido del dispositivo; no es necesario solo para conectar Blorple a un servidor.\n\n## Comandos útiles\n\n- Instalar un paquete: `pkg install <package-name>`\n- Buscar paquetes: `pkg search <query>`\n- Actualizar paquetes instalados: `pkg upgrade`\n- Comprobar almacenamiento: `df -h`\n- Cambiar de servidor espejo si falla el repositorio: `termux-change-repo`\n\n## Límite importante\n\nLa documentación oficial de Ollama lista macOS, Windows y Linux. No documenta Android ni Termux como plataforma compatible. Por ello, cualquier compilación para Termux es comunitaria o experimental y sus comandos y compatibilidad pueden cambiar. Blorple puede conectarse a un endpoint HTTP funcional, pero no certifica compilaciones de Ollama en Termux.\n\n## Más información\n\n- [Repositorio oficial de la app Termux](https://github.com/termux/termux-app)\n- [Repositorio de paquetes de Termux](https://github.com/termux/termux-packages)\n';

  @override
  String get settingsDocsOllamaMarkdown =>
      '# Conectar con Ollama\n\n## Plataformas de host compatibles\n\nLa guía oficial de Ollama es compatible con macOS, Windows y Linux. Instálalo en un ordenador de confianza desde la [documentación oficial de Ollama](https://docs.ollama.com/quickstart), inícialo y verifica que el host muestre sus modelos instalados:\n\n```bash\nollama list\n```\n\nBlorple descubre los modelos que devuelve realmente el endpoint elegido. No fija un catálogo recomendado porque la disponibilidad, los requisitos de memoria, los formatos y las capacidades cambian.\n\n## Conectar Blorple\n\n1. Abre **Ajustes > Proveedores > Ollama**.\n2. Introduce la URL base, normalmente `http://HOST_IP:11434`.\n3. Usa la prueba de conexión antes de iniciar un chat.\n4. Actualiza los modelos y elige uno devuelto por el endpoint.\n\n`localhost` y `127.0.0.1` se refieren al propio dispositivo Android. Usa la dirección LAN privada del ordenador cuando Ollama se ejecute en otra máquina.\n\n## Permitir acceso LAN con cuidado\n\nOllama escucha en `127.0.0.1:11434` de forma predeterminada. Su FAQ oficial documenta `OLLAMA_HOST` para exposición en red. Restringe el acceso con el cortafuegos del sistema operativo y úsalo solo en una red de confianza; el endpoint HTTP sin cifrar no es una frontera de autenticación segura para Internet.\n\nBlorple envía prompts, contexto de conversación y el texto de embeddings solicitado al endpoint que configures. Estas solicitudes aparecen en la auditoría de red de la app. **El modo sin conexión estricto bloquea endpoints de Ollama que no sean loopback**, incluidos los hosts en red LAN privada.\n\n## Guía de modelos y recursos\n\n- Consulta los modelos instalados con `ollama list`; añade o elimina modelos según la documentación actual de Ollama.\n- El tamaño del modelo por sí solo no predice si funcionará bien. Importan la longitud de contexto, la cuantización, la RAM disponible, el soporte del backend y los límites térmicos.\n- Empieza con un modelo cuantizado pequeño que quepa en el host y comprueba calidad y latencia en tu propio hardware.\n- Ollama puede ofrecer funciones en la nube. Revisa sus ajustes actuales de privacidad y modo solo local si necesitas un host estrictamente local.\n\n## Solución de problemas\n\n- Confirma que Ollama está en ejecución en el host.\n- Confirma que el teléfono y el host pueden comunicarse en la red seleccionada.\n- Revisa el cortafuegos del host y la dirección de escucha.\n- No uses `localhost` para un servidor que se ejecute en otro dispositivo.\n- Revisa temporalmente el modo sin conexión estricto y la auditoría de red; no lo desactives sin entender la conexión.\n\n## Más información\n\n- [Inicio rápido de Ollama](https://docs.ollama.com/quickstart)\n- [Referencia de la API de Ollama](https://docs.ollama.com/api/introduction)\n- [Preguntas frecuentes de red de Ollama](https://docs.ollama.com/faq)\n';

  @override
  String settingsStatsLoadError(String error) {
    return 'Error al cargar estadísticas: $error';
  }

  @override
  String get settingsStatsTotalChats => 'Total de chats';

  @override
  String get settingsStatsMessages => 'Mensajes';

  @override
  String get settingsStatsThisWeek => 'Esta semana';

  @override
  String get settingsStatsNever => 'Nunca';

  @override
  String get settingsStatsLastActivity => 'Última actividad';

  @override
  String get settingsStatsLastActiveSession => 'Última sesión activa';

  @override
  String get settingsStatsModelPreference => 'Preferencia de modelos';

  @override
  String get settingsStatsNoModelUsage => 'Aún no hay datos de uso de modelos.';

  @override
  String get settingsNetworkAuditEmpty =>
      'No se han registrado conexiones externas en esta sesión.';

  @override
  String get settingsNetworkAuditPurposePaired => 'Ordenador vinculado';

  @override
  String get settingsNetworkAuditPurposeDiscovery => 'Buscando ordenadores';

  @override
  String get settingsStateOn => 'Activado';

  @override
  String get settingsStateOff => 'Desactivado';

  @override
  String get settingsStateActive => 'Activo';

  @override
  String get settingsLoadingEllipsis => 'Cargando…';

  @override
  String get settingsChange => 'Cambiar';

  @override
  String get settingsOptionalLower => 'opcional';

  @override
  String get settingsMcpServerUrlLabel => 'URL del servidor';

  @override
  String settingsWebSearchPaused(String reason) {
    return 'En pausa · $reason';
  }

  @override
  String get settingsWebSearchCoolingDown => 'en espera';

  @override
  String get settingsWebSearchKeySaved => 'Clave guardada';

  @override
  String get settingsWebSearchAddYourKey => 'Añade tu clave';

  @override
  String get settingsWebSearchServerSet => 'Servidor configurado';

  @override
  String get settingsWebSearchAddYourServer => 'Añade tu servidor';

  @override
  String get settingsWebSearchReadyKeySaved => 'Listo · clave guardada';

  @override
  String get settingsWebSearchReadyNoKey => 'Listo · sin clave';

  @override
  String get settingsWebSearchSectionTitle => 'Búsqueda web e investigación';

  @override
  String get settingsWebSearchActiveSearch => 'Búsqueda activa';

  @override
  String settingsWebSearchAutoFirst(String provider) {
    return 'Automático · $provider primero';
  }

  @override
  String get settingsWebSearchNothingSetUp => 'Nada configurado todavía';

  @override
  String get settingsWebSearchBehaviour => 'Comportamiento de búsqueda';

  @override
  String get settingsWebSearchGroupFree => 'Gratis y autoalojados';

  @override
  String get settingsWebSearchGroupAi => 'Búsqueda con IA · tu clave';

  @override
  String get settingsWebSearchGroupGoogle =>
      'Resultados de Google y respaldo · tu clave';

  @override
  String get settingsWebSearchNativeGrounding =>
      'Búsqueda web propia del modelo';

  @override
  String get settingsWebSearchGroupEnterprise => 'Empresarial · tu clave';

  @override
  String get settingsWebSearchGroupReaders => 'Lectores de páginas';

  @override
  String get settingsWebSearchGroupMcp => 'Servidores MCP';

  @override
  String get settingsWebSearchAddMcpServer => 'Añadir servidor de búsqueda MCP';

  @override
  String settingsWebSearchReadError(String error) {
    return 'No se pudieron leer los ajustes de búsqueda web: $error';
  }

  @override
  String settingsWebSearchProviderSaved(String name) {
    return '$name guardado';
  }

  @override
  String settingsWebSearchTestReaderOk(int count) {
    return 'Página de prueba leída: $count caracteres.';
  }

  @override
  String get settingsWebSearchTestNoResults =>
      'Conectado, pero no se recibieron resultados.';

  @override
  String settingsWebSearchTestResults(int count, int ms, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count resultados en $ms ms · $title',
      one: '1 resultado en $ms ms · $title',
    );
    return '$_temp0';
  }

  @override
  String get settingsWebSearchPageReader => 'Lector de páginas';

  @override
  String get settingsWebSearchUseForPages => 'Usar para leer páginas';

  @override
  String get settingsWebSearchUseForSearch => 'Usar para búsqueda web';

  @override
  String get settingsWebSearchServerAddress => 'Dirección del servidor';

  @override
  String get settingsWebSearchSearxngHelp =>
      'Si se deja vacío se usa http://localhost:8080. La salida JSON debe estar activada en los ajustes del servidor.';

  @override
  String get settingsWebSearchCrawl4aiHelp =>
      'El servidor Docker de Crawl4AI (puerto 11235 por defecto).';

  @override
  String settingsWebSearchKeySavedHint(String suffix) {
    return 'Guardada ••••$suffix · escribe para reemplazar';
  }

  @override
  String get settingsWebSearchShowKey => 'Mostrar clave';

  @override
  String get settingsWebSearchHideKey => 'Ocultar clave';

  @override
  String settingsWebSearchKeyStorageNote(String host) {
    return 'Guardada en el almacenamiento seguro de este teléfono. Solo se envía a $host.';
  }

  @override
  String get settingsWebSearchSerpZoneLabel => 'Nombre de zona SERP';

  @override
  String get settingsWebSearchProjectIdLabel => 'ID del proyecto (opcional)';

  @override
  String get settingsWebSearchTesting => 'Probando…';

  @override
  String get settingsWebSearchTest => 'Probar';

  @override
  String get settingsWebSearchUseAsActive => 'Usar como búsqueda activa';

  @override
  String get settingsWebSearchAddKeyToUse =>
      'Añade una clave para usar esta búsqueda';

  @override
  String get settingsWebSearchGetKey => 'Obtener una clave';

  @override
  String get settingsWebSearchDocs => 'Documentación';

  @override
  String get settingsWebSearchRemoveKey => 'Eliminar clave';

  @override
  String get settingsWebSearchOrderFreeOnly => 'Solo gratis';

  @override
  String get settingsWebSearchOrderKeysFirst => 'Claves primero';

  @override
  String get settingsWebSearchOrderAutoDesc =>
      'Primero tu búsqueda activa, luego tus claves, tu servidor propio y opciones gratuitas de respaldo.';

  @override
  String get settingsWebSearchOrderFreeDesc =>
      'Solo tu servidor propio y servicios sin clave. Nunca se usan claves.';

  @override
  String get settingsWebSearchOrderKeysDesc =>
      'Todos los proveedores con tu clave antes que cualquier servicio gratuito.';

  @override
  String get settingsWebSearchReadPages => 'Leer páginas de resultados';

  @override
  String get settingsWebSearchOnePage => '1 página';

  @override
  String get settingsWebSearchFreeFallbacks => 'Respaldos gratuitos';

  @override
  String get settingsWebSearchBudgetPerTurn => 'Límite de búsquedas por turno';

  @override
  String get settingsWebSearchOneCall => '1 consulta';

  @override
  String get settingsWebSearchAllowlistLabel =>
      'Lista de dominios permitidos para lectura (opcional)';

  @override
  String get settingsWebSearchAllowlistHint =>
      'wikipedia.org, docs.flutter.dev (vacío = cualquiera)';

  @override
  String get settingsWebSearchRegionLabel => 'Región (opcional)';

  @override
  String get settingsWebSearchTryIt => 'Pruébalo';

  @override
  String get settingsWebSearchTestQueryLabel => 'Búsqueda de prueba';

  @override
  String get settingsWebSearchSearching => 'Buscando…';

  @override
  String get settingsWebSearchRunTest => 'Ejecutar búsqueda de prueba';

  @override
  String get settingsWebSearchNoResults => 'Sin resultados.';

  @override
  String settingsWebSearchTestAnswered(int count, String provider) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Respondido por $provider con $count resultados.',
      one: 'Respondido por $provider con 1 resultado.',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpFound(int count, String tool) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Conectado · $count herramientas · \"$tool\" encontrada.',
      one: 'Conectado · 1 herramienta · \"$tool\" encontrada.',
    );
    return '$_temp0';
  }

  @override
  String settingsWebSearchMcpMissing(String tool, String tools) {
    return 'Conectado, pero no ofrece \"$tool\". Herramientas: $tools';
  }

  @override
  String get settingsWebSearchAddMcpTitle => 'Añadir servidor MCP';

  @override
  String get settingsWebSearchMcpServer => 'Servidor MCP';

  @override
  String get settingsWebSearchToolNameLabel =>
      'Nombre de la herramienta de búsqueda';

  @override
  String get settingsWebSearchAccessTokenLabel => 'Token de acceso (opcional)';

  @override
  String settingsWebSearchSentAsHint(String header) {
    return 'Se envía como $header';
  }

  @override
  String get settingsWebSearchQueryArgLabel => 'Argumento de consulta';

  @override
  String get settingsWebSearchCountArgLabel => 'Argumento de cantidad';

  @override
  String get settingsWebSearchTokenHeaderLabel =>
      'Nombre del encabezado del token';

  @override
  String get settingsWebSearchChecking => 'Comprobando…';

  @override
  String get settingsWebSearchCheck => 'Comprobar';

  @override
  String get settingsWebSearchRemoveServer => 'Eliminar servidor';

  @override
  String settingsWebSearchPickerYourKey(String tier) {
    return 'Tu clave · $tier';
  }

  @override
  String get settingsWebSearchPickerFree => 'Gratis · no requiere clave';

  @override
  String get settingsWebSearchTitle => 'Búsqueda web';

  @override
  String get settingsWebSearchOffTitle => 'La búsqueda web está desactivada';

  @override
  String get settingsWebSearchOpenPrivacy => 'Abrir Privacidad y red';

  @override
  String get settingsWebSearchNoneSetUpTitle =>
      'Aún no hay ninguna búsqueda web configurada';

  @override
  String get settingsWebSearchNoneSetUpEmpty =>
      'Configura un proveedor abajo para permitir que el modelo busque.';

  @override
  String get settingsWebSearchNoneSetUpPick =>
      'Elige uno abajo. Las opciones gratuitas funcionan al instante; añade una clave para mejores resultados.';

  @override
  String get settingsWebSearchSetUpAnother => 'Configurar otro';

  @override
  String get settingsWebSearchAddKeyShort => 'Añadir clave';

  @override
  String get settingsWebSearchAddServerShort => 'Añadir servidor';

  @override
  String get settingsWebSearchUseWebSearch => 'Usar búsqueda web';

  @override
  String get settingsWebSearchAllConnectors => 'Todos los conectores';

  @override
  String get settingsToolPolicyAutoRun => 'Ejecución automática';

  @override
  String get settingsAppConnCapabilities => 'Capacidades';

  @override
  String get settingsAppConnDefaultPolicy =>
      'Política de ejecución predeterminada';

  @override
  String get settingsAppConnConfirmCard => 'Tarjeta de confirmación';

  @override
  String get settingsAppConnRequesting => 'Solicitando...';

  @override
  String get settingsAppConnGrantPermission => 'Conceder permiso';

  @override
  String get settingsAppConnAndroidAppInfo => 'Info de la app en Android';

  @override
  String get settingsAppConnRestrictedTitle =>
      'Ajustes restringidos de Android (APK externa)';

  @override
  String get settingsAppConnRestrictedSteps =>
      '1. Toca \"Abrir info de la app\" abajo\n2. Toca el menú ⋮ (o desplázate al final en HyperOS/MIUI)\n3. Toca \"Permitir ajustes restringidos\" y vuelve aquí';

  @override
  String get settingsAppConnOpenAppInfo => 'Abrir info de la app';

  @override
  String get settingsCapCalendarReadTitle => 'Leer eventos';

  @override
  String get settingsCapCalendarReadSub =>
      'Consulta próximos eventos del calendario sin conexión';

  @override
  String get settingsCapCalendarWriteTitle => 'Crear y editar eventos';

  @override
  String get settingsCapCalendarWriteSub =>
      'Añade eventos tras tu confirmación';

  @override
  String get settingsCapSmsDraftTitle =>
      'Borrador en la app de SMS (sin permisos)';

  @override
  String get settingsCapSmsDraftSub =>
      'Abre tu app de Mensajes con el borrador listo';

  @override
  String get settingsCapSmsReadTitle => 'Lectura directa de SMS (opcional)';

  @override
  String get settingsCapSmsReadSub =>
      'Lee los 5 mensajes recientes de entrada (requiere READ_SMS)';

  @override
  String get settingsCapSmsSendTitle => 'Envío directo de SMS (opcional)';

  @override
  String get settingsCapSmsSendSub =>
      'Envía tras confirmación en línea (requiere SEND_SMS)';

  @override
  String get settingsCapClockAlarmTitle => 'Configurar alarmas';

  @override
  String get settingsCapClockAlarmSub =>
      'Abre Reloj con los detalles de la alarma rellenados';

  @override
  String get settingsCapClockTimerTitle => 'Configurar temporizadores';

  @override
  String get settingsCapClockTimerSub => 'Abre Reloj con el temporizador listo';

  @override
  String get settingsCapContactsReadTitle => 'Buscar contactos';

  @override
  String get settingsCapContactsReadSub =>
      'Consulta de solo lectura limitada a 5 contactos coincidentes';

  @override
  String get settingsCapEmailDraftTitle => 'Redactar borrador de correo';

  @override
  String get settingsCapEmailDraftSub =>
      'Abre tu cliente de correo; nunca envía en silencio';

  @override
  String get settingsCapMapsSearchTitle => 'Buscar en mapas';

  @override
  String get settingsCapMapsSearchSub =>
      'Abre tu app de mapas para un lugar o dirección';

  @override
  String get settingsCapPhoneDialTitle => 'Abrir marcador';

  @override
  String get settingsCapPhoneDialSub =>
      'Rellena el número sin iniciar la llamada';

  @override
  String get settingsCapRemindersTitle => 'Programar recordatorios locales';

  @override
  String get settingsCapRemindersSub =>
      'Crea notificaciones de recordatorio sin conexión';

  @override
  String get settingsMcpNameOptional => 'Nombre (opcional)';

  @override
  String get settingsMcpBearerTokenOptional => 'Token Bearer (opcional)';

  @override
  String get settingsMcpBearerTokenHint => 'Token Bearer';

  @override
  String get settingsMcpToolServersTitle => 'Servidores de herramientas MCP';

  @override
  String get settingsMcpDiscoveredZero =>
      'Conectado, pero este servidor no expone herramientas.';

  @override
  String settingsMcpDiscoveredTools(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count herramientas descubiertas y listas para usar.',
      one: '1 herramienta descubierta y lista para usar.',
    );
    return '$_temp0';
  }

  @override
  String get settingsMcpConnectTitle => 'Conectar servidor MCP';

  @override
  String get settingsMcpEditTitle => 'Editar servidor MCP';

  @override
  String get settingsMcpSaveServer => 'Guardar servidor';

  @override
  String get settingsMcpServerNameLabel => 'Nombre del servidor';

  @override
  String get settingsMcpServerUrlLanLabel => 'URL del servidor (HTTPS o LAN)';

  @override
  String get settingsMcpAuthTokenOptional =>
      'Token de autenticación (opcional, guardado de forma segura)';

  @override
  String get settingsMcpAuthTokenHint => 'Token Bearer o clave API';

  @override
  String get settingsMcpTransportHeader => 'TRANSPORTE';

  @override
  String get settingsMcpAuthHeaderLabel => 'Encabezado de autenticación';

  @override
  String get settingsMcpDiscoveringTools => 'Descubriendo herramientas…';

  @override
  String get settingsMcpTestDiscoverTools => 'Probar y descubrir herramientas';

  @override
  String settingsMcpDiscoveredToolsHeader(int count) {
    return 'HERRAMIENTAS DESCUBIERTAS ($count)';
  }

  @override
  String get settingsMcpTokenSecurityNote =>
      'Los tokens se cifran en el almacenamiento seguro del dispositivo y nunca salen de él salvo hacia la URL indicada arriba.';

  @override
  String get settingsExportPasswordError =>
      'Las contraseñas deben coincidir y tener al menos 8 caracteres.';

  @override
  String get settingsExportShareText => 'Exportación de Blorple';

  @override
  String get settingsExportSelectedTitle => 'Exportar seleccionados';

  @override
  String settingsExportingChatsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Exportando $count chats',
      one: 'Exportando 1 chat',
    );
    return '$_temp0';
  }

  @override
  String get settingsExportFormatLabel => 'Formato';

  @override
  String get settingsExportContentHeader => 'Contenido';

  @override
  String get settingsExportChats => 'Exportar chats';

  @override
  String get settingsExportPrompts => 'Exportar prompts';

  @override
  String get settingsExportSettings => 'Exportar ajustes';

  @override
  String get settingsExportSelectOneError =>
      'Selecciona al menos un elemento para exportar.';

  @override
  String get settingsExportBackupPassword =>
      'Contraseña de la copia de seguridad';

  @override
  String get settingsExportPasswordHelper =>
      'Al menos 8 caracteres. Esta contraseña no se puede recuperar.';

  @override
  String get settingsExportConfirmPassword => 'Confirmar contraseña';

  @override
  String get settingsExportCsvInfo =>
      'Exporta un resumen de todos los chats (ID, título, modelo, fecha) apto para hojas de cálculo.';

  @override
  String get settingsExportReadableInfo =>
      'Exporta registros completos de conversación con formato para leer o compartir.';

  @override
  String get settingsExportButton => 'Exportar';

  @override
  String get settingsFormatEncryptedBackup => 'Copia cifrada (.pllm)';

  @override
  String get settingsFormatMarkdown => 'Markdown (legible)';

  @override
  String get settingsFormatPdf => 'PDF (documento)';

  @override
  String get settingsImportPasswordFirst =>
      'Introduce la contraseña de la copia de seguridad antes de seleccionar el archivo .pllm.';

  @override
  String get settingsImportInvalidFormat =>
      'Formato de copia de seguridad no válido';

  @override
  String settingsImportReadError(String error) {
    return 'Error al leer el archivo: $error';
  }

  @override
  String settingsImportSuccessSummary(int chats, int prompts, int settings,
      int personas, int skills, int memories) {
    return 'Se importaron $chats chats, $prompts prompts, $settings ajustes, $personas personas, $skills habilidades y $memories recuerdos.';
  }

  @override
  String settingsImportFailed(String error) {
    return 'Error al importar: $error';
  }

  @override
  String get settingsImportDescription =>
      'Restaura una copia cifrada .pllm o importa una exportación JSON en texto plano heredada.';

  @override
  String get settingsImportOverwriteNote =>
      'Los chats y notas más recientes de este teléfono se conservan. Los chats que eliminaste después de la copia vuelven a aparecer. Los ajustes, personas y prompts se toman de la copia.';

  @override
  String get settingsImportPasswordLabel =>
      'Contraseña de copia de seguridad para archivos .pllm';

  @override
  String get settingsImportFileFound => 'Archivo de copia encontrado:';

  @override
  String get settingsImportSystemPrompts => 'Prompts del sistema';

  @override
  String get settingsImportReadyQuestion => '¿Listo para importar?';

  @override
  String get settingsImportSelectFile => 'Seleccionar archivo';

  @override
  String get settingsImportButton => 'Importar';

  @override
  String settingsModelSaved(String model) {
    return 'Ajustes guardados para $model';
  }

  @override
  String get settingsModelSelectPromptTitle => 'Seleccionar prompt del sistema';

  @override
  String get settingsModelNoPresets =>
      'No se encontraron preajustes. Crea uno en Ajustes > Prompts.';

  @override
  String settingsModelDialogTitle(String model) {
    return 'Ajustes: $model';
  }

  @override
  String get settingsModelLoadPreset => 'Cargar preajuste';

  @override
  String get settingsModelPromptHint => 'Escribe el prompt del sistema...';

  @override
  String get settingsModelAdvancedParams => 'Parámetros avanzados';

  @override
  String get settingsModelChatGptManagedNote =>
      'Usando el plan de ChatGPT. Los controles de muestreo (Temperature, Top P, Top K) los gestiona automáticamente la API Responses de OpenAI para los modelos del plan de ChatGPT.';

  @override
  String get settingsModelTempHint =>
      'Valores más altos hacen la salida más aleatoria y creativa.';

  @override
  String get settingsModelTopKHint =>
      'Limita la selección del siguiente token a los K más probables.';

  @override
  String get settingsToolExecutionPolicy => 'Política de ejecución';

  @override
  String get settingsToolPolicyAskFirst => 'Preguntar antes';

  @override
  String get settingsToolPolicyDisabled => 'Desactivado';

  @override
  String get settingsToolPersonaAccess => 'Acceso por persona';

  @override
  String get settingsToolPersonaScopeHint =>
      'Asigna de 3 a 5 herramientas por persona para mantener la precisión en modelos locales pequeños.';

  @override
  String get settingsToolAllPersonasNote =>
      'Disponible para todas las personas. Desactívalo para restringirla a personas concretas.';

  @override
  String get settingsToolNoCustomPersonas =>
      'Aún no hay personas personalizadas configuradas.';

  @override
  String get settingsToolBadgeAppHandoff => 'Traspaso a app';

  @override
  String get settingsTinyRouterSheetTitle =>
      'Enrutador rápido de herramientas (270M)';

  @override
  String get settingsTinyRouterUseActive => 'Usar modelo de chat activo';

  @override
  String get settingsTinyRouterNoModels =>
      'No hay modelos pequeños instalados.';

  @override
  String get settingsTinyRouterRecommended => 'Recomendado';

  @override
  String get settingsTinyRouterSectionTitle =>
      'Enrutador rápido de herramientas';

  @override
  String get settingsStatsWeeklyActivity => 'Actividad semanal';

  @override
  String replyNothingSaved(String service) {
    return 'No se guardó nada en $service.';
  }

  @override
  String get replyNothingSavedFolder => 'No se guardó nada en la carpeta.';

  @override
  String get settingsManageProfile => 'Gestionar perfil';

  @override
  String get settingsDefaultUserName => 'Usuario de Blorple';

  @override
  String get settingsCustomizeExperience => 'Personalizar mi experiencia';

  @override
  String get settingsThinkingToolsDisplay =>
      'Mostrar razonamiento y herramientas';

  @override
  String get settingsNotesTitle => 'Notas';

  @override
  String get settingsAudioSpeech => 'Audio y voz';

  @override
  String get settingsAllRecordings => 'Todas las grabaciones';

  @override
  String get settingsSoonBadge => 'Pronto';

  @override
  String get settingsChatsLocalData => 'Chats y datos locales';

  @override
  String get settingsSystemTitle => 'Sistema, benchmark y actualizaciones';

  @override
  String get settingsSystemPlayTitle => 'Sistema y benchmark';

  @override
  String get settingsBuyCoffee => 'Invítame a un café';

  @override
  String get settingsSponsor => 'Patrocinar';

  @override
  String get settingsFaqGuide => 'Preguntas frecuentes y guía';

  @override
  String get settingsReplayOnboarding => 'Repetir la introducción';

  @override
  String get settingsPrivacyPolicy => 'Política de privacidad';

  @override
  String get settingsTerms => 'Términos del servicio';

  @override
  String get settingsAbout => 'Acerca de Blorple';

  @override
  String get settingsLicenses => 'Licencias de código abierto';

  @override
  String get chatMenuContext => 'Contexto';

  @override
  String get settingsBadgeOffline => 'Sin conexión';

  @override
  String get modelRetiredTitle => 'Este modelo ya no funciona';

  @override
  String get modelRetiredBody =>
      'Usa un formato antiguo. Elimínalo y descarga un modelo actual.';

  @override
  String get modelRetiredFormat => 'Formato antiguo';

  @override
  String get memoriesTitle => 'Recuerdos';

  @override
  String get memoriesAuto => 'Recordar datos de los chats';

  @override
  String get memoriesAdd => 'Añadir recuerdo';

  @override
  String get memoriesEmpty => 'Aún no hay recuerdos';

  @override
  String get memoriesFact => 'Qué recordar';

  @override
  String get memoriesCategory => 'Categoría';

  @override
  String get memoriesAll => 'Todos';

  @override
  String get memoriesTypeFact => 'Dato personal';

  @override
  String get memoriesTypePreference => 'Preferencia';

  @override
  String get memoriesTypeProject => 'Proyecto';

  @override
  String get memoriesTypePerson => 'Persona';

  @override
  String get memoriesTypeGoal => 'Objetivo';

  @override
  String get memoriesTypeStyle => 'Estilo de escritura';

  @override
  String get memoriesTypeInstruction => 'Instrucción';

  @override
  String get memoriesDelete => 'Eliminar';

  @override
  String get compareModelsTitle => 'Comparar modelos';

  @override
  String get compareModelsNeedTwo => 'Añade un segundo modelo para comparar';

  @override
  String get compareModelsPrompt => 'Pregunta para ambos';

  @override
  String get compareModelsFirst => 'Primer modelo';

  @override
  String get compareModelsSecond => 'Segundo modelo';

  @override
  String get compareModelsRun => 'Comparar';

  @override
  String get compareModelsUse => 'Usar en el chat';

  @override
  String get compareModelsNoText => 'Sin respuesta';

  @override
  String compareModelsSeconds(String seconds) {
    return '$seconds s';
  }

  @override
  String compareModelsSpeed(String speed) {
    return '$speed tokens/s';
  }

  @override
  String compareModelsTokens(int count) {
    return '$count tokens';
  }

  @override
  String compareModelsFailed(String error) {
    return 'No funcionó: $error';
  }

  @override
  String get phoneControlSetUp => 'Configura el control del teléfono';

  @override
  String get phoneControlStepInstall => 'Instala la app';

  @override
  String get phoneControlStepConnect => 'Conéctala a tus modelos';

  @override
  String get phoneControlStepSwitch => 'Activa el interruptor en Android';

  @override
  String get phoneControlSwitchHelp =>
      'Se abre Control del teléfono y te enseña dónde está.';

  @override
  String get phoneControlInstall => 'Instalar';

  @override
  String get phoneControlTurnOn => 'Activar';

  @override
  String get phoneControlInstallAllow =>
      'Permite instalar desde Blorple y vuelve. Sigue solo.';

  @override
  String get phoneControlInstallFailed =>
      'No funcionó. Inténtalo otra vez o descárgala de GitHub.';

  @override
  String get phoneControlGithub => 'Abrir GitHub';

  @override
  String get phoneControlTitle => 'Control del teléfono';

  @override
  String get phoneControlAbout =>
      'Es una app aparte que está en GitHub, para Android 11 o posterior. Usa tus modelos de aquí para hacer tareas en tus otras apps.';

  @override
  String get remindersTitle => 'Recordatorios';

  @override
  String get remindersEmpty => 'No hay recordatorios';

  @override
  String get reminderNew => 'Nuevo recordatorio';

  @override
  String get reminderEdit => 'Editar recordatorio';

  @override
  String get reminderDate => 'Fecha';

  @override
  String get reminderDeleteTitle => '¿Eliminar recordatorio?';

  @override
  String get reminderNeedsTitle => 'Escribe un título.';

  @override
  String get reminderPast => 'Elige una hora futura.';

  @override
  String get reminderNotAllowed =>
      'Primero permite las notificaciones de Blorple en los ajustes de Android.';

  @override
  String get replySettingsPersona => 'Predeterminado del personaje';

  @override
  String get phoneControlOpen => 'Abrir Control del teléfono';

  @override
  String get phoneControlConnect =>
      'Control del teléfono preguntará aquí una vez si puede usar tus modelos.';

  @override
  String get phoneControlRemoveConfirm =>
      'No podrá usar tus modelos hasta que lo conectes de nuevo.';

  @override
  String get composerRequestApproval => 'Pedir aprobación';

  @override
  String get composerCustomApproval => 'Aprobación personalizada';

  @override
  String get composerApprovalTooltip => 'Aprobación de herramientas';

  @override
  String get composerWorkInFolder => 'Trabajar en una carpeta';

  @override
  String get composerWorkInProject => 'Trabajar en un proyecto';

  @override
  String get composerRunWithoutAsking => 'Ejecutar sin preguntar';

  @override
  String get composerRunWithoutAskingTitle =>
      '¿Dejar que las herramientas se ejecuten sin preguntar?';

  @override
  String get composerRunWithoutAskingBody =>
      'En este chat, las herramientas pueden cambiar notas, archivos, tu calendario y las apps conectadas sin preguntar antes. Abrir enlaces, llamar y leer o enviar mensajes sigue pidiendo permiso.';

  @override
  String get composerRunWithoutAskingAllow => 'Permitir';

  @override
  String get composerConnectApps => 'Conectar apps';

  @override
  String get composerReasoning => 'Razonamiento';

  @override
  String picturesLoadFrom(String host) {
    return 'Cargar imágenes de $host';
  }

  @override
  String get comingSoonBadge => 'Pronto';

  @override
  String get imageStudioSoonTitle => 'En desarrollo';

  @override
  String get imageStudioSoonBody =>
      'Image Studio llegará en una versión posterior de Blorple.';
}
