# Visual overhaul, Phase 1: the designer's artwork in the game

Phase 1 puts the designer's artwork into the game. It changes no gameplay rules, difficulty, timers, prices or collisions. Whirlpools (Phase 2), engine damage (Phase 3) and oxygen rebalancing (Phase 4) were not active in Phase 1. Phase 2 has since added the whirlpools (see TESTING.md).

- **Source files:** the two archives "One Last LIght.rar" and "One Last LIght_ Additional.rar", copied unchanged to `art_source/`. That folder has a `.gdignore`, so Godot neither imports it nor exports it.
- **Runtime textures:** `assets/art/`, made by `python tools/import_art.py <main folder> <additional folder>`. The script trims each image to its visible pixels plus a 2 px margin, at the source resolution. Where it splits an image or removes a background fill, it says so in its comments. It writes each crop's position on the 1920 × 1080 design canvas to `art_source/metrics.json`. `scripts/game_art.gd` uses those numbers, scaled by 0.6, to place each picture where the design has it on the 1152 × 648 screen.
- **Comparisons in this folder:**
  - `reference_vs_game_*.jpg`: each full-page design next to the game.
  - `before_after_*.jpg`: the same state on `main` (left) and on this branch (right).
  - Both were rendered by `tests/tools/capture_visuals.gd` in a real 1152 × 648 window.

## Where each image is used

| Design file | Runtime file | Used in |
| --- | --- | --- |
| Core Shell/Background.png | (solid colour, sampled) | `GameArt.BACKGROUND_COLOR`: the frame drawn behind the ocean in `main.gd` `_draw()` |
| Core Shell/Workspace.png | world/workspace.png | The ocean, `main.gd` `_draw()`, darkened at night and lightened at dawn |
| Core Shell/Pier.png | world/harbor_ring.png + world/pier_dock.png | The harbor. The dashed ring is scaled to the unchanged safe radius. The dock sits at the right screen edge and shows the live "LEVEL nn" (`harbor.gd`). |
| Lighthouse island/island.png | world/island.png | The lighthouse island, scaled to its 48 px collision circle (`lighthouse.gd`) |
| Lighthouse island/lighthouse.png | world/lighthouse_tower.png | The tower, drawn over the beam's apex, with a lamp glow when the light is on |
| LIghts/Light--01.png, Light-02.png, Light-03.png | world/beam_1..3.png | Lighthouse power tiers 0, 1 and 2. Each image is stretched to fill exactly the cone that detects survivors (`beam_length` × `beam_width`), so what you see is what is lit. |
| Boats/1-Seat-Boat.png, 2-Seat-Boat.png, 3-Seat-Boat.png | boats/boat_1..3_seats.png | The player's boat, picked by its current capacity. Passengers sit on the yellow seats. (`player_boat.gd`) |
| Boats/Little-Boat.png | boats/dinghy.png | The Rescue Dinghy (`rescue_dinghy.gd`) and its shop card |
| Rocks/Rock-01, 02, Rpck-03, 04–08 | rocks/rock_01..08.png | The rocks. Each is scaled to its body radius. Rock *n* in the scene uses image *n* mod 8, which `@export var variant` can override. The main scene has eight rocks, so each image appears once. |
| Drowning Person/Drowning-Person.png | survivors/drowning_person.png | Survivors, bobbing, with the discovery pulse and the critical ring (`survivor.gd`) |
| Drowning Person/Air-bar.png | survivors/air_bar.png | The AIR bar under each survivor. It fills by remaining air and keeps the existing warning and critical colours. |
| Header/Header.png | hud/icon_boat.png, icon_person.png, icon_lighthouse.png | The frame is drawn as a StyleBox with the sampled fill, border and radius, so it scales cleanly. The three icons painted on it were separated out and are used in the HUD seats, the progress bar and the Light Points. |
| Header/Heart.png, Empty-Heart.png | hud/heart.png, heart_empty.png | Lives: one heart per life left, an empty slot per life lost (`life_heart.gd`, `main.gd` `_draw_heart_slots`) |
| Header/Picked-up-Person.png, Availeble-Person.png | hud/person_picked_up.png, person_available.png | The HUD seats (`seat_display.gd`) and the passenger badge over the boat |
| Header/Picked-up-Bar.png | hud/progress_bar.png | The rescue bar, cut into saved, aboard and lost segments (`rescue_progress.gd`) |
| Level-Status.png | (not exported) | It is the baked text "LEVEL 01". Its position and colour were used for the live "LEVEL nn" label on the dock. |
| Botton-Template.png | ui/button.png | Its fill, border and radius were sampled into the pill button StyleBoxes (`main.gd` `_button`), so the buttons scale with their text |
| Level-page/Star.png, Empty-Star.png | ui/star.png, star_empty.png | Stars on the level cards (`hud_icons.gd` `star()`) |
| Level-Complete-Page/Big-Star.png, Big-Empty-Star.png | ui/star_big.png, star_big_empty.png | Stars on the results screen (`star_row.gd` via `hud_icons.gd`) |
| Level-page/Levels-Page.png, Level-Complete-Page/Level-Complete-page.png | (sampled) | The dark shade, panel, card and button colours, radii and borders in `GameArt`. They also set the layout: level map margins and card size, the 720 px results panel, the 149 × 32 buttons. |
| Game-Page.png, Levels-page.png, Level-Complete-page.png | (references only) | Comparison targets, see `reference_vs_game_*.jpg`. Never shown in the game. |
| Additional/Oxygen-Tank.png | ui/oxygen_tank.png | The Oxygen Boost button, its shop card and the boost question |
| Additional/HUrricane01.png, HUrricane02.png | hazards/whirlpool_01.png, whirlpool_02.png | **Used since Phase 2** by `scripts/whirlpool.gd`: HUrricane02 is the outer streaks and HUrricane01 the faster inner body (`GameArt.WHIRLPOOL_STREAKS`, `GameArt.WHIRLPOOL_BODY`, with their eye centres and radii). Mipmaps are on, because they are drawn smaller than their source. |
| Font/AribauRoundedTrial | (not included) | Its name table points to the emtype trial EULA (evaluation only). A trial font must not ship in a distributable game, so the game keeps Godot's default font. Buying the full licence would allow it to be added later. |

## Remaining differences from the design pages

- **Island, rocks and boat sizes:** they are a little smaller than in Game-Page.png, because each picture is fitted to its existing collision shape. Phase 1 must not change collisions or difficulty.
- **Header text:** the header also shows "ONE LAST LIGHT" and "LEVEL n". The HUD tests require them, and the level is not otherwise shown in the HUD.
- **Bottom bar:** the bottom hint bar (controls and notices) is not in the design. It keeps the existing notifications and tutorial hints.
- **Harbor labels:** "HARBOR", "BRING THEM HERE" and "[E] UNLOAD" stay. The tutorial and the overlap tests refer to them.
- **Search-area edge:** the water outside the reachable search area is dimmed, so the gameplay boundary stays visible.
- **Levels page:** the title, star count and SHOP button sit in one row above the cards, as before. In the design, the shop button floats above the fourth card.
- **Font:** the font is Godot's default, not the trial font (see above).
