# Backlog

Status: current. Read when: you choose or finish work, or Mark asks what
waits for him.

## Needs Mark

- Remove oh-my-zsh and powerlevel10k from each other machine. Check the
  git aliases in its shell history first. The steps are in the repo README,
  "Remove oh-my-zsh and powerlevel10k". Done on the headless Mac on
  2026-12-27. The Fedora desktop still has both (2027-01-01).

- B3: First install on the Fedora desktop. Setup never ran there. Do the
  steps in this order, and stop at the first problem. (1) Install
  oh-my-posh with the official script by hand. (2) Remove oh-my-zsh and
  powerlevel10k from `~/.zshrc`, and take the `fortune` greeting out or set
  `GREETING=0`. (3) `./setup.sh configs --diff`, read it, then install.
  (4) Check the prompt, tmux, vim, and git in a new shell. The Ghostty
  and Zed files wait for 0007, which is the last of the three. Findings: [Fedora audit](research/2027-01-01-fedora-audit.md), F5, F6.

- B4: Decide if the Fedora setup tracks the desktop pieces that it uses:
  a Nerd Font (the Mac `desktop` group has one), the Inter Variable font,
  and the Zed `github-theme` extension. Today no list names them
  (audit F13). Options: a `desktop` list for Fedora, or a line in the
  README. Recommendation: a README line first, because `packages/fedora.txt`
  has no groups and setup does not install on Fedora.

- B5: Decide what the `ssh-agent` module does on a GNOME desktop. GNOME sets
  its own `SSH_AUTH_SOCK`, and the module replaces it (audit F7). Options:
  keep it opt-in and add a line to `ssh/README.md`, or have the module skip
  when `SSH_AUTH_SOCK` is set and the session is not over SSH.
  Recommendation: the README line, because the module is opt-in and built for
  headless Macs. The module question in [0008](proposals/0008-remember-modules.md)
  covers most of this.

- B6: Decide if the Linux-only app folders (`tilix`, `chromium`,
  `dash-to-panel`, `redlib`) stay manual (audit F14). They have no module.
  Recommendation: leave them manual until a second Linux machine needs them.

- B2: Decide if a proposal for machine profiles is worth it. A profile is
  a settings file in the repo for one kind of machine, for example
  `profiles/headless-mac.conf`, used with `./setup.sh --config`. It would
  set the modules, `BREW_GROUPS`, and `SSH_AGENT_ONLY_REMOTE` with no
  questions. 0008 changes this: the saved `install.conf` is already the
  profile of one machine, so B2 would only add a preset for a new one. Settings for an SSH client, such as the iPad, do not go in a
  profile: tmux sets them for each client. Found on 2026-12-31.

## Ready

In this order. Mark accepted the three proposals on 2027-01-02.

1. [0009](proposals/0009-module-table.md) phase 2: move the app modules and skills into the table. Phase 1 (the block modules) is done.
2. [0008](proposals/0008-remember-modules.md) phases 1 to 3: the module question, `./setup.sh update`, new modules.
3. [0007](proposals/0007-app-configs.md) phases 1 and 2: layered Ghostty, then seeded Zed and VS Code.

0008 affects B2 and B5. Decide them after 0008 phase 1.

## Blocked

None.
