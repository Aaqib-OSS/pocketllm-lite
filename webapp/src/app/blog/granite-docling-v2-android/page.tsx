import type { Metadata } from 'next';
import { GraniteDoclingV2Post } from '@/features/site/views/blog-granite-docling-v2-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/granite-docling-v2-android');

export default function Page() {
  return <GraniteDoclingV2Post />;
}
