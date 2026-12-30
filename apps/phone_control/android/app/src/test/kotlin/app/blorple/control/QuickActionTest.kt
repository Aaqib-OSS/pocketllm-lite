package app.blorple.control

import app.blorple.control.QuickAction.Setting
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class QuickActionTest {
    private fun check(vararg cases: Pair<String, QuickAction>) {
        for ((words, action) in cases) assertEquals(words, action, QuickAction.of(words))
    }

    @Test
    fun understandsShortCommands() = check(
        "What time is it?" to QuickAction.Time,
        "What’s the time" to QuickAction.Time,
        "how much battery is left" to QuickAction.Battery,
        "Turn on the flashlight" to QuickAction.Light(true),
        "turn the torch off please" to QuickAction.Light(false),
        "volume up" to QuickAction.Volume(true),
        "Turn down the volume" to QuickAction.Volume(false),
        "mute" to QuickAction.Mute,
        "next song" to QuickAction.Next,
        "Pause the music." to QuickAction.Pause,
        "play music" to QuickAction.Play,
        "Set a 10-minute timer" to QuickAction.Timer(600),
        "set a timer for five minutes" to QuickAction.Timer(300),
        "timer 1 hour and 30 minutes" to QuickAction.Timer(5400),
        "set an alarm for 7:30 a.m." to QuickAction.Alarm(7, 30),
        "set an alarm for 7pm" to QuickAction.Alarm(19, 0),
        "alarm at 12 am" to QuickAction.Alarm(0, 0),
        "alarm 18:05" to QuickAction.Alarm(18, 5),
    )

    @Test
    fun understandsOtherLanguages() = check(
        "¿Qué hora es?" to QuickAction.Time,
        "Enciende la linterna" to QuickAction.Light(true),
        "Pon un temporizador de 10 minutos" to QuickAction.Timer(600),
        "sube el volumen" to QuickAction.Volume(true),
        "टॉर्च चालू करो" to QuickAction.Light(true),
        "10 मिनट का टाइमर लगाओ" to QuickAction.Timer(600),
        "今何時ですか" to QuickAction.Time,
        "ライトをつけて" to QuickAction.Light(true),
        "10分のタイマーをセットして" to QuickAction.Timer(600),
        "1時間30分のタイマー" to QuickAction.Timer(5400),
        "지금 몇 시" to QuickAction.Time,
        "손전등 꺼 줘" to QuickAction.Light(false),
        "10분 타이머 맞춰 줘" to QuickAction.Timer(600),
        "现在几点了" to QuickAction.Time,
        "打开手电筒" to QuickAction.Light(true),
        "设置一个10分钟的定时器" to QuickAction.Timer(600),
        "音量调大" to QuickAction.Volume(true),
        "下一首歌" to QuickAction.Next,
    )

    @Test
    fun goesHome() = check(
        *listOf(
            "Go home", "go to the home screen, please", "home screen",
            "Ve a la pantalla de inicio", "Ve al inicio por favor",
            "होम स्क्रीन पर जाओ", "ホーム画面に戻ってください", "ホーム画面に戻る",
            "홈 화면으로 가 줘", "홈으로 이동해 주세요", "请回到主屏幕", "返回桌面吧",
        ).map { it to QuickAction.Home }.toTypedArray(),
    )

    @Test
    fun knowsWhatCanAlreadyBeSet() = check(
        "Turn off Bluetooth" to QuickAction.Check(Setting.BLUETOOTH, false),
        "turn the Wi-Fi on" to QuickAction.Check(Setting.WIFI, true),
        "enable airplane mode" to QuickAction.Check(Setting.AIRPLANE, true),
        "disable dark mode" to QuickAction.Check(Setting.DARK, false),
        "turn on battery saver" to QuickAction.Check(Setting.SAVER, true),
        "switch off location" to QuickAction.Check(Setting.LOCATION, false),
        "Desactiva el Bluetooth" to QuickAction.Check(Setting.BLUETOOTH, false),
        "activa el modo avión" to QuickAction.Check(Setting.AIRPLANE, true),
        "ब्लूटूथ बंद करो" to QuickAction.Check(Setting.BLUETOOTH, false),
        "डार्क मोड चालू करो" to QuickAction.Check(Setting.DARK, true),
        "Bluetoothをオフにして" to QuickAction.Check(Setting.BLUETOOTH, false),
        "ダークモードをオンにしてください" to QuickAction.Check(Setting.DARK, true),
        "블루투스 꺼 줘" to QuickAction.Check(Setting.BLUETOOTH, false),
        "비행기 모드를 켜 주세요" to QuickAction.Check(Setting.AIRPLANE, true),
        "关闭Wi-Fi" to QuickAction.Check(Setting.WIFI, false),
        "把蓝牙关掉" to QuickAction.Check(Setting.BLUETOOTH, false),
        "开启省电模式" to QuickAction.Check(Setting.SAVER, true),
    )

    @Test
    fun leavesEverythingElseToTheModel() {
        for (words in listOf(
            "",
            "what time is it in Tokyo",
            "set a timer for 10 minutes and text Ann",
            "set a timer",
            "play music on YouTube",
            "turn off the alarm",
            // Morning or evening is a guess the user should not have to check.
            "set an alarm for 7",
            "alarm at 25:00",
            "open the battery settings",
            "text Ann that the torch is on",
            "send 100 to Ann",
            "go home and turn on the light",
            "show me the way home",
            "text Ann that I go home",
            "add a widget to the home screen",
            "turn off Bluetooth and open Maps",
            "turn off dark mode in Slack",
            "send my location to Ann",
            "is Bluetooth on or off",
        )) assertNull(words, QuickAction.of(words))
    }
}
