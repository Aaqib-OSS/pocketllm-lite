import type { Metadata } from 'next';
import { StopCodingAgentRmPost } from '@/features/site/views/blog-stop-coding-agent-rm-rf';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/stop-coding-agent-rm-rf');

export default function Page() {
  return <StopCodingAgentRmPost />;
}
