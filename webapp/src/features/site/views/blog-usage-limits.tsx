import Link from 'next/link';

import { BlogArticle } from './blog';
import { Phone, Prose } from '../page-parts';

const PR_URL = 'https://github.com/blorpleapp/blorple/pull/475';
const BRIDGE_PR_URL = 'https://github.com/blorpleapp/blorple/pull/476';
const RELEASES_URL = 'https://github.com/blorpleapp/blorple/releases';

export function UsageLimitsPost() {
  return (
    <BlogArticle
      path="/blog/check-claude-code-codex-usage-limits-android"
      kicker="News"
      muted="Coming to Blorple. "
      title="Check your Claude Code and Codex limits from your phone."
      breadcrumb="Usage limits on Android"
      lede="Blorple's Code mode is getting a Usage page: how much of your Claude Code, Codex and Antigravity limits is left, when each one resets, and which models used the tokens. It arrives in the next app release."
      published="2026-12-22"
      schemaTitle="Check Claude Code and Codex Usage Limits from an Android Phone"
      schemaDescription="Blorple's coming Usage page shows Claude Code, Codex and Antigravity limits, reset times and tokens by model on Android."
      relatedPaths={[
        '/blog/claude-code-on-android',
        '/blog/mobile-coding-agents-setup',
        '/blog/ai-coding-agent-on-android-termux',
        '/blog/blorple-1-0-68',
      ]}
      sources={[
        { label: 'GitHub: the Usage page change', href: PR_URL },
        { label: 'GitHub: bridge 1.4.0', href: BRIDGE_PR_URL },
        { label: 'GitHub: Blorple releases', href: RELEASES_URL },
      ]}
      ctaTitle="Run a coding agent from your phone."
      ctaBody="Blorple is a free, MIT-licensed Android app for chatting with AI models and driving coding agents in Termux. No account."
    >
      <Prose>
        <p>
          You send a long task to a coding agent, walk away, and come back to a
          usage limit. The Usage page shows that number before you start. Open
          Code mode, tap the three dots, then Usage.
        </p>
        <p>
          It is <strong>not in the current release, 1.0.68</strong>. The code is
          merged and ships with the next one. Watch{' '}
          <a href={RELEASES_URL} target="_blank" rel="noopener noreferrer">
            GitHub releases
          </a>
          .
        </p>

        <h2>What is left, and when it resets</h2>
        <p>
          Each window gets a bar, a percentage and a countdown. The bar turns
          amber when little is left and red when it is nearly gone.
        </p>
      </Prose>

      <figure className="article-figure">
        <Phone
          src="usage-limits"
          alt="Blorple's Usage page listing 5 hour and weekly limits left for Claude, Codex and Antigravity, with reset times"
        />
        <figcaption>
          Rendered from the app with sample numbers, not a real account.
        </figcaption>
      </figure>

      <Prose>
        <h2>Which model used the tokens</h2>
        <p>
          The second tab adds up tokens per model for today, 7 days or 30 days,
          split into input, output and cached, with a bar for each day.
        </p>
      </Prose>

      <figure className="article-figure">
        <Phone
          src="usage-by-model"
          alt="Blorple's By model tab with total tokens, a daily chart and tokens for each model"
        />
        <figcaption>
          Rendered from the app with sample numbers, not a real account.
        </figcaption>
      </figure>

      <Prose>
        <h2>What each agent reports</h2>
        <table>
          <thead>
            <tr>
              <th>Agent</th>
              <th>Limits left</th>
              <th>Tokens by model</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <td>Claude Code</td>
              <td>Yes</td>
              <td>Yes</td>
            </tr>
            <tr>
              <td>Codex</td>
              <td>Yes</td>
              <td>Yes</td>
            </tr>
            <tr>
              <td>Antigravity 1.5.22 or newer</td>
              <td>Yes</td>
              <td>No</td>
            </tr>
            <tr>
              <td>OpenCode, Gemini CLI, Qwen Code, pi</td>
              <td>No</td>
              <td>Yes</td>
            </tr>
          </tbody>
        </table>
        <p>
          Qwen Code and pi counts have only been checked against sample logs.
          An API-key sign-in has no plan limits to show.
        </p>

        <h2>Where the numbers come from</h2>
        <p>
          The bridge in Termux asks each agent with the agent&apos;s own
          command. No model runs, so checking costs nothing from your limit, and
          the bridge opens no login file. Token counts come from the session
          logs already on your device. Only counts, model names and dates reach
          the app.
        </p>
        <p>
          The last reading stays on screen when the device is unreachable.
          Strict Offline Mode skips the limits check.
        </p>

        <h2>Update the bridge now</h2>
        <p>
          The page needs Blorple 1.0.69 and bridge 1.4.0 or newer. In Termux,
          run the <Link href="/code">setup command</Link> once more.
        </p>
      </Prose>
    </BlogArticle>
  );
}
