# Backlog

Status: current. Read when: you choose or finish work, or Mark asks what
waits for him.

## Needs Mark

- Push the 0003 commits and check that CI passes. CI now installs
  oh-my-posh on both runners, and nothing tested that on a runner.
- Remove oh-my-zsh and powerlevel10k from each other machine. Check the
  git aliases in its shell history first. The steps are in the repo README,
  "Remove oh-my-zsh and powerlevel10k". Done on the headless Mac on
  2026-12-27.

## Ready

1. B1: The greeting line shows after a commit that changes only files that
   the install does not copy, such as `planning/`. Found on 2026-12-26
   ([research](research/2026-12-26-provisioning.md#1-setup-on-this-mac)).
   Fix: compare only the commits that change installed paths, with no
   process in the greeting. A design is needed first.
2. B2: The git alias check in the README, "Remove oh-my-zsh and
   powerlevel10k", step 1, also counts `git`, `gh`, and `grep`. The count
   is never 0. Found on 2026-12-27. Fix: leave out the real commands.

## Blocked

None.
