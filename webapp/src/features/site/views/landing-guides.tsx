import Link from 'next/link';
import type { ReactNode } from 'react';
import {
  APP_VERSION,
  CONTENT_UPDATED,
  DEVICE_COMPAT_URL,
  GITHUB_REPO,
  KNOWN_LIMITATIONS_URL,
  LICENSE_URL,
  SECURITY_URL,
} from '../config';
import {
  CtaBand,
  DownloadButton,
  FaqList,
  KeyValueTable,
  PageHero,
  Phone,
  Prose,
  RelatedGrid,
  SectionHead,
  Sources,
} from '../page-parts';
import { JsonLd, faqPage, webPageSchema } from '../structured-data';
import { getLatestVersion } from '../releases-server';

type Faq = { question: string; answer: string };

function GuideFaq({
  items,
  eyebrow = 'Questions',
  muted = 'The parts',
  title = ' people ask about.',
}: {
  items: Faq[];
  eyebrow?: string;
  muted?: string;
  title?: string;
}) {
  return (
    <>
      <JsonLd data={faqPage(items)} />
      <div className="section" style={{ paddingBottom: 0 }}>
        <SectionHead
          eyebrow={eyebrow}
          title={
            <>
              <span className="display-muted">{muted}</span>
              {title}
            </>
          }
        />
        <FaqList
          items={items.map((item) => ({
            question: item.question,
            answer: <p>{item.answer}</p>,
          }))}
        />
      </div>
      <p className="muted-note" style={{ marginTop: 18 }}>
        Checked {CONTENT_UPDATED} against Blorple v{APP_VERSION}.
      </p>
    </>
  );
}

function StepList({ items }: { items: ReactNode[] }) {
  return (
    <ol className="step-list">
      {items.map((item, index) => (
        <li key={index}>{item}</li>
      ))}
    </ol>
  );
}

/* ================================================================== */
/* Cluster 1: Offline AI chat app for Android                         */
/* ================================================================== */

const OFFLINE_CHAT_FAQ: Faq[] = [
  {
    question: 'Does Blorple really chat without an internet connection?',
    answer:
      'Yes. Once you install the arm64-v8a APK and download a GGUF or LiteRT-LM model, every prompt and completion runs directly on your Android phone through llama.cpp or LiteRT-LM. You can turn on airplane mode or Strict Offline Mode and keep chatting.',
  },
  {
    question: 'Is there a subscription, token limit or daily cap?',
    answer:
      'No. Blorple is free and MIT licensed with no account, no subscription and no paid Pro tier. Your only limits are your phone’s storage, RAM and battery.',
  },
  {
    question: 'Which Android phones can run offline AI chat?',
    answer:
      'Any 64-bit Android phone (arm64-v8a) running Android 7.0 (API 24) or newer. Phones with 2 GB to 4 GB of RAM can run small 360M–1B models; 6 GB to 8 GB+ phones run 1.7B–4B models comfortably. Older 32-bit armeabi-v7a phones can connect to Ollama or OpenAI-compatible servers, but do not include the native on-device runtime.',
  },
  {
    question: 'Can I chat with PDFs and translate offline too?',
    answer:
      'Yes. Text-based PDF, Markdown, TXT and CSV files are indexed locally in the app sandbox with hybrid BM25 + vector search and source citations. The built-in ML Kit translator supports 59 languages offline once you download each ~30 MB language pack on Wi-Fi.',
  },
  {
    question: 'What still needs an internet connection?',
    answer:
      'Downloading new models from Hugging Face, fetching optional translator language packs, checking GitHub for app updates (can be turned off in Settings), optional web search, remote MCP servers, and any remote Ollama or OpenAI-compatible server you configure.',
  },
  {
    question: 'How is Blorple related to PocketLLM Lite?',
    answer:
      'Blorple is the new name for PocketLLM Lite (renamed on 2026-12-02). Same developer, same MIT-licensed codebase and commit history.',
  },
];

export function OfflineAiChatAndroidPage() {
  const version = getLatestVersion();
  return (
    <>
      <JsonLd
        data={webPageSchema({
          name: 'Offline AI chat app for Android: AI chat without internet',
          description:
            'Run open GGUF and LiteRT-LM AI models completely offline on Android with Blorple (formerly PocketLLM Lite). Local PDF RAG, 59-language translator, Whisper voice and Strict Offline mode.',
          path: '/use-cases/offline-ai-chat-android',
        })}
      />
      <PageHero
        kicker="Offline AI"
        muted="Offline AI chat"
        title=" without internet."
        lede="Run open GGUF and LiteRT-LM models directly on your Android phone. No account, no subscription, and a one-tap Strict Offline switch."
        trail={[
          { name: 'Use cases', path: '/use-cases' },
          {
            name: 'Offline AI chat for Android',
            path: '/use-cases/offline-ai-chat-android',
          },
        ]}
      >
        <div className="pill-row">
          <span className="pill">llama.cpp + LiteRT-LM</span>
          <span className="pill">Android 7.0+</span>
          <span className="pill">No account · MIT</span>
        </div>
        <div className="hero-actions center-row">
          <DownloadButton />
          <Link className="btn-ghost" href="/use-cases/run-local-llm-on-android">
            RAM &amp; model guide
          </Link>
        </div>
      </PageHero>

      <section className="section-tight">
        <div className="shell">
          <div className="stat-strip">
            <div>
              <strong>100%</strong>
              <span>
                On-device inference via llama.cpp and LiteRT-LM once a model is
                downloaded.
              </span>
            </div>
            <div>
              <strong>10</strong>
              <span>
                SHA-256-verified starter models from 0.26 GB to 2.5 GB, plus any
                local <code>.gguf</code> file.
              </span>
            </div>
            <div>
              <strong>0</strong>
              <span>
                Accounts, subscriptions, ads, or analytics SDKs bundled in the
                APK.
              </span>
            </div>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <div className="feature-row-inner">
              <div className="feature-copy">
                <p className="eyebrow">Four paths in one sheet</p>
                <h2 className="display-sm">
                  Start offline in minutes, switch to a server only if you want.
                </h2>
                <p>
                  Tap <strong>Set up a model</strong> to download a
                  device-matched starter model, import a <code>.gguf</code> file
                  you already copied over USB, browse phone-filtered Hugging
                  Face weights, or connect a local Ollama or LM Studio host.
                </p>
                <p>
                  Before downloading, Blorple reads the model&apos;s GGUF header
                  and compares it with your phone&apos;s free RAM and chip so
                  you do not waste gigabytes on a file that cannot load.
                </p>
              </div>
              <div className="feature-media">
                <Phone
                  src="model-setup-sheet"
                  alt="Blorple Set up a model sheet showing on-device llama.cpp starter models, Ollama, OpenAI-compatible servers, and local GGUF import"
                />
              </div>
            </div>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Offline capability map"
              title={
                <>
                  <span className="display-muted">What works offline</span> and
                  what needs a connection.
                </>
              }
              body="No marketing sleight of hand: every feature is split clearly between on-device execution and optional network calls."
            />
            <KeyValueTable
              headers={['Feature', 'Offline status']}
              rows={[
                {
                  label: 'AI chat (GGUF & LiteRT-LM)',
                  value: (
                    <>
                      <span className="yes">100% offline</span> after the model
                      file is saved on the phone.
                    </>
                  ),
                },
                {
                  label: 'Chat with PDFs & notes (RAG)',
                  value: (
                    <>
                      <span className="yes">100% offline.</span> Hybrid BM25 +
                      vector indexing inside the app sandbox for PDF, TXT,
                      Markdown and CSV with tappable source citations.
                    </>
                  ),
                },
                {
                  label: 'Voice dictation & Whisper',
                  value: (
                    <>
                      <span className="yes">100% offline</span> once the
                      SHA-256-verified Whisper bundle is installed.
                    </>
                  ),
                },
                {
                  label: '59-language translator',
                  value: (
                    <>
                      <span className="yes">Offline after pack download.</span>{' '}
                      Text and camera OCR translation (~30 MB per language pack
                      downloaded on demand).
                    </>
                  ),
                },
                {
                  label: 'Image Studio',
                  value: (
                    <>
                      <span className="yes">Offline after model download.</span>{' '}
                      On-device Stable Diffusion generation (arm64) and ML Kit
                      background removal.
                    </>
                  ),
                },
                {
                  label: 'Native tools & Termux Code mode',
                  value: (
                    <>
                      <span className="yes">100% offline.</span> Calculator,
                      notes, reminders, calendar, clipboard, and Termux Code
                      mode over <code>127.0.0.1</code> loopback.
                    </>
                  ),
                },
                {
                  label: 'Model downloads, web search & remote Ollama',
                  value: (
                    <>
                      <span className="muted">Network required</span> when you
                      use them. Blocked automatically when Strict Offline Mode
                      is switched on.
                    </>
                  ),
                },
              ]}
            />
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Five steps"
              title={
                <>
                  <span className="display-muted">Verify offline chat</span> in
                  airplane mode.
                </>
              }
            />
            <StepList
              items={[
                <>
                  <strong>Install the production-signed APK.</strong>
                  Download the <code>arm64-v8a</code> build from{' '}
                  <Link href="/download">blorple.app/download</Link> (or join
                  the <Link href="/beta">Google Play closed beta</Link>) and
                  verify its hash against <code>SHA256SUMS.txt</code>.
                </>,
                <>
                  <strong>Pick a model that fits your phone&apos;s RAM.</strong>
                  Start with SmolLM2 360M (0.26 GB) for a quick test, Llama 3.2
                  1B or Gemma 3 1B (0.77 GB) on 4 GB+ phones, or Qwen3 1.7B /
                  Gemma 4 E2B on 6–8 GB+ phones.
                </>,
                <>
                  <strong>Download any optional offline packs on Wi-Fi.</strong>
                  If you want offline voice transcription or translation, grab
                  the Whisper bundle and language packs before disconnecting.
                </>,
                <>
                  <strong>Turn on Strict Offline Mode.</strong>
                  Open Settings → Privacy &amp; Network Centre and switch on{' '}
                  <strong>Strict Offline Mode</strong> to block all non-loopback
                  app traffic.
                </>,
                <>
                  <strong>Switch on airplane mode and send a prompt.</strong>
                  Your model replies on-device, and the live network audit log
                  confirms zero outbound requests left Blorple.
                </>,
              ]}
            />
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <Prose>
              <h2>Honest trade-offs of an offline chatbot</h2>
              <p>
                A 1B to 4B model running on phone silicon will not match a
                frontier cloud model on obscure trivia, multi-hundred-page legal
                synthesis, or live breaking news. What it does give you is fast,
                private drafting, summarization, translation, note search, and
                coding help anywhere — on flights, underground trains, rural
                trips, or restricted networks — at zero marginal cost.
              </p>
              <p>
                When you are back on trusted Wi-Fi and want a 32B or 70B model,
                Blorple switches in one tap to{' '}
                <Link href="/use-cases/ollama-android-client">
                  Ollama, LM Studio, or vLLM
                </Link>{' '}
                running on your own computer.
              </p>
            </Prose>
          </div>

          <GuideFaq items={OFFLINE_CHAT_FAQ} />

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Keep reading"
              title={
                <>
                  <span className="display-muted">Next steps</span> for offline
                  AI on Android.
                </>
              }
            />
            <RelatedGrid
              items={[
                {
                  label: 'Guide',
                  title: 'How to run a local LLM on Android',
                  body: 'Full RAM-tier matrix (2 GB to 12 GB+), llama.cpp setup and Pixel 10 speeds.',
                  href: '/use-cases/run-local-llm-on-android',
                },
                {
                  label: 'Privacy',
                  title: 'Private AI chat with no account',
                  body: 'CI-blocked analytics SDKs, Strict Offline and NetGuard traffic verification.',
                  href: '/use-cases/private-ai-chat-no-account',
                },
                {
                  label: 'Compare',
                  title: 'Best offline AI apps for Android (2026)',
                  body: 'Side-by-side comparison of Blorple, PocketPal AI, Pocket LLM, MLC Chat and Ollama.',
                  href: '/compare/best-offline-ai-apps-android-2026',
                },
              ]}
            />
          </div>

          <Sources
            items={[
              { label: 'Blorple repository & README', href: GITHUB_REPO },
              { label: 'Measured Pixel 10 speeds', href: DEVICE_COMPAT_URL },
              { label: 'Security policy (SECURITY.md)', href: SECURITY_URL },
              { label: 'Known limitations', href: KNOWN_LIMITATIONS_URL },
            ]}
          />
        </div>
      </section>

      <CtaBand
        title="Chat offline in five minutes."
        body="Free, MIT licensed, production-signed APK. No account, no subscription."
        version={version}
      />
    </>
  );
}

/* ================================================================== */
/* Cluster 2: How to run a local LLM on Android                       */
/* ================================================================== */

const LOCAL_LLM_FAQ: Faq[] = [
  {
    question: 'Do I need Termux or root access to run a local LLM on Android?',
    answer:
      'No. Blorple bundles llama.cpp (through llamadart) and LiteRT-LM directly inside the standard arm64-v8a Android APK. You do not need root, ADB, or Termux unless you also want to use Code Mode or run a separate Termux Ollama server.',
  },
  {
    question: 'How much RAM does a phone need for llama.cpp?',
    answer:
      'Total phone RAM is shared with Android and background apps, so usable headroom is roughly 40–55% of advertised RAM. A 4 GB phone fits 0.6B–1B Q4_K_M models; a 6 GB phone fits 1.7B models; an 8 GB phone fits 3B–4B Q4_K_M models (especially with Q8_0 KV cache); and 12 GB+ phones run 3B–4B models with generous context.',
  },
  {
    question: 'How fast do local LLMs run on a real Android phone?',
    answer:
      'On a physical Pixel 10 (Tensor G5, 12 GB RAM, CPU only, 2,048 context, Q4_K_M), Blorple measured 27.6 tok/s median for SmolLM2 360M, 19.4 tok/s for Llama 3.2 1B, 18.8 tok/s for Qwen3 0.6B, 18.3 tok/s for Gemma 3 1B, and 14.9 tok/s for Qwen3 1.7B. Speeds vary on other chips.',
  },
  {
    question: 'Why does Blorple run llama.cpp on CPU by default instead of GPU?',
    answer:
      'Android Vulkan driver behaviour differs widely across Qualcomm, MediaTek, Exynos and Tensor GPUs, causing silent corruption or crashes on some phones. CPU inference is the reliable default; GPU offloading stays an opt-in setting.',
  },
  {
    question: 'What happens if I try to load a model that is too big for my phone?',
    answer:
      'Blorple checks the GGUF header against your phone’s RAM before downloading and warns you with a better-fitting suggestion (which you can override). If a load still crashes from memory pressure, Blorple remembers the failure and retries with a safer 2,048-token context automatically.',
  },
];

export function RunLocalLlmAndroidPage() {
  const version = getLatestVersion();
  return (
    <>
      <JsonLd
        data={webPageSchema({
          name: 'How to run a local LLM on Android (llama.cpp & RAM guide)',
          description:
            'Step-by-step guide to running local LLMs on Android with llama.cpp and LiteRT-LM: model picks by RAM tier, real Pixel 10 benchmarks, context tuning and KV cache.',
          path: '/use-cases/run-local-llm-on-android',
          type: 'TechArticle',
        })}
      />
      <PageHero
        kicker="Local LLM Guide"
        muted="Run a local LLM"
        title=" on your Android phone."
        lede="Pick a model that actually fits your phone’s RAM, run it natively with llama.cpp or LiteRT-LM, and see real tokens-per-second numbers."
        trail={[
          { name: 'Use cases', path: '/use-cases' },
          {
            name: 'Run a local LLM on Android',
            path: '/use-cases/run-local-llm-on-android',
          },
        ]}
      >
        <div className="pill-row">
          <span className="pill">llama.cpp (GGUF)</span>
          <span className="pill">LiteRT-LM (.litertlm)</span>
          <span className="pill">2 GB to 12 GB+ RAM</span>
        </div>
        <div className="hero-actions center-row">
          <DownloadButton />
          <Link className="btn-ghost" href="/benchmarks">
            Full Pixel 10 benchmarks
          </Link>
        </div>
      </PageHero>

      <section className="section-tight">
        <div className="shell">
          <Prose>
            <p>
              Running a local LLM on Android comes down to one constraint:{' '}
              <strong>free RAM</strong>. Both the quantized weights and the
              conversation&apos;s KV cache have to sit in memory alongside
              Android itself. Pick a model two sizes too large and Android&apos;s
              low-memory killer closes the app; pick a quantized 0.6B–4B model
              matched to your tier and you get smooth, offline streaming on a
              normal phone.
            </p>
          </Prose>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="RAM tiers"
              title={
                <>
                  <span className="display-muted">Which local LLM fits</span>{' '}
                  your Android phone.
                </>
              }
              body="Guidance from Blorple’s starter catalog and GGUF fit checker. Real headroom depends on background apps and vendor RAM management."
            />
            <KeyValueTable
              headers={['Phone RAM tier', 'Recommended starter models & settings']}
              rows={[
                {
                  label: '2 GB – 3 GB RAM',
                  value:
                    'SmolLM2 360M Instruct (~0.26 GB, Q4_K_M) at 2,048 context. Best for verifying offline chat on older budget phones.',
                },
                {
                  label: '4 GB RAM',
                  value:
                    'Qwen3 0.6B (~0.38 GB), Llama 3.2 1B Instruct (~0.77 GB), or Gemma 3 1B (~0.77 GB). Solid speed for drafting, short summaries and offline tools.',
                },
                {
                  label: '6 GB RAM',
                  value:
                    'Qwen3 1.7B (~1.03 GB) or Gemma 4 E2B (LiteRT-LM). Noticeably stronger reasoning and multilingual quality while leaving headroom for PDF RAG.',
                },
                {
                  label: '8 GB RAM',
                  value:
                    'Llama 3.2 3B, Qwen3 4B (~2.33 GiB), Phi-4 mini, or Gemma 3 4B in Q4_K_M. Switch KV cache to Q8_0 in the context sheet when using 4B models with long chats or PDFs.',
                },
                {
                  label: '12 GB+ RAM',
                  value:
                    '3B–4B Q4_K_M or Q5_K_M models at full 4,096-token context, Gemma 4 E2B LiteRT-LM, plus concurrent Whisper transcription or PDF retrieval without frequent reloads.',
                },
              ]}
            />
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Measured on real hardware"
              title={
                <>
                  <span className="display-muted">Pixel 10 speeds</span> with
                  llama.cpp on CPU.
                </>
              }
              body="Measured on 2026-11-26 (Tensor G5, 12 GB RAM, Android 17, CPU only, Q4_K_M, 2,048 context, 4 replies up to 160 tokens). Only these five models have published numbers."
              action={{ label: 'Methodology & caveats', href: '/benchmarks' }}
            />
            <div className="table-wrap">
              <table className="data-table">
                <caption className="visually-hidden">
                  Measured llama.cpp generation speeds for five GGUF models on a
                  Pixel 10.
                </caption>
                <thead>
                  <tr>
                    <th scope="col">Model (Q4_K_M)</th>
                    <th scope="col">File size</th>
                    <th scope="col">Load time</th>
                    <th scope="col">Median tok/s</th>
                    <th scope="col">Worst / Best</th>
                    <th scope="col">Warm TTFT</th>
                  </tr>
                </thead>
                <tbody>
                  <tr>
                    <th scope="row">SmolLM2 360M</th>
                    <td className="muted">0.26 GB</td>
                    <td className="num">1.9 s</td>
                    <td className="num">
                      <strong>27.6</strong>
                    </td>
                    <td className="num">26.8 / 30.8</td>
                    <td className="num">103 ms</td>
                  </tr>
                  <tr>
                    <th scope="row">Llama 3.2 1B</th>
                    <td className="muted">0.77 GB</td>
                    <td className="num">2.3 s</td>
                    <td className="num">
                      <strong>19.4</strong>
                    </td>
                    <td className="num">19.1 / 19.7</td>
                    <td className="num">148 ms</td>
                  </tr>
                  <tr>
                    <th scope="row">Qwen3 0.6B</th>
                    <td className="muted">0.38 GB</td>
                    <td className="num">1.5 s</td>
                    <td className="num">
                      <strong>18.8</strong>
                    </td>
                    <td className="num">1.8 / 24.7</td>
                    <td className="num">712 ms</td>
                  </tr>
                  <tr>
                    <th scope="row">Gemma 3 1B</th>
                    <td className="muted">0.77 GB</td>
                    <td className="num">2.3 s</td>
                    <td className="num">
                      <strong>18.3</strong>
                    </td>
                    <td className="num">9.5 / 18.9</td>
                    <td className="num">176 ms</td>
                  </tr>
                  <tr>
                    <th scope="row">Qwen3 1.7B</th>
                    <td className="muted">1.03 GB</td>
                    <td className="num">2.8 s</td>
                    <td className="num">
                      <strong>14.9</strong>
                    </td>
                    <td className="num">14.7 / 15.3</td>
                    <td className="num">774 ms</td>
                  </tr>
                </tbody>
              </table>
            </div>
            <p className="muted-note" style={{ marginTop: 12 }}>
              Note: Qwen3 0.6B (round 3: 1.8 tok/s) and Gemma 3 1B (round 4: 9.5
              tok/s) each had one unexplained slow round while battery stayed
              below 30 °C. You can measure your own phone under Settings ›
              System, Benchmark &amp; Updates › Inference Benchmark.
            </p>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Step-by-step setup"
              title={
                <>
                  <span className="display-muted">From APK to first reply</span>{' '}
                  in six steps.
                </>
              }
            />
            <StepList
              items={[
                <>
                  <strong>Download the arm64-v8a APK.</strong>
                  Most Android phones since 2017 are 64-bit ARM. Grab{' '}
                  <code>arm64-v8a</code> from the{' '}
                  <Link href="/download">download page</Link> (or{' '}
                  <code>x86_64</code> for emulators).
                </>,
                <>
                  <strong>Open Model Store or Set up a model.</strong>
                  Blorple checks your RAM and marks which starter GGUF and
                  LiteRT-LM models fit comfortably.
                </>,
                <>
                  <strong>Choose GGUF (llama.cpp) or LiteRT-LM.</strong>
                  Pick a SHA-256-verified starter model, search Hugging Face
                  (desktop/browser bundles are hidden automatically), or import
                  a <code>.gguf</code> file from phone storage.
                </>,
                <>
                  <strong>Tune context and KV cache if RAM is tight.</strong>
                  On-device <code>llama.cpp</code> defaults to 4,096 tokens,
                  summarises long chats past 75% of the window, and supports{' '}
                  <code>Q8_0</code> / <code>Q4_0</code> KV cache quantization to
                  trim memory usage.
                </>,
                <>
                  <strong>Run the built-in benchmark.</strong>
                  Test tokens per second and time-to-first-token on your exact
                  device so you know whether to step up or down a model size.
                </>,
                <>
                  <strong>Optional: pair a home server for heavy jobs.</strong>
                  Add <Link href="/use-cases/ollama-android-client">Ollama</Link>{' '}
                  or LM Studio in Providers and switch between on-device and PC
                  models from the same model pill.
                </>,
              ]}
            />
          </div>

          <GuideFaq items={LOCAL_LLM_FAQ} />

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Keep reading"
              title={
                <>
                  <span className="display-muted">Model &amp; format</span>{' '}
                  deep dives.
                </>
              }
            />
            <RelatedGrid
              items={[
                {
                  label: 'GGUF Guide',
                  title: 'GGUF model Android app: how to run .gguf files',
                  body: 'Quantizations (Q4_K_M vs Q5_K_M vs IQ4_XS), Hugging Face filtering and USB import.',
                  href: '/blog/run-gguf-models-on-android',
                },
                {
                  label: '8 GB Phones',
                  title: 'Best local LLMs for an 8 GB Android phone',
                  body: 'Detailed memory math for 1.7B to 4B models on mid-range and flagship 8 GB phones.',
                  href: '/blog/best-local-llm-8gb-android',
                },
                {
                  label: 'LiteRT-LM',
                  title: 'Gemma 4 offline on Android: setup & RAM guide',
                  body: 'Download Gemma 4 E2B in LiteRT-LM format and run it with no internet.',
                  href: '/blog/run-gemma-4-on-android-offline',
                },
                {
                  label: 'Mobile Silicon',
                  title: 'CPU vs GPU vs NPU vs TPU on mobile',
                  body: 'How unified LPDDR5X RAM bandwidth, prefill/decode phases, llama.cpp, and LiteRT-LM shape phone speed.',
                  href: '/blog/cpu-gpu-npu-tpu-mobile-ai',
                },
              ]}
            />
          </div>

          <Sources
            items={[
              { label: 'Blorple device compatibility benchmarks', href: DEVICE_COMPAT_URL },
              { label: 'llama.cpp repository', href: 'https://github.com/ggml-org/llama.cpp' },
              { label: 'llamadart Flutter runtime', href: 'https://pub.dev/packages/llamadart' },
              { label: 'Blorple known limitations', href: KNOWN_LIMITATIONS_URL },
            ]}
          />
        </div>
      </section>

      <CtaBand
        title="Run open weights on your phone."
        body="Install Blorple, pick a model matched to your RAM, and measure your own device."
        version={version}
      />
    </>
  );
}

/* ================================================================== */
/* Cluster 5: Private AI chat with no account or subscription         */
/* ================================================================== */

const PRIVATE_CHAT_FAQ: Faq[] = [
  {
    question: 'Does Blorple require an email address, phone number or login?',
    answer:
      'No. There is no account system at all. Install the APK, download or import a model, and start chatting immediately.',
  },
  {
    question: 'How can I verify that Blorple has no ads or analytics SDKs?',
    answer:
      'The full source code is MIT licensed on GitHub, and automated CI regression tests in test/regressions fail the build if ad, telemetry, or remote crash-reporting SDKs appear in pubspec.yaml or source imports. You can also inspect live traffic with NetGuard or PCAPdroid.',
  },
  {
    question: 'Does Blorple make any network requests at all by default?',
    answer:
      'One: automatic update checks to api.github.com are on by default and send only the app version and standard HTTP headers. You can disable update checks in Settings › System & Updates, or flip Strict Offline Mode on to block all non-loopback app traffic.',
  },
  {
    question: 'What about Google ML Kit features like the offline translator?',
    answer:
      'On-device translation, image OCR, language identification and background removal use Google ML Kit, which may report anonymized diagnostics to Google independently of Strict Offline. Since v1.0.65, Blorple asks for your consent before first ML Kit use—if you never use those features, ML Kit never runs.',
  },
  {
    question: 'How are my chats backed up without a cloud account?',
    answer:
      'Blorple exports password-derived AES-256-GCM encrypted .pllm backup files that you store wherever you choose (USB drive, local folder, or your own encrypted sync). Backups are validated before an import replaces live data.',
  },
];

export function PrivateAiNoAccountPage() {
  const version = getLatestVersion();
  return (
    <>
      <JsonLd
        data={webPageSchema({
          name: 'Private AI chat with no account or subscription for Android',
          description:
            'Open-source, no-account, no-subscription private AI chat for Android. CI-blocked analytics SDKs, Strict Offline Mode, live network audit log, and AES-256-GCM local backups.',
          path: '/use-cases/private-ai-chat-no-account',
        })}
      />
      <PageHero
        kicker="Privacy"
        muted="Private AI chat."
        title=" No account, no subscription."
        lede="Open-source MIT code, zero login wall, zero paid tier, and automated CI checks that block analytics and ad SDKs."
        trail={[
          { name: 'Use cases', path: '/use-cases' },
          {
            name: 'Private AI chat (no account)',
            path: '/use-cases/private-ai-chat-no-account',
          },
        ]}
      >
        <div className="pill-row">
          <span className="pill">Zero login</span>
          <span className="pill">Zero subscription</span>
          <span className="pill">MIT open source</span>
          <span className="pill">Strict Offline</span>
        </div>
        <div className="hero-actions center-row">
          <DownloadButton />
          <Link className="btn-ghost" href="/security">
            Read the security model
          </Link>
        </div>
      </PageHero>

      <section className="section-tight">
        <div className="shell">
          <div className="stat-strip">
            <div>
              <strong>$0</strong>
              <span>
                No subscription, no token credits, and no Pro paywall. MIT
                licensed source on GitHub.
              </span>
            </div>
            <div>
              <strong>0 SDKs</strong>
              <span>
                No ad, behavioural analytics, or crash-reporting SDKs — enforced
                by CI regression tests.
              </span>
            </div>
            <div>
              <strong>AES-256</strong>
              <span>
                Password-derived AES-256-GCM encrypted <code>.pllm</code>{' '}
                backups you control yourself.
              </span>
            </div>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Verifiable claims"
              title={
                <>
                  <span className="display-muted">Privacy you can check,</span>{' '}
                  not a promise on a landing page.
                </>
              }
              body="Most “private AI” apps still wrap a cloud API behind an account or ship closed-source binaries. Here is what Blorple exposes for inspection."
            />
            <KeyValueTable
              headers={['Control', 'How it works in Blorple']}
              rows={[
                {
                  label: 'No account or server sync',
                  value:
                    'Chats, documents, personas, skills and memories live inside Android’s app sandbox on your phone. Uninstalling removes them.',
                },
                {
                  label: 'CI analytics & ad blocker',
                  value: (
                    <>
                      Regression tests in <code>test/regressions</code> fail the
                      build if advertising, analytics, or crash-telemetry
                      packages enter <code>pubspec.yaml</code> or Dart imports.
                    </>
                  ),
                },
                {
                  label: 'Single network policy gateway',
                  value: (
                    <>
                      Every app-managed connection routes through{' '}
                      <code>assets/network_policy.json</code> and is recorded
                      in an on-device session network audit log.
                    </>
                  ),
                },
                {
                  label: 'One-tap Strict Offline Mode',
                  value:
                    'Blocks all non-loopback app-managed requests while keeping 127.0.0.1 open for local Termux or loopback servers.',
                },
                {
                  label: 'Production-signed APKs',
                  value:
                    'Signed with an RSA 4096 production key since v1.0.60 with published SHA256SUMS.txt; official builds refuse to run if re-signed.',
                },
                {
                  label: 'Explicit disclosures',
                  value:
                    'Automatic GitHub update checks can be toggled off; web search and remote endpoints require explicit setup and confirmation; ML Kit asks before first use.',
                },
              ]}
            />
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <div className="feature-row-inner">
              <div className="feature-copy">
                <p className="eyebrow">Tool boundaries</p>
                <h2 className="display-sm">
                  Every tool and connector waits for your say.
                </h2>
                <p>
                  Calculator, notes, reminders, calendar, contacts, web search,
                  and remote MCP servers can each be set to{' '}
                  <strong>Auto-run</strong>, <strong>Ask first</strong>, or{' '}
                  <strong>Disabled</strong> globally or per persona.
                </p>
                <p>
                  Anything that touches another app or the network shows an
                  inline confirmation card naming the action or destination
                  before it runs.
                </p>
              </div>
              <div className="feature-media">
                <Phone
                  src="tools-permissions"
                  alt="Blorple Connectors and tool permissions screen showing per-tool Ask first, Auto-run, and Disabled controls"
                />
              </div>
            </div>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <Prose>
              <h2>Where the privacy boundary ends (honestly)</h2>
              <p>
                Blorple does not claim to turn a compromised phone into a
                classified terminal. Strict Offline is an{' '}
                <strong>application-level boundary</strong>, not a device
                firewall: it cannot control Android itself, your keyboard app,
                screenshots, or another app you open via an intent. There is no
                independent third-party security audit yet.
              </p>
              <p>
                If you want to verify outbound packets independently, follow our{' '}
                <Link href="/blog/audit-network-traffic-netguard">
                  NetGuard / PCAPdroid network audit walkthrough
                </Link>{' '}
                and read{' '}
                <Link href="/security">the full security model</Link>.
              </p>
            </Prose>
          </div>

          <GuideFaq items={PRIVATE_CHAT_FAQ} />

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Keep reading"
              title={
                <>
                  <span className="display-muted">Inspect the code</span> and
                  verify the traffic.
                </>
              }
            />
            <RelatedGrid
              items={[
                {
                  label: 'Verification',
                  title: 'Audit Blorple traffic with NetGuard',
                  body: 'Check for yourself that zero packets leave your phone in Strict Offline Mode.',
                  href: '/blog/audit-network-traffic-netguard',
                },
                {
                  label: 'Engineering',
                  title: 'Why Blorple ships with zero analytics SDKs',
                  body: 'How our CI regression tests block tracking libraries before a release builds.',
                  href: '/blog/no-analytics-policy',
                },
                {
                  label: 'Use case',
                  title: 'Private AI for journalists',
                  body: 'A realistic threat-model checklist for sensitive notes and sources.',
                  href: '/use-cases/private-ai-for-journalists',
                },
              ]}
            />
          </div>

          <Sources
            items={[
              { label: 'Blorple security policy (SECURITY.md)', href: SECURITY_URL },
              { label: 'Blorple privacy policy', href: '/privacy' },
              { label: 'MIT licence', href: LICENSE_URL },
              { label: 'Blorple source repository', href: GITHUB_REPO },
            ]}
          />
        </div>
      </section>

      <CtaBand
        title="Own your chats, not another account."
        body="Download the signed MIT-licensed APK and keep every prompt on your phone."
        version={version}
      />
    </>
  );
}

/* ================================================================== */
/* Cluster 6: Local ChatGPT alternative for Android                   */
/* ================================================================== */

const CHATGPT_ALT_FAQ: Faq[] = [
  {
    question: 'Can a local AI app on Android completely replace ChatGPT?',
    answer:
      'For everyday writing, brainstorming, summarizing local PDFs, translating text, quick code snippets, and private notes — yes, especially on 6 GB–12 GB phones running 1.7B–4B models. For deep research, live web knowledge or frontier reasoning, cloud ChatGPT is still stronger unless you connect Blorple to a larger model on your own PC via Ollama.',
  },
  {
    question: 'Why switch from ChatGPT to Blorple on Android?',
    answer:
      'Four reasons: Blorple works with zero internet connection, requires no account or phone number, costs $0 with no subscription or usage cap, and keeps your prompts, PDFs and memories on your phone under an MIT open-source licence.',
  },
  {
    question: 'Can Blorple still search the web or talk to big models when I want?',
    answer:
      'Yes. You can toggle opt-in web search per chat (DuckDuckGo, Wikipedia and arXiv work with no API key, plus bring-your-own-key providers), and you can connect Ollama, LM Studio, vLLM, or any OpenAI-compatible /v1 endpoint in the same model switcher.',
  },
  {
    question: 'Does Blorple have voice mode, PDF uploads and image generation like ChatGPT?',
    answer:
      'Yes, locally. Blorple includes on-device Whisper dictation and hands-free voice conversation, offline PDF/TXT/Markdown/CSV RAG with citations, Stable Diffusion Image Studio (arm64), a 59-language offline translator, and Termux Code mode.',
  },
  {
    question: 'Is Blorple available on iOS or Google Play?',
    answer:
      'Blorple targets Android 7.0+ today. Production-signed APKs are published on GitHub Releases with SHA-256 checksums, and Google Play closed beta testing is open at blorple.app/beta. There is no iOS App Store build yet.',
  },
];

export function LocalChatGptAlternativePage() {
  const version = getLatestVersion();
  return (
    <>
      <JsonLd
        data={webPageSchema({
          name: 'Local ChatGPT alternative for Android (free, offline, open source)',
          description:
            'Honest comparison between Blorple (on-device open-source Android AI) and ChatGPT mobile: privacy, offline use, cost, model quality, PDFs, voice and Ollama hybrid mode.',
          path: '/compare/local-chatgpt-alternative-android',
        })}
      />
      <PageHero
        kicker="Comparison"
        muted="A local ChatGPT"
        title=" alternative for Android."
        lede="Where an on-device open-source app beats cloud ChatGPT — and where a frontier cloud model still wins."
        trail={[
          { name: 'Compare', path: '/compare' },
          {
            name: 'Local ChatGPT alternative',
            path: '/compare/local-chatgpt-alternative-android',
          },
        ]}
      >
        <div className="pill-row">
          <span className="pill">Free · MIT open source</span>
          <span className="pill">Works offline</span>
          <span className="pill">No account</span>
          <span className="pill">Optional Ollama / PC link</span>
        </div>
      </PageHero>

      <section className="section-tight">
        <div className="shell">
          <div className="verdict">
            <strong>Verdict</strong>
            <p>
              Blorple replaces cloud ChatGPT on Android whenever{' '}
              <strong>privacy, offline access, zero subscription cost, or local files</strong>{' '}
              matter more than frontier 100B+ model knowledge. You run 0.6B–4B
              GGUF or LiteRT-LM models straight on your phone, and when you need
              heavyweight reasoning at home, connect your own PC&apos;s Ollama or
              LM Studio server from the same chat screen.
            </p>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Side by side"
              title={
                <>
                  <span className="display-muted">Blorple vs ChatGPT</span> on
                  Android.
                </>
              }
            />
            <div className="table-wrap">
              <table className="data-table">
                <caption className="visually-hidden">
                  Feature comparison between Blorple (local on-device Android AI)
                  and the cloud ChatGPT Android app.
                </caption>
                <thead>
                  <tr>
                    <th scope="col">Question</th>
                    <th scope="col">Blorple (Local / Hybrid)</th>
                    <th scope="col">ChatGPT (Cloud)</th>
                  </tr>
                </thead>
                <tbody>
                  <tr>
                    <th scope="row">Works without internet</th>
                    <td>
                      <span className="yes">Yes.</span> On-device GGUF
                      (llama.cpp) and LiteRT-LM models run in airplane mode.
                    </td>
                    <td>
                      <span className="no">No.</span> Requires an active
                      connection to OpenAI servers.
                    </td>
                  </tr>
                  <tr>
                    <th scope="row">Account &amp; subscription</th>
                    <td>
                      <span className="yes">No account, $0 forever.</span> MIT
                      open-source, no usage limits.
                    </td>
                    <td>
                      Account required for full features; Plus/Pro tiers are
                      paid monthly subscriptions.
                    </td>
                  </tr>
                  <tr>
                    <th scope="row">Where prompts &amp; PDFs go</th>
                    <td>
                      Stay in Android&apos;s app sandbox for on-device models;
                      Strict Offline blocks non-loopback app traffic.
                    </td>
                    <td>
                      Sent to OpenAI cloud servers under OpenAI&apos;s privacy
                      and data-retention policies.
                    </td>
                  </tr>
                  <tr>
                    <th scope="row">Raw model intelligence</th>
                    <td>
                      Phone-sized open models (0.36B–4B on-device), or any size
                      via your own Ollama / LM Studio / vLLM server.
                    </td>
                    <td>
                      <span className="yes">Stronger out of the box</span> with
                      frontier cloud models and large context windows.
                    </td>
                  </tr>
                  <tr>
                    <th scope="row">Documents &amp; PDFs</th>
                    <td>
                      Local hybrid RAG (BM25 + vectors) on PDF, TXT, Markdown
                      and CSV with source citations.
                    </td>
                    <td>Cloud file uploads and data analysis.</td>
                  </tr>
                  <tr>
                    <th scope="row">Voice, images &amp; translation</th>
                    <td>
                      Offline Whisper voice, 59-language offline text/camera
                      translator, on-device Stable Diffusion Image Studio.
                    </td>
                    <td>Cloud voice mode and cloud image generation.</td>
                  </tr>
                  <tr>
                    <th scope="row">Coding &amp; local tools</th>
                    <td>
                      Dedicated Code mode connected to Termux / Android Linux
                      Terminal over <code>127.0.0.1</code>, plus 20+ Android
                      tools and MCP servers.
                    </td>
                    <td>Cloud sandbox code execution; no local Termux shell.</td>
                  </tr>
                  <tr>
                    <th scope="row">Open source &amp; inspectable</th>
                    <td>
                      <span className="yes">Yes (MIT).</span> Full source,
                      SHA-256 APKs, CI test blocking analytics SDKs.
                    </td>
                    <td>
                      <span className="no">Closed source.</span>
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
          </div>

          <div className="compare-grid">
            <div className="compare-card">
              <h2>Choose ChatGPT if…</h2>
              <p className="muted-note">The honest case for the cloud app.</p>
              <ul>
                <li>
                  You want maximum reasoning quality on hard coding, math or
                  research tasks without running a home PC.
                </li>
                <li>
                  You are always online and comfortable sending prompts and
                  documents to a cloud provider.
                </li>
                <li>
                  You need cross-device cloud chat history synced across iOS,
                  Android and desktop automatically.
                </li>
              </ul>
            </div>
            <div className="compare-card">
              <h2>Choose Blorple if…</h2>
              <p className="muted-note">The case this project is built for.</p>
              <ul>
                <li>
                  You want an AI chat app that works on planes, trains and
                  offline devices with zero account or subscription.
                </li>
                <li>
                  You work with private notes, journals or local PDFs that
                  should stay on your phone.
                </li>
                <li>
                  You want open-source MIT software that runs GGUF and LiteRT-LM
                  locally and connects to your own Ollama or LM Studio server.
                </li>
              </ul>
            </div>
          </div>

          <GuideFaq
            items={CHATGPT_ALT_FAQ}
            muted="The switch,"
            title=" in plain language."
          />

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="More comparisons"
              title={
                <>
                  <span className="display-muted">Compare other</span> local
                  Android AI apps.
                </>
              }
            />
            <RelatedGrid
              items={[
                {
                  label: 'Roundup',
                  title: 'Best offline AI apps for Android (2026)',
                  body: 'Blorple, PocketPal AI, Pocket LLM, MLC Chat and Ollama compared honestly.',
                  href: '/compare/best-offline-ai-apps-android-2026',
                },
                {
                  label: 'Alternatives',
                  title: 'PocketPal AI alternatives for Android',
                  body: 'Seven offline Android LLM apps compared by runtime, features and licence.',
                  href: '/compare/pocketpal-ai-alternatives',
                },
                {
                  label: 'Offline AI',
                  title: 'Offline AI chat app for Android',
                  body: 'Full offline feature breakdown and five-step airplane-mode setup.',
                  href: '/use-cases/offline-ai-chat-android',
                },
              ]}
            />
          </div>

          <Sources
            items={[
              { label: 'Blorple repository & MIT licence', href: GITHUB_REPO },
              { label: 'Blorple security model', href: SECURITY_URL },
              { label: 'Blorple Pixel 10 benchmarks', href: DEVICE_COMPAT_URL },
              { label: 'Blorple known limitations', href: KNOWN_LIMITATIONS_URL },
            ]}
          />
        </div>
      </section>

      <CtaBand
        title="Try a local ChatGPT alternative today."
        body="Free, MIT licensed, no account required. Run open models on your phone or connect your own Ollama server."
        version={version}
      />
    </>
  );
}
