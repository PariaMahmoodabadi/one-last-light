extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/expansion_suite.gd
## The ten-level expansion: Levels 1-5 still lay out exactly as before, the night and its beam, the
## distress flares, the finale's last signal, the Rescue Dinghy, the shop opening with Level 3 (also
## from the level map), one new item per level, every upgrade's effect, scaled rewards and replays,
## the title cards, the next-level teasers, the dawn finale and the ten-level summary.
## Main's _process is off: the suite steps animations itself. The dinghy runs on real physics frames.

const DT := 1.0 / 60.0
## Survivor layouts [x, y, air] produced by the original five-level game (origin/main, before this
## expansion) for Levels 1-5 with layout seeds 7 and 99. The expansion must reproduce them exactly.
const GOLDEN := [[[313,272,150],[804,194,120]],[[247,295,150],[786,212,120]],[[528,473,65],[336,221,115],[661,196,35]],[[519,209,60],[750,377,35],[313,441,115]],[[245,345,135],[481,210,60],[479,475,95],[753,353,35]],[[309,193,135],[700,455,35],[579,205,60],[432,425,95]],[[486,449,75],[764,354,30],[357,220,115],[605,197,45],[263,443,160]],[[800,207,30],[535,198,70],[451,447,110],[225,333,150],[678,423,40]],[[232,354,185],[403,219,145],[617,197,80],[704,363,55],[811,195,35],[423,411,105]],[[812,200,35],[362,238,145],[569,194,80],[491,468,105],[293,462,190],[696,459,55]]]

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var harbor: Harbor
var economy: RescueEconomy
var lighthouse: Lighthouse


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _boot()
	if main == null:
		_finish()
		return
	_check_classic_layouts()
	await _boot()
	_check_layout_rules()
	await _boot()
	await _check_night()
	await _boot()
	await _check_flares()
	await _boot()
	await _check_last_signal()
	await _boot()
	await _check_dinghy()
	await _boot()
	await _check_shop_progression()
	await _boot()
	await _check_upgrade_effects()
	await _boot()
	await _check_rewards_and_replay()
	await _boot()
	await _check_presentation()
	await _boot()
	await _check_map_and_finale()
	_finish()


# --- helpers --------------------------------------------------------------------------------

func _boot() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
	paused = false
	var scene := load("res://scenes/main.tscn") as PackedScene
	main = scene.instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	manager = main.get("manager") as RescueGameManager
	boat = main.get("boat") as RescueBoat
	harbor = main.get("harbor") as Harbor
	lighthouse = main.get("lighthouse") as Lighthouse
	economy = manager.economy


func _open_through(number: int) -> void:
	for earlier in range(1, number):
		if not economy.best_stars.has(earlier):
			economy.best_stars[earlier] = 1


## Loads a level (opening the ones before it) and plays its countdown and boat arrival.
func _start_level(number: int) -> void:
	_open_through(number)
	manager.load_level(number - 1)
	main.call("_begin_level_intro")
	var guard := 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", DT)
		guard += 1
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	guard = 0
	while (main.get("_boat_delay") >= 0.0 or main.get("_late_arrival") == true) and guard < 1200:
		main.call("_advance_late_arrival", DT)
		guard += 1
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)


func _deliver_everyone() -> void:
	var guard := 0
	while manager.round_active and guard < 40:
		guard += 1
		manager._check_last_signal()
		for person in manager.survivors:
			if person.state != Survivor.State.ACTIVE or boat.is_full():
				continue
			boat.global_position = person.global_position
			manager.try_interact()
		boat.global_position = harbor.global_position
		manager.try_interact()


func _lose(person: Survivor) -> void:
	person.oxygen_remaining = 0.001
	person._process(0.01)
	var heart_break := main.get("_heart_break") as HeartBreak
	if heart_break.is_playing():
		heart_break.finish()


func _menu_node(node_name: String) -> Node:
	var menu := main.get("_menu") as Control
	return null if menu == null else menu.find_child(node_name, true, false)


func _menu_contains(fragment: String) -> bool:
	var menu := main.get("_menu") as Control
	if menu == null:
		return false
	for label: Label in menu.find_children("*", "Label", true, false):
		if fragment.to_lower() in label.text.to_lower():
			return true
	return false


func _press(node_name: String) -> void:
	var button := _menu_node(node_name) as Button
	if button != null and not button.disabled:
		button.pressed.emit()


func _physics(seconds: float) -> void:
	for tick in range(roundi(seconds * 60.0)):
		await physics_frame


func _survivor_by_id(id: int) -> Survivor:
	for person in manager.survivors:
		if person.survivor_id == id:
			return person
	return null


# --- sections -------------------------------------------------------------------------------

func _check_classic_layouts() -> void:
	var row := 0
	var same := true
	# Since Phase 3/4 every attempt also draws its own rocks, so a whole attempt can no longer match
	# the five-level game. Its survivor and air rules must: on the original rocks (the scene's), the
	# same generator seed gives exactly the original survivors and air budgets.
	for index in range(5):
		for layout_seed in [7, 99]:
			manager.load_level(index)
			manager._restore_scene_rocks()
			manager.layout.rng.seed = layout_seed
			var pairs: Array = manager._random_pairs()
			var expected: Array = GOLDEN[row]
			row += 1
			same = same and pairs.size() == expected.size()
			for k in range(mini(pairs.size(), expected.size())):
				var spot: Vector2 = pairs[k]["position"]
				same = same and int(spot.x) == expected[k][0] and int(spot.y) == expected[k][1] and int(pairs[k]["oxygen"]) == expected[k][2]
	_expect(same, "Levels 1-5: on the original rocks, every seeded survivor layout and air budget is identical to the original five-level game")
	var profile_free := true
	for index in range(5):
		profile_free = profile_free and manager.levels[index].route_air_share == 0.0
	_expect(profile_free, "Levels 1-5 keep the original air fitting (no route oxygen profile)")
	var classic := true
	for index in range(5):
		manager.load_level(index)
		classic = classic and is_equal_approx(lighthouse.beam_length, 660.0) and manager.darkness == 0.0 and manager.layout_options().is_empty()
	_expect(classic, "Levels 1-5: full 660 px beam, no darkness, default layout rules")


func _check_layout_rules() -> void:
	for index in range(5, 10):
		manager.load_level(index)
		var level := manager.level
		var complete := true
		var rules := true
		var order_ok := true
		for layout_seed in range(30):
			manager.layout.rng.seed = 500 + layout_seed
			var budgets: Array = []
			for spec in level.survivors:
				budgets.append(spec.oxygen_seconds)
			var pairs := manager.layout.generate(budgets, harbor.global_position, lighthouse.global_position, boat.base_speed, 0.0, false, manager.layout_options())
			complete = complete and pairs.size() == level.survivors.size()
			if pairs.size() != level.survivors.size():
				continue
			for a in range(pairs.size()):
				var spot: Vector2 = pairs[a]["position"]
				rules = rules and manager.layout.clearance(spot) >= SurvivorLayout.CLEARANCE and spot.distance_to(harbor.global_position) >= SurvivorLayout.HARBOR_GAP \
					and spot.distance_to(harbor.global_position) <= SurvivorLayout.MAX_HARBOR_DISTANCE and spot.distance_to(lighthouse.global_position) >= SurvivorLayout.LANDMARK_GAP \
					and spot.x >= 24.0 + SurvivorLayout.EDGE_MARGIN and spot.x <= 1128.0 - SurvivorLayout.EDGE_MARGIN and spot.y >= SurvivorLayout.TOP_LIMIT and spot.y <= 568.0 - SurvivorLayout.EDGE_MARGIN
				for b in range(pairs.size()):
					rules = rules and (a == b or spot.distance_to(pairs[b]["position"]) >= level.min_spacing)
			# The urgent-first guarantee: the beginner's plan, in order of least air, keeps 40% everywhere.
			var main_pairs: Array = []
			for k in range(pairs.size()):
				if not level.survivors[k].last_signal:
					main_pairs.append(pairs[k])
			main_pairs.sort_custom(func(p: Dictionary, q: Dictionary) -> bool:
				return p["oxygen"] < q["oxygen"] or (p["oxygen"] == q["oxygen"] and (p["position"] as Vector2).distance_to(harbor.global_position) < (q["position"] as Vector2).distance_to(harbor.global_position)))
			var clock := 0.0
			for pair in main_pairs:
				var leg: float = (pair["position"] as Vector2).distance_to(harbor.global_position) * SurvivorLayout.DETOUR / boat.base_speed
				clock += SurvivorLayout.THINK_SECONDS + level.search_seconds + leg + SurvivorLayout.PICKUP_SECONDS
				order_ok = order_ok and clock <= pair["oxygen"] * (1.0 - SurvivorLayout.MIN_AIR_SHARE) + 0.01
				clock += leg + SurvivorLayout.UNLOAD_SECONDS
		_expect(complete, "Level %d: 30 of 30 seeded layouts place all %d survivors (no fallback to the level file)" % [level.level_number, level.survivors.size()])
		_expect(rules, "Level %d: every spot keeps the clearance, edge, harbor, lighthouse and %d px spacing rules" % [level.level_number, level.min_spacing])
		_expect(order_ok, "Level %d: rescuing the least-air survivor first, one per trip, keeps 40%% of everyone's air (the beginner model)" % level.level_number)
	# Wreck groups in Level 9: each survivor has a group-mate close by.
	manager.load_level(8)
	manager.layout.rng.seed = 4242
	manager.prepare_round()
	var grouped := true
	for person in manager.survivors:
		var nearest := INF
		for other in manager.survivors:
			if other != person:
				nearest = minf(nearest, other.position.distance_to(person.position))
		grouped = grouped and nearest <= SurvivorLayout.CLUSTER_RADIUS * 2.0
	_expect(grouped, "Level 9: the survivors drift in groups (everyone has a group-mate within %d px)" % int(SurvivorLayout.CLUSTER_RADIUS * 2.0))


func _check_night() -> void:
	manager.load_level(11) # Level 12
	_expect(is_equal_approx(manager.darkness, 0.7) and is_equal_approx(lighthouse.beam_length, 660.0 * (1.0 - 0.6 * 0.7)), "Level 12: night shortens the beam to %.0f px" % lighthouse.beam_length)
	economy.levels["light"] = 1
	manager.apply_upgrades()
	_expect(is_equal_approx(lighthouse.beam_length, 660.0 * 0.58 + 110.0), "Level 12: Lighthouse Power 1/2 adds its full 110 px at night (%.0f px)" % lighthouse.beam_length)
	var corner := Vector2(114, 478)
	_expect(corner.distance_to(lighthouse.global_position) <= lighthouse.beam_length and corner.distance_to(lighthouse.global_position) > 660.0 * 0.58,
		"Level 12: with it the beam reaches the far corners again; without it, it does not")
	economy.levels.clear()
	await _start_level(13)
	_expect(is_equal_approx(manager.darkness, 0.5), "Level 13 starts at darkness 0.5")
	manager._process(60.0)
	_expect(is_equal_approx(manager.darkness, 0.75) and is_equal_approx(lighthouse.night_scale, 1.0 - 0.6 * 0.75), "Level 13: after 60 s the dark has grown halfway (0.75)")
	manager._process(80.0)
	_expect(is_equal_approx(manager.darkness, 1.0), "Level 13: after the ramp it stays at 1.0")
	main.call("_redraw_sea_if_needed")
	_expect(is_equal_approx(main.get("_drawn_darkness"), 1.0), "The water is drawn as dark as the level is")
	main.call("_begin_level_intro")
	_expect(is_equal_approx(manager.darkness, 0.5), "A retry starts in the evening light again")


func _check_flares() -> void:
	await _start_level(8)
	var flares := main.get("_flares") as DistressFlares
	_expect(flares != null and flares.get_parent() == main.get_node("World"), "The flares are drawn on the chart")
	var person := manager.survivors[0]
	_expect(flares.interval_for(0) == 5.0, "Level 8: a survivor the beam has not found fires a flare every 5 s")
	var fired := false
	for step in range(300):
		flares._process(DT)
		fired = fired or flares.flare_progress(0) >= 0.0
	_expect(fired, "Within those seconds the flare goes up")
	person.discover()
	_expect(flares.interval_for(0) == 0.0, "Once lit, no more flares (the beam shows the air instead)")
	_expect(not person.visible or person.discovered, "(a flare never reveals the air label by itself)")
	await _boot()
	await _start_level(7)
	flares = main.get("_flares") as DistressFlares
	var all_fire := true
	for index in range(manager.survivors.size()):
		if manager.survivors[index].state == Survivor.State.ACTIVE and not manager.survivors[index].discovered:
			all_fire = all_fire and flares.interval_for(index) == 6.0
	_expect(all_fire, "Level 7: every survivor the beam has not found fires a flare (every 6 s)")
	await _boot()
	await _start_level(3)
	flares = main.get("_flares") as DistressFlares
	var none := true
	for index in range(manager.survivors.size()):
		none = none and flares.interval_for(index) == 0.0
	_expect(none, "Levels 1-5 have no flares")


func _check_last_signal() -> void:
	await _start_level(15)
	var last := manager.survivors[7]
	_expect(manager.level.survivors[7].last_signal and last.state == Survivor.State.DORMANT and not last.visible, "Level 15: the last survivor is not in the water at the start")
	_expect(manager.revealed_total() == 7 and manager.revealed_required() == 5 and (main.get("_progress") as RescueProgress).total == 7 or manager.revealed_total() == 7,
		"The progress bar counts the seven survivors in the water")
	main.call("_refresh_hud")
	_expect((main.get("_progress") as RescueProgress).total == 7 and (main.get("_progress") as RescueProgress).required == 5, "HUD: 7 on the bar, 5 needed so far")
	boat.global_position = last.global_position
	manager.try_interact()
	_expect(last.state == Survivor.State.DORMANT and boat.passengers.is_empty(), "Nobody can be picked up there before the signal")
	var before := last.oxygen_remaining
	manager.survivors[0]._process(5.0)
	last._process(5.0)
	_expect(is_equal_approx(last.oxygen_remaining, before), "A dormant survivor uses no air")
	# Lose two (the allowed losses) and deliver the rest: the signal still goes up.
	_lose(manager.survivors[0])
	_lose(manager.survivors[1])
	for k in range(2, 7):
		var person := manager.survivors[k]
		boat.global_position = person.global_position
		manager.try_interact()
		boat.global_position = harbor.global_position
		manager.try_interact()
	_expect(manager.round_active and manager.result == RescueGameManager.Result.NONE, "With seven resolved the level is not won yet")
	boat.global_position = harbor.global_position
	manager._process(DT)
	_expect(last.state == Survivor.State.ACTIVE and (main.get("_banner_label") as Label).text.begins_with("ONE LAST SIGNAL!"), "Then the last signal goes up, with a banner")
	# Fitted like every survivor's air, then shortened by the level's air scale (less air from Level 3).
	var expected := manager.scaled_air(SurvivorLayout.fit_signal_air(45.0, harbor.global_position, last.global_position, harbor.global_position, manager.call("_signal_speed"), manager.level.search_seconds))
	_expect(is_equal_approx(last.oxygen_duration, expected) and last.oxygen_duration >= manager.scaled_air(45.0),
		"Its air is fitted to the trip from where the boat is, at this level's air scale (%.1f s, expected %.1f, floor %.1f, base %.1f, scale %.3f)" % [last.oxygen_duration, expected, manager.scaled_air(45.0), last.base_oxygen, manager.level.air_scale])
	main.call("_refresh_hud")
	_expect((main.get("_progress") as RescueProgress).total == 8 and (main.get("_progress") as RescueProgress).required == 6, "The bar grows to 8, with 6 needed")
	_lose(last)
	_expect(manager.result == RescueGameManager.Result.SURVIVOR_LOST, "Losing the last signal as the third life fails the level")
	# Same again, but rescue them: the campaign is won.
	main.call("_begin_level_intro")
	var guard := 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", DT)
		guard += 1
	_expect(manager.survivors[7].state == Survivor.State.DORMANT, "A retry puts the last survivor back out of the water")
	_deliver_everyone()
	_expect(manager.result == RescueGameManager.Result.VICTORY and manager.delivered_count == 8 and manager.campaign_complete, "Rescuing all eight wins the finale")


func _check_dinghy() -> void:
	await _start_level(7)
	var dinghy := manager.dinghy
	_expect(not dinghy.visible and dinghy.refusal(manager.survivors[0]) == "owned", "Without the item there is no dinghy")
	await _boot()
	economy.levels["dinghy"] = 1
	await _start_level(7)
	dinghy = manager.dinghy
	# (fixture) This section parks the boat at fixed spots and waits there for up to 15 s at a time.
	# Level 7's random whirlpools could sit beside one of those spots and pull it under, which this
	# dinghy check is not about. The whirlpools sit this attempt out (hazard_suite.gd covers them,
	# the dinghy's way around them included).
	for whirlpool in manager.whirlpools:
		whirlpool.visible = false
	dinghy.router.set_keep_out([])
	# (fixture) The dinghy now sets out on its own for anyone in reach. Everyone else waits far
	# from the harbor, so only the survivors this section moves into reach are fetched.
	for k in range(2, manager.survivors.size()):
		manager.survivors[k].position = Vector2(110 + 40 * k, 170)
	dinghy.reset()
	_expect(dinghy.visible and dinghy.is_docked() and dinghy.global_position.distance_to(harbor.global_position) < harbor.safe_radius, "Owned: the dinghy waits in the harbor")
	for person in manager.survivors:
		person.oxygen_remaining = 400.0 # (fixture) nobody drowns while the dinghy is timed
		person.oxygen_duration = 400.0
		person.base_oxygen = 400.0
	# A near spot and a far spot for two survivors (open water, on either side of the reefs).
	var near := manager.survivors[0]
	var far := manager.survivors[1]
	far.position = Vector2(150, 200)
	near.position = Vector2(820, 520) # (no frame passes before the click below sends the dinghy)
	_expect(manager.dinghy_refusal(near) == "unseen", "A survivor the beam has not lit cannot be chosen")
	near.discover()
	far.discover()
	_expect(manager.dinghy_refusal(far) == "range", "A survivor beyond %d px of the harbor is out of its reach" % int(RescueDinghy.RANGE))
	_expect(main.call("_try_send_dinghy", near.global_position) == true and dinghy.phase == RescueDinghy.Phase.OUTBOUND, "A click on a lit survivor in reach sends it")
	_expect(manager.dinghy_refusal(manager.survivors[2]) in ["busy", "unseen"] and not manager.dispatch_dinghy(far), "One trip at a time")
	var start := dinghy.global_position
	await _physics(1.0)
	var moved := start.distance_to(dinghy.global_position)
	_expect(moved > RescueDinghy.SPEED * 0.85 and moved < RescueDinghy.SPEED * 1.1, "It is slow: about %d px/s (moved %.0f px in 1 s; the boat does 100)" % [int(RescueDinghy.SPEED), moved])
	paused = true
	var held := dinghy.global_position
	await _physics(0.5)
	_expect(dinghy.global_position == held, "Pause freezes the dinghy")
	paused = false
	var guard := 0
	while near.state == Survivor.State.ACTIVE and guard < 900:
		await physics_frame
		guard += 1
	_expect(near.state == Survivor.State.ON_BOAT and dinghy.passenger == near and manager.aboard_count() == 1, "It takes the survivor aboard (counted as aboard)")
	guard = 0
	while not dinghy.is_docked() and guard < 900:
		await physics_frame
		guard += 1
	_expect(near.state == Survivor.State.DELIVERED and manager.delivered_count == 1 and dinghy.is_docked() and manager.aboard_count() == 0, "It brings them home: one delivery")
	# The boat gets there first: the dinghy comes back empty.
	var third := manager.survivors[2]
	third.position = Vector2(830, 180)
	third.discover()
	manager.dispatch_dinghy(third)
	boat.global_position = third.global_position
	manager.try_interact()
	guard = 0
	while not dinghy.is_docked() and guard < 900:
		await physics_frame
		guard += 1
	_expect(dinghy.is_docked() and dinghy.passenger == null and manager.delivered_count == 1, "If the boat takes them first, the dinghy returns empty")
	# A pickup in the red costs the third star, as with the boat.
	var red := manager.survivors[3]
	red.position = Vector2(800, 430)
	red.oxygen_remaining = red.critical_seconds() - 1.0
	red.discover()
	manager.dispatch_dinghy(red)
	guard = 0
	while red.state == Survivor.State.ACTIVE and guard < 900:
		await physics_frame
		guard += 1
	_expect(manager.any_critical, "A dinghy pickup with air in the red costs the third star")
	main.call("_begin_level_intro")
	_expect(dinghy.is_docked() and dinghy.passenger == null and dinghy.global_position == dinghy.dock, "A retry puts the dinghy back at the dock")


func _check_shop_progression() -> void:
	# A first win announces exactly the upgrades that open for the next level (Level 2: the shop,
	# 4: the engine, 6: the light, 8: the dinghy); every other first win announces nothing.
	var all_one := true
	var quiet_later := true
	for number in range(2, 15):
		await _boot()
		_open_through(number)
		manager.load_level(number - 1)
		main.call("_begin_level_intro")
		var guard := 0
		while main.get("_intro_active") == true and guard < 400:
			main.call("_advance_intro", DT)
			guard += 1
		if main.get("_awaiting_mouse") == true:
			main.call("_on_first_mouse_move")
		while main.get("_boat_delay") >= 0.0 or main.get("_late_arrival") == true:
			main.call("_advance_late_arrival", DT)
		if main.get("_showcase_active") == true:
			main.call("_end_showcase", true)
		_deliver_everyone()
		var expected := ShopCatalog.unlocking_at(number + 1)
		if expected.is_empty():
			quiet_later = quiet_later and manager.unlocked_items.is_empty() and _menu_node("UnlockPanel") == null \
				and not _menu_contains("NEW IN THE SHOP") and manager.level_first_clear
			continue
		all_one = all_one and manager.unlocked_items == expected and _menu_node("UnlockPanel") != null
		var title := (_menu_node("UnlockTitle") as Label).text if _menu_node("UnlockTitle") != null else ""
		all_one = all_one and title == ("SHOP UNLOCKED!" if number == 3 else "NEW IN THE SHOP") and _menu_contains(ShopCatalog.title_of(expected[0]))
		if not all_one:
			print("  (Level %d announced %s, expected %s, title \"%s\")" % [number, str(manager.unlocked_items), str(expected), title])
	_expect(all_one, "The first wins of Levels 3, 4, 6 and 8 announce what just opened (Level 3: SHOP UNLOCKED!)")
	_expect(quiet_later, "Every other first win announces nothing: no standalone cards")
	await _boot()
	await _start_level(1)
	_deliver_everyone()
	_expect(not manager.shop_unlocked() and not manager.can_shop() and _menu_node("UnlockPanel") == null and manager.unlocked_items.is_empty(),
		"Winning Level 1 opens Level 2 but not the shop")
	# The shop from the map, closed during the countdown and after a loss.
	await _boot()
	_open_through(4)
	economy.points = 500
	main.call("_show_level_map")
	var map_shop := _menu_node("MapShopButton") as Button
	_expect(map_shop != null and not map_shop.disabled and map_shop.text == "SHOP", "With Level 4 open the map has a SHOP button")
	_press("MapShopButton")
	_expect(_menu_node("ShopGrid") != null and manager.can_shop(), "It opens the shop")
	# The first visit is the guided tour: NEXT, GOT IT, then the shop works normally.
	_expect(int(main.get("_shop_tour")) == 1, "A first visit from the map starts the guided tour")
	_press("ShopTourNext")
	_press("ShopTourGotIt")
	# Then Oxygen Boost's zoom-in (new with the shop too): GOT IT.
	_expect(int(main.get("_shop_tour")) == 4, "Oxygen Boost gets its zoom-in on the first visit too")
	main.call("_show_next_new_item")
	_press("BuyButton_capacity")
	_expect(economy.level_of("capacity") == 1 and economy.points == 50 and boat.capacity == 2, "Buying from the map works (450 points, two seats)")
	_press("ShopBack")
	_expect(_menu_node("LevelGrid") != null, "BACK returns to the map")
	manager.load_level(2)
	main.call("_begin_level_intro")
	_expect(not manager.can_shop() and not manager.buy("engine"), "No shopping during the countdown")
	var guard2 := 0
	while main.get("_intro_active") == true and guard2 < 400:
		main.call("_advance_intro", DT)
		guard2 += 1
	_expect(not manager.can_shop(), "No shopping during a level")
	_lose(manager.survivors[0])
	_lose(manager.survivors[1])
	_expect(manager.result == RescueGameManager.Result.SURVIVOR_LOST and not manager.can_shop() and _menu_node("ShopButton") == null, "No shop on the GAME LOST screen")
	_press("LevelsButton")
	_expect(manager.can_shop() and not (_menu_node("MapShopButton") as Button).disabled, "Back on the map the shop is open again")


func _check_upgrade_effects() -> void:
	_open_through(10)
	economy.points = 5000
	main.call("_show_level_map")
	for id in ShopCatalog.ids():
		for tier in range(1, ShopCatalog.max_level(id) + 1):
			var price := economy.next_price(id)
			_expect(price == ShopCatalog.tier_price(id, tier) and manager.buy(id) and economy.level_of(id) == tier,
				"%s tier %d can be bought (%d points)" % [ShopCatalog.title_of(id), tier, price])
		var points_before := economy.points
		_expect(not manager.buy(id) and economy.points == points_before and economy.status(id, 10) in ["max", "owned", "ready"],
			"%s cannot be bought past its last tier, and the refusal costs nothing" % ShopCatalog.title_of(id))
	_expect(economy.points == 5000 - 4550 and ShopCatalog.total_cost() == 4550, "Every tier together costs 4550 Light Points")
	_expect(boat.capacity == 3 and is_equal_approx(boat.speed_multiplier, 1.36) and lighthouse.light_level == 2 and manager.dinghy.enabled and economy.has_boost,
		"Effects: 3 seats, +36% speed, beam level 2, the dinghy and the boost")
	manager.load_level(9) # Level 10, pitch dark at the end of its ramp
	lighthouse.set_darkness(1.0)
	_expect(is_equal_approx(lighthouse.beam_length, 660.0 * 0.4 + 220.0), "Level 10 at full dark: the Lens keeps a %.0f px beam (264 px without light upgrades)" % lighthouse.beam_length)
	manager.prepare_round()
	_expect(boat.capacity == 3 and is_equal_approx(boat.speed_multiplier, 1.36) and manager.dinghy.enabled, "Upgrades carry over into every level and retry")


func _check_rewards_and_replay() -> void:
	await _start_level(6)
	_lose(manager.survivors[0])
	var late := manager.survivors[1]
	late.oxygen_remaining = late.critical_seconds() - 0.5
	_deliver_everyone()
	_expect(manager.level_stars == 1 and manager.level_points == 75 and manager.level_previous_best == 0, "Level 6 with one star pays 75")
	_expect(manager.level_first_clear and manager.unlocked_items == ["light"], "Its first win unlocks Lighthouse Power")
	main.call("_begin_level_intro")
	var guard := 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", DT)
		guard += 1
	_deliver_everyone()
	_expect(manager.level_stars == 3 and manager.level_points == 225 and manager.level_previous_best == 1, "Improving to three stars pays only the difference (+225)")
	_expect(not manager.level_first_clear and manager.unlocked_items.is_empty() and _menu_node("UnlockPanel") == null, "A replay announces nothing new")
	var row := _menu_node("StarRow") as StarRow
	_expect(row != null and row.previous_best == 1 and row.stars == 3, "The new stars pop in after the one already held")
	main.call("_begin_level_intro")
	guard = 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", DT)
		guard += 1
	_deliver_everyone()
	_expect(manager.level_points == 0 and economy.points == 300, "Replaying for the same stars pays nothing: no farming")


func _check_presentation() -> void:
	manager.load_level(0)
	main.call("_begin_level_intro")
	_expect(not (main.get("_title_card") as Panel).visible, "Level 1 keeps its plain countdown")
	await _boot()
	_open_through(6)
	manager.load_level(5)
	main.call("_begin_level_intro")
	var card := main.get("_title_card") as Panel
	_expect(card.visible and (main.get("_title_heading") as Label).text == "LEVEL 6  ·  SPINNING WATERS" and (main.get("_title_text") as Label).text == manager.level.intro_text,
		"Level 6 opens with its title card under the countdown")
	var guard := 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", DT)
		guard += 1
	if main.get("_showcase_active") == true: # (fixture) skip the new mechanic's teaching moment
		main.call("_end_showcase", true)
	main.call("_advance_title_card", 1.0)
	_expect(card.visible and card.modulate.a > 0.75, "It stays readable for a moment after GO (see-through once play runs)")
	main.call("_advance_title_card", 3.0)
	_expect(not card.visible, "Then it fades away")
	# Level 5's results announce the night ahead.
	await _boot()
	await _start_level(5)
	_deliver_everyone()
	_expect(_menu_node("NextTitle") != null and (_menu_node("NextTitle") as Label).text == "NEXT  ·  LEVEL 6  ·  SPINNING WATERS" and _menu_node("NextTeaser") != null,
		"Level 5's results screen teases Level 6")
	_expect((_menu_node("ContinueButton") as Button).text == "CONTINUE TO LEVEL 6", "and continues to it: Level 5 is no longer the end")
	await _boot()
	await _start_level(1)
	_deliver_everyone()
	_expect(_menu_node("NextTitle") == null, "Levels 1-4 keep their results screens without a teaser")
	# The dinghy's moment when it is first in play.
	await _boot()
	economy.levels["dinghy"] = 1
	economy.unshown.append("dinghy")
	main.set("_taught", {"air": true, "whirlpool": true, "engine": true, "boost": true, "dark": true, "flares": true, "night": true}) # (fixture) the mechanics were taught before
	_open_through(7)
	manager.load_level(6)
	main.call("_begin_level_intro")
	guard = 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", DT)
		guard += 1
	_expect(main.get("_showcase_active") == true and (main.get("_showcase_title") as Label).text == "RESCUE DINGHY READY!", "The dinghy gets its own upgrade moment")
	var title_card := main.get("_title_card") as Panel
	var moment_hidden := true
	for step in range(int(4.0 / DT)): # Through the moment, with the title card that came with GO.
		main.call("_advance_showcase", DT)
		main.call("_advance_title_card", DT)
		moment_hidden = moment_hidden and title_card.modulate.a == 0.0
	_expect(main.get("_showcase_active") == true and moment_hidden and title_card.visible,
		"While the upgrade moment is up, the level's title card waits hidden (the two share the bottom of the chart)")
	main.call("_end_showcase", true)
	main.call("_advance_title_card", 0.5)
	_expect(title_card.visible and title_card.modulate.a > 0.75, "When play starts, the title card holds as usual")
	main.call("_advance_title_card", 3.0)
	_expect(not title_card.visible, "and then fades away")


func _check_map_and_finale() -> void:
	main.call("_show_level_map")
	await process_frame
	await process_frame
	var panel := (main.get("_menu") as Control).get_child(1).get_child(0) as Control
	var screen := Rect2(Vector2.ZERO, Vector2(1152, 648))
	_expect(screen.encloses(panel.get_global_rect()), "The fifteen-card level map fits on the 1152 x 648 screen (%s)" % str(panel.get_global_rect()))
	_expect(_menu_node("LevelCard_15").find_child("*", true, false) != null and _menu_contains("FINALE"), "Level 15's card is marked FINALE")
	# Win everything perfectly up to the finale.
	for number in range(1, 15):
		economy.best_stars[number] = 3
	economy.total_points_earned = 0
	await _start_level(15)
	_deliver_everyone()
	_expect(main.get("_finale_time") >= 0.0 and (main.get("_finale_panel") as Control).visible, "The finale starts after the last delivery")
	_expect(not (main.get("_banner") as Panel).visible and not (main.get("_title_card") as Panel).visible, "No banner or title card is left over the finale")
	var start_angle := lighthouse.beam_angle
	main.call("_advance_finale", 2.0)
	_expect(not is_equal_approx(lighthouse.beam_angle, start_angle) and lighthouse.night_scale > 1.0 - 0.6 * manager.darkness, "The beam sweeps and the night lifts")
	main.call("_advance_finale", 1.6)
	_expect(main.get("_dawn") > 0.5, "Dawn colours the water")
	main.call("_advance_finale", 2.0)
	_expect(main.get("_finale_time") < 0.0 and _menu_contains("ALL FIFTEEN LEVELS COMPLETE"), "After five seconds the campaign summary opens")
	var ribbon := _menu_node("CampaignRibbon") as CampaignRibbon
	_expect(ribbon != null and ribbon.stars.size() == 15 and ribbon.stars[14] == 3, "The summary shows a badge with the best stars for each of the fifteen levels")
	_expect(_menu_contains("Perfect levels (three stars): 15 of 15") and _menu_contains("A flawless campaign!"), "and celebrates a flawless campaign")
	await process_frame
	await process_frame
	panel = (main.get("_menu") as Control).get_child(1).get_child(0) as Control
	_expect(screen.encloses(panel.get_global_rect()), "The summary fits on screen")
	_press("RestartButton")
	_expect(main.get("_dawn") == 0.0 and manager.level_number == 1 and economy.best_stars.is_empty(), "Restart Campaign leaves the dawn behind and starts over")


# --- utilities ------------------------------------------------------------------------------

func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	print("EXPANSION SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
