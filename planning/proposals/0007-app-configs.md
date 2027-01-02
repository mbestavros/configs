# 0007: Two classes of app config: layered Ghostty, and seeded Zed and VS Code

Status: in-progress (2027-01-02). Read when: you change `app_configs` or `install_app` in `lib/configs.sh`, a file in `apps/`, or the app row of the "What goes where" table in [overview.md](../overview.md).
Context: [Fedora audit](../research/2027-01-01-fedora-audit.md), F8 to F12. History: [0009](../archive/proposals/0009-module-table.md), [0008](../archive/proposals/0008-remember-modules.md).

## Problem

The installer copies an app config (Ghostty, Zed, VS Code) only if the target file does not exist. After that, the machine owns the file. [overview.md](../overview.md) states this rule, but no decision records it. `git blame` shows the behavior in the first installer (`403b5bc`, 2026-11-28). Its code comment gives the reason: apps write to their own settings files, so a copy is safer than a link. The overview copied the rule on 2026-12-26 and added "the machine owns it" on 2026-12-31.

The installer has grown since then. The zsh, git, vim, tmux, and ssh modules add a marked block. Each run replaces the block, so these files follow the repo, and Mark's own lines stay outside it. Only the app configs stay frozen. This costs three things.

| Effect | Example |
|---|---|
| Doctor cannot tell a hand edit from a repo update. A file that differs only adds a warning. It never counts as a change, and setup never offers an update. | Zed on Fedora: the local file had one key that the repo lacked. The change moved from the machine to the repo by hand. |
| One file must serve two systems. | The Ghostty macOS and Linux keybinds are comments. Mark uncomments a set by hand. The Fedora file is the repo file with the Linux block uncommented. |
| The installer writes a name that Ghostty reads second. | Ghostty 1.3.1 reads both `config` and `config.ghostty`. It reads `config.ghostty` last, and its values win. **Tested** 2027-01-01 with a temp `XDG_CONFIG_HOME` and `ghostty +show-config`. Mark's Fedora file is `config`. |

Two questions decide what is easy to keep: who else writes the file, and whether the format can hold a separate place for local settings.

| App | Format | Separate local place? | The app writes the file? |
|---|---|---|---|
| Ghostty | `key = value`, `#` comments | Yes. `config-file = path` includes a file. **Tested** 2027-01-01: an absolute path, `~`, and a relative path next to the file work. `?` makes a file optional. An included file loads after the file that names it, in order, and wins. | Not tested. |
| Zed | JSON with comments | No include. **Not tested**; from its docs. | Yes, when the user changes a setting in its window. **Tested** 2027-01-02 (Zed 1.33.0, a copy of the file, `--user-data-dir`): a start and the onboarding screen wrote nothing. A theme change and a font size change wrote only those two values. Zed kept the comments and the layout of the file. **Not tested**: the agent panel and the model picker, extension installs, and a first run that accepts the onboarding choices. The repo file has keys that look app-made (`favorite_models`, `model_parameters`, `anthropic_retention`), and Mark has never used the model picker. Where they came from is not known. |
| VS Code | JSON with comments | No include. **Not tested**; from its docs. | Yes. **Not tested** here. |

So there are two classes. Other programs write some lines of a dotfile too (nvm, cargo, `git config --global`). The marked block already covers that: the repo owns the block, and every other line is Mark's or a tool's.

## Goals

- One recorded rule for each class, and each app config in one class.
- Layered: the repo owns a file or a block, and the user owns a separate place. The repo follows each update with no merge. The user's settings win.
- Seeded: setup copies the file once and remembers the copy. Doctor tells "the repo changed" from "edited on this machine", and shows the diff in both directions. It never changes an edited file.
- Ghostty gets its settings for each OS with no hand edit.

## Non-goals

- A merge of the repo file and a user-edited file. The diff report comes first. Add a merge only if the report shows that Mark does the same manual step again and again. A test on 2027-01-01 with `git merge-file` merged separate lines of the Zed file. It conflicted on adjacent lines in the Ghostty file, and on a re-indented Zed file.
- A template engine or full file management (chezmoi, Ansible). See [provisioning research](../research/2026-12-26-provisioning.md).
- A change to the dotfile modules.
- A split by OS for Zed or VS Code. No setting needs it now.
- A new Ghostty setting for one OS only, such as `macos-option-as-alt`. It would change how Option works on the Mac. Mark decides that on its own.
- A machine-specific setting in the repo, such as a font size that depends on the display.

## Design

### Class 1: layered (Ghostty)

The repo keeps the settings in three files in `apps/ghostty/`: `shared.ghostty`, `darwin.ghostty`, and `linux.ghostty`. The `ghostty` module installs them under `~/.config/mbconfigs/ghostty/`, as the other modules install their fragments. Each install replaces them.

The module is a block module. It makes a marked block in `~/.config/ghostty/config.ghostty` (`GHOSTTY_CONFIG`) with the same `set_block` call that the dotfile modules use. The block points to the fragments:

```
# >>> mbconfigs >>> Managed by mbconfigs setup.sh. Edits in this block are replaced.
config-file = "/home/markb/.config/mbconfigs/ghostty/shared.ghostty"
config-file = "/home/markb/.config/mbconfigs/ghostty/linux.ghostty"
config-file = ?auto/theme.ghostty
config-file = ?config.local
# <<< mbconfigs <<<
```

- The installer picks the OS fragment from `uname -s`, as `VSCODE_SETTINGS` does.
- `config.local` is the last include, so its values win. The installer never writes it. It is the same kind of thing as `~/.zshrc.local`.
- The `auto/theme.ghostty` include is in the block, not in `shared.ghostty`. A relative path in an included file is relative to that file. **Tested** 2027-01-02: in a fragment, the include finds nothing; next to the `auto/` folder, it works. The file holds machine state (`theme = Darkside` on Mark's Fedora desktop), so it does not belong in the repo.
- Ghostty loads the includes after the whole file. A line in `config.ghostty` outside the block is overridden by the repo. The module warns when it finds such a line, and says to move it to `config.local`.

| Part | Lines |
|---|---|
| `shared.ghostty` | `cursor-style`, `maximize`, `font-size`, `shell-integration-features`. |
| `linux.ghostty` | `confirm-close-surface = false` and the six `alt` keybinds. |
| `darwin.ghostty` | `keybind = cmd+shift+r=new_split:right`. |

Doctor checks the fragments and the block exactly, as it checks a dotfile block.

#### Old Ghostty files

Two kinds of old file hold lines outside the block. Ghostty loads the includes after the whole file, so the repo values override these lines, and the lines are lost where both set a key.

- The legacy `config` file. Ghostty reads it before `config.ghostty`. Mark's Fedora desktop has one.
- A `config.ghostty` that the old installer copied in full, before this design. Every machine that installed the `ghostty` module has one, including the Mac. After the block is added, the file holds the block and then the old full copy.

On a machine with one of these files and no `config.local`, setup offers to retire it. It shows each step, and asks once. For a `config.ghostty`, the lines of the old copy that are outside the block are the lines to compare, and the block stays:

1. Compare each setting line of the file with the lines of the fragments and the block. Ignore comments, blank lines, and the spaces at the ends of a line. A line with the same key and another value is a different line.
2. Put the lines that the repo lacks into `config.local`. If there are none, make no `config.local`.
3. For `config`: move it to the backup folder, so that Ghostty no longer reads it. For `config.ghostty`: back it up, and remove the lines that are outside the block, so that only the block stays.

A no keeps the file as it is, and doctor reports it each time. Found in a staff review on 2027-01-02: the first version of this plan covered only `config`. If `config.local` already exists, setup does not write to it. It shows the lines and leaves them for Mark. On Mark's Fedora desktop, the file has 12 setting lines, and the repo holds all of them (checked 2027-01-02). The step makes no `config.local`.

### Class 2: seeded (Zed, VS Code)

The installer copies the repo file when the target is missing. It saves a copy of what it wrote, the seed, in `~/.config/mbconfigs/seeds/NAME`. The seed stays when the installer replaces the fragments. On each run, `install_app` compares the target, the repo file (source), and the seed.

| Target | Source | Meaning | Doctor and install |
|---|---|---|---|
| Missing | any | New | Copy, and save the seed. |
| Equals the source | equals | Up to date | No change. With no seed, save one (adopt the file). |
| Equals the seed | differs | The repo changed. Nobody edited the file. | Count as a change and show the diff. After a yes, replace the file, keep a backup, and save the new seed. |
| Differs from the seed | equals the seed | Edited on this machine | A note with the diff of the seed and the file, "these edits may belong in the repo". No change. |
| Differs from the seed | differs from the seed | Both changed | A warning with both diffs. No change. `--force` replaces the file, with a backup. |
| Differs, and there is no seed | any | Not installed by setup | Treat as edited: a warning and the diff of the file and the source. `--force` replaces it. |

An app that rewrites its file makes the file count as edited, and updates stop until Mark decides. That is the safe failure. The report never writes to the repo. The diff is for Mark to judge, because it can hold machine-specific values, and only Mark knows which file gets a line.

## Alternatives

- Keep the rule and write it in [decisions.md](../decisions.md). Costs nothing, but doctor stays weak.
- A whole-file checksum instead of a seed. It gives the same states, but not the two diffs. A seed costs one small file.
- A merge for the seeded class. See Non-goals.
- The user's settings in `config.ghostty` itself, outside the block. Ghostty loads the includes after the whole file, so the repo values would override them. The user's settings go in `config.local`.
- Ghostty as one file that the installer renders from the shared and OS parts (Q2, option b). It makes a generated file that holds the user's edits, and it needs the seeded logic for a file that the repo can own.
- A link from the app into `~/.config/mbconfigs`. Rejected in 2026-11-28 (the code comment): the apps write to the file.

## Plan

### Phase 1: layered Ghostty (done)

1. [x] Make Ghostty a block module in the table of [0009](../archive/proposals/0009-module-table.md). Move `ghostty` from `APP_MODULES` to `BLOCK_MODULES` (setting `GHOSTTY_CONFIG`, position `top`, comment `#`, mode `644`), and remove `skip_app_ghostty`. The folder of a block module is at the repo root, so move `apps/ghostty/` to `ghostty/`. Split `config.ghostty` into `shared.ghostty`, `darwin.ghostty`, and `linux.ghostty`, and write `ghostty/block.in` with the body above. Add `@OS@` (`darwin` or `linux`, from `uname -s`) to `render`. The module then installs the fragments, and sets the block, with no new engine code. Files: `lib/configs.sh` (`render`), `lib/modules.sh`, `ghostty/`. Not: the Zed and VS Code paths. Done when: with a fake `uname` for Darwin and for Linux, the block names only the fragment for that OS, and `config.local` comes last.
2. [x] The legacy `config` file: the three steps above, after a yes. Done when: for each of the two old files, a test file with one extra line gives a `config.local` with only that line, and a test file with no extra line gives none. In both, the original is in the backup folder, and for `config.ghostty` only the block stays.
3. [x] A check for the Ghostty file: a `ghostty` case in `validate` that runs `ghostty +validate-config --config-file=FILE` when `ghostty` is installed, and passes when it is not. **Tested** 2027-01-02 on Ghostty 1.3.1: it exits 0 for a good file, and 1 with the line and the key for an unknown key. A missing `?` include is not an error, and a missing include with no `?` is not tested. The fragments must be in place before the check, so test the order in `install`. Done when: a fragment with a bad key makes the install restore the old `config.ghostty`.
4. [x] Tests in `tests/configs_test.sh`: both systems, a `config.ghostty` with lines outside the block, uninstall (the block goes, the other lines stay), and the legacy file. A check with the real `ghostty +show-config` (`need ghostty`) that a `config.local` value wins. CI does not install Ghostty, so that check skips there.
5. [x] Documents: `ghostty/README.md`, README (Layout, Install), `install.conf.example`, `planning/overview.md`, `planning/decisions.md`.

Built as follows, with the details that the plan did not say:

- The retire step is `prepare_ghostty`, a `prepare_NAME` hook of the module table, so the engine has no new loop. It runs before the block is set. The one yes of the `configs` step covers it. A no keeps every file as it is, and doctor shows the step each time (as a planned change). There is no separate question.
- A `config.ghostty` is retired only when it has no block. Once the block is there, a line outside it is the user's: setup warns and does not move it.
- The line comparison ignores comments, blank lines, the spaces at the ends of a line, and the spaces round the first `=`. It compares with `shared.ghostty`, the fragment for this OS, and the block.
- `backup` now keeps the first copy of a file in a run. Setup empties the old `config.ghostty`, and the block step then backs up the empty file. It overwrote the good backup. A test found this.
- The module moved in the module table, so the question lists `ghostty` after `ssh`. The order of `MODULE_INFO` must match the order of the modules. `skip_app_NAME` and its hook are gone, because no app module used them.
- **Tested** on a copy of Mark's Fedora legacy file (2027-01-02): setup retired it, made no `config.local`, and a second run changed nothing. `ghostty +show-config` gave the same 351 lines before and after, when the `config-file` lines were left out.
- The test with a real Ghostty skips itself when Ghostty is not installed, with no `need`. CI has no Ghostty, and `MBC_REQUIRE_ALL=1` would make a skip from `need` fail the run.

### Phase 2: seeded Zed and VS Code (accepted)

0. [x] Before the code: find out if Zed rewrites its settings file, and when. Found in a staff review on 2027-01-02. **Tested** the same day with Mark, on a copy of the Fedora file: Zed wrote nothing at start or in the onboarding screen. After a theme change and a font size change in its windows, the file differed in exactly those two values, with its comments and layout kept. The Fedora file is the same as the repo file, and it had not changed since 2026-08-11. Mark has only used Zed on the Fedora desktop. So Zed changes the file only when the user changes a setting in its window, and it changes only that value. An "edited here" report then shows a real change of the user, which is the case that the report is for. The noise that the review feared did not happen, so the six-row table is worth building as planned, and the repo file needs no trim. **Not tested**: the agent panel, and why the three keys above are in the file. Because a change is one value on one line, a 3-way merge would work too (a later option, not part of this phase).
1. [ ] Save the seed, and make `install_app` use the table above for the `zed` and `vscode` rows of `APP_MODULES`. Leave `seeds` out of the installed-files check (the `diff -rq -x backups -x .mbconfigs` line), or doctor reports it as an extra folder. `copy_files` replaces only the folders that it names, so `seeds/` stays. Files: `lib/configs.sh`. Done when: each row of the table shows its result in a test.
2. [ ] Tests in `tests/configs_test.sh`: the six rows, `--force` with a backup, the adopt rule, and uninstall (the seed goes, the user's file stays). Command: `tests/configs_test.sh`, also with `MBC_TEST_BASH=/bin/bash`.
3. [ ] Documents: `planning/overview.md` (the rule and the app row), `planning/decisions.md`, README (Install, Check this machine), `apps/zed/README.md`, `apps/vscode/README.md`.

## Open questions

None.

## Decisions

- 2027-01-01: App configs fall in two classes. Layered: the repo owns a file or a block, the user owns a separate place, and the user's values win (the dotfiles and Ghostty). Seeded: the app writes the file, so setup copies it once, remembers the copy, reports drift in both directions, and changes an edited file only on `--force` (Zed and VS Code). There is no merge for now. (Mark, Q1)
- 2027-01-02: The repo part of Ghostty reaches the app through a marked block that includes the fragments. It is not one rendered file. (Mark, Q2)
- 2027-01-02: Setup retires a legacy Ghostty `config` file after a yes. It keeps only the lines that the repo lacks, in `config.local`, and moves the file to the backup folder. It does not rename the file, because a copy of each repo value would pin it. (Mark, Q3, option d)
- 2027-01-02: The build order is 0009, then 0008, then 0007. 0007 phase 1 uses the module table. (Mark, 0009 Q1)
- 2027-01-02: Mark accepted the design and all phases. (Mark)
