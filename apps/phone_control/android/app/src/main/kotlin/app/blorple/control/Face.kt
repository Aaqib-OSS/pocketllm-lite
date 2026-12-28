package app.blorple.control

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.random.Random

/** The shape of an eye. One turns into another behind a blink. */
enum class Eyes { OPEN, SMILE, REST, SQUEEZE, CROSS }

/**
 * How the pointer feels, as numbers its face moves to: the half [height] and
 * half [width] of an eye, how much of it the lid [cover]s and how far the lid
 * [slant]s (above 0 is keen, below 0 is sad), how much bigger the second eye is
 * ([uneven]), where it looks ([gazeX], [gazeY]), and how the body leans ([tilt])
 * and sinks ([drop]).
 */
enum class Mood(
    val eyes: Eyes = Eyes.OPEN,
    val height: Float = 5.6f,
    val width: Float = 2.4f,
    val cover: Float = 0f,
    val slant: Float = 0f,
    val uneven: Float = 0f,
    val gazeX: Float = 0f,
    val gazeY: Float = 0f,
    val tilt: Float = 0f,
    val drop: Float = 0f,
) {
    CALM,

    /** The model takes its time. */
    THINKING(height = 5.2f, gazeX = 1.4f, gazeY = -2.4f, tilt = 5f),

    /** It takes a lot of time. */
    BORED(height = 5.2f, width = 2.8f, cover = .52f, gazeY = 1.6f, tilt = 11f, drop = 2f),

    /** About to touch what it points at. */
    FOCUSED(height = 5.4f, width = 2.9f, cover = .3f, slant = 2.2f, gazeX = -1.8f, gazeY = -1.6f),
    HAPPY(eyes = Eyes.SMILE, tilt = -4f),

    /** All ears. */
    LISTENING(height = 6.6f, width = 3.1f, gazeY = -.6f, tilt = -9f),

    /** Follows the letters it types. */
    TYPING(height = 4.4f, width = 2.6f, cover = .2f, gazeY = 1.8f),

    /** It has a question. */
    CURIOUS(height = 5.4f, width = 2.6f, uneven = .42f, gazeY = -.8f, tilt = -14f),
    SURPRISED(height = 7f, width = 3.5f, drop = -4f),

    /** Something did not work, and it tries again. */
    OOPS(eyes = Eyes.SQUEEZE, tilt = 6f),
    SAD(height = 5f, width = 2.7f, cover = .34f, slant = -2.6f, gazeY = 1.6f, tilt = 15f, drop = 6f),
    ASLEEP(eyes = Eyes.REST, tilt = 13f, drop = 4f),

    /** Poked too often. */
    DIZZY(eyes = Eyes.CROSS),
}

/**
 * The pointer's body with its eyes, in the units of its picture. It has a base
 * [mood], and for a moment another one after something happened.
 *
 * Nothing here knows of clocks or frames: call [step], then [draw], for as long
 * as it is not [settled]. Without animations it changes at once.
 */
class Face(context: Context) {
    private val body = checkNotNull(context.getDrawable(R.drawable.mascot))
    private val ink = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }
    private val eye = Path()
    private val lid = Path()

    /** What it feels when nothing special happens. */
    var mood = Mood.CALM
    private var passing: Mood? = null
    private var passesAt = 0L

    /** What it shows now. */
    val now get() = passing ?: mood

    private var eyes = Eyes.OPEN

    /** 1 is open and 0 the middle of a blink. */
    private var open = 1f
    private var closing = false
    private val at = FloatArray(9).also { aim(it) }
    private val to = FloatArray(9)
    private var steppedAt = 0L

    /** Where something it looks at is, from -1 to 1. Null follows the mood. */
    var target: Pair<Float, Float>? = null

    val tilt get() = at[7]
    val drop get() = at[8]

    val settled
        get() = open == 1f && !closing && passing == null &&
            to.indices.all { abs(to[it] - at[it]) < .02f }

    /** Feels [mood] for a moment. */
    fun feel(mood: Mood, millis: Long, time: Long) {
        passing = mood
        passesAt = time + millis
    }

    fun blink() {
        closing = true
    }

    private fun aim(into: FloatArray) {
        val mood = now
        val seen = target
        into[0] = mood.height
        into[1] = mood.width
        into[2] = mood.cover
        into[3] = mood.slant
        into[4] = mood.uneven
        into[5] = if (seen == null) mood.gazeX else seen.first * GAZE
        into[6] = if (seen == null) mood.gazeY else seen.second * GAZE
        into[7] = mood.tilt
        into[8] = mood.drop
    }

    /** Moves everything on to [time], in milliseconds. */
    fun step(time: Long, animated: Boolean = ValueAnimator.areAnimatorsEnabled()) {
        val passed = (time - steppedAt).coerceIn(0, 200)
        steppedAt = time
        if (passing != null && time >= passesAt) passing = null
        aim(to)
        if (!animated) {
            to.copyInto(at)
            eyes = now.eyes
            open = 1f
            closing = false
            return
        }
        val share = 1f - Math.pow(.5, passed / 55.0).toFloat()
        for (i in at.indices) at[i] += (to[i] - at[i]) * share
        if (closing || eyes != now.eyes) {
            open -= passed / 70f
            if (open <= 0f) {
                open = 0f
                closing = false
                eyes = now.eyes
            }
        } else if (open < 1f) {
            open = (open + passed / 100f).coerceAtMost(1f)
        }
    }

    /** [big] makes the eyes easier to see in a small picture. */
    fun draw(canvas: Canvas, big: Float = 1f) {
        body.setBounds(0, 0, WIDTH, HEIGHT)
        body.draw(canvas)
        val uneven = at[4]
        val apart = 5f * (1f + (big - 1f) * .9f)
        drawEye(canvas, 26.6f - apart, big * (1f - uneven * .35f), left = true)
        drawEye(canvas, 26.6f + apart, big * (1f + uneven), left = false)
    }

    private fun drawEye(canvas: Canvas, middle: Float, size: Float, left: Boolean) {
        val x = middle + at[5]
        val y = 33f + at[6]
        ink.style = Paint.Style.STROKE
        ink.strokeWidth = 2.8f * size
        val w = 3.1f * size
        val h = 4f * size * open
        when (eyes) {
            Eyes.OPEN -> drawOpen(canvas, x, y, size, left)
            Eyes.SMILE -> canvas.drawArc(x - w, y - h * .7f, x + w, y + h * 1.3f, 190f, 160f, false, ink)
            Eyes.REST -> canvas.drawArc(x - w, y - h, x + w, y + h * .8f, 20f, 140f, false, ink)
            Eyes.SQUEEZE -> {
                // One points at the other: > <
                val tip = if (left) w * .8f else -w * .8f
                eye.rewind()
                eye.moveTo(x - tip, y - h)
                eye.lineTo(x + tip, y)
                eye.lineTo(x - tip, y + h)
                canvas.drawPath(eye, ink)
            }
            Eyes.CROSS -> {
                canvas.drawLine(x - w * .8f, y - h * .8f, x + w * .8f, y + h * .8f, ink)
                canvas.drawLine(x + w * .8f, y - h * .8f, x - w * .8f, y + h * .8f, ink)
            }
        }
    }

    private fun drawOpen(canvas: Canvas, x: Float, y: Float, size: Float, left: Boolean) {
        val w = at[1] * size
        val h = (at[0] * size * open).coerceAtLeast(.8f)
        ink.style = Paint.Style.FILL
        eye.rewind()
        eye.addRoundRect(x - w, y - h, x + w, y + h, w, w, Path.Direction.CW)
        val cover = y - h + 2f * h * at[2]
        if (at[2] > .01f || abs(at[3]) > .05f) {
            val inner = cover + at[3] * size
            val outer = cover - at[3] * size
            lid.rewind()
            lid.moveTo(x - w - 1f, y - h - 9f)
            lid.lineTo(x + w + 1f, y - h - 9f)
            lid.lineTo(x + w + 1f, if (left) inner else outer)
            lid.lineTo(x - w - 1f, if (left) outer else inner)
            lid.close()
            eye.op(lid, Path.Op.DIFFERENCE)
        }
        canvas.drawPath(eye, ink)
    }

    companion object {
        /** The size of the picture, and the tip of the pointer in it. */
        const val WIDTH = 65
        const val HEIGHT = 80
        const val TIP_X = 7.7f
        const val TIP_Y = 6.5f

        /** How far the eyes can turn. */
        private const val GAZE = 3f

        /** Which way to look from here to something [x] and [y] away. */
        fun towards(x: Float, y: Float): Pair<Float, Float> {
            val far = hypot(x, y)
            return if (far < 1f) 0f to 0f else x / far to y / far
        }

        /** People blink now and then, and sometimes twice. */
        fun nextBlink() = if (Random.nextInt(6) == 0) 260L else Random.nextLong(1800, 5200)
    }
}
