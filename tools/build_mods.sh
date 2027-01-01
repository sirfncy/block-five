#!/bin/bash
# Modellerar om mittendelar, bakdelar och extra däck i Blender (utan fönster). Behövs bara när tools/build_mods.py ändrats.
#   ./tools/build_mods.sh [seat|rear|wheel] [utkast]     utkast = snabb, grov skuggning
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
G=(seat rear wheel); [[ "$1" =~ ^(seat|rear|wheel)$ ]] && { G=("$1"); shift; }
for g in "${G[@]}"; do
  "$BL" -b --factory-startup -t 1 --python-exit-code 1 -P tools/build_mods.py -- "$g" "$@" | grep --line-buffered -E "DEL|KLAR|Error|Traceback|line " &
done
wait
