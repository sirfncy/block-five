#!/bin/bash
# Räknar fram gatans texturer igen. Behövs bara när tools/make_street_tex.py ändrats.
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
"$BL" -b --factory-startup -t 2 --python-exit-code 1 -P tools/make_street_tex.py | grep -E "BILD|Error|Traceback|line "
