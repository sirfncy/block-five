#!/bin/bash
# Bakar om zombiernas ytor i Blender (utan fönster, ~1 min) och lägger in dem i spelet.
#   ./tools/skin_zombies.sh [man office shambler woman]
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
P=(); for n in ${@:-man office shambler woman}; do
  "$BL" -b --factory-startup --python-exit-code 1 -P tools/skin_zombies.py -- "$n" 2>&1 | grep -E "KLAR|täckning|form|Error|Traceback|line " & P+=($!)
done
wait "${P[@]}"
./tools/bake_zombies.sh --only-tex
