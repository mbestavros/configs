# 0008: Remember the module choices: a guided module question and an update command

Status: proposed (2027-01-01). Read when: you change how setup chooses modules, the `configs` step, the saved `install.conf`, or you add an update command.
Context: [overview.md](../overview.md), "What goes where". Related: [0007](0007-app-configs.md), backlog B2 and B5.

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
- A change to what a module installs. [0007](0007-app-configs.md) covers the app configs.

## Design

### The module question (G1)

The `configs` step asks a question about the modules before it plans the install. It lists each known module with one line of help, and marks the saved choice (or the defaults on the first run). Mark answers with a list, or presses Enter to keep the list. The answer goes to `MODULES` in `install.conf`, as `BREW_GROUPS` does. With no input, the step keeps the saved list and changes nothing.

| Module | Help line in the question |
|---|---|
| `zsh`, `git`, `vim`, `tmux` | Default. Safe on each machine. |
| `ssh` | GitHub key settings. |
| `ssh-agent` | One shared agent. For a Mac that you SSH into. A desktop with its own agent does not need it. Off by default. |
| `ghostty`, `zed`, `vscode` | Copy the app config (see 0007). Choose the apps that the machine has. |
| `skills` | Link the agent skills. |

### The update command (G2)

`./setup.sh update` does these steps, each with the usual question:

1. Show the clone state. If the clone is behind `origin`, run `git pull --ff-only` after a yes (Q2). Stop with a message if the pull cannot fast-forward.
2. Run the `configs` step with the saved settings and no module question.
3. Show the modules that are new since the last run (G4), if there are any.
4. Show the manual steps that remain.

It does not run the other steps. `./setup.sh` still runs all of them. The name must not clash with the `update` function in `zsh/os/*.zsh`, which upgrades system packages (Q1).

### Saved choices (G3)

- A run of setup with no `--modules` flag starts from the saved list.
- `--modules LIST` stays an explicit override. It replaces the list for this run. It saves the list, and the output says so.
- A command line that adds or removes one module is a separate option (Q3).

### New modules (G4)

`install.conf` also keeps `MODULES_SEEN`, the known modules at the last run. The engine compares it with `KNOWN_MODULES`. A module in `KNOWN_MODULES` and not in `MODULES_SEEN` is new. Doctor and `update` list it and show the question. A no keeps it out, and it is not offered again after `MODULES_SEEN` is saved. A machine with no `MODULES_SEEN` (an older install) treats the modules that are not in its list as seen, so that it does not get a burst of questions.

## Alternatives

- Keep the flags and document them. Costs nothing, but each new machine depends on Mark remembering the flags.
- Ask at each run. Rejected: the run would ask the same questions each time, against "remember the answers" in the [overview](../overview.md).
- Install each module by the detected machine, for example macOS means `ssh-agent`. The headless Mac and a Mac with a keyboard cannot be told apart. Rejected.

## Plan

### Phase 1: the question and the saved list (proposed)

1. [ ] Add the module question to the `configs` step, with a saved default. Make a run with no `--modules` start from the saved list. Files: `setup.sh`, `lib/configs.sh`. Done when: with piped answers, `./setup.sh configs` saves the chosen list; a second run with no input keeps it.
2. [ ] Tests: the question with answers, the saved list, the list with no input, and `--modules` as an override. Files: `tests/setup_test.sh`, `tests/configs_test.sh`. Command: the two test files, also with `MBC_TEST_BASH=/bin/bash`.
3. [ ] Documents: README (New machine, Choose what to install), `install.conf.example`, `planning/overview.md`.

### Phase 2: the update command (proposed)

1. [ ] Add `./setup.sh update` (name by Q1): pull after a yes (Q2), run the install with the saved list, show the manual steps. Files: `setup.sh`. Done when: a test clone that is one commit behind gets that commit, and the installed files change only for the saved modules.
2. [ ] Tests with a temp clone and a fake `origin`. The test never runs `git pull` in the real repo.
3. [ ] Documents: README (Install), the usage text, `AGENTS.md` (Commands).

### Phase 3: new modules (proposed)

1. [ ] Save `MODULES_SEEN`. Show the new modules in doctor and `update`. Files: `lib/configs.sh`, `setup.sh`. Done when: a module added to `KNOWN_MODULES` shows once on a machine with a saved list, and not on a fresh install.
2. [ ] Tests, and `install.conf.example` and README.

## Open questions

- Q1: What is the command called? Options: `./setup.sh update`; `./setup.sh sync`; `./setup.sh upgrade`. Recommendation: `update`, because Mark thinks of it that way. The zsh `update` function is another namespace, and the README gets a note about it.
- Q2: Does `update` run `git pull`? Options: a) pull with `--ff-only` after a yes; b) never pull, and tell Mark to pull. Recommendation: a, because one command is the goal. It stops on a local change in the clone or a diverged branch.
- Q3: How does Mark add or remove one module without listing all of them? Options: a) run setup and use the question; b) also add `--add-module NAME` and `--remove-module NAME`. Recommendation: a for now, because the question covers it.
- Q4: Does the first-run question preselect only the four default modules? Options: a) yes; b) also preselect the app modules whose app is installed (Ghostty, Zed, VS Code). Recommendation: a, because the defaults must be safe on each machine.

## Decisions

None yet.
