# shellcheck shell=bash
# Output functions for setup.sh and lib/configs.sh. Source this file.
# Each section prints its heading only when it has a row.
# Warnings are collected and printed together at the end.

WARNINGS=0 WARN_TEXT="" PENDING_SECTION=""

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# The ~ in the output is text for the user, not a path to expand.
# shellcheck disable=SC2088
short() {
  case $1 in
    "$HOME") printf '~' ;;
    "$HOME"/*) printf '~/%s' "${1#"$HOME"/}" ;;
    *) printf '%s' "$1" ;;
  esac
}
section() { PENDING_SECTION=$1; }
flush_section() {
  [ -n "$PENDING_SECTION" ] || return 0
  printf '\n%s\n' "$PENDING_SECTION"
  PENDING_SECTION=""
}
# row LABEL TEXT: LABEL is a path or a short word.
row() { flush_section; printf '  %-14s  %s\n' "$(short "$1")" "$2"; }
note() { flush_section; printf '  %s\n' "$*"; }
warn() { WARN_TEXT="${WARN_TEXT}  ! $*"$'\n'; WARNINGS=$((WARNINGS + 1)); }
print_warnings() {
  [ "$WARNINGS" -gt 0 ] || return 0
  printf '\nWarnings\n%s' "$WARN_TEXT"
}
