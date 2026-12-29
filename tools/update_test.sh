#!/bin/bash
# Provar självuppdateringen utan fönster och utan GitHub, cirka en minut.
# Bygger en låtsasversion ur en kopia av projektet och låter det exporterade Mac-spelet hämta den.
. "$(dirname "$0")/_godot.sh"
export GODOT
T="$(mktemp -d)"; PORT=8765; SRV=""; APP=""
trap '[ -n "$SRV" ] && kill $SRV 2>/dev/null; [ -n "$APP" ] && kill $APP 2>/dev/null; rm -rf "$T"' EXIT
BAD=0
ok() { if eval "$2"; then echo "  ok    $1"; else echo "  FEL   $1"; BAD=1; fi; }
exp() { (cd "$1" && "$GODOT" --headless --path . "$2" "$3" "$4" 2>&1 | grep -E "ERROR"); }
setver() { python3 -I -c 'import json,sys;p,v,n,s=sys.argv[1:];json.dump({"version":v,"name":n,"shell":s},open(p,"w"))' "$@"; }

for v in old new; do rsync -a --exclude .git --exclude build "$ROOT/" "$T/$v/"; mkdir -p "$T/$v/build"; rm -f "$T/$v/releases/"*.json; done
S="$(python3 tools/make_update.py shell)"
setver "$T/old/version.json" 9.0.0 GAMMAL "$S"; setver "$T/new/version.json" 9.0.1 NYARE "$S"
# egen användarmapp, så att provet aldrig rör ditt riktiga spel
for v in old new; do sed -i '' 's/^config\/name=.*/config\/name="B5 uppdateringsprov"/' "$T/$v/project.godot"; done
printf 'class_name ProvKlass\nextends RefCounted\nstatic func hej() -> String:\n\treturn "NY KLASS FUNKAR"\n' > "$T/new/scripts/core/prov_klass.gd"
sed -i '' 's/^func _ready() -> void:/func _ready() -> void:\
	print(ProvKlass.hej())/' "$T/new/scripts/main.gd"
(cd "$T/new" && "$GODOT" --headless --path . --import >/dev/null 2>&1)
# i följd: samtidiga exporter delar en temporär fil i Godot
exp "$T/old" --export-release macOS "$T/old/build/app.zip"
exp "$T/old" --export-pack macOS "$T/old/build/pack-macos.zip"
exp "$T/new" --export-pack macOS "$T/new/build/pack-macos.zip"
for v in old new; do cp "$T/$v/build/pack-macos.zip" "$T/$v/build/pack-windows.zip"; done
python3 "$T/old/tools/make_update.py" pack 9.0.0 "$T/old/build" >/dev/null
cp "$T/old/releases/9.0.0.json" "$T/new/releases/"
python3 "$T/new/tools/make_update.py" pack 9.0.1 "$T/new/build"
unzip -q "$T/old/build/app.zip" -d "$T/app"; X="$(ls -d "$T"/app/*.app)/Contents/MacOS"; X="$X/$(ls "$X" | head -1)"
U="$HOME/Library/Application Support/Godot/app_userdata/B5 uppdateringsprov"; rm -rf "$U"
python3 -m http.server $PORT --bind 127.0.0.1 --directory "$T/new/build" >/dev/null 2>&1 & SRV=$!
go() { "$X" --headless -- --update-from=http://127.0.0.1:$PORT --no-save=1 >"$T/$1.log" 2>&1 & APP=$!; sleep "$2"; kill $APP 2>/dev/null; wait $APP 2>/dev/null; APP=""; }

go 1 6; ok "första starten kör gamla versionen" 'grep -q "BLOCK FIVE 9.0.0" "$T/1.log"'
ok "uppdateringen hämtas i bakgrunden" 'grep -q "9.0.1 hämtad" "$T/1.log"'
go 2 6; ok "andra starten kör nya versionen" 'grep -q "BLOCK FIVE 9.0.1 – NYARE (uppdaterad från 9.0.0)" "$T/2.log"'
ok "ändrad kod och helt ny klass används" 'grep -q "NY KLASS FUNKAR" "$T/2.log"'
ok "inga fel i loggen" '! grep -E "SCRIPT ERROR|ERROR:" "$T/1.log" "$T/2.log" | grep -v "still in use"'
ok "godkänd efter lyckad start" 'grep -q "\"tries\":0" "$U/update/state.json"'
cp "$U/update/state.json" "$T/good.json"; cp "$U/update/9.0.1.zip" "$T/good.zip"
rm -rf "$U"; "$X" --headless -- --update-from=http://127.0.0.1:$PORT --no-save=1 --restart-when-ready=1 >"$T/r.log" 2>&1 &
# vänta på händelserna i stället för en fast tid: laddningen varierar med datorn
till() { for i in $(seq 90); do eval "$1" && break; sleep 0.5; done; echo "        ($2 efter $((i / 2)) s)"; }
till 'grep -qs "9.0.1 – NYARE" "$U/logs/godot.log"' "omstartad"
till 'grep -qs "\"tries\":0" "$U/update/state.json"' "godkänd"
sleep 2
ok "STARTA OM-knappen startar nya versionen, en gång" 'grep -q "9.0.1 – NYARE" "$U/logs/godot.log" && [ "$(pgrep -f "$T/app/" | wc -l)" -eq 1 ]'
ok "godkänd efter omstart med knappen" 'grep -q "\"tries\":0" "$U/update/state.json"'
pkill -f "$T/app/"; sleep 1; cp "$T/good.json" "$U/update/state.json"; cp "$T/good.zip" "$U/update/9.0.1.zip"
printf x >> "$U/update/9.0.1.zip"; mv "$T/new/build/update.json" "$T/u.json"
go 3 3; ok "skadad fil används inte" 'grep -q "BLOCK FIVE 9.0.0" "$T/3.log" && ! grep -q "NY KLASS" "$T/3.log"'
cp "$T/good.zip" "$U/update/9.0.1.zip"; sed 's/"tries":0/"tries":3/' "$T/good.json" >"$U/update/state.json"; mv "$T/u.json" "$T/new/build/update.json"
go 4 5; ok "version som kraschar vid start väljs bort" 'grep -q "går tillbaka till 9.0.0" "$T/4.log" && ! grep -q "hämtad" "$T/4.log"'
rm "$U/update/state.json"; sed -i '' 's/"sha256": "..../"sha256": "0000/' "$T/new/build/update.json"
go 5 5; ok "fel kontrollsumma avvisas" '! grep -q "hämtad" "$T/5.log" && [ ! -f "$U/update/state.json" ]'
rm -rf "$U"
[ $BAD = 0 ] && echo "UPPDATERING: ALLT GRÖNT" || { echo "NÅGOT ÄR FEL"; tail -20 "$T"/[12].log; exit 1; }
