import type { Metadata } from 'next';
import { SignInWithChatGptAndroidPost } from '@/features/site/views/blog-sign-in-with-chatgpt-android';
import { metadataFor } from '@/features/site/seo';

export const metadata: Metadata = metadataFor('/blog/sign-in-with-chatgpt-android');

export default function Page() {
  return <SignInWithChatGptAndroidPost />;
}
