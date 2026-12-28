# 0006: Add hand-written oh-my-posh settings to the built prompt

Status: proposed (2026-12-27). Read when: you add an oh-my-posh feature to the prompt, or you change how `tools/prompt.py` writes the config.
Context: [prompt review](../reviews/2026-12-27-prompt.md), P5 and Q1. Research: [2026-12-26-prompt.md](../research/2026-12-26-prompt.md), sections 6, 8, and 9. History: [0005](../archive/proposals/0005-prompt-tool.md).

## Problem

`tools/prompt.py` builds `zsh/oh-my-posh.json` from the answers file. CI and doctor fail when the config differs from the build. So the prompt can use only what `build()` makes. To use an oh-my-posh feature that the wizard does not model, Mark must first change the Python.

The prompt does not use these oh-my-posh features now. Each one is a key or two of JSON, but each needs a change to `build()` today.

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

- Mark can add any oh-my-posh setting to the prompt with no change to the Python.
- The wizard and the previews stay. The previews show the hand-written settings too.
- CI and doctor still report when the built part does not match the answers.
- A bad hand-written file fails in CI and doctor, not at shell start.

## Non-goals

- A wizard question for each feature. The hand-written file is for settings that do not need a preview of each option.
- A prompt for each machine (0005 non-goal).
- Language segments (node, go, rust). Q3 asks if Mark wants them. They would go in the answers, not in this design.

## Design

Use the oh-my-posh `extends` key. The tool writes the generated part to its own file. `zsh/oh-my-posh.json` becomes a small hand-written file that extends it.

| File | Owner | Content |
|---|---|---|
| `zsh/oh-my-posh.answers.json` | The tool | The answers. No change. |
| `zsh/oh-my-posh.base.json` | The tool | The built config, as `zsh/oh-my-posh.json` is now. Do not edit it by hand. |
| `zsh/oh-my-posh.json` | Mark | `"extends": "oh-my-posh.base.json"` and the extra keys. `zsh/prompt.zsh` loads this file, as now. |

Example of `zsh/oh-my-posh.json` with F1 and F4:

```json
{
  "$schema": "https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/schema.json",
  "version": 4,
  "extends": "oh-my-posh.base.json",
  "shell_integration": true,
  "blocks": [
    {"type": "prompt", "alignment": "right", "segments": [{"type": "time", "min_width": 90}]}
  ]
}
```

How `extends` merges (**Tested** 2026-12-27, oh-my-posh 33.6.1, `oh-my-posh config export`):

- Top-level keys of the child are added. `palette` objects are merged.
- A segment in a child block that has the `type` of a segment in the base block is merged into it: the child can add options, such as `min_width`, or replace the template.
- Two segments of the same type in one block (the jobs and direnv `text` segments) are a risk: the child matched the first one. The docs do not describe the merge rules. A test must check the merged config (see Plan).
- The path is relative to the config file (**Tested** in the review). The install copies all of `zsh/`, so it also resolves in `MBC_DIR`.

Tool changes:

- `--check`, `--print`, and the write compare and write `oh-my-posh.base.json`. The hand edit check applies to the base file.
- The tool creates `zsh/oh-my-posh.json` only if it does not exist.
- A preview writes the base to the cache, and a copy of the hand file with `extends` set to that path. So each preview shows the extra keys.
- Doctor and CI also run `oh-my-posh config export -c zsh/oh-my-posh.json`, and fail if it fails or if the export has no blocks.

## Alternatives

From Q1 of the review:

- B: an `extra` object in the answers file, merged by the tool. One source file, but the merge rules are the tool's own, and the answers file stops being only answers.
- C: retire the generator. `zsh/oh-my-posh.json` becomes the source. The tool only previews the current file and the gallery. About 300 lines less, and P4 and P6 go away. The wizard choices go away too, and 0005 is only one day old. Choose C if Mark does not expect to change the style again.
- D: no change. Each feature needs a change to `build()` first.

## Plan

### Phase 1: the base file and the hand-written file (proposed)

1. [ ] Write the build to `zsh/oh-my-posh.base.json`. Make `zsh/oh-my-posh.json` the hand-written file with `extends` and no other keys. Change `--check`, `--print`, the hand edit check, and the previews in `tools/prompt.py`. Files: `tools/prompt.py`, `zsh/oh-my-posh*.json`, `lib/configs.sh` (doctor check). Not `zsh/prompt.zsh`. Done when: the rendered prompt is byte-identical before and after (`oh-my-posh print primary` and `print right`), and `tools/prompt.py --check` passes.
2. [ ] Tests in `tests/prompt_test.sh` and `tests/configs_test.sh`: the installed config resolves `extends` in `MBC_DIR`; a preview shows a key of the hand file; `--check` ignores the hand file; doctor fails on a hand file that oh-my-posh cannot read; a child segment with `min_width` merges into the right segment. Run the three test files with both Pythons.
3. [ ] Documents: README "Prompt", AGENTS.md (the rule "Do not edit `zsh/oh-my-posh.json` by hand" now names the base file), decisions.md (zsh module), the review status of P5.

### Phase 2: features (proposed)

One commit each, in `zsh/oh-my-posh.json` only, for the features that Mark chooses in Q2. Each commit adds a test that the exported config has the key, and updates section 8 of the research.

1. [ ] F1 `shell_integration`. Also check for double marks in Ghostty with its own integration. If the marks double, stop and find a fix before the commit.
2. [ ] F4 `min_width` on the time and session segments. Mark gives the width (`oh-my-posh get width` in the iPad SSH client).
3. [ ] F2, F3, F5 as Mark chooses.

### Phase 3: review items that wait for Q1 (proposed)

1. [ ] P4: name the palette colors by use. With option A, the base file keeps the names, and the hand file can change a color by name.
2. [ ] P6: one style function in `build()`. Keep the output byte-identical; the combination test checks it.

## Open questions

- Q1: How do hand-written oh-my-posh settings fit with the tool? Options: A (this design), B, C, D (see Alternatives). Recommendation: A. The wizard stays, each oh-my-posh feature is a JSON edit, and the tests showed that `extends` merges both top-level keys and segment options.
- Q2: Which features do you want in phase 2? Recommendation: F1 (tmux prompt jumps, tested) and F4 (narrow iPad terminal). Then F3 if the blank line after `clear` annoys you. Skip F6 and F7 for now.
- Q3: The p10k prompt showed about 40 tool segments when they were active. The prompt now has python, nix, and direnv. Do you want others, for example node, go, rust, or kubectl? Recommendation: none until you miss one. Each one is a new segment spec in `tools/prompt.py`.

## Decisions

None yet.
