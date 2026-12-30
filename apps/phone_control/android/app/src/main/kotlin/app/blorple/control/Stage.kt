package app.blorple.control

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Rect
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.InsetDrawable
import android.graphics.drawable.LayerDrawable
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.FrameLayout
import kotlin.math.abs

/**
 * One still window over the whole screen, below the bar. In it are the light,
 * the outline of the control that is used next, and the pointer, so that none
 * of them needs Android to move a window.
 *
 * It keeps the user's touches from the app below while it [blocksTouches], and
 * [onBlocked] hears where each one was.
 */
@SuppressLint("ViewConstructor")
class Stage(
    context: Context,
    private val windows: WindowManager,
    private val onBlocked: (Float, Float) -> Unit,
) : FrameLayout(context) {
    val glow = EdgeGlow(context)
    val mascot = Mascot(context)
    private val outline = Outline(context)
    private val hideOutline = Runnable { outline.visibility = View.GONE }
    private var shown = false

    /** Where a touch arrived although it was to go through. */
    private var caught: Pair<Float, Float>? = null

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
        // Its corner is that of the screen, and so are all places in it.
        fitInsetsTypes = 0
        layoutInDisplayCutoutMode =
            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
    }

    init {
        importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        addView(glow, LayoutParams(-1, -1))
        addView(outline, LayoutParams(-1, -1))
        addView(mascot, LayoutParams(mascot.size, mascot.size, Gravity.TOP or Gravity.LEFT))
        outline.visibility = View.GONE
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

    /** Leaves the window empty, for a picture of the app below. */
    var isEmpty = false
        set(value) {
            field = value
            invalidate()
        }

    fun show() {
        windows.addView(this, params)
        shown = true
        glow.active = true
    }

    fun remove() {
        if (!shown) return
        shown = false
        outline.removeCallbacks(hideOutline)
        mascot.stop()
        glow.stop()
        windows.removeViewImmediate(this)
    }

    /** Lets one touch of Blorple's own through, or ends that. */
    fun letThrough(open: Boolean, blocks: Boolean) {
        if (open) caught = null
        blocksTouches = !open && blocks
    }

    /** Whether the touch at this point stopped here instead of going through. */
    fun caughtAt(x: Int, y: Int) = caught?.let { abs(it.first - x) < 2 && abs(it.second - y) < 2 } == true

    @SuppressLint("ClickableViewAccessibility")
    override fun onTouchEvent(event: MotionEvent): Boolean {
        if (event.actionMasked != MotionEvent.ACTION_DOWN) return true
        if (blocksTouches) {
            onBlocked(event.rawX, event.rawY)
        } else {
            caught = event.rawX to event.rawY
        }
        return true
    }

    override fun dispatchDraw(canvas: Canvas) {
        if (!isEmpty) super.dispatchDraw(canvas)
    }

    /** Outlines [control] for [millis]. */
    fun mark(control: Rect, millis: Long) {
        outline.around(control)
        outline.visibility = View.VISIBLE
        outline.removeCallbacks(hideOutline)
        outline.postDelayed(hideOutline, millis)
    }

    fun unmark() {
        outline.removeCallbacks(hideOutline)
        hideOutline.run()
    }

    /** White inside black shows on a light, a dark and a busy screen. */
    private class Outline(context: Context) : View(context) {
        private val dp = resources.displayMetrics.density
        private val line = LayerDrawable(
            arrayOf(ring(7, 16, Color.BLACK), InsetDrawable(ring(3, 14, Color.WHITE), px(2))),
        )

        private fun px(size: Int) = (size * dp).toInt()

        private fun ring(width: Int, corner: Int, color: Int) = GradientDrawable().apply {
            setStroke(px(width), color)
            cornerRadius = corner * dp
        }

        fun around(control: Rect) {
            line.bounds = Rect(control).apply { inset(-px(6), -px(6)) }
            invalidate()
        }

        override fun onDraw(canvas: Canvas) = line.draw(canvas)
    }
}
