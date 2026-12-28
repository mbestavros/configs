> Archived 2026-12-28. Not current. Current design: [research/2026-12-26-prompt.md](../../research/2026-12-26-prompt.md), section 8.

# Review: the prompt config and the preview tool (2026-12-28)

Status: closed. Read when: you need the reasons for the prompt config
or `tools/prompt.sh`.

Scope: `zsh/oh-my-posh.json`, `zsh/oh-my-posh.marks.json`,
`zsh/prompt.zsh`, `tools/prompt.py`, `tools/prompt-shell.sh`, at commit
24efc3d. oh-my-posh 33.6.1 (Homebrew). Questions from Mark: is it too
complex, can it be simpler, does it use oh-my-posh well, does it
reinvent oh-my-posh features?

## Method

- Remove each key of the config in turn (97 keys) and compare the
  rendered prompt with the full config: `print primary`, `right`, and
  `transient`, at widths 125 and 62, in a clean and a dirty repo, in
  7 states (status 0 and 2, a 65 s command, 2 jobs, SSH, a venv,
  direnv). Then test the keys with no effect in the states that they
  need (a real venv, `$HOME`, a 1 s command, a deep path).
- Read the installed schema
  (`/opt/homebrew/opt/oh-my-posh/themes/schema.json`) and
  `oh-my-posh --help` for features and commands.
- Time the segments with `oh-my-posh debug`.
- The schema defaults are not always the real defaults: the schema gives
  `final_space` the default `true`, but a config with no `final_space`
  renders differently. So each claim below is from a render test.

## Verdict

The config uses oh-my-posh well. Each segment that has a built-in type
uses it. The two `text` segments (jobs, direnv) have no built-in type in
the 123 segment types of the schema. The palette names say what they
color. `min_width`, `extends` for the marks, `background_templates`, and
the `powerlevel` path style are oh-my-posh features, not code of ours.
The whole prompt renders in 6 ms (**Measured**, `oh-my-posh debug`), so
segment `cache` and `async` have nothing to gain.

The config has a little dead weight (C2) and one layout gap at narrow
widths (C1).

The larger cost is in `tools/prompt.py`. It copies `oh-my-posh print
preview` (C3), and its theme gallery with trait questions is 60% of the
tool (C4). The trait questions are the questions of the old wizard,
applied to the themes. With both gone, the previews fit in a short shell
script, and the Python 3.9 rule and its CI step go away.

## Status

| ID | Problem | Severity | Evidence | State |
|---|---|---|---|---|
| C1 | The first prompt line wraps when it does not fit | Medium | Tested | Fixed |
| C5 | A long path is wider than a narrow terminal | Low | Tested | Fixed: two path segments |
| C2 | Six keys have no effect | Low | Tested | Fixed |
| C3 | The tool copies `oh-my-posh print preview` | Low | Tested | Fixed: option C |
| C4 | The theme gallery is 60% of the tool | Low | Measured | Fixed: option C |

## Findings

### C1: The first prompt line wraps when it does not fit

At width 62 (the iPad at half width), `min_width` hides the time and
user@host. But after a command slow enough to show its time, or in a
deep path or a long branch, the line is still longer than 62. The
terminal then wraps it, and the filler dots fill the wrapped part.

The right block has no `overflow` key. The schema: "How to handle this
block when it no longer fits the terminal width: break moves it to a new
line, hide removes it."

**Tested** in this repo with a 65 s command:

| `overflow` | Width 62: line lengths | Width 125 |
|---|---|---|
| none (now) | 109, 2 (wrapped) | 125, 2 |
| `hide` | 62, 2 (no right side) | 125, 2 |
| `break` | 47, 62, 2 (right side on a line of its own) | 125, 2 |

Fix: add `"overflow": "break"` to the right block. The status and the
command time then stay visible on a narrow terminal. Add a test: at
width 28 in `/`, after a failed 65 s command with 2 jobs, no line is
longer than 28. The config with no `overflow` gives 36.

This does not help when the left part alone is wider than the terminal,
for example a deep path at width 62. See C5.

### C2: Six keys have no effect

**Tested**: the render is the same with each key removed, in all the
states of the method, and in the states that each key needs.

| Segment | Key | Why |
|---|---|---|
| os | `leading_diamond: ""` | Empty |
| time | `trailing_diamond: ""` | Empty |
| time | `options.time_format: "15:04:05"` | The default |
| executiontime | `options.style: "austin"` | The default |
| path | `template: " {{ .Path }} "` | The default |
| python | `options.fetch_virtual_env: true` | The default |

Keys that look the same but have an effect: `final_space`,
`options.threshold` (3000; the default 500 shows a 1 s command),
`python.home_enabled` (the venv shows in `$HOME` only with it), and
`python.display_mode: environment` (the same render, but oh-my-posh does
not run `python` in a folder with `.py` files and no venv). Not tested,
so keep: `streaming` (`print` does not stream), `newline` of the first
block (the blank line shows only in a shell), the nix-shell keys (no nix
shell here), and the root template of session.

Fix: remove the six keys. Done when: the C2 render comparison gives the
same output before and after.

### C3: The tool copies `oh-my-posh print preview`

`render()`, `show_file()`, `with_rprompt()`, and `width()` in
`tools/prompt.py` (about 45 lines) build the full prompt from `print
primary` and `print right`. `oh-my-posh print preview` does this already.
**Tested**: it shows the primary prompt with the right side in place,
and also the secondary and transient prompts when the config has them.
The tool shows neither. The tool adds one thing: an earlier prompt with
a command above the new prompt.

Fix: see Q1.

### C4: The theme gallery is 60% of the tool

`gallery()`, `narrow()`, `features()`, `theme_features()`, `shape()`,
`value_of()`, and their tables are about 220 of the 364 lines
(**Measured**). The trait questions (style, separators, tails, height)
are the wizard questions of 0005, applied to the bundled themes. The
[themes page](https://ohmyposh.dev/docs/themes) shows each theme with a
picture. The gallery renders in the current folder, which the page
cannot do.

Q1 for Mark: what should `./setup.sh prompt` keep? Answer (Mark,
2026-12-28): option C. `tools/prompt.sh` replaced `tools/prompt.py`.

| Option | Change | Effect |
|---|---|---|
| A | No change | 364 lines of Python, 3.9 rule, Latin-1 CI step. |
| B | Use `print preview` (C3). Drop the trait questions; keep a gallery of the themes by name, with a text filter. | About 120 lines of Python. |
| C (recommended) | Replace `tools/prompt.py` with a short shell script: `print preview` of the config or of a file, a gallery by name, and the test shell. | About 60 lines of shell. No Python, so the 3.9 rule, the Latin-1 CI step, and about 10 tests go away. |
| D | Remove the tool. Use `oh-my-posh print preview -c FILE` and `tools/prompt-shell.sh FILE` directly. | Least code. The README gives the two commands. |

Each option keeps the session ID rule of the old P1 and P13 fixes, so
that previews do not write a cache file each time.

### C5: A long path is wider than a narrow terminal

Found while C1 was fixed. The path segment has `max_width: 80` (the
`powerlevel` style shortens the path to this width). At width 62, a path
of 50 or more characters makes the left part wider than the terminal,
and the line wraps. `overflow` moves only the right block.

**Tested** with a path of 76 characters at width 62:

| `max_width` | Width 62 | Width 125 |
|---|---|---|
| 80 (now) | Wraps (124 columns) | Full path |
| 40 | Fits; the right part breaks to its own line | Path shortened |
| `{{ .TerminalWidth }}` or a template with it | Fits | Path shortened to the minimum: `.TerminalWidth` is 0 in this option |

So the path cannot follow the terminal width. A fixed value trades a
shorter path on a wide terminal for no wrap on a narrow one.

Q2 for Mark: keep 80 (a rare wrap on the iPad at half width), or set 40
(longer paths are shortened everywhere)? `mapped_locations` (see below)
also makes known paths shorter.

Answer (Mark, 2026-12-28): neither. A segment `max_width` hides the
segment above a terminal width, the opposite of `min_width`. So the
config has two path segments: the full one (`max_width` 80 in its
options) with `min_width: 110`, and a copy with `max_width: 30` in its
options and `max_width: 109`. Only one shows at each width, at the same
threshold as the time and user@host. **Tested**: in 288 renders, only
the 32 of long paths at width 62 change. A test checks that the two
segments differ only in the width keys. `maps` does not help here: the
session segment is hidden below 110.

## Not defects: features to consider

These oh-my-posh features are not in use. Each is a small JSON change.

| Feature | What it gives Mark |
|---|---|
| `oh-my-posh claude` | Renders a Claude Code statusline from Claude Code's JSON, with a `claude` segment (model, cost, tokens). It can use the same palette. Mark has no `statusLine` in `~/.claude/settings.json` now. |
| Path `mapped_locations` | Shows a short name or icon for a folder, for example `~/source/mbestavros` as one glyph. Shorter lines at width 62. |
| `maps` | Short names for a user or host in the session segment. |
| `transient_prompt` | Earlier prompts shrink to `❯`. Mark chose off in the wizard. |
| `secondary_prompt` | A `❯`-style `PS2` (F5 of 0006). |
| `console_title_template` | A window title with the host over SSH (F2 of 0006). |
| `oh-my-posh toggle SEGMENT` | Hides a segment in the current shell, for example the time before a screenshot. No config change. |

Not needed: segment `cache` and `async` (6 ms render), `palettes` (one
terminal theme), `upgrade` (Homebrew and the Fedora install update
oh-my-posh).

## Proposed order

Mark chooses. Then put the chosen items in the backlog.

1. C1 and C2. One commit each, in `zsh/oh-my-posh.json` only.
2. Q1, then C3 and C4 in one change. Option C or D removes most of
   `tests/prompt_test.sh` that tests the tool, and the Python rules in
   AGENTS.md.
3. The features above, as Mark wants them. `oh-my-posh claude` is a new
   config, so it needs a short proposal.
