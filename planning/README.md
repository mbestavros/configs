# Planning

Planned features and designs for configs, written for agents. The shared
rules are in the planning-workflow skill
(`skills/planning-workflow/SKILL.md` in this repo). This file lists the
documents and the local rules.

Start with [backlog.md](backlog.md). The repo [README.md](../README.md)
and [AGENTS.md](../AGENTS.md) describe the layout and the installer.

## Core

| Document | Read when |
|---|---|
| [overview.md](overview.md) | Planning a feature; deciding if an idea fits the project |
| [backlog.md](backlog.md) | Choosing or finishing work, or Mark asks what waits for him |
| [decisions.md](decisions.md) | Changing a rule of the installer; proposing an idea (check Not planned) |
| [research/2026-12-26-provisioning.md](research/2026-12-26-provisioning.md) | Installing software in setup; the zsh stack; other provisioning tools |
| [research/2026-12-26-prompt.md](research/2026-12-26-prompt.md) | Changing the zsh prompt or `tools/prompt.sh`; Mark's oh-my-posh prompt; starship as the fallback |
| [research/2027-01-01-fedora-audit.md](research/2027-01-01-fedora-audit.md) | A Fedora machine: what applies, and the findings F1 to F15 with where each is tracked |
| archive/ | Only for the history or the reason of a decision |

## Proposals

Open proposals only.

| ID | Title | Status |
|---|---|---|
| [0007](proposals/0007-app-configs.md) | Two classes of app config: layered Ghostty, and seeded Zed and VS Code | accepted |
| [0008](proposals/0008-remember-modules.md) | Remember the module choices: a guided module question and an update command | accepted |
| [0009](proposals/0009-module-table.md) | Describe each module in one table, with three mechanisms | in-progress |

## Reviews

Open reviews only. Finding prefixes used so far: P, C.

None open.

## Local rules

- Each Plan step lists the documents it changes: README.md,
  install.conf.example, AGENTS.md.
