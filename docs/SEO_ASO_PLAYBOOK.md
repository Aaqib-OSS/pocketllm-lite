# Blorple SEO & ASO Playbook

> Verified against `blorpleapp/blorple` (`v1.0.66`, `app.blorple.android`, Android 7.0+ / API 24, MIT licence), [`docs/DEVICE_COMPATIBILITY.md`](DEVICE_COMPATIBILITY.md), [`docs/REPRODUCIBLE_BUILDS.md`](REPRODUCIBLE_BUILDS.md), and live HTTP / SERP checks on **2026-12-06**.

## 1. Redirect & Brand Consolidation Plan

| Old URL | New Canonical URL | Live Status (2026-12-06) | Action |
| --- | --- | --- | --- |
| `https://github.com/PocketLLM/pocketllm-lite` | `https://github.com/blorpleapp/blorple` | `301` → `blorpleapp/blorple` | Done (GitHub auto-redirect). Do **not** recreate `PocketLLM` org or `pocketllm-lite` repo. |
| `https://github.com/blorpleapp/PocketLLM` | `https://github.com/blorpleapp/blorple` | `200` (homepage `pocketllm-ai.vercel.app`) | Add prominent top-of-README redirect notice to `blorpleapp/blorple` and `https://www.blorple.app`. |
| `https://pocketllm.github.io/pocketllm-lite/` | `https://www.blorple.app/` | `404` | Update all external backlinks (DEV, Medium, directories) to `https://www.blorple.app/`. |
| `https://pocketllm-lite.vercel.app/:path*` | `https://www.blorple.app/:path*` | `308` permanent redirect | Done in `webapp/next.config.ts`. Keep Vercel alias permanently. |
| `https://blorple.app/:path*` | `https://www.blorple.app/:path*` | `308` permanent redirect | Done. Canonical `www` enforced. |
| `/compare/pocketllm-vs-:slug` & `/compare/pocketllm-lite-vs-*` | `/compare/blorple-vs-:slug` | `308` permanent redirect | Done in `webapp/next.config.ts`. |

## 2. Canonical Naming Discipline

- **Wordmark / domain:** `blorple` / `www.blorple.app`
- **Homepage `<title>`, GitHub README H1, Play Store intro, directories, press:** `Blorple: Offline AI Chat for Android (formerly PocketLLM Lite)` or `Blorple (formerly PocketLLM Lite)`
- **Inner page titles:** `Topic · Blorple` (single `Blorple` occurrence per `<title>`, enforced by `webapp/e2e/site.spec.ts`)
- **Sunset rule:** Drop `(formerly PocketLLM Lite)` from homepage `<title>` once `blorple.app` ranks #1–3 for `"Blorple"` for 30 consecutive days; keep `alternateName: "PocketLLM Lite"` permanently in JSON-LD.

## 3. Google Play Store ASO Pack

Fastlane metadata for IzzyOnDroid/F-Droid & Play Store lives in [`fastlane/metadata/android/en-US/`](../fastlane/metadata/android/en-US/).

- **Google Play Store App Title (25 / 30 chars):** `Offline AI Chat — Blorple` *(alternative: `Offline AI Chat: Blorple`, 24 chars)*
- **Short Description (77 / 80 chars):** `Private offline AI chat & GGUF/LiteRT local LLM app. No account, open source.`
- **Full Description:** See [`fastlane/metadata/android/en-US/full_description.txt`](../fastlane/metadata/android/en-US/full_description.txt)
- **Screenshot Captions (`fastlane/metadata/android/en-US/images/phoneScreenshots/1.png`–`8.png`):**
  1. `Offline AI chat on your phone — no internet, no account` (`v1-0-65-chat.png`)
  2. `Run GGUF, LiteRT-LM, or connect Ollama & LM Studio` (`v1-0-58-model-setup-sheet.png`)
  3. `SHA-256-verified starter models + Hugging Face GGUF search` (`v1-0-65-model-store.png`)
  4. `Watch reasoning models think, then fold into clean answers` (`v1-0-61-thinking-then-answer.png`)
  5. `Live RAM & context monitor with Q8_0 KV cache control` (`v1-0-65-context.png`)
  6. `20+ local tools & MCP servers — every action asks first` (`v1-0-59-connectors-tools.png`)
  7. `59-language offline text & camera translator` (`v1-0-66-translator.png`)
  8. `Local Termux coding agent with tap-to-approve commands` (`v1-0-66-code-approval.png`)
- **Feature Graphic (1024 × 500 px):** `#FAFAFA` warm-paper background, `blorple` wordmark + icon left, headline `Offline AI Chat for Android`, subhead `GGUF · LiteRT-LM · Ollama · No Account · MIT Open Source`, two angled Pixel 10 frames right.

## 4. Shipped Landing Pages (Clusters 1–6)

1. **Offline AI chat:** `/use-cases/offline-ai-chat-android`
2. **Local LLM how-to (RAM tiers + Pixel 10 benchmarks):** `/use-cases/run-local-llm-on-android`
3. **GGUF / models:** `/blog/run-gguf-models-on-android` + `README.md`
4. **Ollama / server connect:** `/use-cases/ollama-android-client` (+ `/blog/ollama-on-android-termux`, `/blog/use-pc-ollama-lm-studio-from-android`, `/blog/local-openai-api-android`)
5. **Privacy / no account:** `/use-cases/private-ai-chat-no-account`
6. **Local ChatGPT alternative:** `/compare/local-chatgpt-alternative-android`

## 5. Off-Page Backlink Targets (10 White-Hat Actions)

1. Update existing DEV.to posts (`dev.to/prashant_choudhary_98e226`) with `"Blorple"` anchors + `canonical_url` → `https://www.blorple.app/...`.
2. Cross-post GGUF & ChatGPT-alternative guides on Hashnode (`blorple.hashnode.dev`) with `canonical_url`.
3. Add top rename notes linking `"Blorple"` on existing Medium articles (`medium.com/@Newguys`).
4. Request rename update note on the PromptQuorum review (`promptquorum.com/power-local-llm/pocketllm-lite-review`).
5. Update directory entries (Good AI Tools, AltStack, LibHunt, Peerlist, Turbo0) to `Blorple (formerly PocketLLM Lite)` → `https://www.blorple.app/`.
6. Complete & verify AlternativeTo listing (`alternativeto.net`).
7. Submit guideline-compliant PRs to `awesome-local-ai`, `awesome-ollama`, `awesome-selfhosted` (clients), and `awesome-flutter`.
8. Open IzzyOnDroid submission issue (`gitlab.com/IzzyOnDroid/repo`) using the signed GitHub `arm64-v8a` APK + Fastlane metadata.
9. Submit `obtainium.json` to `apps.obtainium.imranr.dev`.
10. Add `blorpleapp/.github` org profile README linking to `https://www.blorple.app`.

## 6. Roundup Outreach Email Template

```text
Subject: Open-source Android local LLM update: Blorple (formerly PocketLLM Lite) v1.0.66

Hi [Name],

[PERSONALIZED ONE-LINER]

I maintain Blorple (formerly PocketLLM Lite, renamed Dec 2, 2026) — a free, MIT-licensed offline AI chat app for Android (7.0+) that runs both llama.cpp GGUF models and LiteRT-LM (.litertlm) bundles on-device, and also connects to Ollama, LM Studio, vLLM, or any OpenAI-compatible server.

What might make it useful for your readers next time you refresh the guide:
• Zero account, zero subscription, zero ads — CI regression tests fail the build if an analytics or ad SDK enters pubspec.yaml.
• One-tap Strict Offline Mode with a live session network audit log, plus AES-256-GCM encrypted local backups.
• On-device hybrid PDF RAG with citations, 59-language offline translator, Whisper dictation, Stable Diffusion Image Studio, and Termux Code Mode over 127.0.0.1 with tap-to-approve commands.
• Real-phone CPU benchmarks on a Pixel 10 (including two unexplained slow rounds we left in): https://www.blorple.app/benchmarks

Production-signed APKs + SHA256SUMS: https://www.blorple.app/download
Source (MIT): https://github.com/blorpleapp/blorple

Happy to send an arm64 test APK or answer any technical questions. No pressure either way.

Best,
Prashant C
https://www.blorple.app
```

**Per-outlet one-liners:**
- **PromptQuorum:** `Thanks again for the thorough PocketLLM Lite review — quick heads-up that we renamed to Blorple on Dec 2 (now at blorple.app, v1.0.66 with LiteRT-LM and Termux Code Mode) in case you'd like to add a quick rename note.`
- **MeetAITools:** `I saw your Android offline AI roundup ranking near the top of search and noticed it doesn't yet include an MIT-licensed app running both GGUF and LiteRT-LM offline with local PDF RAG.`
- **It's FOSS:** `Given It's FOSS's focus on genuinely open-source, privacy-respecting Android tools, Blorple might fit your next local LLM roundup — MIT licensed with CI tests that block analytics SDKs.`
- **yaps.ai:** `Loved your practical breakdown of local mobile AI apps — especially what actually works offline without subscriptions — so I wanted to put Blorple on your radar.`
- **unstore.io:** `Since unstore.io highlights indie, privacy-first apps outside the ad-heavy Play Store crowd, Blorple's signed GitHub APKs and Strict Offline audit log might be a good fit.`
- **vdf.ai:** `I read your local mobile AI roundup and saw readers asking for a free app that combines on-device GGUF models with a desktop Ollama client.`
- **XDA Developers:** `Thought XDA readers might appreciate v1.0.66's Termux & Android Linux Terminal (AVF) Code Mode — pairing a local GGUF/LiteRT-LM model to a real phone shell over 127.0.0.1 with 5 approval modes and zero bundled binaries.`

## 7. AlternativeTo & F-Droid / IzzyOnDroid Checklist

- **AlternativeTo:** Name `Blorple` (alt `PocketLLM Lite`) · Tagline `Free, MIT open-source offline AI chat & local LLM workspace for Android.` · MIT / Free · Alternative to: `ChatGPT`, `PocketPal AI`, `Layla`, `Ollama`, `Private LLM`, `AnythingLLM`, `Maid`.
- **IzzyOnDroid (immediate):** Fastlane metadata is ready under `fastlane/metadata/android/en-US/`. Open an App Submission issue on `gitlab.com/IzzyOnDroid/repo` referencing `app.blorple.android` and the `arm64-v8a` GitHub Release APK.
- **Main F-Droid (requires `foss` flavor per [`docs/REPRODUCIBLE_BUILDS.md`](REPRODUCIBLE_BUILDS.md)):** Isolate proprietary Google ML Kit behind a `foss` flavor and compile/pin `llama.cpp` native libs from source before opening the `fdroiddata` MR.

## 8. Reddit Showcase Draft (`r/LocalLLaMA` / `r/LocalLLM`)

**Title:** `Blorple v1.0.66 (MIT, formerly PocketLLM Lite): offline GGUF + LiteRT-LM + Termux Code Mode on Android — with real Pixel 10 CPU benchmarks`

Include v1.0.66 highlights (dual runtimes, Code Mode over `127.0.0.1`, Ollama/LM Studio/vLLM, hybrid PDF RAG, Strict Offline + CI analytics block), the full 5-model Pixel 10 table from [`docs/DEVICE_COMPATIBILITY.md`](DEVICE_COMPATIBILITY.md) (including the two unexplained slow outliers: Qwen3 0.6B round 3 at 1.8 tok/s, Gemma 3 1B round 4 at 9.5 tok/s), honest ML Kit & package-ID migration notes, and links to GitHub, `/benchmarks`, and `/beta`.

## 9. 90-Day Execution Calendar

| Week | Action | Cluster | Effort | Target Metric |
| --- | --- | --- | --- | --- |
| W1 | Merge & deploy this PR; submit updated `/sitemap.xml` in GSC & Bing; request indexing for `/` + 4 new pages | Brand + C1–C6 | S | All new pages indexed within 7 days |
| W2 | Update `blorpleapp/PocketLLM` README, DEV/Hashnode/Medium canonicals, directories, PromptQuorum note | Brand | M | 5+ third-party links updated; `"Blorple"` enters top 5 |
| W3 | Complete AlternativeTo; submit `obtainium.json`; open IzzyOnDroid submission using Fastlane metadata | C6 + C7 | M | AlternativeTo live; IzzyOnDroid issue open |
| W4 | Publish Google Play Store listing with ASO pack above | C1, C3, C5 | M | Play listing indexed for `"Offline AI Chat"` |
| W5 | Post `r/LocalLLaMA` showcase; collect community device benchmarks | Brand + C2–C3 | S | Organic thread + 2+ new phone benchmarks |
| W6 | First roundup pitch wave (MeetAITools, It's FOSS, XDA) | C1, C2, C6 | S | 1–2 editorial replies |
| W7 | Awesome-list PRs + `blorpleapp/.github` profile README | Brand + C4 + C7 | S | 2+ PRs merged |
| W8 | Second pitch wave (yaps.ai, unstore.io, vdf.ai) + publish 2nd physical phone benchmark | C2, C3 | M | 2nd device added to `/benchmarks` & C2 guide |
| W9–W10 | Implement `foss` flavor (no ML Kit) + from-source `llama.cpp` build for main F-Droid | C7 | L | `foss` APK builds cleanly |
| W11 | Submit `fdroiddata` MR + canonical DEV/Hashnode engineering post | C7 + Brand | M | F-Droid MR open; 2+ canonical links |
| W12 | 90-day SERP audit across all 15 category queries + brand SERP | All | S | `blorple.app` #1–3 for `"Blorple"`; top 20 for ≥ 3 category queries |
