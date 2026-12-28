# Hittar Godot och ser till att projektet är importerat. Används av de andra skripten.
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 1
[ -f project.godot ] || { echo "Fel mapp: $ROOT. Kör skriptet med ./tools/<namn>.sh"; exit 1; }
if [ -z "${GODOT:-}" ]; then
  for g in /Applications/Godot.app "$HOME/Applications/Godot.app" "$HOME/Downloads/Godot.app"; do
    [ -x "$g/Contents/MacOS/Godot" ] && GODOT="$g/Contents/MacOS/Godot" && break
  done
fi
[ -z "${GODOT:-}" ] && GODOT="$(command -v godot || true)"
if [ -z "$GODOT" ]; then
  echo "Hittar inte Godot. Ladda ner Godot 4.7 från https://godotengine.org/download och lägg den i Program."
  exit 1
fi
# Importera bara när något i assets/ eller refs/ är nytt eller bytt, till exempel ett foto.
STAMP="$(find assets refs qr_controller shaders -type f ! -name '*.import' ! -name '*.md' -exec stat -f '%N %z %m' {} + 2>/dev/null | sort | cksum)"
if [ ! -f .godot/global_script_class_cache.cfg ] || [ "$(cat .godot/b5_stamp 2>/dev/null)" != "$STAMP" ]; then
  echo "Nya filer: importerar (första gången tar det någon minut)…"
  "$GODOT" --headless --path . --import >/dev/null 2>&1
  echo "$STAMP" > .godot/b5_stamp
fi
