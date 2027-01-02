# Fedora audit: what applies on Fedora, compared with the Mac

Status: current. Read when: you change a default part that must be safe on Fedora, the Fedora package list, an app config, or the first install on a Fedora machine.

Labels: **Measured** = read on this machine on 2027-01-01 with the command shown. **Read** = found by reading the repo only. **Not tested** = a claim that nobody checked here.

## Question

The repo grew on a headless Mac. Setup never ran on Fedora. What applies there correctly, and what does not?

## Machine

Fedora 44 Workstation, GNOME on Wayland. Clone at `570bc74`. Nothing is installed: `~/.config/mbconfigs` does not exist. This audit changed no dotfile. Packages: zsh 5.9, tmux 3.8, vim 9.2, git 2.98.0, Ghostty 1.3.1 (`ghostty` rpm), Zed 1.33.0 (`zed` rpm). oh-my-posh is missing.

## What works

| Check | Command | Result |
|---|---|---|
| Doctor | `./setup.sh doctor`, and with `--diff` | Exit 1. `packages`, `git`, `ssh`, and `github` are done. **Measured.** |
| Dotfile blocks | `./setup.sh doctor --diff` | Clean inserts: bottom of `~/.zshrc`, top of `~/.gitconfig` and `~/.vimrc`. `~/.tmux.conf` is new. Existing lines stay. **Measured.** |
| Package list | `rpm -q` for each line of `packages/fedora.txt` | All installed. The two zsh plugins are in `/usr/share`, where `zsh/plugins.zsh` looks. **Measured.** |
| OS files | `zsh/init.zsh`, `zsh/os/linux.zsh`, `zsh/options.zsh` | `$OSTYPE` selects the file. The `update` alias uses dnf, fwupdmgr, and flatpak. `ls` uses `--color=auto`. **Read.** |
| ssh | `ssh/config.in` | `IgnoreUnknown UseKeychain` makes OpenSSH on Fedora accept the Apple-only key. **Read.** |
| Tests | `tests/configs_test.sh`, `tests/setup_test.sh`, `tests/prompt_test.sh`, shellcheck | After the fixes below: 189, 120, and 4 passed. 0 failed. 2 and 17 skipped (no oh-my-posh). shellcheck has no findings. **Measured.** |

## Findings and where each one is tracked

| ID | Finding | Evidence | Where |
|---|---|---|---|
| F1 | The `shell` step said "needs action": `getent` gives `/usr/bin/zsh`, and `LOGIN_SHELL` is `/bin/zsh`. On Fedora `/bin` links to `usr/bin`, so both are one file. | **Measured**: `ls -ld /bin`, `getent passwd`. | Fixed 2027-01-01. `check_shell` resolves the folder (`canon_path` in `setup.sh`). A linked file still counts as another shell. Test: `test_login_shell_through_a_linked_folder`. |
| F2 | `test_missing_plugins_are_reported` failed: its check matched `Missing  oh-my-posh`, not only the plugins. | **Measured**: test output. | Fixed 2027-01-01. The check matches `Missing  *zsh-`. |
| F3 | `test_packages_on_fedora` failed: the real `/usr/bin/dnf` stayed on `PATH` after the fake was removed. | **Measured**: test output. | Fixed 2027-01-01. The test hides a real `dnf`. |
| F4 | Zed: the local file had `cli_default_open_behavior`, and the repo did not. Nothing else differs. | **Measured**: `diff`. | Fixed 2027-01-01. The key is in `apps/zed/settings.json`. `cmp` shows the two files equal. |
| F5 | `~/.zshrc` still loads oh-my-zsh and powerlevel10k, has `bindkey -v`, and prints its own greeting with `fortune`. With `ZSH_THEME` set, the module skips oh-my-posh. Doctor warns about the double greeting. | **Measured**: `~/.zshrc`, doctor output. | Backlog: the oh-my-zsh item, and B3. |
| F6 | oh-my-posh is missing. It is an optional prerequisite. The Fedora package is too old, so it needs the official script, run by hand. 17 prompt tests skip. | **Measured**: `command -v oh-my-posh`. | Backlog B3. |
| F7 | `ssh-agent` module (opt-in): GNOME already sets `SSH_AUTH_SOCK=/run/user/1000/gcr/ssh`. The module would replace it with `~/.ssh/agent.sock`. | **Measured**: `echo $SSH_AUTH_SOCK`. **Read**: `zsh/ssh-agent.zsh`. What happens to the GNOME agent: **not tested.** | Decided 2027-01-02: the module stays opt-in, and `ssh/README.md` says not to choose it on a desktop with its own agent. `SSH_AGENT_ONLY_REMOTE=1` already keeps the desktop agent locally. |
| F8 | One Ghostty file serves two systems. The macOS and Linux keybinds are comments, and Mark uncomments a set by hand. The Fedora file is the repo file with the Linux block uncommented. | **Measured**: `diff`, `ghostty +show-config`. | [0007](../proposals/0007-app-configs.md). |
| F9 | Ghostty 1.3.1 reads `~/.config/ghostty/config` on this machine. The installer writes `config.ghostty`. It skips with a warning when the old name exists. | **Measured**: `ls ~/.config/ghostty`. **Read**: `app_configs`. **Tested** 2027-01-01 (temp `XDG_CONFIG_HOME`, `ghostty +show-config`): it reads both names. `config.ghostty` loads last and wins. | 0007 (the legacy file). |
| F10 | Ghostty has no OS conditionals. It has `config-file = ?path`: the path is relative to the file, the file is optional with `?`, and it loads after the file that names it. | **Source**: `ghostty +show-config --default --docs`, Ghostty 1.3.1. **Tested** 2027-01-01: an absolute path, `~`, and a relative path in `config-file` work. A missing `?` file is fine, and the last include wins. | 0007. |
| F11 | Doctor cannot tell a hand edit from a repo update for an app config. A differing file only warns, and it does not count as a change. | **Read**: `install_app` in `lib/configs.sh`. | 0007, the seeded class. |
| F12 | The copy-once rule for app configs was never a recorded decision. It came with the first installer (2026-11-28). | **Read**: `git blame`, `planning/overview.md`. | 0007. |
| F13 | The Fedora list has no Nerd Font. The Mac `desktop` group has one. This machine has Inconsolata Nerd Font in `~/.local/share/fonts` (by hand). `Inter Variable`, the Zed UI font, is installed too. It is in no list. The Zed theme `GitHub Dark` needs the `github-theme` extension. The extension is installed here, and no list names it. | **Measured**: `fc-list`, `~/.local/share/zed/extensions/installed`. | Backlog B4. |
| F14 | `apps/tilix`, `apps/chromium`, `apps/dash-to-panel`, and `apps/redlib` have no installer. They are notes and files for a manual install. Tilix and Chrome are installed here. | **Read**: `apps/`, README Layout. **Measured**: `command -v`. | Backlog B6. |
| F15 | `apps/vscode` installs to `~/.config/Code/User/settings.json` on Linux. `~/.config/Code` exists, and `code` is not on `PATH`. The file differs from the repo. | **Measured**: `ls`, doctor with `--modules`. | Not urgent. 0007 covers how a differing file is handled. |

## Not tested

- A real `./setup.sh configs` run on Fedora: this audit only previewed.
- Loading the tmux, vim, and zsh configs on Fedora. tmux 3.8 is the same version as on the Mac, so tmux is a low risk.
- The repo prompt on Fedora (oh-my-posh is missing).
- Whether Ghostty rewrites its own config file, and whether VS Code keeps comments when it rewrites its file. Zed: tested 2027-01-02 (see [0007](../proposals/0007-app-configs.md)). It changes only the value that the user changes, and it keeps the comments.
