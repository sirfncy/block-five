#!/bin/bash
# Kontrollerar att varje fil i assets/ står i ATTRIBUTION.md och att inget är för stort för GitHub.
cd "$(dirname "$0")/.." || exit 1
BAD=0; N=0
while IFS= read -r f; do
  N=$((N+1)); b="$(basename "$f")"
  grep -qF "$b" assets/ATTRIBUTION.md || { echo "SAKNAR LICENSRAD: $f"; BAD=1; }
  [ "$(stat -f%z "$f" 2>/dev/null || stat -c%s "$f")" -gt 50000000 ] && { echo "FÖR STOR (>50 MB): $f"; BAD=1; }
done < <(find assets -type f ! -name "*.import" ! -name "*.md" ! -name ".*" ! -path "*/baked/*")
[ $BAD = 0 ] && echo "$N filer kontrollerade, alla har licens." || exit 1
