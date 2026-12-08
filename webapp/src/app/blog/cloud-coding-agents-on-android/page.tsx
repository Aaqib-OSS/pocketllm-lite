import type { Metadata } from 'next';
import { CloudCodingAgentsPost } from '@/features/site/views/blog';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor(
  '/blog/cloud-coding-agents-on-android'
);

export default function Page() {
  return <CloudCodingAgentsPost />;
}
