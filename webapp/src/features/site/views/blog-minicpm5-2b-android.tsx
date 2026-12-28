import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const CARD_URL = 'https://huggingface.co/openbmb/MiniCPM5-2B';
const GGUF_URL = 'https://huggingface.co/openbmb/MiniCPM5-2B-GGUF';
const LITERT_URL = 'https://huggingface.co/litert-community/MiniCPM5-2B';

const FAQ = [
  {
    question: 'Which MiniCPM5 file should I download for Android?',
    answer:
      'MiniCPM5-2B-Q4_K_M.gguf, 1.56 GB, if your app runs llama.cpp. It is the simplest choice. Take a LiteRT-LM file only if you know which runtime version your app ships.',
  },
  {
    question: 'How much RAM does MiniCPM5-2B need?',
    answer:
      'More than the file size. The weights are 1.56 GB at Q4_K_M, and the context cache and working buffers come on top. Start at 4,096 tokens of context and raise it only if the app stays open.',
  },
  {
    question: 'Why does MiniCPM5 repeat itself in llama.cpp?',
    answer:
      'The model card says the default min_p of 0.05 can cause repetitive output. It recommends setting min_p to 0.0.',
  },
  {
    question: 'Can I use it commercially?',
    answer: 'The model card lists the Apache 2.0 license.',
  },
  {
    question: 'Does MiniCPM5-2B read images?',
    answer:
      'No. It is a text model. For images on a phone, look at MiniCPM-V, which is a separate family.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function MiniCpm52bAndroidPost() {
  return (
    <BlogArticle
      path="/blog/minicpm5-2b-android"
      kicker="Models"
      muted="MiniCPM5 on Android: "
      title="get the 1.56 GB file first."
      breadcrumb="MiniCPM5 on Android"
      lede="MiniCPM5-2B is a small text model built for phones and laptops. On Android, download the Q4_K_M GGUF, set min_p to 0, and keep the context short to begin with."
      published="2026-12-28"
      schemaTitle="MiniCPM5 on Android: Which File to Download"
      schemaDescription="MiniCPM5-2B on Android: GGUF and LiteRT-LM file sizes, which one to pick, the min_p setting that stops repetition, and what the vendor's benchmarks say."
      relatedPaths={[
        '/blog/run-gguf-models-on-android',
        '/blog/local-ai-4gb-ram-phone',
        '/blog/litertlm-vs-gguf',
        '/blog/minicpm-v-4-7-android',
      ]}
      sources={[
        { label: 'MiniCPM5-2B model card', href: CARD_URL },
        { label: 'Official GGUF files', href: GGUF_URL },
        { label: 'LiteRT-LM conversion and notes', href: LITERT_URL },
      ]}
      ctaTitle="Try a small model on your own phone."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. It runs GGUF and LiteRT-LM models and can download from Hugging Face."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          If you want MiniCPM5 on Android, you need one file, and it is 1.56 GB.
          That is the Q4_K_M build of MiniCPM5-2B in OpenBMB&apos;s{' '}
          <External href={GGUF_URL}>official GGUF repository</External>. The
          other files are for people who have a reason to want them.
        </p>
        <p>
          We have not run MiniCPM5-2B on a phone or in Blorple yet, so this page
          gives no speed numbers. Everything below comes from the model pages.
        </p>

        <h2>What is MiniCPM5-2B?</h2>
        <p>
          It is a dense model with 2.5 billion parameters in total, about 1.98
          billion without the embeddings. The{' '}
          <External href={CARD_URL}>model card</External> lists 42 layers, a
          context length of 131,072 tokens and the Apache 2.0 license. OpenBMB
          aims it at local assistants, coding agents, tool use and reasoning. It
          handles text only, and it has a thinking mode you can turn on.
        </p>
        <p>
          OpenBMB reports an average score of 53.9 on the benchmark set it
          chose, against 51.1 for the best of the larger models in the same
          table. That is the maker&apos;s own comparison. Treat it as a reason to
          try the model, not as proof it will suit your questions.
        </p>

        <h2>Which MiniCPM5 file should you download for Android?</h2>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">MiniCPM5-2B files and sizes.</caption>
          <thead>
            <tr>
              <th scope="col">File</th>
              <th scope="col">Size</th>
              <th scope="col">Pick it when</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">GGUF Q4_K_M</th>
              <td>1.56 GB</td>
              <td>Your app runs llama.cpp. Start here.</td>
            </tr>
            <tr>
              <th scope="row">GGUF Q8_0</th>
              <td>2.68 GB</td>
              <td>You have RAM to spare and want less rounding.</td>
            </tr>
            <tr>
              <th scope="row">GGUF F16</th>
              <td>5.04 GB</td>
              <td>Computers. Skip it on a phone.</td>
            </tr>
            <tr>
              <th scope="row">LiteRT-LM int4</th>
              <td>1.55 GB</td>
              <td>Your app ships a recent LiteRT-LM and you want the GPU.</td>
            </tr>
            <tr>
              <th scope="row">LiteRT-LM int8</th>
              <td>2.55 to 2.56 GB</td>
              <td>Long reasoning that has to finish.</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          The LiteRT-LM files are a community conversion, not an OpenBMB upload,
          and their <External href={LITERT_URL}>page</External> is worth reading
          before you pick one. There are several int4 builds, and each needs a
          different minimum runtime version. The newest GPU file for Android
          asks for LiteRT-LM 0.21.0 or newer. If you do not know what your app
          ships, take the GGUF.
        </p>
        <p>
          The same page says int4 is best for direct answers and short
          reasoning. In its tests the int8 thinking chains were about three to
          four times shorter than int4&apos;s on the same questions, and they
          finished where int4 ran out of token budget. For the difference between
          the two formats, see{' '}
          <Link href="/blog/litertlm-vs-gguf">LiteRT-LM and GGUF compared</Link>.
        </p>

        <h2>Will it fit on your phone?</h2>
        <p>
          The file size is only the first cost. While a model runs, Android also
          holds the context cache and the working buffers, and the cache grows
          with every token of context you allow. A 131,072 token context is a
          property of the model, not a setting a phone can use.
        </p>
        <ol>
          <li>Start with a context of 4,096 tokens.</li>
          <li>Ask a few real questions and watch whether the app stays open.</li>
          <li>Raise the context only if you have a long document to put in it.</li>
          <li>If the app closes, lower the context before you change the file.</li>
        </ol>
        <p>
          Why this order works is in{' '}
          <Link href="/blog/local-llm-crashes-loading-model-android">
            our guide to load crashes
          </Link>
          . On a 4 GB phone, read the{' '}
          <Link href="/blog/local-ai-4gb-ram-phone">4 GB model list</Link> first:
          a 2B model is close to the edge there.
        </p>

        <h2>Which settings matter?</h2>
        <p>
          <strong>Set min_p to 0.</strong> The model card says llama.cpp&apos;s
          default of 0.05 can produce repetitive output with this model. The
          filter drops tokens that are far less likely than the top choice, and
          OpenBMB found that this can remove the very token that would break a
          loop.
        </p>
        <p>
          <strong>Keep the file&apos;s own chat template.</strong> A GGUF file
          carries the format the model was trained on. Overriding it with a
          generic one is a common way to get stray symbols.
        </p>
        <p>
          <strong>Turn thinking on only when you need it.</strong> Reasoning
          costs time and tokens. A quick question does not need it.
        </p>

        <h2>How do you add it in Blorple?</h2>
        <p>
          Open the Model Store, search Hugging Face for the OpenBMB GGUF
          repository and download the Q4_K_M file. In a chat, open Reply settings
          from the chat menu and set Min-P to 0. If replies look wrong, the
          chat template override sits under Model Store, Installed, then the
          settings button. Leave it on the file&apos;s own template first.
        </p>
        <p>
          More on the download step is in{' '}
          <Link href="/blog/run-gguf-models-on-android">
            running GGUF models on Android
          </Link>
          . If you want a model that reads photos instead, see{' '}
          <Link href="/blog/minicpm-v-4-7-android">MiniCPM-V 4.7 on Android</Link>
          .
        </p>

        <h2>What should you test first?</h2>
        <p>
          Benchmarks will not tell you whether a model fits your day. Ten minutes
          will. Write down three questions you asked a chatbot this week, put
          them to MiniCPM5, and compare the answers with what you got before. Add
          one task the card highlights, such as a small piece of code or a short
          sum, and one you expect it to fail, such as a fact from last month. A 2B
          model holds far less knowledge than a large one, and it cannot look
          anything up unless your app gives it a tool.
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
