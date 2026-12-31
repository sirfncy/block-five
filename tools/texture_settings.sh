#!/bin/bash
# Ställer in nya 3D-texturer rätt (grafikkortskomprimering + mipmaps) och importerar om dem.
cd "$(dirname "$0")/.." || exit 1
. tools/_godot.sh # skapar .import-filer för det som är nytt
# Blenders JPEG:er kan fastna som "valid=false": skriv om dem och glöm det gamla försöket.
for f in $(grep -l "^valid=false" assets/props/*.import assets/blood/*.import 2>/dev/null); do
  i="${f%.import}"
  case "$i" in *.jpg) sips -s format jpeg -s formatOptions 86 --deleteProperty profile "$i" --out "$i" >/dev/null 2>&1;; esac
  sed -i '' '/^valid=false$/d' "$f"
  rm -f ".godot/imported/$(basename "$i")"-*
done
for f in assets/props/*.jpg.import assets/blood/*.png.import assets/street/*.png.import; do
  sed -i '' -e 's|^compress/mode=.*|compress/mode=2|' -e 's|^mipmaps/generate=.*|mipmaps/generate=true|' -e 's|^detect_3d/compress_to=.*|detect_3d/compress_to=0|' "$f"
  case "$f" in *_nor.jpg.import) sed -i '' 's|^compress/normal_map=.*|compress/normal_map=1|' "$f";; esac
done
# gränssnittets blod ritas platt: liten fil, ingen blockkomprimering
sed -i '' -e 's|^compress/mode=.*|compress/mode=1|' -e 's|^compress/lossy_quality=.*|compress/lossy_quality=0.86|' assets/blood/ui_*.png.import
# linsens blod och glas ligger tätt på skärmen: helt utan förluster
sed -i '' -e 's|^compress/mode=.*|compress/mode=0|' assets/blood/lens.png.import assets/blood/lens_time.png.import assets/blood/glass.png.import
# lutningarna tål inte den enklare blockkomprimeringen
for f in blood/splats blood/drips blood/brush blood/hand blood/blood_tile street/ground; do sed -i '' -e 's|^compress/high_quality=.*|compress/high_quality=true|' "assets/$f.png.import"; done
rm -f .godot/b5_stamp
. tools/_godot.sh
