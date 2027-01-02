> Archived 2027-01-02. Not current. Current design: [decisions.md](../../decisions.md), "Installer", and the "Choose what to install" section of the [README](../../../README.md).

# 0008: Remember the module choices: a guided module question and an update command

Status: done (2027-01-02). Read when: you change how setup chooses modules, the `configs` step, the saved `install.conf`, or you add an update command.
Context: [overview.md](../../overview.md), "What goes where". Related: [0007](../../proposals/0007-app-configs.md), backlog B2 and B5. History: [0009](0009-module-table.md).

## Problem

Mark wants this flow on each machine: run setup once and choose the modules. Later, pull the repo and run one command that applies the new changes to the modules that he chose. A change to the `ssh-agent` module must not reach a Fedora desktop that never chose it. He can run setup again to change the choices.

The installer has most of this already. It has four gaps.

| Gap | Today | Evidence |
|---|---|---|
| G1: no module question | Modules come from the defaults (`zsh git vim tmux`) or from `--modules`. The guided run asks about the `packages` groups (`BREW_GROUPS`), but not about modules. Each opt-in module needs a flag that Mark must remember. | **Read**: `setup.sh`, `lib/configs.sh`. |
| G2: no update command | "Update" means `git pull` and then `./setup.sh configs`, by hand. The README says so. | **Read**: README, "Install". |
| G3: `--modules` replaces the saved list | `--modules skills` saves a list with only `skills`. The next `./setup.sh configs` installs only `skills`, and the blocks of the other modules are removed. | **Read**: `OVERRIDES` and `write_conf`. **Not tested.** |
| G4: a new default does not reach a saved list | tmux became a default on 2026-12-31. A machine with a saved list does not get it. The README says so. Nothing tells the machine that a module is new. | **Read**: README, "Choose what to install". |

What works today: `install.conf` keeps `MODULES` and the other settings in `MBC_DIR`, and each run reads it. An update touches only the saved modules.

## Goals

- The guided run asks which modules to install, once, and saves the answer.
- One command updates a machine from the repo. It uses the saved choices and asks nothing about modules.
- A run of setup starts from the saved choices. Mark changes them in the question, and the other choices stay.
- A module that is new since the last run is offered once, and is never installed without a yes.

## Non-goals

- A profile for each kind of machine. Backlog B2 decides that after this proposal. The saved `install.conf` is the profile of one machine.
- Automatic updates. Mark runs the command.
- A `git pull` inside setup. Mark pulls the repo by hand (Q2).
- A change to what a module installs. [0007](../../proposals/0007-app-configs.md) covers the app configs.

## Design

### The module question (G1)

The `configs` step asks a question about the modules before it plans the install. It lists each known module with one line of help, and marks the saved choice (or the defaults on the first run). The question preselects only the saved list, or the four default modules on the first run. It never preselects an app module (Q4). For each app module, it shows a hint when it finds the app: `command -v` for the app, and on macOS the folder `/Applications`. A table in `setup.sh` maps each app module to its command and its macOS app name. The hint is text only, so a wrong guess changes nothing. Mark answers with a list, or presses Enter to keep the list. The answer goes to `MODULES` in `install.conf`, as `BREW_GROUPS` does. With no input, the step keeps the saved list and changes nothing.

| Module | Help line in the question |
|---|---|
| `zsh`, `git`, `vim`, `tmux` | Default. Safe on each machine. |
| `ssh` | GitHub key settings. |
| `ssh-agent` | One shared agent. For a Mac that you SSH into. A desktop with its own agent does not need it. Off by default. |
| `ghostty`, `zed`, `vscode` | Copy the app config (see 0007). Choose the apps that the machine has. The question adds a hint, "found on this machine: ...". |
| `skills` | Link the agent skills. |

### The update command (G2)

`./setup.sh update` does these steps, each with the usual question:

1. Show the clone state from the refs that the clone has, with no network. If the clone is behind `origin`, say so and show the command `git pull --ff-only`. Mark runs it (Q2). The command never runs `git pull` or `git fetch`.
2. Run the `configs` step with the saved settings and no module question.
3. Show the modules that are new since the last answer (G4), if there are any. The notice comes under the clone state, and installs nothing.
4. Show the manual steps that remain.

It does not run the other steps. `./setup.sh` still runs all of them. The zsh `update` function in `zsh/os/*.zsh` upgrades system packages. It is another command: `./setup.sh update` has its own path. The README says so.

### Saved choices (G3)

- A run of setup with no `--modules` flag starts from the saved list.
- `--modules LIST` stays an explicit override. It replaces the list for this run. It saves the list, and the output says so.
- A command line option that adds or removes one module is not planned (Q3).

### New modules (G4)

`install.conf` also keeps `MODULES_SEEN`, the known modules when Mark last answered the module question. Phase 1 saves it. The engine compares it with `KNOWN_MODULES`. A module in `KNOWN_MODULES` and not in `MODULES_SEEN` is new. Doctor and `update` show a notice that names it and says to run `./setup.sh configs`. They install nothing and save nothing. The guided run asks the whole question once, because `before_configs` asks when a module is new. Any answer to the question, including Enter, saves `MODULES_SEEN` with each known module, so the notice goes away. Enter keeps the list, so it means no. `--yes` and an input that ends ask nothing, so the notice stays. A machine with no `MODULES_SEEN` has not been asked, so the guided run asks the whole question once, and no notice is needed.

## Alternatives

- Let `update` run `git pull`. Rejected: Mark keeps pulls manual (Q2). This also removes the need to start setup again after a pull changes it.
- Keep the flags and document them. Costs nothing, but each new machine depends on Mark remembering the flags.
- Ask at each run. Rejected: the run would ask the same questions each time, against "remember the answers" in the [overview](../../overview.md).
- Install each module by the detected machine, for example macOS means `ssh-agent`. The headless Mac and a Mac with a keyboard cannot be told apart. Rejected.

## Plan

### Phase 1: the question and the saved list (done)

1. [x] Add the module question to the `configs` step, with a saved default and the hint for the app modules. Make a run with no `--modules` start from the saved list. Files: `setup.sh`, `lib/configs.sh`. Done when: with piped answers, `./setup.sh configs` saves the chosen list; a second run with no input keeps it. Setup asks once, so the question needs a mark that it was answered. The setting `MODULES_SEEN`, planned for phase 3, is that mark: it is empty until the question is answered, and then it holds the known modules. Phase 1 adds it, and phase 3 only uses it. A full run asks when it is empty. The named step (`./setup.sh configs`) always asks. `--modules`, `--set MODULES=...`, `--config`, and `--yes` ask nothing. The question runs inside `run_step`, after the skip checks, so that a skipped step never asks. The help text and the app hints are in `MODULE_INFO` in `lib/modules.sh`, and a test fails if a module is missing there.
2. [x] Tests: the question with answers, the saved list, the list with no input, and `--modules` as an override. Files: `tests/setup_test.sh`, `tests/configs_test.sh`. Command: the two test files, also with `MBC_TEST_BASH=/bin/bash`.
3. [x] Documents: README (New machine, Choose what to install), `install.conf.example`, `planning/overview.md`.

### Phase 2: the update command (done)

1. [x] Add `./setup.sh update`: show the clone state, run the install with the saved list, show the manual steps. Files: `setup.sh`. Done when: in a test clone that is one commit behind its `origin` ref, update says to pull and shows the command; with the clone current, the installed files change only for the saved modules. Built as follows. `update` is a command, like `doctor`. It refuses, with `die`, when `MODULES_SEEN` is empty and no module list was given, because setup did not ask yet. The engine has an action `clone`. It prints the clone state and exits 3 when the clone is behind its upstream, so that `setup.sh` tells "behind" from an error. When the clone is behind, `update` stops with exit 1. Otherwise it runs the `configs` step (`run_step`) with the module question off. `--yes` makes it install with no question. `update` runs no `git pull` and no `git fetch`. A test puts a fake `git` on `PATH` that logs each call, shows that the log is not empty, and shows that it has no pull or fetch. Changing `update` to fetch made that test fail.
2. [x] Tests with a temp clone and a fake `origin`. The tests run no `git pull` and no `git fetch`.
3. [x] Documents: README (Install), the usage text, `AGENTS.md` (Commands).

### Phase 3: new modules (done)

1. [x] Use `MODULES_SEEN` (phase 1 saves it when the question is answered). Show the new modules in doctor and `update`. Files: `lib/configs.sh`, `setup.sh`. Done when: a module added to `KNOWN_MODULES` shows once on a machine with a saved list, and not on a fresh install.
2. [x] Tests, and `install.conf.example` and README. Tests cover: no notice on a machine that saw each module, the notice in doctor and `update`, `update --yes` that installs and saves nothing, the guided run that asks once, the end of the input that saves nothing, Enter that clears the notice, and a fresh machine. Each of the two checks in the code fails a test when it is removed.

## Open questions

None.

## Decisions

- 2027-01-02: A new module is a notice in doctor and `update`, not a question in `update`. The guided run asks the whole question when a module is new. This is less code than a question for each module, and it saves no new state. (Mark, phase 3)

- 2027-01-01: The command is `./setup.sh update`. The zsh `update` function is another command. (Mark, Q1)
- 2027-01-01: `update` does not pull. Mark pulls the repo by hand. `update` says when the clone is behind. (Mark, Q2)
- 2027-01-01: No `--add-module` or `--remove-module` for now. Mark changes the modules in the question. (Mark, Q3)
- 2027-01-01: The first run preselects only the four default modules. The question shows a hint for each app module that it finds. The hint must stay simple: a table of three apps. (Mark, Q4, option c)
- 2027-01-02: A saved module list that names a module that no longer exists does not stop the commands. The engine drops the name and warns, and the next install saves the cleaned list. A name on the command line is still an error. Found in a staff review: a renamed module, or a move between tables (0007 moves Ghostty), would have stopped `doctor` and `update` until Mark edited `install.conf` by hand. (Claude)
- 2027-01-02: Mark accepted the design and all phases. (Mark)
