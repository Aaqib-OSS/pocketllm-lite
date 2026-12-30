package app.blorple.control

import android.annotation.SuppressLint
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.speech.RecognitionListener
import android.speech.SpeechRecognizer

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
    private val hearing: Hearing,
    private val speaker: Speaker,
    /** Gets a task for the model. */
    private val onTask: (String) -> Unit,
    /** Gets the last words to show, or null, and whether it went well. */
    private val onEnd: (String?, Boolean) -> Unit,
) {
    private val main = Handler(Looper.getMainLooper())
    private val keyguard = service.getSystemService(KeyguardManager::class.java)
    private var speech: SpeechRecognizer? = null
    private var ears: Ears? = null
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
        val now = Ears()
        ears = now
        speech = hearing.take().apply {
            setRecognitionListener(now)
            startListening(hearing.request())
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
        val small = QuickAction.of(said)
        if (small != null) speaker.warmUp()
        main.postDelayed({ run(said) }, if (small?.isHarmless == true) 350 else 1100)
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
        speaker.stop()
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
                else -> {
                    // What the phone understands by itself can fail where the
                    // usual service works.
                    if (words == kept && hearing.fallBack()) {
                        deafen()
                        return hear()
                    }
                    end(service.getString(R.string.voice_none), false)
                }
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
            QuickRun(service).tryTo(action)?.let { return answer(it) }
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
        speaker.say(text) { end(text, true) }
        main.postDelayed({ end(text, true) }, 6_000)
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
