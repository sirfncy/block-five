# Text till itch.io och GitHub

> ## 18+
> Spelet innehåller grovt tecknat våld, blod och kroppar som krossas. Det är inte för barn.

# BLOCK FIVE: ZOMBIE RUN
**5 LAPS. UNTESTED RIGS. NOTHING SURVIVES.**

Bygg en lådbil av skrot. Provkör den för att få veta vad den går för. Kör fem varv runt kvarteret med en svärm hakande i bakhjulen och zombies som kommer rakt emot dig.

- 1–4 spelare i delad skärm, tangentbord, handkontroll eller mobilen som ratt
- Online: en spelare är värd, resten ansluter med en kod
- Bilar som tappar hjul, plogar och lyktor när de smäller
- En svärm som inte går att varva. Blir du ikapphunnen är du ute
- Tre svårigheter: Kvartersvakt, Skymning, Mardröm

## Vilken fil?
| Fil | För | Profil |
|---|---|---|
| `block-five-windows.zip` | Windows-PC med grafikkort | `pc_60fps`: 620 zombies, reflektioner, dimma, skuggor |
| `block-five-mac.zip` | Mac | `mac_60fps`: nästan samma grafik, 320 zombies, samma spel. `draft_mac` finns för äldre datorer |

Byt profil i lobbyn eller med F4. Alla i ett onlinespel kan ha olika profil.

**Windows:** packa upp hela zip-filen och starta `BlockFive.exe`. Visas "Windows skyddade datorn", välj Mer information och Kör ändå. Spelet är inte signerat.
**Mac:** första gången stoppar macOS spelet. Öppna Systeminställningar, Integritet och säkerhet, och välj Öppna ändå.

**Uppdateringar:** spelet hämtar nya versioner själv i lobbyn. Tryck STARTA OM när knappen visas.

## Kontroller
| | Tangentbord | Handkontroll | Mobil |
|---|---|---|---|
| Gas / broms, back | W S eller pilar | Höger / vänster avtryckare, eller A / X | Höger tumme, glid mellan GAS och BROMS |
| Styr | A D eller pilar | Vänster spak | Vänster tumme |
| Handbroms | Mellanslag | B | – |
| Titta bakåt | C | – | – |
| Mätvärden / profil / helskärm | F3 / F4 / F11 | | |

**Mobil:** skanna QR-koden i lobbyn. Mobilen måste vara på samma wifi. Ingen app behövs.

## Spela online
1. Värden trycker **ONLINE**, **STARTA SOM VÄRD** och skickar koden.
2. De andra trycker **ONLINE**, skriver koden och trycker **ANSLUT**.
3. Sitter ni i olika hem trycker värden också på **ÖPPNA FÖR INTERNET**. Klarar inte routern det går det att använda Tailscale eller öppna UDP 5077 i routern.

Koden innehåller värdens IP-adress. Dela den bara med dem du spelar med. Alla måste ha samma version.

## Uppgifter för itch.io
- Pris: gratis. Typ: Downloadable. Plattform: Windows, macOS
- Innehåll: markera för vuxna. AI-innehåll: ja, zombiemodellerna och delar av koden
- Taggar: racing, zombies, local-multiplayer, split-screen, online-multiplayer, gore
- Licenser: se `assets/ATTRIBUTION.md`. `assets/fonts/OFL.txt` följer med i spelet
