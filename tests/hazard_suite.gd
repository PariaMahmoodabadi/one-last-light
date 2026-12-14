extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/hazard_suite.gd
## Whirlpools (Phase 2) on the real scene: which levels have them and how many, the artwork and its
## match with the pull, the current (outside, inside, smooth, escapable, frame-rate independent,
## with and without engine upgrades), sinking and lives (one life per accident, automatic restart
## with the lives left, GAME LOST on the last one, nothing counted as drowned), the restart's clean
## state, fair placement over many seeded layouts and the fallback, the Rescue Dinghy's way around,
## pause, the boost, and no leaks or duplicate signals across retries.
## The boat is steered with the real movement actions; fixtures are marked "(fixture)".

const KEYS := ["move_left", "move_right", "move_up", "move_down"]
const COUNTS := [0, 0, 0, 0, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2]
const LAYOUT_SEEDS := 30

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var heart_break: HeartBreak
var sinking_events: int = 0
var sank_events: Array[int] = []
var lost_events: int = 0
var ended_events: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager") as RescueGameManager
	boat = manager.boat
	heart_break = main.get("_heart_break") as HeartBreak
	manager.boat_sinking.connect(func(_w: Whirlpool) -> void: sinking_events += 1)
	manager.boat_sank.connect(func(drowned: int) -> void: sank_events.append(drowned))
	manager.survivor_lost.connect(func(_s: Survivor) -> void: lost_events += 1)
	manager.round_ended.connect(func() -> void: ended_events += 1)
	_check_activation()
	await _check_art()
	_check_pull_field()
	await _check_attraction()
	await _check_frame_rate()
	await _check_whirlpool_return()
	await _check_game_lost_and_retry()
	await _check_full_boat_lost()
	await _check_victory_after_accident()
	await _check_pause_and_boost()
	await _check_dinghy()
	_check_layout_safety()
	_check_fallback_layouts()
	await _check_no_leaks()
	_finish()


# --- 1. Which levels, how many -----------------------------------------------------------------

func _check_activation() -> void:
	for index in range(manager.levels.size()):
		var level := manager.levels[index]
		manager.load_level(index)
		var label := "Level %d" % level.level_number
		_expect(level.whirlpool_count == COUNTS[index] and manager.whirlpools.size() == COUNTS[index] and manager.whirlpool_root.get_child_count() == COUNTS[index],
			"%s has %d whirlpool(s)" % [label, COUNTS[index]])
		_expect(boat.whirlpools.size() == COUNTS[index], "%s: the boat feels exactly those" % label)
		_expect(level.whirlpool_intro == (index == 4), "%s: %s" % [label, "introduces the whirlpools" if index == 4 else "no whirlpool introduction"])
		if level.whirlpool_count > 0:
			_expect(level.whirlpool_strength >= 0.7 and level.whirlpool_strength <= 1.2, "%s: strength %.2f stays between 0.7 and 1.2" % [label, level.whirlpool_strength])
			_expect(level.whirlpool_fallback.size() == level.whirlpool_count, "%s: a fallback spot for every whirlpool" % label)
	_expect(manager.levels[4].whirlpool_strength <= manager.levels[5].whirlpool_strength and manager.levels[4].whirlpool_strength == _min_strength(),
		"Level 5, the introduction, has the gentlest whirlpool")


func _min_strength() -> float:
	var weakest := INF
	for level in manager.levels:
		if level.whirlpool_count > 0:
			weakest = minf(weakest, level.whirlpool_strength)
	return weakest


# --- 2. Artwork --------------------------------------------------------------------------------

func _check_art() -> void:
	manager.load_level(4)
	var pool: Whirlpool = manager.whirlpools[0]
	_expect(GameArt.WHIRLPOOL_STREAKS.resource_path.ends_with("hazards/whirlpool_02.png") and GameArt.WHIRLPOOL_BODY.resource_path.ends_with("hazards/whirlpool_01.png"),
		"The whirlpool draws the supplied HUrricane02 (streaks) and HUrricane01 (body) artwork")
	var drawn_eye := GameArt.WHIRLPOOL_STREAKS_EYE_RADIUS * pool.outer_radius() / GameArt.WHIRLPOOL_STREAKS_REACH
	_expect(absf(drawn_eye - pool.eye_radius()) < 1.0, "The art's dark eye is drawn the size of the sinking core (%.1f px vs %.1f px)" % [drawn_eye, pool.eye_radius()])
	var body_eye := GameArt.WHIRLPOOL_BODY_EYE_RADIUS * pool.eye_radius() / GameArt.WHIRLPOOL_BODY_EYE_RADIUS
	_expect(is_equal_approx(body_eye, pool.eye_radius()), "The faster body layer's eye matches the core too")
	_expect(GameArt.WHIRLPOOL_STREAKS.get_image().has_mipmaps() and GameArt.WHIRLPOOL_BODY.get_image().has_mipmaps(), "Both textures have mipmaps (drawn smaller than their source)")
	_expect(main.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS and pool.texture_filter == CanvasItem.TEXTURE_FILTER_PARENT_NODE,
		"Whirlpools inherit the scene's smooth mipmap filtering")
	var clip := manager.whirlpool_root.get_parent() as Control
	_expect(clip != null and clip.clip_contents and clip.get_global_rect() == SurvivorLayout.SEA and clip.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Whirlpools are clipped to the chart (no streaks over the dimmed border) and let every click through")
	_expect(pool.global_position == manager.whirlpool_root.to_global(pool.position) and manager.whirlpool_root.global_position == Vector2.ZERO,
		"The clip changes no coordinates: whirlpool positions are world positions")
	var spin_before: float = pool.get("_spin")
	await _frames(30)
	var turned := fposmod(float(pool.get("_spin")) - spin_before, TAU)
	_expect(absf(turned - pool.spin_speed * 0.5) < 0.05, "It turns continuously: %.2f rad in 0.5 s at %.1f rad/s" % [turned, pool.spin_speed])
	# Night: the whirlpools stay readable without the beam.
	manager.load_level(8)
	manager.start_round()
	await _frames(5)
	var shade := manager.whirlpool_root.modulate
	_expect(shade.v >= 0.7, "At night (Level 9) the whirlpools are shaded less than the rocks and stay visible (brightness %.2f)" % shade.v)
	main.call("_leave_level")


# --- 3. The current as a field -----------------------------------------------------------------

func _check_pull_field() -> void:
	manager.load_level(4)
	var pool: Whirlpool = manager.whirlpools[0]
	pool.global_position = Vector2(500, 300)
	var outer := pool.outer_radius()
	_expect(pool.current_at(pool.global_position + Vector2(outer + 1.0, 0)) == Vector2.ZERO, "No current outside the attraction radius")
	_expect(pool.current_at(pool.global_position + Vector2(outer - 0.5, 0)).length() < 0.5, "Next to nothing right inside its edge: no jolt on entering")
	var monotonic := true
	var smooth := true
	var previous := 0.0
	var steepest := 0.0
	var inward := true
	var swirl_matches := true
	for step in range(0, int(outer - pool.eye_radius()) + 1):
		var distance := outer - step
		var point := pool.global_position + Vector2.from_angle(0.7) * distance
		var flow := pool.current_at(point)
		var speed := flow.length()
		monotonic = monotonic and speed >= previous - 0.0001
		steepest = maxf(steepest, speed - previous)
		previous = speed
		var to_centre := (pool.global_position - point).normalized()
		inward = inward and flow.dot(to_centre) >= 0.0
		# A point of the artwork at offset r turns along SPIN_DIRECTION × (-r.y, r.x) (y points down).
		var offset := point - pool.global_position
		var art_turn := Vector2(-offset.y, offset.x) * Whirlpool.SPIN_DIRECTION
		swirl_matches = swirl_matches and (speed < 0.01 or flow.dot(art_turn) > 0.0)
	smooth = steepest < 2.5
	_expect(monotonic, "The pull grows steadily towards the centre")
	_expect(smooth, "Smoothly: never more than 2.5 px/s stronger per pixel (steepest %.2f)" % steepest)
	_expect(inward, "It always pulls inward")
	_expect(swirl_matches, "Its swirl turns the same way as the artwork")
	for level in manager.levels:
		if level.whirlpool_count == 0:
			continue
		pool.strength = level.whirlpool_strength
		var strongest := 0.0
		for distance in range(int(pool.eye_radius()), int(outer)):
			strongest = maxf(strongest, pool.current_at(pool.global_position + Vector2(distance, 0)).length())
		_expect(strongest < boat.base_speed * 0.9, "Level %d: the strongest current (%.0f px/s) stays below the starting boat's %.0f px/s, so it can always sail out" % [level.level_number, strongest, boat.base_speed])
	pool.strength = manager.levels[3].whirlpool_strength


# --- 4. The current on the real boat -----------------------------------------------------------

func _check_attraction() -> void:
	await _start_plain(5, 7)
	var pool: Whirlpool = manager.whirlpools[0]
	var out_dir := _open_direction(pool)
	# Outside: unaffected.
	_park(pool, out_dir, pool.outer_radius() + 20.0)
	var start := boat.global_position
	await _physics(2.0)
	_expect(start.distance_to(boat.global_position) < 0.5 and not pool.pulling, "A boat stopped outside the pull stays put (moved %.2f px in 2 s)" % start.distance_to(boat.global_position))
	# Inside: carried in, smoothly.
	_park(pool, out_dir, 80.0)
	var biggest_step := 0.0
	var last := _distance(pool)
	for frame in range(60):
		await physics_frame
		biggest_step = maxf(biggest_step, absf(last - _distance(pool)))
		last = _distance(pool)
	_expect(_distance(pool) < 80.0 - 8.0 and pool.pulling and boat.drift.length() > 0.0, "Inside the pull a stopped boat drifts in (80 → %.0f px in 1 s) and the ring lights up" % _distance(pool))
	_expect(biggest_step < 1.6, "No jump: at most %.2f px per frame" % biggest_step)
	# Reaction time from the edge, at every level's strength: a passive boat takes a while to sink.
	for level in manager.levels:
		if level.whirlpool_count == 0:
			continue
		await _start_plain(5, 7)
		pool = manager.whirlpools[0]
		pool.strength = level.whirlpool_strength # (fixture) this level's strength on the Level 5 whirlpool
		# A stopped boat at 80% of the pull radius (inside the dashed ring) drifts in over a couple
		# of seconds: long enough to react. Right at the edge the pull is too faint to carry it in at all.
		var away := _open_direction(pool)
		_park(pool, away, pool.outer_radius() * 0.8)
		var seconds := 0.0
		while not manager.sinking and seconds < 20.0:
			await physics_frame
			seconds += 1.0 / 60.0
		# Levels 11-15 pull harder on purpose, but a stopped boat still takes over a second to sink.
		var least := 1.5 if level.level_number <= 10 else 1.25
		_expect(manager.sinking and seconds >= least, "Level %d strength: a stopped boat at 80%% of the pull radius sinks after %.1f s, not at once (at least %.2f s)" % [level.level_number, seconds, least])
		main.call("_leave_level")
		# The same boat, steered out after a full second of doing nothing, gets away.
		await _start_plain(5, 7)
		pool = manager.whirlpools[0]
		pool.strength = level.whirlpool_strength
		_park(pool, away, pool.outer_radius() * 0.8)
		await _physics(1.0)
		var late := await _hold_until_out(pool, away, 8.0)
		_expect(late > 0.0 and manager.accidents == 0, "Level %d strength: reacting 1 s late with the starting boat still escapes (in %.1f s)" % [level.level_number, late])
		main.call("_leave_level")
	# Escape with the starting boat, from deep inside, at the strongest level strength.
	for engine in [0, 2]:
		for depth in [60.0, 30.0]:
			await _start_plain(5, 7, engine)
			pool = manager.whirlpools[0]
			pool.strength = 1.0 # (fixture) stronger than any level
			var away := _open_direction(pool)
			_park(pool, away, depth)
			var escaped_after := await _hold_until_out(pool, away, 6.0)
			_expect(escaped_after > 0.0 and not manager.sinking and manager.accidents == 0,
				"Engine %d/2: from %.0f px, steering straight out at once escapes in %.1f s" % [engine, depth, escaped_after])
			main.call("_leave_level")
	# The engine helps but changes nothing about the water.
	await _start_plain(5, 7, 0)
	pool = manager.whirlpools[0]
	var away0 := _open_direction(pool)
	var probe := pool.global_position + away0 * 50.0
	var drift_plain := boat.current_at(probe)
	_park(pool, away0, 50.0)
	var slow := await _hold_until_out(pool, away0, 6.0)
	main.call("_leave_level")
	await _start_plain(5, 7, 2)
	pool = manager.whirlpools[0]
	var drift_fast := boat.current_at(probe)
	_park(pool, away0, 50.0)
	var fast := await _hold_until_out(pool, away0, 6.0)
	_expect(drift_plain.is_equal_approx(drift_fast), "The current does not depend on the engine")
	_expect(fast > 0.0 and slow > 0.0 and fast < slow, "Engine 2/2 escapes sooner than the starting engine (%.2f s vs %.2f s), and neither needs it" % [fast, slow])
	# Steering stays responsive inside the pull: a sideways key moves the boat sideways.
	_park(pool, away0, 70.0)
	var side := away0.orthogonal()
	var before := boat.global_position
	await _hold(side, 0.5)
	_expect((boat.global_position - before).dot(side) > 30.0, "Steering still answers in the pull: %.0f px sideways in 0.5 s" % (boat.global_position - before).dot(side))
	main.call("_leave_level")


# --- 5. Frame-rate independence ----------------------------------------------------------------

func _check_frame_rate() -> void:
	var ends: Array[float] = []
	for rate in [30, 60, 120]:
		await _start_plain(5, 7)
		var pool: Whirlpool = manager.whirlpools[0]
		Engine.physics_ticks_per_second = rate
		_park(pool, _open_direction(pool), 85.0)
		for tick in range(rate): # one second of physics at this rate
			await physics_frame
		ends.append(_distance(pool))
		Engine.physics_ticks_per_second = 60
		main.call("_leave_level")
	_expect(absf(ends[0] - ends[1]) < 3.0 and absf(ends[2] - ends[1]) < 3.0,
		"The same drift at 30, 60 and 120 physics ticks per second (%.1f, %.1f, %.1f px after 1 s)" % [ends[0], ends[1], ends[2]])


# --- 6. Caught by a whirlpool: back to the pier, passengers drown ------------------------------

func _check_whirlpool_return() -> void:
	_reset_counts()
	manager.economy.reset_campaign()
	manager.economy.points = 777 # (fixture) a bank and a record that must survive the accident
	manager.economy.best_stars[2] = 3
	manager.economy.levels["capacity"] = 1
	await _launch(5, 7)
	_expect(main.call("lives_left") == 3 and manager.lives_left() == 3, "Level 5 starts with three lives")
	var tip := main.get("_whirlpool_tip") as Control
	_expect(tip != null and tip.visible and _tip_text(tip).contains("WATCH OUT! WHIRLPOOLS PULL YOUR BOAT IN!") and _tip_text(tip).contains("back to the pier"),
		"Level 5: once the boat can move, a short tip explains the whirlpool")
	var tip_rect := tip.get_global_rect() if tip != null else Rect2()
	_expect(Rect2(24, 116, 1104, 452).encloses(tip_rect), "The tip sits on the chart")
	_expect(not get_root().get_tree().paused and manager.round_active, "The tip does not stop the game")
	var passenger := _board_one()
	_expect(passenger != null and boat.passengers.size() == 1, "(setup) one survivor aboard")
	var watcher: Survivor = null
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE:
			watcher = person
			break
	var pool: Whirlpool = manager.whirlpools[0]
	_park(pool, _open_direction(pool), 26.0)
	await _until(func() -> bool: return manager.sinking, 5.0)
	_expect(sinking_events == 1 and manager.sinking and manager.round_active and not boat.controls_enabled and boat.sinking,
		"Reaching the eye: the boat spins with its controls off, the level keeps running")
	var air := watcher.oxygen_remaining
	for frame in range(10):
		manager._physics_process(1.0 / 60.0) # (fixture) the core check again and again while caught
		await physics_frame
	_expect(sinking_events == 1, "Staying in the eye does not start a second spin")
	_expect(watcher.oxygen_remaining < air, "The others' oxygen keeps running meanwhile (the lost time is the penalty)")
	await _until(func() -> bool: return not sank_events.is_empty(), 3.0)
	_expect(sank_events == [1] and boat.global_position.distance_to(manager.boat_spawn) < 1.0 and boat.passengers.is_empty() and boat.controls_enabled and not boat.sinking,
		"Then the boat is back at its starting pier, empty and under control")
	_expect(passenger.state == Survivor.State.LOST and lost_events == 1 and manager.lost_count == 1 and manager.lost_ids == [passenger.survivor_id],
		"The survivor who was aboard fell in and drowned")
	_expect(manager.lives_left() == 2 and main.call("lives_left") == 2 and manager.accidents == 0, "That costs exactly one life (one per drowned passenger, none for the boat)")
	_expect(heart_break.is_playing() and _heart_break_text().contains("drowned in the whirlpool"), "The heart-break says what happened: %s" % _heart_break_text())
	_expect(manager.round_active and main.get("_intro_active") != true and manager.level_number == 5 and ended_events == 0,
		"The level is not restarted: play goes on from the pier")
	_expect(manager.economy.points == 777 and int(manager.economy.best_stars.get(2, 0)) == 3 and boat.capacity == 2,
		"Light Points, records and upgrades are untouched")
	await _until(func() -> bool: return not heart_break.is_playing(), 6.0)
	await _frames(2)

	# The same with an empty boat: back to the pier, no life lost.
	_reset_counts()
	_park(pool, _open_direction(pool), 26.0)
	await _until(func() -> bool: return not sank_events.is_empty(), 6.0)
	_expect(sank_events == [0] and lost_events == 0 and manager.lives_left() == 2 and manager.round_active and boat.global_position.distance_to(manager.boat_spawn) < 1.0,
		"An empty boat caught by the whirlpool only goes back to the pier: no life lost")
	_expect(not heart_break.is_playing(), "No heart breaks for an empty boat")


func _check_game_lost_and_retry() -> void:
	# Continues in Level 5 with two lives left: one more passenger lost costs a life, the next ends the level.
	var pool: Whirlpool = manager.whirlpools[0]
	_reset_counts()
	_board_one()
	_park(pool, _open_direction(pool), 24.0)
	await _until(func() -> bool: return not sank_events.is_empty(), 6.0)
	_expect(sank_events == [1] and manager.lives_left() == 1 and manager.round_active, "(setup) a second passenger lost: one life left")
	await _until(func() -> bool: return not heart_break.is_playing(), 6.0)
	await _frames(2)
	_reset_counts()
	var passenger := _board_one()
	_expect(passenger != null, "(setup) another survivor aboard")
	_park(pool, _open_direction(pool), 24.0)
	await _until(func() -> bool: return not sank_events.is_empty(), 6.0)
	_expect(sank_events == [1] and manager.result == RescueGameManager.Result.SURVIVOR_LOST and manager.lives_left() == 0 and _visible_hearts() == 0,
		"Drowning the passenger takes the last life: the level is lost")
	_expect(ended_events == 1 and not manager.can_shop(), "The round ends once, with no shop")
	await _until(func() -> bool: return not heart_break.is_playing() and main.get("_menu") != null, 6.0)
	_expect(_menu_contains("GAME LOST") and _menu_contains("RETRY LEVEL 5"), "After the heart-break: GAME LOST and RETRY")
	var retry := (main.get("_menu") as Control).find_child("ReplayButton", true, false) as Button if main.get("_menu") != null else null
	_expect(retry != null, "(setup) the retry button")
	if retry != null:
		retry.pressed.emit()
		await _finish_intro()
		_expect(manager.round_active and manager.lives_left() == 3 and _visible_hearts() == 3, "RETRY is a fresh attempt: all three lives are back")
	main.call("_leave_level")


func _check_full_boat_lost() -> void:
	# Level 5 (three lives) with three seats: a full boat in the whirlpool drowns all three.
	_reset_counts()
	manager.economy.reset_campaign()
	manager.economy.levels["capacity"] = 2
	await _launch(5, 5)
	_expect(manager.lives_left() == 3 and boat.capacity == 3, "Level 5 starts with three lives and three seats")
	for seat in range(3):
		_board_one()
	_expect(boat.passengers.size() == 3, "(setup) three survivors aboard")
	await _sink_once()
	await _frames(2)
	_expect(lost_events == 3 and manager.lost_count == 3 and manager.result == RescueGameManager.Result.SURVIVOR_LOST and ended_events == 1,
		"All three drown: three lives at once, and the level is lost")
	await _until(func() -> bool: return main.get("_menu") != null and not heart_break.is_playing(), 6.0)
	main.call("_leave_level")


func _check_victory_after_accident() -> void:
	_reset_counts()
	manager.economy.reset_campaign()
	await _launch(6, 11)
	await _sink_once()
	_expect(manager.round_active and manager.lives_left() == 3 and lost_events == 0, "Level 6: the empty boat is back at the pier, all lives kept")
	var points_before := manager.economy.points
	_deliver_everyone()
	_expect(manager.result == RescueGameManager.Result.VICTORY, "A level can still be won after the whirlpool caught the boat")
	_expect(manager.economy.points - points_before == manager.level_points and manager.level_points > 0,
		"The win pays once, as usual")
	await _until(func() -> bool: return main.get("_menu") != null, 3.0)
	main.call("_leave_level")


## Steers onto the first survivor in the water and takes them aboard (null if the boat is full).
func _board_one() -> Survivor:
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE:
			boat.global_position = person.global_position
			person.discover()
			manager.try_interact()
			if person.state == Survivor.State.ON_BOAT:
				return person
	return null


# --- 7. Pause, boost, beam ---------------------------------------------------------------------

func _check_pause_and_boost() -> void:
	_reset_counts()
	manager.economy.reset_campaign()
	manager.economy.levels["boost"] = 1 # (fixture) an Oxygen Boost pack owned
	manager.economy.boost_charges = 3
	await _launch(6, 13)
	_expect(manager.arm_boost() and manager.economy.boost_charges == 2, "The + adds one of the three charges to the level")
	var pool: Whirlpool = manager.whirlpools[0]
	_park(pool, _open_direction(pool), 60.0)
	await _physics(0.2)
	main.call("_toggle_pause")
	var held := boat.global_position
	await _physics(1.0)
	_expect(main.get("_paused") == true and held.distance_to(boat.global_position) < 0.01, "Paused inside the pull, the boat does not move")
	main.call("_toggle_pause")
	_park(pool, _open_direction(pool), pool.outer_radius() + 40.0)
	var someone: Survivor = null
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE:
			someone = person
			break
	var air := someone.oxygen_remaining
	_expect(manager.activate_boost() and someone.oxygen_remaining > air + 14.0, "The Oxygen Boost still gives +15 s in a level with whirlpools")
	manager.lighthouse.point_at(someone.global_position)
	_expect(manager.lighthouse.is_illuminated(someone.global_position), "The beam still lights survivors in a level with whirlpools")
	main.call("_leave_level")


# --- 8. Rescue Dinghy --------------------------------------------------------------------------

func _check_dinghy() -> void:
	_reset_counts()
	manager.economy.reset_campaign()
	manager.economy.levels["dinghy"] = 1
	await _launch(7, 3)
	var dinghy := manager.dinghy
	dinghy.reset() # (fixture) back at the dock: it may have set out on its own; no frame passes before the dispatch below
	var target: Survivor = null
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE and person.global_position.distance_to(manager.harbor.global_position) <= RescueDinghy.RANGE:
			target = person
			break
	if target == null:
		target = manager.survivors[0]
		target.global_position = manager.harbor.global_position + Vector2(-240, 60) # (fixture) someone in reach
	for person in manager.survivors:
		person.oxygen_remaining = 400.0 # (fixture) nobody drowns during the trip
	# (fixture) a whirlpool right across the dinghy's straight line.
	var pool: Whirlpool = manager.whirlpools[0]
	pool.global_position = dinghy.global_position.lerp(target.global_position, 0.5)
	manager.dinghy.router.set_keep_out(WhirlpoolLayout.route_keep_out(manager.active_whirlpools()))
	boat.global_position = manager.boat_spawn
	target.discover()
	_expect(manager.dispatch_dinghy(target), "(setup) the dinghy is sent past the whirlpool")
	var closest := INF
	var largest_step := 0.0
	var last := dinghy.global_position
	var guard := 0
	while not dinghy.is_docked() and guard < 60 * 40:
		await physics_frame
		guard += 1
		closest = minf(closest, dinghy.global_position.distance_to(pool.global_position))
		largest_step = maxf(largest_step, last.distance_to(dinghy.global_position))
		last = dinghy.global_position
	_expect(dinghy.is_docked() and target.state == Survivor.State.DELIVERED, "It fetches the survivor and comes home")
	_expect(closest >= pool.outer_radius(), "It sails around the whirlpool, never into its pull (closest %.0f px, pull %.0f px)" % [closest, pool.outer_radius()])
	_expect(largest_step <= RescueDinghy.SPEED / 60.0 + 0.01, "The current never moves it: its steps never exceed its own speed")
	_expect(manager.accidents == 0 and sinking_events == 0, "It never sinks the boat or costs a life")
	main.call("_leave_level")


# --- 9. Fair placement -------------------------------------------------------------------------

func _check_layout_safety() -> void:
	var harbor := manager.harbor.global_position
	var arrival: PackedVector2Array = main.call("_arrival_points")
	for index in range(2, manager.levels.size()):
		var level := manager.levels[index]
		manager.load_level(index)
		var label := "Level %d" % level.level_number
		var sources := {}
		var rules := true
		var fair := true
		var problems: Array[String] = []
		for layout_seed in range(1, LAYOUT_SEEDS + 1):
			manager.layout.rng.seed = layout_seed
			manager.prepare_round()
			sources[manager.hazard_layout_source] = int(sources.get(manager.hazard_layout_source, 0)) + 1
			var active := manager.active_whirlpools()
			var people: Array = []
			for person in manager.survivors:
				people.append(person.global_position)
			for a in range(active.size()):
				var pool: Whirlpool = active[a]
				var spot := pool.global_position
				var ok := spot.distance_to(harbor) >= WhirlpoolLayout.HARBOR_GAP \
					and manager.layout.clearance(spot) >= WhirlpoolLayout.ROCK_CLEARANCE \
					and SurvivorLayout.SEA.grow(-WhirlpoolLayout.EDGE_INSET).has_point(spot) \
					and spot.distance_to(manager.boat_spawn) > pool.outer_radius() + 40.0
				for person: Vector2 in people:
					ok = ok and person.distance_to(spot) >= pool.outer_radius() + WhirlpoolLayout.SURVIVOR_MARGIN
				for b in range(a + 1, active.size()):
					ok = ok and spot.distance_to(active[b].global_position) >= WhirlpoolLayout.SPACING
				for point in arrival:
					ok = ok and point.distance_to(spot) > pool.outer_radius() + 12.0
				if not ok:
					rules = false
					problems.append("seed %d %s" % [layout_seed, spot])
			fair = fair and manager.whirlpool_layout_fair(people)
		_expect(rules, "%s, %d seeded layouts: every whirlpool clear of the harbor, the berth, the arrival route, rocks, edges, survivors and each other %s" % [label, LAYOUT_SEEDS, str(problems)])
		_expect(fair, "%s: every survivor reachable around the whirlpools without a long detour, in every layout" % label)
		_expect(int(sources.get("fallback", 0)) == 0 and int(sources.get("random", 0)) >= LAYOUT_SEEDS - 2,
			"%s: the random placement works (%s)" % [label, str(sources)])
		# Same seed, same layout.
		manager.layout.rng.seed = 5
		manager.prepare_round()
		var first := _snapshot()
		manager.layout.rng.seed = 5
		manager.prepare_round()
		_expect(first == _snapshot(), "%s: a seed always gives the same whirlpools and survivors" % label)


func _check_fallback_layouts() -> void:
	var harbor := manager.harbor.global_position
	manager.randomize_layouts = false
	for index in range(2, manager.levels.size()):
		var level := manager.levels[index]
		manager.load_level(index)
		manager.prepare_round()
		var people: Array = []
		for spec in level.survivors:
			people.append(spec.position)
		var ok := manager.hazard_layout_source == "fallback"
		var taken: Array = []
		for pool in manager.whirlpools:
			ok = ok and manager.whirlpool_layout.valid(pool.global_position, taken, harbor, people, pool.outer_radius() + WhirlpoolLayout.SURVIVOR_MARGIN)
			taken.append(pool.global_position)
		_expect(ok and manager.whirlpool_layout_fair(people), "Level %d: the fallback spots obey every rule with the level file's survivors" % level.level_number)
	manager.randomize_layouts = true


func _snapshot() -> String:
	var parts: Array[String] = []
	for pool in manager.whirlpools:
		parts.append(str(pool.global_position, pool.visible))
	for person in manager.survivors:
		parts.append(str(person.global_position))
	return ",".join(parts)


# --- 10. No leaks ------------------------------------------------------------------------------

func _check_no_leaks() -> void:
	manager.load_level(8)
	manager.prepare_round()
	var ids: Array = manager.whirlpools.map(func(w: Whirlpool) -> int: return w.get_instance_id())
	await _frames(2)
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for retry in range(10):
		manager.prepare_round(retry % 2 == 0)
	await _frames(2)
	_expect(manager.whirlpools.map(func(w: Whirlpool) -> int: return w.get_instance_id()) == ids, "Retries reuse the same whirlpools")
	_expect(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes, "Ten retries add no nodes (%d → %d)" % [nodes, Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	for index in [9, 2, 0, 8]:
		manager.load_level(index)
	await _frames(2)
	_expect(manager.whirlpool_root.get_child_count() == 2 and Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes,
		"Switching levels frees the old whirlpools: none left behind")
	_expect(boat.sank.get_connections().size() == 1, "The sinking signal is connected exactly once")
	_expect(manager.boat_sank.get_connections().size() == 2 and manager.boat_sinking.get_connections().size() == 2,
		"The game and this suite listen once each, after all the retries")


# --- helpers -----------------------------------------------------------------------------------

## A level with the gameplay running at once, without the intro (manager only), engine level given.
func _start_plain(number: int, layout_seed: int, engine: int = 0) -> void:
	main.call("_leave_level")
	manager.economy.reset_campaign()
	manager.economy.levels["engine"] = engine # (fixture) the engine tier, without buying it
	manager.load_level(number - 1)
	manager.layout.rng.seed = layout_seed
	manager.start_round()
	main.call("_hide_whirlpool_tip")
	await physics_frame


## The real start: level map choice, countdown, the boat's arrival (Levels 1-3 wait for the mouse).
func _launch(number: int, layout_seed: int) -> void:
	main.call("_leave_level")
	manager.load_level(number - 1)
	manager.layout.rng.seed = layout_seed
	main.set("_briefing_seen", true)
	main.call("_begin_level_intro")
	await _finish_intro()


func _finish_intro() -> void:
	await _until(func() -> bool: return main.get("_intro_active") != true, 8.0)
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	await _until(func() -> bool: return main.get("_boat_delay") < 0.0 and main.get("_late_arrival") != true, 12.0)
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)
	await _frames(2)


func _sink_once() -> void:
	var pool: Whirlpool = manager.active_whirlpools()[0]
	var before := sank_events.size()
	_park(pool, _open_direction(pool), 24.0)
	await _until(func() -> bool: return sank_events.size() > before, 6.0)


func _deliver_everyone() -> void:
	var guard := 0
	while manager.round_active and guard < 40:
		guard += 1
		manager._check_last_signal()
		for person in manager.survivors:
			if person.state != Survivor.State.ACTIVE or boat.is_full():
				continue
			boat.global_position = person.global_position
			person.discover()
			manager.try_interact()
		boat.global_position = manager.harbor.global_position
		manager.try_interact()


## The direction from the whirlpool with the most open water (no rock or edge for 150 px).
func _open_direction(pool: Whirlpool) -> Vector2:
	var best := Vector2.RIGHT
	var best_room := -INF
	for step in range(8):
		var direction := Vector2.from_angle(step * PI / 4.0)
		var room := INF
		for distance in range(20, 170, 10):
			room = minf(room, manager.layout.clearance(pool.global_position + direction * distance))
		if room > best_room:
			best_room = room
			best = direction
	return best


func _park(pool: Whirlpool, direction: Vector2, distance: float) -> void:
	_release()
	boat.global_position = pool.global_position + direction * distance
	boat.velocity = Vector2.ZERO
	boat.heading = direction.angle()


func _distance(pool: Whirlpool) -> float:
	return boat.global_position.distance_to(pool.global_position)


## Holds the keys for `direction` until the boat is out of the pull; seconds taken, or -1.
func _hold_until_out(pool: Whirlpool, direction: Vector2, limit: float) -> float:
	_press(direction)
	var seconds := 0.0
	while seconds < limit and not manager.sinking and _distance(pool) < pool.outer_radius():
		await physics_frame
		seconds += 1.0 / 60.0
	_release()
	return seconds if _distance(pool) >= pool.outer_radius() and not manager.sinking else -1.0


func _hold(direction: Vector2, seconds: float) -> void:
	_press(direction)
	await _physics(seconds)
	_release()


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


func _reset_counts() -> void:
	sinking_events = 0
	sank_events.clear()
	lost_events = 0
	ended_events = 0


func _visible_hearts() -> int:
	var count := 0
	for heart: LifeHeart in main.get("_hearts"):
		if heart.visible:
			count += 1
	return count


func pool_for_tip() -> Whirlpool:
	return manager.whirlpools[0]


func _heart_break_text() -> String:
	return heart_break.caption


func _tip_text(tip: Control) -> String:
	var parts: Array[String] = []
	for label: Label in tip.find_children("*", "Label", true, false):
		parts.append(label.text)
	return " / ".join(parts)


func _menu_contains(fragment: String) -> bool:
	var menu := main.get("_menu") as Control
	if menu == null:
		return false
	for label: Label in menu.find_children("*", "Label", true, false):
		if fragment.to_lower() in label.text.to_lower():
			return true
	for button: Button in menu.find_children("*", "Button", true, false):
		if fragment.to_lower() in button.text.to_lower():
			return true
	return false


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	_release()
	Engine.physics_ticks_per_second = 60
	print("HAZARD SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
