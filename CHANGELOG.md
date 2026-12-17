# Changelog

All notable changes to Blorple will be documented in this file. Blorple was
called PocketLLM Lite until it was renamed on 2026-12-02; entries before that
date use the old name.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## Versioning Guide
We use a specific versioning pattern:
- Increment the 3rd number (patch) by 1 for each update.
- The 3rd number goes up to 100 (e.g., 1.0.99 -> 1.0.100).
- Once the 3rd number reaches 100, the next version resets it to 0 and increments the 2nd number (minor). For example: 1.0.100 becomes 1.1.0.
- Similarly, 1.1.100 becomes 1.2.0.
- The Android version code adds a fixed `4000` offset in `android/app/build.gradle.kts` (`flutter.versionCode + 4000`), so builds made before the offset (for example `4058` for v1.0.58) can be replaced without Android's `INSTALL_FAILED_VERSION_DOWNGRADE` error.

## [1.0.68]

### Fixed
- Website dependencies: Vite 8.4.4 and semver 7.8.6, which fixes GHSA-p4f5-76q4-ffq7 (critical, dev server only) and GHSA-rfgr-cjwv-66j6 (moderate).
- Tapping a file a coding agent made in chat did nothing. An HTML file now opens in the live preview and a text file opens as code, from the link or from a card under the reply.
- Antigravity kept asking you to verify your Google account after you had verified it. Blorple now restarts Antigravity, so your next message is answered.
- **OpenCode no longer loads forever** when its free usage limit or a provider quota is used up. The turn ends and says why.

- A coding agent no longer loses its reply when it runs sub-agents for a long time, or when the connection to the bridge drops mid-reply; the app reconnects and carries on.
- **Sub-agents** show as a list with their own avatar and a live timer. Tap one to see its task, its tool calls and messages, and the agent that started it.
- A picture being generated in chat or Image Studio shows an animated placeholder.
- **Antigravity:** when Google asks to verify your account, the reply carries the verification link instead of only "Verification Required".
- Pressing system Back from Settings no longer crashes.
- Debug and profile builds install over split-per-ABI release APKs instead of failing with `INSTALL_FAILED_VERSION_DOWNGRADE`.
- The Termux installer puts `blorple` on PATH, so `blorple start` works right after setup instead of `No command blorple found`.
- A plain message such as `Hello` no longer gets a reply about calling `load_skill(skill_id)`: the "Available skills" list is added to the system prompt only on a turn that offers the `load_skill` tool. Skills you activate yourself are still included.

### Added

- **Projects:** group chats, documents, a default persona and model, and project memory. Open **Projects** in the sidebar, or move a chat from its long-press menu. Deleting a project keeps its chats and files unless you choose otherwise.
- **Automations:** check a web page, feed, project's files or your notes every hour, 6 hours or day. The background check never runs a model; you get a notification when something changed, and the summary is written while the app is open. Strict Offline blocks web and feed sources.
- **Load tools when needed:** each turn sends the built-in tools, pinned MCP tools and the best matches, and a `find_tools` tool reveals the rest. Turn it off under Settings › Connectors.
- **Editable hand-off snapshot:** long chats keep a goal, constraints, decisions, progress and open questions that you can edit from the context sheet.
- **Lite mode** for budget phones: 2048 context, 512 output tokens, no tools or vision, small starter models, and no new reply while the phone is hot.
- **Inkfolk portraits** for skills and subagents.
- **Cloud agent commands in Background Tasks**, with their output, status and Stop.
- **Diagnostics:** Settings › System, Benchmark & Updates › Diagnostics lists how your last 20 replies performed (model, time to first token, speed, context) to copy or share in a bug report. No prompts or replies are recorded.
- **`blorple` commands** in Termux (start, stop, status, logs, pair, token rotate, doctor, update and more) and a **Start bridge** button (`blorple-bridge` v1.3.0).
- **Voice input in Code mode:** the code composer shares Chat mode's speech-to-text microphone button.
- **Improve** (rewrite what you typed) is in Code mode's + menu, as in Chat, and the microphone sits next to Send in both.
- **Code font:** code blocks, diffs and tool output use Cascadia Mono. Terminals is opened from the + menu only.

### Changed

- **Code devices** are one row showing the active device. Tap it to switch between paired devices or add a new one.
- **Loading orb** is the chat shark's blue in dark mode and ink black in light mode, instead of purple.
- **Surfaces and controls** are neutral monochrome: no lavender tint, flat fields and dropdowns, and automation and project editors use the app's glass sheet.
- **Profile avatar** is made with the offline Inkfolk editor.
- **Long replies stream smoothly:** only the part still being written is re-rendered.
- **Long chats** drop older messages in larger steps instead of one every turn, so the on-device model can reuse what it has already read. Context size is counted with the model's own tokenizer when it has one.
- **Answers from your documents** use only the passages close to the best match.
- **On-device GGUF replies** use min-P sampling, which cuts off unlikely words.
- Switching model or applying a new context size during a reply waits for the reply instead of unloading the model under it.
- **No wait when a chat gets long:** older messages are summarized after the reply instead of before it, unless they no longer fit at all.
- **Auto memory extraction** runs in the background after a reply finishes instead of holding the reply open.
- **Smaller GitHub APKs:** the APKs on GitHub compress their native libraries, so the download is much smaller.
- **Set up from chat:** ask for an automation or a project and an editable card appears. Nothing is created until you tap Create.
- **Guided tour:** 1.0.68 now walks you to Projects, Automations, the composer and Lite mode.
- **Fixed:** the new project and automation forms no longer collapse when the keyboard opens.
- **Tool is off:** when a request needs a switched-off tool, chat offers to turn it on and answers again.
- **One look:** sub pages share the chat background, purple accents and stock widgets are gone, and tool cards are one family.
- **Small local models:** told they cannot browse when web search is off.
- **Web preview:** HTML code blocks have a Preview button. It opens the page full screen with a Preview | Code switch, plus Reload, Open in browser, Share file and Copy code. Under Strict Offline the page gets no network and no scripts.
- **Draft cards:** an email or text the model writes now opens as a card you can edit (To, Subject, Message), copy, or open in your mail or messaging app. After that it says the draft was opened and not sent.
- **Code mode headers** match the Chat header.
- **Background tasks header:** title on the left, with Refresh and Close on the right.
- **Code mode composer:** removed the pill row and token readout above the input, moved Provider, Permissions and Reasoning to the top of the **+** menu, and removed duplicate composer pills.
- **Collapsible long messages:** long prompts collapse with a fade and **Show more** / **Show less** control while keeping Copy and other actions reachable.

### Fixed

- **Context window sheet:** one bar and legend for what fills the window, sizes limited to what the model supports, and **Apply** now takes effect (also in Code mode and for Ollama).
- **Code mode order:** text, commands and compaction appear in the order they happened.
- **Replies:** code blocks show their language, highlighting and a Copy button; wide tables scroll instead of splitting words.
- **Context for external models:** coding agents, ChatGPT plan and remote providers show the numbers they report, not an estimate. Codex, Claude Agent and pi no longer count a whole session as what is in context.
- Lite mode no longer cuts cloud models' history to 2,048 tokens, and ChatGPT plan models no longer keep only 4,096.
- Removed the reasoning chips in the model sheet that did nothing; reasoning is set next to the input.
- **Bridge access key:** read from a file only you can read and never logged; only one bridge can run at a time, and finished jobs survive a restart.
- **Recovering a cut-off reply** no longer drops the chat's other details.
- **Bridge:** an agent version check no longer fails when the command leaves a background process behind.
- **Opening saved conversations:** Chat and Code mode now land on the last message when opened or switched without animating from the top, and do not yank you back down if you scroll up.

## [1.0.67]

### Added

- **Chat with your coding agents:** OpenCode, Claude Agent, Codex and the other agents signed in on the bridge appear in the chat model sheet under **From providers**, with their own models. Replies and reasoning stream live. The agent gets Blorple's tools and connectors and is told it runs in Termux on your phone. Safe tool requests are approved for you; data-wiping commands, credential files and device APIs are refused. Picking an agent the first time asks for consent, and Strict Offline blocks it.
- **Reasoning chip in the composer:** Chat and Code mode show a reasoning pill next to the input when the selected agent model has reasoning levels. Tap it to pick a level.
- **Get more models › Use cloud providers** lists ChatGPT and every coding agent with **Signed in** / **Connected** status and opens Providers.
- **Coding agents know where they run:** each Code mode session starts with a note naming the phone, Termux, the working folder and the permission mode.
- **Beta badge on Image Studio** in the sidebar.

- **Cloud Coding Agents in Code Mode (`blorple-bridge` v1.1.0):** drive unmodified user-installed coding CLIs over their official protocols — **Antigravity** (`agy acp` over ACP v1), **pi** (`pi --mode rpc` with a mandatory SHA-256 verified permission gate extension), **Codex** (`codex app-server`), and **Claude Agent** (your Claude sign-in or an Anthropic API key). Models, reasoning levels, diffs, task plans, and approval options are discovered dynamically from each agent with zero hardcoded model lists.
- **Claude Agent works with your Claude subscription (`blorple-bridge` v1.2.2):** sign in with your Claude account instead of an API key. Tap **Sign in** on Claude Agent in Code mode, or run `bash ~/blorple-setup.sh --agents-only --agents claude`. On Termux the sign-in page opens in your phone's browser. Claude keeps the sign-in itself; Blorple only checks `claude auth status` and never reads or stores it. An Anthropic API key still works.
- **Sign in with ChatGPT (Chat):** optional OAuth 2.0 PKCE + dynamic client registration flow (`Continue with ChatGPT`) calling the OpenAI Responses API (`store: false`, `stream: true`) with tokens stored exclusively in platform secure storage and excluded from backups.
- **Unified Model Picker:** models are grouped dynamically by provider with clear **"Leaves this phone"** badges on cloud groups, inline reasoning-level selectors, and `"Using ChatGPT plan"` / `"Manage usage"` controls.
- **Bridge v1.1.0 agent relay & optional best-effort egress filter:** fixed allow-list of agent IDs, strict LF-only stdio line relay (`U+2028`/`U+2029` safe, up to 16 MiB lines), bounded sequence-numbered reconnect replay buffer with gap detection, process-group cleanup, `os.Stat`-only auth checks, and an opt-in local HTTP/HTTPS CONNECT allow-list proxy.
- **Website:** added the dedicated `/agents` page, new `/blog/cloud-coding-agents-on-android` article, updated `/code` with cloud agent options, and updated the Privacy Policy and Security page.
- **MiniCPM-V 4.7 1B in the Model Store:** a small image-reading model (672 MB) with its 1.11 GB vision projector, both checked by SHA-256.
- **MedGemma 2 E4B (LiteRT-LM) in the Model Store:** Google's 4.69 GB health model. It is gated: accept its terms on Hugging Face and add a Hugging Face token in Settings. Google suggests a phone with 12 GB of RAM or more.
- **Connect an MCP server from chat:** tap **+ › MCP server**, or paste a server URL ending in `/mcp` or `/sse` and tap **Connect as MCP server**. Blorple lists the server's tools, saves it only after it connects, and turns Tools on; every tool call still asks first. Strict Offline allows only servers on this device.
- **Quick decisions (+ › Decide):** ask the loaded model a yes/no, pick-one (2 to 6 options) or 1–10 score question and get one answer with a confidence and a one-line reason. GGUF models are held to a JSON schema with llama.cpp grammar decoding; other models are checked and asked once more if the answer is malformed.
- **Health Explainer persona:** explains health topics in plain language, is not a doctor, and points to a clinician or emergency services when needed. Added once to existing installs; it stays deleted if you delete it.

### Fixed

- **Coding agent models load in Providers:** the app sends the working folder relative to the bridge workspace, so the bridge no longer rejects it with "path escapes workspace boundary".
- **ChatGPT and agent models are no longer blocked by "Ollama not connected"** when you send a message.
- **Agent sessions no longer pile up on the bridge (`blorple-bridge` v1.2.3):** when all 6 slots are taken, the bridge closes the session that has had no app attached the longest (at least 30 seconds), so sessions left behind by an app restart no longer block every agent with "maximum concurrent agent sessions reached".
- **Picking a coding agent model in chat sticks** after the consent sheet; the bridge poll no longer reloads the model list every few seconds.
- **Chatting with a cloud model no longer shows "No model loaded"** while Ollama is off.
- **The Code mode composer no longer overflows** when the permission and reasoning pills are both shown.
- **Sign in with ChatGPT no longer fails with `invalid_grant`:** the one-time sign-in code is never sent twice after a dropped connection, Blorple waits for the network after returning from the browser, and the issued app ID is saved before the code exchange. This follows OpenAI's Sign in with ChatGPT documentation.
- **A temporary ChatGPT error (502 Bad Gateway, 503, 429) no longer signs you out.** Only a refresh token OpenAI reports as unusable ends the session, and parallel requests share one token refresh, because OpenAI's refresh tokens work only once.
- **ChatGPT errors are readable:** usage limits, outages and sign-in problems show a short message instead of a raw HTTP page; a 502/503 is retried before the answer starts, and an answer that stops early is reported.
- **Gated Hugging Face models explain what to do:** a 401/403 download says to accept the model's terms and add a token, and the Hub's `auto` and `manual` gating is recognised.
- **Cancelling ChatGPT sign-in shows a readable message** instead of `Bad state: ChatGPT sign-in failed`, and says when a ChatGPT plan or workspace can't be used with Blorple.
- **Model Store sizes include the vision projector:** MiniCPM-V shows about 1.7 GB instead of 641 MB, and the free-space check counts both files.
- **Download errors no longer start with `Exception:`.**
- **MCP tool cards show the tool's own name** (`ask_wiki_question`) instead of the internal `mcp__…__` name.

- **Model download notification** now shows on Android 13 and newer: Blorple asks for notification permission before the first download. The download starts whatever you answer.
- **Website:** the changelog page's headings no longer skip a level.
- **Website:** Google Analytics now reports to Blorple's own property instead of another project's.
- **Coding agents are detected on Termux (`blorple-bridge` v1.2.1):** Gemini CLI, Qwen Code and pi no longer show "failed to execute". The bridge now starts npm CLIs through their `node` interpreter, which Android needs because it ignores Termux's `/usr/bin/env` shim.
- **OpenCode, Codex and Claude Agent work in the Debian container:** the bridge finds proot-distro containers in both the new `containers/<name>/rootfs` layout and the old `installed-rootfs/<name>` one, and starts these agents inside the container with the session folder as their working directory.
- **Sign-in status is accurate:** Antigravity is checked with `agy login --status`, pi only counts as signed in when its `auth.json` holds a login, and Codex only after `auth.json` exists. Before, starting an agent once was enough to show "Signed in".
- **The agent list loads faster** because the bridge checks all agents at the same time and remembers version numbers until a binary changes. The app waits up to 45 seconds for the list, so slow phones no longer time out.
- **Updating the bridge from Termux keeps it running:** the setup script restarts the bridge in its own session, so the restart no longer stops the new bridge too.

### Changed

- **Bypass all works for cloud agents** when you choose it: Blorple approves every request for you, including destructive commands, credential files and device APIs.
- **Claude Agent lists its real models** (Default, Opus, Fable, Sonnet, Haiku) with the full model name as the title and reasoning levels, and streams text and thinking as it writes (`blorple-bridge` v1.2.3 starts it with `--include-partial-messages`).
- **One reasoning selector:** Providers uses the same segmented control for every agent, and the agent model sheet shows each agent's logo.
- **Providers shows a spinner** while the coding agent list loads.
- **Icon badges are flat everywhere** (Get more models, Model Store, Image Studio, Translator, settings): no gloss, sheen or glow.
- **The model sheet is title-only**: its explanatory subtitle is gone; cloud groups still say **Leaves this phone**.
- **Coding agent cards in Providers all say Connected** (OpenCode said Ready).
- **OpenCode model titles drop the repeated `OpenCode/` prefix** (Big Pickle, DeepSeek V4.1 Flash Free), including lists remembered from earlier builds.
- **A sent message no longer comes back as a draft in every new chat.** Sending into a new chat saved the composer text as the new-chat draft before clearing it.
- **Claude Agent shows the Claude logo** and full model names everywhere (Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2, Default (Opus 5.5)), including models remembered from earlier builds.
- **Sign in with ChatGPT moved into Providers** (Privacy & Network Centre), as the first provider row. Sign-out now also asks OpenAI to revoke the refresh token.
- **Strict Offline greys out models that leave the phone** in the model picker; tapping one says to turn Strict Offline off. Models on this device, including Ollama on `127.0.0.1`, stay usable.

- **The setup command asks which coding agents to install.** Pick any of Antigravity, OpenCode, Gemini CLI, Qwen Code, pi, Codex and Claude Agent (or `a` for all). Setup installs what each one needs: Node.js 20 or newer, and on Termux a Debian container for OpenCode, Codex and Claude Agent. It then offers to sign in. Run `bash ~/blorple-setup.sh --agents-only` later to add more, or pass `--agents gemini,codex` or `--no-agents`.
- **Install buttons in Code mode run the same setup command** (`--agents-only --agents <id>`) instead of separate per-agent commands. Antigravity signs in with `agy login`, and Codex with `codex login --device-auth`.
- **API keys for agents** (for example `ANTHROPIC_API_KEY` for Claude Agent) are saved to `~/.config/blorple-bridge/agent.env` (readable only by you). The bridge reads them from there, and passes them to container agents through a one-time file instead of the command line.
- **The app asks to update the bridge** when it is older than v1.2.2.
- **Edge-to-edge on Android:** the app draws behind the status and navigation bars, with bar icons that follow the light or dark theme.
- **Chat attachments & liquid-glass user bubbles:** upgraded composer image thumbnails and file cards (type badge, file size, tap-to-preview, corner dismiss), replaced the Attach Image sheet with compact side-by-side glass tiles matching the `+` sheet, moved sent images and files outside the text bubble without heavy drop shadows, added a 3-dot Download/Copy menu on sent images, renamed the chat overflow item to **Settings**, and styled sent user messages and their focus overlay with liquid glass.
- **Unified Providers screen & cleaner Privacy & Network Centre:** renamed **Providers & Ollama** (and its **Models & Inference** header) to **Providers**, moved ChatGPT (with OpenAI logo), Ollama destination URL, custom OpenAI-compatible endpoints, and the OpenAI-compatible local API server into **Providers**, added a **Connected / Not connected** pill slider with connected Coding Agents (working folder, dynamic backend model picker, and dynamic reasoning effort selector), and moved **Network Audit Log** to its own page.

### Security

- **Code Mode Plan mode & credential guard:** pipes (`|`), command substitutions (`$(...)`, backticks), newlines, `&`, mutating `find` actions (`-delete`, `-exec`, etc.), and outside-workspace paths no longer count as read-only in Plan mode; CLI credential and bridge token directories (`~/.codex`, `~/.claude`, `~/.gemini`, `~/.pi`, `~/.ssh`, `~/.config/blorple-bridge`) are hard-blocked across every permission mode and through bridge file APIs including symlinks.
- **Cloud agent safety gates:** unanswered/disconnected/cancelled approval prompts always fail closed (deny), per-vendor consent is off by default, and turning **Strict Offline Mode** on blocks and immediately stops all cloud coding agents and ChatGPT plan requests.

## [1.0.66]

### Fixed

- **Tool calls left inside the reasoning** now run (with the usual approval), where Gemma 4 turns used to end with nothing done.
- **Back from Code mode** after pairing a bridge returns to the chat instead of leaving the app.
- **The Code mode terminal** stays dark in dark theme, so its text is readable.
- **The tokens-per-second figure** counts reasoning, starts at the first token and is left out on turns that used tools.
- **Code mode cards** no longer cut off the confirmation title or say "Run Run".
- **The Translator text box** no longer draws a second outline when focused.

### Changed

- **Website:** `/code` shows a real recording from a Pixel 10 and a clearer setup command, the launch video is on the home page, page headings are shorter, and new guides are on the blog, which is now grouped by category with topic filters and search.
- **Obtainium config** points at the `app.blorple.android` package.

## [1.0.65]

### Added

- **Dedicated Code Mode (`/code` & `/code/session/:id`):** separate from normal chat in the Liquid Glass sidebar, with multi-device connection management (`Devices` strip & picker sheet), isolated Code sessions, connected device pill above the composer, and a dedicated empty stage.
- **Unified Loopback Bridge (`bridge/` Go daemon, zero APK bundling):** single minimal static binary bound strictly to `127.0.0.1` supporting Termux, Android Built-in Linux Terminal (AVF), and custom local/SSH bridges with 256-bit Bearer authentication, DNS-rebinding Host/Origin validation, canonicalized workspace containment, multiplexed WebSocket PTY sessions, and detached background jobs.
- **One-line Setup & `blorple://pair` Deep-Link Pairing:** two-step download-then-run script hosted at `https://www.blorple.app/setup.sh`, Android deep-link intent filter, narrow `com.termux` manifest query (Play-compliant), `network_security_config.xml` allowing cleartext strictly for `127.0.0.1`, encrypted `FlutterSecureStorage` token storage, and Android 12+ Unrestricted Battery onboarding.
- **Multi-Terminal & Multi-Shell Sessions:** interactive VT100/ANSI terminal drawer (`+ New terminal` creates independent user shells alongside isolated agent terminals), Termux quick-key bar, resize sync, and one-tap output sharing back into Code sessions.
- **Sidebar Background Tasks Monitor:** live Running & Finished task lists with elapsed timers, untruncated log inspector, direct Stop/Kill controls, and jump-to-terminal navigation.
- **Five Permission Modes & Focused Coding Tools:** `Manual`, `Accept edits`, `Plan` (read-only), `Build`, and red `Bypass all` (with mandatory warning confirmation dialog and hard-held catastrophic command guardrails) wired directly into `shell_exec`, `workspace_write`, `workspace_read`, and `surface_artifact` with inline Approve / Edit / Deny cards and artifact preview/export.
- **Blorple Code Website Page (`/code`):** interactive scroll-scrubbed walkthrough video and one-line setup guide on `www.blorple.app/code`.
- **Report image:** images generated in Image Studio can be reported, the same way chat replies can.
- **Privacy policy:** now describes the diagnostic data Google ML Kit sends.

### Changed

- **Soft edges under the app bar and composer:** chat and Code messages now fade into the page instead of passing under a blurred band with a visible edge.
- **New Android package name:** `app.blorple.android`, for Google Play and GitHub. It installs as a new app next to older builds; move chats with Settings backup export and import. Google Play signs its copy with its own key.
- **Longer replies:** chat turns allow 2,048 tokens and Code turns 4,096, so writing a file in one step is no longer cut off.
- **The model stays loaded:** switching apps or a memory warning no longer unloads the model you are using.

### Fixed

- **LiteRT-LM models (Gemma 4) reloaded on the CPU on every message:** an unsupported thinking-budget option was mistaken for a GPU failure.
- **Back from Code mode** returns to the chat instead of closing the app.
- **Pairing links** no longer show a "Page Not Found" screen with the bridge token on it, and the pairing prompt is no longer lost when a link opens the app.
- **The waiting orb** sits at the left, where the reply appears.
- **Clearer errors:** cut-off steps and a stopped model engine now say what happened and what to do; declined, blocked and failed commands are labelled separately, and unfinished tool cards are no longer saved as running.

### Security

- `blorple://pair` links may only point at `127.0.0.1`, need a well-formed token and always ask before pairing or replacing a bridge.
- Release builds write no debug output to logcat; R8 keep rules are narrowed; Android 12+ data extraction rules exclude everything from cloud backup and device transfer.
- The Google Play build compiles out the APK self-installer and the direct SMS tools along with their permissions.
- Official builds refuse to run if they were modified and signed again. Builds from source are not affected.
- Plain `http://` now works only for this device and local network addresses (including Tailscale); anything else needs `https://`.
- Google ML Kit (translation, text recognition, background removal) asks before its first use and can be turned off under Privacy & Network.
- Website development dependencies updated to clear known advisories.

## [1.0.64]

### Changed

- **Titles only across the app:** list rows, sheets, dialogs and empty states no longer carry explanatory second lines. Short status and metadata stay (sizes, counts, On/Off, version), and safety warnings stay. Covers Settings, Connectors, Model Store, Translator, Image Studio, chat history, personas, skills, export and model setup.
- **Settings header:** the line under your name is gone.

## [1.0.63]

### Added

- **LiteRT-LM on-device runtime:** run `.litertlm` models alongside `llama.cpp`, with mobile-compatible Hugging Face filtering (skips browser `-web.litertlm`, Intel, uncompiled NPU, and mismatched-SoC bundles), `cacheDir` setup, and deferred CPU fallback.
- **Image Studio & Background Removal:** on-device image generation (`StableDiffusionRuntime`) and U2-Net background removal with dedicated Create and Remove BG tabs and Model Store entries.
- **Offline Translator & Camera Translate:** on-device ML Kit translation across 59 languages with on-demand language pack downloads gated behind Strict Offline checks, plus camera OCR translation.
- **Neural TTS & FunctionGemma sidecar router:** optional neural text-to-speech (`BackendTextToSpeech` / Kokoro) and a tiny function-calling sidecar slot for tool dispatch, plus LAN browser chat UI (`/ui`) on the local API server and crash-learned context-limit recovery.
- **Dynamic device model-fit guard (`DeviceModelFitService`):** evaluates model RAM footprint against total device RAM and SoC tier, recommends models that fit the phone, and lets users override size warnings with *Download Anyway* / *Continue Anyway* while still blocking incompatible bundle formats.
- **Liquid Glass dialogs & Update bottom sheet (`GlassDialog`, `UpdateDialog`):** replaced all legacy `AlertDialog` popups with neutral Liquid Glass dialogs, and redesigned in-app updates as a Liquid Glass bottom sheet with version pill, optional release-note image preview, inline download progress, and *Skip* → *Remind Me Later* / *Never Mind*.

### Changed

- **Unified Liquid Glass Settings & cleaner sidebar:** Profile, Knowledge Base, Prompts & Templates, Models & Inference, Chats & Data, Privacy & Network, and System & Updates now use borderless `GlassPanel` groups with title-only rows, zero purple accent chrome, and no unnecessary subtitles. Removed redundant *Check for Updates*, *Local Models*, *Knowledge Base*, and *Connectors* shortcuts from the sidebar.
- **Chat UX & inline editing:** AI replies render directly on the page without bubbles, avatars default to OFF (persona-matched orb when enabled), long-press message overlays are removed, single-tap *Edit* loads the message directly into the chat composer with an *Editing message* bar, the Web Search globe icon glows blue whenever active even on compact phone widths, and messages shift upward when the keyboard opens while auto-scrolling during streaming.
- **Auto-check GitHub updates enabled by default:** turning automatic update checks off shows a Liquid Glass confirmation explaining that updates must be checked manually.

### Fixed

- **Model download HTTP 416 errors:** Android `ModelDownloadWorker` handles stale partial files cleanly instead of failing with `HTTP 416`.
- **False-positive "Model Too Large" blocks:** fixed checks using volatile `availMem` that falsely blocked already-loaded models (e.g. Qwen3 1.7B on turn 2) and tiny 360M–500M models; already-loaded models now pass immediately and redundant `llama.cpp` reloads are skipped.

## [1.0.62]

### Changed

- **Renamed to Blorple (2026-12-02):** the app, website and docs now use the name Blorple and the new mascot logo (Android adaptive and themed icons, iOS icons, splash, web icons, in-app sidebar, About). About shows "Formerly PocketLLM Lite · renamed 2026-12-02". The Android package name, Dart package, method channels, storage keys and backup formats are unchanged, so the update installs in place and keeps all data. The website moved to `www.blorple.app`; the old Vercel domain redirects to it.
- **Liquid Glass top bar across Settings:** the main Settings page, its six category pages and every page they open (Prompts, Templates, Prompt Lab, Notes, Docs, Benchmark, Usage statistics, Activity log, Privacy & network, Customization, Profile, Memory inspector, Personas, Skills, Starred messages, Tags, Model catalog, Hugging Face models, Documents, Media gallery and Error log) now use the detached Liquid Glass bar already used by Connectors. Content scrolls under the frosted bar, every action button is kept, and the Docs tabs sit just below it.
- **`LiquidGlassDetachedAppBar` subtitle:** the bar accepts an optional second line, so pages such as Profile ("Unsaved changes") and Model catalog keep their status line.

## [1.0.61]

### Added

- **Per-turn intent check (`lib/services/turn_intent.dart`):** before each reply the app decides what the message needs. Greetings and small talk get no tools, no document or memory lookup, no device telemetry and no thinking. Other messages are offered only the tools they point at (for example `set_timer` for "set a timer"), plus web search for factual or current questions when web search is on.
- **Forced tools for unambiguous requests:** an arithmetic expression, "set a timer…" or "set an alarm…" offers only that tool and makes the first step call it (`ToolChoice.required` in llama.cpp), so a small model cannot guess a sum from memory. On the emulator, Qwen3 0.6B answered "1234 * 56" with 67,080 before this change.
- **Thinking control for reasoning models:** thinking is switched off for simple turns (`enableThinking` in llama.cpp's chat template) and capped at 512 tokens with llama.cpp's native reasoning budget when it is on. If a model ignores the budget, the app stops the reasoning and asks for the answer, so a reply can no longer end inside its thoughts.

### Changed

- **Tool instructions:** the system prompt no longer tells the model to call a tool "whenever" a topic comes up; it says to use a tool only for an explicit action or live data and never for greetings, opinions, explanations, writing or code.
- **Auto-scroll:** the chat follows a streaming reply while you are near the bottom, stops when you scroll up to read, and resumes when you come back or send a message. The down-arrow button is removed.
- **Performance:** the chat shark freezes once a conversation starts and runs at 30 fps when visible; streaming replies re-render about 15 times a second instead of 50, leaving more CPU for the model.

## [1.0.60]

### Added

- **Terms of Service in Settings (`LegalConstants.termsOfService`, `settings_screen.dart`):** A plain-language summary of the MIT "as is" terms, user responsibility for models, providers and keys, AI-output and third-party disclaimers, and limitation of liability, linking to the full terms on the website.
- **Website rebuild (`webapp/`):** 40 server-rendered routes on `pocketllm-lite.vercel.app`: `/download` (APK matrix with checksums), `/features`, `/privacy`, `/terms`, `/security`, `/changelog`, `/faq` (20 questions), `/docs`, `/benchmarks` (measured Pixel 10 only), 12 blog articles, 5 comparison pages, 3 use-case pages, `sitemap.xml`, `robots.txt`, `llms.txt`, Open Graph images and `SoftwareApplication` / `FAQPage` / `BlogPosting` JSON-LD.
- **Distribution kit (`docs/marketing/`, `docs/pr_submissions/`, `obtainium.json`, `AUTHORS.md`):** free-listing plan, Play listing copy and graphics, community and pitch kit, and awesome-list PR drafts.

### Changed

- **In-app privacy policy:** new effective date, a link to the full policy, and the web search and page-reader hosts added to the destination list. About no longer shows a stale version number.
- **Website copy:** privacy policy, FAQ, features, use cases and blog now describe the multi-provider web search from v1.0.59 instead of Tavily only.

### Security

- **Production release signing:** v1.0.60 is the first release signed with the PocketLLM Lite production key (RSA 4096, SHA-256 `C8:E8:E1:21:…:8F:80:64`, published in `SECURITY.md`). An APK Signature Scheme v3 rotation lineage from the former debug certificate lets Android 9+ upgrade in place; Android 7–8 need backup, reinstall and restore. The keystore is kept outside the repository.

### Fixed

- **`release_truth_test`:** checks the rebuilt site's page views instead of the removed `pages.tsx`.
- **`localization_test`:** no longer expects Spanish and Japanese to lack strings that v1.0.58 translated.

## [1.0.59]

### Added

- **Multi-provider web search with automatic fallback (`lib/services/search/`):** A unified `WebSearchProvider` interface (`SearchRequest` / `SearchResponse` / `SearchResult` / `ProviderConfig`) with timeouts, one retry with backoff for server errors, and typed errors (`AuthError`, `RateLimitError`, `ProviderUnavailableError`). `SearchRouter` discovers keys from secure storage and environment variables, orders providers (active search → Tier 2 keys → Tier 3/4 keys → self-hosted → keyless), fails over on 401/403/429/402/5xx/timeouts and DuckDuckGo's 202 block, and remembers failing providers for a while instead of retrying them every time.
- **Adapters in four tiers:** SearXNG, DuckDuckGo (HTML + Instant Answer), Wikipedia, arXiv, Crawl4AI (Tier 1); Tavily, Brave (web + LLM Context), Exa, Firecrawl v2, Jina (search + Reader), TinyFish (search + fetch) (Tier 2); Serper, SerpApi, Perplexity Search, You.com, Parallel, and OpenAI native grounding via `web_search_options` for search models (Tier 3); Bright Data SERP and Browserbase Fetch (Tier 4).
- **MCP passthrough:** Streamable HTTP MCP servers (Tavily, Brave, Exa, Firecrawl, Bright Data, SearXNG presets or custom) join the same fallback chain.
- **New agent tools:** `fetch_url` (read a page as Markdown through Crawl4AI, Jina Reader, TinyFish or Browserbase), `wikipedia_search`, and `arxiv_search`. `web_search` gained `max_results`, `search_depth`, `include_content`, `region`, `time_range`, `domains_allow` and `domains_block`.
- **Provider logos** bundled offline in `assets/search_logos/`.
- **`.env.example`** documenting every variable by tier, and `docs/WEB_SEARCH.md`.

### Changed

- **Tools & Permissions is now Connectors:** Detached Liquid Glass top bar, `Tools` / `App permissions` tabs, no subtitle or status counters. The Tools tab has a Web Search & Research section with the active search, search behaviour (routing mode, page reading, free fallbacks, native grounding, region, test search), every provider with its logo and a glass sheet for keys, server addresses, Test, Docs and "Use as active search", plus MCP servers.
- **Chat web search toggle:** Turning on web search no longer asks for a Tavily key. When no active search is chosen, a Liquid Glass sheet lists the ready providers (free ones work immediately) and lets you set up others; the plus sheet shows the active provider with a `Choose` pill.
- **Confirmation dialog** names the first host a search contacts and its fallbacks.
- Privacy & Network's web search switch and the privacy policy now describe all providers, not only Tavily.

### Fixed

- The legacy alert popup when enabling web search without a Tavily key is gone.

## [1.0.58]

### Added

- **1,280-Point 3D ASCII/Bitmap Sculpture & Shark Engine (`lib/core/widgets/ascii_art_engine/`):**
  - Built a zero-allocation `Canvas.drawRawAtlas` sprite-batched `8.2px` ASCII & 4x4 Bayer-halftone Bitmap renderer supporting both **Bitmap Light** (ordered-dithered ink blocks + monospace ASCII edge glyphs) and **Ocean Dark** (4-tier luminous phosphor ASCII + soft additive bloom).
  - Implemented five spatially sorted 1,280-point 3D sculptures: **Rotating 3D Globe Core** (5 parallels, 12 meridians, 6 continents, pulsing silicon nucleus, tilted satellite orbit + beacon), **Offline Padlock Vault** (hollow keyhole void + rotating 16-dash scanner ring), **Connected Apps Trio** (live-hand Alarm Clock, pulsing-date Calendar, Checkmark ring, and 3 animated data bridges), **Colorful Pixel Voice Wave** (19 equalizer columns + 3 braided harmonic sine ribbons + Mulberry32/3D Perlin rainbow voice spectrum with silent tap-to-reroll surge), and **Articulated Top-Down Swimming Shark** (SDF snout-to-caudal body + pectoral, pelvic, and crescent tail fins).
- **Interactive Autonomous & Touch-Reactive Underwater Shark (`InteractiveSharkCanvas`):**
  - Full-bleed underwater ASCII/Bitmap shark in `ChatScreen` that swims autonomously with sinusoidal spine undulation and quadratic turn banking, darts with a bubble spray when tapped directly, and banks toward expanding ASCII water ripples when open water is tapped.
  - Smoothly dims to `0.13` opacity and ignores pointer hits during active conversations, and automatically sleeps its ticker when off-route, backgrounded, or under reduced motion.
- **De-Boxed Liquid Glass 4-Option `"Set up a model"` Bottom Sheet (`ModelSetupSheet` + `QuickModelDownloadNotifier`):**
  - Accessible directly from the top-bar model pill (`Set up a model` / `Get more models`), offering 1-tap verified `llama.cpp` starter downloads (with a frosted live progress strip right over the swimming shark), inline Local Ollama endpoint setup, inline OpenAI-compatible server linking, and `.gguf` storage import.
- **Replay Onboarding & Non-Blocking What's New Notification (`pocket_glass_sidebar.dart`, `settings_screen.dart`, `release_tour_engine.dart`):** Added one-tap `Replay Onboarding` in Sidebar -> More and Settings, tracked once-per-user completion for both existing upgraders and new installs (`cinematic_onboarding_v1_completed`), and switched v1.0.58's `"What's New"` announcement to a sleek, non-blocking frosted notification banner instead of a forced multi-step guided tour.

### Changed

- **Cinematic 5-Act Morphing Onboarding & Continuous 3D Shark Dive (`OnboardingScreen`, `SplashScreen`, `router.dart`):** Replaced the legacy 4-page onboarding with the 5-act 3D morphing experience (`AI that lives on your phone.`, `Private by architecture.`, `Acts on your apps, with your say.`, `Speak naturally. Shape personas.`, `Your pocket engine is ready.`), featuring coupled spring drag-scrubbing, 3D touch/hover tilt, tap ripples, inline Slide 5 `Light | Dark` frosted theme toggle, collapsing circular Back button, progressive expanding CTA pill (`38%` `Next ›››` -> `100%` `Get Started`), and a continuous hydrodynamic 3D shark dive + 32-column pixel spread that hands off live swimming position, heading, velocity, and tail phase directly into `/chat` without pausing.
- **Quiet Editorial Chat Empty Stage & Status-Dot Model Pill (`ChatScreen`, `ChatBody`, `ModelPickerChip`):** Updated disconnected and empty chat states to a clean bottom-left editorial layout (`No model loaded.` / `Ready to chat.`) that lets open-water taps reach the underwater shark, paired with disciplined amber/emerald signal dots in the top-bar model pill.

### Fixed

- **Localization Completeness (`lib/l10n/app_*.arb`):** Added the five missing `language`, `languageSystemDefault`, `languageUnreviewed`, `languageCoverageNote`, and `modelSetupTitle` strings to Spanish, Hindi, Japanese, Korean, and Chinese, so `flutter run` no longer reports untranslated messages for any supported locale.
- **Android Install Over Stray Builds (`android/app/build.gradle.kts`):** Android version codes now carry a fixed `4000` offset (`versionCode = flutter.versionCode + 4000`, so v1.0.58 builds as `4058`). An existing `versionCode 4058` APK no longer makes Android reject this build with `INSTALL_FAILED_VERSION_DOWNGRADE` and uninstall the app (which erased local chats, settings, and models), and every later patch keeps a higher code than the one before.
- **Startup & Splash Frame Work (`AppTheme`, `main.dart`, `BotanicalMatrixPainter`, `TtsNotifier`):** The light and dark `ThemeData` are now built once instead of regenerating both seed-based color schemes on every `MaterialApp` rebuild; the native splash is held until Flutter has painted its first frame instead of being removed before `runApp`; the splash grain is drawn as 16 batched point clouds instead of ~1,200 rects per frame; the flower matrix geometry and phase offsets are precomputed once instead of recalculating distances for every cell on every frame; the wordmark glyph outlines are built once; and text-to-speech is configured on the first utterance instead of during the first chat frame.

## [1.0.57]

### Fixed

- **Sidebar Crash & Overflow When Opening (`liquid_glass_sidebar.dart`):** The docked Liquid Glass sidebar is a sibling of the chat `Scaffold`, not a child, so it had no `Material` ancestor. Bare `InkWell`/`IconButton` descendants (the `Recent Chats` header link, header search/close buttons, and footer settings button) threw `No Material widget found`, were replaced by the debug `ErrorWidget`, and cascaded into `A RenderFlex overflowed by 99813 pixels on the right`. The sidebar panel now wraps its content in a transparent `Material`, restoring ink splashes, tooltips, and clean layout.
- **Sidebar Regression Test (`liquid_glass_chat_test.dart`):** Added a widget test that opens the sidebar with a bare `InkWell` and `IconButton` and asserts a Material ancestor, a working tap, and zero thrown exceptions.

## [1.0.56]

### Fixed

- **Unique Per-Version `"What's New"` Tour (`release_tour_engine.dart`, `chat_screen.dart`):** Replaced shared recycled tour steps with distinct, release-specific walkthroughs for every version (`v1.0.52`–`v1.0.56`), wired the top model picker as a tour spotlight target, and added an automated test guaranteeing future releases never repeat the previous release's tour.
- **Smooth Tool Calling & Local Model Tool Execution (`chat_provider.dart`, `tool_calling_service.dart`, `generation_pipeline.dart`, `tool_calls_timeline.dart`):**
  - Enabled native on-device tools (`useTools: true`) by default on app startup and new chats while keeping Web Search opt-in and honoring all `Tools & Permissions` policies.
  - Extended `ToolCallingService.parseToolCalls` to handle Llama 3.2 `parameters`, OpenAI `function` wrappers, JSON-stringified `arguments`, and zero-argument tool calls with omitted `arguments`.
  - Added safe pre-validation argument normalization (coercing numeric strings/whole doubles for integer/number fields, `minutes` -> `seconds` on `set_timer`, and `start_iso`/`date` -> `start` on `create_calendar_event`) and aligned `PocketCalendarPickerCard` to write `start`.
  - Added a concise on-device tool instruction for native-schema `llama.cpp` models so local GGUF models actively invoke available tools instead of claiming they lack device access.

## [1.0.55]

### Fixed

- **Model Discovery & Hugging Face GGUF Loading (`model_manager_provider.dart`, `huggingface_service.dart`, `model_store_provider.dart`, `llama_cpp_inference_service.dart`, `model_store_screen.dart`):**
  - Fixed a scan crash where a single `mmproj`-only or incomplete folder aborted `scanLocalModels()` and hid all installed models from the Chat top bar (`+ Set up a model` / `No model ready`).
  - Excluded `mmproj*.gguf` projectors and secondary split shards from selectable Hugging Face download lists, enabled recursive tree lookup, improved quantization detection (`Q4_K_M`, `Q4_K_S`, `IQ4_XS`, `BF16`, `F16`), and preferred `Q4_K_M` by default.
  - Surfaced installed Hugging Face and imported GGUF models in `Model Store -> Installed`, added `"Use in Chat"` directly on installed HF GGUF variants, and synchronized `modelManagerProvider` + `unifiedModelsProvider` immediately on download completion.
  - Added resilient case-insensitive model ID lookup, automatic `2048`-context fallback on low-memory GGUF loads, and broader prompt-tool fallback when a GGUF template rejects structured tool definitions.

### Changed

- **Chat, Token Speed & Sidebar Polish (`chat_screen.dart`, `chat_bubble.dart`, `chat_input.dart`, `pocket_glass_sidebar.dart`):**
  - Removed live token speed from the Chat AppBar and moved completed response speed (`tok/s`) to the assistant message action row alongside Copy, Speaker, Share, Report, and Save.
  - Replaced the generic sidebar brand icon with the real app logo (`assets/logo.png`), replaced the sidebar `Personas` item with `Check for Updates`, made `Recent Chats` navigate directly to `ChatHistoryScreen`, and simplified the sidebar footer to display only the user's name and Settings icon.
  - Removed the redundant `Enhance` pill from the main chat composer toolbar (Prompt Improve remains inside the `+` menu while keeping the prism glow + `Accept`/`Reject` review flow).
- **Pocket Design System & Component Engine (`lib/core/design_system/`):**
  - Installed `PocketDesignTokens` (Light & Dark `ThemeExtension`), `PocketGlassSegmentedControl`, `PocketPrecisionBarSlider`, `PocketOdometerScrubber`, `PocketDotStepSelector`, `PocketSpectrumSlider`, `PocketMinimalField`, `PocketGlassSelectRow`, `PocketActionButton`, `PocketToolJacketCard` (Contacts, Calendar, Agent Tasks, Clock), and `PocketStatusModal` / `PocketGlassPickerSheet` / `PocketEditorialCallout`.
  - Rolled out across Appearance & Themes, Tools & Permissions, Tool/Connector sheets, Knowledge Base, Prompt Lab, Chat Settings Dialog, Model Settings Dialog, Persona Management, and in-chat tool confirmation cards.

## [1.0.54]

### Changed

- **Liquid Glass Chat Composer & 3-Layer Enhancer Optics (`liquid_glass_composer.dart`):** Upgraded composer shell with zero idle edge haze (`0.0` glow at rest, crisp 1px top specular lip), coupled spring focus lift, auto-sleeping ticker, frosted `Enhance` pill, and compact `Reject` / `Accept` review pills while preserving Send/Stop and Voice Conversation buttons untouched.
- **Anchored Tap-to-Focus Bubble Menu (`user_message_focus_overlay.dart`):** Reveals `Sent · <time> · Edited` directly below the elevated bubble, frosted `Star | Copy | Edit` pill, and keyboard-safe inline editor (`Cancel` / `Save`).
- **Docked Frosted Sidebar (`liquid_glass_sidebar.dart` & `pocket_glass_sidebar.dart`):** Upgraded to header/body/footer docked drawer slots (`316dp` flush-left glass, `7dp` scrim blur, `0.96` scene parallax scale, swipe-left velocity snap) with collapsible inline search in the header and `LiquidGlassSidebarTile` rows.
- **Animated `"What's New"` Spotlight Tour Engine (`release_tour_engine.dart`):** Smooth `TweenAnimationBuilder<Rect?>` spotlight morphing, tip callout card, unmounted-target auto-skip, and `ReleaseTourRegistry.buildReleases` supporting `v1.0.54`.

## [1.0.53]

### Fixed

- **Android In-App APK Installation & Permission Flow (`ApkInstallerHandler` + `UpdateService`):** Replaced `ota_update` (which threw a `FileProvider` authority mismatch and failed silently after downloading) with an audited streaming downloader in `NetworkGateway.getStream` + SHA-256 verification and native Android `pocketllm_lite/updater` channel launching `ACTION_VIEW` via `${applicationId}.fileProvider`.
- **Automatic Unknown-App-Sources Permission Resume (`UpdateDialog`):** Checks `canRequestPackageInstalls()`, deep-links straight to Android's `"Install unknown apps"` screen (`Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES`), and automatically resumes downloading or launches the Android Package Installer upon returning to the app.
- **Cached Verified APK Retry & Cancel:** Keeps verified APKs if installation permission is missing or Android's installer is dismissed (`"Install Update"` retries immediately without re-downloading) and wires inline cancel via `UpdateCancelToken`.

## [1.0.52]

### Added

- **Liquid Glass Toggle Engine (`lib/core/widgets/liquid_glass_toggle/`):** Zero-dependency 4-oscillator coupled physics engine with automatic ticker sleep, diffused dome glow, convex track refraction, presets (`standard`, `silky`, `snappy`, `vivid`, `subtle`), and `ThemeExtension` integration across Light & Dark themes — systematically replacing every toggle across the app.
- **Inline Download Progress Bar Buttons (`DownloadProgressButton`):** Model downloads in Model Store, Model Catalog, and the OTA Update dialog now animate an inline progress bar with live percentage and cancel controls directly inside the download button.
- **Floating Liquid Glass Chat Composer & Docked Workspace Sidebar:** Translucent glass composer shell (`LiquidGlassComposerShell`) with zero idle white edge glow, 100% local Sparkles prompt refinement (`Keep` / `Revert`, Strict Offline safe), anchored frosted `UserMessageFocusOverlay` (`Edit`, `Star`, `Copy`, with `isEdited` Hive badge), and edge-swipeable docked left sidebar (`PocketGlassSidebar`) surfacing live search, pinned chats, workspace screens, theme switcher, manual update checks, and `"What's New"` tour replay.
- **Versioned `"What's New"` Spotlight Tour Engine (`ReleaseTourRegistry` / `ReleaseTourOverlay`):** First-launch spotlight walkthrough (`Skip`, `Back`, `Next`, `Got it`) persisted per release version, established as a standing release requirement in `AGENTS.md` Section 3.6.

### Fixed

- **GitHub Auto-Update Detection & Notification Delivery:** Switched update dialog routing to `rootNavigatorKey`, added split-ABI APK asset selection matching the device ABI (`arm64-v8a` / `armeabi-v7a` / `x86_64`), added OS update notifications via `UpdateService.notifyUpdateAvailable`, and re-enabled resume checks (respecting Strict Offline and Auto-Update preferences).

## [1.0.51]

### Fixed

- **On-device chat `ContextWindowError` (e.g. `Qwen3-1.7B-Q4_K_M`):** Resolved the mismatch where `GenerationOptions.contextLength` defaulted to `2048` instead of matching `LlamaCppInferenceService` (`4096`), eliminating immediate context-window failures on the first turn when tools, personas, or `[RUNTIME_CONTEXT]` were active.
- **`llamadart` tool schema compatibility (`LlamaUnsupportedException`):** Added safe `ToolParam` mapping (`toLlamaToolDefinition`) and schema keyword sanitization (`pattern`, `minimum`, `maximum`, `format`, repetition bounds) for GGUF tool calls so all local and connector tools load cleanly on Qwen3 and other templates, with strict validation preserved before execution.
- **Tool prompt bloat & double injection:** Avoided duplicating tool schemas in `systemPrompt` when llama.cpp injects structured `tools` natively, compacted fallback tool instructions to concise 1-line specs (~3x smaller), budgeted `runtimeContext` and structured tool tokens up front, and adaptively scaled `maxTokens` / shed optional RAG or memory context before failing tight windows.
- **Multi-round tool streaming & thinking parser:** Streamed `<think>` and confirmed prose tokens live during tool-enabled turns, ignored JSON fragments inside thinking blocks during tool parsing, and extracted all `<think>...</think>` blocks across multi-round tool turns in `parseThinking`.
- **Friendly context limit message:** Mapped `ContextWindowError` to clear, actionable guidance in `friendlyInferenceError`.

## [1.0.50]

### Added

- **Unified Tools & Permissions screen:** Swipeable two-tab interface (`Tools` | `App Permissions`) with a paired segmented pill switcher, live active-tool / granted-app / Strict Offline status bar, and automatic `AppLifecycleState.resumed` permission refresh.
- **Per-tool execution policy & persona scoping:** Configure every tool (`Auto-run`, `Ask first`, `Disabled`) and scope tools to specific personas (`PixelOrbAvatar` chips) so small local models stay accurate.
- **Native Android Local App Connectors (`pocketllm_lite/connectors`):** Dynamically resolves the user's real default apps (`Calendar`, `Messages`, `Clock`, `Contacts`, `Email`, `Maps`, `Phone`, `Notifications`), safely rasterizes `AdaptiveIconDrawable` / `VectorDrawable` logos off the main thread, and exposes Calendar read/create (`CalendarContract.Instances` / `Events`), Contacts lookup (capped at 5), safe SMS drafts (`ACTION_SENDTO smsto:`), opt-in Power Mode SMS read/send (`READ_SMS` / `SEND_SMS`), foreground-only clipboard read, and a guided 3-step Android 13–16 Restricted Settings unlock card.
- **Always-on ephemeral date, time & live device telemetry:** Zero-permission `DeviceTelemetryCollector` + `DeviceTelemetryService` attaches a compact `[RUNTIME_CONTEXT]` block to the latest user turn right before inference (keeping the system prompt static for KV prefix caching and out of saved chat history), plus an on-demand `device_telemetry` tool.
- **Natural date/time normalization (`NaturalDateParser`):** Defensively normalizes relative and natural-language dates/times (`"tomorrow at 2 PM"`, `"in 20 minutes"`, `"next Monday at 9:30 AM"`) for Calendar, Clock, and Reminders.
- **Integrated Tool Calls Timeline UI (`ToolCallsTimeline`):** Collapsible summary header with tightly overlapping rounded-square icon stack (`"Used N tools"`), vertical step-by-step timeline with real phone app logos, tinted internal tool icons, `PixelOrbAvatar` handoffs, inline Confirm / Edit / Cancel cards, Strict Offline / permission quick-fix actions, expandable monospace parameter/result drawers with latency, and persistent `ChatMessage.toolCalls` storage (`HiveField(8)`).

## [1.0.49]

### Added

- **Pixel orbs.** Every persona now has a living pixel-mosaic avatar (`PixelOrbAvatar`): an 8 by 8 grid of tiles whose colours drift smoothly, always the same for the same seed. The engine (`lib/core/avatar/`) is pure Dart: versioned seeds (`av1_` plus 8 hex digits), a Mulberry32 generator checked against the JavaScript reference, five-stop colour ramps, 3D gradient noise and a typed-array frame solver.
- Persona avatar seeds are stored on the persona (`ChatPersona.avatarSeed`, Hive field 6) and on each reply (`ChatMessage.avatarSeed`, field 7). Both are nullable, so older data and older app versions keep working. Only the seed is stored and exported, never an image.
- Personas that predate orbs get a stable seed derived from their id, saved on first start, so they look the same on every device and after a restore. A new persona gets a seed spaced in hue from the others.
- Persona editor: a live orb preview and a **Reroll** button. Renaming or editing never changes the seed; only Reroll does.
- Chat header: the active persona's orb. It rests calmly, speeds up while the model thinks, drifts while a reply streams and breathes while you dictate, then eases back.
- Settings › Customization › Show avatars now draws the replying persona's orb above each reply (kept with the reply, so it does not change if you switch persona later).
- `AvatarIdentityService` (with a Riverpod provider): one place that mints seeds for personas, agents, subagents (`mintSubagent`, optionally in the parent's hue family) and swarms (`mintSwarm`), plus `PixelOrbSwarmCluster` for showing a group. Future multi-agent features should use these.
- Tests: seed format, determinism, hue spacing, legacy stability and Node reference values; engine determinism and speed; widget behaviour (static orbs schedule no frames, reduced motion, taps reach the parent); storage migration, backup round-trip and damaged-seed handling.

### Changed

- Persona cards in the plus sheet and the persona list show the orb instead of an emoji; the active persona's ring uses the orb's own accent colour. The persona emoji is still stored but no longer shown.
- `AGENTS.md` section 1.4 describes the orb persona cards.

### Notes

- Orbs paint inside a `RepaintBoundary`, repaint without rebuilding widgets, stop their ticker when still, off-screen or in the background, and hold still when the system asks for reduced motion.

## [1.0.48]

### Added

- `AgentOrb`: a Flutter port of the "thinking orbs" component with all 8 states and 15 looks (base, working and gyro, reasoning and twins, searching and lighthouse, background and spiral, retrying and surge, compacting, squeeze and fuse, waiting), tinted with a slowly turning primary-to-tertiary gradient. All of them appear in Settings › Design system.
- Detailed activity view (`ActivityTrace`), ported from the agent-workflow component: a summary header that shimmers while the model works ("Searched 2 times · ran 1 calculation"), a rail tree with one row per thought or tool call, live seconds on the thought row, rows that ease in one after another, and folds showing each tool's input and output in monospace blocks with source chips for web results.
- Settings › Thinking & tools display: Automatic (calm view for chat and web search, detailed view when agent tools are on or a reply uses other tools), Simple, or Detailed.
- Shared liquid-glass material (`GlassPanel`, `showGlassSheet`, `GlassMenuButton`). Every bottom sheet and every popup menu in the app now uses it.
- Composer plus sheet: photo, file, templates and prompt improvement as tiles, a web search switch, and the persona picker (emoji avatars, primary outline on the active persona, temperature tags).
- Dictation Dune: while dictating, a mound of glyph grains rises with your voice and each recognised word is carried up by grains that land on its letters.
- A note under a reply that ended while the model was still thinking, instead of an empty answer.
- Release media: 19 screenshots and 4 demo videos captured on a Pixel 10 (`docs/screenshots/android/v1-0-48-*`, `docs/videos/`), explained in `docs/WHATS_NEW_1_0_48.md`.
- Website: an "Inside the app" section with the real screenshots, looping demo videos (paused for reduced motion) and a "Screens" nav link.
- `AGENTS.md` section 3.5: every release ships real screenshots and, where possible, demo videos, with a privacy rule.

### Changed

- The persona button left the composer; personas are in the plus sheet.
- "Voice conversation" left the chat's 3-dot menu; the composer's voice button opens it.
- Model sheet: neutral glass instead of purple, a solid ink close button, ink selection check and an ink "Get more models" button. The sheet no longer shows two drag handles.
- Waiting, reasoning, web search and model loading each use their own orb.
- Orbs use a more saturated violet-to-magenta gradient derived from the theme.
- Step headlines read better: "The Pomodoro Technique is a time…" becomes "Recalling the Pomodoro Technique".
- Dictation Dune keeps breathing in a quiet room and stays on screen for a moment after listening ends, so words finish landing.
- The Language row in Settings matches the other rows.
- The "Loading model" line is left-aligned.

### Fixed

- SmolLM and SmolVLM showed Meta's logo: the logo matcher read the engine name "llama.cpp". They now show Hugging Face.
- Replies from reasoning models (Qwen3) often had no answer: chat replies were capped at 512 tokens and the local context at 2048, so the model ran out while still thinking. Chat replies may now use 1536 tokens and the on-device context is 4096 tokens.

## [1.0.47]

### Added

- Meta AI-style reasoning view (`thinking_trace.dart`): while a model thinks, a petal orb sits next to a short headline for the current step (for example "Checking the units"); new headlines slide up over the old ones, and the newest reasoning streams beside a slim rail with its last characters fading in.
- "Show thinking ›" row under answers that opens a new **Steps** sheet: one headline and its text per step, joined by a bullet line, ending with "Done", rows easing in one after another.
- Step parser that turns raw reasoning into steps (paragraphs, `**headings**`, `## headings`) and writes headlines from plain reasoning ("I should keep it short" becomes "Keeping it short").
- Tests for the parser, headline writer, live view and Steps sheet.

### Changed

- `ThinkingOrb` now has two shapes: a spinning dot ring while waiting for the first token and a petal bloom while reasoning or done, morphing between them, tinted primary to tertiary.
- Waiting for a reply shows only the orb (no "Thinking…" label); web search shows "Searching the web" with a soft shimmer.
- Model picker is now a floating liquid-glass sheet: inset card, strong blur with lifted colour, bright top rim, company logos, radio-style selection, "Loaded" marker and a pill "Get more models" button.
- The empty-chat flower is blurred into a soft bloom glow so it no longer competes with the greeting.
- Removed the block cursor at the end of streaming replies.

### Fixed

- Icons that showed as crossed boxes (menu, new chat, suggestion arrows, model sheet): the installed build predated the Lucide and SimpleIcons fonts. A fresh build includes them; no code was wrong.

## [1.0.46]

### Added

- Official company brand marks via `simple_icons` and sleek linear UI iconography via `lucide_icons_flutter`.
- Reactive `avatarSvg` persistence in `ProfileState` with dirty-state tracking so the Profile Save button is disabled until a change is made and Settings reflects saved avatars immediately on return.

### Changed

- **Chat UI (`ChatScreen`, `ChatBody`, `ChatBubble`, `chat_provider`)**: Removed `BloomBurst` and redundant empty-state device/model chips; added a subtle frosted-blur `BotanicalMatrixSplash` ambient backdrop; moved AI responses out of chat bubbles onto a clean open editorial layout with live streaming cursor, unblocked live `<think>` streaming, ~50 FPS decoupled UI token updates, source count pills, and `LucideIcons` inline actions.
- **Settings (`SettingsScreen`)**: Removed the header rectangle block in favor of a frameless horizontal avatar + name/bio/version row and soft grouped cards with circular right-arrow pills.
- **Model Store (`ModelStoreScreen`, `CompanyLogoBadge`)**: Unified verified starter/catalog models and live Hugging Face Hub GGUF models in one 2-column staggered marketplace page (with in-page category filtering, official brand logos, and `OpenContainer` full-screen product expansion; removed bottom sheets and the bottom library dock).

## [1.0.45]

### Added

- `avatar_maker` and `flutter_svg` packages for modular avatar customization and crisp company SVG logos.
- `VoiceRecordingsScreen` ("All Recordings") at `/settings/voice-cloning` with a warm ambient glow, curved loop arrow, and a "Coming Soon" voice-cloning sheet.
- `CompanyLogoBadge` providing vector SVG logos for Qwen, Gemma, Llama, Phi, Hugging Face/SmolLM, OpenAI/Whisper, DeepSeek, Mistral, and Nomic models.

### Changed

- **Voice Conversation (`VoiceModeScreen`)**: Redesigned with a top elapsed timer, 32dp rounded layered reactive gradient panel (listening cyan/violet vs. speaking magenta/violet), live captions toggle, morphing voice orb, and floating call-control pill tray.
- **Profile Customization (`ProfileScreen`)**: Integrated `AvatarMakerCustomizer` + `AvatarMakerAvatar` with backdrop palette picker, randomize button, and photo upload option.
- **Settings (`SettingsScreen`)**: Redesigned with a centered profile hero header and clean grouped cards with arrow navigation.
- **Model Store (`ModelStoreScreen`)**: Redesigned as a 2-column marketplace grid with company SVG logos, detail sheets, and a dark floating bottom library dock.
- **Chat UI (`ChatScreen`, `ChatBody`, `ChatBubble`, `ChatInput`)**: Added left history menu button, live task progress card (`_LiveTaskProgressCard`) with expandable details, refined collapsible `Thought process` header, inline assistant message actions (Copy, Speak, Report), and a direct Voice Conversation button when the composer is empty.

## [1.0.44]

### Changed

- Refined the splash screen (`BotanicalMatrixSplash`): removed the top semicircular arch and bottom plaque border/lines, replaced the small label with a large bold bespoke geometric `POCKETLLM` display wordmark, slowed the bloom and botanical wind-sway animation so the motion is clearly visible, and added a cyanotype/Klein-cobalt light-mode theme alongside the midnight dark-mode theme.

## [1.0.43]

### Changed

- Redesigned the splash screen (`BotanicalMatrixSplash`) with a full-bleed midnight obsidian backdrop, sweeping cobalt and lavender aurora beams, semicircular arch with a four-point lens flare, floating pixel sparkles, an animated 100x176 dot-matrix botanical flower cluster with opening bloom and continuous breeze/shimmer motion, and a centered ASCII-framed `POCKETLLM` plaque at the bottom.

## [1.0.42]

Reliability, tools, vision, licensing and source chips. Unreleased: built on the `feat/v1.1-blueprint` branch.

### Added

- Background model downloads on an Android worker (WorkManager): HTTPS only, at most 5 redirects, resume with HTTP Range, size, SHA-256 and GGUF header checked before install, resumed on the next launch after the app is killed.
- Crash-safe replies: a reply being written is kept on disk and offered back if the app dies; a short foreground service keeps a reply going when you switch apps.
- Structured tool calls: arguments are validated against each tool's JSON schema before anything runs. Optional Android tools (timer, alarm, maps, dialer) are off until you turn each on in Settings, Tool permissions, and every call asks for confirmation.
- Image input for GGUF vision models (SmolVLM starter with its verified projector; the projector downloads with the model).
- Home-screen "Quick ask" widget that opens a new chat, using the phone's dynamic colours.
- Skill packs: export your skills and import someone else's. Imports have size limits and arrive switched off.
- Prompt-injection hardening: text from documents, memories and web search is fenced and labelled as data, with look-alike markers (fence ends, role lines, tool-call syntax, invisible direction characters) neutralised.
- Source chips: replies that used your documents show tappable chips (file, page or section) that open the exact passage. They show what was given to the model, and say so.
- Long chats no longer overflow the model window: the oldest turns are left out of the prompt, never the system prompt or your latest message.
- Backups now keep reasoning text and source chips.
- Play build option without the self-updater (`--dart-define=STORE=play`, Gradle `-Pstore=play`).
- Software bill of materials (`docs/SBOM.cdx.json`) and dependency licence report generated by `tool/gen_sbom.py`.
- Design system: one place for icons (`AppIcons`, `AppIcon`), tokens and shared components, with a living gallery under Settings; "Animated icons" switch in Customization.
- Measured speed for one phone (`docs/DEVICE_COMPATIBILITY.md`), accessibility checks for shared components (`docs/ACCESSIBILITY.md`), storage scale tests, translation-file consistency test.

### Changed

- Removed a GPL-3.0 dependency (`flutter_m3shapes`); expressive shapes are now drawn in the app (`AppShape`), keeping the MIT licence valid.
- `docs/V1_1_PLAN.md` rewritten with honest status, decisions and what is not feasible.

## [1.0.41]

llama.cpp on-device engine, verified model library, animated icons.

### Added

- On-device GGUF inference through llama.cpp (`llamadart`). GGUF models, including files you import, now load and chat on the phone. Cactus bundles keep working through a runtime router that keeps only one model in memory at a time.
- Built-in starter model library (9 models, Qwen3, Gemma 3, Llama 3.2, Phi-4 mini, SmolLM2) with the size, SHA-256 and license pinned from the Hugging Face Hub API. Onboarding and Model Store use it, so they work without the Cactus catalog server.
- Headless verified GGUF downloader (`downloadGguf`): free-space check, network policy on every hop, exact size, SHA-256, GGUF header, resume only when the server proves range support, cancel by task ID.
- Animated icon engine ported from the open PulsoIcon data (81 icons, 35 motion recipes, reduced-motion aware, ISC license in `third_party/pulsoicon/LICENSE`). Chat composer buttons use it.
- "Report response" on assistant messages (Google Play AI-content policy). Nothing is sent automatically; the user reviews the text and chooses to share or keep it on the device.
- "Open-source licenses" page in Settings, including PulsoIcon's license.
- Reasoning ("thinking") output from llama.cpp is wrapped in think tags so it is shown as reasoning, not as part of the answer.
- Plain-language error messages for out-of-memory, damaged model, missing model and network failures.
- Foreground notification service for model downloads (`KeepAliveService`, data-sync type), so a download is not killed when you switch apps.
- Thermal guard: a notice when Android reports moderate heat during an on-device reply, and an automatic pause with an explanation at severe heat.
- Scanned PDF OCR: a PDF with no text layer is rendered page by page (Android `PdfRenderer`) and read with on-device OCR, up to 60 pages. Rendered images are deleted after each page.
- Voice conversation screen: hands-free listen, think, speak loop with barge-in (tap to interrupt) and an automatic stop after repeated silence.
- Launcher shortcuts (New chat, Models) and a Quick Settings "New chat" tile.
- Chat bubbles follow the app theme (light, dark, dynamic colour) unless you pick custom colours; redesigned empty chat with the active model and where it runs.
- Play readiness notes (`docs/PLAY_STORE_READINESS.md`), a translator guide (`docs/TRANSLATING.md`, drafted by DeepSeek through OpenCode and reviewed), privacy policy sections on AI-generated content and background notifications.
- Integration tests: `llama_smoke_test.dart` (real GGUF on a device) and `first_reply_flow_test.dart` (fresh install to an on-device answer).

### Changed

- Setup popup after onboarding is skipped when a model was just installed; its text no longer mentions Cactus or tells people to install Ollama first.
- `archive` is overridden to 4.7.x (needed by llamadart). It validates declared ZIP sizes, so a test fixture with a wrong declared size was corrected, and extraction now closes archive handles.
- Documentation updated: README, Known Limitations, `docs/V1_1_PLAN.md`.

## [1.0.40]

Quality, security and growth passes 2 and 3.

### Added

- Share to PocketLLM: send text, links, PDF, TXT, MD and CSV from other apps; review, then Summarize, Ask, or Save to knowledge base. Private inbox, size caps, no automatic fetching, copies deleted on exit.
- Model bundle validator shared by download, install, scan, load and Whisper detection; "Copy Ollama command" for GGUF repositories.
- CI secret guard (`scripts/ci/check-secrets.mjs`), `docs/SIGNING_INCIDENT.md`, `docs/SHARE_TO_POCKETLLM.md`, `docs/PHASE_3_EXECUTION_REPORT.md`.

### Fixed

- Catalog models and Whisper bundles were rejected after download because only GGUF layouts were accepted; Cactus bundles (`config.txt` + `.weights`) are now recognised, and GGUF is explained instead of failing.

### Added (earlier in this branch series)

- Onboarding: a "Get your first model" step with device-aware catalog picks,
  real download progress and cancel, and alternatives (own server, GGUF import,
  decide later).
- Chat: a model chip and picker sheet, and an overflow menu for secondary
  actions.
- Settings: Language picker (device default plus six languages; non-English
  entries flagged as not yet reviewed) and a Notes screen to read, edit, copy
  and delete notes.
- Benchmark: "Copy compatibility report" (hardware facts and speed figures, no
  prompts or outputs, nothing uploaded) and a GitHub issue form for it.
- Local API: `Host` and `Origin` enforcement, an origin allow-list setting,
  preflight handling, body and generation timeouts, `[::1]` listener.
- Web edition: connect-a-model prompt, opt-in labelled demo mode, Vitest and
  Playwright tests, build-time release snapshot.
- Release engineering: fail-closed Gradle signing, manual protected-secret
  release workflow, APK signature verification and checksum scripts.
- Tests: RAG evaluation corpus, PDF ingestion tests, Android emulator
  integration test of the real app.

### Changed

- `web_search` is a medium-risk network tool that always asks first and shows
  the destination and exact query; it is refused under Strict Offline before any
  prompt.
- Redirects are followed by the app so each hop is policy-checked and audited.
- `0.0.0.0` is no longer treated as loopback; loopback decisions are not
  persisted to the audit log.
- Plain-text sources are cited by section instead of "page 1"; Latin-1 text and
  CSV files import.
- Web edition no longer answers with scripted text unless demo mode is on.
- The PDF engine sits behind `PdfTextBackend`.

### Fixed

- Embedded API: SSE streams terminate on runtime failure; oversize bodies
  return 413; constant-time key comparison.
- Tool calls with a non-string `id` no longer crash parsing; the legacy XML
  adapter parses JSON arguments.
- Web edition: runtime Google Fonts removed, social-preview URLs, React hook
  lint errors, unsolicited localhost probe.

### Security

- Removed unused vulnerable web dependencies and upgraded `sharp`:
  `npm audit --omit=dev` 9 to 0.
- Untracked `android/key.properties.bak`; added ignore rules and a regression
  test. A keystore remains in public git history and must be retired by the
  maintainer (`docs/RELEASE_SIGNING.md`).

### Known

- Only the `arm64-v8a` APK contains the on-device model runtime.
- APKs remain debug-signed until a production key is supplied.

## [1.0.39] - 2026-10-04

### Removed

- Web edition: removed the hosted Z AI ("PocketLLM Assist") runtime, its eight
  server API routes and the `z-ai-web-dev-sdk` dependency. The web app no longer
  needs any AI backend.

### Added

- Web edition: chat titles, follow-up suggestions, prompt enhancement and memory
  extraction now run on the user's own Ollama / OpenAI-compatible model, with
  honest local fallbacks when none is connected.
- Web edition: browser-side web search (Wikipedia, or Tavily with the user's own
  key) routed through the Strict Offline-aware NetworkGateway.
- Web edition: on-device speech-to-text with Whisper (Transformers.js in a Web
  Worker, ONNX wasm self-hosted); the model downloads once, then works offline.
- Web edition: IndexedDB schema v2 migration that moves saved chats, personas
  and settings off the removed Assist runtime.

### Fixed

- Web edition: the model chosen in the chat picker, Prompt Lab, Compare and
  Benchmark is now actually sent to Ollama / OpenAI-compatible runtimes instead
  of always using the provider's configured model.
- Web edition: image attachments are now sent to OpenAI-compatible endpoints.

## [1.0.38] - 2026-08-29

### Added

- Added a reusable Material 3 prerequisite dialog for document embeddings and
  local transcription. It shows the exact catalog model, source, approximate
  size, and upstream weight license, with Download now, Choose another, Not
  now, retry, progress, and cancellation actions.
- Added automatic continuation after a required model finishes installing:
  document import resumes after embedding setup, and the selected audio file
  resumes transcription after Whisper setup.
- Added MIT licensing, a contributor guide, community code of conduct, issue
  forms, pull-request template, and Flutter verification workflow.
- Added regression coverage for partial catalog availability and for servers
  that ignore a resumed Range request and return a full HTTP 200 body.

### Changed

- Model Store search now includes IDs, capabilities, sources, and license text,
  and supports a prefilled query when opened from a prerequisite flow.
- Cactus on-device and speech catalogs now fail independently, so one healthy
  catalog remains usable when the other endpoint is temporarily unavailable.
- Known upstream license information is displayed for the two verified
  embedding entries and Whisper Tiny while still distinguishing that evidence
  from the Cactus bundle catalog metadata.
- Installed model discovery now ignores staging/quarantine folders and requires
  valid GGUF headers before a model appears ready or is handed to Cactus.
- Updated the release version to `1.0.38+38` and refreshed product, website,
  release, and contributor documentation.

### Fixed

- Fixed the red, post-action “model not installed” dead end in Knowledge Base
  and Audio Workspace with guided setup and resumable original actions.
- Fixed resume corruption when a server advertises byte ranges but answers a
  resumed request with HTTP 200; PocketLLM now discards the appended body and
  restarts once from byte zero.
- Fixed catalog ZIP installation accepting any file with a `.gguf` suffix;
  every discovered GGUF must now contain the real `GGUF` magic header before
  the staging directory is published atomically.
- Fixed a broken managed-model folder being deleted immediately; it is moved to
  a hidden quarantine folder before a clean installation is attempted.
- Fixed the website treating GitHub's production-only `releases/latest` result
  as the newest engineering release.
- Fixed the new Linux CI job using a page-transition class that moved libraries
  across Flutter stable releases; the shared transition map now analyzes on
  both the release toolchain and current GitHub runner toolchain.

### Known limitations

- The pinned Cactus Flutter 1.3 repository is archived. The live catalog and
  three required bundle routes were reachable during v1.0.38 verification, but
  upstream availability can change.
- Full embedding and Whisper bundles are hundreds of megabytes; automated tests
  use deterministic transport fixtures rather than downloading those complete
  third-party weights.
- Production signing and physical-device inference/audio verification still
  require project hardware and the existing private signing identity.

## [1.0.37] - 2026-08-26

### Added

- Added a first-run Knowledge Base setup with real Keyword, Semantic, and Hybrid retrieval modes, compatible embedding-model selection, resource checks, and persistent configuration.
- Added durable Hive-backed task records shared by document indexing, model downloads, and audio transcription, including truthful progress, actionable failures, restart interruption recovery, cancellation, and safe retry metadata.
- Added staged document indexing with page/chunk progress, atomic commit, document details, real score diagnostics, and stable citations without exposing partial indexes.
- Added the Audio Workspace Record and Upload flows with microphone permission handling, pause/resume/stop/cancel, timer, measured amplitude, WAV save, playback, rename, language selection, and persistent transcription jobs.
- Added a central Model Store with live policy-gated Cactus and Whisper catalogs, live Hugging Face GGUF discovery, capability/runtime filters, details, installed-state detection, local Browse Files import, and durable bundle downloads.
- Added safe catalog-bundle extraction with path traversal rejection, private staging directories, GGUF validation, atomic folder commit, cancellation, and byte-range resumption only when the server supplies range support and a validator.
- Added persistent per-conversation system prompt identity alongside prompt content, including automatic exact-content migration for existing chats.

### Changed

- Made Keyword retrieval the no-download default; Semantic and Hybrid modes fail closed until the selected local embedding model is installed.
- Reorganized Settings around Model Store, Providers & Ollama, Knowledge Base, Audio Workspace, Privacy & Network, and System destinations.
- Changed Ollama model discovery to show an explicit checking/connected/disconnected state and verify reachability before requesting a model list.
- Simplified the Privacy & Network endpoint presentation, made its destination label responsive, and clearly separated the network audit from general Activity History.
- Updated the release version to `1.0.37+37` and added foreground microphone permissions for Android and iOS.

### Fixed

- Fixed the Knowledge Base flow that previously opened a picker before revealing its missing embedding-model requirement.
- Fixed system prompt selection being lost when reopening, restarting, or switching chat conversations; selecting None now also clears the prompt correctly.
- Fixed model download state being bound only to a dialog and deleted on every interruption; supported partial downloads can now resume from verified server state.
- Fixed the audio workspace exposing only file upload and an English-forced backend prompt; recording and explicit persisted language choices now reach the real local transcription call.
- Fixed compact endpoint status layout overflow by using flexible theme-token layout.

### Known limitations

- Cactus Flutter 1.3 returns whole-text Whisper output and does not expose verified segment timing, so v1.0.37 does not create SRT cues or pretend to know speaker/timestamp boundaries.
- Recording is foreground-only. Android emulators do not provide trustworthy microphone validation; physical-device microphone quality remains device dependent.
- Catalog responses do not include complete upstream model license metadata. The Model Store discloses this and requires users to review upstream terms before redistribution.
- Production-signed Android upgrade publication still requires the project's existing private signing identity.

## [1.0.36] - 2026-08-25

### Added

- One `GenerationPipeline` for Chat, Prompt Enhancer, Prompt Lab, model comparison, and the embedded API, including context, memory, document retrieval, tools, cancellation, metrics, and bounded continuation.
- Persistent structured memories with sensitivity filtering, duplicate/contradiction handling, query retrieval, inspector controls, and restart coverage.
- Structure-aware PDF/TXT/Markdown/CSV ingestion, persistent numeric vectors, Okapi BM25, cosine fusion, MMR, and stable page citations.
- Structured `ModelManifest` records, Hugging Face LFS size/SHA evidence, storage/GGUF validation, resumable downloads, and secure generic OpenAI-compatible providers.
- Real Android ML Kit OCR, Android RAM/storage/ABI/core/battery/thermal telemetry, and actual selected-file Cactus Whisper transcription.
- Authenticated `.pllm` schema 3 backups using PBKDF2-HMAC-SHA256 and AES-256-GCM with storage/document rollback.
- Confirmation-gated clipboard, persistent note, notification reminder, email-draft, and HTTP(S) browser tools.
- In-app authenticated OpenAI server controls and real models, chat, SSE, embeddings, rate/concurrency limits, cancellation, and request logs.
- Application-owned network gateway and auditable policy decisions for model, search, skill, update, font, remote inference, and external navigation.
- Android integration coverage for local pipeline persistence, calculator continuation, memory restart/Strict Offline, generated PDF RAG/citation, encrypted restore, and real OCR.

### Changed

- Unified XML-first and typed tool systems around canonical JSON, strict schemas, multiple calls, structured errors, risk scopes, confirmation, timeouts, and a five-round agent limit; XML remains only as a legacy adapter.
- Reserved requested response tokens during context fitting, added local rolling summaries, and reject a newest message that cannot fit safely.
- Changed image attachment, model capability, compatibility, benchmark, speed, and accelerator labels to require manifest/runtime evidence or display unknown/estimated states.
- Replaced the test-only formula-based model scorer with an installed-model compatibility card using measured RAM/thermal state, file-size lower bounds, explicit backend status, and prior exact-device load evidence.
- Changed Cactus use to installed local files only; telemetry, public discovery, and unmanaged Whisper/model download paths are disabled.
- Migrated the Tavily key from plaintext Hive settings to platform secure storage.
- Updated OTA behavior to distinguish manual checks from automatic opt-in and require a paired published SHA-256 before direct APK installation.
- Rewrote README, release notes, audit, decisions, competitor research, limitations, and verification records around measured scope.
- Replaced stale Android/Termux Ollama build instructions and hardcoded model recommendations with current official platform guidance, endpoint discovery, and explicit experimental boundaries.
- Updated the website, in-app privacy text, security policy, onboarding, model help, and community-submission drafts to remove absolute privacy/offline, licensing, ads, analytics, and compatibility claims contradicted by the product.

### Fixed

- Replaced fixed invoice OCR, canned meeting transcripts, simulated embedding/BM25, fixed hardware, echo API responses, and checksum-only backup security with real runtime paths.
- Applied saved Ollama endpoints, policy-gated non-loopback use before I/O, official embedding/chat APIs, pull progress, and final token metrics.
- Fixed prompt-enhancer model clearing and routed local/Ollama/remote enhancement through the shared pipeline without hidden-reasoning instructions.
- Fixed document deletion/index persistence, backup corruption/wrong-password handling, atomic rollback, and page-aware citation retrieval.
- Fixed chat stop behavior, tool event rendering, update preference duplication, theme-token violations, and misleading audio/model/server/settings copy.
- Fixed documentation, legal, chat, skill, update, and release-page HTTP(S) links that could previously launch outside the central Strict Offline decision and network audit.
- Fixed the compact chat composer at 360dp and large text by grouping secondary actions, bounding message height, and keeping the send control and disclaimer visible.
- Fixed compact onboarding privacy controls by using adaptive spacing and a scrollable content region above the navigation footer.

### Security

- Stores Tavily, remote-provider, and embedded-server credentials in platform secure storage and does not include plaintext secrets in normal settings exports.
- Enforces Strict Offline before all non-loopback application-owned transports and external browser launches while retaining audited loopback access.
- Adds regression coverage that rejects direct browser-launch calls outside the policy service; the only separate launcher is a confirmed `mailto:` composer handoff.
- Hardened the Android manifest by removing inherited legacy external-storage access, privileged `INSTALL_PACKAGES`, and the stale exported installer receiver; user-consent `REQUEST_INSTALL_PACKAGES` remains for verified OTA handoff.
- Requires one-shot user confirmation before every supported side-effect tool and denies those tools in headless requests without a confirmer.

### Removed

- Removed inert `MobileActionService`, canned offline knowledge, duplicate typed-tool service, fake document workspace, hardcoded model catalog/benchmark data, filename-based family/capability inference, automatic task router, and model-profile registry.
- Removed unsupported audio timestamp/diarization/summary/task claims and Whisper first-use download messaging.

### Known limitations

- OCR is Android-only in this release.
- Scanned-PDF OCR, native Qwen/LFM tool templates, and trusted-host/CORS server controls are not enabled.
- Physical-device model/Whisper/reminder performance and production-signed upgrade preservation remain unverified.
- Cactus Flutter 1.3 was archived upstream in July 2026 and remains a maintenance risk.

## [1.0.35] - 2026-08-04

### Added
- **Typed Tool-Calling Engine & JSON Schema Validation**: Structured tool execution parser (`TypedToolCallingService`) validating JSON payloads `{"tool": "...", "arguments": {...}}` with JSON schema enforcement, execution timeouts, parameter rejection, and execution history tracking.
- **Skill Permission Manifest & Inspector**: Granular permission declaration system (`SkillPermissionManifest`) parsing SKILL.md YAML frontmatter permissions (`network`, `filesystem`, `device`, `risk`) with pre-installation risk warnings.
- **Agentic Mobile Action Engine**: Native device action scheduler (`MobileActionService`) supporting `scheduleReminder`, `createNote`, `draftEmail`, and `copyToClipboard` with user confirmation prompts.
- **Offline Audio Transcription Workspace**: Added the first audio-workspace prototype. The v1.0.36 audit later found that its timestamp, summary, and task outputs were canned rather than runtime-derived; those claims and outputs are removed in v1.0.36.
- **Prompt Lab & Parameter Benchmarking Workspace**: Engineering environment (`PromptLabScreen`) for system prompt editing, dynamic variable replacements `{{variable}}`, sampling parameter sliders (Temperature, Top P, Top K, Repeat Penalty), and side-by-side prompt benchmarks.
- **Embedded OpenAI-Compatible Local Server**: Local HTTP server (`OpenAiServerService`) exposing `/v1/chat/completions`, `/v1/models`, and `/v1/embeddings` bound to `localhost` with bearer token security and live request audit logs.
- **Encrypted Local Backup & Data Migration**: Archive export and restore service (`BackupMigrationService`) generating password-protected `.pllm` JSON archives containing chats, settings, personas, skills, and memories with SHA-256 integrity verification.

## [1.0.34] - 2026-08-03

### Added
- **Local Long-Term Memory & Sensitivity Shield**: Structured user memory service (`LocalMemoryService`) extracting durable facts across 7 categories (*Personal Facts, Preferences, Projects, People, Goals, Writing Style, Reusable Instructions*) with automatic suppression of password, credit card, and API key data.
- **Local Memory Inspector**: Dedicated control panel (`MemoryInspectorScreen`) allowing users to view, search, edit, delete, pin, toggle, or manually create long-term memories.
- **Hybrid Retrieval Engine & MMR**: Dense vector + BM25 hybrid search engine (`HybridRetrievalService`) with Maximum Marginal Relevance (MMR) deduplication preventing repetitive memory/context injection.
- **Document Workspace & Semantic Chunker**: RAG document workspace (`DocumentWorkspaceService`) preserving page numbers, heading hierarchies, code blocks, and formatting inline page citations `[DocName.pdf, Page X]`.
- **Offline Local OCR & Document Vision**: On-device text extraction service (`LocalOcrService`) for scanned PDFs, screenshots, whiteboards, forms, and receipts without external APIs.

## [1.0.33] - 2026-08-03

### Added
- **Device-Aware Model Recommendation Engine**: Hardware profiler (`DeviceSpecService`) measuring available RAM, CPU cores, GPU/NPU availability, and storage. Scores model fit using a multi-factor compatibility formula and displays badges (`Recommended`, `Can run`, `Risk of crash`, `Too large for this device`).
- **Task-Based Model Router**: Smart router (`TaskRouterService`) mapping task categories (`Fast Chat`, `Best Reasoning`, `Coding`, `Document Analysis`, `Creative Writing`, `Vision`, `Low Battery`, `Long Context`) to optimal installed local models with manual override options.
- **Model Sampling Profile Registry**: Architectural registry (`ModelProfileRegistry`) providing pre-tuned sampling defaults, chat templates, BOS/EOS tokens, thinking tags (`<think>`), and stop sequences per model family.
- **Context-Budget Manager & Summarizer**: Dynamic context budget manager (`ContextBudgetManager`) allocating token budgets (System: 10%, Recent chat: 40%, Memory: 15%, Document RAG: 25%, Response reservation: 10%) with automatic local conversation summarization on context boundaries.
- **Side-by-Side A/B Model Comparison**: Interactive benchmark screen (`ModelComparisonScreen`) running side-by-side prompt execution to measure Time to First Token (TTFT), generation speed (tokens/sec), peak RAM, and winner selection.
- **Chat Tree Branching & Swiping**: Branching manager (`ChatBranchService`) enabling message editing, conversation branching, and multi-version response swiping.

## [1.0.32] - 2026-08-03

### Added
- **Privacy & Network Transparency Centre**: Introduced a dedicated Privacy & Network control screen (`PrivacyNetworkScreen`) featuring real-time local inference status, endpoint transparency badges, remote endpoint confirmation prompts, and granular consent toggles for automatic update checks, online model browsing, Tavily web search, and GitHub skill installations.
- **Application-Level Strict Offline Mode**: Implemented `NetworkPolicyService` with application-level interception that blocks all non-loopback network calls when Strict Offline Mode is enabled.
- **External Connection Audit Log**: Interactive session audit log recording every outbound request domain, purpose, trigger, information sent, and authorization status.
- **Machine-Readable Network Policy**: Published `assets/network_policy.json` specifying automatic and user-triggered connection rules.
- **CI Tracker & Analytics Regression Suite**: Added `test/regressions/no_ads_or_analytics_test.dart` to automatically block ad SDK or analytics telemetry packages across source files, pubspec, Gradle, ProGuard, and Android XML manifests.
- **Local Font Enforcement**: Disabled runtime font network downloads (`allowRuntimeFetching = false`) to guarantee fonts rely strictly on bundled local assets.

### Changed
- **Privacy Claims & Positioning**: Rewrote privacy documentation to remove unachievable absolute offline claims and accurately describe local-first inference, local storage boundaries, and explicit user controls.
- **Purged AdMob Remnants**: Completely removed legacy AdMob `APPLICATION_ID` manifest placeholders, Gradle properties, and ProGuard rules.
- **Privacy-First Defaults**: Disabled automatic GitHub update checks by default.

## [1.0.31] - 2026-08-02

### Added
- **Release & Promotion Blueprint**: Prepared marketing launch assets, human copywriting guide, GitHub pull request targets, and platform submission strategies.
- **Enhanced Documentation**: Updated `README.md` to highlight Tavily live web search, inline markdown citations, speed profiler, and version 1.0.31 release features.

## [1.0.30] - 2026-07-04

### Added
- **Model Loading Status Indicator**: Introduced a dynamic loading message (*Loading model, please wait...*) in the chat bubble during offline local model initialization, providing clear visual feedback when a model is being loaded into memory.

## [1.0.29] - 2026-07-04

### Added
- **Dynamic Model Selection for Benchmark**: Replaced the static, non-interactive "Active Model" header card on the Inference Benchmark screen with a fully interactive model selector dropdown. Users can now choose any local GGUF model or connected Ollama instance to test against.

### Changed
- **Fixed Empty State Overflow**: Removed the height-constrained `SizedBox` wrapping the benchmark history's `M3EmptyState` widget, preventing a RenderFlex vertical layout crash when the device height is restricted.

## [1.0.28] - 2026-07-04

### Changed
- **Bypassed Connection Prompts for Local Models**: Completely bypassed the "Ollama Not Connected" check popup and SnackBar alert when a local downloaded model is selected, allowing full offline messaging and offline prompt enhancement.
- **Fixed App Bar Dropdown Overflows**: Wrapped the dropdown title selector in a `ConstrainedBox` capped at 180px and set `isExpanded: true` on `DropdownButton` to automatically truncate long model names with an ellipsis, preventing RenderFlex horizontal layout crashes.

## [1.0.27] - 2026-07-04

### Added
- **Unified Chat Model Selector**: Created a single unified dropdown menu in the chat app bar that displays both local downloaded GGUF models and active Ollama servers. Features clear visual icons (`📁` for local, `☁️` for cloud/remote) and highlights if a model is currently loaded in RAM.
- **On-demand RAM Auto-loading**: Selecting a local downloaded model from the chat dropdown automatically triggers background memory mapping and RAM preparation context during generation, removing the need to manually load models via the catalog before chatting.

### Changed
- **Dio Custom GGUF Downloader**: Replaced `background_downloader` package dependencies with a standard `Dio`-based stream downloader inside `ModelDownloadService`, delivering accurate download speeds, progress percentages, and time-remaining calculations.
- **Disabled Cancel Button for Catalog Downloads**: Greyed-out/disabled the download "Cancel" button for Cactus catalog models, as the SDK doesn't natively support download cancellation, leaving it active only for custom GGUFs.

### Removed
- **Removed background_downloader dependency**: Cleaned up and removed the `background_downloader` package and all its associated vestigial listener, tracking, and startup cleanup code from the notifier systems.

## [1.0.26] - 2026-07-04

### Added
- **Dynamic Cactus AI Engine**: Replaced the fake FFI service and mock completion loop with a genuine Cactus SDK integration (`CactusLM`), enabling true on-device LLM inference.
- **Dynamic Model Discovery**: Integrated dynamic model catalog queries directly from the Cactus edge API (`Supabase.fetchModels`), automatically aligning names, capabilities, and file sizes with supported device slugs.

### Changed
- **Unified Local Storage**: Re-routed local model directories to target the documents `models/` sandbox folder, aligning custom imports and downloaded zip packages under a single unified path.
- **Robust Download Pipeline**: Migrated the download manager to Cactus native downloads, adding an automated watchdog timer to recover from stuck states and clear stalled download flags after 45 seconds of silence.
- **Accurate Model Performance Metrics**: Switched the catalog inference test dialog to execute live on-device Cactus generation, returning genuine prompt latency (time-to-first-token) and tokens-per-second values.

### Removed
- **Fake FFI simulator and Native Build Chains**: Removed the canned-response simulation FFI code, the unused `android/app/CMakeLists.txt` build configuration, and the native iOS `pocketllm_lite.podspec` helper.

## [1.0.25] - 2026-05-25

### Added
- **Interactive Model Catalog Dashboard**: Wrapped model catalog list items in inkwell tap handlers to launch an expressive Material 3 details sheet displaying family, provider, file size, key capabilities, and standardized benchmarks.
- **Reactive Background Downloader Pipeline**: Refactored download tasks to execute as non-blocking `FileDownloader().enqueue(...)` background threads, and monitored status/progress dynamically using a reactive global stream.
- **System Notification Tray Progress**: Enabled dynamic native system notifications with active progress indicators during model downloads and completion alerts when the task finishes.
- **Method Channel Resiliency**: Added generic catch blocks to eliminate `MissingPluginException` errors, providing smooth, robust, fail-open fallback storage limits across all systems.

## [1.0.24] - 2026-05-25

### Added
- **Android APK Installer Permission Guard**: Explicitly checks and requests `REQUEST_INSTALL_PACKAGES` permission at runtime before starting in-app updates, with direct settings redirection (`openAppSettings()`) on refusal to avoid unknown-source blockages.
- **Premium Waveform Loader**: Built a state-of-the-art vertical pill-based loader utilizing staggered mathematical sine wave phase shift functions to create a fluid, beautiful glowing soundwave effect.
- **M3 Expressive Progress HUD**: Transformed the OTA download dashboard to lock and focus, featuring high-fidelity typography, monospace percentage indicators, and a physics-based, glowing gradient progress bar with custom shadows.

## [1.0.23] - 2026-05-25

### Added
- **Native Storage Platform Channels**: Integrated Kotlin `StatFs` and Swift capacity resource value APIs to query actual free storage space on device files directory, completely resolving `MissingPluginException`.
- **Settings Screen Re-Architecting**: Grouped 20+ fine-grained configuration widgets into 6 beautifully styled logical sub-page dashboards (Prompts/Templates, Models/Inference, Knowledge/Search, Chats/Data, Appearance/Themes, System/Diagnostics), making the main dashboard clean and clutter-free.
- **M3 Expressive Navigation List**: Placed categories inside a clean, modern vertical list layout without unnecessary cards, maximizing responsive whitespace and touch targets.

## [1.0.22] - 2026-05-24

### Added
- **Native llama.cpp Build Chains**: Configured `CMakeLists.txt` for Android NDK and a robust Metal-enabled CocoaPods `pocketllm_lite.podspec` for accelerated iOS execution.
- **Atomic Dio Storage System**: Built a modular, chunked downloader inside `ModelStorageService` that writes to a temporary file before atomically renaming to prevent file corruption.
- **Custom GGUF File Importers**: Native-scoped document selector picker and a custom magic byte-level verification check validating selected models before sandboxed import.
- **Local RAM Loader HUD**: Modern Material 3 model catalog screen to browse default models (Llama 3.2 1B/3B, Gemma 2, Qwen 2.5, Phi 3.5), view storage, and load/unload models on-demand.
- **WidgetsBindingObserver Protection**: Active system-wide memory warning listeners that automatically purge loaded models to protect mobile OS processes from low-memory crashes.

## [1.0.21] - 2026-05-24

### Added
- **Tavily Web Search Integration**: Built a robust native HTTP-based `web_search` tool calling handler inside `ToolCallingService` to query Tavily API for live internet references.
- **Web Search Toolbar Toggle**: Embedded a sleek browser globe toggle button (`Icons.language_rounded`) in the chat input bar.
- **Tavily API Key Verification**: Added a modern dialog prompting the user to configure their Tavily API key in the settings before using the web search feature.
- **Premium Shimmering Indicator**: Integrated a premium shimmering `🔍 Searching the web...` message bubble during live Tavily searches.
- **Inline Markdown Citations**: Conditioned local LLM prompts to cite search references using standard clickable Markdown links.

### Changed
- **Branding Update**: Replaced all existing logo assets with the new updated PocketLLM Lite design (`assets/logo.png`, website logos, and centered README header logo).
- **GitHub Actions Removal**: Completely removed the `.github/` folder and release workflows since builds and releases are handled locally, ensuring zero overhead in CI pipelines.

## [1.0.20] - 2026-05-24

### Added
- **Agent Skills (SKILL.md) System**: Comprehensive support to manage and execute custom AI skills following standard frontmatter & markdown formats.
- **GitHub URL Skill Installer**: Native capability to download, parse, preview, and install skills directly from any GitHub or raw SKILL.md URL.
- **Manual Skill CRUD**: Beautiful modal form interfaces to create, read, edit, enable/disable, and delete custom skills locally.
- **Smart Chat Input Autocomplete**: Real-time popups with horizontal Material 3 recommendation cards of matched skills as the user types `/`.
- **In-Input Highlight & Navigation**: Automatically highlights `/skill_id` in bold blue inside the text input field, and redirects the user to the skill details screen if tapped.
- **Inter-Bubble Clickable Badges**: Preprocesses message content for skill commands, rendering them as interactive clickable badges in both user and assistant conversation bubbles.
- **Dynamic Turn-Based LLM Conditioning**: Scans user query messages, fetches matching active skill instructions, and appends them to the system instructions dynamically before executing inference.

## [1.0.19] - 2026-05-18

### Fixed
- **Local LLM Model Load Timeout**: Increased the HTTP apiConnectionTimeout to 120 seconds and apiGenerationTimeout to 180 seconds in AppConstants. This prevents the client-side socket from aborting requests early when local LLMs (like Gemma or Llama) take more than 10 seconds to spin up, allocate layers, and offload to CUDA/CPU.

## [1.0.18] - 2026-05-18

### Fixed
- **CI/CD SDK animations Compatibility**: Downgraded the `animations` package version to `^2.0.11`. This avoids the newer `animations 2.2.0` package which strictly requires a Dart SDK of `^3.9.0` (causing build failure on the runner's Dart SDK 3.6.0 environment).

## [1.0.17] - 2026-05-18

### Fixed
- **CI/CD Build System Dependency Compatibility**: Broadened the `intl` package version constraint to `">=0.19.0 <0.21.0"`. This resolves a version solver conflict in the GitHub Actions runner where the runner's Flutter SDK has `flutter_localizations` pinned to `intl 0.19.0`, while keeping support for `intl 0.20.2` in local development environment.

## [1.0.16] - 2026-05-18

### Added
- **Immediate Generation Loading Indicator**: Configured the chat timeline to render the assistant's typing indicator bubble (pulsing three bouncing dots animation) immediately from the moment the prompt is sent, rather than waiting for the first token stream to arrive. This provides seamless offline visual feedback to the user during local model loading and context processing.

### Changed
- **Clean Model Dropdown UI**: Removed the `smart_toy` robot icon inside the top app bar's model dropdown button and popups, displaying a clean, minimal text representation showing only the name of the active local LLM model.

## [1.0.15] - 2026-05-18

### Changed
- **Gemini-Style Personalized Empty State**: Refactored the empty chat screen to use a personalized "Hi [Name], what's on your mind?" header, which dynamically adjusts to the user's name set in Profile settings, or falls back to "Hi, what's on your mind?".
- **Premium Suggestion Cards**: Replaced old wrap-style suggestion chips with a clean vertical list of high-fidelity rounded card containers with modern sparkle search icons, matching the sleek Gemini-inspired design mockup.

## [1.0.14] - 2026-05-18

### Changed
- **SST Dictation & Waveform Relocation**: Relocated the dynamic voice input waveform animation next to the microphone icon in the bottom toolbar row. This keeps the primary message TextField always visible during Speech-to-Text, allowing real-time transcription/dictation to be visible in the main chat input field as the user speaks.

## [1.0.13] - 2026-05-18

### Changed
- **Premium Capsule Chat Input**: Completely refactored the chat input to a floating rounded capsule container (`BorderRadius.circular(28)`) with minimalist outline action buttons, a sleek contrast 40x40 circular send button (`Icons.send_rounded`), and a center-aligned interactive disclaimer block (`This is A.I. and not a real person...`) as shown in the design mockup.
- **Embedded Persona Quick-Picker**: Added a dynamic, clickable persona indicator displaying the active emoji avatar that opens a custom modal bottom sheet selection panel for instant active persona swaps.

## [1.0.12] - 2026-05-18

### Added
- **Dynamic Persona System**: Premium architecture to create, edit, and use AI personas with distinct custom emoji avatars, system instructions, temperature overrides, and default model associations.
- **Horizontal Persona Picker HUD**: Implemented an elegant scrollable selector HUD at the top of empty chat states for lightning-fast persona switches with haptic selections.
- **Native Tool/Function Calling System**: Built a robust native `ToolCallingService` allowing local models to query local math calculators, search system/time info, and browse simulated mock offline knowledge databases.
- **Adaptive Tool UI Cards**: Beautiful custom Material 3 cards rendered within the chat list to visualize tool calls and returning response data dynamically.
- **Multi-Model Thinking Accordion Parsing**: Integrated a universal thinking token parser capable of handling `<think>`, `<thought>`, `<thinking>`, `[thought]` blocks, and custom CoT headers across any open-source model (DeepSeek, Gemma, Kimi, etc.).

## [1.0.11] - 2026-05-18

### Added
- **Ad-Free Privacy Focus**: Aggressively purged all legacy Google Mobile Ads monetization SDK dependencies, rewarded triggers, and banner constraints for a pure privacy-first offline experience.
- **DeepSeek R1 thinking parsing & UI rendering**: Added direct stream parsing for <think> tags and a beautifully designed collapsible reasoning bubble with live-pulsing state transitions.
- **Knowledge Base RAG Toggle**: Integrated a document augmentation toggle inside the Chat Settings dialog to query local vector stores.
- **Interactive Performance Benchmarker**: Built a beautiful M3 screen to profile, graph, and compare generation speeds (tokens/sec) and Time to First Token (TTFT) latency.
- **Offline Text-to-Speech (TTS)**: Added a "Speak/Stop" action chip to any message bubble to read AI responses aloud.
- **Speech-to-Text (STT) Voice Input**: Integrated voice typing directly into the Chat Input bar with a premium pulsing mic feedback loop.

## [1.0.10] - 2026-02-18

### Added
- **System Prompt Management**: Dedicated screen to create, save, and select different system prompts.
- **Usage Statistics Dashboard**: Visual breakdown of token usage and model activity.
- **Advanced Appearance Settings**: 
  - Live preview for chat bubble customization.
  - Granular control over font sizes and border radius.
  - New preset themes.

### Changed
- **Material 3 Expressive Redesign**: Refactored entire application to strictly follow Material 3 design principles.
- **M3 Elements**: Replaced all legacy `AppBar`s with the new `M3AppBar` component for consistent headers.
- **Theming**: Replaced hardcoded colors in dialogs, menus, and widgets with dynamic theme-aware colors (`ColorScheme`).
- **Standardization**: Unified styling across all Settings sub-pages, Tag Management, and Profile screens.
- **Build System**: Improved Android release build configuration (robust keystore handling).

### Fixed
- **Code Quality**: Fixed various lint issues including unused imports and async context usage.

## [1.0.9] - 2026-01-20

### Added
- **In-App Updates**: Users can now update the app directly from GitHub releases without leaving the app
- **Auto-Update Check**: App automatically checks for updates on launch (can be disabled in Settings > Updates)
- **Manual Update Check**: Added "Check for Updates Now" option in Settings
- **Update Dialog**: Beautiful Material 3 update dialog showing changelog and download progress
- **Version Skip**: Users can skip a specific version if they don't want to update
- **GitHub Releases Page**: Direct link to view all releases in Settings

### Changed
- Improved ad loading with better retry logic and refresh controls
- Updated banner ad size configuration for better reliability
- Enhanced ad service error handling and test device configuration
- Fixed typo in Flutter build command in README

### CI/CD
- Added GitHub Actions workflow for automatic bi-weekly releases
- Workflow runs on 1st and 15th of every month
- Supports manual trigger with version type selection (major/minor/patch)
- Automatic changelog generation from git commits
- APK automatically signed and uploaded to GitHub Releases

### Security
- Added REQUEST_INSTALL_PACKAGES permission for APK installation
- Implemented FileProvider for secure file sharing during updates

## [1.0.2] - 2026-01-15

### Added
- Initial public release
- Offline AI chat using Ollama via Termux
- Vision-capable chat support (Llama 3.2 Vision, Llava)
- Premium customization options
  - Live preview for theme customization
  - Adjustable chat bubble colors and radius
  - Dynamic chat history management
- 15+ system prompt presets
- Interactive UI with haptic feedback
- Full Markdown support for code blocks, tables, and links
- Secure local storage using Hive database

### Features
- Real-time streaming responses from Ollama models
- Multimodal inputs (text and images)
- Prompt Enhancer with AI-powered improvements
- Token-based usage system
- AdMob integration (banner and rewarded ads)
- Theme switching (light/dark/system)

---

## Download

You can download the latest APK from [GitHub Releases](https://github.com/PocketLLM/pocketllm-lite/releases).

## In-App Updates

Starting from v1.0.9, the app supports in-app updates:

1. When you open the app, it will check for new versions automatically
2. If an update is available, you'll see a dialog with release notes
3. Tap "Download & Install" to update directly in the app
4. You may need to enable "Install from unknown sources" for your device

To disable automatic update checks, go to **Settings > Updates** and toggle off "Auto-check for Updates".
