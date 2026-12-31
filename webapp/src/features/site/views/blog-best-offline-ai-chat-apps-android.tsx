import Link from 'next/link';
import { BlogArticle } from './blog';
import { GITHUB_REPO } from '../config';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const POCKETPAL = 'https://github.com/a-ghorbani/pocketpal-ai';
const POCKETPAL_DOC_ISSUE =
  'https://github.com/a-ghorbani/pocketpal-ai/issues/1010';
const POCKETPAL_API_DOC =
  'https://github.com/a-ghorbani/pocketpal-ai/blob/main/docs/local-api-server.md';
const EDGE_GALLERY = 'https://github.com/google-ai-edge/gallery';
const MAID = 'https://github.com/Mobile-Artificial-Intelligence/maid';
const CHATTERUI = 'https://github.com/Vali-98/ChatterUI';
const SMOLCHAT = 'https://github.com/shubham0204/SmolChat-Android';

const ROUNDUP_FAQ = [
  {
    question: 'What is the best offline AI chat app for Android?',
    answer:
      'It depends on the job. PocketPal is the most polished all-round chat app and is on Google Play and the App Store. Google AI Edge Gallery is best for trying Google models and on-device demos on Android 12 or newer. ChatterUI is best for character chat. Blorple is the pick if you want to chat with your own PDFs offline or run a free local OpenAI-compatible API server on the phone.',
  },
  {
    question: 'Can these apps run with no internet at all?',
    answer:
      'Yes. All six run models on the phone after you download a model once. Some also have online features you can turn on, such as web search, remote servers or cloud providers. Those are off unless you use them.',
  },
  {
    question: 'Which offline Android AI app can chat with a PDF?',
    answer:
      'Of the six, Blorple has built-in PDF chat: it indexes PDF, TXT, Markdown and CSV files on the phone and answers with tappable source citations. PocketPal has an open feature request for document chat (issue #1010). SmolChat lists document question answering on its future plans. AI Edge Gallery has a fixed-question biosafety demo, not general PDF chat.',
  },
  {
    question: 'Which app can serve a local OpenAI-compatible API on Android?',
    answer:
      'PocketPal offers a local API server as part of its optional one-time PocketPal Plus purchase in the store builds. Blorple includes a free local server with /v1/models, /v1/chat/completions, /v1/embeddings and a /ui browser chat.',
  },
  {
    question: 'How much RAM do I need for offline AI chat on Android?',
    answer:
      'A 0.5B to 1B model at Q4 runs on most phones with 4 GB of RAM. A 3B to 4B model is comfortable on 8 GB. Larger models need 12 GB or more and run slowly.',
  },
];

export function BestOfflineAiChatAppsAndroidPost() {
  return (
    <BlogArticle
      path="/blog/best-offline-ai-chat-apps-android"
      kicker="Guides"
      muted="Best offline AI chat apps for Android: "
      title="6 apps compared."
      breadcrumb="Best offline AI chat apps for Android"
      lede="Looking for the best offline AI chat app for Android? Here are six that run a real language model on your phone with no internet, what each one does best, and what each one is missing."
      published="2026-12-11"
      schemaTitle="Best Offline AI Chat Apps for Android in 2026: 6 Compared"
      schemaDescription="PocketPal, Google AI Edge Gallery, Maid, ChatterUI, SmolChat and Blorple compared: engines, PDF chat, voice, local API server, licence and where to get each."
      relatedPaths={[
        '/blog/best-local-llm-8gb-android',
        '/blog/local-rag-pdf-android',
        '/blog/local-openai-api-android',
        '/blog/run-gguf-models-on-android',
      ]}
      sources={[
        { label: 'PocketPal AI README and releases (GitHub)', href: POCKETPAL },
        {
          label: 'PocketPal feature request #1010: chat with documents',
          href: POCKETPAL_DOC_ISSUE,
        },
        { label: 'PocketPal local API server docs', href: POCKETPAL_API_DOC },
        { label: 'Google AI Edge Gallery README (GitHub)', href: EDGE_GALLERY },
        { label: 'Maid README (GitHub)', href: MAID },
        { label: 'ChatterUI README (GitHub)', href: CHATTERUI },
        { label: 'SmolChat README (GitHub)', href: SMOLCHAT },
        { label: 'Blorple source (GitHub)', href: GITHUB_REPO },
      ]}
      ctaTitle="Chat with your own files, offline."
      ctaBody="Blorple runs GGUF and LiteRT-LM models on Android 7.0 and newer, reads your PDFs with citations, and stays free under the MIT licence."
    >
      <JsonLd data={faqPage(ROUNDUP_FAQ)} />
      <Prose>
        <p>
          The best offline AI chat app for Android is the one that fits your
          phone and your job. PocketPal is the most polished all-rounder. Google
          AI Edge Gallery shows off Google&apos;s own models. ChatterUI is built
          for character chat. Maid and SmolChat are small and simple. Blorple,
          the app we build, is the one to pick if you want to chat with your own
          PDFs or run a local OpenAI-compatible server on the phone. We build
          Blorple, so weigh our view of it with that in mind.
        </p>
        <p>
          All six download a model once and then answer with no internet, no
          account and nothing sent to a server.
        </p>

        <h2>How we compared them</h2>
        <p>
          We read each app&apos;s own README, release page and issue tracker on
          11 December 2026 and list only features the project itself documents.
          We have not run a speed benchmark across all six, so this post makes
          no speed claims. Star counts and versions are from GitHub on that
          date.
        </p>
        <p>
          For a feature-by-feature matrix, see{' '}
          <Link href="/compare/blorple-vs-pocketpal-ai">
            Blorple vs PocketPal AI
          </Link>{' '}
          and{' '}
          <Link href="/compare/pocketpal-ai-alternatives">
            PocketPal AI alternatives for Android
          </Link>
          . Two newer apps have their own comparison:{' '}
          <Link href="/blog/lm-playground-vs-localmind-vs-blorple">
            LM Playground vs LocalMind vs Blorple
          </Link>
          .
        </p>

        <h2>The six apps side by side</h2>
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">App</th>
                <th scope="col">Model format</th>
                <th scope="col">Chat with PDFs</th>
                <th scope="col">Voice</th>
                <th scope="col">Local API server</th>
                <th scope="col">Licence</th>
                <th scope="col">Where to get it</th>
              </tr>
            </thead>
            <tbody>
              <tr>
                <th scope="row">PocketPal 1.25.1</th>
                <td>GGUF (llama.cpp)</td>
                <td>No (requested in #1010)</td>
                <td>Whisper input, on-device voices</td>
                <td>Yes, in paid PocketPal Plus</td>
                <td>MIT</td>
                <td>Google Play, App Store</td>
              </tr>
              <tr>
                <th scope="row">AI Edge Gallery 1.0.24</th>
                <td>LiteRT</td>
                <td>Demo only</td>
                <td>Speech in and out</td>
                <td>Not listed</td>
                <td>Apache-2.0</td>
                <td>Google Play, App Store, GitHub APK</td>
              </tr>
              <tr>
                <th scope="row">Maid 3.0.0</th>
                <td>GGUF (llama.cpp)</td>
                <td>No</td>
                <td>Via companion app Maise</td>
                <td>No</td>
                <td>MIT</td>
                <td>Google Play, GitHub APK</td>
              </tr>
              <tr>
                <th scope="row">ChatterUI 0.10.0</th>
                <td>GGUF (llama.cpp)</td>
                <td>No</td>
                <td>Device text-to-speech</td>
                <td>No</td>
                <td>AGPL-3.0</td>
                <td>GitHub APK</td>
              </tr>
              <tr>
                <th scope="row">SmolChat v17</th>
                <td>GGUF (llama.cpp)</td>
                <td>Planned</td>
                <td>Not listed</td>
                <td>No</td>
                <td>Apache-2.0</td>
                <td>Google Play, GitHub, Obtainium</td>
              </tr>
              <tr>
                <th scope="row">Blorple 1.0.69</th>
                <td>GGUF (llama.cpp), LiteRT-LM</td>
                <td>Yes, with citations</td>
                <td>Offline transcripts (Whisper Tiny, Qwen3-ASR); Android speech for dictation</td>
                <td>Yes, free</td>
                <td>MIT</td>
                <td>GitHub APK (Google Play in testing)</td>
              </tr>
            </tbody>
          </table>
        </div>

        <h2>PocketPal: the most polished all-rounder</h2>
        <p>
          <a href={POCKETPAL} target="_blank" rel="noopener noreferrer">
            PocketPal
          </a>{' '}
          has about 10,300 GitHub stars and ships on both Google Play and the
          App Store. It runs GGUF models through llama.cpp, dictates with
          on-device Whisper, speaks replies with on-device voices, and can call
          built-in tools such as a calculator and opt-in web search. It also has
          a benchmark screen and a public phone leaderboard, and can use the GPU
          (OpenCL on Adreno) or the Qualcomm Hexagon NPU.
        </p>
        <p>
          <strong>Missing:</strong> chat with your own documents. The{' '}
          <a
            href={POCKETPAL_DOC_ISSUE}
            target="_blank"
            rel="noopener noreferrer"
          >
            feature request for PDF and text attachments
          </a>{' '}
          is still open. Its local API server and hands-free voice come with the
          optional one-time PocketPal Plus purchase in the store builds.
        </p>

        <h2>Google AI Edge Gallery: Google&apos;s showcase</h2>
        <p>
          <a href={EDGE_GALLERY} target="_blank" rel="noopener noreferrer">
            AI Edge Gallery
          </a>{' '}
          is Google&apos;s app for running open models on the phone, with about
          25,700 stars. It runs models in Google&apos;s LiteRT format and comes
          with demos: Ask Image for photos, Audio Scribe for transcription,
          Agent Skills for tools like Wikipedia lookups, and Mobile Actions for
          offline phone controls. It needs Android 12 or newer.
        </p>
        <p>
          <strong>Missing:</strong> general document chat. Its document demo
          answers fixed questions about one biosafety manual. It is a showcase
          of what the hardware can do more than a daily chat app.
        </p>

        <h2>Maid: simple, with cloud providers built in</h2>
        <p>
          <a href={MAID} target="_blank" rel="noopener noreferrer">
            Maid
          </a>{' '}
          runs GGUF models through llama.cpp and also connects to Ollama,
          OpenAI, Anthropic, DeepSeek, Mistral and other providers with your own
          key. Voice output needs its separate companion app, Maise.
        </p>
        <p>
          <strong>Missing:</strong> document chat and a local API server. Its
          last GitHub release, 3.0.0, is from March 2026.
        </p>

        <h2>ChatterUI: best for character chat</h2>
        <p>
          <a href={CHATTERUI} target="_blank" rel="noopener noreferrer">
            ChatterUI
          </a>{' '}
          is built around characters. It reads Character Card v2 files, keeps
          many chats per character, and runs GGUF models on the phone or
          connects to Ollama and any OpenAI-style chat completion API. It reads
          replies with your phone&apos;s text-to-speech engine.
        </p>
        <p>
          <strong>Missing:</strong> document chat, and it is not on Google Play;
          you install the APK from GitHub. It uses the AGPL-3.0 licence.
        </p>

        <h2>SmolChat: the lightweight one</h2>
        <p>
          <a href={SMOLCHAT} target="_blank" rel="noopener noreferrer">
            SmolChat
          </a>{' '}
          is a small native Android app that runs GGUF models through llama.cpp
          and lets you set a system prompt, temperature and other settings per
          chat. It is on Google Play and Obtainium.
        </p>
        <p>
          <strong>Missing:</strong> document question answering and voice. Both
          sit on its future plans list.
        </p>

        <h2>Blorple: chat with your files, and a free local API</h2>
        <p>
          Blorple runs GGUF models through llama.cpp and Google&apos;s LiteRT-LM
          models, including image models with a vision projector. Two things set
          it apart from the five apps above:
        </p>
        <ul>
          <li>
            <strong>Chat with PDFs offline:</strong> import PDF, TXT, Markdown
            or CSV files and ask questions. Answers come with tappable source
            chips that show the exact passage used. See{' '}
            <Link href="/blog/local-rag-pdf-android">
              chat with a PDF offline on Android
            </Link>
            .
          </li>
          <li>
            <strong>Free local OpenAI API server:</strong> the loaded model
            answers on <code>127.0.0.1:8080</code> with <code>/v1/models</code>,{' '}
            <code>/v1/chat/completions</code>, <code>/v1/embeddings</code> and a{' '}
            <code>/ui</code> browser chat. See{' '}
            <Link href="/blog/local-openai-api-android">
              local OpenAI API server on Android
            </Link>
            .
          </li>
        </ul>
        <p>
          It also has on-device audio transcription (Whisper Tiny and
          Qwen3-ASR), live dictation via Android&apos;s speech service, an
          offline translator, a Strict Offline mode that keeps every request on
          the phone, and a Code mode that works with Termux. It also connects to
          Ollama, LM Studio and MCP servers.
        </p>
        <p>
          <strong>Missing:</strong> an iOS version and a public Google Play
          listing, which is in closed testing. It is also the youngest of the
          six, with 49 GitHub stars, so expect rough edges and{' '}
          <a
            href={`${GITHUB_REPO}/issues`}
            target="_blank"
            rel="noopener noreferrer"
          >
            report them
          </a>
          .
        </p>

        <h2>Which one should you pick?</h2>
        <div className="table-wrap">
          <table className="data-table">
            <thead>
              <tr>
                <th scope="col">If you want</th>
                <th scope="col">Pick</th>
              </tr>
            </thead>
            <tbody>
              <tr>
                <td>The most polished app, on iPhone too</td>
                <td>PocketPal</td>
              </tr>
              <tr>
                <td>Google&apos;s models and on-device demos</td>
                <td>AI Edge Gallery</td>
              </tr>
              <tr>
                <td>Roleplay and character cards</td>
                <td>ChatterUI</td>
              </tr>
              <tr>
                <td>One app for local and cloud models</td>
                <td>Maid</td>
              </tr>
              <tr>
                <td>The smallest, simplest chat</td>
                <td>SmolChat</td>
              </tr>
              <tr>
                <td>Chat with your own PDFs, or a free local API server</td>
                <td>Blorple</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p>
          Not sure which model to load once you have an app? Start with{' '}
          <Link href="/blog/best-local-llm-8gb-android">
            the best local LLMs for an 8 GB Android phone
          </Link>
          .
        </p>

        <h2>Questions people ask</h2>
        <FaqList items={ROUNDUP_FAQ} />
      </Prose>
    </BlogArticle>
  );
}
