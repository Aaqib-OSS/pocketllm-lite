package app.blorple.control

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * The Dart part of the app, which runs the tasks. It starts without a screen,
 * so that a spoken task begins at once and nothing comes to the front, and it
 * stays for a while in case there is another one.
 */
object DartSide {
    /** Memory is worth more to the phone than a start that may never come. */
    private const val KEEP = 10 * 60_000L

    /** The opening of the bar needs the main thread first. */
    private const val AFTER_OPENING = 1_200L

    private val main = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var link: BlorpleLink? = null
    private var wake: WakeHandler? = null
    private var onScreen = 0
    private var usedAt = 0L
    private val start = Runnable { app?.let(::engine) }
    private var app: Context? = null
    private val leave: Runnable = Runnable { closeIfIdle() }

    /** Gets it ready for a task that may come, in small pieces. */
    fun prepare(context: Context) {
        app = context.applicationContext
        used()
        if (engine != null) return
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context.applicationContext)
        main.removeCallbacks(start)
        main.postDelayed(start, AFTER_OPENING)
    }

    /** The one engine there is. Starts it when needed. */
    fun engine(context: Context): FlutterEngine {
        main.removeCallbacks(start)
        used()
        engine?.let { return it }
        val app = context.applicationContext.also { this.app = it }
        val made = FlutterEngine(app)
        engine = made
        val messenger = made.dartExecutor.binaryMessenger
        val linkChannel = MethodChannel(messenger, "blorple_control/link")
        link = BlorpleLink(app).also(linkChannel::setMethodCallHandler)
        BlorpleHold.onLost = { linkChannel.invokeMethod("lost", null) }
        wake = WakeHandler(app).also(MethodChannel(messenger, "blorple_control/wake")::setMethodCallHandler)
        PhoneControlHandler.attach(app, messenger)
        made.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        return made
    }

    /** The app came on screen or left it. */
    fun shown(on: Boolean) {
        onScreen += if (on) 1 else -1
        used()
    }

    /** The screen is closed for good. */
    fun screenGone() {
        wake?.leave()
    }

    fun onBlorpleAnswer(requestCode: Int, resultCode: Int, data: android.content.Intent?) =
        link?.onActivityResult(requestCode, resultCode, data) == true

    fun onPermissions(requestCode: Int) = wake?.onPermissions(requestCode) == true

    private fun used() {
        usedAt = SystemClock.elapsedRealtime()
        main.removeCallbacks(leave)
        main.postDelayed(leave, KEEP)
    }

    private fun closeIfIdle() {
        val old = engine ?: return
        if (onScreen > 0 || PhoneControlService.instance?.isBusy == true) return used()
        engine = null
        BlorpleHold.onLost = null
        link = null
        wake?.close()
        wake = null
        PhoneControlHandler.detach()
        old.destroy()
    }
}
