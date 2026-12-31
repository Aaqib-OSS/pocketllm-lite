import Link from 'next/link';
import { BRIDGE_VERSION } from '../config';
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

const BRIDGE_COMMANDS: { label: string; value: string }[] = [
  { label: 'blorple start', value: 'Start the bridge' },
  { label: 'blorple stop', value: 'Stop the bridge' },
  { label: 'blorple restart', value: 'Stop, then start' },
  { label: 'blorple status', value: 'Is it running? Version, port, jobs' },
  { label: 'blorple logs [-f]', value: 'Show the log (-f to follow)' },
  {
    label: 'blorple pair',
    value: 'Open Blorple and pair again (pass --show-key to view the full key)',
  },
  { label: 'blorple agents', value: 'Add or change coding agents' },
  { label: 'blorple update', value: 'Install the newest bridge' },
  {
    label: 'blorple autostart on|off',
    value: 'Start after reboot (needs Termux:Boot)',
  },
  { label: 'blorple doctor', value: 'Check setup and fix common problems' },
  {
    label: 'blorple token rotate',
    value: 'New access key (pair again after)',
  },
  {
    label: 'blorple uninstall',
    value: 'Remove the bridge (keeps ~/blorple_workspace)',
  },
  {
    label: 'blorple help [command]',
    value: 'Show the command list, or help for one command',
  },
  { label: 'blorple version', value: 'Show the version' },
];

export function CodePage() {
  return (
    <>
      <JsonLd
        data={webPageSchema({
          name: 'Blorple Code: Local Termux & Android Linux terminal agents',
          description:
            'Connect Termux or Android Linux Terminal (AVF) over a 127.0.0.1 loopback bridge with five permission modes, multi-terminal workflows, blorple CLI commands, and live background tasks.',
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
            body="Paste it, press Enter, pick any optional coding agents, then confirm the pairing in Blorple."
          />
          <CopyCommandBox command={SETUP_CMD} title="Termux" />
          <ul className="setup-notes">
            <li>
              Install Termux from F-Droid or its GitHub releases, not from the
              Play Store.
            </li>
            <li>
              The script saves itself to a file first, checks the bridge&apos;s
              SHA-256 sum before running it, adds <code>~/.local/bin</code> to{' '}
              <code>PATH</code> in <code>~/.bashrc</code>, and masks the access
              key in terminal output.
            </li>
            <li>
              On Android 12 and later, set Termux battery use to{' '}
              <strong>Unrestricted</strong> so the bridge stays awake.
            </li>
            <li>
              Next time Termux closes or the phone restarts, tap{' '}
              <strong>Start bridge</strong> on the offline device card in Code
              mode (copies <code>blorple start</code> and opens Termux), or run{' '}
              <code>blorple start</code> directly.
            </li>
          </ul>
        </div>
      </section>

      <section className="section" id="commands">
        <div className="shell narrow">
          <SectionHead
            eyebrow={`CLI · Bridge v${BRIDGE_VERSION}`}
            title="Manage the bridge with blorple."
            body="After setup, blorple (aliased to blorple-bridge in ~/.local/bin) handles starting, stopping, logs, pairing, updates and diagnostics."
          />
          <KeyValueTable
            headers={['Command', 'What it does']}
            rows={BRIDGE_COMMANDS}
          />
          <p className="muted-note" style={{ marginTop: 14 }}>
            <strong>In Termux with bridge v1.5.1 or older:</strong>{' '}
            <code>blorple update</code> fails there, and on some phones the
            bridge stops at once with &quot;bad system call&quot;. Run the setup
            command above once more. From v1.5.2 on, update with{' '}
            <code>blorple update</code>.
          </p>
        </div>
      </section>

      <section className="section" id="background-tasks">
        <div className="shell narrow">
          <SectionHead
            eyebrow="Background Tasks"
            title="Watch local and cloud agent commands."
            body="Background Tasks shows both Blorple's own shell jobs and commands run by cloud coding agents, with live output and navigation back to the terminal or chat."
          />
          <KeyValueTable
            headers={['Task source', 'Logs & Stop behaviour']}
            rows={[
              {
                label: 'Bridge jobs (/v1/exec)',
                value:
                  'Commands run by Blorple’s local agent. Supports direct Stop, and keeps the last 100 finished jobs (up to 64 KB of logs each) in ~/.config/blorple-bridge/jobs.jsonl across restarts.',
              },
              {
                label: 'Cloud agent commands',
                value:
                  'Command executions mirrored from Antigravity, OpenCode, Gemini CLI, Qwen Code, pi, Codex and Claude Agent (up to 100 per device, 512 KiB log buffer per task). Tap any row to jump to its tool card.',
              },
              {
                label: 'Stop vs Stop turn',
                value:
                  'Direct Stop works for bridge jobs, Codex background terminals (when supported by the CLI), and cancellable ACP v2 terminals. Where an agent protocol has no per-command kill, the control is labelled Stop turn and asks before cancelling the active turn.',
              },
            ]}
          />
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
                label: 'Bypass all',
                value:
                  'Opt-in per session behind a warning confirmation (never saved as default). From version 1.0.68 it approves every request from local models and cloud agents, including destructive commands, sign-in files, keys and Termux device APIs. Use it only where you can afford to lose what the agent can reach.',
              },
            ]}
          />
        </div>
      </section>

      <section className="section" id="cloud-agents">
        <div className="shell narrow">
          <SectionHead
            eyebrow="Cloud agents"
            title="Stay local, or drive your own coding CLI."
            body="Blorple Code keeps on-device models as the default. When you need frontier coding models, blorple-bridge relays unmodified vendor CLIs over their official protocols without ever reading your login tokens."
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
                  'ACP v1 (JSON-RPC 2.0) over stdio. Uses your own agy login in Termux or Linux Terminal. Leaves this phone (Google).',
              },
              {
                label: 'OpenCode',
                value:
                  'ACP v1 (opencode acp) inside Termux proot Debian or Linux Terminal. Supports 75+ providers you configure. Leaves this phone (chosen provider).',
              },
              {
                label: 'Gemini CLI',
                value:
                  'ACP v1 (gemini --experimental-acp) via Node.js in Termux. Uses Google sign-in or GEMINI_API_KEY. Leaves this phone (Google).',
              },
              {
                label: 'Qwen Code',
                value:
                  'ACP v1 (qwen --acp) via Node.js in Termux. Uses Qwen sign-in or an OpenAI-compatible key. Leaves this phone (Qwen or custom provider).',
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
                  'Streaming JSON relay using your own Claude sign-in or ANTHROPIC_API_KEY.',
              },
            ]}
          />
          <p className="muted-note" style={{ marginTop: 14 }}>
            Read the full provider matrix, install commands, and security limits
            on the <Link href="/agents">Cloud Agents page</Link>.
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
                  'A random 256-bit token stored in ~/.config/blorple-bridge/token (mode 600, read directly by the bridge, never passed on the command line or written to logs) and kept in Android secure storage. Foreign Host and Origin headers are rejected.',
              },
              {
                label: 'Bridge',
                value:
                  'One small static Go binary downloaded into Termux or Android Linux Terminal. Enforces a single running instance with bridge.lock, checks PID ownership before signalling, persists finished exec jobs across restarts, and reports Termux process count on /v1/health. The app ships no binaries of its own.',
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
