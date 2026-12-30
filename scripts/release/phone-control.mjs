#!/usr/bin/env node
// Builds the files of a Phone Control release: one APK per processor, which is
// what the app's own update takes, one for every phone, and their checksums.
//
//   node scripts/release/phone-control.mjs <output folder>
//
// Needs the release signing described in docs/RELEASE_SIGNING.md. It builds
// each APK on its own, because `--split-per-abi` would give every processor
// another version code, and Android then refuses to change between the files.

import { execFileSync } from 'node:child_process';
import { copyFileSync, mkdirSync, readFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const out = process.argv[2] && resolve(process.argv[2]);
if (!out) {
  console.error('usage: phone-control.mjs <output folder>');
  process.exit(2);
}
const scripts = dirname(fileURLToPath(import.meta.url));
const app = resolve(scripts, '../../apps/phone_control');
const version = /^version:\s*(\d+\.\d+\.\d+)/m.exec(
  readFileSync(join(app, 'pubspec.yaml'), 'utf8'),
)?.[1];
if (!version) throw new Error('No version in pubspec.yaml');
mkdirSync(out, { recursive: true });

const builds = {
  '-arm64-v8a': 'android-arm64',
  '-armeabi-v7a': 'android-arm',
  '-x86_64': 'android-x64',
  '': 'android-arm64,android-arm,android-x64',
};
const files = Object.entries(builds).map(([ending, platform]) => {
  execFileSync(
    'flutter',
    [
      'build', 'apk', '--release', '--target-platform', platform,
      '--android-project-arg', 'release.requireSigning=true',
    ],
    { cwd: app, stdio: 'inherit', shell: process.platform === 'win32' },
  );
  const file = join(out, `blorple-phone-control-${version}${ending}.apk`);
  copyFileSync(join(app, 'build/app/outputs/flutter-apk/app-release.apk'), file);
  return file;
});

const node = (script, args) =>
  execFileSync(process.execPath, [join(scripts, script), ...args], { stdio: 'inherit' });
node('verify-apk-signature.mjs', files);
node('checksums.mjs', [join(out, 'SHA256SUMS.txt'), ...files]);
