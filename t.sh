#!/usr/bin/env bash
# Tests: ./t.sh [filter ...]   Runs only matching tests, with all they print; no filter = full suite, side by side, failures only.
cd "$(dirname "$0")"
G="/c/Program Files/Godot/Godot.exe"
if [ ! -f .godot/global_script_class_cache.cfg ] || [ -n "$(find src -name '*.gd' -newer .godot/global_script_class_cache.cfg -print -quit)" ]; then
  "$G" --headless --import >/dev/null 2>&1; touch .godot/global_script_class_cache.cfg
fi
if [ $# = 0 ]; then
  # one process per file, and one per test for the slow files; every process must report its result
  jobs=$(for f in tests/t_*.gd; do n=${f#tests/t_}; n=${n%.gd}
    case $n in match|traffic|single|net) grep -o '^func test_[a-z0-9_]*' "$f" | sed "s/func test_/$n./";; *) echo "$n.";; esac; done)
  out=$(echo "$jobs" | MAX=2000 xargs -P 8 -I{} bash -c './t.sh {} 2>&1 | grep "^FAIL\|^    x \|SCRIPT ERROR\| tests, "')
  echo "$out" | grep -v " tests, "
  echo "$out" | awk -v want="$(echo "$jobs" | wc -l)" '/ tests, /{t+=$1; c+=$3; f+=$5; n++} END{print t" tests, "c" checks, "f" failures, "n" of "want" parts, '"$SECONDS"' s"; exit (f>0 || n!=want)}'
  exit $?
fi
"$G" --headless -s tests/run.gd -- "$@" 2>&1 | grep -v "^Godot Engine\|^$" | awk '!s[$0]++' | head -${MAX:-90}
exit ${PIPESTATUS[0]}
