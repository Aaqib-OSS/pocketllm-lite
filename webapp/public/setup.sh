#!/usr/bin/env bash
# Blorple Local Shell Bridge: Setup, Coding Agents & Deep-Link Pairing
# Safe usage (downloads to file first; never pipe curl straight to sh):
#   curl -fsSL https://www.blorple.app/setup.sh -o ~/blorple-setup.sh && bash ~/blorple-setup.sh
#
# Options:
#   --agents LIST    Coding agents to set up without asking: comma-separated
#                    ids (agy,opencode,gemini,qwen,pi,codex,claude), "all" or "none".
#                    Same as BLORPLE_AGENTS=LIST.
#   --agents-only    Only set up coding agents; leave the running bridge alone.
#   --no-agents      Skip the coding agent step.
#   --update         Update the bridge binary and restart (skips agents and re-pairing).
#   --plain          Plain text output without color or animation.
#   -h, --help       Show this help message.
#
# Supports:
#   - Termux (Android non-root ARM64 / ARM / x86_64)
#   - Android Built-In Linux Terminal (AVF / Debian VM)
#   - Standard Linux hosts (local / SSH forwarded)

set -euo pipefail

BRIDGE_VERSION="1.5.2"
PRIMARY_BASE="${BLORPLE_PRIMARY_BASE:-https://www.blorple.app/bridge}"
# Same files as PRIMARY_BASE, for when the website cannot be reached.
RELEASE_BASE="${BLORPLE_RELEASE_BASE:-https://raw.githubusercontent.com/blorpleapp/blorple/main/webapp/public/bridge}"
INSTALL_DIR="${HOME}/.local/bin"
WORKSPACE_DIR="${HOME}/blorple_workspace"
CONFIG_DIR="${BLORPLE_CONFIG_DIR:-${HOME}/.config/blorple-bridge}"
TOKEN_FILE="${CONFIG_DIR}/token"
CONFIG_FILE="${CONFIG_DIR}/config.json"
AGENT_ENV_FILE="${CONFIG_DIR}/agent.env"
SETUP_LOG="${CONFIG_DIR}/setup.log"
PORT="${BLORPLE_BRIDGE_PORT:-8765}"
NODE_MIN_MAJOR=20
CONTAINER="debian"

# Shared Blorple palette (must match bridge/internal/ui/palette.go; verified by Go test)
PALETTE_BRAND="#6750A4"
PALETTE_PURPLE="#9B7CEB"
PALETTE_PINK="#D47AB8"
PALETTE_BLUE="#5E9AF2"
PALETTE_SUCCESS="#2FA876"
PALETTE_WARN="#D99226"
PALETTE_ERROR="#E05263"
PALETTE_MUTED="#8A8699"

AGENT_IDS="agy opencode gemini qwen pi codex claude"
AGENTS_REQUEST="${BLORPLE_AGENTS:-}"
AGENTS_ONLY=0
SKIP_AGENTS=0
UPDATE_MODE=0
PLAIN_MODE=0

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
    --update)
      UPDATE_MODE=1
      SKIP_AGENTS=1
      ;;
    --plain) PLAIN_MODE=1 ;;
    -h|--help)
      sed -n '2,15p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *)
      printf 'Unknown option: %s (see --help)\n' "$1" >&2
      exit 1
      ;;
  esac
  shift
done

# ---------------------------------------------------------------------------
# Terminal UI primitives (plain bash + ANSI, 40-col safe, dark/light safe)
# ---------------------------------------------------------------------------

UI_COLOR_LEVEL="none" # none | 16 | 256 | truecolor
UI_PLAIN=0
UI_ANIM=0
UI_ASCII=0

SYM_DONE="✔"
SYM_FAIL="✖"
SYM_WARN="!"
SYM_BRAND="◆"
SYM_SPARKLE="✨"
SYM_ARROW="❯"
SYM_RADIO_ON="◉"
SYM_RADIO_OFF="○"
SYM_TREE="└"
SPIN_CHARS="⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏"
BOX_TL="╭"
BOX_TR="╮"
BOX_BL="╰"
BOX_BR="╯"
BOX_H="─"
BOX_V="│"

C_RESET=""
C_BOLD=""
C_BRAND=""
C_PURPLE=""
C_PINK=""
C_BLUE=""
C_SUCCESS=""
C_WARN=""
C_ERROR=""
C_MUTED=""

SPINNER_PID=""
CURSOR_HIDDEN=0
SAVED_STTY=""
TMP_BIN=""
TMP_SUMS=""
TMP_HEADERS=""
STEP_LOG=""
STEP_ELAPSED=""

ui_hex_to_ansi() {
  local hex="${1#\#}"
  local r g b
  r=$((16#${hex:0:2}))
  g=$((16#${hex:2:2}))
  b=$((16#${hex:4:2}))
  printf '\033[38;2;%d;%d;%dm' "${r}" "${g}" "${b}"
}

ui_init() {
  UI_PLAIN=0
  if [ "${PLAIN_MODE}" -eq 1 ] \
    || [ ! -t 1 ] \
    || [ -n "${NO_COLOR:-}" ] \
    || [ "${TERM:-}" = "dumb" ] \
    || [ "${BLORPLE_NO_ANIM:-0}" = "1" ] \
    || [ "${BLORPLE_PLAIN:-0}" = "1" ]; then
    UI_PLAIN=1
  fi

  local locale_val="${LC_ALL:-${LC_CTYPE:-${LANG:-}}}"
  if [ "${BLORPLE_ASCII:-0}" = "1" ]; then
    UI_ASCII=1
  elif [ -n "${locale_val}" ]; then
    case "${locale_val}" in
      *UTF-8*|*utf-8*|*UTF8*|*utf8*) UI_ASCII=0 ;;
      *) UI_ASCII=1 ;;
    esac
  fi

  if [ "${UI_ASCII}" -eq 1 ]; then
    SYM_DONE="[ok]"
    SYM_FAIL="[x]"
    SYM_WARN="!"
    SYM_BRAND="*"
    SYM_SPARKLE="*"
    SYM_ARROW=">"
    SYM_RADIO_ON="[*]"
    SYM_RADIO_OFF="[ ]"
    SYM_TREE="|-"
    SPIN_CHARS='|/-\'
    BOX_TL="+"
    BOX_TR="+"
    BOX_BL="+"
    BOX_BR="+"
    BOX_H="-"
    BOX_V="|"
  fi

  if [ "${UI_PLAIN}" -eq 1 ]; then
    UI_COLOR_LEVEL="none"
    UI_ANIM=0
    return 0
  fi

  UI_ANIM=1
  case "${COLORTERM:-}" in
    *truecolor*|*24bit*) UI_COLOR_LEVEL="truecolor" ;;
    *)
      case "${TERM:-}" in
        *256color*) UI_COLOR_LEVEL="256" ;;
        *) UI_COLOR_LEVEL="16" ;;
      esac
      ;;
  esac

  C_RESET=$'\033[0m'
  C_BOLD=$'\033[1m'
  case "${UI_COLOR_LEVEL}" in
    truecolor)
      C_BRAND="$(ui_hex_to_ansi "${PALETTE_BRAND}")"
      C_PURPLE="$(ui_hex_to_ansi "${PALETTE_PURPLE}")"
      C_PINK="$(ui_hex_to_ansi "${PALETTE_PINK}")"
      C_BLUE="$(ui_hex_to_ansi "${PALETTE_BLUE}")"
      C_SUCCESS="$(ui_hex_to_ansi "${PALETTE_SUCCESS}")"
      C_WARN="$(ui_hex_to_ansi "${PALETTE_WARN}")"
      C_ERROR="$(ui_hex_to_ansi "${PALETTE_ERROR}")"
      C_MUTED="$(ui_hex_to_ansi "${PALETTE_MUTED}")"
      ;;
    256)
      C_BRAND=$'\033[38;5;97m'
      C_PURPLE=$'\033[38;5;141m'
      C_PINK=$'\033[38;5;175m'
      C_BLUE=$'\033[38;5;75m'
      C_SUCCESS=$'\033[38;5;72m'
      C_WARN=$'\033[38;5;178m'
      C_ERROR=$'\033[38;5;167m'
      C_MUTED=$'\033[38;5;103m'
      ;;
    16)
      C_BRAND=$'\033[35m'
      C_PURPLE=$'\033[35m'
      C_PINK=$'\033[35m'
      C_BLUE=$'\033[34m'
      C_SUCCESS=$'\033[32m'
      C_WARN=$'\033[33m'
      C_ERROR=$'\033[31m'
      C_MUTED=$'\033[90m'
      ;;
  esac
}

ui_cols() {
  local cols=""
  if [ -t 1 ] && command -v tput >/dev/null 2>&1; then
    cols="$(tput cols 2>/dev/null || true)"
  fi
  if [ -z "${cols}" ] || ! [[ "${cols}" =~ ^[0-9]+$ ]] || [ "${cols}" -le 0 ]; then
    cols="${COLUMNS:-40}"
  fi
  if ! [[ "${cols}" =~ ^[0-9]+$ ]] || [ "${cols}" -le 0 ]; then
    cols=40
  fi
  printf '%s' "${cols}"
}

ui_repeat() {
  local ch="$1" n="$2" i=0 out=""
  while [ "${i}" -lt "${n}" ]; do
    out="${out}${ch}"
    i=$((i + 1))
  done
  printf '%s' "${out}"
}

ui_truncate() {
  local text="$1" max="$2"
  local len=${#text}
  if [ "${len}" -le "${max}" ]; then
    printf '%s' "${text}"
    return
  fi
  if [ "${UI_ASCII}" -eq 1 ]; then
    if [ "${max}" -le 3 ]; then
      printf '%s' "${text:0:${max}}"
    else
      printf '%s...' "${text:0:$((max - 3))}"
    fi
  else
    if [ "${max}" -le 1 ]; then
      printf '%s' "${text:0:${max}}"
    else
      printf '%s…' "${text:0:$((max - 1))}"
    fi
  fi
}

ui_shorten_middle() {
  local text="$1" max="$2"
  local len=${#text}
  if [ "${len}" -le "${max}" ]; then
    printf '%s' "${text}"
    return
  fi
  local ell="…" ell_len=1
  if [ "${UI_ASCII}" -eq 1 ]; then
    ell="..."
    ell_len=3
  fi
  if [ "${max}" -le $((ell_len + 2)) ]; then
    ui_truncate "${text}" "${max}"
    return
  fi
  local avail=$((max - ell_len))
  local head=$(((avail + 1) / 2))
  local tail=$((avail - head))
  printf '%s%s%s' "${text:0:${head}}" "${ell}" "${text:$((len - tail)):${tail}}"
}

mask_token() {
  local tok="$1"
  local len=${#tok}
  if [ "${len}" -eq 0 ]; then
    printf '(none)'
    return
  fi
  if [ "${len}" -le 12 ]; then
    if [ "${UI_ASCII}" -eq 1 ]; then printf '****'; else printf '••••'; fi
    return
  fi
  local ell="…"
  [ "${UI_ASCII}" -eq 1 ] && ell="..."
  if [[ "${tok}" == blrp_* ]] && [ "${len}" -gt 15 ]; then
    printf '%s%s%s' "${tok:0:9}" "${ell}" "${tok:$((len - 6)):6}"
  else
    printf '%s%s%s' "${tok:0:4}" "${ell}" "${tok:$((len - 4)):4}"
  fi
}

ui_hide_cursor() {
  if [ "${UI_ANIM}" -eq 1 ] && [ "${CURSOR_HIDDEN}" -eq 0 ]; then
    printf '\033[?25l'
    CURSOR_HIDDEN=1
  fi
}

ui_show_cursor() {
  if [ "${CURSOR_HIDDEN}" -eq 1 ]; then
    printf '\033[?25h'
    CURSOR_HIDDEN=0
  fi
}

ui_spinner_stop() {
  if [ -n "${SPINNER_PID}" ]; then
    kill "${SPINNER_PID}" 2>/dev/null || true
    wait "${SPINNER_PID}" 2>/dev/null || true
    SPINNER_PID=""
    if [ "${UI_ANIM}" -eq 1 ]; then
      # Clear current + possible second detail line
      printf '\r\033[2K\n\033[2K\033[1A\r'
    fi
  fi
  ui_show_cursor
}

cleanup_on_exit() {
  ui_spinner_stop || true
  if [ -n "${SAVED_STTY}" ] && [ -e /dev/tty ]; then
    stty "${SAVED_STTY}" </dev/tty 2>/dev/null || true
    SAVED_STTY=""
  fi
  ui_show_cursor || true
  rm -f "${TMP_BIN:-}" "${TMP_SUMS:-}" "${TMP_HEADERS:-}" "${STEP_LOG:-}" 2>/dev/null || true
}

on_interrupt() {
  cleanup_on_exit
  printf '\n %s%s%s Setup stopped, run it again any time\n' "${C_WARN}" "${SYM_WARN}" "${C_RESET}" >&2
  exit 130
}

trap cleanup_on_exit EXIT
trap on_interrupt INT TERM

ui_box() {
  # ui_box BORDER_COLOR TITLE LINE1 [LINE2 ...]
  local bcol="$1" title="$2"
  shift 2
  local cols
  cols="$(ui_cols)"

  if [ "${UI_PLAIN}" -eq 1 ] || [ "${cols}" -lt 40 ]; then
    if [ -n "${title}" ]; then
      printf ' %s%s%s\n' "${bcol}${C_BOLD}" "${title}" "${C_RESET}"
    fi
    local ln
    for ln in "$@"; do
      printf ' %s\n' "${ln}"
    done
    return 0
  fi

  local box_w="${cols}"
  [ "${box_w}" -gt 54 ] && box_w=54
  local inner=$((box_w - 4))
  local top_line
  if [ -n "${title}" ]; then
    local tlen=${#title}
    # Account for ✨ taking 2 cells in UTF-8 terminals
    if [[ "${title}" == *"✨"* ]]; then
      tlen=$((tlen + 1))
    fi
    local fill=$((box_w - 5 - tlen))
    [ "${fill}" -lt 1 ] && fill=1
    top_line="${bcol}${BOX_TL}${BOX_H} ${C_RESET}${C_BOLD}${bcol}${title}${C_RESET}${bcol} $(ui_repeat "${BOX_H}" "${fill}")${BOX_TR}${C_RESET}"
  else
    top_line="${bcol}${BOX_TL}$(ui_repeat "${BOX_H}" $((box_w - 2)))${BOX_TR}${C_RESET}"
  fi
  printf '%s\n' "${top_line}"

  local ln truncated pad
  for ln in "$@"; do
    truncated="$(ui_truncate "${ln}" "${inner}")"
    pad=$((inner - ${#truncated}))
    [ "${pad}" -lt 0 ] && pad=0
    printf '%s%s%s %s%s %s%s%s\n' \
      "${bcol}" "${BOX_V}" "${C_RESET}" \
      "${truncated}" "$(ui_repeat ' ' "${pad}")" \
      "${bcol}" "${BOX_V}" "${C_RESET}"
  done

  printf '%s%s%s%s%s\n' "${bcol}" "${BOX_BL}" "$(ui_repeat "${BOX_H}" $((box_w - 2)))" "${BOX_BR}" "${C_RESET}"
}

ui_header() {
  local subtitle="Connects the Blorple app to Termux"
  if [ "${BACKEND}" = "avf_linux" ]; then
    subtitle="Connects Blorple to Android Linux"
  elif [ "${BACKEND}" = "linux" ]; then
    subtitle="Connects Blorple to this Linux host"
  fi
  local cols
  cols="$(ui_cols)"
  if [ "${UI_PLAIN}" -eq 1 ] || [ "${cols}" -lt 40 ]; then
    printf '\n %s Blorple bridge v%s\n' "${SYM_BRAND}" "${BRIDGE_VERSION}"
    printf ' %s\n\n' "${subtitle}"
    return 0
  fi

  local box_w="${cols}"
  [ "${box_w}" -gt 54 ] && box_w=54
  local inner=$((box_w - 4))
  local title_left=" ${SYM_BRAND} Blorple bridge"
  local ver_right="v${BRIDGE_VERSION}"
  local gap=$((inner - ${#title_left} - ${#ver_right} - 1))
  [ "${gap}" -lt 1 ] && gap=1
  local sub_line
  sub_line=" $(ui_truncate "${subtitle}" $((inner - 1)))"
  local sub_pad=$((inner - ${#sub_line}))
  [ "${sub_pad}" -lt 0 ] && sub_pad=0

  printf '\n'
  printf '%s%s%s%s%s\n' "${C_PURPLE}" "${BOX_TL}" "$(ui_repeat "${BOX_H}" $((box_w - 2)))" "${BOX_TR}" "${C_RESET}"

  # One-time quick gradient shimmer (~0.45s total) in animated mode
  if [ "${UI_ANIM}" -eq 1 ]; then
    ui_hide_cursor
    local sweep_colors=("${C_BRAND}" "${C_PURPLE}" "${C_PINK}" "${C_BLUE}" "${C_PURPLE}")
    local c
    for c in "${sweep_colors[@]}"; do
      printf '\r%s%s%s %s%s%s%s%s%s%s %s%s%s' \
        "${C_PURPLE}" "${BOX_V}" "${C_RESET}" \
        "${C_BOLD}${c}" "${title_left}" "${C_RESET}" \
        "$(ui_repeat ' ' "${gap}")" \
        "${C_MUTED}" "${ver_right}" "${C_RESET}" \
        " " "${C_PURPLE}${BOX_V}" "${C_RESET}"
      sleep 0.08
    done
    printf '\n'
    ui_show_cursor
  else
    printf '%s%s%s %s%s%s%s%s%s%s %s%s%s\n' \
      "${C_PURPLE}" "${BOX_V}" "${C_RESET}" \
      "${C_BOLD}${C_PURPLE}" "${title_left}" "${C_RESET}" \
      "$(ui_repeat ' ' "${gap}")" \
      "${C_MUTED}" "${ver_right}" "${C_RESET}" \
      " " "${C_PURPLE}${BOX_V}" "${C_RESET}"
  fi

  printf '%s%s%s %s%s%s%s %s%s%s\n' \
    "${C_PURPLE}" "${BOX_V}" "${C_RESET}" \
    "${C_MUTED}" "${sub_line}" "${C_RESET}" "$(ui_repeat ' ' "${sub_pad}")" \
    "${C_PURPLE}" "${BOX_V}" "${C_RESET}"
  printf '%s%s%s%s%s\n\n' "${C_PURPLE}" "${BOX_BL}" "$(ui_repeat "${BOX_H}" $((box_w - 2)))" "${BOX_BR}" "${C_RESET}"
}

ui_step_done() {
  local label="$1" detail="${2:-}" elapsed="${3:-}"
  local meta=""
  if [ -n "${detail}" ] && [ -n "${elapsed}" ]; then
    meta="${detail} ${elapsed}"
  elif [ -n "${detail}" ]; then
    meta="${detail}"
  elif [ -n "${elapsed}" ]; then
    meta="${elapsed}"
  fi
  if [ -n "${meta}" ]; then
    printf ' %s%s%s %-20s %s%s%s\n' "${C_SUCCESS}" "${SYM_DONE}" "${C_RESET}" "${label}" "${C_MUTED}" "${meta}" "${C_RESET}"
  else
    printf ' %s%s%s %s\n' "${C_SUCCESS}" "${SYM_DONE}" "${C_RESET}" "${label}"
  fi
}

ui_step_warn() {
  local label="$1" detail="${2:-}"
  if [ -n "${detail}" ]; then
    printf ' %s%s%s %s %s%s%s\n' "${C_WARN}" "${SYM_WARN}" "${C_RESET}" "${label}" "${C_MUTED}" "${detail}" "${C_RESET}"
  else
    printf ' %s%s%s %s\n' "${C_WARN}" "${SYM_WARN}" "${C_RESET}" "${label}"
  fi
}

ui_step_fail() {
  local label="$1" detail="${2:-}"
  if [ -n "${detail}" ]; then
    printf ' %s%s%s %s %s%s%s\n' "${C_ERROR}" "${SYM_FAIL}" "${C_RESET}" "${label}" "${C_MUTED}" "${detail}" "${C_RESET}" >&2
  else
    printf ' %s%s%s %s\n' "${C_ERROR}" "${SYM_FAIL}" "${C_RESET}" "${label}" >&2
  fi
}

ui_failure_card() {
  local what="$1" fix="$2"
  printf '\n' >&2
  ui_box "${C_ERROR}" "${SYM_FAIL} Setup stopped" \
    "Failed: ${what}" \
    "Fix:    ${fix}" \
    "Log:    $(ui_shorten_middle "${SETUP_LOG}" 36)" >&2
  printf '\n' >&2
}

ui_success_card() {
  local bridge_line="$1" agents_line="$2" key_line="$3" extra_line="${4:-}"
  local title="${SYM_SPARKLE} You're all set"
  if [ "${UPDATE_MODE}" -eq 1 ]; then
    title="${SYM_SPARKLE} Bridge updated"
  fi

  local card_lines=(
    "Bridge  ${bridge_line}"
    "Agents  ${agents_line}"
    "Key     ${key_line}"
  )
  if [ -n "${extra_line}" ]; then
    card_lines+=("${extra_line}")
  fi

  printf '\n'
  if [ "${UI_ANIM}" -eq 1 ] && [ "$(ui_cols)" -ge 40 ]; then
    ui_hide_cursor
    local sparkle_c
    for sparkle_c in "${C_PURPLE}" "${C_PINK}" "${C_BLUE}"; do
      printf '\r %s%s%s %s\033[K' "${sparkle_c}${C_BOLD}" "${SYM_SPARKLE}" "${C_RESET}" "${title#${SYM_SPARKLE} }"
      sleep 0.10
    done
    printf '\r\033[2K'
    ui_show_cursor
  fi
  ui_box "${C_SUCCESS}" "${title}" "${card_lines[@]}"
}

ui_format_elapsed() {
  local secs="$1"
  local mins=$((secs / 60))
  local rem=$((secs % 60))
  if [ "${mins}" -gt 0 ]; then
    printf '%d:%02d' "${mins}" "${rem}"
  else
    printf '%ds' "${rem}"
  fi
}

ui_spinner_start() {
  local label="$1" log_file="$2"
  if [ "${UI_ANIM}" -ne 1 ]; then
    return 0
  fi
  ui_hide_cursor
  (
    local start_ts now_ts elapsed timer idx=0 nframes=${#SPIN_CHARS} frame last_line cols max_detail
    start_ts="$(date +%s)"
    while true; do
      now_ts="$(date +%s)"
      elapsed=$((now_ts - start_ts))
      timer="$(printf '%d:%02d' $((elapsed / 60)) $((elapsed % 60)))"
      frame="${SPIN_CHARS:$((idx % nframes)):1}"
      cols="$(ui_cols)"
      max_detail=$((cols - 6))
      [ "${max_detail}" -lt 16 ] && max_detail=16

      last_line=""
      if [ -f "${log_file}" ]; then
        last_line="$(awk 'NF { line = $0 } END { print line }' "${log_file}" 2>/dev/null | tr -d '\r' || true)"
      fi

      printf '\r\033[2K %s%s%s %-24s %s%s%s' \
        "${C_PURPLE}" "${frame}" "${C_RESET}" \
        "$(ui_truncate "${label}" 24)" \
        "${C_MUTED}" "${timer}" "${C_RESET}"
      if [ -n "${last_line}" ]; then
        printf '\n\033[2K   %s%s %s%s\033[1A\r' \
          "${C_MUTED}" "${SYM_TREE}" "$(ui_truncate "${last_line}" "${max_detail}")" "${C_RESET}"
      fi
      idx=$((idx + 1))
      sleep 0.12
    done
  ) &
  SPINNER_PID=$!
}

ui_progress() {
  # ui_progress PERCENT BYTES TOTAL_BYTES
  local pct="$1" cur="$2" total="$3"
  [ "${UI_ANIM}" -ne 1 ] && return 0
  local bar_w=20
  local filled=$((pct * bar_w / 100))
  [ "${filled}" -gt "${bar_w}" ] && filled="${bar_w}"
  local empty=$((bar_w - filled))
  local fill_ch="█" empty_ch="░"
  if [ "${UI_ASCII}" -eq 1 ]; then
    fill_ch="#"
    empty_ch="."
  fi
  local size_str=""
  if [ "${total}" -gt 0 ]; then
    size_str="$(awk -v b="${total}" 'BEGIN { printf "%.1f MB", b / 1048576 }')"
  elif [ "${cur}" -gt 0 ]; then
    size_str="$(awk -v b="${cur}" 'BEGIN { printf "%.1f MB", b / 1048576 }')"
  fi
  printf '\r\033[2K   %s%s%s%s %3d%%  %s%s%s' \
    "${C_PURPLE}" "$(ui_repeat "${fill_ch}" "${filled}")" \
    "${C_MUTED}" "$(ui_repeat "${empty_ch}" "${empty}")" \
    "${pct}" "${C_MUTED}" "${size_str}" "${C_RESET}"
}

run_step() {
  # run_step "Label" cmd [args...] -> logs output to SETUP_LOG, preserves exit code
  local label="$1"
  shift
  local start_ts end_ts rc=0
  start_ts="$(date +%s)"
  STEP_LOG="${CONFIG_DIR}/.step.$$.log"
  : > "${STEP_LOG}"
  chmod 600 "${STEP_LOG}" 2>/dev/null || true

  printf '\n--- %s (%s) ---\n' "${label}" "$(date -u '+%Y-%m-%dT%H:%M:%SZ' 2>/dev/null || date)" >> "${SETUP_LOG}"
  ui_spinner_start "${label}" "${STEP_LOG}"

  set +e
  "$@" >> "${STEP_LOG}" 2>&1
  rc=$?
  set -e

  ui_spinner_stop
  cat "${STEP_LOG}" >> "${SETUP_LOG}" 2>/dev/null || true
  rm -f "${STEP_LOG}"
  STEP_LOG=""

  end_ts="$(date +%s)"
  STEP_ELAPSED="$(ui_format_elapsed $((end_ts - start_ts)))"
  return "${rc}"
}

ui_init

# Prompts read from the terminal even when stdin is redirected (e.g. curl | bash).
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

# ---------------------------------------------------------------------------
# Environment detection & proot safety check (B5)
# ---------------------------------------------------------------------------

detect_proot() {
  [ -r /proc/self/status ] || return 1
  local tpid
  tpid="$(awk '/^TracerPid:/ { print $2; exit }' /proc/self/status 2>/dev/null || echo 0)"
  if [ -z "${tpid}" ] || [ "${tpid}" -le 0 ] 2>/dev/null; then
    return 1
  fi
  if [ -r "/proc/${tpid}/comm" ] && grep -qi 'proot' "/proc/${tpid}/comm" 2>/dev/null; then
    return 0
  fi
  if [ -r "/proc/${tpid}/cmdline" ] && tr '\0' ' ' < "/proc/${tpid}/cmdline" 2>/dev/null | grep -qi 'proot'; then
    return 0
  fi
  if [ -r /proc/self/mountinfo ] && grep -Fq '/data/data/com.termux' /proc/self/mountinfo 2>/dev/null; then
    return 0
  fi
  if [ -r /proc/self/mounts ] && grep -Fq '/data/data/com.termux' /proc/self/mounts 2>/dev/null; then
    return 0
  fi
  return 1
}

BACKEND="linux"
DEVICE_NAME="$(hostname 2>/dev/null || echo 'Linux')"

if [ -n "${TERMUX_VERSION:-}" ] || [[ "${PREFIX:-}" == *"com.termux"* ]]; then
  BACKEND="termux"
  DEVICE_NAME="Termux · This phone"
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
    ui_failure_card "Unsupported CPU architecture: ${RAW_ARCH}" "Use an arm64, armv7, or x86_64 Linux/Termux device."
    exit 1
    ;;
esac
IS_64BIT=1
[ "${ARCH}" = "arm" ] && IS_64BIT=0

mkdir -p "${INSTALL_DIR}" "${WORKSPACE_DIR}" "${CONFIG_DIR}"
chmod 700 "${CONFIG_DIR}"
umask 077
touch "${SETUP_LOG}"
chmod 600 "${SETUP_LOG}" 2>/dev/null || true

ui_header

if detect_proot; then
  ui_failure_card \
    "Running inside the Debian proot container" \
    "Exit proot and run this in Termux directly."
  printf 'Run this in Termux, not inside the Debian container.\n' >&2
  exit 1
fi

if [ "${BACKEND}" = "termux" ]; then
  if [ "${TERMUX_APK_RELEASE:-}" = "GOOGLE_PLAY_STORE" ] || [ -f "${PREFIX:-}/etc/termux-play-store" ]; then
    ui_step_warn "Play Store Termux detected" "install Termux from F-Droid or GitHub (blorple.app/code)"
  fi
fi

# ---------------------------------------------------------------------------
# Coding agents: catalogue & interactive picker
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
    codex) echo "ChatGPT" ;;
    claude) echo "Claude" ;;
  esac
}

agent_needs_64bit() {
  case "$1" in agy|opencode|codex|claude) return 0 ;; *) return 1 ;; esac
}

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

ui_pick_agents_numbered() {
  local id i=0 mark any_container=0 any_32bit=0 reply n
  printf ' %sPick your coding agents%s\n' "${C_BOLD}" "${C_RESET}"
  printf ' %sNumbers (e.g. 1 3), a = all, Enter = skip%s\n\n' "${C_MUTED}" "${C_RESET}"
  for id in ${AGENT_IDS}; do
    i=$((i + 1))
    mark=""
    if agent_needs_64bit "${id}" && [ "${IS_64BIT}" -eq 0 ]; then
      mark=" (64-bit only)"
      any_32bit=1
    elif [ "$(agent_runtime "${id}")" = "container" ]; then
      mark="  Debian"
      any_container=1
    fi
    printf '  %d) %-13s %s%s\n' "${i}" "$(agent_name "${id}")" "$(agent_detail "${id}")" "${mark}"
  done
  if [ "${any_container}" -eq 1 ]; then
    printf '\n  %sDebian agents run in a proot container (set up once)%s\n' "${C_MUTED}" "${C_RESET}"
  fi
  if [ "${any_32bit}" -eq 1 ]; then
    printf '  %sThis device is 32-bit, so 64-bit agents cannot run here.%s\n' "${C_MUTED}" "${C_RESET}"
  fi
  printf '\n Select: '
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

ui_pick_agents() {
  # Interactive arrow-key picker reading from /dev/tty (fd 3), with numbers + fallback
  if [ "${UI_ANIM}" -ne 1 ] || ! command -v stty >/dev/null 2>&1; then
    ui_pick_agents_numbered
    return
  fi

  local ids=(agy opencode gemini qwen pi codex claude)
  local ticks=(0 0 0 0 0 0 0)
  local count=${#ids[@]}
  local cursor=0
  local rendered=0

  SAVED_STTY="$(stty -g </dev/tty 2>/dev/null || true)"
  if [ -z "${SAVED_STTY}" ]; then
    ui_pick_agents_numbered
    return
  fi

  printf ' %sPick your coding agents%s\n' "${C_BOLD}" "${C_RESET}"
  printf ' %s↑↓ move · space select · 1-7 · a all · enter done%s\n\n' "${C_MUTED}" "${C_RESET}"

  stty -echo -icanon min 1 time 0 </dev/tty 2>/dev/null || {
    SAVED_STTY=""
    ui_pick_agents_numbered
    return
  }
  ui_hide_cursor

  draw_picker() {
    if [ "${rendered}" -eq 1 ]; then
      printf '\033[%dA' "${count}"
    fi
    local i id name detail tag prefix mark name_c
    for ((i = 0; i < count; i++)); do
      id="${ids[i]}"
      name="$(agent_name "${id}")"
      detail="$(agent_detail "${id}")"
      tag=""
      if agent_needs_64bit "${id}" && [ "${IS_64BIT}" -eq 0 ]; then
        tag=" ${C_MUTED}64-bit${C_RESET}"
      elif [ "$(agent_runtime "${id}")" = "container" ]; then
        tag=" ${C_BLUE}Debian${C_RESET}"
      fi
      if [ "${i}" -eq "${cursor}" ]; then
        prefix=" ${C_PURPLE}${SYM_ARROW}${C_RESET} "
        name_c="${C_BOLD}"
      else
        prefix="   "
        name_c=""
      fi
      if [ "${ticks[i]}" -eq 1 ]; then
        mark="${C_SUCCESS}${SYM_RADIO_ON}${C_RESET}"
      else
        mark="${C_MUTED}${SYM_RADIO_OFF}${C_RESET}"
      fi
      printf '\r\033[2K%s%s %s%-13s%s %s%-13s%s%s\n' \
        "${prefix}" "${mark}" "${name_c}" "${name}" "${C_RESET}" \
        "${C_MUTED}" "${detail}" "${C_RESET}" "${tag}"
    done
    rendered=1
  }

  draw_picker
  local key="" k1="" k2="" idx
  while IFS= read -rsn1 key <&3; do
    if [ -z "${key}" ] || [ "${key}" = $'\n' ] || [ "${key}" = $'\r' ]; then
      break
    elif [ "${key}" = $'\033' ]; then
      IFS= read -rsn1 -t 0.1 k1 <&3 || k1=""
      if [ -z "${k1}" ]; then
        break
      fi
      if [ "${k1}" = "[" ] || [ "${k1}" = "O" ]; then
        IFS= read -rsn1 -t 0.1 k2 <&3 || k2=""
        case "${k2}" in
          A) cursor=$(((cursor - 1 + count) % count)) ;;
          B) cursor=$(((cursor + 1) % count)) ;;
        esac
      fi
    elif [ "${key}" = "k" ] || [ "${key}" = "K" ]; then
      cursor=$(((cursor - 1 + count) % count))
    elif [ "${key}" = "j" ] || [ "${key}" = "J" ]; then
      cursor=$(((cursor + 1) % count))
    elif [ "${key}" = " " ]; then
      if [ "${ticks[cursor]}" -eq 1 ]; then ticks[cursor]=0; else ticks[cursor]=1; fi
    elif [ "${key}" = "a" ] || [ "${key}" = "A" ]; then
      local all_on=1 i
      for ((i = 0; i < count; i++)); do
        if [ "${ticks[i]}" -eq 0 ]; then all_on=0; break; fi
      done
      for ((i = 0; i < count; i++)); do
        if [ "${all_on}" -eq 1 ]; then ticks[i]=0; else ticks[i]=1; fi
      done
    elif [ "${key}" = "q" ] || [ "${key}" = "Q" ]; then
      break
    elif [[ "${key}" =~ ^[1-7]$ ]]; then
      idx=$((key - 1))
      cursor="${idx}"
      if [ "${ticks[idx]}" -eq 1 ]; then ticks[idx]=0; else ticks[idx]=1; fi
    fi
    draw_picker
  done

  stty "${SAVED_STTY}" </dev/tty 2>/dev/null || true
  SAVED_STTY=""
  ui_show_cursor
  printf '\n'

  local i
  for ((i = 0; i < count; i++)); do
    if [ "${ticks[i]}" -eq 1 ]; then
      SELECTED="${SELECTED} ${ids[i]}"
    fi
  done
}

choose_agents() {
  local req raw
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
        ui_step_warn "Unknown agent '${raw}'" "valid: ${AGENT_IDS}"
      fi
    done
    return
  fi

  if [ "${HAS_TTY}" -ne 1 ]; then
    return
  fi

  ui_pick_agents
}

# ---------------------------------------------------------------------------
# Coding agents: runtimes, install & sign-in
# ---------------------------------------------------------------------------

TERMUX_UPGRADED=0
termux_full_upgrade() {
  [ "${TERMUX_UPGRADED}" -eq 1 ] && return 0
  pkg update -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" \
    && (yes || true) | pkg upgrade -y -o Dpkg::Options::="--force-confdef" -o Dpkg::Options::="--force-confold" \
    && TERMUX_UPGRADED=1
}

node_ok() {
  local major
  major="$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || true)"
  [ -n "${major}" ] && [ "${major}" -ge "${NODE_MIN_MAJOR}" ]
}

install_official_node() {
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
  printf 'Downloading Node.js %s...\n' "${ver}"
  curl -fsSL "${base}/${file}" -o "${tmp}/${file}" || { rm -rf "${tmp}"; return 1; }
  expected="$(curl -fsSL "${base}/SHASUMS256.txt" | awk -v f="${file}" '$2 == f { print $1 }')"
  actual="$(sha256sum "${tmp}/${file}" | awk '{ print $1 }')"
  if [ -z "${expected}" ] || [ "${expected}" != "${actual}" ]; then
    printf 'Node.js download failed its SHA-256 check.\n' >&2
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
  printf 'Installed Node.js %s\n' "${ver}"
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
    printf 'Node.js %s+ is not available.\n' "${NODE_MIN_MAJOR}" >&2
    return 1
  fi
  NODE_READY=1
}

npm_global() {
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
    termux_full_upgrade || return 1
    pkg install -y proot-distro || return 1
  fi
  if [ -z "$(container_rootfs)" ]; then
    proot-distro install "${CONTAINER}" || return 1
  fi
  in_container "export DEBIAN_FRONTEND=noninteractive; apt-get update -qq && apt-get install -y -qq curl ca-certificates git >/dev/null" || return 1
  CONTAINER_READY=1
}

ensure_container_node() {
  [ "${CONTAINER_NODE_READY}" -eq 1 ] && return 0
  ensure_container || return 1
  if ! in_container "v=\$(node -p 'process.versions.node.split(\".\")[0]' 2>/dev/null) && [ \"\$v\" -ge ${NODE_MIN_MAJOR} ] && [ -x /usr/local/bin/npm ]" >/dev/null 2>&1; then
    in_container "ARCH=${ARCH}; $(declare -f install_official_node); install_official_node /usr/local/lib/nodejs /usr/local/bin" || return 1
  fi
  CONTAINER_NODE_READY=1
}

install_agent() {
  local id="$1"
  case "${id}" in
    agy)
      if [ -x "${HOME}/.local/bin/agy" ]; then
        return 0
      fi
      curl -fsSL https://antigravity.google/cli/install.sh -o "${CONFIG_DIR}/agy-install.sh" \
        && bash "${CONFIG_DIR}/agy-install.sh"
      local rc=$?
      rm -f "${CONFIG_DIR}/agy-install.sh"
      return "${rc}"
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
        return "${rc}"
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
  local name="$1" value="$2" tmp
  umask 077
  touch "${AGENT_ENV_FILE}"
  tmp="${AGENT_ENV_FILE}.tmp"
  grep -v "^${name}=" "${AGENT_ENV_FILE}" > "${tmp}" 2>/dev/null || true
  printf '%s=%s\n' "${name}" "${value}" >> "${tmp}"
  mv "${tmp}" "${AGENT_ENV_FILE}"
  chmod 600 "${AGENT_ENV_FILE}"
}

claude_cmd() {
  if [ "$(agent_runtime claude)" = "container" ]; then
    in_container "$1"
  else
    PATH="${HOME}/.local/bin:${PATH}" bash -c "$1"
  fi
}

sign_in_agent() {
  local id="$1" key=""
  case "${id}" in
    claude)
      if grep -q '^ANTHROPIC_API_KEY=.' "${AGENT_ENV_FILE}" 2>/dev/null || [ -n "${ANTHROPIC_API_KEY:-}" ]; then
        ui_step_done "Claude Agent key ready"
        return 0
      fi
      if claude_cmd "claude auth status >/dev/null 2>&1"; then
        ui_step_done "Claude Agent signed in"
        return 0
      fi
      [ "${HAS_TTY}" -eq 1 ] || return 0
      if ask " Sign in with your Claude subscription now?" y; then
        printf ' %sOpen the link, sign in, then paste the code.%s\n' "${C_MUTED}" "${C_RESET}"
        local open_url=""
        if [ -x "${PREFIX:-}/bin/termux-open-url" ]; then
          open_url="BROWSER='${PREFIX}/bin/termux-open-url' "
        fi
        claude_cmd "${open_url}claude auth login" || true
        if claude_cmd "claude auth status >/dev/null 2>&1"; then
          ui_step_done "Claude Agent signed in"
          return 0
        fi
      fi
      printf ' Or paste an Anthropic API key (hidden, Enter to skip): '
      read -rs key <&3 || key=""
      printf '\n'
      if [ -n "${key}" ]; then
        save_agent_key ANTHROPIC_API_KEY "${key}"
        ui_step_done "Saved Claude API key" "mode 0600"
      fi
      ;;
    agy)
      PATH="${HOME}/.local/bin:${PATH}" agy login --status >/dev/null 2>&1 && { ui_step_done "Antigravity signed in"; return 0; }
      ask " Sign in to Antigravity with Google now?" y && PATH="${HOME}/.local/bin:${PATH}" agy login || true
      ;;
    codex)
      ask " Sign in to Codex with ChatGPT now?" y || return 0
      if [ "$(agent_runtime codex)" = "container" ]; then
        in_container "codex login --device-auth" || true
      else
        codex login --device-auth || true
      fi
      ;;
  esac
}

sign_in_hint() {
  case "$1" in
    gemini) echo "run: gemini" ;;
    qwen) echo "run: qwen" ;;
    pi) echo "run: pi, then /login" ;;
    opencode) echo "free models ready (opencode auth login for more)" ;;
  esac
}

READY_AGENTS_LABEL="none"

run_agent_setup() {
  local id failed="" done_ids=""
  choose_agents
  if [ -z "${SELECTED// /}" ]; then
    READY_AGENTS_LABEL="none"
    return 0
  fi

  for id in ${SELECTED}; do
    local name
    name="$(agent_name "${id}")"
    if agent_needs_64bit "${id}" && [ "${IS_64BIT}" -eq 0 ]; then
      ui_step_warn "Skipped ${name}" "64-bit only"
      failed="${failed} ${id}"
      continue
    fi
    if agent_installed "${id}"; then
      ui_step_done "${name} ready" "already installed"
      done_ids="${done_ids} ${id}"
    elif run_step "Installing ${name}" install_agent "${id}"; then
      if agent_installed "${id}"; then
        ui_step_done "Installed ${name}" "" "${STEP_ELAPSED}"
        done_ids="${done_ids} ${id}"
      else
        ui_step_warn "${name} installed" "did not start yet; see setup.log"
        failed="${failed} ${id}"
      fi
    else
      ui_step_warn "Could not install ${name}" "retry: blorple agents --agents ${id}"
      failed="${failed} ${id}"
    fi
  done

  for id in ${done_ids}; do
    case "${id}" in agy|codex|claude) sign_in_agent "${id}" ;; esac
  done

  if [ -n "${done_ids// /}" ]; then
    local joined=""
    for id in ${done_ids}; do
      if [ -n "${joined}" ]; then
        joined="${joined}, $(agent_name "${id}")"
      else
        joined="$(agent_name "${id}")"
      fi
    done
    READY_AGENTS_LABEL="${joined}"
  else
    READY_AGENTS_LABEL="none"
  fi

  for id in ${done_ids}; do
    case "${id}" in
      gemini|qwen|pi|opencode)
        printf '   %s%s %s: %s%s\n' "${C_MUTED}" "${SYM_TREE}" "$(agent_name "${id}")" "$(sign_in_hint "${id}")" "${C_RESET}"
        ;;
    esac
  done
  if [ -n "${failed// /}" ]; then
    ui_step_warn "Not set up:" "${failed# }"
  fi
  return 0
}

print_next_and_help() {
  local blorple_bin="${INSTALL_DIR}/blorple"
  if [ "${BACKEND}" = "termux" ]; then
    printf '\n Bridge is running. Next time, open Termux and type:\n'
  else
    printf '\n Bridge is running. Next time, type:\n'
  fi
  printf '   %sblorple start%s\n\n' "${C_BOLD}${C_SUCCESS}" "${C_RESET}"
  if [ -x "${blorple_bin}" ]; then
    if [ "${UI_PLAIN}" -eq 1 ]; then
      "${blorple_bin}" help --plain
    else
      "${blorple_bin}" help
    fi
  fi
}

# ---------------------------------------------------------------------------
# Agents-only mode: leave the bridge as it is
# ---------------------------------------------------------------------------

if [ "${AGENTS_ONLY}" -eq 1 ]; then
  set +e
  run_agent_setup
  set -e
  printf '\n %s%s%s Done. Open Code in Blorple to use your agents.\n' "${C_SUCCESS}" "${SYM_DONE}" "${C_RESET}"
  print_next_and_help
  exit 0
fi

# Ask about coding agents first, before the installation steps.
if [ "${SKIP_AGENTS}" -eq 0 ] && [ -z "${AGENTS_REQUEST}" ] && [ "${HAS_TTY}" -eq 1 ]; then
  choose_agents
  AGENTS_REQUEST="$(printf '%s' "${SELECTED}" | sed 's/^ *//')"
  [ -n "${AGENTS_REQUEST}" ] || AGENTS_REQUEST="none"
  SELECTED=""
fi

# ---------------------------------------------------------------------------
# Step 1: Check phone / environment & prerequisites
# ---------------------------------------------------------------------------

install_prereqs() {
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
}

if run_step "Checking your phone" install_prereqs; then
  ui_step_done "Checked your phone" "${BACKEND} · ${ARCH}"
else
  ui_step_warn "Checked your phone" "${BACKEND} · ${ARCH}"
fi

# ---------------------------------------------------------------------------
# Step 2: Download & SHA-256 verify blorple-bridge binary + blorple symlink
# ---------------------------------------------------------------------------

# Termux runs on Android itself, where the Linux build is stopped by the system
# as soon as it looks for a program. The Linux Terminal app is a real Linux.
BIN_OS="linux"
[ "${BACKEND}" = "termux" ] && BIN_OS="android"
BIN_NAME="blorple-bridge-${BIN_OS}-${ARCH}"
BIN_PATH="${INSTALL_DIR}/blorple-bridge"
SYMLINK_PATH="${INSTALL_DIR}/blorple"
TMP_BIN="${CONFIG_DIR}/${BIN_NAME}.tmp"
TMP_SUMS="${CONFIG_DIR}/SHA256SUMS.bridge"
TMP_HEADERS="${CONFIG_DIR}/.download.headers"

file_size_bytes() {
  local p="$1"
  if [ ! -f "${p}" ]; then
    printf '0'
    return
  fi
  wc -c < "${p}" 2>/dev/null | tr -d '[:space:]' || printf '0'
}

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  elif command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" | awk '{print $1}'
  else
    return 1
  fi
}

download_and_verify() {
  local base_url="$1"
  local start_ts end_ts rc=0 total=0 cur=0 pct=0
  rm -f "${TMP_BIN}" "${TMP_SUMS}" "${TMP_HEADERS}"
  start_ts="$(date +%s)"

  if [ "${UI_ANIM}" -eq 1 ]; then
    ui_hide_cursor
    curl -fsSL -D "${TMP_HEADERS}" "${base_url}/${BIN_NAME}" -o "${TMP_BIN}" 2>>"${SETUP_LOG}" &
    local dl_pid=$!
    while kill -0 "${dl_pid}" 2>/dev/null; do
      if [ "${total}" -eq 0 ] && [ -f "${TMP_HEADERS}" ]; then
        total="$(awk 'BEGIN{IGNORECASE=1} /^Content-Length:/ { val=$2 } END { gsub(/[^0-9]/, "", val); print val+0 }' "${TMP_HEADERS}" 2>/dev/null || echo 0)"
      fi
      cur="$(file_size_bytes "${TMP_BIN}")"
      if [ "${total}" -gt 0 ]; then
        pct=$((cur * 100 / total))
        [ "${pct}" -gt 99 ] && pct=99
        ui_progress "${pct}" "${cur}" "${total}"
      fi
      sleep 0.10
    done
    set +e
    wait "${dl_pid}"
    rc=$?
    set -e
    if [ "${rc}" -eq 0 ]; then
      cur="$(file_size_bytes "${TMP_BIN}")"
      ui_progress 100 "${cur}" "${cur}"
      printf '\n'
    else
      printf '\r\033[2K'
    fi
    ui_show_cursor
    [ "${rc}" -eq 0 ] || return 1
  else
    if ! curl -fsSL "${base_url}/${BIN_NAME}" -o "${TMP_BIN}" 2>>"${SETUP_LOG}"; then
      return 1
    fi
  fi

  if ! curl -fsSL "${base_url}/SHA256SUMS.bridge" -o "${TMP_SUMS}" 2>>"${SETUP_LOG}"; then
    rm -f "${TMP_BIN}" "${TMP_HEADERS}"
    return 1
  fi

  local expected_sha actual_sha
  expected_sha="$(grep -E "[[:space:]]${BIN_NAME}\$" "${TMP_SUMS}" | awk '{print $1}' | head -n1 | tr -d '\r' || true)"
  actual_sha="$(sha256_of "${TMP_BIN}" || true)"
  if [ -z "${expected_sha}" ] || [ "${expected_sha}" != "${actual_sha}" ]; then
    rm -f "${TMP_BIN}" "${TMP_SUMS}" "${TMP_HEADERS}"
    printf 'SHA-256 verification failed from %s (expected=%s actual=%s)\n' "${base_url}" "${expected_sha}" "${actual_sha}" >> "${SETUP_LOG}"
    return 2
  fi

  mv "${TMP_BIN}" "${BIN_PATH}"
  chmod 755 "${BIN_PATH}"
  ln -sf "${BIN_PATH}" "${SYMLINK_PATH}"
  rm -f "${TMP_SUMS}" "${TMP_HEADERS}"

  end_ts="$(date +%s)"
  DOWNLOAD_ELAPSED="$(ui_format_elapsed $((end_ts - start_ts)))"
  return 0
}

DOWNLOAD_ELAPSED=""
if download_and_verify "${PRIMARY_BASE}"; then
  ui_step_done "Downloaded bridge" "SHA-256 ok" "${DOWNLOAD_ELAPSED}"
elif download_and_verify "${RELEASE_BASE}"; then
  ui_step_done "Downloaded bridge" "SHA-256 ok" "${DOWNLOAD_ELAPSED}"
elif [ -x "${BIN_PATH}" ]; then
  ln -sf "${BIN_PATH}" "${SYMLINK_PATH}"
  ui_step_warn "Using local bridge" "${BIN_PATH}"
else
  ui_step_fail "Downloaded bridge" "download or SHA-256 check failed"
  ui_failure_card \
    "Could not download ${BIN_NAME}" \
    "Check internet access and run setup again."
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
  # Termux has no ~/.local/bin on PATH, and .bashrc cannot change the shell
  # that ran setup. $PREFIX/bin is on PATH, so `blorple` works straight away.
  local prefix_link="${PREFIX:-}/bin/blorple"
  if [ "${BACKEND}" = "termux" ] && [ -n "${PREFIX:-}" ] && [ -d "${PREFIX}/bin" ] \
    && { [ -L "${prefix_link}" ] || [ ! -e "${prefix_link}" ]; }; then
    ln -sf "${BIN_PATH}" "${prefix_link}" 2>>"${SETUP_LOG}" || true
  fi
}
ensure_local_bin_on_path

# ---------------------------------------------------------------------------
# Step 3: Access key (mode 600, never logged or passed on argv) + config.json
# ---------------------------------------------------------------------------

ensure_token_file() {
  if [ -s "${TOKEN_FILE}" ]; then
    chmod 600 "${TOKEN_FILE}"
    TOKEN="$(tr -d '[:space:]' < "${TOKEN_FILE}")"
  else
    if command -v openssl >/dev/null 2>&1; then
      TOKEN="blrp_$(openssl rand -hex 32)"
    else
      TOKEN="blrp_$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')"
    fi
    local tmp_tok="${CONFIG_DIR}/.token.$$.tmp"
    umask 077
    printf '%s\n' "${TOKEN}" > "${tmp_tok}"
    chmod 600 "${tmp_tok}"
    mv "${tmp_tok}" "${TOKEN_FILE}"
  fi
}

json_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

write_bridge_config() {
  local tmp_cfg="${CONFIG_DIR}/.config.$$.tmp"
  umask 077
  printf '{\n  "port": %s,\n  "workspace": "%s",\n  "backend": "%s",\n  "version": "%s"\n}\n' \
    "${PORT}" \
    "$(json_escape "${WORKSPACE_DIR}")" \
    "$(json_escape "${BACKEND}")" \
    "$(json_escape "${BRIDGE_VERSION}")" \
    > "${tmp_cfg}"
  chmod 600 "${tmp_cfg}"
  mv "${tmp_cfg}" "${CONFIG_FILE}"
}

TOKEN=""
ensure_token_file
MASKED_TOKEN="$(mask_token "${TOKEN}")"
write_bridge_config
ui_step_done "Access key ready" "${MASKED_TOKEN}"

# ---------------------------------------------------------------------------
# Step 4: Coding agents (before bridge restart so Blorple PTY stays open)
# ---------------------------------------------------------------------------

if [ "${SKIP_AGENTS}" -eq 0 ]; then
  set +e
  run_agent_setup
  set -e
fi

# ---------------------------------------------------------------------------
# Step 5: Start / restart bridge without putting token on any command line
# ---------------------------------------------------------------------------

restart_bridge() {
  if [ "${BACKEND}" = "termux" ] && command -v termux-wake-lock >/dev/null 2>&1; then
    termux-wake-lock >/dev/null 2>&1 || true
  fi

  local rc_file="${CONFIG_DIR}/.restart.$$.rc"
  rm -f "${rc_file}"

  # Run restart in its own session so upgrading from a running 1.2.3 bridge
  # inside a Blorple terminal completes even after the old bridge closes that PTY.
  # Token is read from TOKEN_FILE inside the bridge; never placed on argv.
  local helper='
    "$1" restart --port "$2" --workspace "$3" --backend "$4" --config-dir "$5" --plain >>"$6" 2>&1
    printf "%s\n" "$?" > "$7"
  '
  if command -v setsid >/dev/null 2>&1; then
    setsid bash -c "${helper}" blorple-restart \
      "${BIN_PATH}" "${PORT}" "${WORKSPACE_DIR}" "${BACKEND}" "${CONFIG_DIR}" "${SETUP_LOG}" "${rc_file}" \
      < /dev/null > /dev/null 2>&1 &
    local spid=$!
    wait "${spid}" 2>/dev/null || true
    local tries=0
    while [ ! -s "${rc_file}" ] && [ "${tries}" -lt 80 ]; do
      sleep 0.25
      tries=$((tries + 1))
    done
  else
    bash -c "${helper}" blorple-restart \
      "${BIN_PATH}" "${PORT}" "${WORKSPACE_DIR}" "${BACKEND}" "${CONFIG_DIR}" "${SETUP_LOG}" "${rc_file}"
  fi

  local rc=1
  if [ -s "${rc_file}" ]; then
    rc="$(tr -d '[:space:]' < "${rc_file}")"
    rm -f "${rc_file}"
  fi
  return "${rc}"
}

if run_step "Starting bridge" restart_bridge; then
  ui_step_done "Bridge running" "127.0.0.1:${PORT}"
else
  ui_step_fail "Bridge running" "failed to start on 127.0.0.1:${PORT}"
  ui_failure_card \
    "Bridge did not start on 127.0.0.1:${PORT}" \
    "Run: blorple doctor  (or check blorple logs)"
  exit 1
fi

# ---------------------------------------------------------------------------
# Step 6: Pair with Blorple (skipped during --update)
# ---------------------------------------------------------------------------

OPENED_APP=0
if [ "${UPDATE_MODE}" -eq 0 ]; then
  ENCODED_NAME="$(printf '%s' "${DEVICE_NAME}" | sed 's/ /%20/g; s/·/%C2%B7/g')"
  PAIR_URI="blorple://pair?host=127.0.0.1&port=${PORT}&token=${TOKEN}&backend=${BACKEND}&name=${ENCODED_NAME}"

  if [ "${BACKEND}" = "termux" ] && command -v termux-open-url >/dev/null 2>&1; then
    if termux-open-url "${PAIR_URI}" >/dev/null 2>&1; then
      OPENED_APP=1
      ui_step_done "Opened Blorple"
    else
      ui_step_warn "Could not open Blorple" "use manual pairing below"
    fi
  else
    ui_step_warn "Manual pairing needed" "auto-open unavailable here"
  fi
  # Clear raw token from shell variables once deep-link handoff is finished.
  PAIR_URI=""
fi
TOKEN=""

# ---------------------------------------------------------------------------
# Step 7: Success card, optional manual pairing fallback, and `blorple help`
# ---------------------------------------------------------------------------

BATTERY_TIP=""
if [ "${BACKEND}" = "termux" ]; then
  BATTERY_TIP="Tip: set Termux battery to Unrestricted"
fi

ui_success_card \
  "running on 127.0.0.1:${PORT}" \
  "${READY_AGENTS_LABEL}" \
  "${MASKED_TOKEN} (hidden)" \
  "${BATTERY_TIP}"

if [ "${UPDATE_MODE}" -eq 0 ] && [ "${OPENED_APP}" -eq 0 ]; then
  printf '\n %sManual pairing%s\n' "${C_BOLD}" "${C_RESET}"
  printf '   Host  127.0.0.1\n'
  printf '   Port  %s\n' "${PORT}"
  printf '   Key   %s %s(run: blorple pair --show-key)%s\n' "${MASKED_TOKEN}" "${C_MUTED}" "${C_RESET}"
fi

print_next_and_help
