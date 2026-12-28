# The prompt: oh-my-posh with zsh/oh-my-posh.json. Set PROMPT_THEME=none in
# install.conf to turn it off. Skip it when ~/.zshrc loaded another prompt:
# powerlevel10k, an oh-my-zsh theme, starship, or oh-my-posh itself.
# oh-my-posh.marks.json adds the prompt marks (OSC 133) for tmux. The Ghostty
# zsh integration adds its own marks, so a shell that loaded it uses no second set.

[[ ${MBC_PROMPT_THEME:-oh-my-posh} == oh-my-posh ]] || return 0
(( $+commands[oh-my-posh] )) || return 0
(( ${+functions[p10k]} || ${+functions[_omp_precmd]} || ${+functions[starship_precmd]} )) && return 0
[[ -n ${ZSH_THEME:-} ]] && return 0

_mbc_omp_config=$MBC_DIR/zsh/oh-my-posh.marks.json
(( ${+_ghostty_state} )) && _mbc_omp_config=$MBC_DIR/zsh/oh-my-posh.json

# Parse the init with no aliases. An alias such as `continue` changes the code
# of the oh-my-posh functions.
if [[ -o aliases ]]; then
  unsetopt aliases
  eval "$(oh-my-posh init zsh --config "$_mbc_omp_config")"
  setopt aliases
else
  eval "$(oh-my-posh init zsh --config "$_mbc_omp_config")"
fi
unset _mbc_omp_config
