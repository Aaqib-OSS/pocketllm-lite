import { olderReleases } from '@/features/site/browser-releases';

/** Built once with the site, from the same snapshot as the pages. */
export const dynamic = 'force-static';

export function GET() {
  return Response.json(olderReleases());
}
