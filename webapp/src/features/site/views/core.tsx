import Link from 'next/link';
import {
  APK_FILE,
  APP_VERSION,
  ANDROID_MIN,
  DOWNLOAD_PATH,
  GITHUB_REPO,
} from '../config';
import {
  DOCS_SECTIONS,
  FEATURE_GRID,
  FEATURE_SECTIONS,
  SCREENS,
  STATS,
  VIDEOS,
} from '../data';
import { FluidCard } from '../fluid-card';
import { HandHero } from '../hand-hero';
import { LogoMarquee } from '../logo-marquee';
import { LoopVideo } from '../loop-video';
import { DocsToc } from '../docs-toc';
import {
  CtaBand,
  DownloadButton,
  KeyValueTable,
  PageHero,
  Phone,
  Prose,
  RelatedGrid,
  SectionHead,
} from '../page-parts';
import {
  getLatestApkRelease,
  getLatestVersion,
} from '../releases-server';
import {
  formatBytes,
  universalAPK,
} from '../../marketing/releases-data';
import { newestReleases } from '../browser-releases';
import { ReleaseBrowser } from '../release-browser';

function formatDateUTC(input: string): string {
  const date = new Date(input);
  if (Number.isNaN(date.valueOf())) return 'Unknown date';
  return new Intl.DateTimeFormat('en', {
    year: 'numeric',
    month: 'long',
    day: 'numeric',
    timeZone: 'UTC',
  }).format(date);
}

/* ------------------------------------------------------------------ */
/* Home                                                                */
/* ------------------------------------------------------------------ */

export function HomePage() {
  return (
    <>
      <section className="hero hero-hands">
        <HandHero className="hands-stage" />
        <div className="hero-copy">
          <p className="eyebrow hero-kicker">
            <span>Meet Blorple</span>
          </p>
          <h1 className="hero-title">
            <span className="display-muted">Offline AI chat</span>
            for Android.
          </h1>
          <p className="hero-lede">
            Blorple is a local-first AI chat app for Android. Run GGUF or LiteRT-LM
            models on your phone without an account. Download models before
            going offline, or connect a server you control when you choose.
          </p>
          <div className="hero-actions">
            <DownloadButton />
            <Link className="btn-ghost" href="/features">
              See what&apos;s inside
            </Link>
          </div>
        </div>
        <LogoMarquee />
      </section>

      <section className="section" aria-labelledby="film-title">
        <div className="shell narrow center">
          <h2 className="display-sm" id="film-title">
            <span className="display-muted">Blorple in</span> 42 seconds.
          </h2>
          <video
            className="launch-film"
            src="/pocketllm-website/video/blorple-launch.mp4"
            poster="/pocketllm-website/video/blorple-launch-poster.webp"
            controls
            playsInline
            preload="none"
            aria-label="Blorple launch video"
          />
        </div>
      </section>

      <section className="principle section" aria-labelledby="principle-label">
        <div className="shell narrow center">
          <p className="eyebrow" id="principle-label">
            The principle
          </p>
          <blockquote className="serif-quote reveal">
            “Your conversations, documents, memories and models should stay
            under your control. Everything else is a setting you can see.”
          </blockquote>
          <div className="quote-by reveal">
            <img src="/blorple-logo.png" alt="" width={36} height={36} />
            <strong>Blorple</strong>
            <span>Open source, MIT licensed</span>
          </div>
        </div>
      </section>

      <section
        className="section stats-section"
        aria-label="Blorple in numbers"
      >
        <div className="shell">
          <div className="stats-grid">
            {STATS.map((stat) => (
              <FluidCard key={stat.tone} {...stat} />
            ))}
          </div>
        </div>
      </section>

      <section
        className="section screens"
        id="screens"
        aria-labelledby="screens-title"
      >
        <div className="shell narrow center">
          <p className="eyebrow">Version {APP_VERSION}</p>
          <h2 className="display-sm" id="screens-title">
            <span className="display-muted">See it on</span> a real phone.
          </h2>
          <p className="lede">
            Every screenshot is a capture from a Pixel 10 running a model on
            the phone itself. No mock-ups.
          </p>
        </div>
        {/* Two identical sets slide left forever; the copy is hidden from
            screen readers. Hover or focus pauses it. */}
        <div className="screens-marquee" role="group" aria-label="Screenshots">
          <div className="screens-track">
            {[0, 1].map((set) => (
              <div
                className="screens-set"
                key={set}
                role={set ? undefined : 'list'}
                aria-hidden={set ? true : undefined}
              >
                {SCREENS.map((screen) => (
                  <figure
                    className="screen-card"
                    role={set ? undefined : 'listitem'}
                    key={screen.src}
                  >
                    <Phone
                      src={screen.src}
                      alt={set ? '' : `${screen.title}: ${screen.body}`}
                    />
                    <figcaption>
                      <strong>{screen.title}</strong>
                      <span>{screen.body}</span>
                    </figcaption>
                  </figure>
                ))}
              </div>
            ))}
          </div>
        </div>
      </section>

      <section className="section" aria-labelledby="features-title">
        <div className="shell">
          <div className="split-head">
            <h2 className="display-sm" id="features-title">
              <span className="display-muted">A proper workspace,</span> not a
              magic button.
            </h2>
            <Link className="text-link" href="/features">
              All features →
            </Link>
          </div>
          <div className="hairline-grid">
            {FEATURE_GRID.map((item, index) => (
              <article className="hairline-cell reveal" key={item.title}>
                <span className="cell-no">
                  {String(index + 1).padStart(2, '0')}
                </span>
                <h3>{item.title}</h3>
                <p>{item.body}</p>
              </article>
            ))}
          </div>
        </div>
      </section>

      <section className="section videos" aria-labelledby="videos-title">
        <div className="shell">
          <div className="split-head">
            <h2 className="display-sm" id="videos-title">
              <span className="display-muted">In motion.</span> Recorded on the
              phone.
            </h2>
            <Link className="text-link" href="/features">
              How it works →
            </Link>
          </div>
          <div className="video-grid">
            {VIDEOS.map((video) => (
              <figure className="video-card" key={video.src}>
                <div className="phone">
                  <LoopVideo name={video.src} label={video.title} />
                </div>
                <figcaption>{video.title}</figcaption>
              </figure>
            ))}
          </div>
        </div>
      </section>

      <section
        className="feature-row section"
        aria-labelledby="phone-control-title"
      >
        <div className="shell feature-row-inner">
          <div className="feature-copy">
            <h2 className="display-sm" id="phone-control-title">
              <span className="display-muted">Phone Control.</span> Ask, and it
              uses your apps for you.
            </h2>
            <p>
              Say or type a task, such as setting a timer. Phone Control opens
              the app, taps and types, and you can stop it at any time. The
              thinking is done by the models you set up in Blorple.
            </p>
            <p>
              It is a separate free app, not on Google Play. It needs Android 11
              or newer, Blorple 1.0.70 or newer and Android&apos;s accessibility
              access.
            </p>
            <div className="download-links">
              <a
                className="btn-ghost"
                href={`${GITHUB_REPO}/releases/tag/phone-control`}
              >
                Get Phone Control
              </a>
              <a
                className="btn-ghost"
                href={`${GITHUB_REPO}/blob/main/docs/PHONE_CONTROL.md`}
              >
                Read the guide
              </a>
            </div>
          </div>
          <div className="feature-media">
            <Phone
              src="phone-control-done"
              alt="Phone Control after a task: a green message at the bottom of the screen says the 10 minute timer is running"
            />
          </div>
        </div>
      </section>

      <section className="section" aria-labelledby="explore-title">
        <div className="shell">
          <SectionHead
            eyebrow="Go deeper"
            title={
              <>
                <span className="display-muted">The questions people ask</span>{' '}
                before switching.
              </>
            }
            body="Comparisons, speed measurements, RAM guides, privacy and Ollama setups."
            action={{ label: 'Read the blog', href: '/blog' }}
          />
          <RelatedGrid
            items={[
              {
                label: 'Offline AI',
                title: 'Offline AI chat for Android',
                body: 'What works with Wi-Fi and mobile data off, and how to set it up in five steps.',
                href: '/use-cases/offline-ai-chat-android',
              },
              {
                label: 'Guide',
                title: 'Run a local LLM on Android',
                body: 'Model picks by RAM tier (2 GB to 12 GB+), llama.cpp setup and real Pixel 10 speeds.',
                href: '/use-cases/run-local-llm-on-android',
              },
              {
                label: 'Privacy',
                title: 'Private AI chat with no account',
                body: 'No login, no subscription, CI-blocked analytics SDKs and verifiable Strict Offline mode.',
                href: '/use-cases/private-ai-chat-no-account',
              },
              {
                label: 'Compare',
                title: 'Local ChatGPT alternative & comparisons',
                body: 'Ten honest comparisons including ChatGPT, PocketPal, Layla, Edge Gallery and Ollama.',
                href: '/compare',
              },
              {
                label: 'Use case',
                title: 'Ollama Android client',
                body: 'Connect Blorple to Ollama, LM Studio or vLLM on your laptop, homelab or phone.',
                href: '/use-cases/ollama-android-client',
              },
              {
                label: 'Benchmarks',
                title: 'Measured speed on a Pixel 10',
                body: 'Tokens per second and TTFT for five GGUF models, with the caveats.',
                href: '/benchmarks',
              },
            ]}
          />
        </div>
      </section>

      <CtaBand showNote={false} />
    </>
  );
}

/* ------------------------------------------------------------------ */
/* Features                                                            */
/* ------------------------------------------------------------------ */

export function FeaturesPage() {
  const version = getLatestVersion() ?? `v${APP_VERSION}`;
  return (
    <>
      <PageHero
        kicker="Features"
        muted="Everything a private assistant needs,"
        title=" nothing it doesn't."
        lede="Models, documents, voice and tools in one Android app that works offline."
        trail={[{ name: 'Features', path: '/features' }]}
      />
      <div className="feature-stack">
        {FEATURE_SECTIONS.map((section, index) => (
          <section
            className={`feature-row section${index % 2 ? ' flip' : ''}`}
            id={section.id}
            key={section.id}
          >
            <div className="shell feature-row-inner">
              <div className="feature-copy reveal">
                <p className="eyebrow">{section.kicker}</p>
                <h2 className="display-sm">{section.title}</h2>
                {section.body.map((paragraph) => (
                  <p key={paragraph.slice(0, 24)}>{paragraph}</p>
                ))}
              </div>
              <div className="feature-media reveal">
                {section.video ? (
                  <div className="phone">
                    <LoopVideo name={section.video} label={section.title} />
                  </div>
                ) : section.image ? (
                  <Phone src={section.image} alt={section.title} />
                ) : null}
              </div>
            </div>
          </section>
        ))}
      </div>

      <section className="section" id="workspace-tools" aria-label="Workspaces and control">
        <div className="shell">
          <SectionHead
            eyebrow="Workspaces & control"
            title={
              <>
                <span className="display-muted">Built for longer work,</span>{' '}
                and smaller phones too.
              </>
            }
            body="Projects, scheduled local checks, editable hand-off snapshots, on-demand MCP tools, Lite mode, and offline portraits."
          />
          <div className="hairline-grid">
            <article className="hairline-cell reveal">
              <span className="cell-no">01</span>
              <h3>Projects</h3>
              <p>
                Group chats, documents, a default persona and model, and project
                memory in one local workspace. RAG can search only that
                project&apos;s files, and deleting a project keeps its chats and
                files unless you choose otherwise.
              </p>
            </article>
            <article className="hairline-cell reveal">
              <span className="cell-no">02</span>
              <h3>Automations</h3>
              <p>
                Watch a web page, RSS or Atom feed, a project&apos;s files, or
                your notes every hour, every 6 hours, or daily. Background
                checks never load a model; you get a notification when something
                changed, and the summary runs while the app is open.
              </p>
            </article>
            <article className="hairline-cell reveal">
              <span className="cell-no">03</span>
              <h3>Editable hand-off snapshots</h3>
              <p>
                Long chats compact into a structured snapshot with Goal,
                Constraints, Decisions, Progress, and Open questions. Open the
                context sheet to read or edit any field; your edits survive
                later compactions.
              </p>
            </article>
            <article className="hairline-cell reveal">
              <span className="cell-no">04</span>
              <h3>Load tools when needed</h3>
              <p>
                Each turn sends built-in tools, pinned MCP tools, and up to 6
                keyword-matched MCP tools, plus a <code>find_tools</code> tool
                to reveal the rest mid-turn. Turn it off under Settings ›
                Connectors.
              </p>
            </article>
            <article className="hairline-cell reveal">
              <span className="cell-no">05</span>
              <h3>Lite mode</h3>
              <p>
                One switch in Settings caps context to 2,048 tokens and replies
                to 512 tokens, turns off tools and vision projectors, shows 4
                starter models of 1B or fewer, and holds new replies while the
                phone is hot without overwriting saved settings.
              </p>
            </article>
            <article className="hairline-cell reveal">
              <span className="cell-no">06</span>
              <h3>Inkfolk portraits &amp; Code CLI</h3>
              <p>
                Skills and subagents get deterministic offline Inkfolk SVG
                portraits. Code mode adds Background Tasks for cloud agent
                commands, a Start bridge button, and <code>blorple</code>{' '}
                commands in Termux.
              </p>
            </article>
          </div>
        </div>
      </section>

      <section className="section" aria-labelledby="under-the-hood">
        <div className="shell narrow">
          <p className="eyebrow">Under the hood</p>
          <h2 className="display-sm" id="under-the-hood">
            <span className="display-muted">The parts that matter</span> when
            you check the claims.
          </h2>
          <p className="lede">
            These are the pieces the app ships with.
          </p>
          <KeyValueTable
            headers={['Layer', 'What Blorple does']}
            rows={[
              {
                label: 'On-device runtimes',
                value:
                  'llama.cpp through llamadart (CPU by default; Android Vulkan backend is experimental and off) alongside LiteRT-LM (.litertlm).',
              },
              {
                label: 'Model formats',
                value:
                  'GGUF (including any local .gguf file you import) and LiteRT-LM (.litertlm).',
              },
              {
                label: 'Starter models',
                value:
                  '11 hand-checked GGUF models from 0.26 GB to 2.5 GB (including 4 Lite-eligible text models of 1B or fewer and 2 vision models), each pinned by byte size, SHA-256 and licence. A download that differs is rejected.',
              },
              {
                label: 'Context & Lite mode',
                value:
                  '4,096-token default on-device context (presets up to 32,768 with RAM estimates), replies up to 2,048 tokens in chat (4,096 in Code mode), editable hand-off snapshots above 75%, automatic 2,048-token low-RAM fallback, and Lite mode (2,048 context, 512-token replies, tools and vision off, hot-start thermal check).',
              },
              {
                label: 'Projects',
                value:
                  'Local project workspaces bundling chats, PDF/TXT/Markdown/CSV documents, project-scoped RAG, project memory, and a default persona and model.',
              },
              {
                label: 'Automations',
                value:
                  'Periodic background checks (hourly, every 6 hours, or daily via Android WorkManager) on a URL, RSS/Atom feed, project files, or notes. Checks never load a model; summaries run while the app is open, and Strict Offline blocks web and feed sources.',
              },
              {
                label: 'Tools & MCP',
                value:
                  'Local tools plus remote MCP servers (Streamable HTTP or SSE). On-demand discovery sends built-in, pinned, and top BM25-matched MCP tools plus find_tools each turn, with token savings shown in the context sheet.',
              },
              {
                label: 'Remote models',
                value:
                  'Ollama, LM Studio, vLLM or any OpenAI-compatible /v1 endpoint you configure, plus optional Sign in with ChatGPT.',
              },
              {
                label: 'Code mode',
                value:
                  'Connects Termux or Android Linux Terminal (AVF) over 127.0.0.1 with a 256-bit Bearer token in a mode-600 file, multi-terminal switcher, Background Tasks for bridge jobs and cloud agent commands, 5 permission modes, and blorple CLI commands. Optional cloud coding agents: Antigravity, OpenCode, Gemini CLI, Qwen Code, pi, Codex and Claude Agent.',
              },
              {
                label: 'Local API',
                value:
                  'An authenticated OpenAI-compatible server: /v1/models, /v1/chat/completions with SSE, /v1/embeddings, and a browser chat UI at /ui. Bound to loopback by default.',
              },
              {
                label: 'Documents',
                value:
                  'PDF, TXT, Markdown and CSV with keyword, semantic or hybrid retrieval, project-scoped search, and tappable source passages.',
              },
              {
                label: 'Memory & snapshots',
                value:
                  'Local memories linked to source turns in a dedicated Memory Inspector, project memory, and editable hand-off snapshots (Goal, Constraints, Decisions, Progress, Open questions).',
              },
              {
                label: 'Prompt Lab & A/B',
                value:
                  'Prompt Lab, saved templates, local prompt refinement, and side-by-side A/B model comparison.',
              },
              {
                label: 'Benchmarks',
                value:
                  'Built-in Inference Benchmark measuring tokens per second and TTFT on your phone, plus clipboard compatibility reports.',
              },
              {
                label: 'Voice',
                value:
                  'On-device transcription of recordings and audio files with SHA-256-verified Whisper Tiny (English, 42 MB, LiteRT-LM) or Qwen3-ASR 0.6B (972 MB, 30 languages, llama.cpp). Live chat dictation and hands-free voice mode use Android’s own speech service, which works offline only with an offline language pack. Text-to-speech uses the phone’s installed speech engine, or an optional on-device neural TTS model.',
              },
              {
                label: 'Network boundary',
                value:
                  'Strict Offline blocks non-loopback app-managed requests before they leave, including web and feed automations and cloud coding agents. It is an application-level boundary, not a device firewall.',
              },
              {
                label: 'Backups',
                value:
                  'Encrypted .pllm exports with AES-256-GCM and a PBKDF2-derived key covering chats, settings, memories, projects, and automations (with URL credentials stripped), validated before a restore changes live data.',
              },
              {
                label: 'Licence',
                value:
                  'MIT for the app source (including Inkfolk portraits). Models, fonts, skills and services keep their own licences and terms.',
              },
            ]}
          />
        </div>
      </section>

      <section className="section" aria-labelledby="feature-links">
        <div className="shell">
          <SectionHead
            eyebrow="Keep reading"
            title={
              <>
                <span className="display-muted">The claims,</span> with the
                evidence.
              </>
            }
            action={{ label: 'Open the docs', href: '/docs' }}
          />
          <RelatedGrid
            items={[
              {
                label: 'Docs',
                title: 'Install, models, Ollama and RAG',
                body: 'The short path from APK to your first private chat.',
                href: '/docs',
              },
              {
                label: 'Benchmarks',
                title: 'Measured tokens per second',
                body: 'One Pixel 10, five models, and an honest list of what is not measured.',
                href: '/benchmarks',
              },
              {
                label: 'Security',
                title: 'The boundary and its limits',
                body: 'What Strict Offline blocks, what loopback keeps open, and what leaves the app.',
                href: '/security',
              },
            ]}
          />
        </div>
      </section>

      <CtaBand version={version} />
    </>
  );
}

/* ------------------------------------------------------------------ */
/* Docs                                                                */
/* ------------------------------------------------------------------ */

export function DocsPage() {
  return (
    <>
      <PageHero
        kicker="Documentation"
        muted="Local AI,"
        title=" without the mystery."
        lede="Everything between installing the app and your first private chat."
        trail={[{ name: 'Docs', path: '/docs' }]}
      >
        <div className="hero-actions center-row">
          <Link className="btn-glow" href="/docs/quickstart">
            <span>Quickstart</span>
          </Link>
          <Link className="btn-ghost" href="/faq">
            Read the FAQ
          </Link>
        </div>
      </PageHero>
      <section className="section docs">
        <div className="shell docs-layout">
          <DocsToc sections={DOCS_SECTIONS} />
          <article className="docs-body">
            <section id="install">
              <p className="eyebrow">01 · Install</p>
              <h2>Install the Android build.</h2>
              <p>
                Open <Link href="/download">Downloads</Link> and choose the
                build for your phone’s architecture. Most modern phones are
                arm64-v8a. Read the signing note for the release first:
                since v1.0.60 the APKs are production-signed, and on Android 7
                or 8 an older install needs a backup and reinstall.
              </p>
              <p>
                The full step-by-step, including checksum commands, is in the{' '}
                <Link href="/docs/quickstart">quickstart</Link>.
              </p>
            </section>

            <section id="models">
              <p className="eyebrow">02 · Models</p>
              <h2>Choose how the model runs.</h2>
              <h3>On-device GGUF models</h3>
              <p>
                GGUF models run on the phone through llama.cpp. First-run setup
                and the Model Store offer a hand-checked starter list (Qwen3,
                Gemma 3, Llama 3.2, Phi-4 mini, SmolLM2, SmolVLM and more).
                Each entry has its size, SHA-256 and licence pinned, and a
                download that differs is rejected. You can also import any GGUF
                file you already have.
              </p>
              <p>
                The starter list starts around 0.26 GB for SmolLM2 360M and
                reaches about 2.5 GB for the 4B models. The app’s own model
                descriptions suggest SmolLM2 for phones with about 2 GB of RAM,
                Gemma 3 1B for 4 GB or more, and the 1.7B–4B models for 6–8 GB.
                Those are guidance notes, not measured guarantees.
              </p>
              <h3>Reasoning models</h3>
              <p>
                Thinking models such as Qwen3 reason before they answer. Standard
                chat turns allow up to 2,048 output tokens (4,096 in Code mode)
                inside a 4,096-token default context, with reasoning capped inside
                the reply budget. If a reply runs out while still thinking, the
                app says so under the reply.
              </p>
              <h3>Lite mode for 4 to 6 GB phones</h3>
              <p>
                Turn on <strong>Lite mode</strong> in <strong>Settings</strong>{' '}
                (or accept the one-time onboarding suggestion on phones reporting
                under 6 GB of RAM). Lite mode caps context to 2,048 tokens and
                replies to 512 tokens, turns off tools and local vision
                projectors, retrieves 3 RAG passages instead of 4, filters the
                starter list to 4 text-only Q4 models of 1B parameters or fewer
                (SmolLM2 360M, Qwen3 0.6B, Gemma 3 1B, Llama 3.2 1B), and blocks
                starting a new local reply or model load while the phone is
                already hot. Turning Lite mode off restores your saved session
                settings.
              </p>
              <p>
                Only five models have measured speed on one phone. See{' '}
                <Link href="/benchmarks">benchmarks</Link> before assuming a
                larger model will be usable on your device.
              </p>
            </section>

            <section id="thinking">
              <p className="eyebrow">03 · Thinking views</p>
              <h2>Pick how reasoning looks.</h2>
              <p>
                <strong>Settings › Thinking &amp; tools display</strong> offers
                three choices. <em>Automatic</em> uses the calm view for chat
                and web search and the detailed view when agent tools are on.{' '}
                <em>Simple</em> always shows a moving headline, then “Show
                thinking”. <em>Detailed</em> always shows every thought and tool
                call on a rail.
              </p>
            </section>

            <section id="ollama">
              <p className="eyebrow">04 · Ollama</p>
              <h2>Connect Ollama.</h2>
              <p>
                Start Ollama on a machine you control, pull a model, then add
                the endpoint in <strong>Settings › Providers</strong>.
                Same-device loopback is normally:
              </p>
              <pre>
                <code>http://127.0.0.1:11434</code>
              </pre>
              <p>
                Test the connection before chatting. Only use a LAN endpoint
                when you trust the host and understand the network exposure.
                Ollama’s official installers target macOS, Windows and Linux;
                Android/Termux builds are community projects. The{' '}
                <Link href="/use-cases/ollama-android-client">
                  Ollama Android client guide
                </Link>{' '}
                covers the three practical setups.
              </p>
            </section>

            <section id="projects">
              <p className="eyebrow">05 · Projects</p>
              <h2>Group work into projects.</h2>
              <p>
                Open <strong>Projects</strong> in the sidebar to create a local
                workspace with its own <strong>Chats</strong>,{' '}
                <strong>Files</strong>, and <strong>Memory</strong> tabs, or
                move an existing chat into a project from its long-press menu.
                Each project can hold a default persona and model, PDF/TXT/Markdown/CSV
                documents, and free-text project memory.
              </p>
              <p>
                Chats started inside a project inherit its default persona and
                model, include project memory alongside your global memories,
                and scope RAG retrieval to that project&apos;s documents.
                Deleting a project asks whether to keep or remove its chats and
                files; by default they are kept and unassigned.
              </p>
            </section>

            <section id="automations">
              <p className="eyebrow">06 · Automations</p>
              <h2>Check sources before spending battery.</h2>
              <p>
                Open <strong>Automations</strong> in the sidebar to watch a web
                page URL, an RSS or Atom feed, a project&apos;s files, or your
                notes every hour, every 6 hours, or daily (with an optional
                Wi-Fi-only switch).
              </p>
              <p>
                Periodic background checks run through Android WorkManager with
                a battery-not-low constraint and compare content hashes, ETags,
                last-modified headers, or seen feed item IDs without ever
                loading a model. When something changes, Blorple posts a
                notification and queues the summary; the model runs only while
                the app is open and saves the result to a chat. Web and feed
                sources follow the app&apos;s network policy and are blocked in
                Strict Offline mode. OEM battery managers and Android Doze can
                delay periodic background checks on some phones.
              </p>
            </section>

            <section id="tools-snapshots">
              <p className="eyebrow">07 · Tools &amp; snapshots</p>
              <h2>Keep prompts small in long chats.</h2>
              <h3>Load tools when needed</h3>
              <p>
                <strong>Load tools when needed</strong> is on by default under{' '}
                <strong>Settings › Connectors</strong>. Instead of sending every
                MCP tool schema on every turn, Blorple sends built-in tools, any
                pinned MCP tools, and up to 6 BM25 keyword-matched MCP tools
                (3 in Lite mode), plus a <code>find_tools</code> tool that can
                search and reveal other permitted MCP tools mid-turn within the
                5-iteration tool loop. Strict Offline and tool permissions still
                apply, and the context sheet shows how many tool tokens were
                saved. Turn the switch off to send every enabled MCP tool every
                turn.
              </p>
              <h3>Editable hand-off snapshots</h3>
              <p>
                When a long conversation compacts, Blorple builds a structured
                snapshot with <strong>Goal</strong>, <strong>Constraints</strong>,{' '}
                <strong>Decisions</strong>, <strong>Progress</strong>, and{' '}
                <strong>Open questions</strong>, injected as a bounded{' '}
                <code>### HANDOFF</code> block. Open the context sheet to read
                or edit any section; fields you edit are preserved across later
                compactions. Older plain-text rolling summaries migrate
                automatically into Progress without losing content.
              </p>
            </section>

            <section id="knowledge">
              <p className="eyebrow">08 · Documents</p>
              <h2>Work with your documents.</h2>
              <p>
                The Knowledge Base reads text PDFs, TXT, Markdown and CSV, both
                globally and inside a project&apos;s Files tab. Keyword
                retrieval works without an embedding model; semantic and hybrid
                retrieval need a compatible one. Answers cite the document, page
                and passage they came from.
              </p>
              <p>
                On-device OCR uses the bundled ML Kit Latin recognizer. The
                scanned-PDF path is implemented and unit tested, but it has not
                been verified on a physical phone. Files that cannot be read
                are reported, never silently accepted. Source chips show the
                passages given to the model, not proof that the model used
                them.
              </p>
            </section>

            <section id="voice">
              <p className="eyebrow">09 · Voice</p>
              <h2>Dictate, talk, or transcribe.</h2>
              <p>
                Tap the microphone in the composer to dictate. With the
                composer empty, the round voice button opens a hands-free
                conversation. Both use Android’s own speech service, not
                Whisper, and work offline only when that service has an offline
                language pack installed. Text-to-speech uses your phone’s
                installed speech engine, which may have its own network
                behaviour.
              </p>
              <p>
                To transcribe recordings and audio files on the phone, open
                Settings › Audio &amp; Speech and download SHA-256-verified
                Whisper Tiny (English, 42 MB, LiteRT-LM) or Qwen3-ASR 0.6B
                (972 MB, 30 languages, llama.cpp). Voice quality, barge-in and
                Bluetooth behaviour have limited physical-phone verification, so
                try a short recording before relying on them.
              </p>
            </section>

            <section id="privacy">
              <p className="eyebrow">10 · Network boundary</p>
              <h2>Set the network boundary.</h2>
              <p>
                Strict Offline blocks app-managed requests to anything but your
                own device before Blorple makes them. Loopback stays available,
                so a local Ollama or Termux bridge works. Hugging Face
                discovery, web search, web and feed automations, cloud coding
                agents, GitHub skill installs, update checks and remote
                inference only use the network when you turn them on, and{' '}
                <code>find_tools</code> only reveals tools allowed under the
                active policy.
              </p>
              <p>
                This is an application-level boundary, not an OS firewall. A
                browser, email composer or package installer you hand an action
                to is outside Blorple’s transport. Read the{' '}
                <Link href="/security">security page</Link> for the full model.
              </p>
            </section>

            <section id="backup">
              <p className="eyebrow">11 · Backups</p>
              <h2>Back up what matters.</h2>
              <p>
                <code>.pllm</code> backups use password-derived authenticated
                encryption and include chats, settings, memories, projects, and
                automations (with any embedded URL credentials stripped before
                export). Older backups still import cleanly. Restore checks the
                archive before it changes any live data, and rolls back if a
                step fails. An OS or process kill during low-level file
                replacement still cannot provide a database-wide ACID guarantee,
                so keep an export you trust.
              </p>
            </section>

            <section id="evidence">
              <p className="eyebrow">Source of truth</p>
              <h2>Read the evidence.</h2>
              <ul className="link-list">
                <li>
                  <Link href="/changelog">
                    Release notes, version by version →
                  </Link>
                </li>
                <li>
                  <Link href="/benchmarks">Measured device speed →</Link>
                </li>
                <li>
                  <Link href="/security">Security model →</Link>
                </li>
                <li>
                  <a
                    href={`${GITHUB_REPO}/blob/main/docs/KNOWN_LIMITATIONS.md`}
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    Known limitations ↗
                  </a>
                </li>
                <li>
                  <a
                    href={`${GITHUB_REPO}/blob/main/SECURITY.md`}
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    Security policy ↗
                  </a>
                </li>
                <li>
                  <a
                    href={`${GITHUB_REPO}/blob/main/CONTRIBUTING.md`}
                    target="_blank"
                    rel="noopener noreferrer"
                  >
                    Contributor guide ↗
                  </a>
                </li>
              </ul>
            </section>
          </article>
        </div>
      </section>
    </>
  );
}

/* ------------------------------------------------------------------ */
/* Quickstart                                                          */
/* ------------------------------------------------------------------ */

export function QuickstartPage() {
  return (
    <>
      <PageHero
        kicker="Quickstart"
        muted="From APK to first answer,"
        title=" without an account."
        lede="Pick the right APK, verify it, load a model and chat in airplane mode."
        trail={[
          { name: 'Docs', path: '/docs' },
          { name: 'Quickstart', path: '/docs/quickstart' },
        ]}
      />
      <section className="section">
        <div className="shell narrow">
          <Prose>
            <p>
              GitHub APKs have been signed with the Blorple production key since
              v1.0.60. An invite-only Google Play beta is also available; request
              access on the <Link href="/beta">beta page</Link>. There is no public
              Play listing. Android will warn when you install the GitHub APK
              directly. The package ID changed to app.blorple.android in v1.0.65,
              so the first Blorple install sits beside PocketLLM Lite v1.0.64 and
              earlier. Export a .pllm backup from the old app, install Blorple,
              then import the backup.
            </p>

            <h2>What you need</h2>
            <ul>
              <li>An Android 7.0 (API 24) phone or newer.</li>
              <li>
                An arm64-v8a phone for on-device models. The x86_64 build runs
                in emulators and on x86 hardware; the armeabi-v7a build has no
                native model runtime and only works with remote servers,
                documents and OCR.
              </li>
              <li>
                Free storage for the app (about 54–160 MB, depending on the
                ABI) plus one model (0.26–2.5 GB).
              </li>
              <li>
                A temporary internet connection to download the APK and model.
                After that, chats can run entirely offline.
              </li>
            </ul>

            <h2>1. Download the right APK</h2>
            <p>
              Open <Link href="/download">Downloads</Link>. Most phones from
              the last few years are <strong>arm64-v8a</strong>. If you are
              unsure, check an app such as Device Info or run{' '}
              <code>adb shell getprop ro.product.cpu.abi</code> with USB
              debugging. The download page lists the size and full SHA-256 for
              every asset.
            </p>
            <div className="article-figure">
              <Phone
                src="model-store"
                alt="Blorple Model Store showing verified starter models with sizes and licences"
              />
              <span>The Model Store after first launch.</span>
            </div>

            <h2>2. Verify the checksum</h2>
            <p>
              Download <code>SHA256SUMS.txt</code> from the same release, then
              compare it with the file you downloaded. The full digest is also
              printed on the download page.
            </p>
            <pre>
              <code>{`# Windows PowerShell
Get-FileHash .\\${APK_FILE} -Algorithm SHA256

# macOS or Linux
shasum -a 256 ${APK_FILE}`}</code>
            </pre>
            <p>
              If the digest does not match, delete the file and download it
              again. Do not install it.
            </p>

            <h2>3. Install the APK</h2>
            <p>
              Open the downloaded file. Android will ask permission for the app
              you used to open it (Files, Chrome, or another file manager) to
              install unknown apps. Allow it for that app only, install
              Blorple, then turn the permission back off if you do not
              need it.
            </p>
            <p>
              Blorple releases from v1.0.65 onward use the app.blorple.android
              package and update one another normally. They do not update
              PocketLLM Lite v1.0.64 or earlier because the application ID
              changed. Export a <code>.pllm</code> backup in the old app (Settings,
              Chats &amp; Local Data), install Blorple alongside it, import the
              backup, and confirm your chats are present before removing the
              old app. The invite-only Play build is signed by Google Play;
              stay on the same distribution channel when updating. To check the
              GitHub APK signer, run <code>apksigner verify --print-certs</code>{' '}
              and compare the SHA-256 with the fingerprint in{' '}
              <a href="https://github.com/blorpleapp/blorple/blob/main/SECURITY.md">
                SECURITY.md
              </a>
              .
            </p>

            <h2>4. Pick a model that fits</h2>
            <p>
              On first launch, the setup sheet offers on-device llama.cpp
              models, a local Ollama server, an OpenAI-compatible server, and
              an import for a local <code>.gguf</code> file. For a first chat,
              choose a small model:
            </p>
            <ul>
              <li>
                <strong>SmolLM2 360M</strong>: about 0.26 GB, for phones with
                roughly 2 GB of RAM. The quickest way to see the app work.
              </li>
              <li>
                <strong>Qwen3 0.6B</strong>: about 0.38 GB, small and
                multilingual. The measured Pixel 10 median was 18.8 tok/s.
              </li>
              <li>
                <strong>Gemma 3 1B or Llama 3.2 1B</strong>: about 0.77 GB,
                better writing. The app suggests 4 GB of RAM or more.
              </li>
              <li>
                <strong>Qwen3 1.7B</strong>: about 1.1 GB, a step up in
                reasoning. The app suggests 6 GB; the Pixel 10 median was 14.9
                tok/s.
              </li>
            </ul>
            <p>
              The 3B and 4B models are 2–2.5 GB and want 6–8 GB of RAM. They
              have not been speed-tested by the project, so install one only
              if you accept that.
            </p>

            <h2>5. Start your first chat</h2>
            <p>
              Wait for the model to finish downloading and verifying, then open
              a new chat. Ask something short. The first reply is slower
              because the model is loading; later replies reuse the warm model.
              A reasoning model may show a thinking rail before the answer.
            </p>
            <div className="article-figure">
              <Phone
                src="new-chat-bloom"
                alt="Blorple new chat screen with a serif greeting and three starter prompts"
              />
              <span>A new chat, with the model already on the phone.</span>
            </div>

            <h2>6. Prove it is offline</h2>
            <p>
              Turn on airplane mode, disable Wi-Fi, and send another message.
              A local model keeps answering. You can also enable{' '}
              <strong>Strict Offline</strong> in Settings: it blocks
              non-loopback app traffic before the request is made. Loopback
              stays open so a local Ollama server still works.
            </p>
            <p>
              Things that will stop working offline: model downloads, Hugging
              Face search, web search, GitHub skill installs and update
              checks. Those are separate, visible actions, not background
              traffic.
            </p>

            <h2>Troubleshooting</h2>
            <h3>The app closes or the model will not load</h3>
            <p>
              The model may be too large for available RAM. Close other apps,
              turn on <strong>Lite mode</strong> in Settings (caps context to
              2,048 tokens and replies to 512 tokens, and turns off tools and
              vision projectors), try a smaller quantization (Q4_K_M is the
              starter default), or choose a smaller model. Low-RAM phones are
              the least tested case.
            </p>
            <h3>The download keeps failing</h3>
            <p>
              Downloads need huggingface.co. A killed app can leave a partial
              file; retry and it resumes. Starter downloads and speech models
              are checked against a pinned size and SHA-256 before install.
            </p>
            <h3>Answers stop mid-thought</h3>
            <p>
              Reasoning models can use their reply budget while thinking (up to
              2,048 tokens in standard chat, or 512 in Lite mode). The app says
              so under the reply. Ask a narrower question or switch to a
              non-reasoning model.
            </p>
            <h3>Ollama will not connect</h3>
            <p>
              Check that the server is running, the host and port are reachable
              from the phone, and the endpoint is HTTP or HTTPS as configured.
              Test the connection in Settings before sending a prompt. See the{' '}
              <Link href="/use-cases/ollama-android-client">
                Ollama Android guide
              </Link>
              .
            </p>

            <h2>Where your data lives</h2>
            <p>
              Chats, projects, automations, settings, imported documents,
              indexes, memories and notes are stored in the app sandbox on the
              phone. API keys use platform secure storage. Backups are
              encrypted <code>.pllm</code> files you create and choose where to
              save. There is no Blorple account and no developer-hosted copy of
              your chats.
            </p>
          </Prose>
        </div>
      </section>
      <CtaBand
        title="Free and open source."
        body="Every build and its checksum are on the download page."
        version={getLatestVersion()}
      />
    </>
  );
}

/* ------------------------------------------------------------------ */
/* Download                                                            */
/* ------------------------------------------------------------------ */

export function DownloadPage() {
  const latest = getLatestApkRelease();
  const { newest, total } = newestReleases();
  const version = latest?.tag_name ?? `v${APP_VERSION}`;
  const apks = (latest?.assets ?? []).filter((asset) =>
    /\.apk$/i.test(asset.name)
  );
  const arm64 =
    apks.find((asset) => /arm64/i.test(asset.name)) ??
    (latest ? universalAPK(latest) : null);
  const armv7 = apks.find((asset) => /armeabi/i.test(asset.name));
  const x86 = apks.find((asset) => /x86_64/i.test(asset.name));
  const sums = (latest?.assets ?? []).find((asset) =>
    /sha256/i.test(asset.name)
  );

  return (
    <>
      <PageHero
        kicker="Download"
        muted={`Blorple ${version.replace(/^v/, '')}`}
        title=" for Android."
        lede="The current version. Free, MIT licensed, no account. Most phones need the arm64 build."
        trail={[{ name: 'Download', path: DOWNLOAD_PATH }]}
      >
        <div className="pill-row">
          <span className="pill">{version}</span>
          <span className="pill">{ANDROID_MIN}+</span>
          <span className="pill">No account</span>
          <span className="pill">No ads</span>
        </div>
      </PageHero>

      <section className="section-tight">
        <div className="shell">
          <p className="muted-note" style={{ maxWidth: 680 }}>
            GitHub release APKs are signed with the Blorple production key
            used since v1.0.60. The package ID changed to app.blorple.android
            in v1.0.65: export a .pllm backup from PocketLLM Lite v1.0.64 or
            earlier, install Blorple as a separate app, then import the backup.
            Later GitHub releases update the Blorple package normally. The
            invite-only Google Play beta is signed separately, so keep to one
            distribution channel. Verify the SHA-256 before installing.
          </p>

          <div className="download-primary">
            <div className="download-panel primary">
              <p className="eyebrow">Recommended</p>
              <h2>arm64-v8a</h2>
              <p className="muted-note">
                Most Android phones from the last several years. Includes the
                llama.cpp and LiteRT-LM runtimes for on-device models.
              </p>
              <span className="asset-name">
                {arm64?.name ?? 'No arm64 APK in this release'}
              </span>
              {arm64 ? (
                <>
                  <span className="muted-note">
                    {formatBytes(arm64.size)} · {version}
                  </span>
                  <code className="asset-digest">{arm64.digest}</code>
                  <a
                    className="btn-glow"
                    href={arm64.browser_download_url}
                    rel="noopener noreferrer"
                  >
                    <span>Download arm64 APK</span>
                  </a>
                </>
              ) : (
                <Link className="btn-glow" href={GITHUB_REPO}>
                  <span>Open GitHub releases</span>
                </Link>
              )}
              <p className="muted-note" style={{ marginTop: 14 }}>
                Not sure? Check <code>ro.product.cpu.abi</code> or a device-info
                app. If it says arm64-v8a, this is the build.
              </p>
            </div>

            <div className="download-panel">
              <p className="eyebrow">Other builds</p>
              <h2>Pick by architecture</h2>
              <ul>
                <li>
                  <strong>armeabi-v7a</strong>: older 32-bit phones. No native
                  model runtime: use Ollama or another server, documents and
                  OCR.
                </li>
                <li>
                  <strong>x86_64</strong>: Android emulators and x86 devices.
                  Includes llama.cpp; it was tested on an Android 14 emulator
                  at about 12 tok/s on a desktop CPU.
                </li>
              </ul>
              <div className="download-links">
                {armv7 ? (
                  <a
                    className="btn-outline small"
                    href={armv7.browser_download_url}
                    rel="noopener noreferrer"
                  >
                    ARMv7 · {formatBytes(armv7.size)}
                  </a>
                ) : null}
                {x86 ? (
                  <a
                    className="btn-outline small"
                    href={x86.browser_download_url}
                    rel="noopener noreferrer"
                  >
                    x86_64 · {formatBytes(x86.size)}
                  </a>
                ) : null}
                {sums ? (
                  <a
                    className="btn-outline small"
                    href={sums.browser_download_url}
                    rel="noopener noreferrer"
                  >
                    SHA256SUMS.txt
                  </a>
                ) : null}
              </div>
              <p className="muted-note" style={{ marginTop: 16 }}>
                Published {latest ? formatDateUTC(latest.published_at) : 'soon'}.
                Track GitHub APKs in{' '}
                <a
                  href={`${GITHUB_REPO}/blob/main/obtainium.json`}
                  target="_blank"
                  rel="noopener noreferrer"
                >
                  Obtainium ↗
                </a>
                .
              </p>
            </div>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Install"
              title={
                <>
                  <span className="display-muted">Five steps,</span> no account.
                </>
              }
              action={{ label: 'Full quickstart', href: '/docs/quickstart' }}
            />
            <ol className="step-list">
              <li>
                <strong>Download the APK and SHA256SUMS.txt.</strong>
                Use the same release for both. The download page prints the
                full digest for every asset.
              </li>
              <li>
                <strong>Verify the file.</strong>
                On Windows, run{' '}
                <code>{`Get-FileHash .\\${APK_FILE} -Algorithm SHA256`}</code>.
                On macOS or Linux, run{' '}
                <code>shasum -a 256 {APK_FILE}</code>. If it
                differs, delete the file and download again.
              </li>
              <li>
                <strong>Allow installs for your file manager.</strong>
                Android asks which app may install unknown apps. Grant it for
                the file manager or browser you used, then install. Turn the
                permission back off afterwards if you do not need it.
              </li>
              <li>
                <strong>Open the app and pick a small model.</strong>
                SmolLM2 360M or Qwen3 0.6B are the safest first downloads.
                Larger models need more RAM and have not all been speed-tested.
              </li>
              <li>
                <strong>Turn on airplane mode and chat.</strong>
                A local model keeps answering with no network. Strict Offline
                makes the boundary explicit for every app-managed request.
              </li>
            </ol>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="Compatibility"
              title={
                <>
                  <span className="display-muted">What each build</span> can do.
                </>
              }
            />
            <div className="table-wrap">
              <table className="data-table">
                <thead>
                  <tr>
                    <th scope="col">Build</th>
                    <th scope="col">On-device llama.cpp</th>
                    <th scope="col">On-device LiteRT-LM</th>
                    <th scope="col">Remote servers</th>
                    <th scope="col">Best for</th>
                  </tr>
                </thead>
                <tbody>
                  <tr>
                    <th scope="row">arm64-v8a</th>
                    <td className="yes">Yes</td>
                    <td className="yes">Yes</td>
                    <td className="yes">Yes</td>
                    <td>Most modern phones; the recommended build.</td>
                  </tr>
                  <tr>
                    <th scope="row">x86_64</th>
                    <td className="yes">Yes</td>
                    <td className="no">No</td>
                    <td className="yes">Yes</td>
                    <td>Android emulators and x86 hardware.</td>
                  </tr>
                  <tr>
                    <th scope="row">armeabi-v7a</th>
                    <td className="no">No</td>
                    <td className="no">No</td>
                    <td className="yes">Yes</td>
                    <td>
                      Older 32-bit phones that only need remote models,
                      documents and OCR.
                    </td>
                  </tr>
                </tbody>
              </table>
            </div>
            <p className="muted-note" style={{ marginTop: 14 }}>
              Minimum: {ANDROID_MIN}. GPU acceleration is off by default: the
              Android Vulkan backend is experimental, and CPU is the thermally
              safer choice. The 4,096-token context costs memory; low-RAM
              phones are the least tested case.
            </p>
          </div>

          <div className="section" style={{ paddingBottom: 0 }}>
            <SectionHead
              eyebrow="All releases"
              title={
                <>
                  <span className="display-muted">What changed,</span> and older
                  versions.
                </>
              }
              body="Take the current version unless you have a reason to go back. A newer version can't be replaced by an older one without uninstalling, so make a backup first."
            />
            <ReleaseBrowser releases={newest} total={total} />
            <p className="muted-note" style={{ marginTop: 24 }}>
              Prefer GitHub?{' '}
              <a
                href={`${GITHUB_REPO}/releases`}
                target="_blank"
                rel="noopener noreferrer"
              >
                Open the releases page ↗
              </a>
            </p>
          </div>
        </div>
      </section>
    </>
  );
}

/* ------------------------------------------------------------------ */
/* Changelog                                                           */
/* ------------------------------------------------------------------ */

export function ChangelogPage() {
  const { newest, total } = newestReleases();
  return (
    <>
      <PageHero
        kicker="Changelog"
        muted="What changed,"
        title=" release by release."
        lede="Every published version, newest first."
        trail={[{ name: 'Changelog', path: '/changelog' }]}
      />
      <section className="section-tight">
        <div className="shell narrow">
          <ReleaseBrowser releases={newest} total={total} variant="timeline" />
          <p className="muted-note" style={{ marginTop: 28 }}>
            Looking for a download?{' '}
            <Link href="/download">Open the download page</Link>.
          </p>
        </div>
      </section>
    </>
  );
}
