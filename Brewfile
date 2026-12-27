# Packages for a comfortable terminal on macOS. ./setup.sh packages installs
# them. Put the packages for one machine in ~/.Brewfile.local.
# The core group is always on. BREW_GROUPS in install.conf adds the others.
# Homebrew passes only HOMEBREW_* variables to a Brewfile.
groups = ENV.fetch("HOMEBREW_MBC_GROUPS", "").split

# core: the shell, the prompt, and the tools that the configs use
brew "zsh"
brew "zsh-autosuggestions"
brew "zsh-syntax-highlighting"
brew "oh-my-posh"
brew "tmux"
brew "vim"
brew "gh"

# desktop: for a Mac with a display
if groups.include?("desktop")
  cask "ghostty"
  cask "font-inconsolata-nerd-font"
end
