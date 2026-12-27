# Entry point for the mbconfigs zsh fragments.
# setup.sh adds a guarded `source` line for this file to ~/.zshrc.

typeset -g MBC_DIR=${${(%):-%x}:A:h:h}
[[ -r $MBC_DIR/settings.zsh ]] && source "$MBC_DIR/settings.zsh"

source "$MBC_DIR/zsh/exports.zsh"
source "$MBC_DIR/zsh/aliases.zsh"

case $OSTYPE in
  darwin*) source "$MBC_DIR/zsh/os/darwin.zsh" ;;
  linux*)  source "$MBC_DIR/zsh/os/linux.zsh" ;;
esac

# After the OS file, which puts Homebrew completions on fpath.
source "$MBC_DIR/zsh/options.zsh"

if (( ${MBC_MODULES[(Ie)ssh-agent]} )); then
  source "$MBC_DIR/zsh/ssh-agent.zsh"
fi

if [[ -o interactive ]] && (( ${MBC_GREETING:-1} )); then
  source "$MBC_DIR/zsh/greeting.zsh"
fi

# Settings for this machine only. Not managed by mbconfigs.
[[ -r $HOME/.zshrc.local ]] && source "$HOME/.zshrc.local"

# After .zshrc.local, so that it can load another prompt.
[[ -o interactive ]] && source "$MBC_DIR/zsh/prompt.zsh"

# Load last: zsh-syntax-highlighting must come after all other widgets.
source "$MBC_DIR/zsh/plugins.zsh"
