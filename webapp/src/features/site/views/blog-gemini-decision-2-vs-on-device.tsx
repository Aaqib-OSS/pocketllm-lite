import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, KeyValueTable, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const CHANGELOG_DOCS = 'https://aistudio.google.com/docs/changelog';
const MODEL_DOCS = 'https://aistudio.google.com/docs/models/gemini-decision-2';
const PRICING_DOCS = 'https://aistudio.google.com/docs/pricing';
const DECISIONS_API_DOCS = 'https://aistudio.google.com/docs/decisions-api';

const GEMINI_DECISION_2_FAQ = [
  {
    question: 'Does Gemini Decision 2 work offline?',
    answer:
      'No. Gemini Decision 2 runs on Google servers. The Decisions API at https://generativelanguage.googleapis.com/v1beta/decisions requires an API key and an internet connection, and your inputs are sent to Google servers.',
  },
  {
    question: 'How much does Gemini Decision 2 cost?',
    answer:
      'Gemini Decision 2 is free of charge on the free tier and $0.10 per 1 million input tokens on the paid tier. No output tokens are generated.',
  },
  {
    question: 'What changed from Decision 1 to Gemini Decision 2?',
    answer:
      'Decision 1 launched on 11 November 2026 and Gemini Decision 2 released on 15 December 2026 alongside the v1beta Decisions API. Google claims higher accuracy and lower latency at the same price (vendor-reported). Yes/no probabilities now span 0 to 1 instead of 0.01 to 0.99, so thresholds need recalibrating.',
  },
  {
    question: 'How many questions and tokens fit in one request?',
    answer:
      'One request accepts up to 262,144 input tokens and up to 1,000 questions across text, image, video, audio, or PDF inputs. Inline data is capped at 100 MB per request (50 MB for PDFs).',
  },
  {
    question: 'Does Blorple have a decision mode or support Gemini Decision 2?',
    answer:
      'Blorple has a Decide option since v1.0.67: tap + and then Decide for a yes/no, pick-one or 1 to 10 answer with a confidence and a one-line reason. It does not call Gemini Decision 2, we have not tested Gemini Decision 2 in Blorple, and its confidence is not a calibrated probability from a dedicated decision model.',
  },
];

export function GeminiDecision2Post() {
  return (
    <BlogArticle
      path="/blog/gemini-decision-2-vs-on-device"
      kicker="Engineering"
      muted="Gemini Decision 2 vs on-device: "
      title="$0.10 per 1M tokens in the cloud, or offline on your phone."
      breadcrumb="Gemini Decision 2 vs on-device"
      lede="Gemini Decision 2 scores up to 1,000 yes/no, choice, or score questions per call at $0.10 per 1M input tokens, with no offline mode. Here is what it does, what it costs, and when to run locally on your phone instead."
      published="2026-12-16"
      schemaTitle="Gemini Decision 2 vs On-Device AI: $0.10/1M Tokens, No Offline Mode, and How to Choose"
      schemaDescription="What Gemini Decision 2 is, what it costs ($0.10 per 1M input tokens, free tier available), why it cannot run offline, and how to choose between the Google Decisions API and local phone models."
      relatedPaths={[
        '/blog/on-device-decision-model',
        '/blog/run-gemma-4-on-android-offline',
        '/blog/strict-offline-is-not-airplane-mode',
        '/blog/use-pc-ollama-lm-studio-from-android',
      ]}
      sources={[
        {
          label: 'Google AI Studio changelog (15 Dec 2026 release)',
          href: CHANGELOG_DOCS,
        },
        {
          label: 'Gemini Decision 2 model documentation',
          href: MODEL_DOCS,
        },
        {
          label: 'Google AI Studio API pricing',
          href: PRICING_DOCS,
        },
        {
          label: 'Google Decisions API documentation (v1beta)',
          href: DECISIONS_API_DOCS,
        },
      ]}
      ctaTitle="Run local AI on Android, offline and open source."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. Run GGUF and LiteRT-LM models on your phone, or connect Ollama and any OpenAI-compatible server."
    >
      <JsonLd data={faqPage(GEMINI_DECISION_2_FAQ)} />
      <Prose>
        <p>
          <strong>Gemini Decision 2</strong> (model ID{' '}
          <code>gemini-decision-2</code>) is a hosted Google model released on
          15 December 2026 alongside the{' '}
          <a
            href={DECISIONS_API_DOCS}
            target="_blank"
            rel="noopener noreferrer"
          >
            Decisions API (v1beta)
          </a>{' '}
          that returns calibrated probabilities with confidence instead of
          prose. Per{' '}
          <a href={PRICING_DOCS} target="_blank" rel="noopener noreferrer">
            Google&apos;s pricing page
          </a>
          , it is free of charge on the free tier and costs $0.10 per 1 million
          input tokens on the paid tier, with no output tokens generated. It
          does not work offline: every call hits{' '}
          <code>https://generativelanguage.googleapis.com/v1beta/decisions</code>{' '}
          with an API key, so it requires internet access and uploads your input
          to Google&apos;s servers.
        </p>
        <p>
          We already explained how single-pass scoring works without token
          decoding in our{' '}
          <Link href="/blog/on-device-decision-model">
            on-device decision model guide
          </Link>
          . This post covers the practical choice you face now: paying for
          hosted Gemini Decision 2 in the cloud, or keeping the work on your
          phone.
        </p>

        <h2>What Gemini Decision 2 accepts and returns</h2>
        <p>
          Structured scoring is the only job of <code>gemini-decision-2</code>.
          You send an input file or text plus predefined questions, and the
          endpoint returns calibrated probabilities with confidence scores
          rather than written paragraphs.
        </p>
        <p>
          The{' '}
          <a
            href={DECISIONS_API_DOCS}
            target="_blank"
            rel="noopener noreferrer"
          >
            Decisions API documentation
          </a>{' '}
          defines three question types:
        </p>
        <ul>
          <li>
            <strong>Yes/no:</strong> scores a binary condition across 0 to 1.
          </li>
          <li>
            <strong>Choice:</strong> picks across 2 to 255 predefined options.
          </li>
          <li>
            <strong>Score:</strong> grades an input on 2 to 255 ordered levels
            (Google recommends 2 to 10 levels).
          </li>
        </ul>
        <p>
          Full limits from the{' '}
          <a href={MODEL_DOCS} target="_blank" rel="noopener noreferrer">
            Gemini Decision 2 model page
          </a>{' '}
          and API reference:
        </p>
      </Prose>

      <KeyValueTable
        headers={['Spec', 'Gemini Decision 2 (Google docs)']}
        rows={[
          {
            label: 'Model ID',
            value: <code>gemini-decision-2</code>,
          },
          {
            label: 'Release date',
            value:
              '15 Dec 2026 with Decisions API (v1beta). Decision 1 launched 11 Nov 2026.',
          },
          {
            label: 'Endpoint',
            value: (
              <code>
                https://generativelanguage.googleapis.com/v1beta/decisions
              </code>
            ),
          },
          {
            label: 'Offline mode',
            value: 'None. Requires an API key and internet access.',
          },
          {
            label: 'Input window',
            value: '262,144 input tokens.',
          },
          {
            label: 'Modalities',
            value:
              'Text, image, video, audio, and PDF (inline data up to 100 MB per request, 50 MB for PDFs).',
          },
          {
            label: 'Questions per call',
            value: 'Up to 1,000 questions in one request.',
          },
          {
            label: 'Paid pricing',
            value:
              '$0.10 per 1M input tokens (free tier available; no output tokens generated).',
          },
          {
            label: 'Not supported',
            value: 'No Batch API and no context caching.',
          },
        ]}
      />

      <Prose>
        <h2>What changed from Decision 1 to Gemini Decision 2</h2>
        <p>
          Google&apos;s{' '}
          <a href={CHANGELOG_DOCS} target="_blank" rel="noopener noreferrer">
            AI Studio changelog
          </a>{' '}
          lists Decision 1 on 11 November 2026 and Gemini Decision 2 on 15
          December 2026 alongside the v1beta Decisions API.
        </p>
        <p>
          Google states on the{' '}
          <a href={MODEL_DOCS} target="_blank" rel="noopener noreferrer">
            model page
          </a>{' '}
          that Decision 2 offers &quot;higher accuracy and lower latency at the
          same price&quot; than Decision 1. That is a vendor-reported claim; we
          have not run independent latency or accuracy tests on either version.
        </p>
        <p>
          Probability ranges also changed in a way that breaks copied cutoffs.
          Decision 1 outputs yes/no probabilities between 0.01 and 0.99, while
          Gemini Decision 2 spans 0 to 1. If you already tuned thresholds on
          Decision 1, recalibrate them on labeled test cases before moving
          production traffic.
        </p>

        <h2>What Gemini Decision 2 costs: labelled arithmetic examples</h2>
        <p>
          Pricing on{' '}
          <a href={PRICING_DOCS} target="_blank" rel="noopener noreferrer">
            Google&apos;s pricing page
          </a>{' '}
          is input-only: free of charge on the free tier, $0.10 per 1 million
          input tokens on the paid tier, and zero output tokens generated.
        </p>
        <p>
          Every figure in the table below is labelled arithmetic from the $0.10
          per 1M input tokens paid rate, not a measured invoice. Real token
          counts depend on your exact text and media payloads.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Labelled arithmetic examples for Gemini Decision 2 paid-tier input
            pricing at $0.10 per 1 million input tokens.
          </caption>
          <thead>
            <tr>
              <th scope="col">Workload example (labelled arithmetic)</th>
              <th scope="col" className="num">
                Input tokens
              </th>
              <th scope="col" className="num">
                Paid math ($0.10 / 1M)
              </th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">1,000 short text checks (500 tokens each)</th>
              <td className="num">500,000</td>
              <td className="num">$0.05</td>
            </tr>
            <tr>
              <th scope="row">10,000 medium checks (2,000 tokens each)</th>
              <td className="num">20,000,000</td>
              <td className="num">$2.00</td>
            </tr>
            <tr>
              <th scope="row">100 full-window calls (262,144 tokens each)</th>
              <td className="num">26,214,400</td>
              <td className="num">$2.62</td>
            </tr>
            <tr>
              <th scope="row">
                1,000 questions packed into 1 call on a 20k-token file (~30k
                tokens total)
              </th>
              <td className="num">30,000</td>
              <td className="num">$0.003</td>
            </tr>
            <tr>
              <th scope="row">
                Same 1,000 questions sent in 1,000 separate calls (~20k tokens
                each)
              </th>
              <td className="num">20,000,000</td>
              <td className="num">$2.00</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          That last pair shows why missing context caching matters. Without
          context caching or a Batch API, re-uploading the same long file in
          separate calls multiplies your spend. Packing related questions into
          one request (up to 1,000 per call) is the main way to keep paid bills
          small.
        </p>

        <h2>Hosted Gemini Decision 2 vs running on your phone</h2>
        <p>
          At $0.10 per million tokens, raw price rarely decides the
          architecture on its own. Connectivity, data custody, payload size, and
          output format usually settle the question.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Comparison of hosted Gemini Decision 2 versus on-device phone
            inference across connectivity, privacy, scale, output, and cost.
          </caption>
          <thead>
            <tr>
              <th scope="col">Factor</th>
              <th scope="col">Hosted Gemini Decision 2</th>
              <th scope="col">On-device on a phone</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Internet and key</th>
              <td>
                Needs internet and a Google API key for{' '}
                <code>v1beta/decisions</code>.
              </td>
              <td>
                Works offline with no API key and no account.
              </td>
            </tr>
            <tr>
              <th scope="row">Data custody</th>
              <td>
                Inputs upload to Google servers (up to 100 MB inline, 50 MB
                PDF).
              </td>
              <td>
                Files stay on the phone during local inference.
              </td>
            </tr>
            <tr>
              <th scope="row">Context and scale</th>
              <td>
                262,144 input tokens, up to 1,000 questions per call, up to 255
                choices or score levels.
              </td>
              <td>
                Limited by phone RAM, storage, and battery. Fits focused checks
                better than huge multi-file sweeps.
              </td>
            </tr>
            <tr>
              <th scope="row">Inputs</th>
              <td>Text, image, video, audio, and PDF in one endpoint.</td>
              <td>
                Depends on the model loaded (text GGUF, vision GGUF plus{' '}
                <code>mmproj</code>, or multimodal <code>.litertlm</code>).
              </td>
            </tr>
            <tr>
              <th scope="row">Output</th>
              <td>Calibrated probabilities with confidence, no prose.</td>
              <td>
                Dedicated on-device decision engines return calibrated scores (
                <Link href="/blog/on-device-decision-model">see guide</Link>);
                local chat apps return plain text without calibration.
              </td>
            </tr>
            <tr>
              <th scope="row">Cost model</th>
              <td>
                Free tier or $0.10 per 1M input tokens paid. No context caching
                or Batch API.
              </td>
              <td>
                $0 per token, paid in phone storage and battery instead.
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <h3>When hosted Gemini Decision 2 wins</h3>
        <p>
          Pick <strong>Gemini Decision 2</strong> when your inputs are already
          on a server or cleared to leave the device, and you need scale plus
          calibrated probabilities:
        </p>
        <ul>
          <li>
            <strong>Large multimodal payloads:</strong> scoring long audio,
            video clips, or PDFs up to 50 MB inside a 262,144-token window is
            beyond what typical phone RAM handles comfortably.
          </li>
          <li>
            <strong>Wide checklists:</strong> evaluating up to 1,000 yes/no or
            rubric checks against one document in a single API call.
          </li>
          <li>
            <strong>Automated routing:</strong> choosing across up to 255
            labels where calibrated probabilities drive code without shipping
            model weights to user phones.
          </li>
        </ul>

        <h3>When your phone wins</h3>
        <p>
          Pick on-device inference when control matters more than a giant
          context window:
        </p>
        <ul>
          <li>
            <strong>True offline use:</strong> flights, dead zones, or phones
            locked in{' '}
            <Link href="/blog/strict-offline-is-not-airplane-mode">
              Strict Offline mode
            </Link>{' '}
            cannot call <code>generativelanguage.googleapis.com</code>.
          </li>
          <li>
            <strong>Private files:</strong> personal notes, receipts, medical
            papers, and family photos stay on your phone instead of crossing the
            network.
          </li>
          <li>
            <strong>No accounts or keys:</strong> zero billing setup, zero API
            keys, and no remote endpoint changes to maintain.
          </li>
          <li>
            <strong>Follow-up prose:</strong> Gemini Decision 2 never writes
            explanations. When a quick check turns into drafting a reply or
            summarizing a note, a local chat model handles both.
          </li>
        </ul>
        <p>
          Both approaches also mix cleanly. Keep private phone work local, point
          your phone at your own PC running Ollama over your local network (see
          our{' '}
          <Link href="/blog/use-pc-ollama-lm-studio-from-android">
            Android to PC Ollama guide
          </Link>
          ), and save Google&apos;s hosted Decisions API for cloud jobs that
          need 262,144 tokens and calibrated scores.
        </p>

        <h2>Where Blorple fits today (and what it does not do yet)</h2>
        <p>
          Since v1.0.67, Blorple has a <strong>Decide</strong> option: tap + and
          then Decide for a yes/no, pick-one or 1 to 10 answer with a confidence
          and a one-line reason (
          <a
            href="https://github.com/blorpleapp/blorple/releases/tag/v1.0.67"
            target="_blank"
            rel="noopener noreferrer"
          >
            release notes
          </a>
          ). It asks the model you already use. It does not call{' '}
          <code>gemini-decision-2</code>, and we have not tested that model in
          Blorple.
        </p>
        <p>
          What <Link href="/">Blorple</Link> ships today is a free,
          MIT-licensed Android app with no account for local and self-hosted AI:
        </p>
        <ul>
          <li>
            <strong>Local runtimes:</strong> runs GGUF models on the phone with{' '}
            <code>llama.cpp</code> and Google LiteRT-LM (<code>.litertlm</code>)
            models (see our{' '}
            <Link href="/blog/run-gemma-4-on-android-offline">
              Gemma 4 offline on Android guide
            </Link>
            ).
          </li>
          <li>
            <strong>On-device vision:</strong> runs vision models as a GGUF file
            plus its <code>mmproj</code> vision projector; the starter catalog
            includes SmolVLM 500M.
          </li>
          <li>
            <strong>Hugging Face Model Store:</strong> browse Hugging Face
            inside the app and save a Hugging Face access token for gated
            models.
          </li>
          <li>
            <strong>Offline lock and servers:</strong> includes Strict Offline
            mode, connects to Ollama or any OpenAI-compatible server, and
            supports MCP connectors.
          </li>
        </ul>
        <p>
          Today, you can load a local model in Blorple and ask a yes/no question
          offline in normal chat. Remember the gap: normal chat returns text
          without calibrated probabilities, so it suits personal offline checks
          rather than calibrated automated pipelines.
        </p>
        <p>
          Want offline AI on Android with no account and no cloud upload?{' '}
          <Link href="/download">Download Blorple</Link> and run a local model
          on your phone.
        </p>

        <h2>FAQ</h2>
      </Prose>
      <FaqList
        items={GEMINI_DECISION_2_FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
