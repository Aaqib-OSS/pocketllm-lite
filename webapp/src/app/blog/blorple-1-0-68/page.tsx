import type { Metadata } from 'next';
import { Blorple1068Post } from '@/features/site/views/blog-blorple-1-0-68';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/blorple-1-0-68');

export default function Page() {
  return <Blorple1068Post />;
}
