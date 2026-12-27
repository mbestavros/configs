# 0003: Packages, prerequisites, and the zsh stack

Status: in-progress (2026-12-27). Read when: you change the package lists, the `packages` step or the prerequisite check of the setup, the zsh prompt, or set up a new Mac or Fedora machine.
Context: the guided setup in the repo [README.md](../../README.md) and [decisions.md](../decisions.md#setup).
Research: [2026-12-26-provisioning.md](../research/2026-12-26-provisioning.md): the bootstrap, the zsh stack, and other provisioning tools. [2026-12-26-prompt.md](../research/2026-12-26-prompt.md): a replacement for powerlevel10k, and Mark's prompt (section 8).
History: [0004](../archive/proposals/0004-guided-setup.md).

## Problem

On a new Mac, the tools that the configs expect must be installed by hand: tmux, the zsh plugins, Ghostty, Zed, and others. Nothing records the full list. The configs install reports only the missing zsh plugins.

Before any package installs, a new Mac also needs the Command Line Tools (for git) and Homebrew. No step or document covers them. Nothing in the repo puts Homebrew on `PATH`.

On this Mac, oh-my-zsh and powerlevel10k are git clones outside the repo and outside Homebrew. powerlevel10k has limited support. Neither has a current package on Fedora. See the [research](../research/2026-12-26-provisioning.md).

## Goals

- Keep the list of Homebrew formulae and casks, and the list of Fedora packages, in the repo.
- Show which packages are missing, and the command to install them.
- Let each machine add or skip packages without a change to the repo.
- Show which manual prerequisites are missing, with a link to the official install page of each.
- Get a new Mac or Fedora machine to the same shell: the same prompt, plugins, and settings.
- Setup installs only from package managers with lists in the repo.

## Non-goals

- Install packages on Linux. On Linux, the step shows the `dnf` command only.
- Remove packages that are not in the list (`brew bundle cleanup`).
- Setup downloads or runs an install script. Mark runs official scripts by hand, before setup. (Mark)
- Replace `setup.sh` with chezmoi, nix-darwin, or Ansible. See the research, section 5.

## Design

### Prerequisites

Some tools come only from an official installer or script. Mark installs them by hand before setup. Setup checks for them and links to the install page. It never runs the installer.

| Tool | Systems | Needed for | Kind | Install page |
|---|---|---|---|---|
| Command Line Tools | macOS | git, Homebrew | Required | `xcode-select --install` ([Apple](https://developer.apple.com/xcode/resources/)) |
| Homebrew | macOS | `packages` step | Required | [brew.sh](https://brew.sh) (`.pkg` on Apple silicon, script on Intel) |
| oh-my-posh | Linux | Prompt | Optional | [ohmyposh.dev Linux install](https://ohmyposh.dev/docs/installation/linux) |

- Setup and doctor run the check first, before all steps. Output: one row for each missing tool, with the page link, and the steps that will skip because of it.
- A missing required tool stops the steps that need it. A missing optional tool is a warning. Doctor does not fail on it.
- The check looks on `PATH` and in the known install folders (`/opt/homebrew`, `/usr/local`, `~/.local/bin`, `~/bin`), because a tool that was just installed may not be on `PATH` in the current shell.
- The repo keeps the page links only. It does not keep the script URLs or the commands.
- The table is a `case` function or a plain list in `setup.sh`, because bash 3.2 has no associative arrays.
- A tool that a package manager can install on a system is in the package list of that system, not in this table. Example: oh-my-posh is in the Brewfile on macOS.

### Packages

- A `Brewfile` at the repo root, grouped by purpose: shell, editors, terminal, apps.
- A per-machine file, `~/.Brewfile.local`, for extra packages. The check uses both files.
- Groups: setup asks which Brewfile groups to use and saves them in `install.conf` as `BREW_GROUPS`. The Brewfile reads them from `HOMEBREW_MBC_GROUPS`, because Homebrew passes only `HOMEBREW_*` variables to a Brewfile (**Measured**, 2026-12-27). Groups: `core` (always) and `desktop` (Ghostty and a Nerd Font) (Q4).
- A Fedora list in `packages/fedora.txt`, one package on each line (Q9). The step shows `sudo dnf install` with the missing packages. It does not install (decision of 2026-12-26 in [decisions.md](../decisions.md#setup)).
- `setup.sh` gets a `packages` step, first in the step order, after the prerequisite check. It has the same four functions as the other steps (`check_`, `plan_`, `details_`, `apply_`; see AGENTS.md).
- Check: `brew bundle check` finds no missing package, or `rpm -q` finds each Fedora package. Doctor shows the same list.
- After Mark says yes, the step runs `brew bundle install`. Installs are slow, need a network, and can ask for a password, so the step shows the full list first.
- The `configs` step does not install packages. It keeps its zsh plugin check, so on macOS a missing plugin shows in two lists (Q2).
- The `update` function in `zsh/os/darwin.zsh` only upgrades. It does not run `brew bundle install` (Q3).
- The zsh module puts Homebrew on `PATH`: it sets `HOMEBREW_PREFIX` from the known prefixes and adds `bin` and `sbin`, with no process. Setup adds the prefix to its own `PATH` after the `packages` step (Q6).
- The `shell` step uses a new setting, `LOGIN_SHELL`, default `/bin/zsh`. Today it takes the first zsh on `PATH`, which is the Homebrew zsh on this Mac (Q7).

### The zsh stack without oh-my-zsh

The zsh module replaces oh-my-zsh and powerlevel10k with `zsh/options.zsh` and oh-my-posh (Q8).

What oh-my-zsh gives on this Mac, measured on 2026-12-26 with a diff of the shell state (`setopt`, `bindkey`, `zstyle -L`, `alias`) with and without oh-my-zsh:

| Area | oh-my-zsh gives | Keep in the zsh module |
|---|---|---|
| History | `HISTSIZE=50000`, `SAVEHIST=10000`, `extended_history`, `share_history`, `hist_ignore_dups`, `hist_ignore_space`, `hist_expire_dups_first`, `hist_verify` | Yes |
| Completion | `compinit`, menu select, case-insensitive matching, `complete_in_word`, `always_to_end`, completion cache, colored lists | Yes. Cache in `~/.cache/zsh`. |
| Keys | Up and Down search by prefix, Ctrl+Left and Ctrl+Right by word, Shift+Tab back in the menu, Ctrl+X Ctrl+E to edit in `$EDITOR`, space expands `!` history | Yes |
| Directories | `auto_cd`, `auto_pushd`, `pushd_ignore_dups`, `pushd_minus`, aliases `...`, `-`, `1` to `9` | Yes, but not the aliases |
| Other options | `interactive_comments`, `long_list_jobs`, no flow control (Ctrl+S) | Yes |
| Colors | `ls -G` (macOS), `grep --color=auto` | Yes. `ls --color=auto` on Linux. |
| `git` plugin | 195 git aliases (`gst`, `gco`, ...) | No. None was used in the 1,549 lines of `~/.zsh_history` on this Mac. `ls` (43) and `grep` (20) were the only oh-my-zsh aliases used. |
| Theme | powerlevel10k | oh-my-posh, with [Mark's prompt](../research/2026-12-27-prompt-omp.json) |

- A new file, `zsh/options.zsh`, holds the settings above. `init.zsh` sources it before `plugins.zsh`.
- The prompt: a new setting, `PROMPT_THEME`, default `oh-my-posh`. `PROMPT_THEME=none` turns it off. If the setting is on, `oh-my-posh` is installed, and `~/.zshrc` did not load another theme, the zsh module runs `oh-my-posh init zsh` with the repo config. A `precmd` hook exports `MBC_JOBS` when jobs exist.
- Only one machine's history was measured. Before Mark removes oh-my-zsh from a machine, check its history for the git aliases (Q8).

### A clean machine

| Item | macOS | Fedora |
|---|---|---|
| Manual, before setup | Command Line Tools, Homebrew, clone the repo (Q5) | oh-my-posh (official script), clone the repo |
| Packages: shell | zsh, zsh-autosuggestions, zsh-syntax-highlighting, oh-my-posh | zsh, zsh-autosuggestions, zsh-syntax-highlighting |
| Packages: tools | tmux, vim, gh | git, gh, tmux, vim-enhanced |
| Packages: optional | The `desktop` group: the casks `ghostty` and `font-inconsolata-nerd-font` | None |
| Font | On a Mac with a display: the Nerd Font cask | On a machine with a display: `oh-my-posh font install` or the Nerd Fonts site |
| From the repo | zsh module (`options.zsh`, prompt, plugins), git, vim, tmux, ssh configs | Same |
| Not needed | oh-my-zsh, powerlevel10k, any git clone of a plugin | Same |

- Fedora 44 versions (mdapi, **Source**, 2026-12-26): zsh 5.9, git 2.98.0, gh 2.97.0, tmux 3.8, vim-enhanced 9.2, zsh-autosuggestions 0.7.1, zsh-syntax-highlighting 0.8.0, fortune-mod 3.26.0.
- The terminal draws the glyphs. Over SSH, the font is needed on the client (the iPad, or the Mac that runs Ghostty), not on the headless Mac. Ghostty has Nerd Font symbols built in. **Not tested.**
- The `shell` step needs `chsh`. On Fedora 44, the package that has `chsh` is not checked.

### Packages on the headless Mac

Measured on 2026-12-26 with `brew leaves --installed-on-request` and `brew list --cask`. This is one machine only. The other Macs are not measured.

| Group | Packages | Reason |
|---|---|---|
| Shared: the configs use them | tmux, vim, zsh, zsh-autosuggestions, zsh-syntax-highlighting, gh, oh-my-posh | The zsh and tmux modules, the prompt |
| Shared: development | node | A general development tool |
| Not shared | firefox, claude-code | Not part of the core development setup (Mark, Q1). Put them in `~/.Brewfile.local`. The Firefox override in `zsh/os/darwin.zsh` and the skills module work without them. |
| This machine only | sunshine, betterdisplay, llama.cpp, llama-swap, hf, espeak-ng, ffmpeg, gallery-dl | Streaming to a headless Mac and local models |
| Android work | android-commandlinetools, temurin@17, cmake, pkgconf, librsvg | `zsh/exports.zsh` uses android-commandlinetools |
| Not on this Mac | ghostty, zed, visual-studio-code | The repo has configs for them |

- `uv` is on this Mac from its own installer, not from Homebrew. A Brewfile cannot record it.
- sunshine and llama-swap need the taps `lizardbyte/homebrew` and `mostlygeek/llama-swap`.
- No Nerd Font is installed on this Mac. It has no display.

## Alternatives

- Install the packages from the `configs` step. This makes a dry run slow and can change many apps with no question.
- A plain list of package names in the README. There is no check, so it gets out of date.
- Setup downloads and checks the Homebrew `.pkg` (Q5 option A). It needs a signature check, `sudo installer`, and tests for both. A link does the same job for a step that runs once on each Mac.

## Plan

1. [x] Prerequisite check in `setup.sh` and doctor. Files: `setup.sh`. Done when: doctor lists each missing prerequisite with its link, and the steps that need it skip. Tests: fakes on `PATH` in `tests/setup_test.sh`.
2. [x] Build the Brewfile and the Fedora list from the dump of this Mac, Mark's only development Mac. Only the packages for a comfortable terminal (Mark). Files: `Brewfile`, `packages/fedora.txt`. Documents: README.md (Layout table).
3. [x] Add the `packages` step to `setup.sh`, first in `STEPS`, with the `BREW_GROUPS` setting. Files: `setup.sh`, `lib/configs.sh` (the setting). Done when: doctor lists a missing package, setup runs `brew bundle install` only after a yes, and on Fedora shows the `dnf` command.
4. [x] Tests: a fake `brew` and a fake `rpm` on `PATH`. Command: `tests/setup_test.sh`.
5. [x] `zsh/options.zsh` with the settings in the table above, and Homebrew on `PATH` (Q6). Files: `zsh/options.zsh`, `zsh/init.zsh`, `zsh/os/darwin.zsh`. Tests: `tests/configs_test.sh` checks the options, the key bindings, and `PATH` in `zsh -i`.
6. [x] The prompt in the zsh module, with the `PROMPT_THEME` setting. Copy [Mark's prompt](../research/2026-12-27-prompt-omp.json) into the repo. Files: `zsh/init.zsh`, the oh-my-posh config, `lib/configs.sh` (the setting; copy and validate the config). Tests: render with a fake `oh-my-posh`, and skip when another theme is loaded. CI installs oh-my-posh.
7. [x] The `LOGIN_SHELL` setting in the `shell` step. Files: `setup.sh`, `lib/configs.sh`. Tests: with a fake `chsh`, the step uses `/bin/zsh` when a Homebrew zsh is first on `PATH`.
8. [ ] Documents: README.md (the New machine table, the prerequisites, the Fedora list, the removal of oh-my-zsh), install.conf.example (`BREW_GROUPS`, `PROMPT_THEME`, `LOGIN_SHELL`), AGENTS.md (the prerequisite table).

## Decisions

- 2026-12-27: Accepted. (Mark)
- 2026-12-27: Q1. The shared Brewfile has tmux, vim, zsh, zsh-autosuggestions, zsh-syntax-highlighting, gh, oh-my-posh, and node. Firefox and Claude Code are not shared, because they are not part of the core development setup. Plan step 2 checks the other Macs before the list is final. (Mark)
- 2026-12-27: Q1, changed. This Mac is Mark's only development Mac, so its dump is enough. The Brewfile has only the packages for a comfortable terminal: node is not in it. The Homebrew zsh is in `core`. Ghostty and the Nerd Font are in the `desktop` group. (Mark)
- 2026-12-27: Q2. Keep the zsh plugin check of the `configs` step next to the Brewfile check. (Mark)
- 2026-12-27: Q3. `update` only upgrades. It does not run `brew bundle install`. (Mark)
- 2026-12-27: Q4. Setup asks which Brewfile groups to use and saves them in `install.conf`. (Mark)
- 2026-12-27: Q5. The Command Line Tools and Homebrew are prerequisites. Mark installs them from the official pages. Setup only checks. (Mark)
- 2026-12-27: Q6. The zsh module puts Homebrew on `PATH` from the known prefixes, with no process. (Mark)
- 2026-12-27: Q7. A `LOGIN_SHELL` setting, default `/bin/zsh`. (Mark)
- 2026-12-27: Q8. Remove oh-my-zsh and powerlevel10k. Use `zsh/options.zsh` and oh-my-posh with [Mark's prompt](../research/2026-12-27-prompt-omp.json). Check the git aliases in the history of each machine before the removal. (Mark)
- 2026-12-27: Q9. The Fedora list is `packages/fedora.txt`. (Mark)
- 2026-12-27: Prompt study Q2. On Fedora, Mark installs oh-my-posh with the official script, before setup. (Mark)
- 2026-12-27: Prompt study Q3. A `PROMPT_THEME` setting, default on. (Mark)
- 2026-12-26: Setup does not download and run scripts. Mark may run official install scripts by hand before setup. (Mark)
- 2026-12-26: Setup checks the manual prerequisites, and links to the official install page of each missing one. (Mark)
- 2026-12-26: The `packages` step moves here from 0004 phase 3. (Mark)
- 2026-12-26: Proposed.
