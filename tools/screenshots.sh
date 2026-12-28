#!/bin/bash
# Sparar bilder av alla lägen i build/shots/ (fönstret ligger utanför skärmen, tar ~35 s).
. "$(dirname "$0")/_godot.sh"
mkdir -p build && touch build/.gdignore
"$GODOT" --path . --position 6000,200 --resolution 1600x900 res://tools/screenshots.tscn -- --profile="${1:-pc_60fps}"
