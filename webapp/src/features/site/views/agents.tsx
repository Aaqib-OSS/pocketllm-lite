import Link from 'next/link';
import { CopyCommandBox } from '../copy-command-box';
import {
  CtaBand,
  KeyValueTable,
  PageHero,
  RelatedGrid,
  SectionHead,
} from '../page-parts';
import { JsonLd, webPageSchema } from '../structured-data';

const BRIDGE_SETUP_CMD =
  'curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh && bash ~/blorple-setup.sh';

const OPENCODE_INSTALL_CMD =
  'curl -fsSL https://opencode.ai/install | bash && opencode auth login';

const GEMINI_INSTALL_CMD =
  'pkg install -y nodejs git && npm install -g @google/gemini-cli && gemini';

const QWEN_INSTALL_CMD =
  'pkg install -y nodejs git && npm install -g @qwen-code/qwen-code && qwen';

const PI_INSTALL_CMD =
  'pkg install -y nodejs git && npm install -g --ignore-scripts @earendil-works/pi-coding-agent';

const AGY_LOGIN_CMD = 'agy acp --login';

const CODEX_INSTALL_CMD = 'npm install -g @openai/codex && codex login';

const CLAUDE_SETUP_CMD =
  'curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh && bash ~/blorple-setup.sh --agents-only --agents claude';

export function AgentsPage() {
  return (
    <>
      <JsonLd
        data={webPageSchema({
          name: 'Blorple Cloud Coding Agents: Antigravity, pi, Codex & Claude Agent on Android',
          description:
            'Drive unmodified cloud coding CLIs from Blorple Code over official protocols (ACP, pi RPC, Codex app-server, Claude Agent API key) plus optional Sign in with ChatGPT in Chat.',
          path: '/agents',
        })}
      />
      <PageHero
        kicker="Cloud Agents"
        muted="Bring your own"
        title=" coding agent to Android."
        lede="Stay 100% local on-device, or drive unmodified vendor CLIs — Antigravity, OpenCode, Gemini CLI, Qwen Code, pi, Codex, and Claude Agent — over their official protocols through blorple-bridge."
        trail={[
          { name: 'Code', path: '/code' },
          { name: 'Agents', path: '/agents' },
        ]}
      >
        <div className="pill-row">
          <span className="pill">ACP v1</span>
          <span className="pill">pi RPC + permission gate</span>
          <span className="pill">Codex app-server</span>
          <span className="pill">Claude Agent (API key)</span>
          <span className="pill">Zero credential reading</span>
        </div>
      </PageHero>

      <section className="section-tight">
        <div className="shell">
          <SectionHead
            eyebrow="Providers"
            title={
              <>
                <span className="display-muted">Eight coding engines,</span> one
                approval workflow.
              </>
            }
            body="Every model list, reasoning effort control, file diff, and approval button comes live from the protocol — zero hardcoded model lists and zero bundled third-party binaries."
          />
          <div className="table-wrap">
            <table className="data-table">
              <thead>
                <tr>
                  <th scope="col">Engine</th>
                  <th scope="col">Protocol</th>
                  <th scope="col">Authentication</th>
                  <th scope="col">Android runtime</th>
                  <th scope="col">Data boundary</th>
                </tr>
              </thead>
              <tbody>
                <tr>
                  <th scope="row">Local (On-device)</th>
                  <td>Built-in llama.cpp / LiteRT-LM / Ollama</td>
                  <td>None required</td>
                  <td>arm64-v8a / x86_64 (works offline)</td>
                  <td className="yes">Stays on phone</td>
                </tr>
                <tr>
                  <th scope="row">Antigravity</th>
                  <td>ACP v1 (JSON-RPC 2.0)</td>
                  <td>
                    Your Google sign-in via <code>agy acp --login</code> in
                    terminal
                  </td>
                  <td>64-bit Linux / AVF / compatible Termux</td>
                  <td className="muted">Leaves this phone (Google)</td>
                </tr>
                <tr>
                  <th scope="row">OpenCode</th>
                  <td>ACP v1 (<code>opencode acp</code>)</td>
                  <td>
                    75+ providers (Groq, OpenRouter, OpenAI, Anthropic, Gemini,
                    Copilot)
                  </td>
                  <td>64-bit Linux / AVF / Termux proot Debian</td>
                  <td className="muted">Leaves this phone (chosen provider)</td>
                </tr>
                <tr>
                  <th scope="row">Gemini CLI</th>
                  <td>ACP v1 (<code>gemini --experimental-acp</code>)</td>
                  <td>
                    Google OAuth via <code>gemini</code> or{' '}
                    <code>GEMINI_API_KEY</code>
                  </td>
                  <td>Termux (Node.js — works on 64-bit &amp; 32-bit ARM)</td>
                  <td className="muted">Leaves this phone (Google)</td>
                </tr>
                <tr>
                  <th scope="row">Qwen Code</th>
                  <td>ACP v1 (<code>qwen --acp</code>)</td>
                  <td>
                    Qwen OAuth via <code>qwen</code> or OpenAI-compatible key
                  </td>
                  <td>Termux (Node.js — works on 64-bit &amp; 32-bit ARM)</td>
                  <td className="muted">Leaves this phone (Qwen / custom)</td>
                </tr>
                <tr>
                  <th scope="row">pi</th>
                  <td>
                    <code>pi --mode rpc</code> JSONL + mandatory SHA-256
                    permission gate extension
                  </td>
                  <td>Any provider configured in pi</td>
                  <td>Termux (Node.js — works on 64-bit &amp; 32-bit ARM)</td>
                  <td className="muted">Leaves this phone (chosen provider)</td>
                </tr>
                <tr>
                  <th scope="row">Codex</th>
                  <td>
                    <code>codex app-server</code> (JSON-RPC 2.0)
                  </td>
                  <td>
                    ChatGPT plan or OpenAI API key via <code>codex login</code>
                  </td>
                  <td>64-bit Linux / Android 15+ Linux Terminal (AVF)</td>
                  <td className="muted">Leaves this phone (OpenAI)</td>
                </tr>
                <tr>
                  <th scope="row">Claude Agent</th>
                  <td>Streaming JSON CLI relay</td>
                  <td>
                    Your Claude sign-in or your own{' '}
                    <code>ANTHROPIC_API_KEY</code>
                  </td>
                  <td>64-bit Linux / Android 15+ Linux Terminal (AVF)</td>
                  <td className="muted">Leaves this phone (Anthropic)</td>
                </tr>
              </tbody>
            </table>
          </div>
          <p className="muted-note" style={{ marginTop: 14 }}>
            Blorple never reads, copies, stores, or transmits credentials owned
            by another CLI. Readiness checks use <code>os.Stat</code> existence
            checks only — you always sign in directly inside Termux or Android
            Linux Terminal.
          </p>
        </div>
      </section>

      <section className="section" id="setup">
        <div className="shell narrow">
          <SectionHead
            eyebrow="Setup"
            title="Update the bridge, then install the CLI you want."
            body="First install or update blorple-bridge to v1.1.0+ in Termux or Android Linux Terminal (AVF)."
          />
          <CopyCommandBox command={BRIDGE_SETUP_CMD} title="1. Bridge v1.1.0+" />

          <div style={{ marginTop: 22 }}>
            <CopyCommandBox
              command={OPENCODE_INSTALL_CMD}
              title="OpenCode (ACP · 75+ providers incl. Groq)"
            />
          </div>
          <div style={{ marginTop: 14 }}>
            <CopyCommandBox
              command={GEMINI_INSTALL_CMD}
              title="Gemini CLI (Termux Node.js)"
            />
          </div>
          <div style={{ marginTop: 14 }}>
            <CopyCommandBox
              command={QWEN_INSTALL_CMD}
              title="Qwen Code (Termux Node.js)"
            />
          </div>
          <div style={{ marginTop: 14 }}>
            <CopyCommandBox
              command={PI_INSTALL_CMD}
              title="pi (Termux Node.js)"
            />
          </div>
          <div style={{ marginTop: 14 }}>
            <CopyCommandBox
              command={AGY_LOGIN_CMD}
              title="Antigravity sign-in (after installing agy)"
            />
          </div>
          <div style={{ marginTop: 14 }}>
            <CopyCommandBox command={CODEX_INSTALL_CMD} title="OpenAI Codex" />
          </div>
          <div style={{ marginTop: 14 }}>
            <CopyCommandBox
              command={CLAUDE_SETUP_CMD}
              title="Claude Agent"
            />
          </div>
        </div>
      </section>

      <section className="section">
        <div className="shell narrow">
          <SectionHead
            eyebrow="Chat integration"
            title="Optional Sign in with ChatGPT in Chat."
            body="Want to use your ChatGPT subscription directly in Blorple Chat without a shell?"
          />
          <KeyValueTable
            headers={['Detail', 'How Blorple handles it']}
            rows={[
              {
                label: 'OAuth 2.0 PKCE',
                value:
                  'Uses OpenAI’s documented open-source dynamic client registration (client_id=dynamic_agent_client) with a stable opaque ext_agent_host_id and a local 127.0.0.1 callback.',
              },
              {
                label: 'Responses API',
                value:
                  'Sends tokens strictly to https://api.openai.com/v1/responses with store: false and stream: true, and hides sampling sliders not supported on ChatGPT plan models.',
              },
              {
                label: 'Token storage',
                value:
                  'Tokens live exclusively in Android encrypted secure storage (FlutterSecureStorage) — never in Hive settings and never in .pllm backup exports.',
              },
              {
                label: 'Clear labeling',
                value:
                  'ChatGPT plan models appear under a clearly labeled "Leaves this phone" group with "Using ChatGPT plan" and a direct "Manage usage" link to chatgpt.com/#settings.',
              },
            ]}
          />
        </div>
      </section>

      <section className="section">
        <div className="shell narrow">
          <SectionHead
            eyebrow="Safety & honesty"
            title="Clear security boundaries, zero exaggerated claims."
          />
          <KeyValueTable
            headers={['Control', 'Exact behavior & limit']}
            rows={[
              {
                label: 'Fixed allow-list',
                value:
                  'The app sends only allow-listed agent IDs (agy, opencode, gemini, qwen, pi, codex, claude) to 127.0.0.1. Arbitrary command templates are rejected.',
              },
              {
                label: 'Bypass all is your choice',
                value:
                  'Off unless you turn it on for a session. Blorple then approves every request from the agent, including destructive ones. Skip-permissions CLI flags are never passed.',
              },
              {
                label: 'Fail-closed approvals',
                value:
                  'Any unanswered, timed-out, cancelled, or disconnected permission request resolves as deny. For pi, the bridge SHA-256 verifies and attaches blorple-permission-gate.ts before launch.',
              },
              {
                label: 'Credential protection',
                value:
                  '~/.codex, ~/.claude, ~/.gemini, ~/.qwen, ~/.pi, ~/.ssh, ~/.local/share/opencode, and ~/.config/blorple-bridge are hard-blocked across all permission modes and bridge file APIs (including symlinks).',
              },
              {
                label: 'Strict Offline kill switch',
                value:
                  'Turning Strict Offline Mode on immediately blocks and terminates running cloud coding agents and blocks Sign in with ChatGPT.',
              },
              {
                label: 'Honest limits',
                value:
                  'Approval cards and pattern checks are safety gates, not an OS sandbox — cloud CLIs still run under your Termux or Linux Terminal user. The optional egress filter is best-effort (HTTP_PROXY/HTTPS_PROXY) and cannot stop raw sockets or vendor server telemetry.',
              },
            ]}
          />
        </div>
      </section>

      <section className="section">
        <div className="shell">
          <RelatedGrid
            items={[
              {
                href: '/blog/mobile-coding-agents-setup',
                label: 'Setup guide',
                title: 'Set up every coding agent on Android',
                body: 'Step-by-step Termux and Linux Terminal setup for Local, OpenCode, Gemini CLI, Qwen Code, Antigravity, pi, Codex, and Claude Agent.',
              },
              {
                href: '/blog/cloud-coding-agents-on-android',
                label: 'Deep dive',
                title: 'How Cloud Coding Agents work on Android',
                body: 'Protocols, permission gates, credential isolation, and honest trade-offs.',
              },
              {
                href: '/code',
                label: 'Code Mode',
                title: 'Blorple Code overview',
                body: 'Watch a real Pixel 10 run and pair Termux or Android Linux Terminal.',
              },
              {
                href: '/security',
                label: 'Security',
                title: 'Security & privacy model',
                body: 'What stays on-device, what leaves, and what Strict Offline blocks.',
              },
            ]}
          />
        </div>
      </section>

      <CtaBand
        title="Local by default. Cloud agents when you choose."
        body="Install Blorple, keep chats private on-device, or connect your own coding CLI through blorple-bridge v1.1.0."
      />
    </>
  );
}
