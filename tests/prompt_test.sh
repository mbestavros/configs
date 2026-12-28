#!/usr/bin/env bash
# Tests for zsh/oh-my-posh.json, tools/prompt.sh, and ./setup.sh prompt. Each
# test runs on a copy of the repo in a temporary folder, with a temporary HOME.
# Some checks use python3 to read JSON.
# Run: tests/prompt_test.sh. The options are in tests/lib.sh.

# check runs its first argument with eval, so the single quotes are on
# purpose, and variables that only check uses are not unused.
# shellcheck disable=SC2016,SC2034

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

CONFIG=zsh/oh-my-posh.json

setup() {
  T=$(mktemp -d)
  T=$(cd "$T" && pwd -P)
  export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config" XDG_CACHE_HOME="$T/cache"
  unset MBC_DIR
  mkdir -p "$HOME" "$T/repo"
  local f
  for f in "$REPO_DIR"/*; do
    case ${f##*/} in planning) ;; *) cp -R "$f" "$T/repo/" ;; esac
  done
}

teardown() { keep_output; rm -rf "$T"; }

# tool ARG...: run the tool on the copy. A test gives the menu input through a pipe.
tool() {
  if [ -p /dev/stdin ]; then ${MBC_TEST_BASH:-bash} "$T/repo/tools/prompt.sh" "$@" >"$T/out" 2>&1
  else ${MBC_TEST_BASH:-bash} "$T/repo/tools/prompt.sh" "$@" >"$T/out" 2>&1 </dev/null
  fi
}
# text_config FILE TEXT: a config with one text segment.
text_config() {
  printf '{"version": 4, "blocks": [{"type": "prompt", "alignment": "left", "segments": [{"type": "text", "style": "plain", "template": "%s"}]}]}\n' "$2" >"$1"
}
# copy_setup_sh ARG...: run the setup.sh of the copy.
copy_setup_sh() { ${MBC_TEST_BASH:+"$MBC_TEST_BASH"} "$T/repo/setup.sh" "$@" >"$T/out" 2>&1 </dev/null; }

snapshot() { (cd "$T/repo" && find . -type f | sort | xargs cksum); }

# The repo config renders with no error, on the left and right, with status 0 and 1.
test_repo_config_renders() {
  setup
  need oh-my-posh || { teardown; return; }
  bad=0
  for kind in primary right; do
    for status in 0 1; do
      if ! oh-my-posh print "$kind" -c "$T/repo/$CONFIG" --shell zsh --status "$status" --job-count 1 \
        --pwd "$T" >"$T/out" 2>&1 || grep -q -e "<no value>" -e "can't evaluate" -e unable "$T/out" ||
        { [ "$kind" = primary ] && [ -z "$(tr -d ' \n' <"$T/out")" ]; }; then
        bad=$((bad + 1))
        printf 'bad render: %s %s\n' "$kind" "$status" >>"$T/bad"
        cat "$T/out" >>"$T/bad"
      fi
    done
  done
  [ -f "$T/bad" ] && mv "$T/bad" "$T/out"
  check '[ "$bad" = 0 ]' "the repo config does not render"
  teardown
}

test_palette_names_are_used_and_defined() {
  setup
  need python3 || { teardown; return; }
  python3 -I -c '
import json, re, sys
text = open(sys.argv[1], encoding="utf-8").read()
palette = set(json.loads(text)["palette"])
used = set(re.findall(r"p:([A-Za-z0-9_]+)", text))
print("unused: %s; undefined: %s" % (sorted(palette - used), sorted(used - palette)))
' "$T/repo/$CONFIG" >"$T/out" 2>&1
  check 'grep -qx "unused: \[\]; undefined: \[\]" "$T/out"' "a palette name is unused or undefined"
  teardown
}

# On a narrow terminal, such as the iPad SSH client at half width (62), the
# time and user@host segments hide. At full width (125), they show.
test_narrow_terminal_hides_time_and_host() {
  setup
  need oh-my-posh || { teardown; return; }
  for w in 125 62; do
    SSH_CONNECTION="10.0.0.1 1 10.0.0.2 22" oh-my-posh print right -c "$T/repo/$CONFIG" --shell zsh --pwd "$T" -w "$w" >"$T/out.$w" 2>&1
    SSH_CONNECTION="10.0.0.1 1 10.0.0.2 22" oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd "$T" -w "$w" >>"$T/out.$w" 2>&1
  done
  cat "$T/out.125" "$T/out.62" >"$T/out"
  check 'grep -Eq "[0-9]{2}:[0-9]{2}:[0-9]{2}" "$T/out.125" && grep -q "@" "$T/out.125"' "no time or host at width 125"
  check '! grep -Eq "[0-9]{2}:[0-9]{2}:[0-9]{2}" "$T/out.62" && ! grep -q "@" "$T/out.62"' "time or host at width 62"
  teardown
}

# The marks config is the prompt config plus shell_integration, and nothing else.
test_marks_config_adds_only_the_prompt_marks() {
  setup
  need python3 oh-my-posh || { teardown; return; }
  oh-my-posh config export -c "$T/repo/$CONFIG" --format json >"$T/base.json" 2>&1
  (cd / && oh-my-posh config export -c "$T/repo/zsh/oh-my-posh.marks.json" --format json) >"$T/marks.json" 2>&1
  python3 -I -c '
import json, sys
base, marks = (json.load(open(f, encoding="utf-8")) for f in sys.argv[1:])
print("marks: %s; base: %s; rest equal: %s" % (marks.get("shell_integration"), base.get("shell_integration"),
      {k: v for k, v in marks.items() if k != "shell_integration"} == base))
' "$T/base.json" "$T/marks.json" >"$T/out" 2>&1
  check 'grep -qx "marks: True; base: None; rest equal: True" "$T/out"' "the marks config differs from the prompt config"
  oh-my-posh print primary -c "$T/repo/zsh/oh-my-posh.marks.json" --shell zsh --pwd "$T" >"$T/out" 2>&1
  check 'grep -q "133;A" "$T/out"' "no prompt mark from the marks config"
  teardown
}

# Below 40 columns, the right part hides, so that it does not take a line of
# its own. The prompt character still shows the status by its color.
test_right_part_hides_below_40_columns() {
  setup
  need oh-my-posh || { teardown; return; }
  for w in 39 40; do
    SSH_CONNECTION="10.0.0.1 1 10.0.0.2 22" oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd / \
      -w "$w" --status 1 --execution-time 65000 --job-count 2 >"$T/out.$w" 2>&1
  done
  cat "$T/out.39" "$T/out.40" >"$T/out"
  check '! grep -q -e "✘" -e "·" "$T/out.39" && grep -q "❯" "$T/out.39"' "a right part at width 39"
  check 'grep -q "✘ 1" "$T/out.40"' "no status at width 40"
  teardown
}

# When the left and right parts do not fit on one line, the right part goes
# to a line of its own. The terminal does not wrap the line.
test_right_part_breaks_when_the_line_does_not_fit() {
  setup
  need python3 oh-my-posh || { teardown; return; }
  oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd / -w 28 --status 1 \
    --execution-time 65000 --job-count 2 >"$T/out" 2>&1
  max=$(python3 -I -c '
import re, sys
text = re.sub(r"\x1b\[[0-9;]*m|%[{}]", "", open(sys.argv[1], encoding="utf-8").read())
print(max(len(line) for line in text.split("\n")))' "$T/out")
  check '[ "$max" -le 28 ]' "a prompt line is $max columns at width 28"
  teardown
}

# Below 110 columns, a narrow copy of the path segment shortens a long path,
# so that the left part fits at width 62 (the iPad at half width).
test_long_path_is_short_on_a_narrow_terminal() {
  setup
  need python3 oh-my-posh || { teardown; return; }
  deep="$T/first-folder/second-folder/third-folder/fourth-folder"
  mkdir -p "$deep"
  for w in 62 125; do
    oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd "$deep" -w "$w" >"$T/out.$w" 2>&1
  done
  cat "$T/out.62" "$T/out.125" >"$T/out"
  max=$(python3 -I -c '
import re, sys
text = re.sub(r"\x1b\[[0-9;]*m|%[{}]", "", open(sys.argv[1], encoding="utf-8").read())
print(max(len(line) for line in text.split("\n")))' "$T/out.62")
  check '[ "$max" -le 62 ]' "a prompt line is $max columns at width 62"
  check '! grep -q "third-folder" "$T/out.62"' "the path is not short at width 62"
  check 'grep -q "first-folder/second-folder/third-folder/fourth-folder" "$T/out.125"' "the path is short at width 125"
  teardown
}

# Folders in ~/source show short names: src, then the owner (mb and u for
# two owners), then the rest. The rule does not depend on the user name.
test_source_folders_have_short_names() {
  setup
  need python3 oh-my-posh || { teardown; return; }
  bad=0
  while read -r pwd want; do
    for w in 125 62; do
      got=$(oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --plain --pwd "$pwd" -w "$w" 2>&1 |
        python3 -I -c '
import re, sys
line = sys.stdin.read().replace("%{", "").replace("%}", "").split("\n")[0]
print(line.split("\ue0bc")[1].strip())')
      if [ "$got" != "$want" ]; then
        bad=$((bad + 1))
        printf '%s at %s: %s, not %s\n' "$pwd" "$w" "$got" "$want" >>"$T/out"
      fi
    done
  done <<'PATHS'
/Users/someone/source src
/home/someone/source src
/Users/someone/source/mbestavros mb
/Users/someone/source/mbestavros/configs mb/configs
/home/someone/source/untracked/mixfeed u/mixfeed
/Users/someone/source/acme/widget acme/widget
/Users/someone/source/mbestavros2/x mbestavros2/x
PATHS
  check '[ "$bad" = 0 ]' "a folder in ~/source has the wrong short name"
  teardown
}

# Doctor warns when oh-my-posh is older than OMP_MIN_VERSION. A fake
# oh-my-posh gives the version and runs the real one for the rest.
test_doctor_warns_about_an_old_oh_my_posh() {
  setup
  need oh-my-posh || { teardown; return; }
  min=$(sed -n 's/^OMP_MIN_VERSION=//p' "$T/repo/lib/configs.sh")
  check '[ -n "$min" ]' "no OMP_MIN_VERSION in lib/configs.sh"
  mkdir "$T/bin"
  real=$(command -v oh-my-posh)
  for v in 28.10.0 "${min%.*}.0" "$min" 33.10.0 40.0.0; do
    printf '#!/bin/sh\ncase $1 in version) echo %s ;; *) exec "%s" "$@" ;; esac\n' "$v" "$real" >"$T/bin/oh-my-posh"
    chmod +x "$T/bin/oh-my-posh"
    PATH="$T/bin:$PATH" ${MBC_TEST_BASH:-bash} "$T/repo/lib/configs.sh" check --modules zsh >"$T/out.$v" 2>&1
  done
  cat "$T"/out.* >"$T/out"
  check 'grep -q "oh-my-posh 28.10.0 is older than $min" "$T/out.28.10.0"' "no warning for 28.10.0"
  check 'grep -q "is older than" "$T/out.${min%.*}.0" || [ "$min" = "${min%.*}.0" ]' "no warning for ${min%.*}.0"
  check '! grep -q "is older than" "$T/out.$min" "$T/out.33.10.0" "$T/out.40.0.0"' "a warning for a new oh-my-posh"
  teardown
}

# The two path segments differ only in their width keys.
test_path_segments_differ_only_in_width() {
  setup
  need python3 || { teardown; return; }
  python3 -I -c '
import json, sys
cfg = json.load(open(sys.argv[1], encoding="utf-8"))
paths = [s for b in cfg["blocks"] for s in b["segments"] if s["type"] == "path"]
def rest(s):
    s = dict(s, options={k: v for k, v in s["options"].items() if k != "max_width"})
    return {k: v for k, v in s.items() if k not in ("min_width", "max_width")}
print("paths: %d; same: %s; widths: %s" % (len(paths), all(rest(p) == rest(paths[0]) for p in paths),
      [(p.get("min_width"), p.get("max_width"), p["options"]["max_width"]) for p in paths]))
' "$T/repo/$CONFIG" >"$T/out" 2>&1
  check 'grep -qx "paths: 2; same: True; widths: \[(110, None, 80), (None, 109, 30)\]" "$T/out"' "the path segments differ"
  teardown
}

test_doctor_warns_when_oh_my_posh_cannot_read_the_config() {
  setup
  need oh-my-posh || { teardown; return; }
  ${MBC_TEST_BASH:-bash} "$T/repo/lib/configs.sh" check --modules zsh >"$T/out" 2>&1
  check '! grep -q "cannot read zsh/oh-my-posh.json" "$T/out"' "warned with a good config"
  printf '{"blocks": [' >"$T/repo/$CONFIG"
  ${MBC_TEST_BASH:-bash} "$T/repo/lib/configs.sh" check --modules zsh >"$T/out" 2>&1
  check 'grep -q "cannot read zsh/oh-my-posh.json" "$T/out"' "no warning for a bad config"
  teardown
}

test_git_segment_has_one_mark_for_each_change() {
  setup
  need git oh-my-posh || { teardown; return; }
  mkdir "$T/r"
  (cd "$T/r" && git init -q && echo a >a && echo b >b && git add a b &&
    git -c user.name=t -c user.email=t@t commit -qm i &&
    echo x >>a && git add a && echo y >>b && echo u >u)
  oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd "$T/r" 2>&1 |
    sed 's/\x1b\[[0-9;]*m//g; s/%[{}]//g' >"$T/out"
  check 'grep -q "~1 | ?1 ~1" "$T/out"' "the git segment does not show staged | working"
  check '! grep -q -e "+~" -e "!?" "$T/out"' "the git segment shows two marks for one change"
  teardown
}

test_prompt_shows_the_job_count() {
  setup
  need oh-my-posh || { teardown; return; }
  oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd "$T" >"$T/out" 2>&1
  oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd "$T" --job-count 7 >"$T/out7" 2>&1
  check '! cmp -s "$T/out" "$T/out7" && grep -q " 7 " "$T/out7"' "no job count with 7 jobs"
  teardown
}

test_preview_of_a_file() {
  setup
  need oh-my-posh || { teardown; return; }
  text_config "$T/draft.json" DRAFT
  before=$(snapshot)
  tool "$T/draft.json"; rc=$?
  check '[ $rc = 0 ] && grep -q DRAFT "$T/out" && grep -q "Primary:" "$T/out"' "no preview of the file"
  check '! grep -q "%[{}]" "$T/out"' "the preview shows the zsh %{ %} wrappers"
  check '[ "$(snapshot)" = "$before" ]' "the preview changed the repo"
  tool "$T/none.json"; rc=$?
  check '[ $rc = 1 ] && grep -q "no such file" "$T/out"' "no error for a missing file"
  printf '{"blocks": [' >"$T/bad.json"
  tool "$T/bad.json"
  check 'grep -q "oh-my-posh cannot read" "$T/out"' "no message for a file that oh-my-posh cannot read"
  teardown
}

test_menu_previews_another_file() {
  setup
  need oh-my-posh || { teardown; return; }
  text_config "$T/draft.json" DRAFT
  printf '1\n%s\nq\n' "$T/draft.json" | tool
  check 'grep -q DRAFT "$T/out"' "no preview of the other file"
  printf '1\n%s\nq\n' "$T/none.json" | tool
  check 'grep -q "No such file" "$T/out"' "no message for a missing file"
  teardown
}

test_preview_ignores_the_session_of_the_shell() {
  setup
  need oh-my-posh || { teardown; return; }
  text_config "$T/AAA.json" AAA
  text_config "$T/BBB.json" BBB
  POSH_SESSION_ID=$(oh-my-posh init zsh --config "$T/AAA.json" --print 2>/dev/null | sed -n 's/.*POSH_SESSION_ID="\([^"]*\)".*/\1/p')
  check '[ -n "$POSH_SESSION_ID" ]' "no session from oh-my-posh init"
  POSH_SESSION_ID=$POSH_SESSION_ID POSH_CONFIG="$T/AAA.json" POSH_SHELL=zsh tool "$T/BBB.json"
  check 'grep -q BBB "$T/out" && ! grep -q AAA "$T/out"' "the preview shows the config of the session"
  teardown
}

test_previews_write_one_session_file() {
  setup
  need oh-my-posh || { teardown; return; }
  printf '4\n4\nq\n' | tool
  tool
  n=$(find "$HOME" "$XDG_CACHE_HOME" -name 'zsh.*.omp.cache' 2>/dev/null | wc -l)
  check '[ "$n" -eq 1 ]' "the previews wrote $n oh-my-posh session files"
  teardown
}

test_gallery_shows_and_filters_the_themes() {
  setup
  need oh-my-posh || { teardown; return; }
  mkdir "$T/themes"
  text_config "$T/themes/alpha.omp.json" ALPHA
  text_config "$T/themes/beta.omp.json" BETA
  printf '2\n/alp\nq\nq\n' | POSH_THEMES_PATH="$T/themes" tool
  check 'grep -q "1-2 of 2" "$T/out" && grep -q BETA "$T/out"' "the gallery does not show the themes"
  check 'grep -q "1-1 of 1" "$T/out"' "the filter does not narrow the themes"
  teardown
}

test_setup_prompt_with_no_input_changes_nothing() {
  setup
  need oh-my-posh || { teardown; return; }
  before=$(snapshot)
  (cd "$T" && copy_setup_sh prompt); rc=$?
  check '[ $rc = 0 ]' "setup.sh prompt failed"
  check '[ "$(snapshot)" = "$before" ]' "setup.sh prompt changed the files"
  check 'grep -q "repo/zsh/oh-my-posh.json ==" "$T/out" && grep -q "Primary:" "$T/out"' "no preview of the repo config"
  teardown
}

test_setup_prompt_needs_oh_my_posh() {
  setup
  PATH="/usr/bin:/bin" copy_setup_sh prompt; rc=$?
  if [ -x /usr/bin/oh-my-posh ] || [ -x /bin/oh-my-posh ]; then skip "oh-my-posh is in /usr/bin"
  else check '[ $rc = 1 ] && grep -q "oh-my-posh is not installed" "$T/out"' "no message with no oh-my-posh"
  fi
  teardown
}

test_setup_prompt_rejects_other_steps() {
  setup
  copy_setup_sh prompt configs; rc=$?
  check '[ $rc != 0 ] && grep -q "cannot go with" "$T/out"' "accepted prompt with a step"
  teardown
}

run_tests
