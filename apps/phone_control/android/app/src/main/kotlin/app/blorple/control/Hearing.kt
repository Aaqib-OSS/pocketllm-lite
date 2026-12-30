package app.blorple.control

import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import androidx.annotation.RequiresApi
import java.util.Locale

/**
 * The speech recognizer for the next sentence. It is made when the bar opens,
 * so that it is there when the user speaks. The phone understands by itself
 * where Android has the user's language installed, which needs no network.
 */
class Hearing(private val context: Context) {
    private companion object {
        /** The installed language to use for one of the user's, or null when there is none. */
        val installed = HashMap<String, String?>()
    }

    private val language get() = Locale.getDefault().toLanguageTag()
    private val onPhone get() = installed[language]
    private var ready: SpeechRecognizer? = null

    /** Whether [ready] is the one that works without a network. */
    private var readyOnPhone = false

    fun prepare() {
        if (ready != null || !SpeechRecognizer.isRecognitionAvailable(context)) return
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            ready = SpeechRecognizer.createSpeechRecognizer(context)
            readyOnPhone = false
            return
        }
        val wanted = language
        val canAsk = wanted !in installed && SpeechRecognizer.isOnDeviceRecognitionAvailable(context)
        make(onPhone = canAsk || onPhone != null)
        // This also connects to the speech service, which takes a while.
        val asked = ready ?: return
        try {
            asked.checkRecognitionSupport(request(), context.mainExecutor, Answer(asked, wanted, canAsk))
        } catch (_: RuntimeException) {
            if (canAsk) installed[wanted] = null
            close()
        }
    }

    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private inner class Answer(
        private val asked: SpeechRecognizer,
        private val wanted: String,
        private val first: Boolean,
    ) : RecognitionSupportCallback {
        override fun onSupportResult(support: RecognitionSupport) =
            know(match(wanted, support.installedOnDeviceLanguages))

        override fun onError(error: Int) = know(null)

        private fun know(tag: String?) {
            if (!first) return
            installed[wanted] = tag
            if (ready !== asked) return asked.destroy()
            // The usual service then, for the next sentence.
            if (tag == null) {
                close()
                prepare()
            }
        }
    }

    @RequiresApi(Build.VERSION_CODES.S)
    private fun make(onPhone: Boolean) {
        ready = if (onPhone) {
            SpeechRecognizer.createOnDeviceSpeechRecognizer(context)
        } else {
            SpeechRecognizer.createSpeechRecognizer(context)
        }
        readyOnPhone = onPhone
    }

    /** What to listen for. */
    fun request(): Intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        .putExtra(RecognizerIntent.EXTRA_LANGUAGE, onPhone ?: language)
        .putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        // No dictionary has this word. Androids before 13 ignore it.
        .putStringArrayListExtra(RecognizerIntent.EXTRA_BIASING_STRINGS, arrayListOf("Blorple"))

    /** One for a sentence. Whoever takes it destroys it. */
    fun take(): SpeechRecognizer {
        val usesPhone = onPhone != null
        if (readyOnPhone != usesPhone) {
            // One that is still being asked what it understands ends after that.
            if (language in installed) ready?.destroy()
            ready = null
        }
        if (ready == null && usesPhone && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) make(onPhone = true)
        return (ready ?: SpeechRecognizer.createSpeechRecognizer(context)).also { ready = null }
    }

    /** The phone did not understand by itself. False when it was not asked to. */
    fun fallBack(): Boolean {
        if (onPhone == null) return false
        installed[language] = null
        return true
    }

    fun close() {
        ready?.destroy()
        ready = null
    }
}

/** The one of [installed] that understands [wanted], or null. */
internal fun match(wanted: String, installed: List<String>): String? {
    val tags = installed.map { it.replace('_', '-') }
    tags.firstOrNull { it.equals(wanted, ignoreCase = true) }?.let { return it }
    val language = wanted.substringBefore('-').lowercase()
    // Its regions are written, and often spoken, differently.
    if (language == "zh") return null
    return tags.firstOrNull { it.substringBefore('-').lowercase() == language }
}

/** Says short answers aloud. The voice takes a moment to start, so it stays for a while. */
class Speaker(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())
    private var voice: TextToSpeech? = null
    private var ready = false
    private var next: (() -> Unit)? = null
    private var done: (() -> Unit)? = null
    private val leave = Runnable(::close)

    /** Gets the voice ready for an answer that will come. */
    fun warmUp() {
        main.removeCallbacks(leave)
        main.postDelayed(leave, KEEP)
        if (voice != null) return
        voice = TextToSpeech(context) { status ->
            // It can answer before the line above is through.
            main.post {
                if (status != TextToSpeech.SUCCESS) return@post close()
                ready = true
                next?.also { next = null }?.invoke()
            }
        }.apply {
            setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                override fun onStart(id: String?) = Unit
                override fun onDone(id: String?) = over()

                @Deprecated("Android still calls it.")
                override fun onError(id: String?) = over()
            })
        }
    }

    private fun over() {
        main.post { done?.also { done = null }?.invoke() }
    }

    /** Says [text], and calls [then] after it unless [stop] comes first. */
    fun say(text: String, then: () -> Unit) {
        warmUp()
        done = then
        val speak = { voice?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "answer") }
        if (ready) speak() else next = { speak() }
    }

    fun stop() {
        next = null
        done = null
        if (ready) voice?.stop()
    }

    fun close() {
        main.removeCallbacks(leave)
        voice?.shutdown()
        voice = null
        ready = false
    }

    private companion object {
        const val KEEP = 60_000L
    }
}
