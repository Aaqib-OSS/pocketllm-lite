package app.blorple.control

import android.accessibilityservice.AccessibilityService
import android.annotation.SuppressLint
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
import android.location.LocationManager
import android.media.AudioManager
import android.os.BatteryManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.provider.AlarmClock
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.text.format.DateFormat
import android.view.KeyEvent
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * One command after the wake word or the side button: listens, shows what it heard with time to
 * take it back, and then does it.
 *
 * A locked phone stays locked. Only a [QuickAction] runs there, except going home; everything
 * else waits until the user has unlocked the phone themself.
 */
class VoiceCommand(
    private val service: PhoneControlService,
    private val bar: PhoneControlOverlay,
    /** Gets a task for the model. */
    private val onTask: (String) -> Unit,
    /** Gets the last words to show, or null, and whether it went well. */
    private val onEnd: (String?, Boolean) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())
    private val keyguard = service.getSystemService(KeyguardManager::class.java)
    private var speech: SpeechRecognizer? = null
    private var ears: Ears? = null
    private var voice: TextToSpeech? = null
    private var unlock: BroadcastReceiver? = null
    private var ended = false

    /** What was said before the user muted the microphone. */
    private var kept = ""
    private var words = ""
    private var muted = false

    private val isLocked get() = keyguard.isKeyguardLocked

    fun start() {
        wakeScreen()
        if (!SpeechRecognizer.isRecognitionAvailable(service)) {
            return end(service.getString(R.string.voice_none), false)
        }
        bar.listen(onSaid = ::said, onMute = ::mute)
        hear()
    }

    private fun hear() {
        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
            )
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, Locale.getDefault().toLanguageTag())
            .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        val now = Ears()
        ears = now
        speech = SpeechRecognizer.createSpeechRecognizer(service).apply {
            setRecognitionListener(now)
            startListening(intent)
        }
        // Some speech services never answer.
        endIn(15_000)
    }

    private fun endIn(millis: Long) {
        main.removeCallbacksAndMessages(null)
        main.postDelayed({ end(null, false) }, millis)
    }

    /** Turns the microphone off, or on again to go on with the sentence. */
    private fun mute() {
        muted = !muted
        bar.muted(muted)
        if (!muted) return hear()
        kept = words
        // A new one is made to go on: some services stay busy after this.
        deafen()
        endIn(60_000)
    }

    /** Stops hearing. What is still on its way from the speech service no longer counts. */
    private fun deafen() {
        ears = null
        speech?.destroy()
        speech = null
    }

    /** The user does not want to wait until the silence is noticed. */
    private fun said() {
        if (muted) return finish(kept)
        bar.thinks()
        speech?.stopListening()
    }

    /** Shows [said] long enough to read it and take it back, and does it. */
    private fun finish(said: String) {
        main.removeCallbacksAndMessages(null)
        deafen()
        bar.thinks(said)
        main.postDelayed({ run(said) }, 1100)
    }

    /** Ends without a word, whatever is going on. */
    fun cancel() = end(null, false)

    private fun end(text: String?, ok: Boolean) {
        if (ended) return
        ended = true
        close()
        onEnd(text, ok)
    }

    private fun close() {
        main.removeCallbacksAndMessages(null)
        deafen()
        voice?.shutdown()
        voice = null
        unlock?.let(service::unregisterReceiver)
        unlock = null
    }

    private inner class Ears : RecognitionListener {
        private val gone get() = ears !== this

        override fun onRmsChanged(rmsdB: Float) {
            if (!gone) bar.level((rmsdB / 10f).coerceIn(0f, 1f))
        }

        override fun onPartialResults(partial: Bundle?) {
            if (gone) return
            all(partial)?.let {
                words = it
                bar.hears(it)
            }
        }

        override fun onEndOfSpeech() {
            if (!gone) bar.thinks()
        }

        override fun onResults(results: Bundle?) {
            if (!gone) all(results)?.let(::finish) ?: end(null, false)
        }

        override fun onError(error: Int) {
            if (gone) return
            when (error) {
                // Silence after the microphone was on again ends the sentence.
                SpeechRecognizer.ERROR_NO_MATCH, SpeechRecognizer.ERROR_SPEECH_TIMEOUT ->
                    if (kept.isEmpty()) end(null, false) else finish(kept)
                else -> end(service.getString(R.string.voice_none), false)
            }
        }

        /** The words before the pause and those in [from]. */
        private fun all(from: Bundle?): String? {
            val new = from?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()?.trim().orEmpty()
            return listOf(kept, new).filter { it.isNotEmpty() }.joinToString(" ").takeIf { it.isNotEmpty() }
        }

        override fun onReadyForSpeech(params: Bundle?) = Unit
        override fun onBeginningOfSpeech() = Unit
        override fun onBufferReceived(buffer: ByteArray?) = Unit
        override fun onEvent(eventType: Int, params: Bundle?) = Unit
    }

    private fun run(said: String) {
        val locked = isLocked
        if (locked && !WakeStore(service).whenLocked) return end(null, false)
        QuickAction.of(said)?.takeUnless { locked && it == QuickAction.Home }?.let { action ->
            val reply = try {
                perform(action)
            } catch (_: Exception) {
                null // This phone cannot do it here; the model may find a way.
            }
            if (reply != null) return answer(reply)
        }
        if (!locked) return task(said)
        // It goes on by itself once the user has unlocked the phone.
        bar.waitFor("$said\n\n${service.getString(R.string.voice_unlock)}")
        unlock = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                unlock?.let(service::unregisterReceiver)
                unlock = null
                main.removeCallbacksAndMessages(null)
                run(said)
            }
        }.also { service.registerReceiver(it, IntentFilter(Intent.ACTION_USER_PRESENT)) }
        main.postDelayed({ end(null, false) }, 60_000)
    }

    private fun task(said: String) {
        if (ended) return
        ended = true
        close()
        onTask(said)
    }

    /** Shows [text] and says it, since the user may be across the room. */
    private fun answer(text: String) {
        bar.answers(text)
        voice = TextToSpeech(service) { status ->
            val speaker = voice
            if (status != TextToSpeech.SUCCESS || speaker == null) return@TextToSpeech
            speaker.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(id: String?) = Unit
                override fun onDone(id: String?) {
                    main.post { end(text, true) }
                }

                @Deprecated("Android still calls it.")
                override fun onError(id: String?) {
                    main.post { end(text, true) }
                }
            })
            speaker.speak(text, TextToSpeech.QUEUE_FLUSH, null, "answer")
        }
        main.postDelayed({ end(text, true) }, 6_000)
    }

    /** Does [action] and returns what to say, or null when it is a task after all. */
    private fun perform(action: QuickAction): String? {
        val sound = service.getSystemService(AudioManager::class.java)
        fun volume(direction: Int) = repeat(if (direction == AudioManager.ADJUST_MUTE) 1 else 3) {
            sound.adjustStreamVolume(AudioManager.STREAM_MUSIC, direction, AudioManager.FLAG_SHOW_UI)
        }

        fun media(key: Int) {
            for (press in listOf(KeyEvent.ACTION_DOWN, KeyEvent.ACTION_UP)) {
                sound.dispatchMediaKeyEvent(KeyEvent(press, key))
            }
        }
        when (action) {
            QuickAction.Time -> return DateFormat.getTimeFormat(service).format(Date())
            QuickAction.Battery -> {
                val power = service.getSystemService(BatteryManager::class.java)
                return "${power.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)}%"
            }
            is QuickAction.Light -> light(action.on)
            is QuickAction.Volume ->
                volume(if (action.up) AudioManager.ADJUST_RAISE else AudioManager.ADJUST_LOWER)
            QuickAction.Mute -> volume(AudioManager.ADJUST_MUTE)
            QuickAction.Play -> media(KeyEvent.KEYCODE_MEDIA_PLAY)
            QuickAction.Pause -> media(KeyEvent.KEYCODE_MEDIA_PAUSE)
            QuickAction.Home ->
                if (!service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)) return null
            is QuickAction.Check -> {
                if (isOn(action.setting) != action.on) return null
                val text = if (action.on) R.string.voice_already_on else R.string.voice_already_off
                return service.getString(text, service.getString(nameOf(action.setting)))
            }
            QuickAction.Next -> media(KeyEvent.KEYCODE_MEDIA_NEXT)
            QuickAction.Previous -> media(KeyEvent.KEYCODE_MEDIA_PREVIOUS)
            // These say what was set, so that a misheard number is noticed.
            is QuickAction.Timer -> {
                clock(
                    Intent(AlarmClock.ACTION_SET_TIMER)
                        .putExtra(AlarmClock.EXTRA_LENGTH, action.seconds),
                )
                return inWords(action.seconds)
            }
            is QuickAction.Alarm -> {
                clock(
                    Intent(AlarmClock.ACTION_SET_ALARM)
                        .putExtra(AlarmClock.EXTRA_HOUR, action.hour)
                        .putExtra(AlarmClock.EXTRA_MINUTES, action.minute),
                )
                val time = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, action.hour)
                    set(Calendar.MINUTE, action.minute)
                }
                return DateFormat.getTimeFormat(service).format(time.time)
            }
        }
        return service.getString(R.string.voice_done)
    }

    private fun isOn(setting: QuickAction.Setting): Boolean {
        fun global(key: String) = Settings.Global.getInt(service.contentResolver, key)
        return when (setting) {
            // 2 is on in airplane mode, and 3 is Wi-Fi that airplane mode holds off.
            QuickAction.Setting.BLUETOOTH -> global(Settings.Global.BLUETOOTH_ON) in 1..2
            QuickAction.Setting.WIFI -> global(Settings.Global.WIFI_ON) in 1..2
            QuickAction.Setting.AIRPLANE -> global(Settings.Global.AIRPLANE_MODE_ON) != 0
            QuickAction.Setting.DARK -> service.resources.configuration.isNightModeActive
            QuickAction.Setting.SAVER ->
                service.getSystemService(PowerManager::class.java).isPowerSaveMode
            QuickAction.Setting.LOCATION ->
                service.getSystemService(LocationManager::class.java).isLocationEnabled
        }
    }

    private fun nameOf(setting: QuickAction.Setting) = when (setting) {
        QuickAction.Setting.BLUETOOTH -> R.string.setting_bluetooth
        QuickAction.Setting.WIFI -> R.string.setting_wifi
        QuickAction.Setting.AIRPLANE -> R.string.setting_airplane
        QuickAction.Setting.DARK -> R.string.setting_dark
        QuickAction.Setting.SAVER -> R.string.setting_saver
        QuickAction.Setting.LOCATION -> R.string.setting_location
    }

    /** "1 hour, 5 minutes" in the user's language. */
    private fun inWords(seconds: Int): String {
        val parts = listOf(
            seconds / 3600 to MeasureUnit.HOUR,
            seconds / 60 % 60 to MeasureUnit.MINUTE,
            seconds % 60 to MeasureUnit.SECOND,
        ).filter { it.first > 0 }.map { (count, unit) -> Measure(count, unit) }
        return MeasureFormat.getInstance(Locale.getDefault(), MeasureFormat.FormatWidth.WIDE)
            .formatMeasures(*parts.toTypedArray())
    }

    private fun clock(intent: Intent) = service.startActivity(
        intent.putExtra(AlarmClock.EXTRA_SKIP_UI, true).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
    )

    private fun light(on: Boolean) {
        val cameras = service.getSystemService(CameraManager::class.java)
        val withLight = cameras.cameraIdList.first {
            cameras.getCameraCharacteristics(it)[CameraCharacteristics.FLASH_INFO_AVAILABLE] == true
        }
        cameras.setTorchMode(withLight, on)
    }

    /** Shows the bar when the wake word came while the screen was off. */
    @SuppressLint("WakelockTimeout")
    private fun wakeScreen() {
        val power = service.getSystemService(PowerManager::class.java)
        if (power.isInteractive) return
        @Suppress("DEPRECATION")
        power.newWakeLock(
            PowerManager.SCREEN_BRIGHT_WAKE_LOCK or PowerManager.ACQUIRE_CAUSES_WAKEUP,
            "blorple:wake",
        ).acquire(8_000)
    }
}
