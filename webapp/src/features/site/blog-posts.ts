/** Blog taxonomy: one entry per post. Titles and dates live in routes.ts. */

export const BLOG_CATEGORIES = [
  { id: 'guides', label: 'Guides' },
  { id: 'privacy', label: 'Privacy & security' },
  { id: 'benchmarks', label: 'Benchmarks' },
  { id: 'engineering', label: 'Engineering' },
  { id: 'news', label: 'News' },
] as const;

export const BLOG_TOPICS = [
  { id: 'models', label: 'Models' },
  { id: 'offline', label: 'Offline' },
  { id: 'servers', label: 'PC & servers' },
  { id: 'voice', label: 'Voice & translation' },
  { id: 'code', label: 'Code & Termux' },
  { id: 'verification', label: 'Verification' },
] as const;

export type BlogCategory = (typeof BLOG_CATEGORIES)[number]['id'];
export type BlogTopic = (typeof BLOG_TOPICS)[number]['id'];

export type BlogPostMeta = {
  category: BlogCategory;
  topics: BlogTopic[];
  minutes: number;
};

const post = (
  category: BlogCategory,
  minutes: number,
  ...topics: BlogTopic[]
): BlogPostMeta => ({ category, minutes, topics });

export const BLOG_POSTS: Record<string, BlogPostMeta> = {
  '/blog/granite-docling-v2-android': post('guides', 6, 'models', 'offline'),
  '/blog/pocket-llm-vs-blorple': post('guides', 5, 'offline'),
  '/blog/lm-playground-vs-localmind-vs-blorple': post('guides', 6, 'offline', 'models'),
  '/blog/minicpm5-2b-android': post('guides', 5, 'models'),
  '/blog/local-llm-gibberish-android': post('guides', 5, 'models', 'verification'),
  '/blog/sillytavern-character-card-android': post('guides', 5, 'offline', 'models'),
  '/blog/blorple-1-0-69': post('news', 4, 'servers', 'voice'),
  '/blog/transcribe-audio-offline-android': post('guides', 6, 'voice', 'offline'),
  '/blog/sillytavern-lorebook-android': post('guides', 6, 'offline', 'models'),
  '/blog/chat-with-pc-models-from-phone': post('guides', 5, 'servers', 'offline'),
  '/blog/npx-mcp-server-android': post('guides', 5, 'code', 'servers'),
  '/blog/better-rag-answers-android': post('guides', 5, 'offline', 'verification'),
  '/blog/backup-ai-chats-android-supabase': post('privacy', 4, 'servers', 'offline'),
  '/blog/check-claude-code-codex-usage-limits-android': post('news', 3, 'code'),
  '/blog/blorple-1-0-68': post('news', 4, 'code', 'offline'),
  '/blog/offline-speech-to-text-android': post('guides', 5, 'voice', 'offline'),
  '/blog/ollama-for-android': post('guides', 5, 'servers', 'code'),
  '/blog/llama-cpp-android-app': post('guides', 5, 'models', 'code'),
  '/blog/ollama-tailscale-android': post('guides', 5, 'servers', 'offline'),
  '/blog/how-much-storage-local-llm-android': post('guides', 5, 'models', 'offline'),
  '/blog/local-llm-crashes-loading-model-android': post('guides', 6, 'models'),
  '/blog/local-ai-4gb-ram-phone': post('guides', 5, 'models', 'offline'),
  '/blog/kv-cache-quantization-llama-cpp-android': post('guides', 5, 'models'),
  '/blog/skill-md-local-ai-android': post('guides', 5, 'code'),
  '/blog/qwen4-android': post('guides', 6, 'models', 'servers'),
  '/blog/embeddinggemma-2-android': post('guides', 7, 'models', 'offline'),
  '/blog/litertlm-vs-gguf': post('guides', 7, 'models'),
  '/blog/deepseek-v4-1-flash-android': post('guides', 8, 'models', 'offline'),
  '/blog/gemini-decision-2-vs-on-device': post('engineering', 8, 'models', 'offline'),
  '/blog/stop-coding-agent-rm-rf': post('guides', 8, 'code'),
  '/blog/claude-code-on-android': post('guides', 8, 'code'),
  '/blog/mcp-server-on-android': post('guides', 8, 'servers'),
  '/blog/sign-in-with-chatgpt-android': post('guides', 7, 'models', 'verification'),
  '/blog/best-offline-ai-chat-apps-android': post('guides', 8, 'models', 'offline'),
  '/blog/mobile-coding-agents-setup': post('guides', 9, 'code', 'models'),
  '/blog/cpu-gpu-npu-tpu-mobile-ai': post('engineering', 10, 'models', 'offline'),
  '/blog/cloud-coding-agents-on-android': post('engineering', 7, 'code', 'models', 'verification'),
  '/blog/run-gguf-models-on-android': post('guides', 6, 'models'),
  '/blog/best-local-llm-8gb-android': post('guides', 6, 'models'),
  '/blog/use-pc-ollama-lm-studio-from-android': post('guides', 6, 'servers'),
  '/blog/whisper-offline-voice-android': post('guides', 5, 'voice', 'offline'),
  '/blog/run-gemma-4-on-android-offline': post('guides', 4, 'models', 'offline'),
  '/blog/ai-coding-agent-on-android-termux': post('guides', 5, 'code'),
  '/blog/offline-translator-android': post('guides', 4, 'voice', 'offline'),
  '/blog/pocketllm-lite-is-now-blorple': post('news', 4),
  '/blog/ollama-on-android-termux': post('guides', 5, 'servers', 'code'),
  '/blog/airplane-mode-ai-android-2026': post('privacy', 5, 'offline'),
  '/blog/gguf-vs-cactus-bundles': post('engineering', 5, 'models'),
  '/blog/local-rag-pdf-android': post('guides', 5, 'offline'),
  '/blog/local-openai-api-android': post('guides', 6, 'servers'),
  '/blog/building-flutter-on-device-llm-app': post('engineering', 6, 'models'),
  '/blog/how-we-benchmark-on-real-phones': post('benchmarks', 5, 'models', 'verification'),
  '/blog/audit-network-traffic-netguard': post('privacy', 5, 'verification', 'offline'),
  '/blog/no-analytics-policy': post('privacy', 6, 'verification'),
  '/blog/pixel-10-llama-cpp-benchmark': post('benchmarks', 6, 'models'),
  '/blog/debug-signed-apks': post('privacy', 5, 'verification'),
  '/blog/strict-offline-is-not-airplane-mode': post('privacy', 6, 'offline', 'verification'),
  '/blog/millie-2-177b-iphone-local-llm': post('news', 7, 'models', 'servers'),
  '/blog/minicpm-v-4-7-android': post('guides', 8, 'models', 'offline'),
  '/blog/medgemma-2-android': post('guides', 8, 'models', 'offline'),
  '/blog/on-device-decision-model': post('engineering', 8, 'models'),
};
