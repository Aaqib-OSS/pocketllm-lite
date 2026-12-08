import { CopyCommandBox } from '../copy-command-box';
import { LoopVideo } from '../loop-video';
import {
  CtaBand,
  KeyValueTable,
  PageHero,
  RelatedGrid,
  SectionHead,
} from '../page-parts';
import { JsonLd, webPageSchema } from '../structured-data';

const SETUP_CMD =
  'curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh && bash ~/blorple-setup.sh';

const RUN_STEPS = [
  {
    title: 'Describe the task',
    body: '“Create squares.sh that prints the first 8 square numbers, then run it.”',
  },
  {
    title: 'Check the file',
    body: 'Read what the model wants to write, then confirm, edit or cancel.',
  },
  {
    title: 'Check the command',
    body: 'Nothing runs in the shell until you tap Allow.',
  },
  {
    title: 'Read the result',
    body: 'The answer lands in the chat and the raw output stays in the terminal.',
  },
];

export function CodePage() {
  return (
    <>
      <JsonLd
        data={webPageSchema({
          name: 'Blorple Code: Local Termux & Android Linux terminal agents',
          description:
            'Connect Termux or Android Linux Terminal (AVF) over a 127.0.0.1 loopback bridge with five permission modes, multi-terminal workflows, and live background tasks.',
          path: '/code',
        })}
      />
      <PageHero
        kicker="Blorple Code"
        muted="A coding agent"
        title=" on your phone."
        lede="Blorple writes files and runs commands in Termux, and asks you first."
        trail={[{ name: 'Code', path: '/code' }]}
      />

      <section className="section-tight">
        <div className="shell feature-row-inner">
          <div className="feature-copy">
            <h2 className="display-sm">Watch one real task.</h2>
            <ol className="run-steps">
              {RUN_STEPS.map((step) => (
                <li key={step.title}>
                  <strong>{step.title}</strong>
                  <span>{step.body}</span>
                </li>
              ))}
            </ol>
            <p className="muted-note">
              Recorded on a Pixel 10 with Gemma 4 E2B running on the phone.
              Waiting time is cut out.
            </p>
          </div>
          <div className="feature-media">
            <div className="phone">
              <LoopVideo
                name="code-run"
                label="Blorple Code writing squares.sh, asking for approval, running it and reporting the result"
                controls
              />
            </div>
          </div>
        </div>
      </section>

      <section className="section" id="setup">
        <div className="shell narrow">
          <SectionHead
            eyebrow="Setup"
            title="One command in Termux."
            body="Paste it, press Enter, then confirm the pairing in Blorple."
          />
          <CopyCommandBox command={SETUP_CMD} title="Termux" />
          <ul className="setup-notes">
            <li>
              Install Termux from F-Droid or its GitHub releases, not from the
              Play Store.
            </li>
            <li>
              The script saves itself to a file first and checks the
              bridge&apos;s SHA-256 sum before running it.
            </li>
            <li>
              On Android 12 and later, set Termux battery use to{' '}
              <strong>Unrestricted</strong> so the bridge stays awake.
            </li>
          </ul>
        </div>
      </section>

      <section className="section">
        <div className="shell narrow">
          <SectionHead eyebrow="Control" title="You pick how much it asks." />
          <KeyValueTable
            headers={['Mode', 'What happens']}
            rows={[
              {
                label: 'Manual (default)',
                value: 'Asks before every file write and every command.',
              },
              {
                label: 'Accept edits',
                value: 'Writes files on its own. Still asks before commands.',
              },
              {
                label: 'Plan',
                value:
                  'Strict read-only mode. Pipes, redirections, command substitutions, mutating find flags, and outside-workspace reads are blocked.',
              },
              {
                label: 'Build',
                value: 'Runs ordinary workspace commands without asking.',
              },
              {
                label: 'Bypass all (local only)',
                value:
                  'Local models only — disabled for cloud agents. Destructive commands, sensitive Termux APIs, and CLI credential folders (~/.codex, ~/.claude, ~/.gemini, ~/.pi, ~/.ssh) remain blocked.',
              },
            ]}
          />
        </div>
      </section>

      <section className="section" id="cloud-agents">
        <div className="shell narrow">
          <SectionHead
            eyebrow="Cloud agents · Bridge v1.1.0"
            title="Stay local, or drive your own coding CLI."
            body="Blorple Code keeps on-device models as the default. When you need frontier coding models, blorple-bridge v1.1.0 relays unmodified vendor CLIs over their official protocols — without ever reading your login tokens."
          />
          <KeyValueTable
            headers={['Engine', 'Protocol & privacy']}
            rows={[
              {
                label: 'Local (On-device)',
                value:
                  'llama.cpp / LiteRT-LM / local Ollama. Prompts and files stay on your phone.',
              },
              {
                label: 'Antigravity',
                value:
                  'ACP v1 (JSON-RPC 2.0) over stdio. Uses your own agy acp --login in Termux or Linux Terminal. Leaves this phone (Google).',
              },
              {
                label: 'pi',
                value:
                  'pi --mode rpc with a mandatory SHA-256 verified permission gate extension. Works on both 64-bit and 32-bit ARM via Node.js.',
              },
              {
                label: 'Codex',
                value:
                  'codex app-server (JSON-RPC 2.0). Uses your ChatGPT plan or OpenAI API key via codex login in terminal.',
              },
              {
                label: 'Claude Agent',
                value:
                  'Streaming JSON relay using your own ANTHROPIC_API_KEY only (never Claude.ai plan login).',
              },
            ]}
          />
          <p className="muted-note" style={{ marginTop: 14 }}>
            Read the full provider matrix, install commands, and security limits
            on the <a href="/agents">Cloud Agents page</a>.
          </p>
        </div>
      </section>

      <section className="section">
        <div className="shell narrow">
          <SectionHead eyebrow="Under the hood" title="The shell stays local." />
          <KeyValueTable
            headers={['Part', 'Detail']}
            rows={[
              {
                label: 'Connection',
                value:
                  'The bridge listens on 127.0.0.1 only. Nothing is exposed to your network.',
              },
              {
                label: 'Access',
                value:
                  'A random 256-bit token, kept in Android secure storage. Foreign Host and Origin headers are rejected.',
              },
              {
                label: 'Bridge',
                value:
                  'One small Go program (v1.1.0, ~6 MB) downloaded into Termux or Android Linux Terminal. The app ships no binaries of its own.',
              },
              {
                label: 'Sessions',
                value:
                  'Each Code session gets its own terminal, workspace folder, and sequence-numbered replay buffer for smooth reconnects.',
              },
              {
                label: 'Models & engines',
                value:
                  'Use a local model on the phone, Ollama/OpenAI-compatible servers, or opt-in cloud coding CLIs.',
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
                href: '/agents',
                label: 'Cloud Agents',
                title: 'Antigravity, pi, Codex & Claude Agent',
                body: 'Official protocols, setup commands, permission gates, and Sign in with ChatGPT.',
              },
              {
                href: '/blog/cloud-coding-agents-on-android',
                label: 'Engineering',
                title: 'How Cloud Coding Agents work on Android',
                body: 'Why we relay official CLI protocols instead of scraping tokens.',
              },
              {
                href: '/blog/ai-coding-agent-on-android-termux',
                label: 'Guide',
                title: 'Set up Termux step by step',
                body: 'From installing Termux to your first approved command.',
              },
            ]}
          />
        </div>
      </section>

      <CtaBand
        title="Code from your pocket."
        body="Install Blorple, run one command in Termux and pick either an on-device model or your preferred coding CLI."
      />
    </>
  );
}
