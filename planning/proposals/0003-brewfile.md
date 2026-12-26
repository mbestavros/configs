# 0003: Install packages from a Brewfile

Status: proposed (2026-12-26). Read when: you add a package check to the installer, or set up a new Mac.

## Problem

On a new Mac, the tools that the configs expect must be installed by hand: tmux, the zsh plugins, Ghostty, Zed, and others. Nothing records the full list. `install.sh` reports only the missing zsh plugins.

## Goals

- Keep the list of Homebrew formulae and casks in the repo.
- Show which packages are missing, and the command to install them.
- Let each machine add or skip packages without a change to the repo.

## Non-goals

- Packages on Linux. The `zsh/os/linux.zsh` update alias and the README table cover Linux for now.
- Remove packages that are not in the list (`brew bundle cleanup`).

## Design

Draft:

- A `Brewfile` at the repo root, grouped by purpose: shell, editors, terminal, apps.
- A per-machine file, `~/.Brewfile.local`, for extra packages. The installer checks both files.
- An opt-in `brew` module. When it is active and `brew` exists, the installer runs `brew bundle check --file=...` and lists missing packages.
- The installer does not install packages. It prints the command, as it does for the zsh plugins. Installs are slow, need a network, and can ask for a password.

## Alternatives

- Run `brew bundle install` from the installer. This is faster for a new Mac, but it makes a dry run slow and can change many apps.
- A plain list of package names in the README. There is no check, so it gets out of date.

## Plan

1. [ ] Build the Brewfile from the packages on the main Mac. Review the list with Mark.
2. [ ] Add the `brew` module and the check.
3. [ ] Tests: use a fake `brew` on PATH.
4. [ ] Docs: README.md, install.conf.example.

## Open questions

- Q1: Which installed packages belong in the shared list, and which are only for one machine?
- Q2: Should the zsh plugin check move into the Brewfile check on macOS?
- Q3: Should the module also add an `update` step that runs `brew bundle`?

## Decisions

- 2026-12-26: Proposed.
