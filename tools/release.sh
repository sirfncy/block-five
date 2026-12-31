#!/bin/bash
# Släpper en ny version. Alla som har spelet får den automatiskt.
#   ./tools/release.sh 0.1.2 "SMEKNAMN" "Vad som är nytt"
# Testar, bygger, uppdaterar sidan, committar, pushar och lägger ut filerna.
. "$(dirname "$0")/_godot.sh"
export GODOT
V="$1"; NAME="$2"; NOTES="$3"
stop() { echo "STOPP: $1"; exit 1; }
[[ "$V" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] && [ -n "$NAME" ] && [ -n "$NOTES" ] || stop 'skriv t.ex. ./tools/release.sh 0.1.2 "SMEKNAMN" "Vad som är nytt"'
[ "$(git branch --show-current)" = main ] || stop "byt till grenen main"
[ -z "$(git status --porcelain)" ] || stop "det finns ändringar som inte är committade"
git fetch -q --tags origin && [ -z "$(git log HEAD..origin/main --oneline 2>/dev/null)" ] || stop "GitHub har nyare ändringar, eller så saknas nät"
git rev-parse -q --verify "refs/tags/v$V" >/dev/null && stop "version $V finns redan"
LAST="$(git tag -l 'v*' | sed s/v// | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)"
[ -z "$LAST" ] || [ "$(printf '%s\n%s\n' "$LAST" "$V" | sort -t. -k1,1n -k2,2n -k3,3n | tail -1)" = "$V" ] || stop "$V är äldre än $LAST"
# en uppladdning som står still i en minut avbryts och görs om
push() { for _ in 1 2 3; do git -c http.postBuffer=209715200 -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=60 push -q origin main && return; sleep 5; done; return 1; }
undo() { git checkout -q -- . && git clean -fdq releases; stop "$1. Inget är släppt"; }

echo "1/4 Testar…"
L="$(mktemp -d)"
./tools/smoke_test.sh >"$L/a" 2>&1 & A=$!; ./tools/net_test.sh >"$L/b" 2>&1 & B=$!
wait $A || { cat "$L/a"; stop "röktestet"; }; wait $B || { cat "$L/b"; stop "onlinetestet"; }
# en trasig uppdaterare går inte att laga på distans, så den provas alltid
./tools/update_test.sh >"$L/d" 2>&1 || { cat "$L/d"; stop "uppdateringsprovet"; }
./tools/check_assets.sh || stop "licenser"

echo "2/4 Bygger $V…"
SHELL_ID="$(python3 tools/make_update.py shell)"
python3 -I -c 'import json,sys;json.dump(dict(zip(("version","name","shell","notes"),sys.argv[1:])),open("version.json","w"),ensure_ascii=False,indent=2)' "$V" "$NAME" "$SHELL_ID" "$NOTES"
sed -i '' -E "s/^(application\/(short_)?version)=.*/\1=\"$V\"/; s/^(application\/(file|product)_version)=.*/\1=\"$V.0\"/" export_presets.cfg
./tools/export.sh windows || undo "Windows-exporten"
./tools/export.sh mac || undo "Mac-exporten"
rm -f build/pack-*.zip build/update*
"$GODOT" --headless --path . --export-pack Windows build/pack-windows.zip >"$L/c" 2>&1; "$GODOT" --headless --path . --export-pack macOS build/pack-macos.zip >>"$L/c" 2>&1
grep "ERROR" "$L/c" && undo "paketen"
python3 tools/make_update.py pack "$V" build || undo "uppdateringspaketet"
python3 tools/update_page.py "$NOTES" || undo "sidan"

echo "3/4 Pushar…"
git add -A && git commit -q -m "Version $V – $NAME" -m "$NOTES" -m "Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>" && push || stop "pushen gick inte igenom, inget är släppt"

echo "4/4 Lägger ut…"
gh release create "v$V" build/block-five-windows.zip build/block-five-mac.zip build/update-windows.zip build/update-macos.zip build/update.json \
  --target "$(git rev-parse HEAD)" --title "$V – $NAME" --notes "$NOTES" || stop "filerna kom inte ut. Kör: gh release create v$V build/*.zip build/update.json"
git fetch -q --tags
echo; echo "SLÄPPT: $V – $NAME"
