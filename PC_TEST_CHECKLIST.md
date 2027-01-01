# Test på gaming-PC:n

Mål: minst **60 FPS i snitt** och **50 FPS som lägst (1 %)** med fyra vyer i 1080p. Cirka 15 minuter.

## 1. Installera
- [ ] Packa upp hela `block-five-windows.zip`, till exempel på skrivbordet
- [ ] Starta `BlockFive.exe`. Vid "Windows skyddade datorn": Mer information, Kör ändå
- [ ] Brandväggsrutan: tillåt **privata nätverk**. Annars når varken mobiler eller andra spelare datorn
- [ ] Lobbyn visar `GRAPHICS: PC ULTRA` (med separat grafikkort)

## 2. Prestanda
- [ ] Stäng spelet och dubbelklicka på `PRESTANDATEST.bat`. Det kör 40 sekunder och öppnar en textfil
- [ ] Det står `GODKÄNT`

| | Värde |
|---|---|
| Grafikkort | |
| Snitt FPS | |
| 1 % lägsta | |
| Skärmupplösning | |

**Under målet?** Ändra ett värde i taget i `config/quality_profiles.json` under `pc_60fps`, och bygg om. Mest effekt först:
1. `viewport_scale` 1.0 till 0.77
2. `ssr` till false (reflektioner på våt asfalt)
3. `volumetric_fog` till false
4. `swarm_count` 620 till 450
5. `shadow_size` 4096 till 2048

I vanligt spel sänker spelet själv 3D-upplösningen ner till 60 % om det går under 56 FPS. Prestandatestet gör det inte, så att siffran blir ärlig.

## 3. Fyra spelare vid samma dator
- [ ] Skanna QR-koden med 2–3 mobiler på samma wifi. Varje mobil får en färg
- [ ] Tryck F3 i loppet: RTT under 30 ms och inga långa hopp i jitter
- [ ] Lås en mobil i fem sekunder och lås upp: den tar tillbaka samma bil
- [ ] Kör ett helt lopp på Nightmare. Bilden hackar inte när svärmen fyller alla vyer

## 4. Online
- [ ] Mac som värd, PC ansluter på samma wifi med koden
- [ ] PC som värd, Mac ansluter. Går det inte: tillåt UDP 5077 i Windows-brandväggen
- [ ] Från ett annat hem: värden trycker OPEN TO THE INTERNET
- [ ] F3 visar RTT och tapp per dator. Under 100 ms känns bra
- [ ] Stäng spelet på en dator mitt i loppet: en bot tar över bilen

## 5. Skicka tillbaka
Klistra in tabellen, en skärmbild med F3 påslaget och vad som kändes fel.
