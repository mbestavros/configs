# 0005: Edit the prompt with a tool and an answers file

Status: proposed (2026-12-27). Read when: you change the zsh prompt, `zsh/oh-my-posh.json`, or the prompt tool.
Context: the prompt in the repo [README.md](../../README.md#prompt) and [decisions.md](../decisions.md#zsh-module).
Research: [2026-12-26-prompt.md](../research/2026-12-26-prompt.md), section 8: Mark's prompt and the picker.

## Problem

Mark chose his prompt with a picker on 2026-12-27. The picker is a research file, `planning/research/2026-12-27-prompt-picker.py`. It is not part of setup.

- The picker writes to `~/.cache/mbconfigs-prompt/omp-choice.json`. An agent copied that file to `zsh/oh-my-posh.json` by hand.
- The picker builds a new config from the answers. It cannot read `zsh/oh-my-posh.json` and change one choice.
- The answers are in the cache of one Mac, not in the repo. Another machine starts from the defaults.
- The cached answers are already wrong. They have `frame=none`, but the repo config has a left frame. The answers with `frame=left` build the repo config byte for byte. **Tested** 2026-12-27: the `build()` and `dumps()` functions of the picker, run on `~/.cache/mbconfigs-prompt/answers.json`, with `frame` set to `none` and then to `left`, compared with `zsh/oh-my-posh.json`.
- To change the prompt now, Mark must run a research script, copy a file, and run `./setup.sh configs`.

## Goals

- `./setup.sh prompt` changes Mark's prompt with the questions and the previews of the picker.
- An answers file in the repo is the source of the prompt. `zsh/oh-my-posh.json` is built from it.
- The tool shows the diff and asks before it writes. It keeps a backup.
- The tool finds a hand edit of `zsh/oh-my-posh.json` and does not overwrite it with no question.
- Doctor and CI report when the config and the answers do not match.

## Non-goals

- Edit any oh-my-posh config. The tool edits only the config that it builds. See Alternatives.
- Edit the installed copy in `MBC_DIR`. The installer replaces it on each run (AGENTS.md).
- Commit or push. The tool shows `git diff` and Mark commits.
- A prompt for each machine. Mark uses one prompt on all machines. Add it later with a path setting if needed.
- Install oh-my-posh or Python. The prerequisite check and the `packages` step do that now.

## Design

### Files

| File | Change |
|---|---|
| `tools/prompt.py` | New. The picker, moved from `planning/research/` and changed as below. `copy_files` does not copy `tools/`. |
| `zsh/oh-my-posh.answers.json` | New. The answers. The source of the prompt. |
| `zsh/oh-my-posh.json` | Built from the answers. The header says so (see below). |
| `planning/research/2026-12-27-prompt-picker.py` | Removed. The research text links to `tools/prompt.py`. |
| `planning/research/2026-12-27-prompt-shell.sh` | Moved to `tools/prompt-shell.sh`. The tool uses it for a preview in a live shell. |

The installer copies the whole `zsh/` folder, so the answers file also goes to `MBC_DIR`. Nothing reads it there. This is harmless.

### Answers file

```json
{
  "version": 1,
  "answers": {"style": "rainbow", "charset": "nerd", "sep": "slanted", "frame": "left", "...": "..."}
}
```

- It has a value for each question, also for questions that the conditions skip. The build is then the same on each machine.
- `version` is the format of the file, not of oh-my-posh. A change to the meaning of a key increases it.
- The tool rejects an unknown key or value, and names it.
- The gallery filters (`filter` in the cached answers) stay in the cache. They are not part of the prompt.

### Header in the config

oh-my-posh JSON has no comments. The tool adds a top-level key that oh-my-posh ignores:

```json
"mbconfigs": "Built by tools/prompt.py from zsh/oh-my-posh.answers.json. Run ./setup.sh prompt to change it."
```

Step 1 tests that oh-my-posh accepts the key (`oh-my-posh config export`). If it does not, use the `$schema` line only and put the note in the README.

### Command

`./setup.sh prompt` runs `python3 -I tools/prompt.py` with the repo path. It cannot go with other steps or commands, like `doctor`. If `python3` or `oh-my-posh` is missing, it says so with `warn` and exits 1.

The tool:

1. Reads the answers file and builds the config.
2. Compares the result with `zsh/oh-my-posh.json`. If they differ, the file has a hand edit. It shows the diff and asks: `[o]verwrite with the answers, [q]uit`. The default is quit.
3. Shows a menu: `[1] Change one choice`, `[2] Go through all choices`, `[3] Browse the bundled themes`, `[4] Try in a live shell`, `[q] Quit`.
   - "Change one choice" lists each question with its current value. Mark picks one, and the tool shows the options of that question as rendered prompts, as the picker does now.
   - "Go through all choices" is the picker wizard, with the answers file as the start.
   - "Browse the bundled themes" is the picker gallery. See Q1.
   - "Try in a live shell" runs `tools/prompt-shell.sh` with the new config in a temp file.
4. After each change, shows the new prompt. Mark can make more changes before step 5.
5. On quit, if the answers changed: shows the diff of `zsh/oh-my-posh.json`, and asks `Write zsh/oh-my-posh.json and the answers? [y/N]`. It copies the two files to `<file>.bak` first.
6. After a write, prints `git diff --stat` for the two files, and the next commands: `./setup.sh configs` and `exec zsh`. See Q2.

Output follows the style of `lib/output.sh`: the same section headers, rows, notes, and warnings. The tool cannot source the shell file, so it has small Python functions that print the same format.

### Options for scripts and tests

| Option | Effect |
|---|---|
| `--check` | Build from the answers and compare with `zsh/oh-my-posh.json`. Exit 0 if they match, 1 if not. No questions, no oh-my-posh needed. |
| `--print` | Print the built config to stdout. No questions, no oh-my-posh needed. |
| `--set KEY=VALUE` | Change one answer with no menu. Can repeat. Then step 5 as usual. Previews are not shown. |
| `--repo DIR` | The repo root. `setup.sh` passes it. Tests pass a temp copy. |

`build()` must not need oh-my-posh. Only the previews and the gallery run it.

### Doctor

`prompt_report` in `lib/configs.sh` runs `python3 -I tools/prompt.py --check` when `python3` is on `PATH`. If the check fails, it prints `warn "zsh/oh-my-posh.json does not match zsh/oh-my-posh.answers.json. Run ./setup.sh prompt."`. Doctor does not fail on it. If `python3` is missing, doctor skips the check with no output.

### Python version

The tool must run on Python 3.9, the `/usr/bin/python3` of the Command Line Tools on macOS (**Measured**, 2026-12-27: 3.9.6). Do not use `match`, `X | Y` types, or other features newer than 3.9. On Fedora, `python3` is part of the base system (not tested).

Shell startup does not run the tool. `setup.sh` stays on bash 3.2. It only starts `python3`.

## Alternatives

- **Edit any oh-my-posh config.** Parse the JSON and change only the fields of a choice. Hand edits and bundled themes survive. But each choice changes many fields in many segments, and the format changes with oh-my-posh releases. The tool would be much larger and easier to break. Not chosen.
- **Keep the JSON as the source and read the answers back with `features()`.** `features()` reads only the main traits. For example, it cannot tell the icon or flow choices. Not chosen.
- **Write the tool in bash.** The previews need JSON and string work that bash 3.2 does badly. Python is on each target system. Not chosen.
- **Keep the picker as research.** Each change then needs the manual copy that caused the stale answers. Not chosen.

## Plan

### Phase 1: the tool (proposed)

1. [ ] Move the picker and the test shell to `tools/`. Add the answers file with Mark's answers (`frame=left`), and the header key. Add `--repo`, `--check`, and `--print`. Files: `tools/prompt.py`, `tools/prompt-shell.sh`, `zsh/oh-my-posh.answers.json`, `zsh/oh-my-posh.json`. Not: `lib/`, `setup.sh`. Done when: `python3 -I tools/prompt.py --check` exits 0, and the only change in `zsh/oh-my-posh.json` is the header key.
2. [ ] Add the menu, "Change one choice", the hand-edit check, the backup, and `--set`. Files: `tools/prompt.py`. Done when: a test changes `time` with `--set`, answers `y`, and the two files in the temp repo change. A second test edits the JSON by hand and checks that the tool quits with no write.
3. [ ] Add `./setup.sh prompt` and the doctor check. Files: `setup.sh` (usage, the command parser, the command), `lib/configs.sh` (`prompt_report`). Done when: `./setup.sh prompt </dev/null` changes nothing, and `./setup.sh doctor` warns after a hand edit in a temp repo.
4. [ ] Tests: a new `tests/prompt_test.sh` with `tests/lib.sh`, `need python3`. Cover `--check`, `--print`, `--set`, the hand-edit check, the backup, and the doctor warning. CI: add the new test file, `python3 -m py_compile tools/prompt.py`, and a run of the tests with `/usr/bin/python3` on the macOS runner. Command: `tests/prompt_test.sh`.
5. [ ] Documents: README.md (the Prompt section, the commands, the Layout table), AGENTS.md (the commands table, and a rule: change the prompt with the tool, not by hand), the prompt research (section 8 links to `tools/`), decisions.md (the answers file is the source of the prompt), `planning/README.md`.

## Open questions

- Q1: What does the theme gallery do? A theme cannot be written as answers. Options:
  A. Browse only. Show the themes, write nothing.
  B. Write the theme to `zsh/oh-my-posh.json` and delete the answers file. The tool can then not edit the prompt until Mark builds one again.
  C. Remove the gallery.
  Recommendation: A. It keeps one source for the prompt, and the gallery still gives ideas.
- Q2: After a write, does the tool run the configs step? Options:
  A. Print `./setup.sh configs` and `exec zsh`. Mark runs them.
  B. Ask, then run `./setup.sh configs` (which asks again).
  Recommendation: A. The tool changes only repo files, and setup stays the one place that changes the machine.
- Q3: Does CI fail when the config and the answers do not match? Options:
  A. Yes. A test runs `--check`. A hand edit must go into the tool.
  B. No. Only doctor warns.
  Recommendation: A. It keeps the answers file the true source, and an agent cannot edit the JSON by mistake.

## Decisions

None yet.
