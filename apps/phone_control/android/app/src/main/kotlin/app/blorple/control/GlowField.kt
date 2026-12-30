package app.blorple.control

import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.ln
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt

/** What the light around the screen shows. */
enum class Glow {
    /** Runs around the screen while Blorple works. */
    WORKING,

    /** Rises from the bottom with the user's voice. */
    LISTENING,

    /** Gathers into one beam that sweeps the bottom until the words are understood. */
    THINKING,
}

/** How far the light along the edge reaches into the screen, in dp. */
internal const val GLOW_DEPTH = 72f

/**
 * Works out the light, as a small picture that is stretched over the screen.
 * Everything in it is soft, so few pixels are enough.
 *
 * Its seven colours lie between the blue and the violet of the icon, and run
 * along the edge of the whole screen. What passes the bottom goes on up the
 * side, across the top and down the other side, so the sides always match it.
 *
 * The motion of the voice and of the beam comes from voice-glow by Jakub Antalik
 * (MIT, third_party/voice-glow/LICENSE), in its `mobile` size. Sizes are in dp.
 */
class GlowField(private val width: Float, private val height: Float, corner: Float) {
    val cell = max(6f, max(width, height) / 160f)
    val columns = (width / cell).toInt() + 1
    val rows = (height / cell).toInt() + 1

    /** Premultiplied, in the byte order of an Android bitmap. */
    val pixels = IntArray(columns * rows)

    /** How far each pixel is from the edge, and where along the edge that is. */
    private val depth = FloatArray(pixels.size)
    private val along = FloatArray(pixels.size)
    private val around: Float

    /** Off without animations: it then only answers the voice. */
    var moves = true
    var glow = Glow.WORKING

    /** How loud the user speaks, from 0 to 1. */
    var loud = 0f

    private var time = 0f
    private var level = 0f
    private val bands = FloatArray(3)
    private var flow = 0f

    /** From 0 to 1: how much of the voice and of the sweeping beam there is. */
    private var voice = 0f
    private var gather = 0f
    private var sweep = 0f
    private var calm = 1f

    /** Nothing of the user's voice is left, so the light is only along the edge. */
    val isRing get() = voice <= .004f

    private val palette = FloatArray(SHADES * 3)
    private val lobes = Array(7) { FloatArray(3) }
    private val lobeX = FloatArray(7)
    private val lobeWide = FloatArray(7)
    private val lobeHigh = FloatArray(7)

    // What all rows of one picture share.
    private var clock = 0f
    private var power = 0f
    private var ring = 0f
    private var spread = 1f
    private var h = 0f
    private var centre = 0f
    private var maskWide = 1f
    private var maskHigh = 1f
    private var shine = 0f
    private var ripple = 0f
    private var beat = 1f
    private var beamAt = 0f
    private var half = 0f
    private var stretch = 1f
    private val lead: Float

    private var red = 0f
    private var green = 0f
    private var blue = 0f
    private var alpha = 0f

    init {
        val r = corner.coerceIn(0f, min(width, height) / 2f)
        val flat = width / 2f - r
        val arc = r * PI.toFloat() / 2f
        val side = height - 2 * r
        around = 4 * flat + 4 * arc + 2 * side
        lead = 2 * PI.toFloat() / around
        // The light reaches further in than the corners are round. Bending it over its whole depth
        // keeps a crease out of the corners, and the power makes its outer line meet the real one.
        val bend = max(r, min(GLOW_DEPTH, min(width, height) / 2f))
        val square = min(16f, ln(2f) / ln(bend / (bend - .293f * r)))
        val before = width / 2f - bend
        val turn = arc + 2 * (bend - r)
        for (row in 0 until rows) for (column in 0 until columns) {
            val x = column * cell - width / 2f
            val up = height - row * cell
            val across = abs(x)
            val inX = across - before
            val low = bend - up
            val high = up - (height - bend)
            val i = row * columns + column
            val (deep, at) = when {
                inX > 0 && low > 0 ->
                    bend - (inX.pow(square) + low.pow(square)).pow(1 / square) to
                        before + turn * atan2(inX, low) / QUARTER
                inX > 0 && high > 0 ->
                    bend - (inX.pow(square) + high.pow(square)).pow(1 / square) to
                        around / 2f - before - turn * atan2(inX, high) / QUARTER
                else -> {
                    val toSide = width / 2f - across
                    val nearest = min(toSide, min(up, height - up))
                    nearest to when (nearest) {
                        toSide -> flat + arc + (up - r).coerceIn(0f, side)
                        up -> min(across, flat)
                        else -> around / 2f - min(across, flat)
                    }
                }
            }
            depth[i] = max(0f, deep)
            along[i] = if (x < 0) -at else at
        }
    }

    /** Goes on by [seconds] and paints. */
    fun step(seconds: Float) {
        time += seconds
        val listens = glow == Glow.LISTENING
        val heard = if (listens) curve(loud) else 0f
        level = follow(level, heard, seconds, ATTACK, RELEASE)
        val split = floatArrayOf(
            heard,
            heard * (.72f + .28f * sin(time * 9.1f)),
            heard * (.6f + .4f * sin(time * 13.7f + 2f)),
        )
        for (i in bands.indices) {
            bands[i] = follow(bands[i], split[i], seconds, ATTACK, RELEASE * 1.15f)
        }
        val thinks = glow == Glow.THINKING
        if (thinks && gather < .001f && sweep == 0f) sweep = SWEEP / 2f
        gather = follow(gather, if (thinks) 1f else 0f, seconds, MORPH * .9f, MORPH * .8f)
        sweep = if (thinks) sweep + seconds else if (gather < .001f) 0f else sweep
        voice = follow(voice, if (glow == Glow.WORKING) 0f else 1f, seconds, .2f, .2f)
        calm = follow(calm, if (thinks) 0f else 1f, seconds, .35f, .06f)
        paint(seconds)
    }

    private fun paint(seconds: Float) {
        h = smooth(gather)
        clock = if (moves) time else 0f
        val pass = sweep / SWEEP
        val turn = pass.toInt()
        val part = pass - turn
        val eased = if (part < .5f) .5f * (2 * part).pow(CURVE) else 1f - .5f * (2 - 2 * part).pow(CURVE)
        val swing = if (!moves) 0f else if (turn % 2 == 0) 2 * eased - 1 else 1 - 2 * eased
        val breath = if (moves) .5f + .5f * sin(2 * PI.toFloat() * time / BREATH) else .5f
        val lit = smooth(((h - .25f) / .75f).coerceIn(0f, 1f))
        power = max(level + (1 - level) * IDLE * breath, HELD * lit)

        // A low or a wide screen gets a flatter glow.
        val tall = min(1f, height / 840f)
        val wide = (width / 412f).coerceIn(.8f, 1.6f)
        ring = RING * wide
        val rise = (.5f + REACH * power) * tall
        spread = (.85f + SPREAD * power) * (1 + h * .3f * (1 - swing * swing))
        val reach = 1 - h * .45f
        val packed = 1 - h * .6f
        centre = width / 2f + h * ring / 2f * TRAVEL * swing * spread
        if (moves) {
            val speed = FLOW * power * voice + ROUND * (1 - voice)
            flow = (flow + speed * seconds) % ring
        }
        colours()

        for (i in 0 until 7) {
            val x = wrap(LOBE_X[i] * SPACING * wide + flow, ring)
            val edge = x / (ring / 2f + 4f)
            val dance = (.6f + .7f * bands[LOBE_BAND[i]]) * max(0f, 1 - edge * edge)
            lobeX[i] = centre + x * packed * spread
            lobeWide[i] = LOBE_WIDTH[i] * 2f * spread * wide
            lobeHigh[i] = max(1f, LOBE_HEIGHT[i] * 3.94f * rise * dance)
        }
        maskWide = 360f * spread * reach * wide
        maskHigh = 280f * rise + BEND * power * tall
        shine = min(.9f, .3f + .9f * power) * voice

        ripple = 46f * power * calm

        beat = 1 + .22f * sin(clock * 2.4f)
        beamAt = centre - width / 2f
        half = width / 2f / spread
        val laps = max(1, (around / ring / 1.6f).roundToInt()) * ring / 2f
        stretch = (laps - half) / max(1f, (around - width) / 2f)

        for (i in 0 until SWELLS) {
            val at = ((i + .5f) / SWELLS - .5f) * around
            swells[i] = .5f + .3f * sin(at * lead * 9 - clock * 2.1f) + .2f * sin(at * lead * 14 - clock * 3.3f)
        }
        for (row in 0 until rows) paint(row)
    }

    private val swells = FloatArray(SWELLS)
    private val bell = FloatArray(BELL) { val q = (it + .5f) / 64f; exp(-.5f * q * q) }
    private fun paint(row: Int) {
        val up = height - row * cell
        val first = row * columns
        val inBeam = !isRing && up < maskHigh
        if (inBeam || up < GLOW_DEPTH || height - up < GLOW_DEPTH) {
            val waveSin = sin(up * .031f + clock * .9f)
            val waveCos = cos(up * .031f + clock * .9f)
            for (column in 0 until columns) paint(first + column, column, up, inBeam, waveSin, waveCos)
            return
        }
        // Only the sides have light here.
        val side = min(columns / 2, (GLOW_DEPTH / cell).toInt() + 1)
        pixels.fill(0, first + side, first + columns - side)
        for (column in 0 until side) {
            paint(first + column, column, up, false, 0f, 0f)
            paint(first + columns - 1 - column, columns - 1 - column, up, false, 0f, 0f)
        }
    }

    private fun paint(i: Int, column: Int, up: Float, inBeam: Boolean, waveSin: Float, waveCos: Float) {
        red = 0f
        green = 0f
        blue = 0f
        alpha = 0f
        if (inBeam) {
            var x = column * cell
            // The colours sway sideways, more so further up.
            if (ripple > .5f) {
                val a = x * .021f
                x += ripple * (.35f + up / maskHigh) * (sin(a) * waveCos + cos(a) * waveSin)
            }
            beam(x, up)
        }
        val deep = depth[i]
        if (deep < GLOW_DEPTH) edge(along[i], deep, up / height)
        pixels[i] = (byte(alpha) shl 24) or (byte(blue) shl 16) or (byte(green) shl 8) or byte(red)
    }

    /** The light along the edge, [deep] into the screen: led by the bottom, or even while it works. */
    private fun edge(at: Float, deep: Float, climb: Float) {
        // Waves that go around with the colours.
        val swell = swells[((at / around + .5f) * SWELLS).toInt().coerceIn(0, SWELLS - 1)]
        val strength: Float
        val size: Float
        if (isRing) {
            strength = 1f
            size = (20f + 14f * swell) * beat
        } else {
            val near = (at - beamAt) / 190f
            val beamed = .32f + .85f / (1 + near * near * near * near)
            val talks = (.62f + .55f * power) * (1 - .4f * climb)
            strength = (talks + (beamed - talks) * h) * voice + (1 - voice)
            size = (18f + 40f * power * swell + 10f * swell) * voice +
                (20f + 14f * swell) * beat * (1 - voice)
        }
        val fade = 1 - deep / GLOW_DEPTH
        val q = deep / size
        val soft = bell[min(BELL - 1, (q * 64f).toInt())]
        val away = abs(at)
        val place = if (away < width / 2f) away / spread else half + (away - width / 2f) * stretch
        shade((if (at < 0) -place else place) - flow, min(1f, .8f * strength * soft * fade))
    }

    /** The seven soft lights at the bottom. */
    private fun beam(x: Float, up: Float) {
        val mx = (x - centre) / maskWide
        val my = up / maskHigh
        val far = sqrt(mx * mx + my * my)
        if (far >= 1) return
        val mask = shine * (1 - far * far) * (1 - far * far)
        var left = 1f
        for (n in 0 until 7) {
            val dx = (x - lobeX[n]) / lobeWide[n]
            val dy = up / lobeHigh[n]
            val d = sqrt(dx * dx + dy * dy)
            if (d >= SOFT) continue
            val a = .85f * exp(-3.2f * d * d)
            val c = lobes[n]
            red += left * a * c[0]
            green += left * a * c[1]
            blue += left * a * c[2]
            left *= 1 - a
        }
        // One wide wash under them, so that the light has no gaps.
        val wash = left * .6f * exp(-6f * my * my)
        val n = shadeAt((x - centre) / spread - flow)
        red += wash * palette[n]
        green += wash * palette[n + 1]
        blue += wash * palette[n + 2]
        left -= wash
        red *= mask
        green *= mask
        blue *= mask
        alpha = (1 - left) * mask
    }

    private fun over(r: Float, g: Float, b: Float, a: Float) {
        val left = 1 - a
        red = r * a + red * left
        green = g * a + green * left
        blue = b * a + blue * left
        alpha = a + alpha * left
    }

    /** Where in the palette the colour at [place] along the edge is. */
    private fun shadeAt(place: Float) =
        ((place / ring + .5f).mod(1f) * SHADES).toInt().coerceAtMost(SHADES - 1) * 3

    private fun shade(place: Float, a: Float) {
        val n = shadeAt(place)
        over(palette[n], palette[n + 1], palette[n + 2], a)
    }

    /** The colours drift a little, but stay blue and violet. */
    private fun colours() {
        val drift = if (moves) -7f * cos(2 * PI.toFloat() * time / 12f) else 0f
        val c = cos(Math.toRadians(drift.toDouble())).toFloat()
        val s = sin(Math.toRadians(drift.toDouble())).toFloat()
        for (i in 0 until 7) {
            val (r, g, b) = COLOURS[i]
            lobes[i][0] = (r * (.213f + c * .787f - s * .213f) + g * (.715f - c * .715f - s * .715f) +
                b * (.072f - c * .072f + s * .928f)).coerceIn(0f, 1f)
            lobes[i][1] = (r * (.213f - c * .213f + s * .143f) + g * (.715f + c * .285f + s * .14f) +
                b * (.072f - c * .072f - s * .283f)).coerceIn(0f, 1f)
            lobes[i][2] = (r * (.213f - c * .213f - s * .787f) + g * (.715f - c * .715f + s * .715f) +
                b * (.072f + c * .928f + s * .072f)).coerceIn(0f, 1f)
        }
        for (n in 0 until SHADES) {
            val at = (n + .5f) / SHADES * 7 - .5f
            val first = at.toInt() - if (at < 0) 1 else 0
            val part = smooth(at - first)
            val a = lobes[LEFT_TO_RIGHT[first.mod(7)]]
            val b = lobes[LEFT_TO_RIGHT[(first + 1).mod(7)]]
            for (k in 0 until 3) palette[n * 3 + k] = a[k] + (b[k] - a[k]) * part
        }
    }

    private companion object {
        const val SHADES = 112
        const val SWELLS = 512
        const val BELL = 320
        const val QUARTER = PI.toFloat() / 2f

        const val ATTACK = .325f
        const val RELEASE = .86f
        const val IDLE = .18f
        const val BREATH = 5.2f
        const val REACH = 1.9f
        const val SPREAD = .45f
        const val BEND = 87f
        const val SOFT = 1.4f

        /** Distance between the lights, and after which they come around again. */
        const val SPACING = 1.69f
        const val RING = 36f * 7 * SPACING

        /** How fast the colours pass, with the loudest voice and while it works. */
        const val FLOW = 75f
        const val ROUND = 130f

        const val SWEEP = 1.05f
        const val HELD = .35f
        const val TRAVEL = 1f
        const val CURVE = 2.1f
        const val MORPH = .6f

        val LOBE_X = floatArrayOf(0f, -36f, 36f, -72f, 72f, -108f, 108f)
        val LOBE_WIDTH = floatArrayOf(74f, 54f, 54f, 48f, 48f, 42f, 42f)
        val LOBE_HEIGHT = floatArrayOf(46f, 40f, 40f, 32f, 32f, 26f, 26f)
        val LOBE_BAND = intArrayOf(0, 1, 1, 2, 2, 1, 1)
        val LEFT_TO_RIGHT = intArrayOf(5, 3, 1, 0, 2, 4, 6)
        val COLOURS = arrayOf(
            floatArrayOf(.42f, .23f, 1f),
            floatArrayOf(.25f, .52f, 1f),
            floatArrayOf(.58f, .36f, 1f),
            floatArrayOf(.34f, .6f, 1f),
            floatArrayOf(.62f, .46f, 1f),
            floatArrayOf(.29f, .31f, 1f),
            floatArrayOf(.3f, .42f, 1f),
        )

        fun curve(loud: Float): Float {
            if (loud <= .015f) return 0f
            return (1 - exp(-3 * (loud - .015f) / .985f)) / (1 - exp(-3f))
        }

        fun follow(now: Float, to: Float, seconds: Float, up: Float, down: Float) =
            now + (to - now) * (1 - exp(-seconds / if (to > now) up else down))

        fun smooth(t: Float) = t * t * (3 - 2 * t)

        fun wrap(x: Float, ring: Float) = (x + ring / 2f).mod(ring) - ring / 2f

        fun byte(x: Float) = (x.coerceIn(0f, 1f) * 255f + .5f).toInt()
    }
}
