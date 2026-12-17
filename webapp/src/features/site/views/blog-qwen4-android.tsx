import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const COLLECTION_URL = 'https://huggingface.co/collections/Qwen/qwen4';
const CARD_URL = 'https://huggingface.co/Qwen/Qwen4-35B-A3B';
const GGUF_URL = 'https://huggingface.co/unsloth/Qwen4-35B-A3B-GGUF';
const LM_STUDIO_URL = 'https://lmstudio.ai/changelog/lmstudio';
const GEMMA_GGUF_URL =
  'https://huggingface.co/unsloth/gemma-4-E2B-it-GGUF/tree/main';
const GEMMA_LITERT_URL =
  'https://huggingface.co/litert-community/gemma-4-E2B-it-litert-lm';

const FAQ = [
  {
    question: 'Can I run Qwen4 on an Android phone?',
    answer:
      'Not on a normal one. The smallest file in Unsloth’s Qwen4-35B-A3B GGUF repo is 21.3 GB, and most Android phones have 6 to 16 GB of RAM. You can use Qwen4 from your phone by running it on your own computer and connecting over Wi-Fi.',
  },
  {
    question: 'Qwen4 35B-A3B only activates 3B parameters. Why is it so big?',
    answer:
      'Active parameters set how much work each token takes. Total parameters set how much you have to store. The model card lists 35B with 3B activated, plus a 20B n-gram embedding and 2B for multi-token prediction, and Hugging Face shows 57B in total.',
  },
  {
    question: 'Is there a small Qwen4 model for phones?',
    answer:
      'Not as of 17 December 2026. Qwen’s Qwen4 collection on Hugging Face lists two open-weight repos, the 35B-A3B and its FP8 version, and no Qwen4 model under 10B.',
  },
  {
    question: 'How much RAM do I need to run Qwen4 on a computer?',
    answer:
      'Use the file size as the starting point. Unsloth’s UD-Q4_K_M build is 35.2 GB and the smallest 1-bit build is 21.3 GB, before the KV cache and the operating system. LM Studio 0.4.30 and 0.4.31 changed how it estimates memory and offloads this model, so check its estimate for your machine.',
  },
  {
    question: 'Does Blorple support Qwen4?',
    answer:
      'We have not run Qwen4 on a phone or in Blorple. Blorple connects to Ollama or any OpenAI-compatible server, so the normal way to try it is to serve Qwen4 from your computer and point Blorple at that server.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function Qwen4AndroidPost() {
  return (
    <BlogArticle
      path="/blog/qwen4-android"
      kicker="Models"
      muted="Can you run Qwen4 on Android? "
      title="The smallest GGUF is 21.3 GB."
      breadcrumb="Qwen4 on Android"
      lede="Qwen4 on Android does not fit today. The open 35B-A3B model starts at a 21.3 GB file. Here is the memory math for your phone, and the two setups that do work."
      published="2026-12-17"
      schemaTitle="Can You Run Qwen4 on Android? The Smallest GGUF Is 21.3 GB"
      schemaDescription="Qwen4-35B-A3B activates 3B parameters but its smallest Unsloth GGUF is 21.3 GB. File sizes, phone RAM math, and how to use Qwen4 from an Android phone."
      relatedPaths={[
        '/blog/use-pc-ollama-lm-studio-from-android',
        '/blog/best-local-llm-8gb-android',
        '/blog/run-gemma-4-on-android-offline',
        '/blog/deepseek-v4-1-flash-android',
      ]}
      sources={[
        { label: 'Hugging Face: Qwen4 collection', href: COLLECTION_URL },
        { label: 'Hugging Face: Qwen/Qwen4-35B-A3B model card', href: CARD_URL },
        { label: 'Hugging Face: unsloth/Qwen4-35B-A3B-GGUF', href: GGUF_URL },
        { label: 'LM Studio changelog', href: LM_STUDIO_URL },
        { label: 'Hugging Face: unsloth/gemma-4-E2B-it-GGUF', href: GEMMA_GGUF_URL },
        {
          label: 'Hugging Face: litert-community/gemma-4-E2B-it-litert-lm',
          href: GEMMA_LITERT_URL,
        },
      ]}
      ctaTitle="Use Qwen4 from your phone, on your own computer."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. Run a small model on the phone, or connect to LM Studio, Ollama or any OpenAI-compatible server for the big one."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          No, you cannot run Qwen4 on an Android phone today. The only open
          Qwen4 model is 35B-A3B, and the smallest file in{' '}
          <External href={GGUF_URL}>
            Unsloth&apos;s GGUF repo
          </External>{' '}
          is 21.3 GB. That is more than the total RAM of a 16 GB flagship,
          before Android has taken its share.
        </p>
        <p>
          The name is what throws people. &ldquo;A3B&rdquo; means 3 billion
          active parameters, and 3B models run on phones all the time. But you
          do not download the active part. You download all of it.
        </p>

        <h2>What is actually in Qwen4-35B-A3B?</h2>
        <p>
          Roughly 57 billion parameters. The{' '}
          <External href={CARD_URL}>official model card</External> describes it
          as 35B with 3B activated, plus a 20B n-gram embedding and 2B for
          multi-token prediction. Hugging Face&apos;s own counter shows 57B.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Specifications of Qwen4-35B-A3B from its Hugging Face model card.
          </caption>
          <thead>
            <tr>
              <th scope="col">Spec</th>
              <th scope="col">Qwen4-35B-A3B</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Parameters</th>
              <td>35B (3B activated) + 20B n-gram embedding + 2B MTP</td>
            </tr>
            <tr>
              <th scope="row">Experts</th>
              <td>256, with 8 routed and 1 shared per token</td>
            </tr>
            <tr>
              <th scope="row">Layers</th>
              <td>40</td>
            </tr>
            <tr>
              <th scope="row">Input</th>
              <td>Text, images and video (it has a vision encoder)</td>
            </tr>
            <tr>
              <th scope="row">Native context</th>
              <td>1,048,576 tokens</td>
            </tr>
            <tr>
              <th scope="row">License</th>
              <td>Apache 2.0</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          In a mixture-of-experts model, a router picks a few experts for each
          token. That cuts the computation per token. It does not cut the
          number of weights you need, because the next token may pick different
          experts. So the 3B tells you something about speed and almost nothing
          about whether the model fits.
        </p>

        <h2>How big are the Qwen4 GGUF files?</h2>
        <p>
          Between 21.3 GB and 113 GB, depending on the quantization. These are
          the sizes listed in{' '}
          <External href={GGUF_URL}>unsloth/Qwen4-35B-A3B-GGUF</External> on 17
          December 2026.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            GGUF file sizes for Qwen4-35B-A3B by quantization.
          </caption>
          <thead>
            <tr>
              <th scope="col">Quantization</th>
              <th scope="col">File size</th>
              <th scope="col">Times a 12 GB phone&apos;s entire RAM</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">UD-IQ1_S (1-bit, smallest)</th>
              <td>21.3 GB</td>
              <td>1.8x</td>
            </tr>
            <tr>
              <th scope="row">UD-IQ2_M (2-bit)</th>
              <td>26.6 GB</td>
              <td>2.2x</td>
            </tr>
            <tr>
              <th scope="row">UD-IQ3_XXS (3-bit)</th>
              <td>28.7 GB</td>
              <td>2.4x</td>
            </tr>
            <tr>
              <th scope="row">UD-Q4_K_M (4-bit)</th>
              <td>35.2 GB</td>
              <td>2.9x</td>
            </tr>
            <tr>
              <th scope="row">UD-Q6_K (6-bit)</th>
              <td>50.9 GB</td>
              <td>4.2x</td>
            </tr>
            <tr>
              <th scope="row">Q8_0 (8-bit)</th>
              <td>60 GB</td>
              <td>5x</td>
            </tr>
            <tr>
              <th scope="row">BF16 (unquantized)</th>
              <td>113 GB</td>
              <td>9.4x</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          Notice how little the low-bit files save. Going from 4-bit to 1-bit
          takes off about 14 GB and leaves a 21.3 GB file, at a quantization
          level where answer quality usually suffers badly. There is no setting
          that turns this into a phone model.
        </p>

        <h2>What if my phone has 16 GB of RAM, or I use swap?</h2>
        <p>
          It still does not work in any way you would want to use. Android, the
          system UI and your other apps live in the same RAM as the model. On a
          16 GB phone, a 21.3 GB file is over by more than 5 GB before the first
          token, and the KV cache for your conversation comes on top.
        </p>
        <p>
          llama.cpp can memory-map a file, so weights are read from storage as
          they are needed. With a model that picks different experts on every
          token, that means constant reads from flash while you wait for a
          reply. &ldquo;RAM extension&rdquo; settings on Android phones are
          storage pretending to be memory, so they have the same problem.
        </p>
        <p>
          The 20B embedding table is the one part that is friendlier to this,
          because only a small slice is looked up per token. LM Studio calls
          these lazy-read tables, and its{' '}
          <External href={LM_STUDIO_URL}>
            0.4.30 and 0.4.31 releases
          </External>{' '}
          (5 and 9 December) improved memory estimates and default GPU offload
          for them, naming Qwen4 35B-A3B. That helps on a desktop with a
          graphics card. It does not remove the other 35B or so of weights.
        </p>

        <h2>How do I use Qwen4 from my Android phone?</h2>
        <p>
          Run it on a computer you own and talk to it from the phone. This is
          the setup that works today:
        </p>
        <ol>
          <li>
            On a computer with enough memory for the file you pick, load a
            Qwen4-35B-A3B GGUF in LM Studio or llama.cpp.
          </li>
          <li>
            Start its OpenAI-compatible server and allow connections from your
            local network. Keep it off the public internet.
          </li>
          <li>
            Find the computer&apos;s local IP address, for example{' '}
            <code>192.168.1.20</code>.
          </li>
          <li>
            In a phone app that accepts a custom server, such as Blorple, add
            that address and port as an OpenAI-compatible provider.
          </li>
          <li>
            Pick Qwen4 from the model list and send a short message to confirm
            the connection.
          </li>
        </ol>
        <p>
          Your prompts travel over your Wi-Fi to your computer and nowhere else.
          The catch is that the computer has to be on. Our{' '}
          <Link href="/blog/use-pc-ollama-lm-studio-from-android">
            guide to using Ollama or LM Studio from Android
          </Link>{' '}
          has the firewall and address steps.
        </p>

        <h2>What should I run on the phone instead?</h2>
        <p>
          Start with Gemma 4 E2B. It exists in both of the formats Android apps
          commonly load, and the files are about a seventh of the smallest
          Qwen4 build or less.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Phone-sized alternatives to Qwen4 with verified file sizes.
          </caption>
          <thead>
            <tr>
              <th scope="col">Option</th>
              <th scope="col">File size</th>
              <th scope="col">Works with no internet</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">
                <External href={GEMMA_LITERT_URL}>Gemma 4 E2B .litertlm</External>
              </th>
              <td>2,583 MB</td>
              <td>Yes, after the download</td>
            </tr>
            <tr>
              <th scope="row">
                <External href={GEMMA_GGUF_URL}>Gemma 4 E2B Q4_K_M GGUF</External>
              </th>
              <td>3.11 GB</td>
              <td>Yes, after the download</td>
            </tr>
            <tr>
              <th scope="row">Qwen4-35B-A3B on your computer</th>
              <td>21.3 GB and up, on the computer</td>
              <td>Works on your LAN, needs the computer on</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          On an 8 GB phone, read our{' '}
          <Link href="/blog/best-local-llm-8gb-android">
            8 GB Android model guide
          </Link>{' '}
          before picking. For the Gemma files themselves, there is a{' '}
          <Link href="/blog/run-gemma-4-on-android-offline">
            step-by-step Gemma 4 guide
          </Link>
          .
        </p>
        <p>
          We have not run Qwen4 on a phone or in Blorple, which is why there is
          no tokens-per-second number on this page. A speed figure we did not
          measure would be a guess.
        </p>

        <h2>Should I wait for a smaller Qwen4?</h2>
        <p>
          Do not plan around one. As of 17 December 2026,{' '}
          <External href={COLLECTION_URL}>
            Qwen&apos;s Qwen4 collection
          </External>{' '}
          has two open-weight repos, the 35B-A3B and an FP8 copy of it, and
          nothing under 10B. If a small one appears, the check is the same as
          the one on this page: open the Files tab on Hugging Face, read the
          size of the quantization you want, and compare it with about half of
          your phone&apos;s RAM.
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
