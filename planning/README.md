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
| [research/2026-12-26-prompt.md](research/2026-12-26-prompt.md) | Changing the zsh prompt or `tools/prompt.py`; Mark's oh-my-posh prompt; starship as the fallback |
| [reviews/2026-12-27-prompt.md](reviews/2026-12-27-prompt.md) | Fixing a prompt finding (P4 to P6 are open), or changing `tools/prompt.py` or `zsh/prompt.zsh` |
| archive/ | Only for the history or the reason of a decision |

## Proposals

Open proposals only.

| ID | Title | Status |
|---|---|---|
| [0006](proposals/0006-prompt-extras.md) | Add hand-written oh-my-posh settings to the built prompt | proposed |

## Reviews

Open reviews only. Finding prefixes used so far: P.

| Review | Topic |
|---|---|
| [reviews/2026-12-27-prompt.md](reviews/2026-12-27-prompt.md) | The oh-my-posh prompt and `tools/prompt.py`: use of oh-my-posh, bugs, complexity |

## Local rules

- Each Plan step lists the documents it changes: README.md,
  install.conf.example, AGENTS.md.
