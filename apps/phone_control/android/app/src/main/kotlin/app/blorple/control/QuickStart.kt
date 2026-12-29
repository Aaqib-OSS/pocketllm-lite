package app.blorple.control

import android.annotation.SuppressLint
import android.app.Activity
import android.app.KeyguardManager
import android.app.PendingIntent
import android.app.StatusBarManager
import android.app.role.RoleManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService

/**
 * Opens the bar over the app in front, for the tile and for the gesture or
 * button that calls the phone's assistant. It shows nothing itself. Any app may
 * open it, so it never listens or starts anything: the user does that.
 */
class AskActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val service = PhoneControlService.instance
        when {
            getSystemService(KeyguardManager::class.java).isKeyguardLocked -> Unit
            // The app's page shows how to switch it on.
            service == null -> startActivity(
                Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            else -> service.askForTask()
        }
        finish()
    }
}

/** The tile in Quick Settings. */
class AskTile : TileService() {
    override fun onStartListening() {
        val tile = qsTile ?: return
        tile.state = if (PhoneControlService.instance == null) Tile.STATE_INACTIVE else Tile.STATE_ACTIVE
        tile.updateTile()
    }

    override fun onClick() = unlockAndRun(::open)

    @SuppressLint("StartActivityAndCollapseDeprecated")
    private fun open() {
        val ask = Intent(this, AskActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(
                PendingIntent.getActivity(this, 0, ask, PendingIntent.FLAG_IMMUTABLE),
            )
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(ask)
        }
    }
}

object QuickStart {
    /** Only since Android 13 can an app offer its tile. */
    val canOfferTile get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU

    /** Android asks the user whether to add it. */
    fun offerTile(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        context.getSystemService(StatusBarManager::class.java).requestAddTileService(
            ComponentName(context, AskTile::class.java),
            context.getString(R.string.phone_control_label),
            Icon.createWithResource(context, R.drawable.ic_wake),
            context.mainExecutor,
        ) {}
    }

    /**
     * Whether this app is the phone's assistant. Holding the power button then
     * opens the bar, on phones where that button calls the assistant.
     */
    fun isAssistant(context: Context) =
        context.getSystemService(RoleManager::class.java).isRoleHeld(RoleManager.ROLE_ASSISTANT)

    /** Only the user can choose the phone's assistant. */
    fun chooseAssistant(context: Context) = context.startActivity(
        Intent(Settings.ACTION_VOICE_INPUT_SETTINGS).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
    )
}
