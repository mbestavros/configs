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
  file is ready: setup retires it (0007 phase 1). The Zed file waits for 0007 phase 2. Findings: [Fedora audit](research/2027-01-01-fedora-audit.md), F5, F6.

- B4: Decide if the Fedora setup tracks the desktop pieces that it uses:
  a Nerd Font (the Mac `desktop` group has one), the Inter Variable font,
  and the Zed `github-theme` extension. Today no list names them
  (audit F13). Options: a `desktop` list for Fedora, or a line in the
  README. Recommendation: a README line first, because `packages/fedora.txt`
  has no groups and setup does not install on Fedora.


- B6: Decide if the Linux-only app folders (`tilix`, `chromium`,
  `dash-to-panel`, `redlib`) stay manual (audit F14). They have no module.
  Recommendation: leave them manual until a second Linux machine needs them.


## Ready

In this order. Mark accepted the three proposals on 2027-01-02.

1. [0007](proposals/0007-app-configs.md) phase 2 (seeded Zed and VS Code). Phase 1 (layered Ghostty) is done. The Zed test is done (2027-01-02): Zed changes only the value that the user changes, so build the six-row table as planned.

## Blocked

None.
