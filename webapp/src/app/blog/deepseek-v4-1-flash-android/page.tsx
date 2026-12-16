import type { Metadata } from 'next';
import { DeepSeekV41FlashAndroidPost } from '@/features/site/views/blog-deepseek-v4-1-flash-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/deepseek-v4-1-flash-android');

export default function Page() {
  return <DeepSeekV41FlashAndroidPost />;
}
