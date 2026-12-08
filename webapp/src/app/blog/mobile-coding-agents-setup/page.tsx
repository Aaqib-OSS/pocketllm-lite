import type { Metadata } from 'next';
import { MobileCodingAgentsSetupPost } from '@/features/site/views/blog';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/mobile-coding-agents-setup');

export default function MobileCodingAgentsSetupPage() {
  return <MobileCodingAgentsSetupPost />;
}
