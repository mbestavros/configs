# Overview

Status: current. Read when: you plan a feature, or you decide if an idea fits the project.

## Purpose

configs holds Mark's settings for his everyday tools. The goal is one setup path for a new machine:

1. Clone the repo once.
2. Run the setup script.
3. The script guides Mark through the setup of each core tool.
4. At the end, the machine is comfortable and works for daily use.

Built now: `./setup.sh` checks the prerequisites, then guides Mark through the steps `packages`, `shell`, `configs`, `git`, `ssh`, and `github`. `./setup.sh doctor` checks them (see the repo [README.md](../README.md)).
History: [0004](archive/proposals/0004-guided-setup.md), [0003](archive/proposals/0003-brewfile.md).

## Goals

- One entry point on a new machine: clone the repo, then run one script.
- Guide Mark through each core tool: packages, shell, configs, git, SSH, GitHub.
- At the end, show what changed, what was skipped, and the manual steps that remain.
- Tell Mark at any time if the machine matches the repo.
- Run again safely. A second run changes only what differs.

## Mark keeps control

The setup has a light touch. Each design must follow these rules:

- Show each change before it happens. Ask before each step. Mark can skip each step.
- Show each command before it runs. Ask again before a `sudo` command.
- Do not replace Mark's own files. Add marked blocks, and copy an app config only if none exists.
- Keep a backup before each change to a file.
- Remember the answers, so that the next run asks fewer questions.
- Change the system only when Mark runs a script. Shell startup reads state only.

## What goes where

The repo splits its parts on three axes. `install.conf` in `MBC_DIR` keeps
the choices of each machine.

| Axis | Default | Opt-in | Setting |
|---|---|---|---|
| Packages (macOS) | `core` group: zsh, the zsh plugins, oh-my-posh, tmux, vim, gh | `desktop` group: Ghostty, a Nerd Font | `BREW_GROUPS` |
| Packages (Fedora) | `packages/fedora.txt` | None | None |
| Config modules | `zsh git vim tmux` | `ssh ssh-agent ghostty zed vscode skills` | `MODULES`. The `configs` step asks once and saves the answer. It asks again when the repo adds a module. `./setup.sh update` applies the saved choices after a pull. |
| Setup steps | All six | Mark can skip each step | `SKIP_STEPS` |

Settings for one machine go outside the repo:

| Settings | Place |
|---|---|
| Modules, groups, paths, switches | `install.conf`, or a file for `--config` |
| More packages | `~/.Brewfile.local` (macOS only) |
| zsh | `~/.zshrc.local`. It loads after the repo files and before the prompt. |
| git, tmux, vim | Lines in the dotfile after the block. The block is at the top, so these lines win. |
| ssh | `SSH_KEY`. ssh uses the first value that it finds, so the block at the top wins over later lines. |
| Ghostty | `~/.config/ghostty/config.local`. Ghostty loads it after the block, so it wins. Setup never writes to it. |
| Zed, VS Code | The copied file. Setup copies it only if none exists. After that, the machine owns it (0007 phase 2 changes this). |
| macOS or Linux | `zsh/os/darwin.zsh` and `zsh/os/linux.zsh`. The zsh module selects the file. |

Rules for a new part:

- A default part must be safe on each machine. It checks for its tool and
  does nothing when the tool is missing. It does not depend on a key, an
  account, a display, or a client device.
- A part that depends on one of these is opt-in: a module, a package group,
  or a setting with a safe default.
- A personal habit, such as an alias, can be a default part when it acts
  only when Mark uses it.
- A setting for one machine goes in a place from the table above, not in
  the repo.

## Non-goals

- Manage the full state of a system, as nix-darwin or Ansible do.
- Install or update software without a confirmation.
- Keep secrets or private keys in the repo.
- Upload data, such as an SSH public key, to a service. The script shows the data and Mark adds it.

## Constraints

- The scripts must run on a new machine before any package is installed. On macOS, that means `/bin/bash` 3.2 (see the code rules in [AGENTS.md](../AGENTS.md)) and only the tools that come with the system and git.
- Systems: macOS with Homebrew, and Linux with dnf, apt, or pacman.
- Shell startup must not use the network or add a delay that Mark can feel.
- Tests use a temporary `HOME` and do not change the real dotfiles.
