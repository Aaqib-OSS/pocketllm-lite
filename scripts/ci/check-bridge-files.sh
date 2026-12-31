#!/usr/bin/env bash
# Checks the bridge files that setup.sh downloads: every file is there, matches
# its checksum, and was built for the system in its name. A `linux` file named
# `android` would crash in Termux as soon as it looks for a program (#551).
set -euo pipefail

cd "$(dirname "$0")/../../webapp/public/bridge"
sha256sum -c SHA256SUMS.bridge

for os in android linux; do
  for arch in amd64 arm arm64; do
    file="blorple-bridge-${os}-${arch}"
    grep -q "  ${file}\$" SHA256SUMS.bridge || { echo "FAIL: no checksum for ${file}" >&2; exit 1; }
    info="$(go version -m "${file}")"
    for want in "GOOS=${os}" "GOARCH=${arch}"; do
      grep -Eq "[[:space:]]${want}\$" <<< "${info}" || {
        echo "FAIL: ${file} was not built with ${want}" >&2
        exit 1
      }
    done
  done
done
echo "Bridge files: OK"
