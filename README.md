# configs
⚙ The configuration files I use in all my everyday tools: terminal, text editor, etc. These will evolve alongside my current tool set.

## New machine

First, install these tools by hand from their official pages. Setup checks them, shows the page of each missing tool, and skips the steps that need it. It never runs an installer.

| System | Tool | Install | Needed for |
|---|---|---|---|
| macOS | Command Line Tools | `xcode-select --install` | git, Homebrew |
| macOS | Homebrew | [brew.sh](https://brew.sh) | The `packages` step |
| Fedora | oh-my-posh (optional) | [ohmyposh.dev Linux install](https://ohmyposh.dev/docs/installation/linux). The Fedora package is too old. | The prompt |

Then clone the repo and run setup:

```sh
git clone https://github.com/mbestavros/configs.git
cd configs
./setup.sh
```

`./setup.sh` is the only entry point. It runs each step in order:

| Step | Done when | Change, after you say yes |
|---|---|---|
| `packages` | Each package in the lists is installed (see Packages) | macOS: `brew bundle install`. Fedora: shows the `sudo dnf install` command for you to run. |
| `shell` | `LOGIN_SHELL` (default `/bin/zsh`) is the login shell | `chsh -s`. If the shell is not in `/etc/shells`, it first asks again before it adds the shell with `sudo`. |
| `configs` | The installed configs match the clone | Asks which modules to install, once (see Choose what to install), then installs them (see Install) |
| `git` | `user.name` and `user.email` are set | Asks for each value and writes it with `git config --global` |
| `ssh` | The key at `SSH_KEY` exists | `ssh-keygen -t ed25519`. Shows the public key for you to add to GitHub. |
| `github` | `gh auth status` succeeds (skipped if `gh` is not installed) | `gh auth login` |

A step that is done prints one line. A step that needs action shows its state and the commands, then asks: `[Y]es [n]o [s]kip always [d]etails [q]uit`. "Skip always" saves the step in `SKIP_STEPS` in `install.conf`. At the end, setup shows a summary and the manual steps that remain.

- Run it again at any time. It asks only about the steps that need action.
- To run some steps only, name them: `./setup.sh git ssh`.
- If the input ends, for example with `./setup.sh </dev/null`, each question gets the answer no and nothing changes.

## Install

```sh
./setup.sh configs       # list the changes, then ask; add --diff to see the exact lines
```

`./setup.sh configs` copies the config fragments to `~/.config/mbconfigs` and adds a marked block to each dotfile that loads them. It does not replace your dotfiles. Your own settings stay in your files and override the shared ones.

- Your dotfiles point at `~/.config/mbconfigs`, not at the clone. You can move or delete the clone after install.
- To update, pull the repo (`git pull --ff-only`), then run `./setup.sh update`. It applies the repo to the modules that you chose, and it asks nothing about the modules. It replaces each block in place, and asks before it changes a file. Add `--yes` to update with no question. `update` says when the clone is behind its upstream, and shows the pull command. It never runs `git pull` or `git fetch`, and it does not use the network, so "behind" is judged from your last fetch. It applies the configs only: it does not install packages, change the login shell, or install plugins. It refuses to run until setup has asked which modules to install (see Choose what to install). Your shell also has an `update` function that upgrades system packages. It is another command.
- Before it changes a file, it saves a backup in `~/.config/mbconfigs/backups/`. It checks each file after the change and restores the backup if the check fails.
- If a dotfile already has a conflicting setting, it skips that module and tells you why. Use `--force` to install it anyway.
- To remove the blocks, run `./setup.sh uninstall`.

## Check this machine

```sh
./setup.sh doctor          # add --diff to see the exact lines
```

`doctor` changes nothing. It shows the commit that is installed, each installed file that is out of date, and each dotfile block that would change. Then it checks the prerequisites, the packages, the login shell, the git name and email, the SSH key, and the GitHub login. It exits 0 when each step is done and 1 when a step needs action or a required tool is missing.

To see what other settings would change, give them to doctor, for example `./setup.sh doctor --modules "zsh git vim tmux ssh"`.

## Choose what to install

Default modules: `zsh git vim tmux`. Opt-in modules: `ssh ssh-agent ghostty zed vscode skills`.

The first time that the `configs` step runs on a machine, setup lists each module with a line of help, and asks which ones to install. An app module shows "Found on this machine" when setup finds the app. Press Enter to keep the marked modules, which are the saved list or the defaults. Type the names, separated by spaces, to choose others. Type `none` to install none. Setup saves the answer in `install.conf` as `MODULES`, with `MODULES_SEEN`, the modules that existed at that time. It does not ask again in a full run, unless a later version of the repo adds a module. Then `./setup.sh doctor` and `./setup.sh update` show the new module, and the next full run asks the whole question once. Pressing Enter keeps your list, so it also means "no" to the new module. To change the choice at any time, run `./setup.sh configs`. It asks again, with the saved list marked.

- A saved `install.conf` keeps its module list, so a machine that installed before tmux was a default gets it only when you choose it in the question.
- `--modules LIST` (or `--set MODULES=LIST`, or a settings file with `--config`) is an answer already. Setup then asks nothing. It replaces the saved list, saves the new one, and says so in the output.
- `--yes` and an input that ends (`</dev/null`) ask nothing and keep the saved list.

```sh
./setup.sh configs --modules "zsh git vim ssh ssh-agent"
./setup.sh configs --set SSH_KEY=~/.ssh/id_work --set GREETING=0
./setup.sh configs --config ~/my-install.conf
```

`setup.sh` saves the settings it used to `~/.config/mbconfigs/install.conf` and uses them on the next run. See `install.conf.example` for all settings, including the dotfile and app config paths.

## Packages

The `packages` step installs only what a comfortable terminal needs. Put the other packages of a machine in `~/.Brewfile.local`.

- macOS: [Brewfile](Brewfile). The `core` group is always on: zsh, the zsh plugins, oh-my-posh, tmux, vim, and gh. The `desktop` group adds Ghostty and a Nerd Font, for a Mac with a display. Setup asks once about the groups and saves the answer in `BREW_GROUPS`.
- Fedora: [packages/fedora.txt](packages/fedora.txt). Setup shows the `sudo dnf install` command for the missing packages. It does not install them.
- `update` (in `zsh/os/darwin.zsh`) only upgrades. To install new entries in the Brewfile, run `./setup.sh packages`.

## zsh shell

The zsh module sets the shell options, the completion, and the key bindings in `zsh/options.zsh`. These replace the parts of oh-my-zsh that are in use: history, a completion menu with case-insensitive matching, Up and Down to search the history by prefix, Ctrl+Left and Ctrl+Right by word, Ctrl+X Ctrl+E to edit the line in `$EDITOR`, `auto_cd`, and colors for `ls` and `grep`. They are safe to load after oh-my-zsh.

On macOS, the module also puts Homebrew on `PATH`, as `brew shellenv` does, but with no process.

### Prompt

The zsh module loads [oh-my-posh](https://ohmyposh.dev) with `zsh/oh-my-posh.json` when oh-my-posh is installed. The design of the prompt is in `planning/research/2026-12-26-prompt.md`.

To change the prompt, edit `zsh/oh-my-posh.json`. The [oh-my-posh docs](https://ohmyposh.dev/docs/configuration/general) describe each setting. Then preview it and install it:

```sh
./setup.sh prompt              # preview zsh/oh-my-posh.json; it writes nothing
tools/prompt.sh draft.json     # preview another config file
./setup.sh configs             # install the new prompt
exec zsh                       # load it in this shell
```

- `./setup.sh prompt` needs oh-my-posh. It uses `oh-my-posh print preview`. Its menu can preview another file, show the themes that come with oh-my-posh, and start a test shell with a config. With no input, it shows the preview and stops.
- The install and doctor warn when oh-my-posh is older than the version that the prompt was tested with (`OMP_MIN_VERSION` in `lib/configs.sh`). An older oh-my-posh ignores the keys that it does not know, with no error.
- The install and doctor warn when oh-my-posh cannot read `zsh/oh-my-posh.json`. oh-my-posh then shows its default prompt with `CONFIG PARSE ERROR`.
- Keep the Nerd Font glyphs as `\uXXXX` escapes in the JSON, so that no editor drops them.
- In `~/source`, the path shows `src`, then the owner folder, then the rest: `mb/configs` for `~/source/mbestavros/configs`. To give an owner a short name, add a key like the `mbestavros` key to `mapped_locations` in both path segments.
- `zsh/oh-my-posh.marks.json` adds the prompt marks (OSC 133) to the config, so that tmux can jump between prompts (`previous-prompt`). The module loads it in each shell that did not load the Ghostty zsh integration. That integration adds its own marks.

- Set `PROMPT_THEME=none` in `install.conf` to turn it off.
- If `~/.zshrc` or `~/.zshrc.local` loads another prompt (powerlevel10k, an oh-my-zsh theme, starship, or oh-my-posh), the module does not load its own.
- The prompt uses Nerd Font glyphs. The font must be in the terminal that shows the prompt: over SSH, on the client, not on the server. Ghostty has the glyphs built in.

### Remove oh-my-zsh and powerlevel10k

1. Check that you do not use the git aliases of oh-my-zsh: `grep -oE '^(: [0-9]+:0;)?g[a-z]{1,4}( |$)' ~/.zsh_history | sed -E 's/^: [0-9]+:0;//; s/ $//' | grep -vxE 'git|gh|grep|go|gpg|gcc|gem' | sort | uniq -c`. The command shows how often you used each short command that starts with `g`, but not the usual commands. If it shows nothing, you do not use the aliases.
2. In `~/.zshrc`, delete the lines for oh-my-zsh (`export ZSH=`, `ZSH_THEME=`, `plugins=(...)`, `source $ZSH/oh-my-zsh.sh`) and for powerlevel10k (the instant prompt block and `source ~/.p10k.zsh`). Keep the mbconfigs block.
3. Open a new shell and check the prompt and the keys.
4. Delete `~/.oh-my-zsh` and `~/.p10k.zsh`.

## zsh plugins

The `packages` step installs the plugins on macOS. The zsh module loads [zsh-autosuggestions](https://github.com/zsh-users/zsh-autosuggestions) and [zsh-syntax-highlighting](https://github.com/zsh-users/zsh-syntax-highlighting) if they are installed. Install them with your package manager. `./setup.sh configs` tells you which ones are missing and gives the command.

| System | Command |
|---|---|
| macOS (Homebrew) | `brew install zsh-autosuggestions zsh-syntax-highlighting` |
| Fedora | `sudo dnf install zsh-autosuggestions zsh-syntax-highlighting` |
| Debian, Ubuntu | `sudo apt install zsh-autosuggestions zsh-syntax-highlighting` |
| Arch | `sudo pacman -S zsh-autosuggestions zsh-syntax-highlighting` |

- Do not add `source` lines for the plugins to `~/.zshrc`. The zsh module finds them in the Homebrew prefix or in `/usr/share`.
- If `~/.zshrc` already loads a plugin, the module does not load it again.
- The module loads zsh-syntax-highlighting last, as its docs require. Keep the mbconfigs block at the bottom of `~/.zshrc`.

## Agent skills

The `skills` module makes the skills in `skills/` available to coding agents. Each skill is a folder with a `SKILL.md` file in the open Agent Skills format, so any agent that reads that format can use it.

- The installer copies `skills/` to `~/.config/mbconfigs/skills/`. Then it adds a symlink to each skill in each folder of `SKILL_DIRS` (default: `~/.claude/skills`).
- To use the skills with another agent, add its skills folder to `SKILL_DIRS`, separated by a colon.
- An agent that cannot load skills can read the `SKILL.md` file in `~/.config/mbconfigs/skills/` directly.
- The installer does not replace a skill folder that it did not make. Use `--force` to replace it (with a backup).

| Skill | Use |
|---|---|
| `planning-workflow` | Layout and rules for a project's `planning/` directory |

## Layout

| Directory | Contents | Loaded from |
|---|---|---|
| `zsh/` | Options and keys, aliases, PATH, OS-specific settings, the prompt, greeting, shared ssh-agent | `~/.zshrc` (bottom) |
| `git/` | Shared settings and SSH push for GitHub | `~/.gitconfig` (top) |
| `vim/` | Editor settings | `~/.vimrc` (top) |
| `tmux/` | Mouse, clipboard over SSH, key bindings (`prefix ?` lists them, `/mbc` finds the ones of the repo), status bar with a spacer line, at the bottom or the top (`prefix B`) | `~/.tmux.conf` (top) |
| `ssh/` | github.com settings (see `ssh/README.md`) | `~/.ssh/config` (top) |
| `ghostty/` | Ghostty settings: `shared.ghostty`, `darwin.ghostty`, `linux.ghostty` (see `ghostty/README.md`) | `~/.config/ghostty/config.ghostty` (top) |
| `apps/` | App configs. `zed` and `vscode` install with the installer. The rest install by hand. | See each directory |
| `skills/` | Agent skills (see Agent skills) | Symlinks in each `SKILL_DIRS` folder |
| `themes/` | Terminal color schemes | By hand |
| `Brewfile` | The Homebrew packages (see Packages) | `./setup.sh packages` |
| `packages/` | The Fedora package list | `./setup.sh packages` |
| `lib/` | The config engine, its module table (`modules.sh`), and the output functions of `setup.sh` | Not installed |
| `tools/` | The prompt previews, `./setup.sh prompt` (see Prompt) | Not installed |
| `planning/` | Planned features and designs (see `planning/README.md`) | Not installed |

Put settings for one machine in `~/.zshrc.local`. See `zsh/zshrc.local.example`.

## Tests

```sh
tests/configs_test.sh                       # skips a test when a tool is missing
tests/setup_test.sh                         # setup and doctor, with fakes for chsh, brew, gh, and others
tests/prompt_test.sh                        # the prompt and its previews
MBC_REQUIRE_ALL=1 tests/configs_test.sh     # fails instead of skips
MBC_TEST_BASH=/bin/bash tests/configs_test.sh   # runs setup.sh with macOS bash 3.2
shellcheck setup.sh lib/*.sh tests/*.sh
```

CI runs shellcheck and the tests on macOS and Ubuntu. It runs on each push and pull request, and each Monday. On macOS, it also runs the tests with `/bin/bash` 3.2. GitHub sends an email when a scheduled run fails. See `.github/workflows/test.yml`.
