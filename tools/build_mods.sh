#!/bin/bash
# Modellerar om mittendelar, bakdelar, extra däck och föraren i Blender (utan fönster).
# Behövs bara när tools/build_mods.py eller tools/build_driver.py ändrats.
#   ./tools/build_mods.sh [seat|rear|wheel|driver|hazards] [utkast]     utkast = snabb, grov skuggning
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
G=(seat rear wheel driver hazards); [[ "$1" =~ ^(seat|rear|wheel|driver|hazards)$ ]] && { G=("$1"); shift; }
for g in "${G[@]}"; do
  P=tools/build_mods.py; [ "$g" = driver ] && P=tools/build_driver.py; [ "$g" = hazards ] && P=tools/build_hazards.py
  "$BL" -b --factory-startup -t 1 --python-exit-code 1 -P "$P" -- "$g" "$@" | grep --line-buffered -E "DEL|KLAR|Error|Traceback|line " &
done
wait
