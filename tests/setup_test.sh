#!/usr/bin/env bash
# Tests for the guided setup and doctor. Each test runs in a temporary HOME,
# with fake dscl, getent, chsh, gh, ssh-keygen, and sudo first on PATH. The
# prerequisite tests also fake uname and xcode-select. The fakes keep their
# state in files in $T/state.
# Run: tests/setup_test.sh. The options are in tests/lib.sh.

# check runs its first argument with eval, so the single quotes are on
# purpose, and variables that only check uses are not unused.
# shellcheck disable=SC2016,SC2034

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

ORIG_PATH=$PATH

# fake NAME BODY: write a fake command. BODY can use $S, the state folder.
fake() { printf '#!/bin/sh\nS=%s\n%s\n' "$T/state" "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }

setup() {
  T=$(mktemp -d)
  T=$(cd "$T" && pwd -P)
  export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" MBC_SHELLS_FILE="$T/shells"
  unset MBC_DIR GIT_CONFIG_GLOBAL
  mkdir -p "$HOME/.ssh" "$T/bin" "$T/state"
  printf '[user]\n\tname = Test User\n\temail = test@example.com\n' > "$HOME/.gitconfig"
  touch "$HOME/.ssh/id_ed25519" "$T/state/gh"
  # The default LOGIN_SHELL.
  ZSH_PATH=/bin/zsh
  printf '%s\n' "$ZSH_PATH" > "$T/state/shell"
  printf '/bin/sh\n%s\n' "$ZSH_PATH" > "$T/shells"
  fake dscl 'printf "UserShell: %s\n" "$(cat "$S/shell")"'
  fake getent 'printf "me:x:1000:1000::/home/me:%s\n" "$(cat "$S/shell")"'
  fake chsh 'printf "%s\n" "$2" > "$S/shell"'
  fake gh 'case $1 in auth) case $2 in status) [ -f "$S/gh" ] ;; login) touch "$S/gh" ;; esac ;; esac'
  fake ssh-keygen 'while [ $# -gt 0 ]; do [ "$1" = -f ] && f=$2; shift; done; touch "$f"; echo "ssh-ed25519 AAAAfake test" > "$f.pub"'
  fake sudo 'echo "$*" >> "$S/sudo.log"; exec "$@"'
  export PATH="$T/bin:$ORIG_PATH"
}

teardown() { keep_output; rm -rf "$T"; export PATH=$ORIG_PATH; unset MBC_TOOL_DIRS; }

# snapshot: each file in HOME with its checksum.
snapshot() { (cd "$HOME" && find . -type f -exec cksum {} + | sort); }

# needs_each_step: make each step need action.
needs_each_step() {
  printf '/bin/bash\n' > "$T/state/shell"
  rm -f "$T/state/gh" "$HOME/.ssh/id_ed25519"
  git config --global --unset user.email
}

# prereq_env OS: fake uname and xcode-select, and use only the system folders
# on PATH, so that the real Homebrew and oh-my-posh are not found.
# Make the Command Line Tools with: mkdir "$T/clt".
prereq_env() {
  printf '%s\n' "$1" > "$T/state/os"
  fake uname 'cat "$S/os"'
  fake xcode-select '[ -d "$S/../clt" ] && echo "$S/../clt"'
  mkdir -p "$T/tools"
  export MBC_TOOL_DIRS="$T/tools" PATH="$T/bin:/usr/bin:/bin"
}

test_prereqs_missing_on_macos() {
  setup
  prereq_env Darwin
  check '! setup_sh doctor' "doctor exit 0 with missing prerequisites"
  check 'grep -q "Command Line Tools  *missing. Install: xcode-select --install" "$T/out"' "missing CLT not shown"
  check 'grep -q "Homebrew  *missing. Install: https://brew.sh" "$T/out"' "missing Homebrew not shown"
  check 'grep -q "Until then, setup skips: git" "$T/out"' "skipped step not listed"
  check 'grep -q "git  *skipped: needs Command Line Tools" "$T/out"' "git step not skipped"
  check 'grep -q "^2 prerequisites are missing" "$T/out"' "no count of missing prerequisites"
  teardown
}

test_prereqs_found_outside_path() {
  setup
  prereq_env Darwin
  mkdir "$T/clt"
  fake brew 'exit 0'; mv "$T/bin/brew" "$T/tools/brew"
  setup_sh configs --yes --modules "zsh git vim" --set GREETING=0
  check 'setup_sh doctor' "doctor exit 1 with each prerequisite installed"
  check 'grep -q "Command Line Tools  *installed" "$T/out"' "CLT not found"
  check 'grep -q "Homebrew  *installed at $T/tools/brew, not on PATH" "$T/out"' "Homebrew outside PATH not found"
  check 'grep -q "^Each step is done" "$T/out"' "no summary"
  teardown
}

test_guided_skips_a_step_that_needs_a_prereq() {
  setup
  prereq_env Darwin
  needs_each_step
  printf 'n\nn\nn\nn\n' | setup_sh
  check 'grep -q "^Prerequisites" "$T/out"' "no prerequisites section"
  check '[ "$(grep -c "Continue?" "$T/out")" = 4 ]' "asked about the blocked step"
  check 'grep -q "git      skipped: needs Command Line Tools" "$T/out"' "git not skipped"
  check 'grep -q "Install Command Line Tools: xcode-select --install" "$T/out"' "no manual step for the tool"
  teardown
}

test_optional_prereq_on_linux() {
  setup
  prereq_env Linux
  setup_sh configs --yes --modules "zsh git vim" --set GREETING=0
  check 'setup_sh doctor' "doctor exit 1 for an optional tool"
  check 'grep -q "oh-my-posh  *missing (optional). Install: https://ohmyposh.dev" "$T/out"' "missing oh-my-posh not shown"
  check '! grep -q "prerequisite" "$T/out"' "optional tool counted as missing"
  fake oh-my-posh 'exit 0'
  setup_sh doctor
  check 'grep -q "oh-my-posh  *installed" "$T/out"' "oh-my-posh not found"
  setup_sh </dev/null
  check '! grep -q "^Prerequisites" "$T/out"' "setup showed a tool that is installed"
  teardown
}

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
  needs_each_step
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

test_guided_with_no_input_changes_nothing() {
  setup
  needs_each_step
  snapshot > "$T/before"
  setup_sh
  check '[ "$(snapshot)" = "$(cat "$T/before")" ]' "a run with no input changed a file in HOME"
  check '[ "$(cat "$T/state/shell")" = /bin/bash ]' "a run with no input changed the shell"
  for step in shell configs git ssh github; do
    check 'grep -q "^\[[1-5]/5\] $step " "$T/out"' "$step not listed"
    check 'grep -q "^  $step  *skipped" "$T/out"' "$step not skipped in the summary"
  done
  teardown
}

test_guided_applies_each_step() {
  setup
  needs_each_step
  printf 'y\ny\ny\n\nnew@example.com\ny\ny\n' | setup_sh --modules "zsh git vim" --set GREETING=0
  check '[ "$(cat "$T/state/shell")" = "$ZSH_PATH" ]' "shell not changed"
  check 'grep -q ">>> mbconfigs >>>" "$HOME/.zshrc"' "configs not installed"
  check '[ "$(git config --global user.name)" = "Test User" ]' "an empty answer changed user.name"
  check '[ "$(git config --global user.email)" = new@example.com ]' "user.email not set"
  check '[ "$(head -1 "$HOME/.gitconfig" | grep -c mbconfigs)" = 1 ]' "git config not outside the block"
  check '[ -f "$HOME/.ssh/id_ed25519" ]' "no SSH key made"
  check 'grep -q "ssh-ed25519 AAAAfake" "$T/out"' "public key not shown"
  check '[ -f "$T/state/gh" ]' "gh auth login not run"
  for step in shell configs git ssh github; do
    check 'grep -q "^  $step  *changed" "$T/out"' "$step not changed in the summary"
  done
  check 'grep -q "Add the public key in ~/.ssh/id_ed25519.pub to GitHub" "$T/out"' "no manual step for the key"
  check '[ ! -e "$T/state/sudo.log" ]' "sudo ran when zsh was in the shells file"
  check 'setup_sh' "second run exit 1"
  check '! grep -q "Continue?" "$T/out"' "second run asked a question"
  check '[ "$(grep -c "  done: " "$T/out")" = 5 ]' "second run did not show each step done"
  teardown
}

test_guided_skip_always() {
  setup
  needs_each_step
  printf 'n\nn\ns\nn\nn\n' | setup_sh
  check 'grep -q "^SKIP_STEPS=git$" "$HOME/.config/mbconfigs/install.conf"' "skip not saved"
  setup_sh doctor
  check 'grep -q "git  *skipped: saved in SKIP_STEPS" "$T/out"' "doctor does not show the saved skip"
  check '! grep -q "git  *needs action" "$T/out"' "doctor shows the saved skip as a problem"
  printf 'y\n' | setup_sh configs
  check 'grep -q "^SKIP_STEPS=git$" "$HOME/.config/mbconfigs/install.conf"' "install lost SKIP_STEPS"
  setup_sh git
  check 'grep -q "git  *skipped: saved in SKIP_STEPS" "$T/out"' "second run did not skip git"
  teardown
}

test_guided_quit_and_details() {
  setup
  needs_each_step
  printf 'n\nn\nn\nd\nq\n' | setup_sh
  check 'grep -q "Key  *~/.ssh/id_ed25519" "$T/out"' "d did not show the details"
  check '[ "$(grep -c "Continue?" "$T/out")" = 5 ]' "d did not ask again"
  check 'grep -q "^Stopped" "$T/out"' "q did not stop"
  check 'grep -q "^  github  *not run" "$T/out"' "summary does not show the step that did not run"
  check '[ ! -e "$HOME/.ssh/id_ed25519" ]' "q made a key"
  teardown
}

test_sudo_asks_a_second_time() {
  setup
  [ -x /bin/zsh ] || { skip "/bin/zsh does not exist"; teardown; return; }
  printf '/bin/bash\n' > "$T/state/shell"
  printf '/bin/sh\n' > "$T/shells"
  printf 'y\nn\n' | setup_sh shell
  check 'grep -q "Needs sudo  *printf .* | sudo tee -a $T/shells" "$T/out"' "sudo command not shown"
  check '[ ! -e "$T/state/sudo.log" ]' "sudo ran after the answer no"
  check '[ "$(cat "$T/state/shell")" = /bin/bash ]' "chsh ran after sudo was refused"
  check 'grep -q "^  shell  *skipped" "$T/out"' "refused step not skipped"
  printf 'y\ny\n' | setup_sh shell
  check 'grep -qx "tee -a $T/shells" "$T/state/sudo.log"' "sudo did not run tee"
  check 'grep -qx "$ZSH_PATH" "$T/shells"' "zsh not added to the shells file"
  check '[ "$(cat "$T/state/shell")" = "$ZSH_PATH" ]' "shell not changed"
  teardown
}

test_login_shell_setting() {
  setup
  [ -x /bin/zsh ] || { skip "/bin/zsh does not exist"; teardown; return; }
  # A Homebrew zsh first on PATH must not become the login shell.
  fake zsh 'exit 0'
  printf '%s\n' "$T/bin/zsh" > "$T/state/shell"
  check '! setup_sh doctor' "doctor exit 0 with another zsh as the login shell"
  check 'grep -q "shell  *needs action: the login shell is $T/bin/zsh, not /bin/zsh" "$T/out"' "other zsh not found"
  printf 'y\n' | setup_sh shell
  check '[ "$(cat "$T/state/shell")" = /bin/zsh ]' "the shell step did not use /bin/zsh"
  printf '%s\n' "$T/bin/zsh" >> "$T/shells"
  printf 'y\n' | setup_sh shell --set LOGIN_SHELL="$T/bin/zsh"
  check '[ "$(cat "$T/state/shell")" = "$T/bin/zsh" ]' "LOGIN_SHELL not used"
  setup_sh shell --set LOGIN_SHELL="$T/none" </dev/null
  check 'grep -q "$T/none does not exist" "$T/out"' "missing LOGIN_SHELL not reported"
  check '! setup_sh doctor --set LOGIN_SHELL=zsh' "accepted a LOGIN_SHELL that is not a path"
  teardown
}

run_tests
