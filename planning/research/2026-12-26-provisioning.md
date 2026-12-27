# Provisioning a new machine: tools, bootstrap, and the zsh stack

Status: current. Read when: you change the `packages` step or the prerequisite check, you change how setup installs software, or you consider a replacement for `setup.sh`.
History: [0003](../archive/proposals/0003-brewfile.md).

Labels: **Measured** = read on this Mac on 2026-12-26 with the command shown. **Source** = a web page, read on 2026-12-26. **Not tested** = a claim that nobody checked here.

## Question

1. Does the setup work on this Mac after Mark ran it?
2. Should the `shell` step use the Homebrew zsh or `/bin/zsh`?
3. How do the zsh plugins and the prompt get installed?
4. How does setup install software without a script that it did not check?
5. Does a provisioning tool already do what `setup.sh` does? Is it better to build on that tool?

## 1. Setup on this Mac

Mark ran `./setup.sh` on this Mac on 2026-12-26.

| Check | Command | Result |
|---|---|---|
| Each step | `./setup.sh doctor` | Exit 0. Each of the 5 steps is done. Installed from `91ac839`. All files are up to date. Each dotfile block has no change. **Measured.** |
| Changes of the run | `diff` of each file in `~/.config/mbconfigs/backups/20261226-203624/` with the current file | Only the block header changed, from `install.sh` to `setup.sh`, in `~/.zshrc`, `~/.gitconfig`, `~/.vimrc`, `~/.tmux.conf`, `~/.ssh/config`. **Measured.** |
| zsh | `zsh -ic ...` | No error output. zsh-autosuggestions and zsh-syntax-highlighting load. `SSH_AUTH_SOCK` is `~/.ssh/agent.sock`. **Measured.** |
| git | `git config --global --includes url.git@github.com:.pushinsteadof` | `https://github.com/`. **Measured.** |
| ssh | `ssh -G github.com` | `identityfile ~/.ssh/id_ed25519`, `addkeystoagent true`. **Measured.** |
| vim, tmux | Load each config (tmux on a temp socket) | vim loads the repo vimrc. tmux `mouse` is `on`. **Measured.** |
| `SKIP_STEPS` | `install.conf` | Empty. **Measured.** |

Finding: the greeting check compares commits only. The clone is at `2c7fe39` and the install is from `91ac839`. The commits between them change only `planning/`, but the greeting would say that the clone has changes that are not installed. On this Mac `GREETING=0`, so the line does not show. See backlog B1.

## 2. Homebrew zsh or /bin/zsh

| Fact | Evidence |
|---|---|
| `/bin/zsh` is 5.9 on macOS 27.3.1. | `/bin/zsh --version`, `sw_vers`. **Measured.** |
| Homebrew zsh is 5.9.3. | `/opt/homebrew/bin/zsh --version`. **Measured.** |
| `command -v zsh` gives `/opt/homebrew/bin/zsh` on this Mac. The login shell is `/bin/zsh`. `/etc/shells` lists `/bin/zsh` only. | `command -v zsh`, `dscl`, `/etc/shells`. **Measured.** |
| zsh 5.9 was released on 2022-05-14. zsh 5.9.1 was released on 2026-05-31, a bug fix release. | [zsh news](https://zsh.sourceforge.io/News/). **Source.** |

So the lag is real: Apple ships a 2022 release, and Homebrew follows upstream within days. But zsh releases are rare and small, so the lag is in bug fixes, not in features that the configs use.

The login shell is also the shell of each SSH login. Mark uses a headless Mac over SSH. If the login shell is the Homebrew zsh and an upgrade breaks it, or Homebrew is removed, SSH logins fail. `/bin/zsh` is part of the system and is always there. The Homebrew zsh also needs a `sudo` edit of `/etc/shells`.

Options:

- A: Login shell `/bin/zsh` (today's behavior on this Mac). The Homebrew zsh is installed by the Brewfile, and terminal apps can start it.
- B: Login shell Homebrew zsh. Newest version. Risk of a failed SSH login on the headless Mac.
- C: A setting, `LOGIN_SHELL`, default `/bin/zsh`.

The `shell` step today uses the first zsh on `PATH`. On a Mac with Homebrew zsh, it would choose B with no question. That is a defect in each case: the step must choose on purpose.

## 3. The zsh plugins and the prompt

Each plugin is in Homebrew core:

| Formula | Version | Installed here | Evidence |
|---|---|---|---|
| `zsh-autosuggestions` | 0.7.1 | yes | `brew info --json=v2`. **Measured.** |
| `zsh-syntax-highlighting` | 0.8.0 | yes | **Measured.** |
| `powerlevel10k` | 1.21.0 | no | **Measured.** |
| `zsh-completions` | 0.36.0 | no | **Measured.** |
| `zsh-autocomplete` | 26.08.04 | no | **Measured.** |

CI already installs the first two with `brew install` (`.github/workflows/test.yml`). On Linux, Fedora, Debian, Ubuntu, and Arch package the first two (see the repo README).

What is outside Homebrew on this Mac is oh-my-zsh and the copy of powerlevel10k that it loads:

- `~/.zshrc` sets `ZSH_THEME="powerlevel10k/powerlevel10k"`, `plugins=(git)`, and sources `~/.oh-my-zsh/oh-my-zsh.sh`, then `~/.p10k.zsh`. **Measured.**
- `~/.oh-my-zsh` is a git clone, last commit 2026-12-22. It updates itself. **Measured.**
- `~/.oh-my-zsh/custom/themes/powerlevel10k` is a git clone, last commit 2026-09-06. **Measured.**
- oh-my-zsh is not a Homebrew formula. Its documented install is a downloaded script. **Not tested** here.
- powerlevel10k: the README says that the project has very limited support and that no new features are in work. The maintainer said in May 2024 that it does not need active maintenance to keep working. [README](https://github.com/romkatv/powerlevel10k/blob/master/README.md), [r/zsh thread](https://lr.eu.psf.lt/r/zsh/comments/1d0z1xq/sad_to_see_the_demise_of_powerlevel10k). **Source.**
- antidote, a zsh plugin manager, installs with `brew install antidote`, and it can load oh-my-zsh plugins through `use-omz`. [antidote](https://github.com/mattmc3/antidote), [use-omz](https://awesome.ecosyste.ms/projects/github.com%2Fgetantidote%2Fuse-omz). **Source.**

Options for oh-my-zsh:

- A: Remove oh-my-zsh. Install `powerlevel10k` from the Brewfile. The zsh module sources it from the Homebrew prefix, the same way that `zsh/plugins.zsh` finds the other plugins. Copy the git aliases that Mark uses into `zsh/aliases.zsh`. Run `compinit` in the zsh module. No script and no git clone.
- B: Keep oh-my-zsh. Setup clones it at a tag that Mark reviewed, and does not run its install script. oh-my-zsh still updates itself from the network.
- C: antidote from the Brewfile loads the oh-my-zsh `git` plugin and powerlevel10k.

## 4. Install software without a script that setup did not check

| Need | Way with no downloaded script | Evidence |
|---|---|---|
| Command Line Tools (git, and a need of Homebrew) | `xcode-select --install`. Apple's own installer. | Standard macOS command. The repo docs do not mention it. |
| Homebrew on Apple silicon | The `.pkg` installer on the latest release of Homebrew/brew on GitHub. It supports Apple silicon only, and installs to `/opt/homebrew`. Homebrew recommends it for MDM installs. | [Installation](https://docs.brew.sh/Installation), [Homebrew/install README](https://github.com/Homebrew/install/blob/main/README.md), [releases](https://github.com/Homebrew/brew/releases). **Source.** That the package is signed and notarized is **not tested**. Check with `pkgutil --check-signature` and `spctl -a -vv -t install`. |
| Homebrew on an Intel Mac | Only the install script. | Same sources. |
| Packages on macOS | `brew bundle` with the Brewfile in the repo. `brew bundle check` tells if an install would do something. `--no-upgrade` checks only that each entry is present. | [Brew Bundle and Brewfile](https://docs.brew.sh/Brew-Bundle-and-Brewfile). **Source.** |
| Packages on Linux | The system package manager (dnf, apt, pacman). Setup shows the command (decision of 2026-12-26). | [decisions.md](../decisions.md#setup) |
| Homebrew on `PATH` | Nothing in the repo runs `brew shellenv`. Homebrew's installer tells the user to add it to `~/.zprofile`. Within one setup run, a later step does not find a tool that the `packages` step installed, unless setup adds the Homebrew prefix to its own `PATH`. | `grep` of the repo. **Measured.** The installer text is **not tested** here. |

A rule that follows from Mark's request: setup runs package managers with lists from the repo, Apple's installers, and packages that it checked for a signature. It does not download and run a script.

## 5. Provisioning tools

| Tool | What it does | Fit for configs |
|---|---|---|
| Homebrew Bundle | A Brewfile lists formulae, casks, taps, and Mac App Store apps. `check` and `install`. | Already in 0003. Use it. |
| [chezmoi](https://chezmoi.io/why-use-chezmoi/) | Dotfiles. Copies whole files from a source folder, with templates, secrets from password managers, and encryption. Scripts `run_`, `run_once_`, `run_onchange_` do other work, for example `brew bundle`. Its docs say to use scripts sparingly. [Scripts](https://www.chezmoi.io/user-guide/use-scripts-to-perform-actions), [macOS guide](https://chezmoi.io/user-guide/machines/macos). **Source.** | Closest to `setup.sh`. It owns each file it manages. Today Mark's own lines stay in `~/.zshrc` beside a marked block; with chezmoi the full file is in the repo, or needs a `modify_` script. The guided steps (shell, key, gh login) become scripts again. It adds a tool to install before the first step. |
| [nix-darwin](https://monogram.io/blog/declarative-macos-with-nix-a-practical-guide) and home-manager | The full system as code: packages, macOS settings, services, dotfiles. Determinate Nix has a signed and notarized `.pkg` for macOS. home-manager replaces files such as `~/.zshrc` with links into the Nix store. [Determinate macOS](https://determinate.systems/nix/macos/overview/). **Source.** | Most complete. Steep learning curve. It takes control of the files. [overview.md](../overview.md#non-goals) has "Manage the full state of a system, as nix-darwin or Ansible do" as a non-goal. |
| [Ansible](https://raw.githubusercontent.com/geerlingguy/mac-dev-playbook/master/full-mac-setup.md) (for example geerlingguy/mac-dev-playbook) | Playbooks for Homebrew, apps, macOS settings, and dotfiles. Needs Python and Ansible first. The App Store sign-in stays manual. Last push April 2025. [ecosyste.ms](https://awesome.ecosyste.ms/projects/github.com%2Fgeerlingguy%2Fmac-dev-playbook). **Source.** | Built for many machines or teams. Also a non-goal in overview.md. |
| [GNU Stow, yadm, dotbot, a bare git repo](https://dotfiles.github.io/utilities) | Dotfiles only: links (Stow, dotbot) or files in place (yadm, bare git). No package step. | Less than the configs install does now. No reason to change. |
| mise | Language runtimes and tools per project (node, python). **Not tested.** | A candidate for the later `uv` and `node` steps (Q3 of 0004). Not for the core. |

### Comparison with what is built

What `setup.sh` does that the tools above do not give directly:

- Marked blocks. Mark's own dotfiles stay his. Only one block changes.
- A guided list of steps that asks before each change, with a summary and the manual steps that remain.
- `doctor`: one read-only check with an exit code, and the greeting line.

What the tools do better:

- chezmoi: templates for differences between machines, secrets, and a large user base. If the configs need many machine differences or secrets, look at chezmoi again.
- nix-darwin: the full system, with rollback. Only worth its cost if Mark wants to manage macOS settings and all packages as code.

The parts of `setup.sh` that repeat a common tool are the file copy, the backups, and the diff (chezmoi has `chezmoi diff` and `chezmoi apply`). They are built and tested (205 test checks on 2026-12-26), so a move now costs more than it saves.

## Recommendation

1. Keep `setup.sh`. Build on Homebrew Bundle for macOS packages and on the system package manager for Linux. Do not move to chezmoi, nix-darwin, or Ansible now. Look at chezmoi again if the configs need templates or secrets.
2. Add the bootstrap to 0003: Command Line Tools, Homebrew from the signed `.pkg`, and Homebrew on `PATH`.
3. Make the login shell a choice, with `/bin/zsh` as the default (option C of section 2).
4. Remove oh-my-zsh and load powerlevel10k from Homebrew (option A of section 3).
