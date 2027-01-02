> Archived 2027-01-02. Not current. Current design: [decisions.md](../../decisions.md), "Installer", and "Add an installer module" in [AGENTS.md](../../../AGENTS.md).

# 0009: Describe each module in one table, with three mechanisms

Status: done (2027-01-02). Read when: you add or change an installer module, or you change `lib/configs.sh`.
Context: [0007](../../proposals/0007-app-configs.md), [0008](../../proposals/0008-remember-modules.md). The steps of "Add an installer module" are in [AGENTS.md](../../../AGENTS.md).

## Problem

Each module has its own code in `lib/configs.sh`, and its name is in many places. "Add an installer module" in `AGENTS.md` lists seven places to change. Mark wants the repo to set up a machine in a way that repeats, with no bespoke installer for each tool.

| Repeat | Where | Evidence |
|---|---|---|
| The same if/else (`set_block` or `remove_block`) for five modules, differing only in the file, the position, the comment mark, the mode, and the body | `dotfile_blocks` | **Read** |
| The same five `remove_block` calls for uninstall | the uninstall step | **Read** |
| A fixed folder list | `copy_files` (`zsh git vim tmux ssh skills`) | **Read** |
| The module names and help lines, five times | `KNOWN_MODULES`, `usage`, `CONF_KEYS`, `install.conf.example`, the README | **Read** |
| One `app_configs` branch for each app, and a special case for Ghostty | `app_configs` | **Read** |

What is already shared: `set_block`, `remove_block`, `backup`, `write_file`, the marker checks, and `install_app`. `doctor` and `install` run the same code with `DRY_RUN=1`. So the mechanisms exist. The data about each module is in the code, not in one place.

## Goals

- Each module is one row in a table. A new module of a known kind needs a row, a repo folder, and tests. It needs no new engine code.
- There are three mechanisms: **block** (a marked block that points to the fragments: zsh, git, vim, tmux, ssh, and Ghostty by [0007](../../proposals/0007-app-configs.md)), **app** (copy an app config if none exists: Ghostty, Zed, and VS Code today; 0007 makes Zed and VS Code **seeded** and Ghostty a block module), and **link** (skills).
- The table feeds the module list, the help text, the question of [0008](../../proposals/0008-remember-modules.md), its hint for an app, and a check that README and `install.conf.example` list each module.
- No change in behavior. The tests that exist now are the check.

## Non-goals

- A plugin system or a config language. The table is a few lines of shell.
- A change to the steps of `setup.sh` (`packages`, `shell`, `git`, `ssh`, `github`). They already follow one pattern (`check_`, `plan_`, `details_`, `apply_`).
- Code for a tool that does not fit one of the three mechanisms. Such a tool stays its own code until a second one needs it.

## Design

The table is text in `lib/modules.sh`, one line for each module, with fields that a `while IFS='|' read` loop splits. It needs no associative array, so it runs on bash 3.2.

| Field | Used by |
|---|---|
| `name`, `kind` (`block`, `seeded`, `link`) | The module list, the loop in install, uninstall, and check |
| (the folder) | The folder of the repo has the name of the module. `copy_files` installs it. |
| `target` (the setting key, for example `ZSHRC`) | Where the block or the file goes |
| `position`, `comment`, `mode` | `set_block` (block modules) |
| (`block.in`) | The file `NAME/block.in` has the body of the block. `render` replaces `@MBC_DIR@`, `@TARGET@`, and `@SSH_KEY@`. `ssh/config.in` already did this with `@SSH_KEY@`, and now uses the same function. [0007](../../proposals/0007-app-configs.md) adds `@OS@` for Ghostty. |
| `validate` | The name of the syntax check (`zsh -n`, `tmux source-file -n`, ...). This stays tool-specific code. |
| `help`, `app` (the command, and on macOS the app name) | The usage text, the question and the hint of 0008 |

What stays as code: the validators, and two renders that are not the same for each module (`ssh/config.in` and the SSH push include of git). Each of them is one named function that the table points to.

## Alternatives

- Keep the code as it is and keep the list in `AGENTS.md`. Each new module costs about seven edits, and a missed one is found only by reading.
- Generate the code from the table in a build step. Rejected: the repo has no build step.
- Do 0007 and 0008 first, and the table later. It works, but the question of 0008 and the Ghostty module of 0007 would each add a branch that the table then removes.

## Plan

### Phase 1: the block table (accepted)

1. [x] Add `lib/modules.sh` with the five block modules. Make `dotfile_blocks`, the uninstall step, and `copy_files` loop over it. Files: `lib/configs.sh`, `lib/modules.sh`. Not: `setup.sh`. Done when: all tests pass with no change in the tests, with `MBC_TEST_BASH=/bin/bash` too, and `doctor --diff` shows the same output as before on a test home. Checked 2027-01-02: the output of check, a dry run with `--diff`, install, and uninstall on a temp home is the same before and after, apart from the note "uncommitted changes" in the Clone row. `/bin/bash` on this machine is bash 5.3. Bash 3.2 was not tested here. The new code uses only `${!key}`, `declare -F`, here-strings, and `read`, which bash 3.2 has. CI runs the tests with bash 3.2 on macOS.
2. [x] Tests: a module that is in the table and not in the README, `install.conf.example`, the usage text, or the repo fails (`test_each_module_is_in_the_docs_and_the_repo`). A path with `&` or a space keeps its form in each block (`test_block_body_keeps_special_characters`). Files: `tests/configs_test.sh`. A new module with no docs failed six checks when tried.
3. [x] Documents: `AGENTS.md` ("Add an installer module" has the block steps), `planning/decisions.md`.

### Phase 2: the app and link modules (done)

The build order is 0009, 0008, 0007, so the seeded mechanism does not exist yet. This phase moves what exists today. 0007 then changes the kind of each app module in the table. Mark agreed on 2027-01-02.

1. [x] Add `APP_MODULES` (Ghostty, Zed, VS Code: name, the setting of the target file, the file in `apps/`) and the link module `skills` to `lib/modules.sh`. Make `app_configs`, `agent_skills`, the uninstall step, and the folder list of `copy_files` read the tables. The Ghostty check for a file with the old name becomes the function `skip_app_ghostty`. Done when: the tests pass with no change, the output on a temp home is the same as before, and `app_configs` and `link_modules` hold no module name. Checked 2027-01-02: the output of check, install, `--force`, and uninstall is the same as before in three cases (a fresh home; differing Zed and VS Code files, a foreign skill folder, and an old Ghostty file; two skill folders). The tests: 264 passed. A wrong path or setting in a row fails the table test and the existing tests. The link module `skills` has its own fields (the noun and the marker file of an item, and the title of its section) in place of names in the code. `ssh-agent` installs no file, so it stays in `OTHER_MODULES`.
2. [x] Tests: a test for each app module and for `skills` with `install`, `check`, and `uninstall` (the existing tests), and the table test of phase 1 for the new rows. Files: `tests/configs_test.sh`.
3. [x] Documents: `AGENTS.md`, README Layout, `planning/decisions.md`.

## Open questions

None.

## Decisions

- 2027-01-02: Build the table before 0008 and 0007, in the order 0009, 0008, 0007. (Mark, Q1, option a)
- 2027-01-02: The table is a shell file, `lib/modules.sh`. (Mark, Q2, option a)
- 2027-01-02: Mark accepted the design and all phases. (Mark)
