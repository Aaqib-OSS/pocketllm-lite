import type { Metadata } from 'next';
import { MiniCpm52bAndroidPost } from '@/features/site/views/blog-minicpm5-2b-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/minicpm5-2b-android');

export default function Page() {
  return <MiniCpm52bAndroidPost />;
}
