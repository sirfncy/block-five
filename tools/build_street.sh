#!/bin/bash
# Modellerar om gatans saker i Blender (utan fönster). Behövs bara när tools/build_street.py ändrats.
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
"$BL" -b --factory-startup --python-exit-code 1 -P tools/build_street.py | grep -E "DEL|KLAR|Error|Traceback|line "
