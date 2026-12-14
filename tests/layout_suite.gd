extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/layout_suite.gd
## Phase 3/4 procedural world on the real scene: rocks, survivors and whirlpools are generated
## jointly from one seed for every attempt and checked on the live nodes.
##  1. SEEDS seeded layouts per level (1100 cases), each re-checked by LayoutValidator (counts,
##     colliders = art, geometry, collision-free routes around every pull, oxygen on real routes)
##     plus the counts and the source directly. Seeds 11, 44 and 55 are among them.
##  2. Same seed, same layout; different seeds, really different layouts (not a few pixels).
##  3. Defect 1 (Phase 2): Level 10 always has all its (two) live, drawn, pulling whirlpools.
##  4. Defect 2 (Phase 2): the whirlpool tip (Level 5, where whirlpools start) never covers a
##     survivor, an AIR readout, a red marker, the island, the harbor, the HUD or the chart's edge,
##     in SEEDS layouts and three states.
##  5. A new layout on the first start, a manual retry and a replay; a whirlpool only sends the
##     boat back to the pier (same sea, no life for an empty boat); physics follows the new rocks.
##  6. The Rescue Dinghy steers around this attempt's rocks.
## Fixtures are marked "(fixture)".

const SEEDS := 110
const NAMED_SEEDS := [11, 44, 55]

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager") as RescueGameManager
	boat = manager.boat
	_check_level_parameters()
	_check_all_levels()
	_check_level_ten_whirlpools()
	await _check_level_three_tip()
	await _check_lifecycle()
	await _check_dinghy()
	_finish()


# --- 0. Parameters -------------------------------------------------------------------------------

func _check_level_parameters() -> void:
	var whirlpools := [0, 0, 0, 0, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2]
	for index in range(manager.levels.size()):
		var level := manager.levels[index]
		_expect(level.rock_count == 8, "Level %d keeps its eight rocks" % level.level_number)
		_expect(level.whirlpool_count == whirlpools[index], "Level %d keeps its %d whirlpool(s) (Phase 2 counts)" % [level.level_number, whirlpools[index]])
	_expect(manager.rocks.size() == 8, "The scene has the eight rock nodes the layouts move")


# --- 1 and 2. Every level, many seeds ------------------------------------------------------------

func _check_all_levels() -> void:
	var total := 0
	var total_problems := 0
	for index in range(manager.levels.size()):
		var level := manager.levels[index]
		manager.load_level(index)
		var label := "Level %d" % level.level_number
		var sources := {}
		var problems: Array[String] = []
		var counts_ok := true
		var layouts: Array = []
		var variants := {}
		var radii := Vector2(INF, -INF)
		var slowest := 0.0
		for layout_seed in range(1, SEEDS + 1):
			manager.next_layout_seed = layout_seed
			var started := Time.get_ticks_usec()
			manager.prepare_round()
			slowest = maxf(slowest, (Time.get_ticks_usec() - started) / 1000.0)
			total += 1
			_expect_quiet(manager.layout_seed == layout_seed, "%s: the attempt reports its seed %d" % [label, layout_seed])
			sources[manager.hazard_layout_source] = int(sources.get(manager.hazard_layout_source, 0)) + 1
			counts_ok = counts_ok and manager.active_rocks().size() == level.rock_count and manager.active_whirlpools().size() == level.whirlpool_count
			# Checked again here (independently of the game's own debug check).
			for problem in LayoutValidator.check(manager):
				problems.append("seed %d: %s" % [layout_seed, problem])
			layouts.append(_layout(manager))
			for rock in manager.active_rocks():
				variants[rock.art_index()] = true
				radii = Vector2(minf(radii.x, rock.radius), maxf(radii.y, rock.radius))
		total_problems += problems.size()
		_expect(int(sources.get("random", 0)) == SEEDS, "%s: all %d seeded layouts are random, none fell back %s" % [label, SEEDS, str(sources)])
		_expect(counts_ok, "%s: every layout has exactly %d rocks and %d whirlpool(s)" % [label, level.rock_count, level.whirlpool_count])
		_expect(problems.is_empty(), "%s: LayoutValidator finds nothing wrong in %d layouts %s" % [label, SEEDS, str(problems.slice(0, 5))])
		_expect(variants.size() == GameArt.ROCKS.size() and radii.y - radii.x >= 8.0, "%s: all %d rock pictures and sizes %.0f-%.0f px are used" % [label, variants.size(), radii.x, radii.y])
		_expect(slowest < 3000.0, "%s: the slowest layout took %.0f ms to generate and check" % [label, slowest])
		_check_diversity(label, layouts)
		# Same seed, same sea; the named seeds too.
		var same := true
		for layout_seed in [7] + NAMED_SEEDS:
			manager.next_layout_seed = layout_seed
			manager.prepare_round()
			var first := _layout(manager)
			manager.next_layout_seed = layout_seed
			manager.prepare_round()
			same = same and str(first) == str(_layout(manager)) and str(first) == str(layouts[layout_seed - 1])
		_expect(same, "%s: a seed always gives exactly the same rocks, survivors, air and whirlpools" % label)
	_expect(total >= 1000 and total_problems == 0, "%d procedural layouts over ten levels, all valid" % total)


## Different seeds give different seas: no two of the layouts are the same, and on average a rock,
## a survivor or a whirlpool is somewhere else entirely (not shifted by a pixel or two).
func _check_diversity(label: String, layouts: Array) -> void:
	var seen := {}
	for layout: Dictionary in layouts:
		seen[str(layout["rocks"])] = true
	_expect(seen.size() == layouts.size(), "%s: %d different rock layouts in %d seeds" % [label, seen.size(), layouts.size()])
	for part in ["rocks", "survivors", "whirlpools"]:
		if (layouts[0][part] as Array).is_empty():
			continue
		var moved := 0.0
		var close := 0
		for index in range(1, layouts.size()):
			var shift := _set_shift(layouts[index - 1][part], layouts[index][part])
			moved += shift
			if shift < 10.0:
				close += 1 # A lone whirlpool can land near the last one by chance, rarely.
		moved /= layouts.size() - 1
		# Eight survivors share the chart more tightly, so each has less room to move between seeds.
		var least := 50.0 if part == "survivors" and (layouts[0][part] as Array).size() >= 8 else 60.0
		_expect(moved >= least and close <= ceili((layouts.size() - 1) * 0.02), "%s: %s move %.0f px on average between seeds; %d of %d seed pairs within 10 px" % [label, part, moved, close, layouts.size() - 1])


## Mean distance from each item of a to the nearest item of b.
func _set_shift(a: Array, b: Array) -> float:
	var sum := 0.0
	for item: Vector2 in a:
		var nearest := INF
		for other: Vector2 in b:
			nearest = minf(nearest, item.distance_to(other))
		sum += nearest
	return sum / maxf(a.size(), 1.0)


func _layout(source: RescueGameManager) -> Dictionary:
	var rocks: Array = []
	var shapes: Array = []
	for rock in source.active_rocks():
		rocks.append(rock.global_position)
		shapes.append([rock.radius, rock.art_index()])
	var people: Array = []
	var air: Array = []
	for person in source.survivors:
		people.append(person.global_position)
		air.append(person.oxygen_duration)
	var pools: Array = []
	for pool in source.active_whirlpools():
		pools.append(pool.global_position)
	return {"rocks": rocks, "shapes": shapes, "survivors": people, "air": air, "whirlpools": pools}


# --- 3. Defect 1: Level 10 always has all its whirlpools -----------------------------------------

func _check_level_ten_whirlpools() -> void:
	manager.load_level(9)
	var want := manager.level.whirlpool_count
	var seeds: Array = range(1, SEEDS + 1)
	var bad: Array[String] = []
	for layout_seed in seeds:
		manager.next_layout_seed = layout_seed
		manager.prepare_round()
		var pools := manager.active_whirlpools()
		var ok := pools.size() == want and manager.whirlpools.size() == want and manager.whirlpool_root.get_child_count() == want \
			and manager.hazard_layout_source == "random"
		for pool in manager.whirlpools:
			# A live node, drawn, running, and its pull registered with the boat and centred on its art.
			ok = ok and is_instance_valid(pool) and pool.is_inside_tree() and not pool.is_queued_for_deletion() \
				and pool.is_visible_in_tree() and pool.can_process() and boat.whirlpools.has(pool)
			for angle in [0.0, PI * 0.5, PI, PI * 1.5]:
				var probe := pool.global_position + Vector2.from_angle(angle) * pool.outer_radius() * 0.5
				var pull := boat.current_at(probe)
				ok = ok and pull.dot(pool.global_position - probe) > 0.0
			ok = ok and (pool.current_at(pool.global_position + Vector2(pool.outer_radius() + 5.0, 0)).length() < 0.5)
		var keep_out := WhirlpoolLayout.route_keep_out(pools)
		ok = ok and keep_out.size() == want and manager.dinghy.router.keep_out().size() == want
		if not ok:
			bad.append(str(layout_seed))
	_expect(bad.is_empty(), "Level 10: in all %d seeded layouts (11, 44 and 55 among them) all %d whirlpools are live, drawn, pulling towards their drawn centres and kept out of by every route (failed: %s)" % [seeds.size(), want, str(bad)])
	var source := FileAccess.get_file_as_string("res://scripts/game_manager.gd")
	_expect(not source.contains("\"reduced\""), "The two-whirlpool \"reduced\" mode is gone from the game manager")


# --- 4. Defect 2: the whirlpool tip (Level 5) covers nothing --------------------------------------

func _check_level_three_tip() -> void:
	var overlaps: Array[String] = []
	var shown := 0
	for layout_seed in range(1, SEEDS + 1):
		for state in ["start", "all found", "all found, red"]:
			main.call("_leave_level")
			manager.load_level(4)
			manager.next_layout_seed = layout_seed
			manager.start_round()
			if state != "start":
				for person in manager.survivors:
					person.discover()
					person.visible = true # (fixture) everyone found at once
					if state == "all found, red":
						person.oxygen_remaining = person.critical_seconds() * 0.5 # (fixture) red zone
						person.queue_redraw()
			main.call("_show_whirlpool_tip")
			var tip := main.get("_whirlpool_tip") as Control
			if tip == null or not tip.visible:
				overlaps.append("seed %d (%s): no tip shown" % [layout_seed, state])
				continue
			shown += 1
			var rect := tip.get_global_rect()
			for blocked in _tip_must_avoid():
				if rect.intersects(blocked[1]):
					overlaps.append("seed %d (%s): %s" % [layout_seed, state, blocked[0]])
			if not SurvivorLayout.SEA.encloses(rect):
				overlaps.append("seed %d (%s): off the chart" % [layout_seed, state])
			main.call("_hide_whirlpool_tip")
	_expect(shown == SEEDS * 3, "Level 5: the tip is shown in all %d layouts and states (%d), never hidden or postponed" % [SEEDS * 3, shown])
	_expect(overlaps.is_empty(), "Level 5: in %d layouts x 3 states the tip's whole panel covers no survivor, AIR readout, red marker, island, tower, label, harbor, HUD bar or banner, and stays on the chart %s" % [SEEDS, str(overlaps.slice(0, 6))])
	_expect(int(main.get("whirlpool_tip_deferrals")) == 0, "Level 5: the tip never had to wait for room")
	# It lets the mouse through (beam aim, dinghy clicks) and pauses with the game.
	main.call("_leave_level")
	manager.load_level(4)
	manager.next_layout_seed = 3
	manager.start_round()
	main.call("_show_whirlpool_tip")
	var tip := main.get("_whirlpool_tip") as Control
	var transparent := tip.mouse_filter == Control.MOUSE_FILTER_IGNORE
	for child in tip.find_children("*", "Control", true, false):
		transparent = transparent and (child as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE
	_expect(transparent, "Level 5: the tip and everything in it let the mouse through to the beam and the dinghy")
	var before: float = main.get("_whirlpool_tip_time")
	main.call("_toggle_pause")
	for frame in range(30):
		await process_frame
	var during: float = main.get("_whirlpool_tip_time")
	main.call("_toggle_pause")
	_expect(is_equal_approx(before, during), "Level 5: the tip's reading time stands still while paused")
	main.call("_hide_whirlpool_tip")


## [what, rect] pairs the tip must not touch.
func _tip_must_avoid() -> Array:
	var areas: Array = []
	for person in manager.survivors:
		areas.append(["survivor %02d" % person.survivor_id, person.painted_rect()])
		areas.append(["AIR readout %02d" % person.survivor_id, person.readout_rect()])
	areas.append(["island and tower", manager.lighthouse.art_rect()])
	areas.append(["lighthouse label", manager.lighthouse.label_rect()])
	areas.append(["harbor", Rect2(manager.harbor.global_position - Vector2(80, 80), Vector2(200, 160))])
	areas.append(["harbor sign", manager.harbor.sign_rect()])
	areas.append(["header", GameArt.HEADER_RECT])
	areas.append(["footer", Rect2(GameArt.HEADER_RECT.position.x, 582, GameArt.HEADER_RECT.size.x, 55)])
	areas.append(["banner", (main.get("_banner") as Control).get_global_rect()])
	var pool: Whirlpool = manager.whirlpools[0]
	var r := pool.outer_radius()
	areas.append(["whirlpool eye", Rect2(pool.global_position - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9)])
	return areas


# --- 5. Lifecycle ---------------------------------------------------------------------------------

func _check_lifecycle() -> void:
	main.call("_leave_level")
	manager.economy.reset_campaign()
	manager.load_level(8) # Level 9: rocks, two whirlpools
	main.set("_briefing_seen", true)
	var seen := {}
	main.call("_begin_level_intro")
	await _finish_intro()
	seen["first start"] = [manager.layout_seed, str(_layout(manager)["rocks"])]
	var old_rock: NavigationRock = manager.active_rocks()[0]
	var old_spot := old_rock.global_position
	main.call("_leave_level")
	main.call("_retry_round")
	await _finish_intro()
	seen["manual retry"] = [manager.layout_seed, str(_layout(manager)["rocks"])]
	# No stale collider: the old rock's spot is open water now unless a new rock happens to be there.
	# The hull put exactly on the old rock's centre overlaps something only if a new collider is there.
	var pose := boat.global_transform
	pose.origin = old_spot
	var blocked := boat.test_move(pose, Vector2(0.5, 0), null, 0.0)
	var occupied := manager.layout.clearance(old_spot) < 12.5
	_expect(blocked == occupied, "After the retry nothing solid is left where a rock used to be (clearance there %.0f px)" % manager.layout.clearance(old_spot))
	var now_rock: NavigationRock = manager.active_rocks()[0]
	pose.origin = now_rock.global_position - Vector2(now_rock.radius + 30.0, 0)
	_expect(boat.test_move(pose, Vector2(40, 0)), "The boat's physics meets the rock where it is drawn now")
	main.call("_leave_level")
	for number in range(1, 9):
		manager.economy.best_stars[number] = 3 # (fixture) Levels 1-8 won, so 9 is on the map
	main.call("_select_level", 9)
	await _finish_intro()
	seen["replay from the map"] = [manager.layout_seed, str(_layout(manager)["rocks"])]
	# A whirlpool only sends the (empty) boat back to the pier: no life lost, the same sea.
	var lives: int = main.call("lives_left")
	var sea_before: Array = [manager.layout_seed, str(_layout(manager)["rocks"])]
	var pool: Whirlpool = manager.active_whirlpools()[0]
	boat.global_position = pool.global_position + Vector2(18, 0) # (fixture) into the eye
	boat.velocity = Vector2.ZERO
	await _until(func() -> bool: return manager.sinking, 4.0)
	await _until(func() -> bool: return not manager.sinking and manager.round_active, 25.0)
	_expect(int(main.call("lives_left")) == lives and boat.global_position.distance_to(manager.boat_spawn) < 1.0,
		"The empty boat caught by a whirlpool is back at the pier, no life lost (%d -> %d)" % [lives, main.call("lives_left")])
	_expect(sea_before == [manager.layout_seed, str(_layout(manager)["rocks"])] and manager.layout_problems.is_empty() and LayoutValidator.check(manager).is_empty(),
		"The level goes on in the same, valid sea (no restart)")
	var seeds := {}
	var rocks := {}
	for key in seen:
		seeds[seen[key][0]] = true
		rocks[seen[key][1]] = true
	_expect(seeds.size() == 3 and rocks.size() == 3, "A new seed and new rocks on the first start, the retry and the replay %s" % str(seen.keys()))


# --- 6. The dinghy -------------------------------------------------------------------------------

func _check_dinghy() -> void:
	var trips := 0
	var touched := 0
	for layout_seed in [11, 44, 55, 66, 77]:
		main.call("_leave_level")
		manager.economy.reset_campaign()
		manager.economy.levels["dinghy"] = 1 # (fixture) owned
		manager.load_level(6)
		manager.next_layout_seed = layout_seed
		manager.start_round()
		main.call("_hide_whirlpool_tip")
		var target: Survivor = null
		for person in manager.survivors:
			if person.state == Survivor.State.ACTIVE and person.global_position.distance_to(manager.harbor.global_position) <= RescueDinghy.RANGE:
				target = person
		if target == null:
			continue
		target.discover()
		if not manager.dispatch_dinghy(target):
			continue
		trips += 1
		for tick in range(60 * 30):
			await physics_frame
			for rock in manager.active_rocks():
				if manager.dinghy.global_position.distance_to(rock.global_position) < rock.radius + 4.0:
					touched += 1
			if manager.dinghy.is_docked() and target.state != Survivor.State.ACTIVE:
				break
	_expect(trips >= 3 and touched == 0, "The Rescue Dinghy fetched survivors in %d random layouts without ever crossing a rock" % trips)


# --- helpers ------------------------------------------------------------------------------------

func _finish_intro() -> void:
	await _until(func() -> bool: return main.get("_intro_active") != true, 8.0)
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	await _until(func() -> bool: return main.get("_boat_delay") < 0.0 and main.get("_late_arrival") != true, 12.0)
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)
	for frame in range(2):
		await process_frame


func _until(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < roundi(seconds * 60.0):
		await process_frame
		frames += 1


## Counted, but printed only on failure (thousands of seed checks).
func _expect_quiet(condition: bool, description: String) -> void:
	checks += 1
	if not condition:
		failures.append(description)
		push_error("FAIL: " + description)


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	print("LAYOUT SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
