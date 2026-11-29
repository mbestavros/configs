# macOS settings.

if (( $+commands[brew] )); then
  alias update="brew update && brew upgrade && brew cleanup"
fi

# Load zsh-syntax-highlighting last, and only once.
if [[ -z $ZSH_HIGHLIGHT_VERSION && -r /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
