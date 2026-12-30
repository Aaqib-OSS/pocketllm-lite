package app.blorple.control

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.icu.text.MeasureFormat
import android.icu.util.Measure
import android.icu.util.MeasureUnit
import android.location.LocationManager
import android.media.AudioManager
import android.os.BatteryManager
import android.os.PowerManager
import android.provider.AlarmClock
import android.provider.Settings
import android.text.format.DateFormat
import android.view.KeyEvent
import java.util.Calendar
import java.util.Date
import java.util.Locale

/** Does a [QuickAction] with what Android offers every app. */
class QuickRun(private val service: PhoneControlService) {
    /** Does [said] when it is one small thing and says how it went, or returns null. */
    fun tryTo(said: String): String? = QuickAction.of(said)?.let(::tryTo)

    /** Null also when this phone cannot do it here; the model may find a way. */
    fun tryTo(action: QuickAction): String? = try {
        perform(action)
    } catch (_: Exception) {
        null
    }

    /** Does [action] and returns what to say, or null when it is a task after all. */
    private fun perform(action: QuickAction): String? {
        val sound = service.getSystemService(AudioManager::class.java)
        fun volume(direction: Int) = repeat(if (direction == AudioManager.ADJUST_MUTE) 1 else 3) {
            sound.adjustStreamVolume(AudioManager.STREAM_MUSIC, direction, AudioManager.FLAG_SHOW_UI)
        }

        fun media(key: Int) {
            for (press in listOf(KeyEvent.ACTION_DOWN, KeyEvent.ACTION_UP)) {
                sound.dispatchMediaKeyEvent(KeyEvent(press, key))
            }
        }
        when (action) {
            QuickAction.Time -> return DateFormat.getTimeFormat(service).format(Date())
            QuickAction.Battery -> {
                val power = service.getSystemService(BatteryManager::class.java)
                return "${power.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)}%"
            }
            is QuickAction.Light -> light(action.on)
            is QuickAction.Volume ->
                volume(if (action.up) AudioManager.ADJUST_RAISE else AudioManager.ADJUST_LOWER)
            QuickAction.Mute -> volume(AudioManager.ADJUST_MUTE)
            QuickAction.Play -> media(KeyEvent.KEYCODE_MEDIA_PLAY)
            QuickAction.Pause -> media(KeyEvent.KEYCODE_MEDIA_PAUSE)
            QuickAction.Home ->
                if (!service.performGlobalAction(AccessibilityService.GLOBAL_ACTION_HOME)) return null
            is QuickAction.Check -> {
                if (isOn(action.setting) != action.on) return null
                val text = if (action.on) R.string.voice_already_on else R.string.voice_already_off
                return service.getString(text, service.getString(nameOf(action.setting)))
            }
            QuickAction.Next -> media(KeyEvent.KEYCODE_MEDIA_NEXT)
            QuickAction.Previous -> media(KeyEvent.KEYCODE_MEDIA_PREVIOUS)
            // These say what was set, so that a misheard number is noticed.
            is QuickAction.Timer -> {
                clock(
                    Intent(AlarmClock.ACTION_SET_TIMER)
                        .putExtra(AlarmClock.EXTRA_LENGTH, action.seconds),
                )
                return inWords(action.seconds)
            }
            is QuickAction.Alarm -> {
                clock(
                    Intent(AlarmClock.ACTION_SET_ALARM)
                        .putExtra(AlarmClock.EXTRA_HOUR, action.hour)
                        .putExtra(AlarmClock.EXTRA_MINUTES, action.minute),
                )
                val time = Calendar.getInstance().apply {
                    set(Calendar.HOUR_OF_DAY, action.hour)
                    set(Calendar.MINUTE, action.minute)
                }
                return DateFormat.getTimeFormat(service).format(time.time)
            }
        }
        return service.getString(R.string.voice_done)
    }

    private fun isOn(setting: QuickAction.Setting): Boolean {
        fun global(key: String) = Settings.Global.getInt(service.contentResolver, key)
        return when (setting) {
            // 2 is on in airplane mode, and 3 is Wi-Fi that airplane mode holds off.
            QuickAction.Setting.BLUETOOTH -> global(Settings.Global.BLUETOOTH_ON) in 1..2
            QuickAction.Setting.WIFI -> global(Settings.Global.WIFI_ON) in 1..2
            QuickAction.Setting.AIRPLANE -> global(Settings.Global.AIRPLANE_MODE_ON) != 0
            QuickAction.Setting.DARK -> service.resources.configuration.isNightModeActive
            QuickAction.Setting.SAVER ->
                service.getSystemService(PowerManager::class.java).isPowerSaveMode
            QuickAction.Setting.LOCATION ->
                service.getSystemService(LocationManager::class.java).isLocationEnabled
        }
    }

    private fun nameOf(setting: QuickAction.Setting) = when (setting) {
        QuickAction.Setting.BLUETOOTH -> R.string.setting_bluetooth
        QuickAction.Setting.WIFI -> R.string.setting_wifi
        QuickAction.Setting.AIRPLANE -> R.string.setting_airplane
        QuickAction.Setting.DARK -> R.string.setting_dark
        QuickAction.Setting.SAVER -> R.string.setting_saver
        QuickAction.Setting.LOCATION -> R.string.setting_location
    }

    /** "1 hour, 5 minutes" in the user's language. */
    private fun inWords(seconds: Int): String {
        val parts = listOf(
            seconds / 3600 to MeasureUnit.HOUR,
            seconds / 60 % 60 to MeasureUnit.MINUTE,
            seconds % 60 to MeasureUnit.SECOND,
        ).filter { it.first > 0 }.map { (count, unit) -> Measure(count, unit) }
        return MeasureFormat.getInstance(Locale.getDefault(), MeasureFormat.FormatWidth.WIDE)
            .formatMeasures(*parts.toTypedArray())
    }

    private fun clock(intent: Intent) = service.startActivity(
        intent.putExtra(AlarmClock.EXTRA_SKIP_UI, true).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
    )

    private fun light(on: Boolean) {
        val cameras = service.getSystemService(CameraManager::class.java)
        val withLight = cameras.cameraIdList.first {
            cameras.getCameraCharacteristics(it)[CameraCharacteristics.FLASH_INFO_AVAILABLE] == true
        }
        cameras.setTorchMode(withLight, on)
    }
}
