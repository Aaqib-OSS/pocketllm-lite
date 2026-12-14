#!/usr/bin/env bash
# Blorple Local Shell Bridge: One-Line Setup, Coding Agents & Deep-Link Pairing
# Safe usage (downloads to file first; never pipe curl straight to sh):
#   curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh && bash ~/blorple-setup.sh
#
# Options:
#   --agents LIST    Coding agents to set up without asking: comma-separated
#                    ids (agy,opencode,gemini,qwen,pi,codex,claude), "all" or "none".
#                    Same as BLORPLE_AGENTS=LIST.
#   --agents-only    Only set up coding agents; leave the running bridge alone.
#   --no-agents      Skip the coding agent step.
#
# Supports:
#   - Termux (Android non-root ARM64 / ARM / x86_64)
#   - Android Built-In Linux Terminal (AVF / Debian VM)
#   - Standard Linux hosts (local / SSH forwarded)

set -euo pipefail

BRIDGE_VERSION="1.2.3"
PRIMARY_BASE="https://www.blorple.app/bridge"
RELEASE_BASE="https://github.com/blorpleapp/blorple/releases/download/v${BRIDGE_VERSION}"
INSTALL_DIR="${HOME}/.local/bin"
WORKSPACE_DIR="${HOME}/blorple_workspace"
CONFIG_DIR="${HOME}/.config/blorple-bridge"
TOKEN_FILE="${CONFIG_DIR}/token"
AGENT_ENV_FILE="${CONFIG_DIR}/agent.env"
LOG_FILE="${CONFIG_DIR}/bridge.log"
PID_FILE="${CONFIG_DIR}/bridge.pid"
PORT="${BLORPLE_BRIDGE_PORT:-8765}"
NODE_MIN_MAJOR=20
CONTAINER="debian"

AGENT_IDS="agy opencode gemini qwen pi codex claude"
AGENTS_REQUEST="${BLORPLE_AGENTS:-}"
AGENTS_ONLY=0
SKIP_AGENTS=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --agents)
      if [ -z "${2:-}" ]; then
        printf 'ERROR: --agents needs a list, for example --agents agy,gemini\n' >&2
        exit 1
      fi
      AGENTS_REQUEST="$2"
      shift
      ;;
    --agents=*) AGENTS_REQUEST="${1#--agents=}" ;;
    --agents-only) AGENTS_ONLY=1 ;;
    --no-agents) SKIP_AGENTS=1 ;;
    -h|--help)
      sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      printf 'Unknown option: %s (see --help)\n' "$1" >&2
      exit 1
      ;;
  esac
  shift
done

say() { printf '%s\n' "$*"; }
note() { printf '      %s\n' "$*"; }
warn() { printf '\033[1;33m      %s\033[0m\n' "$*"; }

# Prompts read from the terminal even when stdin is redirected.
HAS_TTY=0
if [ -t 1 ] && (: < /dev/tty) 2>/dev/null; then
  exec 3</dev/tty
  HAS_TTY=1
fi
ask() {
  # ask "Question" default(y|n) -> returns 0 for yes
  local prompt="$1" default="$2" reply=""
  if [ "${HAS_TTY}" -ne 1 ]; then
    [ "${default}" = "y" ]
    return
  fi
  if [ "${default}" = "y" ]; then prompt="${prompt} [Y/n] "; else prompt="${prompt} [y/N] "; fi
  printf '%s' "${prompt}"
  read -r reply <&3 || reply=""
  case "${reply}" in
    [Yy]*) return 0 ;;
    [Nn]*) return 1 ;;
    *) [ "${default}" = "y" ] ;;
  esac
}

printf '\n=== Blorple Local Shell Bridge Setup (v%s) ===\n\n' "${BRIDGE_VERSION}"

# 1. Detect runtime environment (Termux vs Android AVF Debian VM vs Linux)
BACKEND="linux"
DEVICE_NAME="$(hostname 2>/dev/null || echo 'Linux')"

if [ -n "${TERMUX_VERSION:-}" ] || [[ "${PREFIX:-}" == *"com.termux"* ]]; then
  BACKEND="termux"
  DEVICE_NAME="Termux · This phone"

  # Detect deprecated/experimental Google Play Store Termux build
  if [ "${TERMUX_APK_RELEASE:-}" = "GOOGLE_PLAY_STORE" ] || [ -f "${PREFIX:-}/etc/termux-play-store" ]; then
    printf '\033[1;33mWARNING: Google Play Store build of Termux detected.\033[0m\n'
    printf 'The Play Store build is deprecated and has broken package repositories.\n'
    printf 'Please install Termux from F-Droid or GitHub Releases:\n'
    printf '  https://www.blorple.app/code\n\n'
  fi
elif [ -f /etc/debian_version ] && { [ -d /dev/virtio-ports ] || [[ "${USER:-}" == *"droid"* ]]; }; then
  BACKEND="avf_linux"
  DEVICE_NAME="Android Linux (AVF)"
fi

RAW_ARCH="$(uname -m)"
case "${RAW_ARCH}" in
  aarch64|arm64) ARCH="arm64" ;;
  armv7l|armv8l|armhf|arm) ARCH="arm" ;;
  x86_64|amd64) ARCH="amd64" ;;
  *)
    printf 'Unsupported CPU architecture: %s\n' "${RAW_ARCH}" >&2
    exit 1
    ;;
esac
IS_64BIT=1
[ "${ARCH}" = "arm" ] && IS_64BIT=0

printf '[1/7] Environment detected: %s (%s)\n' "${BACKEND}" "${RAW_ARCH}"

mkdir -p "${INSTALL_DIR}" "${WORKSPACE_DIR}" "${CONFIG_DIR}"
chmod 700 "${CONFIG_DIR}"

# ---------------------------------------------------------------------------
# Coding agents: catalogue
# ---------------------------------------------------------------------------

agent_name() {
  case "$1" in
    agy) echo "Antigravity" ;;
    opencode) echo "OpenCode" ;;
    gemini) echo "Gemini CLI" ;;
    qwen) echo "Qwen Code" ;;
    pi) echo "pi" ;;
    codex) echo "Codex" ;;
    claude) echo "Claude Agent" ;;
  esac
}

agent_detail() {
  case "$1" in
    agy) echo "Google sign-in" ;;
    opencode) echo "free models" ;;
    gemini) echo "Google sign-in" ;;
    qwen) echo "Qwen sign-in" ;;
    pi) echo "any provider" ;;
    codex) echo "ChatGPT sign-in" ;;
    claude) echo "Claude sign-in" ;;
  esac
}

agent_needs_64bit() {
  case "$1" in agy|opencode|codex|claude) return 0 ;; *) return 1 ;; esac
}

# Where an agent runs on this device: native, container (Termux proot Debian)
agent_runtime() {
  if [ "${BACKEND}" = "termux" ]; then
    case "$1" in opencode|codex|claude) echo "container"; return ;; esac
  fi
  echo "native"
}

container_rootfs() {
  local base="${PREFIX:-}/var/lib/proot-distro"
  if [ -d "${base}/containers/${CONTAINER}/rootfs/etc" ]; then
    echo "${base}/containers/${CONTAINER}/rootfs"
  elif [ -d "${base}/installed-rootfs/${CONTAINER}/etc" ]; then
    echo "${base}/installed-rootfs/${CONTAINER}"
  fi
}

CONTAINER_PATH='$HOME/.opencode/bin:$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin'

in_container() {
  # in_container "shell command" -> runs it in the Debian container
  proot-distro login "${CONTAINER}" --shared-tmp -- bash -lc "export PATH=\"${CONTAINER_PATH}:\$PATH\"; $1"
}

agent_installed() {
  local id="$1" bin="$1"
  if [ "$(agent_runtime "${id}")" = "container" ]; then
    [ -n "$(container_rootfs)" ] || return 1
    in_container "p=\$(command -v ${bin}) && case \"\$p\" in /data/*) exit 1;; esac" >/dev/null 2>&1
    return
  fi
  PATH="${HOME}/.local/bin:${HOME}/.opencode/bin:${PATH}" command -v "${bin}" >/dev/null 2>&1 \
    && PATH="${HOME}/.local/bin:${HOME}/.opencode/bin:${PATH}" "${bin}" --version >/dev/null 2>&1
}

valid_agent_id() {
  local id
  for id in ${AGENT_IDS}; do
    [ "${id}" = "$1" ] && return 0
  done
  return 1
}

SELECTED=""

choose_agents() {
  local req raw id n i reply
  req="$(printf '%s' "${AGENTS_REQUEST}" | tr ',' ' ' | tr '[:upper:]' '[:lower:]')"
  if [ -n "${req}" ]; then
    case " ${req} " in
      *" none "*) SELECTED=""; return ;;
      *" all "*) req="${AGENT_IDS}" ;;
    esac
    for raw in ${req}; do
      if valid_agent_id "${raw}"; then
        SELECTED="${SELECTED} ${raw}"
      else
        warn "Unknown agent '${raw}' (valid: ${AGENT_IDS})"
      fi
    done
    return
  fi

  if [ "${HAS_TTY}" -ne 1 ]; then
    note "No terminal to ask in; skipping agents (use --agents to choose)."
    return
  fi

  local any_container=0 any_32bit=0 mark
  printf '\nCoding agents for Blorple (your own sign-in).\n'
  printf 'Which ones should be installed?\n\n'
  i=0
  for id in ${AGENT_IDS}; do
    i=$((i + 1))
    mark=""
    if agent_needs_64bit "${id}" && [ "${IS_64BIT}" -eq 0 ]; then
      mark=" (64-bit only)"
      any_32bit=1
    elif [ "$(agent_runtime "${id}")" = "container" ]; then
      mark=" *"
      any_container=1
    fi
    printf '  %d) %-12s %s%s\n' "${i}" "$(agent_name "${id}")" "$(agent_detail "${id}")" "${mark}"
  done
  if [ "${any_container}" -eq 1 ]; then
    printf '\n  * runs in a Debian container (set up once)\n'
  fi
  if [ "${any_32bit}" -eq 1 ]; then
    printf '\n  This device is 32-bit, so some agents cannot run here.\n'
  fi
  printf '\nNumbers (e.g. 1 3), a = all, Enter = skip: '
  read -r reply <&3 || reply=""
  reply="$(printf '%s' "${reply}" | tr ',' ' ')"
  case "${reply}" in
    a|A|all) reply="1 2 3 4 5 6 7" ;;
  esac
  for n in ${reply}; do
    i=0
    for id in ${AGENT_IDS}; do
      i=$((i + 1))
      if [ "${n}" = "${i}" ]; then
        case " ${SELECTED} " in *" ${id} "*) ;; *) SELECTED="${SELECTED} ${id}" ;; esac
      fi
    done
  done
}

# ---------------------------------------------------------------------------
# Coding agents: runtimes
# ---------------------------------------------------------------------------

TERMUX_UPGRADED=0
termux_full_upgrade() {
  # A partial upgrade leaves nodejs linked against an old libc++
  # ("CANNOT LINK EXECUTABLE node"), so always upgrade everything first.
  [ "${TERMUX_UPGRADED}" -eq 1 ] && return 0
  note "Updating Termux packages (needed for Node.js)..."
  pkg update -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" \
    && yes | pkg upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" \
    && TERMUX_UPGRADED=1
}

node_ok() {
  local major
  major="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || true)"
  [ -n "${major}" ] && [ "${major}" -ge "${NODE_MIN_MAJOR}" ]
}

install_official_node() {
  # install_official_node DEST BIN_DIR: official Node.js LTS for glibc Linux
  # from nodejs.org, SHA-256 verified, unpacked into DEST and linked into BIN_DIR.
  local dest="$1" bindir="$2" node_arch index ver file base tmp expected actual
  case "${ARCH}" in
    arm64) node_arch="arm64" ;;
    amd64) node_arch="x64" ;;
    arm) node_arch="armv7l" ;;
  esac
  index="$(curl -fsSL https://nodejs.org/dist/index.tab)" || return 1
  ver="$(printf '%s\n' "${index}" | awk -F'\t' 'NR > 1 && $10 != "-" { print $1; exit }')"
  [ -n "${ver}" ] || return 1
  file="node-${ver}-linux-${node_arch}.tar.gz"
  base="https://nodejs.org/dist/${ver}"
  tmp="$(mktemp -d)"
  printf '      Downloading Node.js %s...\n' "${ver}"
  curl -fsSL "${base}/${file}" -o "${tmp}/${file}" || { rm -rf "${tmp}"; return 1; }
  expected="$(curl -fsSL "${base}/SHASUMS256.txt" | awk -v f="${file}" '$2 == f { print $1 }')"
  actual="$(sha256sum "${tmp}/${file}" | awk '{ print $1 }')"
  if [ -z "${expected}" ] || [ "${expected}" != "${actual}" ]; then
    printf '      Node.js download failed its SHA-256 check.\n' >&2
    rm -rf "${tmp}"
    return 1
  fi
  rm -rf "${dest}"
  mkdir -p "${dest}" "${bindir}"
  tar -xzf "${tmp}/${file}" -C "${dest}" --strip-components=1 || { rm -rf "${tmp}"; return 1; }
  rm -rf "${tmp}"
  ln -sf "${dest}/bin/node" "${bindir}/node"
  ln -sf "${dest}/bin/npm" "${bindir}/npm"
  ln -sf "${dest}/bin/npx" "${bindir}/npx"
  hash -r
  printf '      Installed Node.js %s\n' "${ver}"
}

NODE_READY=0
ensure_node() {
  [ "${NODE_READY}" -eq 1 ] && return 0
  export PATH="${INSTALL_DIR}:${PATH}"
  if [ "${BACKEND}" = "termux" ]; then
    if ! node_ok; then
      termux_full_upgrade || return 1
      pkg install -y nodejs git || return 1
    fi
  elif ! node_ok; then
    install_official_node "${HOME}/.local/lib/nodejs" "${INSTALL_DIR}" || true
  fi
  if ! node_ok; then
    warn "Node.js ${NODE_MIN_MAJOR}+ is not available, so npm-based agents cannot be installed."
    return 1
  fi
  NODE_READY=1
}

npm_global() {
  # npm_global [npm flags...] package -> installs into a folder Blorple checks
  if [ "${BACKEND}" = "termux" ] || [ "$(id -u)" -eq 0 ] || [ -w "$(npm prefix -g 2>/dev/null || echo /nonexistent)" ]; then
    npm install -g --no-fund --no-audit "$@"
  else
    npm install -g --no-fund --no-audit --prefix "${HOME}/.local" "$@"
  fi
}

CONTAINER_READY=0
CONTAINER_NODE_READY=0
ensure_container() {
  [ "${CONTAINER_READY}" -eq 1 ] && return 0
  if ! command -v proot-distro >/dev/null 2>&1; then
    note "Installing proot-distro..."
    termux_full_upgrade || return 1
    pkg install -y proot-distro || return 1
  fi
  if [ -z "$(container_rootfs)" ]; then
    note "Downloading a Debian container (about 30 MB, once)..."
    proot-distro install "${CONTAINER}" || return 1
  fi
  note "Preparing the Debian container..."
  in_container "export DEBIAN_FRONTEND=noninteractive; apt-get update -qq && apt-get install -y -qq curl ca-certificates git >/dev/null" || return 1
  CONTAINER_READY=1
}

ensure_container_node() {
  # Debian's own npm package pulls hundreds of packages and is very slow under
  # proot, so the container gets the official Node.js build instead.
  [ "${CONTAINER_NODE_READY}" -eq 1 ] && return 0
  ensure_container || return 1
  if ! in_container "v=\$(node -p 'process.versions.node.split(\".\")[0]' 2>/dev/null) && [ \"\$v\" -ge ${NODE_MIN_MAJOR} ] && [ -x /usr/local/bin/npm ]" >/dev/null 2>&1; then
    in_container "ARCH=${ARCH}; $(declare -f install_official_node); install_official_node /usr/local/lib/nodejs /usr/local/bin" || return 1
  fi
  CONTAINER_NODE_READY=1
}

# ---------------------------------------------------------------------------
# Coding agents: install and sign in
# ---------------------------------------------------------------------------

install_agent() {
  local id="$1"
  case "${id}" in
    agy)
      if [ -x "${HOME}/.local/bin/agy" ]; then
        note "Antigravity is already installed (it updates itself)."
        return 0
      fi
      # The official installer picks the Android (Bionic) build in Termux.
      curl -fsSL https://antigravity.google/cli/install.sh -o "${CONFIG_DIR}/agy-install.sh" \
        && bash "${CONFIG_DIR}/agy-install.sh"
      local rc=$?
      rm -f "${CONFIG_DIR}/agy-install.sh"
      return ${rc}
      ;;
    gemini) ensure_node && npm_global @google/gemini-cli ;;
    qwen) ensure_node && npm_global @qwen-code/qwen-code ;;
    pi) ensure_node && npm_global --ignore-scripts @earendil-works/pi-coding-agent ;;
    opencode)
      if [ "$(agent_runtime opencode)" = "container" ]; then
        ensure_container && in_container "curl -fsSL https://opencode.ai/install -o /tmp/opencode-install.sh && bash /tmp/opencode-install.sh --no-modify-path; rc=\$?; rm -f /tmp/opencode-install.sh; exit \$rc"
      else
        curl -fsSL https://opencode.ai/install -o "${CONFIG_DIR}/opencode-install.sh" \
          && bash "${CONFIG_DIR}/opencode-install.sh"
        local rc=$?
        rm -f "${CONFIG_DIR}/opencode-install.sh"
        return ${rc}
      fi
      ;;
    codex|claude)
      local pkg="@openai/codex"
      [ "${id}" = "claude" ] && pkg="@anthropic-ai/claude-code"
      if [ "$(agent_runtime "${id}")" = "container" ]; then
        ensure_container_node && in_container "npm install -g --no-fund --no-audit --prefix /usr/local ${pkg}"
      else
        ensure_node && npm_global "${pkg}"
      fi
      ;;
  esac
}

save_agent_key() {
  # save_agent_key NAME VALUE -> ~/.config/blorple-bridge/agent.env (0600)
  local name="$1" value="$2" tmp
  umask 077
  touch "${AGENT_ENV_FILE}"
  tmp="${AGENT_ENV_FILE}.tmp"
  grep -v "^${name}=" "${AGENT_ENV_FILE}" > "${tmp}" 2>/dev/null || true
  printf '%s=%s\n' "${name}" "${value}" >> "${tmp}"
  mv "${tmp}" "${AGENT_ENV_FILE}"
  chmod 600 "${AGENT_ENV_FILE}"
}

sign_in_agent() {
  local id="$1" key=""
  case "${id}" in
    claude)
      if grep -q '^ANTHROPIC_API_KEY=.' "${AGENT_ENV_FILE}" 2>/dev/null || [ -n "${ANTHROPIC_API_KEY:-}" ]; then
        note "Claude Agent already has an Anthropic API key."
        return 0
      fi
      if claude_cmd "claude auth status >/dev/null 2>&1"; then
        note "Claude Agent is already signed in."
        return 0
      fi
      [ "${HAS_TTY}" -eq 1 ] || return 0
      if ask "      Sign in with your Claude subscription now?" y; then
        note "Open the link below, sign in, then paste the code here."
        # On Termux the container has no browser opener; Termux's own one
        # opens the sign-in page in the phone's browser.
        local open_url=""
        if [ -x "${PREFIX:-}/bin/termux-open-url" ]; then
          open_url="BROWSER='${PREFIX}/bin/termux-open-url' "
        fi
        claude_cmd "${open_url}claude auth login" || true
        if claude_cmd "claude auth status >/dev/null 2>&1"; then
          note "Signed in."
          return 0
        fi
      fi
      printf '      Or paste an Anthropic API key instead (hidden, Enter to skip): '
      read -rs key <&3 || key=""
      printf '\n'
      if [ -n "${key}" ]; then
        save_agent_key ANTHROPIC_API_KEY "${key}"
        note "Saved to ~/.config/blorple-bridge/agent.env (only this device can read it)."
      fi
      ;;
    agy)
      PATH="${HOME}/.local/bin:${PATH}" agy login --status >/dev/null 2>&1 && { note "Antigravity is already signed in."; return 0; }
      ask "      Sign in to Antigravity with Google now?" y && PATH="${HOME}/.local/bin:${PATH}" agy login || true
      ;;
    codex)
      ask "      Sign in to Codex with ChatGPT now?" y || return 0
      if [ "$(agent_runtime codex)" = "container" ]; then
        in_container "codex login --device-auth" || true
      else
        codex login --device-auth || true
      fi
      ;;
  esac
}

# claude_cmd CMD: run a Claude Code command where Claude Agent is installed
# (the Debian container on Termux).
claude_cmd() {
  if [ "$(agent_runtime claude)" = "container" ]; then
    in_container "$1"
  else
    PATH="${HOME}/.local/bin:${PATH}" bash -c "$1"
  fi
}

sign_in_hint() {
  case "$1" in
    gemini) echo "open Gemini CLI once (run: gemini) and pick Sign in with Google" ;;
    qwen) echo "open Qwen Code once (run: qwen) and sign in" ;;
    pi) echo "open pi once (run: pi) and type /login" ;;
    opencode) echo "works with its free models; add providers with: opencode auth login" ;;
  esac
}

run_agent_setup() {
  local id failed="" done_ids=""
  choose_agents
  if [ -z "${SELECTED// /}" ]; then
    note "No coding agents selected. Add them later with: bash ~/blorple-setup.sh --agents-only"
    return 0
  fi

  for id in ${SELECTED}; do
    printf '\n  -> %s\n' "$(agent_name "${id}")"
    if agent_needs_64bit "${id}" && [ "${IS_64BIT}" -eq 0 ]; then
      warn "Skipped: needs a 64-bit (arm64) device."
      failed="${failed} ${id}"
      continue
    fi
    if agent_installed "${id}"; then
      note "Already installed."
      done_ids="${done_ids} ${id}"
    elif install_agent "${id}"; then
      if agent_installed "${id}"; then
        note "Installed."
        done_ids="${done_ids} ${id}"
      else
        warn "Installed, but it does not start yet. Check the messages above."
        failed="${failed} ${id}"
      fi
    else
      warn "Install failed. Check the messages above, then run: bash ~/blorple-setup.sh --agents-only --agents ${id}"
      failed="${failed} ${id}"
    fi
  done

  for id in ${done_ids}; do
    case "${id}" in agy|codex|claude) sign_in_agent "${id}" ;; esac
  done

  printf '\n      Coding agents ready:'
  if [ -n "${done_ids}" ]; then
    for id in ${done_ids}; do printf ' %s,' "$(agent_name "${id}")"; done | sed 's/,$//'
  else
    printf ' none'
  fi
  printf '\n'
  for id in ${done_ids}; do
    case "${id}" in
      gemini|qwen|pi|opencode) note "$(agent_name "${id}"): $(sign_in_hint "${id}")" ;;
    esac
  done
  if [ -n "${failed}" ]; then
    printf '      Not set up:'
    for id in ${failed}; do printf ' %s' "$(agent_name "${id}")"; done
    printf '\n'
  fi
  return 0
}

# ---------------------------------------------------------------------------
# Agents-only mode: leave the bridge as it is
# ---------------------------------------------------------------------------

if [ "${AGENTS_ONLY}" -eq 1 ]; then
  printf '[2/7] Coding agents\n'
  set +e
  run_agent_setup
  set -e
  printf '\nDone. In Blorple, open the agent list in Code to see them.\n\n'
  exit 0
fi

# Ask about agents first, so the slow installs can run unattended afterwards.
if [ "${SKIP_AGENTS}" -eq 0 ] && [ -z "${AGENTS_REQUEST}" ] && [ "${HAS_TTY}" -eq 1 ]; then
  choose_agents
  AGENTS_REQUEST="$(printf '%s' "${SELECTED}" | sed 's/^ *//')"
  [ -n "${AGENTS_REQUEST}" ] || AGENTS_REQUEST="none"
  SELECTED=""
  printf '\n'
fi

# 2. Non-interactive prerequisite packages (keep existing configs automatically)
printf '[2/7] Checking prerequisites non-interactively...\n'
export DEBIAN_FRONTEND=noninteractive

if [ "${BACKEND}" = "termux" ]; then
  if ! command -v curl >/dev/null 2>&1 || ! command -v sha256sum >/dev/null 2>&1; then
    pkg update -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" || true
    pkg install -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" curl coreutils openssl-tool || true
  fi
elif command -v apt-get >/dev/null 2>&1; then
  if ! command -v curl >/dev/null 2>&1 || ! command -v sha256sum >/dev/null 2>&1; then
    if [ "$(id -u)" -eq 0 ]; then
      apt-get update -qq && apt-get install -y -qq -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" curl ca-certificates coreutils
    elif command -v sudo >/dev/null 2>&1; then
      sudo DEBIAN_FRONTEND=noninteractive apt-get update -qq && sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" curl ca-certificates coreutils
    fi
  fi
fi

# 3. Install SHA-256 verified blorple-bridge binary
BIN_NAME="blorple-bridge-linux-${ARCH}"
BIN_PATH="${INSTALL_DIR}/blorple-bridge"
TMP_BIN="${CONFIG_DIR}/${BIN_NAME}.tmp"
TMP_SUMS="${CONFIG_DIR}/SHA256SUMS.bridge"

download_and_verify() {
  local base_url="$1"
  rm -f "${TMP_BIN}" "${TMP_SUMS}"
  if ! curl -fsSL "${base_url}/${BIN_NAME}" -o "${TMP_BIN}"; then
    return 1
  fi
  if ! curl -fsSL "${base_url}/SHA256SUMS.bridge" -o "${TMP_SUMS}"; then
    rm -f "${TMP_BIN}"
    return 1
  fi
  local expected_sha actual_sha
  expected_sha="$(grep -E "[[:space:]]${BIN_NAME}\$" "${TMP_SUMS}" | awk '{print $1}' | head -n1 | tr -d '\r')"
  actual_sha="$(sha256sum "${TMP_BIN}" | awk '{print $1}')"
  if [ -z "${expected_sha}" ] || [ "${expected_sha}" != "${actual_sha}" ]; then
    rm -f "${TMP_BIN}" "${TMP_SUMS}"
    printf 'ERROR: SHA-256 verification failed from %s!\n  expected: %s\n  actual:   %s\n' "${base_url}" "${expected_sha}" "${actual_sha}" >&2
    return 2
  fi
  mv "${TMP_BIN}" "${BIN_PATH}"
  chmod 755 "${BIN_PATH}"
  rm -f "${TMP_SUMS}"
  printf '      SHA-256 verified: %s\n' "${actual_sha}"
  return 0
}

printf '[3/7] Installing blorple-bridge (%s)...\n' "${BIN_NAME}"
if download_and_verify "${PRIMARY_BASE}"; then
  :
elif download_and_verify "${RELEASE_BASE}"; then
  :
elif [ -x "${BIN_PATH}" ]; then
  printf '      Using existing local binary at %s\n' "${BIN_PATH}"
else
  printf 'ERROR: Could not download %s from blorple.app or GitHub Releases.\n' "${BIN_NAME}" >&2
  printf 'Check internet access or see https://www.blorple.app/code for manual build steps.\n' >&2
  exit 1
fi

ensure_local_bin_on_path() {
  local bashrc="${HOME}/.bashrc"
  local marker="# Added by Blorple setup"
  local line="export PATH=\"\$HOME/.local/bin:\$PATH\""
  touch "${bashrc}"
  if ! grep -Fq "${marker}" "${bashrc}" \
    && ! grep -Fq "\$HOME/.local/bin" "${bashrc}" \
    && ! grep -Fq "\${HOME}/.local/bin" "${bashrc}"; then
    printf '\n%s\n%s\n' "${marker}" "${line}" >> "${bashrc}"
  fi
  case ":${PATH}:" in
    *":${INSTALL_DIR}:"*) ;;
    *) export PATH="${INSTALL_DIR}:${PATH}" ;;
  esac
}
ensure_local_bin_on_path

# 4. Generate cryptographically random 256-bit Bearer token (reused if already present)
printf '[4/7] Preparing 256-bit Bearer authentication token...\n'
if [ -s "${TOKEN_FILE}" ]; then
  TOKEN="$(tr -d '[:space:]' < "${TOKEN_FILE}")"
else
  if command -v openssl >/dev/null 2>&1; then
    TOKEN="blrp_$(openssl rand -hex 32)"
  else
    TOKEN="blrp_$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')"
  fi
  umask 077
  printf '%s\n' "${TOKEN}" > "${TOKEN_FILE}"
fi

# 5. Coding agents (each failure is reported; none stops the setup). They run
# before the bridge restart: when this script runs in a Blorple terminal, that
# terminal closes with the old bridge.
printf '[5/7] Coding agents
'
if [ "${SKIP_AGENTS}" -eq 1 ]; then
  note "Skipped (--no-agents)."
else
  set +e
  run_agent_setup
  set -e
fi

# 6. Acquire Termux wake-lock and (re)start bridge strictly on 127.0.0.1
printf '[6/7] Starting blorple-bridge on 127.0.0.1:%s...
' "${PORT}"
if [ "${BACKEND}" = "termux" ] && command -v termux-wake-lock >/dev/null 2>&1; then
  termux-wake-lock || true
  printf '      termux-wake-lock acquired
'
fi

OLD_PID="$(cat "${PID_FILE}" 2>/dev/null || true)"
# The restart runs in its own session so it finishes even if stopping the old
# bridge closes the terminal this script runs in.
RESTART='old="$(cat "$1" 2>/dev/null || true)"
if [ -n "$old" ] && kill -0 "$old" 2>/dev/null; then
  kill "$old" 2>/dev/null || true
  for _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
    kill -0 "$old" 2>/dev/null || break
    sleep 0.25
  done
fi
nohup "$2" --port "$3" --token "$(tr -d "[:space:]" < "$4")" --workspace "$5" --backend "$6" > "$7" 2>&1 &
printf "%s
" "$!" > "$1"'
if command -v setsid >/dev/null 2>&1; then
  setsid bash -c "${RESTART}" restart "${PID_FILE}" "${BIN_PATH}" "${PORT}" "${TOKEN_FILE}" "${WORKSPACE_DIR}" "${BACKEND}" "${LOG_FILE}" < /dev/null > /dev/null 2>&1 &
  wait $! 2>/dev/null || true
else
  bash -c "${RESTART}" restart "${PID_FILE}" "${BIN_PATH}" "${PORT}" "${TOKEN_FILE}" "${WORKSPACE_DIR}" "${BACKEND}" "${LOG_FILE}"
fi

BRIDGE_PID=""
for _ in $(seq 1 20); do
  BRIDGE_PID="$(cat "${PID_FILE}" 2>/dev/null || true)"
  if [ -n "${BRIDGE_PID}" ] && [ "${BRIDGE_PID}" != "${OLD_PID}" ]; then
    break
  fi
  sleep 0.25
done
sleep 0.8
if [ -z "${BRIDGE_PID}" ] || ! kill -0 "${BRIDGE_PID}" 2>/dev/null; then
  printf 'ERROR: Bridge exited unexpectedly. Log:
' >&2
  cat "${LOG_FILE}" >&2
  exit 1
fi

if curl -fsS -H "Authorization: Bearer ${TOKEN}" "http://127.0.0.1:${PORT}/v1/health" >/dev/null 2>&1; then
  printf '      Bridge healthy on http://127.0.0.1:%s (PID %s)
' "${PORT}" "${BRIDGE_PID}"
else
  printf 'WARNING: Bridge started (PID %s) but health probe did not reply yet.
' "${BRIDGE_PID}"
fi

# 7. Hand focus back to Blorple via custom deep link (with manual fallback)
ENCODED_NAME="$(printf '%s' "${DEVICE_NAME}" | sed 's/ /%20/g; s/·/%C2%B7/g')"
PAIR_URI="blorple://pair?host=127.0.0.1&port=${PORT}&token=${TOKEN}&backend=${BACKEND}&name=${ENCODED_NAME}"

printf '\n[7/7] Pairing with Blorple...\n'
if [ "${BACKEND}" = "termux" ] && command -v termux-open-url >/dev/null 2>&1; then
  termux-open-url "${PAIR_URI}" || true
  printf '      Opened Blorple automatically!\n'
else
  printf '      Automatic URL handoff unavailable in this environment.\n'
fi

printf '\n--- Manual Pairing Details (if Blorple did not open) ---\n'
printf '  Host:  127.0.0.1\n'
printf '  Port:  %s\n' "${PORT}"
printf '  Token: %s\n' "${TOKEN}"
printf '  URI:   %s\n' "${PAIR_URI}"
printf '\nAdd or change coding agents later: bash ~/blorple-setup.sh --agents-only\n'
printf 'Tip (Android 12+): Set Termux Battery to Unrestricted so Android does not sleep the bridge.\n\n'
