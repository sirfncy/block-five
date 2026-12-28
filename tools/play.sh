#!/bin/bash
# Startar spelet.   ./tools/play.sh            = draft_mac
#                   ./tools/play.sh pc_60fps   = pc-profilen
. "$(dirname "$0")/_godot.sh"
exec "$GODOT" --path . -- --profile="${1:-draft_mac}"
