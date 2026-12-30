package app.blorple.control

import android.app.Dialog
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ColorFilter
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.Rect
import android.graphics.Shader
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.view.Gravity
import android.view.View
import android.view.ViewTreeObserver
import android.view.WindowManager
import java.util.function.Consumer

/** The largest corner of a piece of glass, in dp. A button of twice this is round. */
private const val CORNER = 28f

/**
 * Dark glass that catches the light at two corners of its rim. The app below shines through when [clear], but
 * never so much that white text on it gets hard to read. [done] glass is green.
 */
internal class Glass(private val dp: Float, private val clear: () -> Boolean) : Drawable() {
    var done = false
        set(value) {
            field = value
            invalidateSelf()
        }

    private val fill = Paint(Paint.ANTI_ALIAS_FLAG)
    private val rim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = dp
    }

    override fun onBoundsChange(bounds: Rect) {
        // Steep, so that a wide piece shines along its upper and lower edge too.
        val slant = minOf(bounds.width(), bounds.height() * 2).toFloat()
        val x = bounds.exactCenterX()
        rim.shader = LinearGradient(
            x - slant / 2, bounds.top.toFloat(), x + slant / 2, bounds.bottom.toFloat(),
            intArrayOf(Color.argb(210, 255, 255, 255), Color.argb(40, 255, 255, 255), Color.argb(150, 255, 255, 255)),
            null,
            Shader.TileMode.CLAMP,
        )
    }

    override fun draw(canvas: Canvas) {
        fill.color = if (done) {
            Color.argb(if (clear()) GREEN else SOLID, 0, 92, 62)
        } else {
            Color.argb(if (clear()) CLEAR else SOLID, 24, 24, 27)
        }
        ring(canvas, 0, fill)
        // The bright line, and the light it throws a little way into the glass.
        for (step in 0..4) {
            rim.alpha = if (step == 0) 255 else 60 - step * 12
            ring(canvas, step, rim)
        }
    }

    private fun ring(canvas: Canvas, step: Int, paint: Paint) {
        val edge = (step + .5f) * dp
        val corner = minOf(CORNER * dp, bounds.height() / 2f) - edge
        canvas.drawRoundRect(
            bounds.left + edge, bounds.top + edge, bounds.right - edge, bounds.bottom - edge,
            corner, corner, paint,
        )
    }

    override fun setAlpha(alpha: Int) = Unit

    override fun setColorFilter(filter: ColorFilter?) = Unit

    @Deprecated("Deprecated in Java")
    override fun getOpacity() = PixelFormat.TRANSLUCENT

    companion object {
        /** White text on this over a white app still has a contrast of 5 to 1. */
        private const val CLEAR = 166

        /** The same contrast needs more of the lighter colour. */
        private const val GREEN = 215
        private const val SOLID = 238
    }
}

/**
 * Blurs the screen behind the visible ones of [pieces], which all lie in one
 * window. Android blurs whole windows only, so each piece has one of its own
 * right below. [corner] is where the window of the pieces is, or is about to be:
 * both are moved in one go, so that no blur stays behind.
 *
 * Without blur (before Android 12, and while the battery saver is on) there are
 * no such windows, and the glass is darker instead.
 */
internal class GlassBlur(
    private val context: Context,
    private val windows: WindowManager,
    private val corner: () -> Point,
    private val pieces: () -> List<View>,
) : ViewTreeObserver.OnGlobalLayoutListener {
    private val dp = context.resources.displayMetrics.density
    private var panes = emptyList<Pane>()
    private var watched: View? = null
    private val changed = Consumer<Boolean> { on ->
        clear = on
        if (!on) panes.forEach { it.cover(null, Point()) }
        pieces().forEach { it.invalidate() }
    }

    var clear = false
        private set

    /**
     * Makes one more window, which takes a few milliseconds. True until all are
     * there; only then may the bar, which has the pieces, be added above them.
     */
    fun grow(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || panes.size == MOST) return false
        panes = panes + Pane()
        return panes.size < MOST
    }

    /** Follows the pieces in [bar], which has just been added. */
    fun show(bar: View) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        watched = bar
        bar.viewTreeObserver.addOnGlobalLayoutListener(this)
        clear = windows.isCrossWindowBlurEnabled
        windows.addCrossWindowBlurEnabledListener(changed)
    }

    fun remove() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return
        watched?.let {
            windows.removeCrossWindowBlurEnabledListener(changed)
            it.viewTreeObserver.removeOnGlobalLayoutListener(this)
        }
        watched = null
        panes.forEach { it.dialog.dismiss() }
        panes = emptyList()
    }

    override fun onGlobalLayout() = follow()

    /** Puts the blur where the pieces are. */
    fun follow() {
        if (!clear) return
        val at = corner()
        val seen = pieces().filter { it.isShown && it.width > 0 }
        panes.forEachIndexed { index, pane -> pane.cover(seen.getOrNull(index), at) }
    }

    private inner class Pane {
        /** Only a window that belongs to a dialog can blur what is behind it. */
        val dialog = Dialog(context, android.R.style.Theme_Panel)
        private val at = IntArray(2)
        private val area = Rect()

        init {
            val window = dialog.window!!
            // The window makes its own view only when asked, and the blur needs it.
            window.decorView.importantForAccessibility =
                View.IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
            window.setBackgroundDrawable(
                // Clear itself; the blur takes the corners from it.
                GradientDrawable().apply {
                    setColor(Color.TRANSPARENT)
                    cornerRadius = CORNER * dp
                },
            )
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                window.setBackgroundBlurRadius((22 * dp).toInt())
            }
            window.attributes = window.attributes.apply {
                type = WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY
                flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS or
                    WindowManager.LayoutParams.FLAG_HARDWARE_ACCELERATED
                gravity = Gravity.TOP or Gravity.LEFT
                width = 1
                height = 1
                windowAnimations = 0
                fitInsetsTypes = 0
                layoutInDisplayCutoutMode =
                    WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                title = "Blorple glass"
            }
            dialog.show()
            window.decorView.visibility = View.GONE
        }

        fun cover(piece: View?, corner: Point) {
            val window = dialog.window ?: return
            val shown = if (piece == null) View.GONE else View.VISIBLE
            if (window.decorView.visibility != shown) window.decorView.visibility = shown
            if (piece == null) return
            piece.getLocationInWindow(at)
            at[0] += corner.x
            at[1] += corner.y
            if (area.left == at[0] && area.top == at[1] &&
                area.width() == piece.width && area.height() == piece.height
            ) {
                return
            }
            area.set(at[0], at[1], at[0] + piece.width, at[1] + piece.height)
            window.attributes = window.attributes.apply {
                x = area.left
                y = area.top
                width = area.width()
                height = area.height()
            }
        }
    }

    private companion object {
        /** The most pieces that are visible at once: a question, the cross and its answers. */
        const val MOST = 5
    }
}
