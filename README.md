# One Last Light

A 2D rescue strategy game made with Godot 4.7.2. You steer a rescue boat while aiming a lighthouse beam with the mouse. Find the survivors in the dark, carry them to the harbor before their oxygen runs out, and spend the Light Points you earn on upgrades across a ten-level campaign that ends with a finale at dawn.

![A rescue in Level 4: one survivor aboard and the beam on the next one](docs/screenshots/gameplay.png)

**[Play in the browser on itch.io](https://sinamoghtaderfar.itch.io/one-last-light)** · made for the Game Production and Management course at the University of Bamberg, WS 2026/27

## Contents

- [Overview](#overview)
- [Features](#features)
- [The campaign](#the-campaign)
- [Controls](#controls)
- [Stars and Light Points](#stars-and-light-points)
- [The upgrade shop](#the-upgrade-shop)
- [Tutorial and readability](#tutorial-and-readability)
- [Screenshots](#screenshots)
- [Play in the browser](#play-in-the-browser)
- [Run the project locally](#run-the-project-locally)
- [Automated tests](#automated-tests)
- [Exporting](#exporting)
- [Project structure](#project-structure)
- [Credits and acknowledgments](#credits-and-acknowledgments)

## Overview

People are drowning around a lighthouse. Each survivor has their own oxygen supply, shown as an **AIR** timer once the beam has found them. You have one boat that starts with a single seat, so every level is a question of order: who can wait, who cannot, and how to route the boat between the rocks.

- **Find** survivors by sweeping the lighthouse beam with the mouse. A survivor stays visible for a few seconds after the beam moves on.
- **Rescue** them by sailing up and pressing **E**, then press **E** again in the harbor to drop everyone off. Only survivors delivered to the harbor count.
- **Win** a level by delivering enough survivors before you run out of lives. Every drowning costs a life.

There is no time limit: oxygen is the only pressure. Survivor positions are random on every attempt, and their air is fitted to each layout so that a careful route always exists.

## Features

- **Ten handcrafted levels**, from a guided first rescue to night levels with distress flares, drifting wrecks and a finale.
- **Mouse-aimed lighthouse.** The beam is your only way to see who is out there and how much air they have left.
- **Night levels** where darkness shortens the beam and survivors beyond its reach fire red flares.
- **Star ratings and Light Points** that reward careful play, not grinding: replays pay only for new stars.
- **An upgrade shop** with five cards: Boat Capacity, Boat Engine and Lighthouse Power each have two tiers, and the Oxygen Boost and Rescue Dinghy are bought once.
- **A level map** with best ratings, lives, and replay at any time.
- **A guided first level** and a short tour on the first visit to the shop.
- **Readable feedback:** messages stay on screen long enough to read, and tutorial panels, banners and labels move aside rather than covering each other.

## The campaign

The game opens on the **level map**. A level opens once the one before it has been won with at least one star. Levels 6–10 take place at night.

![The level map partway through the campaign](docs/screenshots/level-selection.png)

| Level | Title | Survivors | Lives | What is new |
| ---: | --- | ---: | ---: | --- |
| 1 | First Light | 2 | 1 | Guided first rescue |
| 2 | Two Signals | 3 | 1 | Tighter oxygen; winning it opens the shop |
| 3 | Crossing Currents | 4 | 2 | A spare life |
| 4 | Rocky Waters | 5 | 2 | The boat no longer waits for you |
| 5 | Last Light | 6 | 3 | Six survivors |
| 6 | The Darkening Sea | 6 | 3 | **Night**: the beam is shorter, and survivors beyond it fire flares. The nearest survivor is no longer always the most urgent. |
| 7 | Distress Signal | 7 | 3 | Survivors spread across the whole chart, with frequent flares |
| 8 | Race Against the Dark | 7 | 3 | The night **deepens while you play** |
| 9 | The Breaking Point | 8 | 3 | A wreck: survivors drift in groups of three far from the harbor |
| 10 | One Last Light | 7 + 1 | 3 | The darkest night and **one last signal**: when the sea seems clear, a final flare goes up. Winning plays the dawn finale. |

**Every level can be won with three stars without any upgrade.** The balance suite checks this with a bot that steers the real boat (see [Automated tests](#automated-tests)).

**Losing.** When a survivor drowns, a heart breaks. Losing the last heart ends the attempt with **GAME LOST**: one drowning in Levels 1–2, two in Levels 3–4, three from Level 5. **RETRY** starts the level again with a new random layout and keeps your points and upgrades.

After Level 10 a campaign summary shows each level's best rating, the survivors rescued, total stars (of 30), points earned and the upgrades bought. **RESTART CAMPAIGN** starts again from scratch.

## Controls

| Input | Action |
| --- | --- |
| **W A S D** or **arrow keys** | Steer the boat |
| **Mouse** | Aim the lighthouse beam |
| **E** near a survivor | Pick up the nearest survivor (if a seat is free) |
| **E** in the harbor | Drop off everyone aboard |
| **Esc** | Pause and resume; skips the shop tour while it is showing |
| **Left-click** | Menu and shop buttons, the Oxygen Boost button during a level, and, with the Rescue Dinghy, a lit survivor to send the dinghy |
| **Enter** | Continue the shop tour (NEXT / GOT IT) |

## Stars and Light Points

A won level earns up to three stars:

| Star | Earned for |
| --- | --- |
| 1 | Winning the level |
| +1 | Nobody drowned |
| +1 | Everyone you saved was picked up before their air turned red |

A survivor's AIR label turns yellow at half and red, with a pulsing ring, at a quarter of their oxygen.

Stars are paid as **Light Points**. A lost level pays nothing, and a replay pays only the difference for stars not earned before.

| Rating | Levels 1–5 | Levels 6–10 |
| --- | ---: | ---: |
| 1 star | 50 | 75 |
| 2 stars | 100 | 150 |
| 3 stars | 200 | 300 |

A perfect campaign earns **2500** Light Points. Every upgrade tier together costs **2950**, so the shop is a set of choices: not everything can be bought.

## The upgrade shop

![The shop with every kind of card state](docs/screenshots/upgrade-shop.png)

The shop opens after the first win of Level 2 (announced on the results screen as **SHOP UNLOCKED!**). From then on it can be opened from the results screen after a win and from the level map, never during a level. Upgrades are optional.

| Upgrade | Type | Effect | Price | First available |
| --- | --- | --- | ---: | --- |
| **Boat Capacity** | 2 tiers | 2 seats / 3 seats | 300 / 450 | Level 3 |
| **Boat Engine** | 2 tiers | +18% / +36% speed in total | 300 / 400 | Level 4 |
| **Oxygen Boost** | Single use | +15 seconds of air for everyone in the water, once per campaign | 400 | Level 5 |
| **Lighthouse Power** | 2 tiers | A longer, wider beam (+110 px per tier), which matters most at night | 200 / 300 | Level 6 |
| **Rescue Dinghy** | Permanent | A small dinghy that fetches a lit survivor near the harbor | 600 | Level 7 |

**Rules**

- "First available" means the card can be bought after winning the level before it. A results screen announces each newly opened card (**NEW IN THE SHOP**), and the card carries a NEW tag until its first purchase.
- After that, the next tier needs only the previous tier and enough points. There are no further level requirements and no cooldowns, so both tiers can be bought in one visit.
- No upgrade goes beyond its last tier.

**Card states.** Each card shows its tier ("LEVEL 1/2", "SINGLE USE" or "PERMANENT") with one bar per tier, the current effect and what the next tier adds.

| State | What the card shows |
| --- | --- |
| Not open yet | **LOCKED** ("Unlocks at Level N") |
| Next tier too expensive | "Need N more points" |
| Can be bought | **UPGRADE** or **BUY** with the price |
| Tiered upgrade fully bought | **MAX LEVEL** |
| Oxygen Boost bought, not yet used | **READY TO USE** |
| Oxygen Boost after use | **USED** |
| Rescue Dinghy bought | **OWNED** |

A purchase updates the balance and every card at once and is celebrated with a short stamp on the card. The next time the boat is ready, a five-second moment shows the new upgrade, for example "GREAT! YOU ADDED A SEAT".

**First visit.** A short guided tour points out your Light Points and then Boat Capacity, and explains that upgrades have levels with rising prices. NEXT and GOT IT advance it, SKIP or Esc ends it, and it runs once per campaign.

### Oxygen Boost

If you own an unused boost, the game asks before each level whether to take it along. If you do, a **+15 s** button sits at the lower left of the sea, shaking whenever someone's air turns red. One click adds 15 seconds to every survivor still in the water.

The boost is used up only by a click that actually gives air:

- While nobody is in the water, the button is greyed out and does nothing.
- Until it is used, it carries over across levels, lost levels, retries and visits to the shop or map, and it is offered again at every level start.
- It can be bought once per campaign. After use the card shows **USED**.

### Rescue Dinghy

Once bought, the dinghy waits in the harbor in every level, with a dashed ring showing its reach (480 px).

- **Sending it.** Click a survivor inside that ring whom the beam has lit, and the dinghy sails out along a route around the rocks. It brings that person home, where they count as delivered.
- **Limits.** It has one seat and makes one trip at a time, at 70 px/s (the boat starts at 100), so the boat stays the main rescuer.
- **Air.** The survivor's oxygen keeps running until the dinghy arrives.
- **Hover hints.** Hovering a survivor says whether a click would send the dinghy.

## Tutorial and readability

![Level 1's guided steering panel](docs/screenshots/tutorial.png)

- **Mission briefing.** The first time Level 1 is selected, a three-line briefing explains the goal and controls. Nothing moves until you press **Launch Rescue**.
- **Guided first level.**
  - Before the boat arrives, a hint asks you to move the mouse to aim the light, and a callout explains the progress bar.
  - A panel then shows WASD and the arrow keys until you first steer.
  - Speech-bubble prompts explain **E** for pickup and drop-off.
  - The mouse and steering hints stay at least five seconds.
- **Gentle start.** In Levels 1–3 the boat sails in only after you first move the mouse, so the beam can be tried first.
- **Warnings.** A banner warns how many drownings end the game the first time a survivor is spotted in Levels 1, 3 and 5.
- **Readable messages.**
  - Notices and banners stay 5–7 seconds, depending on their length.
  - Newer messages replace older ones instead of stacking.
- **Nothing covers anything else.** Tutorial panels, prompts, speech bubbles and the Oxygen Boost hint move to the side that keeps survivors' AIR labels, banners and HUD panels visible.
- **The HUD** uses icons:
  - one dot per seat
  - one heart per life
  - a progress bar with delivered, aboard, drowned and remaining survivors and a mark for the win requirement
  - the Light Points balance
- **Pause** (Esc) freezes oxygen, the boat, the dinghy and the beam.

## Screenshots

| | |
| --- | --- |
| ![Mission briefing before Level 1](docs/screenshots/mission-briefing.png) | ![Level 1 pickup prompt and first-sighting warning](docs/screenshots/tutorial-pickup.png) |
| Mission briefing before Level 1 | Level 1: the pickup prompt and the first-sighting warning |
| ![Level 8 at night with a flare](docs/screenshots/night-gameplay.png) | ![Level 5 complete with three stars](docs/screenshots/level-complete.png) |
| Level 8 deep in the night: a short beam and a distress flare (left) | Level complete: stars, Light Points, a new shop card and the next level |
| ![The Rescue Dinghy sailing out in Level 7](docs/screenshots/rescue-dinghy.png) | ![Dawn finale after Level 10](docs/screenshots/finale.png) |
| Level 7: the Rescue Dinghy sails out to a lit survivor; the red rings are distress flares | The dawn finale after Level 10 |

All screenshots were captured from this version of the game in a real 1280 × 720 window.

## Play in the browser

A web build is published on itch.io: **<https://sinamoghtaderfar.itch.io/one-last-light>**. The game needs a keyboard and mouse.

The itch.io build is uploaded separately from this repository, so it may not include every change described here. To play exactly this version, run the project locally or export it yourself (see below).

## Run the project locally

1. Install **Godot 4.7.2 (Standard)** from <https://godotengine.org/download/archive/>.
2. Clone this repository.
3. Open Godot, choose **Import**, and select `project.godot`.
4. Press **F5** (Run Project).

The project uses GDScript and the Compatibility renderer. Its base resolution is 1152 × 648 and it scales to any window size.

The game keeps no save files: ratings, points and upgrades last for the current session.

## Automated tests

The project has eight headless test suites in `tests/`. Run them from the project folder, with `godot` replaced by the path to your Godot 4.7.2 console executable. On Windows PowerShell, prefix a quoted path with `&`.

```sh
godot --headless --path . --editor --import
godot --headless --path . --fixed-fps 60 --script res://tests/runtime_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/tutorial_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/intro_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/hud_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/progression_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/expansion_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/shop_tour_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/balance_suite.gd
```

The first command imports the project once (needed on a fresh clone). Each suite then prints `NAME SUITE: passed/total checks passed` and exits with a non-zero code on any failure.

| Suite | Covers |
| --- | --- |
| `runtime` | Core gameplay: steering, collisions, discovery, oxygen, pickup, delivery, pause, win, loss and retry |
| `tutorial` | The mission briefing before the first launch |
| `intro` | The countdown, the boat's arrival and the hand-off to play |
| `hud` | Top bar, hearts, Level 1 guidance, messages and the overlap rules |
| `progression` | Level map, stars, Light Points, the shop and every upgrade tier |
| `expansion` | Levels 6–10: night, flares, wrecks, last signal, finale |
| `shop_tour` | Shop announcement and the first-visit tour, with real mouse clicks |
| `balance` | A bot plays every level, with and without upgrades, and must reach three stars |

`balance_suite.gd` takes about a minute and a half. Add `-- 7` to play only Level 7.

[TESTING.md](TESTING.md) records the latest results, the verification method and the known limitations.

## Exporting

Install the **Godot 4.7.2 export templates** first (Editor → Manage Export Templates). `export_presets.cfg` contains two presets:

| Preset | Output |
| --- | --- |
| **Web** | `../OneLastLight-Exports/web/index.html` (outside the repository) |
| **Windows Desktop** | `builds/OneLastLight.exe` |

Export from the editor (Project → Export) or from the command line:

```sh
godot --headless --path . --export-release "Web" ../OneLastLight-Exports/web/index.html
```

The web preset is single-threaded, so it needs no special server headers. To test it locally, serve the output folder over HTTP, for example with `python -m http.server` in that folder, then open `http://localhost:8000`. Opening `index.html` directly from disk does not work. For itch.io, zip the folder's contents with `index.html` at the top level and upload it as an HTML game.

`python tools/package_project.py` builds an editable source archive of the project.

## Project structure

```text
one-last-light/
├── project.godot            Project settings and input map
├── export_presets.cfg       Web and Windows export presets
├── scenes/                  main.tscn (the game), boat, lighthouse, harbor, rock, survivor
├── scripts/
│   ├── main.gd              HUD, menus, level map, shop, tutorials and input
│   ├── game_manager.gd      Level loading, win and loss rules, night, last signal, dinghy
│   ├── rescue_economy.gd    Stars, Light Points, upgrade tiers and purchases
│   ├── shop_catalog.gd      Every upgrade's prices, tiers, unlock level and card text
│   ├── level_definition.gd  Resource type behind the level files
│   ├── survivor_layout.gd   Random survivor placement and oxygen fitting
│   ├── route_planner.gd     Rock-free routes for the dinghy and the balance bot
│   └── ...                  Boat, lighthouse, survivors, dinghy, flares and HUD widgets
├── resources/levels/        level_1.tres … level_10.tres
├── tests/                   Eight test suites, test support and authoring tools
├── tools/                   make_levels.py (Levels 6–10), package_project.py
├── docs/screenshots/        README screenshots (ignored by Godot)
├── README.md
└── TESTING.md               Verification method, results and known limitations
```

Levels are data: each `resources/levels/level_N.tres` sets the survivors and their minimum oxygen, lives, darkness, flares, rewards and tutorial options. Shop prices, tiers and unlock levels all live in `scripts/shop_catalog.gd`.

## Credits and acknowledgments

- **Development:** Sina Moghtader Far ([sinamoghtaderfar](https://github.com/sinamoghtaderfar)), for the course *Game Production and Management*, University of Bamberg, WS 2026/27.
- **Engine:** [Godot Engine](https://godotengine.org) 4.7.2, used under the MIT license.
- **Art:** all game graphics are drawn in code with Godot's drawing functions. The project contains no third-party art or audio assets.

This repository does not include a license file. Please contact the author before reusing the code or assets.
