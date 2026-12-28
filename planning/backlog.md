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
- Test [0006](proposals/0006-prompt-by-hand.md#phase-2-features-accepted-f1-and-f4)
  F1 in a local Ghostty window: the marks of oh-my-posh and Ghostty double.
  See the Next note of phase 2 step 1.
- Give the terminal width of the iPad SSH client for
  [0006](proposals/0006-prompt-by-hand.md#phase-2-features-accepted-f1-and-f4)
  phase 2 step 2. Run `oh-my-posh get width` there.

## Ready

1. B1: The greeting line shows after a commit that changes only files that
   the install does not copy, such as `planning/`. Found on 2026-12-26
   ([research](research/2026-12-26-provisioning.md#1-setup-on-this-mac)).
   Fix: compare only the commits that change installed paths, with no
   process in the greeting. A design is needed first.

## Blocked

- [0006](proposals/0006-prompt-by-hand.md#phase-2-features-accepted-f1-and-f4) phase 2 step 2 (F4): waits for the iPad width.
