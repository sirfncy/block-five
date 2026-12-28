#!/bin/bash
# Visar QR-koden i terminalen och skriver ut vad mobilen skickar. Inget fönster öppnas.
. "$(dirname "$0")/_godot.sh"
exec "$GODOT" --headless --max-fps 120 --path . res://tools/qr_server.tscn
