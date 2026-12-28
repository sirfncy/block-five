# BLOCK FIVE: ZOMBIE RUN
**5 LAPS. UNTESTED RIGS. NOTHING SURVIVES.** · 18+

Bygg en lådbil, kör fem varv runt kvarteret och håll undan för svärmen. 1–4 spelare i delad skärm och online.

## Kom igång på Mac
Kräver [Godot 4.7](https://godotengine.org/download). Skripten hittar Godot i Program eller Hämtade filer.

| Kommando | Gör |
|---|---|
| `./tools/play.sh` | Startar spelet |
| `./tools/editor.sh` | Öppnar projektet i Godot |
| `./tools/qr.sh` | Bara mobilkontrollen, utan spelfönster |
| `./tools/smoke_test.sh` | Test av regler och två hela lopp, utan fönster |
| `./tools/net_test.sh` | Onlinetest med tre spel på samma dator, utan fönster |
| `./tools/export.sh windows` | Bygger `build/block-five-windows.zip` |
| `./tools/export.sh mac` | Bygger `build/block-five-mac.zip` |

## Online
En spelare trycker **ONLINE** och **STARTA SOM VÄRD**, de andra skriver koden. Det finns ingen central server: värdens dator är servern.
Varje dator kör sin egen bil, så styrningen är alltid direkt. Värden bestämmer över svärmen, zombies och resultatet.
Över internet: **ÖPPNA FÖR INTERNET** ber routern släppa in UDP 5077. Fungerar inte det, använd [Tailscale](https://tailscale.com) eller öppna porten själv.
Det finns inget fuskskydd. Spela med folk du känner.

## Var finns vad
- `config/quality_profiles.json` grafikprofiler, `draft_mac` och `pc_60fps`
- `refs/` dina foton av kvarteret, kopplas in via filnamn. Se [refs/README.md](refs/README.md)
- `scripts/race` lopp och nät, `scripts/car` byggare och bil, `scripts/zombies` svärmen, `scripts/world` kvarteret
- `qr_controller/` mobilkontrollen: webbsida och QR-kod
- [PC_TEST_CHECKLIST.md](PC_TEST_CHECKLIST.md), [ITCH_RELEASE.md](ITCH_RELEASE.md), [assets/ATTRIBUTION.md](assets/ATTRIBUTION.md)

## Om Jolt saknas
Jolt följer med Godot sedan 4.4 och är redan valt. Säger Godot att fysikmotorn saknas: Projekt, Projektinställningar, Fysik, 3D, Physics Engine, välj **GodotPhysics3D** och starta om. Spelet går att köra, men skrothögar blir skakigare.
