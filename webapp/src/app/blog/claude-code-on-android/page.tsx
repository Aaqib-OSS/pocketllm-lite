import type { Metadata } from 'next';
import { ClaudeCodeOnAndroidPost } from '@/features/site/views/blog-claude-code-on-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/claude-code-on-android');

export default function Page() {
  return <ClaudeCodeOnAndroidPost />;
}
