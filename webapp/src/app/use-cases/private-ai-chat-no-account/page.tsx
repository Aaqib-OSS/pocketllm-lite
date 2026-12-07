import type { Metadata } from 'next';
import { PrivateAiNoAccountPage } from '@/features/site/views/landing-guides';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/use-cases/private-ai-chat-no-account');

export default function Page() {
  return <PrivateAiNoAccountPage />;
}
