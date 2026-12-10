import type { Metadata } from 'next';
import { MedGemma2AndroidPost } from '@/features/site/views/blog-medgemma-2-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/medgemma-2-android');

export default function Page() {
  return <MedGemma2AndroidPost />;
}
