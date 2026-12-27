# Startup message. Set GREETING=0 in install.conf to turn it off.
# With MBC_COMMIT_CHECK=1, run only the commit check.

# Print one line if the clone is at a commit that is not installed.
# Use only builtins and file reads, so that no process starts.
() {
  local line commit= clone= head= sha= name
  [[ -r $MBC_DIR/.mbconfigs ]] || return 0
  while IFS= read -r line; do
    case $line in
      commit=*) commit=${line#commit=} ;;
      clone=*) clone=${line#clone=} ;;
    esac
  done < $MBC_DIR/.mbconfigs
  [[ -n $commit && -r $clone/.git/HEAD ]] || return 0
  IFS= read -r head < $clone/.git/HEAD
  if [[ $head == "ref: "* ]]; then
    head=${head#ref: }
    if [[ -r $clone/.git/$head ]]; then
      IFS= read -r sha < $clone/.git/$head
    elif [[ -r $clone/.git/packed-refs ]]; then
      while read -r line name; do
        [[ $name == "$head" ]] && { sha=$line; break; }
      done < $clone/.git/packed-refs
    fi
  else
    sha=$head
  fi
  [[ -n $sha && $sha != "$commit" ]] || return 0
  print -r -- "configs: the clone has changes that are not installed. Run ${clone/#$HOME/~}/setup.sh doctor."
}
(( ${MBC_COMMIT_CHECK:-0} )) && return

print "$(whoami), welcome to $(uname -n)!"
if (( $+commands[fortune] )); then
  print
  fortune
fi
print -- "--------------------------------\n"
ls
