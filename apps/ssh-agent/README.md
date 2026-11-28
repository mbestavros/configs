# SSH agent for headless Macs

Use this setup on a Mac that you log in to over SSH.

## The problem
- An SSH login does not get the macOS agent or an unlocked keychain. `ssh-add --apple-use-keychain` and `security unlock-keychain` do not help.
- A `.zshrc` that runs `eval "$(ssh-agent -s)"` starts a new, empty agent in each shell. Each session then asks for the passphrase again, and the old agents keep running.
- A background tool (an editor, an AI agent, a cron job) cannot show a passphrase prompt. If the key is not loaded, `git push` fails with `Permission denied (publickey)`.

## The fix
- `ssh-agent.zsh` starts one agent at `~/.ssh/agent.sock`. All shells use it.
- `AddKeysToAgent yes` keeps the key in that agent after the first use.
- You type the passphrase once after each reboot. Interactive shells show a reminder until you do.

## Install
1. Append `ssh-agent.zsh` to `~/.zshrc`. Remove any older `ssh-agent` lines first.
2. Add `ssh-config` to `~/.ssh/config`. Change `Host` and `IdentityFile` if you use a different host or key.
3. Stop the old agents and start a new shell:
   ```
   pkill -x ssh-agent
   exec zsh
   ```
4. Load the key:
   ```
   ssh-add ~/.ssh/id_ed25519
   ```
5. Test:
   ```
   ssh-add -l
   ssh -T git@github.com
   ```
   `ssh-add -l` lists the key. GitHub replies "You've successfully authenticated".

## After each reboot
Do one of these before a background tool needs git:
- Run `ssh-add ~/.ssh/id_ed25519` and type the passphrase.
- Run a `git push` or `git pull` in a terminal and type the passphrase.

## Notes
- Do not remove the passphrase from the key to avoid the prompt. Anyone who copies an unencrypted key file gets your GitHub access.
- Terminals that were open before the change still use their old agent. Start a new shell.
- If you change the key path, also change it in the reminder in `ssh-agent.zsh`.
