class_name WhirlpoolLayout
extends RefCounted
## Places a level's whirlpools for one attempt, at random, under rules that keep every layout fair.
## Each whirlpool's centre is:
##   - ROCK_CLEARANCE px clear of every rock and the island. A boat brushing a rock is then in the
##     weak outer pull at most, never pinned near the eye.
##   - EDGE_INSET px inside the chart's edges, so the boat always has room to sail around it. Most
##     of the vortex is on the chart; the last few pixels of streaks of one near an edge are clipped
##     at the chart's border (World/SeaClip). An inset of the full pull radius would keep all of
##     it on the chart, but then Level 10 fits all three whirlpools in only 7 of 40 layouts.
##   - HARBOR_GAP px from the harbor (and so from the boat's berth, the docking ring and the
##     arrival route). The harbor and the start are never in the pull.
##   - SPACING px from every other whirlpool. The pull areas then leave at least
##     SPACING - 2 × attraction radius (35 px) of calm water between them, and the strong inner
##     halves of two whirlpools are over 100 px apart.
##   - the attraction radius + SURVIVOR_MARGIN px from every survivor of the attempt (the survivors
##     are drawn first, as without whirlpools), so no pickup happens inside a pull.
## Planned routes (the Rescue Dinghy, the fairness check, the balance bot) keep out of a circle of
## ROUTE_SHARE × the attraction radius, plus their hull and margin (6-10 px). The boat's centre then
## stays outside the pull altogether (over 95 px from the eye), so a planned route never needs to
## fight the current, even when eight-way steering cuts a corner.
## The game manager then checks that every survivor can still be reached by a route that is not
## much longer (GameManager.whirlpool_layout_fair); otherwise it draws again, a bounded number of
## times, and finally uses the level's verified fallback spots.

const ROCK_CLEARANCE := 60.0
const EDGE_INSET := 80.0
const HARBOR_GAP := 230.0
const SPACING := 225.0
const SURVIVOR_MARGIN := 30.0
const ROUTE_SHARE := 0.85
## Random spots tried for one whirlpool before the draw gives up.
const TRIES := 400

var _layout: SurvivorLayout


func _init(survivor_layout: SurvivorLayout) -> void:
	_layout = survivor_layout


## Up to `count` centres: fewer if no spot is left for the next one. Uses the survivor layout's
## random generator, so a seeded test gets the same whirlpools and the same survivors every time.
## survivors: this attempt's survivor spots, each kept survivor_gap px from every centre.
func place(count: int, harbor: Vector2, survivors: Array = [], survivor_gap: float = 0.0) -> Array:
	var spots: Array = []
	for index in range(count):
		var spot := _pick(spots, harbor, survivors, survivor_gap)
		if spot == Vector2.INF:
			break
		spots.append(spot)
	return spots


## Every rule for one centre (see the class comment).
func valid(point: Vector2, taken: Array, harbor: Vector2, survivors: Array = [], survivor_gap: float = 0.0) -> bool:
	if not SurvivorLayout.SEA.grow(-EDGE_INSET).has_point(point):
		return false
	for person: Vector2 in survivors:
		if person.distance_to(point) < survivor_gap:
			return false
	if point.distance_to(harbor) < HARBOR_GAP:
		return false
	if _layout.clearance(point) < ROCK_CLEARANCE:
		return false
	for other: Vector2 in taken:
		if other.distance_to(point) < SPACING:
			return false
	return true


func _pick(taken: Array, harbor: Vector2, survivors: Array, survivor_gap: float) -> Vector2:
	var sea := SurvivorLayout.SEA
	for attempt in range(TRIES):
		var point := Vector2(_layout.rng.randf_range(sea.position.x, sea.end.x), _layout.rng.randf_range(sea.position.y, sea.end.y)).round()
		if valid(point, taken, harbor, survivors, survivor_gap):
			return point
	return Vector2.INF


## The circles routes keep out of (RoutePlanner adds the hull and its margin): [centre, radius].
static func route_keep_out(whirlpools: Array) -> Array:
	var circles: Array = []
	for whirlpool: Whirlpool in whirlpools:
		circles.append([whirlpool.global_position, whirlpool.outer_radius() * ROUTE_SHARE])
	return circles
