#!/usr/bin/env bash
# Tests: ./t.sh [filter ...]   Runs only matching tests; no filter = full suite.
cd "$(dirname "$0")"
G="/c/Program Files/Godot/Godot.exe"
if [ ! -f .godot/global_script_class_cache.cfg ] || [ -n "$(find src -name '*.gd' -newer .godot/global_script_class_cache.cfg -print -quit)" ]; then
  "$G" --headless --import >/dev/null 2>&1; touch .godot/global_script_class_cache.cfg
fi
"$G" --headless -s tests/run.gd -- "$@" 2>&1 | grep -v "^Godot Engine\|^$" | awk '!s[$0]++' | head -${MAX:-90}
exit ${PIPESTATUS[0]}
