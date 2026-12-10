import Link from 'next/link';
import { BlogArticle } from './blog';
import { GITHUB_REPO } from '../config';
import { CopyCommandBox } from '../copy-command-box';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const OPENBMB_DOCS =
  'https://github.com/OpenBMB/MiniCPM-V/blob/main/docs/minicpm_v4dot7_en.md';
const HF_1B_GGUF = 'https://huggingface.co/openbmb/MiniCPM-V-4.7-1B-gguf';
const OLLAMA_PAGE = 'https://ollama.com/openbmb/minicpm-v4.7';

const MINICPM_V_47_FAQ = [
  {
    question: 'Can MiniCPM-V 4.7 run on an Android phone?',
    answer:
      'Yes, if you use the 1B variant. Its Q4_K_M GGUF (672 MB) plus vision projector (901 MB or 1.11 GB) totals 1.6 GB to 1.8 GB on disk. The 35B-A3B GGUF is 21 to 22 GB at Q4_K_M and is too big for plain phone GGUF loading.',
  },
  {
    question: 'Why does MiniCPM-V 4.7 1B need an mmproj file?',
    answer:
      'The main GGUF stores the language weights. The mmproj file stores the vision encoder and projector that turn images into tokens for that model. Without the mmproj file, image prompts do not work.',
  },
  {
    question: 'How much storage does MiniCPM-V 4.7 1B take?',
    answer:
      'Q4_K_M (672 MB) plus mmproj-model-f16.gguf (1.11 GB) takes about 1.8 GB. Pairing Q4_K_M with mmproj-model-f16-4x.gguf (901 MB) takes about 1.57 GB. Other quants run from 644 MB (Q4_0) to 2.02 GB (F16) before the projector.',
  },
  {
    question: 'Can I run MiniCPM-V 4.7 35B-A3B as a GGUF on Android?',
    answer:
      'Not practically. The Q4_K_M GGUF is 21 to 22 GB and Q8_0 is 37 to 38 GB. OpenBMB self-reports over 13 tokens/s on an iPhone 17 Pro Max in about 3 GB of memory, but that uses its own expert scheduling rather than plain GGUF.',
  },
  {
    question: 'Does Blorple support MiniCPM-V 4.7 right now?',
    answer:
      'We have not tested MiniCPM-V 4.7 in Blorple yet, and it is on our list. Blorple runs GGUF models via llama.cpp with mmproj vision support (SmolVLM 500M is in its starter catalog) and connects to Ollama or any OpenAI-compatible server.',
  },
];

export function MiniCpmV47AndroidPost() {
  return (
    <BlogArticle
      path="/blog/minicpm-v-4-7-android"
      kicker="Models"
      muted="MiniCPM-V 4.7 Android: "
      title="the tiny vision model that actually runs on a phone."
      breadcrumb="MiniCPM-V 4.7 on Android"
      lede="Most MiniCPM-V 4.7 Android posts mix up two models. The 35B-A3B release gets the headlines, while the 1B GGUF plus its vision projector is about 1.8 GB and fits a normal phone."
      published="2026-12-10"
      schemaTitle="MiniCPM-V 4.7 Android: 1B Vision Model Size, RAM & llama.cpp Setup"
      schemaDescription="Run MiniCPM-V 4.7 on Android with the 1B GGUF instead of 35B-A3B. Exact GGUF and mmproj sizes, llama.cpp setup, offline uses, and real limits."
      relatedPaths={[
        '/blog/run-gguf-models-on-android',
        '/blog/best-local-llm-8gb-android',
        '/blog/run-gemma-4-on-android-offline',
        '/blog/use-pc-ollama-lm-studio-from-android',
      ]}
      sources={[
        {
          label: 'OpenBMB MiniCPM-V 4.7 documentation (GitHub)',
          href: OPENBMB_DOCS,
        },
        {
          label: 'MiniCPM-V-4.7-1B GGUF weights and model card (Hugging Face)',
          href: HF_1B_GGUF,
        },
        {
          label: 'OpenBMB MiniCPM-V 4.7 library page (Ollama)',
          href: OLLAMA_PAGE,
        },
      ]}
      ctaTitle="Local AI on Android, offline or from your server."
      ctaBody="Blorple runs GGUF and LiteRT-LM models on Android, connects to Ollama or any OpenAI-compatible server, and stays free under the MIT licence."
    >
      <JsonLd data={faqPage(MINICPM_V_47_FAQ)} />
      <Prose>
        <p>
          If you want a <strong>MiniCPM-V 4.7 Android</strong> setup, pick the
          1B model, not the 35B-A3B one. OpenBMB released two very different
          models under the same name. As a plain GGUF, the 35B-A3B
          Mixture-of-Experts build is 21 to 22 GB at <code>Q4_K_M</code>, which
          is too large for normal phone setups. The 1B GGUF plus its vision
          projector is about 1.8 GB, uses the Apache-2.0 licence, and fits a
          regular Android phone running a recent <code>llama.cpp</code> build.
        </p>

        <h2>What MiniCPM-V 4.7 is, and how an mmproj projector works</h2>
        <p>
          MiniCPM-V 4.7 is an open-weight vision-language family from OpenBMB,
          reported in secondary coverage as releasing on 12 October 2026. The{' '}
          <a href={OPENBMB_DOCS} target="_blank" rel="noopener noreferrer">
            OpenBMB documentation
          </a>{' '}
          lists iOS, Android, and HarmonyOS deployment support. On Hugging Face,
          the{' '}
          <a href={HF_1B_GGUF} target="_blank" rel="noopener noreferrer">
            MiniCPM-V-4.7-1B GGUF repository
          </a>{' '}
          is tagged Apache-2.0.
        </p>
        <p>
          The acknowledgements credit SigLIP2 for vision and Qwen3.5/Qwen3.6 for
          the language backbone. OpenBMB also claims the 1B model substantially
          outperforms Qwen3.5 0.8B, though that is vendor-reported with no
          numbers attached in that text.
        </p>
        <p>
          A GGUF vision model is always two files:
        </p>
        <ul>
          <li>
            <strong>Language GGUF:</strong> the quantized text weights that read
            your prompt and write the reply.
          </li>
          <li>
            <strong>mmproj vision projector:</strong> a second GGUF holding the
            vision encoder and projection layer that convert pixels into tokens
            the language model can read.
          </li>
        </ul>
        <p>
          At the 1B scale, the projector is bigger than the quantized text
          model. The <code>Q4_K_M</code> text file is 672 MB, while{' '}
          <code>mmproj-model-f16.gguf</code> is 1.11 GB (or 901 MB for{' '}
          <code>mmproj-model-f16-4x.gguf</code>). The same Hugging Face repo
          also ships a &ldquo;thinking&rdquo; set of the same quants and a 438
          MB DSpark draft model for speculative decoding.
        </p>

        <h2>MiniCPM-V 4.7 1B vs 35B-A3B</h2>
        <p>
          Both variants share the MiniCPM-V 4.7 name, so check which file you
          are pulling before starting a download.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Comparison of MiniCPM-V 4.7 1B and 35B-A3B variants.
          </caption>
          <thead>
            <tr>
              <th scope="col">Detail</th>
              <th scope="col">MiniCPM-V 4.7 1B</th>
              <th scope="col">MiniCPM-V 4.7 35B-A3B</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Type</th>
              <td>1B vision-language model</td>
              <td>35B-A3B Mixture-of-Experts (MoE)</td>
            </tr>
            <tr>
              <th scope="row">Q4_K_M GGUF</th>
              <td>672 MB (about 1.8 GB with f16 mmproj)</td>
              <td>About 21 to 22 GB</td>
            </tr>
            <tr>
              <th scope="row">Q8_0 GGUF</th>
              <td>1.08 GB (about 2.19 GB with f16 mmproj)</td>
              <td>About 37 to 38 GB</td>
            </tr>
            <tr>
              <th scope="row">Ollama context</th>
              <td>256K</td>
              <td>256K</td>
            </tr>
            <tr>
              <th scope="row">Plain GGUF on Android</th>
              <td>Fits normal phone storage and RAM</td>
              <td>Not practical for standard phone GGUF apps</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          OpenBMB reports the 35B-A3B model at over 13 tokens/s on an iPhone 17
          Pro Max using about 3 GB of memory. That figure is self-reported and
          relies on OpenBMB&apos;s own expert scheduling, not the plain GGUF
          path. Ordinary Android GGUF loaders cannot run a 22 GB file in 3 GB of
          RAM, so the 1B variant is the realistic on-phone choice today.
        </p>

        <h2>Storage and RAM on Android</h2>
        <p>
          Every 1B quant on{' '}
          <a href={HF_1B_GGUF} target="_blank" rel="noopener noreferrer">
            Hugging Face
          </a>{' '}
          needs one of the two projector files. Here are the listed file sizes
          and combined totals.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            MiniCPM-V 4.7 1B GGUF sizes with each mmproj vision projector.
          </caption>
          <thead>
            <tr>
              <th scope="col">Quant</th>
              <th scope="col">Text GGUF</th>
              <th scope="col">With f16 mmproj (1.11 GB)</th>
              <th scope="col">With f16-4x mmproj (901 MB)</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Q4_0</th>
              <td>644 MB</td>
              <td>About 1.75 GB</td>
              <td>About 1.55 GB</td>
            </tr>
            <tr>
              <th scope="row">Q4_K_M</th>
              <td>672 MB</td>
              <td>About 1.78 GB</td>
              <td>About 1.57 GB</td>
            </tr>
            <tr>
              <th scope="row">Q5_K_M</th>
              <td>752 MB</td>
              <td>About 1.86 GB</td>
              <td>About 1.65 GB</td>
            </tr>
            <tr>
              <th scope="row">Q6_K</th>
              <td>838 MB</td>
              <td>About 1.95 GB</td>
              <td>About 1.74 GB</td>
            </tr>
            <tr>
              <th scope="row">Q8_0</th>
              <td>1.08 GB</td>
              <td>About 2.19 GB</td>
              <td>About 1.98 GB</td>
            </tr>
            <tr>
              <th scope="row">F16</th>
              <td>2.02 GB</td>
              <td>About 3.13 GB</td>
              <td>About 2.92 GB</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          The <code>Q4_K_M</code> pair (about 1.8 GB with the standard
          projector) matches the 1.8 GB <code>1b</code> tag on{' '}
          <a href={OLLAMA_PAGE} target="_blank" rel="noopener noreferrer">
            Ollama
          </a>
          . The thinking variants use the same quant sizes, and the optional
          DSpark draft model adds 438 MB on disk.
        </p>
        <p>
          On Android, RAM must hold the text weights, the projector, the KV
          cache for your active context, and the OS itself. We have not measured
          MiniCPM-V 4.7 1B RAM usage on a test handset yet, but a 1.6 to 1.8 GB
          weight pair makes <code>Q4_K_M</code> or <code>Q4_0</code> the safest
          place to start on 6 GB and 8 GB phones, provided you keep context
          short. For general memory headroom rules, see our{' '}
          <Link href="/blog/best-local-llm-8gb-android">
            8 GB Android local LLM guide
          </Link>
          .
        </p>

        <h2>MiniCPM-V 4.7 Android setup with llama.cpp</h2>
        <p>
          The model card names no minimum <code>llama.cpp</code> version, so use
          a recent <code>llama.cpp</code> build. Two paths work on Android.
        </p>

        <h3>Option 1: Run llama.cpp in Termux</h3>
        <p>
          With a recent <code>llama.cpp</code> build in Termux, the model card
          command pulls the <code>Q4_K_M</code> weights and projector and starts
          a local server:
        </p>
      </Prose>

      <CopyCommandBox
        title="Termux (recent llama.cpp build)"
        command="llama-server -hf openbmb/MiniCPM-V-4.7-1B-gguf:Q4_K_M"
      />

      <Prose>
        <p>
          You can open the local web UI in a browser or point an Android client
          at localhost. For one-off image prompts without running a server, the
          model card lists <code>llama-mtmd-cli</code>, which takes the model
          file, the <code>mmproj</code> file, an image path, and a prompt.
        </p>

        <h3>Option 2: Use a GGUF Android app with mmproj support</h3>
        <p>
          If you prefer a regular app over Termux, pick an Android app built on
          a recent <code>llama.cpp</code> that loads an <code>mmproj</code>{' '}
          projector alongside a GGUF:
        </p>
        <ol>
          <li>
            Download a language GGUF from{' '}
            <code>openbmb/MiniCPM-V-4.7-1B-gguf</code> (start with{' '}
            <code>Q4_K_M</code> at 672 MB).
          </li>
          <li>
            Download either <code>mmproj-model-f16.gguf</code> (1.11 GB) or{' '}
            <code>mmproj-model-f16-4x.gguf</code> (901 MB).
          </li>
          <li>
            Attach both files in the app, keep context modest, and test a single
            photo first.
          </li>
        </ol>
        <p>
          Want the 35B-A3B model instead? Run MiniCPM-V 4.7 via Ollama on a PC
          or home server and connect from Android over your LAN. See our{' '}
          <Link href="/blog/use-pc-ollama-lm-studio-from-android">
            PC Ollama and LM Studio from Android guide
          </Link>
          .
        </p>

        <h2>What the 1B model is good for offline</h2>
        <p>
          A 1.8 GB local vision model is built for quick offline checks where
          you would rather keep photos on the phone:
        </p>
        <ul>
          <li>
            <strong>Photos and labels:</strong> reading signs, serial numbers,
            medicine boxes, or packaging without mobile data.
          </li>
          <li>
            <strong>Screenshots:</strong> explaining error messages, settings
            screens, or app dialogs without uploading private screen grabs.
          </li>
          <li>
            <strong>Receipts and bills:</strong> pulling store names, dates, and
            line items into plain text notes.
          </li>
          <li>
            <strong>Short documents:</strong> summarising a printed page, flyer,
            or travel form on the go.
          </li>
        </ul>
        <p>
          Photos leak personal context easily: addresses, order IDs, names, and
          background details. Running the model on-device keeps those pixels off
          external servers.
        </p>

        <h2>Limits to expect on a phone</h2>
        <ul>
          <li>
            <strong>1B accuracy ceiling:</strong> tiny models can misread blurry
            text, small fonts, handwriting, or dense tables. Always verify
            numbers, totals, and important instructions yourself.
          </li>
          <li>
            <strong>Slow image prefill:</strong> turning an image into visual
            tokens and running prefill on a phone CPU adds a clear pause before
            the first output word. Multiple images in one chat make that wait
            longer.
          </li>
          <li>
            <strong>256K context is not mobile-friendly:</strong> Ollama lists
            256K context, but long histories grow the KV cache fast. Start fresh
            chats after one or two photos.
          </li>
          <li>
            <strong>Battery and heat:</strong> vision encoding plus text
            generation works mobile chips hard and warms the phone during back
            to back queries.
          </li>
          <li>
            <strong>No plain GGUF path for 35B-A3B:</strong> unless you use
            OpenBMB&apos;s expert scheduling stack, the 21 to 22 GB file belongs
            on a desktop or home server.
          </li>
        </ul>

        <h2>Where Blorple fits on Android</h2>
        <p>
          To be direct: we have not tested MiniCPM-V 4.7 in Blorple yet, and it
          is on our list. We are not claiming Blorple bundles or supports it
          today.
        </p>
        <p>
          What Blorple does ship today is a free, MIT-licensed Android app with
          no account:
        </p>
        <ul>
          <li>
            <strong>Local runtimes:</strong> runs GGUF models on the phone with{' '}
            <code>llama.cpp</code> and Google LiteRT-LM (<code>.litertlm</code>
            ) models. See our{' '}
            <Link href="/blog/run-gguf-models-on-android">
              GGUF on Android guide
            </Link>
            .
          </li>
          <li>
            <strong>Vision via mmproj:</strong> supports vision models as a GGUF
            plus its <code>mmproj</code> projector, with SmolVLM 500M in its
            starter catalog.
          </li>
          <li>
            <strong>Hugging Face Model Store:</strong> browses Hugging Face
            directly, with support for saving a Hugging Face access token for
            gated models.
          </li>
          <li>
            <strong>Offline and remote servers:</strong> includes Strict Offline
            mode, connects to Ollama or any OpenAI-compatible server (including
            a local <code>llama-server</code> or a home PC), and supports MCP
            connectors.
          </li>
        </ul>
        <p>
          You can download the APK on the{' '}
          <Link href="/download">download page</Link> or read the source on{' '}
          <a href={GITHUB_REPO} target="_blank" rel="noopener noreferrer">
            GitHub
          </a>
          .
        </p>

        <h2>Frequently asked questions</h2>
      </Prose>

      <FaqList
        items={MINICPM_V_47_FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
