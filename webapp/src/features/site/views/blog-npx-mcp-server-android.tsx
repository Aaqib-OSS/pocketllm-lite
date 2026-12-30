import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';
import { GITHUB_REPO } from '../config';

const MCP_SECURITY_URL =
  'https://modelcontextprotocol.io/docs/2026-07-28/tutorials/security/local-server-security';
const MCP_SPEC_URL = 'https://modelcontextprotocol.io/specification';
const MCP_DOC_URL = `${GITHUB_REPO}/blob/main/docs/MCP_PROGRAMS.md`;
const BRIDGE_MCP_URL = `${GITHUB_REPO}/blob/main/bridge/mcp.go`;
const MCP_CLIENT_URL = `${GITHUB_REPO}/blob/main/lib/services/mcp_client_service.dart`;
const PROGRAM_SHEET_URL = `${GITHUB_REPO}/blob/main/lib/features/chat/presentation/widgets/program_mcp_sheet.dart`;

const FAQ = [
  {
    question: 'Can I run an npx or uvx stdio MCP server on my phone without a PC?',
    answer:
      'Yes, if you pair Termux or Android Linux Terminal in Blorple Code mode. Install Node.js in Termux for npx servers (pkg install nodejs) or Python and uv for uvx servers (pkg install python uv).',
  },
  {
    question: 'Does Blorple store my MCP server API keys inside the app?',
    answer:
      'No. Blorple keeps only the variable names. Values are saved on the paired device in mcp-servers.json with user-only permissions, excluded from Blorple backups, and deleted when you remove the server.',
  },
  {
    question: 'What happens if an MCP server changes a tool description after I approve it?',
    answer:
      'Blorple checks tools/list before every stdio tool call. If a tool name, description, read-only hint or input schema changed since approval, the call stops until you re-approve the server in Connectors.',
  },
  {
    question: 'Does Strict Offline Mode allow a local stdio MCP program?',
    answer:
      'No. Strict Offline blocks all stdio programs, even ones designed for local use, because Blorple cannot verify whether an external program opens its own network connections.',
  },
  {
    question: 'How many stdio MCP programs can run on one paired device?',
    answer:
      'Up to 8 programs per device. Each call has a 60-second limit (3 minutes on first start while npx or uvx downloads packages), and idle programs stop after 10 minutes.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function NpxMcpServerAndroidPost() {
  return (
    <BlogArticle
      path="/blog/npx-mcp-server-android"
      kicker="Guide"
      muted="Run a stdio MCP server on Android: "
      title="npx and uvx programs via your bridge."
      breadcrumb="Run stdio MCP servers on Android"
      lede="Run an MCP server on Android even when it only ships as an npx or uvx command. In Blorple 1.0.69 and later, a paired Termux or Linux bridge runs stdio MCP servers for your phone chat with exact-command approval and tool-change checks."
      published="2026-12-25"
      schemaTitle="Run a Stdio MCP Server on Android: npx & uvx Programs Safely"
      schemaDescription="How to run npx and uvx stdio MCP servers on an Android phone in Blorple 1.0.69+: paired bridge relay, exact-command approval, key isolation, tool-drift blocking and security checks."
      relatedPaths={[
        '/blog/mcp-server-on-android',
        '/blog/stop-coding-agent-rm-rf',
        '/blog/claude-code-on-android',
        '/blog/skill-md-local-ai-android',
      ]}
      sources={[
        { label: 'MCP Local Server Security tutorial', href: MCP_SECURITY_URL },
        { label: 'Model Context Protocol specification', href: MCP_SPEC_URL },
        { label: 'Blorple MCP Programs documentation', href: MCP_DOC_URL },
        { label: 'Bridge stdio MCP manager (bridge/mcp.go)', href: BRIDGE_MCP_URL },
        { label: 'Blorple MCP client and drift guard', href: MCP_CLIENT_URL },
        { label: 'Program approval sheet UI', href: PROGRAM_SHEET_URL },
      ]}
      ctaTitle="Use your stdio MCP tools from chat."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. Connect a device in Code mode, review the exact command, and keep keys on that device."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          You can run an MCP server on Android even when it starts with{' '}
          <code>npx</code> or <code>uvx</code> instead of exposing an HTTP URL.
          In Blorple 1.0.69 and later, a stdio MCP server on your phone runs
          through the <code>blorple-bridge</code> process on a device paired in
          Code mode, such as Termux on the same handset, Android&apos;s Linux
          terminal or a computer reached through a tunnel.
        </p>
        <p>
          If your server already has an HTTPS or LAN endpoint, use our{' '}
          <Link href="/blog/mcp-server-on-android">
            HTTP and SSE MCP setup guide
          </Link>
          . This guide covers command-line <code>stdio</code> programs and the
          safety rules around running them.
        </p>

        <h2>Why a phone app cannot start npx itself</h2>
        <p>
          In the{' '}
          <External href={MCP_SPEC_URL}>
            Model Context Protocol specification
          </External>
          , the <code>stdio</code> transport spawns the server as a local child
          process and exchanges newline-delimited JSON-RPC over{' '}
          <code>stdin</code> and <code>stdout</code>. Android does not let an
          ordinary app launch Node.js, Python or arbitrary CLI runtimes inside
          its app sandbox.
        </p>
        <p>
          Blorple solves this without bundling runtimes into the APK. The phone
          sends JSON-RPC over <code>127.0.0.1</code> to the bridge on your
          paired device, and{' '}
          <External href={BRIDGE_MCP_URL}>bridge/mcp.go</External> runs the
          saved program and relays <code>stdin</code> and <code>stdout</code>:
        </p>
        <pre>
          <code>{`model -> Blorple -> bridge on 127.0.0.1 -> program (stdin / stdout)`}</code>
        </pre>

        <h2>How to run an MCP server on Android through a paired device</h2>
        <ol>
          <li>
            Pair Termux, Android Linux Terminal or a tunnelled computer in{' '}
            <strong>Code</strong> mode (bridge 1.5.0 or newer; Blorple asks you
            to update if older). In Termux, install what the server needs:{' '}
            <code>pkg install nodejs</code> for <code>npx</code> or{' '}
            <code>pkg install python uv</code> for <code>uvx</code>.
          </li>
          <li>
            Open{' '}
            <strong>
              Settings › Connectors › Connect a service › Program on your device
            </strong>
            .
          </li>
          <li>
            Paste a command such as{' '}
            <code>npx -y @modelcontextprotocol/server-memory</code>, or paste
            the server&apos;s <code>mcpServers</code> JSON config.
          </li>
          <li>
            Add any environment variables such as API keys, one{' '}
            <code>NAME=value</code> per line, and pick the paired device.
          </li>
          <li>
            Tap <strong>Review</strong>, inspect every argument on its own line,
            and tap <strong>Approve and run</strong>.
          </li>
        </ol>
        <p>
          The bridge starts the program on the first call (allowing up to 3
          minutes for <code>npx</code> or <code>uvx</code> to download packages
          the first time), keeps it warm across calls, and stops it after 10
          minutes idle. Normal calls time out at 60 seconds, messages cap at 4
          MiB, each device holds at most 8 programs, and if a program crashes
          the next call restarts it after reporting the last line printed to{' '}
          <code>stderr</code>.
        </p>

        <h2>Exact-command approval, keys and changed tools</h2>
        <p>
          Because a stdio MCP server runs real code on your device, Blorple
          splits trust tightly across four parts (detailed in{' '}
          <External href={MCP_DOC_URL}>docs/MCP_PROGRAMS.md</External>):
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Trust boundaries between the model, Blorple, the bridge and the
            stdio MCP program.
          </caption>
          <thead>
            <tr>
              <th scope="col">Part</th>
              <th scope="col">Can</th>
              <th scope="col">Cannot</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">The model</th>
              <td>Ask to call an enabled tool</td>
              <td>Add a server, edit its command or approve a call</td>
            </tr>
            <tr>
              <th scope="row">Blorple</th>
              <td>Save approved commands and call their tools</td>
              <td>Read back variable values (stores names only)</td>
            </tr>
            <tr>
              <th scope="row">The bridge</th>
              <td>Start saved commands for requests with the pairing token</td>
              <td>Be reached from the network (binds 127.0.0.1 only)</td>
            </tr>
            <tr>
              <th scope="row">The program</th>
              <td>Anything your user on that device can do (files, network)</td>
              <td>Read the bridge token or coding-agent API keys</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <ul>
          <li>
            <strong>No shell in between:</strong>{' '}
            <External href={PROGRAM_SHEET_URL}>ProgramMcpSheet</External> lists
            the binary and each argument on its own line before you tap{' '}
            <strong>Approve and run</strong>. The bridge calls{' '}
            <code>exec.Command</code> directly without a shell, so{' '}
            <code>;</code>, <code>|</code> and <code>$HOME</code> stay literal
            text. Editing the command requires fresh approval.
          </li>
          <li>
            <strong>Keys stay on the device:</strong> variable values are
            written only to <code>mcp-servers.json</code> (mode{' '}
            <code>0600</code>) inside the bridge&apos;s config folder and are
            excluded from Blorple backups. Removing the server deletes them from
            the device first. The bridge passes only a minimal environment
            allow-list (<code>PATH</code>, <code>HOME</code>, locale and Termux
            vars) plus your typed variables, blocking overrides of{' '}
            <code>PATH</code> or <code>LD_*</code>.
          </li>
          <li>
            <strong>Changed tools do not run:</strong> in{' '}
            <External href={MCP_CLIENT_URL}>McpToolRegistry</External>, Blorple
            re-runs <code>tools/list</code> before every stdio tool call and
            checks the tool name, description, read-only flag and sorted input
            schema against what you approved. If anything changed, the call is
            blocked until you approve the server again in Connectors.
          </li>
          <li>
            <strong>Per-call prompts and limits:</strong> every tool call asks
            before running (you can allow tools marked read-only to run without
            asking, though the MCP spec notes that <code>readOnlyHint</code> is
            an unverified server hint). Server-to-client requests other than{' '}
            <code>ping</code> are refused, Strict Offline Mode blocks all stdio
            programs, and every call is logged as{' '}
            <em>Local program (stdio)</em>.
          </li>
        </ul>

        <h2>What to check before trusting a stdio MCP server</h2>
        <p>
          As the{' '}
          <External href={MCP_SECURITY_URL}>
            MCP local server security guide
          </External>{' '}
          warns, the <code>stdio</code> transport is not a sandbox. Approving a
          server is equivalent to typing that command into Termux or your Linux
          terminal yourself: it can read your files and contact any host on the
          internet.
        </p>
        <ul>
          <li>
            <strong>Check the package name and maintainer:</strong> typosquatted
            npm or PyPI packages run arbitrary code on start. Pin a specific
            version instead of blindly pulling <code>latest</code> when you can.
          </li>
          <li>
            <strong>Read the source and tool list:</strong> confirm what files
            or endpoints the server touches before approving it.
          </li>
          <li>
            <strong>Scope API keys tightly:</strong> pass read-only or
            single-project tokens rather than master account keys.
          </li>
          <li>
            <strong>Keep approval prompts on for unfamiliar tools:</strong> do
            not switch on read-without-asking unless you trust the server&apos;s
            annotations.
          </li>
        </ul>
        <p>
          For guarding coding agents on the same bridge, read{' '}
          <Link href="/blog/stop-coding-agent-rm-rf">
            how Blorple stops a coding agent from running rm -rf
          </Link>
          , <Link href="/blog/claude-code-on-android">Claude Code on Android</Link>
          , or <Link href="/blog/skill-md-local-ai-android">SKILL.md skills</Link>.
        </p>

        <h2>Frequently asked questions</h2>
      </Prose>

      <FaqList
        items={FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
