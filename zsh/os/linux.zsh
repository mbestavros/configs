# Linux settings.

if (( $+commands[dnf] )); then
  alias update="sudo fwupdmgr refresh; sudo fwupdmgr update; sudo dnf upgrade --refresh; flatpak update -u -y"
elif (( $+commands[apt] )); then
  alias update="sudo apt update && sudo apt upgrade"
fi

if [[ -f $HOME/.config/systemd/user/redlib.service ]]; then
  alias restart-redlib="systemctl --user restart redlib.service"
fi

# Load zsh-syntax-highlighting last, and only once.
if [[ -z $ZSH_HIGHLIGHT_VERSION && -r /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
  source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
fi
