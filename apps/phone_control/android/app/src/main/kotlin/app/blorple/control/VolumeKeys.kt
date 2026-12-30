package app.blorple.control

import android.accessibilityservice.AccessibilityService
import android.app.KeyguardManager
import android.content.Context
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.view.KeyEvent

/** Tells both volume buttons at once from one of them. */
class BothKeys {
    enum class Then { PASS, OPEN, KEEP }

    /** The button that Android knows is down, and since when. */
    private var first: Boolean? = null
    private var firstAt = 0L

    /** The button that Android does not know is down. */
    private var kept: Boolean? = null

    /** What to do with the button for louder, or the other one, that went down or came up at [now]. */
    fun key(louder: Boolean, down: Boolean, now: Long): Then {
        if (kept == louder) {
            if (!down) kept = null
            return Then.KEEP
        }
        if (!down) {
            if (first == louder) first = null
        } else if (kept == null && first == !louder && now - firstAt <= TOGETHER) {
            kept = louder
            return Then.OPEN
        } else if (first != louder) {
            first = louder
            firstAt = now
        }
        return Then.PASS
    }

    companion object {
        const val TOGETHER = 400L
    }
}

/**
 * Opens the bar when both volume buttons are pressed at once. It is off until
 * the user wants it: only then does Android show this service the phone's
 * buttons, and it looks at no others.
 */
class VolumeKeys(private val service: AccessibilityService, private val open: () -> Unit) {
    companion object {
        private val STREAMS = intArrayOf(
            AudioManager.STREAM_MUSIC,
            AudioManager.STREAM_RING,
            AudioManager.STREAM_NOTIFICATION,
            AudioManager.STREAM_ALARM,
            AudioManager.STREAM_VOICE_CALL,
        )

        /** Android needs a moment to change the volume. */
        private const val SETTLE_MILLIS = 150L

        private fun settings(context: Context) =
            context.getSharedPreferences("volume", Context.MODE_PRIVATE)

        fun isWanted(context: Context) = settings(context).getBoolean("on", false)

        fun want(context: Context, on: Boolean) =
            settings(context).edit().putBoolean("on", on).apply()
    }

    private val sound = service.getSystemService(AudioManager::class.java)
    private val main = Handler(Looper.getMainLooper())
    private val keys = BothKeys()
    private var before = IntArray(0)
    private var opened = false

    /** Whether the button was for this and Android should not use it. */
    fun take(event: KeyEvent): Boolean {
        val louder = when (event.keyCode) {
            KeyEvent.KEYCODE_VOLUME_UP -> true
            KeyEvent.KEYCODE_VOLUME_DOWN -> false
            else -> return false
        }
        val down = event.action == KeyEvent.ACTION_DOWN
        val then = keys.key(louder, down, event.eventTime)
        if (then == BothKeys.Then.PASS) {
            if (!down) {
                if (opened) restore()
                opened = false
            } else if (!opened && event.repeatCount == 0) {
                before = IntArray(STREAMS.size) { sound.getStreamVolume(STREAMS[it]) }
            }
            return false
        }
        if (then == BothKeys.Then.OPEN) {
            if (service.getSystemService(KeyguardManager::class.java).isKeyguardLocked) return true
            opened = true
            restore()
            open()
        }
        return true
    }

    /** The first of the two buttons changed the volume by a step. */
    private fun restore() {
        val was = before
        main.postDelayed({
            for ((i, stream) in STREAMS.withIndex()) {
                if (sound.getStreamVolume(stream) == was[i]) continue
                try {
                    sound.setStreamVolume(stream, was[i], 0)
                } catch (_: SecurityException) {
                    // Do not disturb guards this one.
                }
            }
        }, SETTLE_MILLIS)
    }
}
