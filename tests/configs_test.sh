#!/usr/bin/env bash
# Tests for setup.sh configs, setup.sh uninstall, and lib/configs.sh.
# Each test runs in a temporary HOME.
# Run: tests/configs_test.sh. The options are in tests/lib.sh.

# check runs its first argument with eval, so the single quotes are on
# purpose, and variables that only check uses are not unused.
# shellcheck disable=SC2016,SC2034

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

setup() {
  T=$(mktemp -d)
  T=$(cd "$T" && pwd -P)
  export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config"
  unset MBC_DIR
  mkdir -p "$HOME/.ssh"
  chmod 700 "$HOME/.ssh"
  printf 'export FOO=1\nalias ll="ls -l"\n' > "$HOME/.zshrc"
  printf '[user]\n\tname = Test User\n\temail = test@example.com\n[core]\n\teditor = nano\n' > "$HOME/.gitconfig"
  printf 'set number\n' > "$HOME/.vimrc"
  printf 'Host example.com\n  User alice\n' > "$HOME/.ssh/config"
  chmod 600 "$HOME/.ssh/config"
  touch "$HOME/.ssh/id_ed25519"
  mkdir -p "$T/orig"
  cp "$HOME/.zshrc" "$HOME/.gitconfig" "$HOME/.vimrc" "$HOME/.ssh/config" "$T/orig/"
}

teardown() { keep_output; rm -rf "$T"; }

run() { setup_sh configs --yes "$@"; }
# run_plan: show the plan. The input ends, so setup answers no.
run_plan() { setup_sh configs "$@" </dev/null; }
run_uninstall() { setup_sh uninstall --yes; }

count_marks() { grep -c '>>> mbconfigs >>>' "$1"; }

test_plan_changes_nothing() {
  setup
  run_plan --modules "zsh git vim ssh"
  check '[ ! -e "$HOME/.config/mbconfigs" ]' "dry run created MBC_DIR"
  check 'cmp -s "$HOME/.zshrc" "$T/orig/.zshrc"' "dry run changed .zshrc"
  check 'grep -q "~/.zshrc  *add the block at the bottom" "$T/out"' "dry run did not list the planned change"
  check '! grep -q "^      +" "$T/out"' "dry run showed a diff without --diff"
  check 'grep -q "Continue?" "$T/out"' "no question after the plan"
  run_plan --diff --modules zsh
  check 'grep -q "^      +.*init.zsh" "$T/out"' "--diff did not show the lines"
  check '! grep -qE "^ *(---|[+][+][+]) " "$T/out"' "output shows raw diff headers"
  teardown
}

test_setup_asks_before_change() {
  setup
  printf 'n\n' | setup_sh configs --modules zsh
  check 'cmp -s "$HOME/.zshrc" "$T/orig/.zshrc"' "answer n changed .zshrc"
  check 'grep -q "~/.zshrc  *add the block at the bottom" "$T/out"' "no plan before the question"
  check 'grep -q "Continue?  \[Y\]es" "$T/out"' "no question before the install"
  check 'grep -q "configs  *skipped" "$T/out"' "answer n is not in the summary"
  printf '\n' | setup_sh configs --modules zsh
  check '[ "$(count_marks "$HOME/.zshrc")" = 1 ]' "an empty answer did not install"
  printf '\n' | setup_sh uninstall
  check '[ "$(count_marks "$HOME/.zshrc")" = 1 ]' "an empty answer uninstalled"
  printf 'y\n' | setup_sh uninstall
  check 'cmp -s "$HOME/.zshrc" "$T/orig/.zshrc"' "answer y did not uninstall"
  teardown
}

test_setup_rejects_bad_arguments() {
  setup
  setup_sh bogus
  check 'grep -q "unknown step or command: bogus" "$T/out"' "accepted an unknown command"
  setup_sh doctor git
  check 'grep -q "cannot go with other steps" "$T/out"' "accepted doctor with a step"
  setup_sh git --yes
  check 'grep -q "only with configs, update, and uninstall" "$T/out"' "accepted --yes with git"
  setup_sh configs --bogus
  check 'grep -q "unknown option: --bogus" "$T/out"' "accepted an unknown option"
  setup_sh configs --modules
  check 'grep -q "needs a value" "$T/out"' "accepted --modules with no value"
  check '! setup_sh configs --set BOGUS=1 --yes' "exit 0 for an engine error"
  check 'grep -q "unknown setting: BOGUS" "$T/out"' "engine error not shown"
  check '[ ! -e "$HOME/.config/mbconfigs" ]' "a bad argument created MBC_DIR"
  setup_sh --help
  check 'grep -q "^Usage: ./setup.sh" "$T/out"' "no help"
  teardown
}

test_check_finds_each_difference() {
  setup
  check '! engine check' "check exit 0 before an install"
  check 'grep -q "Installed from  not installed" "$T/out"' "check did not say not installed"
  run --modules "zsh git vim tmux ssh"
  check 'grep -qx "commit=$(git -C "$REPO_DIR" rev-parse HEAD)" "$HOME/.config/mbconfigs/.mbconfigs"' "no commit in .mbconfigs"
  check 'grep -qx "clone=$REPO_DIR" "$HOME/.config/mbconfigs/.mbconfigs"' "no clone in .mbconfigs"
  check 'engine check' "check exit 1 after an install"
  check 'grep -q "All files  *up to date" "$T/out"' "generated files reported as out of date"
  check 'grep -q "match the clone" "$T/out"' "check did not say that the configs match"
  printf '# stale\n' >> "$HOME/.config/mbconfigs/zsh/aliases.zsh"
  rm -rf "$HOME/.config/mbconfigs/tmux"
  touch "$HOME/.config/mbconfigs/extra" "$HOME/.config/mbconfigs/zsh/extra.zsh"
  check '! engine check --diff' "check exit 0 with stale files"
  check 'grep -q "zsh/aliases.zsh  *out of date" "$T/out"' "stale file not reported"
  check 'grep -q "^      -# stale" "$T/out"' "--diff did not show the stale line"
  check 'grep -q "tmux/  *not installed" "$T/out"' "missing module directory not reported"
  check 'grep -q "zsh/extra.zsh  *not in the clone" "$T/out"' "extra file not reported"
  check '! grep -q "^  extra " "$T/out"' "reported a file that the install does not own"
  run
  check 'engine check' "check exit 1 after a new install"
  cp "$T/orig/.vimrc" "$HOME/.vimrc"
  check '! engine check' "check exit 0 with a missing block"
  check 'grep -q "~/.vimrc  *add the block at the top" "$T/out"' "missing block not reported"
  run
  check '! engine check --modules "zsh git vim tmux ssh skills"' "check exit 0 for a new module"
  check 'grep -q "link the planning-workflow skill" "$T/out"' "new skill link not reported"
  teardown
}

test_settings_prints_resolved_values() {
  setup
  engine settings
  check 'grep -qx "MODULES=zsh\\\\ git\\\\ vim\\\\ tmux" "$T/out"' "default modules are not zsh git vim tmux"
  run --modules "zsh git"
  engine settings --set GREETING=0
  check 'grep -qx "MODULES=zsh\\\\ git" "$T/out"' "saved modules not printed"
  check 'grep -qx "GREETING=0" "$T/out"' "override not printed"
  check 'grep -qx "SSH_KEY=$HOME/.ssh/id_ed25519" "$T/out"' "default SSH_KEY not printed"
  teardown
}

test_install_adds_one_block_and_keeps_content() {
  setup
  run --modules "zsh git vim ssh"
  for f in .zshrc .gitconfig .vimrc .ssh/config; do
    check '[ "$(count_marks "$HOME/$f")" = 1 ]' "$f does not have one block"
  done
  check 'grep -q "alias ll" "$HOME/.zshrc"' ".zshrc lost user content"
  check '[ "$(head -1 "$HOME/.gitconfig" | grep -c mbconfigs)" = 1 ]' "git block is not at the top"
  check '[ "$(tail -1 "$HOME/.zshrc" | grep -c mbconfigs)" = 1 ]' "zsh block is not at the bottom"
  check '[ -f "$HOME/.config/mbconfigs/zsh/init.zsh" ]' "files not copied to MBC_DIR"
  check '[ -f "$HOME/.config/mbconfigs/install.conf" ]' "install.conf not saved"
  teardown
}

test_rerun_is_idempotent() {
  setup
  run --modules "zsh git vim ssh"
  mkdir -p "$T/first"
  cp "$HOME/.zshrc" "$HOME/.gitconfig" "$HOME/.vimrc" "$HOME/.ssh/config" "$T/first/"
  run
  for f in .zshrc .gitconfig .vimrc config; do
    src="$HOME/$f"; [ "$f" = config ] && src="$HOME/.ssh/config"
    check 'cmp -s "$src" "$T/first/$f"' "second run changed $f"
  done
  check 'grep -q "ssh" "$HOME/.config/mbconfigs/settings.zsh"' "saved modules were not reused"
  teardown
}

test_user_git_settings_win() {
  setup
  run --modules git
  check '[ "$(git config --global --includes core.editor)" = nano ]' "repo core.editor overrode the user value"
  check '[ "$(git config --global --includes url.git@github.com:.pushinsteadof)" = https://github.com/ ]' "pushInsteadOf not set"
  check '[ -z "$(git config --global --includes url.git@github.com:.insteadof)" ]' "insteadOf is set"
  run --set GIT_SSH_PUSH=0
  check '[ -z "$(git config --global --includes url.git@github.com:.pushinsteadof)" ]' "GIT_SSH_PUSH=0 did not remove pushInsteadOf"
  teardown
}

test_ssh_include_scope() {
  setup
  run --modules ssh --set SSH_KEY=~/.ssh/id_ed25519
  check 'ssh -G -F "$HOME/.ssh/config" github.com 2>/dev/null | grep -qx "identityfile $HOME/.ssh/id_ed25519"' "ssh IdentityFile not rendered"
  check 'ssh -G -F "$HOME/.ssh/config" example.com 2>/dev/null | grep -qx "user alice"' "user Host block broke"
  check '[ "$(grep -m1 -E "^(Host|IgnoreUnknown)" "$HOME/.config/mbconfigs/ssh/config")" = "IgnoreUnknown UseKeychain" ]' "IgnoreUnknown is not before the first Host line"
  # GNU stat -f means file system status, so try the GNU form first.
  check '[ "$(stat -c %a "$HOME/.config/mbconfigs/ssh/config" 2>/dev/null || stat -f %Lp "$HOME/.config/mbconfigs/ssh/config")" = 600 ]' "ssh config not mode 600"
  teardown
}

test_zsh_loads() {
  setup
  need zsh || { teardown; return; }
  run --modules zsh --set GREETING=0
  check 'zsh -ic "alias amend" 2>/dev/null | grep -q force-with-lease' "zsh aliases not loaded"
  check '[ "$(zsh -ic "print \$FOO" 2>/dev/null)" = 1 ]' "user .zshrc content not loaded"
  printf 'alias amend=mine\n' > "$HOME/.zshrc.local"
  check '[ "$(zsh -ic "alias amend" 2>/dev/null)" = "amend=mine" ]' ".zshrc.local does not override"
  teardown
}

test_zsh_options_and_keys() {
  setup
  need zsh || { teardown; return; }
  run --modules zsh --set GREETING=0
  # -d skips the system rc files. Ubuntu's /etc/zsh/zshrc runs compinit, which can stop at a prompt with no terminal.
  out=$(TERM=xterm-256color zsh -d -ic 'setopt; print HISTSIZE=$HISTSIZE; bindkey "^[[A"; bindkey "^[[1;5C"; bindkey -M menuselect "^[[Z"; zstyle -L ":completion:*" menu; alias ls' 2>&1)
  for opt in autocd autopushd sharehistory extendedhistory histignorespace interactivecomments completeinword; do
    check 'printf "%s\n" "$out" | grep -qx "$opt"' "option $opt not set"
  done
  check 'printf "%s\n" "$out" | grep -qx "noflowcontrol"' "flow control not off"
  check 'printf "%s\n" "$out" | grep -qx "HISTSIZE=50000"' "HISTSIZE not set"
  check 'printf "%s\n" "$out" | grep -q "up-line-or-beginning-search"' "Up does not search by prefix"
  check 'printf "%s\n" "$out" | grep -q "forward-word"' "Ctrl+Right not bound"
  check 'printf "%s\n" "$out" | grep -q "reverse-menu-complete"' "Shift+Tab not bound in the menu"
  check 'printf "%s\n" "$out" | grep -q "menu select"' "completion menu not set"
  check 'printf "%s\n" "$out" | grep -q "^ls=.ls -.*color\|^ls=.ls -G"' "ls has no colors"
  check 'ls "$HOME"/.cache/zsh/zcompdump-* >/dev/null 2>&1' "compinit dump not in the cache folder"
  err=$(zsh -d -ic true 2>&1 >/dev/null)
  check '[ -z "$err" ]' "shell printed errors: $err"
  teardown
}

test_zsh_options_keep_an_earlier_compinit() {
  setup
  need zsh || { teardown; return; }
  printf 'autoload -Uz compinit\ncompinit -i -d "$HOME/.zcompdump-mine"\n' >> "$HOME/.zshrc"
  run --modules zsh --set GREETING=0
  zsh -d -ic true >/dev/null 2>&1
  check '[ -f "$HOME/.zcompdump-mine" ]' "the earlier compinit did not run"
  check '! ls "$HOME"/.cache/zsh/zcompdump-* >/dev/null 2>&1' "compinit ran a second time"
  teardown
}

test_homebrew_on_path() {
  setup
  need zsh || { teardown; return; }
  mkdir -p "$T/brew/bin"
  printf '#!/bin/sh\n' > "$T/brew/bin/brew"; chmod +x "$T/brew/bin/brew"
  out=$(MBC_BREW_PREFIXES="$T/none $T/brew" zsh -fc 'unset HOMEBREW_PREFIX MANPATH; typeset -U path; path=(/usr/bin $2/bin /bin); source "$1"; print -r -- $HOMEBREW_PREFIX $HOMEBREW_REPOSITORY $path[1] $path[2] ${#path} $fpath[1]' zsh "$REPO_DIR/zsh/os/darwin.zsh" "$T/brew")
  check '[ "$out" = "$T/brew $T/brew $T/brew/bin $T/brew/sbin 4 $T/brew/share/zsh/site-functions" ]' "Homebrew not first on PATH, or PATH has a copy: $out"
  out=$(MBC_BREW_PREFIXES="$T/brew" HOMEBREW_PREFIX=/opt/mine zsh -fc 'typeset -U path; source "$1"; print -r -- $HOMEBREW_PREFIX $path[1]' zsh "$REPO_DIR/zsh/os/darwin.zsh")
  check '[ "$out" = "/opt/mine /opt/mine/bin" ]' "a set HOMEBREW_PREFIX was replaced: $out"
  out=$(MBC_BREW_PREFIXES="$T/none" zsh -fc 'unset HOMEBREW_PREFIX; source "$1"; print -r -- "${HOMEBREW_PREFIX:-none}"' zsh "$REPO_DIR/zsh/os/darwin.zsh")
  check '[ "$out" = none ]' "a prefix with no brew was used: $out"
  teardown
}

# fake_omp: a fake oh-my-posh in $T/bin that sets PROMPT and saves the config path.
fake_omp() {
  mkdir -p "$T/bin"
  printf '#!/bin/sh\ncase $1 in\n  init) printf "PROMPT=%%s\\n" "omp-prompt"; printf "%%s\\n" "$4" > "%s/omp-config" ;;\n  config) exit 0 ;;\nesac\n' "$T" > "$T/bin/oh-my-posh"
  chmod +x "$T/bin/oh-my-posh"
}
# omp_zsh CMD: run CMD in an interactive zsh with the fake first on PATH.
# darwin.zsh puts HOMEBREW_PREFIX first, so it points to a folder with nothing.
omp_zsh() { PATH="$T/bin:$PATH" HOMEBREW_PREFIX="$T/nobrew" zsh -d -ic "$1" 2>/dev/null; }

test_prompt_loads_oh_my_posh() {
  setup
  need zsh || { teardown; return; }
  fake_omp
  PATH="$T/bin:$PATH" run --modules zsh --set GREETING=0
  check 'grep -q "Installed  *oh-my-posh" "$T/out"' "installed oh-my-posh not reported"
  check '[ "$(omp_zsh "print -r -- \$PROMPT")" = "omp-prompt" ]' "oh-my-posh prompt not loaded"
  check '[ "$(cat "$T/omp-config")" = "$HOME/.config/mbconfigs/zsh/oh-my-posh.marks.json" ]' "wrong config path"
  check '[ -f "$HOME/.config/mbconfigs/zsh/oh-my-posh.json" ] && [ -f "$HOME/.config/mbconfigs/zsh/oh-my-posh.marks.json" ]' "config not copied"
  # The Ghostty zsh integration sets _ghostty_state from .zshenv, before .zshrc.
  printf 'typeset -gi _ghostty_state=0\n' >"$HOME/.zshenv"
  omp_zsh true
  check '[ "$(cat "$T/omp-config")" = "$HOME/.config/mbconfigs/zsh/oh-my-posh.json" ]' "a second set of prompt marks with the Ghostty integration"
  rm "$HOME/.zshenv"
  run --modules zsh --set GREETING=0 --set PROMPT_THEME=none
  check '[ "$(omp_zsh "print -r -- \$PROMPT")" != "omp-prompt" ]' "PROMPT_THEME=none loaded the prompt"
  check '! grep -q "^Prompt" "$T/out"' "prompt reported with PROMPT_THEME=none"
  check '! engine settings --set PROMPT_THEME=bogus' "accepted a bad PROMPT_THEME"
  teardown
}

test_prompt_skips_another_theme() {
  setup
  need zsh || { teardown; return; }
  fake_omp
  run --modules zsh --set GREETING=0
  for theme in 'p10k() { :; }' 'ZSH_THEME=agnoster' 'starship_precmd() { :; }'; do
    printf '%s\n' "$theme" > "$HOME/.zshrc.local"
    check '[ "$(omp_zsh "print -r -- \$PROMPT")" != "omp-prompt" ]' "prompt loaded over: $theme"
  done
  teardown
}

test_prompt_missing_is_reported() {
  setup
  need zsh || { teardown; return; }
  PATH="$(printf '%s' "$PATH" | tr ':' '\n' | grep -v oh-my-posh | while read -r d; do [ -x "$d/oh-my-posh" ] || printf '%s:' "$d"; done)" run --modules zsh --set GREETING=0
  check 'grep -q "Missing  *oh-my-posh" "$T/out"' "missing oh-my-posh not reported"
  err=$(PATH=/usr/bin:/bin zsh -d -ic true 2>&1 >/dev/null)
  check '[ -z "$err" ]' "shell printed errors with no oh-my-posh: $err"
  teardown
}

test_real_oh_my_posh_reads_the_config() {
  setup
  need oh-my-posh || { teardown; return; }
  check 'oh-my-posh config export --config "$REPO_DIR/zsh/oh-my-posh.json" >/dev/null 2>&1' "oh-my-posh cannot read the config"
  out=$(XDG_CACHE_HOME="$T/cache" oh-my-posh print primary --config "$REPO_DIR/zsh/oh-my-posh.json" --shell zsh 2>&1)
  check '[ -n "$out" ]' "the config renders an empty prompt"
  teardown
}

test_aliases_do_not_replace_shell_words() {
  setup
  need zsh || { teardown; return; }
  out=$(zsh -fc 'source "$1"; for a in ${(k)aliases}; do w=$(zsh -fc "whence -w -- ${(q)a}"); [[ $w == *": builtin" || $w == *": reserved" ]] && print -r -- $w; done' zsh "$REPO_DIR/zsh/aliases.zsh")
  check '[ -z "$out" ]' "an alias has the name of a shell builtin or reserved word: $out"
  teardown
}

test_real_oh_my_posh_ignores_aliases() {
  setup
  need zsh oh-my-posh git || { teardown; return; }
  run --modules zsh --set GREETING=0
  printf 'alias continue=mbc_alias_leak\n' > "$HOME/.zshrc.local"
  mkdir "$T/repo" && git -C "$T/repo" init -q && printf 'a\n' > "$T/repo/f"
  git -C "$T/repo" add f && git -C "$T/repo" -c user.name=t -c user.email=t@t commit -qm init
  printf 'b\n' > "$T/repo/f"
  out=$(cd "$T/repo" && zsh -d -ic 'for f in ${(k)functions}; do [[ $functions[$f] == *mbc_alias_leak* ]] && print -r -- "leak in $f"; done
for f in $precmd_functions; do $f; done; print -r -- "prompt=${#PROMPT}"' 2>&1)
  check '! printf "%s\n" "$out" | grep -q mbc_alias_leak' "an alias changed the oh-my-posh code: $out"
  check 'printf "%s\n" "$out" | grep -q "^prompt=[1-9]"' "oh-my-posh drew no prompt: $out"
  check 'git -C "$T/repo" diff --cached --quiet' "the prompt staged a change"
  teardown
}

test_ssh_agent_conflict_is_skipped() {
  setup
  printf 'eval "$(ssh-agent -s)"\n' >> "$HOME/.zshrc"
  run --modules "zsh ssh-agent"
  check 'grep -q "already sets up ssh-agent" "$T/out"' "no conflict warning"
  check 'grep -q "Skipped  *ssh-agent" "$T/out"' "skipped module not listed"
  check '! grep -q ssh-agent "$HOME/.config/mbconfigs/settings.zsh"' "ssh-agent installed despite conflict"
  run --modules "zsh ssh-agent" --force
  check 'grep -q ssh-agent "$HOME/.config/mbconfigs/settings.zsh"' "--force did not install ssh-agent"
  teardown
}

test_ssh_agent_is_shared() {
  setup
  need zsh ssh-agent || { teardown; return; }
  sock="$T/agent.sock"
  run --modules "zsh ssh-agent" --set GREETING=0 --set SSH_AGENT_SOCK="$sock"
  check '[ "$(env -u SSH_AUTH_SOCK zsh -ic "print \$SSH_AUTH_SOCK" 2>/dev/null | tail -1)" = "$sock" ]' "shell does not use SSH_AGENT_SOCK"
  env -u SSH_AUTH_SOCK zsh -ic true >/dev/null 2>&1
  check '[ "$(pgrep -f "ssh-agent -a $sock" | wc -l | tr -d " ")" = 1 ]' "shells did not share one agent"
  pkill -f "ssh-agent -a $sock" 2>/dev/null
  teardown
}

test_ssh_github_conflict_is_skipped() {
  setup
  printf 'Host github.com\n  User git\n' >> "$HOME/.ssh/config"
  run --modules ssh
  check '[ "$(count_marks "$HOME/.ssh/config")" = 0 ]' "ssh block added despite conflict"
  teardown
}

test_removed_module_removes_block() {
  setup
  run --modules "zsh vim"
  run --modules zsh
  check 'cmp -s "$HOME/.vimrc" "$T/orig/.vimrc"' "vim block not removed"
  teardown
}

test_uninstall_restores_files() {
  setup
  run --modules "zsh git vim ssh"
  run_uninstall
  for f in .zshrc .gitconfig .vimrc; do
    check 'cmp -s "$HOME/$f" "$T/orig/$f"' "uninstall did not restore $f"
  done
  check 'cmp -s "$HOME/.ssh/config" "$T/orig/config"' "uninstall did not restore ssh config"
  check '[ -n "$(ls "$HOME/.config/mbconfigs/backups")" ]' "no backups made"
  teardown
}

# The Ghostty module. G is the folder of the Ghostty files.
# fake_uname OS: a fake uname in $T/bin that says OS (Linux or Darwin), so that
# a test does not depend on the system that runs it. orun and oengine use it.
fake_uname() {
  mkdir -p "$T/bin"
  printf '#!/bin/sh\ncase $1 in -s|"") echo %s ;; *) exec %s "$@" ;; esac\n' "$1" "$(command -v uname)" > "$T/bin/uname"
  chmod +x "$T/bin/uname"
}
orun() { PATH="$T/bin:$PATH" run "$@"; }
oengine() { PATH="$T/bin:$PATH" engine "$@"; }
# old_ghostty_copy: the file that the old installer copied, with a user line added.
old_ghostty_copy() {
  printf 'cursor-style = bar\nmaximize = true\nfont-size = 16\nconfig-file = ?auto/theme.ghostty\nshell-integration-features = ssh-env,ssh-terminfo\n\n# MacOS specific config\n# keybind = cmd+shift+r=new_split:right\n'
}

test_ghostty_block_names_the_fragments_for_the_os() {
  setup
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  orun --modules ghostty
  check '[ "$(count_marks "$G/config.ghostty")" = 1 ]' "config.ghostty does not have one block"
  check 'grep -qF "config-file = \"$HOME/.config/mbconfigs/ghostty/shared.ghostty\"" "$G/config.ghostty"' "the block does not include the shared fragment"
  check 'grep -qF "ghostty/linux.ghostty" "$G/config.ghostty" && ! grep -q "darwin.ghostty" "$G/config.ghostty"' "the block does not name only the Linux fragment"
  check '[ "$(grep "^config-file" "$G/config.ghostty" | tail -1)" = "config-file = ?config.local" ]' "config.local is not the last include"
  check 'grep -q "^config-file = ?auto/theme.ghostty$" "$G/config.ghostty"' "the theme include is not in the block"
  check '[ -f "$HOME/.config/mbconfigs/ghostty/shared.ghostty" ] && [ -f "$HOME/.config/mbconfigs/ghostty/darwin.ghostty" ] && [ -f "$HOME/.config/mbconfigs/ghostty/linux.ghostty" ]' "the fragments are not installed"
  check '[ ! -e "$HOME/.config/mbconfigs/ghostty/block.in" ]' "block.in was installed"
  check '! grep -q "^keybind = cmd" "$HOME/.config/mbconfigs/ghostty/shared.ghostty" && grep -q "^confirm-close-surface = false" "$HOME/.config/mbconfigs/ghostty/linux.ghostty"' "the OS settings are in the wrong fragment"
  check '[ ! -e "$G/config.local" ]' "setup wrote config.local"
  orun --modules ghostty
  check 'grep -q "config.ghostty  no change" "$T/out"' "a second run changed the file"
  fake_uname Darwin
  orun --modules ghostty
  check 'grep -qF "ghostty/darwin.ghostty" "$G/config.ghostty" && ! grep -q "linux.ghostty" "$G/config.ghostty"' "the block does not name only the macOS fragment"
  teardown
}

test_ghostty_uninstall_keeps_the_lines_of_the_user() {
  setup
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  orun --modules ghostty
  printf 'window-padding-x = 10\n' >> "$G/config.ghostty"
  run_uninstall
  check '! grep -q "mbconfigs" "$G/config.ghostty"' "uninstall left the block"
  check 'grep -q "^window-padding-x = 10$" "$G/config.ghostty"' "uninstall removed a line of the user"
  teardown
}

test_ghostty_warns_about_a_line_outside_the_block() {
  setup
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  orun --modules ghostty
  check '! grep -q "outside the mbconfigs block" "$T/out"' "a warning for a file that has only the block"
  printf 'cursor-style = bar\nfont-size = 20\n' >> "$G/config.ghostty"
  orun --modules ghostty
  check 'grep -q "has 1 line outside the mbconfigs block" "$T/out"' "no warning for the line font-size = 20"
  check 'grep -q "^font-size = 20$" "$G/config.ghostty"' "setup changed a line outside the block"
  check '[ ! -e "$G/config.local" ]' "setup wrote config.local for a file that has a block"
  teardown
}

test_ghostty_retires_the_legacy_config() {
  setup
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  mkdir -p "$G"
  printf 'font-size = 16\nkeybind = alt+shift+d=new_split:down\nkeybind=ctrl+x=close_surface\n' > "$G/config"
  oengine check --modules ghostty
  check 'grep -q "ghostty/config  retire: move to the backups folder" "$T/out"' "check does not show the retire step"
  check 'grep -q "config.local  create with 1 line that the repo lacks" "$T/out"' "check does not show config.local"
  check '[ -f "$G/config" ] && [ ! -e "$G/config.local" ]' "check changed the files"
  orun --modules ghostty
  check '[ ! -e "$G/config" ]' "the legacy file is still there"
  check 'grep -c "^[^#]" "$G/config.local" | grep -qx 1 && grep -qx "keybind = ctrl+x=close_surface" "$G/config.local"' "config.local does not have only the extra line"
  check 'find "$HOME/.config/mbconfigs/backups" -path "*/ghostty/config" | grep -q .' "no backup of the legacy file"
  check '[ "$(count_marks "$G/config.ghostty")" = 1 ]' "no block in config.ghostty"
  orun --modules ghostty
  check 'grep -q "config.ghostty  no change" "$T/out" && ! grep -q "retire" "$T/out"' "a second run retired again"
  # A legacy file with nothing that the repo lacks makes no config.local.
  rm -f "$G/config.local"; printf 'font-size = 16\ncursor-style   =   bar\n' > "$G/config"
  orun --modules ghostty
  check '[ ! -e "$G/config" ] && [ ! -e "$G/config.local" ]' "a file with no extra line made a config.local, or stayed"
  teardown
}

test_ghostty_retires_an_old_full_copy() {
  setup
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  mkdir -p "$G"
  { old_ghostty_copy; printf 'window-padding-x = 10\n'; } > "$G/config.ghostty"
  cp "$G/config.ghostty" "$T/old.ghostty"
  orun --modules ghostty
  check '[ "$(count_marks "$G/config.ghostty")" = 1 ] && ! grep -q "font-size = 16\|window-padding" "$G/config.ghostty"' "config.ghostty is not only the block"
  check 'grep -qx "window-padding-x = 10" "$G/config.local" && [ "$(grep -c "^[^#]" "$G/config.local")" = 1 ]' "config.local does not have only the line of the user"
  check 'cmp -s "$T/old.ghostty" "$(find "$HOME/.config/mbconfigs/backups" -path "*/ghostty/config.ghostty" | head -1)"' "the backup is not the old file"
  # A copy with no line of the user makes no config.local.
  rm -f "$G/config.local" "$G/config.ghostty"
  old_ghostty_copy > "$G/config.ghostty"
  orun --modules ghostty
  check '[ ! -e "$G/config.local" ] && [ "$(count_marks "$G/config.ghostty")" = 1 ] && ! grep -q "font-size" "$G/config.ghostty"' "a copy with no extra line was not retired"
  teardown
}

test_ghostty_keeps_the_old_file_when_config_local_exists() {
  setup
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  mkdir -p "$G"
  printf 'font-size = 16\nkeybind = ctrl+x=close_surface\n' > "$G/config"
  printf '# mine\nwindow-padding-x = 4\n' > "$G/config.local"
  cp "$G/config.local" "$T/local.orig"
  orun --modules ghostty
  check '[ -f "$G/config" ] && cmp -s "$G/config.local" "$T/local.orig"' "setup changed a file with a config.local"
  check 'grep -q "config.local exists, so setup did not retire" "$T/out" && grep -q "keybind = ctrl+x=close_surface" "$T/out"' "no warning that shows the lines"
  teardown
}

test_ghostty_check_restores_the_file_when_it_fails() {
  setup
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  mkdir -p "$T/bin"
  orun --modules ghostty
  cp "$G/config.ghostty" "$T/orig/ghostty"
  # The fake says that a file is not valid when it names the new folder.
  printf '#!/bin/sh\ncase $1 in +validate-config) ! grep -q "newdir" "${2#--config-file=}" ;; *) exit 0 ;; esac\n' > "$T/bin/ghostty"
  chmod +x "$T/bin/ghostty"
  orun --dir "$T/newdir" --modules ghostty
  check 'grep -q "not changed: the ghostty check failed" "$T/out"' "no row for the failed check"
  check 'cmp -s "$G/config.ghostty" "$T/orig/ghostty"' "the file was not restored"
  teardown
}

# A real Ghostty. CI has none, and MBC_REQUIRE_ALL must not fail the run, so this
# test skips itself with no need.
test_ghostty_config_local_wins_in_a_real_ghostty() {
  setup
  command -v ghostty >/dev/null || { printf '    skip: ghostty is not installed\n'; teardown; return; }
  G="$XDG_CONFIG_HOME/ghostty"
  fake_uname Linux
  orun --modules ghostty
  check 'ghostty +validate-config' "Ghostty does not accept the block"
  check 'ghostty +show-config | grep -qx "font-size = 16"' "the repo value is not in effect"
  check 'ghostty +show-config | grep -qx "keybind = alt+shift+d=new_split:down"' "the Linux keybind is not in effect"
  printf 'font-size = 13\n' > "$G/config.local"
  check 'ghostty +show-config | grep -qx "font-size = 13"' "config.local does not win"
  teardown
}

test_tmux_block_and_user_settings_win() {
  setup
  need tmux || { teardown; return; }
  printf 'set -g history-limit 1234\n' > "$HOME/.tmux.conf"
  cp "$HOME/.tmux.conf" "$T/orig/"
  run --modules tmux
  check '[ "$(count_marks "$HOME/.tmux.conf")" = 1 ]' ".tmux.conf does not have one block"
  check '[ "$(head -1 "$HOME/.tmux.conf" | grep -c mbconfigs)" = 1 ]' "tmux block is not at the top"
  sock="$T/tmux.sock"
  tmux -S "$sock" -f "$HOME/.tmux.conf" new-session -d
  check '[ "$(tmux -S "$sock" show -gv mouse)" = on ]' "tmux did not load the repo config"
  check '[ "$(tmux -S "$sock" show -gv history-limit)" = 1234 ]' "repo tmux config overrode the user value"
  check '[ "$(tmux -S "$sock" show -gv focus-events)" = on ]' "tmux focus events are off"
  check '! tmux -S "$sock" show -s terminal-overrides | grep -q RGB' "tmux forces true color, which breaks WebSSH"
  check '[ "$(tmux -S "$sock" show -gv status)" = 2 ]' "tmux status area is not two lines"
  check '[ "$(tmux -S "$sock" display -p "#{E:status-format[0]}")" = "#[fill=terminal]" ]' "tmux spacer line is not blank"
  check 'tmux -S "$sock" display -p "#{E:status-format[1]}" | grep -q "range=left"' "tmux status bar is not on the second line"
  check '! tmux -S "$sock" list-keys -T root | grep -q WheelUpStatus' "tmux scroll up over the status area switches windows"
  check '! tmux -S "$sock" list-keys -T root | grep -q WheelDownStatus' "tmux scroll down over the status area switches windows"
  check '[ "$(tmux -S "$sock" list-keys -T root MouseDown1Status | grep -c "switch-client -t =")" = 1 ]' "tmux window click does not select the window"
  for k in c '"' % R B; do
    check 'tmux -S "$sock" list-keys -N -T prefix "$k" | grep -q "mbc: "' "tmux key $k has no mbc note"
  done
  # Run the command of prefix B. A detached session has no client to press it.
  tmux -S "$sock" list-keys -T prefix B | sed 's/^bind-key *-T prefix B *//' >"$T/key-b"
  tmux -S "$sock" source-file "$T/key-b"
  check '[ "$(tmux -S "$sock" show -gv status-position)" = top ]' "tmux prefix B did not move the status bar to the top"
  check 'tmux -S "$sock" display -p "#{E:status-format[0]}" | grep -q "range=left"' "tmux status bar is not on the first line at the top"
  check '[ "$(tmux -S "$sock" display -p "#{E:status-format[1]}")" = "#[fill=terminal]" ]' "tmux spacer line is not next to the panes at the top"
  tmux -S "$sock" source-file "$HOME/.tmux.conf"
  check 'tmux -S "$sock" show -gv @mbc-status-bar | grep -q status-left' "tmux reload lost the status bar"
  check '[ "$(tmux -S "$sock" show -gv status-position)" = top ]' "tmux reload reset the status bar position"
  check 'tmux -S "$sock" show -gv status-style | grep -q bg=colour235' "tmux status bar has no background"
  cap=$(printf '\356\202\266')
  check 'tmux -S "$sock" show -gv status-left | grep -q "$cap"' "tmux session tag has no rounded cap"
  check 'tmux -S "$sock" show -gv window-status-current-format | grep -q "$cap"' "tmux current window has no rounded cap"
  check '[ "$(tmux -S "$sock" display -p "#{w:#{E:window-status-current-format}}")" = "$(tmux -S "$sock" display -p "#{w:#{E:window-status-format}}")" ]' "tmux current and other windows differ in width"
  check 'tmux -S "$sock" list-keys -T prefix R | grep -q "$HOME/.tmux.conf"' "reload key does not use TMUX_CONF"
  tmux -S "$sock" kill-server 2>/dev/null
  run_uninstall
  check 'cmp -s "$HOME/.tmux.conf" "$T/orig/.tmux.conf"' "uninstall did not restore .tmux.conf"
  teardown
}

test_custom_dir_and_paths() {
  setup
  mkdir -p "$T/dots"
  printf 'set hlsearch\n' > "$T/dots/vimrc"
  run --dir "$T/stable dir" --modules vim --set VIMRC="$T/dots/vimrc"
  check 'grep -q "$T/stable dir/vim/vimrc" "$T/dots/vimrc"' "custom dir or VIMRC not used"
  check 'cmp -s "$HOME/.vimrc" "$T/orig/.vimrc"' "default .vimrc was changed"
  check 'vim -Nu "$T/dots/vimrc" -i NONE -es -c "if &relativenumber | qa! | else | cq | endif" </dev/null' "vim did not load the repo vimrc"
  teardown
}

test_moved_clone_keeps_working() {
  setup
  cp -R "$REPO_DIR" "$T/clone"
  ${MBC_TEST_BASH:+"$MBC_TEST_BASH"} "$T/clone/setup.sh" configs --yes --modules zsh --set GREETING=0 >/dev/null 2>&1
  rm -rf "$T/clone"
  check 'zsh -ic "alias amend" 2>/dev/null | grep -q force-with-lease' "install depends on the clone"
  teardown
}

# The greeting does not check commits. ./setup.sh doctor finds an install
# that is out of date.
test_greeting_has_no_commit_line() {
  setup
  need zsh git || { teardown; return; }
  cp -R "$REPO_DIR" "$T/clone"
  ${MBC_TEST_BASH:+"$MBC_TEST_BASH"} "$T/clone/setup.sh" configs --yes --modules zsh >/dev/null 2>&1
  git -C "$T/clone" -c commit.gpgsign=false commit -q --allow-empty -m test
  out=$(zsh -ic true 2>/dev/null)
  check 'printf "%s\n" "$out" | grep -q "welcome to"' "interactive shell did not show the greeting"
  check '! printf "%s\n" "$out" | grep -q "^configs:"' "the greeting shows a commit line"
  rm -rf "$T/clone"
  teardown
}

test_refuses_unsafe_dirs() {
  setup
  run --dir "$HOME"
  check 'grep -q "MBC_DIR cannot be" "$T/out"' "accepted HOME as MBC_DIR"
  mkdir -p "$T/full" && touch "$T/full/x"
  run --dir "$T/full"
  check 'grep -q "not an mbconfigs directory" "$T/out"' "accepted a non-empty foreign dir"
  run --modules "zsh bogus"
  check 'grep -q "unknown module" "$T/out"' "accepted an unknown module"
  teardown
}

test_unmatched_marker_is_not_touched() {
  setup
  printf '# >>> mbconfigs >>>\nalias keep=1\n' >> "$HOME/.zshrc"
  cp "$HOME/.zshrc" "$T/broken"
  run --modules zsh
  check 'cmp -s "$HOME/.zshrc" "$T/broken"' "changed a file with an unmatched marker"
  check 'grep -q "unmatched" "$T/out"' "no warning for unmatched marker"
  run --modules "zsh vim"
  check 'grep -q "~/.vimrc  *added the block" "$T/out"' "a broken .zshrc stopped the other modules"
  check 'grep -q "^Done" "$T/out"' "install stopped before the end"
  teardown
}

test_app_config_not_overwritten() {
  setup
  mkdir -p "$XDG_CONFIG_HOME/zed"
  printf '{}\n' > "$XDG_CONFIG_HOME/zed/settings.json"
  run --modules zed
  check '[ "$(cat "$XDG_CONFIG_HOME/zed/settings.json")" = "{}" ]' "app config overwritten without --force"
  run --modules zed --force
  check 'cmp -s "$XDG_CONFIG_HOME/zed/settings.json" "$REPO_DIR/apps/zed/settings.json"' "--force did not replace app config"
  teardown
}

test_skills_link_and_unlink() {
  setup
  link="$HOME/.claude/skills/planning-workflow"
  run_plan --modules skills
  check '[ ! -e "$link" ] && [ ! -L "$link" ]' "dry run created a skill link"
  check 'grep -q "link the planning-workflow skill" "$T/out"' "dry run did not list the link"
  run --modules skills
  check '[ "$(readlink "$link")" = "$HOME/.config/mbconfigs/skills/planning-workflow" ]' "skill link does not point into MBC_DIR"
  check '[ -f "$link/SKILL.md" ]' "SKILL.md not readable through the link"
  run
  check 'grep -q "planning-workflow  *no change" "$T/out"' "second run changed the link"
  run --modules zsh
  check '[ ! -L "$link" ]' "removed module kept the link"
  run --modules skills
  run_uninstall
  check '[ ! -L "$link" ]' "uninstall kept the link"
  teardown
}

test_skills_dirs_and_conflicts() {
  setup
  mkdir -p "$HOME/.claude/skills/planning-workflow" "$T/agent/skills"
  touch "$HOME/.claude/skills/planning-workflow/mine"
  ln -s "$T/elsewhere" "$T/agent/skills/user-skill"
  ln -s "$HOME/.config/mbconfigs/skills/old-skill" "$T/agent/skills/old-skill"
  run --modules skills --set SKILL_DIRS="~/.claude/skills:$T/agent/skills/"
  check '[ -f "$HOME/.claude/skills/planning-workflow/mine" ]' "replaced a real skill folder without --force"
  check 'grep -q "is not an mbconfigs link" "$T/out"' "no warning for an existing skill folder"
  check '[ -L "$T/agent/skills/planning-workflow" ]' "second SKILL_DIRS entry not linked"
  check '[ -L "$T/agent/skills/user-skill" ]' "removed a link that mbconfigs does not own"
  check '[ ! -L "$T/agent/skills/old-skill" ]' "kept a link to a skill that is gone"
  run --force
  check '[ -L "$HOME/.claude/skills/planning-workflow" ]' "--force did not replace the skill folder"
  check '[ -n "$(find "$HOME/.config/mbconfigs/backups" -name mine)" ]' "--force did not back up the skill folder"
  run --set SKILL_DIRS=relative/path
  check 'grep -q "must be an absolute path" "$T/out"' "accepted a relative SKILL_DIRS entry"
  teardown
}

test_repo_skills_are_valid() {
  local d name
  for d in "$REPO_DIR"/skills/*/; do
    d=${d%/}; name=${d##*/}
    check '[ "$(head -1 "$d/SKILL.md")" = "---" ]' "$name: SKILL.md has no front matter"
    check 'grep -qx "name: $name" "$d/SKILL.md"' "$name: name does not match the folder"
    check 'grep -qE "^description: .{20,}" "$d/SKILL.md"' "$name: no description"
    check 'printf %s "$name" | grep -qE "^[a-z0-9]+(-[a-z0-9]+)*$"' "$name: name is not lowercase with hyphens"
  done
}

fake_plugins() {
  local p="$T/brew/share"
  mkdir -p "$p/zsh-autosuggestions" "$p/zsh-syntax-highlighting"
  printf '_zsh_autosuggest_start() { :; }\ntypeset FAKE_AS_VAR=1\nMBC_ORDER+=(as)\n' > "$p/zsh-autosuggestions/zsh-autosuggestions.zsh"
  printf 'ZSH_HIGHLIGHT_VERSION=fake\nMBC_ORDER+=(hl)\n' > "$p/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
}

test_plugins_load_in_order_and_stay_global() {
  setup
  need zsh || { teardown; return; }
  fake_plugins
  run --modules zsh --set GREETING=0
  check '[ "$(MBC_PLUGIN_SEARCH="$T/brew" zsh -ic "print -r -- \${MBC_ORDER[*]} \$FAKE_AS_VAR" 2>/dev/null | tail -1)" = "as hl 1" ]' "plugins not loaded in order, or plugin variables not global"
  check '[ "$(HOMEBREW_PREFIX="$T/brew" MBC_PLUGIN_SEARCH="$T/brew" zsh -ic "print -r -- \${MBC_ORDER[*]}" 2>/dev/null | tail -1)" = "as hl" ]' "HOMEBREW_PREFIX not used"
  teardown
}

test_plugins_not_loaded_twice() {
  setup
  need zsh || { teardown; return; }
  fake_plugins
  printf 'source "%s"\n' "$T/brew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" >> "$HOME/.zshrc"
  run --modules zsh --set GREETING=0
  check '[ "$(MBC_PLUGIN_SEARCH="$T/brew" zsh -ic "print -r -- \${MBC_ORDER[*]}" 2>/dev/null | tail -1)" = "hl as" ]' "a plugin loaded twice"
  teardown
}

test_missing_plugins_are_reported() {
  setup
  need zsh || { teardown; return; }
  mkdir -p "$T/empty"
  MBC_PLUGIN_SEARCH="$T/empty" run --modules zsh --set GREETING=0
  check 'grep -q "Missing  *zsh-autosuggestions zsh-syntax-highlighting" "$T/out"' "missing plugins not reported"
  check 'grep -q "Install with  *brew install\|Install with  *sudo" "$T/out"' "no install command shown"
  # -d skips the system rc files. Ubuntu's /etc/zsh/zshrc runs compinit, which can stop at a prompt with no terminal.
  err=$(MBC_PLUGIN_SEARCH="$T/empty" zsh -d -ic true 2>&1 >/dev/null)
  check '[ -z "$err" ]' "shell printed errors with plugins missing: $err"
  fake_plugins
  MBC_PLUGIN_SEARCH="$T/brew" run
  check '! grep -q "Missing  *zsh-" "$T/out"' "installed plugins reported as missing"
  teardown
}

test_real_plugins_load() {
  setup
  need zsh || { teardown; return; }
  MBC_PLUGIN_CHECK_OUT=$(MBC_PLUGINS_CHECK=1 zsh -f -c "source $REPO_DIR/zsh/plugins.zsh")
  [ -z "$MBC_PLUGIN_CHECK_OUT" ] || { skip "zsh plugins are not installed"; teardown; return; }
  run --modules zsh --set GREETING=0
  check '[ "$(zsh -ic "print \${+functions[_zsh_autosuggest_start]} \${ZSH_HIGHLIGHT_VERSION:+set}" 2>/dev/null | tail -1)" = "1 set" ]' "installed plugins did not load"
  err=$(zsh -d -ic true 2>&1 >/dev/null)
  check '[ -z "$err" ]' "shell printed errors with real plugins: $err"
  teardown
}

# The module table (lib/modules.sh) must agree with the docs and the repo.
test_each_module_is_in_the_docs_and_the_repo() {
  setup
  known=$(bash -c '. "$1/lib/modules.sh"; known_modules' _ "$REPO_DIR")
  setup_sh --help
  cp "$T/out" "$T/usage"
  for m in $known; do
    check 'grep -E "^Default modules|Opt-in modules" "$REPO_DIR/README.md" | grep -qE "(^|[^a-z-])$m([^a-z-]|$)"' "README.md does not list the module $m"
    check 'grep -qE "^#   $m " "$REPO_DIR/install.conf.example"' "install.conf.example does not list the module $m"
    check 'grep -qE "(^|[^a-z-])$m([^a-z-]|$)" "$T/usage"' "the usage text does not list the module $m"
  done
  engine settings
  cp "$T/out" "$T/settings"
  bash -c '. "$1/lib/modules.sh"; printf "%s\n" "$BLOCK_MODULES"' _ "$REPO_DIR" > "$T/table"
  while IFS='|' read -r name key pos c mode; do
    check '[ -f "$REPO_DIR/$name/block.in" ]' "module $name has no $name/block.in"
    check 'grep -q "^$key=" "$T/settings"' "module $name: setting $key is not a saved setting"
    check 'grep -q "^$key=" "$REPO_DIR/install.conf.example"' "install.conf.example does not show $key"
    check 'case $pos in top|bottom) true ;; *) false ;; esac' "module $name: position $pos is not top or bottom"
    check 'case $mode in 600|644) true ;; *) false ;; esac' "module $name: unexpected mode $mode"
  done < "$T/table"
  bash -c '. "$1/lib/modules.sh"; printf "%s\n" "$APP_MODULES"' _ "$REPO_DIR" > "$T/table"
  while IFS='|' read -r name key src; do
    check '[ -f "$REPO_DIR/$src" ]' "app module $name: $src is not in the repo"
    check 'grep -q "^$key=" "$T/settings"' "app module $name: setting $key is not a saved setting"
    check 'grep -q "^$key=" "$REPO_DIR/install.conf.example"' "install.conf.example does not show $key"
  done < "$T/table"
  bash -c '. "$1/lib/modules.sh"; printf "%s\n" "$LINK_MODULES"' _ "$REPO_DIR" > "$T/table"
  while IFS='|' read -r name key noun marker title; do
    check '[ -d "$REPO_DIR/$name" ]' "link module $name: no folder in the repo"
    check 'grep -q "^$key=" "$T/settings"' "link module $name: setting $key is not a saved setting"
    check 'grep -q "^$key=" "$REPO_DIR/install.conf.example"' "install.conf.example does not show $key"
    check 'ls "$REPO_DIR/$name"/*/"$marker" >/dev/null 2>&1' "link module $name: no item has $marker"
  done < "$T/table"
  teardown
}

# The block body comes from the block.in file. An & or a space in a path must
# stay as it is.
test_block_body_keeps_special_characters() {
  setup
  run --dir "$T/a&b c" --modules "zsh git vim tmux ssh" --set TMUX_CONF="$T/t&t.conf" --set GREETING=0
  check 'grep -qF "source \"$T/a&b c/zsh/init.zsh\"" "$HOME/.zshrc"' "zsh block changed the path"
  check 'grep -qF "path = \"$T/a&b c/git/gitconfig\"" "$HOME/.gitconfig"' "git block changed the path"
  check 'grep -qF "fnameescape('"'"'$T/a&b c/vim/vimrc'"'"')" "$HOME/.vimrc"' "vim block changed the path"
  check 'grep -qF "Include \"$T/a&b c/ssh/config\"" "$HOME/.ssh/config"' "ssh block changed the path"
  check 'grep -qF "source-file -q \"$T/a&b c/tmux/tmux.conf\"" "$T/t&t.conf"' "tmux block changed the path"
  check 'grep -qF "R source-file \"$T/t&t.conf\" \\; display-message" "$T/t&t.conf"' "tmux reload key does not name the tmux config"
  check '[ ! -e "$T/a&b c/zsh/block.in" ] && [ ! -e "$T/a&b c/ssh/block.in" ]' "a block.in file was installed"
  teardown
}

# A run with no --modules starts from the saved list. --modules replaces it, and
# the output says so.
test_saved_module_list_and_the_override() {
  setup
  run --modules "zsh git"
  check '! grep -q "Saved list" "$T/out"' "said that a first list replaced a saved one"
  run
  check 'grep -qF "MODULES=zsh\ git" "$HOME/.config/mbconfigs/install.conf"' "a run with no --modules changed the saved list"
  check '[ ! -e "$HOME/.tmux.conf" ]' "a run with no --modules installed a module that is not saved"
  check '! grep -q "Saved list" "$T/out"' "said that the saved list was replaced with no option"
  engine install --dry-run --modules "zsh"
  check 'grep -q "Saved list  *this list will replace it. It was: zsh git" "$T/out"' "a dry run did not say that the list replaces the saved one"
  check 'grep -qF "MODULES=zsh\ git" "$HOME/.config/mbconfigs/install.conf"' "a dry run changed the saved list"
  run --modules "zsh"
  check 'grep -q "Saved list  *replaced. It was: zsh git" "$T/out"' "the override was not reported"
  check 'grep -qF "MODULES=zsh " "$HOME/.config/mbconfigs/install.conf" || grep -q "^MODULES=zsh$" "$HOME/.config/mbconfigs/install.conf"' "the new list is not saved"
  run --config "$HOME/.config/mbconfigs/install.conf" --modules "zsh git"
  check '! grep -q "Saved list" "$T/out"' "reported a saved list with --config"
  teardown
}

test_saved_unknown_module_is_dropped_with_a_warning() {
  setup
  run --modules "zsh git"
  sed -i.bak 's/^MODULES=.*/MODULES=zsh\\ oldmodule\\ git/' "$HOME/.config/mbconfigs/install.conf"
  check 'grep -q "^MODULES=zsh.*oldmodule" "$HOME/.config/mbconfigs/install.conf"' "the test did not write the bad name"
  engine check
  check '! grep -q "ERROR" "$T/out" && grep -q "saved module list names oldmodule" "$T/out"' "a saved list with an old name stops check"
  run
  check 'grep -q "saved module list names oldmodule" "$T/out"' "no warning for the old name"
  check '! grep -q "^MODULES=.*oldmodule" "$HOME/.config/mbconfigs/install.conf"' "the install saved the old name again"
  check 'grep -qF "MODULES=zsh\ git" "$HOME/.config/mbconfigs/install.conf"' "the install did not save the kept modules"
  run
  check '! grep -q "oldmodule" "$T/out"' "the warning came back after the install saved the list"
  check '! engine install --modules "zsh oldmodule"' "a command line name that is not a module was accepted"
  check 'grep -q "unknown module: oldmodule" "$T/out"' "no error for a command line name"
  teardown
}

test_modules_seen_is_saved_and_checked() {
  setup
  run --modules zsh --set "MODULES_SEEN=zsh git ssh-agent"
  check 'grep -qF "MODULES_SEEN=zsh\ git\ ssh-agent" "$HOME/.config/mbconfigs/install.conf"' "MODULES_SEEN not saved"
  run
  check 'grep -qF "MODULES_SEEN=zsh\ git\ ssh-agent" "$HOME/.config/mbconfigs/install.conf"' "a plain install lost MODULES_SEEN"
  run --set "MODULES_SEEN=Bad!"
  check 'grep -q "MODULES_SEEN has a bad name" "$T/out"' "a bad MODULES_SEEN was accepted"
  teardown
}

test_module_info_lists_each_module() {
  setup
  known=$(bash -c '. "$1/lib/modules.sh"; known_modules' _ "$REPO_DIR")
  info=$(bash -c '. "$1/lib/modules.sh"; printf "%s\n" "$MODULE_INFO" | cut -d"|" -f1 | tr "\n" " "' _ "$REPO_DIR")
  check '[ "${info% }" = "$known" ]' "MODULE_INFO and the modules differ. Info: $info. Modules: $known."
  bash -c '. "$1/lib/modules.sh"; printf "%s\n" "$MODULE_INFO"' _ "$REPO_DIR" > "$T/info"
  while IFS='|' read -r name help cmd app; do
    check '[ -n "$help" ]' "module $name has no help text"
  done < "$T/info"
  teardown
}

run_tests
