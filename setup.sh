#!/usr/bin/env bash
# Set up this machine with mbconfigs. Run ./setup.sh --help for usage.

set -euo pipefail

REPO_DIR=$(cd "$(dirname "$0")" && pwd -P)
# shellcheck source=lib/output.sh
. "$REPO_DIR/lib/output.sh"
# shellcheck source=lib/modules.sh
. "$REPO_DIR/lib/modules.sh"

STEPS="packages shell configs git ssh github"
# The tests use another file and other folders.
SHELLS_FILE=${MBC_SHELLS_FILE:-/etc/shells}
TOOL_DIRS=${MBC_TOOL_DIRS:-/opt/homebrew/bin:/usr/local/bin:$HOME/.local/bin:$HOME/bin}

usage() {
  cat <<'EOF'
Usage: ./setup.sh [STEP...] [options]
       ./setup.sh doctor [options]
       ./setup.sh update [options]
       ./setup.sh uninstall [options]
       ./setup.sh prompt

With no step, run each step in order: packages shell configs git ssh github.
First, setup checks the tools that you install by hand: the Command Line
Tools and Homebrew on macOS, and oh-my-posh on Linux. For each missing tool,
it shows the install page, and skips the steps that need it.
A step that is done prints one line. A step that needs action shows its
state and the commands, then asks:
  [Y]es  [n]o  [s]kip always  [d]etails  [q]uit
"skip always" saves the step in SKIP_STEPS in install.conf.

Steps:
  packages             Install the packages for the terminal: Brewfile and
                       ~/.Brewfile.local on macOS. On Fedora, show the dnf
                       command for packages/fedora.txt. Setup asks once about
                       the optional groups and saves them in BREW_GROUPS.
  shell                Make LOGIN_SHELL (default /bin/zsh) the login shell.
  configs              Copy the config fragments to MBC_DIR (default
                       ~/.config/mbconfigs) and add a marked block to each
                       dotfile that loads them. Run it again to update.
  git                  Set user.name and user.email.
  ssh                  Make the SSH key at SSH_KEY.
  github               Log in with gh. Skipped if gh is not installed.

Commands:
  doctor               Check each step. Change nothing. Exit 0 when each step
                       is done, 1 when a step needs action. The options show
                       what an install with other settings would change.
  update               Apply the repo to the modules that you chose. Pull the repo
                       first (update says when it is behind). Asks before it
                       changes a file.
  uninstall            Remove the marked blocks and the skill links. Show the
                       changes, then ask.
  prompt               Preview the zsh prompt, zsh/oh-my-posh.json, and the
                       themes that come with oh-my-posh. Change nothing.
                       Edit zsh/oh-my-posh.json by hand. Needs oh-my-posh.

Options:
  -y, --yes            Ask nothing. Only for configs and uninstall.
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

update never runs git pull. It refuses to run until setup asked which modules
to install.

The configs step asks which modules to install, once. Run ./setup.sh configs
to choose again. --modules, --set MODULES=..., and --config are answers already.

Modules: zsh git vim tmux ssh ssh-agent ghostty zed vscode skills
See install.conf.example for all settings.
EOF
}

in_list() { case " $2 " in *" $1 "*) return 0 ;; esac; return 1; }

COMMAND="" ONLY="" YES=0
# 1 if the command line gave the modules or a settings file. Setup asks no question then.
MODULES_GIVEN=0
# 1 if the command line gave a module list. update refuses one.
MODULES_OPT=0
ENGINE_OPTS=()
# The options that say where the settings are. save gets only these.
WHERE_OPTS=()
while [ $# -gt 0 ]; do
  case $1 in
    -y|--yes) YES=1 ;;
    --diff|-f|--force) ENGINE_OPTS+=("$1") ;;
    -c|--config|-d|--dir)
      [ $# -ge 2 ] || die "$1 needs a value"
      [ "$1" != -c ] && [ "$1" != --config ] || MODULES_GIVEN=1
      ENGINE_OPTS+=("$1" "$2"); WHERE_OPTS+=("$1" "$2"); shift ;;
    -m|--modules|-s|--set)
      [ $# -ge 2 ] || die "$1 needs a value"
      case $1:$2 in -m:*|--modules:*|*:MODULES=*) MODULES_GIVEN=1 MODULES_OPT=1 ;; esac
      ENGINE_OPTS+=("$1" "$2"); shift ;;
    -h|--help) usage; exit 0 ;;
    -*) usage >&2; die "unknown option: $1" ;;
    doctor|update|uninstall|prompt)
      [ -z "$COMMAND$ONLY" ] || die "$1 cannot go with other steps or commands"
      COMMAND=$1 ;;
    *)
      [ -z "$COMMAND" ] || die "$COMMAND cannot go with other steps or commands"
      in_list "$1" "$STEPS" || { usage >&2; die "unknown step or command: $1"; }
      ONLY="${ONLY:+$ONLY }$1" ;;
  esac
  shift
done
if [ "$YES" = 1 ] && [ "$COMMAND" != uninstall ] && [ "$COMMAND" != update ] && [ "$ONLY" != configs ]; then
  die "--yes works only with configs, update, and uninstall"
fi

engine() { "$BASH" "$REPO_DIR/lib/configs.sh" "$@" ${ENGINE_OPTS[@]+"${ENGINE_OPTS[@]}"}; }

# read_answer: read one line into ANSWER. Return 1 at the end of the input.
read_answer() {
  ANSWER=""
  IFS= read -r ANSWER || { printf '\n'; return 1; }
  [ -t 0 ] || printf '%s\n' "$ANSWER"
}

# ask QUESTION y|n: return 0 for yes. An empty answer gives the default.
ask() {
  local hint="[Y/n]"
  [ "$2" = y ] || hint="[y/N]"
  printf '\n%s %s ' "$1" "$hint"
  read_answer || return 1
  case ${ANSWER:-$2} in [yY]|[yY][eE][sS]) return 0 ;; esac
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

SSH_KEY="" SKIP_STEPS="" LOGIN_SHELL="" BREW_GROUPS="" MODULES="" MODULES_SEEN=""
load_settings() {
  local settings
  settings=$(engine settings) || exit 1
  eval "$(printf '%s\n' "$settings" | grep -E '^(SSH_KEY|SKIP_STEPS|LOGIN_SHELL|BREW_GROUPS|MODULES|MODULES_SEEN)=')"
}

# ---Prerequisites---
# Tools that Mark installs by hand before setup. Setup checks them and shows
# the install page. It never runs an installer.

prereqs() {
  case $(uname -s) in
    Darwin) printf 'clt brew' ;;
    *) printf 'oh-my-posh' ;;
  esac
}

# prereq_info NAME: set P_LABEL, P_KIND (required or optional), P_STEPS (the
# steps that need it), and P_PAGE.
prereq_info() {
  case $1 in
    clt) P_LABEL="Command Line Tools" P_KIND=required P_STEPS="packages git"
         P_PAGE="xcode-select --install (https://developer.apple.com/xcode/resources/)" ;;
    brew) P_LABEL=Homebrew P_KIND=required P_STEPS=packages P_PAGE="https://brew.sh" ;;
    oh-my-posh) P_LABEL=oh-my-posh P_KIND=optional P_STEPS=""
                P_PAGE="https://ohmyposh.dev/docs/installation/linux" ;;
  esac
}

# find_tool NAME: print the path of NAME, on PATH or in TOOL_DIRS. A tool that
# was just installed may not be on PATH in this shell.
find_tool() {
  local d IFS=:
  command -v "$1" 2>/dev/null && return 0
  for d in $TOOL_DIRS; do
    [ -n "$d" ] && [ -x "$d/$1" ] && { printf '%s\n' "$d/$1"; return 0; }
  done
  return 1
}

# prereq_found NAME: set P_WHERE, and return 0 when NAME is installed.
prereq_found() {
  case $1 in
    clt) P_WHERE=$(xcode-select -p 2>/dev/null) && [ -d "$P_WHERE" ] ;;
    *) P_WHERE=$(find_tool "$1") ;;
  esac
}

# check_prereqs all|missing: a row for each tool, or for each missing tool.
# Set MISSING (the count of missing required tools) and BLOCKED (step:label
# pairs). A tool outside PATH goes on PATH, so that the steps can use it.
MISSING=0 BLOCKED=""
check_prereqs() {
  local name step skips
  MISSING=0 BLOCKED=""
  section "Prerequisites"
  for name in $(prereqs); do
    prereq_info "$name"
    if prereq_found "$name"; then
      case $P_WHERE in
        */*) if [ "$(command -v "$name" 2>/dev/null)" != "$P_WHERE" ] && [ "$name" != clt ]; then
               PATH="$(dirname "$P_WHERE"):$PATH"
               [ "$1" = missing ] || row "$P_LABEL" "installed at $(short "$P_WHERE"), not on PATH. Open a new shell."
               continue
             fi ;;
      esac
      [ "$1" = missing ] || row "$P_LABEL" "installed"
      continue
    fi
    skips=""
    for step in $P_STEPS; do
      in_list "$step" "$STEPS" || continue
      skips="${skips:+$skips }$step"
      BLOCKED="$BLOCKED $step:$name"
    done
    if [ "$P_KIND" = required ]; then
      MISSING=$((MISSING + 1))
      row "$P_LABEL" "missing. Install: $P_PAGE"
      [ -z "$skips" ] || row "" "Until then, setup skips: $skips"
      manual "Install $P_LABEL: $P_PAGE. Then run ./setup.sh again."
    else
      row "$P_LABEL" "missing (optional). Install: $P_PAGE"
    fi
  done
}

# blocked_by STEP: print the label of the missing tool that STEP needs.
blocked_by() {
  local pair
  for pair in $BLOCKED; do
    [ "${pair%%:*}" = "$1" ] || continue
    prereq_info "${pair#*:}"; printf '%s' "$P_LABEL"; return 0
  done
  return 1
}

# ---Steps---
# check_STEP sets STATUS and returns 0 when the step is done, 1 when it needs
# action, and 2 when it does not apply. plan_STEP shows the commands,
# details_STEP shows more state, and apply_STEP makes the change. apply_STEP
# returns 2 when Mark says no to a second question.
MANUAL=""
manual() { MANUAL="${MANUAL}$1"$'\n'; }

# packages: the system, the missing packages, and the install command.
brewfiles() {
  printf '%s\n' "$REPO_DIR/Brewfile"
  [ ! -f "$HOME/.Brewfile.local" ] || printf '%s\n' "$HOME/.Brewfile.local"
}
# With no saved choice, the check uses the core group only.
brew_env() { HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_MBC_GROUPS="${BREW_GROUPS:-core}" "$@"; }
pkg_system() {
  case $(uname -s) in
    Darwin) printf brew ;;
    *) if command -v dnf >/dev/null && command -v rpm >/dev/null; then printf dnf; fi ;;
  esac
}
missing_packages() {
  local f p
  case $(pkg_system) in
    brew)
      while IFS= read -r f; do
        # The missing packages are on stderr.
        brew_env brew bundle check --file="$f" --no-upgrade --verbose 2>&1 |
          awk '/needs to be installed/ { print $3 }'
      done < <(brewfiles) ;;
    dnf)
      while read -r p _; do
        case $p in ""|"#"*) continue ;; esac
        rpm -q "$p" >/dev/null 2>&1 || printf '%s\n' "$p"
      done < "$REPO_DIR/packages/fedora.txt" ;;
  esac
}

check_packages() {
  local n
  case $(pkg_system) in
    "") STATUS="no package list for this system"; return 2 ;;
  esac
  MISSING_PKGS=$(missing_packages | tr '\n' ' '); MISSING_PKGS=${MISSING_PKGS% }
  if [ -z "$MISSING_PKGS" ]; then STATUS="each package is installed"; return 0; fi
  n=$(printf '%s' "$MISSING_PKGS" | wc -w | tr -d ' ')
  if [ "$n" = 1 ]; then STATUS="1 package is missing"; else STATUS="$n packages are missing"; fi
  return 1
}
plan_packages() {
  local f
  row "Missing" "$MISSING_PKGS"
  if [ "$(pkg_system)" = dnf ]; then
    row "You run" "sudo dnf install $MISSING_PKGS"
    note "Setup does not install packages on Linux."
    return 0
  fi
  row "Groups" "${BREW_GROUPS:-core. Setup asks about the other groups.}"
  while IFS= read -r f; do row "Will run" "brew bundle install --file $(short "$f")"; done < <(brewfiles)
  note "An install can take some minutes, and can ask for your password."
}
details_packages() {
  local f
  if [ "$(pkg_system)" = dnf ]; then row "List" "packages/fedora.txt"; return 0; fi
  while IFS= read -r f; do
    row "$f" "$(brew_env brew bundle list --file="$f" --all 2>/dev/null | tr '\n' ' ')"
  done < <(brewfiles)
  note "Groups: core (always), desktop (Ghostty and a Nerd Font). BREW_GROUPS saves the choice."
}
apply_packages() {
  local f
  if [ "$(pkg_system)" = dnf ]; then
    manual "Install the packages: sudo dnf install $MISSING_PKGS"
    STATUS="run the dnf command by hand"
    return 2
  fi
  if [ -z "$BREW_GROUPS" ]; then
    BREW_GROUPS=core
    if ask "  Also install the desktop group (Ghostty and a Nerd Font)? Choose yes on a Mac with a display." n; then
      BREW_GROUPS="core desktop"
    fi
    save_setting BREW_GROUPS "$BREW_GROUPS"
  fi
  while IFS= read -r f; do
    brew_env brew bundle install --file="$f" --no-upgrade || return 1
  done < <(brewfiles)
}

login_shell() {
  local user=${USER:-$(id -un)}
  case $(uname -s) in
    Darwin) dscl . -read "/Users/$user" UserShell 2>/dev/null | sed -n 's/^UserShell: //p' ;;
    *) getent passwd "$user" 2>/dev/null | cut -d: -f7 ;;
  esac
}

# The path with its folder resolved, so that /bin/zsh and /usr/bin/zsh match
# where /bin links to /usr/bin. It keeps a link to a file, such as Homebrew's zsh.
canon_path() {
  local d
  d=$(cd "$(dirname "$1")" 2>/dev/null && pwd -P) || { printf '%s' "$1"; return; }
  printf '%s/%s' "${d%/}" "$(basename "$1")"
}

check_shell() {
  local sh
  sh=$(login_shell)
  if [ "$sh" = "$LOGIN_SHELL" ] || { [ -n "$sh" ] && [ "$(canon_path "$sh")" = "$(canon_path "$LOGIN_SHELL")" ]; }; then STATUS="$LOGIN_SHELL is the login shell"
  elif [ -z "$sh" ]; then STATUS="cannot read the login shell"; return 1
  else STATUS="the login shell is $sh, not $LOGIN_SHELL"; return 1
  fi
}
shell_listed() { grep -qx "$1" "$SHELLS_FILE" 2>/dev/null; }
plan_shell() {
  [ -x "$LOGIN_SHELL" ] || { note "$LOGIN_SHELL does not exist. Install it, or set LOGIN_SHELL."; return 0; }
  shell_listed "$LOGIN_SHELL" || row "Will run" "sudo tee -a $SHELLS_FILE (adds $LOGIN_SHELL)"
  row "Will run" "chsh -s $LOGIN_SHELL"
}
details_shell() {
  row "Login shell" "$(login_shell)"
  row "LOGIN_SHELL" "$LOGIN_SHELL. Set it in install.conf to use another shell."
  if [ ! -x "$LOGIN_SHELL" ]; then row "$LOGIN_SHELL" "does not exist"
  elif shell_listed "$LOGIN_SHELL"; then row "$SHELLS_FILE" "lists $LOGIN_SHELL"
  else row "$SHELLS_FILE" "does not list $LOGIN_SHELL"
  fi
}
apply_shell() {
  [ -x "$LOGIN_SHELL" ] || { warn "$LOGIN_SHELL does not exist. Install it, or set LOGIN_SHELL, then run ./setup.sh shell."; return 1; }
  if ! shell_listed "$LOGIN_SHELL"; then
    row "Needs sudo" "printf '%s\\n' $LOGIN_SHELL | sudo tee -a $SHELLS_FILE"
    ask "  Run this command with sudo?" n || return 2
    printf '%s\n' "$LOGIN_SHELL" | sudo tee -a "$SHELLS_FILE" >/dev/null || return 1
  fi
  chsh -s "$LOGIN_SHELL" || return 1
  manual "Open a new terminal to use $LOGIN_SHELL as the login shell."
}

# CONFIGS_RC: the exit code of a check that already ran.
# module_found COMMAND APP: true if the app is on this machine. On macOS, it
# looks for APP.app in the application folders. The tests replace the list.
module_found() {
  local d
  if [ -n "$1" ] && command -v "$1" >/dev/null; then return 0; fi
  [ "$(uname -s)" = Darwin ] && [ -n "$2" ] || return 1
  # shellcheck disable=SC2086 # Split the list of folders.
  for d in ${MBC_APP_DIRS:-/Applications $HOME/Applications}; do
    [ -d "$d/$2.app" ] && return 0
  done
  return 1
}

# ask_modules: show each module, and ask which ones to install. The answer
# goes to install.conf with MODULES_SEEN, so that setup asks only once. An
# empty answer keeps the saved list. Return 0 if the list changed, 1 if not.
# At the end of the input, save nothing.
ask_modules() {
  local name help cmd app mark found known list old=$MODULES m bad
  known=$(known_modules)
  printf '\nModules. [x] marks the saved choice.\n'
  while IFS='|' read -r name help cmd app; do
    mark="[ ]"; in_list "$name" "$MODULES" && mark="[x]"
    found=""; ! module_found "$cmd" "$app" || found=" Found on this machine."
    printf '  %s %-10s %s%s\n' "$mark" "$name" "$help" "$found"
  done <<< "$MODULE_INFO"
  while :; do
    printf '\n  Modules to install, separated by spaces. Enter keeps the marked ones. "none" installs none: '
    read_answer || return 1
    list=$(printf '%s' "$ANSWER" | tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//')
    case $list in "") list=$MODULES ;; none) list="" ;; esac
    bad=""
    for m in $list; do in_list "$m" "$known" || bad="${bad:+$bad }$m"; done
    [ -z "$bad" ] && break
    printf '  Unknown: %s. Known: %s\n' "$bad" "$known"
  done
  save_setting MODULES "$list"
  save_setting MODULES_SEEN "$known"
  MODULES=$list MODULES_SEEN=$known
  [ "$list" != "$old" ]
}

# new_modules: the known modules that are not in MODULES_SEEN, separated by
# spaces. It prints nothing when setup did not ask yet (MODULES_SEEN is empty),
# because the whole question is still to come.
new_modules() {
  local m new=""
  [ -n "$MODULES_SEEN" ] || return 0
  for m in $(known_modules); do
    in_list "$m" "$MODULES_SEEN" || new="${new:+$new }$m"
  done
  printf '%s' "$new"
}

# before_configs: ask which modules to install. Setup asks once on a machine,
# when a module is new, and each time that Mark names the step. A module list or a settings file on
# the command line is an answer already. Return 0 if the list changed.
before_configs() {
  [ "$MODULES_GIVEN" = 0 ] || return 1
  [ -z "$MODULES_SEEN" ] || in_list configs "$ONLY" || [ -n "$(new_modules)" ] || return 1
  ask_modules
}

check_configs() {
  local rc=${CONFIGS_RC:-}
  [ -n "$rc" ] || { rc=0; engine check >/dev/null 2>&1 || rc=$?; }
  if [ "$rc" = 0 ]; then STATUS="the installed configs match the clone"
  else STATUS="an install would change files"; return 1
  fi
}
plan_configs() {
  engine check | sed '1,2d; /^To /d' || true
  row "Will run" "lib/configs.sh install${ENGINE_OPTS[*]+ ${ENGINE_OPTS[*]}}"
}
details_configs() { engine install --dry-run --diff || true; }
apply_configs() {
  engine install || return 1
  manual "Start a new shell to load the configs: exec zsh"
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
plan_git() { row "Will run" "git config --global for user.name and user.email. Asks for each value."; }
details_git() {
  local key
  for key in user.name user.email; do
    row "$key" "$(git config --global --includes "$key" 2>/dev/null || printf 'not set')"
  done
}
apply_git() {
  local key cur
  command -v git >/dev/null || { warn "git is not installed."; return 1; }
  for key in user.name user.email; do
    cur=$(git config --global --includes "$key" 2>/dev/null || true)
    printf '  %s%s: ' "$key" "${cur:+ [$cur]}"
    read_answer || return 1
    ANSWER=${ANSWER:-$cur}
    [ -n "$ANSWER" ] || { warn "$key is empty. It was not set."; return 1; }
    [ "$ANSWER" = "$cur" ] || git config --global "$key" "$ANSWER"
  done
}

check_ssh() {
  if [ -f "$SSH_KEY" ]; then STATUS="$(short "$SSH_KEY") exists"
  else STATUS="no key at $(short "$SSH_KEY")"; return 1
  fi
}
plan_ssh() { row "Will run" "ssh-keygen -t ed25519 -f $(short "$SSH_KEY")"; }
details_ssh() {
  row "Key" "$(short "$SSH_KEY"). Set SSH_KEY to use another key."
  note "ssh-keygen asks for a passphrase. The ssh-agent module keeps the key loaded."
}
apply_ssh() {
  local dir
  command -v ssh-keygen >/dev/null || { warn "ssh-keygen is not installed."; return 1; }
  dir=$(dirname "$SSH_KEY")
  [ -d "$dir" ] || { mkdir -p "$dir"; chmod 700 "$dir"; }
  ssh-keygen -t ed25519 -f "$SSH_KEY" || return 1
  printf '\nPublic key (%s):\n' "$(short "$SSH_KEY.pub")"
  cat "$SSH_KEY.pub"
  manual "Add the public key in $(short "$SSH_KEY.pub") to GitHub: https://github.com/settings/keys"
}

check_github() {
  command -v gh >/dev/null || { STATUS="gh is not installed"; return 2; }
  if gh auth status --hostname github.com >/dev/null 2>&1; then STATUS="logged in to github.com"
  else STATUS="not logged in to github.com"; return 1
  fi
}
plan_github() { row "Will run" "gh auth login. Answer its questions."; }
details_github() { gh auth status --hostname github.com 2>&1 | sed 's/^/  /' || true; }
apply_github() { gh auth login; }

# run_check STEP: set STATUS and RC. RC 3 is a skip that Mark saved.
run_check() {
  local tool
  RC=0
  if in_list "$1" "$SKIP_STEPS"; then STATUS="saved in SKIP_STEPS"; RC=3; return 0; fi
  if tool=$(blocked_by "$1"); then STATUS="needs $tool (see Prerequisites)"; RC=2; return 0; fi
  "check_$1" || RC=$?
}

doctor() {
  local step new need=0
  load_settings
  CONFIGS_RC=0; engine check || CONFIGS_RC=$?
  check_prereqs all
  new=$(new_modules)
  [ -z "$new" ] || { section "New modules"; row "Not chosen yet" "$new. Run ./setup.sh configs to choose."; }
  section "Steps"
  for step in $STEPS; do
    run_check "$step"
    case $RC in
      0) row "$step" "done: $STATUS" ;;
      2|3) row "$step" "skipped: $STATUS" ;;
      *) row "$step" "needs action: $STATUS"; need=$((need + 1)) ;;
    esac
  done
  print_warnings
  printf '\n'
  case $MISSING in
    0) ;;
    1) printf '1 prerequisite is missing.\n' ;;
    *) printf '%s prerequisites are missing.\n' "$MISSING" ;;
  esac
  if [ "$need" = 0 ]; then
    [ "$MISSING" != 0 ] || { printf 'Each step is done.\n'; exit 0; }
  elif [ "$need" = 1 ]; then printf '1 step needs action.\n'
  else printf '%s steps need action.\n' "$need"
  fi
  exit 1
}

# save_setting KEY VALUE: save one setting in install.conf.
save_setting() {
  "$BASH" "$REPO_DIR/lib/configs.sh" save ${WHERE_OPTS[@]+"${WHERE_OPTS[@]}"} --set "$1=$2" >/dev/null
}
# save_skip STEP: add STEP to SKIP_STEPS in install.conf.
save_skip() {
  SKIP_STEPS="${SKIP_STEPS:+$SKIP_STEPS }$1"
  save_setting SKIP_STEPS "$SKIP_STEPS"
}

# prompt_step STEP: ask until the answer is y, n, s, or q, and set CHOICE.
# The end of the input gives n.
prompt_step() {
  while :; do
    printf '  Continue?  [Y]es  [n]o  [s]kip always  [d]etails  [q]uit '
    read_answer || { CHOICE=n; return 0; }
    case ${ANSWER:-y} in
      [yY]|[yY][eE][sS]) CHOICE=y; return 0 ;;
      [nN]|[nN][oO]) CHOICE=n; return 0 ;;
      [sS]) CHOICE=s; return 0 ;;
      [qQ]) CHOICE=q; return 0 ;;
      [dD]) "details_$1"; flush_section; printf '\n' ;;
      *) printf '  Answer y, n, s, d, or q.\n' ;;
    esac
  done
}

RESULTS=""
result() { RESULTS="${RESULTS}$1 $2"$'\n'; }
result_of() {
  printf '%s' "$RESULTS" | awk -v s="$1" '$1 == s { r = $2 } END { print (r == "" ? "not run" : r) }'
}

# run_step STEP LABEL: check, ask, apply, and check again. Return 1 to stop.
run_step() {
  local step=$1 label=$2 rc
  run_check "$step"
  case $RC in 2|3) ;; *)
    # A step can ask a question first. If its answer changed something, check again.
    if declare -F "before_$step" >/dev/null && "before_$step"; then run_check "$step"; fi ;;
  esac
  case $RC in
    0) printf '%s  done: %s\n' "$label" "$STATUS"; result "$step" "done"; return 0 ;;
    2|3) printf '%s  skipped: %s\n' "$label" "$STATUS"; result "$step" skipped; return 0 ;;
  esac
  printf '\n%s  %s\n' "$label" "$STATUS"
  "plan_$step"
  prompt_step "$step"
  case $CHOICE in
    n) result "$step" skipped; return 0 ;;
    s) save_skip "$step"; note "Saved. To run $step again, remove it from SKIP_STEPS in install.conf."
       result "$step" skipped; return 0 ;;
    q) return 1 ;;
  esac
  CONFIGS_RC=""
  rc=0; "apply_$step" || rc=$?
  if [ "$rc" = 2 ]; then
    printf '%s  skipped: %s\n' "$label" "$STATUS"; result "$step" skipped
  elif [ "$rc" = 0 ] && run_check "$step" && [ "$RC" = 0 ]; then
    printf '%s  changed: %s\n' "$label" "$STATUS"; result "$step" changed
  else
    printf '%s  failed: %s\n' "$label" "$STATUS"; result "$step" failed
  fi
}

# manual_steps: list the manual steps that the steps asked for.
manual_steps() {
  local line
  [ -n "$MANUAL" ] || return 0
  section "Manual steps"
  while IFS= read -r line; do [ -z "$line" ] || note "- $line"; done <<<"$MANUAL"
}

# update: apply the saved choices after Mark pulled the repo. It asks no
# question about the modules, and it never runs git pull or git fetch.
update() {
  local text new rc=0
  [ "$MODULES_OPT" = 0 ] || die "update does not change the module list. Run ./setup.sh configs to change it."
  load_settings
  if [ "$MODULES_GIVEN" = 0 ] && [ -z "$MODULES_SEEN" ]; then
    die "setup did not ask which modules to install on this machine. Run ./setup.sh configs once. It asks, and keeps the marked modules if you press Enter."
  fi
  MODULES_GIVEN=1
  printf 'mbconfigs update\n\n'
  text=$(engine clone) || rc=$?
  case $rc in
    0|3) row "Clone" "$text" ;;
    *) exit 1 ;;
  esac
  new=$(new_modules)
  [ -z "$new" ] || row "New modules" "$new. Run ./setup.sh configs to choose."
  if [ "$rc" = 3 ]; then
    printf '\nThe clone is behind its upstream. Setup does not pull. Run:\n  git -C %s pull --ff-only\nThen run ./setup.sh update again.\n' "$(short "$REPO_DIR")"
    exit 1
  fi
  if [ "$YES" = 1 ]; then
    printf '\n'
    engine install
    return
  fi
  printf '\n'
  run_step configs configs || printf '\nStopped.\n'
  manual_steps
  print_warnings
  case $RESULTS in *" failed"*) return 1 ;; esac
}

guided() {
  local steps=${ONLY:-$STEPS} step line n=0 total=0
  if [ "$YES" = 1 ]; then engine install; return; fi
  load_settings
  for step in $steps; do total=$((total + 1)); done
  printf 'mbconfigs setup\n'
  check_prereqs missing
  # A row printed the heading and cleared it. Else clear it here.
  [ -n "$PENDING_SECTION" ] || printf '\n'
  PENDING_SECTION=""
  for step in $steps; do
    n=$((n + 1))
    run_step "$step" "$(printf '[%s/%s] %-7s' "$n" "$total" "$step")" || { printf '\nStopped.\n'; break; }
  done
  section "Summary"
  for step in $steps; do row "$step" "$(result_of "$step")"; done
  manual_steps
  print_warnings
  case $RESULTS in *" failed"*) return 1 ;; esac
}

# prompt_tool: run tools/prompt.sh. It changes no file.
prompt_tool() {
  command -v oh-my-posh >/dev/null || warn "oh-my-posh is not installed. ./setup.sh prompt needs it."
  if [ "$WARNINGS" -gt 0 ]; then print_warnings; exit 1; fi
  exec "$BASH" "$REPO_DIR/tools/prompt.sh"
}

case $COMMAND in
  doctor) doctor ;;
  update) update ;;
  prompt) prompt_tool ;;
  uninstall) confirm uninstall "Remove the blocks and links?" n ;;
  *) guided ;;
esac
