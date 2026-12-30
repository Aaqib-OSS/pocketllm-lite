package app.blorple.control

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.AccessibilityServiceInfo
import android.accessibilityservice.GestureDescription
import android.app.KeyguardManager
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.LauncherApps
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.graphics.Path
import android.graphics.PointF
import android.graphics.Rect
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.PowerManager
import android.os.SystemClock
import android.os.UserHandle
import android.provider.Settings
import android.view.KeyEvent
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import android.view.inputmethod.EditorInfo
import androidx.annotation.RequiresApi
import app.blorple.shared.AppLauncher
import io.flutter.plugin.common.MethodCall
import java.util.concurrent.ConcurrentHashMap
import kotlin.coroutines.resume
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Deferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.async
import kotlinx.coroutines.cancel
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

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

        /** How long a control is outlined before it is touched, for who wants to follow. */
        private const val SLOW_MARK_MILLIS = 1400L

        /** How long a page or a drawing gets to show something readable. */
        private const val MUTE_MILLIS = 2400L

        /** How long a real touch on a control lasts, and a finger on its way. */
        private const val TOUCH = 60L
        private const val LONG_TOUCH = 650L
        private const val SWIPE = 320L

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
        val list: ScreenList,
        /** What had happened on the screen before it was read. */
        val seen: Int,
        val windows: Int,
    ) {
        val items get() = list.items
    }

    /** The app in front, and the windows it was found in. */
    private class Front(
        val root: AccessibilityNodeInfo,
        val open: List<AccessibilityWindowInfo>,
        val seen: Int,
        val turn: Int,
    ) {
        val pkg = root.packageName.toString()
    }

    private var overlay: PhoneControlOverlay? = null
        set(value) {
            field = value
            listenAgain()
            syncSide()
        }

    /** Still shows how the task before ended. */
    private var ended: PhoneControlOverlay? = null
    private var blocked: Set<String> = emptySet()
    @Volatile
    private var reading: Reading? = null
    private var nextReading = 1L
    private var slow = false
    private var command: VoiceCommand? = null

    /** A model works on a task, not only the wake word was said. */
    private var working = false

    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val watch = ScreenWatch(SystemClock::uptimeMillis)
    private val pictures by lazy { ScreenPicture(this) }
    private val hearing by lazy { Hearing(this) }
    private val speaker by lazy { Speaker(this) }

    /** Goes up whenever a window comes, goes, or gets the focus. */
    @Volatile
    private var windowTurn = 0

    /** The keyboard the user has, whose events say nothing about an app. */
    private var keyboard: String? = null
    private var keyboardWindow = -1
    private var looksForKeyboard = false
    private var looksAgain = false

    /** What does not change during a task, by app. */
    private val labels = HashMap<String, String>()
    private val icons = HashMap<String, Drawable?>()
    @Volatile
    private var homeApp: String? = null

    /** Apps that showed nothing readable, such as games. They are not waited for again. */
    private val mute = ConcurrentHashMap.newKeySet<String>()

    /** The names of all apps, until one comes or goes. */
    @Volatile
    private var apps: List<Map<String, String>>? = null
    private val appChanges = object : LauncherApps.Callback() {
        override fun onPackageAdded(pkg: String, user: UserHandle) = forgetApps()
        override fun onPackageRemoved(pkg: String, user: UserHandle) = forgetApps()
        override fun onPackageChanged(pkg: String, user: UserHandle) = forgetApps()
        override fun onPackagesAvailable(pkgs: Array<out String>, user: UserHandle, replacing: Boolean) =
            forgetApps()
        override fun onPackagesUnavailable(pkgs: Array<out String>, user: UserHandle, replacing: Boolean) =
            forgetApps()
    }

    private fun forgetApps() {
        apps = null
    }

    private val screen = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            WakeService.look(this@PhoneControlService)
            if (intent?.action != Intent.ACTION_SCREEN_OFF) return syncSide()
            side.remove()
            command?.cancel()
            PhoneControlHandler.dropTask("locked")
            if (!working) endSession(null, ok = false)
        }
    }

    override fun onServiceConnected() {
        instance = this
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
        getSystemService(LauncherApps::class.java).registerCallback(appChanges)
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
        getSystemService(LauncherApps::class.java).unregisterCallback(appChanges)
        scope.cancel()
        command?.cancel()
        overlay?.remove()
        overlay = null
        side.remove()
        ended?.remove()
        hearing.close()
        speaker.close()
        working = false
        reading = null
        WakeService.sync(this)
        BlorpleHold.release(this, "task")
        PhoneControlHandler.emit("stopped", "off")
    }

    override fun onInterrupt() = Unit

    /** Only comes with the volume shortcut on, see [listenAgain]. */
    override fun onKeyEvent(event: KeyEvent) = volumeKeys.take(event)

    override fun onConfigurationChanged(now: Configuration) {
        super.onConfigurationChanged(now)
        // Names can be in another language now.
        labels.clear()
        forgetApps()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val pkg = event?.packageName?.toString()
        if (event?.eventType == AccessibilityEvent.TYPE_WINDOWS_CHANGED) {
            // The bar moves too, which says nothing about an app or the keyboard.
            val moved = event.windowChanges == AccessibilityEvent.WINDOWS_CHANGE_BOUNDS
            if (moved && event.windowId != keyboardWindow) return
            if (!moved) {
                windowTurn++
                watch.windowsChanged()
            }
            return findKeyboard()
        }
        if (event == null || pkg == packageName) return
        val page = event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
        if (page) windowTurn++
        if (pkg != keyboard && pkg != "com.android.systemui") watch.changed(pkg, page, event.eventTime)
        if (page) stepAside(pkg ?: return)
    }

    /** Keeps the bar off the keyboard. Many windows can change at once, which is one look. */
    private fun findKeyboard() {
        looksAgain = looksForKeyboard
        if (looksForKeyboard || overlay == null) return
        looksForKeyboard = true
        scope.launch {
            do {
                looksAgain = false
                val found = withContext(Dispatchers.Default) {
                    windows.firstOrNull { it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD }
                        ?.let { it.id to Rect().also(it::getBoundsInScreen).top }
                }
                keyboardWindow = found?.first ?: -1
                overlay?.stayAbove(found?.second)
            } while (looksAgain)
            looksForKeyboard = false
        }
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
            // While it works, nothing should come late.
            notificationTimeout = if (overlay != null) 0 else 50
        }
    }

    // Session

    /** There is a bar, with or without a task yet. */
    val isBusy get() = overlay != null

    fun beginSession(blocked: Set<String>, slow: Boolean) {
        this.blocked = blocked
        this.slow = slow
        reading = null
        labels.clear()
        icons.clear()
        homeApp = null
        mute.clear()
        keyboard = Settings.Secure.getString(contentResolver, Settings.Secure.DEFAULT_INPUT_METHOD)
            ?.substringBefore('/')
        // The bar that heard the task goes on with it.
        val asked = overlay?.takeIf { it.hasTask && command == null && !working }
        if (asked == null) {
            command?.cancel()
            overlay?.remove()
        }
        ended?.remove()
        working = true
        BlorpleHold.keep(this, "task")
        val onStop = { PhoneControlHandler.emit("stopped", "button") }
        val onSaid = { said: String -> PhoneControlHandler.emit("said", said) }
        val onPaused = { on: Boolean -> PhoneControlHandler.emit(if (on) "paused" else "resumed") }
        if (asked != null) return asked.work(onStop, onSaid, onPaused)
        overlay = PhoneControlOverlay(this, onStop, onSaid, onPaused).also { it.show() }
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
            onSaid = { said ->
                val done = QuickRun(this).tryTo(said)
                if (done == null) start(shown, said, afar = false) else answer(done)
            },
            onPaused = {},
        )
        overlay = shown
        // Everything a task needs gets ready while the user speaks or types.
        hearing.prepare()
        DartSide.prepare(this)
        PhoneControlHandler.barOpened()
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
            if (overlay === shown && !working && shown.isReady) giveUp()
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
            hearing,
            speaker,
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
            if (overlay === shown && !working) giveUp()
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

    /**
     * Does [said] when it is one small thing, and says how it went, or returns
     * null. A bar that waits for the task shows the answer.
     */
    fun quick(said: String): String? {
        val done = QuickRun(this).tryTo(said) ?: return null
        if (overlay?.hasTask == true && !working) answer(done)
        return done
    }

    /** Leaves [text] on the bar for a moment, for something that needed no task. */
    private fun answer(text: String) {
        val shown = overlay ?: return
        overlay = null
        BlorpleHold.release(this, "task")
        leave(shown, text, ok = true, brief = true)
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
        val control = about?.let { reading?.items?.getOrNull(it)?.node }
            ?.takeIf { it.refresh() }
            ?.let { Rect().also(it::getBoundsInScreen) }
        return suspendCancellableCoroutine { done ->
            shown.ask(text, answers, control) {
                if (done.isActive) done.resume(it)
            }
        }
    }

    // Reading

    suspend fun installedApps(): List<Map<String, String>> =
        apps ?: withContext(Dispatchers.IO) { AppLauncher.apps(this@PhoneControlService) }.also { apps = it }

    private fun labelOf(pkg: String): String = labels.getOrPut(pkg) {
        try {
            packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
        } catch (_: PackageManager.NameNotFoundException) {
            pkg
        }
    }

    private fun iconOf(pkg: String): Drawable? = icons.getOrPut(pkg) {
        try {
            packageManager.getApplicationIcon(pkg)
        } catch (_: PackageManager.NameNotFoundException) {
            null
        }
    }

    private fun homePackage(): String? = homeApp ?: packageManager.resolveActivity(
        Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME),
        PackageManager.MATCH_DEFAULT_ONLY,
    )?.activityInfo?.packageName.also { homeApp = it }

    private fun isBlocked(pkg: String) =
        pkg == packageName || pkg in ALWAYS_BLOCKED || pkg in blocked

    /**
     * The window a touch would reach. Blorple's own bar and the keyboard are
     * skipped; the lock screen and the notification shade count as a (blocked)
     * app. While an app starts Android may have no window, for seconds on a slow
     * phone.
     */
    private suspend fun front(): Front = withContext(Dispatchers.Default) { findFront() }

    private suspend fun findFront(): Front {
        val start = SystemClock.uptimeMillis()
        var closedAt = 0L
        while (true) {
            val seen = watch.count
            val turn = windowTurn
            val all = windows
            val open = all.filter {
                it.type == AccessibilityWindowInfo.TYPE_APPLICATION && !it.isInPictureInPictureMode
            }
            val front = all.firstOrNull { it.type == AccessibilityWindowInfo.TYPE_SYSTEM && it.isActive }
                ?: open.firstOrNull { it.isFocused } ?: open.maxByOrNull { it.layer }
            val root = front?.let(ScreenList::rootOf)
            if (root?.packageName != null) {
                val apps = all.filter { it.type == AccessibilityWindowInfo.TYPE_APPLICATION }
                return Front(root, apps, seen, turn)
            }
            // Android shows a permission question to nobody but the user.
            val now = SystemClock.uptimeMillis()
            closedAt = if (front?.isFocused != true) 0 else if (closedAt == 0L) now else closedAt
            if (closedAt != 0L && now - closedAt > 3_000) {
                throw PhoneControlException("PRIVATE", "Only the owner can use this screen.")
            }
            if (now - start > 8_000) {
                throw PhoneControlException("NO_SCREEN", "The screen cannot be read right now.")
            }
            watch.after(seen, 150)
        }
    }

    /** True when every one of [apps] on screen may be seen, also in split screen. */
    private fun mayBeSeen(apps: List<AccessibilityWindowInfo>) =
        apps.all { window -> window.root?.packageName?.toString()?.let { !isBlocked(it) } == true }

    /** The contents of a blocked app, and the widgets on the home screen, are never read. */
    private fun mayRead(pkg: String) = !isBlocked(pkg) && pkg != homePackage()

    /** The screen while it still moves, and what is on it. */
    private class Look(val front: Front, val list: ScreenList) {
        override fun equals(other: Any?) =
            other is Look && other.front.pkg == front.pkg && other.list.looks == list.looks

        override fun hashCode() = list.looks.hashCode()
    }

    /** What the screen shows already, unless that is not much, or as before the last step. */
    private suspend fun look(): Look? = withContext(Dispatchers.Default) {
        val now = front()
        if (!mayRead(now.pkg)) return@withContext null
        val list = ScreenList.of(now.root)
        val before = reading
        val same = before != null && before.pkg == now.pkg && before.list.looks == list.looks
        if (same || list.isMute || list.isLoading) null else Look(now, list)
    }

    suspend fun readScreen(image: ScreenImage): Map<String, Any?> = coroutineScope {
        val now: Front
        val early: Look?
        try {
            early = watch.settle(::look)
            now = early?.front ?: front()
        } catch (e: PhoneControlException) {
            if (e.code != "PRIVATE") throw e
            reading = null
            return@coroutineScope mapOf("package" to "", "app" to "Android", "blocked" to true)
        }
        val pkg = now.pkg
        watch.app = pkg
        val base = mapOf(
            "package" to pkg,
            "app" to labelOf(pkg),
            "home" to (pkg == homePackage()),
        )
        // Nothing of these leaves this method.
        val mayRead = mayRead(pkg)
        overlay?.inApp(if (mayRead) iconOf(pkg) else null)
        if (!mayRead) {
            reading = null
            return@coroutineScope base + mapOf(
                "id" to 0L,
                "blocked" to isBlocked(pkg),
                "elements" to emptyList<Any>(),
            )
        }
        // Beside the reading. It is thrown away when it may not be used.
        val beside = if (image == ScreenImage.ALWAYS) async { picture(now) } else null
        var front = now
        val list = early?.list ?: read(now) { front = it }
        val id = nextReading++
        reading = Reading(id, pkg, list, front.seen, front.turn)
        val taken = when {
            beside != null -> beside.await()
            image == ScreenImage.WHEN_NEEDED && list.needsPicture && !list.hasPassword -> picture(front)
            else -> null
        }
        base + mapOf(
            "id" to id,
            "blocked" to false,
            "elements" to list.items.map { it.toMap() },
            // A picture would show what the list leaves out.
            "image" to taken.takeUnless { list.hasPassword },
        )
    }

    /** A picture of the app in [start], or null when anything else could be on it. */
    private suspend fun picture(start: Front): ByteArray? {
        var now = start
        repeat(2) {
            if (now.pkg != start.pkg || !withContext(Dispatchers.Default) { mayBeSeen(now.open) }) return null
            val taken = screenshot()
            if (now.turn == windowTurn) return taken
            now = try {
                front()
            } catch (_: PhoneControlException) {
                return null
            }
        }
        return null
    }

    /**
     * What is in the window of [start]. A web page becomes readable only after
     * it was asked for once, and some screens need a moment. [on] gets each
     * later look at the same app.
     */
    private suspend fun read(start: Front, on: (Front) -> Unit): ScreenList = withContext(Dispatchers.Default) {
        val since = SystemClock.uptimeMillis()
        var now = start
        var list = ScreenList.of(now.root)
        while (list.isMute) {
            val known = now.pkg in mute && !list.hasPage
            if (known || SystemClock.uptimeMillis() - since > MUTE_MILLIS) break
            val began = SystemClock.uptimeMillis()
            watch.after(now.seen, 400)
            delay((100 - (SystemClock.uptimeMillis() - began)).coerceAtLeast(0))
            val next = front()
            // Its picture and rules would be those of another app.
            if (next.pkg != start.pkg) break
            now = next.also(on)
            list = ScreenList.of(now.root)
        }
        if (!list.isMute || list.hasPage) mute -= start.pkg else mute += start.pkg
        list
    }

    private suspend fun screenshot(): ByteArray? = withContext(Dispatchers.Main) {
        // The model should see the app, not what is in front of it.
        overlay?.hideForPicture(true)
        try {
            frames(3)
            pictures.take()
        } finally {
            overlay?.hideForPicture(false)
        }
    }

    /** Waits until something happens on the screen that was read last. */
    suspend fun changed(most: Long): Boolean = watch.after(reading?.seen ?: watch.count, most)

    // Acting

    /**
     * Checks that the app in front may be touched. While no window has come,
     * gone or got the focus since [read], the answer is still that of then.
     */
    private suspend fun requireAllowedFront(read: Reading) {
        val pkg = if (read.windows == windowTurn) read.pkg else front().pkg
        if (isBlocked(pkg)) {
            throw PhoneControlException("BLOCKED", "${labelOf(pkg)} is off limits.")
        }
        if (pkg != read.pkg) throw changed()
    }

    private fun changed() =
        PhoneControlException("CHANGED", "The screen changed. Look at it again.")

    /** The control the caller means, if it is still where and what it was. */
    private suspend fun target(read: Reading, index: Int): ScreenItem = withContext(Dispatchers.Default) {
        val item = read.items.getOrNull(index)
            ?: throw PhoneControlException("NO_ELEMENT", "There is no such control.")
        val node = item.node
        if (!node.refresh() || !node.isVisibleToUser) throw changed()
        val now = Rect().also { node.getBoundsInScreen(it) }
        val before = item.bounds
        val moved = kotlin.math.abs(now.centerX() - before.centerX()) > 40 ||
            kotlin.math.abs(now.centerY() - before.centerY()) > 40
        if (moved) throw changed()
        if (!node.isPassword && !node.isEditable) {
            // Its own words came with it. What is inside is only asked for
            // when something has happened since.
            val calm = ScreenList.ownText(node).isEmpty() && watch.count == read.seen
            if (!calm && ScreenList.labelNow(node) != item.label) throw changed()
        }
        item
    }

    /** Pause and Stop hold back even a step that has already begun. */
    private fun requireRunning() {
        val shown = overlay?.takeIf { working }
            ?: throw PhoneControlException("ENDED", "The task has ended.")
        if (shown.halted) throw PhoneControlException("PAUSED", "The owner took over.")
    }

    /**
     * Does one step. When the caller wants the `next` screen, it comes with the
     * answer, unless it cannot be read or the user took over.
     */
    suspend fun act(call: MethodCall): Map<String, Any?> {
        val answer = try {
            overlay?.mascot?.mood = Mood.CALM
            perform(call)
        } catch (e: PhoneControlException) {
            if (overlay?.halted == false) overlay?.mascot?.oops()
            throw e
        }
        val next = call.argument<String>("next") ?: return answer
        if (!working || overlay?.halted != false) return answer
        val screen = try {
            readScreen(ScreenImage.of(next))
        } catch (_: PhoneControlException) {
            return answer
        }
        if (!working || overlay?.halted != false) return answer
        thinks()
        return answer + ("screen" to screen)
    }

    private suspend fun perform(call: MethodCall): Map<String, Any?> {
        requireRunning()
        val type = call.argument<String>("type")
        when (type) {
            "open" -> return mapOf(
                "opened" to open(
                    call.argument<String>("package").orEmpty(),
                    call.argument<String>("search").orEmpty(),
                ),
            )
            "home" -> return emptyMap<String, Any?>().also { global(GLOBAL_ACTION_HOME) }
            // Back is how a task leaves a screen it may not touch.
            "back" -> return emptyMap<String, Any?>().also { global(GLOBAL_ACTION_BACK) }
        }
        val read = reading ?: throw changed()
        if (call.argument<Number>("screen")?.toLong() != read.id) throw changed()
        requireAllowedFront(read)
        val index = call.argument<Int>("element")
        when (type) {
            "tap" -> tap(target(read, index ?: -1), long = false)
            "hold" -> tap(target(read, index ?: -1), long = true)
            "type" -> type(
                target(read, index ?: -1).node,
                call.argument<String>("text").orEmpty(),
                call.argument<Boolean>("submit") == true,
            )
            "scroll" -> scroll(
                read,
                index?.let { target(read, it).node },
                call.argument<String>("direction") ?: "down",
            )
            else -> throw PhoneControlException("UNKNOWN", "Unknown action.")
        }
        return emptyMap()
    }

    /** Notes that this touches the screen, [wait] from now. */
    private fun acted(wait: Long = 0) = watch.acted(SystemClock.uptimeMillis() + wait)

    private suspend fun open(pkg: String, search: String): String {
        if (isBlocked(pkg)) throw PhoneControlException("BLOCKED", "${labelOf(pkg)} is off limits.")
        // Its first moments on the screen count as resting already.
        acted()
        val outcome = AppLauncher.open(this, pkg, search)
        if (outcome == "none") throw PhoneControlException("NO_APP", "That app cannot be opened.")
        overlay?.inApp(iconOf(pkg))
        overlay?.mascot?.hop(Mood.SURPRISED)
        waitForFront(pkg)
        return outcome
    }

    /** An app can take seconds to start; read before that, the old one is still in front. */
    private suspend fun waitForFront(pkg: String) = withContext(Dispatchers.Default) {
        withTimeoutOrNull(6_000) {
            while (true) {
                val seen = watch.count
                val front = windows.firstOrNull {
                    it.type == AccessibilityWindowInfo.TYPE_APPLICATION && it.isFocused
                }
                if (front?.root?.packageName == pkg) break
                watch.after(seen, 150)
            }
        }
        watch.app = pkg
    }

    private fun global(action: Int) {
        acted()
        if (!performGlobalAction(action)) {
            throw PhoneControlException("FAILED", "Android refused that action.")
        }
    }

    /**
     * Sends the pointer ahead to a control the model has named, while the rest
     * of its answer is still on the way. It touches nothing.
     */
    fun aim(screen: Long, index: Int) {
        val read = reading?.takeIf { it.id == screen && it.windows == windowTurn } ?: return
        if (!working || overlay?.halted != false) return
        val at = read.items.getOrNull(index)?.bounds ?: return
        overlay?.mascot?.moveTo(at.exactCenterX(), at.exactCenterY())
    }

    /** Outlines a control long enough to be seen before it is touched. */
    private suspend fun point(at: Rect) {
        val glide = overlay?.mascot?.glideTo(at.exactCenterX(), at.exactCenterY()) ?: 0L
        val millis = if (slow) SLOW_MARK_MILLIS else glide + 40
        overlay?.makeRoomFor(at)
        overlay?.mark(at, millis + 350)
        overlay?.mascot?.feel(Mood.FOCUSED, millis)
        delay(millis)
        requireRunning()
    }

    private var lastTap: Rect? = null

    private suspend fun tap(item: ScreenItem, long: Boolean) {
        val at = Rect().also { item.node.getBoundsInScreen(it) }
        // A link can reach below the visible part of its page.
        val page = item.page
        if (page != null) {
            if (!page.refresh()) throw changed()
            at.intersect(Rect().also { page.getBoundsInScreen(it) })
        }
        point(at)
        // Web pages, and a few apps, take a click like this and do nothing. A
        // real touch works there, and for whatever did not react before.
        val needsTouch = page != null || at == lastTap
        lastTap = at
        val owner = generateSequence(item.node) { it.parent }.take(4)
            .firstOrNull { if (long) it.isLongClickable else it.isClickable }
        val action = if (long) {
            AccessibilityNodeInfo.ACTION_LONG_CLICK
        } else {
            AccessibilityNodeInfo.ACTION_CLICK
        }
        overlay?.mascot?.tap(long)
        acted()
        if (!needsTouch && owner?.performAction(action) == true) return
        val x = at.centerX().toFloat()
        val y = at.centerY().toFloat()
        val path = Path().apply { moveTo(x, y) }
        // A long press answers before the finger is gone.
        if (long) {
            gesture(path, LONG_TOUCH, 500, at.centerX(), at.centerY())
        } else {
            gesture(path, TOUCH, TOUCH, at.centerX(), at.centerY())
        }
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
        waitForFocus(node)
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
        acted()
        val taken = field.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, value)
        // Some fields say yes and stay as they were.
        val ignored = taken && before != text && !changes(field, before)
        requireRunning()
        if (!taken || ignored) {
            val typed = typeAsKeyboard(field, text)
            if (!typed && !taken) {
                throw PhoneControlException("NO_FIELD", "This field does not take text.")
            }
            if (typed) changes(field, before)
        }
        if (!submit) return
        requireRunning()
        acted()
        if (!field.performAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER.id) &&
            !enterAsKeyboard(field)
        ) {
            throw PhoneControlException("NO_ENTER", "The text is there, but Enter did not work.")
        }
    }

    /**
     * Waits until [node] takes text, a quarter of a second at most. One that
     * opens another field never gets the focus itself, and has all that time.
     */
    private suspend fun waitForFocus(node: AccessibilityNodeInfo) {
        val start = SystemClock.uptimeMillis()
        delay(80)
        while (SystemClock.uptimeMillis() - start < 250) {
            val seen = watch.count
            val calm = !watch.after(seen, 50)
            if (calm && withContext(Dispatchers.Default) { node.refresh() && node.isFocused }) return
        }
    }

    /** Waits for [field] to show something else than [before]. False when it does not. */
    private suspend fun changes(field: AccessibilityNodeInfo, before: String?) = withContext(Dispatchers.Default) {
        val start = SystemClock.uptimeMillis()
        // One that is gone took the text with it.
        fun same() = field.refresh() && field.text?.toString() == before
        var same = same()
        while (same && SystemClock.uptimeMillis() - start < 150) {
            delay(15)
            same = same()
        }
        !same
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

    /** The one list that fills a good part of the screen, if there is only one. */
    private fun mainList(read: Reading): AccessibilityNodeInfo? {
        val screen = resources.displayMetrics.run { widthPixels.toLong() * heightPixels }
        return read.items.filter {
            it.node.isScrollable && it.bounds.width().toLong() * it.bounds.height() > screen / 3
        }.singleOrNull()?.node?.takeIf { it.refresh() && it.isVisibleToUser }
    }

    /** How [list] itself scrolls that way, or null when it does not say so. */
    private fun scrollFor(list: AccessibilityNodeInfo, direction: String): Int? {
        val offered = list.actionList.map { it.id }
        val exact = when (direction) {
            "up" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_UP
            "left" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_LEFT
            "right" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_RIGHT
            else -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_DOWN
        }.id
        if (exact in offered) return exact
        // Only one with several rows is sure to go up and down.
        val upright = (list.collectionInfo?.rowCount ?: 0) > 1
        val next = when (direction) {
            "down" -> AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
            "up" -> AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
            else -> return null
        }
        return next.takeIf { upright && it in offered }
    }

    /** Shows the finger that a list scrolled this way would need. */
    private fun showSwipe(list: AccessibilityNodeInfo, direction: String) {
        val at = Rect().also { list.getBoundsInScreen(it) }
        // The finger goes the other way than the list.
        val along = if (direction == "down" || direction == "right") -.25f else .25f
        val sideways = direction == "left" || direction == "right"
        val dx = if (sideways) at.width() * along else 0f
        val dy = if (sideways) 0f else at.height() * along
        overlay?.mascot?.swipe(
            at.exactCenterX() - dx, at.exactCenterY() - dy,
            at.exactCenterX() + dx, at.exactCenterY() + dy,
        )
    }

    private suspend fun scroll(read: Reading, list: AccessibilityNodeInfo?, direction: String) {
        val forward = direction == "down" || direction == "right"
        if (list != null && list.isScrollable) {
            val action = if (forward) {
                AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
            } else {
                AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
            }
            showSwipe(list, direction)
            acted()
            if (list.performAction(action)) return
            throw PhoneControlException("END", "It does not scroll further that way.")
        }
        val main = withContext(Dispatchers.Default) { mainList(read) }
        val action = main?.let { scrollFor(it, direction) }
        if (main != null && action != null) {
            acted()
            if (main.performAction(action)) return showSwipe(main, direction)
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
        gesture(path, SWIPE, SWIPE, from.x.toInt(), from.y.toInt())
    }

    /** Touches the screen for [millis]. The app can answer after [answers]. */
    private suspend fun gesture(path: Path, millis: Long, answers: Long, x: Int, y: Int) {
        // A touch must never land on Blorple's own bar (it could press Allow),
        // nor on a keyboard or system window above the app.
        val spot = Rect(x, y, x + 1, y + 1)
        overlay?.makeRoomFor(spot)
        overlay?.letThrough(true)
        try {
            val start = SystemClock.uptimeMillis()
            frames(3)
            delay((40 - (SystemClock.uptimeMillis() - start)).coerceAtLeast(0))
            touch(path, millis, answers, x, y, spot)
            // The light can still have been in the way on a slow phone.
            if (overlay?.caughtAt(x, y) == true) {
                delay(80)
                touch(path, millis, answers, x, y, spot)
            }
        } finally {
            overlay?.letThrough(false)
        }
    }

    private suspend fun touch(path: Path, millis: Long, answers: Long, x: Int, y: Int, spot: Rect) {
        val covered = withContext(Dispatchers.Default) {
            val pkg = reading?.pkg
            // Asked anew each time: a touch lands on whatever is there.
            val now = front()
            if (isBlocked(now.pkg) || now.pkg != pkg) throw changed()
            windows.any {
                val over = Rect().also(it::getBoundsInScreen)
                over.contains(x, y) && (
                    it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD ||
                        it.type == AccessibilityWindowInfo.TYPE_SYSTEM
                    )
            }
        }
        requireRunning()
        if (covered || overlay?.covers(spot) == true) {
            throw PhoneControlException("COVERED", "Something is in front of that.")
        }
        acted(answers)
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
