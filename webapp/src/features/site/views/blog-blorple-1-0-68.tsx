import Link from 'next/link';
import { BlogArticle } from './blog';
import { Phone, Prose } from '../page-parts';

const RELEASE_URL =
  'https://github.com/blorpleapp/blorple/releases/tag/v1.0.68';
const PREVIOUS_URL =
  'https://github.com/blorpleapp/blorple/releases/tag/v1.0.67';
const CHANGELOG_URL =
  'https://github.com/blorpleapp/blorple/blob/main/CHANGELOG.md';

export function Blorple1068Post() {
  return (
    <BlogArticle
      path="/blog/blorple-1-0-68"
      kicker="News"
      muted="Blorple 1.0.68. "
      title="Projects, automations and live web previews."
      breadcrumb="Blorple 1.0.68"
      lede="Ask your phone for a web page and you can now use it without leaving the chat. Version 1.0.68 also adds projects, automations and a view into what your coding agent's sub-agents are doing."
      published="2026-12-17"
      schemaTitle="Blorple 1.0.68: Projects, Automations and Live Web Previews on Android"
      schemaDescription="Release notes for Blorple 1.0.68: projects, automations, live web previews, draft cards, sub-agent activity in Code mode, Lite mode and a smaller APK."
      relatedPaths={[
        '/blog/ai-coding-agent-on-android-termux',
        '/blog/best-local-llm-8gb-android',
        '/blog/local-rag-pdf-android',
        '/blog/stop-coding-agent-rm-rf',
      ]}
      sources={[
        { label: 'GitHub: Blorple v1.0.68 release', href: RELEASE_URL },
        { label: 'GitHub: Blorple v1.0.67 release', href: PREVIOUS_URL },
        { label: 'GitHub: full changelog', href: CHANGELOG_URL },
      ]}
      ctaTitle="Try 1.0.68 on your phone."
      ctaBody="Blorple is a free, MIT-licensed Android app for chatting with AI models on your phone or your own server. No account."
    >
      <Prose>
        <p>
          Blorple 1.0.68 is out today as a free APK on{' '}
          <a href={RELEASE_URL} target="_blank" rel="noopener noreferrer">
            GitHub
          </a>
          . Most phones need the <code>arm64-v8a</code> file, which is now 86
          MB. In 1.0.67 it was 210 MB.
        </p>

        <h2>A web page you can use, inside the chat</h2>
        <p>
          When a reply contains HTML, or a coding agent saves an HTML file on
          your phone, you get a Preview button. It opens full screen, with a
          Code tab next to it for reading the source. The page below was
          written by an agent from one message and opened from that chat.
        </p>
      </Prose>

      <figure className="article-figure">
        <Phone
          src="v1-0-68-web-preview"
          alt="Blorple showing a live preview of a glass-style web page with theme buttons and a blur slider, with Preview and Code tabs at the top"
        />
        <figcaption>A generated web page running in Blorple on a Pixel 10.</figcaption>
      </figure>

      <Prose>
        <h2>Projects keep one job in one place</h2>
        <p>
          A project holds its own chats, documents, persona, default model and
          memory. Create one from the sidebar, or ask for one in chat. It is
          for the things you come back to: a trip, a course, an app you are
          building.
        </p>
      </Prose>

      <figure className="article-figure">
        <Phone
          src="v1-0-68-projects"
          alt="The New project sheet in Blorple with fields for project name, persona and default model"
        />
        <figcaption>Creating a project in 1.0.68.</figcaption>
      </figure>

      <Prose>
        <h2>Automations tell you when something changes</h2>
        <p>
          Point an automation at a web page, a feed, a project&apos;s files or
          your notes and pick a schedule. You get a summary when it changes.
          Background checks never run a model, and Strict Offline blocks the
          web sources. Some phones delay these checks to save battery.
        </p>

        <h2>Emails and texts arrive as drafts</h2>
        <p>
          Ask for an email or a text message and it comes back as a card. Edit
          it, copy it, or open it in your mail or messaging app. Blorple does
          not send it for you.
        </p>

        <h2>Code mode shows what the agent is doing</h2>
        <ul>
          <li>
            Every sub-agent gets a row with a live timer. Tap one to read its
            task, tool calls and messages.
          </li>
          <li>Paired devices sit in one switcher, and you can speak a prompt.</li>
          <li>
            The bridge in Termux is now 1.3.0, with <code>blorple</code>{' '}
            commands and a Start bridge button.
          </li>
          <li>
            Bypass all now approves every request without asking, including
            file changes and destructive commands. It is off until you turn it
            on for a session.
          </li>
        </ul>

        <h2>Faster, and lighter on older phones</h2>
        <ul>
          <li>Long replies stream smoothly.</li>
          <li>
            Long chats are summarized after a reply instead of before it, so
            you are not waiting on that when you press send.
          </li>
          <li>Each reply loads only the tools it is likely to need.</li>
          <li>
            Lite mode sets a smaller context, shorter replies and small starter
            models for phones with little memory.
          </li>
          <li>
            Diagnostics shows speed and timing for your last 20 replies, with
            no prompts or replies recorded, so a bug report can have numbers in
            it.
          </li>
        </ul>

        <h2>Bugs that are gone</h2>
        <ul>
          <li>Coding agents losing their reply when the connection dropped.</li>
          <li>OpenCode loading forever after hitting a usage limit.</li>
          <li>
            Antigravity asking you to verify a Google account you had already
            verified.
          </li>
          <li>The Knowledge Base failing to list documents it had indexed.</li>
          <li>
            &ldquo;Hello&rdquo; getting a reply about loading skills. Thanks to
            Moaz-Khur for the fix.
          </li>
        </ul>

        <h2>How to update</h2>
        <ol>
          <li>
            Download the APK from the{' '}
            <Link href="/download">download page</Link> and install it over the
            app you have. Your chats and models stay.
          </li>
          <li>
            If you use Code mode, update the bridge too. In Termux, run{' '}
            <code>
              curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh
            </code>{' '}
            and then <code>bash ~/blorple-setup.sh</code>.
          </li>
          <li>
            On Google Play, 1.0.68 goes to our testers first. You can{' '}
            <Link href="/beta">join the beta</Link>.
          </li>
        </ol>
      </Prose>
    </BlogArticle>
  );
}
