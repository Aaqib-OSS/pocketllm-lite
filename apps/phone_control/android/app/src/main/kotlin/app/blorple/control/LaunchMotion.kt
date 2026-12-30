package app.blorple.control

import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.ln
import kotlin.math.min
import kotlin.math.sin

/**
 * How the pointer opens the bar, as numbers for every moment. It leaps out at
 * [fromX], [fromY], turns once on its way to the middle and looks at the user.
 * Then it bursts into liquid light that fills the screen, a hole of its own
 * shape opens in it, and the light runs out to the edges. Sizes are in pixels.
 */
class LaunchMotion(
    private val width: Float,
    private val height: Float,
    private val dp: Float,
    private val fromX: Float,
    private val fromY: Float,
) {
    /** The middle of the pointer, half its height, and its turn in radians. */
    var x = fromX
        private set
    var y = fromY
        private set
    var size = 0f
        private set
    var turn = 0f
        private set

    /** How far its outline swells beyond its own shape. */
    var swell = 0f
        private set

    /** How open its eyes are, and how much of it is liquid, from 0 to 1. */
    var eyes = 1f
        private set
    var liquid = 0f
        private set

    /** The hole: half its height, how far it swells and how soft its edge is. */
    var hole = 0f
        private set
    var holeSwell = 0f
        private set
    var holeSoft = 0f
        private set

    /** How bright the rim of the hole is, from 0 to 1. */
    var shine = 0f
        private set

    /** How far the light reaches in from the edges, and how much of it is left. */
    var reach = 0f
        private set
    var light = 1f
        private set

    /** How much the app below steps back, from 0 to 1. */
    var behind = 0f
        private set

    private val far = hypot(width, height) / 2f
    private val full = min(width, height) * .25f

    /** Works out the moment [millis] after the start. */
    fun at(millis: Float) {
        fun part(from: Float, to: Float) = ((millis - from) / (to - from)).coerceIn(0f, 1f)

        val flight = 1 - cube(1 - part(0f, 640f))
        x = fromX + (width / 2f - fromX) * flight
        y = fromY + (height * .46f - fromY) * smooth(part(0f, 640f)).let { (it + flight) / 2f }
        val burst = part(BURST, FILLED)
        val rush = burst * burst * (3f - burst) / 2f
        // It comes in a little too large and settles, like something soft.
        val near = part(0f, 660f)
        val grown = smooth(near) + .16f * near * sin(near * PI.toFloat())
        size = (14f * dp + (full - 14f * dp) * grown) * exp(rush * ln(2.6f))
        turn = (2 * PI.toFloat()) * (flight - 1f) + .75f * rush
        swell = far * 1.05f * rush * rush

        eyes = 1 - smooth(part(BURST - 90f, BURST + 30f))
        liquid = smooth(part(BURST - 40f, BURST + 220f))
        val opens = part(BURST + 20f, BURST + 330f)
        val clears = part(BURST + 260f, END - 150f)
        hole = size * .5f * (1 - cube(1 - opens))
        holeSwell = hole * .16f + far * .8f * clears * clears
        holeSoft = dp * (1f + 110f * clears)
        shine = opens * (1 - part(BURST + 330f, BURST + 560f))

        val out = part(FILLED - 60f, END)
        reach = far * 4f + (52f * dp - far * 4f) * (1 - cube(1 - out).let { it * (1 - out) })
        light = 1 - smooth(part(END - 360f, END))
        behind = smooth(part(60f, 560f)) * (1 - smooth(part(FILLED + 40f, END - 60f)))
    }

    companion object {
        /** It turns to liquid. */
        const val BURST = 780f

        /** The liquid covers the screen. */
        const val FILLED = 1220f

        /** The light is only at the edges now, where [EdgeGlow] goes on with it. */
        const val SETTLED = 1500f
        const val END = 1950f

        private fun cube(t: Float) = t * t * t

        private fun smooth(t: Float) = t * t * (3 - 2 * t)
    }
}
