#!/bin/bash
# Räknar fram blodtexturerna igen. Behövs bara när tools/make_blood.py ändrats.
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
for w in ${1:-splat drips brush hand tile lens glass title grunge}; do
  "$BL" -b --factory-startup -t 2 --python-exit-code 1 -P tools/make_blood.py -- $w | grep -E "BILD|Error|Traceback|line " &
done
wait
