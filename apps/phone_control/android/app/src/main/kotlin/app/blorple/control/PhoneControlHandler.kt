package app.blorple.control

import android.Manifest
import android.accessibilityservice.AccessibilityServiceInfo
import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.view.accessibility.AccessibilityManager
import app.blorple.shared.AppLauncher
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch

/** Connects the Dart side of phone control to [PhoneControlService]. */
object PhoneControlHandler {
    private const val CHANNEL = "blorple_control/phone"
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var channel: MethodChannel? = null

    private var activity = WeakReference<Activity>(null)

    /** The app was only opened to run a task, so it steps back once that begins. */
    private var openedForTask = false

    /** Dart's side is ready. It lives on without a screen, see [DartSide]. */
    fun attach(app: Context, messenger: BinaryMessenger) {
        channel = MethodChannel(messenger, CHANNEL).also { created ->
            created.setMethodCallHandler { call, result -> handle(app, call, result) }
        }
    }

    /** Dart's side is gone, and with it the task that drove a session. */
    fun detach() {
        channel?.setMethodCallHandler(null)
        channel = null
        PhoneControlService.instance?.endSession(null, ok = false)
    }

    /** The app is on screen. */
    fun shownBy(activity: Activity) {
        this.activity = WeakReference(activity)
    }

    /** The screen of the app, for what only that can ask Android for. */
    val screen get() = activity.get()?.takeUnless { it.isDestroyed }

    /**
     * Opens the app for a moment, for something a task needs a screen for. It
     * steps back once the task begins.
     */
    fun openForTask(context: Context) {
        openedForTask = true
        context.startActivity(
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    /** When the user left for the switch in Android's settings, or 0. */
    private var leftAt = 0L

    /** The switch the user left for is on, so the app comes back by itself. */
    fun comeBack(context: Context) {
        val away = SystemClock.elapsedRealtime() - leftAt
        if (leftAt == 0L || away > 10 * 60_000) return
        leftAt = 0
        context.startActivity(
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    private var task: Map<String, Any>? = null

    /** Another app asked for the list of past tasks. */
    var showHistory = false
        set(value) {
            field = value
            if (value) emit("history")
        }

    /** Hands a task to Dart, and starts that when it is not running. Someone [afar] hears the answers. */
    fun giveTask(context: Context, said: String, afar: Boolean) {
        task = mapOf("text" to said, "afar" to afar)
        DartSide.engine(context)
        emit("task")
    }

    /** Ends the task, also one that Dart has not begun. */
    fun dropTask(why: String) {
        task = null
        openedForTask = false
        emit("stopped", why)
    }

    /** A bar opened before Dart's side was there. */
    private var missedBar = false

    /** The bar opened, so a task can come at any moment. */
    fun barOpened() {
        missedBar = channel == null
        emit("bar")
    }

    /** Tells Dart about something that happened outside a method call. */
    fun emit(event: String, text: String? = null) {
        scope.launch { channel?.invokeMethod(event, text) }
    }

    private fun handle(context: Context, call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isOn" -> {
                // Android can forget to stop a service that was switched off.
                val on = context.getSystemService(AccessibilityManager::class.java)
                    .getEnabledAccessibilityServiceList(AccessibilityServiceInfo.FEEDBACK_ALL_MASK)
                    .any { it.resolveInfo.serviceInfo.packageName == context.packageName }
                result.success(on && PhoneControlService.instance != null)
                return
            }
            "takeTask" -> {
                result.success(task)
                if (missedBar && task == null) emit("bar")
                missedBar = false
                task = null
                return
            }
            "takeHistory" -> {
                result.success(showHistory)
                showHistory = false
                return
            }
            // Whether the side button shows, after a change if there is one.
            "sideButton" -> {
                (call.arguments as? Boolean)?.let { SideButton.want(context, it) }
                PhoneControlService.instance?.syncSide()
                result.success(SideButton.isWanted(context))
                return
            }
            // Whether both volume buttons open the bar, after a change if there is one.
            "volumeKeys" -> {
                (call.arguments as? Boolean)?.let { VolumeKeys.want(context, it) }
                PhoneControlService.instance?.listenAgain()
                result.success(VolumeKeys.isWanted(context))
                return
            }
            // Whether it switches off for banking apps, after a change if there is one.
            "stepAside" -> {
                val aside = StepAside(context)
                call.argument<Boolean>("on")?.let {
                    aside.want(it, call.argument<List<String>>("apps").orEmpty())
                    PhoneControlService.instance?.listenAgain()
                }
                result.success(aside.isWanted)
                return
            }
            // For the notification that leads back.
            "allowNotes" -> {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    screen?.requestPermissions(
                        arrayOf(Manifest.permission.POST_NOTIFICATIONS), 0,
                    )
                }
                result.success(null)
                return
            }
            // Whether it listens now, with the light and the words over this app.
            "listen" -> {
                result.success(PhoneControlService.instance?.listenHere() == true)
                return
            }
            "canOfferTile" -> {
                result.success(QuickStart.canOfferTile)
                return
            }
            "offerTile" -> {
                QuickStart.offerTile(screen ?: context)
                result.success(null)
                return
            }
            "chooseAssistant" -> {
                QuickStart.chooseAssistant(context)
                result.success(null)
                return
            }
            "openSettings" -> {
                leftAt = SystemClock.elapsedRealtime()
                openSettings(context)
                result.success(null)
                return
            }
            "openAppInfo" -> {
                context.startActivity(
                    Intent(
                        Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                        android.net.Uri.parse("package:${context.packageName}"),
                    ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                result.success(null)
                return
            }
        }
        val service = PhoneControlService.instance
        if (call.method == "turnOff") {
            service?.disableSelf()
            result.success(null)
            return
        }
        if (service == null) {
            result.error("OFF", "Phone control is off in Android settings.", null)
            return
        }
        scope.launch {
            try {
                // The channel cannot carry Unit, which calls without an answer return.
                result.success(run(service, call).takeUnless { it == Unit })
            } catch (e: PhoneControlException) {
                result.error(e.code, e.message, null)
            } catch (e: Exception) {
                Log.w("PhoneControl", "${call.method} failed", e)
                result.error("FAILED", "Phone control failed (${call.method}: ${e.javaClass.simpleName}).", null)
            }
        }
    }

    private suspend fun run(service: PhoneControlService, call: MethodCall): Any? =
        when (call.method) {
            "begin" -> {
                service.beginSession(
                    blocked = call.argument<List<String>>("blocked").orEmpty().toSet(),
                    slow = call.argument<Boolean>("slow") == true,
                )
                if (openedForTask) screen?.moveTaskToBack(true)
                openedForTask = false
            }
            "end" -> service.endSession(
                call.argument("text"),
                ok = call.argument<Boolean>("ok") == true,
            )
            "apps" -> service.installedApps()
            "usualApp" -> AppLauncher.usual(service, call.argument<String>("kind").orEmpty())
            "read" -> service.readScreen(ScreenImage.of(call.argument("image")))
                .also { service.thinks() }
            "act" -> service.act(call)
            "aim" -> service.aim(
                call.argument<Number>("screen")?.toLong() ?: 0,
                call.argument<Int>("element") ?: -1,
            )
            "changed" -> service.changed(call.argument<Number>("most")?.toLong() ?: 0)
            "quick" -> service.quick(call.argument<String>("text").orEmpty())
            "say" -> service.showStatus(call.argument<String>("text").orEmpty())
            "askInWords" -> service.askInWords(call.argument<String>("text").orEmpty())
            "ask" -> service.ask(
                call.argument<String>("text").orEmpty(),
                call.argument<List<String>>("answers").orEmpty(),
                call.argument<Int>("about"),
            )
            else -> throw PhoneControlException("UNKNOWN", "Unknown call")
        }

    private fun openSettings(context: Context) {
        val name = ComponentName(context, PhoneControlService::class.java)
        val direct = Intent("android.settings.ACCESSIBILITY_DETAILS_SETTINGS")
            .putExtra(Intent.EXTRA_COMPONENT_NAME, name.flattenToString())
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(direct)
        } catch (_: Exception) {
            // Only some phones let an app open its own switch.
            context.startActivity(
                Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
    }
}

class PhoneControlException(val code: String, message: String) : Exception(message)
