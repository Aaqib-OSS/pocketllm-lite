#!/usr/bin/env bash
# Test harness for webapp/public/setup.sh (runs in Git Bash on Windows and Ubuntu in CI).
# Covers:
#   1. Fresh install (--plain --no-agents) with mock Termux pairing + stderr silencing
#   2. Upgrade from a 1.2.3 install (preserves token, fixes mode 600, writes config.json,
#      creates blorple symlink, never passes token on argv, supports --update)
#   3. Strict SHA-256 verification (rejects mismatched checksum)
#   4. Fake-TTY run with `script -qec` (when `script` is available, e.g. Ubuntu CI)

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
SETUP_SH="${REPO_ROOT}/webapp/public/setup.sh"

TMP_ROOT="$(mktemp -d)"
HTTP_PID=""
cleanup() {
  if [ -n "${HTTP_PID}" ]; then
    kill "${HTTP_PID}" 2>/dev/null || true
    wait "${HTTP_PID}" 2>/dev/null || true
  fi
  rm -rf "${TMP_ROOT}"
}
trap cleanup EXIT

RAW_ARCH="$(uname -m)"
case "${RAW_ARCH}" in
  aarch64|arm64) ARCH="arm64" ;;
  armv7l|armv8l|armhf|arm) ARCH="arm" ;;
  x86_64|amd64) ARCH="amd64" ;;
  *) echo "Unsupported test host arch: ${RAW_ARCH}" >&2; exit 1 ;;
esac
BIN_NAME="blorple-bridge-linux-${ARCH}"
TERMUX_BIN_NAME="blorple-bridge-android-${ARCH}"

IS_WINDOWS=0
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*) IS_WINDOWS=1 ;;
esac

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

strip_ansi() {
  sed -E $'s/\x1b\\[[0-9;?]*[ -/]*[@-~]//g' | tr -d '\r'
}

assert_contains() {
  local haystack="$1" needle="$2" label="$3"
  if ! printf '%s' "${haystack}" | grep -Fq -- "${needle}"; then
    printf 'FAIL [%s]: expected output to contain: %s\n--- output ---\n%s\n' "${label}" "${needle}" "${haystack}" >&2
    exit 1
  fi
}

assert_not_contains() {
  local haystack="$1" needle="$2" label="$3"
  if printf '%s' "${haystack}" | grep -Fq -- "${needle}"; then
    printf 'FAIL [%s]: output must NOT contain: %s\n' "${label}" "${needle}" >&2
    exit 1
  fi
}

# Build mock bridge directory (a fake blorple-bridge script + valid SHA256SUMS.bridge)
MOCK_SRV_DIR="${TMP_ROOT}/srv"
mkdir -p "${MOCK_SRV_DIR}"

cat > "${MOCK_SRV_DIR}/${BIN_NAME}" << 'EOF'
#!/usr/bin/env bash
set -euo pipefail
LOG_ARGV="${HOME}/.mock-bridge-argv.log"
printf '%s\n' "$*" >> "${LOG_ARGV}"
case "${1:-}" in
  restart|start)
    exit 0
    ;;
  help)
    cat << 'HELP'
Blorple bridge 1.5.2: connects the Blorple app to Termux.

Usage: blorple <command> [options]

Everyday
  start            Start the bridge
  stop             Stop the bridge
  restart          Stop, then start
  status           Is it running? Version, port, jobs
  logs [-f]        Show the log (-f to follow)
  pair             Open Blorple and pair again

Setup
  agents           Add or change coding agents
  update           Install the newest bridge
  autostart on|off Start after reboot (needs Termux:Boot)
  doctor           Check setup and fix common problems
  token rotate     New access key (pair again after)
  uninstall        Remove the bridge (keeps your workspace)

  help [command]   This list, or help for one command
  version          Show the version

Example: blorple start
HELP
    exit 0
    ;;
  *)
    exit 0
    ;;
esac
EOF
chmod 755 "${MOCK_SRV_DIR}/${BIN_NAME}"
MOCK_SHA="$(sha256_of "${MOCK_SRV_DIR}/${BIN_NAME}")"
printf '%s  %s\n' "${MOCK_SHA}" "${BIN_NAME}" > "${MOCK_SRV_DIR}/SHA256SUMS.bridge"

# Termux gets its own build (#551). The two differ here, so the tests can tell
# which one was installed.
cp "${MOCK_SRV_DIR}/${BIN_NAME}" "${MOCK_SRV_DIR}/${TERMUX_BIN_NAME}"
printf '# android build\n' >> "${MOCK_SRV_DIR}/${TERMUX_BIN_NAME}"
printf '%s  %s\n' "$(sha256_of "${MOCK_SRV_DIR}/${TERMUX_BIN_NAME}")" "${TERMUX_BIN_NAME}" \
  >> "${MOCK_SRV_DIR}/SHA256SUMS.bridge"

# Serve via local HTTP if python3/python is available (works on both Linux and
# Git Bash on Windows, and sends real Content-Length headers for progress bar).
PY_BIN=""
if command -v python3 >/dev/null 2>&1; then
  PY_BIN="python3"
elif command -v python >/dev/null 2>&1; then
  PY_BIN="python"
fi

if [ "${IS_WINDOWS}" -eq 1 ] && command -v cygpath >/dev/null 2>&1; then
  MOCK_SRV_OS="$(cygpath -w "${MOCK_SRV_DIR}")"
  PORT_FILE_OS="$(cygpath -w "${TMP_ROOT}/http.port")"
  BASE_URL="file:///$(cygpath -m "${MOCK_SRV_DIR}")"
else
  MOCK_SRV_OS="${MOCK_SRV_DIR}"
  PORT_FILE_OS="${TMP_ROOT}/http.port"
  BASE_URL="file://${MOCK_SRV_DIR}"
fi

PORT_FILE="${TMP_ROOT}/http.port"
if [ -n "${PY_BIN}" ]; then
  "${PY_BIN}" -c '
import http.server, socketserver, sys, os
os.chdir(sys.argv[1])
class Quiet(http.server.SimpleHTTPRequestHandler):
    def log_message(self, *args): pass
with socketserver.TCPServer(("127.0.0.1", 0), Quiet) as httpd:
    with open(sys.argv[2], "w") as f:
        f.write(str(httpd.server_address[1]))
    httpd.serve_forever()
' "${MOCK_SRV_OS}" "${PORT_FILE_OS}" &
  HTTP_PID=$!
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    [ -s "${PORT_FILE}" ] && break
    sleep 0.1
  done
  if [ -s "${PORT_FILE}" ]; then
    BASE_URL="http://127.0.0.1:$(tr -d '\r\n' < "${PORT_FILE}")"
  fi
fi

# Mock Termux bin dir (silenced termux-open-url + termux-wake-lock)
MOCK_BIN="${TMP_ROOT}/mock-bin"
mkdir -p "${MOCK_BIN}"
cat > "${MOCK_BIN}/termux-wake-lock" << 'EOF'
#!/usr/bin/env bash
exit 0
EOF
cat > "${MOCK_BIN}/termux-open-url" << 'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" > "${HOME}/.mock-open-url.log"
printf 'Warning: Activity not started, its current task has been brought to the front\n' >&2
exit 0
EOF
chmod 755 "${MOCK_BIN}/termux-wake-lock" "${MOCK_BIN}/termux-open-url"

# ---------------------------------------------------------------------------
# Test 1: Fresh install (--plain --no-agents) with Termux pairing
# ---------------------------------------------------------------------------
echo "==> Test 1: Fresh install (--plain --no-agents)"
H1="${TMP_ROOT}/home1"
mkdir -p "${H1}/usr/bin"
OUT1="$(
  HOME="${H1}" \
  PREFIX="${H1}/usr" \
  PATH="${MOCK_BIN}:${PATH}" \
  TERMUX_VERSION="0.118.0" \
  BLORPLE_PRIMARY_BASE="${BASE_URL}" \
  BLORPLE_RELEASE_BASE="${BASE_URL}" \
  bash "${SETUP_SH}" --plain --no-agents 2>&1
)"

TOK1="$(tr -d '[:space:]' < "${H1}/.config/blorple-bridge/token")"
if [[ ! "${TOK1}" =~ ^blrp_[0-9a-f]{64}$ ]]; then
  echo "FAIL [Test 1]: invalid token generated" >&2
  exit 1
fi
if [ "${IS_WINDOWS}" -eq 0 ]; then
  MODE1="$(stat -c '%a' "${H1}/.config/blorple-bridge/token")"
  if [ "${MODE1}" != "600" ]; then
    echo "FAIL [Test 1]: token mode expected 600, got ${MODE1}" >&2
    exit 1
  fi
fi

# Check config.json
CFG1="$(cat "${H1}/.config/blorple-bridge/config.json")"
assert_contains "${CFG1}" '"port": 8765' "Test 1 config port"
assert_contains "${CFG1}" '"backend": "termux"' "Test 1 config backend"
assert_contains "${CFG1}" '"version": "1.5.2"' "Test 1 config version"

# Termux gets the Android build
if ! grep -q '^# android build$' "${H1}/.local/bin/blorple-bridge"; then
  echo "FAIL [Test 1]: Termux must install ${TERMUX_BIN_NAME}" >&2
  exit 1
fi

# Check blorple symlink / binary
if [ ! -x "${H1}/.local/bin/blorple" ]; then
  echo "FAIL [Test 1]: ~/.local/bin/blorple missing or not executable" >&2
  exit 1
fi
if [ "${IS_WINDOWS}" -eq 0 ] && [ ! -L "${H1}/.local/bin/blorple" ]; then
  echo "FAIL [Test 1]: ~/.local/bin/blorple is not a symlink" >&2
  exit 1
fi

# Termux does not put ~/.local/bin on PATH, and .bashrc cannot change the shell
# that ran setup, so the command must also exist in $PREFIX/bin.
if [ ! -x "${H1}/usr/bin/blorple" ]; then
  echo "FAIL [Test 1]: \$PREFIX/bin/blorple missing, \`blorple\` would be command not found" >&2
  exit 1
fi

# Check token never passed on bridge command line and never printed/logged
ARGV1="$(cat "${H1}/.mock-bridge-argv.log")"
assert_contains "${ARGV1}" "restart --port 8765" "Test 1 bridge restart"
assert_not_contains "${ARGV1}" "--token" "Test 1 no --token flag"
assert_not_contains "${ARGV1}" "${TOK1}" "Test 1 no token in bridge argv"
assert_not_contains "${OUT1}" "${TOK1}" "Test 1 no raw token in output"
assert_not_contains "$(cat "${H1}/.config/blorple-bridge/setup.log")" "${TOK1}" "Test 1 no raw token in setup.log"

# Check termux-open-url called and its stderr warning silenced
assert_contains "$(cat "${H1}/.mock-open-url.log")" "blorple://pair?" "Test 1 pairing URI opened"
assert_contains "$(cat "${H1}/.mock-open-url.log")" "token=${TOK1}" "Test 1 pairing URI has token"
assert_not_contains "${OUT1}" "Activity not started" "Test 1 termux-open-url stderr silenced"
assert_not_contains "${OUT1}" "Manual pairing" "Test 1 no manual fallback when open succeeded"

# Check ending runs `blorple help` and PATH added once
assert_contains "${OUT1}" "Blorple bridge 1.5.2: connects the Blorple app to Termux." "Test 1 ends with blorple help"
assert_contains "${OUT1}" "blorple start" "Test 1 next-time hint"
assert_contains "$(cat "${H1}/.bashrc")" "# Added by Blorple setup" "Test 1 PATH in bashrc"
assert_not_contains "${OUT1}" $'\033[' "Test 1 plain mode has zero ANSI codes"

# Non-Termux fallback shows Manual pairing with masked key and never leaks raw token
H1B="${TMP_ROOT}/home1b"
mkdir -p "${H1B}"
OUT1B="$(
  HOME="${H1B}" \
  BLORPLE_PRIMARY_BASE="${BASE_URL}" \
  BLORPLE_RELEASE_BASE="${BASE_URL}" \
  bash "${SETUP_SH}" --plain --agents none 2>&1
)"
TOK1B="$(tr -d '[:space:]' < "${H1B}/.config/blorple-bridge/token")"
assert_contains "${OUT1B}" "Manual pairing" "Test 1b manual pairing shown when auto-open unavailable"
assert_contains "${OUT1B}" "blorple pair --show-key" "Test 1b points to pair --show-key"
assert_not_contains "${OUT1B}" "${TOK1B}" "Test 1b no raw token in manual fallback"

# Everything that is not Termux gets the Linux build
if grep -q '^# android build$' "${H1B}/.local/bin/blorple-bridge"; then
  echo "FAIL [Test 1b]: Linux must install ${BIN_NAME}" >&2
  exit 1
fi

# --help prints usage and exits 0
HELP_OUT="$(bash "${SETUP_SH}" --help 2>&1)"
assert_contains "${HELP_OUT}" "--update" "Test 1b --help mentions --update"
assert_contains "${HELP_OUT}" "--plain" "Test 1b --help mentions --plain"

echo "    PASS"

# ---------------------------------------------------------------------------
# Test 2: Upgrade from 1.2.3 install + --update mode + idempotent .bashrc
# ---------------------------------------------------------------------------
echo "==> Test 2: Upgrade from 1.2.3 install (--update --plain)"
H2="${TMP_ROOT}/home2"
mkdir -p "${H2}/.config/blorple-bridge" "${H2}/.local/bin"
OLD_TOK="blrp_0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
printf '%s\n' "${OLD_TOK}" > "${H2}/.config/blorple-bridge/token"
chmod 644 "${H2}/.config/blorple-bridge/token" 2>/dev/null || true
printf '#!/usr/bin/env bash\necho old-1.2.3\n' > "${H2}/.local/bin/blorple-bridge"
chmod 755 "${H2}/.local/bin/blorple-bridge"

OUT2="$(
  HOME="${H2}" \
  PATH="${MOCK_BIN}:${PATH}" \
  TERMUX_VERSION="0.118.0" \
  BLORPLE_PRIMARY_BASE="${BASE_URL}" \
  BLORPLE_RELEASE_BASE="${BASE_URL}" \
  bash "${SETUP_SH}" --update --plain 2>&1
)"

# Preserved exact 1.2.3 token and tightened mode to 600
TOK2="$(tr -d '[:space:]' < "${H2}/.config/blorple-bridge/token")"
if [ "${TOK2}" != "${OLD_TOK}" ]; then
  echo "FAIL [Test 2]: upgrade overwrote existing 1.2.3 token!" >&2
  exit 1
fi
if [ "${IS_WINDOWS}" -eq 0 ]; then
  MODE2="$(stat -c '%a' "${H2}/.config/blorple-bridge/token")"
  if [ "${MODE2}" != "600" ]; then
    echo "FAIL [Test 2]: upgrade did not tighten token mode to 600 (got ${MODE2})" >&2
    exit 1
  fi
fi

# Wrote config.json, created blorple symlink, skipped re-pairing in --update, ran blorple help
assert_contains "$(cat "${H2}/.config/blorple-bridge/config.json")" '"version": "1.5.2"' "Test 2 config.json created"
if [ -f "${H2}/.mock-open-url.log" ]; then
  echo "FAIL [Test 2]: --update must not re-open Blorple pairing link" >&2
  exit 1
fi
assert_not_contains "${OUT2}" "${OLD_TOK}" "Test 2 no raw token in output"
assert_contains "${OUT2}" "Bridge updated" "Test 2 updated card"
assert_contains "${OUT2}" "Blorple bridge 1.5.2: connects the Blorple app to Termux." "Test 2 ends with blorple help"

# Run a second time to verify ~/.bashrc PATH marker is never duplicated
HOME="${H2}" \
PATH="${MOCK_BIN}:${PATH}" \
TERMUX_VERSION="0.118.0" \
BLORPLE_PRIMARY_BASE="${BASE_URL}" \
BLORPLE_RELEASE_BASE="${BASE_URL}" \
bash "${SETUP_SH}" --update --plain >/dev/null 2>&1

MARKER_COUNT="$(grep -Fc "# Added by Blorple setup" "${H2}/.bashrc")"
if [ "${MARKER_COUNT}" -ne 1 ]; then
  echo "FAIL [Test 2]: expected 1 PATH marker in .bashrc, got ${MARKER_COUNT}" >&2
  exit 1
fi
echo "    PASS"

# ---------------------------------------------------------------------------
# Test 3: Strict SHA-256 rejection
# ---------------------------------------------------------------------------
echo "==> Test 3: SHA-256 mismatch is rejected"
BAD_SRV="${TMP_ROOT}/bad-srv"
mkdir -p "${BAD_SRV}"
cp "${MOCK_SRV_DIR}/${BIN_NAME}" "${BAD_SRV}/${BIN_NAME}"
printf '0000000000000000000000000000000000000000000000000000000000000000  %s\n' "${BIN_NAME}" > "${BAD_SRV}/SHA256SUMS.bridge"

BAD_URL="file://${BAD_SRV}"
if [ "${IS_WINDOWS}" -eq 1 ] && command -v cygpath >/dev/null 2>&1; then
  BAD_URL="file:///$(cygpath -m "${BAD_SRV}")"
fi

H3="${TMP_ROOT}/home3"
mkdir -p "${H3}"
set +e
OUT3="$(
  HOME="${H3}" \
  BLORPLE_PRIMARY_BASE="${BAD_URL}" \
  BLORPLE_RELEASE_BASE="${BAD_URL}" \
  bash "${SETUP_SH}" --plain --no-agents 2>&1
)"
RC3=$?
set -e
if [ "${RC3}" -eq 0 ]; then
  echo "FAIL [Test 3]: expected non-zero exit on SHA-256 mismatch" >&2
  exit 1
fi
if [ -e "${H3}/.local/bin/blorple-bridge" ]; then
  echo "FAIL [Test 3]: binary must not be installed on SHA-256 mismatch" >&2
  exit 1
fi
assert_contains "${OUT3}" "Setup stopped" "Test 3 failure card shown"
echo "    PASS"

# ---------------------------------------------------------------------------
# Test 4: Fake-TTY run with `script -qec` (runs on Linux / CI)
# ---------------------------------------------------------------------------
if command -v script >/dev/null 2>&1 && [ "${IS_WINDOWS}" -eq 0 ]; then
  echo "==> Test 4: Fake-TTY run via script -qec (40 cols, truecolor)"
  H4="${TMP_ROOT}/home4"
  mkdir -p "${H4}"
  PTY_RAW="$(
    HOME="${H4}" \
    PATH="${MOCK_BIN}:${PATH}" \
    TERMUX_VERSION="0.118.0" \
    TERM="xterm-256color" \
    COLORTERM="truecolor" \
    COLUMNS="40" \
    BLORPLE_PRIMARY_BASE="${BASE_URL}" \
    BLORPLE_RELEASE_BASE="${BASE_URL}" \
    script -qec "bash '${SETUP_SH}' --no-agents" /dev/null
  )"
  TOK4="$(tr -d '[:space:]' < "${H4}/.config/blorple-bridge/token")"
  assert_contains "${PTY_RAW}" $'\033[38;2;' "Test 4 truecolor ANSI emitted"
  assert_contains "${PTY_RAW}" $'\033[?25h' "Test 4 cursor restored"
  PTY_CLEAN="$(printf '%s' "${PTY_RAW}" | strip_ansi)"
  assert_contains "${PTY_CLEAN}" "Blorple bridge" "Test 4 header"
  assert_contains "${PTY_CLEAN}" "v1.5.2" "Test 4 version"
  assert_contains "${PTY_CLEAN}" "Checked your phone" "Test 4 step 1"
  assert_contains "${PTY_CLEAN}" "Downloaded bridge" "Test 4 step 2"
  assert_contains "${PTY_CLEAN}" "SHA-256 ok" "Test 4 sha256"
  assert_contains "${PTY_CLEAN}" "Access key ready" "Test 4 token step"
  assert_contains "${PTY_CLEAN}" "Bridge running" "Test 4 bridge running"
  assert_contains "${PTY_CLEAN}" "Opened Blorple" "Test 4 opened app"
  assert_contains "${PTY_CLEAN}" "You're all set" "Test 4 success card"
  assert_contains "${PTY_CLEAN}" "Blorple bridge 1.5.2: connects the Blorple app to Termux." "Test 4 ends with blorple help"
  assert_not_contains "${PTY_CLEAN}" "${TOK4}" "Test 4 no raw token in PTY transcript"
  echo "    PASS"
else
  echo "==> Test 4: Skipped (script(1) fake-TTY not available on this host; runs in Ubuntu CI)"
fi

echo "All setup.sh checks passed."
