class_name RockLayout
extends RefCounted
## Scatters a level's rocks at random for every attempt (Phase 3/4: the whole sea is procedural).
## The rocks are the scene's own NavigationRock nodes, moved and resized: their collision circles
## move with them, so what the boat hits is exactly what is drawn, and nothing stale is left behind.
## Each rock gets a random radius in RADIUS_RANGE and one of the eight rock illustrations (a random
## deal, so a layout repeats a picture only when it has more than eight rocks).
##
## Rules for a rock (r = its radius; HULL = the boat's hull radius 12):
##   - its painted art lies inside the chart, and its centre is at least r + PASSAGE from every
##     edge: the boat can always sail between a rock and the chart's edge;
##   - centres at least r1 + r2 + PASSAGE apart: the boat always fits between two rocks. Because
##     no rock, inflated by the hull, touches another, the island or an edge, the open water stays
##     one connected sea: no survivor or harbor can ever be walled off;
##   - its art at least ISLAND_GAP clear of the island and tower art (with the same passage);
##   - at least HARBOR_GAP + r from the harbor (the berth, the dock, the dinghy's mooring and the
##     docking ring), and ARRIVAL_GAP + r from every point of the boat's sail-in path;
##   - its art clear of the HUD's header and footer bars, and (Level 1) of the mouse hint.
## Of CANDIDATES random draws for each rock the one furthest from the rocks already placed is
## kept, so the reef spreads over the chart instead of piling up in one corner, but no two seeds
## give the same picture.

const RADIUS_RANGE := Vector2(22.0, 32.0)
const HULL := 12.0
## Open water kept beside every rock: the hull's width twice plus room for keyboard steering. A gap
## this narrow is a risk (from Level 8 a rock grazed at speed damages the engine): the layout is only
## accepted if every survivor is also reachable on routes that keep RescueGameManager.ROUTE_MARGIN
## beside every rock (GameManager.whirlpool_layout_fair), which a careful player can hold.
## (60 px here made every reef a jittered copy of one lattice: rocks moved ~54 px between seeds.)
const PASSAGE := 40.0
const ISLAND_GAP := 30.0
const HARBOR_GAP := 190.0
const ARRIVAL_GAP := 30.0
const CANDIDATES := 4
## Rocks that fill the open sea (see place_near) look at this many spots and take the emptiest.
const FILL_CANDIDATES := 24
## How far from a survivor (or 60 % of it from the way out to one) a filling rock may lie.
const FILL_REACH := 190.0
const TRIES := 600
## Rocks near the survivors (place_near): open water between a rock's edge and a survivor's centre
## (the boat's pickup ring of 48 px plus its hull), and how far beyond that a rock may lie. The
## survivors are drawn first, so the rocks always crowd where the rescues happen, never far away.
const NEAR_GAP := 62.0
const NEAR_REACH := 140.0
const NEAR_TRIES := 160
## At most this many rocks sit around one survivor; the rest are spread along the ways out to them
## (from the berth to each survivor), so a level with few survivors does not get one tight clump.
const NEAR_PER_SURVIVOR := 2
## Along a way out: between these shares of the distance, up to WAY_OFFSET off the straight line.
const WAY_SHARE := Vector2(0.2, 0.85)
const WAY_OFFSET := 150.0

var rng: RandomNumberGenerator


func _init(generator: RandomNumberGenerator) -> void:
	rng = generator


## Places `count` rocks (the first `count` of rocks; any others are switched off) and returns true,
## or returns false if they do not all fit (then the caller draws again). context:
##   harbor: Vector2, island: Rect2 (island and tower art), arrival: PackedVector2Array (the
##   sail-in path), blocked: Array[Rect2] (HUD bars, the mouse hint).
func place(rocks: Array, count: int, context: Dictionary) -> bool:
	var specs: Array = []
	var variants: Array = []
	for index in range(count):
		if variants.is_empty():
			variants = range(GameArt.ROCKS.size())
			_shuffle(variants)
		var radius := snappedf(rng.randf_range(RADIUS_RANGE.x, RADIUS_RANGE.y), 0.5)
		var variant: int = variants.pop_back()
		var spot := _pick(specs, radius, variant, context)
		if spot == Vector2.INF:
			return false
		specs.append({"position": spot, "radius": radius, "variant": variant})
	for index in range(rocks.size()):
		var rock: NavigationRock = rocks[index]
		if index < specs.size():
			rock.place(specs[index]["position"], specs[index]["radius"], specs[index]["variant"])
		else:
			rock.set_active(false)
	return true


## Like place(), but every rock lies near one of `anchors` (this attempt's survivor spots): between
## NEAR_GAP and NEAR_GAP + NEAR_REACH from its edge to the survivor. The rocks are dealt to the
## survivors in turn (a random order), so each survivor gets its share and the reef never piles up
## around one of them; of CANDIDATES spots for a rock the one furthest from the rocks already placed
## is kept. A rock that fits next to no survivor fails the draw (the caller draws again).
func place_near(rocks: Array, count: int, context: Dictionary, anchors: Array, start: Vector2 = Vector2.INF) -> bool:
	if anchors.is_empty():
		return place(rocks, count, context)
	var order := anchors.duplicate()
	_shuffle(order)
	# Half the reef crowds the survivors, a quarter lies on the ways out to them, and the rest
	# fills the biggest open gaps on the chart, so the reef never splits into two halves with an
	# empty middle or piles up in one corner.
	var near_count := mini(ceili(count * 0.5), order.size() * NEAR_PER_SURVIVOR) if start != Vector2.INF else count
	var way_count := near_count + roundi(count * 0.25) if start != Vector2.INF else count
	var specs: Array = []
	var variants: Array = []
	for index in range(count):
		if variants.is_empty():
			variants = range(GameArt.ROCKS.size())
			_shuffle(variants)
		var radius := snappedf(rng.randf_range(RADIUS_RANGE.x, RADIUS_RANGE.y), 0.5)
		var variant: int = variants.pop_back()
		var spot := Vector2.INF
		for k in range(order.size()):
			var anchor: Vector2 = order[(index + k) % order.size()]
			if index < near_count:
				spot = _pick_near(specs, radius, variant, context, anchor)
			elif index < way_count:
				spot = _pick_on_way(specs, radius, variant, context, start, anchor)
			else:
				spot = _pick_fill(specs, radius, variant, context, order, start)
			if spot != Vector2.INF:
				break
		if spot == Vector2.INF:
			# Nowhere near or on the way: anywhere open, as far from the other rocks as possible.
			spot = _pick(specs, radius, variant, context)
		if spot == Vector2.INF:
			return false
		specs.append({"position": spot, "radius": radius, "variant": variant})
	for index in range(rocks.size()):
		var rock: NavigationRock = rocks[index]
		if index < specs.size():
			rock.place(specs[index]["position"], specs[index]["radius"], specs[index]["variant"])
		else:
			rock.set_active(false)
	return true


## A spot on the way from start to anchor (WAY_SHARE along it, up to WAY_OFFSET off the line), the
## candidate furthest from the rocks already placed.
func _pick_on_way(placed: Array, radius: float, variant: int, context: Dictionary, start: Vector2, anchor: Vector2) -> Vector2:
	var line := anchor - start
	if line.length() < 1.0:
		return Vector2.INF
	var side := line.orthogonal().normalized()
	var best := Vector2.INF
	var best_gap := -1.0
	var found := 0
	for attempt in range(NEAR_TRIES):
		var point := (start + line * rng.randf_range(WAY_SHARE.x, WAY_SHARE.y) + side * rng.randf_range(-WAY_OFFSET, WAY_OFFSET)).round()
		if not valid(point, radius, variant, placed, context):
			continue
		var gap := INF
		for other: Dictionary in placed:
			gap = minf(gap, point.distance_to(other["position"]))
		if gap > best_gap:
			best_gap = gap
			best = point
		found += 1
		if found >= CANDIDATES:
			break
	return best


func _pick_near(placed: Array, radius: float, variant: int, context: Dictionary, anchor: Vector2) -> Vector2:
	var best := Vector2.INF
	var best_gap := -1.0
	var found := 0
	for attempt in range(NEAR_TRIES):
		var distance := rng.randf_range(radius + NEAR_GAP, radius + NEAR_GAP + NEAR_REACH)
		var point := (anchor + Vector2.from_angle(rng.randf() * TAU) * distance).round()
		if not valid(point, radius, variant, placed, context):
			continue
		var gap := INF
		for other: Dictionary in placed:
			gap = minf(gap, point.distance_to(other["position"]))
		if gap > best_gap:
			best_gap = gap
			best = point
		found += 1
		if found >= CANDIDATES:
			break
	return best


func _pick(placed: Array, radius: float, variant: int, context: Dictionary, candidates: int = CANDIDATES) -> Vector2:
	var sea := SurvivorLayout.SEA.grow(-(radius + PASSAGE))
	var best := Vector2.INF
	var best_gap := -1.0
	var found := 0
	for attempt in range(TRIES):
		var point := Vector2(rng.randf_range(sea.position.x, sea.end.x), rng.randf_range(sea.position.y, sea.end.y)).round()
		if not valid(point, radius, variant, placed, context):
			continue
		var gap := INF
		for other: Dictionary in placed:
			gap = minf(gap, point.distance_to(other["position"]))
		if gap > best_gap:
			best_gap = gap
			best = point
		found += 1
		if found >= candidates:
			break
	return best


## A rock that fills the open sea where the rescues happen: within FILL_REACH of a survivor or of
## the straight way out to one, the candidate furthest from the rocks already placed. Never out in
## an empty corner nobody sails to.
func _pick_fill(placed: Array, radius: float, variant: int, context: Dictionary, anchors: Array, start: Vector2) -> Vector2:
	var sea := SurvivorLayout.SEA.grow(-(radius + PASSAGE))
	var best := Vector2.INF
	var best_gap := -1.0
	var found := 0
	for attempt in range(TRIES):
		var point := Vector2(rng.randf_range(sea.position.x, sea.end.x), rng.randf_range(sea.position.y, sea.end.y)).round()
		var near_rescue := false
		for anchor: Vector2 in anchors:
			if point.distance_to(anchor) <= FILL_REACH or Geometry2D.get_closest_point_to_segment(point, start, anchor).distance_to(point) <= FILL_REACH * 0.6:
				near_rescue = true
				break
		if not near_rescue or not valid(point, radius, variant, placed, context):
			continue
		var gap := INF
		for other: Dictionary in placed:
			gap = minf(gap, point.distance_to(other["position"]))
		if gap > best_gap:
			best_gap = gap
			best = point
		found += 1
		if found >= FILL_CANDIDATES:
			break
	return best


## Every rule for one rock (see the class comment). Also used by LayoutValidator.
static func valid(point: Vector2, radius: float, variant: int, placed: Array, context: Dictionary) -> bool:
	if not SurvivorLayout.SEA.grow(-(radius + PASSAGE)).has_point(point):
		return false
	var art := NavigationRock.art_rect_at(point, radius, variant)
	if not SurvivorLayout.SEA.encloses(art):
		return false
	for other: Dictionary in placed:
		if point.distance_to(other["position"]) < radius + float(other["radius"]) + PASSAGE:
			return false
	var island: Rect2 = context.get("island", Rect2())
	if island.has_area() and island.grow(ISLAND_GAP + PASSAGE).intersects(art):
		return false
	if point.distance_to(context.get("harbor", Vector2.INF)) < HARBOR_GAP + radius:
		return false
	var arrival: PackedVector2Array = context.get("arrival", PackedVector2Array())
	for index in range(arrival.size() - 1):
		if Geometry2D.get_closest_point_to_segment(point, arrival[index], arrival[index + 1]).distance_to(point) < radius + HULL + ARRIVAL_GAP:
			return false
	for rect: Rect2 in context.get("blocked", []):
		if rect.intersects(art):
			return false
	# Survivors drawn before the rocks: the pickup ring around each stays open water.
	for person: Vector2 in context.get("survivors", []):
		if point.distance_to(person) < radius + NEAR_GAP:
			return false
	# Whirlpools drawn before the rocks: their eyes keep WhirlpoolLayout.ROCK_CLEARANCE from any rock.
	for eye: Vector2 in context.get("whirlpools", []):
		if point.distance_to(eye) < radius + WhirlpoolLayout.ROCK_CLEARANCE:
			return false
	return true


func _shuffle(items: Array) -> void:
	for index in range(items.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var held = items[index]
		items[index] = items[other]
		items[other] = held
