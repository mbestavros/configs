# Decisions

Status: current. Read when: you change a rule of the installer, or you
propose an idea.

## Project

- 2026-12-26: configs becomes a guided setup tool for new machines. It has
  a light touch, and Mark keeps final control. Goals and rules are in
  [overview.md](overview.md) (Mark).

## Setup

- 2026-12-26: `setup.sh` is the only entry point. There is no `install.sh`.
  The config engine `lib/configs.sh` never asks a question; `setup.sh` runs
  it as a separate process and asks before each change. `--yes` skips the
  question. The end of the input answers no (Mark).
- 2026-12-26: The steps are `packages`, `shell`, `configs`, `git`, `ssh`,
  and `github`. Add each other tool (macOS settings, `uv`, `node`, the
  Claude Code login, Tailscale) later as its own step (Mark).
- 2026-12-26: All steps run on macOS and Linux. On Linux, the `packages`
  step shows the install command only (Mark).
- 2026-12-26: Setup asks a second time before each `sudo` command. A no to
  that question skips the step. `--yes` works only with `configs` and
  `uninstall`.
- 2026-12-31: The greeting does not check for changes that are not
  installed. `./setup.sh doctor` finds them. The commit check in the
  greeting (2026-12-26) also reported commits that change only files that
  the install does not copy, such as `planning/` (Mark).
- 2026-12-26: Setup does not download and run scripts. It installs from
  package managers with lists in the repo, from Apple's installers, and
  from packages with a checked signature. Mark may run an official install
  script by hand, as a step before setup. Setup never runs it, and the
  repo does not keep a copy of it (Mark).
- 2026-12-26: Mark clones the repo by hand. There is no `curl | bash`
  install (Mark).
- 2026-12-27: Prerequisites are tools that Mark installs by hand from the
  official page: the Command Line Tools and Homebrew on macOS, and
  oh-my-posh on Fedora (the official script; the Fedora package is too
  old). Setup and doctor check them first, link to the page, and skip the
  steps that need a missing required tool (Mark).
- 2026-12-27: The `packages` step installs only what a comfortable
  terminal needs. The lists are the `Brewfile` (groups `core` and
  `desktop`) and `packages/fedora.txt`. Each machine adds its own packages
  in `~/.Brewfile.local`. Setup asks once about the groups and saves them
  in `BREW_GROUPS`. Firefox, Claude Code, and node are not in the lists
  (Mark).
- 2026-12-27: `update` in `zsh/os/darwin.zsh` only upgrades. New entries in
  the Brewfile install through setup, after a question (Mark).
- 2026-12-27: The `configs` step keeps its zsh plugin check next to the
  `packages` check (Mark).
- 2026-12-27: The `shell` step uses `LOGIN_SHELL`, default `/bin/zsh`. A
  broken Homebrew zsh must not stop SSH logins on the headless Mac (Mark).

History: [0004](archive/proposals/0004-guided-setup.md), [0003](archive/proposals/0003-brewfile.md).

## Installer

- 2027-01-02: Each module is a row in a table in `lib/modules.sh`: a block
  module (`BLOCK_MODULES`, with its block body in `NAME/block.in`), an app
  module (`APP_MODULES`, copy a config if none exists), or a link module
  (`LINK_MODULES`, skills). The engine has no code for a single module, apart
  from the validators and the `prepare_NAME` functions. `ssh-agent`
  installs no file and is in `OTHER_MODULES`. Ghostty is a block module (0007
  phase 1). 0007 phase 2 changes Zed and VS Code to a seeded kind (Mark).

- 2027-01-02: The `configs` step asks which modules to install, once on a
  machine and again when the repo adds a module. The answer is `MODULES` in
  `install.conf`, with `MODULES_SEEN` (the modules that existed at the answer).
  `./setup.sh update` applies the saved choices after Mark pulls the repo. It
  never runs `git pull` or `git fetch`, refuses a module list, and refuses to
  run until setup asked. Doctor and `update` show a new module and tell Mark to
  run `./setup.sh configs`. A saved module that no longer exists is dropped
  with a warning (Mark).

- 2027-01-02: Ghostty is layered. The `ghostty` module adds a marked block to
  `config.ghostty` that includes `shared.ghostty`, the fragment for the OS,
  `?auto/theme.ghostty`, and `?config.local`. The user's settings go in
  `config.local`, which Ghostty loads last, and setup never writes to it. Setup
  retires an old `config` file, or a `config.ghostty` with no block, after the
  configs step is confirmed: the lines that the repo lacks go to `config.local`,
  and the old file goes to the backups. A line outside the block gets a
  warning (Mark, 0007).

History: [0009](archive/proposals/0009-module-table.md), [0008](archive/proposals/0008-remember-modules.md).
- 2026-12-26: The skills module links each skill into each `SKILL_DIRS`
  folder. Skills use only the portable Agent Skills format (Mark).

## zsh module

- 2026-12-27: `zsh/options.zsh` replaces oh-my-zsh, and oh-my-posh
  replaces powerlevel10k. Mark removes oh-my-zsh from a machine after he
  checks its history for the git aliases. The prompt is the one Mark chose
  in the [prompt study](research/2026-12-26-prompt.md), section 8.
  Starship is the fallback (Mark).
- 2026-12-28: `zsh/oh-my-posh.json` is the source of the prompt. Edit it
  by hand. `tools/prompt.sh` (`./setup.sh prompt`) only previews configs
  and the bundled themes, and writes nothing. There is no wizard. Doctor
  and the install warn when oh-my-posh cannot read the config (Mark,
  [0006](archive/proposals/0006-prompt-by-hand.md) Q1).
- 2026-12-28: Doctor and the install warn when oh-my-posh is older than
  `OMP_MIN_VERSION` (33.6.1, the version that the prompt was tested with).
  An older oh-my-posh ignores keys that it does not know (Mark).
- 2026-12-28: The prompt adds OSC 133 marks only in a shell with no Ghostty
  zsh integration. That integration adds its own marks, and they would
  double (Mark, [0006](archive/proposals/0006-prompt-by-hand.md) F1).
- 2026-12-27: `PROMPT_THEME`, default `oh-my-posh`, turns the prompt on.
  The module skips it when `~/.zshrc` loaded another prompt (Mark).
- 2026-12-27: On macOS, the zsh module puts Homebrew on `PATH` from the
  known prefixes, with no process. It does not use `brew shellenv` (Mark).

## tmux module

- 2026-12-26: The status area has two lines: a blank spacer line next to the
  panes, then the bar on a gray background. The colors use the 256-color
  palette, not true color (Mark).
- 2026-12-28: The status bar can be at the bottom (default) or the top. The
  spacer line is always between the bar and the panes. `prefix B` moves it.
  The key sets `status-position` for the server, and a reload keeps it. To
  start at the top, set `status-position top` in your own `~/.tmux.conf`
  (Mark).
- 2026-12-28: tmux sends focus events to programs, for Claude Code focus
  tracking and vim. Images (`allow-passthrough`) and Shift+Enter
  (`extended-keys`) are not on for now (Mark).
- 2026-12-28: A scroll over the status area does not switch windows. iPad
  touch scrolling switched windows when it reported wheel events on the
  status rows. A click on a window name still selects it (Mark).
- 2026-12-31: A key binding replaces the arrow button on the status bar. The
  button needed a click range and its own click handler, and a long host
  name cut it off. Each key binding of the repo has a note that starts with
  "mbc:". `prefix ?` lists the notes, and `/mbc` finds them (Mark).
- 2026-12-31: tmux is a default module. Its settings are safe on each
  machine and each SSH client. tmux finds true color for each client:
  VVTerm and Ghostty (`xterm-ghostty`) get true color, and WebSSH
  (`xterm-256color`) gets 256 colors. Mark tested both clients. `mouse on`
  stays on everywhere: it scrolls the pane history, selects panes and
  windows, and resizes panes (Mark).

## CI

- 2026-12-26: CI uses the latest runner images and tool versions, with no
  pins. It runs each Monday to find changes in them. GitHub sends an email
  when a scheduled run fails (Mark).
- 2026-12-26: CI runs the tests with `MBC_REQUIRE_ALL=1`, so a missing tool
  is a failure, not a skip.

## Planning

- 2026-12-26: `planning/` follows the planning-workflow skill (Mark).

## Not planned

Do not propose these again unless the reason no longer applies.

| Idea | Reason | Date |
|---|---|---|
| An RGB override for `xterm-256color` in tmux | It broke font rendering in the iPad SSH client, most likely WebSSH. tmux finds true color for each client by itself. | 2026-12-31 |
| Start tmux on SSH login | The iPad SSH client config already does this. | 2026-12-26 |
| A separate `--status` flag (0001) | Merged into 0004 as `setup.sh doctor`. | 2026-12-26 |
| A `curl \| bash` install | Mark clones the repo by hand. | 2026-12-26 |
| An overline divider on the tmux status bar | It looked wrong. The spacer line replaces it. | 2026-12-26 |
| Machine profiles: a settings file in the repo for one kind of machine (B2) | The saved `install.conf` is already the profile of one machine, and `update` applies it. A preset helps only a new machine of a known kind. `--config FILE` already reads a file that Mark keeps outside the repo. Reopen if a third machine of one kind appears. | 2027-01-02 |
