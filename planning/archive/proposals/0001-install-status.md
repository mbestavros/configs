> Archived 2026-12-26. Not current. Current design: [proposals/0004-guided-setup.md](../../proposals/0004-guided-setup.md).

# 0001: Show install status

Status: dropped (2026-12-26). Merged into 0004. Read when: you change how the installer reports what it will change, or what MBC_DIR holds.

## Problem

It is hard to tell if a machine is up to date with the repo. On 2026-12-26, the Firefox override in `zsh/os/darwin.zsh` was committed on 2026-12-04 but was not installed. `./install.sh --dry-run` showed only a `~/.zshrc` block change. It did not show that a file in `~/.config/mbconfigs` was out of date. Finding the cause took a manual `diff -r` between the repo and `~/.config/mbconfigs`, with generated files in mind.

## Goals

- Show in one command if the installed files match the clone.
- List each file in `MBC_DIR` that would change, and each dotfile block that would change.
- Show the commit that was installed, and if the clone is behind its remote.
- Exit with a status code that scripts can use: 0 for up to date, 1 for changes pending.

## Non-goals

- Fetch from the remote automatically. The command reads local state only.
- Show changes outside the mbconfigs blocks in dotfiles.

## Design

Draft:

- Move the "copy files to MBC_DIR" step into a function that writes to a given directory. The install writes to `MBC_DIR`. The status check writes to a temp directory and compares it with `MBC_DIR`. Generated files (`git/gitconfig`, `ssh/config`, `settings.zsh`) then compare correctly.
- Save the installed commit in `MBC_DIR/.mbconfigs`, for example `commit=dda1d87`.
- Output:

  ```
  mbconfigs status

    Install to      ~/.config/mbconfigs
    Installed from  8677523 (2026-12-04)
    Clone           dda1d87, 1 commit ahead of origin/master

  Installed files
    zsh/os/darwin.zsh   out of date
    tmux/               not installed

  Dotfiles
    ~/.zshrc        no change
    ~/.tmux.conf    add the block at the top

  Run ./install.sh to apply.
  ```

## Alternatives

- Add the installed-file check to `--dry-run` and do not add a new flag. This is less code. But `--dry-run` would not show the installed commit or the clone state.

## Plan

1. [ ] Move the copy step into a function. Keep the install output the same.
2. [ ] Add `--status` and the commit record.
3. [ ] Tests: a stale fragment, a generated file, a missing module directory, exit codes.
4. [ ] Docs: README.md install section, `--help`.

## Open questions

- Q1: Use a new `--status` flag, or extend `--dry-run`?
- Q2: Should the zsh greeting warn when the install is out of date? It would run a check in each new shell.

## Decisions

- 2026-12-26: Proposed.
- 2026-12-26: Merge into 0004 as the doctor command. (Mark)
