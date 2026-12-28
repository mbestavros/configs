#!/usr/bin/env bash
# Preview the oh-my-posh prompt of configs. It writes no file in the repo.
# Usage: tools/prompt.sh [FILE]. The default FILE is zsh/oh-my-posh.json.
# Shows FILE with oh-my-posh print preview, then a menu: preview another
# file, browse the themes that come with oh-my-posh, or try a config in a
# test shell. With no input, it shows the preview and stops.

set -u
TOOLS=$(cd "$(dirname "$0")" && pwd -P)
REPO=${TOOLS%/tools}
# shellcheck source=lib/output.sh
. "$REPO/lib/output.sh"
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/mbconfigs-prompt

# With the POSH_ variables of a running shell, oh-my-posh renders that shell's
# config, not -c. With no session ID, each render writes a new file to
# ~/.cache/oh-my-posh. A session with no init has no config of its own.
omp() (
  for v in $(compgen -e | grep '^POSH_'); do unset "$v"; done
  export XDG_CACHE_HOME="$CACHE/cache" POSH_SESSION_ID=mbconfigs-prompt
  exec oh-my-posh "$@"
)

# render ARG...: print a prompt as zsh shows it, with no %{ %} wrappers.
render() { omp print "$@" --shell zsh --pwd "$PWD" -w "$(width)" | sed 's/%[{}]//g; s/%%/%/g'; }

width() {
  local w
  w=$(tput cols 2>/dev/null) || w=100
  [ "$w" -gt 140 ] && w=140
  printf '%s' "$((w - 2))"
}

# ask QUESTION: read one line into REPLY. Return 1 at the end of the input.
ask() {
  printf '%s' "$1"
  IFS= read -r REPLY || { printf '\n'; return 1; }
  [ -t 0 ] || printf '%s\n' "$REPLY"
}

# For a file that it cannot parse, oh-my-posh shows its default config,
# with a segment that says CONFIG PARSE ERROR.
readable() {
  local out
  out=$(omp config export -c "$1" 2>/dev/null) || return 1
  case $out in *"CONFIG PARSE ERROR"*) return 1 ;; esac
}

preview() {
  section "== $(short "$1") =="
  flush_section
  render preview -c "$1" --status 0
  readable "$1" || note "oh-my-posh cannot read $(short "$1"). The preview shows its default config."
}

theme_dir() {
  local d
  for d in "${POSH_THEMES_PATH:-}" /opt/homebrew/opt/oh-my-posh/themes /usr/local/opt/oh-my-posh/themes \
    /home/linuxbrew/.linuxbrew/opt/oh-my-posh/themes "$HOME/.cache/oh-my-posh/themes"; do
    [ -n "$d" ] && [ -d "$d" ] && { printf '%s' "$d"; return 0; }
  done
  return 1
}

gallery() {
  local dir all shown n start i name
  dir=$(theme_dir) || { note "No oh-my-posh themes found. Set POSH_THEMES_PATH to the themes folder."; return 0; }
  all=$(cd "$dir" && ls -- *.omp.* 2>/dev/null)
  shown=$all start=0
  note "The themes that come with oh-my-posh, for ideas. Pictures: https://ohmyposh.dev/docs/themes"
  while :; do
    n=$(printf '%s\n' "$shown" | grep -c .)
    i=0
    while IFS= read -r name; do
      i=$((i + 1))
      [ "$i" -gt "$start" ] && [ "$i" -le $((start + 8)) ] || continue
      printf '\n[%s] %s\n' "$i" "${name%%.omp.*}"
      render primary -c "$dir/$name"
      printf '\n'
    done <<<"$shown"
    note "$((start + 1))-$(( start + 8 < n ? start + 8 : n )) of $n."
    ask "Enter for the next page, p for the previous, /text to filter, q to go back: " || return 0
    case $REPLY in
      q) return 0 ;;
      p) start=$(( start >= 8 ? start - 8 : 0 )) ;;
      /*) shown=$(printf '%s\n' "$all" | grep -i -F -- "${REPLY#/}") || shown=$all; start=0 ;;
      "") start=$(( start + 8 < n ? start + 8 : 0 )) ;;
    esac
  done
}

menu() {
  local current=$1
  while :; do
    printf '\n[1] Preview another file\n[2] Browse the bundled themes\n'
    printf '[3] Try %s in a live shell\n[4] Show the preview again\n[q] Quit\n' "$(short "$current")"
    ask "Choose 1-4 or q: " || return 0
    case $REPLY in
      1)
        ask "Path of a config file (Enter to go back): " || return 0
        [ -n "$REPLY" ] || continue
        case $REPLY in \~/*) REPLY=$HOME/${REPLY#\~/} ;; esac
        if [ -f "$REPLY" ]; then current=$(cd "$(dirname "$REPLY")" && pwd -P)/$(basename "$REPLY"); preview "$current"
        else note "No such file: $REPLY"
        fi ;;
      2) gallery ;;
      3) note "A test zsh with $(short "$current"). Type exit to come back."; sh "$TOOLS/prompt-shell.sh" "$current" ;;
      4) preview "$current" ;;
      q) return 0 ;;
    esac
  done
}

case ${1:-} in -h|--help) sed -n '2,6s/^# \{0,1\}//p' "$0"; exit 0 ;; esac
command -v oh-my-posh >/dev/null || die "oh-my-posh is not installed. The previews need it."
file=${1:-$REPO/zsh/oh-my-posh.json}
[ -f "$file" ] || die "no such file: $file"
file=$(cd "$(dirname "$file")" && pwd -P)/$(basename "$file")
preview "$file"
menu "$file"
