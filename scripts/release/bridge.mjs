#!/usr/bin/env node
// Builds the bridge files that the website serves, and their checksums.
//
//   node scripts/release/bridge.mjs                    into webapp/public/bridge
//   node scripts/release/bridge.mjs <folder> --all     for a GitHub release:
//                                                      also Mac and Windows
//
// Termux needs its own `android` files. A `linux` build looks for programs with
// the `faccessat2` system call, and Android ends the process for that (#551).
// They link against Android's own C library, which also makes DNS work there,
// so an Android NDK is needed: ANDROID_NDK_HOME, or one in the Android SDK.

import { execFileSync } from 'node:child_process';
import { existsSync, mkdirSync, readdirSync } from 'node:fs';
import { homedir } from 'node:os';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const args = process.argv.slice(2);
const all = args.includes('--all');
const scripts = dirname(fileURLToPath(import.meta.url));
const root = resolve(scripts, '../..');
const folder = args.find((arg) => !arg.startsWith('--'));
const out = folder ? resolve(folder) : join(root, 'webapp/public/bridge');
mkdirSync(out, { recursive: true });

// Android 7, the oldest version Termux supports.
const androidApi = 24;
const compilers = {
  arm64: 'aarch64-linux-android',
  arm: 'armv7a-linux-androideabi',
  amd64: 'x86_64-linux-android',
};

function ndkCompiler(arch) {
  const env = process.env;
  const sdk =
    env.ANDROID_HOME ??
    env.ANDROID_SDK_ROOT ??
    (env.LOCALAPPDATA ? join(env.LOCALAPPDATA, 'Android/Sdk') : join(homedir(), 'Android/Sdk'));
  const installed = join(sdk, 'ndk');
  const newest = existsSync(installed)
    ? readdirSync(installed).sort((a, b) => a.localeCompare(b, 'en', { numeric: true })).at(-1)
    : undefined;
  const ndk =
    env.ANDROID_NDK_HOME ?? env.ANDROID_NDK_LATEST_HOME ?? (newest && join(installed, newest));
  if (!ndk) throw new Error('No Android NDK found. Set ANDROID_NDK_HOME.');
  const prebuilt = join(ndk, 'toolchains/llvm/prebuilt');
  const ending = process.platform === 'win32' ? '.cmd' : '';
  const compiler = join(
    prebuilt,
    readdirSync(prebuilt)[0],
    'bin',
    `${compilers[arch]}${androidApi}-clang${ending}`,
  );
  if (!existsSync(compiler)) throw new Error(`No compiler at ${compiler}`);
  return compiler;
}

const targets = [
  ...['android', 'linux'].flatMap((os) => ['amd64', 'arm', 'arm64'].map((arch) => [os, arch])),
  ...(all ? [['darwin', 'amd64'], ['darwin', 'arm64'], ['windows', 'amd64']] : []),
];

const files = targets.map(([os, arch]) => {
  const file = join(out, `blorple-bridge-${os}-${arch}${os === 'windows' ? '.exe' : ''}`);
  const cgo = os === 'android';
  execFileSync('go', ['build', '-trimpath', '-ldflags=-s -w', '-o', file, '.'], {
    cwd: join(root, 'bridge'),
    stdio: 'inherit',
    env: {
      ...process.env,
      GOOS: os,
      GOARCH: arch,
      ...(arch === 'arm' && { GOARM: '7' }),
      CGO_ENABLED: cgo ? '1' : '0',
      ...(cgo && { CC: ndkCompiler(arch) }),
    },
  });
  return file;
});

execFileSync(
  process.execPath,
  [join(scripts, 'checksums.mjs'), join(out, 'SHA256SUMS.bridge'), ...files],
  { stdio: 'inherit' },
);
