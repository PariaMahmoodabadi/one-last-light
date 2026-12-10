extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/engine_damage_suite.gd
## Phase 3: temporary engine damage on the real scene. The boat is steered into this attempt's
## real (random) rocks with the movement actions; nothing calls the damage code directly.
## Covers: Levels 1-7 unchanged, Levels 8-10 damaged by a hard rock hit only (not the chart's edge,
## the island, a soft touch), the 0.75 s feedback cooldown, no stacking, speed = base × upgrade ×
## 0.75 with the upgrade untouched, recovery on the next successful boat pickup only (not a refused
## E, a full boat, a discovery, a drowned survivor, the dinghy), the completion-safe harbor repair,
## resets (retry, sinking restart, new level), pause, the messages and the HUD indicator.
## Fixtures (teleporting the boat, granting tiers, draining air) are marked "(fixture)".

const KEYS := ["move_left", "move_right", "move_up", "move_down"]
const DIRECTIONS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1),
	Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(-1, -1)]
const RUN_UP := 100.0

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var messages: Array[String] = []
var hits: Array[float] = []
var damage_events: int = 0
var restore_events: Array[bool] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager") as RescueGameManager
	boat = manager.boat
	manager.notification.connect(func(text: String, _tone: String) -> void: messages.append(text))
	boat.rock_hit.connect(func(impact: float) -> void: hits.append(impact))
	manager.engine_damaged.connect(func() -> void: damage_events += 1)
	manager.engine_restored.connect(func(by_rescue: bool) -> void: restore_events.append(by_rescue))
	_check_level_settings()
	await _check_early_levels()
	await _check_damage_and_speed()
	await _check_soft_touch_and_cooldown()
	await _check_other_colliders()
	await _check_recovery_rules()
	await _check_completion_safe_repair()
	await _check_resets_and_pause()
	_finish()


# --- 1. Which levels ---------------------------------------------------------------------------

func _check_level_settings() -> void:
	for index in range(manager.levels.size()):
		var level := manager.levels[index]
		_expect(level.engine_damage == (index >= 7), "Level %d: engine damage %s" % [level.level_number, "on" if index >= 7 else "off"])
		_expect(is_equal_approx(level.engine_damage_speed, 0.75), "Level %d: a damaged engine gives 75%% of the upgraded speed" % level.level_number)
	_expect(boat.damage_min_impact > 0.0 and boat.damage_min_impact < boat.base_speed and is_equal_approx(RescueBoat.IMPACT_COOLDOWN, 0.75),
		"A hit needs %.0f px/s into the rock (the boat sails at %.0f), and hits are reported at most every 0.75 s" % [boat.damage_min_impact, boat.base_speed])


func _check_early_levels() -> void:
	for number in range(1, 8):
		await _start(number, 300 + number, 2)
		var before := boat.effective_speed()
		var hit := await _ram_rock()
		_expect(hit >= boat.damage_min_impact, "Level %d: the boat really hits a rock at full speed (%.0f px/s)" % [number, hit])
		_expect(not boat.engine_damaged and damage_events == 0 and is_equal_approx(boat.effective_speed(), before),
			"Level %d: rocks only block the boat; the engine keeps its full speed (%.0f px/s)" % [number, boat.effective_speed()])


# --- 2. Damage and speed -----------------------------------------------------------------------

func _check_damage_and_speed() -> void:
	for config in [[8, 0], [9, 1], [10, 2], [8, 2]]:
		var number: int = config[0]
		var engine: int = config[1]
		await _start(number, 400 + number * 10 + engine, engine)
		var label := "Level %d, Boat Engine %d/2" % [number, engine]
		var upgraded := boat.base_speed * (1.0 + engine * boat.speed_bonus_per_level)
		var full := await _top_speed()
		_expect(absf(full - upgraded) < 1.5, "%s: full speed %.1f px/s before any hit (expected %.1f)" % [label, full, upgraded])
		messages.clear()
		var hit := await _ram_rock()
		_expect(hit >= boat.damage_min_impact and boat.engine_damaged and damage_events == 1, "%s: a hard rock hit (%.0f px/s) damages the engine" % [label, hit])
		_expect("ENGINE DAMAGED! Speed reduced until your next rescue." in messages, "%s: the player reads ENGINE DAMAGED! Speed reduced until your next rescue." % label)
		_expect(is_equal_approx(boat.speed_multiplier, 1.0 + engine * boat.speed_bonus_per_level) and is_equal_approx(boat.base_speed, 100.0) and manager.economy.speed_level == engine,
			"%s: the engine upgrade and the base speed are untouched (multiplier %.2f)" % [label, boat.speed_multiplier])
		var slow := await _top_speed()
		_expect(absf(slow - upgraded * 0.75) < 1.5, "%s: damaged top speed %.1f px/s = 75%% of %.1f" % [label, slow, upgraded])
		await process_frame
		var header := main.get("_engine_label") as Label
		var title := main.get("_title_label") as Label
		_expect(header.visible and header.text == "ENGINE 75%" and not title.visible, "%s: the header shows ENGINE 75%% in place of the title" % label)
		_expect(header.get_global_rect().end.y < SurvivorLayout.SEA.position.y, "%s: the indicator sits in the header bar, never over the chart" % label)
		# A second hard hit while damaged changes nothing: no stacking.
		await _physics(1.0)
		var second := await _ram_rock()
		_expect(second >= boat.damage_min_impact and damage_events == 1 and absf(boat.effective_speed() - upgraded * 0.75) < 0.01,
			"%s: a second hit (%.0f px/s) does not stack: still 75%%, not 56%%" % [label, second])
		damage_events = 0


# --- 3. Soft touches and the cooldown ------------------------------------------------------------

func _check_soft_touch_and_cooldown() -> void:
	await _start(8, 801, 0)
	var setup := _ram_setup()
	var rock: NavigationRock = setup[0]
	var direction: Vector2 = setup[1]
	# (fixture) the boat right beside the rock, then it noses in from a standstill: a touch, not a hit.
	boat.global_position = rock.global_position - direction * (rock.radius + 12.0 + 0.5)
	boat.velocity = Vector2.ZERO
	await physics_frame
	hits.clear()
	_press(direction)
	await _physics(1.0)
	_release()
	_expect(boat.get_slide_collision_count() > 0 or boat.global_position.distance_to(rock.global_position) < rock.radius + 14.0,
		"Nosing into a rock from a standstill really touches it")
	_expect(hits.is_empty() and not boat.engine_damaged, "A soft touch (under %.0f px/s) does not damage the engine %s" % [boat.damage_min_impact, str(hits)])
	# Two hard hits 0.4 s apart: one report. Another after the cooldown: reported, still no stacking.
	hits.clear()
	await _ram_rock()
	var first_hits := hits.size()
	boat.global_position = rock.global_position - direction * (rock.radius + 12.0 + 30.0) # (fixture) straight back
	boat.velocity = Vector2.ZERO
	var started := Time.get_ticks_msec()
	await _drive(direction, 0.4)
	_expect(first_hits == 1 and hits.size() == 1, "A second hard hit inside 0.75 s gives no second report (%d)" % hits.size())
	await _physics(1.0)
	await _ram_rock()
	_expect(hits.size() == 2 and boat.engine_damaged and damage_events == 1, "After the cooldown a hit is reported again, and the damage still does not stack")
	damage_events = 0


# --- 4. Not rocks --------------------------------------------------------------------------------

func _check_other_colliders() -> void:
	await _start(9, 901, 2)
	# The chart's north edge, at full speed.
	var x := _open_column()
	boat.global_position = Vector2(x, SurvivorLayout.SEA.position.y + 12.0 + RUN_UP) # (fixture)
	boat.velocity = Vector2.ZERO
	await physics_frame
	await _drive(Vector2(0, -1), 2.0)
	# The north edge's collider is 12 px thick around y = 116: the hull (12 px) stops at y 134.
	_expect(boat.global_position.y < SurvivorLayout.SEA.position.y + 6.0 + 12.0 + 2.0, "The boat really runs into the chart's edge (y %.0f)" % boat.global_position.y)
	_expect(not boat.engine_damaged and damage_events == 0, "Hitting the chart's edge does not damage the engine")
	# The lighthouse island.
	var island := manager.lighthouse.get_node("IslandBody") as StaticBody2D
	var setup := _ram_setup_circle(island.global_position, 48.0)
	_expect(not setup.is_empty(), "Found a clear run-up to the island")
	if not setup.is_empty():
		boat.global_position = setup[0]
		boat.velocity = Vector2.ZERO
		await physics_frame
		await _drive(setup[1], 2.0)
		_expect(boat.global_position.distance_to(island.global_position) < 48.0 + 12.0 + 4.0, "The boat really runs into the island")
		_expect(not boat.engine_damaged and damage_events == 0, "Hitting the island does not damage the engine")
	# Survivors and the harbor are not colliders at all, and whirlpools only pull.
	var solid := 0
	for person in manager.survivors:
		solid += person.find_children("*", "CollisionShape2D", true, false).size()
	_expect(solid == 0 and manager.harbor.find_children("*", "CollisionShape2D", true, false).is_empty(), "Survivors and the harbor have no collider the boat could hit")


# --- 5. Recovery ---------------------------------------------------------------------------------

func _check_recovery_rules() -> void:
	await _start(8, 811, 0)
	boat.capacity = 1 # The starting boat: one seat.
	await _ram_rock()
	_expect(boat.engine_damaged, "Recovery checks start with a damaged engine")
	# E far from everyone.
	boat.global_position = _open_point() # (fixture)
	await physics_frame
	manager.try_interact()
	_expect(boat.engine_damaged, "E pressed out of anyone's reach does not repair the engine")
	# Discovering someone.
	var first := _survivor_in_water()
	first.discover()
	await physics_frame
	_expect(boat.engine_damaged, "Spotting a survivor does not repair the engine")
	# A survivor drowning.
	var victim := _survivor_in_water(first)
	victim.oxygen_remaining = 0.05 # (fixture)
	await _physics(0.2)
	_expect(victim.state == Survivor.State.LOST and boat.engine_damaged, "A survivor drowning does not repair the engine")
	await _until(func() -> bool: return not paused, 10.0) # The heart-break moment holds the game briefly.
	await _frames(2)
	_expect(not paused and manager.round_active and boat.engine_damaged, "After the heart-break moment the level goes on, still damaged")
	# The dinghy (owned as a fixture) bringing someone home does not count: it is not the boat's rescue.
	# A successful pickup repairs it, with the rescue message and the bubble.
	messages.clear()
	restore_events.clear()
	await _pick_up(first)
	_expect(first.state == Survivor.State.ON_BOAT and not boat.engine_damaged and restore_events == [true],
		"The next successful pickup (ACTIVE -> ON_BOAT) repairs the engine")
	_expect("ENGINE RESTORED! Rescue successful — full speed recovered." in messages, "The player reads ENGINE RESTORED! Rescue successful — full speed recovered.")
	var bubbles := main.get_node("World").find_children("*", "FloatingText", true, false)
	var said := bubbles.map(func(b: Node) -> String: return (b as FloatingText).text)
	_expect("Got you! ENGINE RESTORED!" in said, "The pickup bubble says the engine is restored too (%s)" % str(said))
	_expect(absf(boat.effective_speed() - boat.base_speed) < 0.01, "Full speed again: %.0f px/s" % boat.effective_speed())
	# Damaged again with the only seat taken: E beside someone is refused and repairs nothing.
	await _ram_rock()
	var other := _survivor_in_water()
	boat.global_position = other.global_position + Vector2(20, 0) # (fixture)
	await physics_frame
	manager.try_interact()
	_expect(boat.is_full() and other.state == Survivor.State.ACTIVE and boat.engine_damaged, "A refused pickup with every seat taken does not repair the engine")
	# Unloading at the harbor while others are still in the water does not repair it either.
	boat.global_position = manager.harbor.global_position # (fixture)
	await physics_frame
	manager.try_interact()
	_expect(boat.passengers.is_empty() and boat.engine_damaged, "Unloading while survivors are still in the water does not repair the engine")
	await _pick_up(other)
	_expect(not boat.engine_damaged, "The next rescue after that repairs it")
	# The Rescue Dinghy's pickup does not repair the boat's engine.
	await _ram_rock()
	manager.economy.levels["dinghy"] = 1 # (fixture)
	manager.apply_upgrades()
	var near := _survivor_in_water()
	if near != null:
		near.global_position = manager.harbor.global_position + Vector2(-200, 60) # (fixture) inside the dinghy's reach
		near.discover()
		var sent := manager.dispatch_dinghy(near)
		await _until(func() -> bool: return near.state != Survivor.State.ACTIVE, 12.0)
		_expect(sent and near.state != Survivor.State.ACTIVE and boat.engine_damaged, "The Rescue Dinghy taking someone does not repair the boat's engine")


func _check_completion_safe_repair() -> void:
	# Nobody left in the water and the engine damaged: the harbor crew repairs it at the drop-off.
	for number in [8, 10]:
		await _start(number, 820 + number, 0)
		boat.capacity = 10 # (fixture) room for everyone
		var everyone: Array = manager.survivors.filter(func(p: Survivor) -> bool: return p.state == Survivor.State.ACTIVE)
		for person: Survivor in everyone:
			await _pick_up(person)
		if number == 10:
			# Once the others are aboard the last signal goes up: someone is in the water again, so
			# the drop-off does not repair the engine; picking them up does.
			await _until(func() -> bool: return manager.active_count() == 1, 3.0)
			var flare := _survivor_in_water()
			_expect(flare != null and manager.level.survivors[manager.survivors.find(flare)].last_signal, "Level 10: the last signal went up once everyone else was aboard")
			await _ram_rock()
			boat.global_position = manager.harbor.global_position # (fixture)
			await physics_frame
			manager.try_interact()
			_expect(boat.engine_damaged, "Level 10: the drop-off with the last signal still out does not repair the engine")
			var fitted := SurvivorLayout.fit_signal_air(flare.base_oxygen, manager.harbor.global_position, flare.global_position, manager.harbor.global_position, boat.base_speed * 0.75, manager.level.search_seconds)
			_expect(flare.oxygen_duration >= fitted - 5.0, "Level 10: the last signal's air allows for a damaged engine (%.0f s)" % flare.oxygen_duration)
			await _pick_up(flare)
			_expect(not boat.engine_damaged and flare.state == Survivor.State.ON_BOAT, "Level 10: picking up the last signal repairs it")
			boat.global_position = manager.harbor.global_position # (fixture)
			await physics_frame
			manager.try_interact()
			_expect(manager.result == RescueGameManager.Result.VICTORY, "Level 10: and the level is won")
			continue
		await _ram_rock()
		_expect(boat.engine_damaged and manager.active_count() == 0, "Level %d: damaged with everyone aboard" % number)
		messages.clear()
		restore_events.clear()
		boat.global_position = manager.harbor.global_position # (fixture)
		await physics_frame
		manager.try_interact()
		_expect(not boat.engine_damaged and restore_events == [false], "Level %d: with nobody left to rescue, the drop-off repairs the engine (no deadlock)" % number)
		_expect("ENGINE RESTORED! Nobody left to rescue — the harbor crew fixed it." in messages, "Level %d: and says so" % number)
		_expect(manager.result == RescueGameManager.Result.VICTORY, "Level %d: and the level is won" % number)


# --- 6. Resets and pause ---------------------------------------------------------------------------

func _check_resets_and_pause() -> void:
	await _start(9, 931, 1)
	await _ram_rock()
	main.call("_toggle_pause")
	await _frames(3)
	_expect(get_root().get_tree().paused and boat.engine_damaged, "Pausing keeps the damage")
	main.call("_toggle_pause")
	await _frames(3)
	_expect(not paused and boat.engine_damaged and absf(boat.effective_speed() - 0.75 * 118.0) < 0.01, "Resuming keeps it too, at 75%% of the upgraded speed")
	manager.prepare_round()
	manager.start_round()
	_expect(not boat.engine_damaged and manager.economy.speed_level == 1 and is_equal_approx(boat.speed_multiplier, 1.18), "A manual retry starts with a sound engine; the upgrade stays")
	await _ram_rock()
	# Sinking in a whirlpool: the automatic restart repairs it.
	var pool: Whirlpool = manager.active_whirlpools()[0]
	boat.global_position = pool.global_position + Vector2(20, 0) # (fixture)
	boat.velocity = Vector2.ZERO
	await _until(func() -> bool: return manager.sinking, 4.0)
	await _until(func() -> bool: return not manager.sinking and manager.round_active, 20.0)
	_expect(manager.accidents == 1 and not boat.engine_damaged, "The automatic restart after a sinking starts with a sound engine")
	await _ram_rock()
	manager.load_level(9)
	_expect(not boat.engine_damaged, "A new level starts with a sound engine")
	_expect(not boat.engine_damage_armed, "Between attempts no rock can damage the engine")


# --- helpers ------------------------------------------------------------------------------------

func _start(number: int, layout_seed: int, engine: int) -> void:
	_release()
	main.call("_leave_level")
	manager.economy.reset_campaign()
	manager.economy.levels["engine"] = engine # (fixture) the tier, without buying it
	manager.load_level(number - 1)
	manager.next_layout_seed = layout_seed
	manager.start_round()
	main.call("_hide_whirlpool_tip")
	damage_events = 0
	hits.clear()
	await physics_frame


## A rock and a clear 8-way run-up to it: [rock, direction, start].
func _ram_setup() -> Array:
	for rock in manager.active_rocks():
		var found := _ram_setup_circle(rock.global_position, rock.radius)
		if not found.is_empty():
			return [rock, found[1], found[0]]
	return []


## [start, direction]: a start RUN_UP px from the circle's edge with open water all the way to it
## and no whirlpool pull on the way.
func _ram_setup_circle(centre: Vector2, radius: float) -> Array:
	for direction: Vector2 in DIRECTIONS:
		var unit := direction.normalized()
		var start := centre - unit * (radius + 12.0 + RUN_UP)
		if not SurvivorLayout.SEA.grow(-16.0).has_point(start) or manager.layout.clearance(start) < 20.0:
			continue
		var pose := boat.global_transform
		pose.origin = start
		if boat.test_move(pose, unit * (RUN_UP - 3.0)):
			continue
		var calm := true
		for pool in manager.active_whirlpools():
			for step in range(11):
				calm = calm and (start + unit * (RUN_UP + radius) * step / 10.0).distance_to(pool.global_position) > pool.outer_radius() + 14.0
		if calm:
			return [start, unit]
	return []


## Rams a rock of this attempt at full speed. Returns the impact the boat reported (0 if none).
func _ram_rock() -> float:
	var setup := _ram_setup()
	if setup.is_empty():
		_expect(false, "Found a rock with a clear run-up")
		return 0.0
	var before := hits.size()
	boat.global_position = setup[2] # (fixture)
	boat.velocity = Vector2.ZERO
	await physics_frame
	await _drive(setup[1], 2.5, func() -> bool: return hits.size() > before)
	return hits[hits.size() - 1] if hits.size() > before else 0.0


func _top_speed() -> float:
	var spot := _open_run()
	boat.global_position = spot[0] # (fixture)
	boat.velocity = Vector2.ZERO
	await physics_frame
	var top := 0.0
	_press(spot[1])
	for tick in range(70):
		await physics_frame
		if tick > 40:
			top = maxf(top, boat.velocity.length())
	_release()
	await _physics(0.6)
	return top


## A point with 150 px of calm open water ahead in some 8-way direction: [start, direction].
func _open_run() -> Array:
	for y in range(160, 540, 20):
		for x in range(80, 1080, 20):
			var start := Vector2(x, y)
			if manager.layout.clearance(start) < 30.0:
				continue
			for direction: Vector2 in DIRECTIONS:
				var unit := direction.normalized()
				var pose := boat.global_transform
				pose.origin = start
				if not SurvivorLayout.SEA.grow(-20.0).has_point(start + unit * 150.0) or boat.test_move(pose, unit * 150.0):
					continue
				var calm := true
				for pool in manager.active_whirlpools():
					for step in range(6):
						calm = calm and (start + unit * 150.0 * step / 5.0).distance_to(pool.global_position) > pool.outer_radius() + 20.0
				if calm:
					return [start, unit]
	return [Vector2(576, 500), Vector2.RIGHT]


func _open_point() -> Vector2:
	return _open_run()[0]


func _open_column() -> float:
	for x in range(100, 1000, 10):
		var start := Vector2(x, SurvivorLayout.SEA.position.y + 12.0 + RUN_UP)
		var pose := boat.global_transform
		pose.origin = start
		var calm := manager.layout.clearance(start) > 20.0 and not boat.test_move(pose, Vector2(0, -(RUN_UP - 4.0)))
		for pool in manager.active_whirlpools():
			calm = calm and absf(pool.global_position.x - x) > pool.outer_radius() + 20.0
		if calm:
			return x
	return 576.0


func _survivor_in_water(not_this: Survivor = null) -> Survivor:
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE and person != not_this:
			return person
	return null


func _pick_up(person: Survivor) -> void:
	boat.global_position = person.global_position + Vector2(20, 0) # (fixture)
	boat.velocity = Vector2.ZERO
	await physics_frame
	manager.try_interact()
	await physics_frame


func _drive(direction: Vector2, seconds: float, done: Callable = Callable()) -> void:
	_press(direction)
	for tick in range(roundi(seconds * 60.0)):
		await physics_frame
		if done.is_valid() and done.call():
			break
	_release()
	await physics_frame


func _press(direction: Vector2) -> void:
	_release()
	var strengths := [-direction.x, direction.x, -direction.y, direction.y]
	for index in range(KEYS.size()):
		if strengths[index] > 0.38:
			Input.action_press(KEYS[index])


func _release() -> void:
	for action in KEYS:
		Input.action_release(action)


func _physics(seconds: float) -> void:
	for tick in range(roundi(seconds * 60.0)):
		await physics_frame


func _frames(count: int) -> void:
	for frame in range(count):
		await process_frame


func _until(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < roundi(seconds * 60.0):
		await process_frame
		frames += 1


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	_release()
	print("ENGINE DAMAGE SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
