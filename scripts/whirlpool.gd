class_name Whirlpool
extends Node2D
## A whirlpool (Levels 3-10). The water around it flows in towards its eye and turns with it.
## Inside attraction_radius it carries the player's boat towards the centre. The boat keeps its own
## steering on top of the current, so it can always sail out. A boat whose centre reaches the
## core (the dark eye) sinks.
##
## The flow is a current, a velocity added to the boat's own (see RescueBoat._physics_process).
## Its inward speed is max_pull_speed × strength × falloff(distance):
##   t = (attraction_radius - distance) / (attraction_radius - core_radius), clamped to 0..1
##   falloff = smoothstep(t) ^ pull_falloff
## It is zero at the outer edge, with a zero slope there, so the boat never jerks on entering.
## It rises smoothly to the full value at the edge of the core. A sideways swirl of swirl_ratio
## comes on top. The whole current is capped at max_drift_speed, which stays below the starting
## boat's 100 px/s, so a boat that steers straight out always gains ground.
##
## The artwork is HUrricane02.png, whose streaks reach exactly to attraction_radius and whose eye
## is exactly core_radius. HUrricane01.png turns faster on top of it. What you see is what pulls.

@export_category("Pull")
## Where the current starts, in px from the centre (before hazard_scale).
@export_range(40.0, 200.0) var attraction_radius: float = 95.0
## The eye: a boat whose centre comes this close sinks (before hazard_scale).
@export_range(6.0, 40.0) var core_radius: float = 16.0
## Inward current at the edge of the core, in px/s, before the level's strength.
@export_range(0.0, 200.0) var max_pull_speed: float = 80.0
## Exponent on the smooth falloff: above 1 the outer part pulls more weakly.
@export_range(0.5, 3.0) var pull_falloff: float = 1.0
## Sideways current as a share of the inward one (the vortex turns the boat as it drifts in).
@export_range(0.0, 1.0) var swirl_ratio: float = 0.35
## Hard cap on the whole current, in px/s. Kept below the starting boat's speed.
@export_range(0.0, 200.0) var max_drift_speed: float = 85.0
## The level's multiplier on the current (LevelDefinition.whirlpool_strength).
@export_range(0.0, 2.0) var strength: float = 1.0

@export_category("Look")
## Turns per second of the streaks, in radians. The body turns SPIN_BODY_FACTOR times faster.
@export_range(0.0, 6.0) var spin_speed: float = 0.9
## Scales both radii and the artwork together.
@export_range(0.5, 2.0) var hazard_scale: float = 1.0

const SPIN_BODY_FACTOR := 1.7
const BODY_ALPHA := 0.62
## The water turns anticlockwise on screen, the way the artwork's arms curl.
const SPIN_DIRECTION := -1.0
const RING_DASHES := 28

## Set by the game while the boat is in the pull: the outer ring brightens.
var pulling := false:
	set(value):
		if pulling != value:
			pulling = value
			queue_redraw()
var _spin := 0.0
var _time := 0.0


func outer_radius() -> float:
	return attraction_radius * hazard_scale


func eye_radius() -> float:
	return core_radius * hazard_scale


## How strongly the water pulls at this distance from the centre, from 0 (outside) to 1 (at the core).
func pull_share(distance: float) -> float:
	# Only inside the dashed ring, where the boat is already caught: outside it the water is calm,
	# so nothing drags a boat across the ring that the player did not steer there.
	var edge := catch_radius()
	if distance >= edge:
		return 0.0
	var t := clampf((edge - distance) / maxf(edge - eye_radius(), 1.0), 0.0, 1.0)
	return pow(t * t * (3.0 - 2.0 * t), pull_falloff)


## The water's velocity at a point, in px/s: inwards, plus the swirl. Zero outside the pull.
func current_at(point: Vector2) -> Vector2:
	var offset := global_position - point
	var distance := offset.length()
	var share := pull_share(distance)
	if share <= 0.0 or distance < 0.001:
		return Vector2.ZERO
	var inward := offset / distance
	# The way the artwork turns: rotating by SPIN_DIRECTION × spin moves a point along
	# SPIN_DIRECTION × (-y, x) of its offset, i.e. inward.orthogonal() × SPIN_DIRECTION.
	var swirl := inward.orthogonal() * SPIN_DIRECTION
	var flow := (inward + swirl * swirl_ratio) * max_pull_speed * strength * share
	return flow.limit_length(max_drift_speed)


func in_pull(point: Vector2) -> bool:
	return global_position.distance_to(point) < outer_radius()


## The dashed ring: a boat whose centre crosses it is caught, spun in and thrown back to the pier.
## A little inside the reach of the current, so a route planned around the pull keeps clear of it.
const CATCH_SHARE := 0.7


func catch_radius() -> float:
	return outer_radius() * CATCH_SHARE


func in_catch(point: Vector2) -> bool:
	return global_position.distance_to(point) <= catch_radius()


func in_core(point: Vector2) -> bool:
	return global_position.distance_to(point) <= eye_radius()


func _process(delta: float) -> void:
	_time += delta
	_spin = fposmod(_spin + spin_speed * delta, TAU)
	queue_redraw()


func _draw() -> void:
	# The whole picture ends at the dashed catch ring: whatever the player sees of the whirlpool
	# catches the boat, and the water outside it is calm.
	var outer := catch_radius()
	var eye := eye_radius()
	# Darker water towards the eye, so the pull area reads even where the streaks are thin.
	draw_circle(Vector2.ZERO, outer, Color(0.02, 0.07, 0.10, 0.16))
	draw_circle(Vector2.ZERO, outer * 0.66, Color(0.02, 0.07, 0.10, 0.12))
	# HUrricane02: the streaks reach the edge of the pull, the eye is the core.
	var streak_scale := outer / GameArt.WHIRLPOOL_STREAKS_REACH
	draw_set_transform(Vector2.ZERO, SPIN_DIRECTION * _spin, Vector2.ONE * streak_scale)
	draw_texture(GameArt.WHIRLPOOL_STREAKS, -GameArt.WHIRLPOOL_STREAKS_EYE)
	# HUrricane01 on top, its eye the same size, turning faster: the centre churns.
	var body_scale := eye / GameArt.WHIRLPOOL_BODY_EYE_RADIUS
	draw_set_transform(Vector2.ZERO, SPIN_DIRECTION * _spin * SPIN_BODY_FACTOR + 0.6, Vector2.ONE * body_scale)
	draw_texture(GameArt.WHIRLPOOL_BODY, -GameArt.WHIRLPOOL_BODY_EYE, Color(1, 1, 1, BODY_ALPHA))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# The core: the dark eye, with a slow warm pulse at its rim. Touching it sinks the boat.
	var pulse := 0.5 + 0.5 * sin(_time * 3.2)
	draw_circle(Vector2.ZERO, eye, Color(0.05, 0.13, 0.17, 0.85))
	draw_arc(Vector2.ZERO, eye, 0.0, TAU, 32, Color(GameArt.HEART_RED, 0.30 + 0.25 * pulse), 1.6, true)
	# The catch line: a dashed ring turning with the water, brighter while the boat is in the pull.
	var ring_alpha := 0.6 if pulling else 0.32
	var dash := TAU / RING_DASHES
	for index in range(RING_DASHES):
		var start := SPIN_DIRECTION * _spin * 0.5 + index * dash
		draw_arc(Vector2.ZERO, catch_radius(), start, start + dash * 0.5, 4, Color(GameArt.LIGHT, ring_alpha), 1.6, true)
