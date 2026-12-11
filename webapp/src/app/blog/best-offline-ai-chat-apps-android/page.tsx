import type { Metadata } from "next";
import { BestOfflineAiChatAppsAndroidPost } from "@/features/site/views/blog-best-offline-ai-chat-apps-android";
import { metadataFor } from "@/features/site/seo";

export const metadata: Metadata = metadataFor(
  "/blog/best-offline-ai-chat-apps-android",
);

export default function Page() {
  return <BestOfflineAiChatAppsAndroidPost />;
}
