#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
# Studia — fonctions partagées par compile.sh et run.sh
# =============================================================================

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
  C_RESET=$'\033[0m'
  C_BLUE=$'\033[1;34m'
  C_YELLOW=$'\033[1;33m'
  C_RED=$'\033[1;31m'
  C_GREEN=$'\033[1;32m'
else
  C_RESET=""
  C_BLUE=""
  C_YELLOW=""
  C_RED=""
  C_GREEN=""
fi

log() {
  printf '\n%s==>%s %s\n' "$C_BLUE" "$C_RESET" "$*"
}

warn() {
  printf '%s[avertissement]%s %s\n' "$C_YELLOW" "$C_RESET" "$*" >&2
}

die() {
  printf '%s[erreur]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2
  exit 1
}

success() {
  printf '%s[ok]%s %s\n' "$C_GREEN" "$C_RESET" "$*"
}

is_true() {
  case "${1:-}" in
    1|true|TRUE|yes|YES|on|ON) return 0 ;;
    *) return 1 ;;
  esac
}

need_cmd() {
  command -v "$1" >/dev/null 2>&1
}

# Affiche le chemin de l'ISO la plus récente d'un dossier.
find_latest_iso() {
  local dir="$1"
  [ -d "$dir" ] || return 1
  find "$dir" -maxdepth 1 -type f -name '*.iso' -printf '%T@ %p\n' 2>/dev/null \
    | sort -nr \
    | head -n 1 \
    | cut -d' ' -f2-
}
