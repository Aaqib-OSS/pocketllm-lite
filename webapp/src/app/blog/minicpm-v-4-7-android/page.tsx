import type { Metadata } from 'next';
import { MiniCpmV47AndroidPost } from '@/features/site/views/blog-minicpm-v-4-7-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/minicpm-v-4-7-android');

export default function Page() {
  return <MiniCpmV47AndroidPost />;
}
