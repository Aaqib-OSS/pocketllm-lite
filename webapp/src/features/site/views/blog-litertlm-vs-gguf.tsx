import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const REPO_URL = 'https://github.com/google-ai-edge/LiteRT-LM';
const OVERVIEW_URL = 'https://developers.google.com/edge/litert-lm/overview';
const RELEASE_URL =
  'https://github.com/google-ai-edge/LiteRT-LM/releases/tag/v0.20.2';
const LLAMA_CPP_URL = 'https://github.com/ggml-org/llama.cpp';
const GEMMA_LITERT_URL =
  'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm';
const GEMMA_GGUF_URL =
  'https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/tree/main';

const FAQ = [
  {
    question: 'Is litertlm faster than GGUF on Android?',
    answer:
      'It can be, mainly because LiteRT-LM has a GPU path on Android that speeds up reading the prompt a lot. In Google’s numbers for Gemma 4 E2B on a Galaxy S26 Ultra, GPU prefill is 3,808 tokens per second against 557 on CPU, while decode goes from 47 to 52. We have not benchmarked the two formats against each other.',
  },
  {
    question: 'Can I convert a GGUF file to litertlm?',
    answer:
      'Do not plan on converting the GGUF file itself. LiteRT-LM bundles are built from a supported model with Google’s tooling. If litert-community or Google already publishes the model as .litertlm, download that. If not, use the GGUF.',
  },
  {
    question: 'Which is smaller, litertlm or GGUF?',
    answer:
      'It depends on the quantization. Gemma 4 E2B is 2,583 MB as Google’s .litertlm and 3.11 GB as Unsloth’s Q4_K_M GGUF, but the two use different quantization schemes, so the sizes do not tell you which answers better.',
  },
  {
    question: 'Can I use a litertlm file in llama.cpp or Ollama?',
    answer:
      'No. .litertlm is the format of Google’s LiteRT-LM framework and GGUF is the format of llama.cpp. If you want one file for your phone and your PC tools that are built on llama.cpp, download the GGUF.',
  },
  {
    question: 'Which Android app opens both litertlm and GGUF?',
    answer:
      'Blorple opens both: GGUF through llama.cpp and .litertlm through LiteRT-LM. It is free and MIT licensed, so you can download both files of a model and compare them on your own phone.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function LitertlmVsGgufPost() {
  return (
    <BlogArticle
      path="/blog/litertlm-vs-gguf"
      kicker="Guides"
      muted="litertlm vs GGUF on Android: "
      title="which model file should you download?"
      breadcrumb="litertlm vs GGUF"
      lede="litertlm vs GGUF comes down to two questions: does Google publish your model, and are your prompts long? Here is the answer, with file sizes and Google's own Android speeds."
      published="2026-12-17"
      schemaTitle="litertlm vs GGUF on Android: Which Model File Should You Download?"
      schemaDescription="When to pick .litertlm and when to pick GGUF on an Android phone: file sizes for the same model, Google's CPU and GPU benchmarks, and a five-minute test."
      relatedPaths={[
        '/blog/run-gguf-models-on-android',
        '/blog/gguf-vs-cactus-bundles',
        '/blog/run-gemma-4-on-android-offline',
        '/blog/cpu-gpu-npu-tpu-mobile-ai',
      ]}
      sources={[
        { label: 'GitHub: google-ai-edge/LiteRT-LM', href: REPO_URL },
        { label: 'Google: LiteRT-LM overview and benchmarks', href: OVERVIEW_URL },
        { label: 'LiteRT-LM v0.20.2 release notes', href: RELEASE_URL },
        { label: 'GitHub: ggml-org/llama.cpp', href: LLAMA_CPP_URL },
        {
          label: 'Hugging Face: litert-community/gemma-4-E2B-it-litert-lm',
          href: GEMMA_LITERT_URL,
        },
        { label: 'Hugging Face: unsloth/gemma-4-E2B-it-GGUF', href: GEMMA_GGUF_URL },
      ]}
      ctaTitle="Download both and let your phone decide."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. It opens GGUF files through llama.cpp and .litertlm files through LiteRT-LM."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          In litertlm vs GGUF, download the <code>.litertlm</code> file if
          Google or litert-community publishes your model and you paste long
          text into it. Download the GGUF for almost every other model, for
          choosing your own quantization, and for using the same file on your
          PC.
        </p>
        <p>
          That answer covers most people. The rest of this page is the
          evidence, including one benchmark detail that surprises people who
          switch to GPU expecting everything to get faster.
        </p>

        <h2>What is the difference between litertlm and GGUF?</h2>
        <p>
          They are model files for two different engines.{' '}
          <code>.litertlm</code> is the single-file format of Google&apos;s{' '}
          <External href={REPO_URL}>LiteRT-LM</External> framework. GGUF is the
          format of <External href={LLAMA_CPP_URL}>llama.cpp</External>. The
          same model, say Gemma 4 E2B, can exist in both, packaged and quantized
          differently.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Comparison of the litertlm and GGUF model formats for Android users.
          </caption>
          <thead>
            <tr>
              <th scope="col">Question</th>
              <th scope="col">.litertlm</th>
              <th scope="col">GGUF</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Engine</th>
              <td>Google LiteRT-LM</td>
              <td>llama.cpp</td>
            </tr>
            <tr>
              <th scope="row">Who publishes the files</th>
              <td>Mostly Google and litert-community</td>
              <td>Model makers and many community quantizers</td>
            </tr>
            <tr>
              <th scope="row">Choice of quantization</th>
              <td>Usually one or a few builds</td>
              <td>Often a dozen or more per model</td>
            </tr>
            <tr>
              <th scope="row">Vision</th>
              <td>Depends on the bundle</td>
              <td>Usually a second file, the mmproj projector</td>
            </tr>
            <tr>
              <th scope="row">Best reason to pick it</th>
              <td>Fast prompt reading on the phone GPU</td>
              <td>Your model exists in it</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <h2>How big is the same model in each format?</h2>
        <p>
          For Gemma 4 E2B, the <code>.litertlm</code> is about half a gigabyte
          smaller than the common 4-bit GGUF. The vision projector for the GGUF
          is another 986 MB if you want to send it photos.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            File sizes for Gemma 4 E2B in litertlm and GGUF formats.
          </caption>
          <thead>
            <tr>
              <th scope="col">Gemma 4 E2B file</th>
              <th scope="col">Size</th>
              <th scope="col">Source</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">.litertlm</th>
              <td>2,583 MB</td>
              <td>
                <External href={GEMMA_LITERT_URL}>litert-community</External>
              </td>
            </tr>
            <tr>
              <th scope="row">GGUF, Q4_K_M</th>
              <td>3.11 GB</td>
              <td>
                <External href={GEMMA_GGUF_URL}>Unsloth</External>
              </td>
            </tr>
            <tr>
              <th scope="row">GGUF, Q8_0</th>
              <td>5.05 GB</td>
              <td>
                <External href={GEMMA_GGUF_URL}>Unsloth</External>
              </td>
            </tr>
            <tr>
              <th scope="row">GGUF vision projector, mmproj-F16</th>
              <td>986 MB, separate file</td>
              <td>
                <External href={GEMMA_GGUF_URL}>Unsloth</External>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          Do not read this as &ldquo;litertlm compresses better&rdquo;. The two
          builds use different quantization schemes, so the smaller file may
          have given up something the larger one kept. Size tells you whether
          it fits. It does not tell you which one writes better answers.
        </p>

        <h2>Is litertlm faster than GGUF on Android?</h2>
        <p>
          LiteRT-LM is much faster at reading your prompt when it can use the
          GPU. It is not much faster at writing the reply. This is the detail
          that matters, and you can see it in{' '}
          <External href={OVERVIEW_URL}>
            Google&apos;s own benchmark table
          </External>
          . Prefill is reading the prompt. Decode is writing the answer. Both
          are in tokens per second, higher is better.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Google-reported LiteRT-LM prefill and decode speeds on Android, CPU
            versus GPU.
          </caption>
          <thead>
            <tr>
              <th scope="col">Model and phone</th>
              <th scope="col">Prefill, CPU</th>
              <th scope="col">Prefill, GPU</th>
              <th scope="col">Decode, CPU</th>
              <th scope="col">Decode, GPU</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Gemma 4 E2B, Galaxy S26 Ultra</th>
              <td>557</td>
              <td>3,808</td>
              <td>47</td>
              <td>52</td>
            </tr>
            <tr>
              <th scope="row">Gemma 4 E4B, Galaxy S26 Ultra</th>
              <td>195</td>
              <td>1,293</td>
              <td>18</td>
              <td>22</td>
            </tr>
            <tr>
              <th scope="row">Gemma 3 1B, Galaxy S24 Ultra</th>
              <td>177</td>
              <td>1,191</td>
              <td>33</td>
              <td>24</td>
            </tr>
            <tr>
              <th scope="row">Qwen2.5 1.5B, Galaxy S25 Ultra</th>
              <td>298</td>
              <td>1,668</td>
              <td>34</td>
              <td>31</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          Prefill gets roughly 5.6 to 6.8 times faster on the GPU in all four
          rows. Decode moves a little for the two Gemma 4 models, and gets{' '}
          <em>slower</em> on the GPU for Gemma 3 1B and Qwen2.5 1.5B.
        </p>
        <p>
          These are Google&apos;s measurements of LiteRT-LM on CPU against
          LiteRT-LM on GPU. They are not a test against llama.cpp, and we did
          not run them.
        </p>

        <h2>Which one should I pick for how I use my phone?</h2>
        <p>
          Pick by the shape of your messages. If you paste a lot and read short
          answers, prefill dominates. If you type one line and read five
          paragraphs, decode dominates.
        </p>
        <ul>
          <li>
            <strong>Summarizing a long article or email thread:</strong>{' '}
            <code>.litertlm</code> on a phone with a working GPU path. This is
            where a 6x prefill gain shows up. Google reports time to first
            token for Gemma 4 E2B at 0.3 seconds on the S26 Ultra GPU and 1.8
            seconds on its CPU, with a 1,024-token prompt.
          </li>
          <li>
            <strong>Short chat messages:</strong> either. Decode speed is what
            you feel, and the gap is small or reversed.
          </li>
          <li>
            <strong>A fine-tune, a niche model or a model released this
            week:</strong> GGUF. That is where it will appear first, if it
            appears at all.
          </li>
          <li>
            <strong>A phone that is short on RAM:</strong> whichever format
            offers the smaller file for your model. With GGUF you can drop to a
            smaller quantization.
          </li>
          <li>
            <strong>The same model on your laptop too:</strong> GGUF, if your
            laptop tools are built on llama.cpp.
          </li>
        </ul>

        <h2>What about the NPU?</h2>
        <p>
          LiteRT-LM lists an NPU backend on Android alongside CPU and GPU. NPU
          files tend to be built for a specific chip family, so check that the
          build you download names your chip. Do not buy a format on the promise
          of an NPU until you have seen it run on your phone. Our{' '}
          <Link href="/blog/cpu-gpu-npu-tpu-mobile-ai">
            CPU, GPU, NPU and TPU explainer
          </Link>{' '}
          covers what each part is good at.
        </p>
        <p>
          The framework is also still moving. LiteRT-LM{' '}
          <External href={RELEASE_URL}>v0.20.2</External> shipped on 9 December
          2026 with fixes for Gemma 4 on Apple Silicon and for Windows source
          builds. If a bundle fails to load, updating the app that embeds the
          runtime is the first thing to try.
        </p>

        <h2>How do I test both on my own phone in five minutes?</h2>
        <p>
          Run the same two prompts through each file. Your phone, your
          temperature and your battery settings matter more than anyone&apos;s
          table, including the one above.
        </p>
        <ol>
          <li>
            Download both files of one model. Gemma 4 E2B is a good pair: 2,583
            MB and 3.11 GB.
          </li>
          <li>
            Open them in an app that reads both. Blorple does: GGUF through
            llama.cpp and <code>.litertlm</code> through LiteRT-LM.
          </li>
          <li>
            New chat, paste about a page of text, ask for a one-sentence
            summary. Count the seconds until the first word appears. That is
            mostly prefill.
          </li>
          <li>
            New chat, ask for 300 words about anything. Count the seconds from
            the first word to the last. That is decode.
          </li>
          <li>
            Switch to the other file and repeat. Let the phone cool for a few
            minutes in between, or the second run loses for the wrong reason.
          </li>
        </ol>
        <p>
          Keep the one that wins the test you care about and delete the other.
          If GGUF wins and you want to tune it further, the{' '}
          <Link href="/blog/run-gguf-models-on-android">
            guide to running GGUF models on Android
          </Link>{' '}
          explains the quantization names. If you were weighing Cactus bundles
          as well, that comparison is in{' '}
          <Link href="/blog/gguf-vs-cactus-bundles">GGUF vs Cactus bundles</Link>.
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
