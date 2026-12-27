# 0003: Packages, prerequisites, and the zsh stack

Status: proposed (2026-12-26). Read when: you change the package lists, the `packages` step or the prerequisite check of the setup, the zsh prompt, or set up a new Mac or Fedora machine.
Context: the guided setup in the repo [README.md](../../README.md) and [decisions.md](../decisions.md#setup).
Research: [2026-12-26-provisioning.md](../research/2026-12-26-provisioning.md): the bootstrap, the zsh stack, and other provisioning tools. [2026-12-26-prompt.md](../research/2026-12-26-prompt.md): a replacement for powerlevel10k.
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

Draft.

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
- A Fedora list in the repo (Q9). The step shows `sudo dnf install` with the missing packages. It does not install (decision of 2026-12-26 in [decisions.md](../decisions.md#setup)).
- `setup.sh` gets a `packages` step, first in the step order, after the prerequisite check. It has the same four functions as the other steps (`check_`, `plan_`, `details_`, `apply_`; see AGENTS.md).
- Check: `brew bundle check` finds no missing package, or `rpm -q` finds each Fedora package. Doctor shows the same list.
- After Mark says yes, the step runs `brew bundle install`. Installs are slow, need a network, and can ask for a password, so the step shows the full list first.
- The `configs` step does not install packages.

### The zsh stack without oh-my-zsh

The zsh module replaces oh-my-zsh and powerlevel10k (Q8).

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
| Theme | powerlevel10k | oh-my-posh, with the config from the [prompt study](../research/2026-12-26-prompt.md) |

- A new file, `zsh/options.zsh`, holds the settings above. `init.zsh` sources it before `plugins.zsh`.
- The prompt: if `oh-my-posh` is installed and `~/.zshrc` did not load another theme, the zsh module runs `oh-my-posh init zsh` with the repo config. A `precmd` hook exports `MBC_JOBS` when jobs exist.
- A setting in `install.conf` may also turn the prompt off. See the [prompt study](../research/2026-12-26-prompt.md#open-questions-for-mark), Q3.
- Only one machine's history was measured. Check the git aliases on the other machines before Mark removes oh-my-zsh.

### A clean machine

| Item | macOS | Fedora |
|---|---|---|
| Manual, before setup | Command Line Tools, Homebrew, clone the repo | oh-my-posh (official script), clone the repo |
| Packages: shell | zsh-autosuggestions, zsh-syntax-highlighting, oh-my-posh | zsh, zsh-autosuggestions, zsh-syntax-highlighting |
| Packages: tools | tmux, vim, gh | git, gh, tmux, vim-enhanced |
| Packages: optional | zsh (newer, see Q7), fortune, `font-inconsolata-nerd-font` (cask) | fortune-mod |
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
| Shared: the configs use them | tmux, vim, zsh, zsh-autosuggestions, zsh-syntax-highlighting, gh, firefox, claude-code | The zsh and tmux modules, the Firefox override in `zsh/os/darwin.zsh`, the skills module |
| Shared: probably | node | A general development tool |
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

1. [ ] Prerequisite check in `setup.sh` and doctor. Files: `setup.sh`. Done when: doctor lists each missing prerequisite with its link, and the steps that need it skip. Tests: fakes on `PATH` in `tests/setup_test.sh`.
2. [ ] Run `brew bundle dump` on each Mac. Build the Brewfile from the shared groups. Write the Fedora list. Review both lists with Mark. Files: `Brewfile`, the Fedora list (Q9). Documents: README.md (Layout table).
3. [ ] Add the `packages` step to `setup.sh`, first in `STEPS`. Files: `setup.sh`. Done when: doctor lists a missing package, setup runs `brew bundle install` only after a yes, and on Fedora shows the `dnf` command.
4. [ ] Tests: a fake `brew` and a fake `rpm` on `PATH`. Command: `tests/setup_test.sh`.
5. [ ] `zsh/options.zsh` with the settings in the table above. Files: `zsh/options.zsh`, `zsh/init.zsh`. Tests: `tests/configs_test.sh` checks the options and the key bindings in `zsh -i`.
6. [ ] The prompt in the zsh module (after Q8). Files: `zsh/init.zsh`, the oh-my-posh config, `lib/configs.sh` (copy and validate the config). Tests: render with a fake `oh-my-posh`, and skip when another theme is loaded. CI installs oh-my-posh.
7. [ ] Documents: README.md (the New machine table, the prerequisites, the Fedora list, the removal of oh-my-zsh), install.conf.example (the group setting, if Q4 is B), AGENTS.md (the prerequisite table).

## Open questions

- Q1: Which packages are shared, and which are for one machine? Recommendation: the two "Shared" groups in the table above. Put the other groups in `~/.Brewfile.local` on the machines that need them. Check the other Macs first (Plan step 2).
- Q2: On macOS, should the Brewfile check replace the zsh plugin check of the `configs` step? Options: A, keep both, so macOS shows the plugins in two lists; B, skip the plugin check when the Brewfile check runs. Recommendation: A. The plugin check also works on Linux, and two lists cost little.
- Q3: Should the `update` function in `zsh/os/darwin.zsh` also run `brew bundle install`? Options: A, yes, so new Brewfile entries install on the next update; B, no, `update` only upgrades, and the setup installs. Recommendation: B. It keeps each install behind a question from the setup.
- Q4: How does a machine skip a shared package? Options: A, the Homebrew skip variables (`HOMEBREW_BUNDLE_BREW_SKIP`, `HOMEBREW_BUNDLE_CASK_SKIP`) in `~/.zshrc.local`; B, the setup asks which Brewfile groups to use and saves them in `install.conf`. The Brewfile reads them from an environment variable. Recommendation: B, because Mark chooses groups once, and the choice is saved. Not tested: if `brew bundle check` reads the skip variables of A.
- Q5: How does setup get Homebrew on a new Mac? Options: A, the `packages` step downloads the Homebrew `.pkg`, checks its signature, asks, and runs `sudo installer`; B, Homebrew and the Command Line Tools are prerequisites: Mark installs them from the official pages, and setup only checks. Recommendation: B. It removes the download, the signature check, and a `sudo` step from setup, for a step that runs once on each Mac.
- Q6: How does Homebrew get on `PATH`? Options: A, the zsh module runs the equivalent of `brew shellenv` from the known prefixes, with no process (set `HOMEBREW_PREFIX`, add `bin` and `sbin` to `path`); B, setup adds `eval "$(brew shellenv)"` to `~/.zprofile`. In both, setup adds the prefix to its own `PATH` after the `packages` step. Recommendation: A, because it keeps one marked block and starts no process.
- Q7: Which zsh is the login shell? Options: A, always `/bin/zsh`; B, always the Homebrew zsh; C, a setting `LOGIN_SHELL`, default `/bin/zsh`. Recommendation: C. The Homebrew zsh is newer (5.9.3 against 5.9), but a broken upgrade would stop SSH logins on the headless Mac. See research section 2. Today the `shell` step takes the first zsh on `PATH`, which is the Homebrew zsh on this Mac. Fix this in each case.
- Q8: What replaces oh-my-zsh and powerlevel10k? Options: A, remove both: `zsh/options.zsh` (see the design) and oh-my-posh, from the Brewfile on macOS and the official script on Fedora; B, as A with starship in place of oh-my-posh; C, keep oh-my-zsh as a git clone at a reviewed tag, and powerlevel10k. Recommendation: A. See the [prompt study](../research/2026-12-26-prompt.md), Q1 and Q2.
- Q9: Where is the Fedora list? Options: A, `packages/fedora.txt`, one package on each line; B, a list in `setup.sh`. Recommendation: A, so that Mark can read and change it without the code, and a test can check it.

## Decisions

- 2026-12-26: Setup does not download and run scripts. Mark may run official install scripts by hand before setup. (Mark)
- 2026-12-26: Setup checks the manual prerequisites, and links to the official install page of each missing one. (Mark)
- 2026-12-26: The `packages` step moves here from 0004 phase 3. (Mark)
- 2026-12-26: Proposed.
