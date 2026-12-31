import Link from 'next/link';
import { BlogArticle } from './blog';
import { Prose } from '../page-parts';

const RELEASE_URL =
  'https://github.com/blorpleapp/blorple/releases/tag/v1.0.69';
const CHANGELOG_URL =
  'https://github.com/blorpleapp/blorple/blob/main/CHANGELOG.md';
const TRANSCRIPTS_URL =
  'https://github.com/blorpleapp/blorple/blob/main/docs/TRANSCRIPTS.md';
const COMPUTER_URL =
  'https://github.com/blorpleapp/blorple/blob/main/docs/PAIRED_COMPUTER.md';

export function Blorple1069Post() {
  return (
    <BlogArticle
      path="/blog/blorple-1-0-69"
      kicker="News"
      muted="Blorple 1.0.69. "
      title="Your PC's models, transcripts with times, and replies you can compare."
      breadcrumb="Blorple 1.0.69"
      lede="Scan one code and the models on your computer answer in the chat on your phone. Version 1.0.69 also writes transcripts you can tap to hear, keeps every version of a reply, and signs in to Notion, Linear and other services."
      published="2026-12-25"
      schemaTitle="Blorple 1.0.69: PC Models, Transcripts and Reply Versions on Android"
      schemaDescription="Release notes for Blorple 1.0.69: chat with your computer's models, transcripts with times, reply versions, temporary chats, connectors, lorebooks and Supabase backup."
      relatedPaths={[
        '/blog/chat-with-pc-models-from-phone',
        '/blog/transcribe-audio-offline-android',
        '/blog/better-rag-answers-android',
        '/blog/backup-ai-chats-android-supabase',
      ]}
      sources={[
        { label: 'GitHub: Blorple v1.0.69 release', href: RELEASE_URL },
        { label: 'GitHub: full changelog', href: CHANGELOG_URL },
        { label: 'GitHub: how transcripts work', href: TRANSCRIPTS_URL },
        { label: 'GitHub: pairing a computer', href: COMPUTER_URL },
      ]}
      ctaTitle="Try 1.0.69 on your phone."
      ctaBody="Blorple is a free, MIT-licensed Android app for chatting with AI models on your phone or your own computer. No account."
    >
      <Prose>
        <p>
          Blorple 1.0.69 is out as a free APK on{' '}
          <a href={RELEASE_URL} target="_blank" rel="noopener noreferrer">
            GitHub
          </a>
          . Here is what you will notice first, and what to check before you
          update.
        </p>

        <h2>The models on your computer, in your phone&apos;s chat</h2>
        <p>
          Run <code>blorple share-models</code> on your computer and scan the
          code it shows. The connection is encrypted. If you already run
          Ollama, LM Studio, llama.cpp, vLLM or Jan, Blorple can also look for
          them on your network.
        </p>
        <p>
          When the computer is asleep, a model on the phone answers instead and
          a note under the reply says so. The{' '}
          <Link href="/blog/chat-with-pc-models-from-phone">pairing guide</Link>{' '}
          has the steps.
        </p>

        <h2>Transcripts you can tap to hear</h2>
        <p>
          Recordings and audio files become text on the phone, and every phrase
          has a time. Tap a line to hear it. Fix a word, search the text, or
          save it as text, Markdown or SRT subtitles. A chat model can turn it
          into a summary with action items.
        </p>
        <p>
          Whisper Tiny (42 MB) is for English and Qwen3-ASR (972 MB) for other
          languages. If you transcribed recordings before, you need to download
          one of the two again, because the old speech engine is gone.
        </p>

        <h2>Every version of a reply stays</h2>
        <p>
          Ask for a reply again and the first one is still there. Swipe between
          them, delete the ones you do not want, and carry on from the one you
          are looking at. For questions that should leave no trace, start a
          temporary chat from the chat menu: nothing in it is saved.
        </p>

        <h2>Notion, Linear, Jira and more</h2>
        <ul>
          <li>
            Sign in to Notion, Linear, Jira and Confluence, Todoist, Sentry,
            Airtable, Supabase or Hugging Face from the + menu.
          </li>
          <li>
            Pick a folder, such as an Obsidian vault, and ask about the notes in
            it.
          </li>
          <li>
            Changes always ask you first. If one fails, the chat says that
            nothing was saved.
          </li>
          <li>
            MCP servers that start with a command, such as <code>npx</code>{' '}
            ones, run on a device you paired in Code mode. See{' '}
            <Link href="/blog/npx-mcp-server-android">
              npx MCP servers on Android
            </Link>
            .
          </li>
        </ul>

        <h2>Better answers from your documents</h2>
        <p>
          The Knowledge Base can now reword your question, sort what it found,
          and follow connections between documents. All three are off until you
          turn them on, because they take time. A source names its heading or
          its rows, so you can check it. Read{' '}
          <Link href="/blog/better-rag-answers-android">
            which setting helps with which problem
          </Link>
          .
        </p>

        <h2>Lorebooks for stories and projects</h2>
        <p>
          Write a fact about your world once and Blorple adds it when its
          keyword comes up. SillyTavern lorebooks and the ones inside character
          cards import directly. The{' '}
          <Link href="/blog/sillytavern-lorebook-android">lorebook guide</Link>{' '}
          covers what carries over.
        </p>

        <h2>A backup you own</h2>
        <p>
          Connect your own Supabase project and Blorple keeps a copy of your
          chats, documents, recordings and settings there. Log in on a new phone
          and they come back. API keys are encrypted on the phone first. Here is{' '}
          <Link href="/blog/backup-ai-chats-android-supabase">
            how the backup works
          </Link>
          .
        </p>

        <h2>Smaller things you may have asked for</h2>
        <ul>
          <li>Settings in Spanish, Chinese, Japanese, Korean and Hindi.</li>
          <li>
            The Model Store estimates whether a model fits in your phone&apos;s
            memory before you download it.
          </li>
          <li>A Storage page that shows and deletes what takes up space.</li>
          <li>Replies read aloud while they are being written.</li>
          <li>Temperature and length for one chat instead of for all.</li>
          <li>
            Larger touch areas everywhere, and names TalkBack can read for the
            controls on every main screen.
          </li>
          <li>
            A model that is stuck stops after five minutes, so it cannot keep
            heating the phone.
          </li>
        </ul>

        <h2>Check this before you update</h2>
        <ul>
          <li>
            Models in the old Cactus format no longer run. Storage marks them
            &ldquo;Old format&rdquo; so you can delete them. GGUF and LiteRT-LM
            models are not affected.
          </li>
          <li>
            Documents indexed with an old embedding model ask to be indexed
            again. Keyword search works until then.
          </li>
          <li>
            Code mode needs the new bridge for usage limits, sharing models and
            MCP programs. In Termux, run the{' '}
            <Link href="/code">setup command</Link> once more.
          </li>
        </ul>

        <h2>How to update</h2>
        <p>
          Download the APK from the{' '}
          <Link href="/download">download page</Link> and install it over the
          app you have. Your chats and models stay.
        </p>
      </Prose>
    </BlogArticle>
  );
}
