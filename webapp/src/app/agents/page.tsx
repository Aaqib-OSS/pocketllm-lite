import type { Metadata } from 'next';
import { AgentsPage } from '@/features/site/views/agents';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/agents');

export default function Page() {
  return <AgentsPage />;
}
