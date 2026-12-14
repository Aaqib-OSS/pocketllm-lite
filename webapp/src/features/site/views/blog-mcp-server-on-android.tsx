import Link from 'next/link';
import { BlogArticle } from './blog';
import { GITHUB_REPO, SECURITY_URL } from '../config';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const MCP_INTRO_URL = 'https://modelcontextprotocol.io/docs/getting-started/intro';
const MCP_TRANSPORTS_URL =
  'https://modelcontextprotocol.io/specification/2025-06-18/basic/transports';
const MCP_TOOLS_SPEC_URL =
  'https://modelcontextprotocol.io/specification/2025-06-18/server/tools';
const DEEPWIKI_MCP_DOCS_URL =
  'https://docs.devin.ai/work-with-devin/deepwiki-mcp';

const MCP_ANDROID_FAQ = [
  {
    question: 'Can I connect a stdio MCP server directly inside an Android chat app?',
    answer:
      'No. The stdio transport works by launching a local subprocess and talking over standard input and output, which desktop apps can do but standard Android chat apps cannot. To use a server from Android, it needs a Streamable HTTP or legacy SSE endpoint over HTTPS, on your local network, or on loopback.',
  },
  {
    question: 'Is SSE deprecated in the Model Context Protocol?',
    answer:
      'Yes. The older dual-endpoint HTTP+SSE transport from the 2024-11-05 specification was replaced by Streamable HTTP starting in the 2025-03-26 specification and kept that way in 2025-06-18. Older servers still expose /sse endpoints, so Blorple tries Streamable HTTP first and falls back to legacy SSE.',
  },
  {
    question: 'Do I need a paid API key to test an MCP server on Android?',
    answer:
      'No. You can test with a free, keyless remote server such as DeepWiki at https://mcp.deepwiki.com/mcp for public GitHub repositories, or with a server running on your own PC over Wi-Fi. When a server does require an access token, Blorple lets you add it in the Authorization header or a custom header name.',
  },
  {
    question: 'Does Strict Offline mode block MCP servers?',
    answer:
      'Strict Offline mode blocks remote internet servers and LAN servers on other machines. It allows only loopback servers running on the phone itself, such as 127.0.0.1 or localhost.',
  },
  {
    question: 'Can an on-device local model call MCP tools on Android?',
    answer:
      'Yes. In Blorple, MCP tools work with both local models running on the phone (GGUF via llama.cpp and LiteRT-LM) and connected providers such as Ollama or any OpenAI-compatible server. Small models on a phone may pick tools or format arguments less reliably than larger models, so you still review every call before it runs.',
  },
];

export function McpServerOnAndroidPost() {
  return (
    <BlogArticle
      path="/blog/mcp-server-on-android"
      kicker="Guide"
      muted="Connect an MCP server on Android "
      title="in four steps (HTTP, SSE, and LAN)."
      breadcrumb="MCP server on Android"
      lede="Use an MCP server on Android with Blorple 1.0.67 over Streamable HTTP or legacy SSE, on HTTPS or your local network, with approval before every tool call."
      published="2026-12-14"
      schemaTitle="Connect an MCP server on Android in 4 steps (Streamable HTTP, SSE & LAN)"
      schemaDescription="How to connect an MCP server on Android using Blorple 1.0.67. Covers Streamable HTTP vs legacy SSE, why stdio does not work in mobile chat apps, 4-step setup, and what a tool server can see."
      relatedPaths={[
        '/blog/use-pc-ollama-lm-studio-from-android',
        '/blog/strict-offline-is-not-airplane-mode',
        '/blog/local-openai-api-android',
        '/blog/ai-coding-agent-on-android-termux',
      ]}
      sources={[
        {
          label: 'Model Context Protocol: Introduction',
          href: MCP_INTRO_URL,
        },
        {
          label: 'MCP Specification (2025-06-18): Transports',
          href: MCP_TRANSPORTS_URL,
        },
        {
          label: 'MCP Specification (2025-06-18): Tools and Security Considerations',
          href: MCP_TOOLS_SPEC_URL,
        },
        {
          label: 'Devin Docs: DeepWiki MCP Server',
          href: DEEPWIKI_MCP_DOCS_URL,
        },
        {
          label: 'Blorple source code and changelog (v1.0.67)',
          href: `${GITHUB_REPO}/blob/main/CHANGELOG.md`,
        },
        {
          label: 'Blorple security policy',
          href: SECURITY_URL,
        },
      ]}
      ctaTitle="Add your first MCP server in a minute."
      ctaBody="Blorple 1.0.67 is free, MIT-licensed, and needs no account. Connect remote HTTPS or LAN MCP tools to local models or your own provider."
    >
      <JsonLd data={faqPage(MCP_ANDROID_FAQ)} />
      <Prose>
        <p>
          Yes, you can connect an <strong>MCP server on Android</strong> today
          if the server speaks Streamable HTTP or legacy SSE over HTTP. Most MCP
          setup guides assume a desktop app running local <code>stdio</code>{' '}
          commands, which is why people hit a wall looking for an MCP client app
          for a phone. In{' '}
          <a
            href={`${GITHUB_REPO}/blob/main/CHANGELOG.md`}
            target="_blank"
            rel="noopener noreferrer"
          >
            Blorple 1.0.67
          </a>
          , you tap <strong>+</strong> then <strong>MCP server</strong> (or
          paste a URL ending in <code>/mcp</code> or <code>/sse</code> right
          into chat), let the app fetch the tool list, and approve each tool
          call before it runs.
        </p>
        <p>
          That short setup hides two things you should know before pasting a
          URL. First, not every MCP server you find on GitHub can run from a
          phone. Second, connecting a tool server changes what leaves your
          device, even when your language model stays local. This guide walks
          through both, then gives you a four-step setup you can test with a
          free public server that needs no API key.
        </p>

        <h2>What MCP is, and why transports matter on Android</h2>
        <p>
          The{' '}
          <a href={MCP_INTRO_URL} target="_blank" rel="noopener noreferrer">
            Model Context Protocol (MCP)
          </a>{' '}
          is an open-source standard for connecting AI apps to external tools
          and data sources. The official docs compare it to a USB-C port for AI
          apps: instead of writing a custom integration for every service, an
          MCP client connects to any MCP server using JSON-RPC messages, asks
          for its tools via <code>tools/list</code>, and invokes them with{' '}
          <code>tools/call</code>.
        </p>
        <p>
          On desktop, most tutorials still start with <code>stdio</code>. In the{' '}
          <a
            href={MCP_TRANSPORTS_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            MCP 2025-06-18 transport specification
          </a>
          , <code>stdio</code> means the client spawns the server as a local
          subprocess (often through <code>npx</code> or <code>uvx</code>) and
          talks to it over standard input and output. An Android chat app runs
          inside the Android app sandbox without a desktop Node or Python
          runtime, so it cannot launch arbitrary <code>stdio</code> servers
          directly.
        </p>
        <p>
          For phones, network transports are what matter. The{' '}
          <a
            href={MCP_TRANSPORTS_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            2025-06-18 MCP specification
          </a>{' '}
          (which Blorple targets) defines <strong>Streamable HTTP</strong> as
          the standard remote transport: the server exposes a single HTTP
          endpoint (commonly ending in <code>/mcp</code>) that accepts{' '}
          <code>POST</code> and <code>GET</code> requests and can stream replies
          with Server-Sent Events. Streamable HTTP replaced the older
          dual-endpoint <strong>HTTP+SSE</strong> transport from protocol
          version <code>2024-11-05</code> (deprecated starting in{' '}
          <code>2025-03-26</code>). Because many hosted and self-hosted servers
          still expose legacy <code>/sse</code> URLs, Blorple defaults to Auto
          mode: it tries Streamable HTTP first and falls back to legacy SSE when
          needed.
        </p>

        <h2>Which MCP servers work on Android</h2>
        <p>
          Whether a server works from your phone comes down to two checks: its
          transport and its address. Blorple allows <code>https://</code>{' '}
          anywhere, restricts plain <code>http://</code> to your phone or
          private local network, and does not spawn <code>stdio</code>{' '}
          subprocesses from chat.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Comparison of MCP server types and whether each works on Android in
            Blorple 1.0.67.
          </caption>
          <thead>
            <tr>
              <th scope="col">Server type</th>
              <th scope="col">Works on Android in Blorple?</th>
              <th scope="col">Transport and network rule</th>
              <th scope="col">Under Strict Offline</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Remote HTTPS server (Streamable HTTP)</th>
              <td>Yes</td>
              <td>
                Standard single endpoint (for example <code>/mcp</code>) over{' '}
                <code>https://</code>
              </td>
              <td>Blocked</td>
            </tr>
            <tr>
              <th scope="row">Remote HTTPS server (legacy SSE)</th>
              <td>Yes</td>
              <td>
                Legacy <code>/sse</code> handshake over <code>https://</code>{' '}
                (deprecated in MCP spec, supported as fallback)
              </td>
              <td>Blocked</td>
            </tr>
            <tr>
              <th scope="row">Home PC or NAS on Wi-Fi (LAN HTTP)</th>
              <td>Yes</td>
              <td>
                Plain <code>http://</code> allowed on private local network
                addresses
              </td>
              <td>Blocked</td>
            </tr>
            <tr>
              <th scope="row">Server on the phone itself (loopback HTTP)</th>
              <td>Yes</td>
              <td>
                Plain <code>http://</code> allowed on <code>127.0.0.1</code> or{' '}
                <code>localhost</code>
              </td>
              <td>Allowed</td>
            </tr>
            <tr>
              <th scope="row">Public plain HTTP server</th>
              <td>No</td>
              <td>
                Rejected by URL check; remote internet servers must use{' '}
                <code>https://</code>
              </td>
              <td>Blocked</td>
            </tr>
            <tr>
              <th scope="row">Local stdio server (npx, uvx, Python CLI)</th>
              <td>No</td>
              <td>
                Requires spawning a local subprocess; not supported from the
                Android chat app
              </td>
              <td>Not applicable</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          If the tool you want only ships as a <code>stdio</code> command, you
          have one practical workaround: run it on a PC on your home Wi-Fi
          behind an HTTP MCP wrapper or gateway that exposes a Streamable HTTP
          endpoint on your LAN, then point Blorple at that LAN address. If you
          run a server locally on a computer or on your phone, keep the{' '}
          <a
            href={MCP_TRANSPORTS_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            MCP transport security warning
          </a>{' '}
          in mind: local HTTP servers should validate the <code>Origin</code>{' '}
          header against DNS rebinding, bind to <code>127.0.0.1</code> when
          other devices do not need access, and require authentication.
        </p>

        <h2>How to connect an MCP server on Android in four steps</h2>
        <p>
          To test the flow without creating an account or generating an API key,
          you can use the public DeepWiki MCP server documented in the{' '}
          <a
            href={DEEPWIKI_MCP_DOCS_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            official Devin Docs
          </a>
          . Per those docs, <code>https://mcp.deepwiki.com/mcp</code> is free,
          requires no authentication for public GitHub repositories, uses
          Streamable HTTP, and exposes three tools:{' '}
          <code>read_wiki_structure</code>, <code>read_wiki_contents</code>, and{' '}
          <code>ask_wiki_question</code>.
        </p>
        <ol>
          <li>
            <strong>Open the connect sheet in Blorple 1.0.67.</strong> In any
            chat, tap <strong>+</strong> and choose <strong>MCP server</strong>.
            You can also paste a URL ending in <code>/mcp</code> or{' '}
            <code>/sse</code> directly into the message box and tap the{' '}
            <strong>Connect as MCP server</strong> chip that appears.
          </li>
          <li>
            <strong>Enter the server URL and optional token.</strong> Paste{' '}
            <code>https://mcp.deepwiki.com/mcp</code> (or your own server URL).
            Leave the name blank to use the hostname, or type a label you will
            recognise later. If your server requires a key, paste it into the
            optional token field; by default Blorple sends it in the{' '}
            <code>Authorization</code> header.
          </li>
          <li>
            <strong>Tap Connect and wait for tool discovery.</strong> Blorple
            runs the MCP handshake and calls <code>tools/list</code> before
            saving anything. If the server is unreachable or rejects your token,
            nothing broken gets saved. Once it succeeds, Blorple shows the
            discovered tool count, saves the server, and switches Tools on.
          </li>
          <li>
            <strong>Ask a question and review the approval prompt.</strong> Ask
            your loaded model something that needs that server, such as a
            question about a public GitHub repository. When the model picks a
            tool (for example <code>ask_wiki_question</code>), Blorple stops and
            asks you to approve the call before sending the request.
          </li>
        </ol>
        <p>
          If your server expects a non-standard header name (such as{' '}
          <code>X-API-Key</code> instead of <code>Authorization</code>) or needs
          you to force Streamable HTTP or legacy SSE instead of Auto, add or
          edit the server under <strong>Settings › Connectors</strong>. You can
          also toggle individual servers off or remove them from that screen at
          any time.
        </p>

        <h2>Local phone models vs connected providers with MCP</h2>
        <p>
          Blorple&apos;s MCP client works with whichever model you have active:
          an on-device GGUF model through <code>llama.cpp</code>, a Google
          LiteRT-LM (<code>.litertlm</code>) model, or a connected server such
          as Ollama or any OpenAI-compatible API. You do not have to switch to a
          commercial cloud app just to use MCP tools from Android.
        </p>
        <p>
          Be realistic about small models, though. Calling an MCP tool requires
          the model to read tool schemas, decide when a tool is actually needed,
          and produce valid JSON arguments that match the server&apos;s input
          schema. Small on-device models can pick tools or format arguments less
          reliably than larger models running on a desktop GPU or remote
          provider. If a small local model keeps skipping a tool or passing
          malformed fields, pointing Blorple at a larger model on your home PC
          over Wi-Fi is often the cleanest fix. Our{' '}
          <Link href="/blog/use-pc-ollama-lm-studio-from-android">
            guide to using PC Ollama or LM Studio from Android
          </Link>{' '}
          covers that setup.
        </p>

        <h2>What an MCP tool server can see</h2>
        <p>
          Connecting an MCP server changes your privacy boundary, even if your
          chat model runs offline on your phone. A local model keeps your chat
          history on the device, whereas a remote MCP server receives every tool
          call you approve for it.
        </p>
        <p>
          Specifically, whenever you approve a tool call, the MCP server sees:
        </p>
        <ul>
          <li>
            <strong>The tool name and arguments.</strong> Whatever the model
            passes into the tool parameters (a search query, repository name,
            note text, or ID) is sent in the JSON-RPC <code>tools/call</code>{' '}
            request to that server.
          </li>
          <li>
            <strong>Your network metadata and auth header.</strong> The server
            sees the request origin IP (and any custom or{' '}
            <code>Authorization</code> token you attached to that server).
          </li>
          <li>
            <strong>Session headers.</strong> During the session, the client
            exchanges standard MCP protocol headers such as{' '}
            <code>MCP-Protocol-Version</code> and any{' '}
            <code>Mcp-Session-Id</code> issued by the server.
          </li>
        </ul>
        <p>
          Two practical rules follow from this. First, treat every tool approval
          card as a real network boundary: read the tool name, the server host,
          and the arguments before tapping approve, because the model might copy
          sensitive text from earlier in the chat into a tool argument. Second,
          only connect servers you trust. In addition to reading the arguments
          you send, an untrusted MCP server controls the text returned to your
          model, which can steer later replies (prompt injection via tool
          output).
        </p>
        <p>
          Blorple adds several guardrails around this flow in code. Every MCP
          tool call asks for confirmation first, matching the human-in-the-loop
          guidance in the{' '}
          <a
            href={MCP_TOOLS_SPEC_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            MCP tools specification
          </a>
          . Access tokens are kept in platform secure storage rather than plain
          settings. Public endpoints must use <code>https://</code>. Requests go
          through Blorple&apos;s network gateway so they respect{' '}
          <Link href="/blog/strict-offline-is-not-airplane-mode">
            Strict Offline mode
          </Link>{' '}
          (which allows only loopback servers on the phone itself) and appear in
          the in-app network audit log.
        </p>

        <h2>Getting started on your phone</h2>
        <p>
          If you want an MCP client app on Android with no account and full
          visibility into what leaves the phone, install Blorple 1.0.67 from the{' '}
          <Link href="/download">download page</Link> or read the source on{' '}
          <a href={GITHUB_REPO} target="_blank" rel="noopener noreferrer">
            GitHub
          </a>
          . Start with a read-only server like DeepWiki or a self-hosted LAN
          server, watch the approval card on your first call, and only add
          write-capable tokens once you are comfortable with how your chosen
          model calls tools.
        </p>

        <h2>Frequently asked questions</h2>
      </Prose>

      <FaqList items={MCP_ANDROID_FAQ} />
    </BlogArticle>
  );
}
