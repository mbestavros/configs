# SSH for GitHub

`config.in` sets the key and agent options for github.com. The `ssh-agent` zsh module (`zsh/ssh-agent.zsh`) shares one agent across all shells. Use both on a Mac that you log in to over SSH.

## The problem
- An SSH login does not get the macOS agent or an unlocked keychain. `ssh-add --apple-use-keychain` and `security unlock-keychain` do not help.
- A `.zshrc` that runs `eval "$(ssh-agent -s)"` starts a new, empty agent in each shell. Each session then asks for the passphrase again, and the old agents keep running.
- A background tool (an editor, an AI agent, a cron job) cannot show a passphrase prompt. If the key is not loaded, `git push` fails with `Permission denied (publickey)`.

## The fix
- The `ssh-agent` module starts one agent at `SSH_AGENT_SOCK` (default `~/.ssh/agent.sock`). All shells use it.
- `AddKeysToAgent yes` keeps the key in that agent after the first use.
- You type the passphrase once after each reboot. Interactive shells show a reminder until you do.

## Install
1. Remove any older `ssh-agent` lines from `~/.zshrc`. If they already use `~/.ssh/agent.sock`, the running agent and its loaded key stay in use.
2. Remove any `Host github.com` block from `~/.ssh/config`.
3. Install the modules. Set `SSH_KEY` if you use a different key:
   ```
   ./setup.sh configs --modules "zsh git vim ssh ssh-agent" --set SSH_KEY=~/.ssh/id_ed25519
   ```
4. Start a new shell:
   ```
   exec zsh
   ```
   If `pgrep -lx ssh-agent` lists more than one agent, stop them all with `pkill -x ssh-agent` and start a new shell again. Do not do this if only the shared agent runs: it removes the loaded key.
5. Load the key, if `ssh-add -l` does not list it:
   ```
   ssh-add ~/.ssh/id_ed25519
   ```
6. Test:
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
- Do not choose this module on a desktop that has its own agent, for example a GNOME desktop (its `SSH_AUTH_SOCK` is `/run/user/UID/gcr/ssh`). The module replaces that agent with its own. The module is for a Mac that you log in to over SSH.
- On a Mac that you use at the keyboard, the module replaces the system agent and its Keychain integration. Set `SSH_AGENT_ONLY_REMOTE=1` to use the shared agent only in SSH sessions. It also keeps the agent of a desktop for local sessions.
