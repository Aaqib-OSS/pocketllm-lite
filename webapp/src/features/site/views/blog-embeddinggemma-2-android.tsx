import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const CARD_URL = 'https://huggingface.co/google/embeddinggemma-2';
const TEXT_URL =
  'https://huggingface.co/litert-community/embeddinggemma-2-text-270m-litert-lm';
const VISION_URL =
  'https://huggingface.co/litert-community/embeddinggemma-2-text-vision-440m-litert-lm';
const FULL_URL =
  'https://huggingface.co/litert-community/embeddinggemma-2-740m-litert-lm';
const GALLERY_URL =
  'https://github.com/google-ai-edge/gallery/releases/tag/1.0.24';

const FAQ = [
  {
    question: 'Can EmbeddingGemma 2 run on an Android phone?',
    answer:
      'Yes. Google publishes LiteRT-LM builds for it: 165 MB for text only, 388 MB for text and images, and 485 MB for the full model with audio. Google AI Edge Gallery 1.0.24 uses it in an on-device demo.',
  },
  {
    question: 'Can I chat with EmbeddingGemma 2?',
    answer:
      'No. It is an embedding model: it turns text, images, video or audio into a list of numbers so you can compare them by meaning. To get written answers you pair it with a chat model such as Gemma 4 E2B.',
  },
  {
    question: 'Which EmbeddingGemma 2 file should I download?',
    answer:
      'Take the 165 MB text file for notes, PDFs and messages. Take the 388 MB file if you also want to search photos or screenshots. Take the 485 MB file only if you need audio as well.',
  },
  {
    question: 'Should I use 768, 512, 256 or 128 dimensions?',
    answer:
      'Start at 256 for text on a phone. Google reports an MTEB multilingual mean of 60.41 at 256 against 61.36 at 768, and vectors take a third of the space. The model card warns that 128 degrades multimodal quality substantially.',
  },
  {
    question: 'Does Blorple support EmbeddingGemma 2?',
    answer:
      'Not today, and we have not tested it. Blorple’s document search has keyword search with no model, plus semantic and hybrid modes that use Qwen3 Embedding 0.6B or Nomic Embed Text v2 MoE.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function EmbeddingGemma2AndroidPost() {
  return (
    <BlogArticle
      path="/blog/embeddinggemma-2-android"
      kicker="Models"
      muted="EmbeddingGemma 2 on Android: "
      title="search by meaning from a 165 MB file."
      breadcrumb="EmbeddingGemma 2 on Android"
      lede="EmbeddingGemma 2 on Android is a 165 MB download for text, or 485 MB with images and audio. Here is which file to take, how fast Google says it is, and how to try it today."
      published="2026-12-17"
      schemaTitle="EmbeddingGemma 2 on Android: Semantic Search From a 165 MB File"
      schemaDescription="EmbeddingGemma 2 LiteRT-LM files for Android: 165 MB, 388 MB and 485 MB. Dimensions, Google's latency numbers, storage math and how to try on-device semantic search."
      relatedPaths={[
        '/blog/local-rag-pdf-android',
        '/blog/on-device-decision-model',
        '/blog/run-gemma-4-on-android-offline',
        '/blog/cpu-gpu-npu-tpu-mobile-ai',
      ]}
      sources={[
        { label: 'Hugging Face: google/embeddinggemma-2 model card', href: CARD_URL },
        { label: 'Hugging Face: text 270M LiteRT-LM build', href: TEXT_URL },
        { label: 'Hugging Face: text + vision 440M LiteRT-LM build', href: VISION_URL },
        { label: 'Hugging Face: full 740M LiteRT-LM build', href: FULL_URL },
        { label: 'Google AI Edge Gallery 1.0.24 release notes', href: GALLERY_URL },
      ]}
      ctaTitle="Search your own PDFs without uploading them."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. It indexes PDF, TXT, Markdown and CSV files on the phone, with keyword, semantic and hybrid search."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          You can run EmbeddingGemma 2 on Android with a{' '}
          <External href={TEXT_URL}>165 MB file</External>. That buys you search
          by meaning, on the phone, with no server.
        </p>
        <p>
          Here is what that means in practice. You search your notes for
          &ldquo;car insurance renewal&rdquo;. The note you want says
          &ldquo;policy for the Honda expires in March&rdquo;. Keyword search
          finds nothing, because the two share no useful words. An embedding
          model finds it, because the two sentences mean nearly the same thing.
        </p>

        <h2>What is EmbeddingGemma 2?</h2>
        <p>
          It is Google&apos;s open embedding model for text, code, images, video
          and audio, released under Apache 2.0. You give it a piece of content
          and it returns a list of 768 numbers. Content with similar meaning
          gets similar numbers, so search becomes &ldquo;find the stored lists
          closest to the list for my query&rdquo;.
        </p>
        <p>
          It does not chat and it does not write. If you want an answer in
          sentences, the usual pattern is two steps: the embedding model finds
          the five most relevant passages, then a chat model reads those five
          and replies. That pattern is what people call RAG.
        </p>

        <h2>Which EmbeddingGemma 2 file should I download?</h2>
        <p>
          The 165 MB text file, unless you know you need photos or audio. The
          model is built so you can load only the encoders you use, and Google
          publishes a separate LiteRT-LM file for three of those combinations.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            EmbeddingGemma 2 LiteRT-LM files, parameter counts and sizes.
          </caption>
          <thead>
            <tr>
              <th scope="col">You want to search</th>
              <th scope="col">Parameters loaded</th>
              <th scope="col">Download</th>
              <th scope="col">File</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Notes, PDFs, messages, code</th>
              <td>270M</td>
              <td>165 MB</td>
              <td>
                <External href={TEXT_URL}>text-270m</External>
              </td>
            </tr>
            <tr>
              <th scope="row">The above plus photos and screenshots</th>
              <td>440M</td>
              <td>388 MB</td>
              <td>
                <External href={VISION_URL}>text-vision-440m</External>
              </td>
            </tr>
            <tr>
              <th scope="row">All of it, including audio</th>
              <td>740M</td>
              <td>485 MB</td>
              <td>
                <External href={FULL_URL}>740m</External>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          The files are this small because they are quantized: int4 for the
          transformer and the embeddings, int8 for the vision encoder. If you
          run the original weights yourself instead, note one warning from the{' '}
          <External href={CARD_URL}>model card</External>: do not use float16.
          It can return NaN or degraded embeddings. Use bfloat16 or float32.
        </p>

        <h2>How fast is it on a phone?</h2>
        <p>
          Tens of milliseconds per short text on a current flagship, by
          Google&apos;s own measurements. These come from the{' '}
          <External href={FULL_URL}>LiteRT-LM model card</External>, for its
          128-token text signature. They are vendor-reported and we have not
          reproduced them.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Google-reported text embedding latency on Android phones.
          </caption>
          <thead>
            <tr>
              <th scope="col">Phone</th>
              <th scope="col">Backend</th>
              <th scope="col">Latency per text</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Pixel 11 Pro</th>
              <td>TPU</td>
              <td>8.3 ms</td>
            </tr>
            <tr>
              <th scope="row">Galaxy S26 Ultra</th>
              <td>GPU</td>
              <td>25.9 ms</td>
            </tr>
            <tr>
              <th scope="row">Galaxy S26 Ultra</th>
              <td>CPU</td>
              <td>27.1 ms (334 MB of memory)</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          Two things follow. A query feels instant, because you embed one short
          sentence. Indexing is the slow part, because every chunk of every
          document has to go through the model once, and a phone that is warm
          or in battery saver will be slower than a benchmark run.
        </p>
        <p>
          A mid-range phone will not match a Galaxy S26 Ultra. Index one long
          PDF first and time it before you point the model at a whole folder.
        </p>

        <h2>How much space do the vectors take?</h2>
        <p>
          Less than the model, for most people. EmbeddingGemma 2 is a
          Matryoshka model, which means you can cut each 768-number vector down
          to 512, 256 or 128 numbers and keep most of the meaning. Re-normalize
          the vector after you cut it.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            Quality and storage trade-off by embedding dimension.
          </caption>
          <thead>
            <tr>
              <th scope="col">Dimensions</th>
              <th scope="col">MTEB multilingual v2 (Google-reported)</th>
              <th scope="col">10,000 chunks as float32</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">768</th>
              <td>61.36</td>
              <td>about 31 MB</td>
            </tr>
            <tr>
              <th scope="row">512</th>
              <td>61.17</td>
              <td>about 20 MB</td>
            </tr>
            <tr>
              <th scope="row">256</th>
              <td>60.41</td>
              <td>about 10 MB</td>
            </tr>
            <tr>
              <th scope="row">128</th>
              <td>57.89</td>
              <td>about 5 MB</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          For text on a phone, 256 is the sensible default: you give up about
          one benchmark point and store a third of the data. Stay at 512 or 768
          for photos. The{' '}
          <External href={CARD_URL}>model card</External> says 128 degrades
          multimodal quality substantially.
        </p>
        <p>
          One rule will save you a confusing afternoon. Vectors are only
          comparable if the same model, at the same dimension, produced both.
          Change the model or the dimension and you have to re-index
          everything.
        </p>

        <h2>What fits in one embedding?</h2>
        <p>
          Up to 8,192 tokens, shared across everything in the input. An image
          costs 280 tokens by default, video costs 140 tokens per frame and
          audio costs 25 tokens per second. A minute of audio is therefore
          about 1,500 tokens.
        </p>
        <p>
          Fitting is not the same as searching well. If you embed a 15-page
          contract as one vector, you get a vague summary of the whole contract
          and the clause about late fees disappears into it. Split documents
          into passages of a few paragraphs and embed each one.
        </p>

        <h2>Can I try EmbeddingGemma 2 on Android today?</h2>
        <p>
          Yes.{' '}
          <External href={GALLERY_URL}>Google AI Edge Gallery 1.0.24</External>,
          released on 8 December, includes a Biosafety Docs Demo. It uses
          EmbeddingGemma 2 for semantic retrieval over the CDC/NIH biosafety
          manual, on the device, with a set of fixed example questions.
        </p>
        <ol>
          <li>Install or update Google AI Edge Gallery to 1.0.24 or newer.</li>
          <li>Open the Biosafety Docs Demo and let it download its model.</li>
          <li>Turn on airplane mode.</li>
          <li>Run the example questions and look at which passages come back.</li>
        </ol>
        <p>
          It is a demo. It searches Google&apos;s document, so it will tell you
          whether the speed feels right on your phone and nothing about how it
          does on your own files.
        </p>

        <h2>How do I search my own files on Android right now?</h2>
        <p>
          Blorple does not offer EmbeddingGemma 2 today, and we have not tested
          it. What it does have is document search for PDF, TXT, Markdown and
          CSV files on the phone, in three modes:
        </p>
        <ul>
          <li>
            <strong>Keyword.</strong> BM25 search. No embedding model to
            download. Good for names, part numbers and exact phrases.
          </li>
          <li>
            <strong>Semantic.</strong> Search by meaning, using Qwen3 Embedding
            0.6B or Nomic Embed Text v2 MoE.
          </li>
          <li>
            <strong>Hybrid.</strong> Both scores combined, which catches the
            Honda policy note and the exact policy number.
          </li>
        </ul>
        <p>
          Start with keyword search, since it costs nothing to set up. Add an
          embedding model the first time you search for something you know is
          in there and get no result. The setup is in our{' '}
          <Link href="/blog/local-rag-pdf-android">
            guide to chatting with a PDF offline on Android
          </Link>
          .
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
