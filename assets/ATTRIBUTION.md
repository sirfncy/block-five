# Krediter och licenser

Allt nedan får delas publikt, även kommersiellt. CC0 kräver ingen kreditering, men vi krediterar ändå.
Vår egen kod har ingen vald licens än. Tills en licens finns gäller vanlig upphovsrätt: du får spela och läsa koden, men inte återanvända den.

## Används i spelet

### Zombies
| Modell i spelet | Original | Källa | Licens |
|---|---|---|---|
| `man` | Realistic Zombie Man | [Mint](https://mint.gg/free-3d-models/realistic-zombie-man) | CC0 1.0 |
| `office` | Zombie Office Worker | [Mint](https://mint.gg/free-3d-models/zombie-office-worker) | CC0 1.0 |
| `shambler` | Shambling Zombie Character | [Mint](https://mint.gg/free-3d-models/shambling-zombie-character) | CC0 1.0 |
| `woman` | Zombie Woman Character | [Mint](https://mint.gg/free-3d-models/zombie-woman-character) | CC0 1.0 |

Modellerna är gjorda med Mints AI-verktyg. Nämn det om en butik frågar efter AI-innehåll (itch.io gör det).
Gång och språng kommer från Mesh2Motion (CC0) via den animerade modellen. Förenkling, riggning, attack och kryp är gjorda i projektet (`tools/rig_zombies.py`).

### Material och himmel
Alla från [Poly Haven](https://polyhaven.com), CC0 1.0:
asphalt_pit_lane, concrete_floor_worn_001, red_brick_03, factory_brick, plastered_wall_05, concrete_wall_008, red_plaster_weathered, corrugated_iron_02, plywood, rusty_metal_02, green_metal_rust samt himlen festival_island_dusk.
Direktlänk per material: `https://polyhaven.com/a/<namn>`.

### Musik
| Fil | Original | Upphov | Licens |
|---|---|---|---|
| `race_165.ogg`, `race_final_180.ogg` | [Darkness Road Remake / Climax Remake](https://opengameart.org/content/darkness-road) | MintoDog | CC0 |
| `menu_100.ogg` | [Strange Factory](https://opengameart.org/content/strange-factory) | MintoDog | CC0 |

### Ljudeffekter
| Filer | Källa | Upphov | Licens |
|---|---|---|---|
| `zombie_call_1–6.mp3` | [Zomby sfx pack](https://opengameart.org/content/zomby-sfx-pack) | saturn91 | CC0 |
| `zombie_fast.ogg`, `zombie_noise_1–3.ogg` | [Zombie noises and moans](https://opengameart.org/content/zombie-noises-and-moans) | ianzazz | CC0 |
| `zombie_horde.ogg` | [Zombie moans](https://opengameart.org/content/zombie-moans) | Darsycho | CC0 |
| `engine_loop.wav` | [Racing car engine sound loops](https://opengameart.org/content/racing-car-engine-sound-loops) | se källsidan | CC0 |
| `metal_1–3.wav`, `clang.wav`, `thud_1–2.wav` | [Metal impact sounds](https://opengameart.org/content/metal-impact-sounds) | se källsidan | CC0 |
| `glass_*`, `crush`, `squish_*`, `spray`, `beep`, `go`, `click` | egna, `tools/generate_sfx.py` | projektet | egna |

### Typsnitt
Barlow Condensed Black Italic, © 2017 The Barlow Project Authors ([källa](https://github.com/jpt/barlow)), SIL Open Font License 1.1.
Licenstexten ligger i `assets/fonts/OFL.txt` och måste följa med när spelet delas.

### Motor
[Godot Engine](https://godotengine.org/license) (MIT) med Jolt Physics (MIT).

## Nedladdat och testat, men inte med i spelet
- Mint: Crawling Zombie (CC0). Krypet görs med animation istället.
- Quaternius via Poly Pizza (CC0): Zombie (två varianter), Skeleton, Ghost, Alien (två varianter), Ghost Skull. För tecknade för den realistiska stilen.
- Poly Haven (CC0): asphalt_track, worn_asphalt samt himlarna cobblestone_street_night, modern_buildings_night, dresden_station_night, blaubeuren_night.
- Typsnitten Bebas Neue och Sofia Sans (OFL).

Ingen 3D-zombie krävde manuell nedladdning.

## Egna foton i `refs/`
Fotona blir offentliga när repot publiceras. Kontrollera att inga ansikten, registreringsskyltar eller namnskyltar syns.

## Fillista
Används av `tools/check_assets.sh`, som säger till om en fil saknar rad här.
- `assets/zombies/original/`: man_rigged_mint.glb, office_mint.glb, shambler_mint.glb, woman_mint.glb
- `assets/zombies/source/`: man.glb, office.glb, shambler.glb, woman.glb
- `assets/materials/`: asphalt_pit_lane_arm.jpg, asphalt_pit_lane_col.jpg, asphalt_pit_lane_nor.jpg, concrete_floor_worn_001_arm.jpg, concrete_floor_worn_001_col.jpg, concrete_floor_worn_001_nor.jpg, concrete_wall_008_arm.jpg, concrete_wall_008_col.jpg, concrete_wall_008_nor.jpg, corrugated_iron_02_arm.jpg, corrugated_iron_02_col.jpg, corrugated_iron_02_nor.jpg, factory_brick_arm.jpg, factory_brick_col.jpg, factory_brick_nor.jpg, green_metal_rust_arm.jpg, green_metal_rust_col.jpg, green_metal_rust_nor.jpg, plastered_wall_05_arm.jpg, plastered_wall_05_col.jpg, plastered_wall_05_nor.jpg, plywood_arm.jpg, plywood_col.jpg, plywood_nor.jpg, red_brick_03_arm.jpg, red_brick_03_col.jpg, red_brick_03_nor.jpg, red_plaster_weathered_arm.jpg, red_plaster_weathered_col.jpg, red_plaster_weathered_nor.jpg, rusty_metal_02_arm.jpg, rusty_metal_02_col.jpg, rusty_metal_02_nor.jpg
- `assets/sky/`: festival_island_dusk_2k.hdr
- `assets/music/`: menu_100.ogg, race_165.ogg, race_final_180.ogg
- `assets/sfx/`: beep.wav, clang.wav, click.wav, crush.wav, engine_loop.wav, glass_1.wav, glass_2.wav, go.wav, metal_1.wav, metal_2.wav, metal_3.wav, spray.wav, squish_1.wav, squish_2.wav, thud_1.wav, thud_2.wav, zombie_call_1.mp3, zombie_call_2.mp3, zombie_call_3.mp3, zombie_call_4.mp3, zombie_call_5.mp3, zombie_call_6.mp3, zombie_fast.ogg, zombie_horde.ogg, zombie_noise_1.ogg, zombie_noise_2.ogg, zombie_noise_3.ogg
- `assets/fonts/`: BarlowCondensed-BlackItalic.ttf, OFL.txt
