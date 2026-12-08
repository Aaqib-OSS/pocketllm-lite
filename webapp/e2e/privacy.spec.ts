import { expect, test } from '@playwright/test';

const PAGES = [
  '/',
  '/features',
  '/code',
  '/docs',
  '/download',
  '/beta',
  '/compare',
  '/compare/local-chatgpt-alternative-android',
  '/use-cases',
  '/use-cases/offline-ai-chat-android',
  '/use-cases/run-local-llm-on-android',
  '/use-cases/private-ai-chat-no-account',
  '/blog',
  '/privacy',
  '/terms',
  '/security',
];

/**
 * Keep website third-party calls strictly bounded: only first-party site
 * requests and Google Analytics 4 (googletagmanager.com / google-analytics.com)
 * are allowed; no external fonts, ads, or GitHub API calls may run in the
 * browser.
 */
function isAllowedAnalyticsOrigin(origin: string): boolean {
  try {
    const { hostname, protocol } = new URL(origin);
    if (protocol !== 'https:') return false;
    return (
      hostname === 'www.googletagmanager.com' ||
      hostname === 'www.google-analytics.com' ||
      hostname.endsWith('.google-analytics.com') ||
      hostname.endsWith('.analytics.google.com')
    );
  } catch {
    return false;
  }
}

test('no page makes unapproved third-party requests', async ({ page, baseURL }) => {
  const origins = new Set<string>();
  page.on('request', (request) => {
    const url = new URL(request.url());
    if (url.protocol === 'http:' || url.protocol === 'https:') {
      origins.add(url.origin);
    }
  });

  for (const path of PAGES) {
    await page.goto(path);
    await expect(page.getByRole('heading', { level: 1 }).first()).toBeVisible();
    await page.waitForLoadState('networkidle');
  }

  const siteOrigin = new URL(baseURL!).origin;
  const unexpected = [...origins].filter(
    (origin) => origin !== siteOrigin && !isAllowedAnalyticsOrigin(origin)
  );
  expect(unexpected).toEqual([]);
});

test('responses carry the security headers', async ({ request }) => {
  const response = await request.get('/');
  const headers = response.headers();
  expect(headers['content-security-policy']).toContain("default-src 'self'");
  expect(headers['content-security-policy']).toContain("frame-ancestors 'none'");
  expect(headers['x-content-type-options']).toBe('nosniff');
  expect(headers['x-frame-options']).toBe('DENY');
  expect(headers['referrer-policy']).toBe('strict-origin-when-cross-origin');
  expect(headers['x-powered-by']).toBeUndefined();
});
