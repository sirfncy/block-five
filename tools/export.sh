#!/bin/bash
# Bygger färdiga spel att dela.   ./tools/export.sh windows   eller   ./tools/export.sh mac
. "$(dirname "$0")/_godot.sh"
mkdir -p build && touch build/.gdignore
case "${1:-windows}" in
  windows)
    rm -rf build/windows build/block-five-windows.zip; mkdir -p build/windows
    "$GODOT" --headless --path . --export-release "Windows" build/windows/BlockFive.exe 2>&1 | grep -E "ERROR|WARN"
    cp PC_TEST_CHECKLIST.md assets/ATTRIBUTION.md assets/fonts/OFL.txt build/windows/
    printf '@echo off\r\nchcp 65001 >nul\r\necho Prestandaprov: fyra vyer i 40 sekunder...\r\nstart /wait "" "%%~dp0BlockFive.exe" -- --bench --profile=pc_60fps\r\n' > build/windows/PRESTANDATEST.bat
    [ -s build/windows/BlockFive.exe ] || { echo "EXPORTEN MISSLYCKADES"; exit 1; }
    (cd build/windows && zip -qr ../block-five-windows.zip .) && ls -lh build/block-five-windows.zip ;;
  mac)
    rm -f build/block-five-mac.zip
    "$GODOT" --headless --path . --export-release "macOS" build/block-five-mac.zip 2>&1 | grep -E "ERROR|WARN"
    [ -s build/block-five-mac.zip ] || { echo "EXPORTEN MISSLYCKADES"; exit 1; }
    ls -lh build/block-five-mac.zip ;;
esac
