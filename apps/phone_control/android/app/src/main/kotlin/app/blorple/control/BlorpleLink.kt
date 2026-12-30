package app.blorple.control

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.IBinder
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val BLORPLE = "app.blorple.android"

/** Asks Blorple, and through it the user, for access to their models. */
class BlorpleLink(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private var waiting: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installed" -> result.success(missing() ?: "ok")
            "connect" -> connect(result)
            "openBlorple" -> {
                activity.packageManager.getLaunchIntentForPackage(BLORPLE)?.let(activity::startActivity)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private val ask get() = Intent("app.blorple.action.CONNECT").setPackage(BLORPLE)

    /** Why there is no Blorple to ask, or null. */
    private fun missing() = when {
        activity.packageManager.getLaunchIntentForPackage(BLORPLE) == null -> "missing"
        ask.resolveActivity(activity.packageManager) == null -> "old"
        else -> null
    }

    private fun connect(result: MethodChannel.Result) {
        val status = if (waiting != null) "busy" else missing()
        if (status != null) return result.success(mapOf("status" to status))
        waiting = result
        @Suppress("DEPRECATION")
        activity.startActivityForResult(ask, REQUEST)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val port = data?.getIntExtra("port", 0) ?: 0
        val key = data?.getStringExtra("key")
        val allowed = resultCode == Activity.RESULT_OK && port > 0 && key != null
        waiting?.success(
            if (allowed) mapOf("status" to "ok", "port" to port, "key" to key)
            else mapOf("status" to "denied"),
        )
        waiting = null
        return true
    }

    private companion object {
        const val REQUEST = 7410
    }
}

/**
 * Keeps Blorple awake while this app is on screen or works on a task. Android
 * would otherwise freeze it in the background, and its model with it.
 */
object BlorpleHold {
    /** Called when Blorple's process ended. */
    var onLost: (() -> Unit)? = null
    private val holders = mutableSetOf<String>()
    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) = Unit
        override fun onServiceDisconnected(name: ComponentName?) {
            onLost?.invoke()
        }
    }

    fun keep(context: Context, holder: String) {
        if (!holders.add(holder) || holders.size > 1) return
        context.applicationContext.bindService(
            Intent("app.blorple.action.KEEP_CONNECTED").setPackage(BLORPLE),
            connection,
            Context.BIND_AUTO_CREATE,
        )
    }

    fun release(context: Context, holder: String) {
        if (!holders.remove(holder) || holders.isNotEmpty()) return
        // Android wants this also when there was no Blorple to bind to.
        context.applicationContext.unbindService(connection)
    }
}
