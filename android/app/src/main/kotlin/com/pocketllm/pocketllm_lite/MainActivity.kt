package com.pocketllm.pocketllm_lite

import android.app.ActivityManager
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.PowerManager
import android.os.StatFs
import android.provider.MediaStore
import androidx.activity.OnBackPressedCallback
import androidx.activity.enableEdgeToEdge
import androidx.core.content.FileProvider
import java.io.File
import app.blorple.shared.ApkInstallerHandler
import app.blorple.shared.AppLauncher
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.TextRecognizer
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.workDataOf
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.TimeUnit

class MainActivity : FlutterFragmentActivity() {
    private val storageChannel = "pocketllm_lite/storage"
    private val deviceChannel = "pocketllm_lite/device"
    private val ocrChannel = "pocketllm_lite/ocr"
    private val shareChannel = "pocketllm_lite/share"
    private val keepAliveChannel = "pocketllm_lite/keepalive"
    private val launcherChannel = "pocketllm_lite/launcher"
    private val pdfChannel = "pocketllm_lite/pdf"
    private val downloadsChannel = "pocketllm_lite/downloads"
    private val intentsChannel = "pocketllm_lite/intents"
    private val connectorsChannel = "pocketllm_lite/connectors"
    private val foldersChannel = "pocketllm_lite/folders"
    private val updaterChannel = "pocketllm_lite/updater"
    private val translateChannel = "pocketllm_lite/translate"
    private val bgRemoveChannel = "pocketllm_lite/bg_remove"
    private val previewChannel = "pocketllm_lite/preview"
    private val audioDecoderChannel = "pocketllm_lite/audio_decoder"
    private val deepLinkChannel = "pocketllm_lite/deeplink"
    private val audioFocusChannel = "pocketllm_lite/audio_focus"
    private var audioFocusMethodChannel: MethodChannel? = null
    private var audioFocusRequest: AudioFocusRequest? = null
    private val audioFocusListener = AudioManager.OnAudioFocusChangeListener { change ->
        if (change == AudioManager.AUDIOFOCUS_LOSS ||
            change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT ||
            change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK
        ) {
            runOnUiThread {
                audioFocusMethodChannel?.invokeMethod("onFocusLost", null)
            }
        }
    }
    private var connectorHandler: LocalAppConnectorHandler? = null
    private var folderHandler: FolderHandler? = null
    private var apkInstallerHandler: ApkInstallerHandler? = null
    private var translatorHandler: OfflineTranslatorHandler? = null
    private var bgRemoveHandler: BackgroundRemovalHandler? = null
    private var audioDecoderHandler: AudioDecoderHandler? = null
    private var launcherMethodChannel: MethodChannel? = null
    private var pendingAction: String? = null
    private var deepLinkMethodChannel: MethodChannel? = null
    private var pendingDeepLinkUri: String? = null
    private var shareMethodChannel: MethodChannel? = null
    private var pendingShare: Map<String, Any?>? = null
    private val pdfRenderer by lazy { PdfPageRenderer(cacheDir) }
    private var textRecognizer: TextRecognizer? = null
    private val shareHandler by lazy { ShareIntentHandler(this) }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Back on the first screen puts the app away like the Home button does.
        // Closing it would cut off a reply that is still being written. Added
        // before anything else, so every screen inside the app comes first.
        onBackPressedDispatcher.addCallback(object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                moveTaskToBack(true)
            }
        })
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        if (BuildConfig.ENFORCE_SIGNATURE && !SignatureGuard.isTrusted(this)) {
            SignatureGuard.block(this)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        shareHandler.purgeOld()
        // A share that launched the app is parsed once and handed to Dart on
        // request, so URI read permission is used while it is still valid.
        pendingShare = shareHandler.parse(intent)
        pendingAction = launcherActionFrom(intent)
        pendingDeepLinkUri = deepLinkUriFrom(intent)
        setIntent(Intent())
        deepLinkMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deepLinkChannel).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeInitialUri" -> {
                        val uri = pendingDeepLinkUri
                        pendingDeepLinkUri = null
                        result.success(uri)
                    }
                    "isTermuxInstalled" -> {
                        val installed = try {
                            packageManager.getLaunchIntentForPackage("com.termux") != null
                        } catch (_: Exception) {
                            false
                        }
                        result.success(installed)
                    }
                    "openTermux" -> {
                        try {
                            val launch = packageManager.getLaunchIntentForPackage("com.termux")
                            if (launch != null) {
                                launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(launch)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } catch (e: Exception) {
                            result.error("TERMUX_LAUNCH_ERROR", e.localizedMessage, null)
                        }
                    }
                    "openTermuxBatterySettings" -> {
                        try {
                            val settingsIntent = Intent(
                                android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                android.net.Uri.parse("package:com.termux"),
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(settingsIntent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("BATTERY_SETTINGS_ERROR", e.localizedMessage, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        launcherMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, launcherChannel).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeAction" -> {
                        val action = pendingAction
                        pendingAction = null
                        result.success(action)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        shareMethodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannel).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialShare" -> {
                        val share = pendingShare
                        pendingShare = null
                        result.success(share)
                    }
                    "discard" -> {
                        val paths = call.argument<List<String>>("paths") ?: emptyList()
                        shareHandler.discard(paths)
                        result.success(null)
                    }
                    "inboxPath" -> result.success(shareHandler.inboxDirectory().absolutePath)
                    else -> result.notImplemented()
                }
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, keepAliveChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "start", "update" -> {
                    try {
                        KeepAliveService.start(
                            this,
                            call.argument<String>("title") ?: "Blorple",
                            call.argument<String>("text") ?: "Working in the background",
                            call.argument<Int>("progress") ?: -1,
                            call.argument<String>("kind") ?: KeepAliveService.KIND_DOWNLOAD,
                        )
                        result.success(null)
                    } catch (e: Exception) {
                        // Starting a foreground service can be refused, for
                        // example by background restrictions. The work itself
                        // continues; it just is not protected.
                        result.error("KEEP_ALIVE_ERROR", e.localizedMessage, null)
                    }
                }
                "stop" -> {
                    KeepAliveService.stop(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "getFreeDiskSpace" -> {
                    try {
                        val path = filesDir.absolutePath
                        val stat = StatFs(path)
                        val bytesAvailable = stat.availableBlocksLong * stat.blockSizeLong
                        result.success(bytesAvailable)
                    } catch (e: Exception) {
                        result.error("STORAGE_ERROR", e.localizedMessage, null)
                    }
                }
                "saveImage" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "blorple_${System.currentTimeMillis()}.png"
                    val mimeType = call.argument<String>("mimeType") ?: "image/png"
                    if (bytes == null || bytes.isEmpty()) {
                        result.error("INVALID_IMAGE", "No image bytes provided", null)
                        return@setMethodCallHandler
                    }
                    try {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            val values = ContentValues().apply {
                                put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                                put(MediaStore.Images.Media.MIME_TYPE, mimeType)
                                put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Blorple")
                                put(MediaStore.Images.Media.IS_PENDING, 1)
                            }
                            val resolver = contentResolver
                            val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                                ?: throw IllegalStateException("MediaStore insert returned null")
                            resolver.openOutputStream(uri)?.use { it.write(bytes) }
                                ?: throw IllegalStateException("Unable to open MediaStore output stream")
                            values.clear()
                            values.put(MediaStore.Images.Media.IS_PENDING, 0)
                            resolver.update(uri, values, null, null)
                            result.success("Pictures/Blorple/$fileName")
                        } else {
                            val dir = File(getExternalFilesDir(Environment.DIRECTORY_PICTURES) ?: filesDir, "Blorple")
                            if (!dir.exists()) dir.mkdirs()
                            val outFile = File(dir, fileName)
                            outFile.writeBytes(bytes)
                            result.success(outFile.absolutePath)
                        }
                    } catch (e: Exception) {
                        result.error("SAVE_IMAGE_ERROR", e.localizedMessage, null)
                    }
                }
                "copyImage" -> {
                    val bytes = call.argument<ByteArray>("bytes")
                    val fileName = call.argument<String>("fileName") ?: "blorple_copy_${System.currentTimeMillis()}.png"
                    if (bytes == null || bytes.isEmpty()) {
                        result.error("INVALID_IMAGE", "No image bytes provided", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val copyDir = File(cacheDir, "copied_images").apply { if (!exists()) mkdirs() }
                        copyDir.listFiles()?.sortedByDescending { it.lastModified() }?.drop(8)?.forEach { it.delete() }
                        val outFile = File(copyDir, fileName)
                        outFile.writeBytes(bytes)
                        val uri = FileProvider.getUriForFile(this, "$packageName.fileProvider", outFile)
                        val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                        clipboard.setPrimaryClip(ClipData.newUri(contentResolver, "Image", uri))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("COPY_IMAGE_ERROR", e.localizedMessage, null)
                    }
                }
                else -> result.notImplemented()
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, deviceChannel).setMethodCallHandler { call, result ->
            if (call.method != "getProfile") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
                val memory = ActivityManager.MemoryInfo()
                activityManager.getMemoryInfo(memory)
                val stat = StatFs(filesDir.absolutePath)
                val powerManager = getSystemService(Context.POWER_SERVICE) as PowerManager
                val batteryManager = getSystemService(Context.BATTERY_SERVICE) as BatteryManager
                val thermal = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    when (powerManager.currentThermalStatus) {
                        PowerManager.THERMAL_STATUS_NONE -> "none"
                        PowerManager.THERMAL_STATUS_LIGHT -> "light"
                        PowerManager.THERMAL_STATUS_MODERATE -> "moderate"
                        PowerManager.THERMAL_STATUS_SEVERE -> "severe"
                        PowerManager.THERMAL_STATUS_CRITICAL -> "critical"
                        PowerManager.THERMAL_STATUS_EMERGENCY -> "emergency"
                        PowerManager.THERMAL_STATUS_SHUTDOWN -> "shutdown"
                        else -> "unknown"
                    }
                } else null
                val socModel = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    Build.SOC_MODEL.takeIf { it.isNotBlank() && it != Build.UNKNOWN } ?: Build.HARDWARE
                } else {
                    Build.HARDWARE
                }
                val socManufacturer = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    Build.SOC_MANUFACTURER.takeIf { it.isNotBlank() && it != Build.UNKNOWN } ?: Build.MANUFACTURER
                } else {
                    Build.MANUFACTURER
                }
                // Tenths of a degree, from the last battery broadcast.
                val batteryTemperature = registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
                    ?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, Int.MIN_VALUE)
                    ?.takeIf { it != Int.MIN_VALUE }
                val deviceModel = listOf(Build.MANUFACTURER, Build.MODEL)
                    .filter { it.isNotBlank() && it != Build.UNKNOWN }
                    .distinct()
                    .joinToString(" ")
                result.success(
                    mapOf(
                        "totalRamBytes" to memory.totalMem,
                        "availableRamBytes" to memory.availMem,
                        "cpuArchitecture" to Build.SUPPORTED_ABIS.joinToString(","),
                        "cpuCores" to Runtime.getRuntime().availableProcessors(),
                        "socModel" to socModel,
                        "socManufacturer" to socManufacturer,
                        "deviceModel" to deviceModel,
                        "androidVersion" to Build.VERSION.RELEASE,
                        "availableStorageBytes" to stat.availableBytes,
                        "thermalState" to thermal,
                        "batteryLevel" to batteryManager.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY),
                        "batteryTemperature" to batteryTemperature,
                        // Android does not expose a dependable cross-device accelerator probe.
                        "hasGpuAcceleration" to null,
                    )
                )
            } catch (e: Exception) {
                result.error("DEVICE_PROFILE_ERROR", e.localizedMessage, null)
            }
        }
        // Intent tools: each opens another app's own screen for the user to
        // finish. None of them places a call, sets anything silently or sends
        // anything. Dart asks the user to confirm before it calls these.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, intentsChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "apps" -> {
                    // Labels and icons of many apps take a while to load.
                    kotlin.concurrent.thread {
                        val apps = AppLauncher.apps(applicationContext)
                        runOnUiThread { result.success(apps) }
                    }
                    return@setMethodCallHandler
                }
                "phoneControlIsOn" -> {
                    val manager = getSystemService(android.view.accessibility.AccessibilityManager::class.java)
                    result.success(
                        manager.getEnabledAccessibilityServiceList(-1) // of every kind
                            .any { it.resolveInfo.serviceInfo.packageName == "app.blorple.control" },
                    )
                    return@setMethodCallHandler
                }
                "openApp" -> {
                    result.success(
                        AppLauncher.open(
                            this,
                            call.argument<String>("package").orEmpty(),
                            call.argument<String>("search").orEmpty(),
                        ),
                    )
                    return@setMethodCallHandler
                }
            }
            val intent: Intent? = when (call.method) {
                "openPhoneHistory" -> Intent("app.blorple.control.HISTORY")
                    .setPackage("app.blorple.control")
                "setTimer" -> Intent(android.provider.AlarmClock.ACTION_SET_TIMER)
                    .putExtra(android.provider.AlarmClock.EXTRA_LENGTH, call.argument<Int>("seconds") ?: 0)
                    .putExtra(android.provider.AlarmClock.EXTRA_MESSAGE, call.argument<String>("label") ?: "")
                    .putExtra(android.provider.AlarmClock.EXTRA_SKIP_UI, false)
                "setAlarm" -> Intent(android.provider.AlarmClock.ACTION_SET_ALARM)
                    .putExtra(android.provider.AlarmClock.EXTRA_HOUR, call.argument<Int>("hour") ?: 0)
                    .putExtra(android.provider.AlarmClock.EXTRA_MINUTES, call.argument<Int>("minute") ?: 0)
                    .putExtra(android.provider.AlarmClock.EXTRA_MESSAGE, call.argument<String>("label") ?: "")
                    .putExtra(android.provider.AlarmClock.EXTRA_SKIP_UI, false)
                "openMap" -> Intent(
                    Intent.ACTION_VIEW,
                    android.net.Uri.parse("geo:0,0?q=" + android.net.Uri.encode(call.argument<String>("query") ?: "")),
                )
                // ACTION_DIAL only opens the dialer with the number filled in.
                "dial" -> Intent(
                    Intent.ACTION_DIAL,
                    android.net.Uri.parse("tel:" + android.net.Uri.encode(call.argument<String>("number") ?: "")),
                )
                else -> null
            }
            if (intent == null) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                if (intent.resolveActivity(packageManager) == null) {
                    result.success(false)
                } else {
                    startActivity(intent)
                    result.success(true)
                }
            } catch (e: Exception) {
                result.error("INTENT_ERROR", e.localizedMessage, null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, downloadsChannel).setMethodCallHandler { call, result ->
            val id = call.argument<String>("id")
            if (id.isNullOrBlank()) {
                result.error("DOWNLOAD_INPUT_ERROR", "A download id is required", null)
                return@setMethodCallHandler
            }
            // WorkManager queries block, so they run off the main thread.
            Thread {
                try {
                    val manager = WorkManager.getInstance(applicationContext)
                    val reply: Any? = when (call.method) {
                        "enqueue" -> {
                            val data = workDataOf(
                                ModelDownloadWorker.KEY_URL to call.argument<String>("url"),
                                ModelDownloadWorker.KEY_PATH to call.argument<String>("path"),
                                ModelDownloadWorker.KEY_EXPECTED_SIZE to (call.argument<Number>("expectedSize")?.toLong() ?: -1L),
                                ModelDownloadWorker.KEY_TITLE to (call.argument<String>("title") ?: "Downloading model"),
                            )
                            val network = if (call.argument<Boolean>("wifiOnly") == true) {
                                NetworkType.UNMETERED
                            } else {
                                NetworkType.CONNECTED
                            }
                            val request = OneTimeWorkRequestBuilder<ModelDownloadWorker>()
                                .setInputData(data)
                                .setConstraints(Constraints.Builder().setRequiredNetworkType(network).build())
                                .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, 15, TimeUnit.SECONDS)
                                .addTag("model-download")
                                .build()
                            manager.enqueueUniqueWork(id, ExistingWorkPolicy.KEEP, request)
                            request.id.toString()
                        }
                        "status" -> {
                            val info = manager.getWorkInfosForUniqueWork(id).get().lastOrNull()
                            if (info == null) {
                                mapOf("state" to "NONE")
                            } else {
                                mapOf(
                                    "state" to info.state.name,
                                    "bytes" to info.progress.getLong(ModelDownloadWorker.KEY_BYTES, info.outputData.getLong(ModelDownloadWorker.KEY_BYTES, 0L)),
                                    "total" to info.progress.getLong(ModelDownloadWorker.KEY_TOTAL, -1L),
                                    "error" to info.outputData.getString(ModelDownloadWorker.KEY_ERROR),
                                    "hops" to (info.outputData.getStringArray(ModelDownloadWorker.KEY_HOPS)?.toList() ?: emptyList<String>()),
                                )
                            }
                        }
                        "cancel" -> {
                            manager.cancelUniqueWork(id).result.get()
                            null
                        }
                        else -> {
                            runOnUiThread { result.notImplemented() }
                            return@Thread
                        }
                    }
                    runOnUiThread { result.success(reply) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("DOWNLOAD_ERROR", e.localizedMessage, null) }
                }
            }.start()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, pdfChannel).setMethodCallHandler { call, result ->
            if (call.method == "close") {
                // Waits for a page that is still being rendered, so not here.
                Thread { pdfRenderer.close() }.start()
                result.success(null)
                return@setMethodCallHandler
            }
            val path = call.argument<String>("path")
            if (path.isNullOrBlank()) {
                result.error("PDF_INPUT_ERROR", "A PDF path is required", null)
                return@setMethodCallHandler
            }
            // Rendering a page is slow, so it runs off the main thread.
            Thread {
                try {
                    val value: Any = when (call.method) {
                        "pageCount" -> pdfRenderer.pageCount(path)
                        "renderPage" -> pdfRenderer.renderPage(
                            path,
                            call.argument<Int>("page") ?: 0,
                            call.argument<Int>("width") ?: 1600,
                        )
                        else -> {
                            runOnUiThread { result.notImplemented() }
                            return@Thread
                        }
                    }
                    runOnUiThread { result.success(value) }
                } catch (e: Exception) {
                    runOnUiThread { result.error("PDF_RENDER_ERROR", e.localizedMessage, null) }
                }
            }.start()
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ocrChannel).setMethodCallHandler { call, result ->
            if (call.method != "recognizeText") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val imagePath = call.argument<String>("path")
            if (imagePath.isNullOrBlank()) {
                result.error("OCR_INPUT_ERROR", "An image path is required", null)
                return@setMethodCallHandler
            }
            // Decoding the image is slow, so it runs off the main thread.
            Thread {
                try {
                    val image = InputImage.fromFilePath(this, android.net.Uri.fromFile(java.io.File(imagePath)))
                    runOnUiThread { recognizeText(image, result) }
                } catch (error: Exception) {
                    runOnUiThread { result.error("OCR_INPUT_ERROR", error.localizedMessage, null) }
                }
            }.start()
        }
        ConnectedApps.attach(this, flutterEngine.dartExecutor.binaryMessenger)

        connectorHandler = LocalAppConnectorHandler(this).also { handler ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, connectorsChannel)
                .setMethodCallHandler(handler)
        }
        folderHandler = FolderHandler(this).also { handler ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, foldersChannel)
                .setMethodCallHandler(handler)
        }
        if (BuildConfig.SELF_UPDATE) {
            apkInstallerHandler = ApkInstallerHandler(this).also { handler ->
                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
                    .setMethodCallHandler(handler)
            }
        }
        translatorHandler = OfflineTranslatorHandler().also { handler ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, translateChannel)
                .setMethodCallHandler(handler)
        }
        bgRemoveHandler = BackgroundRemovalHandler(this).also { handler ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, bgRemoveChannel)
                .setMethodCallHandler(handler)
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, previewChannel)
            .setMethodCallHandler(PreviewLockHandler(flutterEngine))
        audioDecoderHandler = AudioDecoderHandler(cacheDir).also { handler ->
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioDecoderChannel)
                .setMethodCallHandler(handler)
        }
        audioFocusMethodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            audioFocusChannel,
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                when (call.method) {
                    "request" -> {
                        val status = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val req = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                                .setAudioAttributes(
                                    AudioAttributes.Builder()
                                        .setUsage(AudioAttributes.USAGE_ASSISTANT)
                                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                                        .build(),
                                )
                                .setOnAudioFocusChangeListener(audioFocusListener)
                                .build()
                            audioFocusRequest = req
                            audioManager.requestAudioFocus(req)
                        } else {
                            @Suppress("DEPRECATION")
                            audioManager.requestAudioFocus(
                                audioFocusListener,
                                AudioManager.STREAM_MUSIC,
                                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
                            )
                        }
                        result.success(status == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
                    }
                    "abandon" -> {
                        abandonTtsAudioFocus(audioManager)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun abandonTtsAudioFocus(audioManager: AudioManager) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            audioFocusRequest?.let { req ->
                audioManager.abandonAudioFocusRequest(req)
                audioFocusRequest = null
            }
        } else {
            @Suppress("DEPRECATION")
            audioManager.abandonAudioFocus(audioFocusListener)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        ConnectedApps.detach(flutterEngine.dartExecutor.binaryMessenger)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** One recognizer for all images: starting it costs more than reading a page. */
    private fun recognizeText(image: InputImage, result: MethodChannel.Result) {
        val recognizer = textRecognizer
            ?: TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS).also { textRecognizer = it }
        recognizer.process(image)
            .addOnSuccessListener { recognized ->
                val confidences = recognized.textBlocks
                    .flatMap { it.lines }
                    .map { it.confidence }
                    .filter { it.isFinite() && it in 0.0f..1.0f }
                val avgConfidence: Double? = if (confidences.isEmpty()) {
                    null
                } else {
                    confidences.map { it.toDouble() }.average()
                }
                result.success(
                    mapOf(
                        "text" to recognized.text,
                        "confidence" to avgConfidence,
                    ),
                )
            }
            .addOnFailureListener { error ->
                result.error("OCR_PROCESSING_ERROR", error.localizedMessage, null)
            }
    }

    override fun onDestroy() {
        textRecognizer?.close()
        textRecognizer = null
        Thread { pdfRenderer.close() }.start()
        val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
        if (audioManager != null) {
            abandonTtsAudioFocus(audioManager)
        }
        audioFocusMethodChannel = null
        super.onDestroy()
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (folderHandler?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        if (apkInstallerHandler?.onActivityResult(requestCode, resultCode, data) == true) {
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (connectorHandler?.onRequestPermissionsResult(requestCode, permissions, grantResults) == true) {
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    /** Maps a launcher shortcut or Quick Settings intent to an action name. */
    private fun launcherActionFrom(intent: Intent?): String? = when (intent?.action) {
        ACTION_NEW_CHAT -> "new_chat"
        ACTION_MODEL_STORE -> "model_store"
        else -> null
    }

    private fun deepLinkUriFrom(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_VIEW) return null
        val data = intent.data ?: return null
        if (data.scheme.equals("blorple", ignoreCase = true) &&
            (data.host.equals("pair", ignoreCase = true) ||
                data.host.equals("models", ignoreCase = true))
        ) {
            return data.toString()
        }
        return null
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        deepLinkUriFrom(intent)?.let { uri ->
            val channel = deepLinkMethodChannel
            if (channel != null) channel.invokeMethod("onUri", uri) else pendingDeepLinkUri = uri
            setIntent(Intent())
            return
        }
        launcherActionFrom(intent)?.let { action ->
            val channel = launcherMethodChannel
            if (channel != null) channel.invokeMethod("onAction", action) else pendingAction = action
            setIntent(Intent())
            return
        }
        val share = shareHandler.parse(intent) ?: return
        setIntent(Intent())
        val channel = shareMethodChannel
        if (channel != null) {
            channel.invokeMethod("onShare", share)
        } else {
            pendingShare = share
        }
    }

    companion object {
        const val ACTION_NEW_CHAT = "com.pocketllm.pocketllm_lite.NEW_CHAT"
        const val ACTION_MODEL_STORE = "com.pocketllm.pocketllm_lite.MODEL_STORE"
    }
}
