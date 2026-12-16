import type { Metadata } from 'next';
import { GeminiDecision2Post } from '@/features/site/views/blog-gemini-decision-2-vs-on-device';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/gemini-decision-2-vs-on-device');

export default function Page() {
  return <GeminiDecision2Post />;
}
