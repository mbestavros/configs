#!/usr/bin/env bash
# Tests for the guided setup and doctor. Each test runs in a temporary HOME,
# with fake dscl, getent, chsh, gh, ssh-keygen, sudo, brew, rpm, and dnf first
# on PATH. The prerequisite tests also fake uname and xcode-select. The fakes
# keep their state in files in $T/state.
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
  fake_brew
  # Write the names of missing packages to $S/brew-missing or $S/rpm-missing.
  fake rpm '[ "$1" = -q ] && ! grep -qx "$2" "$S/rpm-missing" 2>/dev/null'
  fake dnf 'echo "$*" >> "$S/dnf.log"'
  export PATH="$T/bin:$ORIG_PATH"
}

# fake_brew: brew bundle check reports the packages in $S/brew-missing on
# stderr, as brew does. brew bundle install logs the groups and clears them.
fake_brew() {
  fake brew 'case "$1 $2" in
  "bundle check") [ -s "$S/brew-missing" ] || exit 0
    for p in $(cat "$S/brew-missing"); do echo "→ Formula $p needs to be installed." >&2; done; exit 1 ;;
  "bundle install") echo "groups=$HOMEBREW_MBC_GROUPS $*" >> "$S/brew.log"; : > "$S/brew-missing" ;;
  "bundle list") echo tmux ;;
esac'
}

teardown() { keep_output; rm -rf "$T"; export PATH=$ORIG_PATH; unset MBC_TOOL_DIRS; SETUP="$REPO_DIR/setup.sh"; }

# snapshot: each file in HOME with its checksum.
snapshot() { (cd "$HOME" && find . -type f -exec cksum {} + | sort); }

# needs_each_step: make each step need action.
needs_each_step() {
  printf '/bin/bash\n' > "$T/state/shell"
  rm -f "$T/state/gh" "$HOME/.ssh/id_ed25519"
  git config --global --unset user.email
}

# hide_tools NAME...: keep the system tools on PATH, but not these. A host can
# have a real dnf, zed, or ghostty. The fakes stay in $T/bin.
hide_tools() {
  local names="" n
  for n in "$@"; do names="$names ! -name $n"; done
  mkdir -p "$T/sys"
  # shellcheck disable=SC2086 # Split the list of tests for find.
  find /usr/bin /bin -mindepth 1 -maxdepth 1 $names -exec sh -c 'ln -s "$@" "$0" 2>/dev/null' "$T/sys" {} +
  export PATH="$T/bin:$T/sys"
}

# prereq_env OS: fake uname and xcode-select, and use only the system folders
# on PATH, so that the real Homebrew and oh-my-posh are not found.
# Make the Command Line Tools with: mkdir "$T/clt".
prereq_env() {
  printf '%s\n' "$1" > "$T/state/os"
  fake uname 'cat "$S/os"'
  fake xcode-select '[ -d "$S/../clt" ] && echo "$S/../clt"'
  mkdir -p "$T/tools"
  rm -f "$T/bin/brew"
  export MBC_TOOL_DIRS="$T/tools" PATH="$T/bin:/usr/bin:/bin"
}

test_prereqs_missing_on_macos() {
  setup
  prereq_env Darwin
  check '! setup_sh doctor' "doctor exit 0 with missing prerequisites"
  check 'grep -q "Command Line Tools  *missing. Install: xcode-select --install" "$T/out"' "missing CLT not shown"
  check 'grep -q "Homebrew  *missing. Install: https://brew.sh" "$T/out"' "missing Homebrew not shown"
  check 'grep -q "packages  *skipped: needs Command Line Tools" "$T/out"' "packages step not skipped"
  check 'grep -q "Until then, setup skips: packages git" "$T/out"' "skipped steps not listed"
  check 'grep -q "git  *skipped: needs Command Line Tools" "$T/out"' "git step not skipped"
  check 'grep -q "^2 prerequisites are missing" "$T/out"' "no count of missing prerequisites"
  mkdir "$T/clt"
  setup_sh doctor
  check 'grep -q "packages  *skipped: needs Homebrew" "$T/out"' "packages step not skipped with no Homebrew"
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
  printf 'n\nn\nn\nn\n' | setup_sh --modules "zsh git vim tmux"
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
  for step in packages shell configs git ssh github; do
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
  check 'grep -q "only with configs, update, and uninstall" "$T/out"' "no reason for the error"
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
    check 'grep -q "^\[[1-6]/6\] $step " "$T/out"' "$step not listed"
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
  check '[ "$(grep -c "  done: " "$T/out")" = 6 ]' "second run did not show each step done"
  teardown
}

test_guided_skip_always() {
  setup
  needs_each_step
  printf 'n\nn\ns\nn\nn\n' | setup_sh --modules "zsh git vim tmux"
  check 'grep -q "^SKIP_STEPS=git$" "$HOME/.config/mbconfigs/install.conf"' "skip not saved"
  setup_sh doctor
  check 'grep -q "git  *skipped: saved in SKIP_STEPS" "$T/out"' "doctor does not show the saved skip"
  check '! grep -q "git  *needs action" "$T/out"' "doctor shows the saved skip as a problem"
  printf 'y\n' | setup_sh configs --modules "zsh git vim tmux"
  check 'grep -q "^SKIP_STEPS=git$" "$HOME/.config/mbconfigs/install.conf"' "install lost SKIP_STEPS"
  setup_sh git
  check 'grep -q "git  *skipped: saved in SKIP_STEPS" "$T/out"' "second run did not skip git"
  teardown
}

test_guided_quit_and_details() {
  setup
  needs_each_step
  printf 'n\nn\nn\nd\nq\n' | setup_sh --modules "zsh git vim tmux"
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

test_login_shell_through_a_linked_folder() {
  setup
  # /bin links to /usr/bin on Fedora, so getent shows another path.
  mkdir -p "$T/real"; : > "$T/real/zsh"; chmod +x "$T/real/zsh"; ln -s real "$T/link"
  printf '%s\n' "$T/link/zsh" > "$T/state/shell"; printf '%s\n' "$T/real/zsh" >> "$T/shells"
  setup_sh doctor --set LOGIN_SHELL="$T/real/zsh"
  check 'grep -q "shell  *done" "$T/out"' "a linked folder was not the login shell"
  # A linked file is another shell.
  mkdir "$T/other"; ln -s ../real/zsh "$T/other/zsh"
  printf '%s\n' "$T/other/zsh" > "$T/state/shell"
  setup_sh doctor --set LOGIN_SHELL="$T/real/zsh"
  check 'grep -q "shell  *needs action" "$T/out"' "a linked file counted as the login shell"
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

test_packages_on_macos() {
  setup
  prereq_env Darwin
  mkdir "$T/clt"
  fake_brew
  printf 'tmux\n' > "$T/state/brew-missing"
  check '! setup_sh doctor' "doctor exit 0 with a missing package"
  check 'grep -q "packages  *needs action: 1 package is missing" "$T/out"' "missing package not found"
  printf 'y\nn\n' | setup_sh packages
  check 'grep -q "Missing  *tmux" "$T/out"' "missing package not listed"
  check 'grep -q "Also install the desktop group" "$T/out"' "no question about the groups"
  check 'grep -qx "groups=core bundle install --file=$REPO_DIR/Brewfile --no-upgrade" "$T/state/brew.log"' "brew bundle install not run with the core group"
  check 'grep -q "^BREW_GROUPS=core$" "$HOME/.config/mbconfigs/install.conf"' "groups not saved"
  check 'grep -q "packages  *changed" "$T/out"' "step not changed"
  printf 'tmux\n' > "$T/state/brew-missing"; : > "$T/state/brew.log"
  printf 'brew "fortune"\n' > "$HOME/.Brewfile.local"
  printf 'y\n' | setup_sh packages
  check '! grep -q "Also install the desktop group" "$T/out"' "asked about the groups a second time"
  check '[ "$(grep -c "bundle install" "$T/state/brew.log")" = 2 ]' "the local Brewfile not installed"
  check 'grep -q "file=$HOME/.Brewfile.local" "$T/state/brew.log"' "the local Brewfile not used"
  teardown
}

test_packages_desktop_group() {
  setup
  prereq_env Darwin
  mkdir "$T/clt"
  fake_brew
  printf 'tmux\n' > "$T/state/brew-missing"
  printf 'y\ny\n' | setup_sh packages
  check 'grep -q "^groups=core desktop bundle install" "$T/state/brew.log"' "desktop group not used"
  check 'grep -q "^BREW_GROUPS=core.*desktop$" "$HOME/.config/mbconfigs/install.conf"' "desktop group not saved"
  check '! setup_sh doctor --set BREW_GROUPS=bogus' "accepted an unknown group"
  teardown
}

test_packages_on_fedora() {
  setup
  prereq_env Linux
  fake oh-my-posh 'exit 0'
  printf 'tmux\ngh\n' > "$T/state/rpm-missing"
  check '! setup_sh doctor' "doctor exit 0 with missing packages"
  check 'grep -q "packages  *needs action: 2 packages are missing" "$T/out"' "missing packages not found"
  printf 'y\n' | setup_sh packages
  check 'grep -q "You run  *sudo dnf install tmux gh" "$T/out"' "no dnf command"
  check 'grep -q "Install the packages: sudo dnf install tmux gh" "$T/out"' "no manual step"
  check '[ ! -e "$T/state/dnf.log" ] && [ ! -e "$T/state/sudo.log" ]' "setup ran dnf"
  check 'grep -q "packages  *skipped" "$T/out"' "step not skipped"
  rm "$T/bin/dnf"
  if command -v dnf >/dev/null; then hide_tools dnf; fi
  setup_sh doctor
  check 'grep -q "packages  *skipped: no package list for this system" "$T/out"' "other Linux not skipped"
  teardown
}

test_package_lists_are_valid() {
  setup
  bad=$(grep -v '^#' "$REPO_DIR/packages/fedora.txt" | grep -vE '^[a-z0-9][a-z0-9.+_-]*$' || true)
  check '[ -z "$bad" ]' "bad lines in packages/fedora.txt: $bad"
  # The Brewfile needs Homebrew, which only the macOS runner has on PATH.
  if [ "$(uname -s)" = Darwin ] && need brew; then
    out=$(HOMEBREW_NO_AUTO_UPDATE=1 /usr/bin/env PATH="$ORIG_PATH" brew bundle list --file="$REPO_DIR/Brewfile" --all 2>&1)
    check 'printf "%s\n" "$out" | grep -qx oh-my-posh' "Brewfile does not list oh-my-posh: $out"
    check '! printf "%s\n" "$out" | grep -qx ghostty' "desktop group on with no BREW_GROUPS"
    out=$(HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_MBC_GROUPS="core desktop" /usr/bin/env PATH="$ORIG_PATH" brew bundle list --file="$REPO_DIR/Brewfile" --all 2>&1)
    check 'printf "%s\n" "$out" | grep -qx ghostty' "desktop group does not add ghostty"
  fi
  teardown
}

# The module question (0008). A piped answer to the question comes first, then the answer to "Continue?".

test_module_question_first_run_keeps_the_defaults() {
  setup
  printf '\ny\n' | setup_sh configs
  check 'grep -q "^Modules. \[x\] marks the saved choice" "$T/out"' "no module question"
  check 'grep -q "\[x\] zsh  *Shell options" "$T/out"' "zsh is not marked"
  check 'grep -q "\[ \] ssh-agent  *One ssh-agent" "$T/out"' "ssh-agent is marked by default"
  check 'grep -q "\[ \] ghostty" "$T/out"' "ghostty is marked by default"
  check 'grep -qF "MODULES=zsh\ git\ vim\ tmux" "$HOME/.config/mbconfigs/install.conf"' "default modules not saved"
  check 'grep -q "^MODULES_SEEN=.*ssh-agent.*skills" "$HOME/.config/mbconfigs/install.conf"' "MODULES_SEEN not saved"
  check 'grep -q ">>> mbconfigs >>>" "$HOME/.tmux.conf"' "the install did not run after the question"
  teardown
}

test_module_question_saves_the_chosen_list() {
  setup
  printf 'zsh   git\tssh-agent\ny\n' | setup_sh configs
  check 'grep -qF "MODULES=zsh\ git\ ssh-agent" "$HOME/.config/mbconfigs/install.conf"' "chosen list not saved"
  check 'grep -q ">>> mbconfigs >>>" "$HOME/.zshrc"' "zsh module not installed"
  check '[ ! -e "$HOME/.tmux.conf" ] && [ ! -e "$HOME/.vimrc" ]' "a module that was not chosen was installed"
  # A second run starts from the saved list. Enter keeps it.
  printf '\ny\n' | setup_sh configs
  check 'grep -q "\[x\] ssh-agent" "$T/out"' "the saved list is not marked"
  check 'grep -q "\[ \] tmux" "$T/out"' "the defaults are marked again"
  check 'grep -qF "MODULES=zsh\ git\ ssh-agent" "$HOME/.config/mbconfigs/install.conf"' "Enter changed the saved list"
  teardown
}

test_module_question_checks_the_answer() {
  setup
  printf 'bogus tmux\nnone\ny\n' | setup_sh configs
  check 'grep -q "Unknown: bogus. Known: zsh git" "$T/out"' "unknown module not reported"
  check 'grep -qE "^MODULES=(\\\\ )?$|^MODULES=$|^MODULES='"''"'$" "$HOME/.config/mbconfigs/install.conf"' "none did not save an empty list"
  teardown
}

test_module_question_asks_once_in_the_guided_run() {
  setup
  setup_sh </dev/null
  check 'grep -q "Modules to install" "$T/out"' "a first run did not ask"
  check '[ ! -e "$HOME/.config/mbconfigs/install.conf" ]' "the end of the input saved an answer"
  printf '\n' | setup_sh configs
  check 'grep -q "^MODULES_SEEN=" "$HOME/.config/mbconfigs/install.conf"' "no answer saved"
  setup_sh </dev/null
  check '! grep -q "Modules to install" "$T/out"' "the guided run asked again"
  # The step by its name asks again, so that Mark can change the list. The end of the input keeps it.
  before=$(cksum < "$HOME/.config/mbconfigs/install.conf")
  setup_sh configs </dev/null
  check 'grep -q "Modules to install" "$T/out"' "the named step did not ask"
  check '[ "$(cksum < "$HOME/.config/mbconfigs/install.conf")" = "$before" ]' "the end of the input changed the saved list"
  teardown
}

# seen_without_skills: a saved list from before the module skills existed.
seen_without_skills() {
  printf 'zsh git\n' | setup_sh configs
  sed -i.bak "s/^MODULES_SEEN=.*/MODULES_SEEN=zsh\\\\ git\\\\ vim\\\\ tmux\\\\ ssh\\\\ ssh-agent\\\\ ghostty\\\\ zed\\\\ vscode/" "$HOME/.config/mbconfigs/install.conf"
}

test_new_modules_show_in_doctor_and_update() {
  setup
  make_clone
  printf 'zsh git\n' | setup_sh configs
  setup_sh doctor </dev/null
  check '! grep -q "New modules" "$T/out"' "doctor showed a new module on a machine that had seen each one"
  seen_without_skills
  check 'grep -q "^MODULES_SEEN=.*vscode" "$HOME/.config/mbconfigs/install.conf" && ! grep -q "^MODULES_SEEN=.*skills" "$HOME/.config/mbconfigs/install.conf"' "the test did not make skills new"
  setup_sh doctor </dev/null
  check 'grep -q "Not chosen yet  *skills. Run ./setup.sh configs to choose." "$T/out"' "doctor did not show the new module"
  setup_sh update </dev/null
  check 'grep -q "New modules  *skills. Run ./setup.sh configs to choose." "$T/out"' "update did not show the new module"
  check '! grep -q "Modules to install" "$T/out"' "update asked the module question"
  setup_sh update --yes
  check 'grep -q "New modules  *skills" "$T/out"' "update --yes did not show the new module"
  check '[ ! -e "$HOME/.claude/skills" ]' "update installed the new module"
  check '! grep -q "^MODULES_SEEN=.*skills" "$HOME/.config/mbconfigs/install.conf"' "update marked the new module as seen"
  teardown
}

test_a_new_module_makes_the_guided_run_ask_once() {
  setup
  seen_without_skills
  setup_sh </dev/null
  check 'grep -q "Modules to install" "$T/out"' "the guided run did not ask about a new module"
  check '! grep -q "^MODULES_SEEN=.*skills" "$HOME/.config/mbconfigs/install.conf"' "the end of the input marked the module as seen"
  printf '\n' | setup_sh configs
  check 'grep -q "^MODULES_SEEN=.*skills" "$HOME/.config/mbconfigs/install.conf"' "Enter did not mark the new module as seen"
  check 'grep -qF "MODULES=zsh\ git" "$HOME/.config/mbconfigs/install.conf"' "Enter changed the saved list"
  setup_sh </dev/null
  check '! grep -q "Modules to install" "$T/out"' "the guided run asked again after the answer"
  setup_sh doctor </dev/null
  check '! grep -q "New modules\|Not chosen yet" "$T/out"' "doctor showed the module after the answer"
  teardown
}

test_a_fresh_machine_shows_no_new_modules() {
  setup
  setup_sh doctor </dev/null
  check '! grep -q "Not chosen yet" "$T/out"' "doctor showed new modules before setup asked"
  teardown
}

test_module_question_is_not_asked_for_an_answer_on_the_command_line() {
  setup
  printf 'y\n' | setup_sh configs --modules "zsh"
  check '! grep -q "Modules to install" "$T/out"' "asked with --modules"
  printf 'y\n' | setup_sh configs --set MODULES=zsh
  check '! grep -q "Modules to install" "$T/out"' "asked with --set MODULES"
  cp "$HOME/.config/mbconfigs/install.conf" "$T/file.conf"
  printf 'y\n' | setup_sh configs --config "$T/file.conf"
  check '! grep -q "Modules to install" "$T/out"' "asked with --config"
  setup_sh configs --yes --set SKIP_STEPS=configs
  check '! grep -q "Modules to install" "$T/out"' "asked with --yes"
  teardown
}

test_module_question_is_not_asked_when_the_step_is_skipped() {
  setup
  setup_sh configs --set SKIP_STEPS=configs </dev/null
  check '! grep -q "Modules to install" "$T/out"' "asked for a skipped step"
  check 'grep -q "configs  *skipped" "$T/out"' "step not skipped"
  teardown
}

test_module_question_hints_at_apps_on_the_machine() {
  setup
  hide_tools ghostty zed code
  fake ghostty 'exit 0'
  setup_sh configs </dev/null
  check 'grep -q "\[ \] ghostty  .*Found on this machine\." "$T/out"' "ghostty is on PATH and has no hint"
  check '! grep -q "\[ \] zed  .*Found on this machine" "$T/out"' "a hint for an app that is not there"
  check '! grep -q "\[ \] zsh  .*Found on this machine" "$T/out"' "a hint for a module with no app"
  # On macOS, the app can be in /Applications with no command on PATH.
  prereq_env Darwin
  hide_tools ghostty zed code
  mkdir -p "$T/clt" "$T/apps/Zed.app"
  rm "$T/bin/ghostty"
  MBC_APP_DIRS="$T/apps" setup_sh configs </dev/null
  check 'grep -q "\[ \] zed  .*Found on this machine\." "$T/out"' "Zed.app is not found"
  check '! grep -q "\[ \] ghostty  .*Found on this machine" "$T/out"' "ghostty found with no app"
  teardown
}

# make_clone: copy the working tree of the repo to $T/clone, a git clone of
# $T/origin.git, so that the tests run setup.sh from a clone that they can change.
# The real git is in $T/gitbin, and a fake git in $T/bin logs each call, so that
# a test can check that update never runs git pull or git fetch.
make_clone() {
  mkdir -p "$T/clone" "$T/gitbin"
  ln -sf "$(command -v git)" "$T/gitbin/git"
  (cd "$REPO_DIR" && tar --exclude=.git -cf - .) | (cd "$T/clone" && tar -xf -)
  git -C "$T/clone" init -q -b master
  git -C "$T/clone" add -A
  git -C "$T/clone" commit -q -m first
  git clone -q --bare "$T/clone" "$T/origin.git"
  git -C "$T/clone" remote add origin "$T/origin.git"
  git -C "$T/clone" fetch -q origin
  git -C "$T/clone" branch -q --set-upstream-to=origin/master master
  fake git 'echo "$*" >> "$S/git.log"; exec '"$T/gitbin/git"' "$@"'
  SETUP="$T/clone/setup.sh"
}
# origin_gets_a_commit: another clone pushes one commit to origin. Then this
# clone fetches (the test does it, not setup) and is one commit behind.
origin_gets_a_commit() {
  git clone -q "$T/origin.git" "$T/other"
  printf '# new\n' >> "$T/other/zsh/aliases.zsh"
  git -C "$T/other" commit -q -am second
  git -C "$T/other" push -q origin master
  git -C "$T/clone" fetch -q origin
  : > "$T/state/git.log"
}

test_update_says_to_pull_when_the_clone_is_behind() {
  setup
  make_clone
  printf 'zsh git\ny\n' | setup_sh configs
  origin_gets_a_commit
  setup_sh update </dev/null
  check 'grep -q "Clone  *.*1 commit behind origin/master" "$T/out"' "update did not say that the clone is behind"
  check 'grep -q "^  git -C .* pull --ff-only$" "$T/out"' "update did not show the pull command"
  check 'grep -q "Then run ./setup.sh update again" "$T/out"' "update did not say what to do next"
  check '[ -s "$T/state/git.log" ]' "the fake git logged no call, so the check for pull and fetch proves nothing"
  check '! grep -qE "(^| )(pull|fetch)( |$)" "$T/state/git.log"' "update ran git pull or git fetch"
  check '! setup_sh update </dev/null' "update exit 0 with a clone that is behind"
  check '! grep -q "configs  " "$T/out"' "update went on with a clone that is behind"
  git -C "$T/clone" merge -q --ff-only origin/master
  setup_sh update </dev/null
  check '! grep -q "behind" "$T/out"' "update says behind after the pull"
  teardown
}

test_update_applies_the_saved_modules_only() {
  setup
  make_clone
  printf 'zsh git\ny\n' | setup_sh configs
  check '[ ! -e "$HOME/.tmux.conf" ]' "the module tmux was not chosen"
  setup_sh update </dev/null
  check 'grep -q "configs  *done: the installed configs match the clone" "$T/out"' "update did not say that the configs match"
  check '! grep -q "Modules to install" "$T/out"' "update asked the module question"
  printf '# changed\n' >> "$T/clone/zsh/aliases.zsh"
  git -C "$T/clone" commit -q -am "change the aliases"
  printf 'y\n' | setup_sh update
  check 'grep -q "changed" "$HOME/.config/mbconfigs/zsh/aliases.zsh"' "update did not install the change"
  check 'grep -q "configs  *changed" "$T/out"' "update did not say that configs changed"
  check '! grep -q "Modules to install" "$T/out"' "update asked the module question after a change"
  check '[ ! -e "$HOME/.tmux.conf" ] && [ ! -e "$HOME/.vimrc" ]' "update installed a module that was not chosen"
  check 'grep -qF "MODULES=zsh\ git" "$HOME/.config/mbconfigs/install.conf"' "update changed the saved list"
  check '! grep -qE "(^| )(pull|fetch)( |$)" "$T/state/git.log"' "update ran git pull or git fetch"
  teardown
}

test_update_asks_before_it_changes_a_file() {
  setup
  make_clone
  printf 'zsh git\ny\n' | setup_sh configs
  printf '# changed\n' >> "$T/clone/zsh/aliases.zsh"
  git -C "$T/clone" commit -q -am "change the aliases"
  setup_sh update </dev/null
  check 'grep -q "Continue?" "$T/out"' "update did not ask"
  check '! grep -q "changed" "$HOME/.config/mbconfigs/zsh/aliases.zsh"' "update changed a file with no answer"
  setup_sh update --yes
  check 'grep -q "changed" "$HOME/.config/mbconfigs/zsh/aliases.zsh"' "update --yes did not install the change"
  teardown
}

test_update_refuses_until_setup_asked_about_the_modules() {
  setup
  make_clone
  check '! setup_sh update </dev/null' "update exit 0 on a machine that setup did not ask"
  check 'grep -q "did not ask which modules" "$T/out"' "no reason given"
  check '[ ! -e "$HOME/.config/mbconfigs" ]' "update wrote files on a machine that setup did not ask"
  printf 'MODULES=zsh\n' > "$T/c.conf"
  setup_sh update --config "$T/c.conf" </dev/null
  check '! grep -q "did not ask which modules" "$T/out" && ! grep -q "ERROR" "$T/out"' "update refused with --config"
  teardown
}

test_update_does_not_change_the_module_list() {
  setup
  make_clone
  printf 'zsh git\ny\n' | setup_sh configs
  check '! setup_sh update --modules "zsh" </dev/null' "update accepted --modules"
  check 'grep -q "update does not change the module list" "$T/out"' "no reason given"
  check '! setup_sh update --set "MODULES=zsh" </dev/null' "update accepted --set MODULES"
  check 'grep -qF "MODULES=zsh\ git" "$HOME/.config/mbconfigs/install.conf"' "update changed the saved list"
  setup_sh update </dev/null
  check 'grep -q "Clone  *.*same as origin/master (last fetch)" "$T/out"' "the clone row does not say that it uses the last fetch"
  teardown
}

test_update_does_not_go_with_other_steps() {
  setup
  check '! setup_sh update git </dev/null' "update accepted a step"
  check '! setup_sh git update </dev/null' "a step accepted update"
  check '! setup_sh packages --yes </dev/null' "--yes still works for packages"
  teardown
}

run_tests
