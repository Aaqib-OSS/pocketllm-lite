package app.blorple.control

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/** Sets the wake word up: permission, a few recordings, and the choices. */
class WakeHandler(private val app: Context) : MethodChannel.MethodCallHandler {
    private val store = WakeStore(app)
    private val main = Handler(Looper.getMainLooper())
    private val work = Executors.newSingleThreadExecutor()
    private val recordings = mutableListOf<Recording>()

    /** The last one that sounded different from [recordings]. */
    private var different: Recording? = null
    private var asking: MethodChannel.Result? = null

    /** The user is saying the words for it, so the microphone is taken. */
    private var open = false

    @Volatile
    private var recording = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "state" -> result.success(state())
            "allow" -> allow(result)
            "begin" -> {
                open = true
                work.execute { startOver() }
                WakeService.resting = true
                result.success(null)
            }
            "record" -> work.execute {
                val outcome = try {
                    record()
                } catch (_: Exception) {
                    "busy"
                }
                main.post {
                    result.success(mapOf("outcome" to outcome, "count" to recordings.size))
                }
            }
            "learn" -> work.execute {
                store.voice = WakeVoice(recordings.flatMap { it.patterns })
                startOver()
                store.words = call.argument<String>("words").orEmpty()
                store.on = true
                main.post {
                    done()
                    result.success(state())
                }
            }
            // Leaves everything as it was before "begin".
            "leave" -> {
                recording = false
                work.execute { startOver() }
                done()
                result.success(null)
            }
            "set" -> {
                call.argument<Boolean>("on")?.let { store.on = it }
                call.argument<Int>("ease")?.let { store.ease = it }
                call.argument<Boolean>("whenLocked")?.let { store.whenLocked = it }
                WakeService.sync(app)
                result.success(state())
            }
            "forget" -> {
                store.on = false
                store.voice = null
                WakeService.sync(app)
                result.success(state())
            }
            else -> result.notImplemented()
        }
    }

    private fun startOver() {
        recordings.clear()
        different = null
    }

    private fun done() {
        open = false
        WakeService.resting = false
        WakeService.sync(app)
    }

    /** The screen is gone, also in the middle of the setup. */
    fun leave() {
        if (!open) return
        recording = false
        work.execute { startOver() }
        done()
    }

    fun close() {
        leave()
        work.shutdown()
    }

    private fun state() = mapOf(
        "on" to store.on,
        "trained" to store.isTrained,
        "words" to store.words,
        "ease" to store.ease,
        "whenLocked" to store.whenLocked,
    )

    private fun allow(result: MethodChannel.Result) {
        if (mayRecord(app)) return result.success(true)
        val screen = PhoneControlHandler.screen
        if (asking != null || screen == null) return result.success(false)
        asking = result
        val wanted = mutableListOf(Manifest.permission.RECORD_AUDIO)
        // For the note that says it listens, with its button to turn that off.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            wanted += Manifest.permission.POST_NOTIFICATIONS
        }
        screen.requestPermissions(wanted.toTypedArray(), REQUEST)
    }

    fun onPermissions(requestCode: Int): Boolean {
        if (requestCode != REQUEST) return false
        asking?.success(
            app.checkSelfPermission(Manifest.permission.RECORD_AUDIO) ==
                PackageManager.PERMISSION_GRANTED,
        )
        asking = null
        return true
    }

    /** Records until the user has said it and is quiet again. */
    private fun record(): String {
        val sound = ShortArray(SAMPLE_RATE * MOST_SECONDS)
        var size = 0
        val utterance = Utterance()
        val microphone = openMicrophone()
        recording = true
        try {
            microphone.startRecording()
            while (recording && size < sound.size && !utterance.ended) {
                val read = microphone.read(sound, size, minOf(1280, sound.size - size))
                if (read <= 0) return "busy"
                utterance.add(sound.copyOfRange(size, size + read))
                size += read
            }
        } finally {
            microphone.release()
        }
        if (!recording) return "busy"
        recording = false
        if (!utterance.heard) return "quiet"
        val part = WakeVoice.spoken(sound.copyOf(size)) ?: return "short"
        // Nobody says it that slowly: this was noise.
        if (part.size > SAMPLE_RATE * 3) return "quiet"
        val spoken = Recording(part)
        if (recordings.isNotEmpty() && !same(spoken, recordings)) {
            val before = different
            different = spoken
            // When two in a row are alike, the first one was the odd one out.
            if (recordings.size > 1 || before == null || !same(spoken, listOf(before))) {
                return "different"
            }
            recordings[0] = before
        }
        different = null
        recordings += spoken
        return "ok"
    }

    private fun same(one: Recording, others: List<Recording>): Boolean {
        val heard = ArrayList<SoundFrame>()
        SoundFrames().add(one.sound) { heard += it }
        return WakeVoice(others.flatMap { it.patterns }).distance(heard) <= SAME
    }

    /** What was said, and what is learned from it, once. */
    private class Recording(val sound: ShortArray) {
        val patterns by lazy { WakeVoice.patternsOf(sound) }
    }

    private companion object {
        const val REQUEST = 7411
        const val MOST_SECONDS = 5

        /** Recordings further apart than this are not the same words. */
        const val SAME = .5f
    }
}
