# Decisions

Status: current. Read when: you change a rule of the installer, or you
propose an idea.

## Project

- 2026-12-26: configs becomes a guided setup tool for new machines. It has
  a light touch, and Mark keeps final control. Goals and rules are in
  [overview.md](overview.md) (Mark).

## Setup

- 2026-12-26: `setup.sh` is the only entry point. There is no `install.sh`.
  The config engine `lib/configs.sh` never asks a question; `setup.sh` runs
  it as a separate process and asks before each change. `--yes` skips the
  question. The end of the input answers no
  ([0004](proposals/0004-guided-setup.md)) (Mark).

## Installer

- 2026-12-26: The skills module links each skill into each `SKILL_DIRS`
  folder. Skills use only the portable Agent Skills format (Mark).

## CI

- 2026-12-26: CI uses the latest runner images and tool versions, with no
  pins. It runs each Monday to find changes in them. GitHub sends an email
  when a scheduled run fails (Mark).
- 2026-12-26: CI runs the tests with `MBC_REQUIRE_ALL=1`, so a missing tool
  is a failure, not a skip.

## Planning

- 2026-12-26: `planning/` follows the planning-workflow skill (Mark).

## Not planned

Do not propose these again unless the reason no longer applies.

| Idea | Reason | Date |
|---|---|---|
| True color in the tmux module | It broke font rendering in the iPad SSH client. Keep `screen-256color`. | 2026-12-26 |
| Start tmux on SSH login | The iPad SSH client config already does this. | 2026-12-26 |
| A separate `--status` flag (0001) | Merged into [0004](proposals/0004-guided-setup.md) as `setup.sh doctor`. | 2026-12-26 |
