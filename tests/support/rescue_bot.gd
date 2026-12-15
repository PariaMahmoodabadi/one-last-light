class_name RescueBot
extends RefCounted
## Test support: a player bot for the combined Phase 3/4 suites. It steers the real boat with the
## movement actions (eight-way, keys held a third of a second, aiming upstream inside a pull, as
## the balance suite's bot), presses Shift to pick up and unload, and can hit a rock on purpose to
## damage the engine (Levels 8-10). Its plans come from LevelPlanner on this attempt's real routes,
## including the slower engine after a deliberate hit (LevelPlanner.best_plan's damage option).

const KEYS := ["move_left", "move_right", "move_up", "move_down"]
const HOLD_FRAMES := 20
const ROUTE_STEP_RADIUS := 10.0
const DECISION_SECONDS := 3.0
const HARBOR_GATE_OFFSET := Vector2(-38, 0)
const ROUTE_MARGIN := 16.0
## How far before a rock the bot lines up to hit it, and the rock's own extra keep-clear distance.
const RAM_RUN := 50.0

var tree: SceneTree
var manager: RescueGameManager
var boat: RescueBoat
var planner: LevelPlanner
var failed := false
var fail_reason := ""
## Called at the start of every trip with the trip's index (scenario hooks: a boost press, ...).
var on_trip: Callable
## Called just before every pickup with the survivor (a boost press "just in time").
var on_pickup: Callable
## The smallest share of air (oxygen_remaining / base) anyone had when picked up.
var tightest_share := INF
var _hold := 0
var _angle := 0.0
var _phase := 0.0


func _init(scene_tree: SceneTree, game: RescueGameManager, world: Node2D) -> void:
	tree = scene_tree
	manager = game
	boat = game.boat
	var hull := (boat.get_node("CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	planner = LevelPlanner.new(RoutePlanner.new(boat, world, hull.radius, ROUTE_MARGIN), game.harbor.global_position + HARBOR_GATE_OFFSET)


## This attempt's survivors in the water, as the planner wants them.
func people() -> Array:
	var list: Array = []
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE:
			list.append({"id": person.survivor_id, "position": person.global_position, "oxygen": person.oxygen_remaining})
	return list


func refresh_routes() -> void:
	planner.set_keep_out(WhirlpoolLayout.route_keep_out(manager.active_whirlpools()))


## A rock to hit on purpose near the harbor: {via: where to line up, hit: where the boat ends up
## against it, rock}. The run-up is open water, clear of every pull.
func ram_target() -> Dictionary:
	var best: Dictionary = {}
	var best_cost := INF
	for rock in manager.active_rocks():
		var bearing := snappedf(planner.harbor_gate.direction_to(rock.global_position).angle(), PI / 4.0)
		for turn in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0]:
			var unit := Vector2.from_angle(bearing + turn) # Eight-way: exactly what the keys steer.
			var via := rock.global_position - unit * (rock.radius + 12.0 + RAM_RUN)
			if not SurvivorLayout.SEA.grow(-20.0).has_point(via) or manager.layout.clearance(via) < 24.0:
				continue
			var pose := boat.global_transform
			pose.origin = via
			if boat.test_move(pose, unit * (RAM_RUN - 2.0)):
				continue
			var calm := true
			for pool in manager.active_whirlpools():
				calm = calm and via.distance_to(pool.global_position) > pool.outer_radius() + 30.0 and rock.global_position.distance_to(pool.global_position) > pool.outer_radius() + rock.radius + 20.0
			if not calm or planner.distance(planner.harbor_gate, via) <= 0.0:
				continue
			var cost := planner.distance(planner.harbor_gate, via)
			if cost < best_cost:
				best_cost = cost
				best = {"via": via, "hit": rock.global_position - unit * (rock.radius + 12.0), "rock": rock, "direction": unit}
	return best


## Plays the plan trip by trip. ram: {trip, when, via, hit, direction} to hit a rock on purpose.
func play(plan: Dictionary, ram: Dictionary = {}) -> void:
	var trips: Array = plan.get("trips", [])
	for index in range(trips.size()):
		if not manager.round_active or failed:
			return
		await _trip(trips[index], index, ram)


func _trip(ids: Array, index: int, ram: Dictionary) -> void:
	release()
	await wait(DECISION_SECONDS)
	if on_trip.is_valid():
		on_trip.call(index)
	if not ram.is_empty() and int(ram["trip"]) == index and ram["when"] == "out":
		await ram_rock(ram)
	var picked := 0
	for id in ids:
		var person := _person(id)
		if person == null or person.state != Survivor.State.ACTIVE or not manager.round_active or failed:
			continue
		await survey(person, 0.8)
		await go(person.global_position, boat.pickup_radius * 0.7)
		if manager.round_active and person.state == Survivor.State.ACTIVE:
			if on_pickup.is_valid():
				on_pickup.call(person)
			var share := person.oxygen_remaining / maxf(person.base_oxygen, 0.01)
			manager.try_interact()
			if person.state == Survivor.State.ON_BOAT:
				picked += 1
				tightest_share = minf(tightest_share, share)
			else:
				fail("Expected pickup of %02d at %s." % [id, boat.global_position])
	if not ram.is_empty() and int(ram["trip"]) == index and ram["when"] == "back":
		await ram_rock(ram)
	if manager.round_active and not failed and picked > 0:
		await go(planner.harbor_gate, 8.0)
		release()
		manager.try_interact()


## Sails to the line-up point, then straight into the rock until the boat reports the hit.
func ram_rock(ram: Dictionary) -> void:
	await go(ram["via"], 6.0)
	var before := boat.engine_damaged
	var direction: Vector2 = ram["direction"]
	_press(direction)
	var hit: Array[float] = [] # A lambda captures locals by value: it reports through the array.
	var on_hit := func(impact: float) -> void: hit.append(impact)
	boat.rock_hit.connect(on_hit)
	for tick in range(150):
		await tree.physics_frame
		if not hit.is_empty() or not manager.round_active:
			break
	boat.rock_hit.disconnect(on_hit)
	release()
	if hit.is_empty():
		fail("The planned rock hit at %s did not happen." % str(ram["hit"]))
	elif not before and manager.level.engine_damage and not boat.engine_damaged:
		fail("The rock hit did not damage the engine.")


func go(target: Vector2, final_radius: float) -> void:
	var path := planner.routes.route(boat.global_position, target)
	if path.is_empty():
		path = PackedVector2Array([target])
	for index in range(path.size()):
		var last := index == path.size() - 1
		await sail(path[index], final_radius if last else ROUTE_STEP_RADIUS)


func sail(point: Vector2, arrival_radius: float) -> void:
	await _brake_for(boat.global_position.direction_to(point))
	var deadline := manager.elapsed_time + 40.0
	var leg_start := boat.global_position
	while manager.round_active and not failed and boat.global_position.distance_to(point) > arrival_radius:
		if manager.elapsed_time > deadline:
			fail("Steering stalled at %s on approach to %s." % [boat.global_position, point])
			break
		if _hold <= 0:
			var wanted := boat.global_position.direction_to(_aim(leg_start, point)) * boat.effective_speed()
			# Drifting toward a whirlpool's dashed ring, a player steers away from it before crossing.
			for pool: Whirlpool in manager.active_whirlpools():
				var gap := boat.global_position.distance_to(pool.global_position) - pool.catch_radius()
				if gap < 40.0:
					wanted += pool.global_position.direction_to(boat.global_position) * boat.effective_speed() * clampf(2.0 - gap / 40.0, 0.8, 2.0)
			var bearing := (wanted - boat.drift).angle()
			var lower := floorf(bearing / (PI / 4.0)) * (PI / 4.0)
			_phase += (bearing - lower) / (PI / 4.0)
			_angle = lower
			if _phase >= 1.0:
				_angle = lower + PI / 4.0
				_phase -= 1.0
			_hold = HOLD_FRAMES if _clear_of_rocks(60.0) else 8 # Taps, not holds, beside a rock (see balance_suite).
		_hold -= 1
		var heading := Vector2.from_angle(_angle)
		var strengths := [-heading.x, heading.x, -heading.y, heading.y]
		var ease := boat.velocity.length() > 60.0 and not _clear_of_rocks(45.0) and not _near_ring(40.0) # As balance_suite.
		for index in range(KEYS.size()):
			if strengths[index] > 0.5 and not ease:
				Input.action_press(KEYS[index])
			else:
				Input.action_release(KEYS[index])
		await tree.physics_frame
	release()


## As the balance suite's bot: follow the leg's line, aiming 40 px ahead of the closest point on it.
func _aim(from: Vector2, to: Vector2) -> Vector2:
	var length := from.distance_to(to)
	if length < 1.0:
		return to
	var along := (boat.global_position - from).dot(from.direction_to(to))
	return from.lerp(to, clampf((along + 40.0) / length, 0.0, 1.0))


## As the balance suite's bot: no sharp turn while still coasting the other way.
func _brake_for(direction: Vector2) -> void:
	if absf(boat.velocity.cross(direction)) < 45.0:
		return
	release()
	for tick in range(40):
		if absf(boat.velocity.cross(direction)) < 20.0 or not manager.round_active:
			break
		await tree.physics_frame


func _near_ring(gap: float) -> bool:
	for pool: Whirlpool in manager.active_whirlpools():
		if boat.global_position.distance_to(pool.global_position) - pool.catch_radius() < gap:
			return true
	return false


func _clear_of_rocks(distance: float) -> bool:
	for rock in manager.active_rocks():
		if boat.global_position.distance_to(rock.global_position) - rock.radius - 12.0 < distance:
			return false
	return true


func survey(person: Survivor, seconds: float) -> void:
	release()
	for tick in range(roundi(seconds * 60.0)):
		if not manager.round_active:
			break
		manager.lighthouse.aim_at(person.global_position, 1.0 / 60.0)
		await tree.physics_frame


## Waits for the dinghy-free end of the round: the last signal (Level 10) is planned and fetched.
func finish_last_signal(capacity: int, speed: float) -> void:
	if manager.level.last_signal_count() == 0 or not manager.round_active or failed:
		return
	await wait(0.2)
	var late := people()
	if late.is_empty():
		return
	var plan := planner.best_plan(late, capacity, speed, 0.0, true)
	await play(plan)


func wait(seconds: float) -> void:
	for tick in range(roundi(seconds * 60.0)):
		await tree.physics_frame


func _press(direction: Vector2) -> void:
	release()
	var strengths := [-direction.x, direction.x, -direction.y, direction.y]
	for index in range(KEYS.size()):
		if strengths[index] > 0.38:
			Input.action_press(KEYS[index])


func release() -> void:
	for action in KEYS:
		Input.action_release(action)


func fail(reason: String) -> void:
	if not failed:
		failed = true
		fail_reason = reason
		push_warning(reason)


func _person(id: int) -> Survivor:
	for person in manager.survivors:
		if person.survivor_id == id:
			return person
	return null
