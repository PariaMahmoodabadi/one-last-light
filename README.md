<p align="center">
  <img src="docs/branding/one-last-light-logo.webp" width="300" alt="One Last Light logo: a lighthouse on a rock among breaking waves, its lamp casting a golden beam to the right">
</p>

<h1 align="center">One Last Light</h1>

<p align="center">
  A 2D lighthouse rescue game where every second of air counts.<br>
  <a href="https://sinamoghtaderfar.itch.io/one-last-light"><b>Game page on itch.io</b></a> · <a href="TESTING.md">Testing notes</a>
</p>

<p align="center">
  <img src="docs/screenshots/gameplay-level-4.jpg" width="880" alt="Level 4: the lighthouse beam picks out a survivor next to the rescue boat, with rocks, a whirlpool and the harbor pier around them">
</p>

People are drowning around your lighthouse. Sweep the beam across the dark water to find them, steer the rescue boat between rocks and whirlpools, and bring everyone home before their air runs out. Ten levels take you from a calm first rescue to a long night with currents, wrecks and a damaged engine.

Made with Godot 4.7.2 for the course *Game Production and Management* at the University of Bamberg, WS 2026/27.

> [!NOTE]
> The itch.io build is older than this repository. It has the ten-level campaign in the earlier look, without the illustrated artwork, whirlpools, engine damage or random rock layouts. To play the version described here, [run the project locally](#run-locally).

## How to play

1. **Search.** Aim the lighthouse beam with the mouse. Survivors only show up when the beam finds them, and their **AIR** timer starts showing then.
2. **Sail.** Steer the rescue boat with **WASD** or the **arrow keys**.
3. **Pick up.** Press **Shift** next to a survivor to bring them aboard, if a seat is free.
4. **Bring them home.** Press **Shift** in the harbor to drop everyone off. Only survivors delivered to the harbor count.
5. **Mind the air and the water.** Each survivor has their own oxygen. Rocks block the way, and from Level 5 whirlpools try to pull the boat under.
6. **Earn stars.** Win the level, lose nobody and reach everyone before their air turns red. Stars pay out as Light Points.
7. **Upgrade and move on.** Spend Light Points in the shop and work your way through all fifteen levels.

### Controls

| Input | Action |
| --- | --- |
| **Mouse** | Aim the lighthouse beam |
| **W A S D** / **arrow keys** | Steer the boat |
| **Shift** | Pick up the nearest survivor; drop everyone off in the harbor |
| **Esc** | Pause and resume (also skips the shop tour) |
| **Left-click** | Menus and shop, the Oxygen Boost button, and sending the Rescue Dinghy to a lit survivor |
| **Enter** | Next step of the shop tour |

## Features

### An illustrated sea

The ocean, lighthouse island, rocks, survivors, boats, harbor pier, HUD, stars and shop cards all use the project's own artwork. The boat changes with its number of seats. From Level 7 the levels are played at night, when the beam is shorter and survivors it has not found yet fire red distress flares.

### Whirlpools, from Level 5

<img src="docs/screenshots/whirlpools-level-9.jpg" width="440" align="right" alt="Level 9 at night with three whirlpools, rocks, a distress flare and two survivors in the beam">

Each whirlpool's edge is drawn as a dashed ring. The moment the boat crosses it, the whirlpool catches it, spins it in and throws it back to its starting pier, and the level goes on. Engine damage stays. Anyone aboard falls into the water and drowns, and each of them costs a life. An empty boat only loses the time.

Whirlpools are placed on the way out to the survivors (on the line from the pier, or from a nearer survivor, to a survivor), never behind them or out on empty water.

| Levels | 1–2 | 3–5 | 6–8 | 9–10 |
| --- | :---: | :---: | :---: | :---: |
| Whirlpools | 0 | 1 | 2 | 3 |

<br clear="right">

### Engine damage, from Level 11

<img src="docs/screenshots/engine-damage-level-8.jpg" width="440" align="right" alt="Level 8: smoke behind the damaged boat, ENGINE 75% in the header and the engine-damaged message in the footer">

From Level 11, ramming a rock at speed damages the engine: each hit costs 25 % of its health (shown as ENGINE % in the header) and the boat gets slower with every hit, down to half speed. A rescue does not repair it; the Boat Engine upgrade makes each hit hurt less. Light bumps don't count.

- Every hit takes 25 % off (20 % / 15 % with the Boat Engine tiers). The header shows **ENGINE %** all level long, and smoke trails behind a damaged boat.
- Speed falls with the engine: 100 % health is full speed, 0 % is half speed. Hits stack, and nothing repairs the engine during the level.
- Retrying or starting a new level starts with a sound engine.

<br clear="right">

### A new layout on every attempt

Rocks, whirlpools and survivors are placed at random every time a level starts, including retries and replays. The survivors are drawn first; then the whirlpools go on the way out to them, and the eight rocks are dealt around the survivors in turn, each within reach of one of them. So the hazards are always where the rescues happen, never all in one corner or far from everyone. Each rock gets a random shape. Before play starts, the game checks the layout:

- every survivor can be reached by a route that keeps clear of rocks and whirlpools
- the island, harbor and arrival path stay open

If no valid layout turns up within a fixed number of tries, the level uses its hand-checked layout instead.

### Oxygen and urgency

<img src="docs/screenshots/survivor-low-air.png" width="300" align="right" alt="A survivor in the beam with a red pulsing ring and a nearly empty AIR bar reading 0:21">

Every survivor has their own oxygen bar. It turns yellow at half and red, with a pulsing ring, at a quarter. Air is fitted to the routes of each layout, so a good rescue order always exists. From Level 3 the fitted air is cut (to 72–86 %, per level), so without upgrades (more seats, a faster engine or the Oxygen Boost) the last survivors are reached in the red or lost. From Level 6 the margin gets tighter with each level, and which survivor to rescue first becomes the real decision.

The **Oxygen Boost** is a pack of three charges. At the start of every level a boost button shows how many are left, with a **+** on it. Click **+** to add one charge to this level; the button then shows **+15 s**, and a click gives everyone still in the water 15 seconds more. Use them whenever you like: one per level or several in a hard level. When someone in the water is down to 30 s, and again at 15 s, the button blinks and shakes. A charge that was added but not used comes back. Survivors who receive it show an oxygen tank above them.

<br clear="right">

## The campaign

A level opens once the one before it has been won. Every level can be won with three stars using the boat you start with.

| Level | Title | Survivors | Lives | What's new |
| ---: | --- | ---: | ---: | --- |
| 1 | First Light | 2 | 1 | A guided first rescue |
| 2 | Two Signals | 3 | 1 | Tighter air |
| 3 | Crossing Currents | 4 | 2 | Shorter air; winning opens the shop |
| 4 | Rocky Waters | 5 | 2 | The boat no longer waits for you; the Oxygen Boost and Boat Capacity in the shop |
| 5 | Last Light | 6 | 3 | The first whirlpool |
| 6 | Spinning Waters | 6 | 3 | A stronger whirlpool and tight air: time for the boost |
| 7 | The Darkening Sea | 7 | 3 | Night: a shorter beam and red distress flares |
| 8 | Distress Signal | 7 | 3 | Darker, flares all over the chart, tight air |
| 9 | The Breaking Point | 8 | 3 | Two whirlpools; survivors drift in groups |
| 10 | The Long Night | 7 + ? | 3 | Two whirlpools in the dark; a last signal after the rest are home |
| 11 | Iron Reef | 8 | 3 | Rocks now damage the engine |
| 12 | Black Water | 8 | 3 | No moon, less air, and the engine still at risk |
| 13 | Race Against the Dark | 8 | 3 | The night deepens as you play |
| 14 | Storm Front | 8 | 3 | The dark comes fast; stronger whirlpools, tight air |
| 15 | One Last Light | 7 + ? | 3 | The finale: everything at once |

A drowned survivor costs one life, including passengers lost in a whirlpool. Losing the last one ends the attempt. **RETRY** starts again with a new layout and keeps your points and upgrades.

| | |
| --- | --- |
| ![The level map partway through the campaign, with star ratings on the first six levels](docs/screenshots/level-map.png) | ![Level 5 complete: three stars, +200 Light Points and a new shop card](docs/screenshots/level-complete.png) |
| The level map | Level complete |

### Stars and Light Points

| Star | Earned for |
| --- | --- |
| ★ | Winning the level |
| ★ | Nobody drowned |
| ★ | Everyone was picked up before their air turned red |

| Rating | Levels 1–5 | Levels 6–10 |
| --- | ---: | ---: |
| 1 star | 50 | 75 |
| 2 stars | 100 | 150 |
| 3 stars | 200 | 300 |

A lost level pays nothing, and a replay pays only for stars you didn't have yet. A perfect campaign earns 2500 Light Points, while every upgrade together costs 2950. You can't buy everything.

## Upgrade shop

![The shop: Boat Capacity, Boat Engine, Lighthouse Power, Oxygen Boost with its oxygen tank, and a locked Rescue Dinghy](docs/screenshots/upgrade-shop.png)

The shop opens after Level 3 is first won. You can visit it from the results screen and the level map, never during a level. Upgrades are optional.

| Upgrade | Tiers | Effect | Price (Light Points) | Available from |
| --- | --- | --- | ---: | --- |
| **Boat Capacity** | 2 | 2 seats, then 3 | 450 / 700 | Level 4 |
| **Boat Engine** | 2 | +18 %, then +36 % speed; each rock hit costs 5 % less engine per tier | 450 / 650 | Level 5 |
| **Oxygen Boost** | 3 charges | +15 s of air for everyone in the water, used whenever you like; a new pack once all are spent | 500 | Level 4 |
| **Lighthouse Power** | 2 | A longer, wider beam (+110 px per tier) | 350 / 550 | Level 7 |
| **Rescue Dinghy** | Permanent | A one-seat dinghy (70 px/s) that sets out on its own for the survivor with the least air within 480 px of the harbor (or a lit one you click) | 900 | Level 9 |

- **Oxygen Boost.** At the start of each level, click **+** on the boost button to add a charge, then **+15 s** to use it, but only when someone is actually in the water.
- **Rescue Dinghy.** Click a lit survivor inside its range to send it out. It routes around rocks and whirlpools.

The first visit to the shop starts a short guided tour.

## Run locally

1. Install **Godot 4.7.2 (Standard)** from the [Godot download archive](https://godotengine.org/download/archive/).
2. Clone the repository:

   ```sh
   git clone https://github.com/sinamoghtaderfar/one-last-light.git
   ```

3. In Godot, choose **Import** and select `project.godot`.
4. Press **F5** to run.

The game uses GDScript and the Compatibility renderer, with a 1152 × 648 base resolution that scales to any window. It keeps no save files: ratings, points and upgrades last for the current session.

### Exporting

Install the Godot 4.7.2 export templates first (Editor → Manage Export Templates). `export_presets.cfg` has two presets:

| Preset | Output |
| --- | --- |
| **Web** | `../OneLastLight-Exports/web/index.html` (outside the repository) |
| **Windows Desktop** | `builds/OneLastLight.exe` |

```sh
godot --headless --path . --export-release "Web" ../OneLastLight-Exports/web/index.html
```

The Web build is single-threaded, so it needs no special server headers. Serve the folder over HTTP (for example `python -m http.server`) instead of opening `index.html` from disk.

## Tests

The project has twelve headless test suites in `tests/`. Most of them drive the real game scene. A test bot steers the boat through every level, rams rocks on purpose and checks that each level can still be won with three stars. The last recorded run passed all 3,720 checks.

```sh
godot --headless --path . --editor --import
godot --headless --path . --fixed-fps 60 --script res://tests/runtime_suite.gd
```

Replace `runtime_suite` with any suite name below. Each suite prints `passed/total` and exits non-zero on failure.

| Suite | Covers |
| --- | --- |
| `runtime` | Steering, collisions, discovery, oxygen, pickup, delivery, pause, win and loss |
| `tutorial`, `intro` | The mission briefing, countdown and boat arrival |
| `hud` | Header, hearts, Level 1 guidance, messages and overlap rules |
| `progression` | Level map, stars, Light Points, the shop and every upgrade tier |
| `expansion` | Levels 6–15: night, flares, wrecks and the finale |
| `shop_tour` | Shop announcement and first-visit tour, with real clicks |
| `hazard` | Whirlpool pull and escape, the return to the pier, drowned passengers and lives |
| `engine_damage` | Rock hits, the 75 % slowdown, repair and resets |
| `layout` | Random rocks and whirlpools across 110 seeds per level |
| `balance`, `combined` | A bot plays every level, with and without upgrades, rock hits and the Oxygen Boost |

[TESTING.md](TESTING.md) has every command, the latest results and the known limitations.

## Project structure

```text
scenes/              main.tscn and the boat, lighthouse, harbor, rock, survivor and whirlpool scenes
scripts/             Gameplay, HUD, menus and shop (main.gd, game_manager.gd, rescue_economy.gd, ...)
  shop_catalog.gd    Every upgrade's prices, tiers and unlock level
  rock_layout.gd     Random rock placement
  layout_validator.gd  Checks each random layout
resources/levels/    level_1.tres ... level_10.tres
assets/art/          Runtime textures cut from the artwork
art_source/          The original artwork files (not imported by Godot)
tests/               Test suites, the test bot and capture tools
tools/               Art import, level generation and packaging scripts
docs/                Screenshots, branding and visual review notes
```

Levels are data. Each `level_N.tres` sets its survivors, lives, darkness, flares, whirlpools and engine damage.

## Project status

The campaign, shop, whirlpools, engine damage, random layouts and oxygen balance are merged into `main`. The game is still in development. It has no save files and no sound yet, and the itch.io build has not been updated to this version.

## Credits
- **Artwork:** the game's illustrations and the whirlpool and oxygen tank art were supplied by the project's designer. The original files are in `art_source/`.
- **Engine:** [Godot Engine](https://godotengine.org) 4.7.2, MIT license.
- **Font:** Godot's default font. The design's Aribau Rounded font is a trial version licensed for evaluation only, so it is not included.

This repository has no license file. Please contact the author before reusing the code or artwork.
