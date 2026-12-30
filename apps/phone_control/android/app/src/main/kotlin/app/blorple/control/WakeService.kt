package app.blorple.control

import android.Manifest
import android.annotation.SuppressLint
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import java.io.DataInputStream
import java.io.DataOutputStream
import java.io.File

/** What the user chose about the wake word, and how they say it. */
class WakeStore(private val context: Context) {
    private val settings = context.getSharedPreferences("wake", Context.MODE_PRIVATE)
    private val file get() = File(context.noBackupFilesDir, "wake_voice")

    var on: Boolean
        get() = settings.getBoolean("on", false)
        set(value) = settings.edit().putBoolean("on", value).apply()

    var words: String
        get() = settings.getString("words", null) ?: "Hello Blorple"
        set(value) = settings.edit().putString("words", value).apply()

    /** How readily it takes a sound for the wake word: -1, 0 or 1. */
    var ease: Int
        get() = settings.getInt("ease", 0)
        set(value) = settings.edit().putInt("ease", value.coerceIn(-1, 1)).apply()

    var whenLocked: Boolean
        get() = settings.getBoolean("when_locked", true)
        set(value) = settings.edit().putBoolean("when_locked", value).apply()

    val isTrained get() = file.exists()

    var voice: WakeVoice?
        get() = try {
            DataInputStream(file.inputStream().buffered()).use(WakeVoice::read)
        } catch (_: java.io.IOException) {
            null
        }
        set(value) {
            if (value == null) {
                file.delete()
                return
            }
            DataOutputStream(file.outputStream().buffered()).use(value::write)
        }
}

/** The microphone as this app uses it everywhere. The caller has permission. */
@SuppressLint("MissingPermission")
fun openMicrophone(): AudioRecord {
    val least = AudioRecord.getMinBufferSize(
        SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT,
    )
    return AudioRecord(
        MediaRecorder.AudioSource.VOICE_RECOGNITION,
        SAMPLE_RATE,
        AudioFormat.CHANNEL_IN_MONO,
        AudioFormat.ENCODING_PCM_16BIT,
        // A second of it, so that nothing is lost while the phone dozes.
        maxOf(least, SAMPLE_RATE * 2),
    )
}

fun mayRecord(context: Context) =
    context.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

/**
 * Listens for the wake word for as long as phone control and the wake word are
 * on. Sound is compared in memory and dropped: nothing is stored or sent.
 * Android shows its microphone sign and a notification the whole time.
 */
class WakeService : Service() {
    companion object {
        private const val CHANNEL = "wake"
        private const val ID = 71
        private const val TURN_OFF = "app.blorple.control.WAKE_OFF"

        /** A minute of nothing but zeros is a stuck microphone; opening it again helps. */
        private const val STUCK = SAMPLE_RATE * 60
        private const val ZERO: Short = 0

        /** How much sound is taken at once, while someone speaks and in a quiet room. */
        private const val ALERT = SAMPLE_RATE / 100 * 8
        private const val CALM = SAMPLE_RATE / 4

        @Volatile
        private var instance: WakeService? = null
        val isListening get() = instance != null

        private val bell = Object()

        /** The microphone is needed elsewhere for a moment. */
        @Volatile
        var resting = false
            set(value) {
                field = value
                ring()
            }

        /** The phone is locked, and the user wants no wake word then. */
        @Volatile
        private var locked = false

        /** Looks again whether to listen, after the screen went off or on. */
        fun look(context: Context) {
            locked = !WakeStore(context).whenLocked && !isInUse(context)
            ring()
        }

        private fun isInUse(context: Context) =
            context.getSystemService(PowerManager::class.java).isInteractive &&
                !context.getSystemService(KeyguardManager::class.java).isKeyguardLocked

        /** Wakes a thread that waits for the microphone. */
        private fun ring() = synchronized(bell) { bell.notifyAll() }

        /** Starts or stops listening, to match what the user chose. */
        fun sync(context: Context) {
            val store = WakeStore(context)
            look(context)
            val intent = Intent(context, WakeService::class.java)
            val wanted = store.on && store.isTrained && mayRecord(context) &&
                PhoneControlService.instance != null
            if (!wanted) {
                context.stopService(intent)
                return
            }
            try {
                context.startForegroundService(intent)
            } catch (e: IllegalStateException) {
                // Not allowed from the background here. Opening the app starts it.
                Log.w("WakeService", "Cannot start yet", e)
            }
        }
    }

    private val main = Handler(Looper.getMainLooper())

    /** Another number for each listening thread; an old one ends by itself. */
    @Volatile
    private var turn = 0

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val store = WakeStore(this)
        if (intent?.action == TURN_OFF) {
            store.on = false
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            startForeground(ID, notification(store), ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
        } catch (e: Exception) {
            // Android gives the microphone only to an app that was just used.
            Log.w("WakeService", "No microphone in the background", e)
            stopSelf()
            return START_NOT_STICKY
        }
        val voice = store.voice
        if (voice == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        instance = this
        val mine = ++turn
        val ease = store.ease * .03f
        Thread({ listen(mine, WakeWord(voice, ease)) }, "wake-word").start()
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        turn++
        ring()
        if (instance === this) instance = null
        super.onDestroy()
    }

    private fun listen(mine: Int, word: WakeWord) {
        android.os.Process.setThreadPriority(android.os.Process.THREAD_PRIORITY_BACKGROUND)
        val sound = ShortArray(CALM)
        while (mine == turn) {
            synchronized(bell) {
                while (mine == turn && (resting || locked)) bell.wait()
            }
            if (mine != turn) break
            val microphone = try {
                openMicrophone()
            } catch (_: IllegalArgumentException) {
                break
            }
            try {
                microphone.startRecording()
                var empty = 0
                while (mine == turn && !resting && !locked && empty < STUCK) {
                    // In a quiet room the phone wakes up four times a second for this.
                    val size = microphone.read(sound, 0, if (word.dozes) CALM else ALERT)
                    if (size <= 0) break
                    empty = if ((0 until size).all { sound[it] == ZERO }) empty + size else 0
                    if (!word.hear(sound, size)) continue
                    resting = true
                    main.post {
                        if (PhoneControlService.instance?.onWake() != true) resting = false
                    }
                }
            } catch (e: IllegalStateException) {
                Log.w("WakeService", "Microphone is busy", e)
            } finally {
                microphone.release()
            }
            if (!resting && !locked) Thread.sleep(500)
        }
    }

    private fun notification(store: WakeStore): Notification {
        val channel = NotificationChannel(
            CHANNEL,
            getString(R.string.voice_listening),
            NotificationManager.IMPORTANCE_LOW,
        )
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE,
        )
        val off = PendingIntent.getService(
            this,
            0,
            Intent(this, WakeService::class.java).setAction(TURN_OFF),
            PendingIntent.FLAG_IMMUTABLE,
        )
        return Notification.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_wake)
            .setContentTitle(getString(R.string.voice_say, store.words))
            .setContentIntent(open)
            .setOngoing(true)
            .addAction(Notification.Action.Builder(null, getString(R.string.voice_off), off).build())
            .apply {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
                }
            }
            .build()
    }
}
