package app.blorple.control

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent

/**
 * Some banking apps refuse to open while any accessibility service is on. If the
 * user wants it, phone control switches itself off when they open one. Only they
 * can switch it on again, so a notification leads there.
 */
class StepAside(private val context: Context) {
    private val settings = context.getSharedPreferences("aside", Context.MODE_PRIVATE)
    private val notes = context.getSystemService(NotificationManager::class.java)

    val isWanted get() = settings.getBoolean("on", false)

    private val apps get() = settings.getStringSet("apps", null).orEmpty()

    /** The Dart side knows which of the installed [apps] are for money. */
    fun want(on: Boolean, apps: List<String>) =
        settings.edit().putBoolean("on", on).putStringSet("apps", apps.toSet()).apply()

    fun isFor(pkg: String) = isWanted && pkg in apps

    fun tell(app: String) {
        notes.createNotificationChannel(
            NotificationChannel(
                CHANNEL,
                context.getString(R.string.aside_title),
                NotificationManager.IMPORTANCE_DEFAULT,
            ),
        )
        val open = PendingIntent.getActivity(
            context,
            0,
            Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE,
        )
        notes.notify(
            NOTE,
            Notification.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_wake)
                .setContentTitle(context.getString(R.string.aside_title))
                .setContentText(context.getString(R.string.aside_text, app))
                .setContentIntent(open)
                .setAutoCancel(true)
                .build(),
        )
    }

    fun clear() = notes.cancel(NOTE)

    private companion object {
        const val CHANNEL = "aside"
        const val NOTE = 2
    }
}
