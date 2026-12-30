import type { Metadata } from 'next';
import { LocalLlmGibberishPost } from '@/features/site/views/blog-local-llm-gibberish-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/local-llm-gibberish-android');

export default function Page() {
  return <LocalLlmGibberishPost />;
}
