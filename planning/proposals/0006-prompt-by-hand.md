# 0006: Make the oh-my-posh config the source of the prompt

Status: in-progress (2026-12-28). Read when: you add an oh-my-posh feature to the prompt, or you change `tools/prompt.py`.
Context: the prompt review, P4 to P6 and Q1. Research: [2026-12-26-prompt.md](../research/2026-12-26-prompt.md), sections 6, 8, and 9. History: [0005](../archive/proposals/0005-prompt-tool.md), [prompt review](../archive/reviews/2026-12-27-prompt.md).

## Problem

`tools/prompt.py` builds `zsh/oh-my-posh.json` from the answers file. CI and doctor fail when the config differs from the build. So the prompt can use only what `build()` makes. To use an oh-my-posh feature that the wizard does not model, Mark must first change the Python.

The wizard copies `p10k configure`: 14 questions and 24,492 combinations, of which Mark uses one. Its questions are the choices of p10k, not of oh-my-posh. oh-my-posh has no wizard. Its config file is the interface: templates, segment styles, colors by state, tooltips, and `extends`. The generator puts a layer of about 500 lines of Python in front of that file.

The prompt does not use these oh-my-posh features now. Each one is a key or two of JSON.

| ID | Feature | What it gives Mark | Evidence |
|---|---|---|---|
| F1 | `shell_integration` | Prompt marks (OSC 133). In tmux copy mode, `previous-prompt` and `next-prompt` jump between commands. This works on the headless Mac over SSH, where the Ghostty integration does not run. | **Tested** 2026-12-27, tmux 3.8a, temp socket: with the key, `previous-prompt` moved the cursor up one prompt each time (to the blank line above it). Without it, the cursor did not move. Double marks with the Ghostty zsh integration: **not tested.** |
| F2 | `console_title_template` | A window title with the host over SSH, for example `<host>: ~/source/configs`. | **Tested**: oh-my-posh already sets the title to `zsh in <folder>` by default. tmux shows the title of a pane only if its config asks. |
| F3 | `enable_cursor_positioning` | No blank line at the top of the terminal after `clear`. The prompt has a blank line before each prompt (`spacing`). | [General docs](https://ohmyposh.dev/docs/configuration/general), **Source**. **Not tested.** |
| F4 | Segment `min_width` | Hide the time and the user@host segments in a narrow terminal, for example in the iPad SSH client. | **Tested** with `extends`: a time segment with `min_width: 500` shows at width 600 and hides at width 100. |
| F5 | `secondary_prompt` | The continuation prompt (`PS2`) in the style of `❯`. It is now a plain `> `. | Schema, **Read**. |
| F6 | `tooltips` | A segment that shows only while Mark types a command, for example `kubectl` or `aws`. | [Tooltips docs](https://ohmyposh.dev/docs/configuration/tooltips), **Source**. The p10k prompt had such segments; Mark does not use those tools now. |
| F7 | `pwd` (OSC 7) | Tells the terminal the current folder. | Ghostty does this already with its own integration. tmux uses its own path for new panes. Little gain. |

## Goals

- Mark, or an agent, changes the prompt with an edit of `zsh/oh-my-posh.json`. No Python change is needed for any oh-my-posh setting.
- `./setup.sh prompt` keeps the previews: the current config, any other config file, and the themes that come with oh-my-posh. It can also start a test shell.
- A config that oh-my-posh cannot read fails in CI and doctor, not at shell start.

## Non-goals

- A wizard. The last wizard is in git history (0005) if Mark wants it again.
- A prompt for each machine (0005 non-goal).
- Language segments (node, go, rust). See Decisions, Q3.

## Design

`zsh/oh-my-posh.json` is the source of the prompt. Edit it by hand. The current built file is the start: it loses only the `mbconfigs` header key. `zsh/oh-my-posh.answers.json` is removed.

`tools/prompt.py` keeps only the previews. It writes no file in the repo.

| Command | Effect |
|---|---|
| `./setup.sh prompt` | Shows the preview of `zsh/oh-my-posh.json`, then a menu: preview another file, browse the bundled themes, try a config in a test shell, quit. With no input, it shows the preview and stops. |
| `tools/prompt.py [FILE]` | The same, for FILE. An agent can check a draft config with `tools/prompt.py draft.json </dev/null`. |

Keep from the current tool: `render()` and `show_file()` (P1, P11), the session and cache rules (P13), the UTF-8 reads (P9), the gallery with its trait questions (`features()`, `narrow()`), and `tools/prompt-shell.sh`. The default answer of each trait question comes from the features of the current config, not from the answers file.

Remove: the questions, `build()`, the answers file, `--check`, `--print`, `--set`, the write, the hand edit check, and the backup. P6 goes away with `build()`.

Checks:

- The install already runs `oh-my-posh config export` on the config and warns when it fails. Doctor gets the same check in place of `prompt_answers_check`. oh-my-posh exits 0 for a file that it cannot parse, so the check also looks for `CONFIG PARSE ERROR` in the export ([research](../research/2026-12-26-prompt.md#8-marks-prompt)). Doctor gives oh-my-posh a temp cache, so that it changes nothing in `HOME`.
- `tests/prompt_test.sh` renders the repo config, left and right, with status 0 and 1, and fails on an error. This replaces the combination test of P7. The git and job count tests stay.

Phase 2 features are edits of `zsh/oh-my-posh.json` only.

## Alternatives

- A: keep the generator. It writes `zsh/oh-my-posh.base.json`, and a hand-written `zsh/oh-my-posh.json` extends it with `extends`. Three files for one prompt, and the generator keeps its cost. Choose it only if Mark restyles the whole prompt again. Not chosen (Mark, Q1).
- B: an `extra` object in the answers file, merged by the tool. The merge rules are the tool's own. Not chosen.
- D: no change. Each feature needs a change to `build()` first. Not chosen.

## Plan

### Phase 1: retire the generator (done)

1. [x] Remove the generator from `tools/prompt.py` and the answers file. Remove the header key from `zsh/oh-my-posh.json`. Add the FILE argument. Base the gallery defaults on the current config. Replace `prompt_answers_check` in `lib/configs.sh` with a check that oh-my-posh can read the config. Change `prompt_tool` in `setup.sh` and its usage text. Files: `tools/prompt.py`, `zsh/oh-my-posh*.json`, `lib/configs.sh`, `setup.sh`. Not `zsh/prompt.zsh`. Done when: `oh-my-posh print primary` and `print right` of the config give the same output before and after.
2. [x] Tests in `tests/prompt_test.sh`: remove the tests of the answers and the write; add the render test of the repo config, a preview of a FILE argument, a test that the gallery defaults come from the config, and a test that doctor warns for a config that oh-my-posh cannot parse. Run the three test files with both Pythons and shellcheck.
3. [x] Documents: README "Prompt" and Layout, AGENTS.md (commands, the rule on `zsh/oh-my-posh.json`), decisions.md (zsh module), research section 8, the review status of P5 and P6.

### Phase 2: features (accepted: F1 and F4)

One commit each, in `zsh/oh-my-posh.json` only. Each commit adds a test that the exported config has the key, and updates section 8 of the research.

1. [ ] F1 `shell_integration`. Also check for double marks in Ghostty with its own integration. If the marks double, stop and find a fix before the commit.
   Next (2026-12-28): the tmux part works. **Tested** with tmux 3.8a on a temp socket and the key in a copy of the config: `previous-prompt` moved the cursor from line 13 to 11 to 7. Without the key, the cursor did not move. With the key, oh-my-posh puts `133;D` and `133;A` in the prompt text, and `133;C` in preexec. Ghostty's zsh integration (**Read**, `src/shell-integration/zsh/ghostty-integration` on main, 2026-12-28) adds `133;A;cl=line` before PS1 and `133;B` after it in each precmd. It does not check for marks from another tool, and no setting turns off only its marks. So a local Ghostty shell gets two sets of marks. Shells over SSH and in tmux do not load the Ghostty integration. Not tested: if the double marks cause a visible problem. Ghostty is not installed on the headless Mac. Waits for Mark: test in Ghostty, or choose the fallback (the marks only when the Ghostty integration is not loaded).
2. [x] F4 `min_width` on the time and session segments. Mark gives the width (`oh-my-posh get width` in the iPad SSH client).

### Phase 3: review items (done)

1. [x] P4: name the palette colors by use, in `zsh/oh-my-posh.json`. Remove the names that no segment uses. The rendered prompt stays byte-identical.

## Decisions

- Q1 (Mark, 2026-12-28): option C. Retire the generator. `zsh/oh-my-posh.json` is the source. Keep the previews.
- Q2 (Mark, 2026-12-28): add F1 (tmux prompt jumps) and F4 (narrow terminal) first. F3 later, if the blank line after `clear` is a problem. Skip F6 and F7.
- Q3 (Mark, 2026-12-28): add no more tool segments until Mark misses one.
