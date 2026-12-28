#!/usr/bin/env -S python3 -I
"""Change Mark's oh-my-posh prompt, in the style of p10k configure.

Usage: tools/prompt.py [--repo DIR] [--check | --print | --set KEY=VALUE...]

zsh/oh-my-posh.answers.json is the source of the prompt. The tool builds
zsh/oh-my-posh.json from it. With no option, it shows a menu with previews,
then shows the diff and asks before it writes. Previews render in the
current directory. The preview cache goes to ~/.cache/mbconfigs-prompt.
The tool must run on Python 3.9, the python3 of the macOS Command Line Tools.
"""
import argparse
import difflib
import json
import os
import re
import shutil
import subprocess
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "mbconfigs-prompt")
PREVIEW = os.path.join(CACHE, "preview.json")
TRY = os.path.join(CACHE, "try.json")
FILTER = os.path.join(CACHE, "gallery-filter.json")
FEATURES = os.path.join(CACHE, "cache", "theme-features.json")
BACKUP = os.path.join(CACHE, "oh-my-posh.json.bak")
CWD = os.getcwd()
# With the POSH_ variables of a running shell, oh-my-posh renders that shell's config, not -c.
# With no session, each render writes a new file to ~/.cache/oh-my-posh. A session of the tool
# with no init has no config of its own.
ENV = {k: v for k, v in os.environ.items() if not k.startswith("POSH_")}
ENV.update(XDG_CACHE_HOME=os.path.join(CACHE, "cache"), POSH_SESSION_ID="mbconfigs-prompt")
ANSWERS_FILE = "zsh/oh-my-posh.answers.json"
CONFIG_FILE = "zsh/oh-my-posh.json"
HEADER = f"Built by tools/prompt.py from {ANSWERS_FILE}. Run ./setup.sh prompt to change it."
ANSI = re.compile(r"\x1b\[[0-9;]*m")
OSC = re.compile(r"\x1b\][^\x07]*\x07")
B, D, R = "\033[1m", "\033[2m", "\033[0m"


# Output in the format of lib/output.sh.
class Out:
    pending = ""


def die(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(2)


def section(title):
    Out.pending = title


def flush_section():
    if Out.pending:
        print(f"\n{Out.pending}")
        Out.pending = ""


def row(label, text):
    flush_section()
    print(f"  {label:<14}  {text}")


def note(text):
    flush_section()
    print(f"  {text}")


def read_answer(question):
    """Read one line. Raise EOFError at the end of the input."""
    sys.stdout.write(question)
    sys.stdout.flush()
    line = sys.stdin.readline()
    if not line:
        print()
        raise EOFError
    line = line.rstrip("\n")
    if not sys.stdin.isatty():
        print(line)
    return line.strip()


def yes(question):
    """Ask a question with the default no. The end of the input is no."""
    try:
        return read_answer(f"\n{question} [y/N] ").lower() in ("y", "yes")
    except EOFError:
        return False


def theme_dir():
    dirs = [os.environ.get("POSH_THEMES_PATH", ""), "/opt/homebrew/opt/oh-my-posh/themes",
            "/usr/local/opt/oh-my-posh/themes", "/home/linuxbrew/.linuxbrew/opt/oh-my-posh/themes",
            os.path.expanduser("~/.cache/oh-my-posh/themes")]
    return next((d for d in dirs if d and os.path.isdir(d)), None)

# Nerd Font v3 icons, the same as POWERLEVEL9K_MODE=nerdfont-v3.
ICON = {"branch": "\uf126", "exec": "\uf252", "jobs": "\uf013", "python": "\ue73c", "time": "\uf017"}
# Separator shapes: (left, right, thin left, thin right)
SHAPES = {
    "sharp": ("\ue0b0", "\ue0b2", "\ue0b1", "\ue0b3"),
    "round": ("\ue0b4", "\ue0b6", "\ue0b5", "\ue0b7"),
    "slanted": ("\ue0bc", "\ue0ba", "\ue0bd", "\ue0bb"),
    "flat": ("", "", "\u2502", "\u2502"),
}
# Tails: (outer start of the left prompt, outer end of the right prompt)
TAILS = {
    "flat": ("", ""),
    "sharp": ("\ue0b2", "\ue0b0"),
    "round": ("\ue0b6", "\ue0b4"),
    "slanted": ("\ue0ba", "\ue0bc"),
}
PALETTE = {k: k[1:] for k in ("c0", "c1", "c2", "c3", "c4", "c6", "c7", "c232", "c254",
                               "c234", "c236", "c238", "c240", "c244")}

# Each question: key, title, options [(label, value)], condition on earlier answers.
QUESTIONS = [
    ("style", "Prompt style", [
        ("Rainbow: colored backgrounds (your p10k)", "rainbow"),
        ("Classic: gray background, colored text", "classic"),
        ("Lean: no backgrounds", "lean"),
    ], None),
    ("charset", "Characters", [
        ("Nerd Font: icons and powerline shapes", "nerd"),
        ("Unicode: no icons, flat shapes", "unicode"),
        ("ASCII only", "ascii"),
    ], None),
    ("bg", "Background shade", [
        ("Lightest", "c240"), ("Light", "c238"), ("Dark", "c236"), ("Darkest", "c234"),
    ], lambda c: c["style"] == "classic"),
    ("icons", "Icons", [
        ("Many: an icon in each segment", "many"),
        ("Few: only the OS icon", "few"),
    ], lambda c: c["charset"] == "nerd"),
    ("flow", "Prompt flow", [
        ("Concise", "concise"),
        ("Fluent: 'in ~/src on main at 10:00'", "fluent"),
    ], lambda c: c["style"] != "rainbow"),
    ("time", "Show the time", [
        ("24-hour: 16:23:42", "15:04:05"),
        ("12-hour: 04:23:42 PM", "03:04:05 PM"),
        ("No time", None),
    ], None),
    ("sep", "Separators (the left prompt ends with the same shape)", [
        ("Sharp", "sharp"), ("Round", "round"), ("Slanted", "slanted"), ("Flat", "flat"),
    ], lambda c: c["style"] != "lean" and c["charset"] == "nerd"),
    ("tail", "Prompt tails (outer ends)", [
        ("Flat", "flat"), ("Sharp", "sharp"), ("Round", "round"), ("Slanted", "slanted"),
    ], lambda c: c["style"] != "lean" and c["charset"] == "nerd"),
    ("lines", "Prompt height", [("One line", 1), ("Two lines", 2)], None),
    ("connect", "Connection between left and right", [
        ("Disconnected", "none"), ("Dotted", "dotted"), ("Solid", "solid"),
    ], lambda c: c["lines"] == 2),
    ("frame", "Prompt frame", [
        ("No frame", "none"), ("Left", "left"), ("Right", "right"), ("Full", "full"),
    ], lambda c: c["lines"] == 2),
    ("spacing", "Prompt spacing", [
        ("Sparse: blank line before each prompt", True), ("Compact", False),
    ], None),
    ("transient", "Transient prompt: earlier prompts shrink to the prompt character", [
        ("Off", False), ("On", True),
    ], None),
    ("streaming", "Background render (oh-my-posh beta): slow segments fill in later", [
        ("Off", False), ("On, after 100 ms", True),
    ], None),
]
DEFAULTS = {"style": "rainbow", "charset": "nerd", "bg": "c236", "icons": "many",
            "flow": "concise", "time": "15:04:05", "sep": "sharp", "tail": "flat",
            "lines": 1, "connect": "none", "frame": "none", "spacing": True,
            "transient": False, "streaming": False}


def segments(c):
    """The draft's segments, as (side, spec) with the rainbow colors."""
    nerd, many = c["charset"] == "nerd", c["icons"] == "many"
    ascii_ = c["charset"] == "ascii"

    def ic(name):
        return ICON[name] + " " if nerd and many else ""

    def word(w):
        return f"<p:c244>{w}</> " if c["flow"] == "fluent" else ""

    ok, err = ("ok", "err") if ascii_ else ("\u2714", "\u2718")
    left = []
    if nerd:
        left.append({"type": "os", "fg": "p:c232", "bg": "p:c7",
                     "template": "{{ if .WSL }}WSL {{ end }}{{ .Icon }}"})
    left += [
        {"type": "path", "fg": "p:c254", "bg": "p:c4", "template": word("in") + "{{ .Path }}",
         "options": {"style": "powerlevel", "max_width": 80}},
        {"type": "git", "fg": "p:c0", "bg": "p:c2",
         "background_templates": ["{{ if or (.Working.Changed) (.Staging.Changed) }}p:c3{{ end }}"],
         "template": word("on") + ic("branch") + "{{ .HEAD }}{{ if .BranchStatus }} {{ .BranchStatus }}{{ end }}"
                     "{{ if .Staging.Changed }} {{ .Staging.String }}{{ end }}"
                     "{{ if and .Staging.Changed .Working.Changed }} |{{ end }}"
                     "{{ if .Working.Changed }} {{ .Working.String }}{{ end }}"
                     "{{ if gt .StashCount 0 }} *{{ .StashCount }}{{ end }}",
         "options": {"native_status": True, "branch_icon": "",
                     **({} if nerd else {"branch_identical_icon": "=", "branch_ahead_icon": "^" if ascii_ else "\u2191",
                                         "branch_behind_icon": "v" if ascii_ else "\u2193", "branch_gone_icon": "x" if ascii_ else "\u2262"})}},
    ]
    right = [
        {"type": "status", "fg": "p:c2", "bg": "p:c0",
         "foreground_templates": ["{{ if .Error }}p:c3{{ end }}"],
         "background_templates": ["{{ if .Error }}p:c1{{ end }}"],
         "template": "{{ if .Error }}" + err + " {{ .Code }}{{ else }}" + ok + "{{ end }}",
         "options": {"always_enabled": True}},
        {"type": "executiontime", "fg": "p:c0", "bg": "p:c3", "cond": True,
         "template": word("took") + "{{ .FormattedMs }} " + ic("exec").strip(),
         "options": {"threshold": 3000, "style": "austin"}},
        {"type": "text", "fg": "p:c6", "bg": "p:c0", "cond": True,
         "if": "gt .Jobs 0", "template": (ic("jobs") or "jobs ") + "{{ .Jobs }}"},
        {"type": "text", "fg": "p:c3", "bg": "p:c0", "cond": True,
         "if": ".Env.DIRENV_DIR", "template": "direnv"},
        {"type": "python", "fg": "p:c0", "bg": "p:c4", "cond": True,
         "if": ".Venv", "template": ic("python") + "{{ .Venv }}",
         "options": {"display_mode": "environment", "fetch_virtual_env": True, "home_enabled": True}},
        {"type": "nix-shell", "fg": "p:c0", "bg": "p:c4", "cond": True,
         "if": "ne .Type \"unknown\"", "template": "nix {{ .Type }}"},
        {"type": "session", "fg": "p:c3", "bg": "p:c0", "cond": True,
         "foreground_templates": ["{{ if .Root }}p:c1{{ end }}"],
         "if": "or .SSHSession .Root", "template": word("as") + "{{ .UserName }}@{{ .HostName }}"},
    ]
    if c["time"]:
        right.append({"type": "time", "fg": "p:c0", "bg": "p:c7",
                      "template": word("at") + "{{ .CurrentDate | date .Format }}" + (" " + ic("time").strip() if ic("time") else ""),
                      "options": {"time_format": c["time"]}})
    else:
        # The right prompt must end with a segment that always shows.
        right.append(right.pop(0))
    return left, right


def seg(spec, style, fg, bg, **extra):
    tpl = spec["template"]
    if spec.get("if"):
        tpl = "{{ if " + spec["if"] + " }}" + tpl + "{{ end }}"
    s = {"type": spec["type"], "style": style, "foreground": fg, "background": bg,
         "template": tpl}
    for k in ("options",):
        if k in spec:
            s[k] = spec[k]
    s.update(extra)
    return {k: v for k, v in s.items() if v is not None}


def wrap(t, pad=" "):
    """Pad a template, only when it renders something."""
    return f"{pad}{t}{pad}"


def build(c):
    left_specs, right_specs = segments(c)
    style, nerd = c["style"], c["charset"] == "nerd"
    lsep, rsep, lthin, rthin = SHAPES[c["sep"] if nerd else "flat"]
    ltail, rtail = TAILS[c["tail"] if nerd else "flat"]
    if c["charset"] == "ascii":
        lthin = rthin = "|"
    left, right = [], []
    last_r = len(right_specs) - 1

    for i, sp in enumerate(left_specs):
        tpl = sp["template"]
        if style == "rainbow":
            extra = {"background_templates": sp.get("background_templates")}
            if i == 0:
                left.append(seg(dict(sp, template=wrap(tpl)), "diamond", sp["fg"], sp["bg"],
                                leading_diamond=ltail, **extra))
            else:
                left.append(seg(dict(sp, template=wrap(tpl)), "powerline", sp["fg"], sp["bg"],
                                powerline_symbol=lsep, **extra))
        elif style == "classic":
            pre = f"<p:c244>{lthin}</> " if i > 0 else ""
            fg = sp["bg"] if sp["bg"] not in ("p:c0", "p:c7") else "p:c254"
            fgt = sp.get("background_templates")
            if i == 0:
                left.append(seg(dict(sp, template=wrap(tpl)), "diamond", fg, "p:" + c["bg"],
                                leading_diamond=ltail, foreground_templates=fgt))
            else:
                left.append(seg(dict(sp, template=pre + tpl + " "), "powerline", fg, "p:" + c["bg"],
                                powerline_symbol=lsep or " ", foreground_templates=fgt))
        else:
            fg = sp["bg"] if sp["bg"] not in ("p:c0", "p:c7") else "p:c244"
            left.append(seg(dict(sp, template=tpl + " "), "plain", fg, "transparent",
                            foreground_templates=sp.get("background_templates")))

    for i, sp in enumerate(right_specs):
        tpl = sp["template"]
        first, last = i == 0, i == last_r
        if style == "rainbow":
            extra = {"background_templates": sp.get("background_templates"),
                     "foreground_templates": sp.get("foreground_templates")}
            if last:
                right.append(seg(dict(sp, template=wrap(tpl)), "diamond", sp["fg"], sp["bg"],
                                 leading_diamond=rsep if first else None, trailing_diamond=rtail, **extra))
            elif first and not sp.get("cond"):
                right.append(seg(dict(sp, template=wrap(tpl)), "diamond", sp["fg"], sp["bg"],
                                 leading_diamond=rsep, **extra))
            else:
                right.append(seg(dict(sp, template=wrap(tpl)), "powerline", sp["fg"], sp["bg"],
                                 powerline_symbol=rsep, invert_powerline=True, **extra))
        elif style == "classic":
            post = "" if last else f" <p:c244>{rthin}</>"
            fg = sp["bg"] if sp["bg"] not in ("p:c0", "p:c7") else sp["fg"] if sp["fg"] != "p:c0" else "p:c254"
            if sp["type"] == "status":
                fg = "p:c2"
            fgt = sp.get("foreground_templates") or None
            if sp["type"] == "status":
                fgt = ["{{ if .Error }}p:c1{{ end }}"]
            body = " " + tpl + post
            if last:
                right.append(seg(dict(sp, template=body + " "), "diamond", fg, "p:" + c["bg"],
                                 leading_diamond=rsep if first else None, trailing_diamond=rtail,
                                 foreground_templates=fgt))
            elif first and not sp.get("cond"):
                right.append(seg(dict(sp, template=body), "diamond", fg, "p:" + c["bg"],
                                 leading_diamond=rsep, foreground_templates=fgt))
            else:
                right.append(seg(dict(sp, template=body), "powerline", fg, "p:" + c["bg"],
                                 powerline_symbol=rsep or " ", invert_powerline=True,
                                 foreground_templates=fgt))
        else:
            fg = sp["bg"] if sp["bg"] not in ("p:c0", "p:c7") else sp["fg"] if sp["fg"] != "p:c0" else "p:c244"
            if sp["type"] == "status":
                fg = "p:c2"
            fgt = ["{{ if .Error }}p:c1{{ end }}"] if sp["type"] == "status" else sp.get("foreground_templates")
            right.append(seg(dict(sp, template=" " + tpl), "plain", fg, "transparent",
                             foreground_templates=fgt))

    ascii_ = c["charset"] == "ascii"
    two = c["lines"] == 2
    frame = c.get("frame", "none") if two else "none"
    hl = "-" if ascii_ else "\u2500"
    corner = {"tl": "+", "bl": "+", "tr": "+", "br": "+"} if ascii_ else \
        {"tl": "\u256d", "bl": "\u2570", "tr": "\u256e", "br": "\u256f"}

    def frame_seg(text):
        return {"type": "text", "style": "plain", "foreground": "p:c240", "template": text}

    if frame in ("left", "full"):
        left.insert(0, frame_seg(corner["tl"] + hl))
    if frame in ("right", "full"):
        right.append(frame_seg(hl + corner["tr"]))

    blocks = [{"type": "prompt", "alignment": "left", "newline": c["spacing"], "segments": left},
              {"type": "prompt", "alignment": "right", "segments": right}]
    if two:
        fill = {"none": None, "dotted": "\u00b7" if not ascii_ else ".", "solid": hl}[c.get("connect", "none")]
        if fill:
            blocks[1]["filler"] = f"<p:c240,transparent>{fill}</>"
    char = ">" if ascii_ else "\u276f"
    if two:
        pc = []
        if frame in ("left", "full"):
            pc.append(frame_seg(corner["bl"] + hl))
        pc.append({"type": "text", "style": "plain", "foreground": "p:c2",
                   "foreground_templates": ["{{ if gt .Code 0 }}p:c1{{ end }}"], "template": char})
        blocks.append({"type": "prompt", "alignment": "left", "newline": True, "segments": pc})
        if frame in ("right", "full"):
            blocks.append({"type": "rprompt", "segments": [frame_seg(hl + corner["br"])]})
    cfg = {"$schema": "https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/schema.json",
           "mbconfigs": HEADER, "version": 4, "final_space": True, "blocks": blocks, "palette": PALETTE}
    if c["transient"]:
        cfg["transient_prompt"] = {"foreground": "p:c2",
                                   "foreground_templates": ["{{ if gt .Code 0 }}p:c1{{ end }}"],
                                   "template": char + " "}
    if c["streaming"]:
        cfg["streaming"] = 100
    return cfg


def dumps(cfg):
    """JSON with Nerd Font glyphs escaped, so that no editor or tool drops them."""
    text = json.dumps(cfg, ensure_ascii=False, indent=2) + "\n"
    return "".join(f"\\u{ord(ch):04x}" if 0xE000 <= ord(ch) <= 0xF8FF else ch for ch in text)


def width():
    return min(shutil.get_terminal_size((100, 24)).columns, 140) - 2


def render(path, kind="primary"):
    r = subprocess.run(
        ["oh-my-posh", "print", kind, "-c", path, "--shell", "zsh", "--escape=false",
         "-w", str(width()), "--status", "0", "--job-count", "1", "--pwd", CWD],
        cwd=CWD, env=ENV, capture_output=True, encoding="utf-8")
    if r.returncode or (kind == "primary" and not r.stdout.strip()):
        err = (r.stderr.strip().splitlines() or [f"exit code {r.returncode}"])[0]
        return f"{D}(no preview: oh-my-posh print {kind} failed: {err}){R}\n"
    return OSC.sub("", r.stdout).replace("%{", "").replace("%}", "").replace("%%", "%")


def show_file(path, cmd="git status", only_current=False):
    """Print a prompt as zsh would show it: an earlier prompt, output, the new prompt."""
    with open(path, encoding="utf-8") as f:
        text = f.read()
    has_transient = "transient_prompt" in text
    has_newline = '"newline": true' in text.split('"segments"')[0] if path.endswith(".json") else False
    primary = render(path)
    rprompt = render(path, "right").rstrip("\n")
    earlier = render(path, "transient") if has_transient else primary.rstrip("\n")

    def with_rprompt(p):
        if not rprompt:
            return p
        lines = p.rstrip("\n").split("\n")
        visible = len(ANSI.sub("", lines[-1]))
        rlen = len(ANSI.sub("", rprompt))
        lines[-1] = lines[-1] + " " * max(1, width() - visible - rlen) + rprompt
        return "\n".join(lines)

    if only_current:
        print(with_rprompt(primary.lstrip("\n")))
        return
    print((earlier if has_transient else with_rprompt(earlier)).rstrip("\n") + cmd)
    print(f"{D}(output of the earlier command){R}")
    print(("\n" if has_newline else "") + with_rprompt(primary))


def show(c):
    os.makedirs(CACHE, exist_ok=True)
    with open(PREVIEW, "w", encoding="utf-8") as f:
        json.dump(build(c), f, ensure_ascii=False, indent=2)
    show_file(PREVIEW)


def same(a, b):
    """Equal, and the same type: True is not 1."""
    return a == b and type(a) is type(b)


def label_of(key, value):
    options = next(q[2] for q in QUESTIONS if q[0] == key)
    return next((label for label, v in options if same(v, value)), json.dumps(value))


def ask(key, title, options, c):
    print(f"\n{B}== {title} =={R}")
    for i, (label, value) in enumerate(options, 1):
        mark = "  (current)" if same(c[key], value) else ""
        print(f"\n{B}[{i}] {label}{mark}{R}")
        show(dict(c, **{key: value}))
    while True:
        a = read_answer(f"\nChoose 1-{len(options)}, Enter keeps current, b to go back: ").lower()
        if a == "b":
            return "back"
        if not a:
            return None
        if a.isdigit() and 1 <= int(a) <= len(options):
            c[key] = options[int(a) - 1][1]
            return None


# ---Answers---
class AnswersError(Exception):
    pass


def valid(key, value):
    return any(same(value, v) for _, v in next(q[2] for q in QUESTIONS if q[0] == key))


def load_answers(repo):
    path = os.path.join(repo, ANSWERS_FILE)
    try:
        with open(path, encoding="utf-8") as f:
            data = json.load(f)
    except OSError as e:
        raise AnswersError(f"cannot read {ANSWERS_FILE}: {e.strerror}")
    except ValueError as e:
        raise AnswersError(f"{ANSWERS_FILE} is not valid JSON: {e}")
    if not isinstance(data, dict) or not same(data.get("version"), 1):
        raise AnswersError(f"{ANSWERS_FILE} must have \"version\": 1")
    a = data.get("answers")
    if not isinstance(a, dict):
        raise AnswersError(f"{ANSWERS_FILE} has no \"answers\" object")
    for k in a:
        if k not in DEFAULTS:
            raise AnswersError(f"unknown key in {ANSWERS_FILE}: {k}")
    for k in DEFAULTS:
        if k not in a:
            raise AnswersError(f"{ANSWERS_FILE} has no value for {k}")
        if not valid(k, a[k]):
            raise AnswersError(f"bad value for {k} in {ANSWERS_FILE}: {json.dumps(a[k])}")
    return {k: a[k] for k in DEFAULTS}


def dump_answers(c):
    return json.dumps({"version": 1, "answers": {k: c[k] for k in DEFAULTS}}, indent=2) + "\n"


def set_answer(c, arg):
    """Apply KEY=VALUE. VALUE is the option value as text or as JSON."""
    key, eq, text = arg.partition("=")
    if not eq or key not in DEFAULTS:
        die(f"--set needs KEY=VALUE with a key of: {' '.join(DEFAULTS)}")
    options = [v for _, v in next(q[2] for q in QUESTIONS if q[0] == key)]
    for v in options:
        if (isinstance(v, str) and text == v) or text == json.dumps(v):
            c[key] = v
            return
    die(f"bad value for {key}: {text}. Values: {', '.join(json.dumps(v) for v in options)}")


# ---Menu---
def change_one(c):
    qs = [q for q in QUESTIONS if not q[3] or q[3](c)]
    print(f"\n{B}== Change one choice =={R}")
    for i, (key, title, _, _) in enumerate(qs, 1):
        print(f"[{i}] {title}: {label_of(key, c[key])}")
    a = read_answer(f"\nChoose 1-{len(qs)}, Enter to go back: ")
    if a.isdigit() and 1 <= int(a) <= len(qs):
        key, title, options, _ = qs[int(a) - 1]
        ask(key, title, options, c)


def wizard(c):
    asked = []
    i = 0
    while i < len(QUESTIONS):
        key, title, options, cond = QUESTIONS[i]
        if cond and not cond(c):
            i += 1
            continue
        if ask(key, title, options, c) == "back":
            if asked:
                i = asked.pop()
            else:
                print("This is the first question.")
            continue
        asked.append(i)
        i += 1


def try_shell(c):
    os.makedirs(CACHE, exist_ok=True)
    with open(TRY, "w", encoding="utf-8") as f:
        f.write(dumps(build(c)))
    print(f"{D}A test zsh with the new prompt. Type exit to come back.{R}")
    subprocess.run(["sh", os.path.join(TOOLS, "prompt-shell.sh"), TRY])


def menu(c):
    while True:
        print(f"\n{B}== Your prompt =={R}")
        show(c)
        print("\n[1] Change one choice")
        print("[2] Go through all choices")
        print("[3] Browse the bundled themes")
        print("[4] Try in a live shell")
        print("[q] Finish")
        try:
            a = read_answer("Choose 1-4 or q: ").lower()
            if a == "1":
                change_one(c)
            elif a == "2":
                wizard(c)
            elif a == "3":
                gallery(c)
            elif a == "4":
                try_shell(c)
            elif a == "q":
                return
        except EOFError:
            return


# ---Write---
def diff(old, new, old_name, new_name):
    lines = difflib.unified_diff((old or "").splitlines(True), new.splitlines(True), old_name, new_name)
    return "".join(lines)


def write_files(repo, c, current, current_answers, force=False):
    new = dumps(build(c))
    new_answers = dump_answers(c)
    if not force and new == current and new_answers == current_answers:
        print("\nNo change.")
        return 0
    section("Changes")
    note(f"The changes to {CONFIG_FILE} and {ANSWERS_FILE}:")
    sys.stdout.write("\n" + diff(current, new, "a/" + CONFIG_FILE, "b/" + CONFIG_FILE))
    sys.stdout.write(diff(current_answers, new_answers, "a/" + ANSWERS_FILE, "b/" + ANSWERS_FILE))
    if not yes(f"Write {CONFIG_FILE} and the answers?"):
        print("Nothing was changed.")
        return 0
    backup = force and current is not None
    if backup:
        os.makedirs(CACHE, exist_ok=True)
        with open(BACKUP, "w", encoding="utf-8") as f:
            f.write(current)
    for name, text in ((CONFIG_FILE, new), (ANSWERS_FILE, new_answers)):
        with open(os.path.join(repo, name), "w", encoding="utf-8") as f:
            f.write(text)
    section("Written")
    note(f"{CONFIG_FILE} and {ANSWERS_FILE}")
    if backup:
        note(f"The hand edit is in {BACKUP}")
    section("Next")
    note("Install the prompt:  ./setup.sh configs")
    note("Load it here:        exec zsh")
    note(f"Commit the changes:  git diff {CONFIG_FILE} {ANSWERS_FILE}")
    flush_section()
    return 0


def read_text(path):
    try:
        with open(path, encoding="utf-8") as f:
            return f.read()
    except OSError:
        return None


def main():
    p = argparse.ArgumentParser(description="Change the oh-my-posh prompt of configs.")
    p.add_argument("--repo", default=os.path.dirname(TOOLS), help="the repo root")
    mode = p.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="exit 1 if the config does not match the answers")
    mode.add_argument("--print", action="store_true", help="print the config built from the answers")
    mode.add_argument("--set", action="append", default=[], metavar="KEY=VALUE",
                      help="change an answer with no menu; you can repeat it")
    args = p.parse_args()
    sys.stdout.reconfigure(errors="replace")
    repo = os.path.abspath(args.repo)
    try:
        answers = load_answers(repo)
    except AnswersError as e:
        die(str(e))
    built = dumps(build(answers))
    current = read_text(os.path.join(repo, CONFIG_FILE))
    if args.print:
        sys.stdout.write(built)
        return 0
    if args.check:
        if current == built:
            return 0
        print(f"{CONFIG_FILE} does not match {ANSWERS_FILE}. Run ./setup.sh prompt.")
        return 1

    c = dict(answers)
    for arg in args.set:
        set_answer(c, arg)
    for key, _, _, cond in QUESTIONS:
        if cond and not cond(c) and any(a.startswith(key + "=") for a in args.set):
            section("Note")
            note(f"{key} has no effect with the other answers. The answers file keeps it.")
    if not args.set and not shutil.which("oh-my-posh"):
        die("oh-my-posh is not installed. The previews need it.")
    if current != built:
        section("Hand edit")
        note(f"{CONFIG_FILE} does not match {ANSWERS_FILE}. A write replaces these lines:")
        sys.stdout.write("\n" + diff(current, built, "a/" + CONFIG_FILE, "b/" + CONFIG_FILE))
        try:
            a = read_answer(f"\n[o]verwrite {CONFIG_FILE} with the answers, [q]uit: [q] ").lower()
        except EOFError:
            a = ""
        if a != "o":
            print("Nothing was changed. Put the hand edit into the answers or the tool first.")
            return 1
    if not args.set:
        menu(c)
    return write_files(repo, c, current, read_text(os.path.join(repo, ANSWERS_FILE)), force=current != built)


# ---Theme gallery---
SHAPE_OF = {}
for _name, _glyphs in (("sharp", "\ue0b0\ue0b2\ue0b1\ue0b3"), ("round", "\ue0b4\ue0b6\ue0b5\ue0b7"),
                       ("slanted", "\ue0b8\ue0ba\ue0bc\ue0be\ue0b9\ue0bb\ue0bd\ue0bf")):
    for _g in _glyphs:
        SHAPE_OF[_g] = _name


def shape(glyph):
    if not glyph or not glyph.strip():
        return "flat"
    return SHAPE_OF.get(glyph.strip()[0], "other")


def features(cfg):
    """The traits of a config, with the same keys as the build questions."""
    blocks = cfg.get("blocks", [])
    segs = [s for b in blocks for s in b.get("segments", [])]
    bgs = {str(s.get("background", "")).lower() for s in segs if s.get("style") != "plain"
           and s.get("background") not in (None, "", "transparent", "parentBackground")}
    text = json.dumps(cfg, ensure_ascii=False)
    nerd = any(0xE000 <= ord(ch) <= 0xF8FF or ord(ch) >= 0xF0000 for ch in text)
    seps = [shape(s.get("powerline_symbol")) for s in segs if s.get("style") == "powerline"]
    seps += [shape(s.get(k)) for s in segs if s.get("style") == "diamond"
             for k in ("leading_diamond", "trailing_diamond") if s.get(k)]
    seps = [x for x in seps if x != "flat"]
    first = next((s for s in (blocks[0].get("segments", []) if blocks else []) if s.get("style") != "plain"), {})
    tail = shape(first.get("leading_diamond") or blocks[0].get("leading_diamond") if blocks else "")
    return {
        "style": "lean" if not bgs else "classic" if len(bgs) == 1 else "rainbow",
        "charset": "nerd" if nerd else "plain",
        "time": "yes" if any(s.get("type") == "time" for s in segs) else "no",
        "sep": max(set(seps), key=seps.count) if seps else "flat",
        "tail": tail,
        "lines": 1 + sum(1 for b in blocks[1:] if b.get("newline")),
        "right": "yes" if any(b.get("alignment") == "right" or b.get("type") == "rprompt" for b in blocks) else "no",
        "connect": "filled" if any(b.get("filler") for b in blocks) else "none",
        "spacing": bool(blocks and blocks[0].get("newline")),
        "transient": "transient_prompt" in cfg,
    }


def theme_features(themes):
    """The traits of each theme that oh-my-posh can read. A theme that fails is null in the cache."""
    names = sorted(n for n in os.listdir(themes) if ".omp." in n)
    version = subprocess.run(["oh-my-posh", "--version"], env=ENV, capture_output=True,
                             encoding="utf-8").stdout.strip()
    try:
        with open(FEATURES, encoding="utf-8") as f:
            cached = json.load(f)
        if cached.get("version") == version and sorted(cached.get("themes", {})) == names:
            return {k: v for k, v in cached["themes"].items() if v}
    except (OSError, ValueError, AttributeError):
        pass
    print(f"{D}Reading {len(names)} themes once...{R}")
    out = {}
    for n in names:
        r = subprocess.run(["oh-my-posh", "config", "export", "-c", os.path.join(themes, n), "--format", "json"],
                           env=ENV, capture_output=True, encoding="utf-8")
        try:
            out[n] = features(json.loads(r.stdout))
        except (ValueError, AttributeError):
            out[n] = None
    os.makedirs(os.path.dirname(FEATURES), exist_ok=True)
    with open(FEATURES, "w", encoding="utf-8") as f:
        json.dump({"version": version, "themes": out}, f)
    return {k: v for k, v in out.items() if v}


FILTERS = [
    ("style", "Prompt style", {"rainbow": "Rainbow: many colored backgrounds",
                               "classic": "Classic: one background color",
                               "lean": "Lean: no backgrounds"}),
    ("charset", "Characters", {"nerd": "Nerd Font icons", "plain": "No Nerd Font glyphs"}),
    ("lines", "Prompt height", {1: "One line", 2: "Two lines", 3: "Three lines or more"}),
    ("right", "Right side", {"yes": "Has a right side", "no": "Left side only"}),
    ("sep", "Separators", {"sharp": "Sharp", "round": "Round", "slanted": "Slanted", "flat": "Flat",
                           "other": "Other shapes"}),
    ("tail", "Prompt tails", {"flat": "Flat", "sharp": "Sharp", "round": "Round", "slanted": "Slanted",
                              "other": "Other shapes"}),
    ("time", "Time", {"yes": "Shows the time", "no": "No time"}),
    ("connect", "Connection", {"filled": "Filled gap between left and right", "none": "Empty gap"}),
    ("spacing", "Prompt spacing", {True: "Sparse: blank line before each prompt", False: "Compact"}),
    ("transient", "Transient prompt", {True: "On", False: "Off"}),
]


def value_of(feat, key):
    v = feat[key]
    return min(v, 3) if key == "lines" else v


def from_build(a):
    """Map build answers to filter values."""
    m = dict(a)
    if "time" in m and m["time"] not in ("yes", "no"):
        m["time"] = "yes" if m["time"] else "no"
    if m.get("charset") in ("unicode", "ascii"):
        m["charset"] = "plain"
    if m.get("connect") in ("dotted", "solid"):
        m["connect"] = "filled"
    return m


def narrow(feats, themes, c):
    """Ask the filter questions. Each answer narrows the themes for the next one."""
    try:
        with open(FILTER, encoding="utf-8") as f:
            saved = json.load(f)
    except (OSError, ValueError):
        saved = {}
    prev = dict(from_build(c), **saved)
    print("Enter keeps the answer marked with *: your prompt, or your last filter.")
    chosen, names = {}, sorted(feats)
    for key, title, labels in FILTERS:
        counts = {}
        for n in names:
            v = value_of(feats[n], key)
            counts[v] = counts.get(v, 0) + 1
        opts = [v for v in labels if counts.get(v)]
        if len(opts) < 2:
            continue
        print(f"\n{B}== {title} =={R}  {D}{len(names)} themes left{R}")
        for i, v in enumerate(opts, 1):
            ex = next(n for n in names if value_of(feats[n], key) == v)
            star = " *" if prev.get(key) == v else ""
            print(f"\n{B}[{i}] {labels[v]}{star}{R}  {D}{counts[v]} themes, for example {ex}{R}")
            show_file(os.path.join(themes, ex), only_current=True)
        default = prev.get(key) if prev.get(key) in opts else None
        hint = "Enter keeps *" if default is not None else "Enter for any"
        while True:
            a = read_answer(f"\nChoose 1-{len(opts)}, a for any, {hint}, l to list themes now: ").lower()
            if a == "l":
                return names, chosen
            if a == "a" or (not a and default is None):
                break
            if not a:
                a = str(opts.index(default) + 1)
            if a.isdigit() and 1 <= int(a) <= len(opts):
                chosen[key] = opts[int(a) - 1]
                names = [n for n in names if value_of(feats[n], key) == chosen[key]]
                break
    return names, chosen


def gallery(c):
    """Show the bundled themes. Write nothing: a theme cannot be saved as answers."""
    themes = theme_dir()
    if not themes:
        print("No oh-my-posh themes found. Set POSH_THEMES_PATH to the themes folder.")
        return
    feats = theme_features(themes)
    names = sorted(feats)
    if read_answer(f"\nNarrow the {len(names)} themes with questions first? [Y/n] ").lower() != "n":
        names, chosen = narrow(feats, themes, c)
        if chosen:
            os.makedirs(CACHE, exist_ok=True)
            with open(FILTER, "w", encoding="utf-8") as f:
                json.dump(chosen, f)
    print(f"{D}The gallery is for ideas. To use an idea, change your choices.{R}")
    shown, page, size = names, 0, 8
    while True:
        start = page * size
        for n, name in enumerate(shown[start:start + size], start + 1):
            print(f"\n{B}[{n}] {name}{R}")
            show_file(os.path.join(themes, name), only_current=True)
        print(f"\n{D}{start + 1}-{min(start + size, len(shown))} of {len(shown)}.{R}")
        a = read_answer("Enter for next page, p for previous, /text to filter, q to go back: ")
        if a == "q":
            return
        if a == "p":
            page = max(0, page - 1)
        elif a.startswith("/"):
            shown = [n for n in names if a[1:].lower() in n.lower()] or names
            page = 0
        elif not a:
            page = page + 1 if start + size < len(shown) else 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except KeyboardInterrupt:
        print("\nNothing was changed.")
        sys.exit(130)
