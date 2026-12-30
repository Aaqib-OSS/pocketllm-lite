import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';
import { GITHUB_REPO } from '../config';

const ADRENO_URL = 'https://github.com/ggml-org/llama.cpp/issues/35219';
const FLASH_URL = 'https://github.com/ggml-org/llama.cpp/issues/31480';
const HEXAGON_URL = 'https://github.com/ggml-org/llama.cpp/issues/28891';
const MINICPM_URL = 'https://huggingface.co/openbmb/MiniCPM5-2B';
const GPU_DOC_URL = `${GITHUB_REPO}/blob/main/docs/GPU_AND_NPU.md`;

const FAQ = [
  {
    question: 'Why is my local LLM printing gibberish?',
    answer:
      'The usual suspects are a GPU driver that computes wrong numbers, a chat template that does not match the model, or sampling settings that trap it in a loop. A damaged download is possible but less common.',
  },
  {
    question: 'Why does my model never stop writing?',
    answer:
      'The chat template is often wrong, so the model never sees the marker that ends its turn. Switch back to the template stored in the file, or pick the family the model belongs to.',
  },
  {
    question: 'Is the GPU safe to use for local models on Android?',
    answer:
      'It depends on the phone and driver. Some run fast and correct, some crash, and some load fine and write nonsense. Compare the same question on CPU and GPU before you trust it.',
  },
  {
    question: 'Which setting stops repeated words?',
    answer:
      'Try min_p, repeat penalty and temperature, one at a time. The right values differ between models, so check the model card.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function LocalLlmGibberishPost() {
  return (
    <BlogArticle
      path="/blog/local-llm-gibberish-android"
      kicker="Troubleshooting"
      muted="Local LLM gibberish output on Android: "
      title="turn the GPU off first."
      breadcrumb="Local LLM gibberish output"
      lede="Your model prints symbols, repeats one word or never stops. Run it on the CPU once. If the text is fine there, the GPU driver was the problem. If not, check the chat template, then the sampling settings."
      published="2026-12-28"
      schemaTitle="Local LLM Gibberish Output on Android: Causes and Fixes"
      schemaDescription="Why a local LLM prints gibberish, repeats itself or never stops on Android, and the order to try fixes: CPU or GPU, chat template, sampling, then the file."
      relatedPaths={[
        '/blog/local-llm-crashes-loading-model-android',
        '/blog/cpu-gpu-npu-tpu-mobile-ai',
        '/blog/run-gguf-models-on-android',
        '/blog/kv-cache-quantization-llama-cpp-android',
      ]}
      sources={[
        { label: 'llama.cpp issue 35219: Adreno 6xx wrong results', href: ADRENO_URL },
        { label: 'llama.cpp issue 31480: gibberish with flash attention', href: FLASH_URL },
        { label: 'llama.cpp issue 28891: Vulkan with Hexagon', href: HEXAGON_URL },
        { label: 'MiniCPM5-2B model card', href: MINICPM_URL },
        { label: 'Blorple: CPU, GPU and NPU', href: GPU_DOC_URL },
      ]}
      ctaTitle="Check your phone instead of guessing."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. It can run one model on the CPU and the GPU and show both answers side by side."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          Gibberish output from a local LLM looks like a broken model, but the
          model is often fine. The same file can answer correctly on one
          processor and print nonsense on another. So change one thing at a time,
          in the order below, and ask the same short question after each change:
          &quot;What is the capital of France?&quot;
        </p>

        <h2>What does your symptom point to?</h2>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">Symptoms, likely causes and first fixes.</caption>
          <thead>
            <tr>
              <th scope="col">What you see</th>
              <th scope="col">Likely cause</th>
              <th scope="col">Try first</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Random symbols from the first word</th>
              <td>GPU or accelerator driver</td>
              <td>Run on the CPU</td>
            </tr>
            <tr>
              <th scope="row">Tags such as &lt;|im_end|&gt; in the reply</th>
              <td>Wrong chat template</td>
              <td>Use the file&apos;s template</td>
            </tr>
            <tr>
              <th scope="row">Never stops, plays both sides</th>
              <td>Wrong chat template</td>
              <td>Pick the model&apos;s family</td>
            </tr>
            <tr>
              <th scope="row">One phrase over and over</th>
              <td>Sampling settings</td>
              <td>Adjust min_p or repeat penalty</td>
            </tr>
            <tr>
              <th scope="row">Still wrong after all of the above</th>
              <td>Bad file or unsupported model</td>
              <td>Download again, try another quant</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <h2>Is the GPU causing the gibberish?</h2>
        <p>
          It can. GPU backends run a different copy of the maths than the CPU,
          and a driver bug shows up as wrong numbers, not as an error. Three
          reports in llama.cpp show how this looks.
        </p>
        <ul>
          <li>
            On Adreno 6xx chips with the Mesa Turnip driver, many quantization
            types give{' '}
            <External href={ADRENO_URL}>wrong results in the Vulkan backend</External>
            . The report was made on a OnePlus 8T running mainline Linux, not
            stock Android, and some types such as q4_0 and q4_K work.
          </li>
          <li>
            DeepSeek-V4.1-Flash on Vulkan{' '}
            <External href={FLASH_URL}>prints pure gibberish with flash attention on</External>{' '}
            and answers correctly with it off. That report comes from two
            desktop machines.
          </li>
          <li>
            On a Snapdragon 8 Elite phone,{' '}
            <External href={HEXAGON_URL}>using Vulkan and Hexagon together</External>{' '}
            gave repeated junk, while either one alone worked. The issue is now
            closed.
          </li>
        </ul>
        <p>
          None of these is your exact case for certain, and we did not reproduce
          them. They show why the CPU run is the first test: it takes a minute
          and it splits the problem in half.
        </p>

        <h2>Is the chat template wrong?</h2>
        <p>
          A chat model was trained on a particular way of marking who is
          speaking and where a turn ends. That format is the chat template. A
          GGUF file usually carries its own. If an app replaces it, or the file
          was converted with a broken one, the model reads your message as plain
          text and carries on writing. You see stray tags, invented user turns or
          a reply that only ends when the token limit does.
        </p>
        <p>
          Set the template back to the one in the file. If that is what was
          already set, try the family the model comes from, such as ChatML for
          many Qwen-style models, Llama 3 or Gemma. A wrong choice makes replies
          worse, so change it back if it does not help.
        </p>

        <h2>Why does the model repeat the same words?</h2>
        <p>
          Sampling decides which word comes next from the model&apos;s
          probabilities, and some combinations trap a small model in a loop. One
          clear example: the{' '}
          <External href={MINICPM_URL}>MiniCPM5-2B card</External> says
          llama.cpp&apos;s default min_p of 0.05 can cause repetition with that
          model and recommends 0.0. That advice belongs to that model. Check the
          card for yours.
        </p>
        <ol>
          <li>Set temperature somewhere around the card&apos;s suggestion.</li>
          <li>Change min_p and ask again.</li>
          <li>Raise repeat penalty a little if it still loops.</li>
          <li>Start a new chat, so the loop is not in the history.</li>
        </ol>

        <h2>Could the file itself be broken?</h2>
        <p>
          Yes, though try the three checks above first. A download that stopped
          early usually fails to load, but a bad conversion can load and answer
          badly. Download the file again from the model maker&apos;s own
          repository if there is one, or try a more common quantization such as
          Q4_K_M. Very new model families may also need a newer runtime than your
          app has. This last step is general advice, not a documented bug.
        </p>

        <h2>How do you run these checks in Blorple?</h2>
        <p>
          GGUF models run on the CPU unless you choose the GPU, for the reasons
          in the <External href={GPU_DOC_URL}>GPU notes</External>. LiteRT-LM
          models try the GPU first and fall back to the CPU if it cannot run the
          model. That fallback does not catch wrong text, so check by hand.
        </p>
        <ul>
          <li>
            <strong>CPU against GPU:</strong> Settings, then System, Benchmark
            &amp; Updates, Inference Benchmark, Compare CPU and GPU. It asks each
            processor for the capital of France and shows a wrong answer next to
            the speed.
          </li>
          <li>
            <strong>Chat template:</strong> Model Store, Installed, then the
            settings button on the model.
          </li>
          <li>
            <strong>Sampling:</strong> Reply settings in the chat menu. You only
            see the settings the model&apos;s engine can use.
          </li>
        </ul>
        <p>
          If the app closes instead of answering, that is a memory problem, not a
          text problem:{' '}
          <Link href="/blog/local-llm-crashes-loading-model-android">
            why apps crash while loading a model
          </Link>
          . To understand what each processor does, read{' '}
          <Link href="/blog/cpu-gpu-npu-tpu-mobile-ai">CPU, GPU, NPU and TPU on phones</Link>.
        </p>

        <h2>What should a bug report include?</h2>
        <p>
          If nothing works, report it with the facts that let someone repeat it:
          the phone and chip, the model file name and where it came from, CPU or
          GPU, the context size, and one short prompt with the reply you got.
          &quot;It outputs garbage&quot; cannot be fixed. A file name and a
          prompt often can.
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
