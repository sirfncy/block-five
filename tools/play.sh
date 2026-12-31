#!/bin/bash
# Startar spelet.   ./tools/play.sh            = mac_60fps
#                   ./tools/play.sh pc_60fps   = pc-profilen
. "$(dirname "$0")/_godot.sh"
exec "$GODOT" --path . -- --profile="${1:-mac_60fps}"
