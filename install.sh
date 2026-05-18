#!/usr/bin/env bash
# deep-teach installer (macOS / Linux / WSL)
#
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/NewTurn2017/deep-teach/main/install.sh | bash
#
# Env overrides:
#   DEEP_TEACH_BRANCH=main           # which branch/tag to install
#   DEEP_TEACH_DIR=$HOME/.claude/... # force install location (single target)
#   DEEP_TEACH_NO_CLIPBOARD=1        # skip copying SKILL.md to clipboard
#   DEEP_TEACH_DRY_RUN=1             # show what would happen, don't write

set -euo pipefail

REPO="NewTurn2017/deep-teach"
BRANCH="${DEEP_TEACH_BRANCH:-main}"

# ---- colors ----------------------------------------------------------------
if [ -t 1 ] && command -v tput >/dev/null 2>&1 && [ "$(tput colors 2>/dev/null || echo 0)" -ge 8 ]; then
  BOLD=$(tput bold); DIM=$(tput dim); RED=$(tput setaf 1)
  GREEN=$(tput setaf 2); YELLOW=$(tput setaf 3); BLUE=$(tput setaf 4)
  CYAN=$(tput setaf 6); RESET=$(tput sgr0)
else
  BOLD=""; DIM=""; RED=""; GREEN=""; YELLOW=""; BLUE=""; CYAN=""; RESET=""
fi

say()  { printf "%s\n" "$*"; }
info() { printf "%s%s%s %s\n" "$BLUE" "›" "$RESET" "$*"; }
ok()   { printf "%s%s%s %s\n" "$GREEN" "✓" "$RESET" "$*"; }
warn() { printf "%s%s%s %s\n" "$YELLOW" "!" "$RESET" "$*"; }
err()  { printf "%s%s%s %s\n" "$RED" "✗" "$RESET" "$*" >&2; }
hdr()  { printf "\n%s%s%s\n" "$BOLD" "$*" "$RESET"; }

# ---- banner ----------------------------------------------------------------
cat <<BANNER

${BOLD}${CYAN}deep-teach${RESET}  ${DIM}— 가르치는 AI 코딩 도우미${RESET}
${DIM}https://github.com/${REPO}${RESET}

BANNER

# ---- prerequisites ---------------------------------------------------------
need() {
  command -v "$1" >/dev/null 2>&1 || { err "$1 명령이 필요해요. 먼저 설치해주세요."; exit 1; }
}
need curl
need tar
need mktemp

# ---- download --------------------------------------------------------------
TMP="$(mktemp -d 2>/dev/null || mktemp -d -t deep-teach)"
trap 'rm -rf "$TMP"' EXIT

ARCHIVE_URL="https://codeload.github.com/${REPO}/tar.gz/refs/heads/${BRANCH}"
info "다운로드 중 (${BRANCH})..."
if ! curl -fsSL "$ARCHIVE_URL" | tar -xz -C "$TMP" --strip-components=1; then
  err "다운로드 실패. URL: $ARCHIVE_URL"
  err "브랜치/태그가 맞는지 확인해주세요."
  exit 1
fi
ok "다운로드 완료"

SRC="$TMP"
[ -f "$SRC/SKILL.md" ] || { err "다운로드된 아카이브에서 SKILL.md를 찾을 수 없어요."; exit 1; }

# ---- detect targets --------------------------------------------------------
OS="$(uname -s)"
declare -a TARGETS=()
declare -a LABELS=()
declare -a DESKTOP_HINTS=()

add_target() {
  local label="$1" path="$2"
  TARGETS+=("$path")
  LABELS+=("$label")
}

if [ -n "${DEEP_TEACH_DIR:-}" ]; then
  add_target "Custom (\$DEEP_TEACH_DIR)" "$DEEP_TEACH_DIR"
else
  # Claude Code (CLI)
  if [ -d "$HOME/.claude" ]; then
    add_target "Claude Code (CLI)" "$HOME/.claude/skills/deep-teach"
  fi
  # Codex CLI
  if [ -d "$HOME/.codex" ]; then
    add_target "Codex CLI" "$HOME/.codex/skills/deep-teach"
  fi

  # Desktop apps — no native skills folder, just hint
  case "$OS" in
    Darwin)
      [ -d "$HOME/Library/Application Support/Claude" ] && \
        DESKTOP_HINTS+=("Claude Desktop (macOS)")
      [ -d "$HOME/Library/Application Support/ChatGPT" ] && \
        DESKTOP_HINTS+=("ChatGPT Desktop (macOS)")
      ;;
    Linux|*)
      # WSL bridge to Windows AppData if available
      WIN_APPDATA="${APPDATA:-}"
      if [ -n "$WIN_APPDATA" ]; then
        [ -d "$WIN_APPDATA/Claude" ] && DESKTOP_HINTS+=("Claude Desktop (Windows via WSL)")
      fi
      ;;
  esac
fi

if [ "${#TARGETS[@]}" -eq 0 ] && [ "${#DESKTOP_HINTS[@]}" -eq 0 ]; then
  warn "Claude Code, Codex CLI, Claude/ChatGPT Desktop 어느 것도 감지하지 못했어요."
  warn "수동 설치하시려면 README의 'Manual install' 섹션을 보세요."
  warn "또는 DEEP_TEACH_DIR=/path/to/dest 로 강제 지정 가능합니다."
  exit 2
fi

# ---- install ---------------------------------------------------------------
hdr "설치 위치"
if [ "${#TARGETS[@]}" -gt 0 ]; then
  for i in "${!TARGETS[@]}"; do
    printf "  %s%s%s  →  %s\n" "$CYAN" "${LABELS[$i]}" "$RESET" "${TARGETS[$i]}"
  done
fi
if [ "${#DESKTOP_HINTS[@]}" -gt 0 ]; then
  for hint in "${DESKTOP_HINTS[@]}"; do
    printf "  %s%s%s  →  ${DIM}수동 안내 (자동 폴더 없음)${RESET}\n" "$YELLOW" "$hint" "$RESET"
  done
fi

if [ -n "${DEEP_TEACH_DRY_RUN:-}" ]; then
  warn "DRY RUN: 실제로 복사하지 않았습니다."
  exit 0
fi

echo
if [ "${#TARGETS[@]}" -gt 0 ]; then
for i in "${!TARGETS[@]}"; do
  TGT="${TARGETS[$i]}"
  LBL="${LABELS[$i]}"

  if [ -d "$TGT" ] && [ "$(ls -A "$TGT" 2>/dev/null)" ]; then
    BACKUP="${TGT}.bak.$(date +%Y%m%d-%H%M%S)"
    info "${LBL}: 기존 설치 백업 → ${BACKUP}"
    mv "$TGT" "$BACKUP"
  fi

  mkdir -p "$(dirname "$TGT")"
  cp -R "$SRC" "$TGT"
  # strip local-only stuff
  rm -rf "$TGT/.git" "$TGT/.git.bak" "$TGT/install.sh" "$TGT/install.ps1" 2>/dev/null || true
  ok "${LBL} 설치 완료"
done
fi

# ---- desktop guidance ------------------------------------------------------
if [ "${#DESKTOP_HINTS[@]}" -gt 0 ]; then
  hdr "Desktop 앱 사용 안내"
  cat <<EOF
${DIM}Desktop 앱은 OS 레벨 'skills 폴더'를 자동 로드하지 않아서
SKILL.md 본문을 Project / Custom Instructions에 붙여넣어야 동작해요.${RESET}

  1. Claude Desktop:  메뉴 → ${BOLD}Projects → 새 Project${RESET} → 'Custom Instructions'
  2. ChatGPT Desktop: ${BOLD}Settings → Personalization → Custom Instructions${RESET}
  3. 아래 파일 내용을 통째로 붙여넣으세요:

     ${BOLD}${SRC}/SKILL.md${RESET}
EOF

  if [ -z "${DEEP_TEACH_NO_CLIPBOARD:-}" ]; then
    if command -v pbcopy >/dev/null 2>&1; then
      pbcopy < "$SRC/SKILL.md" && ok "SKILL.md 본문을 클립보드에 복사했습니다. 그대로 붙여넣으세요."
    elif command -v wl-copy >/dev/null 2>&1; then
      wl-copy < "$SRC/SKILL.md" && ok "SKILL.md를 wl-copy로 클립보드에 복사했습니다."
    elif command -v xclip >/dev/null 2>&1; then
      xclip -selection clipboard < "$SRC/SKILL.md" && ok "SKILL.md를 xclip으로 클립보드에 복사했습니다."
    else
      warn "클립보드 도구를 못 찾았어요(pbcopy/wl-copy/xclip). 위 경로의 파일을 직접 열어 복사하세요."
    fi
  fi
fi

# ---- next steps ------------------------------------------------------------
hdr "다음 단계"
say "  ${GREEN}1.${RESET} Claude Code / Codex CLI를 새 세션으로 다시 켜면 스킬이 자동 인식됩니다."
say "  ${GREEN}2.${RESET} 켜고 끄는 명령: ${CYAN}'딥티치 켜줘'${RESET} / ${CYAN}'딥티치 꺼줘'${RESET}"
say "  ${GREEN}3.${RESET} 강도 조절: ${CYAN}'압축 모드'${RESET} (Mini만) / ${CYAN}'Enhanced로 자세히'${RESET}"
say ""
say "${DIM}문서: https://github.com/${REPO}${RESET}"
say ""
