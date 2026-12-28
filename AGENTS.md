# Agent guide: configs

This repo holds shared configs for zsh, git, vim, tmux, ssh, and some apps. `./setup.sh` is the only entry point. `./setup.sh configs` copies them to `~/.config/mbconfigs` and adds a marked block to each dotfile. See README.md for the layout and the options.

## Commands

| Task | Command |
|---|---|
| Run the tests | `tests/configs_test.sh`, `tests/setup_test.sh`, and `tests/prompt_test.sh` |
| Check this machine | `./setup.sh doctor` |
| Guided setup, with no changes | `./setup.sh </dev/null` |
| Preview an install | `./setup.sh doctor --diff`, with the settings options for other settings |
| Check shell syntax | `bash -n setup.sh lib/*.sh` |
| Lint the scripts | `shellcheck setup.sh lib/*.sh tests/*.sh` |
| Test with macOS bash 3.2 | `MBC_TEST_BASH=/bin/bash tests/configs_test.sh` (and the other test files) |
| Test with macOS Python 3.9 | `MBC_TEST_PYTHON=/usr/bin/python3 tests/prompt_test.sh` |
| Preview the prompt | Edit `zsh/oh-my-posh.json`, then run `tools/prompt.py </dev/null` (or `tools/prompt.py FILE </dev/null` for a draft) |

The tests use a temporary `HOME`. They do not change the real dotfiles.

- The shared test helpers are in `tests/lib.sh`.
- A test prints `skip:` when a tool that it needs is missing. Use `need TOOL` in a new test that needs a tool.
- If `shellcheck` is not installed, run it with `uvx --from shellcheck-py shellcheck`.
- CI (`.github/workflows/test.yml`) runs the lint and the tests with `MBC_REQUIRE_ALL=1`. A new tool that the tests need must be installed in the workflow.
- shellcheck must report no findings. Suppress a finding only when the code is correct, with a `# shellcheck disable=` line and a short reason.

## Safety

- `./setup.sh` changes this machine after each yes: the Homebrew packages, the login shell, the dotfiles, the git config, the SSH key, and the GitHub login. Run it only with `</dev/null` unless the user asks. `./setup.sh configs --yes` and `./setup.sh uninstall --yes` change the real dotfiles with no question. Run them only when the user asks. Otherwise, show the preview output and give the command. With `</dev/null`, setup answers no to each question and changes nothing.
- Do not edit files in `~/.config/mbconfigs`. The installer replaces them on each run. Change the repo and reinstall.
- `zsh/oh-my-posh.json` is the source of the prompt. Edit it by hand. Keep the Nerd Font glyphs as `\uXXXX` escapes. `tests/prompt_test.sh` checks that it renders. oh-my-posh does not fail on a file that it cannot parse: it shows its default prompt with `CONFIG PARSE ERROR`.
- A tmux check or test must not start a server on the user's default socket. Use `tmux -S` with a path in a temp directory, and remove it after.

## Code rules

- `setup.sh` and `lib/` must run on macOS `/bin/bash` 3.2. Do not use `declare -A`, `mapfile`, `${var,,}`, or `local -n`.
- `tools/prompt.py` must run on Python 3.9, the `/usr/bin/python3` of the macOS Command Line Tools. It uses only the standard library. Shell startup never runs it.
- Match the style of the file you change. Keep comments short. Do not add obvious comments.
- Add or update a test in `tests/` for each change in behavior.
- Output uses `section`, `row`, `note`, and `warn` from `lib/output.sh`. Do not print with `echo`.
- `lib/configs.sh` is the config engine. It never asks a question. `setup.sh` runs it as a separate process and asks before each change.
- A setup step has `check_`, `plan_`, `details_`, and `apply_` functions in `setup.sh`. `check_` reads state only. `apply_` runs only after a yes. Ask a second time before each `sudo` command.
- A test of a setup step uses the fakes in `tests/setup_test.sh`. A test must never run the real `chsh`, `ssh-keygen`, `gh auth login`, `brew bundle install`, or `sudo`. `setup_sh` in `tests/lib.sh` gives an empty input when the test does not pipe answers.
- The prerequisites (tools that Mark installs by hand) are in `prereqs` and `prereq_info` in `setup.sh`. Add a tool there only if no package manager in the repo lists can install it. Setup links to the install page and never runs an installer.
- A Brewfile sees only `HOMEBREW_*` variables. Setup passes the groups in `HOMEBREW_MBC_GROUPS`.

### Add an installer module

Update each of these places. Use the `tmux` module as an example.

1. `lib/configs.sh`: `KNOWN_MODULES` and the defaults. `setup.sh`: the module list in the `usage` text.
2. `lib/configs.sh`: `CONF_KEYS` and `PATH_KEYS` for a new path setting. Add the key to the quote check if it goes into a dotfile.
3. `lib/configs.sh`: a case in `validate` for the new file type.
4. `lib/configs.sh`: the directory list in `copy_files`, the `set_block` or `install_app` call, and the `remove_block` call in the uninstall step.
5. `install.conf.example`: the module and its settings.
6. `README.md`: the module lists and the Layout table.
7. `tests/configs_test.sh`: install, override, and uninstall tests.

### Agent skills

Skills in `skills/` must work with any agent that reads the Agent Skills format.

- Use only `name` and `description` in the `SKILL.md` front matter. `name` must match the folder name.
- Do not name the tools or commands of one agent. Write "read the file" or "run the tests".
- Refer to other files of the skill by a path relative to `SKILL.md`.

## Planning

Plans, designs, and decisions are in `planning/`. They follow the planning-workflow skill. If your agent cannot load skills, read `skills/planning-workflow/SKILL.md`.

- Before you change code, read `planning/README.md`. It says which documents to read.
- Do not read `planning/archive/` unless you need history.
- Do not start a proposal that Mark has not accepted.
- Update the planning documents in the same commit as the change.

## Writing

Write docs, plans, and commit messages in Simplified Technical English (ASD-STE100): short sentences, active voice, one word for one meaning. Commit subjects use the imperative and are under 72 characters.
