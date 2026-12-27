#!/usr/bin/env bash
# Set up this machine with mbconfigs. Run ./setup.sh --help for usage.

set -euo pipefail

REPO_DIR=$(cd "$(dirname "$0")" && pwd -P)
# shellcheck source=lib/output.sh
. "$REPO_DIR/lib/output.sh"

usage() {
  cat <<'EOF'
Usage: ./setup.sh COMMAND [options]

Commands:
  configs              Copy the config fragments to MBC_DIR (default
                       ~/.config/mbconfigs) and add a marked block to each
                       dotfile that loads them. Show the changes, then ask.
                       Run it again to update. The clone can move after.
  uninstall            Remove the marked blocks and the skill links. Show the
                       changes, then ask.
  doctor               Check each step. Change nothing. Exit 0 when each step
                       is done, 1 when a step needs action. The options show
                       what an install with other settings would change.

Options:
  -y, --yes            Make the changes. Ask nothing.
      --diff           Also show the exact lines that change in each file.
  -f, --force          Install modules even if they conflict with existing
                       settings. Replace app configs that differ (with backup).
  -c, --config FILE    Read settings from FILE. Default: MBC_DIR/install.conf
                       from the last install, if it exists.
  -d, --dir DIR        Install to DIR. Same as --set MBC_DIR=DIR.
  -m, --modules LIST   Space-separated modules. Same as --set MODULES=LIST.
  -s, --set KEY=VALUE  Override one setting. You can repeat it.
  -h, --help           Show this help.

If the input ends (for example, </dev/null), each question gets the answer no.

Modules: zsh git vim tmux ssh ssh-agent ghostty zed vscode skills
See install.conf.example for all settings.
EOF
}

COMMAND="" YES=0
ENGINE_OPTS=()
while [ $# -gt 0 ]; do
  case $1 in
    -y|--yes) YES=1 ;;
    --diff|-f|--force) ENGINE_OPTS+=("$1") ;;
    -c|--config|-d|--dir|-m|--modules|-s|--set)
      [ $# -ge 2 ] || die "$1 needs a value"
      ENGINE_OPTS+=("$1" "$2"); shift ;;
    -h|--help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option: $1" ;;
    *) [ -z "$COMMAND" ] || die "give one command, not: $COMMAND $1"; COMMAND=$1 ;;
  esac
  shift
done

[ "$YES" = 0 ] || case $COMMAND in configs|uninstall) ;; *) die "--yes works only with configs and uninstall" ;; esac

engine() { "$BASH" "$REPO_DIR/lib/configs.sh" "$@" ${ENGINE_OPTS[@]+"${ENGINE_OPTS[@]}"}; }

# ask QUESTION y|n: return 0 for yes. An empty answer gives the default.
# The end of the input gives no.
ask() {
  local answer hint="[Y/n]"
  [ "$2" = y ] || hint="[y/N]"
  printf '\n%s %s ' "$1" "$hint"
  IFS= read -r answer || { printf '\n'; return 1; }
  [ -t 0 ] || printf '%s\n' "$answer"
  case ${answer:-$2} in [yY]|[yY][eE][sS]) return 0 ;; esac
  return 1
}

# confirm ACTION QUESTION y|n: show the plan, ask, then run the engine.
confirm() {
  if [ "$YES" = 1 ]; then engine "$1"; return; fi
  engine "$1" --dry-run
  if ask "$2" "$3"; then
    printf '\n'
    engine "$1"
  else
    printf 'Nothing was changed.\n'
  fi
}

# ---Steps---
# check_STEP sets STATUS and returns 0 when the step is done, 1 when it needs
# action, and 2 when it does not apply.

login_shell() {
  local user=${USER:-$(id -un)}
  case $(uname -s) in
    Darwin) dscl . -read "/Users/$user" UserShell 2>/dev/null | sed -n 's/^UserShell: //p' ;;
    *) getent passwd "$user" 2>/dev/null | cut -d: -f7 ;;
  esac
}

check_shell() {
  local sh
  sh=$(login_shell)
  case $sh in
    */zsh) STATUS="zsh is the login shell" ;;
    "") STATUS="cannot read the login shell"; return 1 ;;
    *) STATUS="the login shell is $sh"; return 1 ;;
  esac
}

# CONFIGS_RC: the exit code of a check that already ran.
check_configs() {
  local rc=${CONFIGS_RC:-}
  [ -n "$rc" ] || { rc=0; engine check >/dev/null 2>&1 || rc=$?; }
  if [ "$rc" = 0 ]; then STATUS="the installed configs match the clone"
  else STATUS="an install would change files"; return 1
  fi
}

check_git() {
  local key missing=""
  command -v git >/dev/null || { STATUS="git is not installed"; return 1; }
  for key in user.name user.email; do
    [ -n "$(git config --global --includes "$key" 2>/dev/null)" ] || missing="${missing:+$missing and }$key"
  done
  if [ -z "$missing" ]; then STATUS="user.name and user.email are set"
  else STATUS="$missing not set"; return 1
  fi
}

check_ssh() {
  if [ -f "$SSH_KEY" ]; then STATUS="$(short "$SSH_KEY") exists"
  else STATUS="no key at $(short "$SSH_KEY")"; return 1
  fi
}

check_github() {
  command -v gh >/dev/null || { STATUS="gh is not installed"; return 2; }
  if gh auth status --hostname github.com >/dev/null 2>&1; then STATUS="logged in to github.com"
  else STATUS="not logged in to github.com"; return 1
  fi
}

STEPS="shell configs git ssh github"

load_settings() {
  local settings
  settings=$(engine settings) || exit 1
  eval "$(printf '%s\n' "$settings" | grep '^SSH_KEY=')"
}

doctor() {
  local step rc need=0
  load_settings
  CONFIGS_RC=0; engine check || CONFIGS_RC=$?
  section "Steps"
  for step in $STEPS; do
    rc=0; "check_$step" || rc=$?
    case $rc in
      0) row "$step" "done: $STATUS" ;;
      2) row "$step" "skipped: $STATUS" ;;
      *) row "$step" "needs action: $STATUS"; need=$((need + 1)) ;;
    esac
  done
  printf '\n'
  if [ "$need" = 0 ]; then printf 'Each step is done.\n'; exit 0; fi
  if [ "$need" = 1 ]; then printf '1 step needs action.\n'
  else printf '%s steps need action.\n' "$need"
  fi
  exit 1
}

case $COMMAND in
  configs) confirm install "Install these changes?" y ;;
  doctor) doctor ;;
  uninstall) confirm uninstall "Remove the blocks and links?" n ;;
  "") usage >&2; die "give a command" ;;
  *) usage >&2; die "unknown command: $COMMAND" ;;
esac
