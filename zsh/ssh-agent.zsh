# Shared SSH agent. All shells use one agent at a fixed socket,
# so the key passphrase is needed once per reboot.
# Settings come from settings.zsh: MBC_SSH_AGENT_SOCK, MBC_SSH_KEY, MBC_SSH_AGENT_ONLY_REMOTE.

if (( ! ${MBC_SSH_AGENT_ONLY_REMOTE:-0} )) || [[ -n $SSH_CONNECTION ]]; then
  export SSH_AUTH_SOCK=${MBC_SSH_AGENT_SOCK:-$HOME/.ssh/agent.sock}
  ssh-add -l >/dev/null 2>&1
  if (( $? == 2 )); then
    rm -f "$SSH_AUTH_SOCK"
    ssh-agent -a "$SSH_AUTH_SOCK" >/dev/null
  fi

  # Remind me to load the SSH key after a reboot (interactive shells only)
  if [[ -o interactive ]] && ! ssh-add -l >/dev/null 2>&1; then
    print -P "%F{yellow}SSH key not loaded. Run: ssh-add ${MBC_SSH_KEY:-~/.ssh/id_ed25519}%f"
  fi
fi
