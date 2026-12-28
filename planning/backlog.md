# Backlog

Status: current. Read when: you choose or finish work, or Mark asks what
waits for him.

## Needs Mark

- Push the local commits and check that CI passes on macOS. Since
  2026-12-27, the macOS job runs no step and stops after 15 minutes. The
  Ubuntu job passes.
- Remove oh-my-zsh and powerlevel10k from each other machine. Check the
  git aliases in its shell history first. The steps are in the repo README,
  "Remove oh-my-zsh and powerlevel10k". Done on the headless Mac on
  2026-12-27.
- Choose the fixes of the
  [prompt config review](reviews/2026-12-28-prompt-config.md#proposed-order),
  and answer Q1: what `./setup.sh prompt` keeps.

## Ready

1. B1: The greeting line shows after a commit that changes only files that
   the install does not copy, such as `planning/`. Found on 2026-12-26
   ([research](research/2026-12-26-provisioning.md#1-setup-on-this-mac)).
   Fix: compare only the commits that change installed paths, with no
   process in the greeting. A design is needed first.

## Blocked

None.
