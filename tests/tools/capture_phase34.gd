extends SceneTree
## Authoring aid, not a test: renders the Phase 3/4 situations in a real 1152 x 648 window and saves a
## PNG of each. godot --path . --fixed-fps 60 --script res://tests/tools/capture_phase34.gd -- <folder> [tip-only]
## "tip-only" captures just the Level 3 tip (it also runs on the Phase 2 commit, for the before shot).
## The boat is steered with the real movement actions and E; survivors are revealed by a fixture
## (as if the beam had found them) so a layout is visible in one picture.

const KEYS := ["move_left", "move_right", "move_up", "move_down"]

var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var out_dir := "user://phase34"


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
	var tip_only := args.size() > 1 and args[1] == "tip-only"

	# Level 3: the tip, at the start and with everyone found and in the red.
	for layout_seed in [2, 4]:
		await _boot()
		await _play(3, layout_seed, false)
		_hold_beam(manager.whirlpools[0].global_position)
		await _wait(0.3)
		await _shot("p03_level3_tip_seed%d_start" % layout_seed)
		main.call("_hide_whirlpool_tip")
		_reveal(true)
		main.call("_show_whirlpool_tip")
		await _wait(0.4)
		await _shot("p03_level3_tip_seed%d_all_found_red" % layout_seed)
		print("Level 3 seed %d: tip at %s" % [layout_seed, (main.get("_whirlpool_tip") as Control).get_global_rect()])
	if tip_only:
		quit(0)
		return

	# Randomized layouts: Level 1 twice, Levels 7 and 9, and Level 10 with seeds 11, 44 and 55.
	for shot in [[1, 1], [1, 2], [7, 5], [9, 6], [10, 11], [10, 44], [10, 55]]:
		await _boot()
		await _play(shot[0], shot[1])
		_reveal(false)
		await _wait(0.5)
		await _shot("p%02d_level%d_seed%d" % [shot[0], shot[0], shot[1]])
		print("Level %d seed %d: layout seed %d, %d rocks, %d whirlpools, source %s" % [shot[0], shot[1], manager.layout_seed, manager.active_rocks().size(), manager.active_whirlpools().size(), manager.hazard_layout_source])

	# Level 8: a hard rock hit damages the engine, the next rescue repairs it.
	await _boot()
	await _play(8, 3)
	_reveal(false)
	var bot := RescueBot.new(self, manager, main.get_node("World"))
	bot.refresh_routes()
	var ram := bot.ram_target()
	await bot.ram_rock(ram)
	await _wait(0.15)
	await _shot("p08a_engine_damaged_hit")
	await _wait(1.2)
	var away := -(ram["direction"] as Vector2)
	await _drive(away, 1.2)
	await _shot("p08b_engine_damaged_smoke")
	print("Level 8: damaged %s, speed %.1f px/s (upgraded %.1f)" % [boat.engine_damaged, boat.effective_speed(), boat.base_speed * boat.speed_multiplier])
	var nearest: Survivor = null
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE and (nearest == null or boat.global_position.distance_to(person.global_position) < boat.global_position.distance_to(nearest.global_position)):
			nearest = person
	await bot.go(nearest.global_position, boat.pickup_radius * 0.7)
	manager.try_interact()
	await _wait(0.5)
	await _shot("p08c_engine_restored")
	print("Level 8: after the pickup damaged %s, speed %.1f px/s" % [boat.engine_damaged, boat.effective_speed()])

	# The Oxygen Boost: the designed challenge (Level 8 seed 70), the tank pulse on everyone in the water.
	await _boot()
	manager.economy.levels["boost"] = 1 # (fixture) bought
	await _play(8, 70)
	manager.boost_armed = true # (fixture) "YES, BRING IT"
	_reveal(false)
	await _wait(6.0) # Let the air run down a little.
	_reveal(false)
	await _shot("p11a_boost_button")
	main.call("_on_boost_pressed")
	await _wait(0.5)
	await _shot("p11b_boost_tank_pulse")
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
	if "next_layout_seed" in manager:
		manager.set("next_layout_seed", layout_seed)
	else:
		manager.layout.rng.seed = layout_seed
	main.set("_briefing_seen", true)
	main.call("_begin_level_intro")
	await _finish_intro()
	if clear_tip:
		main.call("_hide_whirlpool_tip")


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


## (fixture) Every survivor in the water found at once, optionally deep in the red.
func _reveal(red: bool) -> void:
	for person in manager.survivors:
		if person.state != Survivor.State.ACTIVE:
			continue
		person.discover()
		person.visible = true
		if red:
			person.oxygen_remaining = person.oxygen_duration * Survivor.CRITICAL_RATIO * 0.5
		person.queue_redraw()


func _hold_beam(point: Vector2) -> void:
	manager.lighthouse.set_process(false)
	manager.lighthouse.point_at(point)


func _drive(direction: Vector2, seconds: float) -> void:
	_release()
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
