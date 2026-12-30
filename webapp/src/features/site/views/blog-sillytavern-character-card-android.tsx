import Link from 'next/link';
import { BlogArticle } from './blog';
import { FaqList, Prose } from '../page-parts';
import { JsonLd, faqPage } from '../structured-data';
import { GITHUB_REPO } from '../config';

const SPEC_URL = 'https://github.com/malfoyslastname/character-card-spec-v2';
const DOC_URL = `${GITHUB_REPO}/blob/main/docs/CHARACTER_CARDS.md`;

const FAQ = [
  {
    question: 'Can I use SillyTavern character cards on Android without Termux?',
    answer:
      'Yes. An app that reads the card format can import the PNG or JSON file directly. Blorple imports version 1 and 2 cards and can run the chat with a model on the phone.',
  },
  {
    question: 'Why does my character card PNG fail to import?',
    answer:
      'The character data lives inside the PNG file. A screenshot or a compressed copy, such as one sent through many chat apps, keeps the picture and drops the data. Get the original file.',
  },
  {
    question: 'Does the card picture become the avatar in Blorple?',
    answer: 'No. The persona gets a new pixel avatar. The picture in the card is not used.',
  },
  {
    question: 'Are lorebooks inside the card imported?',
    answer:
      'Yes. A card’s character_book becomes a lorebook linked to the persona.',
  },
  {
    question: 'Do alternate greetings work?',
    answer:
      'No. Blorple uses first_mes as the greeting. Alternate greetings, example messages and post-history instructions are not used.',
  },
];

function External({ href, children }: { href: string; children: string }) {
  return (
    <a href={href} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

export function CharacterCardAndroidPost() {
  return (
    <BlogArticle
      path="/blog/sillytavern-character-card-android"
      kicker="Guides"
      muted="SillyTavern character cards on Android: "
      title="import the PNG, no server needed."
      breadcrumb="SillyTavern character cards on Android"
      lede="A SillyTavern character card is a PNG or JSON file that describes a character. You can import it into an Android app and chat offline. Here is what carries over, what does not, and why imports fail."
      published="2026-12-28"
      schemaTitle="Use SillyTavern Character Cards on Android Without Termux"
      schemaDescription="Import a SillyTavern character card PNG or JSON on Android and chat offline. Which fields carry over, why import fails, and how to fit long cards on small models."
      relatedPaths={[
        '/blog/sillytavern-lorebook-android',
        '/blog/best-local-llm-8gb-android',
        '/blog/run-gemma-4-on-android-offline',
        '/blog/local-llm-crashes-loading-model-android',
      ]}
      sources={[
        { label: 'Character Card V2 specification', href: SPEC_URL },
        { label: 'Blorple character card import', href: DOC_URL },
      ]}
      ctaTitle="Bring your character with you."
      ctaBody="Blorple is a free, MIT-licensed Android app with no account. It imports SillyTavern cards and lorebooks and can run them on a model on your phone."
    >
      <JsonLd data={faqPage(FAQ)} />

      <Prose>
        <p>
          You have a SillyTavern character card and an Android phone, and you do
          not want to run a server to use it. You do not have to. The card is one
          file, and an app that understands the format can read it directly.
        </p>

        <h2>What is inside a character card?</h2>
        <p>
          A card is a small set of text fields. It is stored either as a JSON
          file or hidden inside an ordinary PNG picture, which is why a card
          looks like a portrait. The{' '}
          <External href={SPEC_URL}>Character Card V2 specification</External>{' '}
          builds on the first version. V1 has the name, description, personality,
          scenario, first message and example messages. V2 adds, among others, a
          system prompt, post-history instructions, alternate greetings, tags,
          the creator&apos;s name and an optional character book.
        </p>

        <h2>How do you import a character card on Android?</h2>
        <ol>
          <li>Save the original card file to your phone.</li>
          <li>
            Open a chat in Blorple and tap the <strong>+</strong> button.
          </li>
          <li>
            Choose <strong>Persona</strong>, then <strong>Manage</strong>.
          </li>
          <li>Tap the import button and pick the PNG or JSON file.</li>
          <li>Read the preview, then confirm.</li>
        </ol>
        <p>
          The character appears as a persona. New chats with it open with its
          greeting, and you can edit its name, instructions and greeting
          afterwards. The import is in Blorple 1.0.69.
        </p>

        <h2>Which fields carry over?</h2>
      </Prose>

      <div className="table-wrap">
        <table className="data-table">
          <caption className="visually-hidden">
            How character card fields are used in Blorple.
          </caption>
          <thead>
            <tr>
              <th scope="col">Card field</th>
              <th scope="col">What Blorple does with it</th>
            </tr>
          </thead>
          <tbody>
            <tr>
              <th scope="row">name</th>
              <td>Persona name, up to 60 characters</td>
            </tr>
            <tr>
              <th scope="row">system_prompt</th>
              <td>Start of the instructions. Without one: &quot;You are (name).&quot;</td>
            </tr>
            <tr>
              <th scope="row">description, personality, scenario</th>
              <td>Added to the instructions, 16,000 characters in all</td>
            </tr>
            <tr>
              <th scope="row">first_mes</th>
              <td>Greeting for every new chat, up to 4,000 characters</td>
            </tr>
            <tr>
              <th scope="row">character_book</th>
              <td>A lorebook linked to the persona</td>
            </tr>
            <tr>
              <th scope="row">creator, tags</th>
              <td>Shown in the import preview only</td>
            </tr>
            <tr>
              <th scope="row">{'{{char}}, {{user}}'}</th>
              <td>Filled in at import time</td>
            </tr>
            <tr>
              <th scope="row">mes_example, alternate_greetings, post_history_instructions, picture</th>
              <td>Not used</td>
            </tr>
          </tbody>
        </table>
      </div>

      <Prose>
        <p>
          The last row matters. If your character&apos;s voice depends on example
          messages, copy two or three short examples into the persona&apos;s
          instructions after import. If a card relies on post-history
          instructions, move the important line there too.
        </p>
        <p>
          One more detail: {'{{user}}'} is filled in when you import. If you
          change the name you go by later, edit the persona or import the card
          again.
        </p>

        <h2>Why does the import fail?</h2>
        <p>
          Blorple tells you which of these it was.
        </p>
        <ul>
          <li>
            <strong>The PNG has no character data.</strong> A screenshot or a
            compressed copy keeps the picture and loses the text inside. Download
            the original file.
          </li>
          <li>
            <strong>The file is larger than 8 MB.</strong> Ask for the JSON
            version, or use a smaller picture.
          </li>
          <li>
            <strong>It is not a card.</strong> A plain picture or an unrelated
            JSON file is turned down.
          </li>
          <li>
            <strong>The card has no name.</strong> Add one to the JSON and try
            again.
          </li>
        </ul>

        <h2>How do long cards behave on a small model?</h2>
        <p>
          The instructions go to the model on every turn. A long description
          takes room that the conversation could have used, and a phone model
          usually runs with a short context. Before a long roleplay, do this:
        </p>
        <ol>
          <li>Cut repeated traits. Saying &quot;kind&quot; four ways costs four times.</li>
          <li>Move facts about places and people into a lorebook.</li>
          <li>Keep the greeting short, because it stays in the history.</li>
          <li>Ask the character one test question and see if it stays in voice.</li>
        </ol>
        <p>
          A lorebook adds a fact only when its keyword comes up, so it costs
          nothing on other turns. How to write entries for small models is in the{' '}
          <Link href="/blog/sillytavern-lorebook-android">lorebook guide</Link>.
        </p>

        <h2>Which model should play the character?</h2>
        <p>
          Start with the largest chat model your phone holds comfortably, because
          staying in character over many turns is harder than answering one
          question. The{' '}
          <Link href="/blog/best-local-llm-8gb-android">8 GB model list</Link> and
          the <Link href="/blog/run-gemma-4-on-android-offline">Gemma 4 guide</Link>{' '}
          are good starting points. Blorple can also connect to a model running
          on your computer if the phone is not enough. In that case your messages
          go to that computer instead of staying on the phone.
        </p>

        <h2>Where do your chats go?</h2>
        <p>
          With a model on the phone, the card, the persona and the messages stay
          on the phone. There is no account to create. If you choose an online
          provider or a remote server, the instructions from the card are sent
          there with each message, so check what a card contains before you use
          one you did not write. The full import rules are in{' '}
          <External href={DOC_URL}>the documentation</External>.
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
