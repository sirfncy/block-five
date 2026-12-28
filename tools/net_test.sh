#!/bin/bash
# Online-prov utan fönster: värd + två klienter på den här datorn, cirka 45 sekunder.
. "$(dirname "$0")/_godot.sh"
T="$(mktemp -d)"
run() { "$GODOT" --headless --path . res://tools/net_test.tscn -- --role=$1 --out="$T" --autopilot=1 --no-server=1 --no-save=1 "${@:2}" >"$T/$1.log" 2>&1; echo $? >"$T/$1.code"; }
run host --profile=draft_mac & run a --profile=pc_60fps --net-lag=40 & run b --profile=draft_mac & wait
BAD=0
for r in host a b; do
  grep -E "^  (ok|FEL)|KLAR" "$T/$r.log"
  grep -E "SCRIPT ERROR|ERROR:|^ +at:|^ +GDScript" "$T/$r.log" | grep -v "still in use at exit" | grep -A2 -E "ERROR" | head -20 | grep . && BAD=1
  [ "$(cat "$T/$r.code")" = 0 ] || BAD=1
done
python3 -I tools/net_compare.py "$T" || BAD=1
if [ $BAD = 0 ]; then rm -rf "$T"; echo; echo "ONLINE: ALLT GRÖNT"; else echo; echo "NÅGOT ÄR FEL – loggar i $T"; exit 1; fi
