import type { Metadata } from 'next';
import { Qwen4AndroidPost } from '@/features/site/views/blog-qwen4-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/qwen4-android');

export default function Page() {
  return <Qwen4AndroidPost />;
}
