package app.blorple.control

import android.animation.ValueAnimator
import android.annotation.SuppressLint
import android.content.Context
import android.content.res.ColorStateList
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.Rect
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.graphics.drawable.InsetDrawable
import android.graphics.drawable.LayerDrawable
import android.graphics.drawable.RippleDrawable
import android.os.Bundle
import android.os.SystemClock
import android.text.InputFilter
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowInsets
import android.view.WindowManager
import android.view.accessibility.AccessibilityManager
import android.view.accessibility.AccessibilityNodeInfo
import android.view.animation.OvershootInterpolator
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import kotlin.math.hypot

/**
 * What the user sees over other apps while a task runs: the glow around the
 * screen, the pointer, and a bar. The bar is one row of glass pieces at the
 * bottom that stand apart. The user's spoken words, every step, the questions
 * only the user may answer and the result all appear in that same place.
 *
 * The user's touches are held back while Blorple works. They go through while
 * it is paused, asks something, or has ended.
 *
 * The bar goes where the user drags it, and a tap makes it small: only a sign,
 * Pause and Stop. It opens by itself for a question or a result.
 *
 * It is white on dark glass whatever the app below looks like. Every state has
 * its own sign and words, never only a colour, and text follows Android's font
 * size.
 */
@SuppressLint("ViewConstructor")
class PhoneControlOverlay(
    private val context: Context,
    private val onStop: () -> Unit,
    private val onSaid: (String) -> Unit,
    private val onPaused: (Boolean) -> Unit,
) {
    private val windows = context.getSystemService(WindowManager::class.java)
    private val density = context.resources.displayMetrics.density
    private val bigText = context.resources.configuration.fontScale > 1.25f
    private val sign = StateSign(context)
    private val message = SpokenText(context)
    private val detail = text(15f)

    /** Says above the result that the task is done. */
    private val heading = text(13f)
    private val tell = SignButton(Glyph.KEYBOARD) { openInput() }
    private val mute = SignButton(Glyph.MUTE) { onMute() }
    private val mic = SignButton(Glyph.MIC) { onMic() }
    private val send = SignButton(Glyph.SEND) { onMic() }
    private val pause = SignButton(Glyph.PAUSE) { setPaused(!paused) }
    private val stop = SignButton(Glyph.STOP) { stopNow() }
    private val answers = LinearLayout(context).apply { orientation = LinearLayout.VERTICAL }
    private val leaveInput = SignButton(Glyph.STOP) {
        closeInput()
        if (typing) setPaused(false)
    }.apply { contentDescription = context.getString(R.string.bar_cancel) }
    private val input = object : EditText(context) {
        /** The keyboard only opens for a window that has the focus, which comes late. */
        override fun onWindowFocusChanged(focused: Boolean) {
            super.onWindowFocusChanged(focused)
            if (!focused || !isShown) return
            post {
                context.getSystemService(InputMethodManager::class.java)
                    .showSoftInput(this, InputMethodManager.SHOW_IMPLICIT)
            }
        }
    }

    /** The field for a typed instruction, with its own two buttons. */
    private val inputRow = LinearLayout(context).apply { visibility = View.GONE }

    /** What is going on. A tap makes the bar small, or large again. */
    private val face = LinearLayout(context).apply { gravity = Gravity.CENTER_VERTICAL }
    private val row = LinearLayout(context).apply { gravity = Gravity.BOTTOM }

    /** Large text needs the whole width; the buttons go below it. */
    private val buttons = if (bigText) LinearLayout(context).apply { gravity = Gravity.END } else row

    /** A long question scrolls instead of pushing the buttons off the screen. */
    private val scroller = object : ScrollView(context) {
        override fun onMeasure(width: Int, height: Int) {
            val most = if (talking) dp(112) else resources.displayMetrics.heightPixels * 2 / 5
            super.onMeasure(width, MeasureSpec.makeMeasureSpec(most, MeasureSpec.AT_MOST))
        }

        /** Keeps the newest spoken words in sight. */
        override fun onLayout(changed: Boolean, l: Int, t: Int, r: Int, b: Int) {
            super.onLayout(changed, l, t, r, b)
            if (talking) scrollTo(0, message.height)
        }

        // With nothing to scroll, a touch is for the bar.
        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(event: MotionEvent) = scrolls && super.onTouchEvent(event)

        val scrolls get() = canScrollVertically(1) || canScrollVertically(-1)
    }

    private val bar = Bar(context)
    private val blur = GlassBlur(context, windows, ::corner) {
        if (waits) return@GlassBlur emptyList()
        listOf(face, mute, mic, pause, stop, input, leaveInput) +
            List(answers.childCount, answers::getChildAt).filter { it.background is Glass }
    }
    private val outline = outlineView()
    private val hideOutline = Runnable { outline.visibility = View.GONE }

    private val glow = EdgeGlow(context, windows) { x, y ->
        mascot.touched(x, y)
        // The screen is taken. Show where to get it back.
        pause.nudge()
    }

    /** Set by Pause and Stop. Nothing may be touched from that moment on. */
    @Volatile
    var halted = false
        private set
    private var paused = false

    /** Paused only while an instruction is typed. */
    private var typing = false

    /** Shows where the task is on the screen. */
    val mascot = Mascot(context, windows)
    private var answer: ((Int) -> Unit)? = null

    /** Starts to listen, or ends listening when the user has said it all. */
    private var onMic: () -> Unit = {}
    private var onMute: () -> Unit = {}
    private var shown = false

    /** Opens it, and the bar stays out of sight until there is room. */
    private var launch: Launch? = null
    private var waits = false

    private val settings = context.getSharedPreferences("bar", Context.MODE_PRIVATE)

    /** Where the user wants the bar, and whether small. */
    private var home = BarPlace(settings.getBoolean("high", false), settings.getInt("space", dp(20)))
    private var pillX = settings.getInt("x", dp(10))
    private var small = settings.getBoolean("small", false)

    /** Where it is while it leaves a control free at its own place. */
    private var away: BarPlace? = null

    /** The row belongs to the user's voice, or to an answer to it. */
    private var talking = false

    /** Small now. Questions and results always have the whole bar. */
    private var pill = false
    private var keyboardHeight = 0
    private var askedAt = 0L

    /** What Blorple is doing, shown again after a question is answered. */
    private var step = context.getString(R.string.bar_starting)

    private fun dp(value: Int) = (value * density).toInt()

    private inner class Bar(context: Context) : LinearLayout(context) {
        private val slop = ViewConfiguration.get(context).scaledTouchSlop
        private var fingerX = 0f
        private var fingerY = 0f
        private var startX = 0
        private var startY = 0

        /** This touch scrolls a question or edits text, or its drag is over. */
        private var kept = false
        var dragged = false
            private set

        override fun dispatchTouchEvent(event: MotionEvent): Boolean {
            // Refuse touches that passed through another app's window.
            if (event.flags and MotionEvent.FLAG_WINDOW_IS_OBSCURED != 0) return true
            return super.dispatchTouchEvent(event)
        }

        override fun onInterceptTouchEvent(event: MotionEvent): Boolean {
            follow(event)
            return dragged
        }

        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(event: MotionEvent): Boolean {
            follow(event)
            return true
        }

        private fun follow(event: MotionEvent) {
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    fingerX = event.rawX
                    fingerY = event.rawY
                    val at = IntArray(2)
                    getLocationOnScreen(at)
                    startX = at[0]
                    startY = at[1]
                    kept = talking || on(input, event) || scroller.scrolls && on(scroller, event)
                }
                MotionEvent.ACTION_MOVE -> {
                    val x = event.rawX - fingerX
                    val y = event.rawY - fingerY
                    if (!dragged && !kept && hypot(x, y) > slop) {
                        dragged = true
                        performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                    }
                    if (dragged) drag(startX + x.toInt(), startY + y.toInt())
                }
                MotionEvent.ACTION_POINTER_UP, MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
                    kept = true
                    if (!dragged) return
                    dragged = false
                    drop()
                }
            }
        }

        private fun on(view: View, event: MotionEvent): Boolean {
            if (!view.isShown) return false
            val area = Rect()
            return view.getGlobalVisibleRect(area) && area.contains(event.x.toInt(), event.y.toInt())
        }

        override fun onConfigurationChanged(now: Configuration) {
            super.onConfigurationChanged(now)
            place()
        }
    }

    private enum class State { READY, WORKING, LISTENING, THINKING, PAUSED, ASKING, DONE, FAILED }

    /** A small sign for what is going on. It moves only while Blorple works. */
    private class StateSign(context: Context) : View(context) {
        private val face = Face(context).apply { mood = Mood.CURIOUS }
        private var blinkAt = 0L
        private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        private val fill = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
        private val letter = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.rgb(24, 24, 27)
            textAlign = Paint.Align.CENTER
            typeface = Typeface.DEFAULT_BOLD
        }
        private val tick = Path()
        private var phase = 0f

        /** The app Blorple works in, inside the ring. */
        var app: Drawable? = null
            set(value) {
                field = value
                invalidate()
            }

        // Follows Android's "Remove animations": it then stands still.
        private val turn = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = 1600
            repeatCount = ValueAnimator.INFINITE
            addUpdateListener {
                phase = it.animatedValue as Float
                invalidate()
            }
        }

        var state = State.WORKING
            set(value) {
                field = value
                val moves = (value == State.WORKING || value == State.READY) &&
                    ValueAnimator.areAnimatorsEnabled()
                if (moves && !turn.isStarted) turn.start()
                if (!moves) turn.cancel()
                invalidate()
            }

        init {
            importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO
        }

        override fun onDetachedFromWindow() {
            turn.cancel()
            super.onDetachedFromWindow()
        }

        /** Comes in with a little jump. */
        fun pop() {
            if (!ValueAnimator.areAnimatorsEnabled()) return
            scaleX = .4f
            scaleY = .4f
            animate().scaleX(1f).scaleY(1f)
                .setInterpolator(OvershootInterpolator(3f)).setDuration(420)
        }

        override fun onDraw(canvas: Canvas) {
            val c = width / 2f
            val r = c * .8f
            if (state == State.READY) {
                val time = SystemClock.uptimeMillis()
                if (time >= blinkAt) {
                    if (blinkAt > 0) face.blink()
                    blinkAt = time + Face.nextBlink()
                }
                face.step(time)
                val size = height / Face.HEIGHT.toFloat()
                canvas.translate((width - Face.WIDTH * size) / 2f, 0f)
                canvas.scale(size, size)
                face.draw(canvas, big = 1.3f)
                return
            }
            line.color = if (state == State.DONE) Color.rgb(0, 92, 62) else Color.WHITE
            if (state == State.WORKING) {
                val icon = app
                val ring = if (icon == null) r else c * .93f
                line.strokeWidth = c * if (icon == null) .2f else .13f
                line.alpha = 90
                canvas.drawCircle(c, c, ring, line)
                line.alpha = 255
                canvas.drawArc(c - ring, c - ring, c + ring, c + ring, phase * 360f - 90f, 100f, false, line)
                if (icon != null) {
                    val half = (c * .68f).toInt()
                    icon.setBounds(c.toInt() - half, c.toInt() - half, c.toInt() + half, c.toInt() + half)
                    icon.draw(canvas)
                }
                return
            }
            canvas.drawCircle(c, c, r, fill)
            if (state == State.PAUSED) {
                line.color = letter.color
                line.strokeWidth = c * .22f
                for (x in listOf(c - r * .28f, c + r * .28f)) {
                    canvas.drawLine(x, c - r * .34f, x, c + r * .34f, line)
                }
                return
            }
            if (state == State.DONE) {
                line.strokeWidth = c * .2f
                tick.rewind()
                tick.moveTo(c - r * .42f, c + r * .02f)
                tick.lineTo(c - r * .08f, c + r * .36f)
                tick.lineTo(c + r * .46f, c - r * .32f)
                canvas.drawPath(tick, line)
                return
            }
            letter.textSize = r * 1.35f
            val y = c - (letter.ascent() + letter.descent()) / 2
            canvas.drawText(if (state == State.ASKING) "?" else "!", c, y, letter)
        }
    }

    private enum class Glyph { KEYBOARD, MIC, MUTE, MUTED, SEND, PAUSE, PLAY, STOP }

    /**
     * A round piece of glass with a sign, or only the sign for the keyboard.
     * Its words are for screen readers.
     */
    private inner class SignButton(sign: Glyph, onTap: () -> Unit) : View(context) {
        private val back = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE }
        private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = Color.WHITE
            style = Paint.Style.STROKE
            strokeWidth = dp(2).toFloat()
            strokeCap = Paint.Cap.ROUND
            strokeJoin = Paint.Join.ROUND
        }
        private val triangle = Path()

        var glyph = sign
            set(value) {
                field = value
                contentDescription = name(value)
                invalidate()
            }

        init {
            contentDescription = name(sign)
            if (sign != Glyph.KEYBOARD) background = glass()
            foreground = ripple()
            role(this)
            setOnClickListener {
                performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                onTap()
            }
        }

        private fun name(glyph: Glyph) = when (glyph) {
            Glyph.KEYBOARD -> context.getString(R.string.bar_tell)
            Glyph.MIC -> context.getString(R.string.bar_talk)
            Glyph.MUTE -> context.getString(R.string.bar_mute)
            Glyph.MUTED -> context.getString(R.string.bar_unmute)
            Glyph.SEND -> context.getString(R.string.bar_send)
            Glyph.PAUSE -> context.getString(R.string.bar_pause)
            Glyph.PLAY -> context.getString(R.string.bar_resume)
            Glyph.STOP -> context.getString(R.string.bar_stop)
        }

        /** Draws the eye to this button. */
        fun nudge() {
            performHapticFeedback(HapticFeedbackConstants.REJECT)
            if (!ValueAnimator.areAnimatorsEnabled()) return
            animate().cancel()
            scaleX = .75f
            scaleY = .75f
            animate().scaleX(1f).scaleY(1f)
                .setInterpolator(OvershootInterpolator(3f)).setDuration(420)
        }

        override fun onDraw(canvas: Canvas) {
            val x = width / 2f
            val y = height / 2f
            if (glyph != Glyph.KEYBOARD) {
                // White where the user has to see it: muted, paused, or ready to send.
                val stands = glyph == Glyph.MUTED || glyph == Glyph.SEND || glyph == Glyph.PLAY
                line.color = if (stands) Color.rgb(24, 24, 27) else Color.WHITE
                if (stands) canvas.drawCircle(x, y, x, back)
                line.strokeWidth = dp(5) / 2f
                val s = 6 * density
                when (glyph) {
                    Glyph.MIC, Glyph.MUTE, Glyph.MUTED -> {
                        canvas.drawRoundRect(x - s * .6f, y - s * 1.5f, x + s * .6f, y + s * .4f, s, s, line)
                        canvas.drawArc(x - s * 1.2f, y - s * 1.1f, x + s * 1.2f, y + s * 1.1f, 15f, 150f, false, line)
                        canvas.drawLine(x, y + s * 1.1f, x, y + s * 1.7f, line)
                        if (glyph == Glyph.MUTED) {
                            // The line stands free of the microphone it crosses.
                            line.color = back.color
                            line.strokeWidth = dp(7).toFloat()
                            canvas.drawLine(x - s * 1.4f, y - s * 1.5f, x + s * 1.4f, y + s * 1.5f, line)
                            line.color = Color.rgb(24, 24, 27)
                            line.strokeWidth = dp(5) / 2f
                            canvas.drawLine(x - s * 1.4f, y - s * 1.5f, x + s * 1.4f, y + s * 1.5f, line)
                        }
                    }
                    Glyph.SEND -> {
                        canvas.drawLine(x, y + s * 1.2f, x, y - s * 1.2f, line)
                        canvas.drawLine(x, y - s * 1.2f, x - s, y - s * .2f, line)
                        canvas.drawLine(x, y - s * 1.2f, x + s, y - s * .2f, line)
                    }
                    Glyph.STOP -> {
                        canvas.drawLine(x - s, y - s, x + s, y + s, line)
                        canvas.drawLine(x + s, y - s, x - s, y + s, line)
                    }
                    Glyph.PLAY -> {
                        triangle.rewind()
                        triangle.moveTo(x - s * .7f, y - s * 1.2f)
                        triangle.lineTo(x + s * 1.2f, y)
                        triangle.lineTo(x - s * .7f, y + s * 1.2f)
                        triangle.close()
                        canvas.drawPath(triangle, line)
                    }
                    else -> for (at in listOf(x - s * .8f, x + s * .8f)) {
                        canvas.drawLine(at, y - s * 1.1f, at, y + s * 1.1f, line)
                    }
                }
                return
            }
            val w = dp(11).toFloat()
            val h = dp(8).toFloat()
            canvas.drawRoundRect(x - w, y - h, x + w, y + h, dp(3).toFloat(), dp(3).toFloat(), line)
            for (i in -1..1) canvas.drawPoint(x + i * w * .55f, y - h * .35f, line)
            canvas.drawLine(x - w * .45f, y + h * .4f, x + w * .45f, y + h * .4f, line)
        }
    }

    private val params = WindowManager.LayoutParams(
        WindowManager.LayoutParams.MATCH_PARENT,
        WindowManager.LayoutParams.WRAP_CONTENT,
        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL,
        PixelFormat.TRANSLUCENT,
    ).apply {
        gravity = Gravity.TOP or Gravity.LEFT
        // It keeps clear of the system bars itself, wherever it is put.
        fitInsetsTypes = 0
        // Its place is counted from the edge of the screen, also beside a cutout.
        layoutInDisplayCutoutMode =
            WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
        title = "Blorple"
    }

    private val outlineParams = WindowManager.LayoutParams(
        1,
        1,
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
        bar.orientation = LinearLayout.VERTICAL
        // One stop for a screen reader, which reads new steps and questions.
        val words = LinearLayout(context).apply {
            orientation = LinearLayout.VERTICAL
            accessibilityLiveRegion = View.ACCESSIBILITY_LIVE_REGION_POLITE
            addView(heading)
            addView(message)
            addView(detail, LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) })
        }
        detail.apply {
            setPadding(dp(12), dp(8), dp(12), dp(8))
            background = GradientDrawable().apply {
                setColor(Color.argb(34, 255, 255, 255))
                cornerRadius = dp(14).toFloat()
            }
            visibility = View.GONE
        }
        heading.apply {
            text = context.getString(R.string.voice_done)
            typeface = Typeface.create(Typeface.DEFAULT, 600, false)
            setTextColor(Color.rgb(187, 247, 208))
            visibility = View.GONE
        }
        input.apply {
            setTextColor(Color.WHITE)
            setHintTextColor(Color.LTGRAY)
            textSize = 16f
            hint = context.getString(R.string.bar_tell)
            filters = arrayOf(InputFilter.LengthFilter(500))
            imeOptions = EditorInfo.IME_ACTION_SEND
            setSingleLine()
            minHeight = round
            setPadding(dp(20), 0, dp(20), 0)
            setOnEditorActionListener { _, action, _ ->
                if (action == EditorInfo.IME_ACTION_SEND) submit()
                true
            }
        }
        val gap = dp(8)
        face.apply {
            minimumHeight = round
            background = glass()
            setOnClickListener {
                performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                small = !small
                settings.edit().putBoolean("small", small).apply()
                idle()
            }
            // Alone, the sign makes a circle.
            val edge = (round - dp(32)) / 2
            addView(sign, LinearLayout.LayoutParams(dp(32), dp(32)).apply { setMargins(edge, 0, edge, 0) })
            addView(
                scroller.apply {
                    isVerticalScrollBarEnabled = false
                    addView(words)
                },
                LinearLayout.LayoutParams(0, -2, 1f),
            )
            addView(tell, LinearLayout.LayoutParams(dp(48), dp(48)).apply { marginEnd = dp(4) })
        }
        words.setPadding(0, dp(8), 0, dp(8))
        movable(face)
        movable(message)
        if (!bigText) row.addView(mute, roundParams().apply { marginEnd = gap })
        row.addView(face, LinearLayout.LayoutParams(0, -2, 1f))
        bar.addView(row, LinearLayout.LayoutParams(-1, -2))
        for (one in listOfNotNull(mute.takeIf { bigText }, mic, pause, send, stop)) {
            buttons.addView(one, roundParams().apply { marginStart = gap })
        }
        if (bigText) bar.addView(buttons, LinearLayout.LayoutParams(-1, -2).apply { topMargin = gap })
        inputRow.addView(
            input.apply { background = glass() },
            LinearLayout.LayoutParams(0, -2, 1f),
        )
        for (one in listOf(SignButton(Glyph.SEND) { submit() }, leaveInput)) {
            inputRow.addView(one, roundParams().apply { marginStart = gap })
        }
        bar.addView(inputRow, LinearLayout.LayoutParams(-1, -2).apply { topMargin = gap })
        bar.addView(answers, LinearLayout.LayoutParams(-1, -2))
        // A bar that grew must not reach off the screen or behind the keyboard.
        bar.addOnLayoutChangeListener { _, _, _, right, bottom, _, _, oldRight, oldBottom ->
            if (right != oldRight || bottom != oldBottom) bar.post { place() }
        }
    }

    /** Lets a screen reader move the bar, which others do by dragging it. */
    private fun movable(view: View) {
        view.accessibilityDelegate = object : View.AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                val move = if (atTop) context.getString(R.string.bar_move_down) else context.getString(R.string.bar_move_up)
                info.addAction(AccessibilityNodeInfo.AccessibilityAction(R.id.move_bar, move))
                if (!host.isClickable) return
                info.className = "android.widget.Button"
                val size = if (pill) context.getString(R.string.bar_expand) else context.getString(R.string.bar_minimize)
                info.addAction(
                    AccessibilityNodeInfo.AccessibilityAction(AccessibilityNodeInfo.ACTION_CLICK, size),
                )
            }

            override fun performAccessibilityAction(host: View, action: Int, args: Bundle?): Boolean {
                if (action != R.id.move_bar) return super.performAccessibilityAction(host, action, args)
                settle(BarPlace(!atTop, dp(20)))
                return true
            }
        }
    }

    private fun glass() = Glass(density) { blur.clear }

    /** How large a button is. A narrow screen needs the room for the words. */
    private val round get() = dp(if (context.resources.configuration.screenWidthDp < 390) 48 else 56)

    private fun roundParams() = LinearLayout.LayoutParams(round, round)

    /** Gives the row to the user's voice, or takes it back for the task. */
    private fun talking(on: Boolean) {
        if (on == talking) return
        talking = on
        message.clear()
        message.gravity = if (on) Gravity.CENTER else Gravity.START
        sign.visibility = if (on) View.GONE else View.VISIBLE
        scroller.setPadding(if (on) dp(20) else 0, 0, if (on) dp(20) else 0, 0)
    }

    /** Makes the bar small or whole again. Only then [open] answers a tap. */
    private fun shape(small: Boolean, open: Boolean) {
        pill = small
        val rest = if (small) View.GONE else View.VISIBLE
        scroller.visibility = rest
        answers.visibility = rest
        if (small) tell.visibility = View.GONE
        // Without the keyboard sign the words need an edge of their own.
        val end = if (small || tell.visibility == View.VISIBLE || talking) 0 else dp(20)
        face.setPadding(0, 0, end, 0)
        face.isClickable = open
        face.isFocusable = open
        face.foreground = if (open) ripple() else null
        // The words are hidden when it is small, but still read out.
        face.contentDescription = if (small) message.now else null
        face.accessibilityLiveRegion = if (small) {
            View.ACCESSIBILITY_LIVE_REGION_POLITE
        } else {
            View.ACCESSIBILITY_LIVE_REGION_NONE
        }
        for (one in setOf(row, buttons)) one.layoutParams = one.layoutParams.apply { width = if (small) -2 else -1 }
        place()
    }

    private fun text(size: Float) = TextView(context).apply {
        setTextColor(Color.WHITE)
        textSize = size
    }

    private fun ripple(): RippleDrawable {
        val mask = GradientDrawable().apply {
            setColor(Color.WHITE)
            cornerRadius = dp(28).toFloat()
        }
        return RippleDrawable(ColorStateList.valueOf(Color.argb(90, 161, 161, 170)), null, mask)
    }

    private fun role(view: View) {
        view.isClickable = true
        view.isFocusable = true
        view.accessibilityDelegate = object : View.AccessibilityDelegate() {
            override fun onInitializeAccessibilityNodeInfo(host: View, info: AccessibilityNodeInfo) {
                super.onInitializeAccessibilityNodeInfo(host, info)
                info.className = "android.widget.Button"
            }
        }
    }

    private fun button(title: String, filled: Boolean, onTap: () -> Unit) = text(16f).apply {
        text = title
        gravity = Gravity.CENTER
        typeface = Typeface.create(Typeface.DEFAULT, 500, false)
        minHeight = dp(48)
        minWidth = dp(64)
        setPadding(dp(18), dp(8), dp(18), dp(8))
        setTextColor(if (filled) Color.BLACK else Color.WHITE)
        background = if (filled) {
            GradientDrawable().apply {
                setColor(Color.WHITE)
                cornerRadius = dp(28).toFloat()
            }
        } else {
            glass()
        }
        foreground = ripple()
        role(this)
        setOnClickListener { onTap() }
    }

    /**
     * The first thing it shows is a running task, unless it [asks] for one. When
     * the user opens it, the pointer [leaps] in, out of the button at [from] or
     * else from where the bar will be.
     */
    fun show(asks: Boolean = false, leaps: Boolean = false, from: Point? = null) {
        shown = true
        position()
        bar.accessibilityPaneTitle = "Blorple"
        val opening = if (leaps && Launch.canShow(context)) launch(from ?: barMiddle()) else null
        waits = opening != null
        glow.held = waits
        bar.alpha = if (waits) 0f else 1f
        // In this order: the bar and its questions stay above everything else.
        glow.show()
        opening?.show()
        windows.addView(outline, outlineParams)
        mascot.show(if (waits) LaunchMotion.SETTLED.toLong() else 0)
        blur.show(bar)
        windows.addView(bar, params)
        if (!asks) idle()
        launch = opening
    }

    @SuppressLint("NewApi") // Launch.canShow knows.
    private fun launch(from: Point) = Launch(
        context,
        windows,
        from,
        onBar = ::comeIn,
        onEdges = { glow.held = false },
        onEnd = { launch = null },
    )

    private fun barMiddle(): Point {
        val room = room()
        val half = round / 2
        return Point(room.centerX(), if (atTop) room.top + home.gap + half else room.bottom - home.gap - half)
    }

    private fun comeIn() {
        if (!waits) return
        waits = false
        bar.animate().alpha(1f).setDuration(220)
        blur.follow()
        sign.pop()
    }

    /** What the user said or has to answer does not wait for the opening. */
    private fun cutLaunch() {
        val opening = launch ?: return
        launch = null
        opening.leave()
        glow.held = false
        comeIn()
    }

    /** Asks for a task. [onTalk] listens to a spoken one. */
    fun ready(onTalk: () -> Unit) {
        question(context.getString(R.string.bar_ready))
        tell.visibility = View.VISIBLE
        tell.contentDescription = context.getString(R.string.bar_type)
        input.hint = context.getString(R.string.bar_ready)
        mic.glyph = Glyph.MIC
        mic.visibility = View.VISIBLE
        onMic = onTalk
        shape(small = false, open = false)
        state(State.READY)
    }

    val isReady get() = sign.state == State.READY && inputRow.visibility == View.GONE

    /** Lets one touch of Blorple's own through to the app below. */
    fun letThrough(open: Boolean) {
        glow.blocksTouches = !open && sign.state == State.WORKING
    }

    /** Takes everything that moves out of the way of a picture of the app. */
    fun hideForPicture(hide: Boolean) {
        glow.visibility = if (hide) View.INVISIBLE else View.VISIBLE
        mascot.visibility = glow.visibility
    }

    private fun state(now: State) {
        if (now != State.READY && now != State.LISTENING) cutLaunch()
        sign.state = now
        mascot.mood = when (now) {
            State.LISTENING -> Mood.LISTENING
            State.THINKING -> Mood.THINKING
            State.PAUSED -> Mood.ASLEEP
            State.ASKING -> Mood.CURIOUS
            else -> Mood.CALM
        }
        mascot.visibility = if (now == State.READY) View.INVISIBLE else View.VISIBLE
        glow.glow = when (now) {
            State.LISTENING -> Glow.LISTENING
            State.THINKING -> Glow.THINKING
            else -> Glow.WORKING
        }
        glow.active = now == State.WORKING || now == State.LISTENING || now == State.THINKING
        glow.blocksTouches = now == State.WORKING
        // A screen that goes off ends the task, and a model can take a while.
        bar.keepScreenOn = glow.active || now == State.ASKING
    }

    /** Hands the phone to the user, or back to Blorple. */
    private fun setPaused(on: Boolean) {
        paused = on
        halted = on
        if (!on) typing = false
        pause.glyph = if (on) Glyph.PLAY else Glyph.PAUSE
        hideOutline.run()
        idle()
        onPaused(on)
    }

    /** Hands the task over while the user says something. */
    fun pauseForVoice() {
        if (!paused) typing = true
        setPaused(true)
    }

    /** An instruction from the user, typed or spoken. */
    fun say(said: String) {
        if (sign.state == State.READY) return onSaid(said)
        step = said
        onSaid(said)
        if (paused) setPaused(false) else idle()
    }

    /** Goes on as before when nothing was said. */
    fun resumeAfterVoice() {
        if (typing) setPaused(false) else idle()
    }

    private fun stopNow() {
        // Only a last word is left, and the cross closes it.
        if (sign.state == State.DONE || sign.state == State.FAILED) return remove()
        if (sign.state == State.READY) return onStop()
        halted = true
        stop.isEnabled = false
        hideOutline.run()
        glow.active = false
        glow.blocksTouches = false
        onStop()
        // The task answers with a last word. If it cannot, nothing stays here.
        bar.postDelayed({
            if (sign.state != State.DONE && sign.state != State.FAILED) remove()
        }, 2500)
    }

    private fun idle() {
        clearAnswers()
        detail.visibility = View.GONE
        talking(false)
        message.textSize = 16f
        message.maxLines = 4
        if (paused) message.caption(context.getString(R.string.bar_paused)) else message.words(step)
        buttons(View.VISIBLE)
        shape(small, open = true)
        state(if (paused) State.PAUSED else State.WORKING)
    }

    /**
     * Waits for the user's words. The cross takes it back, and [onSaid] is for
     * who does not want to wait until the silence is noticed.
     */
    fun listen(onSaid: () -> Unit, onMute: () -> Unit) {
        mascot.performHapticFeedback(HapticFeedbackConstants.CONFIRM)
        onMic = onSaid
        this.onMute = onMute
        speak()
        mute.visibility = View.VISIBLE
        muted(false)
    }

    /** Shows whether the microphone is off, and what was said before that. */
    fun muted(off: Boolean) {
        mute.glyph = if (off) Glyph.MUTED else Glyph.MUTE
        level(0f)
        if (message.hasWords) return
        message.caption(context.getString(if (off) R.string.voice_muted else R.string.voice_listening))
    }

    /** Shows what was understood so far. */
    fun hears(words: String) {
        comeIn()
        message.words(words)
        // The last words can still change after the user has finished.
        if (sign.state == State.LISTENING) send.visibility = View.VISIBLE
    }

    /** The user has finished, and the last words are worked out. */
    fun thinks(words: String? = null) {
        level(0f)
        speak(State.THINKING)
        if (words != null) hears(words)
        if (!message.hasWords) message.caption(context.getString(R.string.voice_moment))
    }

    /** Shows an answer to a spoken command. */
    fun answers(text: String) {
        speak()
        hears(text)
        send.visibility = View.GONE
    }

    private fun speak(now: State = State.LISTENING) {
        closeInput()
        talking(true)
        message.textSize = 17f
        message.maxLines = Int.MAX_VALUE
        detail.visibility = View.GONE
        clearAnswers()
        buttons(View.GONE)
        stop.visibility = View.VISIBLE
        away = null
        shape(small = false, open = false)
        state(now)
    }

    /** The user's words are a task now, which begins in a moment. */
    fun begin(task: String) {
        thinks(task)
        state(State.WORKING)
        glow.glow = Glow.THINKING
        mascot.hop(Mood.HAPPY)
    }

    /** How loud the user speaks, from 0 to 1. The pointer and the light grow with it. */
    fun level(loud: Float) {
        mascot.loud = loud
        glow.loud = loud
    }

    /** Says what the user has to do first, and leaves the screen to them. */
    fun waitFor(text: String) {
        question(text)
        // It would sit on the keys of the lock screen.
        mascot.visibility = View.INVISIBLE
    }

    private fun buttons(visibility: Int) {
        for (one in listOf(mute, mic, send)) one.visibility = View.GONE
        tell.visibility = visibility
        pause.visibility = visibility
        stop.visibility = visibility
    }

    private fun clearAnswers() {
        answers.removeAllViews()
        answers.orientation = LinearLayout.VERTICAL
    }

    /** Turns the glass of the words green for a task that is done. */
    private fun green(on: Boolean) {
        (face.background as Glass).done = on
        heading.visibility = if (on) View.VISIBLE else View.GONE
    }

    /** Large words, and only the cross beside them. */
    private fun question(text: String) {
        closeInput()
        hideOutline.run()
        val parts = text.split("\n\n", limit = 2)
        talking(false)
        green(false)
        message.words(parts[0])
        message.textSize = 18f
        message.maxLines = Int.MAX_VALUE
        detail.text = parts.getOrNull(1).orEmpty()
        detail.visibility = if (parts.size > 1) View.VISIBLE else View.GONE
        buttons(View.GONE)
        stop.visibility = View.VISIBLE
        shape(small = false, open = false)
        state(State.ASKING)
        clearAnswers()
        // A question is for the user, so the screen reader goes to it.
        message.post {
            message.performAccessibilityAction(
                AccessibilityNodeInfo.AccessibilityAction.ACTION_ACCESSIBILITY_FOCUS.id,
                null,
            )
        }
    }

    private fun answerParams() = LinearLayout.LayoutParams(-1, -2).apply { topMargin = dp(8) }

    private fun addAnswer(title: String, filled: Boolean, onTap: () -> Unit) {
        answers.addView(button(title, filled, onTap).apply { minHeight = dp(52) }, answerParams())
    }

    private fun sideBySide() {
        val (yes, no) = List(2, answers::getChildAt)
        answers.removeAllViews()
        answers.orientation = LinearLayout.HORIZONTAL
        for (one in listOf(no, yes)) {
            answers.addView(
                one,
                LinearLayout.LayoutParams(0, -1, 1f).apply {
                    topMargin = dp(8)
                    if (one === yes) marginStart = dp(8)
                },
            )
        }
    }

    /**
     * Several answers in one button. A tap gives the first, and the arrow opens
     * the others on the side away from the edge, so that nothing moves under
     * the finger.
     */
    private inner class Choices(titles: List<String>) : LinearLayout(context) {
        private val others = titles.drop(1).mapIndexed { index, title -> item(title) { reply(index + 1) } }
        private val arrow = Arrow { open(!opened) }
        private var opened = false

        init {
            orientation = VERTICAL
            background = glass()
            val first = LinearLayout(context).apply {
                gravity = Gravity.CENTER_VERTICAL
                // As wide as the arrow, so that the words stay in the middle.
                addView(item(titles[0]) { reply(0) }.apply { setPadding(dp(56), 0, 0, 0) }, LayoutParams(0, -1, 1f))
                addView(arrow, LayoutParams(dp(56), dp(52)))
            }
            others.forEach { addView(it.apply { visibility = View.GONE }, LayoutParams(-1, -2)) }
            addView(first, if (atTop) 0 else childCount, LayoutParams(-1, -2))
        }

        private fun item(title: String, onTap: () -> Unit) =
            button(title, filled = false, onTap).apply {
                background = null
                minHeight = dp(52)
            }

        private fun open(on: Boolean) {
            opened = on
            others.forEach { it.visibility = if (on) View.VISIBLE else View.GONE }
            arrow.up = on == atTop
            arrow.contentDescription =
                context.getString(if (on) R.string.bar_close else R.string.bar_more)
        }

        private inner class Arrow(onTap: () -> Unit) : View(context) {
            private val line = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                style = Paint.Style.STROKE
                strokeWidth = dp(5) / 2f
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
            }
            private val shape = Path()

            /** It points to where the others are, or will be. */
            var up = !atTop
                set(value) {
                    field = value
                    invalidate()
                }

            init {
                contentDescription = context.getString(R.string.bar_more)
                foreground = ripple()
                role(this)
                setOnClickListener {
                    performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
                    onTap()
                }
            }

            override fun onDraw(canvas: Canvas) {
                val x = width / 2f
                val y = height / 2f
                val s = 6 * density
                val tip = if (up) -s / 2 else s / 2
                shape.rewind()
                shape.moveTo(x - s, y - tip)
                shape.lineTo(x, y + tip)
                shape.lineTo(x + s, y - tip)
                canvas.drawPath(shape, line)
            }
        }
    }

    /** Shows the icon of the app the task is in, or none. */
    fun inApp(icon: Drawable?) {
        sign.app = icon
    }

    fun status(text: String) {
        step = text
        if (answer != null) return
        // An instruction being typed keeps its buttons.
        if (paused) return
        if (sign.state != State.WORKING || talking) return idle()
        message.words(text)
        if (pill) face.contentDescription = text
    }

    fun ask(text: String, choices: List<String>, about: Rect?, onAnswer: (Int) -> Unit) {
        answer?.invoke(-1)
        answer = onAnswer
        askedAt = SystemClock.uptimeMillis()
        question(text)
        choices.forEachIndexed { index, title ->
            // No choice stands out, unless there is only one.
            if (choices.size < 3) addAnswer(title, filled = choices.size == 1) { reply(index) }
        }
        if (choices.size > 2) answers.addView(Choices(choices), answerParams())
        // Yes and no share a row, no first, when their words have the room.
        if (choices.size == 2 && !bigText) sideBySide()
        // With one answer the user does the step, and it would be in the way.
        if (choices.size == 1) mascot.visibility = View.INVISIBLE
        if (about == null) return
        // For as long as the question stands.
        mark(about, 600_000)
        // Only after this layout is the size of the question known.
        bar.addOnLayoutChangeListener(object : View.OnLayoutChangeListener {
            override fun onLayoutChange(
                view: View,
                left: Int, top: Int, right: Int, bottom: Int,
                oldLeft: Int, oldTop: Int, oldRight: Int, oldBottom: Int,
            ) {
                view.removeOnLayoutChangeListener(this)
                view.post { makeRoomFor(about) }
            }
        })
    }

    fun askInWords(text: String) {
        question(text)
        addAnswer(context.getString(R.string.bar_answer), filled = true) { openInput() }
    }

    private fun reply(index: Int) {
        // A tap this soon was meant for what was here before the question.
        if (SystemClock.uptimeMillis() - askedAt < 700) return
        val waiting = answer ?: return
        answer = null
        idle()
        hideOutline.run()
        waiting(index)
    }

    private fun openInput() {
        // The keyboard needs the user's touches, so Blorple waits.
        if (sign.state == State.WORKING) {
            typing = true
            setPaused(true)
        }
        clearAnswers()
        buttons(View.GONE)
        shape(small = false, open = false)
        // A question stays in sight above its answer.
        if (sign.state != State.ASKING) row.visibility = View.GONE
        inputRow.visibility = View.VISIBLE
        focusable(true)
        input.requestFocus()
    }

    private fun submit() {
        val said = input.text.toString().trim()
        closeInput()
        if (said.isNotEmpty()) say(said)
    }

    private fun closeInput() {
        if (inputRow.visibility == View.GONE) return
        context.getSystemService(InputMethodManager::class.java)
            .hideSoftInputFromWindow(input.windowToken, 0)
        input.text.clear()
        inputRow.visibility = View.GONE
        row.visibility = View.VISIBLE
        focusable(false)
        clearAnswers()
        if (sign.state == State.READY) {
            ready(onMic)
        } else if (sign.state == State.ASKING) {
            stop.visibility = View.VISIBLE
            addAnswer(context.getString(R.string.bar_answer), filled = true) { openInput() }
        } else {
            buttons(View.VISIBLE)
            shape(small, open = true)
        }
    }

    private fun focusable(on: Boolean) {
        val flag = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
        params.flags = if (on) params.flags and flag.inv() else params.flags or flag
        if (shown) windows.updateViewLayout(bar, params)
    }

    fun covers(area: Rect): Boolean {
        if (!shown) return false
        val at = IntArray(2)
        bar.getLocationOnScreen(at)
        return Rect.intersects(area, Rect(at[0], at[1], at[0] + bar.width, at[1] + bar.height))
    }

    private val atTop get() = (away ?: home).atTop

    /** The part of the screen without system bars and cutouts. */
    private fun room(): Rect {
        val screen = windows.currentWindowMetrics
        val edge = screen.windowInsets.getInsetsIgnoringVisibility(
            WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
        )
        return Rect(screen.bounds).apply { inset(edge) }
    }

    /** Where an open keyboard starts, or the end of the screen. */
    private fun keys(room: Rect) = if (keyboardHeight > 0) {
        minOf(room.bottom, windows.currentWindowMetrics.bounds.height() - keyboardHeight - dp(8))
    } else {
        room.bottom
    }

    /** What the bar covers at [place]. */
    private fun spot(place: BarPlace): Rect {
        val room = room()
        val wide = if (pill) bar.width else (room.width() - dp(12) * 2).coerceAtMost(dp(560))
        val left = if (pill) {
            (room.left + pillX).coerceAtMost(room.right - wide).coerceAtLeast(room.left)
        } else {
            room.centerX() - wide / 2
        }
        val y = place.top(bar.height, room.top, room.bottom, keys(room))
        return Rect(left, y, left + wide, y + bar.height)
    }

    /**
     * Leaves [area] free: at the user's place when that is clear of it, else
     * right beside it.
     */
    fun makeRoomFor(area: Rect) {
        if (!shown || bar.dragged || talking) return
        val own = spot(home)
        val room = room()
        val next = if (Rect.intersects(area, own)) {
            val y = BarPlace.beside(
                own.top, own.height(), area.top, area.bottom, room.top, keys(room), dp(12),
            )
            BarPlace.at(y, own.height(), room.top, room.bottom)
        } else {
            null
        }
        if (next == away) return
        away = next
        place()
    }

    /** Keeps the bar off the keyboard, which starts at [keyboard] when it is open. */
    fun stayAbove(keyboard: Int?) {
        val height = keyboard?.let { windows.maximumWindowMetrics.bounds.height() - it } ?: 0
        if (height == keyboardHeight) return
        keyboardHeight = height
        place()
    }

    private fun position() {
        val at = spot(away ?: home)
        params.width = if (pill) WindowManager.LayoutParams.WRAP_CONTENT else at.width()
        params.x = at.left
        // Held at the end it is near, so that it grows towards the middle.
        params.gravity = Gravity.LEFT or if (atTop) Gravity.TOP else Gravity.BOTTOM
        params.y = if (atTop) at.top else windows.currentWindowMetrics.bounds.height() - at.bottom
    }

    private fun place() {
        if (!shown || !bar.isAttachedToWindow || bar.dragged) return
        position()
        windows.updateViewLayout(bar, params)
        blur.follow()
    }

    /** The upper left corner of the bar as [params] have it. */
    private fun corner() = Point(
        params.x,
        if (params.gravity and Gravity.BOTTOM == Gravity.BOTTOM) {
            windows.currentWindowMetrics.bounds.height() - params.y - bar.height
        } else {
            params.y
        },
    )

    private fun drag(x: Int, y: Int) {
        val room = room()
        params.gravity = Gravity.TOP or Gravity.LEFT
        if (pill) params.x = x.coerceAtMost(room.right - bar.width).coerceAtLeast(room.left)
        params.y = y.coerceAtMost(room.bottom - bar.height).coerceAtLeast(room.top)
        windows.updateViewLayout(bar, params)
        blur.follow()
    }

    private fun drop() {
        val room = room()
        if (pill) pillX = params.x - room.left
        settle(BarPlace.at(params.y, bar.height, room.top, room.bottom))
    }

    /** Remembers the user's place for this task and the next ones. */
    private fun settle(place: BarPlace) {
        home = place
        away = null
        settings.edit()
            .putBoolean("high", place.atTop)
            .putInt("space", place.gap)
            .putInt("x", pillX)
            .apply()
        place()
    }

    private fun outlineView(): View {
        // White inside black shows on a light, a dark and a busy screen.
        val black = GradientDrawable().apply {
            setStroke(dp(7), Color.BLACK)
            cornerRadius = dp(16).toFloat()
        }
        val white = GradientDrawable().apply {
            setStroke(dp(3), Color.WHITE)
            cornerRadius = dp(14).toFloat()
        }
        return View(context).apply {
            background = LayerDrawable(
                arrayOf(black, InsetDrawable(white, dp(2))),
            )
            visibility = View.GONE
        }
    }

    /** Outlines the control that is used next for [millis] and points at it. */
    fun mark(control: Rect, millis: Long) {
        if (!shown) return
        val pad = dp(6)
        outlineParams.width = control.width() + pad * 2
        outlineParams.height = control.height() + pad * 2
        outlineParams.x = control.left - pad
        outlineParams.y = control.top - pad
        outline.visibility = View.VISIBLE
        windows.updateViewLayout(outline, outlineParams)
        outline.removeCallbacks(hideOutline)
        outline.postDelayed(hideOutline, millis)
        mascot.moveTo(control.exactCenterX(), control.exactCenterY())
    }

    /**
     * Leaves the result on screen until the user closes it, or only for a
     * moment when it is a [brief] answer or the user stopped the task. The
     * microphone beside it is for [onNext], another task.
     */
    fun finish(text: String, ok: Boolean, brief: Boolean = false, onNext: () -> Unit = {}) {
        val leaves = brief || !stop.isEnabled
        stop.isEnabled = true
        answer?.invoke(-1)
        answer = null
        question(text)
        state(if (ok) State.DONE else State.FAILED)
        if (ok) {
            green(true)
            // One word is enough.
            if (text == heading.text) heading.visibility = View.GONE
            sign.pop()
        }
        if (!leaves) {
            onMic = onNext
            mic.glyph = Glyph.MIC
            mic.visibility = View.VISIBLE
        }
        glow.remove()
        mascot.leave(ok)
        // One row, so that it covers little of what was done.
        stop.contentDescription = context.getString(R.string.bar_close)
        // Android's "Time to take action" setting can make this longer.
        val wait = context.getSystemService(AccessibilityManager::class.java)
            .getRecommendedTimeoutMillis(
                if (leaves) 5_000 else 20_000,
                AccessibilityManager.FLAG_CONTENT_TEXT or AccessibilityManager.FLAG_CONTENT_CONTROLS,
            )
        bar.postDelayed({ remove() }, wait.toLong())
    }

    fun remove() {
        answer?.invoke(-1)
        answer = null
        launch?.remove()
        launch = null
        mascot.remove()
        glow.remove()
        if (!shown) return
        shown = false
        outline.removeCallbacks(hideOutline)
        windows.removeView(outline)
        blur.remove()
        windows.removeView(bar)
    }
}
