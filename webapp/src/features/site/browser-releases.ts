import { renderMarkdown } from '../marketing/releases-data';
import type { BrowserRelease } from './release-browser';
import { getReleases } from './releases-server';

/** How many releases are part of the page. The rest is fetched on demand. */
const ON_PAGE = 5;

export function browserReleases(): BrowserRelease[] {
  return getReleases().map((release) => ({
    tag: release.tag_name,
    name: release.name || release.tag_name,
    date: release.published_at,
    prerelease: release.prerelease,
    htmlUrl: release.html_url,
    bodyHtml: renderMarkdown(
      release.body || 'No release notes were supplied for this release.'
    ),
    assets: (release.assets || []).map((asset) => ({
      name: asset.name,
      size: asset.size,
      digest: asset.digest,
      url: asset.browser_download_url,
    })),
  }));
}

export function newestReleases(): { newest: BrowserRelease[]; total: number } {
  const releases = browserReleases();
  return { newest: releases.slice(0, ON_PAGE), total: releases.length };
}

export function olderReleases(): BrowserRelease[] {
  return browserReleases().slice(ON_PAGE);
}
