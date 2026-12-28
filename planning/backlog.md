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
- Answer [Q1](reviews/2026-12-27-prompt.md#p5-hand-added-oh-my-posh-features-fail-ci-q1)
  of the prompt review: how hand-written oh-my-posh settings fit with the
  tool. A proposal for Q1 and the unused oh-my-posh features comes first.

## Ready

1. B1: The greeting line shows after a commit that changes only files that
   the install does not copy, such as `planning/`. Found on 2026-12-26
   ([research](research/2026-12-26-provisioning.md#1-setup-on-this-mac)).
   Fix: compare only the commits that change installed paths, with no
   process in the greeting. A design is needed first.
2. [P1](reviews/2026-12-27-prompt.md#p1-previews-ignore-the-config-in-a-shell-that-runs-oh-my-posh):
   remove the `POSH_` variables from the preview environment.
3. [P7](reviews/2026-12-27-prompt.md#p7-no-test-covers-the-answer-combinations-or-the-previews):
   test a sample of the answer combinations and the previews.
4. [P3](reviews/2026-12-27-prompt.md#p3-the-git-segment-shows--1-1): remove the double git marks.
   Use fix (a).
5. [P2](reviews/2026-12-27-prompt.md#p2-the-mbc_jobs-hook-copies-the-built-in-jobs): use `.Jobs`
   and remove the `MBC_JOBS` hook.
6. [P8](reviews/2026-12-27-prompt.md#p8-b-at-the-first-wizard-question-goes-forward) to
   [P13](reviews/2026-12-27-prompt.md#p13-the-theme-cache-checks-only-the-theme-names): small tool
   fixes, one commit each. Use fix (a) for P12.
7. [P14](reviews/2026-12-27-prompt.md#p14-async-may-replace-the-beta-streaming): research `async`
   and the oh-my-posh session cache files.

## Blocked

- [P4](reviews/2026-12-27-prompt.md#p4-the-palette-maps-each-name-to-itself) and
  [P6](reviews/2026-12-27-prompt.md#p6-build-repeats-the-style-logic-six-times): wait for Q1.
  Option C removes the code that they change.
