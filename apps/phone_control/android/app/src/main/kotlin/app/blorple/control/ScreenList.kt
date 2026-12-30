package app.blorple.control

import android.graphics.Rect
import android.os.Build
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo

private const val MAX_ELEMENTS = 110
private const val MAX_NODES = 2500
private const val MAX_LABEL = 160

/** How much is read of a part that is said to be hidden. */
private const val MAX_HIDDEN = 80

/** The names inside a control: how deep they are looked for, and how many. */
private const val NAMES_DEPTH = 5
private const val NAMES = 6

private const val WEB_VIEW = "android.webkit.WebView"

/** One control or piece of text on the screen of an app. */
class ScreenItem(
    val node: AccessibilityNodeInfo,
    val role: String,
    val bounds: Rect,
    val password: Boolean,
    /** In a list, where something else can be next time. */
    val listed: Boolean,
    /** The web page it is on. */
    val page: AccessibilityNodeInfo?,
    private val around: ScreenItem?,
) {
    var label = ""
        internal set
    var hint = ""
        internal set

    /** A chip is often a button in a button of the same name. */
    internal val isAgain
        get() = around != null && label.isNotEmpty() && around.role == role && around.label == label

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

/** Everything readable in one window. */
class ScreenList(val items: List<ScreenItem>, val hasPage: Boolean) {
    val isMute get() = items.all { it.label.isEmpty() && it.hint.isEmpty() }
    val hasPassword get() = items.any { it.password }
    val isLoading get() = items.any { it.label == LOADING }

    /** The same for two lists that show the same things in the same places. */
    val looks: List<Any?> by lazy {
        items.flatMap { listOf(it.role, it.label, it.bounds, if (it.node.isCheckable) it.node.isChecked else null) }
    }

    /** The list says too little about the screen to use it without a picture. */
    val needsPicture: Boolean
        get() {
            val controls = items.filter { it.role != "text" && it.role != "list" }
            val named = controls.count { it.label.isNotEmpty() || it.hint.isNotEmpty() }
            return named < 4 || named * 2 < controls.size
        }

    companion object {
        private const val LOADING = "Loading"

        /** Android 13 can send a whole branch at once, without a stop when the next question comes. */
        private const val BRANCH = AccessibilityNodeInfo.FLAG_PREFETCH_DESCENDANTS_HYBRID or
            AccessibilityNodeInfo.FLAG_PREFETCH_UNINTERRUPTIBLE

        fun rootOf(window: AccessibilityWindowInfo): AccessibilityNodeInfo? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) window.getRoot(BRANCH) else window.root

        private fun AccessibilityNodeInfo.child(at: Int): AccessibilityNodeInfo? =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) getChild(at, BRANCH) else getChild(at)

        fun ownText(node: AccessibilityNodeInfo): String {
            if (node.isPassword) return ""
            val text = node.text?.toString()?.trim().orEmpty()
            return text.ifEmpty { node.contentDescription?.toString()?.trim().orEmpty() }
        }

        /** What [item] is called now, for a control that was read before. */
        fun labelNow(node: AccessibilityNodeInfo): String =
            ownText(node).ifEmpty { Names().also { it.read(node, 0) }.toString() }.take(MAX_LABEL)

        fun of(root: AccessibilityNodeInfo): ScreenList = Walk().run {
            walk(root, Place())
            names.forEach { (item, names) -> if (item.label.isEmpty()) item.label = names.toString() else item.hint = names.toString() }
            ScreenList(items.filterNot { it.isAgain }, hasPage)
        }
    }

    /** The texts inside a control that has none itself. */
    private class Names {
        private val parts = LinkedHashSet<String>()
        val isFull get() = parts.size >= NAMES

        fun add(node: AccessibilityNodeInfo) {
            ownText(node).takeIf { it.isNotEmpty() }?.let(parts::add)
        }

        fun read(node: AccessibilityNodeInfo, depth: Int) {
            for (i in 0 until node.childCount) {
                val child = node.child(i) ?: continue
                if (child.isPassword) continue
                add(child)
                if (depth < NAMES_DEPTH && !isFull) read(child, depth + 1)
            }
        }

        override fun toString() = parts.joinToString(", ").take(MAX_LABEL)
    }

    /** Where in the tree a walk is. */
    private class Place(
        val around: ScreenItem? = null,
        val listed: Boolean = false,
        val page: AccessibilityNodeInfo? = null,
        /** What is still read of the hidden part this is in. */
        val hidden: IntArray? = null,
        /** The controls above that look for a name, and how deep in each this is. */
        val seekers: List<Pair<Names, Int>> = emptyList(),
    )

    private class Walk {
        val items = ArrayList<ScreenItem>()
        val names = ArrayList<Pair<ScreenItem, Names>>()
        var hasPage = false
        private var seen = 0

        fun walk(node: AccessibilityNodeInfo, place: Place) {
            val full = items.size >= MAX_ELEMENTS
            if (seen++ > MAX_NODES || full && place.seekers.isEmpty()) return
            // Some apps call a container invisible while what it holds is on
            // screen, such as the name fields in Google Contacts.
            val visible = node.isVisibleToUser
            val hidden = if (visible) null else place.hidden ?: intArrayOf(MAX_HIDDEN)
            if (hidden != null && hidden[0]-- <= 0) return
            val page = if (node.className == WEB_VIEW) node.also { hasPage = true } else place.page
            var seekers = if (node.isPassword) {
                emptyList()
            } else {
                place.seekers.onEach { (names, _) -> names.add(node) }
                    .filter { (names, depth) -> depth < NAMES_DEPTH && !names.isFull }
                    .map { (names, depth) -> names to depth + 1 }
            }
            var inside = place.around
            if (visible && !full) {
                take(node, place, page)?.let { item ->
                    if (node.isControl) inside = item
                    val titled = item.role == "field" && item.label.isNotEmpty() && item.hint.isEmpty()
                    if (!item.password && (titled || node.isControl && item.label.isEmpty())) {
                        val mine = Names()
                        names += item to mine
                        seekers = seekers + (mine to 0)
                    }
                }
            }
            // A row of tabs is a collection too, but a fixed one.
            val listed = place.listed || node.isScrollable ||
                node.collectionInfo?.let { it.rowCount != 1 } == true
            val below = Place(inside, listed, page, hidden, seekers)
            for (i in 0 until node.childCount) node.child(i)?.let { walk(it, below) }
        }

        private val AccessibilityNodeInfo.isControl
            get() = isClickable || isCheckable || isEditable || isLongClickable

        /** Notes [node] when it is of use, without the names that are still to come. */
        private fun take(node: AccessibilityNodeInfo, place: Place, page: AccessibilityNodeInfo?): ScreenItem? {
            // A spinner, unlike a bar that shows how far something is.
            val loading = node.className == "android.widget.ProgressBar" && node.rangeInfo == null
            val own = ownText(node).ifEmpty { if (loading) LOADING else "" }
            val role = when {
                node.isEditable -> "field"
                node.isCheckable -> "switch"
                node.isControl -> "button"
                node.isScrollable -> "list"
                own.isNotEmpty() && place.around == null -> "text"
                else -> return null
            }
            val bounds = Rect().also { node.getBoundsInScreen(it) }
            if (bounds.width() <= 1 || bounds.height() <= 1) return null
            return ScreenItem(node, role, bounds, node.isPassword, place.listed, page, place.around).also {
                it.label = own.take(MAX_LABEL)
                // A field that holds text often has its title next to it.
                it.hint = node.hintText?.toString()?.trim().orEmpty().take(MAX_LABEL)
                items += it
            }
        }
    }
}
