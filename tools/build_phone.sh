#!/bin/bash
# Renderar mobilkontrollens ratt, pedaler och golv och packar blodet för webben.
# Behövs bara när tools/build_phone.py eller assets/blood ändrats.
#   ./tools/build_phone.sh [wheel|gas|brake|drift|floor|blood] [utkast]     utkast = snabb och kornig
cd "$(dirname "$0")/.." || exit 1
BL="${BLENDER:-/Applications/Blender.app/Contents/MacOS/Blender}"
[ -x "$BL" ] || { echo "Hittar inte Blender. Installera från blender.org eller sätt BLENDER=/sökväg."; exit 1; }
G=(wheel gas brake drift floor blood); [[ "$1" =~ ^(wheel|gas|brake|drift|floor|blood)$ ]] && { G=("$1"); shift; }
for g in "${G[@]}"; do
  PYTHONWARNINGS=ignore "$BL" -b --factory-startup -t 2 --python-exit-code 1 -P tools/build_phone.py -- "$g" "$@" | grep --line-buffered -E "BILD|Error:|Traceback|, line " &
done
wait
