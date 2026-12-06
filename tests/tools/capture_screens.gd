extends SceneTree
## Authoring aid, not a test: renders the expansion's key screens in a real window and saves PNGs.
## godot --path . --fixed-fps 60 --script res://tests/tools/capture_screens.gd -- <output folder>

const DT := 1.0 / 60.0

var main: Node
var manager: RescueGameManager
var out_dir := "user://screens"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	await _boot()
	await _shot("01_level_map_start")
	# Level 2 won for the first time: SHOP UNLOCKED!
	manager.economy.best_stars[1] = 3
	manager.economy.points = 200
	await _play(2)
	_deliver()
	await _wait(1.0) # The panel's entrance.
	await _shot("02_level2_shop_unlocked")
	# The first shop visit: the guided tour, step by step, and the purchase.
	main.call("_show_shop")
	await _wait(0.5)
	await _shot("03_shop_tour_points")
	main.call("_shop_tour_next")
	await _wait(0.6)
	await _shot("03b_shop_tour_extra_seat")
	main.call("_shop_tour_got_it")
	await _wait(0.5)
	await _shot("03c_shop_tour_try")
	main.call("_on_shop_pressed", "capacity_1")
	await _wait(0.3)
	await _shot("03d_shop_purchase_celebration")
	# The same step 2 with too few points (Level 1 at one star): the note says what is missing.
	await _boot()
	manager.economy.best_stars[1] = 1
	manager.economy.points = 50
	await _play(2)
	_deliver()
	main.call("_show_shop")
	main.call("_shop_tour_next")
	await _wait(0.6)
	await _shot("03e_shop_tour_short_on_points")
	# Level 5 won: teaser for Level 6.
	await _boot()
	_open(5)
	manager.economy.points = 900
	await _play(5)
	_deliver()
	await _shot("04_level5_results_teaser")
	# Level 6 opening: title card over the night sea.
	await _boot()
	_open(6)
	manager.load_level(5)
	main.call("_begin_level_intro")
	for i in range(90):
		main.call("_advance_intro", DT)
	await _shot("05_level6_countdown_title")
	while main.get("_intro_active") == true:
		main.call("_advance_intro", DT)
	_light_all(false)
	await _wait(1.0)
	await _shot("06_level6_night_play")
	# Level 7 with the dinghy and flares.
	await _boot()
	_open(7)
	manager.economy.owned["dinghy"] = true
	await _play(7)
	await _wait(2.2)
	var near: Survivor = null
	for person in manager.survivors:
		if person.global_position.distance_to(manager.harbor.global_position) < RescueDinghy.RANGE:
			near = person
	if near != null:
		near.discover()
		manager.dispatch_dinghy(near)
	await _wait(1.5)
	await _shot("07_level7_flares_dinghy")
	# Level 10: the last signal.
	await _boot()
	_open(10)
	await _play(10)
	for k in range(7):
		var person := manager.survivors[k]
		manager.boat.global_position = person.global_position
		manager.try_interact()
		manager.boat.global_position = manager.harbor.global_position
		manager.try_interact()
	await _wait(1.2)
	await _shot("08_level10_last_signal")
	_deliver()
	await _wait(2.6)
	await _shot("09_finale_dawn")
	await _wait(3.0)
	await _shot("10_campaign_summary")
	# The map after a full campaign.
	main.call("_show_level_map")
	await _shot("11_level_map_complete")
	quit(0)


func _boot() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
	paused = false
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager") as RescueGameManager


func _open(number: int) -> void:
	for earlier in range(1, number):
		manager.economy.best_stars[earlier] = 3


func _play(number: int) -> void:
	manager.load_level(number - 1)
	main.call("_begin_level_intro")
	while main.get("_intro_active") == true:
		await process_frame
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	while main.get("_boat_delay") >= 0.0 or main.get("_late_arrival") == true:
		await process_frame
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)


func _deliver() -> void:
	var guard := 0
	while manager.round_active and guard < 40:
		guard += 1
		manager._check_last_signal()
		for person in manager.survivors:
			if person.state != Survivor.State.ACTIVE or manager.boat.is_full():
				continue
			manager.boat.global_position = person.global_position
			manager.try_interact()
		manager.boat.global_position = manager.harbor.global_position
		manager.try_interact()


func _light_all(_value: bool) -> void:
	for person in manager.survivors:
		if person.global_position.distance_to(manager.lighthouse.global_position) <= manager.lighthouse.beam_length * 0.8:
			person.discover()


func _wait(seconds: float) -> void:
	for i in range(roundi(seconds * 60.0)):
		await process_frame


func _shot(file_name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(file_name + ".png"))
	print("saved " + file_name)
