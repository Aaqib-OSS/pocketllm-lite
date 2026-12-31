import type { Metadata } from 'next';
import { LmPlaygroundVsLocalMindPost } from '@/features/site/views/blog-lm-playground-vs-localmind-vs-blorple';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/lm-playground-vs-localmind-vs-blorple');

export default function Page() {
  return <LmPlaygroundVsLocalMindPost />;
}
