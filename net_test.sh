#!/usr/bin/env bash
# Host + 2 clients through the deployed Worker.  ./net_test.sh direct|relay [lag_ms_each_way] [loss] [games] [swap]
cd "$(dirname "$0")"
G="/c/Program Files/Godot/Godot.exe"
MODE=${1:-direct}; LAG=${2:-60}; LOSS=${3:-0.02}; GAMES=${4:-2}
mkdir -p build; F="$(cygpath -m "$PWD")/build/code_$MODE.txt"; rm -f "$F"
X="lag=$LAG loss=$LOSS ${5:-}"; [ "$MODE" = relay ] && X="$X relay"
"$G" --headless -- autotest host name=Host "file=$F" humans=3 games=$GAMES $X > build/n0_$MODE.log 2>&1 &
"$G" --headless -- autotest join name=Anna "file=$F" $X > build/n1_$MODE.log 2>&1 &
"$G" --headless -- autotest join name=Omar "file=$F" $X > build/n2_$MODE.log 2>&1 &
wait
grep -h "RESULT\|note\|start\|seats\|SCRIPT" build/n0_$MODE.log build/n1_$MODE.log build/n2_$MODE.log
A=$(grep -ho "sets .* | " build/n?_$MODE.log | sort -u | wc -l); N=$(grep -hc "RESULT.*sets" build/n0_$MODE.log build/n1_$MODE.log build/n2_$MODE.log | paste -sd+ | bc 2>/dev/null)
[ "$A" = 1 ] && [ "$(cat build/n?_$MODE.log | grep -c 'RESULT.*sets')" = 3 ] && echo "PASS $MODE: three machines agree" || { echo "FAIL $MODE"; exit 1; }
