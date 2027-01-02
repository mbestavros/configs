#!/usr/bin/env bash
# The config engine of setup.sh: install mbconfigs into a stable directory and
# hook it into existing dotfiles. It never asks a question. Use ./setup.sh.

set -euo pipefail

REPO_DIR=$(cd "$(dirname "$0")/.." && pwd -P)
# shellcheck source=lib/output.sh
. "$REPO_DIR/lib/output.sh"
# shellcheck source=lib/modules.sh
. "$REPO_DIR/lib/modules.sh"
BEGIN_MARK='>>> mbconfigs >>>'
END_MARK='<<< mbconfigs <<<'
STAMP=$(date +%Y%m%d-%H%M%S)
KNOWN_MODULES=$(known_modules)
# The oldest oh-my-posh that the prompt config was tested with. An older one
# ignores the keys that it does not know, with no error.
OMP_MIN_VERSION=33.6.1
CONF_KEYS="MBC_DIR MODULES MODULES_SEEN BREW_GROUPS LOGIN_SHELL GREETING PROMPT_THEME GIT_SSH_PUSH SSH_KEY SSH_AGENT_SOCK SSH_AGENT_ONLY_REMOTE ZSHRC GITCONFIG VIMRC TMUX_CONF SSH_CONFIG GHOSTTY_CONFIG ZED_SETTINGS VSCODE_SETTINGS SKILL_DIRS SKIP_STEPS"
PATH_KEYS="MBC_DIR LOGIN_SHELL SSH_KEY SSH_AGENT_SOCK ZSHRC GITCONFIG VIMRC TMUX_CONF SSH_CONFIG GHOSTTY_CONFIG ZED_SETTINGS VSCODE_SETTINGS"

usage() {
  cat <<'EOF'
Usage: lib/configs.sh ACTION [options]

The config engine of setup.sh. Use ./setup.sh configs and ./setup.sh uninstall.

Actions:
  install              Copy the config fragments to MBC_DIR and add a marked
                       block to each dotfile that loads them.
  uninstall            Remove the marked blocks and the skill links.
  check                Compare the installed configs with the clone. Exit 0
                       when they match, 1 when an install would change a file.
  clone                Print the state of the clone. Exit 3 when it is behind
                       its upstream (from the refs that it has, with no
                       network).
  settings             Print the resolved settings as KEY=value lines.
  save                 Write MBC_DIR/install.conf with the settings. Change
                       nothing else.

Options:
  -n, --dry-run        Show the changes. Change nothing.
      --diff           Also show the exact lines that change in each file.
  -f, --force          Install modules even if they conflict with existing
                       settings. Replace app configs that differ (with backup).
  -c, --config FILE    Read settings from FILE. Default: MBC_DIR/install.conf.
  -d, --dir DIR        Same as --set MBC_DIR=DIR.
  -m, --modules LIST   Same as --set MODULES=LIST.
  -s, --set KEY=VALUE  Override one setting. You can repeat it.
EOF
}

BACKED_UP=0

# ---Defaults---
XDG=${XDG_CONFIG_HOME:-$HOME/.config}
MBC_DIR=${MBC_DIR:-$XDG/mbconfigs}
MODULES="zsh git vim tmux"
# The modules that existed when setup last asked which ones to install. Empty
# means that setup did not ask yet. Only setup.sh sets it.
# shellcheck disable=SC2034
MODULES_SEEN=""
# setup.sh reads these. The engine checks them and keeps them in install.conf.
# An empty BREW_GROUPS means that setup did not ask yet.
# shellcheck disable=SC2034
BREW_GROUPS=""
# shellcheck disable=SC2034
LOGIN_SHELL=/bin/zsh
GREETING=1
PROMPT_THEME=oh-my-posh
GIT_SSH_PUSH=1
SSH_KEY="$HOME/.ssh/id_ed25519"
SSH_AGENT_SOCK="$HOME/.ssh/agent.sock"
SSH_AGENT_ONLY_REMOTE=0
ZSHRC="$HOME/.zshrc"
GITCONFIG="$HOME/.gitconfig"
# shellcheck disable=SC2034 # Read through ${!key} with the table in lib/modules.sh.
VIMRC="$HOME/.vimrc"
# shellcheck disable=SC2034 # The same.
TMUX_CONF="$HOME/.tmux.conf"
SSH_CONFIG="$HOME/.ssh/config"
# shellcheck disable=SC2034 # The next three settings are read through ${!key} with the tables in lib/modules.sh.
GHOSTTY_CONFIG="$XDG/ghostty/config.ghostty"
# shellcheck disable=SC2034 # The same.
ZED_SETTINGS="$XDG/zed/settings.json"
# shellcheck disable=SC2034 # The same.
case $(uname -s) in
  Darwin) OS_NAME=darwin VSCODE_SETTINGS="$HOME/Library/Application Support/Code/User/settings.json" ;;
  *) OS_NAME=linux VSCODE_SETTINGS="$XDG/Code/User/settings.json" ;;
esac
SKILL_DIRS="$HOME/.claude/skills"
# setup.sh reads and saves SKIP_STEPS. The engine only keeps it in install.conf.
# shellcheck disable=SC2034
SKIP_STEPS=""

# ---Arguments---
DRY_RUN=0 DIFF=0 FORCE=0 CONFIG_FILE=""
OVERRIDES=()
ACTION=${1:-}
case $ACTION in
  install|uninstall|check|clone|settings|save) shift ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; die "unknown action: $ACTION" ;;
esac
while [ $# -gt 0 ]; do
  case $1 in
    -n|--dry-run) DRY_RUN=1 ;;
    --diff) DIFF=1 ;;
    -f|--force) FORCE=1 ;;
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

# The patterns match a literal ~ in a setting.
# shellcheck disable=SC2088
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
SAVED_CONF=0
if [ -n "$CONFIG_FILE" ]; then
  [ -r "$CONFIG_FILE" ] || die "cannot read config file: $CONFIG_FILE"
  # shellcheck disable=SC1090
  . "$CONFIG_FILE"
elif [ -r "$MBC_DIR/install.conf" ]; then
  # shellcheck disable=SC1090,SC1091
  . "$MBC_DIR/install.conf"
  SAVED_CONF=1
fi
# A saved list can name a module that the table no longer has (a rename, or a
# move between tables). Drop it with a warning, so that the saved file does not
# stop each command. The next install saves the cleaned list. A name on the
# command line is still an error (see the check below).
kept=""
for m in $MODULES; do
  if in_list "$m" "$KNOWN_MODULES"; then kept="${kept:+$kept }$m"
  else warn "The saved module list names $m, which is not a module now. Dropped it."
  fi
done
MODULES=$kept
# The saved module list, to say when a command line option replaces it.
SAVED_MODULES=$MODULES
apply_overrides

for key in $PATH_KEYS; do
  printf -v "$key" '%s' "$(expand_tilde "${!key}")"
  case ${!key} in /*) ;; *) die "$key must be an absolute path: ${!key}" ;; esac
done
# SKILL_DIRS is a colon-separated list of paths.
dirs="" old_ifs=$IFS
set -f; IFS=:
for d in $SKILL_DIRS; do
  [ -n "$d" ] || continue
  d=$(expand_tilde "$d"); d=${d%/}
  case $d in /?*) ;; *) die "each SKILL_DIRS entry must be an absolute path: $d" ;; esac
  case $d in *$'\n'*) die "SKILL_DIRS must not contain newlines" ;; esac
  dirs="${dirs:+$dirs:}$d"
done
IFS=$old_ifs; set +f
SKILL_DIRS=$dirs
for m in $MODULES; do
  in_list "$m" "$KNOWN_MODULES" || die "unknown module: $m (known: $KNOWN_MODULES)"
done
for m in $MODULES_SEEN; do
  case $m in *[!a-z-]*) die "MODULES_SEEN has a bad name: $m" ;; esac
done
case $PROMPT_THEME in oh-my-posh|none) ;; *) die "PROMPT_THEME must be oh-my-posh or none: $PROMPT_THEME" ;; esac
for g in $BREW_GROUPS; do
  case $g in core|desktop) ;; *) die "unknown group in BREW_GROUPS: $g (known: core desktop)" ;; esac
done

# Paths that go into dotfiles must be safe to quote.
for key in MBC_DIR SSH_KEY SSH_AGENT_SOCK TMUX_CONF; do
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

if [ "$ACTION" = settings ]; then
  for key in $CONF_KEYS; do printf '%s=%q\n' "$key" "${!key}"; done
  exit 0
fi

CHANGES=0
# planned LABEL TEXT: a row for a change that would happen.
planned() { row "$1" "$2"; CHANGES=$((CHANGES + 1)); }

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

# backup FILE: copy FILE to the backups of this run, and print the new path. The
# first copy of a file in a run is the original, so a second call keeps it.
backup() {
  local src=$1 dest
  dest="$MBC_DIR/backups/$STAMP${src}"
  mkdir -p "$(dirname "$dest")"
  [ -e "$dest" ] || cp -p "$src" "$dest"
  printf '%s' "$dest"
}

validate() {
  local kind=$1 file=$2
  case $kind in
    zsh) command -v zsh >/dev/null || return 0; zsh -n "$file" 2>/dev/null ;;
    git) git config --file "$file" --includes --list >/dev/null 2>&1 ;;
    ssh)
      command -v ssh >/dev/null || return 0
      ssh -G -F "$file" github.com >/dev/null 2>&1 && ssh -G -F "$file" mbconfigs.invalid >/dev/null 2>&1 ;;
    vim) command -v vim >/dev/null || return 0; vim -Nu "$file" -i NONE -es -c 'qa!' </dev/null >/dev/null 2>&1 ;;
    ghostty) command -v ghostty >/dev/null || return 0; ghostty +validate-config "--config-file=$file" >/dev/null 2>&1 ;;
    tmux)
      command -v tmux >/dev/null || return 0
      local sock rc=0
      sock=$(mktemp -d)
      tmux -S "$sock/s" -f /dev/null start-server \; source-file -n "$file" >/dev/null 2>&1 || rc=$?
      rm -rf "$sock"
      return "$rc"
      ;;
    *) return 0 ;;
  esac
}

# show_diff FILE NEW: print the change from FILE to NEW, if --diff is set.
show_diff() {
  [ "$DIFF" = 1 ] || return 0
  local old=$1
  [ -f "$old" ] || old=/dev/null
  diff -u -L "now" -L "after" "$old" "$2" | sed '1,2d; s/^/      /' || true
}

# write_file KIND FILE NEWCONTENT_FILE MODE PLAN DONE
# Write new content to FILE: back up, validate, and roll back if FILE was
# valid before and is not valid after. PLAN and DONE describe the change
# for dry runs and real runs.
write_file() {
  local kind=$1 file=$2 new=$3 mode=$4 plan=$5 done_msg=$6 before_ok=1 saved="" extra="" changes
  if [ -f "$file" ] && cmp -s "$file" "$new"; then
    row "$file" "no change"
    return 0
  fi
  [ -L "$file" ] && extra=" (through the symlink to $(short "$(readlink "$file")"))"
  changes=$(show_diff "$file" "$new")
  if [ "$DRY_RUN" = 1 ]; then
    planned "$file" "$plan$extra"
    [ -z "$changes" ] || printf '%s\n' "$changes"
    return 0
  fi
  if [ -f "$file" ]; then
    validate "$kind" "$file" || before_ok=0
    saved=$(backup "$file")
    BACKED_UP=1
    cat "$new" > "$file"
  else
    mkdir -p "$(dirname "$file")"
    (umask 077; cat "$new" > "$file")
    chmod "$mode" "$file"
  fi
  if ! validate "$kind" "$file"; then
    if [ "$before_ok" = 1 ]; then
      if [ -n "$saved" ]; then cat "$saved" > "$file"; else rm -f "$file"; fi
      row "$file" "not changed: the $kind check failed"
      warn "$(short "$file") failed the $kind check after the change. Restored the original file."
      return 1
    fi
    warn "$(short "$file") failed the $kind check before and after the change."
  fi
  row "$file" "$done_msg$extra"
  [ -z "$changes" ] || printf '%s\n' "$changes"
}

markers_warning() {
  row "$1" "skipped: see warnings"
  warn "$(short "$1") has unmatched or repeated mbconfigs markers. Fix them by hand, then run again."
}

# set_block KIND FILE top|bottom COMMENT MODE BODY
set_block() {
  local kind=$1 file=$2 pos=$3 c=$4 mode=$5 body=$6 tmp plan done_msg
  markers_ok "$file" || { markers_warning "$file"; return 0; }
  if [ ! -f "$file" ]; then
    plan="create the file with the block"; done_msg="created the file with the block"
  elif grep -qF -- "$BEGIN_MARK" "$file"; then
    plan="update the block"; done_msg="updated the block"
  else
    plan="add the block at the $pos"; done_msg="added the block at the $pos"
  fi
  tmp=$(mktemp)
  {
    [ "$pos" = bottom ] && strip_block "$file"
    printf '%s %s Managed by mbconfigs setup.sh. Edits in this block are replaced.\n' "$c" "$BEGIN_MARK"
    printf '%s\n' "$body"
    printf '%s %s\n' "$c" "$END_MARK"
    [ "$pos" = top ] && strip_block "$file"
  } > "$tmp"
  write_file "$kind" "$file" "$tmp" "$mode" "$plan" "$done_msg" || true
  rm -f "$tmp"
}

# remove_block KIND FILE [report]: with "report", also list files with no block.
remove_block() {
  local kind=$1 file=$2 report=${3:-} tmp
  if [ ! -f "$file" ] || ! grep -qF -- "$BEGIN_MARK" "$file"; then
    [ -z "$report" ] || row "$file" "no block"
    return 0
  fi
  markers_ok "$file" || { markers_warning "$file"; return 0; }
  tmp=$(mktemp)
  strip_block "$file" > "$tmp"
  write_file "$kind" "$file" "$tmp" 600 "remove the block" "removed the block" || true
  rm -f "$tmp"
}

# Print FILE without the mbconfigs block, to a temp file for grep.
existing() {
  local tmp
  tmp=$(mktemp)
  strip_block "$1" > "$tmp"
  printf '%s' "$tmp"
}

title() {
  if [ "$DRY_RUN" = 1 ]; then printf 'mbconfigs %s (dry run: nothing will change)\n' "$1"
  else printf 'mbconfigs %s\n' "$1"
  fi
}

# ---Link modules---
# Each item in MBC_DIR/NAME gets a symlink in each folder of the module's
# setting. The variables LINK_MOD, LINK_DIRS, LINK_NOUN, and LINK_MARKER are the
# fields of the module that link_modules is working on.

# for_link_dirs FUNC ARG: run FUNC DIR ARG for each folder in LINK_DIRS.
for_link_dirs() {
  local d
  while IFS= read -r d; do
    [ -n "$d" ] && "$1" "$d" "$2"
  done < <(printf '%s\n' "$LINK_DIRS" | tr ':' '\n')
}

repo_items() {
  local d names=""
  for d in "$REPO_DIR/$LINK_MOD"/*/; do
    [ -f "$d/$LINK_MARKER" ] || continue
    d=${d%/}; names="${names:+$names }${d##*/}"
  done
  printf '%s' "$names"
}

# unlink_items DIR KEEP: remove links in DIR into MBC_DIR/NAME, except KEEP.
# shellcheck disable=SC2329 # Called through for_link_dirs.
unlink_items() {
  local dir=$1 keep=$2 link
  [ -d "$dir" ] || return 0
  for link in "$dir"/*; do
    [ -L "$link" ] || continue
    case $(readlink "$link") in "$MBC_DIR/$LINK_MOD/"*) ;; *) continue ;; esac
    in_list "${link##*/}" "$keep" && continue
    if [ "$DRY_RUN" = 1 ]; then planned "$link" "remove the link"
    else rm -f "$link"; row "$link" "removed the link"
    fi
  done
}

# link_items DIR NAMES: link each item in NAMES into DIR.
# shellcheck disable=SC2329 # Called through for_link_dirs.
link_items() {
  local dir=$1 name link src dest
  for name in $2; do
    link="$dir/$name" src="$MBC_DIR/$LINK_MOD/$name"
    if [ -L "$link" ] && [ "$(readlink "$link")" = "$src" ]; then
      row "$link" "no change"
    elif [ ! -e "$link" ] && [ ! -L "$link" ]; then
      if [ "$DRY_RUN" = 1 ]; then planned "$link" "link the $name $LINK_NOUN"
      else mkdir -p "$dir"; ln -s "$src" "$link"; row "$link" "linked the $name $LINK_NOUN"
      fi
    elif [ "$FORCE" = 1 ]; then
      if [ "$DRY_RUN" = 1 ]; then planned "$link" "replace with a link (--force)"
      else
        dest="$MBC_DIR/backups/$STAMP$link"
        mkdir -p "$(dirname "$dest")"; mv "$link" "$dest"; BACKED_UP=1
        ln -s "$src" "$link"; row "$link" "replaced with a link (--force)"
      fi
    else
      row "$link" "skipped: see warnings"
      warn "$(short "$link") already exists and is not an mbconfigs link. Remove it, or use --force."
    fi
  done
}

# link_modules install|remove: link the items of each active module. With
# remove, take away the links of each module.
link_modules() {
  local name key noun marker title items
  while IFS='|' read -r name key noun marker title; do
    LINK_MOD=$name LINK_DIRS=${!key} LINK_NOUN=$noun LINK_MARKER=$marker
    section "$title"
    if [ "$1" = install ] && in_list "$name" "$ACTIVE"; then
      items=$(repo_items)
      for_link_dirs unlink_items "$items"
      for_link_dirs link_items "$items"
    else
      for_link_dirs unlink_items ""
    fi
  done <<< "$LINK_MODULES"
}

# ---Uninstall---
if [ "$ACTION" = uninstall ]; then
  title uninstall
  section "Dotfiles"
  while IFS='|' read -r name key _; do
    remove_block "$name" "${!key}" report
  done <<< "$BLOCK_MODULES"
  link_modules remove
  print_warnings
  printf '\nApp configs were not changed.\n'
  if [ "$DRY_RUN" != 1 ]; then
    [ "$BACKED_UP" = 0 ] || printf 'Backups: %s/\n' "$(short "$MBC_DIR/backups/$STAMP")"
    printf 'Done. To delete the installed files, remove %s\n' "$(short "$MBC_DIR")"
  fi
  exit 0
fi

# ---Conflict checks---
ACTIVE=$MODULES SKIPPED=""
drop() {
  # shellcheck disable=SC2086 # Split the module list into lines.
  ACTIVE=$(printf '%s\n' $ACTIVE | { grep -vx -- "$1" || true; } | tr '\n' ' ')
  SKIPPED="${SKIPPED:+$SKIPPED }$1"
}

tmp=$(existing "$ZSHRC")
if in_list ssh-agent "$ACTIVE"; then
  if ! in_list zsh "$ACTIVE"; then
    warn "Skipped ssh-agent: it needs the zsh module."; drop ssh-agent
  elif grep -qE 'ssh-agent|SSH_AUTH_SOCK' "$tmp"; then
    if [ "$FORCE" = 1 ]; then
      warn "$(short "$ZSHRC") already sets up ssh-agent. Installed ssh-agent anyway (--force)."
    else
      warn "Skipped ssh-agent: $(short "$ZSHRC") already sets up ssh-agent. Remove those lines, then run again."
      drop ssh-agent
    fi
  fi
fi
if in_list zsh "$ACTIVE" && [ "$GREETING" = 1 ] && grep -qi 'welcome to' "$tmp"; then
  warn "$(short "$ZSHRC") already prints a greeting. Set GREETING=0 to show only one."
fi
rm -f "$tmp"

tmp=$(existing "$GITCONFIG")
if in_list git "$ACTIVE" && [ "$GIT_SSH_PUSH" = 1 ] && grep -qiE 'insteadof *= *https://github\.com/?' "$tmp"; then
  warn "$(short "$GITCONFIG") already rewrites GitHub URLs with insteadOf. It sends clones over SSH too. Consider removing it."
fi
rm -f "$tmp"

tmp=$(existing "$SSH_CONFIG")
if in_list ssh "$ACTIVE"; then
  if grep -qiE '^[[:space:]]*Host[[:space:]].*github\.com' "$tmp"; then
    if [ "$FORCE" = 1 ]; then
      warn "$(short "$SSH_CONFIG") already has a github.com block. The mbconfigs values come first and win (--force)."
    else
      warn "Skipped ssh: $(short "$SSH_CONFIG") already has a github.com block. Remove it, then run again."
      drop ssh
    fi
  fi
  if in_list ssh "$ACTIVE" && [ ! -f "$SSH_KEY" ]; then
    warn "SSH key $(short "$SSH_KEY") does not exist. Set SSH_KEY to your key."
  fi
fi
rm -f "$tmp"

# ---Copy files to MBC_DIR---
# render FILE [TARGET]: print FILE with each @MBC_DIR@, @TARGET@, @SSH_KEY@, and
# @OS@ replaced. The values go through the environment, so that awk does not read
# a backslash or an & in them as special.
render() {
  R_MBC_DIR="$MBC_DIR" R_SSH_KEY="$SSH_KEY" R_TARGET="${2:-}" R_OS="$OS_NAME" awk '
    BEGIN { n = split("MBC_DIR SSH_KEY TARGET OS", keys, " ") }
    {
      line = $0; out = ""
      while (1) {
        first = 0
        for (i = 1; i <= n; i++) {
          p = index(line, "@" keys[i] "@")
          if (p > 0 && (first == 0 || p < first)) { first = p; k = keys[i] }
        }
        if (first == 0) break
        out = out substr(line, 1, first - 1) ENVIRON["R_" k]
        line = substr(line, first + length(k) + 2)
      }
      print out line
    }' "$1"
}

# copy_files DIR: write the config fragments and the generated files to DIR.
copy_files() {
  local dir=$1 d
  for d in $(block_names) $(link_names); do
    rm -rf "${dir:?}/$d"
    cp -R "$REPO_DIR/$d" "$dir/$d"
    rm -f "${dir:?}/$d/block.in"
  done

  if [ "$GIT_SSH_PUSH" = 1 ]; then
    printf '[include]\n\tpath = ssh-push.gitconfig\n' >> "$dir/git/gitconfig"
  fi

  render "$REPO_DIR/ssh/config.in" > "$dir/ssh/config"
  rm -f "$dir/ssh/config.in"
  chmod 700 "$dir/ssh"
  chmod 600 "$dir/ssh/config"

  {
    printf '# Generated by setup.sh. Edit install.conf and run ./setup.sh configs again.\n'
    printf 'MBC_MODULES=(%s)\n' "$ACTIVE"
    printf 'MBC_GREETING=%q\n' "$GREETING"
    printf 'MBC_PROMPT_THEME=%q\n' "$PROMPT_THEME"
    printf 'MBC_SSH_KEY=%q\n' "$SSH_KEY"
    printf 'MBC_SSH_AGENT_SOCK=%q\n' "$SSH_AGENT_SOCK"
    printf 'MBC_SSH_AGENT_ONLY_REMOTE=%q\n' "$SSH_AGENT_ONLY_REMOTE"
  } > "$dir/settings.zsh"

  write_conf "$dir"
}

write_conf() {
  local key
  {
    printf '# Saved by setup.sh. Edit and run ./setup.sh configs again to apply.\n'
    for key in $CONF_KEYS; do printf '%s=%q\n' "$key" "${!key}"; done
  } > "$1/install.conf"
}

if [ "$ACTION" = save ]; then
  mkdir -p "$MBC_DIR"
  [ -f "$MBC_DIR/.mbconfigs" ] || touch "$MBC_DIR/.mbconfigs"
  write_conf "$MBC_DIR"
  exit 0
fi

# ---Dotfile blocks---
# prepare_ssh TARGET: the folder of the ssh config must exist and be private.
# shellcheck disable=SC2329 # dotfile_blocks calls it by name.
prepare_ssh() {
  if [ "$DRY_RUN" != 1 ] && [ ! -d "$(dirname "$1")" ]; then
    mkdir -p "$(dirname "$1")"; chmod 700 "$(dirname "$1")"
  fi
}

# ghostty_lines: print the setting lines of the input, one form for each: no
# comments, no blank lines, no spaces at the ends, one space round the first =.
# shellcheck disable=SC2329 # prepare_ghostty calls it.
ghostty_lines() {
  sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^#/d' -e '/^$/d' \
      -e 's/[[:space:]]*=[[:space:]]*/ = /'
}

# prepare_ghostty TARGET: Ghostty loads the included files after the whole file
# that names them, so a line outside the block loses to the repo. Two old files
# can hold such lines: a config.ghostty that has no block (the old installer
# copied the whole repo file), and the file config, which Ghostty reads first.
# Retire them: the lines that the repo lacks go to config.local, and the old
# file goes to the backups (config) or is emptied for the block (config.ghostty).
# With a config.local already there, leave the files and show the lines.
# shellcheck disable=SC2329 # dotfile_blocks calls it by name.
prepare_ghostty() {
  local target=$1 dir repo f lines extra="" cands="" local_file n
  dir=$(dirname "$target")
  local_file="$dir/config.local"
  markers_ok "$target" || return 0
  repo=$(mktemp)
  { cat "$REPO_DIR/ghostty/shared.ghostty" "$REPO_DIR/ghostty/$OS_NAME.ghostty"
    render "$REPO_DIR/ghostty/block.in" "$target"; } | ghostty_lines > "$repo"
  if [ -s "$target" ] && ! grep -qF -- "$BEGIN_MARK" "$target"; then cands="$target"; fi
  if [ "$dir/config" != "$target" ] && [ -f "$dir/config" ]; then cands="${cands:+$cands }$dir/config"; fi
  if [ -z "$cands" ]; then
    # The block is there. A line outside it is the user's, and the repo wins over it.
    if [ -f "$target" ]; then
      extra=$(strip_block "$target" | ghostty_lines | grep -vxF -f "$repo" || true)
      if [ -n "$extra" ]; then
        n=$(printf '%s\n' "$extra" | grep -c .)
        warn "$(short "$target") has $(plural "$n" line) outside the mbconfigs block. Ghostty loads the block after them, so a repo value wins. Move them to $(short "$local_file")."
      fi
    fi
    rm -f "$repo"; return 0
  fi
  for f in $cands; do
    lines=$(ghostty_lines < "$f" | grep -vxF -f "$repo" || true)
    [ -z "$lines" ] || extra="${extra:+$extra
}$lines"
  done
  rm -f "$repo"
  extra=$(printf '%s\n' "$extra" | awk 'NF && !seen[$0]++')
  n=$(printf '%s' "$extra" | grep -c . || true)
  if [ -n "$extra" ] && [ -e "$local_file" ]; then
    row "$cands" "not retired: see warnings"
    warn "$(short "$local_file") exists, so setup did not retire $(short "$cands"). These lines are not in the repo. Add them to $(short "$local_file"), or delete them, then run again: $(printf '%s' "$extra" | tr '\n' ';')"
    return 0
  fi
  for f in $cands; do
    if [ "$DRY_RUN" = 1 ]; then
      if [ "$f" = "$target" ]; then planned "$f" "retire the old copy: keep only the block"
      else planned "$f" "retire: move to the backups folder"
      fi
    else
      backup "$f" >/dev/null; BACKED_UP=1
      if [ "$f" = "$target" ]; then : > "$f"; else rm -f "$f"; fi
      row "$f" "retired (backup saved)"
    fi
  done
  [ -n "$extra" ] || return 0
  if [ "$DRY_RUN" = 1 ]; then
    planned "$local_file" "create with $(plural "$n" line) that the repo lacks"
    [ "$DIFF" != 1 ] || printf '%s\n' "$extra" | sed 's/^/      + /'
  else
    { printf '# Lines that mbconfigs setup.sh moved from the old Ghostty file. Your settings go here. Ghostty loads this file last.\n'
      printf '%s\n' "$extra"; } > "$local_file"
    row "$local_file" "created with $(plural "$n" line) that the repo lacks"
  fi
}

dotfile_blocks() {
  section "Dotfiles"
  local name key pos c mode target
  while IFS='|' read -r name key pos c mode; do
    target=${!key}
    if in_list "$name" "$ACTIVE"; then
      if declare -F "prepare_$name" >/dev/null; then "prepare_$name" "$target"; fi
      set_block "$name" "$target" "$pos" "$c" "$mode" "$(render "$REPO_DIR/$name/block.in" "$target")"
    else
      remove_block "$name" "$target"
    fi
  done <<< "$BLOCK_MODULES"
}

# ---zsh plugins---
plugin_report() {
  local missing cmd
  # A package manager installs the plugins. Tell the user how, if any are missing.
  if in_list zsh "$ACTIVE" && command -v zsh >/dev/null; then
    missing=$(MBC_PLUGINS_CHECK=1 zsh -f -c 'source "$1"' zsh "$REPO_DIR/zsh/plugins.zsh" | tr '\n' ' ')
    missing=${missing% }
    section "zsh plugins (optional)"
    if [ -z "$missing" ]; then
      row "Installed" "zsh-autosuggestions zsh-syntax-highlighting"
    else
      if command -v brew >/dev/null; then cmd="brew install $missing"
      elif command -v dnf >/dev/null; then cmd="sudo dnf install $missing"
      elif command -v apt >/dev/null; then cmd="sudo apt install $missing"
      elif command -v pacman >/dev/null; then cmd="sudo pacman -S $missing"
      else cmd="see README.md"
      fi
      row "Missing" "$missing"
      row "Install with" "$cmd"
      note "New shells load them after you install them. You do not need to run setup.sh again."
    fi
  fi
}

# ---Prompt---
prompt_report() {
  local cmd
  in_list zsh "$ACTIVE" && [ "$PROMPT_THEME" = oh-my-posh ] || return 0
  section "Prompt (optional)"
  if ! command -v oh-my-posh >/dev/null; then
    if command -v brew >/dev/null; then cmd="brew install oh-my-posh"
    else cmd="https://ohmyposh.dev/docs/installation/linux"
    fi
    row "Missing" "oh-my-posh"
    row "Install with" "$cmd"
    note "New shells load it after you install it. Set PROMPT_THEME=none to turn it off."
  else
    row "Installed" "oh-my-posh $(oh-my-posh version 2>/dev/null)"
    prompt_config_check
  fi
}

# version_ge A B: version A (such as 33.6.1) is B or newer.
version_ge() {
  local a=$1 b=$2 x y
  while [ -n "$a$b" ]; do
    x=${a%%.*} y=${b%%.*}
    case $a in *.*) a=${a#*.} ;; *) a="" ;; esac
    case $b in *.*) b=${b#*.} ;; *) b="" ;; esac
    x=${x%%[!0-9]*} y=${y%%[!0-9]*}
    [ "${x:-0}" -gt "${y:-0}" ] && return 0
    [ "${x:-0}" -lt "${y:-0}" ] && return 1
  done
  return 0
}

# omp_reads FILE: oh-my-posh can read FILE. For a file that it cannot parse,
# oh-my-posh exits 0 with its default config, which shows CONFIG PARSE ERROR.
# Its cache goes to a temp folder: doctor changes nothing in HOME.
omp_reads() {
  local out rc tmp
  tmp=$(mktemp -d)
  out=$(XDG_CACHE_HOME=$tmp oh-my-posh config export --config "$1" 2>/dev/null); rc=$?
  rm -rf "$tmp"
  [ "$rc" = 0 ] || return 1
  case $out in *"CONFIG PARSE ERROR"*) return 1 ;; esac
}

# prompt_config_check: warn when oh-my-posh is too old, or cannot read a
# prompt config.
prompt_config_check() {
  local f v
  in_list zsh "$ACTIVE" && [ "$PROMPT_THEME" = oh-my-posh ] && command -v oh-my-posh >/dev/null || return 0
  v=$(oh-my-posh version 2>/dev/null)
  v=${v#v}
  if [ -n "$v" ] && ! version_ge "$v" "$OMP_MIN_VERSION"; then
    warn "oh-my-posh $v is older than $OMP_MIN_VERSION, the version that the prompt was tested with. Parts of the prompt may not show. Upgrade oh-my-posh."
  fi
  for f in zsh/oh-my-posh.json zsh/oh-my-posh.marks.json; do
    omp_reads "$REPO_DIR/$f" ||
      warn "oh-my-posh $(oh-my-posh version 2>/dev/null) cannot read $f. Fix the file, or upgrade oh-my-posh. Run: oh-my-posh config export -c $f"
  done
}

# ---App configs---
# Copy each app config only if the target is missing. Apps write to their own
# settings files, so a copy is safer than a symlink into MBC_DIR.
install_app() {
  local name=$1 src=$2 target=$3
  if [ -f "$target" ] && cmp -s "$src" "$target"; then
    row "$target" "no change"
  elif [ ! -e "$target" ]; then
    if [ "$DRY_RUN" = 1 ]; then planned "$target" "copy the $name config"
    else mkdir -p "$(dirname "$target")"; cp "$src" "$target"; row "$target" "copied the $name config"
    fi
  elif [ "$FORCE" = 1 ]; then
    if [ "$DRY_RUN" = 1 ]; then
      planned "$target" "replace with the $name config (--force)"
    else
      backup "$target" >/dev/null; BACKED_UP=1
      cp "$src" "$target"; row "$target" "replaced with the $name config (--force)"
    fi
    show_diff "$target" "$src"
  else
    row "$target" "skipped: see warnings"
    warn "$(short "$target") differs from the $name config in the repo. Use --force to replace it."
  fi
}

app_configs() {
  section "App configs"
  local name key src
  while IFS='|' read -r name key src; do
    in_list "$name" "$ACTIVE" || continue
    install_app "$name" "$REPO_DIR/$src" "${!key}"
  done <<< "$APP_MODULES"
  return 0
}

# ---Check---
# record KEY: a value from .mbconfigs (commit, clone).
record() {
  [ -f "$MBC_DIR/.mbconfigs" ] || return 0
  sed -n "s/^$1=//p" "$MBC_DIR/.mbconfigs" | head -1
}

plural() { if [ "$1" = 1 ]; then printf '1 %s' "$2"; else printf '%s %ss' "$1" "$2"; fi; }

clone_state() {
  local text up counts ahead behind
  text=$(git -C "$REPO_DIR" rev-parse --short HEAD 2>/dev/null) || { printf 'not a git clone'; return 0; }
  if up=$(git -C "$REPO_DIR" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null); then
    counts=$(git -C "$REPO_DIR" rev-list --left-right --count "HEAD...@{upstream}")
    ahead=${counts%%[[:space:]]*} behind=${counts##*[[:space:]]}
    if [ "$ahead" = 0 ] && [ "$behind" = 0 ]; then text="$text, same as $up (last fetch)"
    else
      [ "$ahead" = 0 ] || text="$text, $(plural "$ahead" commit) ahead of $up"
      [ "$behind" = 0 ] || text="$text, $(plural "$behind" commit) behind $up"
    fi
  fi
  [ -z "$(git -C "$REPO_DIR" status --porcelain 2>/dev/null)" ] || text="$text, uncommitted changes"
  printf '%s' "$text"
}

# only_in LINE ROOT: the path in a diff "Only in ROOT/DIR: NAME" line.
only_in() {
  local rest=${1#"Only in $2"} dir name
  dir=${rest%%: *} name=${rest#*: }
  dir=${dir#/}
  printf '%s' "${dir:+$dir/}$name"
}

# compare_files NEW: a row for each file that differs between NEW and MBC_DIR.
# The install replaces only its own files, so other files at the top of
# MBC_DIR are not a difference.
compare_files() {
  local line f
  while IFS= read -r line; do
    case $line in
      "Files $MBC_DIR/"*" differ")
        f=${line#"Files $MBC_DIR/"}; f=${f%" and $1/"*}
        planned "$f" "out of date"
        show_diff "$MBC_DIR/$f" "$1/$f" ;;
      "Only in $1"*)
        f=$(only_in "$line" "$1"); [ -d "$1/$f" ] && f="$f/"
        planned "$f" "not installed" ;;
      "Only in $MBC_DIR: "*) ;;
      "Only in $MBC_DIR"*)
        f=$(only_in "$line" "$MBC_DIR"); [ -d "$MBC_DIR/$f" ] && f="$f/"
        planned "$f" "not in the clone" ;;
    esac
  done < <(diff -rq -x backups -x .mbconfigs "$MBC_DIR" "$1" 2>/dev/null || true)
}

# A save writes only install.conf. Each install also writes settings.zsh.
installed() { [ -f "$MBC_DIR/.mbconfigs" ] && [ -f "$MBC_DIR/settings.zsh" ]; }

check() {
  local commit when tmp
  printf 'mbconfigs check\n\n'
  row "Install to" "$(short "$MBC_DIR")"
  commit=$(record commit)
  if ! installed; then
    row "Installed from" "not installed"
  elif [ -z "$commit" ]; then
    row "Installed from" "unknown"
  elif when=$(git -C "$REPO_DIR" log -1 --format=%cs "$commit" 2>/dev/null); then
    row "Installed from" "${commit:0:7} ($when)"
  else
    row "Installed from" "${commit:0:7} (not in this clone)"
  fi
  row "Clone" "$(clone_state)"
  row "Modules" "${ACTIVE:-none}"
  [ -z "$SKIPPED" ] || row "Skipped" "$SKIPPED (see warnings)"

  section "Installed files"
  if ! installed; then
    planned "$MBC_DIR" "not installed"
  else
    tmp=$(mktemp -d)
    copy_files "$tmp"
    compare_files "$tmp"
    rm -rf "$tmp"
    [ "$CHANGES" -gt 0 ] || row "All files" "up to date"
  fi
  dotfile_blocks
  app_configs
  link_modules install
  prompt_config_check
  print_warnings
  printf '\n'
  if [ "$CHANGES" = 0 ]; then
    printf 'The installed configs match the clone.\n'
    exit 0
  fi
  printf 'To install the changes, run ./setup.sh configs\n'
  [ "$DIFF" = 1 ] || printf 'To see the exact lines, add --diff.\n'
  exit 1
}

if [ "$ACTION" = clone ]; then
  printf '%s\n' "$(clone_state)"
  behind=$(git -C "$REPO_DIR" rev-list --count 'HEAD..@{upstream}' 2>/dev/null || true)
  [ "${behind:-0}" -eq 0 ] || exit 3
  exit 0
fi

if [ "$ACTION" = check ]; then
  DRY_RUN=1
  check
fi

title install
printf '\n'
row "Install to" "$(short "$MBC_DIR")"
row "Modules" "${ACTIVE:-none}"
[ -z "$SKIPPED" ] || row "Skipped" "$SKIPPED (see warnings)"
if [ "$SAVED_CONF" = 1 ] && [ "$MODULES" != "$SAVED_MODULES" ]; then
  if [ "$DRY_RUN" = 1 ]; then row "Saved list" "this list will replace it. It was: ${SAVED_MODULES:-none}"
  else row "Saved list" "replaced. It was: ${SAVED_MODULES:-none}"
  fi
fi

if [ "$DRY_RUN" != 1 ]; then
  mkdir -p "$MBC_DIR"
  copy_files "$MBC_DIR"
  printf 'commit=%s\nclone=%s\n' "$(git -C "$REPO_DIR" rev-parse HEAD 2>/dev/null || true)" "$REPO_DIR" > "$MBC_DIR/.mbconfigs"
fi

dotfile_blocks
plugin_report
prompt_report
app_configs
link_modules install
print_warnings
printf '\n'
if [ "$DRY_RUN" = 1 ]; then
  [ "$DIFF" = 1 ] || printf 'To see the exact lines, add --diff.\n'
else
  [ "$BACKED_UP" = 0 ] || printf 'Backups: %s/\n' "$(short "$MBC_DIR/backups/$STAMP")"
  if in_list zsh "$ACTIVE"; then printf 'Done. To load the changes, start a new shell: exec zsh\n'
  else printf 'Done.\n'
  fi
fi
exit 0
