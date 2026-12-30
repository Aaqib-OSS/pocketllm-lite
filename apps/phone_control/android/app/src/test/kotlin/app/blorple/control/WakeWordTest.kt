package app.blorple.control

import java.io.ByteArrayInputStream
import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.DataOutputStream
import java.util.Random
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class WakeWordTest {
    /** Buzzes with two moving tones on top: as clear as vowels, and repeatable. */
    private fun word(vararg vowels: Pair<Int, Int>, pitch: Double = 120.0): ShortArray {
        val each = SAMPLE_RATE * 18 / 100
        return ShortArray(each * vowels.size) { i ->
            val (low, high) = vowels[i / each]
            var sum = 0.0
            var harmonic = pitch
            while (harmonic < 4000) {
                val near = listOf(low, high).sumOf { 1 / (1 + ((harmonic - it) / 90).let { d -> d * d }) }
                sum += near * sin(2 * PI * harmonic * i / SAMPLE_RATE)
                harmonic += pitch
            }
            (sum * 5000).toInt().coerceIn(-32768, 32767).toShort()
        }
    }

    private val wake = arrayOf(500 to 1900, 450 to 800, 700 to 1200, 300 to 2300, 640 to 1000)
    private val other = arrayOf(300 to 2300, 700 to 1200, 300 to 900, 600 to 1700, 280 to 2200)

    private fun inQuiet(sound: ShortArray): ShortArray {
        val random = Random(7)
        val before = SAMPLE_RATE
        return ShortArray(sound.size + before * 2) {
            val said = sound.getOrElse(it - before) { 0 }
            (said + random.nextGaussian() * 25).toInt().coerceIn(-32768, 32767).toShort()
        }
    }

    private fun voice() = WakeVoice.learn(
        listOf(112.0, 118.0, 124.0).map { WakeVoice.spoken(inQuiet(word(*wake, pitch = it)))!! },
    )

    @Test
    fun hearsItsWordOnceAndNothingElse() {
        val listener = WakeWord(voice())
        val sounds = inQuiet(word(*wake, pitch = 121.0)).toList().chunked(1280)
        assertEquals(1, sounds.count { listener.hear(it.toShortArray()) })
        assertFalse(WakeWord(voice()).hear(inQuiet(word(*other))))
        assertFalse(WakeWord(voice()).hear(inQuiet(ShortArray(0))))
    }

    @Test
    fun hearsItsWordAfterAMicrophoneThatStartsWithPureSilence() {
        val sound = ShortArray(SAMPLE_RATE) + inQuiet(word(*wake, pitch = 121.0))
        assertTrue(WakeWord(voice()).hear(sound))
        assertFalse(WakeWord(voice()).hear(ShortArray(SAMPLE_RATE) + inQuiet(word(*other))))
    }

    @Test
    fun noticesTheEndAlsoWhenTheBackgroundBecomesLouder() {
        fun noise(level: Int) = Random(3).let { random ->
            ShortArray(SAMPLE_RATE) { (random.nextGaussian() * level).toInt().toShort() }
        }
        val utterance = Utterance()
        for (part in listOf(noise(2), noise(45))) utterance.add(part)
        assertFalse(utterance.ended)
        utterance.add(word(*wake))
        assertTrue(utterance.heard)
        assertFalse(utterance.ended)
        utterance.add(noise(45))
        assertTrue(utterance.ended)
    }

    @Test
    fun keepsWhatItLearned() {
        val saved = ByteArrayOutputStream()
        voice().write(DataOutputStream(saved))
        val again = WakeVoice.read(DataInputStream(ByteArrayInputStream(saved.toByteArray())))!!
        assertTrue(WakeWord(again).hear(inQuiet(word(*wake))))
    }

    /** A long quiet room, in which it dozes, before the word and between two. */
    @Test
    fun wakesUpForItsWordAndDozesAgain() {
        val voice = voice()
        val listener = WakeWord(voice)
        val random = Random(5)
        fun room(seconds: Int) = ShortArray(SAMPLE_RATE * seconds) { (random.nextGaussian() * 25).toInt().toShort() }
        fun heard(sound: ShortArray) = sound.toList().chunked(1280).count { listener.hear(it.toShortArray()) }
        fun inRoom(word: ShortArray) = room(1).let { noise ->
            ShortArray(word.size) { (word[it] + noise[it % noise.size]).coerceIn(-32768, 32767).toShort() }
        }
        assertEquals(0, heard(room(6)))
        assertTrue(listener.dozes)
        assertEquals(1, heard(inRoom(word(*wake, pitch = 121.0)) + room(1)))
        assertEquals(0, heard(room(5)))
        assertTrue(listener.dozes)
        assertEquals(0, heard(inRoom(word(*other)) + room(4)))
        assertTrue(listener.dozes)
        assertEquals(1, heard(inRoom(word(*wake, pitch = 116.0)) + room(1)))
    }

    @Test
    fun findsTheSameFrequenciesAsTheSlowWay() {
        val random = Random(9)
        val sound = FloatArray(512) { (random.nextGaussian() + sin(it * .3)).toFloat() }
        val power = Spectrum().of(sound)
        assertEquals(257, power.size)
        for (k in power.indices) {
            val re = sound.indices.sumOf { sound[it] * cos(2 * PI * k * it / 512) }
            val im = sound.indices.sumOf { sound[it] * sin(2 * PI * k * it / 512) }
            assertEquals(re * re + im * im, power[k].toDouble(), .05)
        }
    }

    @Test
    fun refusesSilenceAndVeryShortWords() {
        assertNull(WakeVoice.spoken(ShortArray(0)))
        assertNull(WakeVoice.spoken(inQuiet(word(500 to 1900))))
    }
}
