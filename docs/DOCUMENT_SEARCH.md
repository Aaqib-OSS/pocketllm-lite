# Document search options

Knowledge Base finds passages in your documents and gives the best ones to the model. Four options under **Search options** change how it looks. They are all off at first, because each one costs time.

When you add a file, the open chat uses it from then on. In a project, chats use that project's files. Any other new chat starts without Knowledge Base; switch it on under Reply settings. With an online model, the passages it finds are sent along with your question.

| Option | What it does | Turn it on when |
| --- | --- | --- |
| Query rewriting | The chat model turns your question into search words | You ask in long or vague sentences |
| Sample answer (HyDE) | The chat model writes a made-up answer, and Blorple searches for text like it | Your documents use other words than you do |
| Reranking | The chat model puts the passages in order | Many passages look alike, and the model has 1.7B parameters or more |
| Connections | An on-device chat model notes how things in your documents relate | The answer is spread over two documents |

The made-up answer is only used to search. It never reaches the reply. It is skipped for questions with a number, a quote or a code in them.

Each step has 15 seconds. If it takes longer or fails, Blorple uses the plain search result.

**Connections** reads your documents in the background. It only uses a model that is already in memory, so it starts after the first reply. It stops when the phone gets hot and goes on later.

## Where Blorple looks

**Search sources** has three choices: your documents, your memories, or both. Memories are the facts under Settings › Memories and the summaries of your long chats. A chat gets a summary when it starts to fill the context window. The source then names the chat. The open chat is left out, because the model already has its summary, and so are temporary chats. Delete a chat and its summary goes with it.

## What the options change

Measured on 2026-12-23 with real models on a computer, in keyword mode, over the documents in `test/fixtures/rag_eval`. The first number says how often the right passage is in the top 3. The second (MRR) is 1.00 when it always comes first.

**12 plain questions**, which use the words of the document:

| Model | Off | Query rewriting | Sample answer | Reranking |
| --- | --- | --- | --- | --- |
| Qwen3 0.6B | 12, 1.00 | 12, 1.00 | 12, 0.96 | 12, 1.00 |
| Gemma 3 1B | 12, 1.00 | 12, 1.00 | 12, 0.96 | 12, 1.00 |
| Qwen3 1.7B | 12, 1.00 | 12, 1.00 | 12, 1.00 | 12, 1.00 |
| Llama 3.2 3B | 12, 1.00 | 12, 1.00 | 12, 1.00 | 11, 0.69 |

**5 questions in other words** than the document:

| Model | Off | Query rewriting | Sample answer | Reranking |
| --- | --- | --- | --- | --- |
| Qwen3 0.6B | 3, 0.27 | 4, 0.33 | 5, 0.70 | 3, 0.60 |
| Gemma 3 1B | 3, 0.27 | 3, 0.23 | 5, 0.60 | 3, 0.27 |
| Qwen3 1.7B | 3, 0.27 | 3, 0.23 | 4, 0.80 | 3, 0.47 |
| Llama 3.2 3B | 3, 0.27 | 5, 0.50 | 4, 0.60 | 3, 0.60 |

**4 questions with a decoy**, a passage that repeats the question but does not answer it:

| Model | Off | Query rewriting | Sample answer | Reranking |
| --- | --- | --- | --- | --- |
| Qwen3 0.6B | 4, 0.50 | 4, 0.50 | 4, 0.58 | 4, 0.50 |
| Gemma 3 1B | 4, 0.50 | 4, 0.63 | 4, 0.88 | 4, 0.50 |
| Qwen3 1.7B | 4, 0.50 | 4, 0.50 | 4, 0.63 | 4, 0.88 |
| Llama 3.2 3B | 4, 0.50 | 4, 0.63 | 3, 0.75 | 4, 1.00 |

These are 21 questions, so read them as a direction. The sample answer helped every model with other wording. Reranking helped from 1.7B up, and a small model gains little from it. Because small models rank unreliably, Blorple weighs their order against the search order instead of trusting it alone.

Reranking also costs time, because the chat model reads the passages twice. On a Pixel 10 with Gemma 3 1B, one question about a 129 KB file took 72 seconds without it and 147 seconds with it, and the answer was the same.

## Run it yourself

With the native libraries of a desktop build:

```
MODEL_FILE=model.gguf \
  LLAMADART_NATIVE_LIB_DIR=build/native_assets/windows \
  flutter test tool/certify/rag_quality_test.dart
```
