#!/usr/bin/env bash
# Tests for setup.sh doctor. Each test runs in a temporary HOME, with fake
# dscl, getent, and gh commands first on PATH.
# Run: tests/setup_test.sh. The options are in tests/lib.sh.

# check runs its first argument with eval, so the single quotes are on
# purpose, and variables that only check uses are not unused.
# shellcheck disable=SC2016,SC2034

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

ORIG_PATH=$PATH

setup() {
  T=$(mktemp -d)
  T=$(cd "$T" && pwd -P)
  export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config"
  unset MBC_DIR GIT_CONFIG_GLOBAL
  export FAKE_SHELL=/bin/zsh FAKE_GH_STATUS=0
  mkdir -p "$HOME/.ssh" "$T/bin"
  printf '[user]\n\tname = Test User\n\temail = test@example.com\n' > "$HOME/.gitconfig"
  touch "$HOME/.ssh/id_ed25519"
  printf '#!/bin/sh\nprintf "UserShell: %%s\\n" "$FAKE_SHELL"\n' > "$T/bin/dscl"
  printf '#!/bin/sh\nprintf "me:x:1000:1000::/home/me:%%s\\n" "$FAKE_SHELL"\n' > "$T/bin/getent"
  printf '#!/bin/sh\nexit "$FAKE_GH_STATUS"\n' > "$T/bin/gh"
  chmod +x "$T/bin/"*
  export PATH="$T/bin:$ORIG_PATH"
}

teardown() { keep_output; rm -rf "$T"; export PATH=$ORIG_PATH; }

# snapshot: each file in HOME with its checksum.
snapshot() { (cd "$HOME" && find . -type f -exec cksum {} + | sort); }

test_doctor_all_done() {
  setup
  setup_sh configs --yes --modules "zsh git vim" --set GREETING=0
  check 'setup_sh doctor' "doctor exit 1 with each step done"
  for step in shell configs git ssh github; do
    check 'grep -q "^  $step  *done: " "$T/out"' "$step is not done"
  done
  check 'grep -q "match the clone" "$T/out"' "no configs details"
  check 'grep -q "^Each step is done" "$T/out"' "no summary"
  teardown
}

test_doctor_finds_each_problem() {
  setup
  export FAKE_SHELL=/bin/bash FAKE_GH_STATUS=1
  rm "$HOME/.ssh/id_ed25519"
  git config --global --unset user.email
  check '! setup_sh doctor' "doctor exit 0 with problems"
  check 'grep -q "shell  *needs action: the login shell is /bin/bash" "$T/out"' "shell problem not found"
  check 'grep -q "configs  *needs action" "$T/out"' "configs problem not found"
  check 'grep -q "git  *needs action: user.email not set" "$T/out"' "git problem not found"
  check 'grep -q "ssh  *needs action: no key at ~/.ssh/id_ed25519" "$T/out"' "ssh problem not found"
  check 'grep -q "github  *needs action: not logged in" "$T/out"' "github problem not found"
  check 'grep -q "^5 steps need action" "$T/out"' "wrong count"
  teardown
}

test_doctor_changes_nothing() {
  setup
  setup_sh configs --yes --modules "zsh git vim"
  snapshot > "$T/before"
  setup_sh doctor --modules "zsh git vim tmux ssh skills" --diff
  check '[ "$(snapshot)" = "$(cat "$T/before")" ]' "doctor changed a file in HOME"
  check '[ ! -e "$HOME/.tmux.conf" ]' "doctor created .tmux.conf"
  teardown
}

test_doctor_uses_the_options() {
  setup
  setup_sh configs --yes --modules "zsh git vim"
  check '! setup_sh doctor --modules "zsh git vim tmux"' "doctor exit 0 for a new module"
  check 'grep -q "~/.tmux.conf  *create the file with the block" "$T/out"' "new module not planned"
  setup_sh doctor --set SSH_KEY='~/.ssh/id_other'
  check 'grep -q "ssh  *needs action: no key at ~/.ssh/id_other" "$T/out"' "SSH_KEY override not used"
  teardown
}

test_doctor_rejects_yes() {
  setup
  check '! setup_sh doctor --yes' "doctor accepted --yes"
  check 'grep -q "only with configs and uninstall" "$T/out"' "no reason for the error"
  teardown
}

run_tests
