# 0003: Install packages from a Brewfile

Status: proposed (2026-12-26). Read when: you change the package list, the `packages` step of the setup, or set up a new Mac.
Context: the guided setup in the repo [README.md](../../README.md) and [decisions.md](../decisions.md#setup).
History: [0004](../archive/proposals/0004-guided-setup.md).

## Problem

On a new Mac, the tools that the configs expect must be installed by hand: tmux, the zsh plugins, Ghostty, Zed, and others. Nothing records the full list. The configs install reports only the missing zsh plugins.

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
- A per-machine file, `~/.Brewfile.local`, for extra packages. The check uses both files.
- `setup.sh` gets a `packages` step, first in the step order. It has the same four functions as the other steps (`check_`, `plan_`, `details_`, `apply_`; see AGENTS.md).
- Check: a package manager exists, and `brew bundle check` finds no missing package. Doctor shows the same list.
- After Mark says yes, the step runs `brew bundle install`. Installs are slow, need a network, and can ask for a password, so the step shows the full list first.
- The `configs` step does not install packages.
- On Linux, the step shows the install command only. It does not install (decision of 2026-12-26 in [decisions.md](../decisions.md#setup)).

### Packages on the headless Mac

Measured on 2026-12-26 with `brew leaves --installed-on-request` and `brew list --cask`. This is one machine only. The other Macs are not measured.

| Group | Packages | Reason |
|---|---|---|
| Shared: the configs use them | tmux, vim, zsh, zsh-autosuggestions, zsh-syntax-highlighting, gh, firefox, claude-code | The zsh and tmux modules, the Firefox override in `zsh/os/darwin.zsh`, the skills module |
| Shared: probably | node | A general development tool |
| This machine only | sunshine, betterdisplay, llama.cpp, llama-swap, hf, espeak-ng, ffmpeg, gallery-dl | Streaming to a headless Mac and local models |
| Android work | android-commandlinetools, temurin@17, cmake, pkgconf, librsvg | `zsh/exports.zsh` uses android-commandlinetools |
| Not on this Mac | ghostty, zed, visual-studio-code | The repo has configs for them |

- `uv` is on this Mac from its own installer, not from Homebrew. A Brewfile cannot record it.
- sunshine and llama-swap need the taps `lizardbyte/homebrew` and `mostlygeek/llama-swap`.

## Alternatives

- Install the packages from the `configs` step. This makes a dry run slow and can change many apps with no question.
- A plain list of package names in the README. There is no check, so it gets out of date.

## Plan

1. [ ] Run `brew bundle dump` on each Mac. Build the Brewfile from the shared groups. Review the list with Mark. Files: `Brewfile`. Documents: README.md (Layout table).
2. [ ] Add the `packages` step to `setup.sh`, first in `STEPS`. Files: `setup.sh`. Done when: doctor lists a missing package, and setup runs `brew bundle install` only after a yes.
3. [ ] Tests: a fake `brew` on `PATH`. Command: `tests/setup_test.sh`.
4. [ ] Documents: README.md (the New machine table), install.conf.example (the group setting, if Q4 is A).

## Open questions

- Q1: Which packages are shared, and which are for one machine? Recommendation: the two "Shared" groups in the table above. Put the other groups in `~/.Brewfile.local` on the machines that need them. Check the other Macs first (Plan step 1).
- Q2: On macOS, should the Brewfile check replace the zsh plugin check of the `configs` step? Options: A, keep both, so macOS shows the plugins in two lists; B, skip the plugin check when the Brewfile check runs. Recommendation: A. The plugin check also works on Linux, and two lists cost little.
- Q3: Should the `update` function in `zsh/os/darwin.zsh` also run `brew bundle install`? Options: A, yes, so new Brewfile entries install on the next update; B, no, `update` only upgrades, and the setup installs. Recommendation: B. It keeps each install behind a question from the setup.
- Q4: How does a machine skip a shared package? Options: A, the Homebrew skip variables (`HOMEBREW_BUNDLE_BREW_SKIP`, `HOMEBREW_BUNDLE_CASK_SKIP`) in `~/.zshrc.local`; B, the setup asks which Brewfile groups to use and saves them in `install.conf`. The Brewfile reads them from an environment variable. Recommendation: B, because Mark chooses groups once, and the choice is saved. Not tested: if `brew bundle check` reads the skip variables of A.

## Decisions

- 2026-12-26: The `packages` step moves here from 0004 phase 3. (Mark)
- 2026-12-26: Proposed.
