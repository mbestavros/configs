# 0007: Decide who owns an app config, and make Ghostty OS-specific

Status: proposed (2027-01-01). Read when: you change `app_configs` or `install_app` in `lib/configs.sh`, a file in `apps/`, or the app row of the "What goes where" table in [overview.md](../overview.md).
Context: [Fedora audit](../research/2027-01-01-fedora-audit.md), F8 to F12.

## Problem

The installer copies an app config (Ghostty, Zed, VS Code) only if the target file does not exist. After that, the machine owns the file. [overview.md](../overview.md) states this rule, but no decision records it. `git blame` shows the behavior in the first installer (`403b5bc`, 2026-11-28). Its code comment gives the reason: apps write to their own settings files, so a copy is safer than a link. The overview copied the rule on 2026-12-26 and added "the machine owns it" on 2026-12-31.

The installer has grown since then. The zsh, git, vim, tmux, and ssh modules add a marked block. Each run replaces the block, so these files follow the repo. Only the app configs stay frozen. This costs three things.

| Effect | Example |
|---|---|
| Doctor cannot tell a hand edit from a repo update. A file that differs only adds a warning. It never counts as a change, and setup never offers an update. | Zed on Fedora: the local file had one key that the repo lacked. The change moved from the machine to the repo by hand. |
| One file must serve two systems. | The Ghostty macOS and Linux keybinds are comments. Mark uncomments a set by hand. The Fedora file is the repo file with the Linux block uncommented. |
| The target name can differ from the name that the app reads. | Ghostty 1.3.1 on Fedora reads `~/.config/ghostty/config`. The installer writes `config.ghostty`, and it skips with a warning when the old name exists. |

Each app differs in what the file allows.

| App | Format | Include or marked block? | The app rewrites the file? |
|---|---|---|---|
| Ghostty | `key = value`, `#` comments | Yes. `config-file = ?path` includes a file. A marked block in comments works too. | Not tested. |
| Zed | JSON with comments | No include. **Not tested**, from its docs. | Yes, on a change in the UI. **Not tested** here. The file has mode 600. |
| VS Code | JSON with comments | No include. **Not tested**, from its docs. | Yes, on a change in the UI. **Not tested** here. |

So the marked block that works for the dotfiles works only for Ghostty.

## Goals

- One recorded rule for the ownership of each app config.
- Doctor and the install tell "the repo changed" from "edited on this machine".
- A file that nobody edited follows the repo. A file that Mark edited stays as it is, until Mark says `--force`.
- Ghostty gets its settings for each OS with no hand edit.

## Non-goals

- A template engine or full file management (chezmoi, Ansible). See [provisioning research](../research/2026-12-26-provisioning.md).
- A change to the dotfile modules.
- A split by OS for Zed or VS Code. No setting needs it now. The Ghostty mechanism can serve them later.
- A new Ghostty setting for one OS only, such as `macos-option-as-alt`. It would change how Option works on the Mac. Mark decides that on its own.

## Design

### Ownership (Q1)

Setup records what it installed. When it copies an app config, it saves the checksum of the written file in `~/.config/mbconfigs/.mbconfigs`, next to the commit. On each run, `install_app` compares three files: the target, the repo source, and the recorded checksum.

| Target | Repo source | Meaning | Doctor and install |
|---|---|---|---|
| Missing | any | New | Copy. |
| Equals source | equals | Up to date | No change. |
| Equals the record | differs | The repo changed. Nobody edited the file. | Count as a change. Show the diff. After a yes, replace the file and keep a backup. |
| Differs from the record, or no record | any | Edited on this machine, or not installed by setup | Warn only. `--force` replaces it, with a backup. |

This keeps "the machine owns an edited file". It makes an unedited file follow the repo. It works for Ghostty, Zed, and VS Code with no include mechanism. The record is part of `.mbconfigs`, which the engine already owns.

### Ghostty by OS (Q2)

The repo keeps three files in `apps/ghostty/`: `config.ghostty` (shared), `config.darwin.ghostty`, and `config.linux.ghostty`. The installer writes the shared file, then the file for the OS (from `uname -s`, as `VSCODE_SETTINGS` does). The written file is one complete config. The record from Q1 holds its checksum. This is the same kind of render as `ssh/config.in`.

| Option | Installed result | Update from the repo | Doctor | Cost |
|---|---|---|---|---|
| A: render at install | One file | Yes, with Q1 | Exact, with Q1 | Small change in `app_configs`. |
| B: include | A main file, plus an OS file that a `config-file = ?` line names | The OS file only | Exact for the OS file only | The main file still copies once. The `config-file` line must be added to the file. |
| B': marked block | Mark's own file, plus a block that includes shared and OS files under `~/.config/mbconfigs/` | Yes | Exact | Ghostty loads an included file after the whole main file. So repo values override local values. The dotfile modules work the other way. Ghostty then follows the repo like the shell does. |
| C: keep as is | One file, with comments | No | Weak | None. Each new Linux machine needs a hand edit. |

Recommendation: A with Q1. It keeps one rule for the three app configs, and one installed file that Ghostty reads without help.

Content of the new files, from the Fedora file and the repo:

| File | Lines |
|---|---|
| `config.ghostty` | `cursor-style`, `maximize`, `font-size`, `config-file = ?auto/theme.ghostty`, `shell-integration-features`. |
| `config.darwin.ghostty` | `keybind = cmd+shift+r=new_split:right` (commented today). |
| `config.linux.ghostty` | `confirm-close-surface = false` and the six `alt` keybinds. |

### File name (Q3)

| Option | Effect |
|---|---|
| a: use the existing old-name file | If `config.ghostty` is missing and `config` exists, `config` is the target. With Q1, it has no record, so it counts as edited: a warning, and `--force` replaces it with a backup. |
| b: keep the warning | As today. Mark sets `GHOSTTY_CONFIG` or moves the file. |
| c: write `config.ghostty` next to it | Works only if Ghostty reads both names. **Not tested.** |

## Alternatives

- Keep the rule and write it in [decisions.md](../decisions.md) (Q1 option 1). It costs nothing, but the weak doctor stays.
- A link from the app into `~/.config/mbconfigs`. Rejected in 2026-11-28 (the code comment): the apps write to the file.
- Marked block for Ghostty only (B'). It splits the rule by app, and it changes the order that decides which value wins.

## Plan

### Phase 1: ownership record (proposed)

1. [ ] Record the checksum of each copied app config in `.mbconfigs`. Make `install_app` use the table above. Files: `lib/configs.sh`. Not: `setup.sh`. Done when: a copied file shows "no change"; after a repo change, the same file shows an update; after an edit, it shows a warning only.
2. [ ] Tests in `tests/configs_test.sh`: the four table rows, `--force` with a backup, and an uninstall that keeps the file. Command: `tests/configs_test.sh`, and with `MBC_TEST_BASH=/bin/bash`.
3. [ ] Documents: `planning/overview.md` (the rule and the app row), `planning/decisions.md` (the rule, with the date), `README.md` (Install, Check this machine), each `apps/*/README.md`.

### Phase 2: Ghostty by OS (proposed)

1. [ ] Split `apps/ghostty/config.ghostty`. Render it from the shared file and the OS file. Apply Q3. Files: `lib/configs.sh`, `apps/ghostty/`. Not: the Zed and VS Code paths. Done when: with a fake `uname` for Darwin and for Linux, the rendered file has only the lines for that OS.
2. [ ] Tests in `tests/configs_test.sh`: both systems, the legacy file name, and the update flow from phase 1.
3. [ ] Documents: `apps/ghostty/README.md` (remove the uncomment step), README Layout, `planning/overview.md`.

## Open questions

- Q1: Who owns an app config? Options: 1) keep copy-once and record it in decisions; 2) record the installed checksum, so an unedited file follows the repo; 3) as 2, but Ghostty uses a marked block (B'). Recommendation: 2, because it gives doctor real information, it works for all three apps, and it keeps an edited file safe.
- Q2: How does Ghostty get OS settings? Options: A, B, B', C (see the table). Recommendation: A, with Q1 option 2.
- Q3: What happens to an old-name `config` file? Options: a, b, c (see the table). Recommendation: a, because Ghostty 1.3.1 on Fedora reads that file now, and a tool that writes a second file beside it might change the result.

## Decisions

None yet.
