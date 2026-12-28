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
- Review [0006](proposals/0006-prompt-extras.md#open-questions) and answer
  Q1 to Q3: how hand-written oh-my-posh settings fit with the tool (Q1 of
  the prompt review), and which unused oh-my-posh features to add.

## Ready

1. B1: The greeting line shows after a commit that changes only files that
   the install does not copy, such as `planning/`. Found on 2026-12-26
   ([research](research/2026-12-26-provisioning.md#1-setup-on-this-mac)).
   Fix: compare only the commits that change installed paths, with no
   process in the greeting. A design is needed first.

## Blocked

- [P4](reviews/2026-12-27-prompt.md#p4-the-palette-maps-each-name-to-itself) and
  [P6](reviews/2026-12-27-prompt.md#p6-build-repeats-the-style-logic-six-times): wait for 0006 Q1.
  Option C removes the code that they change.
