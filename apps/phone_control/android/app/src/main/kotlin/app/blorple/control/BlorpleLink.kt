package app.blorple.control

import android.app.Activity
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.RemoteException
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val BLORPLE = "app.blorple.android"

/** Asks Blorple, and through it the user, for access to their models. */
class BlorpleLink(private val app: Context) : MethodChannel.MethodCallHandler {
    private var waiting: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installed" -> result.success(missing() ?: "ok")
            "connect" -> connect(result, quietly = call.argument<Boolean>("quietly") == true)
            "openBlorple" -> {
                app.packageManager.getLaunchIntentForPackage(BLORPLE)
                    ?.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)?.let(app::startActivity)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private val ask get() = Intent("app.blorple.action.CONNECT").setPackage(BLORPLE)

    /** Why there is no Blorple to ask, or null. */
    private fun missing() = when {
        app.packageManager.getLaunchIntentForPackage(BLORPLE) == null -> "missing"
        ask.resolveActivity(app.packageManager) == null -> "old"
        else -> null
    }

    /**
     * Blorple's service lets an app in again that the user allowed before,
     * with nothing on the screen. A first time, a Blorple that is closed and
     * older ones need a screen of Blorple, so [quietly] ends there.
     */
    private fun connect(result: MethodChannel.Result, quietly: Boolean) {
        val status = missing()
        if (status != null) return result.success(mapOf("status" to status))
        BlorpleHold.ask(app) { answer ->
            val access = answer?.let(::access)
            when {
                access != null || quietly -> result.success(access ?: mapOf("status" to "denied"))
                waiting != null -> result.success(mapOf("status" to "busy"))
                else -> {
                    waiting = result
                    MainActivity.whenOpen(app) { screen ->
                        @Suppress("DEPRECATION")
                        screen.startActivityForResult(ask, REQUEST)
                    }
                }
            }
        }
    }

    private fun access(from: Bundle): Map<String, Any>? {
        val port = from.getInt("port", 0)
        val key = from.getString("key")
        return if (port > 0 && key != null) mapOf("status" to "ok", "port" to port, "key" to key) else null
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        if (requestCode != REQUEST) return false
        val allowed = data?.extras?.takeIf { resultCode == Activity.RESULT_OK }?.let(::access)
        waiting?.success(allowed ?: mapOf("status" to "denied"))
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
    private val main = Handler(Looper.getMainLooper())
    private val holders = mutableSetOf<String>()

    /** Whether Android has a Blorple to connect to. */
    private var found = false
    private var service: IBinder? = null
    private val questions = mutableListOf<(IBinder?) -> Unit>()

    private val connection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName?, service: IBinder?) = arrived(service)
        override fun onNullBinding(name: ComponentName?) = arrived(null)
        override fun onServiceDisconnected(name: ComponentName?) {
            service = null
            onLost?.invoke()
        }
    }

    private fun arrived(binder: IBinder?) {
        service = binder
        questions.toList().also { questions.clear() }.forEach { it(binder) }
    }

    fun keep(context: Context, holder: String) {
        if (!holders.add(holder) || holders.size > 1) return
        found = context.applicationContext.bindService(
            Intent("app.blorple.action.KEEP_CONNECTED").setPackage(BLORPLE),
            connection,
            Context.BIND_AUTO_CREATE,
        )
    }

    fun release(context: Context, holder: String) {
        if (!holders.remove(holder) || holders.isNotEmpty()) return
        service = null
        // Android wants this also when there was no Blorple to bind to.
        context.applicationContext.unbindService(connection)
    }

    /**
     * Asks Blorple for access without a screen. It knows from Android which
     * app this is. [done] gets null when that Blorple cannot answer.
     */
    fun ask(context: Context, done: (Bundle?) -> Unit) {
        keep(context, "question")
        var open = true
        fun end(answer: Bundle?) {
            if (!open) return
            open = false
            done(answer)
            release(context, "question")
        }
        main.postDelayed({ end(null) }, 4_000)
        if (!found) return end(null)
        val put = { binder: IBinder? -> if (binder == null || !question(binder, ::end)) end(null) }
        service?.let(put) ?: questions.add(put)
    }

    private fun question(blorple: IBinder, answer: (Bundle?) -> Unit): Boolean = try {
        // Before 1.0.71 there is nobody to ask behind it.
        blorple.interfaceDescriptor == "android.os.IMessenger" && Messenger(blorple).run {
            val reply = Handler(Looper.getMainLooper()) {
                answer(it.data)
                true
            }
            send(Message.obtain().apply { replyTo = Messenger(reply) })
            true
        }
    } catch (_: RemoteException) {
        false
    }
}
