class_name LayoutValidator
extends RefCounted
## Checks a finished attempt's sea on the live scene, independently of the generators that made it
## (RockLayout, SurvivorLayout, WhirlpoolLayout): it reads the nodes, their colliders and the boat's
## own physics, not the generators' bookkeeping. check() returns a list of problems; empty = valid.
## Used by the procedural test suite over thousands of seeds, and by the game itself in debug
## builds after every random layout (GameManager._lay_out_attempt), so a broken rule is loud.
##
## What it checks:
##   counts      every rock and whirlpool the level asks for is there, drawn and solid / pulling;
##               no collider is left over from another layout;
##   alignment   each rock's collision circle is centred on its node with its radius, and its art is
##               centred on the collider; each whirlpool's pull is centred where it is drawn;
##   geometry    rocks inside the chart, apart from each other, the island, the harbor, the berth,
##               the sail-in path and the HUD bars; survivors in open water, apart, clear of the
##               pulls; whirlpools clear of rocks, the harbor, the sail-in, survivors, each other;
##   routes      every survivor reachable from the berth by a collision-free route (checked with the
##               boat's own hull) that keeps out of every pull, and the Rescue Dinghy's planner
##               knows the new rocks;
##   oxygen      a beginner (starting boat, one survivor per trip, the level's order, hesitating
##               before each trip) reaches everyone on the real routes before their air turns red.

const HULL := 12.0
const RED := 0.25


static func check(manager: RescueGameManager) -> Array[String]:
	var problems: Array[String] = []
	var level := manager.level
	var world := manager.survivor_root.get_parent() as Node2D
	var harbor := manager.harbor.global_position
	var spawn := manager.boat_spawn
	var sea := SurvivorLayout.SEA
	var hud: Array[Rect2] = [GameArt.HEADER_RECT, Rect2(GameArt.HEADER_RECT.position.x, 582, GameArt.HEADER_RECT.size.x, 55)]
	var island := manager.lighthouse.art_rect()

	# --- counts and alignment: rocks ---
	var rocks := manager.active_rocks()
	if rocks.size() != level.rock_count:
		problems.append("%d rocks in play, the level asks for %d" % [rocks.size(), level.rock_count])
	var colliders := 0
	for node in world.get_node("Rocks").find_children("*", "CollisionShape2D", true, false):
		var shape := node as CollisionShape2D
		if not shape.disabled:
			colliders += 1
		var rock := shape.get_parent() as NavigationRock
		if rock == null:
			problems.append("a collider under Rocks belongs to no rock")
			continue
		if not shape.disabled and not rock.visible:
			problems.append("rock %s is solid but not drawn" % rock.name)
		if shape.disabled and rock.visible:
			problems.append("rock %s is drawn but not solid" % rock.name)
		if not shape.disabled:
			var circle := shape.shape as CircleShape2D
			if circle == null or absf(circle.radius - rock.radius) > 0.01 or shape.global_position.distance_to(rock.global_position) > 0.01:
				problems.append("rock %s: its collider is not its drawn circle" % rock.name)
	if colliders != rocks.size():
		problems.append("%d rock colliders for %d rocks" % [colliders, rocks.size()])
	for a in range(rocks.size()):
		var rock := rocks[a]
		var at := rock.global_position
		var art := rock.art_rect()
		if not sea.encloses(art):
			problems.append("rock %s is drawn past the chart's edge" % rock.name)
		for rect in hud:
			if rect.intersects(art):
				problems.append("rock %s is under the HUD" % rock.name)
		if island.grow(RockLayout.PASSAGE).intersects(art):
			problems.append("rock %s crowds the island" % rock.name)
		if at.distance_to(harbor) < RockLayout.HARBOR_GAP + rock.radius or at.distance_to(spawn) < RockLayout.HARBOR_GAP:
			problems.append("rock %s is at the harbor" % rock.name)
		if sea.grow(-(rock.radius + 2.0 * HULL)).has_point(at) == false:
			problems.append("rock %s leaves no passage along the edge" % rock.name)
		for point in manager.arrival_path:
			if point.distance_to(at) < rock.radius + HULL + 4.0:
				problems.append("rock %s is on the sail-in path" % rock.name)
				break
		for b in range(a + 1, rocks.size()):
			if at.distance_to(rocks[b].global_position) < rock.radius + rocks[b].radius + 2.0 * HULL + 2.0:
				problems.append("rocks %s and %s leave no passage between them" % [rock.name, rocks[b].name])

	# --- counts and alignment: whirlpools ---
	var pools := manager.active_whirlpools()
	if pools.size() != level.whirlpool_count or manager.whirlpools.size() != level.whirlpool_count:
		problems.append("%d of %d whirlpools active, the level asks for %d" % [pools.size(), manager.whirlpools.size(), level.whirlpool_count])
	for pool in pools:
		if not pool.is_inside_tree() or not pool.is_visible_in_tree() or pool.process_mode == Node.PROCESS_MODE_DISABLED or pool.modulate.a < 0.99:
			problems.append("whirlpool %s is not drawn and running" % pool.name)
		if not manager.boat.whirlpools.has(pool):
			problems.append("whirlpool %s does not pull the boat" % pool.name)
		var probe := pool.global_position + Vector2(pool.outer_radius() * 0.5, 0)
		var pull := pool.current_at(probe)
		if pull.length() < 1.0 or pull.dot(pool.global_position - probe) <= 0.0:
			problems.append("whirlpool %s does not pull towards where it is drawn" % pool.name)
		if manager.layout.clearance(pool.global_position) < WhirlpoolLayout.ROCK_CLEARANCE:
			problems.append("whirlpool %s is too close to a rock or the island" % pool.name)
		if not sea.grow(-WhirlpoolLayout.EDGE_INSET).has_point(pool.global_position) or pool.global_position.distance_to(harbor) < WhirlpoolLayout.HARBOR_GAP:
			problems.append("whirlpool %s is too close to the edge or the harbor" % pool.name)
		for point in manager.arrival_path:
			if point.distance_to(pool.global_position) < pool.outer_radius() + HULL:
				problems.append("whirlpool %s pulls on the sail-in path" % pool.name)
				break
		for other in pools:
			if other != pool and other.global_position.distance_to(pool.global_position) < WhirlpoolLayout.SPACING:
				problems.append("whirlpools %s and %s are too close" % [pool.name, other.name])

	# --- survivors ---
	var people: Array[Survivor] = []
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE or person.state == Survivor.State.DORMANT:
			people.append(person)
	if people.size() != level.survivors.size():
		problems.append("%d survivors placed for %d" % [people.size(), level.survivors.size()])
	for person in people:
		var at := person.global_position
		if manager.layout.clearance(at) < SurvivorLayout.CLEARANCE:
			problems.append("survivor %02d is not in open water" % person.survivor_id)
		if not sea.grow(-40.0).has_point(at):
			problems.append("survivor %02d is at the chart's edge" % person.survivor_id)
		for rect in hud:
			if rect.intersects(person.painted_rect()):
				problems.append("survivor %02d is under the HUD" % person.survivor_id)
		for pool in pools:
			if at.distance_to(pool.global_position) < pool.outer_radius() + WhirlpoolLayout.SURVIVOR_MARGIN:
				problems.append("survivor %02d floats in a whirlpool's pull" % person.survivor_id)
		for other in people:
			if other != person and other.global_position.distance_to(at) < level.min_spacing - 0.5:
				problems.append("survivors %02d and %02d are too close" % [person.survivor_id, other.survivor_id])

	# --- routes (a fresh planner: nothing cached from the generator) ---
	var routes := RoutePlanner.new(manager.boat, world, HULL, RescueGameManager.ROUTE_MARGIN)
	routes.set_keep_out(WhirlpoolLayout.route_keep_out(pools))
	var legs := {}
	for person in people:
		var length := _route_length(routes, manager.boat, spawn, person.global_position)
		if length < 0.0:
			problems.append("survivor %02d cannot be reached around the rocks and whirlpools" % person.survivor_id)
		else:
			legs[person] = length
	var dinghy := manager.dinghy
	if dinghy != null and dinghy.enabled:
		for person in people:
			if person.global_position.distance_to(harbor) <= RescueDinghy.RANGE:
				var path := dinghy.router.route(dinghy.global_position, person.global_position)
				if path.is_empty() or not _clear_path(manager.boat, dinghy.global_position, path):
					problems.append("the dinghy has no clear way to survivor %02d" % person.survivor_id)

	# --- oxygen: the beginner on the real routes never lets anyone reach the red ---
	if legs.size() == people.size():
		var order: Array = []
		var wait := 0.0
		for person in people:
			if person.state == Survivor.State.ACTIVE:
				order.append(person)
		var urgent := level.air_order == LevelDefinition.AirOrder.MOST_URGENT_FIRST
		# The beginner's order, as the air was fitted for it: "nearest first" judged by eye (the
		# straight line from the harbor), or least air first (ties: the shorter route first).
		order.sort_custom(func(a: Survivor, b: Survivor) -> bool:
			if urgent:
				if not is_equal_approx(a.oxygen_duration, b.oxygen_duration):
					return a.oxygen_duration < b.oxygen_duration
				return float(legs[a]) < float(legs[b])
			return a.global_position.distance_to(harbor) < b.global_position.distance_to(harbor))
		if level.boat_waits_for_mouse:
			wait = RescueGameManager.WAIT_MOUSE_SECONDS + level.boat_delay_after_mouse + RescueGameManager.WAIT_SAIL_IN_SECONDS
		var clock := wait
		for person: Survivor in order:
			var leg := float(legs[person]) * SurvivorLayout.TURN / manager.boat.base_speed
			clock += SurvivorLayout.THINK_SECONDS + level.search_seconds + leg + SurvivorLayout.PICKUP_SECONDS
			# The fitted air, before the level's deliberate cut (air_scale) that makes the boost matter.
			var fitted := person.oxygen_duration / level.air_scale
			if fitted - clock <= fitted * RED:
				problems.append("survivor %02d: a beginner reaches them in the red (%.0f s of %.0f s air)" % [person.survivor_id, clock, fitted])
			clock += leg + SurvivorLayout.UNLOAD_SECONDS
	return problems


static func _route_length(routes: RoutePlanner, boat: CharacterBody2D, a: Vector2, b: Vector2) -> float:
	var path := routes.route(a, b)
	if path.is_empty() or not path[path.size() - 1].is_equal_approx(b) or not _clear_path(boat, a, path):
		return -1.0
	var length := 0.0
	var at := a
	for point in path:
		length += at.distance_to(point)
		at = point
	return length


## Every segment of the path, tested again with the boat's own hull.
static func _clear_path(boat: CharacterBody2D, start: Vector2, path: PackedVector2Array) -> bool:
	var at := start
	for point in path:
		var pose := boat.global_transform
		pose.origin = at
		if boat.test_move(pose, point - at, null, 0.5, true):
			return false
		at = point
	return true
