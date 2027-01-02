#!/bin/bash
# Röktest utan fönster, cirka 20 sekunder. Alla Godot-fel räknas som underkänt.
. "$(dirname "$0")/_godot.sh"
T="$(mktemp -d)"
run() { "$GODOT" --headless "${@:2}" >"$T/$1.log" 2>&1; echo $? >"$T/$1.code"; }
run regler --path . res://tools/smoke_test.tscn -- --part=rules --profile=draft_mac &
run lopp-mac --fixed-fps 60 --path . res://tools/smoke_test.tscn -- --part=race --seed=3 --profile=mac_60fps --no-server=1 &
run lopp-pc --fixed-fps 60 --path . res://tools/smoke_test.tscn -- --part=race --seed=4 --profile=pc_ultra --no-server=1 &
run hinder --fixed-fps 60 --path . res://tools/smoke_test.tscn -- --part=hazards --profile=mac_60fps --no-server=1 &
run korning --fixed-fps 60 --path . res://tools/drive_test.tscn -- --profile=mac_60fps --no-server=1 &
run kvalitet --path . res://tools/quality_test.tscn -- --gpu-ms=4 --no-server=1 &
wait
BAD=0
for n in regler lopp-mac lopp-pc hinder korning kvalitet; do
  echo "=== $n"
  grep -E "^  |^[A-ZÅÄÖ][a-zåäö]|^KVALITETSPROV|kontroller" "$T/$n.log" | grep -vE "Godot Engine|^ +at:"
  # skräp som städas vid avslut är ofarligt, allt annat är fel
  if grep -E "SCRIPT ERROR|ERROR:|Parse Error" "$T/$n.log" | grep -v "still in use at exit"; then BAD=1; fi
  [ "$(cat "$T/$n.code")" = 0 ] && grep -qE "(RÖKTEST|KVALITETSPROV) GODKÄNT" "$T/$n.log" || BAD=1
done
rm -rf "$T"
if [ $BAD = 0 ]; then echo; echo "ALLT GRÖNT"; else echo; echo "NÅGOT ÄR FEL – kopiera texten ovan till Claude"; exit 1; fi
