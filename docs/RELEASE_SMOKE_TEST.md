# Release smoke test

Run this on the **signed release APK**, on a real phone, before a version is
tagged. It takes about 15 minutes. Debug builds and unit tests cannot find
faults that only exist in a release build: in 1.0.68 the `+` button in Code
mode did nothing in the released app while every test was green
([#448](https://github.com/blorpleapp/blorple/issues/448)).

Install the APK over the previous release. Do not uninstall first: the upgrade
is part of the test.

| # | Do this | It passes when |
| --- | --- | --- |
| 1 | Open the app after the upgrade | Old chats, settings and models are still there, and the update card shows the new version |
| 2 | Load a model and send "Hello" | A reply streams, with no tool call |
| 3 | Load Gemma 3 1B and ask "What is 12 * 34? Use the calculator." | The tool card shows a result and the model answers |
| 4 | Send a message, then stop it halfway | What was written stays, and the next message works |
| 5 | Add a PDF in Knowledge Base and ask about page 2 | The answer has a source chip that opens page 2 |
| 6 | Code mode, no sessions, ASCII animations on: tap `+` and the device row | Both open |
| 7 | Change the theme and the accent in Customization | The screen changes at once |
| 8 | Pick a folder for the folder connector | Its notes can be searched |
| 9 | Supabase: sign in, sync, restore | The restored chat opens |
| 10 | Voice mode: ask one question | It listens, answers and stops when you talk over it |
| 11 | Turn on Strict Offline, then search for a model | It is blocked, with the reason |
| 12 | Export the error log, then open Report a bug | The log is shared as a file and the form opens |

Steps 8 and 9 need your own folder and Supabase project. If you skip a step,
write down why.

## Record

Add one line per release.

| Version | Date | Phone and Android | Result |
| --- | --- | --- | --- |
| 1.0.70 | 2026-12-29 | Android 16 emulator (signed APK) | Steps 1 to 6, 8, 11 and 12 pass; 7 passed on the build before it. Phone Control 1.0.2 installs from **+ > Phone** and connects. Steps 9 and 10 were not run: they need the maintainer's Supabase project and voice |
| 1.0.69 | 2026-12-25 | Android 14 emulator (signed APK), Pixel 10 with Android 17 (profile build) | Steps 1 to 8, 11 and 12 pass on the emulator; 1, 2, 3 and 4 also on the Pixel. Steps 9 and 10 were not run: they need the maintainer's Supabase project and voice |
