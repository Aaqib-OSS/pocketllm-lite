import type { Metadata } from 'next';
import { McpServerOnAndroidPost } from '@/features/site/views/blog-mcp-server-on-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/mcp-server-on-android');

export default function Page() {
  return <McpServerOnAndroidPost />;
}
