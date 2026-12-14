class_name LevelDefinition
extends Resource
## Everything one level needs. The game manager builds the level from this and nothing else.
## Every field added for Levels 6-10 defaults to "off", so Levels 1-5 behave exactly as before.

## How the random layout hands out the level's air budgets (see SurvivorLayout).
enum AirOrder {
	## Smallest budget to the survivor nearest the harbor: "nearest first" is always right.
	NEAREST_FIRST,
	## Budgets land anywhere; the layout guarantees "most urgent first" works. Nearest-first may not.
	MOST_URGENT_FIRST,
}

@export_range(1, 99) var level_number: int = 1
@export var title: String = ""
@export var survivors: Array[SurvivorSpec] = []
@export_range(10.0, 900.0) var time_limit: float = 240.0
## Off by default: the clock is hidden and never ends a level; oxygen is the only pressure.
@export var time_limit_enabled: bool = false
## Survivors that may be lost while the level is still a success. Zero: everyone must be delivered.
## The HUD shows allowed_losses + 1 lives; losing the last one fails the level.
@export_range(0, 98) var allowed_losses: int = 0
@export var show_mouse_cue: bool = false
## When true, the level starts with the lighthouse only: the rescue boat stays away until the
## player first moves the mouse, then sails in after boat_delay_after_mouse seconds.
@export var boat_waits_for_mouse: bool = false
@export_range(0.0, 30.0) var boat_delay_after_mouse: float = 5.0
## Guided tour (Level 1): movement hint when the boat arrives, and E prompts for pickup and drop-off.
@export var show_tour: bool = false
## Explain the progress bar (callout under the top bar) while the boat is on its way.
@export var show_progress_callout: bool = false
## Shown once per attempt, the first time a survivor is spotted. Empty: no message.
@export_multiline var first_sighting_message: String = ""

@export_group("Presentation")
## Opening line shown under the countdown and for a few seconds after GO. Empty: plain countdown.
@export_multiline var intro_text: String = ""
## One line about this level, shown on the results screen of the level before it ("NEXT ...").
@export_multiline var teaser: String = ""
## The last level: winning it plays the dawn finale before the campaign summary.
@export var finale: bool = false

@export_group("Night")
## 0 = clear night as in Levels 1-5, 1 = pitch dark. Darkness shortens the lighthouse beam (see
## Lighthouse.night_scale) and darkens the water.
@export_range(0.0, 1.0) var darkness: float = 0.0
## Darkness at the end of the ramp; negative keeps darkness constant.
@export_range(-1.0, 1.0) var darkness_end: float = -1.0
## Seconds of play over which darkness moves from darkness to darkness_end.
@export_range(0.0, 600.0) var darkness_ramp_seconds: float = 0.0
## Seconds between distress flares of survivors the beam has not found yet. 0: no flares.
@export_range(0.0, 60.0) var flare_interval: float = 0.0
## Only survivors beyond the reach of the beam fire flares (the rest can be found with the light).
@export var flare_beyond_beam_only: bool = false

@export_group("Layout")
## Smallest distance between two random survivors (SurvivorLayout.MIN_SPACING by default).
@export_range(90.0, 300.0) var min_spacing: float = 170.0
## Survivors drift in groups of this size (a broken-up ship). 0 or 1: scattered one by one.
@export_range(0, 6) var cluster_size: int = 0
@export var air_order: AirOrder = AirOrder.NEAREST_FIRST
## Extra seconds per trip the air budgets allow for searching (dark levels).
@export_range(0.0, 20.0) var search_seconds: float = 0.0

@export_group("Oxygen")
## The oxygen profile (Phase 4). 0: the air is fitted as in Levels 1-5 (SurvivorLayout.fit_air:
## straight line × DETOUR, 40% left for the beginner). Above 0: after the attempt's rocks and
## whirlpools are placed, each budget is fitted on the real routes around them
## (SurvivorLayout.fit_air_routes) so that the beginner (starting boat, one survivor per trip, the
## level's air order, hesitating THINK_SECONDS + search_seconds before every trip) still arrives
## with this share of everyone's air: the smaller it is, the less slack a better player has. It must
## stay above the red zone (Survivor.CRITICAL_RATIO, 25%), so the beginner keeps three stars.
@export_range(0.0, 0.6) var route_air_share: float = 0.0
## Every survivor's air is cut to this share after it was fitted (1.0: as fitted). From Level 3 it is
## below 1, so a beginner reaches the last survivors in the red: the Oxygen Boost is what saves them.
@export_range(0.5, 1.0) var air_scale: float = 1.0

@export_group("Rocks")
## Rocks on the chart, every one at a random spot with a random size and picture in every attempt
## (RockLayout). The level file's scene rocks are used only by the verified fallback layout.
@export_range(0, 8) var rock_count: int = 8

@export_group("Whirlpools")
## Whirlpools in this level (none in Levels 1-2). Each attempt places them at random under the
## safety rules of WhirlpoolLayout; whirlpool_fallback is used only if no random layout fits.
@export_range(0, 6) var whirlpool_count: int = 0
## Multiplier on every whirlpool's current in this level (Whirlpool.strength).
@export_range(0.0, 2.0) var whirlpool_strength: float = 1.0
## Verified spots used if the random placement cannot satisfy every rule (balance-tested).
@export var whirlpool_fallback: PackedVector2Array = PackedVector2Array()
## The level that introduces whirlpools explains them in a banner when play starts.
@export var whirlpool_intro: bool = false

@export_group("Engine damage")
## A hard hit on a rock takes 25 % off the engine's health (less with the Boat Engine upgrade), and
## the boat gets slower with every hit, for the rest of the attempt. Off where rocks only block.
@export var engine_damage: bool = false
## The wrecked engine's speed (0 % health) as a share of the upgraded speed; in between it falls in a line.
@export_range(0.3, 1.0) var engine_damage_speed: float = 0.5

@export_group("Reward")
## Light Points multiplier for this level's stars (harder levels pay more). Replays still pay only
## for stars not earned before.
@export_range(0.5, 4.0) var reward_scale: float = 1.0


func survivor_count() -> int:
	return survivors.size()


## Every delivery the level needs for success.
func lives() -> int:
	return allowed_losses + 1


func required_deliveries() -> int:
	return survivors.size() - allowed_losses


## Darkness after `elapsed` seconds of play.
func darkness_at(elapsed: float) -> float:
	if darkness_end < 0.0 or darkness_ramp_seconds <= 0.0:
		return darkness
	return lerpf(darkness, darkness_end, clampf(elapsed / darkness_ramp_seconds, 0.0, 1.0))


## Survivors that appear only once the rest of the sea is clear (the finale's last signal).
func last_signal_count() -> int:
	var count := 0
	for spec in survivors:
		if spec.last_signal:
			count += 1
	return count
