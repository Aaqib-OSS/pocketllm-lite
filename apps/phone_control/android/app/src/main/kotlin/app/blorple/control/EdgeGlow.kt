package app.blorple.control

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.RectF
import android.os.Build
import android.os.SystemClock
import android.view.Gravity
import android.view.MotionEvent
import android.view.RoundedCorner
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import java.nio.IntBuffer
import java.util.concurrent.Executors

/**
 * The light around the screen. It rises from the bottom with the user's voice,
 * sweeps while the words are worked out, and runs around while Blorple uses the
 * phone. It then also keeps the user's touches from the app below, so the two do
 * not get in each other's way; [onBlocked] hears where each one was.
 *
 * Paused, it stands still and dim, and touches go through.
 */
@SuppressLint("ViewConstructor")
class EdgeGlow(
    context: Context,
    private val windows: WindowManager,
    private val onBlocked: (Float, Float) -> Unit,
) : View(context) {
    private val dp = resources.displayMetrics.density
    private val paint = Paint(Paint.FILTER_BITMAP_FLAG)
    private var corner = 28f * dp
    private var light: Light? = null
    private var settledAt = 0L
    private var shown = false

    private val params = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.MATCH_PARENT,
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

    /** Whether touches of the user stop here. */
    var blocksTouches = false
        set(value) {
            if (field == value) return
            field = value
            val flag = WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
            params.flags = if (value) params.flags and flag.inv() else params.flags or flag
            if (shown) windows.updateViewLayout(this, params)
        }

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
        invalidate()
    }

    fun show() {
        windows.addView(this, params)
        shown = true
        active = true
    }

    fun remove() {
        if (!shown) return
        shown = false
        active = false
        animate().cancel()
        windows.removeViewImmediate(this)
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_DOWN) onBlocked(event.rawX, event.rawY)
        return true
    }

    override fun onSizeChanged(width: Int, height: Int, oldWidth: Int, oldHeight: Int) {
        light = null
    }

    override fun onApplyWindowInsets(insets: WindowInsets): WindowInsets {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val radius = insets.getRoundedCorner(RoundedCorner.POSITION_TOP_LEFT)?.radius?.toFloat()
            if (radius != null && radius != corner) {
                corner = radius
                light = null
                invalidate()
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
        private var turn = 0

        /** The one to show, once there is one. */
        var picture: Bitmap? = null
        var paintedAt = 0L
        var busy = false

        fun paint(glow: Glow, loud: Float, moves: Boolean, seconds: Float): Bitmap {
            field.glow = glow
            field.loud = loud
            field.moves = moves
            field.step(seconds)
            turn = (turn + 1) % pictures.size
            area
            return pictures[turn].also { it.copyPixelsFromBuffer(IntBuffer.wrap(field.pixels)) }
        }
    }

    override fun onDraw(canvas: Canvas) {
        if (width == 0 || height == 0) return
        val light = light ?: Light(width / dp, height / dp, corner / dp, dp).also { light = it }
        light.picture?.let { canvas.drawBitmap(it, null, light.area, paint) }
        if (light.busy || light.picture != null && !active) return
        val moves = ValueAnimator.areAnimatorsEnabled()
        val time = SystemClock.uptimeMillis()
        if (glow == Glow.WORKING && !moves && light.picture != null && time > settledAt) return
        val since = time - light.paintedAt
        // 30 pictures a second are enough while it works and leave the phone to the model.
        val pause = if (glow == Glow.WORKING) 30 else 14
        if (since < pause) return postInvalidateDelayed(pause - since)
        val seconds = if (light.paintedAt == 0L) 0f else (since / 1000f).coerceAtMost(.05f)
        val now = glow
        val voice = loud
        light.paintedAt = time
        light.busy = true
        PAINTER.execute {
            val picture = light.paint(now, voice, moves, seconds)
            post {
                light.busy = false
                light.picture = picture
                invalidate()
            }
        }
    }

    companion object {
        /** Paints beside the main thread, which has the bar and the pointer to move. */
        private val PAINTER = Executors.newSingleThreadExecutor {
            Thread(it, "glow").apply { isDaemon = true }
        }

        /**
         * Android compiles code only once it has run for a while. This does it
         * before the user speaks, so that the light does not start with a stutter.
         */
        fun warmUp() = PAINTER.execute {
            val field = GlowField(412f, 915f, 40f)
            field.loud = .5f
            val end = SystemClock.uptimeMillis() + 1500
            for (i in 0 until 90) {
                if (SystemClock.uptimeMillis() > end) break
                field.glow = if (i % 3 == 0) Glow.WORKING else Glow.LISTENING
                field.step(1 / 60f)
            }
        }
    }
}
