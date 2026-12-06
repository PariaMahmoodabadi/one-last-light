# Verification — One Last Light, ten-level campaign

Branch `feature/ten-level-campaign`, based on `origin/main` at `7ad8ba4`. Everything below was run on **Windows 11** with the official Godot **4.7.2 Standard** console build (`4.7.2.stable.official.ed1daf0bf`): headless for the suites, in a real window for the rendered review, and as a single-threaded **Web export** in the Claude desktop app's built-in Chromium browser. It was not run on macOS or Linux, or in Firefox or Safari. Window sizes other than 1152 × 648 (800 × 600 up to 2560 × 1080) were checked only for the UI overlap audit below.

## Reproduce

From the project directory, with `godot` replaced by your Godot 4.7.2 console executable (on Windows, prefix a quoted path with the PowerShell invocation operator `&`):

```sh
godot --headless --path . --editor --import
godot --headless --path . --quit-after 60
godot --headless --path . --fixed-fps 60 --script res://tests/runtime_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/tutorial_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/intro_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/hud_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/progression_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/expansion_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/shop_tour_suite.gd
godot --headless --path . --fixed-fps 60 --script res://tests/balance_suite.gd
```

Each suite prints `NAME SUITE: n/n checks passed` and exits non-zero on any failure. `balance_suite.gd -- 7` plays only Level 7. `tests/tools/plan_report.gd` (route lengths and suggested budgets) and `tests/tools/capture_screens.gd` (renders the expansion's key screens to PNG in a real window: `godot --path . --fixed-fps 60 --script res://tests/tools/capture_screens.gd -- <folder>`) are authoring aids, not tests.

## Readable announcements and a cleaner LEVEL COMPLETE screen

Two UI changes on `feature/shop-first-visit-tour`. Gameplay, scoring, stars, Light Points and survivor tracking are unchanged; the runtime, tutorial, intro and balance suites pass without modification.

**Announcements stay long enough to read.**

| Announcement | Before | Now |
| --- | --- | --- |
| Notice line in the bottom bar (pickups, deliveries, losses, "Aim the light…") | 2.5 s | 5–7 s by length: 4 s + 1 s per 20 characters (`reading_seconds` in `main.gd`) |
| Gold banner (first-sighting warning, Oxygen Boost, last signal) | 5 s | the same rule, about 6–6.4 s for today's texts; the 0.6 s fade-out is kept |
| New-upgrade moment at a level start (the game is paused) | 3.2 s | 5 s |
| "… UNLOCKED!" / "… READY!" stamp on a bought shop card | 1.9 s | 5 s |
| SHOP UNLOCKED! and NEW IN THE SHOP panels on the results | stay until the screen is left | unchanged |
| Title card (Levels 6–10), progress-bar callout (6.5 s), speech bubbles, heart-break, countdown, GO | — | unchanged |

Which notice wins is unchanged: a less urgent notice still cannot replace an urgent one for 2.5 s, and a newer notice replaces the old one on the single line, so they never stack. Notices still freeze while the game is paused. The longer times would have made three overlaps more likely, so each is now prevented: the banner and the Level 1–2 progress callout could both be up when a survivor was lit before the first mouse move (the banner now waits and shows again, in full, after the callout); a banner could still be fading behind the results shade (it now ends with the round, as it already did for the finale); and in Levels 6–10 a new-upgrade moment opened under the level's title card at the bottom of the chart (already so before: only about half a second of the 3.2 s moment was clear). The title card now waits hidden during the moment and holds and fades once play starts.

**LEVEL COMPLETE.** The star reasons ("Finished: +1 star · Nobody drowned: … · Everyone saved before their air turned red: …") and the survivor line ("2 of 2 survivors delivered · 0 lost") are gone from the results of every level (Levels 1–9; Level 10 ends in the finale and the campaign summary, which are unchanged). The heading, the star icons and their animation, the points earned, the balance, SHOP / LEVELS / CONTINUE, the unlock panels and the shop tour are unchanged. The points earned and the balance sit 4 px apart as a pair; everything else keeps the 14 px spacing of the screen, and the panel is back to its 660 px width (the reasons line had stretched it to about 705 px). The GAME LOST screen keeps its counts.

| Suite | Before | Now | What changed (nothing was removed except the check for the removed text) |
| --- | ---: | ---: | --- |
| hud | 111 | 231 | The first-sighting banner is still fully readable after 5 s and then goes. New: the notice line (5–7 s by length, a longer notice stays longer, colours kept, the 2.5 s priority rule unchanged, one line, frozen while paused, inside the bottom bar and clear of the hint, reset by a new round); the banner and the callout are never shown together and the banner then gets its whole time; the LEVEL COMPLETE screen of Levels 1–9 (heading, three stars, points and balance, the buttons, the unlock panel exactly when due, none of the removed text, the counts and rating still kept, an even 14 px stack with no empty line, the 4 px pair, fits on screen, no banner left behind). |
| progression | 253 | 256 | "The results screen says which star was missed and why" became: two star icons, and no star reasons or survivor count. The seat moment is still fully readable at 4 s; the engine moment holds 5 s. |
| shop tour | 63 | 65 | The stamp is still readable after 2.5 s, stays on its card and lets clicks through, and is gone after about five seconds (was two). |
| expansion | 115 | 118 | The title card waits hidden during the dinghy moment, then holds and fades. |
| runtime, tutorial, intro, balance | 76, 79, 127, 728 | same | Not modified. |

Mutation checks for this change, each a one-line break in a throwaway copy of the project, reverted afterwards (all 11 caught):

| Break | Result |
| --- | --- |
| Notice back to a flat 2.5 s | hud fails (3) |
| Urgent notices block less urgent ones for their whole time | hud fails (3) |
| Banner back to a flat 5 s | hud fails (2) |
| The callout no longer moves a banner that is already up | hud fails (4) |
| Banner left running behind the results | hud fails (2) |
| New-upgrade moment back to 3.2 s | progression fails (2) |
| Stamp back to 1.9 s | shop tour fails (2; the rest of that section then aborts) |
| The star reasons line comes back | hud fails (9) |
| The survivor line comes back | hud fails (9) |
| The survivor line emptied instead of removed (a gap is left) | hud fails (9) |
| The title card no longer waits during a new-upgrade moment | expansion fails (2) |

Rendered review (real window, 1152 × 648), before and after: the LEVEL COMPLETE screen of Levels 1–9 in a natural campaign (SHOP UNLOCKED! after Level 2, NEW IN THE SHOP, the teasers before Levels 7 and 10) and a replay of Level 3 with one survivor lost (two stars, "No new stars this time"). After only: the Level 3 banner and a pickup notice 5.5 s after they appeared (both fully shown, nothing overlapping); Level 1's warning before the first mouse move, the callout alone, then the warning again; Level 4's seat moment 4 s in; Level 7's dinghy moment (this is where the title-card overlap was found); the purchase stamp 3 s after buying. The review also caught a banner still fading behind the Level 1 results, which led to ending it with the round.

## At least 5 seconds for each Level 1 movement hint

Level 1's two movement hints, "MOVE YOUR MOUSE" (above the lighthouse) and "MOVE YOUR BOAT" (the spotlight panel over the boat), now stay at least 5 seconds from the moment each one appears, however quickly the player acts. Nothing else changed: no other notice, the E prompts or the shop tour.

| | Before | Now |
| --- | --- | --- |
| Player acts within 5 s | the hint fades out at once | the action counts at once for the game and is remembered by the hint, which stays until it has been up 5 s and then fades by itself; the action never has to be repeated |
| Player acts after 5 s | the hint fades out at once | the same |
| Player does nothing | the hint waits | the same |
| Aiming and steering | immediate | immediate: the first mouse move still starts the boat's 5 s wait at once, and the first key still steers the boat |
| Paused | — | the 5 s stop with the game (the cue is under the pausable world, and the panel counts only while the tour is live) |
| Retry | — | both hints and their 5 s start afresh |

The fade-ins, fade-outs, looks, order and the boat's arrival time are unchanged. One position changed: an early mouse move now keeps "MOVE YOUR MOUSE" on screen together with the Level 1 progress callout, and in a real window the callout covered the top 4 px of the cue. The cue now sits 8 px lower (`anchor_offset` −118 → −110), 4 px under the callout and clear of the lighthouse island's halo.

`hud` grew from 231 to 261 checks. One check in the existing Level 1 tour changed, because it pressed a key 2.6 s after the panel appeared and expected it to vanish at once. It now waits past 5 s, first checks that the panel is still there, and then expects the key to dismiss it at once. Two new sections:

- **MOVE YOUR MOUSE** (a real mouse motion pushed through the viewport, 0.4 s after the cue appears):
  - The boat's wait starts at once and the cue stays: fully shown at 4.9 s, fading from 5 s and gone by 5.7 s, with no second move.
  - The callout sits above it without touching it.
  - The lighthouse turns towards the pointer at its full 6 rad/s while the cue is up.
  - The cue's time does not run during 30 paused frames.
  - After a retry the cue starts from the beginning and waits for the mouse past 5 s, and a move then dismisses it at once.
- **MOVE YOUR BOAT** (real A, Right-arrow and Up-arrow key events):
  - The A key straight away moves the boat during real physics frames, while the panel stays and remembers it: still there at 4.85 s, gone just after 5 s without another key.
  - The panel's time does not run while paused.
  - A retry resets it. An immediate Right arrow steers and is remembered in the same way.
  - With no key for 5.5 s the panel still waits, and an Up arrow then dismisses it at once.

Mutation checks, each a one-line break in a throwaway copy of the project with the hud suite run against it (all 15 caught):

| Break | Result |
| --- | --- |
| The cue fades at once on an early mouse move (the old behaviour) | hud fails (2) |
| The cue without its minimum | hud fails (2) |
| The cue's minimum 3 s instead of 5 | hud fails (2) |
| The cue keeps running while paused | hud fails (3) |
| A retry keeps the cue's time | hud fails (3) |
| Mouse moves ignored while the cue is up (the boat would wait for the hint) | hud fails (8) |
| Aiming switched off while the cue is up | hud fails (1) |
| The panel goes at once on an early key (the old behaviour) | hud fails (5) |
| The panel forgets the early key (never goes by itself) | hud fails (3) |
| The panel's minimum 3 s instead of 5 | hud fails (2) |
| The panel's minimum counted while paused | hud fails (2) |
| A retry keeps the panel's time | hud fails (1) |
| Steering frozen while the panel is up | hud fails (1) |
| The cue back at its old spot, under the callout's edge | hud fails (1) |
| The cue pushed onto the lighthouse island | hud fails (1) |

Real window, 1152 × 648, with the game running normally:
- **MOVE YOUR MOUSE**, mouse moved 0.3 s after the cue appeared:
  - The boat's wait started at once.
  - The cue was fully shown at 2.0 s and 4.6 s next to the callout, without touching it.
  - It was half faded at 5.4 s and then gone.
- **MOVE YOUR BOAT**, A held for 0.6 s from 0.3 s after the panel appeared:
  - The boat moved 44 px while the panel stayed.
  - The panel was fully shown at 2.0 s and 4.7 s, with no E prompt yet.
  - It was fading at 5.0 s and gone 1 s later, leaving the E prompts to follow as before.

A remaining overlap (not changed, because it involves the gold banner): when the survivor is lit while the progress callout is up, which is usual, the first-sighting warning waits for the callout. It then shows about 6.5 s after the first mouse move, and the boat arrives about 8 s after it. MOVE YOUR BOAT and the warning are therefore on screen together, and the panel covers the right end of the warning's frame, though not its text. Before, this happened only when a player took a while to steer. Now that the panel stays 5 s, it happens on every such run, for about 5 s.

## Oxygen Boost: kept until it is used

I checked whether an Oxygen Boost that has been bought but never clicked survives everything except its own click. It already did, so this check changed no game code, only tests and docs. One gap was closed afterwards: the boost could be clicked, and used up, while nobody was in the water (see "Not wasted when nobody is in the water" below). How it works now:

- **The charge** is campaign state in `rescue_economy.gd`. Buying sets `owned["boost"]`, and `has_boost` is true while `boost_used` is false. Only `use_boost()` sets `boost_used`.
- **Using it.** `use_boost()` has one caller: `activate_boost()` in `game_manager.gd`. That refuses (and uses nothing) outside a running round, when the boost was not brought into the level, when there is no charge, or when nobody is alive in the water (`can_use_boost()`). Otherwise it adds 15 s once to every survivor still in the water and clears `boost_armed`. The button in `main.gd` also ignores clicks while the game is paused, during the heart-break and during a new-upgrade moment.
- **Bringing it along.** `boost_armed` only means the boost was brought into this attempt (YES to "Take the Oxygen Boost into this level?"). `load_level()` clears it, so every new level start offers the boost again (`_select_level`, `_continue_campaign`). `prepare_round()` keeps it, so RETRY keeps the YES or NO of that level.
- **Resets.** Nothing else touches the charge. `reset_campaign()` clears it at startup and on RESTART CAMPAIGN, and nothing is saved to disk.
- **The shop** keeps its price (400), unlock (Level 5) and "once per campaign" rule. A bought boost shows as Owned and is not sold again.

`progression` grew from 256 to 293 checks: five new sections, one per scenario.

| Scenario | What the new checks show |
| --- | --- |
| Not used, next level | Bought after Level 4 and brought into Level 5 without a click: still owned after the win. Offered again before Levels 6, 7 and 8 (YES shows the button, NO keeps it). Still exactly one purchase. |
| Lost or retried | Level 5 lost with the boost unclicked: still owned. RETRY brings it along again with its button. Leaving through the pause menu for the map keeps it, and Level 5 from the map offers it again. Saved with NO, lost and retried: still owned and still saved for that attempt. |
| Used once | A double click gives everyone in the water +15 s once. The boost is used up and its button gone. A further activation, a retry and the next level have nothing left, and the shop does not sell a second one. |
| Shop and map | Bought in the shop from LEVEL COMPLETE, then back to the results, the map, the shop and the map again: still the one boost, shown as Owned, no refund and no second charge. It is offered when replaying Level 3 and when playing Level 5 from the map, and works there. |
| No charge | With no boost there is no button, and a stray press changes nobody's air, even with the "brought along" flag forced on. With a boost, a click during the countdown, while paused or after the level has ended uses nothing. |

Mutation checks, each a break in a throwaway copy of the project with the progression suite run against it (all 11 caught):

| Break | Result |
| --- | --- |
| Loading a level uses up an owned boost | progression fails (27) |
| Winning a level uses up a boost that was brought along | progression fails (13) |
| Losing a level uses up the boost | progression fails (6) |
| RETRY uses up the boost | progression fails (4) |
| Leaving a level for the map uses up the boost | progression fails (9) |
| Leaving the shop uses up the boost | progression fails (7) |
| A free boost at every level start | progression fails (22) |
| A double click applies the boost twice | progression fails (8) |
| Activation works without a charge | progression fails (1) |
| A click while paused uses the boost | progression fails (2) |
| Activation outside a running level | progression fails (3) |

### Not wasted when nobody is in the water

Before this change, a click on the boost when nobody was alive in the water used it up and helped no one. That could happen when everyone left was aboard or home, or in Level 10 before the last signal goes up.

- **The rule.** `can_use_boost()` in `game_manager.gd` now also needs someone in the water (`active_count() > 0`: survivors aboard, home, lost, or a last signal that has not gone up do not count). With nobody there, `activate_boost()` does nothing and the boost stays owned, brought along and usable later, in this level or the next.
- **The button.** `boost_button.gd` greys out and fades while nobody is in the water (`set_usable`, set every frame from `main.gd`), shows a pointer instead of a hand, explains itself in its tooltip, and ignores clicks. It lights up again as soon as someone is in the water, for example when Level 10's last signal goes up.
- **Unchanged:** the effect (+15 s once for everyone in the water), the price, the unlock and the persistence.

`progression` grew from 293 to 313 checks, all with real mouse clicks pushed through the viewport onto the button:

| Scenario | What the new checks show |
| --- | --- |
| Level 5, nobody in the water | With people in the water the button is lit. With everyone delivered except one who is aboard, it stays in place but greyed out. A click, a click that got through and a direct activation all do nothing and keep the boost. After the win it is offered before Level 6, where a click gives everyone in the water +15 s and uses it up once. |
| Level 10, before the last signal | With one survivor still in the water and the last signal not yet up, the button is lit, and a click gives that survivor +15 s and the signal nothing. In a second run, with everyone else aboard or home before the signal goes up, it is greyed out and a click keeps the boost. When the signal goes up it lights again, and a click gives the last survivor +15 s (not the one aboard). |

Mutation checks (all 6 caught):

| Break | Result |
| --- | --- |
| The boost fires with nobody in the water (the old behaviour) | progression fails (7) |
| Survivors aboard count as in the water | progression fails (7) |
| A last signal not yet up counts as in the water | progression fails (3) |
| The button never greys out | progression fails (2) |
| The button does not light up again when someone is back in the water | progression fails (4) |
| Greyed out looks the same as lit | progression fails (1) |

Real window, Level 5 with the boost brought along: the button is lit while six survivors are in the water. With five delivered and the sixth aboard, it is greyed and faded in the same spot, at the lower left of the sea.

## UI overlap and visual quality audit

Branch `feature/ui-overlap-audit`, based on `origin/main` at `b86a0d4`. The whole game was played and captured in a real window by throwaway scripts: the level map, the briefing, the countdowns and title cards, the Level 1 tutorial in a fast and a slow version, the pickup and drop-off prompts, the HUD, the banners and notices, the upgrade moments, the shop and its tour, the purchase stamp, the results screens, the pause menu, a retry, the Level 10 last signal, the finale and the campaign summary. Each run printed every on-screen panel, label and bubble, and every place where two of them overlapped, and every screenshot was inspected. Gameplay, difficulty, stars, Light Points, the boost and upgrade logic, prices, unlocks, controls, every tutorial minimum, every notice and banner time, and every gameplay timer are unchanged.

| Problem | When it happened | Fix | Checked in the real window |
| --- | --- | --- | --- |
| **MOVE YOUR BOAT under the gold banner** (the reported one) | Level 1, when someone is seen about 6.5–8 s after the first mouse move. The banner is then up when the boat arrives. The panel above the boat at the harbor (x 790–1120, y 142–270) ran under the right end of the banner (x 276–876, y 122–166). The HUD layer draws over the tour layer, so the banner hid the panel's title. | Main hands the tour the rects it must keep clear every frame: the HUD panels that are up (banner, callout, title card) and the AIR readout of every survivor in view. The panel then sits under the boat, and stays there until it has gone, so it never jumps while being read. If the space under the boat is blocked too, it takes the side that hides less, and going under a HUD panel counts 1000× (it would hide the panel's title). | Yes, with the banner up at arrival, the banner coming up during the hint, and the "nowhere clear" case |
| **E prompt over a survivor's AIR readout** | When the boat is just under a survivor, the prompt above the boat covered their air timer. At the top of the chart there is no room above at all. | The prompt uses the same keep-out rule: under the boat, pushed further down past the readout. | Yes, boat under the survivor, and at the top edge with the banner up |
| **"Bye!" across the HARBOR sign** | Every drop-off: the bubble rose through the HARBOR label, and through BRING THEM HERE while the harbor called. | The bubble starts 4 px above the sign (`Harbor.sign_rect()`). | Yes |
| **"Got you!" hidden under the banner or callout** | Pickups near the top of the chart while one of those panels is up (they draw over the world). | The bubble sits under the boat with its tail pointing up (`FloatingText.tail_up`). | Yes |
| **Heart-break caption across the LIGHTHOUSE label** | Every lost life, in every level: the caption's baseline (y 420) printed through the label (baseline 412). | Caption 30 px lower, with a dark outline so it reads over the dimmed chart (`HeartBreak.caption_rect()`). Animation times unchanged. | Yes, Levels 1 and 3 |
| **Last attempt's news under the retry countdown** | After a loss, "Survivor 01 lost…" stayed on the bottom line through the retry's countdown and on the map. The notice only counts down while a round runs. | The line is emptied when an attempt starts or the level is left. | Yes |
| **Oxygen Boost hint over AIR readouts** | Levels 5–10, each time someone's air turns red. Over 300 random layouts per level, a survivor's readout sat under the hint's usual spot in 55–90% of attempts. | Main hands the hint the same keep-out rects. It sits in its usual place, lower beside the button, or above it: the first that covers nothing, else the one that covers least. Survivors still in the dark do not count, so its position never gives them away. It stays put for its 4 s. | Yes: usual place, moved lower, and above (every spot taken) |
| **Bubbles past the chart edge while popping in** | Long bubbles near the chart's left or right edge, for the 0.18 s pop-in at 1.25× size. Up to about 25 px for "Boat full!…". Found by the new tests. | The horizontal clamp uses the bubble's widest size (`FloatingText.life_rect()`). | Yes, "Boat full!" at the right edge, captured during its pop-in |

Window sizes, in a real window: 800 × 600, 1024 × 768, 1152 × 648, 1280 × 720, 1920 × 1080 and 2560 × 1080. Screens checked: the level map, the move hint with the banner, the shop tour and the campaign summary. The project's `canvas_items` / `keep` stretch scales the 1152 × 648 layout as a whole, with bars on 4:3 and 21:9. The layout is identical at every size. At 800 × 600 (an 800 × 450 picture) the smallest text is small but readable. No responsive layout was needed, so none was added.

Looked at and left as designed:
- **Dimmed by design.** MOVE YOUR BOAT covers the dimmed HARBOR label while the spotlight is on the boat. The shop tour's first tooltip covers part of the dimmed "Upgrades are optional" line. The pause menu's shade dims a banner that is still up; its time does not run while paused.
- **Bubbles under other things.** A speech bubble can pass over a world label for part of its 1.4 s. A banner that comes up within 1.4 s of a pickup near the top draws over that bubble's end.
- **Rare unavoidable cases.** Where every spot is taken, the boost hint, and in a rare Level 1 layout MOVE YOUR BOAT, still cover part of one readout, the least they can.

`hud_suite.gd` grew from 261 to 311 checks, in eight new sections. All of them step the game by hand and put survivors on fixed spots, so no random layout can make a check pass or fail.
- **MOVE YOUR BOAT and the banner.**
  - The banner is up when the hint appears: the panel goes under the boat, inside the chart, clear of the spotlight and every readout.
  - They never overlap while both are up, and the panel never jumps back.
  - The banner still gets its whole 6.4 s.
  - Pause hides the tour and brings it back in place.
  - A retry resets everything.
  - The 5 s minimum, the tour's fades and the banner's fade are unchanged.
- **Banner arriving mid-hint.** The panel sits over the boat with no banner. A banner coming up moves it under the boat once, and a key after 5 s still dismisses it.
- **Nowhere clear.** It never goes under the banner, even where that would cover fewer pixels.
- **E prompts.** They stay over the boat beside a survivor, go under the boat when just below one, are pushed past the readout at the top edge with the banner up, and stay clear of the HARBOR sign.
- **Speech bubbles.**
  - "Bye!" is clear of the HARBOR sign, both normal and calling, and inside the chart.
  - "Got you!" goes under the boat while the callout or the banner is up, and over the boat otherwise. This uses the real pickup path.
  - Bubble time and rise are unchanged.
- **Heart-break caption.** It is clear of the LIGHTHOUSE label after a real loss, and for the longest caption in all ten levels. It sits under the heart, inside the chart, and its times are unchanged.
- **Bottom line.** It is empty during the retry's countdown and after leaving the level, while new notices still show.
- **Oxygen Boost hint.** It sits in its usual place, moves when someone is in view there, stays put for 3.9 s and goes at 4 s. It moves above the button when both spots beside it are taken, takes the least-covering spot when all are taken, and ignores survivors not yet seen.

Mutation checks for this change. Each is a one-line break in a throwaway copy, run against `hud_suite.gd` and reverted afterwards. All 17 were caught. One break (HUD weight 1) first survived, because a banner pixel was counted twice. The cost was fixed to count each pixel once, and on a re-run it is caught.

| Break | Result |
| --- | --- |
| Tour panels ignore the keep-out rects | fails (10) |
| Main no longer hands the tour its keep-out rects | fails (10) |
| MOVE YOUR BOAT jumps back over the boat once the banner goes | fails (4) |
| Survivors' AIR readouts not kept clear | fails (5) |
| Survivors still in the dark kept clear too (a hint would give them away) | fails (1) |
| A prompt not moved further down past a readout | fails (1) |
| No clear spot: back to always going over the boat | fails (1) |
| No clear spot: a pixel under the banner weighs no more than a readout's | fails (1) |
| Main no longer tells the tour which rects are HUD panels | fails (1) |
| "Bye!" rises across the HARBOR sign again | fails (2) |
| "Got you!" stays behind the banner | fails (2) |
| Bubble kept inside the chart only at its normal size | fails (2) |
| Heart-break caption back across the LIGHTHOUSE label | fails (2) |
| The last attempt's news stays on the bottom line | fails (2) |
| Boost hint always in its usual place | fails (3) |
| Main no longer hands the boost hint its keep-out rects | fails (3) |
| Boost hint takes the spot that covers most when all are taken | fails (3) |

## Tiered shop redesign

Branch `feature/tiered-shop-upgrades`, based on `origin/main` at `46bf801` (includes the Oxygen Boost fixes and the UI overlap audit). The eight shop items became five cards: **Boat Capacity** (2 tiers: 300 / 450), **Boat Engine** (2 tiers: 300 / 400), **Lighthouse Power** (2 tiers: 200 / 300), the **Oxygen Boost** (single use, 400) and the **Rescue Dinghy** (permanent, 600). They open for Levels 3, 4, 6, 5 and 7, as their first items did. After that a tier needs only the tier before it and the points. The old Level 8–10 gates on Turbo, Third Seat and Lens are gone, and so are their standalone cards. The only price change is the third seat, 500 → 450, as the redesign specified. Rewards, stars, the replay rule, oxygen, survivors, lives and every level are unchanged.

**Effects.** Read from the code before the change: speed was already `1 + 0.18 × level` (Faster + Turbo = +36%, added, not compounded) and the beam `night beam + 110 px × level`, both set from the level each time. So nothing stacked when a level started, and the combined maximum is unchanged. The tests now also prove it over level starts, retries and repeated `apply_upgrades()` calls. A compounding engine (+39%) is one of the mutations below and is caught.

**Economy, from the code.** `points_for_stars` = [0, 50, 100, 200], `reward_scale` 1.0 in Levels 1–5 and 1.5 in Levels 6–10, new stars only. A perfect campaign pays 1000 + 1500 = **2500** (a full-campaign test confirms it); everything costs **2950**. Simulated on the real `RescueEconomy` (`commit_level` and `purchase`, strict priority: the next wanted tier is bought as soon as it is open and affordable):

| Campaign | Earned | Capacity first | Engine first | Lighthouse first | Mixed (boost and dinghy) |
| --- | ---: | --- | --- | --- | --- |
| Three stars everywhere | 2500 | seat 2 L3, seat 3 L5, engine L7 / L8, light L9 / L10; 550 left | seat 2 L3, engine L4 / L6, seat 3 L8, light L9 / L10 | seat 2 L3, engine 1 L4, light L6 / L7, seat 3 L8, engine 2 L10 | seat 2 L3, engine 1 L4, boost L6, dinghy L8, seat 3 L10 |
| Two stars everywhere | 1250 | seat 2 L4, seat 3 L8, engine 1 L10 | engine L4 / L8, seat 2 L10 | seat 2 L4, light L6 / L8, engine 1 L10 | seat 2 L4, engine 1 L7, boost L10 |
| One star everywhere | 625 | seat 2 L7 | engine 1 L7 | light L6 / L10 | seat 2 L7 |

("L5" = bought before Level 5.) Saving for both tiers of each upgrade at once (perfect play) gets both seats for Level 5, the engine for 8 and the lighthouse for 10. The earliest each tier can be in play (perfect, that upgrade first): capacity 3 / **5**, engine 4 / **5**, boost 5, lighthouse 6 / **6**, dinghy 7. The old gates held these at 9, 8 and 10. The balance never goes below 0 in any of the 12 campaigns. A perfect player always leaves at least 450 points' worth unbought, as before (2500 of 3000). Replays pay only new stars, so nothing can be farmed.

**Should a price change?** The earlier third seat (Level 5 instead of 9) is the redesign's intent ("no Level 9 gate"). The balance bot plays it at its earliest level: Level 5 with three seats takes 43 s instead of 89–100 s, still with three stars and at least 8 s of air at every pickup, and every level stays winnable with three stars without any upgrade. A price can only push the third seat later if the two capacity tiers cost more than 800 together (the most a player has before Level 5), i.e. 550 or more for tier 2. That is a design decision, not a fix, so no price was changed. The table above is the evidence for that decision.

**Exploits and safety.**
- Every purchase goes through `RescueEconomy.purchase()`, which refuses anything `status()` does not allow and charges only then.
- A press on the card just bought within 0.35 s is ignored as the rest of a double click. Without that, one double click would buy two tiers.
- Reopening the shop, BACK, the map, retries and restarts never refund or charge again.
- RESTART CAMPAIGN clears every tier, the used boost and the purchase list.
- Old item ids are not for sale. `RescueEconomy.restore()` turns them into tiers (there is no save file, so it is only a compatibility path).

**Real-window review** (1152 × 648; HiDPI captures at 2371 × 1334), a natural campaign from a fresh start by a throwaway script. Points were added by hand only where a state needed more than the campaign had earned. Captured (56 pictures):
- **Fresh start and Levels 1–2.** The fresh map with the closed shop and the Level 1 results (SHOP opens after Level 2).
- **The tour.** Level 2's SHOP UNLOCKED! ("Boat Capacity available — 300 LP"). Step 1 on the balance. Step 2 on Boat Capacity with the new note on levels, rising prices and MAX LEVEL. Step 3, then the first purchase: "BOAT CAPACITY LEVEL 1!" over the card's header, with "UPGRADE · 450 POINTS" and "Need 350 more points" readable below it.
- **Capacity and engine.**
  - Capacity at MAX LEVEL, with the stamp breaking as "BOAT CAPACITY / MAX LEVEL!".
  - Engine at 1/2, then 2/2 next to the capacity stamp.
  - The Level 3 seat moment, then the Level 4 third-seat moment and both engine moments.
  - The HUD with two of three seats taken.
- **Boost and lighthouse.**
  - Boost before purchase, then READY TO USE with its stamp, then the question before Level 5 and the boost button in play.
  - After using it, the shop shows USED.
  - Lighthouse Power 1/2 and 2/2 (a two-line stamp), the lighthouse moment, and Level 6 at night with the level 2 beam.
- **Dinghy.** The dinghy too expensive (350 of 600 after a natural Level 6), affordable, bought (stamp) and OWNED, with all five cards in their final states.
- **Later levels.** The Level 7, 8 and 9 results with no NEW IN THE SHOP panel, the shop after Level 7 and from the map after Level 8, and pause, GAME LOST and a retry in Level 8 with every upgrade kept.
- **End and restart.** The campaign summary ("Upgrades bought: Boat Capacity 2/2, Boat Engine 2/2, Lighthouse Power 2/2, Oxygen Boost (used), Rescue Dinghy."), RESTART CAMPAIGN (map with the closed shop), and the shop after the restart, with the tour again and every card back at 0.
- **Window sizes.** The shop with mixed states and a purchase stamp at 800 × 600, 1024 × 768, 1280 × 720, 1920 × 1080 and 2560 × 1080. The window really resized (the captures are 800 × 450, 1024 × 576, 1280 × 720 and 1920 × 1080 pictures with bars). The layout scales as a whole and stays intact; at 800 × 600 the 12 px card text is small but readable.

Looked at by eye: SHOP UNLOCKED!, tour step 2, the first purchase with too few points for tier 2, the Level 3 results, the capacity MAX LEVEL stamp, the engine MAX LEVEL stamp beside the capacity stamp, the HUD with two of three seats, OXYGEN BOOST READY!, the shop with the boost USED, the two-line lighthouse stamp, the dinghy too expensive, its UNLOCKED stamp and OWNED with all five cards final, the Level 7 results, the campaign summary, the shop after the restart, and the 800 × 600 and 2560 × 1080 sizes. The other captures were checked only by the measurement below. In the OXYGEN BOOST READY! picture the purchase ripple (unchanged from before: it grows 26 px outward from the card and fades within 1 s) was caught at 0.4 s crossing the edge of the dinghy card; it is a passing animation, not a layout overlap.

Each capture also measured every card. Nothing inside a card overlapped, spilled out or was cut off, at any size. The script's other findings were its own artefacts, as in the UI audit: speech bubbles and a Level 6–10 title card still fading under a results screen because the script finishes a level instantly, and the tour tooltip "outside" the shop panel (it belongs to the spotlight layer).

**One finding, fixed.** The first captures showed the purchase stamp centred on the card. For five seconds it hid the Current / Next lines, which are what a tier purchase changes. It now sits over the card's name and tier (which it repeats). A second tier bought on the same card replaces its stamp rather than stacking a second one, and a stamp too long for one line breaks after the name, never inside "MAX LEVEL".

**Tests.**
- `progression_suite.gd` grew from 313 to 416 checks, in seven new sections. All of them use the real shop buttons and economy:
  - **the catalog**: five upgrades, prices, tiers, unlock levels, no hidden requirements, no old card names, and engine wording matching the real bonus;
  - **Boat Capacity** read card by card from LEVEL 0/2 to MAX LEVEL: bars, instant balance, the double click, too few points, refusals past the maximum costing nothing, the purchase list, reopening the shop, three seats in Level 3 and in the HUD;
  - **Boat Engine and Lighthouse Power** tier by tier: +18% / +36% never restacked over Levels 4–7, and the beam at full and half darkness;
  - **the boost and the dinghy cards**: BUY → READY TO USE → USED, no second boost even with 5000 points; BUY → OWNED, no second dinghy;
  - **the layout**: two rows in the specified order, mixed states, inside 1152 × 648, nothing overlapping or clipped in any card, equal heights, the bottom row centred, the stamp clear of the effect lines (one- and two-line stamps);
  - **boarding with 1, 2 and 3 seats**: the HUD, the next survivor refused while full, one drop-off for all, a won level, and Level 1 replayed with three seats;
  - **the economy over whole campaigns** and **old ids / reset**.
- Existing checks were rewritten for the tiers, never removed or loosened: "Extra Seat" → Boat Capacity, OWNED → MAX LEVEL / READY TO USE / USED, the boost's "owned" after use → "used", and the upgrade moments for two tiers bought at once.
- `shop_tour_suite.gd` (65 → 66) targets Boat Capacity: it checks the tour's new note with and without enough points, the new stamp, and that the card moves on to LEVEL 1/2 and 450 points at once.
- `expansion_suite.gd` (118 → 115) buys every tier, checks that refusals past the last tier are free and that everything costs 2950, and checks that the first wins of Levels 7–9 announce nothing. Its old "Turbo, Third Seat and Lens need their first phase" check and the per-item "bought twice" checks became the tier checks: the rule they tested no longer exists. That is where the three fewer checks come from.
- `balance_suite.gd` (728 → 770) plays six new upgrade states at their earliest reachable level (below). Runtime, tutorial and intro only had old ids renamed.

Mutation checks for this change: 22 one-line breaks in a throwaway copy, all caught.

| Break | Suite | Result |
| --- | --- | --- |
| Tier 2 gated by a later level again (the old Level 8–10 gates) | progression | fails (27) |
| No MAX LEVEL: a maxed upgrade looks buyable | progression | fails (6) |
| A refused purchase still charges the next price | progression | fails (1) |
| Engine bonus restacks on every apply | progression | fails (3) |
| Engine tiers compound instead of adding (+39%) | progression | fails (2) |
| No double-click guard: one double click buys two tiers | progression | fails (6) |
| A used boost still says READY TO USE | progression | fails (3) |
| An owned dinghy is offered again | progression | fails (1) |
| Lighthouse Power first appears for Level 10 (a new card after Level 9) | expansion | fails (2) |
| Stamp back in the card's centre, over the new effect lines | progression | fails (2) |
| A second tier's stamp piles onto the first | progression | fails (2) |
| Tour no longer explains levels, rising prices and MAX LEVEL | shop tour | fails (2) |
| Tour spotlights the wrong card | shop tour | fails (5) |
| Two tiers bought at once make one upgrade moment | progression | fails (1) |
| Restart Campaign keeps the tiers | progression | fails (3) |
| Capacity tier 2 adds no seat | progression | fails (9) |
| Lighthouse tier 2 adds nothing | progression | fails (2) |
| The card keeps showing the first tier's price | progression | fails (5) |
| Old item ids are not carried over | progression | fails (4) |
| Silent price change: capacity tier 2 at 500 | progression | fails (15) |
| Bottom row no longer centred | progression | fails (1) |
| Long stamps wrap inside "MAX LEVEL" again | progression | fails (3) |

## Results (final run)

| Run | Before the campaign work | After the campaign and shop tour | Before the tiered shop | Now | Time |
| --- | ---: | ---: | ---: | ---: | ---: |
| `--editor --import`, `--quit-after 60` startup | exit 0 | exit 0 | exit 0 | exit 0, no script or resource errors or warnings | — |
| `runtime_suite.gd` | 76/76 | 76/76 | 76/76 | 76/76 | 1 s |
| `tutorial_suite.gd` | 79/79 | 79/79 | 79/79 | 79/79 | <1 s |
| `intro_suite.gd` | 127/127 | 127/127 | 127/127 | 127/127 | 1 s |
| `hud_suite.gd` | 86/86 | 111/111 | 311/311 | 311/311 | 4 s |
| `progression_suite.gd` | 150/150 | 253/253 | 313/313 | 416/416 | 16 s |
| `expansion_suite.gd` | — | 115/115 | 118/118 | 115/115 | 45 s |
| `shop_tour_suite.gd` | — | 63/63 | 65/65 | 66/66 | 1 s |
| `balance_suite.gd` | 298/298 | 728/728 | 728/728 | 770/770 | 80 s |
| **Total** | 816 | 1552 | 1817 | **1960** | |

The "before" column was measured on `origin/main` at the start of this work. (The previous TESTING.md listed older counts from an earlier branch; they no longer matched the code.) Runtime and intro needed no changes, so their behaviour for Levels 1–5 is untouched. The suites run headless. The older suites press buttons by emitting `pressed`; the shop tour suite also pushes real mouse clicks and key actions through the viewport (see below). The middle column was run after the shop tour work (the counts are the same as before it except progression (+1), expansion (+1) and the new shop tour suite). "Now" is the final run after the announcement-timing and LEVEL COMPLETE change and the 5-second movement hints and the Oxygen Boost checks described above (1677/1677 after the first, 1710/1710 after the second, in which only hud changed, and 1747/1747 after the Oxygen Boost tests and 1767/1767 after the nobody-in-the-water fix, in both of which only progression changed, and 1817/1817 after the UI overlap audit, in which only hud changed; "Before the tiered shop" is that run, and "Now" the final run after the tiered shop redesign); its middle column was re-measured on an untouched copy of the branch at the start of the first change (1552/1552).

### What changed in the existing suites (nothing was deleted or weakened)

| Suite | Change |
| --- | --- |
| tutorial | "5 levels" → "10 levels". After Level 1 the SHOP button must be shown but **disabled** ("OPENS AFTER LEVEL 2") and pressing it must open nothing — this replaces "the shop opens and the Extra Seat is LOCKED", because the shop now opens with Level 3 by design. |
| hud | Hearts per level, their placement, the progress bar and the boat-arrival timing are now checked for all ten levels (+25 checks). |
| progression | Ten levels, survivor counts and lives; reward scale, night/flares/title card only in 6–10, finale only in 10; new unlock levels; random-layout rules for all ten levels with each level's own spacing and the last signal's dormant state; the shop is closed after Level 1, opens with an announcement after Level 2, and a replay of Level 2 announces nothing; Faster Engine buyable after Level 3, Oxygen Boost locked until Level 5; ten cards in two rows of five, Level 10 locked, the map's shop closed at the start, "Stars: x / 30"; a full perfect campaign through Level 10 plays the finale, then "ALL TEN LEVELS COMPLETE", 30/30 stars and 2500 points. |
| progression, expansion (shop tour) | The first shop visit now opens with the guided tour. Progression checks the new SHOP UNLOCKED! line ("Extra Seat available — 300 LP" instead of "Extra Seat (300)"), that the first visit starts the tour (+1), and presses SKIP before BACK. Expansion checks that a first visit from the map starts the tour (+1) and goes through NEXT and GOT IT before buying there. Every earlier check is still there. |
| balance | Ten levels, upgrade states reachable under the new unlock schedule (Extra Seat from 3, engine from 4, Turbo, Third Seat, dinghy), the last signal, dinghy-assisted runs, and the priority check (below). The planner keeps its exhaustive search for up to six survivors (Levels 1–6, identical results); with seven or eight it uses a local search from "least air first" and "nearest first". |
| all (tiered shop) | Old item ids → upgrade ids and tiers (`capacity_1`/`capacity_2` → `capacity`, `speed_1`/`speed_2` → `engine`, `light_1`/`light_2` → `light`); OWNED → MAX LEVEL, READY TO USE or USED; "Extra Seat" texts → Boat Capacity; the boost's "owned" after use → "used". Expansion's "Turbo, Third Seat and Lens need their first phase" and per-item "bought twice" checks became per-tier checks (118 → 115: the rule they tested no longer exists); every other check kept its meaning. See "Tiered shop redesign" above for the new checks. |

### Expansion suite (`tests/expansion_suite.gd`, 115 checks)

| Area | What it checks |
| --- | --- |
| Levels 1–5 preserved | For each of Levels 1–5 and two layout seeds, the random positions and air budgets are **identical** to those produced by the original five-level code (golden values recorded from `origin/main` in a separate worktree). Levels 1–5 keep the full 660 px beam, no darkness and default layout rules. |
| Layouts 6–10 | 30 of 30 seeds place every survivor of Levels 6–10 without falling back to the level file; every spot keeps clearance, edge, harbor, lighthouse and per-level spacing rules; the "least air first, one per trip" beginner plan keeps 40% of everyone's air; Level 9's survivors come in groups. |
| Night | Level 6 beam 422 px, 532 px with Lighthouse Power 1/2 (reaches the far corner, which the plain night beam does not); Level 8's darkness ramps 0.15 → 0.525 at 50 s → 0.9 and stays; the water is drawn as dark as the level; a retry restores the evening light. |
| Flares | Level 7 flares every 4 s for unlit survivors and none once lit; Level 6 only beyond the beam (every 10 s); none in Levels 1–5. |
| Last signal | Dormant at the start, not pickable, uses no air, not on the bar (7 shown, 5 needed); goes up only when nobody else is in the water — also after two losses; banner; air fitted to the trip from the boat; bar grows to 8/6; losing it as the third life fails; a retry makes it dormant again; rescuing all eight wins the campaign. |
| Rescue Dinghy | Hidden and refused when not owned; docked in the harbor when owned; refuses unlit survivors and survivors beyond 480 px; a click on a lit survivor in reach sends it; one trip at a time; measured speed ≈ 70 px/s; frozen by pause; picks up (counted as aboard), delivers (one delivery); returns empty if the boat got there first; a pickup in the red costs the third star; a retry docks it again. |
| Shop progression | Every first win of Levels 2–6 announces exactly one newly opened upgrade (Level 2: "SHOP UNLOCKED!", later "NEW IN THE SHOP"); the first wins of Levels 7–9 announce nothing; winning Level 1 does not open the shop; the map's SHOP opens the shop, buying works there and BACK returns to the map; no shopping during the countdown, a level or on GAME LOST. |
| Upgrades | Every tier of every card can be bought once its card is open, at its own price; past the last tier every purchase is refused and costs nothing; everything costs 2950; effects: 3 seats, +36% speed, light level 2, dinghy, boost; Level 10 at full dark keeps a 484 px beam (264 px without light upgrades); upgrades carry over into every level and retry. |
| Rewards | Level 6 at 1 star pays 75 and unlocks the dinghy; improving to 3 stars pays only +225; a replay announces nothing; the same stars again pay nothing (no farming). |
| Presentation | Level 1 keeps its plain countdown; Level 6's title card shows during the countdown, stays briefly after GO and fades; Level 5's results tease Level 6 and continue to it (Level 5 is no longer the end); Levels 1–4 have no teaser; the dinghy gets its own upgrade moment. |
| Map and finale | The ten-card map and the summary fit inside 1152 × 648 (map panel 912 × 534 at (120, 57)); Level 10 is tagged FINALE; the finale starts after the last delivery with no leftover banner, sweeps the beam, lifts the night, brings the dawn and opens the summary after five seconds; the summary has ten star badges and "Perfect levels: 10 of 10 · A flawless campaign!"; Restart Campaign clears the dawn and the progress. |

### Balance (`tests/balance_suite.gd`, 770 checks)

A bot steers the real boat with the movement keys (eight-way, held like a keyboard) along rock-free routes, aims the beam, presses E and unloads. Every run must deliver everyone, keep at least 8 s of air at every pickup and earn three stars. Five seeded layouts with no upgrades per level, plus one layout per reachable upgrade state:

| Level | Boat | Runs | Elapsed (s) | Tightest air at a pickup (s) |
| ---: | --- | ---: | ---: | ---: |
| 1 | no upgrades | 5 | 40–53 | 101.6–104.7 |
| 2 | no upgrades | 5 | 54–60 | 18.0–21.6 |
| 3 | no upgrades | 5 | 69–84 | 15.5–21.4 |
| 3 | Capacity 1/2 | 1 | 45 | 20.9 |
| 4 | no upgrades | 5 | 73–82 | 20.3–23.0 |
| 4 | Capacity 1/2 / Engine 1/2 / both | 3 | 54–67 | 23.0–23.8 |
| 5 | no upgrades | 5 | 89–100 | 15.5–28.6 |
| 5 | Engine 1/2 / Capacity 1/2 / both | 3 | 54–86 | 27.9–28.8 |
| 5 | **new:** Capacity 2/2 / Engine 2/2 | 2 | 43–78 | 28.7–29.2 |
| 6 | no upgrades | 5 | 93–103 | 20.0–28.0 |
| 6 | Capacity 1/2 / Capacity 1/2 and Engine 1/2 | 2 | 52–63 | 27.6–28.4 |
| 6 | **new:** Capacity 2/2 / Capacity 1/2 and Engine 2/2 | 2 | 55–56 | 27.5–28.3 |
| 7 | no upgrades | 5 | 110–118 | 16.6–22.7 |
| 7 | Dinghy only / Capacity 1/2, Engine 1/2 and Dinghy | 2 | 80–114 | 22.5 |
| 7 | **new:** Capacity 2/2 and Engine 1/2 | 1 | 60 | 23.0 |
| 8 | no upgrades | 5 | 111–116 | 18.4–20.7 |
| 8 | Engine 2/2 / Capacity 1/2 and Engine 2/2 | 2 | 74–112 | 20.3–20.4 |
| 8 | **new:** Capacity 2/2 and Engine 2/2 | 1 | 79 | 20.7 |
| 9 | no upgrades | 5 | 138–158 | 22.5–25.9 |
| 9 | Capacity 2/2 / Capacity 2/2 and Engine 2/2 / Capacity 1/2 and Engine 1/2 with Dinghy | 3 | 84–97 | 22.5–24.0 |
| 10 | no upgrades | 5 | 126–142 | 19.8–22.8 |
| 10 | every boat upgrade / Capacity 1/2 and Engine 1/2 | 2 | 90–100 | 24.0 |

Numbers vary by about ±2 s between runs (frame timing of the steering bot). The bot plans for the largest share of air left, not for speed, so upgraded runs are shorter but do not show larger reserves. Every level is therefore solvable with three stars and no purchase.

**Priority decisions.** For every no-upgrade run of Levels 6–10 the suite also replays the Levels 1–5 habit, "nearest first, one per trip". It must cost a star (someone picked up in the red, or drowned) in at least 2 of the 5 layouts. Result: Level 6 2/5 (the gentle introduction to the new air order), Level 7 5/5, Level 8 5/5, Level 9 5/5, Level 10 4/5. In many layouts nearest-first would let someone drown outright (the worst pickup arrives after their air ran out), while the best order leaves about 65% in the planner's model.

### Shop tour suite (`tests/shop_tour_suite.gd`, 66 checks)

Clicks are real `InputEventMouseButton` press/release pairs pushed through the viewport at each button's centre, so the overlay has to block them the way it blocks a player; Enter and Esc are pushed as `ui_accept` / `ui_cancel` actions. The suite counts its own sections, so a script error that aborts one shows up as a failure instead of silently skipping the rest of its checks.

| Area | What it checks |
| --- | --- |
| SHOP UNLOCKED! | After the first win of Level 2: the title, "Upgrade your boat with Light Points!", "Boat Capacity available — 300 LP"; exactly three labels, at most 40 characters each; the old sentences are gone; SHOP, LEVELS and CONTINUE TO LEVEL 3 are there, SHOP focused; the panel fades in within a second; on screen with nothing overlapping. |
| Step 1 | The first visit (from the results screen) starts the tour and marks it seen; the overlay dims and blocks (`MOUSE_FILTER_STOP`); the spotlight is on the balance and hugs it (194 px wide); "These are your Light Points!" with NEXT, SKIP and "1 / 2"; the tooltip fades in, stays on screen and does not cover its target; real clicks on BUY and BACK, and their `pressed` signals, do nothing; shop buttons are out of the focus chain and NEXT has the focus. |
| Step 2 | A real click on NEXT moves the spotlight to Boat Capacity, gliding (not jumping) and settling around the card; "Upgrade Boat Capacity to rescue two people at once!" with GOT IT and "2 / 2"; the note "Upgrades have levels. Each level costs more than the last, up to MAX LEVEL."; the tooltip on screen beside the card; the card's UPGRADE still cannot be clicked through the overlay. |
| Step 3 and buying | A real click on GOT IT removes the overlay and the tooltip (faded out within 20 frames); the highlight stays on Boat Capacity; UPGRADE has the focus and BACK is reachable; a real click on UPGRADE buys level 1 (300 LP, two seats) and ends the tour; "BOAT CAPACITY LEVEL 1!" is stamped on the card (readable after 2.5 s, gone after about five, clicks pass through); the card moves on to LEVEL 1/2 and "UPGRADE · 450 POINTS" at once; reopening the shop shows no tour. |
| Skip, keys, leaving | SKIP ends the tour at once without the highlight step, the shop then works and the tour does not come back; Enter presses NEXT (never a shop button); Esc skips and stays in the shop; Esc afterwards does nothing; BACK in step 3 leaves without buying, the tour does not return, and Level 3 can be played without the upgrade. |
| Map, points, replay, restart | A first visit from the map starts the tour; with 100 points step 2's note adds "The first level costs 300 LP. Win more stars to earn the rest.", UPGRADE stays grey and BACK gets the focus; a replay of Level 2 announces nothing and shows no tour; RESTART CAMPAIGN clears `shop_tour_seen` and the next first visit shows the tour again. |

### Mutation checks

Each row is a deliberate one-line break of the game, applied by a throwaway script and reverted afterwards; at least one suite must fail.

| Break | Result |
| --- | --- |
| Shop opens after Level 1 (`SHOP_UNLOCK_LEVEL` 2) | progression fails (7). The expansion suite first **survived** this one; checks for "winning Level 1 does not open the shop" and "SHOP UNLOCKED! after Level 2" were added, and on a re-run it fails (2) too |
| Dinghy ignores its range | expansion fails (1) |
| Dinghy delivery not counted | expansion fails (2) |
| Replays pay full points again | expansion fails (2), progression fails (8) |
| Levels 6–10 rewards not scaled | expansion fails (3), progression fails (1) |
| Levels 1–5 layout spacing drifts 170 → 171 px | expansion fails (1: the golden layouts) |
| Last signal never goes up | expansion fails (10) |
| Night does not shorten the beam | expansion fails (4) |
| Urgent air not raised for the trip | expansion fails (5) |
| Shop open during the countdown | expansion fails (1) |
| Level 10 skips the finale | expansion fails (3), progression fails (1) |

Shop tour breaks, each run against `shop_tour_suite.gd` only:

| Break | Result |
| --- | --- |
| No purchase guard while a tooltip is up | fails (2; the rest of that section then aborts: 41/43) |
| Overlay never blocks the mouse (the purchase guard still refuses) | fails (1) |
| RESTART CAMPAIGN does not reset the tour | fails (2) |
| Tour never marked as seen (shown on every visit) | fails (6) |
| Shop buttons keep keyboard focus behind the tooltip | fails (1) |
| BACK not blocked while a tooltip is up | fails (2; that section then aborts: 41/43) |
| Esc does not skip | fails (1) |
| The old long SHOP UNLOCKED! sentence is back | fails (3) |
| Buying in step 3 does not end the tour | fails (1) |

## Rendered review (real window, 1152 × 648)

Captured with `tests/tools/capture_screens.gd` and inspected: the level map at the start (ten cards in two rows, SHOP "opens after Level 2") and after a campaign; the Level 2 results with **SHOP UNLOCKED!**; the shop after Level 2 (Extra Seat "NEW · Ready to buy", the rest locked with their levels, "Upgrades are optional"); Level 5's results with the Level 6 teaser; Level 6's countdown with its title card and the darker water; Level 6 in play; Level 7 with flares and the dinghy under way; Level 10's last signal (banner, bar 7/8, the flare); the dawn finale; the campaign summary. After the shop tour work the same tool also captured the Level 2 results with the new compact panel (after its fade-in), each tour step (balance spotlight, Extra Seat spotlight, the highlight-only step), the purchase stamp, and step 2 with too few points. That review moved the tooltips beside their targets (under the balance, the first version's pointer cut through the "Upgrades are optional" line; under the Extra Seat, it covered the second row of cards), lightened the dim, and turned the purchase label into a stamp on its own plate because the sparks crossed its letters. Writing the suite found one real bug: the step 2 tooltip was added while the step 1 tooltip was still fading out under the same node name, so Godot renamed the new one. The ten-level review found and led to fixes for two real problems: the last-signal banner stayed on screen over the finale, and the last flare's final frame stayed drawn after the round ended. It also led to the title card being shortened and made see-through once play starts, because it could sit over survivors near the bottom of the chart.

## Web export

`godot --headless --path . --export-release "Web" <folder>/index.html` with the project's Web preset (single-threaded) and the installed 4.7.2 templates: exit 0. Served locally and opened in the desktop app's built-in Chromium: the ten-level map, the briefing, the countdown, mouse aiming and Level 1 gameplay ran with **no console errors**. Levels 6–10 and the finale were **not** played in the browser; they use only the same drawing primitives and nodes as the rest of the game, but that is an inference, not a test.

**Shop tour in the browser.** The real project exported cleanly again after the tour work (exit 0). Reaching the shop in a browser means winning Levels 1 and 2, which the browser tool cannot play (steering needs held keys). So a throwaway copy of the project, identical except for three lines in `_ready` that mark Levels 1–2 as won with 400 points, was exported the same way and served locally. In the built-in Chromium, with real mouse clicks: the map's SHOP opened the tour; clicks on BUY and BACK behind the overlay did nothing (still 400 points, still step 1); NEXT and GOT IT worked; BUY bought the Extra Seat (100 points left, two seats on the HUD) with the celebration; BACK and reopening showed no tour; after a reload, SKIP ended the tour with nothing bought. The console showed only Godot's start-up lines, no errors. The copy was not committed. The Level 2 results panel was checked in the desktop window, not in the browser.

## Known limitations and open risks

1. **No human has played Levels 6–10 yet.** The bot knows every position in advance. In the dark levels a person must first find survivors (beam, flares, the boat's 64 px lantern). The air budgets allow 2–3 s of extra search per trip on top of the 3.5 s hesitation, but whether that is enough — especially in Level 8 as the beam shrinks and Level 10 at full dark without light upgrades — needs playtesting.
2. **Level 9 with one seat is long** (about 140–160 s for the bot). It is meant to make Boat Capacity attractive, but it may feel slow.
3. **The last signal is a surprise** (not on the bar or the map card before it goes up). Some players may feel the level "moved the goalposts"; the banner and its fitted air are meant to keep it fair.
4. **The economy allows 2500 of the 2950 points' worth of tiers**, so not everything can be owned. With the gates gone, a perfect capacity-first player has three seats for Level 5 (the old shop: Level 9) and the full engine for Level 5 (old: 8). The bot still needs every level's full rules for three stars, but whether Levels 5–8 feel too easy with an early third seat is untested with players; making tier 2 cost 550 or more would push the third seat to Level 6 (see "Should a price change?" above).
5. **The planner for seven or eight survivors is a local search**, so the balance suite proves "a good order exists", not "the best order".
6. **Unchanged from before:** no disk save (progress lives for the session), no audio, rocks do not block the beam, other window sizes were checked only for the UI overlap audit (the layout scales as a whole), and the Windows desktop export was not built in this run.
7. The level-map cards were made slightly more compact (smaller number, star row and button) to fit ten; Levels 1–5's cards therefore look a little different from the five-level version.

## Remaining human playtests

1. Levels 6–10 with a fresh campaign and no upgrades: time to find survivors in the dark, whether flares are noticed and understood, and how many stars a first attempt earns.
2. Whether the "least air first" rule of Levels 6–10 is understood without explanation (the Level 7 title card says it; nothing else does).
3. The Rescue Dinghy: is "click a lit survivor inside the orange ring" discoverable from the upgrade moment and the hover hint? Is it worth 600 points?
4. The shop announcement after Level 2, the first-visit shop tour and the NEW IN THE SHOP panels: noticed and understood without reading? Is the tour short enough, and is SKIP easy to find for players who do not want it? Do players understand the tier bars and that a card can be upgraded twice?
7. Announcement times (5–7 s, by length) come from a reading-speed estimate: do players read the notices and banners comfortably, and does the five-second new-upgrade pause feel too long when several upgrades were bought at once?
5. The Level 10 last signal and the dawn finale: does it land emotionally, and is the five-second finale the right length?
6. A Windows desktop session on a real GPU, and a full Web playthrough in Chrome, Firefox and Safari.
