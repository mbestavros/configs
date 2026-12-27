# shellcheck shell=bash
# Shared helpers for the tests. Source this file.
#   MBC_REQUIRE_ALL=1   Fail, not skip, when a tool or plugin is missing.
#   MBC_TEST_BASH=PATH  Run setup.sh with this bash, e.g. /bin/bash.

set -uo pipefail

REPO_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)
SETUP="$REPO_DIR/setup.sh"
PASS=0 FAIL=0 SKIP=0
LAST_OUT=$(mktemp)
trap 'rm -f "$LAST_OUT"' EXIT

fail() { printf '    FAIL: %s\n' "$*"; FAIL=$((FAIL + 1)); }
ok() { PASS=$((PASS + 1)); }
check() { if eval "$1"; then ok; else fail "$2"; fi; }

# skip REASON: report a skipped test. With MBC_REQUIRE_ALL=1, fail instead.
skip() {
  if [ "${MBC_REQUIRE_ALL:-0}" = 1 ]; then fail "$1 (MBC_REQUIRE_ALL=1)"
  else printf '    skip: %s\n' "$1"; SKIP=$((SKIP + 1))
  fi
}
# need TOOL...: return 1 and skip if a tool is missing.
need() {
  local t
  for t in "$@"; do
    command -v "$t" >/dev/null || { skip "$t is not installed"; return 1; }
  done
}

# Each test writes the output of its last command to $T/out. teardown keeps
# it, so that run_tests can show it for a failed test.
keep_output() { cp "$T/out" "$LAST_OUT" 2>/dev/null || : > "$LAST_OUT"; }

# setup_sh ARG...: run setup.sh. A test gives answers through a pipe. With no
# pipe, the input is empty, so that setup never waits or makes a change.
setup_sh() {
  if [ -p /dev/stdin ]; then ${MBC_TEST_BASH:+"$MBC_TEST_BASH"} "$SETUP" "$@" >"$T/out" 2>&1
  else ${MBC_TEST_BASH:+"$MBC_TEST_BASH"} "$SETUP" "$@" >"$T/out" 2>&1 </dev/null
  fi
}
engine() { ${MBC_TEST_BASH:-bash} "$REPO_DIR/lib/configs.sh" "$@" >"$T/out" 2>&1; }

run_tests() {
  local t before
  # The other bash expands $BASH_VERSION, so the single quotes are on purpose.
  # shellcheck disable=SC2016
  [ -z "${MBC_TEST_BASH:-}" ] || printf 'setup.sh runs with %s\n' "$("$MBC_TEST_BASH" -c 'echo "$BASH_VERSION"')"
  for t in $(declare -F | awk '{print $3}' | grep '^test_'); do
    printf '%s\n' "$t"
    before=$FAIL
    $t
    [ "$FAIL" = "$before" ] || sed 's/^/      | /' "$LAST_OUT"
  done
  printf '\n%d passed, %d failed, %d skipped\n' "$PASS" "$FAIL" "$SKIP"
  [ "$FAIL" = 0 ]
}
