import { readFileSync } from 'node:fs';
import { join } from 'node:path';
import { describe, expect, it } from 'vitest';
import { BRIDGE_VERSION } from './config';

const read = (path: string, pattern: RegExp) =>
  readFileSync(join(process.cwd(), '..', path), 'utf8').match(pattern)?.[1];

describe('bridge version', () => {
  it('is the same in the site, setup.sh, the bridge and the app', () => {
    expect(read('webapp/public/setup.sh', /^BRIDGE_VERSION="([^"]+)"/m)).toBe(
      BRIDGE_VERSION,
    );
    expect(read('bridge/server.go', /const bridgeVersion = "([^"]+)"/)).toBe(
      BRIDGE_VERSION,
    );
    expect(
      read(
        'lib/features/code/domain/code_models.dart',
        /latestBridgeVersion = '([^']+)'/,
      ),
    ).toBe(BRIDGE_VERSION);
  });
});
