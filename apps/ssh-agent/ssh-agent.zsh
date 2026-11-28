# Shared SSH agent for headless Macs. Append to ~/.zshrc.
# All shells use one agent at a fixed socket, so the key passphrase is needed once per reboot.

export SSH_AUTH_SOCK="$HOME/.ssh/agent.sock"
ssh-add -l >/dev/null 2>&1
if [ $? -eq 2 ]; then
  rm -f "$SSH_AUTH_SOCK"
  ssh-agent -a "$SSH_AUTH_SOCK" >/dev/null
fi

# Remind me to load the SSH key after a reboot (interactive shells only)
if [[ -o interactive ]] && ! ssh-add -l >/dev/null 2>&1; then
  print -P "%F{yellow}SSH key not loaded. Run: ssh-add ~/.ssh/id_ed25519%f"
fi
