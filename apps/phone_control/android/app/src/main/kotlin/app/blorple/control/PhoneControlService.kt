package app.blorple.control

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.accessibilityservice.GestureDescription
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Path
import android.graphics.PointF
import android.graphics.Rect
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.PowerManager
import android.os.SystemClock
import android.util.Base64
import android.view.Display
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import android.view.inputmethod.EditorInfo
import androidx.annotation.RequiresApi
import app.blorple.shared.AppLauncher
import io.flutter.plugin.common.MethodCall
import java.io.ByteArrayOutputStream
import kotlin.coroutines.resume
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.delay
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext

/**
 * Reads the screen and acts on it for one task the user started.
 *
 * It does nothing between tasks. The limits here (apps it never touches, no
 * passwords, no action on a screen that has changed) hold whatever the model or
 * the Dart side asks for.
 */
class PhoneControlService : AccessibilityService() {
    companion object {
        @Volatile
        var instance: PhoneControlService? = null
            private set

        private const val MAX_ELEMENTS = 110
        private const val MAX_NODES = 2500
        private const val MAX_LABEL = 160
        private const val IMAGE_EDGE = 1024

        /** How long the pointer takes to a control before it is touched. */
        private const val MARK_MILLIS = Mascot.GLIDE_MILLIS + 40L
        private const val SLOW_MARK_MILLIS = 1400L

        /** Never acted on, whatever the caller sends. */
        private val ALWAYS_BLOCKED = setOf(
            "com.android.settings",
            "com.android.permissioncontroller",
            "com.google.android.permissioncontroller",
            "com.android.credentialmanager",
            // Google sign-in and payment sheets.
            "com.google.android.gms",
            "com.android.packageinstaller",
            "com.google.android.packageinstaller",
            "com.android.vending",
            "com.android.systemui",
            // Its answers would come back to the model as instructions.
            "app.blorple.android",
        )
    }

    private class Reading(
        val id: Long,
        val pkg: String,
        val nodes: List<AccessibilityNodeInfo>,
        val labels: List<String>,
        val bounds: List<Rect>,
    )

    private var overlay: PhoneControlOverlay? = null
        set(value) {
            field = value
            listenAgain()
            syncSide()
        }

    /** Still shows how the task before ended. */
    private var ended: PhoneControlOverlay? = null
    private var blocked: Set<String> = emptySet()
    private var reading: Reading? = null
    private var nextReading = 1L
    private var markMillis = MARK_MILLIS
    private var command: VoiceCommand? = null

    /** A model works on a task, not only the wake word was said. */
    private var working = false

    @Volatile
    private var lastEventAt = 0L

    /** When another page or dialog last came up. */
    private var lastPageAt = 0L

    /** When this last did something to the phone. */
    private var actedAt = 0L

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action != Intent.ACTION_SCREEN_OFF) return syncSide()
            side.remove()
            command?.cancel()
            PhoneControlHandler.dropTask("locked")
            if (!working) endSession(null, ok = false)
        }
    }

    override fun onServiceConnected() {
        instance = this
        EdgeGlow.warmUp()
        Launch.warmUp()
        StepAside(this).clear()
        listenAgain()
        registerReceiver(
            screen,
            IntentFilter(Intent.ACTION_SCREEN_OFF).apply {
                addAction(Intent.ACTION_SCREEN_ON)
                addAction(Intent.ACTION_USER_PRESENT)
            },
        )
        syncSide()
        PhoneControlHandler.emit("connected")
        PhoneControlHandler.comeBack(this)
        WakeService.sync(this)
    }

    override fun onUnbind(intent: Intent?): Boolean {
        close()
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        close()
        super.onDestroy()
    }

    private fun close() {
        if (instance !== this) return
        instance = null
        try {
            unregisterReceiver(screen)
        } catch (_: IllegalArgumentException) {
            // Not registered.
        }
        command?.cancel()
        overlay?.remove()
        overlay = null
        side.remove()
        ended?.remove()
        working = false
        reading = null
        WakeService.sync(this)
        BlorpleHold.release(this, "task")
        PhoneControlHandler.emit("stopped", "off")
    }

    override fun onInterrupt() = Unit

    /** Only comes with the volume shortcut on, see [listenAgain]. */
    override fun onKeyEvent(event: KeyEvent) = volumeKeys.take(event)

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event?.eventType == AccessibilityEvent.TYPE_WINDOWS_CHANGED) {
            // The bar itself causes these too, so they say nothing about the app.
            val keyboard = windows.firstOrNull {
                it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD
            }
            overlay?.stayAbove(keyboard?.let { Rect().also(it::getBoundsInScreen).top })
            return
        }
        if (event == null || event.packageName == packageName) return
        lastEventAt = SystemClock.elapsedRealtime()
        if (event.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        lastPageAt = lastEventAt
        stepAside(event.packageName?.toString() ?: return)
    }

    /** Switches itself off when the user, not a task, opened a banking app. */
    private fun stepAside(pkg: String) {
        if (working && overlay?.halted != true) return
        val aside = StepAside(this)
        if (!aside.isFor(pkg)) return
        aside.tell(labelOf(pkg))
        disableSelf()
    }

    /**
     * Events are only wanted with a bar: when a screen settles, and where the
     * keyboard is. To step aside it also has to hear which app opens. The
     * phone's buttons are only wanted for the volume shortcut.
     */
    fun listenAgain() {
        // Android has none any more once it switches the service off.
        val info = serviceInfo?.takeIf { instance === this } ?: return
        serviceInfo = info.apply {
            val keys = AccessibilityServiceInfo.FLAG_REQUEST_FILTER_KEY_EVENTS
            flags = if (VolumeKeys.isWanted(this@PhoneControlService)) flags or keys else flags and keys.inv()
            eventTypes = when {
                overlay != null ->
                    AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED or
                        AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED or
                        AccessibilityEvent.TYPE_WINDOWS_CHANGED
                StepAside(this@PhoneControlService).isWanted ->
                    AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
                else -> 0
            }
        }
    }

    // Session

    fun beginSession(blocked: Set<String>, slow: Boolean) {
        this.blocked = blocked
        markMillis = if (slow) SLOW_MARK_MILLIS else MARK_MILLIS
        reading = null
        command?.cancel()
        overlay?.remove()
        ended?.remove()
        working = true
        BlorpleHold.keep(this, "task")
        overlay = PhoneControlOverlay(
            this,
            onStop = { PhoneControlHandler.emit("stopped", "button") },
            onSaid = { PhoneControlHandler.emit("said", it) },
            onPaused = { PhoneControlHandler.emit(if (it) "paused" else "resumed") },
        ).also { it.show() }
    }

    /**
     * The wake word was heard. False when there is nothing to do, so that
     * listening goes on.
     */
    fun onWake(): Boolean {
        if (command != null) return false
        val locked = getSystemService(KeyguardManager::class.java).isKeyguardLocked
        if (locked && !WakeStore(this).whenLocked) return false
        // While it works, the words are an instruction for the task.
        val task = overlay?.takeIf { working }
        task?.pauseForVoice()
        listenTo(task ?: panel().also { it.show(leaps = true) }, afar = true)
        return true
    }

    /** The bar while there is no task yet, for a spoken or typed one. */
    private fun panel(): PhoneControlOverlay {
        overlay?.remove()
        ended?.remove()
        // Android may have frozen it; it can wake up while the user speaks.
        BlorpleHold.keep(this, "task")
        lateinit var shown: PhoneControlOverlay
        shown = PhoneControlOverlay(
            this,
            onStop = { command?.cancel() ?: giveUp() },
            onSaid = { start(shown, it, afar = false) },
            onPaused = {},
        )
        overlay = shown
        return shown
    }

    /** The side button was tapped. It listens only after another tap. */
    private fun ask(shown: PhoneControlOverlay) {
        shown.ready {
            if (mayRecord(this)) return@ready listenTo(shown, afar = false)
            // Only the app itself can ask for the microphone.
            giveUp()
            startActivity(
                Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
        Handler(mainLooper).postDelayed({
            if (overlay === shown && shown.isReady) giveUp()
        }, 60_000)
    }

    /** Listens over the app itself. False when it cannot now. */
    fun listenHere(): Boolean {
        if (command != null) return true
        if (working || !mayRecord(this)) return false
        listenTo(panel().also { it.show(leaps = true) }, afar = false, again = false)
        return true
    }

    /**
     * Someone [afar] may not see the bar, so the task answers aloud. After
     * silence the bar stays to try [again].
     */
    private fun listenTo(shown: PhoneControlOverlay, afar: Boolean, again: Boolean = !afar) {
        val task = working
        WakeService.resting = true
        command = VoiceCommand(
            this,
            shown,
            onTask = { said ->
                heardAll()
                if (task) shown.say(said) else start(shown, said, afar)
            },
            onEnd = { text, ok ->
                heardAll()
                when {
                    task -> shown.resumeAfterVoice()
                    overlay !== shown -> Unit
                    // Nothing was said. The user is right here and can try again.
                    text == null && again && !shown.halted -> ask(shown)
                    else -> {
                        overlay = null
                        BlorpleHold.release(this, "task")
                        leave(shown, text, ok, brief = true)
                    }
                }
            },
        ).also { it.start() }
    }

    private fun start(shown: PhoneControlOverlay, task: String, afar: Boolean) {
        shown.begin(task)
        PhoneControlHandler.giveTask(this, task, afar)
        // Nothing stays here if the task never begins.
        Handler(mainLooper).postDelayed({
            if (overlay === shown) giveUp()
        }, 45_000)
    }

    private val side by lazy { SideButton(this, ::askForTask) }
    private val volumeKeys by lazy { VolumeKeys(this, ::askForTask) }

    /** Opens the bar for a new task, unless there is one or the app itself is open. */
    fun askForTask() {
        if (overlay != null || MainActivity.isInFront) return
        val from = side.middle
        ask(panel().also { it.show(asks = true, leaps = true, from = from) })
    }

    /** Shows the side button whenever there is no bar and the phone is in use. */
    fun syncSide() {
        val wanted = instance === this && overlay == null && !MainActivity.isInFront &&
            SideButton.isWanted(this) &&
            getSystemService(PowerManager::class.java).isInteractive &&
            !getSystemService(KeyguardManager::class.java).isKeyguardLocked
        if (wanted) side.show() else side.remove()
    }

    /** Takes a spoken task back that has not begun yet. */
    private fun giveUp() {
        PhoneControlHandler.dropTask("button")
        endSession(null, ok = false)
    }

    private fun heardAll() {
        command = null
        WakeService.resting = false
    }

    fun endSession(text: String?, ok: Boolean) {
        command?.cancel()
        working = false
        reading = null
        BlorpleHold.release(this, "task")
        val shown = overlay ?: return
        overlay = null
        leave(shown, text, ok)
    }

    private fun leave(shown: PhoneControlOverlay, text: String?, ok: Boolean, brief: Boolean = false) {
        if (text.isNullOrBlank()) return shown.remove()
        shown.finish(text, ok, brief) {
            // Without the microphone it can still be typed there.
            val next = panel().also { it.show(asks = true) }
            if (mayRecord(this)) listenTo(next, afar = false) else ask(next)
        }
        ended = shown
    }

    /** The model has the screen now and decides what is next. */
    fun thinks() {
        if (working && overlay?.halted == false) overlay?.mascot?.mood = Mood.THINKING
    }

    fun showStatus(text: String) {
        overlay?.status(text)
    }

    /** Shows a question the user answers in words. */
    fun askInWords(text: String) {
        overlay?.askInWords(text)
    }

    /**
     * Waits for a tap on one of [answers]. Returns its index, or -1 if the task ended.
     * The control the question is [about] is outlined and left uncovered.
     */
    suspend fun ask(text: String, answers: List<String>, about: Int?): Int {
        val shown = overlay ?: return -1
        val control = about?.let { reading?.nodes?.getOrNull(it) }
            ?.takeIf { it.refresh() }
            ?.let { Rect().also(it::getBoundsInScreen) }
        return suspendCancellableCoroutine { done ->
            shown.ask(text, answers, control) {
                if (done.isActive) done.resume(it)
            }
        }
    }

    // Reading

    suspend fun installedApps(): List<Map<String, String>> = withContext(Dispatchers.IO) {
        AppLauncher.apps(this@PhoneControlService)
    }

    private fun labelOf(pkg: String): String = try {
        packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
    } catch (_: PackageManager.NameNotFoundException) {
        pkg
    }

    private fun iconOf(pkg: String): Drawable? = try {
        packageManager.getApplicationIcon(pkg)
    } catch (_: PackageManager.NameNotFoundException) {
        null
    }

    private fun homePackage(): String? = packageManager.resolveActivity(
        Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME),
        PackageManager.MATCH_DEFAULT_ONLY,
    )?.activityInfo?.packageName

    private fun isBlocked(pkg: String) =
        pkg == packageName || pkg in ALWAYS_BLOCKED || pkg in blocked

    /**
     * The window a touch would reach. Blorple's own bar and the keyboard are
     * skipped; the lock screen and the notification shade count as a (blocked)
     * app. While an app starts Android may have no window, for seconds on a slow
     * phone.
     */
    private suspend fun frontRoot(): AccessibilityNodeInfo {
        var closed = 0
        repeat(53) {
            val open = windows.filter {
                it.type == AccessibilityWindowInfo.TYPE_APPLICATION && !it.isInPictureInPictureMode
            }
            val system = windows.firstOrNull {
                it.type == AccessibilityWindowInfo.TYPE_SYSTEM && it.isActive
            }
            val front = system ?: open.firstOrNull { it.isFocused } ?: open.maxByOrNull { it.layer }
            val root = front?.root
            if (root?.packageName != null) return root
            // Android shows a permission question to nobody but the user.
            closed = if (front?.isFocused == true) closed + 1 else 0
            if (closed > 20) throw PhoneControlException("PRIVATE", "Only the owner can use this screen.")
            delay(150)
        }
        throw PhoneControlException("NO_SCREEN", "The screen cannot be read right now.")
    }

    /** True when every app on screen may be seen, also in split screen. */
    private fun onlyAllowedAppsVisible() = windows
        .filter { it.type == AccessibilityWindowInfo.TYPE_APPLICATION }
        .all { window -> window.root?.packageName?.toString()?.let { !isBlocked(it) } == true }

    suspend fun readScreen(withImage: Boolean, tries: Int = 6): Map<String, Any?> {
        settle()
        val root = try {
            frontRoot()
        } catch (e: PhoneControlException) {
            if (e.code != "PRIVATE") throw e
            reading = null
            return mapOf("package" to "", "app" to "Android", "blocked" to true)
        }
        val pkg = root.packageName.toString()
        val base = mapOf(
            "package" to pkg,
            "app" to labelOf(pkg),
            "home" to (pkg == homePackage()),
        )
        // The contents of a blocked app, and the widgets on the home screen,
        // never leave this method.
        val mayRead = !isBlocked(pkg) && pkg != homePackage()
        overlay?.inApp(if (mayRead) iconOf(pkg) else null)
        if (!mayRead) {
            reading = null
            return base + mapOf(
                "id" to 0L,
                "blocked" to isBlocked(pkg),
                "elements" to emptyList<Any>(),
            )
        }
        val found = withContext(Dispatchers.Default) { collect(root) }
        // A web page becomes readable only after it was asked for once.
        if (tries > 0 && found.all { it.label.isEmpty() && it.hint.isEmpty() }) {
            delay(400)
            return readScreen(withImage, tries - 1)
        }
        val id = nextReading++
        reading = Reading(
            id,
            pkg,
            found.map { it.node },
            found.map { it.label },
            found.map { it.bounds },
        )
        val secret = found.any { it.password }
        return base + mapOf(
            "id" to id,
            "blocked" to false,
            "elements" to found.map { it.toMap() },
            // A picture would show what the list leaves out.
            "image" to if (withImage && !secret && onlyAllowedAppsVisible()) screenshot() else null,
        )
    }

    private class Found(
        val node: AccessibilityNodeInfo,
        val label: String,
        val hint: String,
        val role: String,
        val bounds: Rect,
        val password: Boolean,
        /** In a list, where something else can be next time. */
        val listed: Boolean,
    ) {
        fun toMap(): Map<String, Any?> = mapOf(
            "role" to role,
            "label" to label,
            "hint" to hint,
            "name" to node.viewIdResourceName?.substringAfter(":id/")?.take(60),
            "password" to password,
            "listed" to listed,
            "checked" to if (node.isCheckable) node.isChecked else null,
            "focused" to node.isFocused,
            "selected" to node.isSelected,
            "enabled" to node.isEnabled,
        )
    }

    private fun collect(root: AccessibilityNodeInfo): List<Found> {
        val out = ArrayList<Found>()
        var seen = 0
        fun walk(node: AccessibilityNodeInfo, around: Found?, listed: Boolean) {
            if (seen++ > MAX_NODES || out.size >= MAX_ELEMENTS) return
            // Some apps call a container invisible while what it holds is on
            // screen, such as the name fields in Google Contacts.
            val visible = node.isVisibleToUser
            val control = visible &&
                (node.isClickable || node.isCheckable || node.isEditable || node.isLongClickable)
            // A spinner, unlike a bar that shows how far something is.
            val loading = node.className == "android.widget.ProgressBar" && node.rangeInfo == null
            val own = ownText(node).ifEmpty { if (loading) "Loading" else "" }
            val role = when {
                !visible -> null
                node.isEditable -> "field"
                node.isCheckable -> "switch"
                control -> "button"
                node.isScrollable -> "list"
                own.isNotEmpty() && around == null -> "text"
                else -> null
            }
            var inside = around
            if (role != null) {
                val bounds = Rect().also { node.getBoundsInScreen(it) }
                if (bounds.width() > 1 && bounds.height() > 1) {
                    val label = when {
                        node.isPassword -> ""
                        control && own.isEmpty() -> childText(node)
                        else -> own
                    }
                    // A field that holds text often has its title next to it.
                    val hint = node.hintText?.toString()?.trim().orEmpty().ifEmpty {
                        if (role == "field" && own.isNotEmpty()) childText(node) else ""
                    }
                    val found = Found(
                        node, label.take(MAX_LABEL), hint.take(MAX_LABEL), role, bounds, node.isPassword, listed,
                    )
                    // A chip is often a button in a button of the same name.
                    val again = around != null && label.isNotEmpty() &&
                        around.role == role && around.label == found.label
                    if (!again) out += found
                    if (control) inside = found
                }
            }
            // A row of tabs is a collection too, but a fixed one.
            val list = listed || node.isScrollable || node.collectionInfo?.let { it.rowCount != 1 } == true
            for (i in 0 until node.childCount) {
                node.getChild(i)?.let { walk(it, inside, list) }
            }
        }
        walk(root, null, false)
        return out
    }

    private fun ownText(node: AccessibilityNodeInfo): String {
        if (node.isPassword) return ""
        val text = node.text?.toString()?.trim().orEmpty()
        return text.ifEmpty { node.contentDescription?.toString()?.trim().orEmpty() }
    }

    private fun childText(node: AccessibilityNodeInfo): String {
        val parts = LinkedHashSet<String>()
        fun walk(current: AccessibilityNodeInfo, depth: Int) {
            for (i in 0 until current.childCount) {
                val child = current.getChild(i) ?: continue
                if (child.isPassword) continue
                ownText(child).takeIf { it.isNotEmpty() }?.let(parts::add)
                if (depth < 5 && parts.size < 6) walk(child, depth + 1)
            }
        }
        walk(node, 0)
        return parts.joinToString(", ")
    }

    private suspend fun screenshot(): String? {
        // The model should see the app, not what is in front of it.
        overlay?.hideForPicture(true)
        delay(60)
        val bitmap = suspendCancellableCoroutine<Bitmap?> { done ->
            takeScreenshot(
                Display.DEFAULT_DISPLAY,
                mainExecutor,
                object : TakeScreenshotCallback {
                    override fun onSuccess(shot: ScreenshotResult) {
                        val hardware = Bitmap.wrapHardwareBuffer(shot.hardwareBuffer, shot.colorSpace)
                        val copy = hardware?.copy(Bitmap.Config.ARGB_8888, false)
                        shot.hardwareBuffer.close()
                        if (done.isActive) done.resume(copy)
                    }

                    override fun onFailure(errorCode: Int) {
                        if (done.isActive) done.resume(null)
                    }
                },
            )
        }
        overlay?.hideForPicture(false)
        if (bitmap == null) return null
        return withContext(Dispatchers.Default) {
            val scale = IMAGE_EDGE.toFloat() / maxOf(bitmap.width, bitmap.height)
            val small = Bitmap.createScaledBitmap(
                bitmap,
                (bitmap.width * scale).toInt().coerceAtLeast(1),
                (bitmap.height * scale).toInt().coerceAtLeast(1),
                true,
            )
            val bytes = ByteArrayOutputStream()
            small.compress(Bitmap.CompressFormat.JPEG, 70, bytes)
            Base64.encodeToString(bytes.toByteArray(), Base64.NO_WRAP)
        }
    }

    // Acting

    /**
     * Waits until the screen has been quiet for a moment. What never rests, such
     * as a running clock or a video, holds it up for a second, and a new page
     * for 2.5 seconds at most.
     */
    private suspend fun settle() {
        val start = SystemClock.elapsedRealtime()
        while (true) {
            val now = SystemClock.elapsedRealtime()
            // An app needs a moment before it reacts at all.
            if (now - lastEventAt > if (lastEventAt > actedAt) 200 else 350) return
            if (now - maxOf(start, lastPageAt) > 1000 || now - start > 2500) return
            delay(30)
        }
    }

    private fun acted() {
        actedAt = SystemClock.elapsedRealtime()
        lastEventAt = actedAt
    }

    private suspend fun requireAllowedFront(expected: String? = null): AccessibilityNodeInfo {
        val root = frontRoot()
        val pkg = root.packageName.toString()
        if (isBlocked(pkg)) {
            throw PhoneControlException("BLOCKED", "${labelOf(pkg)} is off limits.")
        }
        if (expected != null && pkg != expected) throw changed()
        return root
    }

    private fun changed() =
        PhoneControlException("CHANGED", "The screen changed. Look at it again.")

    /** The control the caller means, if it is still where and what it was. */
    private fun target(read: Reading, index: Int): AccessibilityNodeInfo {
        val node = read.nodes.getOrNull(index)
            ?: throw PhoneControlException("NO_ELEMENT", "There is no such control.")
        if (!node.refresh() || !node.isVisibleToUser) throw changed()
        val now = Rect().also { node.getBoundsInScreen(it) }
        val label = ownText(node).ifEmpty { childText(node) }.take(MAX_LABEL)
        val before = read.bounds[index]
        val moved = kotlin.math.abs(now.centerX() - before.centerX()) > 40 ||
            kotlin.math.abs(now.centerY() - before.centerY()) > 40
        if (moved || (!node.isPassword && !node.isEditable && label != read.labels[index])) {
            throw changed()
        }
        return node
    }

    /** Pause and Stop hold back even a step that has already begun. */
    private fun requireRunning() {
        val shown = overlay?.takeIf { working }
            ?: throw PhoneControlException("ENDED", "The task has ended.")
        if (shown.halted) throw PhoneControlException("PAUSED", "The owner took over.")
    }

    suspend fun act(call: MethodCall): Any = try {
        overlay?.mascot?.mood = Mood.CALM
        perform(call)
    } catch (e: PhoneControlException) {
        if (overlay?.halted == false) overlay?.mascot?.oops()
        throw e
    }

    private suspend fun perform(call: MethodCall): Any {
        requireRunning()
        when (call.argument<String>("type")) {
            "open" -> return open(
                call.argument<String>("package").orEmpty(),
                call.argument<String>("search").orEmpty(),
            )
            "home" -> {
                global(GLOBAL_ACTION_HOME)
                return true
            }
            "back" -> {
                // Back is how a task leaves a screen it may not touch.
                global(GLOBAL_ACTION_BACK)
                return true
            }
        }
        val read = reading ?: throw changed()
        if (call.argument<Number>("screen")?.toLong() != read.id) throw changed()
        requireAllowedFront(read.pkg)
        val index = call.argument<Int>("element")
        when (call.argument<String>("type")) {
            "tap" -> tap(target(read, index ?: -1), long = false)
            "hold" -> tap(target(read, index ?: -1), long = true)
            "type" -> type(
                target(read, index ?: -1),
                call.argument<String>("text").orEmpty(),
                call.argument<Boolean>("submit") == true,
            )
            "scroll" -> scroll(
                index?.let { target(read, it) },
                call.argument<String>("direction") ?: "down",
            )
            else -> throw PhoneControlException("UNKNOWN", "Unknown action.")
        }
        acted()
        return true
    }

    private suspend fun open(pkg: String, search: String): String {
        if (isBlocked(pkg)) throw PhoneControlException("BLOCKED", "${labelOf(pkg)} is off limits.")
        val outcome = AppLauncher.open(this, pkg, search)
        if (outcome == "none") throw PhoneControlException("NO_APP", "That app cannot be opened.")
        overlay?.inApp(iconOf(pkg))
        overlay?.mascot?.hop(Mood.SURPRISED)
        waitForFront(pkg)
        acted()
        return outcome
    }

    /** An app can take seconds to start; read before that, the old one is still in front. */
    private suspend fun waitForFront(pkg: String) {
        repeat(120) {
            val front = windows.firstOrNull {
                it.type == AccessibilityWindowInfo.TYPE_APPLICATION && it.isFocused
            }
            if (front?.root?.packageName == pkg) return
            delay(50)
        }
    }

    private fun global(action: Int) {
        if (!performGlobalAction(action)) {
            throw PhoneControlException("FAILED", "Android refused that action.")
        }
        acted()
    }

    /** Outlines a control long enough to be seen before it is touched. */
    private suspend fun point(at: Rect) {
        overlay?.makeRoomFor(at)
        overlay?.mark(at, markMillis + 350)
        overlay?.mascot?.feel(Mood.FOCUSED, markMillis)
        delay(markMillis)
        requireRunning()
    }

    private var lastTap: Rect? = null

    private suspend fun tap(node: AccessibilityNodeInfo, long: Boolean) {
        val at = Rect().also { node.getBoundsInScreen(it) }
        val page = generateSequence(node) { it.parent }
            .firstOrNull { it.className == "android.webkit.WebView" }
        // A link can reach below the visible part of its page.
        if (page != null) at.intersect(Rect().also { page.getBoundsInScreen(it) })
        point(at)
        // Web pages, and a few apps, take a click like this and do nothing. A
        // real touch works there, and for whatever did not react before.
        val needsTouch = page != null || at == lastTap
        lastTap = at
        val owner = generateSequence(node) { it.parent }.take(4)
            .firstOrNull { if (long) it.isLongClickable else it.isClickable }
        val action = if (long) {
            AccessibilityNodeInfo.ACTION_LONG_CLICK
        } else {
            AccessibilityNodeInfo.ACTION_CLICK
        }
        overlay?.mascot?.tap(long)
        if (!needsTouch && owner?.performAction(action) == true) return
        val x = at.centerX().toFloat()
        val y = at.centerY().toFloat()
        gesture(Path().apply { moveTo(x, y) }, if (long) 650 else 60, at.centerX(), at.centerY())
    }

    private suspend fun type(node: AccessibilityNodeInfo, text: String, submit: Boolean) {
        if (node.isPassword) {
            throw PhoneControlException("PASSWORD", "Passwords are for the user to type.")
        }
        if (!node.isEditable) throw PhoneControlException("NO_FIELD", "That is not a text field.")
        val at = Rect().also { node.getBoundsInScreen(it) }
        point(at)
        overlay?.mascot?.tap()
        overlay?.mascot?.feel(Mood.TYPING, 1400)
        node.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
        node.performAction(AccessibilityNodeInfo.ACTION_CLICK)
        delay(250)
        requireRunning()
        // Tapping a search box may open another one that takes the text.
        val field = findFocus(AccessibilityNodeInfo.FOCUS_INPUT)
            ?.takeIf { it.isEditable && it.packageName == node.packageName } ?: node
        if (field.isPassword) {
            throw PhoneControlException("PASSWORD", "Passwords are for the user to type.")
        }
        val value = Bundle().apply {
            putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, text)
        }
        val before = field.text?.toString()
        val taken = field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, value)
        delay(150)
        requireRunning()
        // Some fields say yes and stay as they were.
        val ignored = taken && before != text && field.refresh() && field.text?.toString() == before
        if ((!taken || ignored) && !typeAsKeyboard(field, text) && !taken) {
            throw PhoneControlException("NO_FIELD", "This field does not take text.")
        }
        if (!submit) return
        delay(150)
        requireRunning()
        if (!field.performAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER.id) &&
            !enterAsKeyboard(field)
        ) {
            throw PhoneControlException("NO_ENTER", "The text is there, but Enter did not work.")
        }
    }

    /** What a keyboard would type into, if that is [field]'s app. */
    @RequiresApi(Build.VERSION_CODES.TIRAMISU)
    private fun keyboardFor(field: AccessibilityNodeInfo) = inputMethod
        ?.takeIf { it.currentInputEditorInfo?.packageName == field.packageName?.toString() }

    /** Replaces the text the way a keyboard does. */
    private fun typeAsKeyboard(field: AccessibilityNodeInfo, text: String): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        val keys = keyboardFor(field)?.currentInputConnection ?: return false
        keys.performContextMenuAction(android.R.id.selectAll)
        keys.commitText(text, 1, null)
        return true
    }

    /** Presses the button in the keyboard's corner, such as Search or Send. */
    private fun enterAsKeyboard(field: AccessibilityNodeInfo): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return false
        val keyboard = keyboardFor(field) ?: return false
        val action = (keyboard.currentInputEditorInfo?.imeOptions ?: 0) and
            EditorInfo.IME_MASK_ACTION
        if (action == EditorInfo.IME_ACTION_NONE || action == EditorInfo.IME_ACTION_UNSPECIFIED) {
            return false
        }
        keyboard.currentInputConnection?.performEditorAction(action) ?: return false
        return true
    }

    private suspend fun scroll(list: AccessibilityNodeInfo?, direction: String) {
        val forward = direction == "down" || direction == "right"
        if (list != null && list.isScrollable) {
            val action = if (forward) {
                AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
            } else {
                AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
            }
            val at = Rect().also { list.getBoundsInScreen(it) }
            // The finger goes the other way than the list.
            val along = if (forward) -.25f else .25f
            val sideways = direction == "left" || direction == "right"
            val dx = if (sideways) at.width() * along else 0f
            val dy = if (sideways) 0f else at.height() * along
            overlay?.mascot?.swipe(
                at.exactCenterX() - dx, at.exactCenterY() - dy,
                at.exactCenterX() + dx, at.exactCenterY() + dy,
            )
            if (list.performAction(action)) return
            throw PhoneControlException("END", "It does not scroll further that way.")
        }
        val w = resources.displayMetrics.widthPixels.toFloat()
        val h = resources.displayMetrics.heightPixels.toFloat()
        val (from, to) = when (direction) {
            "up" -> PointF(w / 2, h * .35f) to PointF(w / 2, h * .75f)
            "left" -> PointF(w * .2f, h / 2) to PointF(w * .8f, h / 2)
            "right" -> PointF(w * .8f, h / 2) to PointF(w * .2f, h / 2)
            else -> PointF(w / 2, h * .75f) to PointF(w / 2, h * .35f)
        }
        overlay?.mascot?.swipe(from.x, from.y, to.x, to.y)
        val path = Path().apply {
            moveTo(from.x, from.y)
            lineTo(to.x, to.y)
        }
        gesture(path, 320, from.x.toInt(), from.y.toInt())
    }

    private suspend fun gesture(path: Path, millis: Long, x: Int, y: Int) {
        // A touch must never land on Blorple's own bar (it could press Allow),
        // nor on a keyboard or system window above the app.
        val spot = Rect(x, y, x + 1, y + 1)
        overlay?.makeRoomFor(spot)
        overlay?.letThrough(true)
        try {
            delay(80)
            touch(path, millis, x, y, spot)
        } finally {
            overlay?.letThrough(false)
        }
    }

    private suspend fun touch(path: Path, millis: Long, x: Int, y: Int, spot: Rect) {
        requireRunning()
        val covered = windows.any {
            val over = Rect().also(it::getBoundsInScreen)
            over.contains(x, y) && (
                it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD ||
                    it.type == AccessibilityWindowInfo.TYPE_SYSTEM
                )
        }
        if (covered || overlay?.covers(spot) == true) {
            throw PhoneControlException("COVERED", "Something is in front of that.")
        }
        val ok = suspendCancellableCoroutine<Boolean> { done ->
            val sent = dispatchGesture(
                GestureDescription.Builder()
                    .addStroke(GestureDescription.StrokeDescription(path, 0, millis))
                    .build(),
                object : GestureResultCallback() {
                    override fun onCompleted(description: GestureDescription?) {
                        if (done.isActive) done.resume(true)
                    }

                    override fun onCancelled(description: GestureDescription?) {
                        if (done.isActive) done.resume(false)
                    }
                },
                null,
            )
            if (!sent && done.isActive) done.resume(false)
        }
        if (!ok) throw PhoneControlException("FAILED", "The touch was interrupted.")
    }
}
