import type { Metadata } from 'next';
import { EmbeddingGemma2AndroidPost } from '@/features/site/views/blog-embeddinggemma-2-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/embeddinggemma-2-android');

export default function Page() {
  return <EmbeddingGemma2AndroidPost />;
}
