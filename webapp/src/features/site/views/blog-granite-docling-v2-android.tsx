import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';

const CARD_500M = 'https://huggingface.co/ibm-granite/granite-docling-v2-500m';
const CARD_2B = 'https://huggingface.co/ibm-granite/granite-docling-v2-2b';
const PHONE_500M =
  'https://huggingface.co/mlboydaisuke/granite-docling-v2-500m-LiteRT-LM';
const PHONE_258M =
  'https://huggingface.co/litert-community/granite-docling-258M';
const TABLE_READER =
  'https://github.com/john-rocky/LiteRT-Models/tree/main/docling-table';
const DOCLING_CORE = 'https://github.com/docling-project/docling-core';

const FAQ = [
  {
    question: 'Can Granite Docling V2 run on an Android phone?',
    answer:
      'Yes, in a converted form. A community LiteRT-LM file of the 500M model (988 MB) was checked by its author on a Pixel 8a and a Pixel 11 Pro. It reads one small page image at a time and does not include the mode for dense pages.',
  },
  {
    question: 'Does Granite Docling V2 open PDF files?',
    answer:
      'No. The model reads page images. An app or script has to turn each PDF page into a picture first, send the pages one by one, and join the results.',
  },
  {
    question: 'Is there a GGUF of Granite Docling V2?',
    answer:
      'We found no official GGUF of V2 from IBM on 31 December 2026. IBM has one for the older Granite Docling 258M. Check who made any V2 GGUF, and test it on a page you know.',
  },
  {
    question: 'Can it read handwriting?',
    answer:
      'IBM says V2 reads handwritten notes and forms far better than the 258M model, but that printed text is still more accurate. Check names, dates and amounts yourself.',
  },
  {
    question: 'Does Blorple use Granite Docling V2?',
    answer:
      'No, and we have not tested it in Blorple. Blorple reads scanned PDFs with Google ML Kit text recognition on the phone, up to 60 scanned pages per file, in the Latin alphabet.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function GraniteDoclingV2Post() {
  return (
    <BlogArticle
      path="/blog/granite-docling-v2-android"
      kicker="Models"
      muted="Granite Docling V2 on Android: "
      title="a scanned PDF, read offline, one page at a time."
      breadcrumb="Granite Docling V2 on Android"
      lede="Granite Docling V2 turns a picture of a page into text with its tables and headings intact. A 988 MB build of it runs on a phone. It is worth it for tables. For a plain scan you want to search, ordinary text recognition is quicker to set up."
      published="2026-12-31"
      schemaTitle="Granite Docling V2 on Android: Read a Scanned PDF Offline"
      schemaDescription="What Granite Docling V2 does with a scanned PDF, which files run on an Android phone, their limits, and when plain on-device OCR is the better choice."
      relatedPaths={[
        '/blog/local-rag-pdf-android',
        '/blog/better-rag-answers-android',
        '/blog/minicpm-v-4-7-android',
        '/blog/litertlm-vs-gguf',
      ]}
      sources={[
        { label: 'IBM: Granite Docling V2 500M model card', href: CARD_500M },
        { label: 'IBM: Granite Docling V2 2B model card', href: CARD_2B },
        { label: 'LiteRT-LM build of the 500M model (community)', href: PHONE_500M },
        { label: 'LiteRT-LM build of the older 258M model', href: PHONE_258M },
        { label: 'Table Reader sample app', href: TABLE_READER },
        { label: 'docling-core', href: DOCLING_CORE },
      ]}
      ctaTitle="Ask a scanned PDF a question today."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. It reads typed and scanned PDF pages on the phone and shows the passage behind each answer."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          Granite Docling V2 is IBM&apos;s new model for reading documents, and
          it is small enough to interest anyone with a scanned PDF and no wish to
          upload it. There are two sizes, 500M and 2B, both under Apache 2.0. The
          short answer for Android: the 500M model runs, with real limits, and
          only through a community conversion so far.
        </p>
        <p>
          We have not run it ourselves. The numbers below come from the model
          cards, and we say whose they are.
        </p>

        <h2>What does Granite Docling V2 do that OCR does not?</h2>
        <p>
          It keeps the structure. Ordinary OCR gives you the words on a page. The{' '}
          <External href={CARD_500M}>500M model card</External> describes output
          that also marks headings, lists, tables with merged cells, formulas,
          captions and reading order. IBM calls the format DocLang, and{' '}
          <External href={DOCLING_CORE}>docling-core</External> converts it to
          Markdown, HTML or JSON.
        </p>
        <p>
          That matters most for tables. Plain OCR can read a price list correctly
          and still lose which price belongs to which row.
        </p>

        <h2>How accurate is it on scanned pages?</h2>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            IBM&apos;s accuracy figures for the Granite Docling models.
          </caption>
          <thead>
            <tr>
              <th scope="col">Model</th>
              <th scope="col">Original file</th>
              <th scope="col">Page content accuracy (IBM)</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Granite Docling V2 2B</th>
              <td>5.37 GB</td>
              <td>95.8%</td>
            </tr>
            <tr>
              <th scope="row">Granite Docling V2 500M</th>
              <td>1.15 GB</td>
              <td>94.0%</td>
            </tr>
            <tr>
              <th scope="row">Granite Docling 258M (older)</th>
              <td>Not compared here</td>
              <td>76.7%</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          IBM measured these over 20,502 pages from ten benchmarks. The score is
          one minus the edit distance, so 94.0% means about 6% of the characters
          would need changing, averaged over all pages. Your crumpled receipt is
          not the average page.
        </p>
        <p>
          The card also quotes 18.5 pages per second. That is on an NVIDIA H100
          server card, not a phone.
        </p>

        <h2>Which file runs on an Android phone?</h2>
        <p>
          Two LiteRT-LM files have been checked on phones by the people who
          published them.
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">Granite Docling files for phones.</caption>
          <thead>
            <tr>
              <th scope="col">File</th>
              <th scope="col">Size</th>
              <th scope="col">Checked on</th>
              <th scope="col">Main limit</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">
                <External href={PHONE_500M}>V2 500M, community build</External>
              </th>
              <td>988 MB</td>
              <td>Pixel 8a, Pixel 11 Pro</td>
              <td>One 512 × 512 image per page, no dense-page mode</td>
            </tr>
            <tr>
              <th scope="row">
                <External href={PHONE_258M}>Older 258M</External>
              </th>
              <td>338 MB</td>
              <td>Galaxy S26</td>
              <td>You must resize the page to 512 × 512 first</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          The V2 build did well on tables in the author&apos;s test on a Pixel 11
          Pro. A pay sheet with 52 cells came back with 51 right, and one name
          gained a letter. Smaller tables were fully right. Those were clean test
          pictures, not photos of paper.
        </p>
        <p>
          For time, the only phone figure we found belongs to the older 258M
          model: 35.4 seconds for one test page on a Galaxy S26. At that speed a
          20-page scan takes about 12 minutes.
        </p>

        <h2>Why is a full A4 page hard for the phone version?</h2>
        <p>
          Because of the picture size. The full model looks at a page in tiles
          and gives crowded pages more detail. The phone file sees one 512 × 512
          picture. Shrink an A4 page of small print that far and the letters
          blur before the model starts.
        </p>
        <p>Three habits help:</p>
        <ul>
          <li>Crop to the table or paragraph you need.</li>
          <li>Split a dense page into parts and read them one by one.</li>
          <li>
            Start a new conversation for each picture, as both cards advise. In
            LiteRT-LM before 0.20.0, later answers in a conversation could
            drift.
          </li>
        </ul>

        <h2>How can you try it on a phone?</h2>
        <p>
          For V2, the author has a sample Android app called{' '}
          <External href={TABLE_READER}>Table Reader</External>, which reads a
          picture of a table and copies the cells for a spreadsheet. The other
          route on the card uses a command-line tool over adb, so it suits
          developers.
        </p>
        <p>
          The older 258M file is easier. Its card gives steps for Google AI Edge
          Gallery: import the file, turn on image support, and send a 512 × 512
          page with the prompt &quot;Convert this page to docling.&quot; The
          Gallery hides the markup, so the table shows up as run-together text
          until you convert it.
        </p>

        <h2>When is ordinary OCR the better choice?</h2>
        <p>
          When you want to search a scan or ask it a question. Letters, contracts
          and book pages are mostly running text, and words in the right order
          are enough for that.
        </p>
        <p>
          This is how Blorple does it today. Add the PDF to Knowledge Base, and
          pages with no selectable text are read with Google ML Kit on the phone.
          Pages that were hard to read are marked, so you know what to check.
          Then you ask a question and open the passage behind the answer. The
          limits are 60 scanned pages per file and the Latin alphabet, and it
          does not rebuild tables.
        </p>
        <p>
          One detail for privacy: the text and pictures stay on the phone, but ML
          Kit sends Google diagnostic data such as device details. Blorple asks
          before it uses ML Kit. The full walk-through is in{' '}
          <Link href="/blog/local-rag-pdf-android">
            chat with a PDF offline on Android
          </Link>
          .
        </p>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">Which tool for which scan.</caption>
          <thead>
            <tr>
              <th scope="col">Your scan</th>
              <th scope="col">Use</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">Letter, contract or book chapter to search</th>
              <td>Ordinary on-device OCR</td>
            </tr>
            <tr>
              <th scope="row">One table you need in a spreadsheet</th>
              <td>Granite Docling V2 500M on the phone</td>
            </tr>
            <tr>
              <th scope="row">Many dense pages with tables and formulas</th>
              <td>The full V2 model on a computer with a GPU</td>
            </tr>
            <tr>
              <th scope="row">Handwritten form</th>
              <td>V2, then check every name and number</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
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
