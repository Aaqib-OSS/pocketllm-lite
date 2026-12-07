import type { Metadata } from 'next';
import { LocalChatGptAlternativePage } from '@/features/site/views/landing-guides';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/compare/local-chatgpt-alternative-android');

export default function Page() {
  return <LocalChatGptAlternativePage />;
}
