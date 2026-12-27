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
  question. The end of the input answers no (Mark).
- 2026-12-26: The steps are `packages`, `shell`, `configs`, `git`, `ssh`,
  and `github`. Add each other tool (macOS settings, `uv`, `node`, the
  Claude Code login, Tailscale) later as its own step (Mark).
- 2026-12-26: All steps run on macOS and Linux. On Linux, the `packages`
  step shows the install command only (Mark).
- 2026-12-26: Setup asks a second time before each `sudo` command. A no to
  that question skips the step. `--yes` works only with `configs` and
  `uninstall`.
- 2026-12-26: The greeting shows only the commit check. It reads files and
  starts no process. Add a saved doctor result later only if the check
  does not find enough (Mark).
- 2026-12-26: Setup does not download and run scripts. It installs from
  package managers with lists in the repo, from Apple's installers, and
  from packages with a checked signature. Mark may run an official install
  script by hand, as a step before setup. Setup never runs it, and the
  repo does not keep a copy of it (Mark).
- 2026-12-26: Mark clones the repo by hand. There is no `curl | bash`
  install (Mark).

History: [0004](archive/proposals/0004-guided-setup.md).

## Installer

- 2026-12-26: The skills module links each skill into each `SKILL_DIRS`
  folder. Skills use only the portable Agent Skills format (Mark).

## tmux module

- 2026-12-26: The status area has two lines: a blank spacer line next to the
  panes, then the bar on a gray background. The colors use the 256-color
  palette, not true color (Mark).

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
| A separate `--status` flag (0001) | Merged into 0004 as `setup.sh doctor`. | 2026-12-26 |
| A `curl \| bash` install | Mark clones the repo by hand. | 2026-12-26 |
| An overline divider on the tmux status bar | It looked wrong. The spacer line replaces it. | 2026-12-26 |
