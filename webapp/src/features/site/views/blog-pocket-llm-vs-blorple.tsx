import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';
import { GITHUB_REPO } from '../config';

const POCKET_LLM = 'https://github.com/dineshsoudagar/local-llms-on-android';
const POCKET_LLM_PLAY =
  'https://play.google.com/store/apps/details?id=io.github.dineshsoudagar.pocketllm';
const BLORPLE_RELEASES = `${GITHUB_REPO}/releases`;

const FAQ = [
  {
    question: 'Is Pocket LLM the same app as Blorple?',
    answer:
      'No. Pocket LLM is made by Dinesh Soudagar. Blorple is a separate project that was called PocketLLM Lite until 2 December 2026. They have different developers, source code and data.',
  },
  {
    question: 'Did PocketLLM Lite shut down?',
    answer:
      'No. PocketLLM Lite was renamed Blorple. Development continues in the same open-source repository, under the same MIT licence.',
  },
  {
    question: 'Is Blorple a free version of Pocket LLM?',
    answer:
      'No. The word Lite in the old name made it sound that way, but Blorple was never a smaller edition of another app. It has no paid version.',
  },
  {
    question: 'How do I move my PocketLLM Lite chats to Blorple?',
    answer:
      'Export an encrypted .pllm backup in the old app, then import it in Blorple. Keep the old app installed until you have checked your chats.',
  },
  {
    question: 'Can I install Pocket LLM and Blorple together?',
    answer:
      'Yes. They have different Android package names, so they install side by side. Each keeps its own copy of the models you download, so watch your storage.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function PocketLlmVsBlorplePost() {
  return (
    <BlogArticle
      path="/blog/pocket-llm-vs-blorple"
      kicker="Comparison"
      muted="Pocket LLM vs Blorple: "
      title="two different apps, one confusing old name."
      breadcrumb="Pocket LLM vs Blorple"
      lede="Pocket LLM and Blorple are separate Android apps by different developers. The mix-up is our fault: Blorple was called PocketLLM Lite until 2 December 2026. Here is how to tell them apart and which one fits you."
      published="2026-12-31"
      schemaTitle="Pocket LLM vs Blorple: Two Different Android Apps Explained"
      schemaDescription="Pocket LLM and Blorple (called PocketLLM Lite until December 2026) are separate Android apps. How to tell them apart, what each does, and which to install."
      relatedPaths={[
        '/blog/pocketllm-lite-is-now-blorple',
        '/blog/lm-playground-vs-localmind-vs-blorple',
        '/blog/best-offline-ai-chat-apps-android',
        '/blog/local-openai-api-android',
      ]}
      sources={[
        { label: 'Pocket LLM README', href: POCKET_LLM },
        { label: 'Pocket LLM on Google Play', href: POCKET_LLM_PLAY },
        { label: 'Blorple source', href: GITHUB_REPO },
        { label: 'Blorple releases', href: BLORPLE_RELEASES },
      ]}
      ctaTitle="Looking for the one that was PocketLLM Lite?"
      ctaBody="That is Blorple: a free, MIT-licensed Android app that runs AI models on your phone, with no account and no paid version."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          If you searched for Pocket LLM vs Blorple, you probably saw two names
          that looked like one app. They are two. Pocket LLM is Dinesh
          Soudagar&apos;s app. Blorple is ours, and it used to be called
          PocketLLM Lite. Neither is a version of the other.
        </p>

        <h2>How do you tell Pocket LLM and Blorple apart?</h2>
        <p>
          Check the package name. It is in the Google Play address after{' '}
          <code>id=</code>, and it cannot be copied by another app on the store.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">How to identify each app.</caption>
          <thead>
            <tr>
              <th scope="col">Check</th>
              <th scope="col">Pocket LLM</th>
              <th scope="col">Blorple</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Developer</th>
              <td>Dinesh Soudagar</td>
              <td>The Blorple project</td>
            </tr>
            <tr>
              <th scope="row">Package name</th>
              <td>
                <code>io.github.dineshsoudagar.pocketllm</code>
              </td>
              <td>
                <code>app.blorple.android</code>
              </td>
            </tr>
            <tr>
              <th scope="row">Source code</th>
              <td>
                <External href={POCKET_LLM}>
                  dineshsoudagar/local-llms-on-android
                </External>
              </td>
              <td>
                <External href={GITHUB_REPO}>blorpleapp/blorple</External>
              </td>
            </tr>
            <tr>
              <th scope="row">Older name</th>
              <td>None that we know of</td>
              <td>PocketLLM Lite, until 2 December 2026</td>
            </tr>
            <tr>
              <th scope="row">Older package name</th>
              <td>None that we know of</td>
              <td>
                <code>com.pocketllm.pocketllm_lite</code>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <h2>Why were the names so close?</h2>
        <p>
          Because several people had the same idea. &quot;Pocket&quot; plus
          &quot;LLM&quot; is the obvious name for a language model on a phone,
          and more than one project used it. Ours added &quot;Lite&quot;, which
          made it worse: it read like the cut-down edition of someone
          else&apos;s app.
        </p>
        <p>
          So we changed ours. The full story, and what stayed the same, is in{' '}
          <Link href="/blog/pocketllm-lite-is-now-blorple">
            PocketLLM Lite is now Blorple
          </Link>
          . Old pages, videos and directory listings still show the former name,
          so you may keep meeting it for a while. PocketPal AI is another app
          again, and unrelated to both.
        </p>

        <h2>What does each app do?</h2>
        <p>
          Both chat offline with a model on your phone, read PDFs including
          scans, take pictures and offer an OpenAI-compatible server. This table
          uses the{' '}
          <External href={POCKET_LLM}>Pocket LLM README</External> as it stood on
          31 December 2026. Pocket LLM has two builds with different features,
          so they get a column each.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">Pocket LLM and Blorple features.</caption>
          <thead>
            <tr>
              <th scope="col">Feature</th>
              <th scope="col">Pocket LLM, GitHub 1.7.2</th>
              <th scope="col">Pocket LLM, Google Play 1.7.14</th>
              <th scope="col">Blorple 1.0.70</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">LiteRT-LM models</th>
              <td>Yes</td>
              <td>Yes</td>
              <td>Yes</td>
            </tr>
            <tr>
              <th scope="row">GGUF models</th>
              <td>No</td>
              <td>Yes</td>
              <td>Yes</td>
            </tr>
            <tr>
              <th scope="row">Scanned PDFs</th>
              <td>Yes, up to 500 pages</td>
              <td>Yes</td>
              <td>Yes, up to 60 scanned pages</td>
            </tr>
            <tr>
              <th scope="row">Offline dictation</th>
              <td>Yes, Whisper</td>
              <td>Yes</td>
              <td>Audio transcripts; live dictation uses Android&apos;s service</td>
            </tr>
            <tr>
              <th scope="row">Web search</th>
              <td>No</td>
              <td>Pro</td>
              <td>Yes</td>
            </tr>
            <tr>
              <th scope="row">Offline translator</th>
              <td>No</td>
              <td>Pro</td>
              <td>Yes</td>
            </tr>
            <tr>
              <th scope="row">Connects to Ollama and MCP servers</th>
              <td>Not listed</td>
              <td>Not listed</td>
              <td>Yes</td>
            </tr>
            <tr>
              <th scope="row">Price</th>
              <td>Free</td>
              <td>Free, Pro is €2.99 once</td>
              <td>Free, no paid version</td>
            </tr>
            <tr>
              <th scope="row">Who can install it</th>
              <td>Anyone, as an APK</td>
              <td>Anyone, from Google Play</td>
              <td>Anyone, as an APK; Google Play for invited testers</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <h2>Which one should you pick?</h2>
        <p>
          <strong>Pick Pocket LLM</strong> if you want an ordinary Google Play
          install, offline Whisper dictation, or long scanned PDFs. It is also a
          neat way to use the phone&apos;s model from a browser on your PC, since
          its web page saves chats and takes PDFs. One small payment supports an
          independent developer.
        </p>
        <p>
          <strong>Pick Blorple</strong> if you want one app for models on the
          phone and models on your computer. It connects to Ollama, LM Studio and
          other OpenAI-compatible servers, uses MCP connectors, and has a Code
          mode for Termux. Strict Offline blocks the app&apos;s own requests to
          anything outside the phone when you want none of that.
        </p>
        <p>
          We make Blorple and have not tested the two side by side, so we cannot
          tell you which is faster on your phone. Both are free to try. Load a
          similar model in each and keep the one you reach for.
        </p>

        <h2>How do you move from PocketLLM Lite to Blorple?</h2>
        <p>
          Since version 1.0.65 the package name is different, so Blorple installs
          beside the old app and starts empty. Your chats are not lost. Move them
          like this:
        </p>
        <ol>
          <li>Open the old app and export an encrypted backup. Note the password.</li>
          <li>
            Install Blorple from the <Link href="/download">download page</Link>.
          </li>
          <li>Import the <code>.pllm</code> file in Blorple.</li>
          <li>Check a few chats, then uninstall the old app.</li>
        </ol>
        <p>
          Do not uninstall first. Android deletes an app&apos;s private data with
          it, and there is no copy on a server to bring it back.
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
