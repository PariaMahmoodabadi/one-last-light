extends SceneTree
## Authoring aid, not a test: renders the screens and states the visual review compares with the
## designs, in a real 1152 x 648 window, and saves them as PNGs.
## godot --path . --fixed-fps 60 --script res://tests/tools/capture_visuals.gd -- <output folder>
## Every state is set up through the game's own API (load a level, discover, board, buy), so the
## pictures show the real nodes, not mock-ups.

const DT := 1.0 / 60.0

var main: Node
var manager: RescueGameManager
var out_dir := "user://visuals"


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

	# 1. Level selection: a fresh campaign, then one with records (Level 1 at two stars, Level 2 at three).
	await _boot()
	await _shot("01_levels_fresh")
	await _boot()
	manager.economy.best_stars[1] = 2
	manager.economy.best_stars[2] = 3
	manager.economy.best_stars[3] = 1
	main.call("_show_level_map")
	await _wait(0.2)
	await _shot("02_levels_progress")

	# 2. The Level 1 briefing (tutorial page).
	await _boot()
	main.call("_select_level", 1)
	await _wait(0.2)
	await _shot("03_briefing")

	# 3. Gameplay composed like Game-Page.png: Level 1, the boat at the harbor, the beam towards the
	#    harbor, one survivor lit on the left.
	await _boot()
	await _play(1)
	_hold_beam(manager.harbor.global_position + Vector2(0, 20))
	(main.get("_tour") as TourOverlay).clear() # The movement hint has been followed.
	var first: Survivor = manager.survivors[0]
	first.global_position = Vector2(128, 180)
	first.discover()
	manager.boat.global_position = manager.harbor.global_position + Vector2(-6, -4)
	manager.boat.heading = 0.0
	await _wait(0.5)
	await _shot("04_gameplay_level1")

	# 4. Boat art per seat count (1, 2, 3), loaded, beside a rock.
	for seats in [1, 2, 3]:
		await _boot()
		await _play(3)
		manager.boat.apply_upgrades(seats, 0)
		_hold_beam(Vector2(300, 520))
		var count := 0
		for person in manager.survivors:
			if count >= seats - 1:
				break
			manager.boat.global_position = person.global_position
			person.discover()
			if manager.boat.try_board(person):
				count += 1
		manager.boat.global_position = Vector2(560, 470)
		manager.boat.heading = -0.4
		await _wait(0.3)
		await _shot("05_boat_%d_seats" % seats)

	# 5. The beam at Lighthouse Power 0, 1 and 2 (Level 6, night): aimed down-right over the sea.
	for tier in [0, 1, 2]:
		await _boot()
		_open(6)
		manager.economy.levels["light"] = tier
		await _play(6)
		manager.lighthouse.apply_light_level(tier)
		_hold_beam(manager.lighthouse.global_position + Vector2(400, 120))
		await _wait(0.3)
		await _shot("06_beam_tier_%d" % tier)

	# 6. Survivors: healthy, warning (half air) and critical (red), with the harbor calling.
	await _boot()
	await _play(4)
	_hold_beam(Vector2(250, 300))
	var states := [1.0, 0.45, 0.15]
	for index in range(mini(3, manager.survivors.size())):
		var person: Survivor = manager.survivors[index]
		person.global_position = Vector2(200 + index * 110, 300)
		person.oxygen_remaining = person.oxygen_duration * states[index]
		person.discover()
	manager.boat.apply_upgrades(1, 0)
	if manager.survivors.size() > 3:
		var rider: Survivor = manager.survivors[3]
		manager.boat.global_position = rider.global_position
		rider.discover()
		manager.boat.try_board(rider)
	manager.boat.global_position = Vector2(760, 420)
	await _wait(0.4)
	await _shot("07_survivor_states")

	# 7. A life lost: the empty heart in the header (Level 5 has three lives).
	await _boot()
	_open(5)
	await _play(5)
	_hold_beam(Vector2(800, 200))
	manager.survivors[0].oxygen_remaining = 0.01
	await _wait(0.3)
	await _wait(2.5)
	await _shot("08_life_lost_hud")

	# 8. Level Complete, two stars (Level 1 with one person critical), and three stars on Level 2.
	await _boot()
	await _play(1)
	manager.survivors[0].oxygen_remaining = manager.survivors[0].critical_seconds() * 0.5
	manager.survivors[0]._process(DT)
	_deliver()
	await _wait(1.4)
	await _shot("09_level_complete_2_stars")
	await _boot()
	manager.economy.best_stars[1] = 3
	manager.economy.points = 200
	await _play(2)
	_deliver()
	await _wait(1.4)
	await _shot("10_level_complete_shop_unlocked")

	# 9. The shop: the first-visit tour, then the shop with some tiers bought.
	main.call("_show_shop")
	await _wait(0.8)
	await _shot("11_shop_tour")
	await _boot()
	_open(8)
	manager.economy.points = 900
	manager.economy.shop_tour_seen = true
	manager.economy.levels["capacity"] = 2
	manager.economy.levels["engine"] = 1
	await _play(8)
	_deliver()
	main.call("_show_shop")
	await _wait(0.5)
	await _shot("12_shop")

	# 10. Pause, failure, the Oxygen Boost question and button, night with the dinghy.
	await _boot()
	await _play(2)
	main.call("_toggle_pause")
	await _wait(0.2)
	await _shot("13_pause")
	await _boot()
	await _play(1)
	manager.survivors[0].oxygen_remaining = 0.01
	await _wait(3.5)
	await _shot("14_failure")
	await _boot()
	_open(7)
	manager.economy.levels["boost"] = 1
	manager.economy.boost_charges = 3
	manager.economy.levels["dinghy"] = 1
	manager.load_level(6)
	main.call("_begin_level_intro")
	await _wait(0.2)
	await _shot("15_boost_add_button")
	main.call("_on_boost_add_pressed")
	while main.get("_intro_active") == true:
		await process_frame
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)
	_hold_beam(manager.harbor.global_position + Vector2(-250, 120))
	for person in manager.survivors:
		if person.global_position.distance_to(manager.harbor.global_position) < RescueDinghy.RANGE:
			person.discover()
			manager.dispatch_dinghy(person)
			break
	await _wait(1.6)
	await _shot("16_night_dinghy_boost")

	# 11. Level 1 tutorial hints (movement) and the countdown.
	await _boot()
	manager.load_level(0)
	main.set("_briefing_seen", true)
	main.call("_begin_level_intro")
	await _wait(1.2)
	await _shot("17_countdown")

	# 12. The finale's campaign summary.
	await _boot()
	_open(10)
	await _play(10)
	_deliver()
	await _wait(7.0)
	await _shot("18_campaign_summary")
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
	await _wait(0.9) # GO! fades.


## Keeps the beam on a point (the capture has no real mouse to aim with).
func _hold_beam(point: Vector2) -> void:
	manager.lighthouse.set_process(false)
	manager.lighthouse.point_at(point)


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
	print("saved %s (%dx%d)" % [file_name, image.get_width(), image.get_height()])
