package app.blorple.control

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.RectF
import android.os.Build
import android.os.SystemClock
import android.view.RoundedCorner
import android.view.View
import android.view.WindowInsets
import java.nio.IntBuffer
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread

/**
 * The light around the screen. It rises from the bottom with the user's voice,
 * sweeps while the words are worked out, and runs around while Blorple uses the
 * phone. Paused, it stands still and dim.
 */
class EdgeGlow(context: Context) : View(context) {
    private val dp = resources.displayMetrics.density
    private val paint = Paint(Paint.FILTER_BITMAP_FLAG)
    private var corner = 28f * dp
    private var light: Light? = null
    private var settledAt = 0L
    private var stopped = false
    private val next = Runnable { paintNext() }

    /** Whether Blorple is at work, or waits for the user. */
    var active = false
        set(value) {
            field = value
            fade()
            wake()
        }

    /** Stays dark while [Launch] brings the light. */
    var held = false
        set(value) {
            field = value
            fade()
            wake()
        }

    var glow = Glow.WORKING
        set(value) {
            field = value
            wake()
        }

    /** How loud the user speaks, from 0 to 1. */
    var loud = 0f

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        alpha = 0f
    }

    private fun fade() {
        animate().alpha(if (held) 0f else if (active) 1f else .35f).setDuration(260)
    }

    private fun wake() {
        // Long enough for one look to turn into the next without animations.
        settledAt = SystemClock.uptimeMillis() + 1500
        paintNext()
    }

    /** Goes out for good. */
    fun stop() {
        stopped = true
        removeCallbacks(next)
        animate().cancel()
        visibility = GONE
    }

    override fun onSizeChanged(width: Int, height: Int, oldWidth: Int, oldHeight: Int) {
        light = null
        paintNext()
    }

    override fun onApplyWindowInsets(insets: WindowInsets): WindowInsets {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val radius = insets.getRoundedCorner(RoundedCorner.POSITION_TOP_LEFT)?.radius?.toFloat()
            if (radius != null && radius != corner) {
                corner = radius
                light = null
                paintNext()
            }
        }
        return super.onApplyWindowInsets(insets)
    }

    /** The light for one size of the screen. Only [PAINTER] touches the field. */
    private class Light(width: Float, height: Float, corner: Float, dp: Float) {
        private val field by lazy { GlowField(width, height, corner) }

        /** Three, since the last ones may still be on their way to the screen. */
        private val pictures by lazy {
            List(3) { Bitmap.createBitmap(field.columns, field.rows, Bitmap.Config.ARGB_8888) }
        }
        private val step by lazy { field.cell * dp }
        val area by lazy {
            RectF(-step / 2, -step / 2, (field.columns - .5f) * step, (field.rows - .5f) * step)
        }

        /** How far from the edge there can be light while the middle is dark, in pixels. */
        val depth by lazy { GLOW_DEPTH * dp + step * 2 }
        private var turn = 0

        /** The one to show, once there is one, and whether its middle is dark. */
        var picture: Bitmap? = null
        var isRing = false
        var paintedAt = 0L
        var busy = false

        fun paint(glow: Glow, loud: Float, moves: Boolean, seconds: Float): Pair<Bitmap, Boolean> {
            field.glow = glow
            field.loud = loud
            field.moves = moves
            field.step(seconds)
            turn = (turn + 1) % pictures.size
            area
            depth
            return pictures[turn].also { it.copyPixelsFromBuffer(IntBuffer.wrap(field.pixels)) } to field.isRing
        }
    }

    override fun onDraw(canvas: Canvas) {
        val light = light ?: return
        val picture = light.picture ?: return
        val w = width.toFloat()
        val h = height.toFloat()
        val deep = light.depth
        if (!light.isRing || deep * 2 >= minOf(w, h)) {
            return canvas.drawBitmap(picture, null, light.area, paint)
        }
        // The middle is most of the screen, and nothing is there.
        fun strip(left: Float, top: Float, right: Float, bottom: Float) {
            canvas.save()
            canvas.clipRect(left, top, right, bottom)
            canvas.drawBitmap(picture, null, light.area, paint)
            canvas.restore()
        }
        // Whole pixels, so that no line shows where two of them meet.
        val near = deep.toInt().toFloat()
        strip(0f, 0f, w, near)
        strip(0f, h - near, w, h)
        strip(0f, near, near, h - near)
        strip(w - near, near, w, h - near)
    }

    /** Has the next picture painted when it is time, as long as there is something to see. */
    private fun paintNext() {
        removeCallbacks(next)
        if (stopped || held || width == 0 || height == 0) return
        val light = light ?: Light(width / dp, height / dp, corner / dp, dp).also { light = it }
        if (light.busy || light.picture != null && !active) return
        val moves = ValueAnimator.areAnimatorsEnabled()
        val time = SystemClock.uptimeMillis()
        if (glow == Glow.WORKING && !moves && light.picture != null && time > settledAt) return
        val since = time - light.paintedAt
        // 30 to 40 pictures a second are enough and leave the phone to the model.
        val pause = if (glow == Glow.WORKING) 30 else 22
        if (since < pause) return postOnAnimationDelayed(next, pause - since)
        val seconds = if (light.paintedAt == 0L) 0f else (since / 1000f).coerceAtMost(.05f)
        val now = glow
        val voice = loud
        light.paintedAt = time
        light.busy = true
        PAINTER.execute {
            val (picture, isRing) = light.paint(now, voice, moves, seconds)
            post {
                light.busy = false
                light.picture = picture
                light.isRing = isRing
                if (light !== this.light) return@post
                invalidate()
                paintNext()
            }
        }
    }

    companion object {
        /** Paints beside the main thread, which has the bar and the pointer to move. */
        private val PAINTER = Executors.newSingleThreadExecutor {
            Thread(it, "glow").apply { isDaemon = true }
        }
        private val warm = AtomicBoolean()

        /**
         * Android compiles code only once it has run for a while. This does it
         * once, when the first bar opens and before the user speaks, so that the
         * light does not start with a stutter.
         */
        fun warmUp() {
            if (warm.getAndSet(true)) return
            thread(name = "glow warm-up", isDaemon = true, priority = Thread.MIN_PRIORITY) {
                val field = GlowField(412f, 915f, 40f)
                field.loud = .5f
                val end = SystemClock.uptimeMillis() + 500
                for (i in 0 until 60) {
                    if (SystemClock.uptimeMillis() > end) break
                    field.glow = if (i % 3 == 0) Glow.WORKING else Glow.LISTENING
                    field.step(1 / 60f)
                }
            }
        }
    }
}
