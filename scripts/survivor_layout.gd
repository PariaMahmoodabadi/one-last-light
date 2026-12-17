class_name SurvivorLayout
extends RefCounted
## Scatters a level's survivors at random over open water for every attempt, so a replay never
## looks the same. The level file's positions are only the fallback.
##
## Rules for a spot: at least 40 px of clear water from every rock and the island, EDGE_MARGIN from
## the chart's sides and bottom (and below the banner strip at the top), at least MIN_SPACING from
## every other survivor, between HARBOR_GAP and MAX_HARBOR_DISTANCE from the harbor, LANDMARK_GAP
## from the lighthouse, and outside the Level 1 mouse hint. Of CANDIDATES draws the most spread-out
## one is kept (largest smallest distance between two survivors), so they never bunch up.
##
## Then the air: the level's own budgets go smallest-to-nearest, and each is raised (fit_air) until
## a beginner with the starting boat, fetching one survivor per trip nearest first, still arrives
## with at least 40% of that survivor's air left, well before the red zone at a quarter. So a far
## survivor always gets enough air for the trip, and every layout is fair however it falls.
##
## Levels 6-10 pass options to generate(): a smaller spacing for more survivors, wreck groups
## (Level 9), "most urgent first" air (budgets dealt to random spots, then fitted for that order),
## a search allowance per trip in the dark, and last-signal survivors placed furthest out.
## With no options the draws and the air are exactly those of the five-level game.

const SEA := Rect2(24, 116, 1104, 452)
const CLEARANCE := 40.0
## Room to the chart's left, right and bottom edge, so the marker and its "AIR" label sit well inside.
const EDGE_MARGIN := 90.0
## Survivors keep this far from either side of the dinghy's reach ring (RescueDinghy.RANGE).
const DINGHY_RING_BAND := 40.0
## True while laying out a level the player brings the dinghy to (see generate's options).
var _dinghy_ring := false
## Longest straight line from the harbor: nobody is put so far away that the trip itself is the problem.
const MAX_HARBOR_DISTANCE := 820.0
## Nobody floats in the top strip where the warning banner and the progress callout appear.
const TOP_LIMIT := 190.0
const MIN_SPACING := 170.0
const HARBOR_GAP := 260.0
const LANDMARK_GAP := 120.0
## Valid layouts compared before the most spread-out one is chosen.
const CANDIDATES := 40
## The Level 1 hint panel above the lighthouse, with a margin.
const CUE_AREA := Rect2(390, 150, 292, 148)
## Planning model, sized for a beginner rather than a perfect player: routes bend around rocks
## (DETOUR), a person hesitates before each trip, and everyone must still have 40% of their air
## when the boat arrives, which leaves a clear margin before the red zone at a quarter.
const DETOUR := 1.4
const THINK_SECONDS := 3.5
const PICKUP_SECONDS := 1.0
const UNLOAD_SECONDS := 1.5
const MIN_AIR_SHARE := 0.4
## Seconds a rock hit costs the beginner besides the slower engine (stopping and turning away).
const DAMAGE_STOP_SECONDS := 2.0
## Real routes are a little longer under 8-way keyboard steering (as LevelPlanner.TURN_FACTOR).
const TURN := 1.06
## Wreck groups (LevelDefinition.cluster_size): group centres stay this far apart and this far from
## the harbor, and a group's survivors drift within CLUSTER_RADIUS of its centre.
const CLUSTER_GAP := 230.0
const CLUSTER_HARBOR_GAP := 380.0
const CLUSTER_RADIUS := 95.0
const CLUSTER_CENTRE_TRIES := 25

var rng := RandomNumberGenerator.new()
var _shapes: Array[CollisionShape2D] = []
## The obstacles as plain geometry, read from _shapes (clearance() runs thousands of times per
## layout): circles [centre, radius] and rectangles. Re-read whenever rocks move (RoutePlanner's
## collider generation changes), so they always match the live colliders.
var _circles: Array = []
var _rects: Array[Rect2] = []
var _seen_generation: int = -1


func _init(world: Node) -> void:
	rng.randomize()
	for node in world.find_children("*", "CollisionShape2D", true, false):
		var shape := node as CollisionShape2D
		if shape.get_parent() is CharacterBody2D or shape.get_parent() is Area2D:
			continue # The boat and trigger areas are not obstacles.
		_shapes.append(shape)


## Returns [{position, oxygen}] in survivor order, or an empty array to keep the level file's layout.
## start_delay: seconds before the boat can move (the Levels 1-3 wait). avoid_cue: Level 1.
## options (all optional; the defaults are exactly the Levels 1-5 behaviour):
##   spacing: smallest distance between two survivors (MIN_SPACING).
##   cluster: survivors drift in groups of this size (0/1: one by one).
##   urgent: budgets go anywhere and the air is fitted for "most urgent first" (fit_air_urgent).
##   search: extra seconds per trip for searching (dark levels).
##   reserve: Array[bool] per survivor, true for a last-signal survivor. They get the spots furthest
##     from the harbor and keep their own budget (their air is fitted when the signal goes up).
func generate(budgets: Array, harbor: Vector2, lighthouse: Vector2, speed: float, start_delay: float, avoid_cue: bool, options: Dictionary = {}) -> Array:
	var spacing: float = options.get("spacing", MIN_SPACING)
	var cluster: int = options.get("cluster", 0)
	_dinghy_ring = options.get("dinghy", false)
	var best: Array = []
	var best_score := -1.0
	for attempt in range(CANDIDATES):
		var spots: Array = _draw_clusters(budgets.size(), cluster, spacing, harbor, lighthouse) if cluster > 1 else _draw_scattered(budgets.size(), spacing, harbor, lighthouse, avoid_cue)
		if spots.size() != budgets.size():
			continue
		var score := spread(spots) if cluster <= 1 else _cluster_spread(spots, cluster)
		if score > best_score:
			best_score = score
			best = spots
	if best.is_empty():
		return []
	best.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(harbor) < b.distance_to(harbor))
	var reserve: Array = options.get("reserve", [])
	var main_indices: Array = []
	var reserve_indices: Array = []
	for index in range(budgets.size()):
		if index < reserve.size() and reserve[index]:
			reserve_indices.append(index)
		else:
			main_indices.append(index)
	# The last signal comes from far out: the spots furthest from the harbor.
	var reserve_spots: Array = []
	for index in reserve_indices:
		reserve_spots.append(best.pop_back())
	var main_budgets: Array = []
	for index in main_indices:
		main_budgets.append(budgets[index])
	var search: float = options.get("search", 0.0)
	var dealt: Array = []
	var air: Array = fit_air_urgent(best, main_budgets, harbor, speed, start_delay, search, dealt) if options.get("urgent", false) else fit_air(best, main_budgets, harbor, speed, start_delay, search, dealt)
	# Hand the pairs out in random survivor order, so ids say nothing about distance either.
	# "budget": the level file's budget this spot was dealt (fit_air_routes refits from it).
	var pairs: Array = []
	for index in range(best.size()):
		pairs.append({"position": best[index], "oxygen": air[index], "budget": dealt[index]})
	_shuffle(pairs)
	if reserve_indices.is_empty():
		return pairs
	var result: Array = []
	result.resize(budgets.size())
	for k in range(main_indices.size()):
		result[main_indices[k]] = pairs[k]
	for k in range(reserve_indices.size()):
		result[reserve_indices[k]] = {"position": reserve_spots[k], "oxygen": float(budgets[reserve_indices[k]]), "reserve": true}
	return result


## One survivor at a time, each at least `spacing` from the others (the Levels 1-5 method).
func _draw_scattered(count: int, spacing: float, harbor: Vector2, lighthouse: Vector2, avoid_cue: bool) -> Array:
	var spots: Array = []
	for index in range(count):
		var spot := _pick(spots, harbor, lighthouse, MAX_HARBOR_DISTANCE, avoid_cue, spacing)
		if spot == Vector2.INF:
			break
		spots.append(spot)
	return spots


## Groups of `size` around centres far from the harbor and from each other; inside a group the
## survivors keep `spacing` (still enough for their labels never to overlap).
func _draw_clusters(count: int, size: int, spacing: float, harbor: Vector2, lighthouse: Vector2) -> Array:
	var spots: Array = []
	var centres: Array = []
	var remaining := count
	while remaining > 0:
		# A centre whose group does not fit (a rock, an edge) is dropped and another one is drawn.
		var group: Array = []
		for centre_try in range(CLUSTER_CENTRE_TRIES):
			var centre := _pick(centres, harbor, lighthouse, MAX_HARBOR_DISTANCE, false, CLUSTER_GAP, CLUSTER_HARBOR_GAP)
			if centre == Vector2.INF:
				return []
			group = []
			for member in range(mini(size, remaining)):
				var spot := _pick_near(centre, spots + group, harbor, lighthouse, spacing)
				if spot == Vector2.INF:
					break
				group.append(spot)
			if group.size() == mini(size, remaining):
				centres.append(centre)
				break
		if group.size() != mini(size, remaining):
			return []
		spots.append_array(group)
		remaining -= size
	return spots


func _pick_near(centre: Vector2, taken: Array, harbor: Vector2, lighthouse: Vector2, spacing: float) -> Vector2:
	for tries in range(300):
		var point := (centre + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, CLUSTER_RADIUS)).round()
		if _valid(point, taken, harbor, lighthouse, MAX_HARBOR_DISTANCE, false, spacing, HARBOR_GAP):
			return point
	return Vector2.INF


## How far apart the groups are: the smallest distance between two group centres.
func _cluster_spread(spots: Array, size: int) -> float:
	var centres: Array = []
	for start in range(0, spots.size(), size):
		var sum := Vector2.ZERO
		var members := 0
		for index in range(start, mini(start + size, spots.size())):
			sum += spots[index]
			members += 1
		centres.append(sum / members)
	return spread(centres)


## The level's own budgets, smallest to the nearest survivor, each raised (in 5-second steps) until a
## beginner with the starting boat, one trip each, nearest first, arrives with MIN_AIR_SHARE of it
## left. Spots must be sorted by distance from the harbor. search: extra seconds per trip.
func fit_air(spots: Array, budgets: Array, harbor: Vector2, speed: float, start_delay: float, search: float = 0.0, dealt: Array = []) -> Array:
	var sorted_budgets := budgets.duplicate()
	sorted_budgets.sort()
	dealt.assign(sorted_budgets)
	var air: Array = []
	var clock := start_delay
	for index in range(spots.size()):
		var leg := (spots[index] as Vector2).distance_to(harbor) * DETOUR / speed
		clock += THINK_SECONDS + search + leg + PICKUP_SECONDS
		var needed := ceilf(clock / (1.0 - MIN_AIR_SHARE) / 5.0) * 5.0
		air.append(maxf(float(sorted_budgets[index]), needed))
		clock += leg + UNLOAD_SECONDS
	return air


## Levels 6-10 (AirOrder.MOST_URGENT_FIRST): the budgets are dealt to random spots, so a far
## survivor can have the least air and "nearest first" is no longer safe. Each is then raised (in
## 5-second steps) until the same beginner, rescuing one per trip in order of least air first,
## arrives with MIN_AIR_SHARE left. Raising keeps that order, so the AIR labels always show a
## working plan. Returns the air per spot, in the order of `spots`.
func fit_air_urgent(spots: Array, budgets: Array, harbor: Vector2, speed: float, start_delay: float, search: float = 0.0, dealt_out: Array = []) -> Array:
	var dealt := budgets.duplicate()
	_shuffle(dealt)
	dealt_out.assign(dealt)
	var order: Array = range(spots.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		if not is_equal_approx(float(dealt[a]), float(dealt[b])):
			return float(dealt[a]) < float(dealt[b])
		return (spots[a] as Vector2).distance_to(harbor) < (spots[b] as Vector2).distance_to(harbor))
	var air: Array = []
	air.resize(spots.size())
	var clock := start_delay
	var floor_air := 0.0
	for index in order:
		var leg := (spots[index] as Vector2).distance_to(harbor) * DETOUR / speed
		clock += THINK_SECONDS + search + leg + PICKUP_SECONDS
		var needed := ceilf(clock / (1.0 - MIN_AIR_SHARE) / 5.0) * 5.0
		floor_air = maxf(floor_air, maxf(float(dealt[index]), needed))
		air[index] = floor_air
		clock += leg + UNLOAD_SECONDS
	return air


## Levels with an oxygen profile (LevelDefinition.route_air_share): the air refitted on the real
## routes of this attempt. legs: seconds from the harbor to each spot along the real route (rocks
## and whirlpools included, steering's TURN factor applied). budgets: the level file's budget each
## spot was dealt; it stays the minimum. The beginner rescues one survivor per trip, in order of
## least dealt budget (urgent) or nearest first, hesitating THINK_SECONDS + search before each trip,
## and must arrive with `share` of every budget left. damage_speed < 1 (Levels 8-10): the beginner
## may hit a rock once; then every later pickup allows for the slowest leg so far sailed at that
## speed, plus DAMAGE_STOP_SECONDS for the hit itself. Budgets are rounded up to 5 s and raised so
## that, in the beginner's order, nobody has less air than the one before (the AIR labels keep
## showing a working order). Returns the air per spot, in the order of `legs`.
static func fit_air_routes(legs: Array, budgets: Array, start_delay: float, search: float, share: float, urgent: bool, damage_speed: float = 1.0) -> Array:
	var order: Array = range(legs.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		if urgent and not is_equal_approx(float(budgets[a]), float(budgets[b])):
			return float(budgets[a]) < float(budgets[b])
		return float(legs[a]) < float(legs[b]))
	var air: Array = []
	air.resize(legs.size())
	var clock := start_delay
	var floor_air := 0.0
	var slowest := 0.0
	for index in order:
		var leg: float = legs[index]
		slowest = maxf(slowest, leg)
		clock += THINK_SECONDS + search + leg + PICKUP_SECONDS
		var allowance := 0.0
		if damage_speed < 1.0:
			allowance = slowest * (1.0 / damage_speed - 1.0) + DAMAGE_STOP_SECONDS
		var needed := ceilf((clock + allowance) / (1.0 - share) / 5.0) * 5.0
		floor_air = maxf(floor_air, maxf(float(budgets[index]), needed))
		air[index] = floor_air
		clock += leg + UNLOAD_SECONDS
	return air


## Air for a last-signal survivor at the moment the signal goes up: the boat may first have to
## unload at the harbor, then sail out (both legs with the beginner's detour and hesitation).
static func fit_signal_air(budget: float, boat_position: Vector2, spot: Vector2, harbor: Vector2, speed: float, search: float = 0.0) -> float:
	var travel := (boat_position.distance_to(harbor) + harbor.distance_to(spot)) * DETOUR / speed
	var clock := THINK_SECONDS + search + travel + UNLOAD_SECONDS + PICKUP_SECONDS
	return maxf(budget, ceilf(clock / (1.0 - MIN_AIR_SHARE) / 5.0) * 5.0)


## The smallest distance between two survivors (a single survivor counts as fully spread).
static func spread(spots: Array) -> float:
	var smallest := INF
	for a in range(spots.size()):
		for b in range(a + 1, spots.size()):
			smallest = minf(smallest, (spots[a] as Vector2).distance_to(spots[b]))
	return 9999.0 if smallest == INF else smallest


func clearance(point: Vector2) -> float:
	if _seen_generation != RoutePlanner._collider_generation:
		refresh_obstacles()
	var smallest := INF
	for circle: Array in _circles:
		smallest = minf(smallest, (circle[0] as Vector2).distance_to(point) - float(circle[1]))
	for rect in _rects:
		var nearest := Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
		smallest = minf(smallest, nearest.distance_to(point))
	return smallest


## Re-reads the colliders (see _circles). Switched-off rocks are left out.
func refresh_obstacles() -> void:
	_seen_generation = RoutePlanner._collider_generation
	_circles.clear()
	_rects.clear()
	for collider in _shapes:
		if collider.disabled:
			continue # A rock switched off for this level.
		if collider.shape is CircleShape2D:
			_circles.append([collider.global_position, (collider.shape as CircleShape2D).radius])
		elif collider.shape is RectangleShape2D:
			var size := (collider.shape as RectangleShape2D).size
			_rects.append(Rect2(collider.global_position - size * 0.5, size))


func _pick(taken: Array, harbor: Vector2, lighthouse: Vector2, reach: float, avoid_cue: bool, spacing: float = MIN_SPACING, harbor_gap: float = HARBOR_GAP) -> Vector2:
	for tries in range(500):
		var point := Vector2(rng.randf_range(SEA.position.x + EDGE_MARGIN, SEA.end.x - EDGE_MARGIN), rng.randf_range(TOP_LIMIT, SEA.end.y - EDGE_MARGIN)).round()
		if _valid(point, taken, harbor, lighthouse, reach, avoid_cue, spacing, harbor_gap):
			return point
	return Vector2.INF


## Every rule a survivor's spot must satisfy (see the class comment).
func _valid(point: Vector2, taken: Array, harbor: Vector2, lighthouse: Vector2, reach: float, avoid_cue: bool, spacing: float, harbor_gap: float) -> bool:
	if point.x < SEA.position.x + EDGE_MARGIN or point.x > SEA.end.x - EDGE_MARGIN or point.y < TOP_LIMIT or point.y > SEA.end.y - EDGE_MARGIN:
		return false
	var from_harbor := point.distance_to(harbor)
	if from_harbor < harbor_gap or from_harbor > reach or point.distance_to(lighthouse) < LANDMARK_GAP:
		return false
	# With the dinghy, never on its dashed reach ring: clearly inside it (fetched) or clearly outside.
	if _dinghy_ring and absf(from_harbor - RescueDinghy.RANGE) < DINGHY_RING_BAND:
		return false
	if avoid_cue and CUE_AREA.has_point(point):
		return false
	for other: Vector2 in taken:
		if other.distance_to(point) < spacing:
			return false
	return clearance(point) >= CLEARANCE # The costliest rule last.


func _shuffle(items: Array) -> void:
	for index in range(items.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var held = items[index]
		items[index] = items[other]
		items[other] = held
