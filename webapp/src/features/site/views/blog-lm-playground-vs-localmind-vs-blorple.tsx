import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';
import { GITHUB_REPO } from '../config';

const LM_PLAYGROUND = 'https://github.com/andriydruk/LMPlayground';
const LM_PLAYGROUND_PLAY =
  'https://play.google.com/store/apps/details?id=com.druk.lmplayground';
const LOCALMIND = 'https://github.com/abdulmominsakib/localmind';
const LOCALMIND_RELEASES = `${LOCALMIND}/releases`;
const BLORPLE_RELEASES = `${GITHUB_REPO}/releases`;

const FAQ = [
  {
    question: 'Is LM Playground or LocalMind better for a beginner?',
    answer:
      'LM Playground asks fewer questions. You pick a model from its list, download it and chat. LocalMind also runs models on the phone, but it has more screens because it connects to servers and cloud providers too.',
  },
  {
    question: 'Which of the three works on iPhone?',
    answer:
      'LM Playground and LocalMind. LM Playground needs iOS 26 and an iPhone 15 Pro or newer. Blorple is Android only.',
  },
  {
    question: 'Which one connects to Ollama on my computer?',
    answer:
      'LocalMind and Blorple both connect to Ollama and to OpenAI-compatible servers. The LM Playground README describes models on the device only and names no server connection.',
  },
  {
    question: 'Can all three read a PDF offline?',
    answer:
      'Yes, all three can search a PDF on the phone. LM Playground takes the most file types, including Word and EPUB. Blorple also documents reading scanned pages with text recognition and shows the passage behind an answer.',
  },
  {
    question: 'Are these apps free?',
    answer:
      'All three are MIT-licensed, so the source is public and free to use. If you connect LocalMind or Blorple to a paid cloud provider, that provider charges you.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function LmPlaygroundVsLocalMindPost() {
  return (
    <BlogArticle
      path="/blog/lm-playground-vs-localmind-vs-blorple"
      kicker="Comparison"
      muted="LM Playground vs LocalMind vs Blorple: "
      title="pick by what you connect to."
      breadcrumb="LM Playground vs LocalMind vs Blorple"
      lede="All three run a language model on your phone with no internet. LM Playground is the simplest. LocalMind is the one for iPhone plus your own servers. Blorple is the one for scanned PDFs, Termux and a phone-only network lock."
      published="2026-12-31"
      schemaTitle="LM Playground vs LocalMind vs Blorple: Which Offline AI App?"
      schemaDescription="LM Playground, LocalMind and Blorple compared on model formats, documents, servers, voice, platforms and downloads, from each project's own documentation."
      relatedPaths={[
        '/blog/best-offline-ai-chat-apps-android',
        '/blog/litertlm-vs-gguf',
        '/blog/local-rag-pdf-android',
        '/blog/ollama-for-android',
      ]}
      sources={[
        { label: 'LM Playground README', href: LM_PLAYGROUND },
        { label: 'LM Playground on Google Play', href: LM_PLAYGROUND_PLAY },
        { label: 'LocalMind README', href: LOCALMIND },
        { label: 'LocalMind releases', href: LOCALMIND_RELEASES },
        { label: 'Blorple source', href: GITHUB_REPO },
        { label: 'Blorple releases', href: BLORPLE_RELEASES },
      ]}
      ctaTitle="Try the one with your files in it."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. It runs GGUF and LiteRT-LM models and answers from your own PDFs on the phone."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          LM Playground vs LocalMind vs Blorple is a choice between three free,
          open-source apps that do the same basic job: download a model once,
          then chat with it offline. The differences start when you want
          something more than chat. We make Blorple, so check our claims against
          the sources at the end.
        </p>
        <p>
          We read each project&apos;s README and releases on 31 December 2026.
          We did not run the three side by side, so you will find no speed
          claims here.
        </p>

        <h2>Which app should you install?</h2>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">Which app fits which need.</caption>
          <thead>
            <tr>
              <th scope="col">You want</th>
              <th scope="col">Install</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">A model list, a download button and a chat</th>
              <td>LM Playground</td>
            </tr>
            <tr>
              <th scope="row">Questions about Word or EPUB files</th>
              <td>LM Playground</td>
            </tr>
            <tr>
              <th scope="row">Dictation that stays offline</th>
              <td>LM Playground</td>
            </tr>
            <tr>
              <th scope="row">One app for iPhone and Android that also uses Ollama</th>
              <td>LocalMind</td>
            </tr>
            <tr>
              <th scope="row">Chats synced to storage you own</th>
              <td>LocalMind</td>
            </tr>
            <tr>
              <th scope="row">Answers from scanned PDFs, with the passage shown</th>
              <td>Blorple</td>
            </tr>
            <tr>
              <th scope="row">Coding agents through Termux</th>
              <td>Blorple</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <h2>How do the three compare, feature by feature?</h2>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            LM Playground, LocalMind and Blorple feature comparison.
          </caption>
          <thead>
            <tr>
              <th scope="col">Feature</th>
              <th scope="col">LM Playground 1.10</th>
              <th scope="col">LocalMind 1.12</th>
              <th scope="col">Blorple 1.0.70</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Phones</th>
              <td>Android, iPhone, iPad</td>
              <td>Android, iPhone</td>
              <td>Android 7.0 and newer</td>
            </tr>
            <tr>
              <th scope="row">Model formats</th>
              <td>GGUF</td>
              <td>GGUF, LiteRT</td>
              <td>GGUF, LiteRT-LM</td>
            </tr>
            <tr>
              <th scope="row">Finding models</th>
              <td>Built-in list, or your own GGUF file</td>
              <td>Curated list, Hugging Face search, URL or file</td>
              <td>Starter list, Hugging Face search, or file</td>
            </tr>
            <tr>
              <th scope="row">Documents</th>
              <td>PDF, Word, EPUB, HTML, Markdown, text</td>
              <td>PDF, Markdown, code, text</td>
              <td>PDF with scans, Markdown, CSV, text</td>
            </tr>
            <tr>
              <th scope="row">Your own server</th>
              <td>Not listed</td>
              <td>Ollama, LM Studio, OpenAI-compatible</td>
              <td>Ollama, LM Studio, OpenAI-compatible</td>
            </tr>
            <tr>
              <th scope="row">MCP tools</th>
              <td>Not listed</td>
              <td>Yes</td>
              <td>Yes</td>
            </tr>
            <tr>
              <th scope="row">Phone as an API server</th>
              <td>Not listed</td>
              <td>Yes, on Android</td>
              <td>Yes</td>
            </tr>
            <tr>
              <th scope="row">Dictation</th>
              <td>On the device, 35 languages</td>
              <td>Native voice input</td>
              <td>Android&apos;s speech service</td>
            </tr>
            <tr>
              <th scope="row">Get it from</th>
              <td>Google Play, App Store</td>
              <td>Google Play, App Store, GitHub APK</td>
              <td>GitHub APK; Google Play for invited testers</td>
            </tr>
            <tr>
              <th scope="row">Licence</th>
              <td>MIT</td>
              <td>MIT</td>
              <td>MIT</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          &quot;Not listed&quot; means the project&apos;s README does not
          mention it. It may still exist or arrive later.
        </p>

        <h2>What is LM Playground good at?</h2>
        <p>
          Getting to the first answer with little to decide. The{' '}
          <External href={LM_PLAYGROUND}>LM Playground README</External> lists a
          ready-made catalogue, from LFM2.5 350M up to GPT-OSS 20B, mostly in
          Q4_K_M. You can load your own GGUF as well.
        </p>
        <p>
          Two things stand out. Document questions cover Word and EPUB, which
          Blorple does not read. And its dictation runs on the device in 35
          languages. It can also search the web, fetch a page or run JavaScript
          during a reply, with each tool off until you switch it on for a model.
        </p>
        <p>
          <strong>Look elsewhere if</strong> you want to use a bigger model on
          your computer. The README only describes models on the device.
        </p>

        <h2>What is LocalMind good at?</h2>
        <p>
          Being one front door to many models. The{' '}
          <External href={LOCALMIND}>LocalMind README</External> lists on-device
          GGUF and LiteRT models next to Ollama, LM Studio, OpenRouter and any
          OpenAI-compatible server, on both Android and iPhone.
        </p>
        <p>
          It has moved quickly. Its{' '}
          <External href={LOCALMIND_RELEASES}>release notes</External> show web
          search arriving in 1.11.0, then a searchable file library and memory
          across chats in 1.12.0. Optional sync is end-to-end encrypted and goes
          to an S3 bucket you control. For models that cannot see, it reads the
          text and objects in a photo on the phone and sends that instead.
        </p>
        <p>
          <strong>Look elsewhere if</strong> your PDFs are scans. The release
          notes mention PDF search, but not text recognition for scanned pages.
        </p>

        <h2>What is Blorple good at?</h2>
        <p>
          Working with your own material on Android. Knowledge Base reads typed
          and scanned PDF pages, and each answer carries source chips that open
          the passage the model was given. Scans are limited to 60 pages per
          file and to the Latin alphabet. Here is{' '}
          <Link href="/blog/local-rag-pdf-android">
            how PDF chat works in Blorple
          </Link>
          .
        </p>
        <p>
          Strict Offline is a switch that blocks the app&apos;s own requests to
          anything outside the phone, with a log you can read. Code mode drives
          a Termux session and can run coding agents you installed there. Both
          are described in{' '}
          <Link href="/blog/strict-offline-is-not-airplane-mode">
            what Strict Offline does
          </Link>{' '}
          and{' '}
          <Link href="/blog/ai-coding-agent-on-android-termux">
            running a coding agent in Termux
          </Link>
          .
        </p>
        <p>
          <strong>Look elsewhere if</strong> you use an iPhone, or you want a
          normal Google Play install today. Blorple is on Google Play for
          invited testers only, so most people install the APK from GitHub.
        </p>

        <h2>Will the same model answer differently in each app?</h2>
        <p>
          It can. The model file does most of the work, but apps choose their
          own context size, temperature and system prompt. To compare fairly,
          load the same GGUF file in each app, set the same temperature and
          context size, start a new chat and ask the same three questions. Use
          questions from your own week, not trivia.
        </p>
        <p>
          Watch memory too. If an app closes while loading, the model is
          probably too large for the phone, whichever app you use. Start with a
          model of 1 to 2 GB, then move up.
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
