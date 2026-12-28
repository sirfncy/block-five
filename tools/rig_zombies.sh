#!/bin/bash
# Riggar om zombierna i Blender (utan fönster). Behövs bara när assets/zombies/original byts.
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
"$BL" -b --factory-startup --python-exit-code 1 -P tools/rig_zombies.py | grep -E "KLAR|Error|vikter|Traceback|line " && ./tools/bake_zombies.sh
