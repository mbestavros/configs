#!/usr/bin/env bash
# Tests for zsh/oh-my-posh.json, tools/prompt.py, and ./setup.sh prompt. Each test runs on a copy of
# the repo in a temporary folder, with a temporary HOME.
#   MBC_TEST_PYTHON=PATH  Run the tool with this python3, e.g. /usr/bin/python3.
# Run: tests/prompt_test.sh. The other options are in tests/lib.sh.

# check runs its first argument with eval, so the single quotes are on
# purpose, and variables that only check uses are not unused.
# shellcheck disable=SC2016,SC2034

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

PY=${MBC_TEST_PYTHON:-python3}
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
  if [ -p /dev/stdin ]; then "$PY" -I "$T/repo/tools/prompt.py" --repo "$T/repo" "$@" >"$T/out" 2>&1
  else "$PY" -I "$T/repo/tools/prompt.py" --repo "$T/repo" "$@" >"$T/out" 2>&1 </dev/null
  fi
}
# copy_setup_sh ARG...: run the setup.sh of the copy.
copy_setup_sh() { ${MBC_TEST_BASH:+"$MBC_TEST_BASH"} "$T/repo/setup.sh" "$@" >"$T/out" 2>&1 </dev/null; }

snapshot() { (cd "$T/repo" && find . -type f | sort | xargs cksum); }

test_tool_compiles() {
  setup
  need "$PY" || { teardown; return; }
  check '"$PY" -m py_compile "$T/repo/tools/prompt.py" >"$T/out" 2>&1' "tools/prompt.py does not compile with $PY"
  teardown
}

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
  need "$PY" || { teardown; return; }
  "$PY" -I -c '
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
  need "$PY" oh-my-posh || { teardown; return; }
  oh-my-posh config export -c "$T/repo/$CONFIG" --format json >"$T/base.json" 2>&1
  (cd / && oh-my-posh config export -c "$T/repo/zsh/oh-my-posh.marks.json" --format json) >"$T/marks.json" 2>&1
  "$PY" -I -c '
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

# When the left and right parts do not fit on one line, the right part goes
# to a line of its own. The terminal does not wrap the line.
test_right_part_breaks_when_the_line_does_not_fit() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  oh-my-posh print primary -c "$T/repo/$CONFIG" --shell zsh --pwd / -w 28 --status 1 \
    --execution-time 65000 --job-count 2 >"$T/out" 2>&1
  max=$("$PY" -I -c '
import re, sys
text = re.sub(r"\x1b\[[0-9;]*m|%[{}]", "", open(sys.argv[1], encoding="utf-8").read())
print(max(len(line) for line in text.split("\n")))' "$T/out")
  check '[ "$max" -le 28 ]' "a prompt line is $max columns at width 28"
  teardown
}

test_preview_of_a_file() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  printf '{"version": 4, "blocks": [{"type": "prompt", "alignment": "left", "segments": [{"type": "text", "style": "plain", "template": "DRAFT"}]}]}\n' >"$T/draft.json"
  before=$(snapshot)
  tool "$T/draft.json"; rc=$?
  check '[ $rc = 0 ] && grep -q DRAFT "$T/out"' "no preview of the file"
  check '[ "$(snapshot)" = "$before" ]' "the preview changed the repo"
  tool "$T/none.json"; rc=$?
  check '[ $rc = 2 ] && grep -q "no such file" "$T/out"' "no error for a missing file"
  printf '{"blocks": [' >"$T/bad.json"
  tool "$T/bad.json"
  check 'grep -q "oh-my-posh cannot read" "$T/out"' "no message for a file that oh-my-posh cannot read"
  teardown
}

test_gallery_defaults_come_from_the_config() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  py "
cfg = prompt.export('$T/repo/$CONFIG')
f = prompt.features(cfg)
print(f['style'], f['charset'], f['lines'], f['right'])" >"$T/out" 2>&1
  check 'grep -qx "rainbow nerd 2 yes" "$T/out"' "wrong features of the repo config"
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

# py CODE: run python code with tools/prompt.py of the copy imported as prompt.
py() {
  (cd "$T" && "$PY" -I -B -c "import sys; sys.path.insert(0, '$T/repo/tools'); import prompt
$1")
}

test_preview_ignores_the_session_of_the_shell() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  for n in AAA BBB; do
    printf '{"version": 4, "blocks": [{"type": "prompt", "alignment": "left", "segments": [{"type": "text", "style": "plain", "template": "%s"}]}]}\n' "$n" >"$T/$n.json"
  done
  POSH_SESSION_ID=$(oh-my-posh init zsh --config "$T/AAA.json" --print 2>/dev/null | sed -n 's/.*POSH_SESSION_ID="\([^"]*\)".*/\1/p')
  check '[ -n "$POSH_SESSION_ID" ]' "no session from oh-my-posh init"
  POSH_SESSION_ID=$POSH_SESSION_ID POSH_CONFIG="$T/AAA.json" POSH_SHELL=zsh \
    py "print(prompt.render('$T/BBB.json'))" >"$T/out" 2>&1
  check 'grep -q BBB "$T/out"' "the preview shows the config of the session, not the choice"
  teardown
}

test_previews_write_one_session_file() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  py "
for _ in range(3):
    prompt.render('$T/repo/$CONFIG')
prompt.render('$T/repo/$CONFIG', 'right')" >"$T/out" 2>&1
  n=$(find "$HOME" -name 'zsh.*.omp.cache' | wc -l)
  check '[ "$n" -eq 1 ]' "the previews wrote $n oh-my-posh session files"
  teardown
}

test_git_segment_has_one_mark_for_each_change() {
  setup
  need "$PY" git oh-my-posh || { teardown; return; }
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

test_tool_reads_utf8_in_another_locale() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  # macOS: en_US.ISO8859-1. Linux: en_US.iso88591.
  latin1=$(locale -a 2>/dev/null | grep -i -x 'en_US\.iso8859-\{0,1\}1' | head -n 1)
  if [ -z "$latin1" ]; then skip "no en_US Latin-1 locale"; teardown; return; fi
  LC_ALL=$latin1 tool; rc=$?
  check '[ $rc = 0 ] && ! grep -q Traceback "$T/out"' "the preview fails in a Latin-1 locale"
  teardown
}

test_preview_shows_a_render_error() {
  setup
  need "$PY" || { teardown; return; }
  mkdir "$T/bin"
  printf '#!/bin/sh\necho "render broke" >&2\nexit 3\n' >"$T/bin/oh-my-posh"
  chmod +x "$T/bin/oh-my-posh"
  PATH="$T/bin:$PATH" py "print(prompt.render('$T/repo/$CONFIG'))" >"$T/out" 2>&1
  check 'grep -q "no preview: oh-my-posh print primary failed: render broke" "$T/out"' "no message for a render error"
  teardown
}

# A fake oh-my-posh that logs each theme it reads. It cannot read bad.omp.json.
test_theme_cache_checks_the_version() {
  setup
  need "$PY" || { teardown; return; }
  mkdir "$T/bin" "$T/themes"
  : >"$T/themes/good.omp.json"
  : >"$T/themes/bad.omp.json"
  echo 1.0 >"$T/version"
  cat >"$T/bin/oh-my-posh" <<FAKE
#!/bin/sh
case \$1 in
  --version) cat "$T/version" ;;
  config) echo "\$4" >>"$T/reads"; case \$4 in *bad*) exit 1 ;; *) echo '{"blocks": []}' ;; esac ;;
esac
FAKE
  chmod +x "$T/bin/oh-my-posh"
  read_themes() { PATH="$T/bin:$PATH" py "print(sorted(prompt.theme_features('$T/themes')))" >"$T/out" 2>&1; }
  read_themes
  check 'grep -q "^\[.good.omp.json.\]$" "$T/out"' "wrong themes"
  check '[ "$(wc -l <"$T/reads")" -eq 2 ]' "the first run did not read the two themes"
  read_themes
  check '[ "$(wc -l <"$T/reads")" -eq 2 ]' "the cache was not used with a theme that fails"
  echo 2.0 >"$T/version"
  read_themes
  check '[ "$(wc -l <"$T/reads")" -eq 4 ]' "the cache was used after a new oh-my-posh version"
  teardown
}

test_setup_prompt_with_no_input_changes_nothing() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  before=$(snapshot)
  (cd "$T" && copy_setup_sh prompt); rc=$?
  check '[ $rc = 0 ]' "setup.sh prompt failed"
  check '[ "$(snapshot)" = "$before" ]' "setup.sh prompt changed the files"
  check 'grep -q "== repo/zsh/oh-my-posh.json ==" "$T/out"' "no preview of the repo config"
  check '! grep -q Traceback "$T/out"' "the tool failed"
  teardown
}

test_setup_prompt_needs_oh_my_posh() {
  setup
  need "$PY" || { teardown; return; }
  mkdir "$T/bin"
  ln -s "$(command -v "$PY")" "$T/bin/python3"
  PATH="$T/bin:/usr/bin:/bin" copy_setup_sh prompt; rc=$?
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
