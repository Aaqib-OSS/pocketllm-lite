import type { Metadata } from 'next';
import { LitertlmVsGgufPost } from '@/features/site/views/blog-litertlm-vs-gguf';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/litertlm-vs-gguf');

export default function Page() {
  return <LitertlmVsGgufPost />;
}
