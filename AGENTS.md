# Agent guide: configs

This repo holds shared configs for zsh, git, vim, tmux, ssh, and some apps. `install.sh` copies them to `~/.config/mbconfigs` and adds a marked block to each dotfile. See README.md for the layout and install options.

## Commands

| Task | Command |
|---|---|
| Run the tests | `tests/install_test.sh` |
| Preview an install | `./install.sh --dry-run --diff` |
| Check shell syntax | `bash -n install.sh` |

The tests use a temporary `HOME`. They do not change the real dotfiles.

## Safety

- `./install.sh` without `--dry-run` changes the real dotfiles on this machine. Run it only when the user asks. Otherwise, show the `--dry-run` output and give the command.
- Do not edit files in `~/.config/mbconfigs`. The installer replaces them on each run. Change the repo and reinstall.
- A tmux check or test must not start a server on the user's default socket. Use `tmux -S` with a path in a temp directory, and remove it after.

## Code rules

- `install.sh` must run on macOS `/bin/bash` 3.2. Do not use `declare -A`, `mapfile`, `${var,,}`, or `local -n`.
- Match the style of the file you change. Keep comments short. Do not add obvious comments.
- Add or update a test in `tests/install_test.sh` for each change in behavior.
- Installer output uses `section`, `row`, `note`, and `warn`. Do not print with `echo`.

### Add an installer module

Update each of these places. Use the `tmux` module as an example.

1. `install.sh`: `KNOWN_MODULES`, the `usage` text, and the defaults.
2. `install.sh`: `CONF_KEYS` and `PATH_KEYS` for a new path setting. Add the key to the quote check if it goes into a dotfile.
3. `install.sh`: a case in `validate` for the new file type.
4. `install.sh`: the directory list in the copy step, the `set_block` or `install_app` call, and the `remove_block` call in the uninstall step.
5. `install.conf.example`: the module and its settings.
6. `README.md`: the module lists and the Layout table.
7. `tests/install_test.sh`: install, override, and uninstall tests.

### Agent skills

Skills in `skills/` must work with any agent that reads the Agent Skills format.

- Use only `name` and `description` in the `SKILL.md` front matter. `name` must match the folder name.
- Do not name the tools or commands of one agent. Write "read the file" or "run the tests".
- Refer to other files of the skill by a path relative to `SKILL.md`.

## Planning

Plans for features and designs are in `planning/`. Read `planning/README.md` before you change any file there.

- Before you start a feature, look for its item in `planning/`. Follow its Design and Plan sections. If the work must differ from the design, stop and ask the user.
- Do not start work on an item with status `proposed`. The user must agree to the design first. Then set the status to `accepted`.
- When you start work, set the status to `in-progress`. Check off each Plan step in the same commit as the work.
- When the work is merged, set the status to `done`.
- Record each design decision in the item's Decisions section, with the date.
- Update the Items table in `planning/README.md` in the same commit as each status change.
- Do not propose an idea from the Not planned table again unless the reason no longer applies.

## Writing

Write docs, plans, and commit messages in Simplified Technical English (ASD-STE100): short sentences, active voice, one word for one meaning. Commit subjects use the imperative and are under 72 characters.
