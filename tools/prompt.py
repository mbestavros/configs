#!/usr/bin/env -S python3 -I
"""Preview the oh-my-posh prompt of configs.

Usage: tools/prompt.py [--repo DIR] [FILE]

Shows FILE as a rendered prompt, then a menu: preview another file, browse
the themes that come with oh-my-posh, or try a config in a test shell. The
default FILE is zsh/oh-my-posh.json, the source of the prompt: edit it by
hand. The tool writes no file in the repo. With no input, it shows the
preview and stops. Previews render in the current directory. The cache goes
to ~/.cache/mbconfigs-prompt.
The tool must run on Python 3.9, the python3 of the macOS Command Line Tools.
"""
import argparse
import json
import os
import re
import shutil
import subprocess
import sys

TOOLS = os.path.dirname(os.path.abspath(__file__))
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "mbconfigs-prompt")
FILTER = os.path.join(CACHE, "gallery-filter.json")
FEATURES = os.path.join(CACHE, "cache", "theme-features.json")
CWD = os.getcwd()
# With the POSH_ variables of a running shell, oh-my-posh renders that shell's config, not -c.
# With no session, each render writes a new file to ~/.cache/oh-my-posh. A session of the tool
# with no init has no config of its own.
ENV = {k: v for k, v in os.environ.items() if not k.startswith("POSH_")}
ENV.update(XDG_CACHE_HOME=os.path.join(CACHE, "cache"), POSH_SESSION_ID="mbconfigs-prompt")
CONFIG_FILE = "zsh/oh-my-posh.json"
ANSI = re.compile(r"\x1b\[[0-9;]*m")
OSC = re.compile(r"\x1b\][^\x07]*\x07")
B, D, R = "\033[1m", "\033[2m", "\033[0m"


def die(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(2)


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


def theme_dir():
    dirs = [os.environ.get("POSH_THEMES_PATH", ""), "/opt/homebrew/opt/oh-my-posh/themes",
            "/usr/local/opt/oh-my-posh/themes", "/home/linuxbrew/.linuxbrew/opt/oh-my-posh/themes",
            os.path.expanduser("~/.cache/oh-my-posh/themes")]
    return next((d for d in dirs if d and os.path.isdir(d)), None)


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
    primary = render(path)
    rprompt = render(path, "right").rstrip("\n")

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
    cfg = export(path) or {}
    has_transient = "transient_prompt" in cfg
    has_newline = bool((cfg.get("blocks") or [{}])[0].get("newline"))
    earlier = render(path, "transient") if has_transient else primary.rstrip("\n")
    print((earlier if has_transient else with_rprompt(earlier)).rstrip("\n") + cmd)
    print(f"{D}(output of the earlier command){R}")
    print(("\n" if has_newline else "") + with_rprompt(primary))


def export(path):
    """The config as oh-my-posh reads it, with extends resolved. None when it cannot read it.
    For a file that it cannot parse, oh-my-posh gives its default config with CONFIG PARSE ERROR."""
    if not os.path.isfile(path):
        return None
    r = subprocess.run(["oh-my-posh", "config", "export", "-c", path, "--format", "json"],
                       env=ENV, capture_output=True, encoding="utf-8")
    try:
        cfg = json.loads(r.stdout) if r.returncode == 0 else None
    except ValueError:
        return None
    return cfg if isinstance(cfg, dict) and "CONFIG PARSE ERROR" not in r.stdout else None


def name(path):
    """A path for messages: relative inside the current directory, else with ~."""
    rel = os.path.relpath(path, CWD)
    if not rel.startswith(".."):
        return rel
    home = os.path.expanduser("~")
    return "~" + path[len(home):] if path.startswith(home + os.sep) else path


def show(path):
    print(f"\n{B}== {name(path)} =={R}")
    show_file(path)


def other_file():
    a = read_answer("Path of a config file (Enter to go back): ")
    if not a:
        return None
    path = os.path.abspath(os.path.expanduser(a))
    if not os.path.isfile(path):
        print(f"No such file: {a}")
        return None
    show(path)
    return path


def try_shell(path):
    print(f"{D}A test zsh with {name(path)}. Type exit to come back.{R}")
    subprocess.run(["sh", os.path.join(TOOLS, "prompt-shell.sh"), path])


def menu(path):
    current = path
    while True:
        print("\n[1] Preview another file")
        print("[2] Browse the bundled themes")
        print(f"[3] Try {name(current)} in a live shell")
        print("[4] Show the preview again")
        print("[q] Quit")
        try:
            a = read_answer("Choose 1-4 or q: ").lower()
            if a == "1":
                current = other_file() or current
            elif a == "2":
                gallery(path)
            elif a == "3":
                try_shell(current)
            elif a == "4":
                show(current)
            elif a == "q":
                return
        except EOFError:
            return


def main():
    p = argparse.ArgumentParser(description="Preview the oh-my-posh prompt of configs. It writes no file.")
    p.add_argument("--repo", default=os.path.dirname(TOOLS), help="the repo root")
    p.add_argument("file", nargs="?", help=f"the config to preview; default: {CONFIG_FILE} of the repo")
    args = p.parse_args()
    sys.stdout.reconfigure(errors="replace")
    path = os.path.abspath(args.file or os.path.join(args.repo, CONFIG_FILE))
    if not shutil.which("oh-my-posh"):
        die("oh-my-posh is not installed. The previews need it.")
    if not os.path.isfile(path):
        die(f"no such file: {args.file or path}")
    show(path)
    if export(path) is None:
        print(f"\n{B}oh-my-posh cannot read {name(path)}. The preview shows its default config.{R}")
    menu(path)
    return 0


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
    """The traits of a config, with the keys of FILTERS."""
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
        cfg = export(os.path.join(themes, n))
        try:
            out[n] = features(cfg) if cfg else None
        except AttributeError:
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


def narrow(feats, themes, mine):
    """Ask the filter questions. Each answer narrows the themes for the next one."""
    try:
        with open(FILTER, encoding="utf-8") as f:
            saved = json.load(f)
    except (OSError, ValueError):
        saved = {}
    prev = dict(mine, **saved)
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


def gallery(path):
    """Show the bundled themes. Write nothing."""
    themes = theme_dir()
    if not themes:
        print("No oh-my-posh themes found. Set POSH_THEMES_PATH to the themes folder.")
        return
    feats = theme_features(themes)
    names = sorted(feats)
    if read_answer(f"\nNarrow the {len(names)} themes with questions first? [Y/n] ").lower() != "n":
        cfg = export(path)
        names, chosen = narrow(feats, themes, features(cfg) if cfg else {})
        if chosen:
            os.makedirs(CACHE, exist_ok=True)
            with open(FILTER, "w", encoding="utf-8") as f:
                json.dump(chosen, f)
    print(f"{D}The gallery is for ideas. To use one, copy its settings into {CONFIG_FILE}.{R}")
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
        print()
        sys.exit(130)
