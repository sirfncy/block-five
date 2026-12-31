#!/bin/bash
# Bakar om zombie-animationerna. Behövs bara när filerna i assets/zombies/source byts.
. "$(dirname "$0")/_godot.sh"
"$GODOT" --headless --path . res://tools/bake_zombies.tscn -- "$@" && "$GODOT" --headless --path . --import >/dev/null 2>&1
