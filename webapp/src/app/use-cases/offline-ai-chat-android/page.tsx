import type { Metadata } from 'next';
import { OfflineAiChatAndroidPage } from '@/features/site/views/landing-guides';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/use-cases/offline-ai-chat-android');

export default function Page() {
  return <OfflineAiChatAndroidPage />;
}
