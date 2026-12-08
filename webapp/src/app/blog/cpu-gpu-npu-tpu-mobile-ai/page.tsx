import type { Metadata } from 'next';
import { MobileAiHardwarePost } from '@/features/site/views/blog';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/cpu-gpu-npu-tpu-mobile-ai');

export default function Page() {
  return <MobileAiHardwarePost />;
}
