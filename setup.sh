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

case $COMMAND in
  configs) confirm install "Install these changes?" y ;;
  uninstall) confirm uninstall "Remove the blocks and links?" n ;;
  "") usage >&2; die "give a command" ;;
  *) usage >&2; die "unknown command: $COMMAND" ;;
esac
