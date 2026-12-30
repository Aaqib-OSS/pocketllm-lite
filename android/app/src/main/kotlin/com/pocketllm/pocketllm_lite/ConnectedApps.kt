package com.pocketllm.pocketllm_lite

import android.app.Activity
import android.app.AlertDialog
import android.app.Service
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.Message
import android.os.Messenger
import android.os.RemoteException
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Other apps the user lets use Blorple's models. An app asks with
 * [ConnectActivity]; Dart then answers it on 127.0.0.1 with a key of its own.
 */
object ConnectedApps {
    private const val CHANNEL = "pocketllm_lite/connected_apps"
    private var messenger: BinaryMessenger? = null
    private var channel: MethodChannel? = null
    private var ready = false
    private var waiting: (() -> Unit)? = null

    fun attach(activity: Activity, messenger: BinaryMessenger) {
        this.messenger = messenger
        ready = false
        val context = activity.applicationContext
        channel = MethodChannel(messenger, CHANNEL).also { created ->
            created.setMethodCallHandler { call, result ->
                when (call.method) {
                    // Dart can take requests from now on.
                    "ready" -> {
                        ready = true
                        result.success(null)
                        waiting?.let { proceed ->
                            waiting = null
                            // Blorple was opened only to start up.
                            activity.moveTaskToBack(true)
                            proceed()
                        }
                    }
                    "list" -> result.success(
                        prefs(context).all.map { (pkg, saved) ->
                            mapOf("package" to pkg, "label" to "$saved".substringAfter('|'))
                        },
                    )
                    "remove" -> {
                        prefs(context).edit().remove(call.arguments as String).apply()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    fun detach(messenger: BinaryMessenger) {
        if (this.messenger !== messenger) return
        this.messenger = null
        channel = null
        ready = false
    }

    /** Allowed earlier, and still signed by the same developer. */
    fun isAllowed(context: Context, pkg: String): Boolean {
        val saved = prefs(context).getString(pkg, null) ?: return false
        return saved.substringBefore('|') == signer(context, pkg)
    }

    fun allow(context: Context, pkg: String, label: String) =
        prefs(context).edit().putString(pkg, "${signer(context, pkg)}|$label").apply()

    /** Runs [proceed] once Dart is up, opening Blorple when it is not. */
    fun whenReady(activity: Activity, proceed: () -> Unit) {
        if (ready) return proceed()
        waiting = proceed
        activity.startActivity(
            activity.packageManager.getLaunchIntentForPackage(activity.packageName)!!
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        )
    }

    fun stopWaiting() {
        waiting = null
    }

    /** Asks Dart for the port and a new key for [pkg]. */
    fun connect(pkg: String, done: (Map<*, *>?) -> Unit) {
        val dart = channel?.takeIf { ready } ?: return done(null)
        dart.invokeMethod(
            "connect",
            pkg,
            object : MethodChannel.Result {
                override fun success(result: Any?) = done(result as? Map<*, *>)
                override fun error(code: String, message: String?, details: Any?) = done(null)
                override fun notImplemented() = done(null)
            },
        )
    }

    private fun signer(context: Context, pkg: String): String =
        SignatureGuard.certificates(context, pkg).sorted().joinToString(",")

    private fun prefs(context: Context) =
        context.getSharedPreferences("connected_apps", Context.MODE_PRIVATE)
}

/**
 * Started for a result by an app that wants to use the user's models. Android
 * itself says which app that is, so it cannot pass itself off as another.
 */
class ConnectActivity : Activity() {
    private val timeout = Handler(Looper.getMainLooper())
    private var dialog: AlertDialog? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val pkg = callingPackage
        val label = pkg?.let {
            try {
                packageManager.getApplicationInfo(it, 0).loadLabel(packageManager).toString()
            } catch (_: android.content.pm.PackageManager.NameNotFoundException) {
                null
            }
        }
        if (pkg == null || label == null) return finish()
        if (ConnectedApps.isAllowed(this, pkg)) return connect(pkg)
        dialog = AlertDialog.Builder(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
            .setTitle(getString(R.string.connect_title, label))
            .setMessage(getString(R.string.connect_message, pkg))
            .setPositiveButton(R.string.connect_allow) { _, _ ->
                ConnectedApps.allow(this, pkg, label)
                connect(pkg)
            }
            .setNegativeButton(R.string.connect_deny) { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
            .also {
                // Another app must not cover the question and collect the tap.
                it.window?.decorView?.filterTouchesWhenObscured = true
            }
    }

    private fun connect(pkg: String) {
        timeout.postDelayed({ finish() }, 45_000)
        ConnectedApps.whenReady(this) {
            ConnectedApps.connect(pkg) { connection ->
                if (connection != null) {
                    setResult(
                        RESULT_OK,
                        Intent()
                            .putExtra("port", connection["port"] as Int)
                            .putExtra("key", connection["key"] as String),
                    )
                }
                finish()
            }
        }
    }

    override fun onDestroy() {
        timeout.removeCallbacksAndMessages(null)
        dialog?.dismiss()
        if (isFinishing) ConnectedApps.stopWaiting()
        super.onDestroy()
    }
}

/**
 * A connected app binds to this while it works, so Android keeps Blorple running.
 *
 * An app the user allowed before also gets its access here, without a screen.
 * Any message is that question. Android says who sent it; everyone else, and
 * everyone while Dart is not up, gets an empty answer and has to use
 * [ConnectActivity].
 */
class ConnectionService : Service() {
    private val door by lazy {
        Messenger(
            Handler(Looper.getMainLooper()) {
                answer(it.sendingUid, it.replyTo)
                true
            },
        )
    }

    override fun onBind(intent: Intent?): IBinder = door.binder

    private fun answer(uid: Int, to: Messenger?) {
        // Apps that share an identity cannot be told apart.
        val pkg = packageManager.getPackagesForUid(uid)?.singleOrNull()
        if (pkg == null || !ConnectedApps.isAllowed(this, pkg)) return send(to, null)
        ConnectedApps.connect(pkg) { send(to, it) }
    }

    private fun send(to: Messenger?, connection: Map<*, *>?) {
        val answer = Message.obtain()
        if (connection != null) {
            answer.data = Bundle().apply {
                putInt("port", connection["port"] as Int)
                putString("key", connection["key"] as String)
            }
        }
        try {
            to?.send(answer)
        } catch (_: RemoteException) {
            // The app is gone.
        }
    }
}
