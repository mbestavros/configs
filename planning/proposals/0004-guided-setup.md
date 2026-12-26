# 0004: Add a guided setup for new machines

Status: proposed (2026-12-26). Read when: you build or change the setup script, the doctor check, the greeting status line, or how the installer reports state.
Context: [overview.md](../overview.md).
History: [0001](../archive/proposals/0001-install-status.md).

## Problem

On a new machine, `install.sh` installs only the config modules. Mark must remember the other steps and do them by hand: install packages, set the login shell, set the git name and email, make an SSH key, and log in to GitHub. No document lists these steps. The installer reports only missing zsh plugins.

It is also hard to tell if a machine is up to date with the repo. On 2026-12-26, the Firefox override in `zsh/os/darwin.zsh` was committed on 2026-12-04 but was not installed. `./install.sh --dry-run` showed only a `~/.zshrc` block change. It did not show that a file in `~/.config/mbconfigs` was out of date. Finding the cause took a manual `diff -r` between the repo and `~/.config/mbconfigs`, with generated files in mind.

## Goals

- `./setup.sh` guides Mark through each core tool, in order, on a new machine.
- Each step follows the control rules in [overview.md](../overview.md#mark-keeps-control).
- A second run skips the steps that are done and the steps that Mark chose to skip.
- `./setup.sh doctor` shows the state of each step and changes nothing. It exits 0 when all steps are done or skipped, and 1 when a step needs action.
- Doctor shows the installed commit, each installed file that is out of date, and each dotfile block that would change.
- New shells show one line when the installed files are older than the clone, with no delay that Mark can feel.

## Non-goals

- Replace `install.sh`. It stays the way to install configs with no questions. `setup.sh` calls it.
- Fetch from the remote. Doctor compares with the remote branch from the last `git fetch`.
- Choose the package list. [0003](0003-brewfile.md) owns the list and the check.
- Add a `--yes` mode to `setup.sh`. Use `install.sh` when no questions are wanted.

## Design

### Commands

| Command | What it does |
|---|---|
| `./setup.sh` | Run each step in order. Ask before each change. |
| `./setup.sh STEP...` | Run only the named steps, for example `./setup.sh git ssh`. |
| `./setup.sh --dry-run` | Show the state of each step and the commands it would run. Ask nothing. Change nothing. |
| `./setup.sh doctor` | Check each step. Change nothing. Exit 0 or 1. |
| `./install.sh --check` | Compare the installed configs with the clone. Exit 0 or 1. Doctor uses it. |
| `./install.sh` | No change: install the config modules with no questions. |

### Steps

Each step has two functions. `check_<step>` reads state only and prints one status. `apply_<step>` makes the change. Doctor runs only the checks. Setup runs the check, asks, runs the apply, and runs the check again.

| Step | Check | Apply, after Mark says yes |
|---|---|---|
| `packages` | A package manager exists. No package from the list is missing. | Added in phase 3, from [0003](0003-brewfile.md). |
| `shell` | The login shell is zsh. | Run `chsh -s "$(command -v zsh)"`. |
| `configs` | `install.sh --check` exits 0. | Ask for the modules, filled in from `install.conf`. Show `install.sh --dry-run --diff`. Run `install.sh`. |
| `git` | `user.name` and `user.email` are set. | Ask for the values. Write them with `git config --global`, outside the mbconfigs block. |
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
  Will run   ./install.sh --modules "zsh git vim tmux"
  Continue?  [Y]es  [n]o  [s]kip always  [d]etails  [q]uit
```

- `n` skips the step for this run. `s` saves the step in `SKIP_STEPS` in `install.conf`. Doctor shows a saved skip as `skipped`, not as a problem.
- `d` shows the details, for example the `--diff` output.
- `q` stops. The steps that are done stay done.
- Before a `sudo` command, setup asks a second time and shows the full command.

At the end, setup prints a summary table: each step and its result (`done`, `changed`, `skipped`, `failed`). Then it lists the manual steps that remain, for example "Add the SSH public key to GitHub."

### Doctor

Doctor runs each check and prints the same summary table. For the configs step, `install.sh --check` gives the details:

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

- Move the "copy files to MBC_DIR" step of `install.sh` into a function `copy_files DIR`. The install writes to `MBC_DIR`. `--check` writes to a temp directory and compares it with `MBC_DIR`. Generated files (`git/gitconfig`, `ssh/config`, `settings.zsh`) then compare correctly.
- The dotfile rows use the same code as `--dry-run`.

### Data in MBC_DIR

The install writes two lines to `MBC_DIR/.mbconfigs`. Today the file is empty; it only marks the directory.

```
commit=dda1d87c...
clone=/path/to/configs
```

`install.sh` owns the file. Doctor and the greeting read it. `SKIP_STEPS` goes in `install.conf` with the other settings.

### Greeting

`zsh/greeting.zsh` compares `commit` in `.mbconfigs` with the commit of the clone. It reads `.git/HEAD`, then the ref file or `.git/packed-refs`. It uses only zsh file reads and pattern matches, so it starts no process. If the commits differ, it prints:

```
configs: the clone has changes that are not installed. Run ./setup.sh doctor.
```

If the clone or a file is missing, it prints nothing. This check finds the Firefox case. It does not find edits that are not committed, or a remote that is ahead. Doctor finds those.

### Files

| File | Change |
|---|---|
| `setup.sh` | New. Steps, prompt, summary, doctor. |
| `lib/output.sh` | New. `section`, `row`, `note`, `warn`, and `short`, moved from `install.sh`. |
| `install.sh` | Source `lib/output.sh`. Add `copy_files`, `--check`, and the `.mbconfigs` lines. |
| `zsh/greeting.zsh` | The commit check. |
| `tests/setup_test.sh` | New. Fake `chsh`, `gh`, `ssh-keygen`, and `brew` on `PATH`. Answers on stdin. |

## Alternatives

- **chezmoi, nix-darwin, or Ansible.** They do more, but each must be installed and learned first. Each also takes control of the files it manages. The marked-block method already works and leaves Mark's files in his control.
- **Subcommands in `install.sh`.** One file, but it mixes questions and no-question paths in a 600-line bash 3.2 script.
- **Extend `--dry-run` and add no doctor command.** Less code. But `--dry-run` does not show the installed commit or the clone state, and its exit code does not mean "up to date".
- **A one-line `curl | bash` install.** Mark clones by hand (see Decisions), so the setup does not need it.

## Plan

If Mark accepts [0002](0002-ci.md), build it first. Phase 1 changes `install.sh` a lot, and CI checks bash 3.2.

### Phase 1: doctor and greeting (proposed)

1. [ ] Move the output functions to `lib/output.sh`. Move the copy step into `copy_files DIR`. Files: `install.sh`, `lib/output.sh`. Do not change the output. Done when: `tests/install_test.sh` passes, and `./install.sh --dry-run` output in a temp `HOME` is the same before and after. Documents: AGENTS.md (the output rule names `lib/output.sh`).
2. [ ] Write `commit` and `clone` to `.mbconfigs`. Add `install.sh --check`. Files: `install.sh`, `tests/install_test.sh`. Done when: tests pass for a stale file, a generated file with no false report, a module directory that is missing, and each exit code. Documents: README.md (install section), `--help`.
3. [ ] Add `setup.sh doctor` with the checks of each step except `packages`. Files: `setup.sh`, `tests/setup_test.sh`. Done when: doctor exits 0 after an install in a temp `HOME` with fake tools, and 1 when a check fails. Documents: README.md, AGENTS.md (Commands table).
4. [ ] Add the commit check to the greeting. Files: `zsh/greeting.zsh`, `tests/install_test.sh`. Done when: a test prints the line after a new commit in a temp clone, and the check takes less than 1 ms (measure with `$EPOCHREALTIME`). Documents: README.md.

### Phase 2: guided setup (proposed)

1. [ ] Add the step loop, the prompt, `--dry-run`, the summary, and `SKIP_STEPS`. Add the steps `shell`, `configs`, `git`, `ssh`, and `github`. Files: `setup.sh`. Done when: `./setup.sh --dry-run` in a temp `HOME` lists each step and changes nothing.
2. [ ] Tests: each answer (`y`, `n`, `s`, `q`), a step that is done, a second run, and a `sudo` prompt. Command: `tests/setup_test.sh`.
3. [ ] Documents: README.md (a "New machine" section first), AGENTS.md (Commands table, the test command, the rule that `setup.sh` asks before each change), install.conf.example (`SKIP_STEPS`).

### Phase 3: packages (proposed)

1. [ ] Add the `packages` step from [0003](0003-brewfile.md). Waits for Mark to accept 0003.

## Open questions

- Q1: Where does the setup code live? Options: A, a new `setup.sh` that calls `install.sh`, with shared output functions in `lib/`; B, subcommands of `install.sh`. Recommendation: A, because `install.sh` stays a tested, no-question tool, and each file stays a size that is easy to read.
- Q2: What does the greeting show? Options: A, only the commit check (no process starts, less than 1 ms); B, A and also the result of a full doctor run, saved to a file, with a new run in the background when the result is more than one day old. Recommendation: A now. B shows more, such as missing packages, but adds a background job to each shell. Add B later if A does not find enough.
- Q3: Which steps are core? The design has `packages`, `shell`, `configs`, `git`, `ssh`, and `github`. Candidates: macOS settings (`defaults write`), language tools (`uv`, `node`), the Claude Code login, Tailscale. Recommendation: the six steps in the design first. Add each candidate later as its own step.
- Q4: How much of the setup works on Linux? Options: A, all steps on both systems, and on Linux the `packages` step shows the install command only; B, macOS only for now. Recommendation: A. Only the `packages` step depends on the system, and the zsh plugin check already supports dnf, apt, and pacman.

## Decisions

- 2026-12-26: The goal is a tool that Mark clones once on a new machine. He runs the setup script, and it guides him through each core tool. It has a light touch and leaves final control to Mark. (Mark)
- 2026-12-26: Mark clones the repo by hand. There is no `curl | bash` install. (Mark)
- 2026-12-26: Merge 0001 (install status) into this proposal as the doctor command. (Mark)
- 2026-12-26: Proposed.
