package app.blorple.control

import android.app.Activity
import android.content.Context
import android.content.Intent
import app.blorple.shared.ApkInstallerHandler
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** The app's screen. What it shows runs in [DartSide], which can outlive it. */
class MainActivity : FlutterActivity() {
    companion object {
        private const val HISTORY = "app.blorple.control.HISTORY"
        private const val UPDATER = "blorple_control/updater"

        var isInFront = false
            private set
        private var next: ((Activity) -> Unit)? = null

        /** Does something that needs the app on screen, and opens it if it is not. */
        fun whenOpen(context: Context, then: (Activity) -> Unit) {
            val screen = PhoneControlHandler.screen
            if (screen != null && isInFront) return then(screen)
            next = then
            PhoneControlHandler.openForTask(context)
        }
    }

    private lateinit var installer: ApkInstallerHandler

    override fun provideFlutterEngine(context: Context): FlutterEngine = DartSide.engine(context)

    override fun shouldDestroyEngineWithHost() = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        installer = ApkInstallerHandler(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER).setMethodCallHandler(installer)
        PhoneControlHandler.shownBy(this)
        read(intent)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER).setMethodCallHandler(null)
        DartSide.screenGone()
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        read(intent)
    }

    private fun read(intent: Intent) {
        if (intent.action != HISTORY) return
        // Once: this activity can be made again with the same intent.
        intent.action = Intent.ACTION_MAIN
        PhoneControlHandler.showHistory = true
    }

    override fun onStart() {
        super.onStart()
        isInFront = true
        DartSide.shown(true)
        PhoneControlService.instance?.syncSide()
        BlorpleHold.keep(this, "screen")
        // Android allows it now if it did not in the background.
        if (!WakeService.isListening) WakeService.sync(this)
        next?.also { next = null }?.invoke(this)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (DartSide.onPermissions(requestCode)) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onStop() {
        BlorpleHold.release(this, "screen")
        isInFront = false
        DartSide.shown(false)
        PhoneControlService.instance?.syncSide()
        super.onStop()
    }

    @Deprecated("The installer and Blorple answer this way.")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (DartSide.onBlorpleAnswer(requestCode, resultCode, data)) return
        if (installer.onActivityResult(requestCode, resultCode, data)) return
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }
}
