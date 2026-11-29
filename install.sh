#!/usr/bin/env bash
# Install mbconfigs into a stable directory and hook it into existing dotfiles.
# Run ./install.sh --help for usage.

set -euo pipefail

REPO_DIR=$(cd "$(dirname "$0")" && pwd -P)
BEGIN_MARK='>>> mbconfigs >>>'
END_MARK='<<< mbconfigs <<<'
STAMP=$(date +%Y%m%d-%H%M%S)
KNOWN_MODULES="zsh git vim ssh ssh-agent ghostty zed vscode"
CONF_KEYS="MBC_DIR MODULES GREETING GIT_SSH_PUSH SSH_KEY SSH_AGENT_SOCK SSH_AGENT_ONLY_REMOTE ZSHRC GITCONFIG VIMRC SSH_CONFIG GHOSTTY_CONFIG ZED_SETTINGS VSCODE_SETTINGS"
PATH_KEYS="MBC_DIR SSH_KEY SSH_AGENT_SOCK ZSHRC GITCONFIG VIMRC SSH_CONFIG GHOSTTY_CONFIG ZED_SETTINGS VSCODE_SETTINGS"

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

Copy the config fragments to MBC_DIR (default ~/.config/mbconfigs) and add a
marked block to each dotfile that loads them. Running it again updates the
copy and replaces the blocks in place. The clone can move after install.

Options:
  -n, --dry-run        Show the changes. Change nothing.
  -f, --force          Install modules even if they conflict with existing
                       settings. Replace app configs that differ (with backup).
  -c, --config FILE    Read settings from FILE. Default: MBC_DIR/install.conf
                       from the last run, if it exists.
  -d, --dir DIR        Install to DIR. Same as --set MBC_DIR=DIR.
  -m, --modules LIST   Space-separated modules. Same as --set MODULES=LIST.
  -s, --set KEY=VALUE  Override one setting. You can repeat it.
  -u, --uninstall      Remove the marked blocks from all dotfiles.
  -h, --help           Show this help.

Modules: zsh git vim ssh ssh-agent ghostty zed vscode
See install.conf.example for all settings.
EOF
}

info() { printf '  %s\n' "$*"; }
warn() { printf '  WARNING: %s\n' "$*" >&2; WARNINGS=$((WARNINGS + 1)); }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
WARNINGS=0

# ---Defaults---
XDG=${XDG_CONFIG_HOME:-$HOME/.config}
MBC_DIR=${MBC_DIR:-$XDG/mbconfigs}
MODULES="zsh git vim"
GREETING=1
GIT_SSH_PUSH=1
SSH_KEY="$HOME/.ssh/id_ed25519"
SSH_AGENT_SOCK="$HOME/.ssh/agent.sock"
SSH_AGENT_ONLY_REMOTE=0
ZSHRC="$HOME/.zshrc"
GITCONFIG="$HOME/.gitconfig"
VIMRC="$HOME/.vimrc"
SSH_CONFIG="$HOME/.ssh/config"
GHOSTTY_CONFIG="$XDG/ghostty/config.ghostty"
ZED_SETTINGS="$XDG/zed/settings.json"
case $(uname -s) in
  Darwin) VSCODE_SETTINGS="$HOME/Library/Application Support/Code/User/settings.json" ;;
  *) VSCODE_SETTINGS="$XDG/Code/User/settings.json" ;;
esac

# ---Arguments---
DRY_RUN=0 FORCE=0 UNINSTALL=0 CONFIG_FILE=""
OVERRIDES=()
while [ $# -gt 0 ]; do
  case $1 in
    -n|--dry-run) DRY_RUN=1 ;;
    -f|--force) FORCE=1 ;;
    -u|--uninstall) UNINSTALL=1 ;;
    -c|--config) [ $# -ge 2 ] || die "$1 needs a value"; CONFIG_FILE=$2; shift ;;
    -d|--dir) [ $# -ge 2 ] || die "$1 needs a value"; OVERRIDES+=("MBC_DIR=$2"); shift ;;
    -m|--modules) [ $# -ge 2 ] || die "$1 needs a value"; OVERRIDES+=("MODULES=$2"); shift ;;
    -s|--set) [ $# -ge 2 ] || die "$1 needs a value"; OVERRIDES+=("$2"); shift ;;
    -h|--help) usage; exit 0 ;;
    *) usage >&2; die "unknown option: $1" ;;
  esac
  shift
done

in_list() { case " $2 " in *" $1 "*) return 0 ;; esac; return 1; }

expand_tilde() {
  case $1 in
    "~") printf '%s' "$HOME" ;;
    "~/"*) printf '%s' "$HOME/${1#\~/}" ;;
    *) printf '%s' "$1" ;;
  esac
}

apply_overrides() {
  local kv key
  for kv in ${OVERRIDES[@]+"${OVERRIDES[@]}"}; do
    case $kv in *=*) ;; *) die "--set needs KEY=VALUE, got: $kv" ;; esac
    key=${kv%%=*}
    in_list "$key" "$CONF_KEYS" || die "unknown setting: $key"
    printf -v "$key" '%s' "${kv#*=}"
  done
}

# --dir decides where to look for the saved install.conf, so apply overrides
# once before loading it and once after, so the command line always wins.
apply_overrides
MBC_DIR=$(expand_tilde "$MBC_DIR")
if [ -n "$CONFIG_FILE" ]; then
  [ -r "$CONFIG_FILE" ] || die "cannot read config file: $CONFIG_FILE"
  # shellcheck disable=SC1090
  . "$CONFIG_FILE"
elif [ -r "$MBC_DIR/install.conf" ]; then
  # shellcheck disable=SC1090
  . "$MBC_DIR/install.conf"
fi
apply_overrides

for key in $PATH_KEYS; do
  printf -v "$key" '%s' "$(expand_tilde "${!key}")"
  case ${!key} in /*) ;; *) die "$key must be an absolute path: ${!key}" ;; esac
done
for m in $MODULES; do
  in_list "$m" "$KNOWN_MODULES" || die "unknown module: $m (known: $KNOWN_MODULES)"
done

# Paths that go into dotfiles must be safe to quote.
for key in MBC_DIR SSH_KEY SSH_AGENT_SOCK; do
  case ${!key} in
    *[\"\'\$\`\\]*|*$'\n'*) die "$key must not contain quotes, \$, backticks, backslashes, or newlines" ;;
  esac
done

MBC_DIR=${MBC_DIR%/}
case $MBC_DIR in
  ""|/|"$HOME"|"$REPO_DIR"|"$REPO_DIR"/*) die "MBC_DIR cannot be $MBC_DIR. Use a directory outside the repo." ;;
esac
if [ -d "$MBC_DIR" ] && [ ! -f "$MBC_DIR/.mbconfigs" ] && [ -n "$(ls -A "$MBC_DIR")" ]; then
  die "$MBC_DIR is not empty and is not an mbconfigs directory. Choose another MBC_DIR."
fi

# ---Marked blocks---

# Print FILE without the mbconfigs block.
strip_block() {
  [ -f "$1" ] || return 0
  awk -v b="$BEGIN_MARK" -v e="$END_MARK" '
    index($0, b) { skip = 1; next }
    skip && index($0, e) { skip = 0; next }
    !skip { print }' "$1"
}

markers_ok() {
  [ -f "$1" ] || return 0
  local b e
  b=$(grep -cF -- "$BEGIN_MARK" "$1" || true)
  e=$(grep -cF -- "$END_MARK" "$1" || true)
  [ "$b" = "$e" ] && [ "$b" -le 1 ]
}

backup() {
  local src=$1 dest
  dest="$MBC_DIR/backups/$STAMP${src}"
  mkdir -p "$(dirname "$dest")"
  cp -p "$src" "$dest"
  printf '%s' "$dest"
}

validate() {
  local kind=$1 file=$2
  case $kind in
    zsh) command -v zsh >/dev/null || return 0; zsh -n "$file" 2>/dev/null ;;
    git) git config --file "$file" --includes --list >/dev/null 2>&1 ;;
    ssh) command -v ssh >/dev/null || return 0; ssh -G -F "$file" github.com >/dev/null 2>&1 ;;
    vim) command -v vim >/dev/null || return 0; vim -Nu "$file" -i NONE -es -c 'qa!' </dev/null >/dev/null 2>&1 ;;
    *) return 0 ;;
  esac
}

# write_file KIND FILE NEWCONTENT_FILE MODE
# Write new content to FILE: show a diff on dry run, back up, validate, and
# roll back if FILE was valid before and is not valid after.
write_file() {
  local kind=$1 file=$2 new=$3 mode=$4 before_ok=1 saved=""
  if [ -f "$file" ] && cmp -s "$file" "$new"; then
    info "$file: unchanged"
    return 0
  fi
  if [ "$DRY_RUN" = 1 ]; then
    info "$file: would change:"
    if [ -f "$file" ]; then diff -u "$file" "$new" | sed 's/^/    /' || true
    else diff -u /dev/null "$new" | sed 's/^/    /' || true
    fi
    return 0
  fi
  if [ -f "$file" ]; then
    validate "$kind" "$file" || before_ok=0
    saved=$(backup "$file")
    [ -L "$file" ] && info "$file is a symlink; writing to $(readlink "$file")"
    cat "$new" > "$file"
  else
    mkdir -p "$(dirname "$file")"
    (umask 077; cat "$new" > "$file")
    chmod "$mode" "$file"
  fi
  if ! validate "$kind" "$file"; then
    if [ "$before_ok" = 1 ]; then
      if [ -n "$saved" ]; then cat "$saved" > "$file"; else rm -f "$file"; fi
      warn "$file failed the $kind check after the change. Restored it."
      return 1
    fi
    warn "$file failed the $kind check before and after the change."
  fi
  if [ -n "$saved" ]; then info "$file: updated (backup: $saved)"; else info "$file: created"; fi
}

# set_block KIND FILE top|bottom COMMENT MODE BODY
set_block() {
  local kind=$1 file=$2 pos=$3 c=$4 mode=$5 body=$6 tmp
  markers_ok "$file" || { warn "$file has unmatched or repeated mbconfigs markers. Fix it by hand. Skipped."; return 1; }
  tmp=$(mktemp)
  {
    [ "$pos" = bottom ] && strip_block "$file"
    printf '%s %s Managed by mbconfigs install.sh. Edits in this block are replaced.\n' "$c" "$BEGIN_MARK"
    printf '%s\n' "$body"
    printf '%s %s\n' "$c" "$END_MARK"
    [ "$pos" = top ] && strip_block "$file"
  } > "$tmp"
  write_file "$kind" "$file" "$tmp" "$mode" || true
  rm -f "$tmp"
}

remove_block() {
  local kind=$1 file=$2 tmp
  [ -f "$file" ] || return 0
  grep -qF -- "$BEGIN_MARK" "$file" || return 0
  markers_ok "$file" || { warn "$file has unmatched or repeated mbconfigs markers. Fix it by hand. Skipped."; return 1; }
  tmp=$(mktemp)
  strip_block "$file" > "$tmp"
  write_file "$kind" "$file" "$tmp" 600 || true
  rm -f "$tmp"
}

# Print FILE without the mbconfigs block, to a temp file for grep.
existing() {
  local tmp
  tmp=$(mktemp)
  strip_block "$1" > "$tmp"
  printf '%s' "$tmp"
}

# ---Uninstall---
if [ "$UNINSTALL" = 1 ]; then
  printf 'Removing mbconfigs blocks\n'
  remove_block zsh "$ZSHRC"
  remove_block git "$GITCONFIG"
  remove_block vim "$VIMRC"
  remove_block ssh "$SSH_CONFIG"
  printf '\nDone. App configs were not changed. To delete the installed files, remove %s\n' "$MBC_DIR"
  exit 0
fi

# ---Conflict checks---
printf 'Checking existing dotfiles\n'
ACTIVE=$MODULES
drop() { ACTIVE=$(printf '%s\n' $ACTIVE | { grep -vx -- "$1" || true; } | tr '\n' ' '); }

tmp=$(existing "$ZSHRC")
if in_list ssh-agent "$ACTIVE"; then
  if ! in_list zsh "$ACTIVE"; then
    warn "ssh-agent needs the zsh module. Skipped ssh-agent."; drop ssh-agent
  elif grep -qE 'ssh-agent|SSH_AUTH_SOCK' "$tmp"; then
    if [ "$FORCE" = 1 ]; then
      warn "$ZSHRC already sets up ssh-agent. Installing ssh-agent anyway (--force)."
    else
      warn "$ZSHRC already sets up ssh-agent. Remove those lines, then run again. Skipped ssh-agent."
      drop ssh-agent
    fi
  fi
fi
if in_list zsh "$ACTIVE" && [ "$GREETING" = 1 ] && grep -qi 'welcome to' "$tmp"; then
  warn "$ZSHRC already prints a greeting. Set GREETING=0 to show only one."
fi
rm -f "$tmp"

tmp=$(existing "$GITCONFIG")
if in_list git "$ACTIVE" && [ "$GIT_SSH_PUSH" = 1 ] && grep -qiE 'insteadof *= *https://github\.com/?' "$tmp"; then
  warn "$GITCONFIG already rewrites GitHub URLs with insteadOf. It sends clones over SSH too. Consider removing it."
fi
rm -f "$tmp"

tmp=$(existing "$SSH_CONFIG")
if in_list ssh "$ACTIVE"; then
  if grep -qiE '^[[:space:]]*Host[[:space:]].*github\.com' "$tmp"; then
    if [ "$FORCE" = 1 ]; then
      warn "$SSH_CONFIG already has a github.com block. The mbconfigs values come first and win (--force)."
    else
      warn "$SSH_CONFIG already has a github.com block. Remove it, then run again. Skipped ssh."
      drop ssh
    fi
  fi
  if in_list ssh "$ACTIVE" && [ ! -f "$SSH_KEY" ]; then
    warn "SSH key $SSH_KEY does not exist. Set SSH_KEY to your key."
  fi
fi
rm -f "$tmp"

# ---Copy files to MBC_DIR---
printf 'Installing to %s\n' "$MBC_DIR"
if [ "$DRY_RUN" = 1 ]; then
  info "would copy zsh, git, vim, and ssh files and write settings.zsh and install.conf"
else
  mkdir -p "$MBC_DIR"
  touch "$MBC_DIR/.mbconfigs"
  for d in zsh git vim ssh; do
    rm -rf "${MBC_DIR:?}/$d"
    cp -R "$REPO_DIR/$d" "$MBC_DIR/$d"
  done

  if [ "$GIT_SSH_PUSH" = 1 ]; then
    printf '[include]\n\tpath = ssh-push.gitconfig\n' >> "$MBC_DIR/git/gitconfig"
  fi

  SSH_KEY="$SSH_KEY" awk '{
      line = $0; out = ""
      while ((i = index(line, "@SSH_KEY@")) > 0) {
        out = out substr(line, 1, i - 1) ENVIRON["SSH_KEY"]
        line = substr(line, i + 9)
      }
      print out line
    }' "$REPO_DIR/ssh/config.in" > "$MBC_DIR/ssh/config"
  rm -f "$MBC_DIR/ssh/config.in"
  chmod 700 "$MBC_DIR/ssh"
  chmod 600 "$MBC_DIR/ssh/config"

  {
    printf '# Generated by install.sh. Edit install.conf and run install.sh again.\n'
    printf 'MBC_MODULES=(%s)\n' "$ACTIVE"
    printf 'MBC_GREETING=%q\n' "$GREETING"
    printf 'MBC_SSH_KEY=%q\n' "$SSH_KEY"
    printf 'MBC_SSH_AGENT_SOCK=%q\n' "$SSH_AGENT_SOCK"
    printf 'MBC_SSH_AGENT_ONLY_REMOTE=%q\n' "$SSH_AGENT_ONLY_REMOTE"
  } > "$MBC_DIR/settings.zsh"

  {
    printf '# Saved by install.sh. Edit and run install.sh again to apply.\n'
    for key in $CONF_KEYS; do printf '%s=%q\n' "$key" "${!key}"; done
  } > "$MBC_DIR/install.conf"
fi

# ---Dotfile blocks---
printf 'Updating dotfiles\n'
if in_list zsh "$ACTIVE"; then
  set_block zsh "$ZSHRC" bottom '#' 644 "[ -r \"$MBC_DIR/zsh/init.zsh\" ] && source \"$MBC_DIR/zsh/init.zsh\""
else
  remove_block zsh "$ZSHRC"
fi
if in_list git "$ACTIVE"; then
  set_block git "$GITCONFIG" top '#' 644 "$(printf '[include]\n\tpath = "%s/git/gitconfig"' "$MBC_DIR")"
else
  remove_block git "$GITCONFIG"
fi
if in_list vim "$ACTIVE"; then
  set_block vim "$VIMRC" top '"' 644 "execute 'silent! source ' . fnameescape('$MBC_DIR/vim/vimrc')"
else
  remove_block vim "$VIMRC"
fi
if in_list ssh "$ACTIVE"; then
  if [ "$DRY_RUN" != 1 ] && [ ! -d "$(dirname "$SSH_CONFIG")" ]; then
    mkdir -p "$(dirname "$SSH_CONFIG")"; chmod 700 "$(dirname "$SSH_CONFIG")"
  fi
  set_block ssh "$SSH_CONFIG" top '#' 600 "Include \"$MBC_DIR/ssh/config\""
else
  remove_block ssh "$SSH_CONFIG"
fi

# ---zsh plugins---
# A package manager installs the plugins. Tell the user how, if any are missing.
if in_list zsh "$ACTIVE" && command -v zsh >/dev/null; then
  missing=$(MBC_PLUGINS_CHECK=1 zsh -f -c 'source "$1"' zsh "$REPO_DIR/zsh/plugins.zsh" | tr '\n' ' ')
  missing=${missing% }
  if [ -n "$missing" ]; then
    if command -v brew >/dev/null; then cmd="brew install $missing"
    elif command -v dnf >/dev/null; then cmd="sudo dnf install $missing"
    elif command -v apt >/dev/null; then cmd="sudo apt install $missing"
    elif command -v pacman >/dev/null; then cmd="sudo pacman -S $missing"
    else cmd=""
    fi
    printf 'Optional zsh plugins not installed: %s\n' "$missing"
    if [ -n "$cmd" ]; then info "Install them with: $cmd"
    else info "Install them with your package manager. See README.md."
    fi
    info "New shells load them after install. You do not need to run install.sh again."
  fi
fi

# ---App configs---
# Copy each app config only if the target is missing. Apps write to their own
# settings files, so a copy is safer than a symlink into MBC_DIR.
install_app() {
  local name=$1 src=$2 target=$3
  if [ -f "$target" ] && cmp -s "$src" "$target"; then
    info "$target: unchanged"
  elif [ ! -e "$target" ]; then
    if [ "$DRY_RUN" = 1 ]; then info "$target: would copy from $name"
    else mkdir -p "$(dirname "$target")"; cp "$src" "$target"; info "$target: created"
    fi
  elif [ "$FORCE" = 1 ]; then
    if [ "$DRY_RUN" = 1 ]; then
      info "$target: would replace:"; diff -u "$target" "$src" | sed 's/^/    /' || true
    else
      info "$target: replaced (backup: $(backup "$target"))"; cp "$src" "$target"
    fi
  else
    warn "$target differs from the $name config in the repo. Skipped. Use --force to replace it."
  fi
}

if in_list ghostty "$ACTIVE" || in_list zed "$ACTIVE" || in_list vscode "$ACTIVE"; then
  printf 'Updating app configs\n'
fi
if in_list ghostty "$ACTIVE"; then
  legacy="$(dirname "$GHOSTTY_CONFIG")/config"
  if [ "$FORCE" != 1 ] && [ ! -e "$GHOSTTY_CONFIG" ] && [ -e "$legacy" ]; then
    warn "Ghostty already has a config at $legacy. Set GHOSTTY_CONFIG to it, or use --force. Skipped ghostty."
  else
    install_app ghostty "$REPO_DIR/apps/ghostty/config.ghostty" "$GHOSTTY_CONFIG"
  fi
fi
in_list zed "$ACTIVE" && install_app zed "$REPO_DIR/apps/zed/settings.json" "$ZED_SETTINGS"
in_list vscode "$ACTIVE" && install_app vscode "$REPO_DIR/apps/vscode/settings.json" "$VSCODE_SETTINGS"

printf '\nDone. Modules: %s\n' "${ACTIVE:-none}"
[ "$DRY_RUN" = 1 ] && printf 'Dry run: nothing was changed.\n'
[ "$WARNINGS" -gt 0 ] && printf '%s warning(s). See above.\n' "$WARNINGS"
exit 0
