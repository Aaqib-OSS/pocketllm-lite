import type { Metadata } from 'next';
import { CharacterCardAndroidPost } from '@/features/site/views/blog-sillytavern-character-card-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/sillytavern-character-card-android');

export default function Page() {
  return <CharacterCardAndroidPost />;
}
