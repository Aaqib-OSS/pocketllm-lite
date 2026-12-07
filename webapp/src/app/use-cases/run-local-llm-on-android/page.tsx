import type { Metadata } from 'next';
import { RunLocalLlmAndroidPage } from '@/features/site/views/landing-guides';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/use-cases/run-local-llm-on-android');

export default function Page() {
  return <RunLocalLlmAndroidPage />;
}
