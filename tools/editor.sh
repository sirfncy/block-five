#!/bin/bash
# Öppnar projektet i Godots redigerare. Tryck F5 där för att spela.
. "$(dirname "$0")/_godot.sh"
exec "$GODOT" --editor --path .
