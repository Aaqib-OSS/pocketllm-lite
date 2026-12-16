import Link from 'next/link';
import { BlogArticle } from './blog';
import { CopyCommandBox } from '../copy-command-box';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const CLAUDE_CHANGELOG_URL =
  'https://github.com/anthropics/claude-code/blob/main/CHANGELOG.md';
const CLAUDE_PERMISSIONS_DOCS = 'https://code.claude.com/docs/en/permissions';

const STOP_RM_FAQ = [
  {
    question: 'Does Bash(rm *) in Claude Code stop every rm -rf command?',
    answer:
      'No. In Claude Code, a Bash(rm *) deny rule stops rm -rf build/, but it does not stop /bin/rm -rf build/ or bash -c \'rm -rf build/\'. Anthropic\'s permissions documentation states that shell pattern rules are fragile and are not a security boundary, and points to sandboxing for real enforcement.',
  },
  {
    question:
      'Does Claude Code\'s built-in rm check work in Termux on Android?',
    answer:
      'We have not verified it on Android or Termux. The Claude Code changelog lists the home, whole-disk, and top-level system folder check in version 2.1.347 for macOS, Linux, and WSL, and a Git Bash home-folder check in 2.1.348 for Windows, without mentioning Android or Termux.',
  },
  {
    question:
      'Which Blorple Code mode permission setting is safest for daily work?',
    answer:
      'Plan mode is read-only: it blocks edits and only allows simple read-only commands such as ls or git status. When you want to change files, Manual asks before every edit and shell command, while Accept edits auto-accepts file edits and still asks before running any shell command.',
  },
  {
    question:
      'Does Blorple\'s destructive-command check cover third-party agents run through the bridge?',
    answer:
      'No. In Blorple v1.0.67, the confirmation checks for destructive patterns like rm -rf on /, ~, $HOME, /sdcard, or mkfs, and the blocks on ~/.ssh and CLI credential folders, apply to Blorple\'s own shell tool and use pattern matching rather than a sandbox. Third-party agents run through Blorple\'s bridge use their own permission system, so do not use Bypass all with them.',
  },
  {
    question:
      'What is the most reliable way to recover if an agent deletes files anyway?',
    answer:
      'Commit your changes to git before starting the agent and keep backups off the device. Local git commits let you restore tracked files inside a project folder, while an off-device copy or remote repository lets you recover if the folder containing .git is wiped.',
  },
];

export function StopCodingAgentRmPost() {
  return (
    <BlogArticle
      path="/blog/stop-coding-agent-rm-rf"
      kicker="Guide"
      muted="How to stop a coding agent from running rm -rf: "
      title="four layers for Claude Code and Termux."
      breadcrumb="Stop a coding agent running rm -rf"
      lede="One bad rm -rf from a coding agent can wipe a week of work. Here is what Claude Code blocks today, the copyable settings.json rule, and four habits that protect your phone or laptop."
      published="2026-12-16"
      schemaTitle="How to Stop a Coding Agent From Running rm -rf: 4 Layers for Claude Code and Termux"
      schemaDescription="Learn how to stop a coding agent from running rm -rf. Covers Claude Code 2.1.347 and 2.1.348 checks, the settings.json deny rule and its gaps, four folder and git habits, and Blorple v1.0.67 Code mode permissions."
      relatedPaths={[
        '/blog/claude-code-on-android',
        '/blog/ai-coding-agent-on-android-termux',
        '/blog/mobile-coding-agents-setup',
        '/blog/cloud-coding-agents-on-android',
      ]}
      sources={[
        {
          label: 'Claude Code changelog (Anthropic, GitHub)',
          href: CLAUDE_CHANGELOG_URL,
        },
        {
          label: 'Claude Code permissions documentation (Anthropic)',
          href: CLAUDE_PERMISSIONS_DOCS,
        },
      ]}
      ctaTitle="Check Code mode before your next session."
      ctaBody="Blorple v1.0.67 is free, MIT-licensed, and needs no account. See Code mode for five permission modes and destructive-command checks on Android."
    >
      <JsonLd data={faqPage(STOP_RM_FAQ)} />
      <Prose>
        <p>
          To{' '}
          <strong>stop a coding agent from running rm -rf</strong>, do not rely
          on one setting. The honest answer is that no single shell rule can guarantee it on its own. You
          need four layers working together: commit to git before every session,
          run the agent inside a dedicated project folder instead of your home
          folder, keep interactive approval on with a deny rule, and keep
          backups off the device.
        </p>
        <p>
          That layered setup matters even more when you run a coding agent in
          Termux on an Android phone. A mistyped cleanup path can hit your home
          folder or shared storage in a fraction of a second, and a small phone
          screen makes it easy to tap approve without reading the whole command.
        </p>
        <p>
          Below is what Claude Code already blocks as of December 2026, the
          exact <code>settings.json</code> deny rule you can paste in right now
          (plus the commands that still slip past it), the four habits to run
          before every session, and how Blorple v1.0.67 handles shell safety in
          Code mode.
        </p>

        <h2>What Claude Code already blocks, and where the gaps are</h2>
        <p>
          Claude Code added built-in <code>rm</code> safety checks in versions
          2.1.347 and 2.1.348, according to the{' '}
          <a
            href={CLAUDE_CHANGELOG_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            official Claude Code changelog
          </a>
          . Coverage depends on your operating system and how the command is
          invoked, so check where your device sits before relying on it.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Claude Code built-in rm checks by platform and version from the
            official changelog.
          </caption>
          <thead>
            <tr>
              <th scope="col">Platform</th>
              <th scope="col">Claude Code version</th>
              <th scope="col">What it checks</th>
              <th scope="col">Known limits</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">macOS, Linux, and WSL</th>
              <td>2.1.347</td>
              <td>
                Refuses to <code>rm</code> your home folder, the whole disk, or
                a top-level system folder, including inside scripts.
              </td>
              <td>
                Has exceptions for self-hosted runners and a temporary config
                folder.
              </td>
            </tr>
            <tr>
              <th scope="row">Windows (Git Bash)</th>
              <td>2.1.348</td>
              <td>
                Checks for an <code>rm</code> of the home folder typed directly
                in Git Bash.
              </td>
              <td>
                Does not cover scripts, <code>bash -c</code>, or PowerShell.
              </td>
            </tr>
            <tr>
              <th scope="row">Android and Termux</th>
              <td>Not listed</td>
              <td>Not mentioned in the changelog.</td>
              <td>We have not verified whether this check triggers there.</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          Notice the last row if you code on a phone. The changelog does not
          mention Android or Termux, and we have not verified whether the Linux
          check fires in Termux or inside a Linux container on Android (see our{' '}
          <Link href="/blog/claude-code-on-android">
            Claude Code on Android guide
          </Link>{' '}
          for how that setup works). Treat a Termux session as needing your own
          guardrails first.
        </p>
        <p>
          Even on macOS or Linux, the built-in check only targets broad wipes
          like your home folder, the whole disk, or top-level system folders. It
          does not stop an agent from deleting a subfolder inside your current
          project or wiping uncommitted work.
        </p>

        <h2>Add a Claude Code deny rule in settings.json</h2>
        <p>
          In Claude Code, permission rules are evaluated in a fixed order: first{' '}
          <strong>deny</strong>, then <strong>ask</strong>, then{' '}
          <strong>allow</strong>, as documented on the{' '}
          <a
            href={CLAUDE_PERMISSIONS_DOCS}
            target="_blank"
            rel="noopener noreferrer"
          >
            Claude Code permissions page
          </a>
          . Adding a deny rule for <code>Bash(rm *)</code> puts an immediate
          stop in front of ordinary <code>rm</code> calls.
        </p>
        <p>
          Copy this rule into your Claude Code <code>settings.json</code> file
          (or merge the <code>deny</code> array into your existing{' '}
          <code>permissions</code> block):
        </p>
      </Prose>

      <CopyCommandBox
        title="settings.json: deny Bash(rm *)"
        command='{"permissions":{"deny":["Bash(rm *)"]}}'
      />

      <Prose>
        <p>
          Know what this rule does and does not catch before you trust it. The
          official permissions docs give exact examples showing how easily a
          shell pattern can be bypassed:
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Commands stopped and not stopped by the Bash(rm *) deny rule in
            Claude Code.
          </caption>
          <thead>
            <tr>
              <th scope="col">Command</th>
              <th scope="col">Stopped by Bash(rm *)?</th>
              <th scope="col">Why</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">
                <code>rm -rf build/</code>
              </th>
              <td>Yes</td>
              <td>Matches the prefix pattern directly.</td>
            </tr>
            <tr>
              <th scope="row">
                <code>/bin/rm -rf build/</code>
              </th>
              <td>No</td>
              <td>Calls the binary by full path instead of bare rm.</td>
            </tr>
            <tr>
              <th scope="row">
                <code>bash -c &apos;rm -rf build/&apos;</code>
              </th>
              <td>No</td>
              <td>Wraps the command inside a subshell string.</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          Anthropic&apos;s own{' '}
          <a
            href={CLAUDE_PERMISSIONS_DOCS}
            target="_blank"
            rel="noopener noreferrer"
          >
            permissions documentation
          </a>{' '}
          is blunt about this: shell matching patterns are fragile and are not a
          security boundary. The docs point to sandboxing when you need hard
          enforcement. Keep the deny rule as a tripwire for obvious mistakes,
          not as a wall.
        </p>

        <h2>How to stop a coding agent from running rm -rf in four steps</h2>
        <p>
          Because pattern rules can be sidestepped by a full binary path or a
          wrapper script, your everyday workflow is what decides whether a bad
          command is a minor annoyance or a lost week. Run these four steps on
          Termux and desktop alike.
        </p>

        <h3>1. Commit to git before you start the agent</h3>
        <p>
          Start every coding session from a clean git commit. If an agent
          deletes tracked files or rewrites a directory by mistake, you can
          inspect the diff and restore the last good state in seconds.
        </p>
      </Prose>

      <CopyCommandBox
        title="Termux or desktop: save a git checkpoint first"
        command='git status && git add -u && git commit -m "checkpoint before agent session"'
      />

      <Prose>
        <p>
          <code>git add -u</code> saves changes to files git already tracks.
          Add new files by name, so you do not sweep secrets into history.
          Untracked files and paths listed in <code>.gitignore</code> are not
          saved by this.
        </p>

        <h3>2. Launch the agent in a dedicated project folder</h3>
        <p>
          Never start a coding agent in your home folder (<code>~</code> or{' '}
          <code>$HOME</code>). Put each repository in its own subfolder and open
          the agent there so relative commands stay scoped to one project.
        </p>
      </Prose>

      <CopyCommandBox
        title="Termux or desktop: isolate each project in its own folder"
        command="mkdir -p ~/projects/my-app && cd ~/projects/my-app"
      />

      <Prose>
        <p>
          Do not give the agent your whole home folder just for convenience. On
          an Android phone in Termux, keep personal files and shared storage out
          of the project directory unless a task specifically needs them.
        </p>

        <h3>3. Keep confirmations on and read the target path</h3>
        <p>
          Auto-accepting every shell command saves a few taps until one wrong
          variable expansion runs unreviewed. Keep interactive confirmation on
          for shell commands, and read the full path on any delete, clean, or
          reset command before approving it.
        </p>

        <h3>4. Keep backups off the device</h3>
        <p>
          A local git history lives inside the <code>.git</code> folder in your
          workspace. If a command wipes the whole project directory, those local
          commits go with it. Push branches to a remote repository or copy
          irreplaceable files off the phone before handing a big cleanup to an
          agent.
        </p>

        <h2>How Blorple v1.0.67 Code mode handles shell permissions</h2>
        <p>
          If you use Blorple on Android (free, MIT-licensed, with no account),
          v1.0.67 gives Code mode five permission modes so you can pick how much
          autonomy a model gets before it touches Termux.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            The five permission modes in Blorple v1.0.67 Code mode.
          </caption>
          <thead>
            <tr>
              <th scope="col">Mode</th>
              <th scope="col">File edits</th>
              <th scope="col">Shell commands</th>
              <th scope="col">When to use it</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Manual</th>
              <td>Asks every time</td>
              <td>Asks every time</td>
              <td>Default choice when you want to inspect every step.</td>
            </tr>
            <tr>
              <th scope="row">Accept edits</th>
              <td>Auto-accepted</td>
              <td>Asks every time</td>
              <td>
                Good balance when you trust text edits but want to check every
                shell command.
              </td>
            </tr>
            <tr>
              <th scope="row">Plan</th>
              <td>Blocked</td>
              <td>Simple read-only commands only</td>
              <td>Reading code and planning a change before touching disk.</td>
            </tr>
            <tr>
              <th scope="row">Build</th>
              <td>Auto-accepted</td>
              <td>Auto-runs, except held or blocked commands</td>
              <td>
                Committed project folders where you want quick edit and build
                loops.
              </td>
            </tr>
            <tr>
              <th scope="row">Bypass all</th>
              <td>Skips confirmations</td>
              <td>Skips confirmations, except held or blocked commands</td>
              <td>
                High risk. Do not use with third-party agents through the
                bridge.
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          For Blorple&apos;s own shell tool, v1.0.67 adds two extra checks on
          top of those modes:
        </p>
        <ul>
          <li>
            <strong>Destructive patterns held for confirmation:</strong>{' '}
            commands matching destructive patterns such as <code>rm -rf</code>{' '}
            on <code>/</code>, <code>~</code>, <code>$HOME</code>,{' '}
            <code>/sdcard</code>, or <code>mkfs</code> are held for explicit
            confirmation even in <strong>Bypass all</strong>.
          </li>
          <li>
            <strong>Credential paths blocked in all modes:</strong> commands
            touching <code>~/.ssh</code> and CLI credential folders are blocked
            across every permission mode.
          </li>
        </ul>
        <p>
          Be clear about the boundary here: this is pattern matching, not a
          sandbox, and it applies to Blorple&apos;s own shell tool. A
          third-party agent run through Blorple&apos;s bridge has its own
          permission system, so do not use <strong>Bypass all</strong> with
          third-party bridge agents.
        </p>
        <p>
          Want to see how the five permission modes work with local GGUF or
          LiteRT-LM models, Ollama, or OpenAI-compatible servers? Open{' '}
          <Link href="/code">Code mode</Link> for the full setup.
        </p>

        <h2>Pre-session safety checklist</h2>
        <p>
          Before you give any coding agent a shell on your phone or laptop, run
          through these five items:
        </p>
        <ol>
          <li>
            Commit your current work to git so tracked changes are reversible.
          </li>
          <li>
            Push your branch or back up important files off the device in case
            the whole directory is removed.
          </li>
          <li>
            Start the agent inside a dedicated project folder, never in{' '}
            <code>~</code> or <code>$HOME</code>.
          </li>
          <li>
            Add <code>{`{"permissions":{"deny":["Bash(rm *)"]}}`}</code> to
            Claude Code&apos;s <code>settings.json</code> as an extra tripwire,
            while remembering that full paths and subshells bypass it.
          </li>
          <li>
            Stay in Manual, Accept edits, or Plan mode while reviewing commands,
            and keep Bypass all off for third-party bridge agents.
          </li>
        </ol>

        <h2>Frequently asked questions</h2>
      </Prose>

      <FaqList
        items={STOP_RM_FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
