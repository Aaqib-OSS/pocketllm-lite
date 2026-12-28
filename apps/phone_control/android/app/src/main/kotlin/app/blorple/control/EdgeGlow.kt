package app.blorple.control

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.SweepGradient
import android.os.Build
import android.os.SystemClock
import android.view.Gravity
import android.view.MotionEvent
import android.view.RoundedCorner
import android.view.View
import android.view.WindowInsets
import android.view.WindowManager
import android.view.animation.LinearInterpolator
import kotlin.math.PI
import kotlin.math.sin

/**
 * The light that runs around the screen while Blorple uses the phone. It also
 * keeps the user's touches from the app below, so the two do not get in each
 * other's way; [onBlocked] hears where each one was.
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
    private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val turn = Matrix()
    private var light: SweepGradient? = null
    private var corner = 28f * dp
    private var phase = 0f
    private var drawnAt = 0L
    private var shown = false

    private val run = ValueAnimator.ofFloat(0f, 1f).apply {
        duration = 5200
        repeatCount = ValueAnimator.INFINITE
        interpolator = LinearInterpolator()
        addUpdateListener {
            phase = it.animatedValue as Float
            // As with the pointer, 30 frames a second are enough.
            if (SystemClock.uptimeMillis() - drawnAt >= 30) invalidate()
        }
    }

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
            val moves = value && ValueAnimator.areAnimatorsEnabled()
            if (moves && !run.isStarted) run.start()
            if (moves) run.resume() else run.pause()
            animate().alpha(if (value) 1f else .35f).setDuration(260)
        }

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        alpha = 0f
    }

    fun show() {
        windows.addView(this, params)
        shown = true
        active = true
    }

    fun remove() {
        if (!shown) return
        shown = false
        run.cancel()
        animate().cancel()
        windows.removeViewImmediate(this)
    }

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked == MotionEvent.ACTION_DOWN) onBlocked(event.rawX, event.rawY)
        return true
    }

    override fun onSizeChanged(width: Int, height: Int, oldWidth: Int, oldHeight: Int) {
        light = SweepGradient(width / 2f, height / 2f, COLORS, null)
    }

    override fun onApplyWindowInsets(insets: WindowInsets): WindowInsets {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            insets.getRoundedCorner(RoundedCorner.POSITION_TOP_LEFT)
                ?.let { corner = it.radius.toFloat() }
        }
        return super.onApplyWindowInsets(insets)
    }

    override fun onDraw(canvas: Canvas) {
        drawnAt = SystemClock.uptimeMillis()
        val light = light ?: return
        turn.setRotate(phase * 360f, width / 2f, height / 2f)
        light.setLocalMatrix(turn)
        line.shader = light
        val breath = 1f + .22f * sin(phase * 4f * PI.toFloat())
        // Many faint lines, each wider than the last, add up to a soft edge.
        for (i in LAYERS downTo 0) {
            val share = i / LAYERS.toFloat()
            line.strokeWidth = (5f + 58f * share * share * breath) * dp
            line.alpha = if (i == 0) 255 else (15 + 34 * (1f - share)).toInt()
            canvas.drawRoundRect(0f, 0f, width.toFloat(), height.toFloat(), corner, corner, line)
        }
    }

    private companion object {
        const val LAYERS = 12
        val COLORS = intArrayOf(
            Color.rgb(106, 59, 255),
            Color.rgb(64, 132, 255),
            Color.argb(90, 120, 190, 255),
            Color.rgb(196, 92, 255),
            Color.rgb(255, 120, 196),
            Color.argb(110, 150, 110, 255),
            Color.rgb(106, 59, 255),
        )
    }
}
