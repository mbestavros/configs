# The prompt: oh-my-posh with zsh/oh-my-posh.json. Set PROMPT_THEME=none in
# install.conf to turn it off. Skip it when ~/.zshrc loaded another prompt:
# powerlevel10k, an oh-my-zsh theme, starship, or oh-my-posh itself.

[[ ${MBC_PROMPT_THEME:-oh-my-posh} == oh-my-posh ]] || return 0
(( $+commands[oh-my-posh] )) || return 0
(( ${+functions[p10k]} || ${+functions[_omp_precmd]} || ${+functions[starship_precmd]} )) && return 0
[[ -n ${ZSH_THEME:-} ]] && return 0

# The config shows the job count from MBC_JOBS.
_mbc_jobs() {
  if (( ${#jobstates} )); then
    export MBC_JOBS=${#jobstates}
  else
    unset MBC_JOBS
  fi
}
autoload -Uz add-zsh-hook
add-zsh-hook precmd _mbc_jobs

# Parse the init with no aliases. An alias such as `continue` changes the code
# of the oh-my-posh functions.
if [[ -o aliases ]]; then
  unsetopt aliases
  eval "$(oh-my-posh init zsh --config "$MBC_DIR/zsh/oh-my-posh.json")"
  setopt aliases
else
  eval "$(oh-my-posh init zsh --config "$MBC_DIR/zsh/oh-my-posh.json")"
fi
