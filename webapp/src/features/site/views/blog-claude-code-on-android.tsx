import Link from 'next/link';
import { BlogArticle } from './blog';
import { GITHUB_REPO } from '../config';
import { CopyCommandBox } from '../copy-command-box';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const CLAUDE_SETUP_DOCS = 'https://code.claude.com/docs/en/setup';
const CLAUDE_AUTH_DOCS = 'https://code.claude.com/docs/en/authentication';
const CLAUDE_REMOTE_DOCS = 'https://code.claude.com/docs/en/remote-control';
const TERMUX_GITHUB = 'https://github.com/termux/termux-app/releases';
const TERMUX_FDROID = 'https://f-droid.org/en/packages/com.termux/';

const CLAUDE_CODE_ANDROID_FAQ = [
  {
    question: 'Does Anthropic officially support Claude Code on Android?',
    answer:
      'No. Anthropic lists macOS 13.0+, Windows 10 1809+ or Windows Server 2019+, Ubuntu 20.04+, Debian 10+, and Alpine Linux 3.19+. Android and Termux are not officially supported, though you can run the linux-arm64 build inside a Debian proot-distro container or drive a computer session with Remote Control.',
  },
  {
    question: 'Do I need a paid Claude plan to run Claude Code on Android?',
    answer:
      'Yes, or a Claude Console account with pre-paid API credits. Claude Code works with Claude Pro, Max, Ultra, Team, and Enterprise subscriptions, ANTHROPIC_API_KEY billing, or third-party clouds (Amazon Bedrock, Google Cloud Agent Platform, Microsoft Foundry). Free claude.ai plans do not include Claude Code, and Remote Control does not support API keys.',
  },
  {
    question: 'Why does Claude Code need a Debian container in Termux?',
    answer:
      'Anthropic ships Claude Code as a native binary via per-platform npm optional dependencies for macOS, Windows, and glibc or musl Linux (including linux-arm64). Plain Termux uses Android Bionic instead of standard Linux, so there is no matching binary. A 64-bit Debian proot-distro container provides the Linux userland without root.',
  },
  {
    question: 'Does Blorple read or store my Claude sign-in?',
    answer:
      'No. When you run claude auth login, Claude keeps its own sign-in inside the CLI environment. Blorple only runs claude auth status to check readiness and never reads or stores that login. If you enter an ANTHROPIC_API_KEY, the setup script saves it locally at mode 0600 in ~/.config/blorple-bridge/agent.env.',
  },
  {
    question: 'When should I use Claude Code Remote Control instead of Termux?',
    answer:
      'Use Remote Control when your repository, build tools, or MCP servers live on a computer that stays on, and you have a Pro, Max, Ultra, Team, or Enterprise plan. Use Termux with Debian and Blorple when you want the repo and CLI on the phone, or when you authenticate with ANTHROPIC_API_KEY.',
  },
];

export function ClaudeCodeOnAndroidPost() {
  return (
    <BlogArticle
      path="/blog/claude-code-on-android"
      kicker="Guide"
      muted="Claude Code on Android: "
      title="run the official CLI in Termux, or control your PC from your phone."
      breadcrumb="Claude Code on Android"
      lede="Running Claude Code on Android is not officially supported by Anthropic, yet two clean routes work today: run the official CLI in a Termux Debian container with Blorple, or control a PC session remotely."
      published="2026-12-14"
      schemaTitle="Claude Code on Android: Termux Debian Setup, Plans & Remote Control"
      schemaDescription="Anthropic does not officially list Android for Claude Code. Run the official CLI on a 64-bit phone in a Termux Debian container with Blorple, or drive a computer session with Remote Control."
      relatedPaths={[
        '/blog/mobile-coding-agents-setup',
        '/blog/cloud-coding-agents-on-android',
        '/blog/ai-coding-agent-on-android-termux',
        '/blog/strict-offline-is-not-airplane-mode',
      ]}
      sources={[
        {
          label: 'Claude Code system requirements and setup (Anthropic)',
          href: CLAUDE_SETUP_DOCS,
        },
        {
          label: 'Claude Code authentication and plans (Anthropic)',
          href: CLAUDE_AUTH_DOCS,
        },
        {
          label: 'Claude Code Remote Control (Anthropic)',
          href: CLAUDE_REMOTE_DOCS,
        },
        {
          label: 'Termux releases on GitHub',
          href: TERMUX_GITHUB,
        },
        {
          label: 'Termux on F-Droid',
          href: TERMUX_FDROID,
        },
      ]}
      ctaTitle="Run Claude Code alongside local models on Android."
      ctaBody="Blorple 1.0.67 connects to blorple-bridge 1.3.0 in Termux for Claude Agent while keeping local GGUF and LiteRT-LM models offline by default. Free, MIT, no account."
    >
      <JsonLd data={faqPage(CLAUDE_CODE_ANDROID_FAQ)} />
      <Prose>
        <p>
          Anthropic does not list Android on its Claude Code requirements page.
          You can still run <strong>Claude Code on Android</strong> in two
          clean ways without rooting your phone: install the official CLI inside
          a 64-bit Debian container in Termux (paired with Blorple 1.0.67), or
          keep Claude Code on your computer and drive it from your phone using
          Anthropic&apos;s Remote Control.
        </p>
        <p>
          Which route fits depends on where your code lives and how you pay for
          Claude. Below are Anthropic&apos;s official requirements, why plain
          Termux hits a wall, the exact Termux setup commands, and the limits on
          phone battery, heat, and storage.
        </p>

        <h2>What Anthropic officially supports (and which plans work)</h2>
        <p>
          On the{' '}
          <a href={CLAUDE_SETUP_DOCS} target="_blank" rel="noopener noreferrer">
            Claude Code setup page
          </a>
          , Anthropic lists these requirements:
        </p>
        <ul>
          <li>
            <strong>Operating systems:</strong> macOS 13.0+, Windows 10 1809+ or
            Windows Server 2019+ (native or WSL), Ubuntu 20.04+, Debian 10+, and
            Alpine Linux 3.19+.
          </li>
          <li>
            <strong>Hardware and network:</strong> 4 GB+ RAM, an x64 or ARM64
            processor, and an active internet connection.
          </li>
          <li>
            <strong>Android:</strong> not listed as a supported operating
            system.
          </li>
        </ul>
        <p>
          You also need an eligible account. Per Anthropic&apos;s{' '}
          <a href={CLAUDE_AUTH_DOCS} target="_blank" rel="noopener noreferrer">
            authentication documentation
          </a>
          , Claude Code works with a paid <strong>Claude Pro, Max, Ultra,
          Team, or Enterprise</strong> subscription on <code>claude.ai</code>, a{' '}
          <strong>Claude Console</strong> account with pre-paid API credits (
          <code>ANTHROPIC_API_KEY</code>), or a supported third-party cloud
          provider (Amazon Bedrock, Google Cloud&apos;s Agent Platform, or
          Microsoft Foundry). Free <code>claude.ai</code> plans do not include
          Claude Code.
        </p>
        <p>
          On desktop Linux, macOS, and Windows, Anthropic recommends its native
          installer (<code>curl -fsSL https://claude.ai/install.sh | bash</code>{' '}
          on Linux and macOS), or package managers such as Homebrew, WinGet,
          apt, dnf, and apk. Anthropic also publishes a global npm package (
          <code>npm install -g @anthropic-ai/claude-code@latest</code>,
          requiring Node.js 18 or newer).
        </p>
        <p>
          That npm detail explains why plain Termux hits a wall. Anthropic&apos;s
          setup page notes that the npm package downloads the same native binary
          via optional dependencies for <code>darwin-arm64</code>,{' '}
          <code>darwin-x64</code>, <code>linux-x64</code>,{' '}
          <code>linux-arm64</code>, <code>linux-x64-musl</code>,{' '}
          <code>linux-arm64-musl</code>, <code>win32-x64</code>, and{' '}
          <code>win32-arm64</code>. Plain Termux uses Android Bionic instead of
          glibc or musl Linux, so no official Android binary exists. A 64-bit
          Debian container gives the CLI the standard <code>linux-arm64</code>{' '}
          userland it expects.
        </p>

        <h2>Three ways to use Claude Code on Android</h2>
        <p>
          Every setup for Claude Code on a phone falls into one of three routes.
          Compare them before spending storage or battery on the wrong one.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Comparison of plain Termux, Termux with a Debian proot-distro
            container, and Claude Code Remote Control on Android.
          </caption>
          <thead>
            <tr>
              <th scope="col">Route</th>
              <th scope="col">Where code runs</th>
              <th scope="col">Auth supported</th>
              <th scope="col">Official status</th>
              <th scope="col">Best for</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Plain Termux (no container)</th>
              <td>Phone (Android Bionic userland)</td>
              <td>N/A without unsupported workarounds</td>
              <td>Not supported; no Android binary in npm package</td>
              <td>Not recommended for Claude Code</td>
            </tr>
            <tr>
              <th scope="row">Termux + Debian proot-distro (via Blorple)</th>
              <td>Phone (64-bit Debian container)</td>
              <td>Claude subscription (<code>claude auth login</code>) or <code>ANTHROPIC_API_KEY</code></td>
              <td>Unofficial host, runs unmodified <code>linux-arm64</code> CLI</td>
              <td>Coding directly on the phone without needing a PC online</td>
            </tr>
            <tr>
              <th scope="row">Anthropic Remote Control</th>
              <td>Your Mac, Linux, or Windows PC</td>
              <td>Pro, Max, Ultra, Team, or Enterprise only (no API keys)</td>
              <td>Official Anthropic feature</td>
              <td>Heavy repos, local Docker/MCP tools, and long builds while away from your desk</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          If you keep a computer running, Anthropic&apos;s{' '}
          <a
            href={CLAUDE_REMOTE_DOCS}
            target="_blank"
            rel="noopener noreferrer"
          >
            Remote Control
          </a>{' '}
          is easiest on your phone battery. Start a session on your computer
          with <code>claude remote-control</code>,{' '}
          <code>claude --remote-control</code>, or <code>/remote-control</code>{' '}
          inside an active session, then connect from the Claude Android app or{' '}
          <code>claude.ai/code</code>. Your files and MCP servers stay on the
          computer, which must stay awake and online, and you need a paid
          subscription rather than an API key.
        </p>
        <p>
          If you want your repo and the Claude CLI on the phone, or you use{' '}
          <code>ANTHROPIC_API_KEY</code>, follow the Termux Debian setup below.
          On Android phones with the built-in Linux Terminal (AVF Debian VM),
          the same script detects Debian directly and skips{' '}
          <code>proot-distro</code>.
        </p>

        <h2>Install Claude Code in Termux with Blorple</h2>
        <p>
          <strong>Blorple 1.0.67</strong> does not bundle Claude Code or any
          other coding binary inside the Android APK. Instead, Code mode talks
          to a small local bridge (<code>blorple-bridge</code> 1.3.0) running in
          Termux on the same phone at <code>127.0.0.1:8765</code>. That keeps
          the app lightweight and lets you run Anthropic&apos;s unmodified CLI
          with approval cards, diffs, and session controls on top.
        </p>
        <p>Before you start, check four prerequisites:</p>
        <ul>
          <li>
            <strong>64-bit Android phone:</strong> Claude Code requires a 64-bit
            (<code>arm64</code> or <code>x86_64</code>) device. The setup script
            skips Claude on 32-bit ARM phones.
          </li>
          <li>
            <strong>Termux from F-Droid or GitHub:</strong> install Termux from{' '}
            <a href={TERMUX_FDROID} target="_blank" rel="noopener noreferrer">
              F-Droid
            </a>{' '}
            or{' '}
            <a href={TERMUX_GITHUB} target="_blank" rel="noopener noreferrer">
              GitHub releases
            </a>
            , not the outdated Google Play Store build. The setup script checks
            for Play Store Termux and warns you if it finds it.
          </li>
          <li>
            <strong>Blorple 1.0.67 installed:</strong> grab the APK from the{' '}
            <Link href="/download">Blorple download page</Link> or{' '}
            <a href={GITHUB_REPO} target="_blank" rel="noopener noreferrer">
              GitHub
            </a>
            .
          </li>
          <li>
            <strong>Claude access:</strong> an eligible Claude subscription or
            an <code>ANTHROPIC_API_KEY</code>.
          </li>
        </ul>
        <p>
          Open Termux directly (do not run this inside a proot shell) and run
          the installer:
        </p>
      </Prose>

      <CopyCommandBox
        command="curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh && bash ~/blorple-setup.sh"
        title="Termux: install blorple-bridge and Claude Code"
      />

      <Prose>
        <p>
          Pick <strong>Claude Agent</strong> when the script asks which coding
          agents to install. Here is what the script does automatically:
        </p>
        <ol>
          <li>
            Downloads <code>blorple-bridge</code> 1.3.0 and verifies its SHA-256
            checksum before placing it in <code>~/.local/bin</code>.
          </li>
          <li>
            Installs <code>proot-distro</code> and sets up a Debian container in
            Termux, then installs SHA-256-verified official Node.js 20 or newer
            inside Debian.
          </li>
          <li>
            Installs <code>@anthropic-ai/claude-code</code> with{' '}
            <code>npm</code> inside the Debian container.
          </li>
          <li>
            Walks you through Claude sign-in or pasting an API key.
          </li>
          <li>
            Takes a Termux wake lock, starts the bridge on{' '}
            <code>127.0.0.1:8765</code>, and opens the pairing link back to
            Blorple.
          </li>
        </ol>
        <p>
          Already paired <code>blorple-bridge</code> earlier and only want to
          add Claude Code now? Run the agents-only flag so the running bridge is
          left untouched:
        </p>
      </Prose>

      <CopyCommandBox
        command="bash ~/blorple-setup.sh --agents-only --agents claude"
        title="Add only Claude Agent to an existing setup"
      />

      <Prose>
        <p>
          When a new bridge release ships later, update the binary without
          re-installing agents or re-pairing:
        </p>
      </Prose>

      <CopyCommandBox
        command="bash ~/blorple-setup.sh --update"
        title="Update blorple-bridge later"
      />

      <Prose>
        <p>
          If you want other coding CLIs alongside Claude, see the{' '}
          <Link href="/blog/mobile-coding-agents-setup">
            mobile coding agents setup guide
          </Link>
          . For the loopback relay design and security model, read{' '}
          <Link href="/blog/cloud-coding-agents-on-android">
            cloud coding agents on Android
          </Link>
          .
        </p>

        <h2>Sign-in, privacy boundaries, and permission modes</h2>
        <p>
          Claude keeps its own authentication. During setup, sign in with your
          Claude subscription (<code>claude auth login</code> opens the
          phone&apos;s browser so you can log in and paste the code if
          prompted), or paste an <code>ANTHROPIC_API_KEY</code>, saved locally
          at mode <code>0600</code> in{' '}
          <code>~/.config/blorple-bridge/agent.env</code>. Blorple only runs{' '}
          <code>claude auth status</code> and never reads or stores your Claude
          login.
        </p>
        <p>
          Claude Agent runs Anthropic&apos;s official CLI and is labeled{' '}
          <strong>Leaves this phone</strong>. Your prompts and any code Claude
          reads go to Anthropic. Turning on <strong>Strict Offline</strong>{' '}
          blocks it (see{' '}
          <Link href="/blog/strict-offline-is-not-airplane-mode">
            how Strict Offline works
          </Link>
          ). For offline work with zero cloud traffic, switch to a local GGUF (
          <code>llama.cpp</code>) or LiteRT-LM (<code>.litertlm</code>) model in
          Blorple, or connect to Ollama on your own network.
        </p>
        <p>
          Inside Code mode, Blorple lets you pick how much autonomy Claude gets
          per session:
        </p>
        <ul>
          <li>
            <strong>Manual (default):</strong> asks your approval before each
            shell command and each file write.
          </li>
          <li>
            <strong>Accept edits:</strong> lets file edits go through while
            keeping shell commands gated.
          </li>
          <li>
            <strong>Plan:</strong> read-only mode for exploring a codebase and
            planning changes without modifying files.
          </li>
          <li>
            <strong>Build:</strong> runs non-destructive commands and file edits
            inside the workspace without asking.
          </li>
          <li>
            <strong>Bypass all:</strong> opt-in per session only. Claude Code
            still asks, and Blorple answers yes for you, including its file
            reads and edits. Shell commands that wipe data, read credential
            files or use device APIs still wait for you.
          </li>
        </ul>

        <h2>Keep Termux running in the background</h2>
        <p>
          Android aggressively stops background apps to save power. If the OS
          kills Termux while you switch to a browser or lock the screen, both{' '}
          <code>blorple-bridge</code> and any running Claude task stop with it.
        </p>
        <p>
          Two settings prevent most disconnects. First, <code>setup.sh</code>{' '}
          automatically calls <code>termux-wake-lock</code> when starting the
          bridge so Termux asks Android to stay awake. Second, the <strong>Connect shell</strong>
          sheet in Code mode has an <strong>Unrestricted Battery</strong> button
          that takes you to Android&apos;s battery optimization setting so you can
          exempt Termux. If Termux was closed after a reboot, open it and start
          the bridge again with <code>blorple start</code>.
        </p>

        <h2>Real limits on a phone: heat, battery, and storage</h2>
        <p>
          Claude Code in Termux suits edits, bug fixes, and code reviews, but
          a phone still has clear physical limits:
        </p>
        <ul>
          <li>
            <strong>Heat and battery:</strong> model inference runs on
            Anthropic&apos;s servers, not your phone&apos;s chip, so prompts do
            not heat the phone like a local LLM. Running Debian under{' '}
            <code>proot</code>, Node.js, git, compilers, tests, and a wake lock
            still warms the phone and drains battery faster than plain chat.
          </li>
          <li>
            <strong>Storage:</strong> Debian, Node.js, git,{' '}
            <code>@anthropic-ai/claude-code</code>, and your repositories with{' '}
            <code>node_modules</code> or build caches add up to gigabytes fast.
            Keep free space open before installing.
          </li>
          <li>
            <strong>proot overhead and 64-bit only:</strong>{' '}
            <code>proot</code> translates system calls in user space, slowing
            file-heavy steps like large installs or test suites compared with
            native Linux. 32-bit ARM phones are not supported.
          </li>
          <li>
            <strong>When to use a PC instead:</strong> for quick fixes and
            scripts away from a desk, Termux plus Blorple is practical. For
            large monorepos or Docker-based tests, drive a desktop session with
            Anthropic&apos;s Remote Control.
          </li>
        </ul>
        <p>
          Ready to try it on your phone? Install Blorple 1.0.67 from the{' '}
          <Link href="/download">download page</Link> (free, MIT-licensed, no
          account), or inspect the bridge and installer source on{' '}
          <a href={GITHUB_REPO} target="_blank" rel="noopener noreferrer">
            GitHub
          </a>
          .
        </p>

        <h2>Frequently asked questions</h2>
      </Prose>

      <FaqList
        items={CLAUDE_CODE_ANDROID_FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
