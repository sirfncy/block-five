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
Gång och språng kommer från Mesh2Motion (CC0) via den animerade modellen. Förenkling, riggning, attack och kryp är gjorda i projektet (`tools/rig_zombies.py`). Ytorna (tygveck, hud, hår, sår och blod) är ombakade ovanpå originaltexturerna i `tools/skin_zombies.py`.

### Material och himmel
Alla från [Poly Haven](https://polyhaven.com), CC0 1.0:
asphalt_pit_lane, concrete_floor_worn_001, red_brick_03, factory_brick, plastered_wall_05, concrete_wall_008, red_plaster_weathered, corrugated_iron_02, plywood, rusty_metal_02, green_metal_rust samt himlen festival_island_dusk.
Direktlänk per material: `https://polyhaven.com/a/<namn>`.

### Rekvisita
Skannade modeller från [Poly Haven](https://polyhaven.com), CC0 1.0. Förenklade av `tools/import_props.py`.

| I spelet | Original |
|---|---|
| `car` | [covered_car](https://polyhaven.com/a/covered_car) |
| `barrier` | [concrete_road_barrier_02](https://polyhaven.com/a/concrete_road_barrier_02) |
| `barrel_a` | [Barrel_01](https://polyhaven.com/a/Barrel_01) |
| `barrel_b` | [barrel_03](https://polyhaven.com/a/barrel_03) |
| `bin` | [metal_trash_can](https://polyhaven.com/a/metal_trash_can) |
| `trashbag` | [trashbag](https://polyhaven.com/a/trashbag) |
| `lamp_wall` | [industrial_wall_lamp](https://polyhaven.com/a/industrial_wall_lamp) |
| `hydrant` | [fire_hydrant](https://polyhaven.com/a/fire_hydrant) |
| `tyre` | [old_tyre](https://polyhaven.com/a/old_tyre) |
| `utility_box` | [utility_box_01](https://polyhaven.com/a/utility_box_01) |
| `manhole` | [water_manhole_cover](https://polyhaven.com/a/water_manhole_cover) |
| `shutter` | [rollershutter_door](https://polyhaven.com/a/rollershutter_door) |
| `shutter_clean` | [rollershutter_door](https://polyhaven.com/a/rollershutter_door) |
| `crate` | [wooden_crate_02](https://polyhaven.com/a/wooden_crate_02) |
| `cardboard` | [cardboard_box_01](https://polyhaven.com/a/cardboard_box_01) |
| `aircon` | [exterior_aircon_unit](https://polyhaven.com/a/exterior_aircon_unit) |
| `rim` | [rusted_wheel_rim_01](https://polyhaven.com/a/rusted_wheel_rim_01) |
| `fire_escape` | [modular_fire_escape](https://polyhaven.com/a/modular_fire_escape) |
| `tool_chest` | [metal_tool_chest](https://polyhaven.com/a/metal_tool_chest) |
| `shelves` | [steel_frame_shelves_03](https://polyhaven.com/a/steel_frame_shelves_03) |
| `lamp_hang` | [hanging_industrial_lamp](https://polyhaven.com/a/hanging_industrial_lamp) |
| `tube` | [mounted_fluorescent_lights](https://polyhaven.com/a/mounted_fluorescent_lights) |
| `vice` | [bench_vice_01](https://polyhaven.com/a/bench_vice_01) |
| `welder` | [portable_welding_cart](https://polyhaven.com/a/portable_welding_cart) |
| `propane` | [propane_tank](https://polyhaven.com/a/propane_tank) |
| `jerrycan` | [metal_jerrycan](https://polyhaven.com/a/metal_jerrycan) |
| `toolbox` | [metal_toolbox](https://polyhaven.com/a/metal_toolbox) |
| `spraycan` | [spray_paint_bottles](https://polyhaven.com/a/spray_paint_bottles) |
| `pipe_wrench` | [pipe_wrench](https://polyhaven.com/a/pipe_wrench) |
| `sledge` | [sledgehammer_01](https://polyhaven.com/a/sledgehammer_01) |
| `crowbar` | [crowbar_01](https://polyhaven.com/a/crowbar_01) |
| `hatchet` | [hatchet](https://polyhaven.com/a/hatchet) |
| `machete` | [machete](https://polyhaven.com/a/machete) |
| `bat` | [baseball_bat](https://polyhaven.com/a/baseball_bat) |
| `gas_mask` | [old_gas_mask](https://polyhaven.com/a/old_gas_mask) |
| `medical_box` | [medical_box](https://polyhaven.com/a/medical_box) |
| `hand_truck` | [hand_truck](https://polyhaven.com/a/hand_truck) |
| `generator` | [portable_generator](https://polyhaven.com/a/portable_generator) |
| `table` | [wooden_table_02](https://polyhaven.com/a/wooden_table_02) |
| `drill_press` | [old_drill_press](https://polyhaven.com/a/old_drill_press) |
| `crate_plastic` | [plastic_crate_02](https://polyhaven.com/a/plastic_crate_02) |

### Egna modeller och blod
Lådbilarna, föraren, gatlyktor, skyltar, staket, koner och startportalen är modellerade i projektet (`tools/build_karts.py`, `tools/build_street.py`). Allt blod, loggans skrift och slitaget på texten är gjort av `tools/make_blood.py`.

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
| `engine_v8`, `engine_twin`, `backfire_*` | egna, `tools/generate_engines.py` | projektet | egna |
| `boom_*` | egna, `tools/generate_boom.py` | projektet | egna |

### Typsnitt
Barlow Condensed Black Italic, © 2017 The Barlow Project Authors ([källa](https://github.com/jpt/barlow)), SIL Open Font License 1.1.
Smooch Regular (loggans "Zombie Run"), © 2017 The Smooch Project Authors ([källa](https://github.com/googlefonts/smooch)), SIL Open Font License 1.1.
Licenstexterna ligger i `assets/fonts/OFL.txt` och `assets/fonts/OFL-Smooch.txt` och måste följa med när spelet delas.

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
- `assets/sfx/`: beep.wav, clang.wav, click.wav, crush.wav, engine_loop.wav, engine_twin.wav, engine_v8.wav, backfire_1.wav, backfire_2.wav, boom_1.wav, boom_2.wav, glass_1.wav, glass_2.wav, go.wav, metal_1.wav, metal_2.wav, metal_3.wav, rain_loop.wav, skid_loop.wav, spray.wav, squish_1.wav, squish_2.wav, thud_1.wav, thud_2.wav, thunder_1.wav, thunder_2.wav, zombie_call_1.mp3, zombie_call_2.mp3, zombie_call_3.mp3, zombie_call_4.mp3, zombie_call_5.mp3, zombie_call_6.mp3, zombie_fast.ogg, zombie_horde.ogg, zombie_noise_1.ogg, zombie_noise_2.ogg, zombie_noise_3.ogg
- `assets/fonts/`: BarlowCondensed-BlackItalic.ttf, OFL-Smooch.txt, OFL.txt, Smooch-Regular.ttf
- `assets/karts/`: karts.glb, driver.glb, hazards.glb, mods_seat.glb, mods_rear.glb, mods_wheel.glb (`tools/build_karts.py`, `tools/build_mods.py`, `tools/build_driver.py`, `tools/build_hazards.py`)
- `assets/street/`: street.glb, house.glb, ground.png, graffiti.png (`tools/build_street.py`, `tools/build_house.py`, `tools/make_street_tex.py`)
- `assets/blood/`: blood_tile.png, brush.png, drips.png, glass.png, grunge.png, hand.png, lens.png, lens_time.png, splats.png, ui_brush.png, ui_drips.png, ui_hand.png, ui_paint.png, ui_splats.png, ui_title.png
- `assets/props/`: aircon.glb, aircon2_arm.jpg, aircon2_col.jpg, aircon2_nor.jpg, aircon_arm.jpg, aircon_col.jpg, aircon_nor.jpg, barrel_a.glb, barrel_a_arm.jpg, barrel_a_col.jpg, barrel_a_nor.jpg, barrel_b.glb, barrel_b_arm.jpg, barrel_b_col.jpg, barrel_b_nor.jpg, barrier.glb, barrier_arm.jpg, barrier_col.jpg, barrier_nor.jpg, bat.glb, bat_arm.jpg, bat_col.jpg, bat_nor.jpg, bin.glb, bin_arm.jpg, bin_col.jpg, bin_nor.jpg, car.glb, car_arm.jpg, car_col.jpg, car_nor.jpg, cardboard.glb, cardboard_arm.jpg, cardboard_col.jpg, cardboard_nor.jpg, crate.glb, crate_arm.jpg, crate_col.jpg, crate_nor.jpg, crate_plastic.glb, crate_plastic_arm.jpg, crate_plastic_col.jpg, crate_plastic_nor.jpg, crowbar.glb, crowbar_arm.jpg, crowbar_col.jpg, crowbar_nor.jpg, drill_press.glb, drill_press_arm.jpg, drill_press_col.jpg, drill_press_nor.jpg, fire_escape.glb, fire_escape2_arm.jpg, fire_escape2_col.jpg, fire_escape2_nor.jpg, fire_escape_arm.jpg, fire_escape_col.jpg, fire_escape_nor.jpg, gas_mask.glb, gas_mask_arm.jpg, gas_mask_col.jpg, gas_mask_nor.jpg, generator.glb, generator_arm.jpg, generator_col.jpg, generator_nor.jpg, hand_truck.glb, hand_truck_arm.jpg, hand_truck_col.jpg, hand_truck_nor.jpg, hatchet.glb, hatchet_arm.jpg, hatchet_col.jpg, hatchet_nor.jpg, hydrant.glb, hydrant_arm.jpg, hydrant_col.jpg, hydrant_nor.jpg, jerrycan.glb, jerrycan_arm.jpg, jerrycan_col.jpg, jerrycan_nor.jpg, lamp_hang.glb, lamp_hang_arm.jpg, lamp_hang_col.jpg, lamp_hang_nor.jpg, lamp_wall.glb, lamp_wall_arm.jpg, lamp_wall_col.jpg, lamp_wall_nor.jpg, machete.glb, machete_arm.jpg, machete_col.jpg, machete_nor.jpg, manhole.glb, manhole_arm.jpg, manhole_col.jpg, manhole_nor.jpg, medical_box.glb, medical_box_arm.jpg, medical_box_col.jpg, medical_box_nor.jpg, pipe_wrench.glb, pipe_wrench_arm.jpg, pipe_wrench_col.jpg, pipe_wrench_nor.jpg, propane.glb, propane_arm.jpg, propane_col.jpg, propane_nor.jpg, props.json, rim.glb, rim_arm.jpg, rim_col.jpg, rim_nor.jpg, shelves.glb, shelves2_arm.jpg, shelves2_col.jpg, shelves2_nor.jpg, shelves_arm.jpg, shelves_col.jpg, shelves_nor.jpg, shutter.glb, shutter_arm.jpg, shutter_clean.glb, shutter_clean_arm.jpg, shutter_clean_col.jpg, shutter_clean_nor.jpg, shutter_col.jpg, shutter_nor.jpg, sledge.glb, sledge_arm.jpg, sledge_col.jpg, sledge_nor.jpg, spraycan.glb, spraycan2_arm.jpg, spraycan2_col.jpg, spraycan2_nor.jpg, spraycan_arm.jpg, spraycan_col.jpg, spraycan_nor.jpg, table.glb, table_arm.jpg, table_col.jpg, table_nor.jpg, tool_chest.glb, tool_chest_arm.jpg, tool_chest_col.jpg, tool_chest_nor.jpg, toolbox.glb, toolbox_arm.jpg, toolbox_col.jpg, toolbox_nor.jpg, trashbag.glb, trashbag_arm.jpg, trashbag_col.jpg, trashbag_nor.jpg, tube.glb, tube_arm.jpg, tube_col.jpg, tube_nor.jpg, tyre.glb, tyre_arm.jpg, tyre_col.jpg, tyre_nor.jpg, utility_box.glb, utility_box_arm.jpg, utility_box_col.jpg, utility_box_nor.jpg, vice.glb, vice_arm.jpg, vice_col.jpg, vice_nor.jpg, welder.glb, welder_arm.jpg, welder_col.jpg, welder_nor.jpg
