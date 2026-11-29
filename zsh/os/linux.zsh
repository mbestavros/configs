# Linux settings.

if (( $+commands[dnf] )); then
  alias update="sudo fwupdmgr refresh; sudo fwupdmgr update; sudo dnf upgrade --refresh; flatpak update -u -y"
elif (( $+commands[apt] )); then
  alias update="sudo apt update && sudo apt upgrade"
fi

if [[ -f $HOME/.config/systemd/user/redlib.service ]]; then
  alias restart-redlib="systemctl --user restart redlib.service"
fi
