import type { Metadata } from 'next';
import { PocketLlmVsBlorplePost } from '@/features/site/views/blog-pocket-llm-vs-blorple';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/pocket-llm-vs-blorple');

export default function Page() {
  return <PocketLlmVsBlorplePost />;
}
