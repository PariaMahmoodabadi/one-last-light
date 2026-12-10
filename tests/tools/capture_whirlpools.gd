extends SceneTree
## Authoring aid, not a test: plays the whirlpool situations in a real 1152 x 648 window and saves
## a PNG of each, printing what the boat did (distances to the eye, lives, result).
## godot --path . --fixed-fps 60 --script res://tests/tools/capture_whirlpools.gd -- <output folder>
## The boat is steered with the real movement actions; nothing is drawn by this script.

const KEYS := ["move_left", "move_right", "move_up", "move_down"]

var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var out_dir := "user://whirlpools"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1152, 648))
	await _wait(0.3)

	# 1. Level 2: no whirlpools.
	await _boot()
	await _play(2, 7)
	_hold_beam(Vector2(400, 300))
	await _shot("w01_level2_no_whirlpools")
	print("Level 2 whirlpools: %d" % manager.whirlpools.size())

	# 2. Level 3: the first whirlpool and its tip, right after GO.
	await _boot()
	await _play(3, 7, false)
	_hold_beam(manager.whirlpools[0].global_position)
	await _wait(0.4)
	await _shot("w02_level3_intro_tip")

	# 3. Approaching from outside the pull: the ring is faint, the boat is not carried.
	var pool: Whirlpool = manager.whirlpools[0]
	_hold_beam(pool.global_position)
	_hide_tip()
	_park(pool, pool.outer_radius() + 30.0, 0.0)
	await _drive(Vector2.ZERO, 0.6)
	print("Outside the pull: drift %.1f px/s, distance %.0f" % [boat.drift.length(), _dist(pool)])
	await _shot("w03_outside_pull")

	# 4. Escape: drifting in from 60 px, then full throttle straight out.
	_park(pool, 60.0, 0.0)
	await _drive(Vector2.ZERO, 0.8)
	var deepest := _dist(pool)
	var away := (boat.global_position - pool.global_position).normalized()
	await _drive(away, 0.5)
	await _shot("w04_escaping")
	await _drive(away, 1.4)
	print("Escape: drifted from 60 to %.0f px, then out to %.0f px (pull radius %.0f), sinking %s" % [deepest, _dist(pool), pool.outer_radius(), manager.sinking])

	# 5. Pulled in: no keys, the current spirals the boat to the eye.
	_park(pool, 70.0, 0.0)
	await _drive(Vector2.ZERO, 0.9)
	print("Pulled in: %.0f px after 0.9 s" % _dist(pool))
	await _shot("w05_pulled_in")

	# 6. Sinking: three frames of the animation, then the heart-break and the restart with one life.
	var lives_before := manager.lives_left()
	while not manager.sinking:
		await physics_frame
	await _wait(0.35)
	await _shot("w06a_sinking_start")
	await _wait(0.45)
	await _shot("w06b_sinking_middle")
	await _wait(0.4)
	await _shot("w06c_sinking_end")
	await _wait(0.4)
	await _shot("w07a_heart_break")
	while main.get("_intro_active") != true:
		await process_frame
	await _wait(1.0)
	await _shot("w07b_restart_countdown")
	print("Sinking cost a life: %d -> %d (accidents %d), restarted: %s" % [lives_before, manager.lives_left(), manager.accidents, main.get("_intro_active")])

	# 7. The last life: sinking again ends Level 3 with GAME LOST.
	await _finish_intro()
	await _shot("w07c_restart_reminder")
	print("After the restart: notice '%s', hearts %d" % [(main.get("_notice") as Label).text, manager.lives_left()])
	pool = manager.whirlpools[0]
	_park(pool, 40.0, 0.0)
	while manager.result == RescueGameManager.Result.NONE:
		await physics_frame
	await _wait(1.6)
	await _shot("w08_game_lost")
	print("Second sinking: result %d (BOAT_SUNK %d), lives %d" % [manager.result, RescueGameManager.Result.BOAT_SUNK, manager.lives_left()])

	# 8. Level 6 (night) with two whirlpools.
	await _boot()
	await _play(6, 7)
	_hold_beam(manager.whirlpools[0].global_position)
	await _wait(0.4)
	await _shot("w09_level6_two")

	# 9. Level 9 (dark) with three.
	await _boot()
	await _play(9, 7)
	_hold_beam(manager.whirlpools[1].global_position)
	await _wait(0.4)
	await _shot("w10_level9_three")

	# 10. Engine 2/2 escaping from the same depth as in 4.
	await _boot()
	manager.economy.levels["engine"] = 2
	await _play(4, 7)
	pool = manager.whirlpools[0]
	_hold_beam(pool.global_position)
	_park(pool, 60.0, 0.0)
	await _drive(Vector2.ZERO, 0.8)
	deepest = _dist(pool)
	away = (boat.global_position - pool.global_position).normalized()
	await _drive(away, 0.4)
	await _shot("w11_engine_upgrade_escape")
	await _drive(away, 1.0)
	print("Engine 2/2 escape: drifted to %.0f px, out to %.0f px" % [deepest, _dist(pool)])

	# 11. Passengers aboard when the boat goes down: nobody is counted as drowned.
	await _boot()
	manager.economy.levels["capacity"] = 2
	await _play(5, 7)
	pool = manager.whirlpools[0]
	_hold_beam(pool.global_position)
	var aboard := 0
	for person in manager.survivors:
		if aboard == 2:
			break
		boat.global_position = person.global_position
		person.discover()
		if boat.try_board(person):
			aboard += 1
	_park(pool, 30.0, 0.0)
	while not manager.sinking:
		await physics_frame
	await _wait(0.6)
	await _shot("w12_sinking_with_passengers")
	await _wait(1.0)
	print("Sank with %d aboard: lost %d, survivor_lost events none (lost_ids %s), accidents %d" % [aboard, manager.lost_count, str(manager.lost_ids), manager.accidents])

	# 12. The Rescue Dinghy routes around a whirlpool (Level 7).
	await _boot()
	manager.economy.levels["dinghy"] = 1
	await _play(7, 7)
	var target: Survivor = null
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE and person.global_position.distance_to(manager.harbor.global_position) <= RescueDinghy.RANGE:
			target = person
			break
	if target != null:
		# Put a whirlpool across its straight line so the detour is visible.
		var middle := manager.harbor.global_position.lerp(target.global_position, 0.5)
		manager.whirlpools[0].global_position = middle + Vector2(0, 10)
		manager.dinghy.router.set_keep_out(WhirlpoolLayout.route_keep_out(manager.active_whirlpools()))
		target.discover()
		_hold_beam(target.global_position)
		print("Dinghy dispatched: %s" % manager.dispatch_dinghy(target))
		await _wait(2.2)
		await _shot("w13_dinghy_around_whirlpool")
		var closest := INF
		for frame in range(600):
			closest = minf(closest, manager.dinghy.global_position.distance_to(manager.whirlpools[0].global_position))
			await physics_frame
		print("Dinghy: closest to the eye %.0f px, boat accidents %d" % [closest, manager.accidents])

	# 13. Paused in the pull: nothing moves.
	await _boot()
	await _play(4, 7)
	pool = manager.whirlpools[0]
	_hold_beam(pool.global_position)
	_park(pool, 55.0, 0.0)
	await _drive(Vector2.ZERO, 0.3)
	main.call("_toggle_pause")
	var held := boat.global_position
	await _wait(1.0)
	await _shot("w14_paused_in_pull")
	print("Paused in the pull: moved %.2f px in 1 s" % held.distance_to(boat.global_position))
	main.call("_toggle_pause")
	_release()
	quit(0)


func _boot() -> void:
	_release()
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
	paused = false
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager") as RescueGameManager
	boat = manager.boat


func _play(number: int, layout_seed: int, clear_tip: bool = true) -> void:
	for earlier in range(1, number):
		manager.economy.best_stars[earlier] = 3
	manager.load_level(number - 1)
	manager.layout.rng.seed = layout_seed
	main.set("_briefing_seen", true)
	main.call("_begin_level_intro")
	await _finish_intro()
	if clear_tip:
		_hide_tip()


func _finish_intro() -> void:
	while main.get("_intro_active") == true:
		await process_frame
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	while main.get("_boat_delay") >= 0.0 or main.get("_late_arrival") == true:
		await process_frame
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)
	(main.get("_tour") as TourOverlay).clear()
	await _wait(0.9)


func _hide_tip() -> void:
	main.call("_hide_whirlpool_tip")


func _hold_beam(point: Vector2) -> void:
	manager.lighthouse.set_process(false)
	manager.lighthouse.point_at(point)


## The boat at `distance` px from the eye, on the side facing the harbor, stopped.
func _park(pool: Whirlpool, distance: float, angle_offset: float) -> void:
	var side := (manager.harbor.global_position - pool.global_position).normalized().rotated(angle_offset)
	boat.global_position = pool.global_position + side * distance
	boat.velocity = Vector2.ZERO
	boat.heading = side.angle()


func _dist(pool: Whirlpool) -> float:
	return boat.global_position.distance_to(pool.global_position)


## Holds the eight-way keys closest to `direction` (none for zero) for `seconds`.
func _drive(direction: Vector2, seconds: float) -> void:
	for index in range(KEYS.size()):
		Input.action_release(KEYS[index])
	if direction != Vector2.ZERO:
		var strengths := [-direction.x, direction.x, -direction.y, direction.y]
		for index in range(KEYS.size()):
			if strengths[index] > 0.38:
				Input.action_press(KEYS[index])
	for frame in range(roundi(seconds * 60.0)):
		await physics_frame
	_release()


func _release() -> void:
	for action in KEYS:
		Input.action_release(action)


func _wait(seconds: float) -> void:
	for i in range(roundi(seconds * 60.0)):
		await process_frame


func _shot(file_name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_size() != Vector2i(1152, 648):
		image.resize(1152, 648, Image.INTERPOLATE_LANCZOS)
	image.save_png(out_dir.path_join(file_name + ".png"))
	print("saved %s" % file_name)
