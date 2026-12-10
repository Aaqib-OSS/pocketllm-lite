import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, KeyValueTable, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const MEDGEMMA_BLOG_URL =
  'https://blog.google/innovation-and-ai/technology/health/medgemma-2/';
const MEDGEMMA_EDGE_BLOG_URL =
  'https://developers.googleblog.com/bringing-health-ai-to-the-edge-with-medgemma-2/';
const MEDGEMMA_LITERT_DOCS_URL =
  'https://developers.google.com/edge/litert-lm/models/medgemma-2';
const MEDGEMMA_HF_URL =
  'https://huggingface.co/litert-community/medgemma-2-e4b-it-litert-lm';

const MEDGEMMA2_FAQ = [
  {
    question: 'Can MedGemma 2 run completely offline on Android?',
    answer:
      'Yes, after the initial download. MedGemma 2 E4B is packaged as a 4.69 GB .litertlm file for Google LiteRT-LM. Once you accept the terms on Hugging Face and download the file to your phone, inference runs locally without an internet connection.',
  },
  {
    question: 'How much RAM and storage does MedGemma 2 E4B need on Android?',
    answer:
      'The medgemma-2-e4b-it.litertlm download is 4.69 GB, and you should leave extra free storage for app data and runtime caches. The quantized 4/8-bit model uses about 4 to 5 GB of active RAM, and Google recommends 12 GB or more of total device RAM for full apps (or 8 GB or more of dedicated VRAM on discrete GPUs).',
  },
  {
    question: 'Is MedGemma 2 open source under Apache 2.0?',
    answer:
      'No. Although the weights are open to download, MedGemma 2 is governed by Google’s Health AI Developer Foundations (HAI-DEF) Terms of Use and Prohibited Use Policy, not Apache 2.0. You must accept those terms on Hugging Face before downloading the model.',
  },
  {
    question: 'Can MedGemma 2 diagnose symptoms or replace a doctor?',
    answer:
      'No. MedGemma 2 is not a doctor and not a medical device. Google states that its outputs are not intended to directly inform clinical diagnosis, patient management decisions or treatment recommendations. Always check health questions with a qualified professional, and call local emergency services in an emergency.',
  },
  {
    question: 'Does Blorple support MedGemma 2 yet?',
    answer:
      'We have not tested MedGemma 2 in Blorple yet, and it is on our list. Blorple already runs Google LiteRT-LM (.litertlm) models and lets you save a Hugging Face access token for gated downloads, so we plan to test medgemma-2-e4b-it.litertlm once we verify how it behaves on Android devices.',
  },
];

export function MedGemma2AndroidPost() {
  return (
    <BlogArticle
      path="/blog/medgemma-2-android"
      kicker="Models"
      muted="MedGemma 2 Android: "
      title="a health AI that never uploads your symptoms."
      breadcrumb="MedGemma 2 Android"
      lede="Google’s open-weight MedGemma 2 E4B brings a multimodal health model to phones through LiteRT-LM. Here is what a MedGemma 2 Android setup needs, how to try it offline, and where the safety lines sit."
      published="2026-12-10"
      schemaTitle="MedGemma 2 Android: a health AI that never uploads your symptoms"
      schemaDescription="Run MedGemma 2 E4B offline on Android with LiteRT-LM. Download size, RAM needs, HAI-DEF terms, Google AI Edge Gallery setup, safe uses, limits and Blorple status."
      relatedPaths={[
        '/blog/run-gemma-4-on-android-offline',
        '/blog/strict-offline-is-not-airplane-mode',
        '/blog/best-local-llm-8gb-android',
        '/blog/cpu-gpu-npu-tpu-mobile-ai',
      ]}
      sources={[
        {
          label: 'Google Blog: MedGemma 2 announcement (1 Dec 2026)',
          href: MEDGEMMA_BLOG_URL,
        },
        {
          label:
            'Google Developers Blog: Bringing Health AI to the Edge with MedGemma 2 (8 Dec 2026)',
          href: MEDGEMMA_EDGE_BLOG_URL,
        },
        {
          label: 'Google AI Edge: MedGemma 2 LiteRT-LM documentation',
          href: MEDGEMMA_LITERT_DOCS_URL,
        },
        {
          label: 'Hugging Face: medgemma-2-e4b-it-litert-lm model card',
          href: MEDGEMMA_HF_URL,
        },
      ]}
      ctaTitle="Keep private chats on your phone."
      ctaBody="Blorple runs GGUF and LiteRT-LM models on Android with Strict Offline mode, no account and an MIT licence."
    >
      <JsonLd data={faqPage(MEDGEMMA2_FAQ)} />

      <Prose>
        <p>
          Yes, you can run a <strong>MedGemma 2 Android</strong> setup
          completely offline today. Google released a phone-sized variant called
          MedGemma 2 E4B as a 4.69 GB <code>.litertlm</code> bundle for
          LiteRT-LM. It accepts text, images and audio locally, uses about 4 to
          5 GB of active RAM, and Google&apos;s own demo runs in the AI Edge
          Gallery app. The file is gated: you accept the Health AI Developer
          Foundations terms on Hugging Face before downloading it.
          Because it runs on the phone, your symptom notes, photos and voice
          clips do not need to be uploaded to a cloud server. Even so, MedGemma
          2 is not a doctor and not a medical device, and it should never
          replace a qualified healthcare professional.
        </p>

        <h2>What MedGemma 2 is</h2>
        <p>
          Google announced MedGemma 2 in early December 2026, publishing its{' '}
          <a
            href={MEDGEMMA_BLOG_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            main announcement on 1 December
          </a>{' '}
          and an{' '}
          <a
            href={MEDGEMMA_EDGE_BLOG_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            edge deployment post on 8 December
          </a>
          . The family is built on Gemma 4 and focuses on health and medical
          tasks rather than general consumer chat. MedGemma 2 E4B is the variant
          Google packaged for local devices.
        </p>
        <p>
          On phones, desktops and web browsers, MedGemma 2 E4B runs through
          Google&apos;s{' '}
          <a
            href={MEDGEMMA_LITERT_DOCS_URL}
            target="_blank"
            rel="noopener noreferrer"
          >
            LiteRT-LM runtime
          </a>
          . Instead of juggling separate weight files, tokenizers and vision
          projectors, LiteRT-LM packages the model into one{' '}
          <code>.litertlm</code> file. That single file takes text, images and
          audio as input, produces text output, and supports native medical tool
          calling when thinking mode is enabled.
        </p>
        <p>
          All capability and performance claims published so far come from
          Google&apos;s own documentation and blog posts. Independent testing on
          consumer Android phones is still early, so treat vendor-reported
          numbers as a starting point rather than a guarantee for your exact
          handset.
        </p>

        <h2>Why run a health AI on your phone</h2>
        <p>
          People type things into health searches that they would never post
          publicly: ongoing symptoms, prescription lists, blood test values,
          skin photos and notes from a clinic visit. When you send that
          information to a hosted chatbot, it leaves your phone and passes
          through third-party servers, account histories and retention policies
          you cannot inspect directly.
        </p>
        <p>
          Running a health model locally changes that boundary. After you
          download the <code>medgemma-2-e4b-it.litertlm</code> file, inference
          happens inside your phone&apos;s memory. Prompts, attached photos and
          short voice recordings stay on the device instead of travelling over a
          network connection.
        </p>
        <p>
          Local execution also solves a practical connectivity problem. Hospital
          waiting rooms, rural areas, flights and basements often have poor or
          non-existent signal. An on-device model keeps working when the network
          drops, which is the point of Google&apos;s edge release.
        </p>

        <h2>MedGemma 2 Android requirements and model specs</h2>
        <p>
          MedGemma 2 E4B uses mixed-precision 4/8-bit quantization to bring
          active memory usage down to roughly 4 to 5 GB. That is small enough to
          fit on modern flagship Android phones, though it is heavier than tiny
          1B or 2B text models. The table below summarizes the figures listed in
          Google&apos;s LiteRT-LM documentation and Hugging Face model card.
        </p>
      </Prose>

      <KeyValueTable
        headers={['Specification', 'MedGemma 2 E4B (LiteRT-LM)']}
        rows={[
          {
            label: 'Base architecture',
            value: 'Built on Gemma 4',
          },
          {
            label: 'Repository and file',
            value: (
              <>
                <code>medgemma-2-e4b-it.litertlm</code> in{' '}
                <code>litert-community/medgemma-2-e4b-it-litert-lm</code>
              </>
            ),
          },
          {
            label: 'Download size',
            value: '4.69 GB',
          },
          {
            label: 'Active RAM',
            value: 'About 4 to 5 GB (4/8-bit quantized)',
          },
          {
            label: 'Recommended hardware',
            value:
              '12 GB+ total device RAM for full apps, or 8 GB+ dedicated VRAM on discrete GPUs (Google recommendation)',
          },
          {
            label: 'Inputs',
            value:
              'Text; images (280, 560 and up to 1,120 vision soft tokens); audio (16 kHz mono PCM)',
          },
          {
            label: 'Output',
            value: 'Text',
          },
          {
            label: 'Context window',
            value:
              '8,192 tokens recommended; configurable up to 32,768 on LiteRT-LM; 128K architectural max',
          },
          {
            label: 'Tool calling',
            value: 'Native medical tool calling (requires thinking mode enabled)',
          },
          {
            label: 'Licence and access',
            value:
              'Health AI Developer Foundations (HAI-DEF) Terms of Use and Prohibited Use Policy (not Apache 2.0); gated on Hugging Face',
          },
        ]}
      />

      <Prose>
        <p>
          Pay close attention to the gap between active RAM and total device
          RAM. Android itself, the system UI, background services and the host
          app all consume memory before a model loads. On an 8 GB phone, a 4 to
          5 GB model leaves very little margin and risks out-of-memory kills.
          That is why Google recommends 12 GB or more of total RAM for full
          on-device apps. If your phone has 8 GB of RAM, a smaller model is
          usually a safer daily fit; see our{' '}
          <Link href="/blog/best-local-llm-8gb-android">
            guide to local LLMs on 8 GB Android phones
          </Link>{' '}
          for sizing trade-offs.
        </p>

        <h2>How to try MedGemma 2 on Android</h2>
        <p>
          Because the weights are gated under HAI-DEF terms rather than a
          standard open-source licence, getting the file takes one extra step
          compared with ungated models.
        </p>
        <ol>
          <li>
            <strong>Accept the HAI-DEF terms on Hugging Face.</strong> Sign in
            to Hugging Face, open the{' '}
            <a
              href={MEDGEMMA_HF_URL}
              target="_blank"
              rel="noopener noreferrer"
            >
              medgemma-2-e4b-it-litert-lm repository
            </a>
            , and review the Health AI Developer Foundations Terms of Use and
            Prohibited Use Policy. You must accept those terms before the file
            will download.
          </li>
          <li>
            <strong>Install a LiteRT-LM app.</strong> Google&apos;s official
            demo runs in the Google AI Edge Gallery app on Android and iOS. That
            is currently the most direct way to try the model on a phone.
          </li>
          <li>
            <strong>Download the 4.69 GB bundle over Wi-Fi.</strong> Fetch{' '}
            <code>medgemma-2-e4b-it.litertlm</code> while connected to Wi-Fi and
            ensure you have several extra gigabytes of free storage for app
            caches.
          </li>
          <li>
            <strong>Keep settings practical for mobile.</strong> Stay near the
            recommended 8,192-token context window at first. If you are testing
            native medical tool calling, turn thinking mode on, because Google
            notes that tool calling depends on it.
          </li>
          <li>
            <strong>Test offline.</strong> Once the model loads, switch on
            airplane mode or disable Wi-Fi and mobile data to confirm it answers
            locally without network access.
          </li>
        </ol>

        <h2>What it is good for, and what it is not for</h2>
        <p>
          For an individual user, an offline health language model works best as
          a private reading and preparation aid rather than a source of medical
          answers. Practical uses include translating unfamiliar terms on a lab
          report into plain language, organizing a timeline of your own notes
          before an appointment, drafting focused questions to bring to a
          clinician, and summarizing personal voice notes recorded as 16 kHz
          mono PCM audio. Developers working under HAI-DEF terms can also use
          the E4B model to prototype offline health documentation or structured
          tool workflows.
        </p>
        <p>
          The limits on medical safety are strict and deserve plain wording.
          MedGemma 2 is not a doctor and not a medical device. Google explicitly
          states that MedGemma 2 outputs are not intended to directly inform
          clinical diagnosis, patient management decisions or treatment
          recommendations. Even a domain-trained model can hallucinate facts,
          misread an image, overlook drug interactions, or miss serious warning
          signs because it does not know your medical history or examine you in
          person.
        </p>
        <p>
          Do not use MedGemma 2 to diagnose new or worsening symptoms, adjust
          medication doses, interpret urgent imaging on your own, or decide
          whether it is safe to wait before seeing a clinician. Always check
          health questions, test results and treatment options with a qualified
          healthcare professional. If you or someone near you may be having a
          medical emergency, close the app and call your local emergency
          services immediately.
        </p>

        <h2>Practical limits on mobile hardware</h2>
        <p>
          Beyond clinical safety, running a 4.69 GB multimodal model on a phone
          comes with real engineering constraints:
        </p>
        <ul>
          <li>
            <strong>Memory pressure on midrange phones.</strong> Active usage of
            4 to 5 GB means phones with 6 GB or 8 GB of RAM can struggle to keep
            the session alive, especially if you switch apps or attach images.
          </li>
          <li>
            <strong>Context and image token costs.</strong> While LiteRT-LM
            allows context configuration up to 32,768 tokens (and the
            architecture supports up to 128K), longer histories grow the KV
            cache quickly. Higher image token budgets, up to 1,120 vision soft
            tokens per image, also take more memory and prefill time than the
            280-token tier.
          </li>
          <li>
            <strong>Thinking mode latency.</strong> Native medical tool calling
            requires thinking mode to be turned on. Extra reasoning tokens add
            noticeable wait time on phone processors and increase battery drain.
          </li>
          <li>
            <strong>Licensing constraints.</strong> Because the weights sit
            under the HAI-DEF Terms of Use and Prohibited Use Policy rather than
            Apache 2.0, anyone building or shipping software with them must
            comply with Google&apos;s health AI terms and prohibited-use rules.
          </li>
          <li>
            <strong>Unverified real-world speeds.</strong> We are not quoting
            tokens-per-second figures or benchmark percentages here because
            Google&apos;s published performance results are vendor-reported and
            we have not yet measured MedGemma 2 on our own Android test devices.
          </li>
        </ul>

        <h2>Where Blorple fits</h2>
        <p>
          To be completely clear: we have not tested MedGemma 2 in Blorple yet,
          and we are not claiming it works out of the box in Blorple today.
          Testing <code>medgemma-2-e4b-it.litertlm</code> on Android is on our
          list.
        </p>
        <p>
          The underlying building blocks are already part of the app. Blorple is
          a free, MIT-licensed Android app with no account. It runs GGUF models
          on-device with <code>llama.cpp</code> and runs Google LiteRT-LM (<code>.litertlm</code>)
          models, such as the Gemma 4 setup covered in
          our{' '}
          <Link href="/blog/run-gemma-4-on-android-offline">
            Gemma 4 offline on Android guide
          </Link>
          . For GGUF vision models, Blorple supports pairing a GGUF file with
          its <code>mmproj</code> vision projector, and its starter catalog
          includes SmolVLM 500M.
        </p>
        <p>
          Because MedGemma 2 is gated on Hugging Face, Blorple&apos;s Model
          Store browses Hugging Face, and you can save a personal Hugging Face
          access token for gated repositories. Once a local model
          is on the device, Blorple offers Strict Offline mode to keep traffic
          inside the app from leaving the phone, plus optional connections to
          Ollama or any OpenAI-compatible server and support for MCP connectors
          when you choose to work online. You can inspect the app and download
          builds from the <Link href="/download">download page</Link>.
        </p>

        <h2>Frequently asked questions</h2>
      </Prose>

      <FaqList
        items={MEDGEMMA2_FAQ.map((item) => ({
          question: item.question,
          answer: <p>{item.answer}</p>,
        }))}
      />
    </BlogArticle>
  );
}
