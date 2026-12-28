#!/bin/sh
# Start a test zsh with an oh-my-posh config. No oh-my-zsh, no p10k.
# Usage: tools/prompt-shell.sh [CONFIG]. The default is zsh/oh-my-posh.json.
# Type exit to leave.
dir=${XDG_CACHE_HOME:-$HOME/.cache}/mbconfigs-prompt
mkdir -p "$dir/cache"
here=$(cd "$(dirname "$0")" && pwd)
OMP_TEST_DIR=$dir
OMP_TEST_CONFIG=${1:-$here/../zsh/oh-my-posh.json}
export OMP_TEST_DIR OMP_TEST_CONFIG
cat >"$dir/.zshrc" <<'RC'
export XDG_CACHE_HOME=$OMP_TEST_DIR/cache
HISTFILE=$OMP_TEST_DIR/history; HISTSIZE=1000; SAVEHIST=1000
MBC_GREETING=0

_mbc_jobs() { local n=${#jobstates}; (( n )) && export MBC_JOBS=$n || unset MBC_JOBS; }
autoload -Uz add-zsh-hook && add-zsh-hook precmd _mbc_jobs

eval "$(oh-my-posh init zsh --config "$OMP_TEST_CONFIG")"

[[ -r ~/.config/mbconfigs/zsh/init.zsh ]] && source ~/.config/mbconfigs/zsh/init.zsh
RC
# Start a new oh-my-posh session, not the session of this shell.
for v in $(env | sed -n 's/^\(POSH_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done
ZDOTDIR=$dir exec zsh -i
