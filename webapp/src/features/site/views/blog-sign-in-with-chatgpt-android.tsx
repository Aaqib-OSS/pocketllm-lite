import Link from 'next/link';
import { BlogArticle } from './blog';
import { GITHUB_REPO, SECURITY_URL } from '../config';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const OPENAI_SIWC_QUICKSTART = 'https://developers.openai.com/siwc/quickstart';
const OPENAI_SIWC_OSS =
  'https://developers.openai.com/siwc/token-sharing-open-source';
const OPENAI_SIWC_MODELS =
  'https://developers.openai.com/siwc/token-sharing-open-source/models-and-inference';
const OPENAI_SIWC_ERRORS =
  'https://developers.openai.com/siwc/token-sharing-open-source/errors-and-recovery';
const OPENAI_SIWC_TOKENS =
  'https://developers.openai.com/siwc/token-sharing-open-source/token-reference';
const OPENAI_SIWC_SESSIONS =
  'https://developers.openai.com/siwc/token-sharing-open-source/profiles-and-sessions';
const OPENAI_SIWC_LIMITS =
  'https://developers.openai.com/siwc/token-sharing-open-source/preview-limitations';
const CHATGPT_MANAGE_USAGE = 'https://chatgpt.com/settings/usage';

const SIGN_IN_CHATGPT_FAQ = [
  {
    question:
      'Can I use my ChatGPT plan in another app on Android without an API key?',
    answer:
      'Yes, if the app supports OpenAI Sign in with ChatGPT for plan usage and your account is eligible. Blorple 1.0.67 and newer use OAuth 2.0 with PKCE, so you sign in through your browser instead of pasting an API key.',
  },
  {
    question:
      'Does Sign in with ChatGPT give Blorple access to my ChatGPT chats or memory?',
    answer:
      'No. OpenAI documents that ChatGPT plan usage authorizes eligible Responses API requests only. It does not grant access to your ChatGPT conversations, memory, other account context, or an API key.',
  },
  {
    question:
      'Which ChatGPT plans work with Sign in with ChatGPT in open-source apps?',
    answer:
      'OpenAI developer docs state that eligible ChatGPT Plus and Pro users can use their ChatGPT plan in participating open-source apps. Workspace and policy rules can still restrict access.',
  },
  {
    question:
      'Where does Blorple store ChatGPT tokens, and are they in backups?',
    answer:
      'Blorple stores ChatGPT OAuth access, refresh, and ID tokens only in Android encrypted secure storage (FlutterSecureStorage). They are never saved in Hive settings and are excluded from encrypted .pllm backups.',
  },
  {
    question:
      'What happens to ChatGPT models when I turn on Strict Offline Mode?',
    answer:
      'Strict Offline Mode blocks ChatGPT sign-in, token refreshes, and Responses API requests, and greys out ChatGPT models in the picker. On-device GGUF and LiteRT-LM models, plus Ollama on 127.0.0.1, keep working.',
  },
  {
    question: 'How do I disconnect Blorple from my ChatGPT account?',
    answer:
      'Open Settings, then Providers, and tap Sign out on the ChatGPT card. Blorple asks OpenAI to revoke the refresh token and deletes local tokens immediately. You can also disconnect the app in ChatGPT settings.',
  },
];

export function SignInWithChatGptAndroidPost() {
  return (
    <BlogArticle
      path="/blog/sign-in-with-chatgpt-android"
      kicker="Guide"
      muted="Use your ChatGPT plan in another app "
      title="on Android without an API key."
      breadcrumb="Sign in with ChatGPT on Android"
      lede="OpenAI Sign in with ChatGPT lets eligible subscribers use their ChatGPT plan in another app on Android without paying for a separate API key. Here is how it works in Blorple 1.0.67, what leaves your phone, and how limits and sign-out work."
      published="2026-12-14"
      schemaTitle="Use Your ChatGPT Plan in Another App on Android Without an API Key"
      schemaDescription="How to use your ChatGPT plan in another app on Android with Sign in with ChatGPT and no API key. OAuth 2.0 PKCE setup in Blorple 1.0.67, limits, token security, Strict Offline, and sign-out."
      relatedPaths={[
        '/blog/strict-offline-is-not-airplane-mode',
        '/blog/cloud-coding-agents-on-android',
        '/blog/local-openai-api-android',
        '/blog/audit-network-traffic-netguard',
      ]}
      sources={[
        {
          label: 'OpenAI: Sign in with ChatGPT quickstart',
          href: OPENAI_SIWC_QUICKSTART,
        },
        {
          label: 'OpenAI: ChatGPT plan usage in open-source apps',
          href: OPENAI_SIWC_OSS,
        },
        {
          label: 'OpenAI: Models and inference (Responses API)',
          href: OPENAI_SIWC_MODELS,
        },
        {
          label: 'OpenAI: Errors, limits, and disconnection',
          href: OPENAI_SIWC_ERRORS,
        },
        {
          label: 'OpenAI: Token lifetimes and reference',
          href: OPENAI_SIWC_TOKENS,
        },
        {
          label: 'OpenAI: Accounts, sessions, and revocation',
          href: OPENAI_SIWC_SESSIONS,
        },
        {
          label: 'OpenAI: Preview limitations for ChatGPT plan usage',
          href: OPENAI_SIWC_LIMITS,
        },
        {
          label: 'ChatGPT usage settings',
          href: CHATGPT_MANAGE_USAGE,
        },
        {
          label: 'Blorple source code on GitHub',
          href: GITHUB_REPO,
        },
        {
          label: 'Blorple security policy',
          href: SECURITY_URL,
        },
      ]}
      ctaTitle="Keep local models and your ChatGPT plan in one Android app."
      ctaBody="Blorple is free, MIT-licensed, and requires no Blorple account. Run GGUF and LiteRT-LM models offline, or sign in with ChatGPT when you want a cloud model."
    >
      <JsonLd data={faqPage(SIGN_IN_CHATGPT_FAQ)} />
      <Prose>
        <p>
          You can <strong>use your ChatGPT plan in another app</strong> on
          Android without setting up separate API billing or pasting an OpenAI
          API key. OpenAI&apos;s{' '}
          <a href={OPENAI_SIWC_QUICKSTART} rel="noopener noreferrer">
            Sign in with ChatGPT
          </a>{' '}
          includes an optional ChatGPT plan usage flow for open-source clients,
          and Blorple shipped support for it in version 1.0.67.
        </p>
        <p>
          If you already pay for ChatGPT, you have probably wanted one Android
          app that runs local models offline, reads your files, or connects to
          MCP tools, yet still reaches a cloud model when online. Until
          recently, that meant opening a separate OpenAI API account and copying
          an <code>sk-</code> key into the app.
        </p>
        <p>
          Blorple is an independent, MIT-licensed open-source Android app.
          OpenAI does not endorse or sponsor Blorple; Blorple simply implements
          OpenAI&apos;s documented{' '}
          <a href={OPENAI_SIWC_OSS} rel="noopener noreferrer">
            open-source Sign in with ChatGPT flow
          </a>
          .
        </p>

        <h2>How Sign in with ChatGPT works without an API key</h2>
        <p>
          Blorple uses OAuth 2.0 with PKCE (<code>S256</code>) and dynamic
          client registration instead of a static API key or an embedded client
          secret.
        </p>
        <p>
          On first sign-in, Blorple creates a persistent opaque host ID (
          <code>urn:uuid:...</code>), opens a temporary callback listener on{' '}
          <code>127.0.0.1</code>, and launches <code>auth.openai.com</code> in
          your phone&apos;s browser with fresh <code>state</code>,{' '}
          <code>nonce</code>, and PKCE values. After you approve access, OpenAI
          returns an authorization code and an issued <code>client_id</code> to
          that local callback. Blorple validates the state and ID token claims,
          exchanges the code with <code>auth.openai.com</code>, and saves the
          issued client ID for later sign-ins.
        </p>
        <p>
          Chat requests go straight to{' '}
          <code>https://api.openai.com/v1/responses</code> with{' '}
          <code>store: false</code> and <code>stream: true</code>, per
          OpenAI&apos;s{' '}
          <a href={OPENAI_SIWC_MODELS} rel="noopener noreferrer">
            Models and inference docs
          </a>
          . Blorple fetches available models from{' '}
          <code>https://api.openai.com/v1/models</code> instead of hardcoding a
          list.
        </p>
        <ul>
          <li>
            <strong>No access to your ChatGPT history:</strong> OpenAI states
            that plan usage authorizes eligible Responses API requests only, not
            your ChatGPT conversations, memory, or API keys.
          </li>
          <li>
            <strong>Preview route limits:</strong> Per OpenAI&apos;s{' '}
            <a href={OPENAI_SIWC_LIMITS} rel="noopener noreferrer">
              preview limitations
            </a>
            , this route rejects <code>temperature</code>, <code>top_p</code>,
            and <code>max_output_tokens</code>, so Blorple omits them.
            Embeddings are not supported on this endpoint.
          </li>
        </ul>

        <h2>Who can use a ChatGPT plan in another app</h2>
        <p>
          OpenAI&apos;s{' '}
          <a href={OPENAI_SIWC_QUICKSTART} rel="noopener noreferrer">
            Sign in with ChatGPT quickstart
          </a>{' '}
          states that eligible <strong>ChatGPT Plus and Pro</strong> users can
          use their ChatGPT plan for AI requests in participating open-source
          apps, and that ChatGPT plan usage is open to open-source clients.
        </p>
        <p>
          Plan usage is a separate permission from plain login. During sign-in,
          Blorple requests the <code>chatgpt.tokens.use.direct</code> scope so
          you explicitly approve using your ChatGPT plan. If you decline that
          permission, or if your plan, workspace, or regional policy is not
          eligible, OpenAI blocks inference (for example with{' '}
          <code>subscription_sharing_user_not_eligible</code>, HTTP 403) and
          Blorple shows a short message explaining that the plan or workspace
          cannot be used with Blorple.
        </p>

        <h2>How to connect ChatGPT in Blorple on Android</h2>
        <p>
          Blorple is free, MIT-licensed, and does not ask for a Blorple account.
          Sign in with ChatGPT is off until you turn it on.
        </p>
        <ol>
          <li>
            <strong>Install Blorple 1.0.67 or newer</strong> from the{' '}
            <Link href="/download">Android download page</Link> (or{' '}
            <a href={`${GITHUB_REPO}/releases`} rel="noopener noreferrer">
              GitHub Releases
            </a>
            ).
          </li>
          <li>
            <strong>Check Strict Offline Mode.</strong> Open{' '}
            <strong>Settings &gt; Privacy &amp; Network Centre</strong> and
            make sure <strong>Strict Offline Mode</strong> is off. When it is
            on, Blorple blocks ChatGPT sign-in and labels the button Offline.
          </li>
          <li>
            <strong>Open Providers.</strong> Go to{' '}
            <strong>Settings &gt; Providers</strong> (you can also reach it from
            the chat model sheet via{' '}
            <strong>Get more models &gt; Use cloud providers &gt; ChatGPT</strong>
            ). Under <strong>Not connected</strong>, the first card is{' '}
            <strong>ChatGPT</strong>.
          </li>
          <li>
            <strong>Start sign-in.</strong> Tap <strong>Continue</strong> on the
            ChatGPT card to launch the Continue with ChatGPT flow in your
            browser. Sign in to OpenAI, review the requested scopes, and
            approve.
          </li>
          <li>
            <strong>Return to Blorple.</strong> The browser hands the callback
            back to Blorple over <code>127.0.0.1</code>. After the token
            exchange finishes, the ChatGPT card moves to the{' '}
            <strong>Connected</strong> tab with <strong>Signed in</strong>,{' '}
            <strong>Manage usage</strong>, and <strong>Sign out</strong>.
          </li>
          <li>
            <strong>Pick a ChatGPT model in Chat.</strong> Open the model
            selector. ChatGPT models appear in a cloud group tagged{' '}
            <strong>Leaves this phone</strong>, each model displays{' '}
            <strong>Using ChatGPT plan</strong>, and the group header includes a{' '}
            <strong>Manage usage</strong> shortcut.
          </li>
        </ol>

        <h2>
          ChatGPT sign-in vs. API key vs. local models on Android
        </h2>
        <p>
          In Blorple, you do not have to pick one mode forever. You can keep
          local GGUF or LiteRT-LM models on the phone for offline or private
          work, connect your own OpenAI-compatible endpoint or Ollama server,
          and sign in with ChatGPT for cloud chat when online. Here is how the
          three options compare.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Comparison of Sign in with ChatGPT, a custom OpenAI-compatible
            endpoint with an API key, and a local on-device model in Blorple.
          </caption>
          <thead>
            <tr>
              <th scope="col">Approach</th>
              <th scope="col">What you need</th>
              <th scope="col">What leaves the phone</th>
              <th scope="col">Works offline</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Sign in with ChatGPT (ChatGPT plan)</th>
              <td>
                Eligible ChatGPT plan and a browser sign-in in Settings &gt;
                Providers. No API key.
              </td>
              <td>
                OAuth tokens go only to auth.openai.com and api.openai.com.
                Model ID and conversation messages go to OpenAI Responses API
                with store: false.
              </td>
              <td>
                No. Blocked by Strict Offline Mode and unavailable without
                internet.
              </td>
            </tr>
            <tr>
              <th scope="row">
                Your own OpenAI-compatible endpoint with a key
              </th>
              <td>
                Base URL, model ID, and API key for your chosen cloud host (or a
                self-hosted Ollama, LM Studio, or vLLM server).
              </td>
              <td>
                API key, prompts, attachments, and model parameters go to the
                server you configure. For a LAN or localhost server, traffic
                stays on your network or device.
              </td>
              <td>
                No for remote hosts. Only if the server runs on this device
                (127.0.0.1) or your local network without internet.
              </td>
            </tr>
            <tr>
              <th scope="row">Local model on the phone</th>
              <td>
                A downloaded GGUF (llama.cpp) or LiteRT-LM (.litertlm) file and
                enough phone RAM and storage. No account or key.
              </td>
              <td>
                Nothing during chat. Prompts, files, and replies stay on the
                phone.
              </td>
              <td>
                Yes, including in airplane mode and under Strict Offline Mode.
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          That table is why Blorple stamps <strong>Leaves this phone</strong> on
          every cloud model group in the picker. If you switch from an offline
          GGUF model to a ChatGPT plan model, the boundary is visible before you
          send the next message.
        </p>

        <h2>Usage limits, token storage, and Strict Offline</h2>

        <h3>How usage counts against your limits</h3>
        <p>
          Per OpenAI&apos;s{' '}
          <a href={OPENAI_SIWC_ERRORS} rel="noopener noreferrer">
            errors and recovery docs
          </a>
          , requests count against your ChatGPT plan usage (or available credits
          where applicable), and an app-specific cap can apply on top of your
          overall plan limit.
        </p>
        <p>
          If you hit a limit, OpenAI returns{' '}
          <code>subscription_sharing_usage_limit_exceeded</code> (HTTP 429) and
          stops inference without silently switching to another billing path.
          Blorple shows a short message pointing to{' '}
          <a href={CHATGPT_MANAGE_USAGE} rel="noopener noreferrer">
            chatgpt.com/settings/usage
          </a>
          . You can also tap <strong>Manage usage</strong> in the model picker
          or in <strong>Settings &gt; Providers</strong> at any time.
        </p>

        <h3>Token lifetimes and Android secure storage</h3>
        <p>
          OpenAI&apos;s{' '}
          <a href={OPENAI_SIWC_TOKENS} rel="noopener noreferrer">
            token reference
          </a>{' '}
          sets access tokens to 1 hour (<code>expires_in: 3600</code>) and
          refresh tokens to 30 days, rotating on every refresh. Blorple
          serializes refreshes so simultaneous requests share one refresh
          instead of invalidating a rotated token.
        </p>
        <p>
          Blorple stores ChatGPT tokens exclusively in Android encrypted secure
          storage (<code>FlutterSecureStorage</code>), never in Hive settings
          and never in encrypted <code>.pllm</code> backups. A strict host
          allow-list in <code>ChatGptAuthService</code> limits those tokens to
          HTTPS calls to <code>auth.openai.com</code> and{' '}
          <code>api.openai.com</code>.
        </p>

        <h3>Strict Offline Mode and readable errors</h3>
        <p>
          Every ChatGPT auth and inference call passes through{' '}
          <code>NetworkGateway</code>. Turning on{' '}
          <strong>Strict Offline Mode</strong> in{' '}
          <strong>Settings &gt; Privacy &amp; Network Centre</strong> blocks
          ChatGPT sign-in, token refreshes, and Responses API requests, and
          greys out ChatGPT models in the picker while local GGUF, LiteRT-LM,
          and <code>127.0.0.1</code> Ollama models stay usable. See{' '}
          <Link href="/blog/strict-offline-is-not-airplane-mode">
            Strict Offline is not airplane mode
          </Link>{' '}
          for what the switch covers.
        </p>
        <p>
          Temporary outages (HTTP 502, 503, or 504) retry briefly before
          streaming starts and never sign you out. Usage limits, outages,
          cancelled sign-ins, and expired links show short messages instead of
          raw error pages. Only a terminal refresh error such as{' '}
          <code>invalid_grant</code>, <code>invalid_refresh_token</code>, or{' '}
          <code>refresh_token_invalidated</code> clears the local session and
          asks you to sign in again.
        </p>

        <h2>How to sign out or disconnect an app from ChatGPT</h2>
        <ul>
          <li>
            <strong>Sign out in Blorple:</strong> Open{' '}
            <strong>Settings &gt; Providers</strong> and tap{' '}
            <strong>Sign out</strong> on the ChatGPT card. Following
            OpenAI&apos;s{' '}
            <a href={OPENAI_SIWC_SESSIONS} rel="noopener noreferrer">
              session revocation docs
            </a>
            , Blorple queries{' '}
            <code>auth.openai.com/.well-known/openid-configuration</code> for
            the <code>revocation_endpoint</code>, asks OpenAI to revoke the
            refresh token (with an 8-second timeout), and always deletes local
            tokens from Android secure storage even if offline.
          </li>
          <li>
            <strong>Disconnect in ChatGPT settings:</strong> You can also revoke
            an app in ChatGPT settings and review app usage at{' '}
            <a href={CHATGPT_MANAGE_USAGE} rel="noopener noreferrer">
              chatgpt.com/settings/usage
            </a>
            . OpenAI&apos;s{' '}
            <a href={OPENAI_SIWC_ERRORS} rel="noopener noreferrer">
              errors and recovery docs
            </a>{' '}
            note that OpenAI does not push a live disconnect event to the app;
            instead, the next request or refresh returns a terminal auth error,
            and Blorple clears the invalid tokens and asks you to sign in again.
          </li>
        </ul>

        <h2>Frequently asked questions</h2>
      </Prose>

      <FaqList
        items={SIGN_IN_CHATGPT_FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
