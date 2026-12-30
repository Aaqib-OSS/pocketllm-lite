package app.blorple.control

import java.io.DataInputStream
import java.io.DataOutputStream
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.log10
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.sin
import kotlin.math.sqrt

/** Sound is 16 kHz, one channel, 16 bits everywhere here. */
const val SAMPLE_RATE = 16_000

private const val HOP = 160
private const val WINDOW = 400
private const val FFT = 512
private const val HALF = FFT / 2
private const val BANDS = 32
private const val SHAPES = 13

/**
 * A room at night. Microphones that are just starting or cancel noise deliver
 * pure silence, against which any room would sound loud.
 */
private const val HUSH = 1e-3f

/** One hundredth of a second of sound: its [shape] and how loud it is. */
class SoundFrame(val shape: FloatArray, val loudness: Float)

/** How strong each frequency is in [FFT] values of sound. */
internal class Spectrum {
    private companion object {
        val twiddleCos = FloatArray(HALF) { cos(2 * PI * it / FFT).toFloat() }
        val twiddleSin = FloatArray(HALF) { -sin(2 * PI * it / FFT).toFloat() }
    }

    private val real = FloatArray(HALF)
    private val imaginary = FloatArray(HALF)
    private val power = FloatArray(HALF + 1)

    fun of(sound: FloatArray): FloatArray {
        // A Fourier transform expects two numbers per value and sound has one,
        // so every other value takes that place, and half the size is enough.
        for (i in 0 until HALF) {
            real[i] = sound[i * 2]
            imaginary[i] = sound[i * 2 + 1]
        }
        transform()
        powers()
        return power
    }

    /** A Fourier transform in place. */
    private fun transform() {
        var j = 0
        for (i in 1 until HALF) {
            var bit = HALF shr 1
            while (j and bit != 0) {
                j = j xor bit
                bit = bit shr 1
            }
            j = j or bit
            if (i < j) {
                real[i] = real[j].also { real[j] = real[i] }
                imaginary[i] = imaginary[j].also { imaginary[j] = imaginary[i] }
            }
        }
        var size = 2
        while (size <= HALF) {
            val half = size / 2
            val stride = FFT / size
            for (start in 0 until HALF step size) {
                for (k in 0 until half) {
                    val c = twiddleCos[k * stride]
                    val s = twiddleSin[k * stride]
                    val a = start + k
                    val b = a + half
                    val re = real[b] * c - imaginary[b] * s
                    val im = real[b] * s + imaginary[b] * c
                    real[b] = real[a] - re
                    imaginary[b] = imaginary[a] - im
                    real[a] += re
                    imaginary[a] += im
                }
            }
            size *= 2
        }
    }

    /** Takes the two halves apart again: how strong each frequency is. */
    private fun powers() {
        power[0] = (real[0] + imaginary[0]).let { it * it }
        power[HALF] = (real[0] - imaginary[0]).let { it * it }
        for (k in 1 until HALF) {
            val m = HALF - k
            val evenRe = (real[k] + real[m]) / 2
            val evenIm = (imaginary[k] - imaginary[m]) / 2
            val oddRe = (imaginary[k] + imaginary[m]) / 2
            val oddIm = (real[m] - real[k]) / 2
            val re = evenRe + oddRe * twiddleCos[k] - oddIm * twiddleSin[k]
            val im = evenIm + oddRe * twiddleSin[k] + oddIm * twiddleCos[k]
            power[k] = re * re + im * im
        }
    }
}

/**
 * Turns sound into frames that say how it sounds and little about how loud or
 * how far away it is: each band is compared with its own recent past (PCEN).
 */
class SoundFrames {
    private companion object {
        val window = FloatArray(WINDOW) {
            (.5 - .5 * cos(2 * PI * it / (WINDOW - 1))).toFloat()
        }

        /** Triangles from 120 to 7000 Hz, as wide as the ear hears them. */
        val bands: Array<FloatArray> = run {
            fun mel(hz: Double) = 2595 * log10(1 + hz / 700)
            fun hz(mel: Double) = 700 * (10.0.pow(mel / 2595) - 1)
            val from = mel(120.0)
            val step = (mel(7000.0) - from) / (BANDS + 1)
            val edges = DoubleArray(BANDS + 2) { hz(from + it * step) }
            Array(BANDS) { band ->
                FloatArray(FFT / 2 + 1) { bin ->
                    val f = bin * SAMPLE_RATE.toDouble() / FFT
                    val up = (f - edges[band]) / (edges[band + 1] - edges[band])
                    val down = (edges[band + 2] - f) / (edges[band + 2] - edges[band + 1])
                    max(0.0, min(up, down)).toFloat()
                }
            }
        }

        /** Outside these a band weighs nothing. */
        val firstBin = IntArray(BANDS) { band -> bands[band].indexOfFirst { it > 0f } }
        val lastBin = IntArray(BANDS) { band -> bands[band].indexOfLast { it > 0f } }

        val cosines = Array(SHAPES) { shape ->
            FloatArray(BANDS) { band ->
                (sqrt(2.0 / BANDS) * cos(PI * (shape + 1) * (band + .5) / BANDS)).toFloat()
            }
        }
        val ROOT_TWO = sqrt(2f)
    }

    private val held = FloatArray(WINDOW)
    private var filled = 0
    private val smooth = FloatArray(BANDS)
    private var frames = 0
    private val windowed = FloatArray(FFT)
    private val spectrum = Spectrum()
    private val energy = FloatArray(BANDS)
    private val level = FloatArray(BANDS)

    fun add(sound: ShortArray, count: Int = sound.size, onFrame: (SoundFrame) -> Unit) {
        for (i in 0 until count) {
            held[filled++] = sound[i] / 32768f
            if (filled < WINDOW) continue
            onFrame(frame())
            held.copyInto(held, 0, HOP, WINDOW)
            filled = WINDOW - HOP
        }
    }

    private fun frame(): SoundFrame {
        for (i in 0 until WINDOW) windowed[i] = held[i] * window[i]
        val power = spectrum.of(windowed)
        var total = 0f
        for (band in 0 until BANDS) {
            val weights = bands[band]
            var sum = 0f
            for (bin in firstBin[band]..lastBin[band]) sum += weights[bin] * power[bin]
            energy[band] = sum
            total += sum
        }
        // The first moments set the level fast, later ones slowly.
        val pace = max(.025f, 1f / (frames + 1))
        frames++
        for (band in 0 until BANDS) {
            smooth[band] += pace * (energy[band] - smooth[band])
            level[band] = sqrt(energy[band] / (1e-9f + smooth[band]).pow(.98f) + 2f) - ROOT_TWO
        }
        val shape = FloatArray(SHAPES) { shape ->
            var sum = 0f
            for (band in 0 until BANDS) sum += cosines[shape][band] * level[band]
            sum
        }
        return SoundFrame(shape, ln(total + HUSH))
    }
}

/** Notices, while it is recorded, when something was said and has ended. */
class Utterance {
    private val frames = SoundFrames()
    private val loudness = ArrayList<Float>()

    /** Something was said, long enough to be a word. */
    var heard = false
        private set

    /** It is quiet again after that. */
    var ended = false
        private set

    fun add(sound: ShortArray) {
        frames.add(sound) { loudness += it.loudness }
        if (loudness.isEmpty()) return
        // Above the background, and near the loudest part: the background may
        // have become louder meanwhile.
        val loud = max(loudness.min() + 3.5f, loudness.max() - 6.5f)
        heard = loudness.count { it > loud } >= 25
        ended = heard && loudness.size - 1 - loudness.indexOfLast { it > loud } >= 70
    }
}

/** How one recording of the wake word sounds: a row of numbers per frame. */
class SoundPattern private constructor(val rows: Array<FloatArray>) {
    val size get() = rows.size

    /** Every other row, for a first rough look. */
    val rough: SoundPattern by lazy(LazyThreadSafetyMode.NONE) {
        SoundPattern(Array((rows.size + 1) / 2) { rows[it * 2] })
    }

    /**
     * How differently this pattern sounds from the part of [heard] that is most
     * like it: 0 is the same, 1 has nothing in common. The part may be spoken
     * up to twice as fast or slow.
     */
    fun distanceTo(heard: SoundPattern): Float {
        val m = heard.size
        var cost = FloatArray(m)
        var steps = FloatArray(m)
        var nextCost = FloatArray(m)
        var nextSteps = FloatArray(m)
        for ((i, row) in rows.withIndex()) {
            for (j in 0 until m) {
                val here = 1f - dot(row, heard.rows[j])
                if (i == 0) {
                    nextCost[j] = here
                    nextSteps[j] = 1f
                    continue
                }
                // One step on in both, two in what was heard, or none.
                var best = cost[j] / steps[j] + .05f
                var before = j
                if (j >= 2) {
                    val mean = cost[j - 2] / steps[j - 2] + .02f
                    if (mean <= best) {
                        best = mean
                        before = j - 2
                    }
                }
                if (j >= 1 && cost[j - 1] / steps[j - 1] <= best) before = j - 1
                nextCost[j] = cost[before] + here
                nextSteps[j] = steps[before] + 1
            }
            cost = nextCost.also { nextCost = cost }
            steps = nextSteps.also { nextSteps = steps }
        }
        return (0 until m).minOf { cost[it] / steps[it] }
    }

    fun write(out: DataOutputStream) {
        out.writeShort(size)
        for (row in rows) for (value in row) out.writeFloat(value)
    }

    companion object {
        private fun dot(a: FloatArray, b: FloatArray): Float {
            var sum = 0f
            for (i in a.indices) sum += a[i] * b[i]
            return sum
        }

        /** Shapes and how they change, without what all frames have in common. */
        fun of(frames: List<SoundFrame>): SoundPattern {
            val n = frames.size
            fun shape(at: Int) = frames[at.coerceIn(0, n - 1)].shape
            val rows = Array(n) { t ->
                FloatArray(SHAPES * 2) { i ->
                    if (i < SHAPES) {
                        shape(t)[i]
                    } else {
                        val k = i - SHAPES
                        .15f * (2 * (shape(t + 2)[k] - shape(t - 2)[k]) +
                            shape(t + 1)[k] - shape(t - 1)[k])
                    }
                }
            }
            for (i in 0 until SHAPES * 2) {
                var sum = 0f
                for (row in rows) sum += row[i]
                val mean = sum / n
                for (row in rows) row[i] -= mean
            }
            for (row in rows) {
                val length = sqrt(dot(row, row)) + 1e-6f
                for (i in row.indices) row[i] /= length
            }
            return SoundPattern(rows)
        }

        fun read(from: DataInputStream) = SoundPattern(
            Array(from.readUnsignedShort()) { FloatArray(SHAPES * 2) { from.readFloat() } },
        )
    }
}

/**
 * The wake word as the user says it, learned from a few recordings of it. Only
 * the patterns are kept, never the recordings.
 */
class WakeVoice(private val patterns: List<SoundPattern>) {
    val longest = patterns.maxOf { it.size }

    /** How far the end of [frames] is from the wake word. */
    fun distance(frames: List<SoundFrame>): Float {
        val ends = HashMap<Int, SoundPattern>()
        fun end(pattern: SoundPattern): SoundPattern {
            val span = min(frames.size, pattern.size * 13 / 10)
            return ends.getOrPut(span) { SoundPattern.of(frames.subList(frames.size - span, frames.size)) }
        }

        fun nearest(far: (SoundPattern) -> Float) =
            patterns.map(far).sorted().take(NEAREST).average().toFloat()
        if (patterns.any { frames.size < it.size / 2 }) return Float.MAX_VALUE
        // Most speech is nowhere near, which half of the rows already show.
        val rough = nearest { it.rough.distanceTo(end(it).rough) }
        if (rough > FAR) return rough
        return nearest { it.distanceTo(end(it)) }
    }

    fun write(out: DataOutputStream) {
        out.writeInt(FORMAT)
        out.writeByte(patterns.size)
        patterns.forEach { it.write(out) }
    }

    companion object {
        private const val FORMAT = 1
        private const val NEAREST = 3

        /** A rough distance that no wake word has. The widest limit is .5. */
        private const val FAR = .62f

        fun read(from: DataInputStream): WakeVoice? {
            if (from.readInt() != FORMAT) return null
            return WakeVoice(List(from.readUnsignedByte()) { SoundPattern.read(from) })
        }

        /** The spoken part of a recording, or null when there is hardly any. */
        fun spoken(recording: ShortArray): ShortArray? {
            val frames = ArrayList<SoundFrame>()
            SoundFrames().add(recording) { frames += it }
            if (frames.isEmpty()) return null
            val loud = frames.maxOf { it.loudness } - 6.5f
            val from = frames.indexOfFirst { it.loudness > loud }
            val to = frames.indexOfLast { it.loudness > loud }
            if (to - from < SHORTEST) return null
            return recording.copyOfRange(
                max(0, from * HOP - HOP * 2),
                min(recording.size, to * HOP + WINDOW + HOP * 2),
            )
        }

        /** Frames; anything shorter is heard in all kinds of speech. */
        private const val SHORTEST = 45

        /** Learns from recordings that [spoken] accepted. */
        fun learn(recordings: List<ShortArray>): WakeVoice = WakeVoice(recordings.flatMap(::patternsOf))

        /** What is learned from one recording. */
        fun patternsOf(sound: ShortArray): List<SoundPattern> =
            listOf(sound, acrossTheRoom(sound)).map { heard ->
                val frames = ArrayList<SoundFrame>()
                SoundFrames().add(heard) { frames += it }
                SoundPattern.of(frames)
            }

        /** [sound] as it arrives from a few metres away: with echo and noise. */
        fun acrossTheRoom(
            sound: ShortArray,
            echoSeconds: Float = .45f,
            noise: Float = .25f,
            seed: Int = 1,
        ): ShortArray {
            val random = java.util.Random(seed.toLong())
            // Sparse echoes sound like a room and are quick to add up.
            val echoes = List(400) {
                val at = random.nextFloat() * echoSeconds
                val strength = random.nextGaussian() * exp(-6.9 * at / echoSeconds) * 1.1
                (at * SAMPLE_RATE).toInt() to strength.toFloat()
            }
            val out = FloatArray(sound.size + SAMPLE_RATE / 10) { sound.getOrElse(it) { 0 }.toFloat() }
            for ((at, strength) in echoes) {
                for (i in at until min(out.size, sound.size + at)) out[i] += sound[i - at] * strength
            }
            val level = sqrt(out.sumOf { (it * it).toDouble() } / out.size).toFloat()
            val peak = out.maxOf { abs(it) } + 1f
            var hum = 0f
            return ShortArray(out.size) {
                hum = .9f * hum + random.nextGaussian().toFloat() * .4f
                ((out[it] + hum * level * noise) * 12_000f / peak).toInt()
                    .coerceIn(-32768, 32767).toShort()
            }
        }
    }
}

/**
 * Listens for the wake word in a stream of sound. A higher [ease] hears it more
 * often, also when it was something else.
 *
 * After a quiet second it dozes: it only measures how strong the sound is, and
 * keeps the last two seconds. The first sound wakes it, and it catches up.
 */
class WakeWord(private val voice: WakeVoice, private val ease: Float = 0f) {
    private var frames = SoundFrames()
    private val recent = ArrayDeque<SoundFrame>()
    private var quiet = 0f

    /** Frames since the start, also those it dozed through. */
    private var count = 0
    private var lastLoud = -1_000
    private var deafUntil = WARM_UP
    private var starts = true
    private val hush = Hush()
    private val kept = ShortArray(SAMPLE_RATE * 2)
    private var end = 0
    private var filled = 0

    /** It is quiet, so nothing is lost by listening in larger pieces. */
    var dozes = false
        private set

    /** How far the last sound was from being taken for the wake word. */
    var missedBy = 1f
        private set

    /** True when the wake word has just been said. */
    fun hear(sound: ShortArray, size: Int = sound.size): Boolean {
        var heard = false
        for (from in 0 until size step PIECE) {
            val to = min(size, from + PIECE)
            if (piece(sound, from, to)) heard = true
        }
        return heard
    }

    private fun piece(sound: ShortArray, from: Int, to: Int): Boolean {
        for (i in from until to) {
            kept[end] = sound[i]
            end = (end + 1) % kept.size
        }
        filled = min(kept.size, filled + to - from)
        val loud = hush.isBroken(sound, from, to)
        if (!dozes) {
            val heard = listen(sound.copyOfRange(from, to))
            dozes = !loud && count - lastLoud > DOZES_AFTER
            return heard
        }
        count += (to - from) / HOP
        if (!loud) return false
        dozes = false
        return catchUp()
    }

    /** Starts anew with what was kept, as if it had been awake all the time. */
    private fun catchUp(): Boolean {
        val sound = ShortArray(filled) { kept[(end - filled + it + kept.size) % kept.size] }
        frames = SoundFrames()
        recent.clear()
        starts = true
        count -= (filled - WINDOW) / HOP + 1
        lastLoud = count - DOZES_AFTER
        deafUntil = max(deafUntil, count + WARM_UP)
        return listen(sound)
    }

    private fun listen(sound: ShortArray): Boolean {
        var heard = false
        frames.add(sound) { if (take(it)) heard = true }
        return heard
    }

    private fun take(frame: SoundFrame): Boolean {
        if (starts) quiet = frame.loudness
        starts = false
        // The background: follows silence at once and speech only slowly.
        quiet += (frame.loudness - quiet) * if (frame.loudness < quiet) .2f else .002f
        count++
        if (frame.loudness > quiet + LOUDER) lastLoud = count
        recent += frame
        if (recent.size > voice.longest * 13 / 10 + 1) recent.removeFirst()
        val worthIt = count - lastLoud < 40 && count % EVERY == 0 && count >= deafUntil
        if (!worthIt) return false
        val heardAs = recent.toList()
        val clear = heardAs.maxOf { it.loudness } - quiet
        missedBy = voice.distance(heardAs) - limit(clear) - ease
        if (missedBy >= 0) return false
        deafUntil = count + 150
        return true
    }

    private companion object {
        /**
         * Echo and noise make every sound less like the recordings, so a voice
         * that hardly stands out from the background needs a wider limit.
         */
        fun limit(clear: Float) = (.60f - .025f * clear).coerceIn(.32f, .47f)

        const val WARM_UP = 60
        const val EVERY = 8
        const val LOUDER = 1f

        /** Frames without a sound. Less than what is kept, which has to hold some silence too. */
        const val DOZES_AFTER = 100
        const val PIECE = 1280
    }
}

/** Notices a sound in a quiet room, with next to no work. */
internal class Hush {
    private var level = -1f
    private var sharpLevel = -1f

    /** Whether the sound from [from] to [to] is stronger than it was before. */
    fun isBroken(sound: ShortArray, from: Int, to: Int): Boolean {
        var sum = 0f
        var sharp = 0f
        var last = sound[from].toFloat()
        for (i in from until to) {
            val now = sound[i].toFloat()
            sum += now * now
            // What changes fast is a voice, and not the hum of a fridge or a street.
            sharp += (now - last) * (now - last)
            last = now
        }
        val strong = sum / (to - from)
        val strongSharp = sharp / (to - from)
        val broken = level >= 0 &&
            (strong > level * MORE + LEAST || strongSharp > sharpLevel * MORE + LEAST)
        level = follow(level, strong)
        sharpLevel = follow(sharpLevel, strongSharp)
        return broken
    }

    private fun follow(level: Float, now: Float) = when {
        level < 0 -> now
        now < level -> level + (now - level) * .5f
        else -> level + (now - level) * .02f
    }

    private companion object {
        const val MORE = 1.35f

        /** Weaker than the noise of any microphone, see [HUSH]. */
        const val LEAST = 32f
    }
}
