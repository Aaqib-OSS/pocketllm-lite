package app.blorple.control

import android.animation.Animator
import android.animation.AnimatorListenerAdapter
import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Point
import android.os.Build
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.RoundedCorner
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityManager
import android.view.animation.LinearInterpolator
import androidx.annotation.RequiresApi
import kotlin.concurrent.thread
import kotlin.math.abs

/**
 * Opens the bar: the pointer leaps out at [from], bursts into light and runs out
 * to the edges, while the app below blurs for that moment. [LaunchMotion] has
 * the moves. It only shows: touches pass through, and it leaves by itself.
 *
 * [onBar] is when the bar has room to come in, [onEdges] when [EdgeGlow] goes on
 * with the light, and [onEnd] when it is gone.
 */
@SuppressLint("ViewConstructor")
@RequiresApi(Build.VERSION_CODES.TIRAMISU)
class Launch(
    context: Context,
    private val windows: WindowManager,
    from: Point,
    private val onBar: () -> Unit,
    private val onEdges: () -> Unit,
    private val onEnd: () -> Unit,
) : View(context) {
    private val dp = resources.displayMetrics.density
    private val motion: LaunchMotion
    private val picture: LaunchPaint
    private val paint = Paint()
    private val steps = mutableListOf(
        LaunchMotion.BURST to { performHapticFeedback(HapticFeedbackConstants.CONTEXT_CLICK) },
        BAR to { onBar() },
        LaunchMotion.SETTLED to { onEdges() },
    )
    private var millis = 0f
    private var blurred = 0
    private var shown = false

    private val params = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
            WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
            WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        layoutInDisplayCutoutMode =
            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        if (windows.isCrossWindowBlurEnabled) {
            flags = flags or WindowManager.LayoutParams.FLAG_BLUR_BEHIND
        }
    }

    private val clock = ValueAnimator.ofFloat(0f, LaunchMotion.END).apply {
        duration = LaunchMotion.END.toLong()
        interpolator = LinearInterpolator()
        addUpdateListener { go(it.animatedValue as Float) }
        addListener(object : AnimatorListenerAdapter() {
            override fun onAnimationEnd(animation: Animator) {
                if (!shown) return
                remove()
                onEnd()
            }
        })
    }

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        val screen = windows.currentWindowMetrics
        val width = screen.bounds.width().toFloat()
        val height = screen.bounds.height().toFloat()
        val corner = screen.windowInsets.getRoundedCorner(RoundedCorner.POSITION_TOP_LEFT)?.radius ?: 0
        motion = LaunchMotion(width, height, dp, from.x.toFloat(), from.y.toFloat())
        picture = LaunchPaint(width, height, corner.toFloat(), dp)
        paint.shader = picture.shader
    }

    fun show() {
        motion.at(0f)
        windows.addView(this, params)
        shown = true
        clock.start()
    }

    private fun go(now: Float) {
        millis = now
        motion.at(now)
        blur((motion.behind * BLUR * dp).toInt())
        invalidate()
        while (steps.isNotEmpty() && now >= steps[0].first) steps.removeAt(0).second()
    }

    /** Every change asks Android to place the window again, so small ones wait. */
    private fun blur(radius: Int) {
        if (params.flags and WindowManager.LayoutParams.FLAG_BLUR_BEHIND == 0) return
        if (radius == blurred || radius != 0 && abs(radius - blurred) < 2 * dp) return
        blurred = radius
        params.blurBehindRadius = radius
        if (shown) windows.updateViewLayout(this, params)
    }

    override fun onDraw(canvas: Canvas) {
        picture.show(motion, millis / 1000f)
        canvas.drawPaint(paint)
    }

    /** Fades at once, for a user who is faster than it. */
    fun leave() {
        steps.clear()
        animate().alpha(0f).setDuration(180).withEndAction(::remove)
    }

    fun remove() {
        if (!shown) return
        shown = false
        animate().cancel()
        clock.cancel()
        windows.removeViewImmediate(this)
    }

    companion object {
        /** The hole has opened, and the liquid behind the bar is calm. */
        private const val BAR = 1040f
        private const val BLUR = 16f

        /** Older Androids cannot paint it, and some users want no such motion. */
        fun canShow(context: Context) = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ValueAnimator.areAnimatorsEnabled() &&
            !context.getSystemService(AccessibilityManager::class.java).isTouchExplorationEnabled

        /** Gets the picture ready before it is needed, which takes a moment. */
        fun warmUp() {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
            thread(name = "launch", isDaemon = true, priority = Thread.MIN_PRIORITY) { LaunchPaint.warmUp() }
        }
    }
}
