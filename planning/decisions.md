# Decisions

Status: current. Read when: you change a rule of the installer, or you
propose an idea.

## Project

- 2026-12-26: configs becomes a guided setup tool for new machines. It has
  a light touch, and Mark keeps final control. Goals and rules are in
  [overview.md](overview.md) (Mark).

## Installer

- 2026-12-26: The skills module links each skill into each `SKILL_DIRS`
  folder. Skills use only the portable Agent Skills format (Mark).

## Planning

- 2026-12-26: `planning/` follows the planning-workflow skill (Mark).

## Not planned

Do not propose these again unless the reason no longer applies.

| Idea | Reason | Date |
|---|---|---|
| True color in the tmux module | It broke font rendering in the iPad SSH client. Keep `screen-256color`. | 2026-12-26 |
| Start tmux on SSH login | The iPad SSH client config already does this. | 2026-12-26 |
| A separate `--status` flag (0001) | Merged into [0004](proposals/0004-guided-setup.md) as `setup.sh doctor`. | 2026-12-26 |
