# 0004: Add a guided setup for new machines

Status: in-progress (2026-12-26). Read when: you build or change `setup.sh`, `lib/configs.sh`, the doctor check, the greeting status line, or how the setup reports state.
Context: [overview.md](../overview.md).
History: [0001](../archive/proposals/0001-install-status.md).

## Problem

On a new machine, `install.sh` installs only the config modules. Mark must remember the other steps and do them by hand: install packages, set the login shell, set the git name and email, make an SSH key, and log in to GitHub. No document lists these steps. The installer reports only missing zsh plugins.

It is also hard to tell if a machine is up to date with the repo. On 2026-12-26, the Firefox override in `zsh/os/darwin.zsh` was committed on 2026-12-04 but was not installed. `./install.sh --dry-run` showed only a `~/.zshrc` block change. It did not show that a file in `~/.config/mbconfigs` was out of date. Finding the cause took a manual `diff -r` between the repo and `~/.config/mbconfigs`, with generated files in mind.

## Goals

- `./setup.sh` is the only entry point. It guides Mark through each core tool, in order, on a new machine.
- Each step follows the control rules in [overview.md](../overview.md#mark-keeps-control).
- A second run skips the steps that are done and the steps that Mark chose to skip.
- `./setup.sh doctor` shows the state of each step and changes nothing. It exits 0 when all steps are done or skipped, and 1 when a step needs action.
- Doctor shows the installed commit, each installed file that is out of date, and each dotfile block that would change.
- `./setup.sh configs --yes` installs the configs with no questions, for an update after `git pull`.
- New shells show one line when the installed files are older than the clone, with no delay that Mark can feel.

## Non-goals

- Keep `install.sh`. Setup replaces it. No wrapper stays. (Mark)
- Fetch from the remote. Doctor compares with the remote branch from the last `git fetch`.
- Choose the package list. [0003](0003-brewfile.md) owns the list and the check.
- `--yes` for the steps that need Mark's input (`shell`, `git`, `ssh`, `github`). They ask for a password, a name, or a login. `--yes` works only with `configs` and `uninstall`.

## Design

### Commands

`setup.sh` is the only command. The first argument is a step name or a command.

| Command | What it does |
|---|---|
| `./setup.sh` | Run each step in order. Ask before each change. |
| `./setup.sh STEP...` | Run only the named steps, for example `./setup.sh git ssh`. |
| `./setup.sh doctor` | Check each step. Change nothing. Exit 0 or 1. |
| `./setup.sh configs --yes` | Install the config modules with no questions. Replaces `./install.sh`. |
| `./setup.sh uninstall` | Show, ask, then remove the marked blocks and the skill links. |
| `./setup.sh --help` | Show the commands and the options. |

`doctor` and `uninstall` are commands, not steps. A step cannot have these names.

Options:

| Option | Use with | What it does |
|---|---|---|
| `-y`, `--yes` | `configs`, `uninstall` | Answer yes. Ask nothing. |
| `--diff` | all | Show the exact lines that change in each file. |
| `-f`, `--force` | all | The `--force` of today's install: install modules with conflicts, replace app configs (with backup). |
| `-m`, `--modules LIST` | all | Same as `--set MODULES=LIST`. |
| `-d`, `--dir DIR` | all | Same as `--set MBC_DIR=DIR`. |
| `-s`, `--set KEY=VALUE` | all | Override one setting. Repeatable. |
| `-c`, `--config FILE` | all | Read settings from FILE. |

The settings options apply to the `configs` step in each command. For example, `./setup.sh doctor --modules "zsh tmux" --diff` shows what an install with tmux would change. There is no `--dry-run`: doctor shows the state and the planned changes, and a step that Mark answers `n` to changes nothing.

If the input ends (for example, `</dev/null`) and `--yes` is not given, each question gets the answer no. An empty answer gives the default. Answers can come on stdin, so the tests can give them.

### Code layout

| File | Contents |
|---|---|
| `setup.sh` | The only entry point. Arguments, the step loop, the prompt, the summary, doctor. |
| `lib/configs.sh` | The config engine: today's `install.sh`, moved. Not for direct use. |
| `lib/output.sh` | `section`, `row`, `note`, `warn`, `short`, `print_warnings`. Sourced by both scripts. |

`setup.sh` runs `lib/configs.sh` as a separate process with the same bash (`"$BASH"`). An error in the engine (`die`) then stops only the engine, and setup reports the step as `failed`. The engine never asks a question.

`lib/configs.sh ACTION [options]`:

| Action | What it does |
|---|---|
| `install` | Today's install. `--dry-run` shows the plan. |
| `uninstall` | Today's `--uninstall`. `--dry-run` shows the plan. |
| `check` | Compare the installed configs with the clone. Exit 0 when nothing would change, 1 when something would change. |
| `settings` | Print the resolved settings as `KEY=value` lines (quoted with `%q`). Setup reads `SSH_KEY` and `SKIP_STEPS` from it. |
| `save` | Write `install.conf` with the overrides. Change nothing else. Setup saves `SKIP_STEPS` with it. |

The engine owns `MBC_DIR`, `install.conf`, and the settings. Setup reads settings only through `settings`. The file name `install.conf` does not change, so that no migration is necessary.

### Steps

Each step has two functions. `check_<step>` reads state only and prints one status. `apply_<step>` makes the change. Doctor runs only the checks. Setup runs the check, asks, runs the apply, and runs the check again.

| Step | Check | Apply, after Mark says yes |
|---|---|---|
| `packages` | A package manager exists. No package from the list is missing. | Added in phase 3, from [0003](0003-brewfile.md). |
| `shell` | The login shell is zsh (`dscl` on macOS, `getent passwd` on Linux). | Run `chsh -s "$(command -v zsh)"`. |
| `configs` | `lib/configs.sh check` exits 0. | Show the plan from `lib/configs.sh install --dry-run`. Run `lib/configs.sh install`. |
| `git` | `user.name` and `user.email` are set in the global config. | Ask for the values. Write them with `git config --global`, outside the mbconfigs block. |
| `ssh` | The key at `SSH_KEY` exists. | Run `ssh-keygen -t ed25519 -f "$SSH_KEY"`. Show the public key. Mark adds it to GitHub. |
| `github` | `gh auth status` succeeds. Skip the step if `gh` is not installed. | Run `gh auth login`. Mark answers its questions. |

### Prompt

A step that is done prints one row and asks nothing:

```
[2/6] shell     done: zsh is the login shell
```

A step that needs action shows its state and the commands, then asks:

```
[3/6] configs   2 files out of date, no block in ~/.tmux.conf
  Will run   lib/configs.sh install --modules "zsh git vim tmux"
  Continue?  [Y]es  [n]o  [s]kip always  [d]etails  [q]uit
```

- `n` skips the step for this run. `s` saves the step in `SKIP_STEPS` in `install.conf`. Doctor shows a saved skip as `skipped`, not as a problem.
- `d` shows the details, for example the `--diff` output.
- `q` stops. The steps that are done stay done.
- Before a `sudo` command, setup asks a second time and shows the full command. `--yes` does not answer this question.

At the end, setup prints a summary table: each step and its result (`done`, `changed`, `skipped`, `failed`). Then it lists the manual steps that remain, for example "Add the SSH public key to GitHub."

### Doctor

Doctor prints the details of the configs check, then a summary table of each step. `lib/configs.sh check` gives the configs details:

```
mbconfigs check

  Install to      ~/.config/mbconfigs
  Installed from  8677523 (2026-12-04)
  Clone           dda1d87, 1 commit ahead of origin/master

Installed files
  zsh/os/darwin.zsh   out of date
  tmux/               not installed

Dotfiles
  ~/.zshrc        no change
  ~/.tmux.conf    add the block at the top
```

- The "copy files to MBC_DIR" part of the engine is a function `copy_files DIR`. The install writes to `MBC_DIR`. `check` writes to a temp directory and compares it with `MBC_DIR`. Generated files (`git/gitconfig`, `ssh/config`, `settings.zsh`) then compare correctly.
- The dotfile, app config, and skill rows use the same code as `install --dry-run`.
- `check` ignores other files at the top of `MBC_DIR`. The install does not remove them.

### Data in MBC_DIR

The install writes two lines to `MBC_DIR/.mbconfigs`. Today the file is empty; it only marks the directory.

```
commit=dda1d87c...
clone=/path/to/configs
```

The engine owns the file. Doctor and the greeting read it. `SKIP_STEPS` goes in `install.conf` with the other settings.

### Greeting

`zsh/greeting.zsh` compares `commit` in `.mbconfigs` with the commit of the clone. It reads `.git/HEAD`, then the ref file or `.git/packed-refs`. It uses only zsh file reads and pattern matches, so it starts no process. If the commits differ, it prints:

```
configs: the clone has changes that are not installed. Run <clone>/setup.sh doctor.
```

If the clone or a file is missing, it prints nothing. This check finds the Firefox case. It does not find edits that are not committed, or a remote that is ahead. Doctor finds those.

### Files

| File | Change |
|---|---|
| `setup.sh` | New. Commands, steps, prompt, summary, doctor. |
| `lib/configs.sh` | `install.sh`, moved. Actions, `copy_files`, `check`, `settings`, `save`, the `.mbconfigs` lines. |
| `lib/output.sh` | New. The output functions, moved from `install.sh`. |
| `install.sh` | Removed. |
| `zsh/greeting.zsh` | The commit check. |
| `tests/configs_test.sh` | `tests/install_test.sh`, renamed. Tests the engine and `setup.sh configs --yes`. |
| `tests/setup_test.sh` | New. Fake `chsh`, `dscl`, `getent`, `gh`, `ssh-keygen`, and `brew` on `PATH`. Answers on stdin. |
| `.github/workflows/test.yml` | The new script and test names. |

The marked blocks and generated files name `setup.sh` in place of `install.sh`. The first install after the change updates each block once.

## Alternatives

- **chezmoi, nix-darwin, or Ansible.** They do more, but each must be installed and learned first. Each also takes control of the files it manages. The marked-block method already works and leaves Mark's files in his control.
- **`setup.sh` beside `install.sh` (the first draft).** Two entry points for one job. `install.sh --check` existed only for doctor, and "no `--yes`" was a non-goal only because `install.sh` stayed. The split was a result of the order in which the tools were written.
- **Keep `install.sh` as a wrapper for `setup.sh configs --yes`.** Mark is the only user, and the wrapper keeps two entry points in the documents.
- **All code in one `setup.sh`.** One file, but it mixes questions and no-question paths in a large bash 3.2 script, and an engine error stops the full run.
- **A one-line `curl | bash` install.** Mark clones by hand (see Decisions), so the setup does not need it.

## Plan

### Phase 1: one entry point and doctor (accepted)

1. [x] Move `install.sh` to `lib/configs.sh` with the actions `install` and `uninstall`. Move the output functions to `lib/output.sh`. Move the copy step into `copy_files DIR`. Add `setup.sh` with `configs`, `uninstall`, `--yes`, the settings options, and `--help`. Without `--yes`, `configs` and `uninstall` show the plan and ask yes or no. Rename the tests to `tests/configs_test.sh`. Files: `install.sh`, `lib/`, `setup.sh`, `tests/`, the workflow. Done when: the tests pass with bash and `/bin/bash`, shellcheck has no findings, and the plan output in a temp `HOME` is the same as before, except the script names. Documents: README.md, AGENTS.md, install.conf.example, the app and ssh READMEs, overview.md, decisions.md.
2. [x] Write `commit` and `clone` to `.mbconfigs`. Add `lib/configs.sh check` and `settings`. Files: `lib/configs.sh`, `tests/configs_test.sh`. Done when: tests pass for a stale file, a generated file with no false report, a module directory that is missing, a dotfile block that would change, and each exit code.
3. [ ] Add `setup.sh doctor` with the checks of each step except `packages`. Files: `setup.sh`, `tests/setup_test.sh`, the workflow. Done when: doctor exits 0 after an install in a temp `HOME` with fake tools, and 1 when a check fails. Documents: README.md, AGENTS.md (Commands table, the preview command).
4. [ ] Add the commit check to the greeting. Files: `zsh/greeting.zsh`, `tests/configs_test.sh`. Done when: a test prints the line after a new commit in a temp clone, and the check takes less than 1 ms (measure with `$EPOCHREALTIME`). Documents: README.md. Waits for Q2.

### Phase 2: guided setup (accepted)

1. [ ] Add the step loop, the prompt, the summary, `SKIP_STEPS`, and `save`. Add the steps `shell`, `configs`, `git`, `ssh`, and `github`. The prompt of phase 1 for `configs` and `uninstall` becomes the full prompt. Files: `setup.sh`, `lib/configs.sh`. Done when: `./setup.sh </dev/null` in a temp `HOME` lists each step and changes nothing. Waits for Q3 and Q4.
2. [ ] Tests: each answer (`y`, `n`, `s`, `d`, `q`), a step that is done, a second run, and a `sudo` prompt. Command: `tests/setup_test.sh`.
3. [ ] Documents: README.md (a "New machine" section first), AGENTS.md (the rule that `setup.sh` asks before each change), install.conf.example (`SKIP_STEPS`).

### Phase 3: packages (proposed)

1. [ ] Add the `packages` step from [0003](0003-brewfile.md). Waits for Mark to accept 0003.

## Open questions

- Q2: What does the greeting show? Options: A, only the commit check (no process starts, less than 1 ms); B, A and also the result of a full doctor run, saved to a file, with a new run in the background when the result is more than one day old. Recommendation: A now. B shows more, such as missing packages, but adds a background job to each shell. Add B later if A does not find enough.
- Q3: Which steps are core? The design has `packages`, `shell`, `configs`, `git`, `ssh`, and `github`. Candidates: macOS settings (`defaults write`), language tools (`uv`, `node`), the Claude Code login, Tailscale. Recommendation: the six steps in the design first. Add each candidate later as its own step.
- Q4: How much of the setup works on Linux? Options: A, all steps on both systems, and on Linux the `packages` step shows the install command only; B, macOS only for now. Recommendation: A. Only the `packages` step depends on the system, and the zsh plugin check already supports dnf, apt, and pacman.

## Decisions

- 2026-12-26: Phases 1 and 2 accepted. Build phase 1 steps 1 to 3 now. Step 4 waits for Q2, and phase 2 waits for Q3 and Q4. (Mark)
- 2026-12-26: `setup.sh` is the only entry point. Remove `install.sh` with no wrapper. Its code moves to `lib/configs.sh`, which setup runs as a separate process. Doctor replaces `--dry-run`. (Mark, Q1)
- 2026-12-26: The goal is a tool that Mark clones once on a new machine. He runs the setup script, and it guides him through each core tool. It has a light touch and leaves final control to Mark. (Mark)
- 2026-12-26: Mark clones the repo by hand. There is no `curl | bash` install. (Mark)
- 2026-12-26: Merge 0001 (install status) into this proposal as the doctor command. (Mark)
