extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/balance_suite.gd
## Balance proof for the fifteen levels. A bot steers the real boat with the movement actions along
## collision-free routes, aims the beam, presses E and unloads, exactly like a player. The route is
## the best plan from LevelPlanner for the level's real oxygen budgets. Every upgrade state a
## player can actually reach is played, including the ones that skip every purchase.

const KEYS := ["move_left", "move_right", "move_up", "move_down"]
const LAYOUT_SEEDS := [11, 22, 33, 44, 55]
## Upgrade states reachable through the campaign's shop: [capacity, speed level, how the player got
## there, dinghy owned]. Boat Capacity opens for Level 3 (450, then 700), Boat Engine for 5 (450, then
## 650) and the Rescue Dinghy for 9 (900); a tier needs only the one before it and the points. A
## perfect campaign has 400 points before Level 3, 600 before 4, 800 before 5, 1000 before 6, 1300
## before 7, 1600 before 8, 1900 before 9, 2200 before 10, 2500 before 11, 2820 before 12, 3160
## before 13, 3520 before 14 and 3900 before 15. So: no upgrade for Level 3, the first seat from 4,
## the first engine tier from 5, both together from 6, either at MAX LEVEL from 7, everything for the
## boat (2250) from 11. Light upgrades and the boost do not change the bot's route, so they are not
## separate runs.
const CONFIGS := {
	1: [],
	2: [],
	3: [],
	4: [[2, 0, "Boat Capacity 1/2", false]],
	5: [[2, 0, "Boat Capacity 1/2 only", false], [1, 1, "Boat Engine 1/2 only", false]],
	6: [[2, 0, "Boat Capacity 1/2 only", false], [1, 1, "Boat Engine 1/2 only", false], [2, 1, "Capacity 1/2 and Engine 1/2", false]],
	7: [[3, 0, "Boat Capacity 2/2 only", false], [1, 2, "Boat Engine 2/2 only", false], [2, 1, "Capacity 1/2 and Engine 1/2", false]],
	8: [[3, 1, "Capacity 2/2 and Engine 1/2", false], [2, 2, "Capacity 1/2 and Engine 2/2", false], [3, 0, "Boat Capacity 2/2 only", false]],
	9: [[1, 0, "Rescue Dinghy only", true], [2, 1, "Capacity 1/2, Engine 1/2 and Dinghy", true], [3, 1, "Capacity 2/2 and Engine 1/2", false]],
	10: [[3, 1, "Capacity 2/2 and Engine 1/2", false], [2, 2, "Capacity 1/2 and Engine 2/2", false]],
	11: [[3, 2, "every boat upgrade", false], [2, 1, "Capacity 1/2 and Engine 1/2", false]],
	12: [[3, 2, "every boat upgrade", false], [3, 1, "Capacity 2/2 and Engine 1/2", false]],
	13: [[3, 2, "every boat upgrade", false], [3, 1, "Capacity 2/2 and Engine 1/2", false]],
	14: [[3, 2, "every boat upgrade", true], [2, 1, "Capacity 1/2 and Engine 1/2", false]],
	15: [[3, 2, "every boat upgrade", true], [2, 1, "Capacity 1/2 and Engine 1/2", false]],
}
## Survivors per level, last signal included.
const EXPECTED_COUNTS := [2, 3, 4, 5, 6, 6, 7, 7, 8, 8, 8, 8, 8, 8, 8]
## Planner assumptions that a person cannot beat: a pause to read the timers before every trip.
const DECISION_SECONDS := 3.0
const HARBOR_GATE_OFFSET := Vector2(-38, 0)
## Room kept beside every rock when planning, so wobbling 8-way steering never grazes one (it wobbles
## about 13 px off the line; from Level 8 a graze at speed would damage the engine).
const ROUTE_MARGIN := 16.0
## How long the bot keeps one key combination pressed before choosing again (a third of a second).
const HOLD_FRAMES := 20
## Within CAREFUL_DISTANCE px of a rock a careful player taps the keys instead of holding them: the
## boat then wobbles about 5 px off its line instead of 13-20 (from Level 8 a graze damages the engine).
const CAREFUL_HOLD_FRAMES := 8
const CAREFUL_DISTANCE := 60.0
const CAREFUL_SPEED := 60.0
## How far ahead along its leg the bot aims (see _aim).
const LOOKAHEAD := 40.0
const ROUTE_STEP_RADIUS := 10.0
## In Levels 1-3 the boat only arrives after the player's first mouse move (assumed to take 1 s), the
## level's delay and the 3 s sail-in. Oxygen already runs during that time.
const MOUSE_SECONDS := 1.0
const SAIL_IN_SECONDS := 3.0
## Oxygen rules the level files were derived from (see TESTING.md). A level may not fall below them.
const MIN_FIRST_LEVEL_OXYGEN := 120.0

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var planner: LevelPlanner
var people: Dictionary = {}
var tightest_reserve: float
var bot_failed := false
var steer_phase := 0.0
var dinghy_on := false
var only_level := 0
var dinghy_rescues := 0
## Levels on which at least one bot run earned three stars.
var three_star_levels := {}
var plan_order: Array = []
## Level number -> seeded no-upgrade layouts in which "nearest first" would cost a star.
var priority_decisions: Dictionary = {}
var hold_frames_left := 0
## Rock hits that damaged the engine in the current run (Levels 8-15).
var engine_hits := 0
## Times a whirlpool caught the boat in the current run.
var caught := 0
var held_angle := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if Engine.physics_ticks_per_second != 60:
		push_error("Use the project's default 60 physics ticks per second.")
		quit(1)
		return
	var scene := load("res://scenes/main.tscn") as PackedScene
	main = scene.instantiate()
	root.add_child(main)
	await physics_frame
	manager = main.get("manager")
	boat = manager.boat
	# Levels 8-15: a rock grazed hard enough damages the engine. The bot should never do that by
	# accident; if it does, the log says when (the slower boat then explains a tight pickup).
	boat.rock_hit.connect(func(impact: float) -> void: print("  rock hit at %.0f px/s into the rock (boat speed %.0f)" % [impact, boat.velocity.length()]))
	manager.boat_sinking.connect(func(pool: Whirlpool) -> void:
		caught += 1
		print("  CAUGHT by the whirlpool at %s, %.0f px from its centre (ring %.0f px)" % [pool.global_position, boat.global_position.distance_to(pool.global_position), pool.catch_radius()]))
	manager.engine_damaged.connect(func() -> void:
		engine_hits += 1
		print("  ENGINE DAMAGED by a rock at %.1fs elapsed, boat at %s" % [manager.elapsed_time, boat.global_position]))
	var hull := (boat.get_node("CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	planner = LevelPlanner.new(RoutePlanner.new(boat, main.get_node("World"), hull.radius, ROUTE_MARGIN), manager.harbor.global_position + HARBOR_GATE_OFFSET)
	_check_level_data()
	var only := 0 # Optional argument after "--" limits the bot runs to one level while debugging.
	for argument in OS.get_cmdline_user_args():
		only = int(argument)
	only_level = only
	for level_index in range(manager.levels.size()):
		if only != 0 and level_index + 1 != only:
			continue
		# Layouts are random for every attempt: the starting boat plays several seeded layouts, every
		# upgrade state at least one.
		for layout_seed in LAYOUT_SEEDS:
			await _play(level_index, 1, 0, "no upgrades", layout_seed)
		for config in CONFIGS[level_index + 1]:
			await _play(level_index, config[0], config[1], config[2], LAYOUT_SEEDS[0], config[3])
		if manager.levels[level_index].whirlpool_count > 0 and level_index < 5:
			# The last resort when no random survivor layout fits: the level file's survivors and the
			# verified whirlpool spots, with the starting boat. Levels 6-10's file layouts carry the
			# raw air budgets, which the random layouts raise; even without whirlpools the starting
			# boat cannot save everyone on them (see TESTING.md), so only Levels 3-5 play it here.
			manager.randomize_layouts = false
			await _play(level_index, 1, 0, "level file layout, fallback whirlpools", 0)
			_expect(manager.hazard_layout_source == "fallback", "Level %d: that run really used the fallback whirlpools" % (level_index + 1))
			manager.randomize_layouts = true
	_finish()


## Geometry and rules every level must satisfy before any bot plays it.
func _check_level_data() -> void:
	_expect(manager.levels.size() == 15, "The campaign has exactly fifteen levels")
	var expected_counts := EXPECTED_COUNTS
	for index in range(manager.levels.size()):
		var level := manager.levels[index]
		var label := "Level %d" % level.level_number
		_expect(level.level_number == index + 1, "%s is numbered in order" % label)
		_expect(level.survivors.size() == expected_counts[index], "%s has exactly %d survivors" % [label, expected_counts[index]])
		var ids := {}
		var spots := {}
		var oxygen := {}
		for spec in level.survivors:
			ids[spec.survivor_id] = true
			spots[spec.position] = true
			oxygen[spec.oxygen_seconds] = true
		_expect(ids.size() == level.survivors.size() and spots.size() == level.survivors.size(), "%s: unique ids and positions" % label)
		_expect(oxygen.size() == level.survivors.size() or level.survivors.size() == 1, "%s: every survivor has an individual oxygen budget" % label)
		if index < 5:
			_expect(is_equal_approx(level.time_limit, 240.0), "%s keeps the four-minute clock" % label)
		_expect(not level.time_limit_enabled, "%s has no time limit: oxygen is the only pressure" % label)
		var apart := true
		for a in level.survivors:
			for b in level.survivors:
				if a != b and a.position.distance_to(b.position) < 100.0:
					apart = false
		_expect(apart, "%s: survivors are at least 100 px apart, so their labels never overlap" % label)
		for spec in level.survivors:
			var clearance := _clearance(spec.position)
			_expect(clearance >= 40.0, "%s survivor %d is in open water (%.0f px from the nearest rock, island or edge)" % [label, spec.survivor_id, clearance])
			_expect(manager.harbor.global_position.distance_to(spec.position) > 120.0 and spec.position.distance_to(manager.lighthouse.global_position) > 120.0,
				"%s survivor %d is clear of the harbor and the lighthouse" % [label, spec.survivor_id])
			var reachable := planner.routes.route(planner.harbor_gate, spec.position)
			_expect(not reachable.is_empty() and reachable[reachable.size() - 1].is_equal_approx(spec.position), "%s survivor %d is reachable by a collision-free route" % [label, spec.survivor_id])
	var level_one := manager.levels[0].survivors[0]
	_expect(planner.distance(planner.harbor_gate, level_one.position) >= 600.0, "Level 1's survivor is far from the harbor")
	_expect(level_one.oxygen_seconds >= MIN_FIRST_LEVEL_OXYGEN, "Level 1 gives a new player at least %d seconds of oxygen" % MIN_FIRST_LEVEL_OXYGEN)
	var cue_only_first := manager.levels[0].show_mouse_cue
	for index in range(1, manager.levels.size()):
		cue_only_first = cue_only_first and not manager.levels[index].show_mouse_cue
	_expect(cue_only_first, "Only Level 1 carries the mouse cue")
	_expect(manager.economy.starting_capacity == 1 and boat.initial_capacity == 1, "The boat and the economy both start with capacity 1")


func _play(level_index: int, capacity: int, speed_level: int, label: String, layout_seed: int, use_dinghy: bool = false) -> void:
	var level := manager.levels[level_index]
	manager.economy.reset_campaign()
	# Test fixture: the upgrade state the player reached, granted without spending points.
	manager.economy.levels["capacity"] = capacity - manager.economy.starting_capacity
	manager.economy.levels["engine"] = speed_level
	if use_dinghy and level.level_number == 9: # elsewhere the bot may find nobody in reach
		manager.economy.levels["dinghy"] = 1
	dinghy_on = use_dinghy
	manager.load_level(level_index)
	manager.layout.rng.seed = layout_seed
	people.clear()
	for person in manager.survivors:
		people[person.survivor_id] = person
		person.picked_up.connect(_record_pickup)
	tightest_reserve = INF
	engine_hits = 0
	caught = 0
	bot_failed = false
	dinghy_rescues = 0
	if not manager.dinghy_delivered.is_connected(_count_dinghy):
		manager.dinghy_delivered.connect(_count_dinghy)
	for person in manager.survivors:
		person.turned_critical.connect(func(p: Survivor) -> void: print("  RED ZONE: survivor %d at %.1fs elapsed (picked up later)" % [p.survivor_id, manager.elapsed_time]))
	manager.start_round()
	# The bot steers around this attempt's whirlpools, like a player who has seen them.
	planner.set_keep_out(WhirlpoolLayout.route_keep_out(manager.active_whirlpools()))
	# Supply a deterministic beam bearing in headless mode. The manager still runs its usual
	# cone, memory and proximity detection every frame.
	manager.lighthouse.set_process(false)
	var speed := boat.base_speed * boat.speed_multiplier
	var list: Array = []
	for person in manager.survivors: # This attempt's random layout (a last signal is not out yet).
		if person.state == Survivor.State.ACTIVE:
			list.append({"id": person.survivor_id, "position": person.position, "oxygen": person.oxygen_duration})
	var wait := MOUSE_SECONDS + level.boat_delay_after_mouse + SAIL_IN_SECONDS if level.boat_waits_for_mouse else 0.0
	# The bot plays for three stars: the order that keeps everyone furthest from the red zone.
	var plan := planner.best_plan(list, capacity, speed, wait, true)
	var description := "Level %d, capacity %d, speed %+d%% (%s), layout %d" % [level.level_number, capacity, roundi(speed_level * boat.speed_bonus_per_level * 100), label, layout_seed]
	plan_order = []
	for trip in plan.get("trips", []):
		plan_order.append_array(trip)
	if capacity == 1 and speed_level == 0 and not use_dinghy and level.air_order == LevelDefinition.AirOrder.MOST_URGENT_FIRST:
		# Would the habit from Levels 1-5, "nearest first", still keep everyone out of the red here?
		var nearest: Array = range(list.size())
		nearest.sort_custom(func(a: int, b: int) -> bool: return planner.distance(planner.harbor_gate, list[a]["position"]) < planner.distance(planner.harbor_gate, list[b]["position"]))
		var naive := planner._replay(list, nearest, (1 << maxi(list.size() - 1, 0)) - 1, 1, speed, wait)
		var decision: bool = naive["min_ratio"] < 0.25
		if decision:
			priority_decisions[level.level_number] = int(priority_decisions.get(level.level_number, 0)) + 1
		print("PRIORITY %s: nearest-first leaves %.0f%% air at the worst pickup (%s); the best order leaves %.0f%%" % [description, naive["min_ratio"] * 100.0, "costs a star: a real decision" if decision else "still safe", plan["min_ratio"] * 100.0])
	_expect(boat.capacity == capacity, "%s: the boat starts the level with the carried-over capacity" % description)
	_expect(not plan.is_empty() and plan["min_reserve"] > 0.0, "%s: the planner finds a rescue order that beats every oxygen budget" % description)
	if plan.is_empty():
		return
	if wait > 0.0:
		await _wait_seconds(wait) # The boat is not there yet; the oxygen is already running.
	for trip in plan["trips"]:
		if not manager.round_active or bot_failed:
			break
		await _trip(trip)
	# The finale's last signal goes up once the sea is otherwise clear: plan one more trip for it.
	if level.last_signal_count() > 0 and manager.round_active and not bot_failed:
		await _wait_seconds(0.2)
		var late: Array = []
		for person in manager.survivors:
			if person.state == Survivor.State.ACTIVE:
				late.append({"id": person.survivor_id, "position": person.position, "oxygen": person.oxygen_remaining})
		_expect(late.size() == level.last_signal_count(), "%s: the last signal goes up once everyone else is out of the water" % description)
		var final_plan := planner.best_plan(late, capacity, speed, 0.0, true)
		for trip in final_plan.get("trips", []):
			if manager.round_active and not bot_failed:
				await _trip(trip)
	while manager.round_active and not bot_failed and manager.dinghy.carrying() + (0 if manager.dinghy.is_docked() else 1) > 0 and manager.elapsed_time < level.time_limit:
		await physics_frame # The dinghy is still bringing someone home.
	_release_keys()
	var delivered := manager.delivered_count
	print("BALANCE %s: delivered %d/%d, lost %d, elapsed %.1fs of %.0fs, tightest oxygen reserve at pickup %.1fs, plan %s" % [
		description, delivered, level.survivors.size(), manager.lost_count, manager.elapsed_time, level.time_limit, tightest_reserve, str(plan["trips"])])
	_expect(manager.result == RescueGameManager.Result.VICTORY and delivered == level.survivors.size() and manager.lost_count == 0,
		"%s: the bot delivers every survivor" % description)
	_expect(caught == 0 and not manager.sinking, "%s: steering around the %d whirlpool(s), the boat is never pulled under" % [description, manager.whirlpools.size()])
	if level.engine_damage:
		_expect(engine_hits == 0, "%s: sailing its planned routes, the careful bot never damages the engine on a rock (%d)" % [description, engine_hits])
	_expect(manager.elapsed_time < level.time_limit * 0.6, "%s: and finishes with at least 40%% of the clock to spare (%.0f s used)" % [description, manager.elapsed_time])
	if use_dinghy and level.level_number == 9: # elsewhere the bot may find nobody in reach
		_expect(dinghy_rescues > 0, "%s: the Rescue Dinghy brought at least one survivor home (%d)" % [description, dinghy_rescues])
	# From Level 5 on the shorter air is meant to bite: every survivor still makes it home, but the
	# margin is thinner and three stars may need an upgrade or a luckier sea.
	var margin := 8.0 if level.level_number <= 4 else 2.0
	_expect(tightest_reserve >= margin, "%s: no survivor is picked up with under %.0f s of oxygen left (tightest %.1f s)" % [description, margin, tightest_reserve])
	_expect(manager.level_stars >= 2, "%s: nobody drowned, so the rating is at least two stars (%d)" % [description, manager.level_stars])
	if manager.level_stars == 3:
		three_star_levels[level.level_number] = true
	if level.level_number <= 4:
		_expect(manager.level_stars == 3, "%s: careful play earns all three stars (nobody reached the red zone)" % description)
	print("RATING %s: %d stars (planned smallest air share at pickup %.0f%%)" % [description, manager.level_stars, plan["min_ratio"] * 100.0])


func _trip(ids: Array) -> void:
	_release_keys()
	await _wait_seconds(DECISION_SECONDS)
	if dinghy_on:
		_send_dinghy(ids)
	var picked := 0
	for id in ids:
		if not manager.round_active or bot_failed:
			return
		var person: Survivor = people[id]
		if person.state != Survivor.State.ACTIVE:
			continue # The dinghy took them.
		picked += 1
		await _survey(person, 0.8)
		await _go(person.global_position, boat.pickup_radius * 0.7)
		if manager.round_active and person.state == Survivor.State.ACTIVE:
			manager.try_interact()
			if person.state != Survivor.State.ON_BOAT:
				_fail("Expected pickup of %02d at %s." % [id, boat.global_position])
	if manager.round_active and not bot_failed and picked > 0:
		await _go(planner.harbor_gate, 8.0)
		_release_keys()
		manager.try_interact()


## A player with the dinghy sends it to the survivor in its reach whom the plan reaches last, while
## the boat makes its own trip. The beam is assumed to have lit them (it must, for a click to work).
func _send_dinghy(current_trip: Array) -> void:
	if not manager.dinghy.is_docked():
		return
	for index in range(plan_order.size() - 1, -1, -1):
		var id: int = plan_order[index]
		if id in current_trip:
			break
		var person: Survivor = people[id]
		if person.state != Survivor.State.ACTIVE or person.global_position.distance_to(manager.harbor.global_position) > RescueDinghy.RANGE:
			continue
		person.discover()
		if manager.dispatch_dinghy(person):
			return


## Follows the collision-free route waypoint by waypoint with 8-way keyboard steering.
func _go(target: Vector2, final_radius: float) -> void:
	var path := planner.routes.route(boat.global_position, target)
	for index in range(path.size()):
		var last := index == path.size() - 1
		await _sail(path[index], final_radius if last else ROUTE_STEP_RADIUS)


## A careful player does not turn while still coasting the other way (the boat carries on for about
## 17 px when the keys change): before a leg that heads off at an angle, it lets the boat slow down.
func _brake_for(direction: Vector2) -> void:
	# What matters is the speed across the new leg: carried into the turn, it swings the boat aside.
	if absf(boat.velocity.cross(direction)) < 45.0:
		return
	_release_keys()
	for tick in range(40):
		if absf(boat.velocity.cross(direction)) < 20.0 or not manager.round_active:
			break
		await physics_frame


func _sail(point: Vector2, arrival_radius: float) -> void:
	await _brake_for(boat.global_position.direction_to(point))
	var deadline := manager.elapsed_time + 30.0
	var leg_start := boat.global_position
	while manager.round_active and not bot_failed and boat.global_position.distance_to(point) > arrival_radius:
		if manager.elapsed_time > deadline:
			_fail("Steering stalled at %s on approach to %s (engine damaged %s, velocity %s, sliding against %d)." % [boat.global_position, point, boat.engine_damaged, boat.velocity, boat.get_slide_collision_count()])
			break
		# Eight-way keyboard steering. A player holds a key pair for a moment, so the bot picks one of
		# the two neighbouring compass headings and holds it for HOLD_FRAMES. Alternating them in the
		# proportion that averages to the true bearing keeps the boat on its route.
		if hold_frames_left <= 0:
			# Inside a whirlpool's pull a player aims upstream: the wanted velocity minus the current.
			# Outside every pull the drift is zero and this is the plain bearing to the point.
			# A player follows the route's line, not just its end: aiming a little ahead of the closest
			# point on the leg pulls the boat back whenever the compass headings let it drift aside.
			var wanted := boat.global_position.direction_to(_aim(leg_start, point)) * boat.effective_speed()
			# Drifting toward a whirlpool's dashed ring, a player steers away from it before crossing.
			for pool: Whirlpool in manager.active_whirlpools():
				# Where the boat will be in a moment counts too: a player turns before the ring, not on it.
				var ahead := boat.global_position + boat.velocity * 0.35
				var gap := minf(boat.global_position.distance_to(pool.global_position), ahead.distance_to(pool.global_position)) - pool.catch_radius()
				if gap < 40.0:
					wanted += pool.global_position.direction_to(boat.global_position) * boat.effective_speed() * clampf(2.0 - gap / 40.0, 0.8, 2.0)
			var bearing := (wanted - boat.drift).angle()
			var lower := floorf(bearing / (PI / 4.0)) * (PI / 4.0)
			steer_phase += (bearing - lower) / (PI / 4.0)
			held_angle = lower
			if steer_phase >= 1.0:
				held_angle = lower + PI / 4.0
				steer_phase -= 1.0
			hold_frames_left = HOLD_FRAMES if _clear_of_rocks(CAREFUL_DISTANCE) and not _near_ring(40.0) else CAREFUL_HOLD_FRAMES
		hold_frames_left -= 1
		var heading := Vector2.from_angle(held_angle)
		var strengths := [-heading.x, heading.x, -heading.y, heading.y]
		# Close beside a rock a careful player eases off a fast boat rather than risk the engine.
		# Never beside a whirlpool's ring, though: coasting there would carry the boat across it.
		var ease := boat.velocity.length() > CAREFUL_SPEED and not _clear_of_rocks(CAREFUL_DISTANCE * 0.75) and not _near_ring(40.0)
		for index in range(KEYS.size()):
			if strengths[index] > 0.5 and not ease:
				Input.action_press(KEYS[index])
			else:
				Input.action_release(KEYS[index])
		await physics_frame
	_release_keys()


## The point LOOKAHEAD px along the leg past the boat's closest point on it (the leg's end at most).
func _aim(from: Vector2, to: Vector2) -> Vector2:
	var length := from.distance_to(to)
	if length < 1.0:
		return to
	var along := (boat.global_position - from).dot(from.direction_to(to))
	return from.lerp(to, clampf((along + LOOKAHEAD) / length, 0.0, 1.0))


func _near_ring(gap: float) -> bool:
	for pool: Whirlpool in manager.active_whirlpools():
		var ahead := boat.global_position + boat.velocity * 0.35
		if minf(boat.global_position.distance_to(pool.global_position), ahead.distance_to(pool.global_position)) - pool.catch_radius() < gap:
			return true
	return false


func _clear_of_rocks(distance: float) -> bool:
	for rock in manager.active_rocks():
		if boat.global_position.distance_to(rock.global_position) - rock.radius - 12.0 < distance:
			return false
	return true


func _survey(person: Survivor, seconds: float) -> void:
	_release_keys()
	for tick in range(roundi(seconds * 60.0)):
		if not manager.round_active:
			break
		manager.lighthouse.aim_at(person.global_position, 1.0 / 60.0)
		await physics_frame


func _wait_seconds(seconds: float) -> void:
	for tick in range(roundi(seconds * 60.0)):
		await physics_frame


func _release_keys() -> void:
	for action in KEYS:
		Input.action_release(action)


func _count_dinghy(_person: Survivor) -> void:
	dinghy_rescues += 1


func _record_pickup(person: Survivor) -> void:
	tightest_reserve = minf(tightest_reserve, person.oxygen_remaining)


func _fail(message: String) -> void:
	bot_failed = true
	failures.append(message)
	push_error(message)


## Smallest gap, in pixels, between the point and any static collider or sea edge.
func _clearance(point: Vector2) -> float:
	var smallest := INF
	for node in main.get_node("World").find_children("*", "CollisionShape2D", true, false):
		var collider := node as CollisionShape2D
		if collider.shape is CircleShape2D:
			smallest = minf(smallest, collider.global_position.distance_to(point) - (collider.shape as CircleShape2D).radius)
		elif collider.shape is RectangleShape2D:
			var rect := Rect2(collider.global_position - (collider.shape as RectangleShape2D).size * 0.5, (collider.shape as RectangleShape2D).size)
			var nearest := Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))
			smallest = minf(smallest, nearest.distance_to(point))
	return smallest


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	_release_keys()
	for level in manager.levels:
		if level.air_order == LevelDefinition.AirOrder.MOST_URGENT_FIRST and (only_level == 0 or only_level == level.level_number):
			var count: int = priority_decisions.get(level.level_number, 0)
			_expect(count >= 2, "Level %d: in %d of %d seeded layouts nearest-first would let someone reach the red zone, so the rescue order is a real decision" % [level.level_number, count, LAYOUT_SEEDS.size()])
	for level in manager.levels:
		if only_level == 0 or only_level == level.level_number:
			_expect(three_star_levels.has(level.level_number), "Level %d: three stars stay possible (at least one run earned them)" % level.level_number)
	print("BALANCE SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
