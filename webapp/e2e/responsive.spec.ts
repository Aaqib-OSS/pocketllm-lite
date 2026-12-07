import { expect, test } from '@playwright/test';

const PAGES = [
  '/',
  '/features',
  '/code',
  '/docs',
  '/download',
  '/changelog',
  '/compare',
  '/compare/local-chatgpt-alternative-android',
  '/use-cases',
  '/use-cases/offline-ai-chat-android',
  '/use-cases/run-local-llm-on-android',
  '/use-cases/private-ai-chat-no-account',
  '/blog',
  '/privacy',
  '/terms',
  '/faq',
];

test('no page scrolls sideways', async ({ page }) => {
  for (const path of PAGES) {
    await page.goto(path);
    await expect(page.getByRole('heading', { level: 1 }).first()).toBeVisible();
    const overflow = await page.evaluate(() => ({
      scrollWidth: document.documentElement.scrollWidth,
      clientWidth: document.documentElement.clientWidth,
    }));
    expect(overflow.scrollWidth, path).toBeLessThanOrEqual(
      overflow.clientWidth + 1
    );
  }
});

test('the primary download button is a comfortable touch target', async ({
  page,
}) => {
  await page.goto('/');
  const box = await page
    .getByRole('link', { name: /download for android/i })
    .first()
    .boundingBox();
  expect(box?.height ?? 0).toBeGreaterThanOrEqual(44);
});
