import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const DECISION_MAKER_DOCS =
  'https://developers.google.com/edge/mediapipe/solutions/decision/decision_maker';
const AI_EDGE_GALLERY_REPO = 'https://github.com/google-ai-edge/gallery';
const DECISION_LAB_WPNEWS =
  'https://wpnews.pro/news/on-device-structured-decisions-in-google-ai-edge-gallery';
const DECISION_LAB_NEOTEO =
  'https://www.neoteo.com/en/google-ai-edge-decisions-what-decision-lab-and-the-android-alpha-mean-for-developers';
const DECISION_LAB_ALPHASIGNAL =
  'https://alphasignal.ai/news/google-s-decision-lab-runs-on-device-ai-checks-5-5x-faster-with-50-less-energy';
const COMMUNITY_FINETUNE_HF =
  'https://huggingface.co/qnaug/embeddinggemma2-decision';

const DECISION_MODEL_FAQ = [
  {
    question: 'What is an on-device decision model?',
    answer:
      'An on-device decision model is a local AI model that scores a fixed set of answers (yes or no, one of K choices, or a rubric score) in a single forward pass on your phone. It returns calibrated probabilities instead of generating text token by token.',
  },
  {
    question: 'How is a decision model different from a local chat LLM?',
    answer:
      'A chat LLM generates free-form text one token at a time, which is slower and can break strict JSON formats. A decision model skips token decoding completely and returns typed labels, expected scores, and calibrated probabilities.',
  },
  {
    question: 'Can an on-device decision model check photos and audio?',
    answer:
      'Yes, with a multimodal model. Google lists EmbeddingGemma 2 variants for text (270M), text plus vision (440M), and text plus vision and audio (740M), along with Gemma 4 E2B and E4B.',
  },
  {
    question: 'Why does probability calibration matter?',
    answer:
      'Boolean checks turn a probability into true or false by comparing it with a threshold, such as 0.5 by default or 0.85 for stricter checks. Calibration keeps those probabilities meaningful so your threshold controls real error rates.',
  },
  {
    question: 'Does Blorple have a decision mode today?',
    answer:
      'Yes, since v1.0.67. Tap + and then Decide for a yes/no, pick-one or 1 to 10 answer with a confidence and a one-line reason. It asks the model you already use. It is not a dedicated single-pass decision model, and we have not tested MediaPipe Decision Maker or EmbeddingGemma 2 in Blorple.',
  },
];

export function OnDeviceDecisionModelPost() {
  return (
    <BlogArticle
      path="/blog/on-device-decision-model"
      kicker="Engineering"
      muted="What is an on-device decision model? "
      title="why your phone can answer yes or no without writing a word."
      breadcrumb="What is an on-device decision model?"
      lede="An on-device decision model scores a fixed list of answers in one forward pass instead of writing text token by token. Here is how it works, why it beats chat prompts for phone checks, and where it stops."
      published="2026-12-10"
      schemaTitle="What is an on-device decision model? Why your phone can answer yes or no without writing a word"
      schemaDescription="Learn what an on-device decision model is, how single-pass scoring returns calibrated probabilities without token decoding, how MediaPipe Decision Maker works, and when to use it."
      relatedPaths={[
        '/blog/run-gemma-4-on-android-offline',
        '/blog/cpu-gpu-npu-tpu-mobile-ai',
        '/blog/gguf-vs-cactus-bundles',
        '/blog/building-flutter-on-device-llm-app',
      ]}
      sources={[
        {
          label: 'Google MediaPipe Decision Maker documentation',
          href: DECISION_MAKER_DOCS,
        },
        {
          label: 'Google AI Edge Gallery on GitHub',
          href: AI_EDGE_GALLERY_REPO,
        },
        {
          label: 'WPNews: Decision Lab in Google AI Edge Gallery',
          href: DECISION_LAB_WPNEWS,
        },
        {
          label: 'AlphaSignal: Decision Lab speed and energy figures',
          href: DECISION_LAB_ALPHASIGNAL,
        },
      ]}
      ctaTitle="Run local AI on Android, offline and open source."
      ctaBody="Blorple runs GGUF models with llama.cpp and LiteRT-LM models on your phone, or connects to Ollama and any OpenAI-compatible server. Free, MIT-licensed, no account."
    >
      <JsonLd data={faqPage(DECISION_MODEL_FAQ)} />
      <Prose>
        <p>
          An <strong>on-device decision model</strong> is a local AI model that
          scores a fixed set of answers on your phone in a single forward pass,
          returning calibrated probabilities instead of generating text token by
          token. When an app only needs a yes or no, a folder label, or a 1 to 5
          rating, your phone does not need to write a single word. It evaluates
          your options directly and hands back structured scores.
        </p>
        <p>
          Most phone AI apps still behave like chatbots. They read a prompt,
          predict one token, append it, and repeat until the reply ends. That
          loop fits summaries and drafts. It is slow and fragile when all your
          app wants is a binary check or a category.
        </p>

        <h2>How an on-device decision model works</h2>
        <p>
          A decision model turns text generation into a closed scoring step. You
          supply two things: the input context (a note, message, photo, or audio
          clip) and a short list of predefined outcomes described in plain
          language.
        </p>
        <p>
          In one forward pass, the model embeds the context and each candidate
          option, then scores how strongly the context matches each option. There
          is no autoregressive loop and no token-by-token decoding.
        </p>
        <p>
          Raw scores from neural networks are hard to use directly in app logic,
          so the engine calibrates them into probabilities. For a yes-or-no
          check, your app compares the calibrated probability against a
          threshold. If the score meets or exceeds that threshold, the answer is
          true. Otherwise it is false.
        </p>
        <p>
          When zero-shot scoring is not accurate enough for a niche task, you do
          not always need to retrain the whole base model. Engines like
          MediaPipe Decision Maker support optional fitted heads stored in{' '}
          <code>.head</code> files, trained from labeled examples and attached
          on top of the shared base model.
        </p>

        <h2>The three question types</h2>
        <p>
          In Google&apos;s{' '}
          <a
            href={DECISION_MAKER_DOCS}
            target="_blank"
            rel="noopener noreferrer"
          >
            MediaPipe Decision Maker
          </a>{' '}
          API, structured questions come in three types:
        </p>
        <ul>
          <li>
            <strong>
              <code>BooleanQuestion</code> to <code>BooleanResult</code>:
            </strong>{' '}
            checks a natural-language condition against the input. The boolean
            value is <code>true</code> when <code>probabilityTrue</code> meets
            or exceeds the question threshold. The default threshold is{' '}
            <code>0.5</code>; Google&apos;s example uses <code>0.85</code> for
            stricter checks.
          </li>
          <li>
            <strong>
              <code>ChoiceQuestion</code> to <code>ChoiceResult</code>:
            </strong>{' '}
            selects one of K options, each paired with plain-language criteria,
            and returns the winning label plus calibrated probabilities.
          </li>
          <li>
            <strong>
              <code>ScoreQuestion</code> to <code>ScoreResult</code>:
            </strong>{' '}
            grades the input on an ordered K-level rubric and returns a
            continuous expected score across those levels.
          </li>
        </ul>
        <p>
          Here is a short illustrative pseudo-code example (not copied from the
          official SDK) showing a Boolean check and a Choice router:
        </p>
        <pre>
          <code>{`// Illustrative pseudo-code (not copied API)
const blurryCheck = BooleanQuestion({
  prompt: "Is this photo too blurry to read?",
  threshold: 0.85,
});

const noteFolder = ChoiceQuestion({
  prompt: "Which folder fits this note?",
  options: [
    { label: "finance", criteria: "Receipts, bills, or budgets" },
    { label: "work", criteria: "Meetings, tasks, or projects" },
    { label: "personal", criteria: "Errands, travel, or family" },
  ],
});

const photoResult = engine.evaluate(image, blurryCheck);
// -> { value: true, probabilityTrue: 0.91 }

const folderResult = engine.evaluate(noteText, noteFolder);
// -> { winningLabel: "finance", probabilities: { finance: 0.84, work: 0.11, personal: 0.05 } }`}</code>
        </pre>
        <p>
          There is no prompt begging for strict JSON, no Markdown fence
          stripping, and no retry logic when a chat model adds polite filler.
        </p>

        <h2>Why not just ask a chat model?</h2>
        <p>
          You can ask a local chat LLM to reply with <code>yes</code> or a JSON
          object. On a phone, that approach has three recurring costs.
        </p>
        <p>
          First, token decoding is memory-bandwidth bound on mobile hardware.
          Each generated token reads model weights from RAM again (explained in
          our{' '}
          <Link href="/blog/cpu-gpu-npu-tpu-mobile-ai">
            CPU, GPU, NPU, and TPU on mobile guide
          </Link>
          ). Even a short JSON reply takes many decode steps and extra battery.
          A decision model finishes in one pass.
        </p>
        <p>
          Second, small 1B to 4B chat models frequently drift from strict
          schemas by adding commentary or inventing labels outside your list.
          Constrained decoding reduces syntax errors, yet you still pay for
          multi-token generation.
        </p>
        <p>
          Third, a plain text <code>yes</code> hides uncertainty. Calibrated
          probabilities let your app act automatically at 0.90, ask the user at
          0.60, and stay quiet below 0.50.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Text generation compared with an on-device decision model across
            speed, output format, failure modes, and best use cases.
          </caption>
          <thead>
            <tr>
              <th scope="col">Dimension</th>
              <th scope="col">Text generation (chat LLM)</th>
              <th scope="col">On-device decision model</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Speed and energy</th>
              <td>
                Prefill plus one decode pass per output token. Higher latency
                and battery drain for structured JSON.
              </td>
              <td>
                Single forward pass with zero token decoding. Reported as 3.8x
                to 5.5x faster with about 50% less energy than text generation
                (vendor-reported).
              </td>
            </tr>
            <tr>
              <th scope="row">Output</th>
              <td>
                Free-form text or constrained JSON strings that your app must
                parse.
              </td>
              <td>
                Typed results: boolean value, winning label, expected score, and
                calibrated probabilities.
              </td>
            </tr>
            <tr>
              <th scope="row">Failure modes</th>
              <td>
                Broken JSON, extra chatter, invented labels, and uncalibrated
                confidence.
              </td>
              <td>
                Closed option set misses unlisted answers; vague criteria and
                calibration drift hurt accuracy.
              </td>
            </tr>
            <tr>
              <th scope="row">When to use</th>
              <td>
                Summaries, drafting replies, explanations, code, and open-ended
                chat.
              </td>
              <td>
                Yes/no checks, blurry photo detection, message triage, note
                filing, and rubric grading.
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <h2>What you can build with it on a phone</h2>
        <p>
          Single-pass scoring makes local AI practical for quick checks that run
          quietly on device without uploading personal data:
        </p>
        <ul>
          <li>
            <strong>Photo triage:</strong> check whether a photo is blurry or
            unreadable before saving or sharing it.
          </li>
          <li>
            <strong>Message filtering:</strong> run a{' '}
            <code>BooleanQuestion</code> to see if an incoming message actually
            needs a reply.
          </li>
          <li>
            <strong>Note routing:</strong> use a <code>ChoiceQuestion</code>{' '}
            to file notes or clipped text into the right folder offline.
          </li>
          <li>
            <strong>Answer grading:</strong> run a <code>ScoreQuestion</code>{' '}
            to rate a draft or local summary from 1 to 5 against a clear rubric.
          </li>
        </ul>

        <h2>Google&apos;s Decision Lab and MediaPipe Decision Maker</h2>
        <p>
          Google highlighted this pattern on 8 December 2026 with Decision Lab,
          a showcase inside the{' '}
          <a
            href={AI_EDGE_GALLERY_REPO}
            target="_blank"
            rel="noopener noreferrer"
          >
            Google AI Edge Gallery
          </a>{' '}
          app (reported by{' '}
          <a
            href={DECISION_LAB_WPNEWS}
            target="_blank"
            rel="noopener noreferrer"
          >
            WPNews
          </a>{' '}
          and{' '}
          <a
            href={DECISION_LAB_NEOTEO}
            target="_blank"
            rel="noopener noreferrer"
          >
            NeoTeo
          </a>
          ). Rather than writing a free-form reply, the phone scores a short
          list of predefined Boolean, Choice, or Score options.
        </p>
        <p>
          Vendor-reported figures covered by{' '}
          <a
            href={DECISION_LAB_ALPHASIGNAL}
            target="_blank"
            rel="noopener noreferrer"
          >
            AlphaSignal
          </a>{' '}
          describe Decision Lab checks as 3.8x to 5.5x faster and using about
          50% less energy than text generation. Those numbers are
          vendor-reported rather than independent Blorple benchmarks, and actual
          results vary by device and task.
        </p>
        <p>
          For developers, Google&apos;s{' '}
          <a
            href={DECISION_MAKER_DOCS}
            target="_blank"
            rel="noopener noreferrer"
          >
            MediaPipe Decision Maker
          </a>{' '}
          is described as &quot;a deterministic, calibrated, zero-decoding
          decision engine&quot; that scores in one forward pass and returns
          calibrated probabilities, winning labels, and expected scores.
        </p>
        <ul>
          <li>
            <strong>Models:</strong> EmbeddingGemma 2 (270M text, 440M text plus
            vision, 740M text plus vision and audio), EmbeddingGemma 300M, Gemma
            4 E2B and E4B, Laya, and GLiNER2.5-Decide.
          </li>
          <li>
            <strong>Files:</strong> <code>.litertlm</code>, <code>.task</code>,
            or <code>.tflite</code> model files, plus optional fitted{' '}
            <code>.head</code> files trained from labeled examples.
          </li>
          <li>
            <strong>Platforms:</strong> Web (
            <code>@mediapipe/tasks-decision</code>), Android (Kotlin and Java),
            iOS (Swift), Python (<code>mediapipe</code>), and Flutter.
          </li>
          <li>
            <strong>Android system API:</strong> Android also offers the ML Kit
            GenAI Decisions API in Alpha, backed by Gemini Nano through AICore.
          </li>
        </ul>
        <p>
          Community fine-tunes are already showing up on Hugging Face, such as{' '}
          <a
            href={COMMUNITY_FINETUNE_HF}
            target="_blank"
            rel="noopener noreferrer"
          >
            qnaug/embeddinggemma2-decision
          </a>
          , with their own reported accuracy numbers. Those are third-party
          fine-tunes, not Google benchmarks.
        </p>

        <h2>Limits to keep in mind</h2>
        <p>
          A decision model is narrow by design. Three limits matter in practice:
        </p>
        <ul>
          <li>
            <strong>Fixed options only:</strong> it can only pick from the
            choices you provide. It cannot explain its reasoning, draft a reply,
            or invent a missing folder. You still need a fallback option or a
            confidence cutoff when nothing fits.
          </li>
          <li>
            <strong>Wording matters:</strong> vague questions or overlapping
            option criteria split probability mass and lower accuracy. Clear,
            specific criteria make a noticeable difference.
          </li>
          <li>
            <strong>Calibration needs real-world checks:</strong> a threshold
            like 0.5 or 0.85 only works if probabilities hold up on your actual
            inputs. Domain shift can skew scores, which is where labeled test
            sets and optional fitted <code>.head</code> files help.
          </li>
        </ul>

        <h2>What this means for local AI apps like Blorple</h2>
        <p>
          <Link href="/">Blorple</Link> is a free, MIT-licensed Android app with
          no account. It runs GGUF models on the phone with{' '}
          <code>llama.cpp</code> and Google LiteRT-LM (<code>.litertlm</code>)
          models, supports vision models as a GGUF plus its <code>mmproj</code>{' '}
          vision projector (the starter catalog includes SmolVLM 500M), browses
          Hugging Face in its Model Store with saved Hugging Face access tokens
          for gated models, offers Strict Offline mode, connects to Ollama or
          any OpenAI-compatible server, and supports MCP connectors.
        </p>
        <p>
          Since v1.0.67, Blorple also has a Decide option (tap + and then Decide)
          for yes/no, pick-one and 1 to 10 answers with a confidence and a
          one-line reason. It asks the model you already use, so it is not a
          dedicated single-pass decision model, and we have not tested MediaPipe
          Decision Maker or EmbeddingGemma 2 in Blorple. Blorple runs LiteRT-LM
          bundles on Android too (see our{' '}
          <Link href="/blog/run-gemma-4-on-android-offline">
            Gemma 4 offline on Android guide
          </Link>
          ).
        </p>

        <h2>FAQ</h2>
      </Prose>
      <FaqList
        items={DECISION_MODEL_FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
