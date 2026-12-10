extends SceneTree
## Authoring aid, not a test: renders the README screenshots in a real window and saves a PNG of each.
## godot --path . --fixed-fps 60 --script res://tests/tools/capture_readme.gd -- <folder> [width height]
## The window defaults to 1920 x 1080 (the game scales its 1152 x 648 canvas up, so text stays sharp).
## Play is real: the boat is steered by the movement actions, the beam is aimed at a point and finds
## survivors itself, and pickups go through E. Only the progress needed to reach a level (earlier
## levels won, points, upgrades owned) is set directly, as the other capture tools do.

const KEYS := ["move_left", "move_right", "move_up", "move_down"]

var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var out_dir := "user://readme"
var size := Vector2i(1920, 1080)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out_dir = args[0]
	if args.size() >= 3:
		size = Vector2i(int(args[1]), int(args[2]))
	DirAccess.make_dir_recursive_absolute(out_dir)
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(Vector2i(0, 0))
	await _wait(0.5)
	print("window %s, viewport %s" % [DisplayServer.window_get_size(), root.get_visible_rect().size])

	# 1. Level 4 by day: one survivor aboard a two-seat boat, the beam on the next one.
	for layout_seed in [8]:
		await _boot()
		manager.economy.levels["capacity"] = 1
		await _play(4, layout_seed)
		var bot := _bot()
		var first := _nearest_active(boat.global_position)
		await _light(first)
		await bot.go(first.global_position, boat.pickup_radius * 0.7)
		manager.try_interact()
		var second := _nearest_active(boat.global_position)
		await _light(second)
		await bot.go(second.global_position, 70.0)
		_release()
		await _wait(0.4)
		await _shot("gameplay_level4_seed%d" % layout_seed)
		_report(second)

	# 2. Whirlpools: Level 9 (three, at night) and Level 7 (two).
	for shot in [[9, 12], [7, 5]]:
		await _boot()
		await _play(shot[0], shot[1])
		await _wait(7.0) # Until the level's title card has faded.
		var target := _nearest_active(manager.whirlpools[0].global_position)
		await _light(target)
		await _wait(0.6)
		await _shot("whirlpools_level%d_seed%d" % shot)
		print("Level %d seed %d: %d whirlpools, %d rocks" % [shot[0], shot[1], manager.active_whirlpools().size(), manager.active_rocks().size()])

	# 3. Level 8: a rock hit damages the engine (smoke, ENGINE 75%, the message).
	for layout_seed in [3]:
		await _boot()
		await _play(8, layout_seed)
		var bot := _bot()
		var ram := bot.ram_target()
		if ram.is_empty():
			continue
		await bot.ram_rock(ram)
		await _wait(0.8)
		await _drive(-(ram["direction"] as Vector2), 1.4)
		var target := _nearest_active(boat.global_position)
		await _light(target)
		await _wait(0.2)
		await _shot("engine_damage_level8_seed%d" % layout_seed)
		print("Level 8 seed %d: damaged %s, %.1f of %.1f px/s" % [layout_seed, boat.engine_damaged, boat.effective_speed(), boat.base_speed * boat.speed_multiplier])

	# A survivor close up: the beam stays on them while their air runs into the red.
	await _boot()
	await _play(6, 7)
	var person := _nearest_active(manager.harbor.global_position)
	await _light(person)
	await _bot().go(person.global_position + (manager.harbor.global_position - person.global_position).normalized() * 120.0, 30.0)
	_release()
	var guard := 0
	while person.state == Survivor.State.ACTIVE and person.oxygen_remaining > person.oxygen_duration * 0.2 and guard < 60 * 240:
		guard += 1
		await process_frame
	await _shot("survivor_low_air_level6")
	_report(person)

	# 4. The level map partway through the campaign.
	await _boot()
	var ratings := {1: 3, 2: 3, 3: 2, 4: 3, 5: 2, 6: 1}
	for number in ratings:
		manager.economy.best_stars[number] = ratings[number]
	manager.economy.points = 650
	main.call("_show_level_map")
	await _wait(0.8)
	await _shot("level_map")

	# 5. Level 5 won: the results screen; then 6. the shop from there.
	await _boot()
	for earlier in range(1, 5):
		manager.economy.best_stars[earlier] = 3
	manager.economy.points = 500
	manager.economy.levels["capacity"] = 1
	manager.economy.shop_tour_seen = true
	await _play(5, 4)
	await _rescue_everyone()
	await _wait(2.5)
	await _shot("level_complete_level5")
	main.call("_show_shop")
	await _wait(0.8)
	await _shot("upgrade_shop")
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


func _bot() -> RescueBot:
	var bot := RescueBot.new(self, manager, main.get_node("World"))
	bot.refresh_routes()
	return bot


func _play(number: int, layout_seed: int) -> void:
	for earlier in range(1, number):
		if not manager.economy.best_stars.has(earlier):
			manager.economy.best_stars[earlier] = 3
	manager.load_level(number - 1)
	manager.set("next_layout_seed", layout_seed)
	main.set("_briefing_seen", true)
	main.call("_begin_level_intro")
	while main.get("_intro_active") == true:
		await process_frame
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	while main.get("_boat_delay") >= 0.0 or main.get("_late_arrival") == true:
		await process_frame
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)
	(main.get("_tour") as TourOverlay).clear()
	main.call("_hide_whirlpool_tip")
	await _wait(1.5)


## Sails the real boat to every survivor (beam first, then E) and home, until the level is won.
func _rescue_everyone() -> void:
	var bot := _bot()
	var guard := 0
	while manager.round_active and guard < 30:
		guard += 1
		var person := _nearest_active(boat.global_position)
		if person != null and not boat.is_full():
			await _light(person)
			await bot.go(person.global_position, boat.pickup_radius * 0.7)
			manager.try_interact()
			continue
		await bot.go(manager.harbor.global_position, 40.0)
		manager.try_interact()
		manager.call("_check_last_signal")


## Points the beam at a survivor and waits until the beam has found them.
func _light(person: Survivor) -> void:
	if person == null:
		return
	manager.lighthouse.set_process(false)
	manager.lighthouse.point_at(person.global_position)
	for frame in range(90):
		if person.discovered:
			break
		await process_frame


func _nearest_active(from: Vector2) -> Survivor:
	var best: Survivor = null
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE and (best == null or from.distance_to(person.global_position) < from.distance_to(best.global_position)):
			best = person
	return best


func _report(person: Survivor) -> void:
	if person == null:
		return
	var at := person.get_global_transform_with_canvas().origin
	print("survivor %d on screen at %s (canvas), air %.0f/%.0f" % [person.survivor_id, at, person.oxygen_remaining, person.oxygen_duration])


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
	root.get_texture().get_image().save_png(out_dir.path_join(file_name + ".png"))
	print("saved %s" % file_name)
