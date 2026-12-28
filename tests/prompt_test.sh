#!/usr/bin/env bash
# Tests for tools/prompt.py and ./setup.sh prompt. Each test runs on a copy of
# the repo in a temporary folder, with a temporary HOME.
#   MBC_TEST_PYTHON=PATH  Run the tool with this python3, e.g. /usr/bin/python3.
# Run: tests/prompt_test.sh. The other options are in tests/lib.sh.

# check runs its first argument with eval, so the single quotes are on
# purpose, and variables that only check uses are not unused.
# shellcheck disable=SC2016,SC2034

# shellcheck source=tests/lib.sh
. "$(dirname "$0")/lib.sh"

PY=${MBC_TEST_PYTHON:-python3}
ANSWERS=zsh/oh-my-posh.answers.json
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

# tool ARG...: run the tool on the copy. A test gives answers through a pipe.
tool() {
  if [ -p /dev/stdin ]; then "$PY" -I "$T/repo/tools/prompt.py" --repo "$T/repo" "$@" >"$T/out" 2>&1
  else "$PY" -I "$T/repo/tools/prompt.py" --repo "$T/repo" "$@" >"$T/out" 2>&1 </dev/null
  fi
}
# copy_setup_sh ARG...: run the setup.sh of the copy.
copy_setup_sh() { ${MBC_TEST_BASH:+"$MBC_TEST_BASH"} "$T/repo/setup.sh" "$@" >"$T/out" 2>&1 </dev/null; }

# hand_edit: change the config as a person would.
hand_edit() {
  sed 's/"final_space": true/"final_space": false/' "$T/repo/$CONFIG" > "$T/edit" && mv "$T/edit" "$T/repo/$CONFIG"
}

snapshot() { (cd "$T/repo/zsh" && cksum oh-my-posh*); }

test_repo_config_matches_the_answers() {
  setup
  need "$PY" || { teardown; return; }
  "$PY" -I "$REPO_DIR/tools/prompt.py" --check >"$T/out" 2>&1; rc=$?
  check '[ $rc = 0 ]' "$CONFIG does not match $ANSWERS. Change the prompt with ./setup.sh prompt."
  teardown
}

test_tool_compiles() {
  setup
  need "$PY" || { teardown; return; }
  check '"$PY" -m py_compile "$T/repo/tools/prompt.py" >"$T/out" 2>&1' "tools/prompt.py does not compile with $PY"
  teardown
}

test_print_and_check() {
  setup
  need "$PY" || { teardown; return; }
  tool --print
  check 'cmp -s "$T/out" "$T/repo/$CONFIG"' "--print differs from $CONFIG"
  check 'grep -q "\"mbconfigs\": \"Built by tools/prompt.py" "$T/out"' "no header key in the config"
  hand_edit
  tool --check; rc=$?
  check '[ $rc = 1 ]' "--check passed after a hand edit"
  check 'grep -q "does not match" "$T/out"' "--check gave no message"
  teardown
}

test_real_oh_my_posh_reads_the_built_config() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  printf 'y\n' | tool --set lines=1 --set time=null
  check 'oh-my-posh config export --config "$T/repo/$CONFIG" >/dev/null 2>&1' "oh-my-posh cannot read a one-line config"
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

# Each value of each answer at least once, and a fixed random sample. Each
# config renders with no error, with status 0 and 1, on the left and right.
test_answer_combinations_render() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  py '
import json, os, random, subprocess
os.makedirs(prompt.CACHE, exist_ok=True)
rnd = random.Random(5)
def any_answers():
    return {k: rnd.choice(o)[1] for k, _, o, _ in prompt.QUESTIONS}
sample = [any_answers() for _ in range(100)]
for key, _, options, cond in prompt.QUESTIONS:
    for _, value in options:
        c = any_answers()
        while cond and not cond(c):
            c = any_answers()
        sample.append(dict(c, **{key: value}))
bad = 0
for i, c in enumerate(sample):
    path = "%s/c%d.json" % (prompt.CACHE, i)
    with open(path, "w") as f:
        f.write(prompt.dumps(prompt.build(c)))
    for kind in ("primary", "right"):
        for status in ("0", "1"):
            r = subprocess.run(["oh-my-posh", "print", kind, "-c", path, "--shell", "zsh",
                                "--status", status, "--job-count", "1", "--pwd", prompt.CWD], env=prompt.ENV,
                               capture_output=True, text=True)
            out = r.stdout + r.stderr
            if r.returncode or (kind == "primary" and not r.stdout.strip()) or any(
                    e in out for e in ("<no value>", "can'"'"'t evaluate", "unable")):
                bad += 1
                if bad <= 3:
                    print("bad render: %s %s %s\n%s" % (kind, status, json.dumps(c), out))
print("%d configs, %d bad renders" % (len(sample), bad))
' >"$T/out" 2>&1
  check 'grep -q " 0 bad renders" "$T/out"' "a combination of answers does not render"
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

test_back_at_the_first_question_stays() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  printf '2\nb\n' | tool
  check 'grep -q "This is the first question" "$T/out"' "no message for b at the first question"
  check '[ "$(grep -c "== Prompt style ==" "$T/out")" = 2 ]' "the first question did not show again"
  teardown
}

test_tool_reads_utf8_in_another_locale() {
  setup
  need "$PY" || { teardown; return; }
  # macOS: en_US.ISO8859-1. Linux: en_US.iso88591.
  latin1=$(locale -a 2>/dev/null | grep -i -x 'en_US\.iso8859-\{0,1\}1' | head -n 1)
  if [ -z "$latin1" ]; then skip "no en_US Latin-1 locale"; teardown; return; fi
  LC_ALL=$latin1 tool --check; rc=$?
  check '[ $rc = 0 ]' "--check fails in a Latin-1 locale"
  printf 'y\n' | LC_ALL=$latin1 tool --set time=null; rc=$?
  check '[ $rc = 0 ] && ! grep -q Traceback "$T/out"' "--set fails in a Latin-1 locale"
  teardown
}

test_set_of_a_key_with_no_effect_gives_a_note() {
  setup
  need "$PY" || { teardown; return; }
  printf 'y\n' | tool --set bg=c240
  check 'grep -q "bg has no effect" "$T/out"' "no note for a key with no effect"
  check 'grep -q "\"bg\": \"c240\"" "$T/repo/$ANSWERS"' "the answer was not written"
  printf 'y\n' | tool --set style=classic --set bg=c234
  check '! grep -q "has no effect" "$T/out"' "a note for a key with an effect"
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

test_set_writes_both_files() {
  setup
  need "$PY" || { teardown; return; }
  rm -f "$T/repo/zsh/"*.bak
  printf 'y\n' | tool --set time=null --set spacing=false
  check 'grep -q "\"time\": null" "$T/repo/$ANSWERS"' "time not written"
  check 'grep -q "\"spacing\": false" "$T/repo/$ANSWERS"' "spacing not written"
  check '! grep -q "\"type\": \"time\"" "$T/repo/$CONFIG"' "the config still has a time segment"
  check '! ls "$T/repo/zsh/"*.bak >/dev/null 2>&1' "a backup in the repo"
  check '! ls "$XDG_CACHE_HOME/mbconfigs-prompt/"*.bak >/dev/null 2>&1' "a backup with no hand edit"
  check 'grep -q "./setup.sh configs" "$T/out"' "next commands not shown"
  tool --check; rc=$?
  check '[ $rc = 0 ]' "the written files do not match"
  teardown
}

test_set_with_no_answer_changes_nothing() {
  setup
  need "$PY" || { teardown; return; }
  before=$(snapshot)
  tool --set time=null
  check '[ "$(snapshot)" = "$before" ]' "the files changed with no answer"
  check 'grep -q "Nothing was changed" "$T/out"' "no message"
  printf 'y\n' | tool --set sep=slanted
  check 'grep -q "No change" "$T/out"' "a set to the same value is a change"
  check '[ "$(snapshot)" = "$before" ]' "the files changed with the same value"
  teardown
}

test_hand_edit_is_not_overwritten() {
  setup
  need "$PY" || { teardown; return; }
  rm -f "$T/repo/zsh/"*.bak
  hand_edit
  before=$(snapshot)
  printf 'y\ny\n' | tool --set time=null
  check '[ "$(snapshot)" = "$before" ]' "the tool overwrote a hand edit"
  check 'grep -q "final_space" "$T/out"' "the hand edit was not shown"
  printf 'o\ny\n' | tool --set time=null
  check 'grep -q "\"final_space\": true" "$T/repo/$CONFIG"' "overwrite kept the hand edit"
  check 'grep -q "\"final_space\": false" "$XDG_CACHE_HOME/mbconfigs-prompt/oh-my-posh.json.bak"' "no backup of the hand edit"
  check '! ls "$T/repo/zsh/"*.bak >/dev/null 2>&1' "a backup in the repo"
  teardown
}

test_overwrite_with_no_change_of_answers() {
  setup
  need "$PY" || { teardown; return; }
  hand_edit
  printf 'o\ny\n' | tool --set sep=slanted
  tool --check; rc=$?
  check '[ $rc = 0 ]' "overwrite with the same answers did not write"
  teardown
}

test_bad_answers_are_rejected() {
  setup
  need "$PY" || { teardown; return; }
  tool --set time=noon; rc=$?
  check '[ $rc = 2 ] && grep -q "bad value for time: noon" "$T/out"' "accepted a bad --set value"
  tool --set colour=red; rc=$?
  check '[ $rc = 2 ] && grep -q "KEY=VALUE" "$T/out"' "accepted a bad --set key"
  sed 's/"style"/"colour"/' "$T/repo/$ANSWERS" > "$T/a" && mv "$T/a" "$T/repo/$ANSWERS"
  tool --check; rc=$?
  check '[ $rc = 2 ] && grep -q "unknown key in $ANSWERS: colour" "$T/out"' "accepted an unknown key"
  sed 's/"colour": "rainbow"/"style": "neon"/' "$T/repo/$ANSWERS" > "$T/a" && mv "$T/a" "$T/repo/$ANSWERS"
  tool --check; rc=$?
  check '[ $rc = 2 ] && grep -q "bad value for style" "$T/out"' "accepted a bad value"
  sed 's/"style": "neon"/"style": "rainbow"/; s/"lines": 2/"lines": true/' "$T/repo/$ANSWERS" > "$T/a" && mv "$T/a" "$T/repo/$ANSWERS"
  tool --check; rc=$?
  check '[ $rc = 2 ] && grep -q "bad value for lines" "$T/out"' "accepted true for a number"
  teardown
}

test_setup_prompt_with_no_input_changes_nothing() {
  setup
  need "$PY" oh-my-posh || { teardown; return; }
  before=$(snapshot)
  (cd "$T" && copy_setup_sh prompt); rc=$?
  check '[ $rc = 0 ]' "setup.sh prompt failed"
  check '[ "$(snapshot)" = "$before" ]' "setup.sh prompt changed the files"
  check 'grep -q "No change" "$T/out"' "no message"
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

test_doctor_warns_after_a_hand_edit() {
  setup
  need "$PY" || { teardown; return; }
  ${MBC_TEST_BASH:-bash} "$T/repo/lib/configs.sh" check --modules zsh >"$T/out" 2>&1
  check '! grep -q "does not match" "$T/out"' "warned with no hand edit"
  hand_edit
  ${MBC_TEST_BASH:-bash} "$T/repo/lib/configs.sh" check --modules zsh >"$T/out" 2>&1
  check 'grep -q "zsh/oh-my-posh.json does not match zsh/oh-my-posh.answers.json" "$T/out"' "no warning after a hand edit"
  teardown
}

run_tests
