import type { Metadata } from 'next';
import { OnDeviceDecisionModelPost } from '@/features/site/views/blog-on-device-decision-model';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/on-device-decision-model');

export default function Page() {
  return <OnDeviceDecisionModelPost />;
}
