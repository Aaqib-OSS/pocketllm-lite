package app.blorple.control

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.os.SystemClock
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.animation.LinearInterpolator
import android.view.animation.PathInterpolator
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.hypot
import kotlin.math.sin

/**
 * Blorple's pointer. It floats, blinks and looks around while a task runs, glides
 * to the control that is used next, and pops when it taps. Its face shows how
 * things are going, and it reacts when the user touches the screen or pokes it.
 *
 * It only shows what happens: touches pass through it, screen readers skip it,
 * and it moves without animation when Android's animations are off.
 */
@SuppressLint("ViewConstructor")
class Mascot(context: Context, private val windows: WindowManager) : View(context) {
    /** Pixels for one unit of the drawing below, which is larger than the pointer. */
    private val dp = resources.displayMetrics.density * SMALL
    private val face = Face(context)
    private val shape = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }
    private val mark = Path()

    /** Where the tip points on the screen. */
    private var tipX = 0f
    private var tipY = 0f

    private var loop = 0f
    private var scale = 1f
    private var lift = 0f
    private var tilt = 0f

    /** A turn around its middle, in degrees. The other moves turn on the tip. */
    private var spin = 0f

    /** From 0 to 1 while the rings of a tap spread. */
    private var pop = 1f

    /** From 0 to 1 while the stars of a finished task fly. */
    private var stars = 1f

    /** Stretched along the way it moves, at [heading] degrees. */
    private var stretch = 0f
    private var heading = 0f
    private var blinkAt = 0L
    private var feltAt = 0L
    private var seen = Mood.CALM
    private var pokes = 0
    private var pokedAt = 0L

    /** How loud the user speaks to it, from 0 to 1. */
    var loud = 0f
    private var ear = 0f
    private var shown = false
    private var drawnAt = 0L
    private var glide: Animator? = null
    private var play: Animator? = null

    private val idle = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = 2600
        repeatCount = ValueAnimator.INFINITE
        interpolator = LinearInterpolator()
        addUpdateListener {
            loop = it.animatedValue as Float
            // 30 frames a second are enough here and leave the phone to the model.
            if (SystemClock.uptimeMillis() - drawnAt >= 30) invalidate()
        }
    }

    private val params = WindowManager.LayoutParams(
        (SIZE * dp).toInt(),
        (SIZE * dp).toInt(),
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        layoutInDisplayCutoutMode =
            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
    }

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
    }

    /** How it feels until something else is said. */
    var mood
        get() = face.mood
        set(value) {
            if (face.mood == value) return
            face.mood = value
            face.target = null
            feltAt = SystemClock.uptimeMillis()
            invalidate()
        }

    /** Feels [mood] for a moment. */
    fun feel(mood: Mood, millis: Long) {
        face.feel(mood, millis, SystemClock.uptimeMillis())
        invalidate()
        // Nothing else draws it again when animations are off.
        postDelayed({ invalidate() }, millis + 20)
    }

    /** Shakes its head: that did not work. */
    fun oops() {
        feel(Mood.OOPS, 800)
        run(520) { tilt = 11f * sin(it * 6f * PI.toFloat()) * (1f - it) }
    }

    /** Hops once, for a new app or a new task. */
    fun hop(mood: Mood) {
        feel(mood, 750)
        run(420) { lift = 16f * sin(it * PI.toFloat()) }
    }

    /** The user touched the screen at a point while it works. */
    fun touched(x: Float, y: Float) {
        val fromX = x - (tipX + 25f * dp)
        val fromY = y - (tipY + 27f * dp)
        if (hypot(fromX, fromY) > 46f * dp / SMALL) {
            face.target = Face.towards(fromX, fromY)
            postDelayed({ face.target = null }, 900)
            return feel(Mood.SURPRISED, 900)
        }
        val time = SystemClock.uptimeMillis()
        pokes = if (time - pokedAt < 900) pokes + 1 else 1
        pokedAt = time
        if (pokes >= 4) {
            pokes = 0
            feel(Mood.DIZZY, 1500)
            return run(900) { spin = 360f * it * it * (3f - 2f * it) }
        }
        feel(Mood.HAPPY, 800)
        run(520) {
            scale = 1f - .22f * exp(-3f * it) * cos(it * 4f * PI.toFloat())
            tilt = 9f * sin(it * 4f * PI.toFloat()) * (1f - it)
        }
    }

    /** Comes in after [wait] milliseconds. */
    fun show(wait: Long = 0) {
        val screen = resources.displayMetrics
        tipX = screen.widthPixels * .5f
        tipY = screen.heightPixels * .45f
        place()
        windows.addView(this, params)
        shown = true
        if (!ValueAnimator.areAnimatorsEnabled()) return
        idle.start()
        // Grows, and waves by wagging twice.
        feel(Mood.HAPPY, wait + 1000)
        if (wait > 0) scale = 0f
        run(900, wait) {
            val grown = (it / .45f).coerceAtMost(1f)
            scale = grown + sin(grown * PI.toFloat()) * .25f
            if (it > .45f) tilt = 13f * sin((it - .45f) / .55f * 4f * PI.toFloat())
        }
    }

    fun remove() {
        if (!shown) return
        shown = false
        idle.cancel()
        glide?.cancel()
        play?.cancel()
        windows.removeViewImmediate(this)
    }

    /** Glides to a point, leaning into the turn like something with weight. */
    fun moveTo(x: Float, y: Float, millis: Long = GLIDE_MILLIS) {
        if (!shown) return
        glide?.cancel()
        val fromX = tipX
        val fromY = tipY
        if (!ValueAnimator.areAnimatorsEnabled()) {
            tipX = x
            tipY = y
            return place()
        }
        // It looks where it goes.
        if (hypot(x - fromX, y - fromY) > 24f * dp / SMALL) {
            face.target = Face.towards(x - fromX, y - fromY)
            postDelayed({ face.target = null }, millis)
        }
        val far = (hypot(x - fromX, y - fromY) / (300f * dp / SMALL)).coerceAtMost(1f)
        heading = Math.toDegrees(atan2(y - fromY, x - fromX).toDouble()).toFloat()
        val lean = ((x - fromX) / resources.displayMetrics.widthPixels * 40f).coerceIn(-18f, 18f)
        glide = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = millis
            interpolator = PathInterpolator(.35f, 0f, .15f, 1f)
            addUpdateListener {
                val t = it.animatedValue as Float
                tipX = fromX + (x - fromX) * t
                tipY = fromY + (y - fromY) * t
                tilt = lean * sin(t * PI.toFloat())
                stretch = .16f * far * sin(t * PI.toFloat())
                place()
                invalidate()
            }
            start()
        }
    }

    /** Presses down, sends rings out from the tip and springs back. */
    fun tap(long: Boolean = false) {
        val millis = if (long) 900L else 620L
        feel(Mood.HAPPY, millis)
        run(millis) {
            pop = it
            scale = if (it < .16f) {
                1f - .3f * (it / .16f)
            } else {
                val u = (it - .16f) / .84f
                1f - .3f * exp(-3.4f * u) * cos(u * 3f * PI.toFloat())
            }
        }
    }

    /** Drags its finger over the screen when a list is scrolled. */
    fun swipe(fromX: Float, fromY: Float, toX: Float, toY: Float) {
        moveTo(fromX, fromY, 180)
        postDelayed({ moveTo(toX, toY, 320) }, 190)
    }

    /** Hops among stars when the task worked, or hangs its head, then leaves. */
    fun leave(ok: Boolean) {
        if (!shown || !ValueAnimator.areAnimatorsEnabled()) return remove()
        mood = if (ok) Mood.HAPPY else Mood.SAD
        val stay = if (ok) .75f else .8f
        run(if (ok) 1500 else 1300, then = ::remove) {
            if (it < stay) {
                if (!ok) return@run
                val t = it / stay
                lift = sin((t * 2f % 1f) * PI.toFloat()) * (if (t < .5f) 28f else 13f)
                if (t < .5f) spin = 360f * (t * 2f).let { u -> u * u * (3f - 2f * u) }
                stars = t
            } else {
                lift = 0f
                spin = 0f
                stars = 1f
                scale = 1f - (it - stay) / (1f - stay)
            }
        }
    }

    private fun run(
        millis: Long,
        wait: Long = 0,
        then: () -> Unit = {},
        frame: (Float) -> Unit,
    ) {
        if (!shown) return
        play?.cancel()
        if (!ValueAnimator.areAnimatorsEnabled()) return
        play = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = millis
            startDelay = wait
            interpolator = LinearInterpolator()
            addUpdateListener {
                frame(it.animatedValue as Float)
                invalidate()
            }
            addListener(object : AnimatorListenerAdapter() {
                private var cancelled = false

                override fun onAnimationCancel(animation: Animator) {
                    cancelled = true
                }

                override fun onAnimationEnd(animation: Animator) {
                    scale = 1f
                    lift = 0f
                    pop = 1f
                    tilt = 0f
                    spin = 0f
                    stars = 1f
                    if (cancelled) return
                    then()
                }
            })
            start()
        }
    }

    private fun place() {
        params.x = (tipX - TIP * dp).toInt()
        params.y = (tipY - TIP * dp).toInt()
        if (shown) windows.updateViewLayout(this, params)
    }

    /** Blinks, and what it does while it waits. */
    private fun live(time: Long) {
        if (time >= blinkAt) {
            if (blinkAt > 0) face.blink()
            blinkAt = time + Face.nextBlink()
        }
        val waited = time - feltAt
        when (face.now) {
            Mood.THINKING, Mood.BORED -> {
                // Looks up to one side and the other, and gets bored in between.
                val turn = waited % 14_000
                if (turn < 9_000) {
                    if (face.mood != Mood.THINKING) face.mood = Mood.THINKING
                    face.target = (if (turn / 1_600 % 2 == 0L) .5f else -.55f) to -.8f
                } else {
                    face.mood = Mood.BORED
                    face.target = (if (turn < 11_500) -.6f else .6f) to .45f
                }
            }
            Mood.TYPING -> face.target = (time / 90 % 9 / 4f - 1f) to .6f
            else -> if (seen == Mood.TYPING) face.target = null
        }
        seen = face.now
    }

    override fun onDraw(canvas: Canvas) {
        val time = SystemClock.uptimeMillis()
        drawnAt = time
        if (ValueAnimator.areAnimatorsEnabled()) live(time)
        face.step(time)
        canvas.scale(dp, dp)
        canvas.translate(TIP, TIP)
        if (pop < 1f) drawPop(canvas)
        if (stars < 1f) drawStars(canvas)
        // Asleep, it breathes slowly and hardly moves.
        val asleep = face.now == Mood.ASLEEP
        val float = sin(loop * (if (asleep) 1f else 2f) * PI.toFloat())
        canvas.translate(0f, float * 1.6f - lift + face.drop)
        canvas.rotate(tilt + face.tilt + float * 1.5f)
        canvas.rotate(spin, 25f, 27f)
        if (stretch > .005f) {
            canvas.rotate(heading)
            canvas.scale(1f + stretch, 1f - stretch * .7f)
            canvas.rotate(-heading)
        }
        ear += (loud - ear) * .35f
        canvas.scale(scale + ear * .3f, scale + ear * .3f)
        // From here the units are those of the picture.
        canvas.translate(-Face.TIP_X, -Face.TIP_Y)
        if (!asleep) drawWaves(canvas)
        face.draw(canvas, big = 1.22f)
        if (asleep) drawSleep(canvas)
        if (face.now == Mood.THINKING) drawThought(canvas)
    }

    private fun drawWaves(canvas: Canvas) {
        for (ring in 0..1) {
            val radius = 14.8f + ring * 8.7f
            val glow = .55f + .45f * sin((loop * 2f - ring * .25f) * 2f * PI.toFloat())
            shape.style = Paint.Style.STROKE
            for ((width, color) in listOf(5.6f to Color.WHITE, 3.4f to VIOLET)) {
                shape.strokeWidth = width
                shape.color = color
                shape.alpha = (255 * glow).toInt()
                canvas.drawArc(
                    11.2f - radius, 11.2f - radius, 11.2f + radius, 11.2f + radius,
                    172f, 106f, false, shape,
                )
            }
        }
    }

    /** Three dots above its head that light up in turn. */
    private fun drawThought(canvas: Canvas) {
        shape.style = Paint.Style.FILL
        for (i in 0..2) {
            val beat = sin((loop * 2f - i * .16f) * 2f * PI.toFloat()).coerceAtLeast(0f)
            val x = 44f + i * 10.5f
            val y = 8f - 3.5f * beat
            shape.color = Color.WHITE
            canvas.drawCircle(x, y, 4.9f, shape)
            shape.color = VIOLET
            shape.alpha = (110 + 145 * beat).toInt()
            canvas.drawCircle(x, y, 3.3f, shape)
        }
    }

    /** Two letters Z that rise and fade. */
    private fun drawSleep(canvas: Canvas) {
        shape.style = Paint.Style.STROKE
        for (i in 0..1) {
            val t = (loop + i * .5f) % 1f
            val size = 4f + 3.5f * t
            val x = 42f + 20f * t
            val y = 14f - 24f * t
            mark.rewind()
            mark.moveTo(x - size, y - size)
            mark.lineTo(x + size, y - size)
            mark.lineTo(x - size, y + size)
            mark.lineTo(x + size, y + size)
            halo(canvas, 2.6f, sin(t * PI.toFloat()))
        }
    }

    /** Stars that fly out of a finished task. */
    private fun drawStars(canvas: Canvas) {
        val out = 1f - (1f - stars) * (1f - stars)
        shape.style = Paint.Style.FILL_AND_STROKE
        for (i in 0 until 7) {
            val angle = i * 2f * PI.toFloat() / 7f - .5f
            val far = 30f + 38f * out
            val x = 24f + cos(angle) * far
            val y = 24f + sin(angle) * far
            val long = (if (i % 2 == 0) 6.5f else 4.5f) * sin(stars * PI.toFloat())
            val short = long * .3f
            mark.rewind()
            for (corner in 0 until 8) {
                val at = corner * PI.toFloat() / 4f + stars
                val r = if (corner % 2 == 0) long else short
                if (corner == 0) {
                    mark.moveTo(x + cos(at) * r, y + sin(at) * r)
                } else {
                    mark.lineTo(x + cos(at) * r, y + sin(at) * r)
                }
            }
            mark.close()
            halo(canvas, .6f, 1f)
        }
    }

    /** Draws [mark] in violet with white around it, for any background. */
    private fun halo(canvas: Canvas, width: Float, strength: Float) {
        for ((more, color) in listOf(2.6f to Color.WHITE, 0f to VIOLET)) {
            shape.strokeWidth = width + more
            shape.color = color
            shape.alpha = (255 * strength).toInt()
            canvas.drawPath(mark, shape)
        }
    }

    private fun drawPop(canvas: Canvas) {
        val out = 1f - (1f - pop) * (1f - pop)
        shape.style = Paint.Style.STROKE
        for ((width, color) in listOf(6f to Color.WHITE, 3.4f to VIOLET)) {
            shape.color = color
            shape.alpha = (255 * (1f - pop)).toInt()
            shape.strokeWidth = width * (1f - pop * .6f)
            canvas.drawCircle(0f, 0f, 6f + 32f * out, shape)
            for (i in 0 until 8) {
                val angle = i * PI.toFloat() / 4f + .4f
                val near = 16f + 24f * out
                val far = near + 9f * (1f - pop)
                canvas.drawLine(
                    cos(angle) * near, sin(angle) * near,
                    cos(angle) * far, sin(angle) * far,
                    shape,
                )
            }
        }
    }

    companion object {
        const val GLIDE_MILLIS = 260L

        /** The pointer is this much of the size it is drawn in. */
        private const val SMALL = .58f

        /** In units of the drawing: the window, and the tip in it. */
        private const val SIZE = 168f
        private const val TIP = 66f
        private val VIOLET = Color.rgb(106, 59, 255)
    }
}
