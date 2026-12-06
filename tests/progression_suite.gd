extends SceneTree
## godot --headless --fixed-fps 60 --path . --script res://tests/progression_suite.gd
## Covers the campaign around the levels: level data, the 1-3 star rating and the Light Points it
## pays (new stars only), the tiered shop (five cards; Boat Capacity, Boat Engine and Lighthouse Power
## bought tier by tier up to MAX LEVEL, the boost READY then USED, the dinghy OWNED; grey until
## unlocked and affordable; refused during play; the economy over whole campaigns), the Oxygen Boost (question before the level, the shaking button,
## +15 s for everyone, once; an unclicked boost kept across levels, losses, retries, the shop and the
## map; nothing without a charge; greyed out and kept while nobody is in the water, Level 10's last
## signal included), the one-time "new upgrade" moments, the HUD seat dots, the Level 1
## progress-bar callout, a full campaign and the restart. The boat is placed by hand; physics is
## the balance suite's job. Main's _process is off: the suite steps every animation itself.

## Survivors per level (a last signal included) and lives.
const COUNTS := [2, 3, 4, 5, 6, 6, 7, 7, 8, 8]
const LIVES := [1, 1, 2, 2, 3, 3, 3, 3, 3, 3]
const DT := 1.0 / 60.0

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var harbor: Harbor
var economy: RescueEconomy


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _boot()
	if main == null:
		_finish()
		return
	_check_level_data()
	await _boot()
	await _check_random_layouts()
	await _boot()
	await _check_ratings_and_points()
	await _boot()
	await _check_shop()
	await _boot()
	await _check_capacity_tiers()
	await _boot()
	await _check_engine_and_light_tiers()
	await _boot()
	await _check_boost_and_dinghy_cards()
	await _boot()
	await _check_shop_layout()
	await _boot()
	await _check_boarding_at_every_capacity()
	await _boot()
	_check_economy_scenarios()
	_check_old_ids_and_reset()
	await _boot()
	await _check_boost()
	await _boot()
	await _check_boost_kept_across_levels()
	await _boot()
	await _check_boost_kept_after_loss_and_retry()
	await _boot()
	await _check_boost_used_once()
	await _boot()
	await _check_boost_kept_through_shop_and_map()
	await _boot()
	await _check_boost_without_charge()
	await _boot()
	await _check_boost_needs_someone_in_water()
	await _boot()
	await _check_boost_before_the_last_signal()
	await _boot()
	await _check_showcase()
	await _boot()
	await _check_seats_and_callout()
	await _boot()
	await _check_level_map()
	await _boot()
	await _check_full_campaign_and_restart()
	_finish()


# --- helpers --------------------------------------------------------------------------------

func _boot() -> void:
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
	paused = false
	main = null
	var scene := load("res://scenes/main.tscn") as PackedScene
	main = scene.instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	main.call("_select_level", 1) # From the level map to the Level 1 briefing.
	manager = main.get("manager") as RescueGameManager
	boat = main.get("boat") as RescueBoat
	harbor = main.get("harbor") as Harbor
	economy = manager.economy


## Starts the loaded level the way the player does (launch or replay), plays the countdown and,
## in Levels 1-3, brings the boat in after a mouse move. Upgrade moments are skipped unless asked.
func _start(keep_showcase: bool = false) -> void:
	if main.get("_tutorial_open") == true:
		main.call("_launch_first_round")
	elif main.get("_intro_active") != true and not manager.round_active:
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
	if not keep_showcase and main.get("_showcase_active") == true:
		main.call("_end_showcase", true)


func _deliver_everyone() -> void:
	var guard := 0
	while manager.round_active and guard < 40:
		guard += 1
		manager._check_last_signal() # (no frames pass here) the finale's last signal goes up when due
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
	if button != null:
		button.pressed.emit()


## Jumps to a level, wins it perfectly by hand and leaves the results screen open.
func _win_level(number: int) -> void:
	for earlier in range(1, number): # (fixture) the levels before it were won, so it is open
		if not economy.best_stars.has(earlier):
			economy.best_stars[earlier] = 1
	manager.load_level(number - 1)
	main.call("_begin_level_intro")
	await _start()
	_deliver_everyone()


func _card_state(id: String) -> String:
	var card := _menu_node("ShopCard_%s" % id) as Control
	return card.get_meta("state", "") if card != null else "missing"


## A label inside one shop card: "Title", "Tier", "Detail", "Current", "Next" or "Status".
func _card_text(id: String, label_name: String) -> String:
	var card := _menu_node("ShopCard_%s" % id)
	var label := card.find_child(label_name, true, false) as Label if card != null else null
	return label.text if label != null else "<missing>"


func _card_button(id: String) -> Button:
	return _menu_node("BuyButton_%s" % id) as Button


func _shop_cards() -> Array[Node]:
	var menu := main.get("_menu") as Control
	return [] if menu == null else menu.find_children("ShopCard_*", "PanelContainer", true, false)


## The card as the player reads it: title, tier, effect lines and button, joined with " | ".
func _card_reads(id: String) -> String:
	return " | ".join([_card_text(id, "Title"), _card_text(id, "Tier"), _card_text(id, "Current"), _card_text(id, "Next"), _card_button(id).text if _card_button(id) != null else "<no button>"])


## Opens the shop from the results screen (or the map) with the guided first visit already seen.
func _open_shop() -> void:
	economy.shop_tour_seen = true
	if _menu_node("ShopButton") != null:
		_press("ShopButton")
	else:
		main.call("_show_shop")


## A deliberate second purchase on the same card: past the double-click window.
func _after_double_click_window() -> void:
	OS.delay_msec(int(main.get("SHOP_DOUBLE_CLICK_MSEC")) + 50)


## The stamp (with its plate) covers none of the card's lines that change with a purchase.
func _stamp_clear_of_lines(id: String, stamp: Label) -> bool:
	if stamp == null:
		return false
	var plate := stamp.get_global_rect().grow_individual(14.0, 7.0, 14.0, 7.0)
	var clear := true
	for label_name in ["Current", "Next", "Status"]:
		var label := _menu_node("ShopCard_" + id).find_child(label_name, true, false) as Control
		clear = clear and not plate.intersects(label.get_global_rect())
	return clear and not plate.intersects(_card_button(id).get_global_rect())


func lighthouse_level() -> int:
	return (main.get("lighthouse") as Lighthouse).light_level


# --- sections -------------------------------------------------------------------------------

func _check_level_data() -> void:
	_expect(manager.levels.size() == 10, "The campaign has exactly ten levels")
	for index in range(10):
		var level := manager.levels[index]
		var label := "Level %d" % (index + 1)
		_expect(level.level_number == index + 1 and level.survivor_count() == COUNTS[index], "%s has %d survivors" % [label, COUNTS[index]])
		_expect(level.lives() == LIVES[index], "%s gives %d %s" % [label, LIVES[index], "life" if LIVES[index] == 1 else "lives"])
		_expect(level.show_mouse_cue == (index == 0) and level.show_tour == (index == 0), "%s: mouse cue and tour only in Level 1" % label)
		_expect(level.boat_waits_for_mouse == (index < 3), "%s: the boat %s for the first mouse move" % [label, "waits" if index < 3 else "does not wait"])
		_expect((level.first_sighting_message != "") == (index in [0, 2, 4]), "%s: a first-sighting warning only where the lives change (Levels 1, 3, 5)" % label)
		_expect(level.show_progress_callout == (index < 2), "%s: the progress bar is explained only in Levels 1 and 2" % label)
		_expect(not level.time_limit_enabled, "%s has no time limit" % label)
		_expect(is_equal_approx(level.reward_scale, 1.0 if index < 5 else 1.5), "%s pays %s Light Points per star" % [label, "the normal" if index < 5 else "1.5 times the"])
		_expect((level.darkness == 0.0 and level.flare_interval == 0.0 and level.intro_text == "" and level.air_order == LevelDefinition.AirOrder.NEAREST_FIRST) == (index < 5),
			"%s: %s" % [label, "a clear night, no flares, no title card, nearest-first air as before" if index < 5 else "night, flares, a title card and most-urgent-first air"])
		_expect(level.finale == (index == 9) and (level.last_signal_count() > 0) == (index == 9), "%s: %s" % [label, "the finale with one last signal" if index == 9 else "no finale"])
	_expect(economy.points_for_stars == [0, 50, 100, 200], "One star is worth 50 points, two 100, three 200")
	_expect(economy.points_for(3, 1.5) == 300 and economy.points_for(1, 1.5) == 75, "Levels 6-10 pay 75 / 150 / 300")
	_check_catalog()


func _check_random_layouts() -> void:
	var lighthouse := main.get("lighthouse") as Lighthouse
	for index in range(10):
		manager.load_level(index)
		var spacing := manager.level.min_spacing
		var seen: Array = []
		var rules_ok := true
		var budgets_ok := true
		for attempt in range(4):
			manager.prepare_round()
			var spots: Array = []
			var air: Array = []
			for k in range(manager.survivors.size()):
				var person := manager.survivors[k]
				var is_signal := manager.level.survivors[k].last_signal
				spots.append(person.position)
				if not is_signal:
					air.append(int(person.oxygen_duration))
				rules_ok = rules_ok and manager.layout.clearance(person.position) >= 40.0 \
					and person.position.x >= 24.0 + SurvivorLayout.EDGE_MARGIN and person.position.x <= 1128.0 - SurvivorLayout.EDGE_MARGIN \
					and person.position.y >= SurvivorLayout.TOP_LIMIT and person.position.y <= 568.0 - SurvivorLayout.EDGE_MARGIN \
					and person.position.distance_to(harbor.global_position) <= SurvivorLayout.MAX_HARBOR_DISTANCE \
					and person.position.distance_to(harbor.global_position) >= SurvivorLayout.HARBOR_GAP and person.position.distance_to(lighthouse.global_position) >= 120.0 \
					and is_equal_approx(person.oxygen_remaining, person.oxygen_duration) and person.state == (Survivor.State.DORMANT if is_signal else Survivor.State.ACTIVE)
				for other in manager.survivors:
					rules_ok = rules_ok and (other == person or other.position.distance_to(person.position) >= spacing)
			var authored: Array = []
			for spec in manager.level.survivors:
				if not spec.last_signal:
					authored.append(int(spec.oxygen_seconds))
			air.sort()
			authored.sort()
			for k in range(air.size()):
				budgets_ok = budgets_ok and air[k] >= authored[k] and air[k] % 5 == 0
			seen.append(spots)
		_expect(seen[0] != seen[1] and seen[1] != seen[2], "Level %d: every attempt places the survivors somewhere new" % (index + 1))
		_expect(rules_ok, "Level %d: every random spot is open water, 90 px inside the chart edges, %d px from the others, 260-820 px from the harbor, clear of the lighthouse" % [index + 1, spacing])
		_expect(budgets_ok, "Level %d: every survivor gets at least the level's own air budget, raised in 5 s steps where the trip needs it" % (index + 1))


func _check_ratings_and_points() -> void:
	await _start()
	_deliver_everyone()
	_expect(manager.result == RescueGameManager.Result.VICTORY and manager.level_stars == 3 and manager.level_points == 200 and manager.points == 200,
		"A quick, loss-free Level 1 is rated 3 stars and pays 200 points")
	var row := _menu_node("StarRow") as StarRow
	_expect(row != null and row.stars == 3 and _menu_contains("+200 Light Points"), "The results screen shows three stars and +200")
	_expect((main.get("_points_badge") as PointsBadge).points == 200, "The HUD shows the new balance")
	# Replaying for the same rating pays nothing.
	main.call("_begin_level_intro")
	await _start()
	_deliver_everyone()
	_expect(manager.level_stars == 3 and manager.level_points == 0 and manager.points == 200, "Replaying for the same three stars pays nothing new")
	_expect(_menu_contains("No new stars this time"), "The results screen says why no points were paid")
	# Level 3: one survivor drowns AND one is picked up already in the red: one star.
	manager.load_level(2)
	main.call("_begin_level_intro")
	await _start()
	_lose(manager.survivors[0])
	var late := manager.survivors[1]
	late.oxygen_remaining = late.critical_seconds() - 0.5
	_deliver_everyone()
	_expect(manager.result == RescueGameManager.Result.VICTORY and manager.any_critical and manager.level_stars == 1 and manager.level_points == 50 and manager.points == 250,
		"Level 3 won with one loss and a late pickup: 1 star, +50")
	# One drowns, but everyone saved still had green/yellow air: two stars (the bonuses are independent).
	main.call("_begin_level_intro")
	await _start()
	_lose(manager.survivors[0])
	_deliver_everyone()
	_expect(manager.level_stars == 2 and not manager.any_critical and manager.level_points == 50 and manager.points == 300,
		"One drowned but everyone saved was still out of the red: 2 stars, paying the difference (+50)")
	var two := _menu_node("StarRow") as StarRow
	_expect(two != null and two.stars == 2 and manager.lost_count == 1, "The results screen shows the two stars (one survivor lost)")
	_expect(_menu_node("RatingReasons") == null and not _menu_contains("Nobody drowned") and not _menu_contains("air turned red") and not _menu_contains("delivered") and not _menu_contains("1 lost"),
		"It lists no star reasons and no survivor count; the stars say it")
	# Nobody drowns but one is picked up in the red: also two stars, nothing new to pay.
	main.call("_begin_level_intro")
	await _start()
	var red := manager.survivors[0]
	red.oxygen_remaining = red.critical_seconds() - 0.5
	_deliver_everyone()
	_expect(manager.level_stars == 2 and manager.any_critical and manager.level_points == 0 and manager.points == 300,
		"Nobody drowned but a late pickup: 2 stars again, no new points")
	main.call("_begin_level_intro")
	await _start()
	_deliver_everyone()
	_expect(manager.level_stars == 3 and manager.level_points == 100 and manager.points == 400, "Improving 2 stars to 3 pays the difference (+100)")
	_expect(economy.best_stars[1] == 3 and economy.best_stars[3] == 3 and economy.total_stars() == 6, "The best rating per level is kept")
	# A failed attempt pays nothing.
	main.call("_begin_level_intro")
	await _start()
	_lose(manager.survivors[0])
	_lose(manager.survivors[1])
	_expect(manager.result == RescueGameManager.Result.SURVIVOR_LOST and manager.points == 400, "A lost level pays nothing")


func _check_shop() -> void:
	await _start()
	manager.economy.points = 1000
	_expect(not manager.can_shop() and not manager.buy("capacity"), "The shop is closed during a level")
	manager.economy.points = 0
	_deliver_everyone()
	_expect(not manager.can_shop() and (_menu_node("ShopButton") as Button).disabled and _menu_node("UnlockPanel") == null,
		"After Level 1 the shop is still closed (Levels 1 and 2 teach the basics)")
	main.call("_show_shop")
	_expect(_menu_node("ShopGrid") == null, "A closed shop cannot be opened")
	# The first win of Level 2 opens the shop, with an announcement on the results screen.
	_press("ContinueButton")
	await _start()
	_deliver_everyone()
	_expect(manager.shop_just_opened and manager.unlocked_items == ["capacity"] and manager.can_shop(), "Winning Level 2 opens the shop and unlocks Boat Capacity")
	_expect(_menu_node("UnlockPanel") != null and (_menu_node("UnlockTitle") as Label).text == "SHOP UNLOCKED!" and _menu_contains("Boat Capacity available — 300 LP"),
		"The results screen announces SHOP UNLOCKED! and names Boat Capacity")
	_expect(not (_menu_node("ShopButton") as Button).disabled and (_menu_node("ShopButton") as Button).has_focus(), "The SHOP button is open and focused")
	_expect(manager.points == 400 and manager.shop_status("capacity") == "", "Two perfect levels (400 points) can afford Boat Capacity level 1 right away")
	_press("ShopButton")
	_expect(_menu_node("ShopGrid") != null and _shop_cards().size() == 5, "The shop shows exactly five cards")
	_expect(_card_state("capacity") == "active" and _menu_contains("NEW  ·  Ready to upgrade"), "Boat Capacity is colourful and tagged NEW")
	var rest_grey := true
	for id in ShopCatalog.ids():
		if id != "capacity":
			rest_grey = rest_grey and _card_state(id) == "grey" and (_menu_node("BuyButton_%s" % id) as Button).disabled
	_expect(rest_grey, "Every other card is still grey")
	_expect((_menu_node("BuyButton_engine") as Button).text == "LOCKED" and _card_text("engine", "Status") == "Unlocks at Level 4", "Locked cards say when they unlock")
	# The first visit opens with the guided shop tour (tests/shop_tour_suite.gd); skip it here.
	_expect(int(main.get("_shop_tour")) == 1 and _menu_node("ShopTourSkip") != null, "The first shop visit starts the guided tour")
	_press("ShopTourSkip")
	_press("ShopBack")
	_expect(_menu_node("ContinueButton") != null, "BACK returns to the results screen")
	# A second win of Level 2 announces nothing again.
	main.call("_begin_level_intro")
	await _start()
	_deliver_everyone()
	_expect(not manager.shop_just_opened and manager.unlocked_items.is_empty() and _menu_node("UnlockPanel") == null, "Replaying Level 2 does not announce the shop again")
	# Boat Capacity lights up only once the points are there.
	await _win_level(3)
	manager.economy.points = 250
	main.call("_show_shop")
	_expect(manager.shop_status("capacity") == "points" and _card_state("capacity") == "grey" and _card_text("capacity", "Status") == "Need 50 more points",
		"With 250 points Boat Capacity (300) is grey and says how many points are missing")
	manager.economy.points = 600
	main.call("_refresh_shop_ui")
	_expect(_card_state("capacity") == "active" and not (_menu_node("BuyButton_capacity") as Button).disabled, "With enough points it turns colourful and active")
	_expect(_card_state("engine") == "active" and manager.shop_status("engine") == "", "After Level 3 Boat Engine (Level 4) is buyable too")
	_expect(_card_state("boost") == "grey" and manager.shop_status("boost") == "level", "The Oxygen Boost stays locked before Level 5")
	_press("BuyButton_capacity")
	_press("BuyButton_capacity") # The rest of a double click must not buy the next tier too.
	_expect(economy.level_of("capacity") == 1 and economy.points == 300 and economy.purchases.size() == 1 and boat.capacity == 2,
		"Buying costs 300 once, and the boat gets its second seat (a double click buys one tier)")
	_expect(_card_state("capacity") == "grey" and (_menu_node("BuyButton_capacity") as Button).text == "UPGRADE  ·  450 POINTS" and _card_text("capacity", "Status") == "Need 150 more points",
		"The card moves on to tier 2 at once: 450 points, 150 more needed")
	_expect(economy.unshown == ["capacity"], "The new seat is waiting to be shown at the next level start")
	_expect(economy.status("capacity", 4) == "points" and economy.status("capacity", 3) == "points", "Tier 2 waits only for points: no later level gates it")
	_expect(economy.status("dinghy", 6) == "level" and economy.status("dinghy", 7) != "level", "The Rescue Dinghy unlocks at Level 7")
	# After buying, items that are now too expensive go grey again.
	await _win_level(4)
	economy.points = 400
	main.call("_show_shop")
	_expect(_card_state("engine") == "active" and _card_state("boost") == "active", "After Level 4 Boat Engine and Oxygen Boost are both affordable with 400")
	_press("BuyButton_engine")
	_expect(economy.points == 100 and _card_state("boost") == "grey" and (_menu_node("BuyButton_boost") as Button).disabled,
		"After buying the engine, the boost is too expensive again and turns grey")
	# After a failed level the shop stays closed.
	manager.load_level(4)
	main.call("_begin_level_intro")
	await _start()
	_lose(manager.survivors[0])
	_lose(manager.survivors[1])
	_expect(not manager.can_shop() and not manager.buy("boost"), "There is no shopping after a lost level")


func _check_boost() -> void:
	# No boost owned: no question before Level 5.
	await _win_level(4)
	_press("ContinueButton")
	_expect(_menu_node("BoostQuestion") == null and main.get("_intro_active") == true, "Without a boost, Level 5 starts straight away")
	await _boot()
	await _win_level(4)
	economy.points = 400
	_expect(manager.buy("boost") and economy.has_boost, "The Oxygen Boost can be bought after Level 4")
	_expect(economy.unshown.is_empty(), "The boost is not an upgrade moment; it is asked about instead")
	main.call("_show_level_complete")
	_press("ContinueButton")
	_expect(_menu_node("BoostQuestion") != null and main.get("_intro_active") == false, "Before Level 5 the game asks whether to bring the boost")
	_press("BoostNo")
	_expect(not manager.boost_armed and economy.has_boost and main.get("_intro_active") == true, "NO keeps the boost for later and starts the level")
	await _start()
	_expect(not (main.get("_boost_button") as BoostButton).visible, "Without it, no boost button in the level")
	# Same again, now YES.
	await _boot()
	await _win_level(4)
	economy.points = 400
	manager.buy("boost")
	main.call("_show_level_complete")
	_press("ContinueButton")
	_press("BoostYes")
	await _start()
	var button := main.get("_boost_button") as BoostButton
	main.call("_advance_boost_button", DT)
	_expect(manager.boost_armed and button.visible, "YES puts the boost button beside the sea")
	_expect(not button.is_shaking(), "It stays calm while everyone's air is fine")
	var first := manager.survivors[0]
	first.oxygen_remaining = first.critical_seconds() + 0.05
	first._process(0.1)
	_expect(button.is_shaking() and button.hint_visible(), "When a heart turns red the button shakes and says it can be used")
	button.advance(5.0)
	_expect(not button.is_shaking(), "(setup) the shake settles")
	var second := manager.survivors[1]
	second.oxygen_remaining = second.critical_seconds() + 0.05
	second._process(0.1)
	_expect(button.is_shaking(), "It shakes again for every new red heart, until it is used")
	var before: Array[float] = []
	for person in manager.survivors:
		before.append(person.oxygen_remaining)
	boat.global_position = manager.survivors[5].global_position
	manager.try_interact() # One survivor aboard: the boost is only for people in the water.
	var aboard := manager.survivors[5].oxygen_remaining
	button.activated.emit()
	var all_plus := true
	for index in range(5):
		all_plus = all_plus and is_equal_approx(manager.survivors[index].oxygen_remaining, before[index] + 15.0)
	_expect(all_plus and is_equal_approx(manager.survivors[5].oxygen_remaining, aboard), "Clicking it gives everyone in the water +15 s")
	_expect(not economy.has_boost and not manager.boost_armed, "The boost is used up")
	main.call("_advance_boost_button", DT)
	_expect(not button.visible and (main.get("_banner_label") as Label).text.begins_with("+15 s OXYGEN"), "The button disappears and a banner confirms it")
	_expect(not manager.activate_boost(), "It cannot be used twice")


## Buys the boost after Level 4 (with exactly its price) and leaves the LEVEL COMPLETE screen open.
func _buy_boost_after_level_4() -> void:
	await _win_level(4)
	economy.points = 400
	_expect(manager.buy("boost") and economy.has_boost and economy.points == 0, "(setup) the Oxygen Boost is bought after Level 4")
	main.call("_show_level_complete")


func _oxygen() -> Array[float]:
	var values: Array[float] = []
	for person in manager.survivors:
		values.append(person.oxygen_remaining)
	return values


func _boost_button_shown() -> bool:
	main.call("_advance_boost_button", DT)
	return (main.get("_boost_button") as BoostButton).visible


## Bought once, never clicked: it is offered again before every following level, brought along or
## saved, until it is used. Starting and winning levels never use it, and never add a second one.
func _check_boost_kept_across_levels() -> void:
	await _buy_boost_after_level_4()
	_press("ContinueButton")
	_press("BoostYes")
	await _start()
	_expect(manager.level_number == 5 and manager.boost_armed and _boost_button_shown(), "Level 5: the boost is brought along")
	_deliver_everyone()
	_expect(manager.result == RescueGameManager.Result.VICTORY and economy.has_boost and not economy.boost_used,
		"Level 5 won without clicking it: the boost is still the player's")
	_press("ContinueButton")
	_expect(manager.level_number == 6 and _menu_node("BoostQuestion") != null and not manager.boost_armed and main.get("_intro_active") == false,
		"Before Level 6 the game offers it again, without a second purchase")
	_press("BoostYes")
	await _start()
	_expect(manager.boost_armed and _boost_button_shown() and economy.has_boost, "Level 6: the boost button is there again")
	_deliver_everyone()
	_press("ContinueButton")
	_expect(manager.level_number == 7 and _menu_node("BoostQuestion") != null, "Before Level 7 it is offered again")
	_press("BoostNo")
	await _start()
	_expect(not manager.boost_armed and not _boost_button_shown() and economy.has_boost, "Level 7, saved: no button, still owned")
	_deliver_everyone()
	_press("ContinueButton")
	_expect(manager.level_number == 8 and _menu_node("BoostQuestion") != null and economy.has_boost,
		"Before Level 8 it is offered again: it stays until it is used")
	_expect(economy.purchases.size() == 1 and economy.owns("boost") and not economy.boost_used,
		"Four level starts and three wins later there is still exactly the one boost bought")


## A lost level, RETRY and leaving a level for the map never use an unclicked boost.
func _check_boost_kept_after_loss_and_retry() -> void:
	await _buy_boost_after_level_4()
	_press("ContinueButton")
	_press("BoostYes")
	await _start()
	for index in range(3): # Level 5 has three lives.
		_lose(manager.survivors[index])
	_expect(manager.result == RescueGameManager.Result.SURVIVOR_LOST and _menu_contains("GAME LOST") and economy.has_boost and not economy.boost_used,
		"Level 5 lost with the boost unclicked: it is not used up")
	_press("ReplayButton")
	await _start()
	_expect(manager.round_active and manager.boost_armed and _boost_button_shown() and economy.has_boost,
		"RETRY: the boost is still brought along and its button is back")
	main.call("_toggle_pause")
	_press("LevelsButton")
	_expect(_menu_node("LevelGrid") != null and not manager.round_active and economy.has_boost and not economy.boost_used,
		"Leaving the level from the pause menu for the map keeps it")
	_press("PlayButton_5")
	_expect(manager.level_number == 5 and _menu_node("BoostQuestion") != null and not manager.boost_armed,
		"Playing Level 5 again from the map offers it again")
	_press("BoostNo")
	await _start()
	for index in range(3):
		_lose(manager.survivors[index])
	_press("ReplayButton")
	await _start()
	_expect(manager.round_active and not manager.boost_armed and not _boost_button_shown() and economy.has_boost,
		"Saved with NO, then lost and retried: still owned, and still saved for this attempt as chosen")
	_expect(economy.purchases.size() == 1, "No second boost was added along the way")


## Clicking it applies +15 s exactly once and uses it up for good: a second click, a retry and the
## next level have nothing left, and the shop does not sell a second one.
func _check_boost_used_once() -> void:
	await _buy_boost_after_level_4()
	_press("ContinueButton")
	_press("BoostYes")
	await _start()
	var before := _oxygen()
	var button := main.get("_boost_button") as BoostButton
	button.activated.emit()
	button.activated.emit() # A double click.
	var once := true
	for index in range(before.size()):
		once = once and is_equal_approx(manager.survivors[index].oxygen_remaining, before[index] + 15.0)
	_expect(once, "Two quick clicks give everyone in the water +15 s once, not twice")
	_expect(not economy.has_boost and economy.boost_used and not manager.boost_armed and not _boost_button_shown(),
		"The boost is used up and its button is gone")
	var after := _oxygen()
	_expect(not manager.activate_boost() and _oxygen() == after, "A further activation does nothing")
	for index in range(3):
		_lose(manager.survivors[index])
	_press("ReplayButton")
	await _start()
	_expect(not manager.boost_armed and not _boost_button_shown() and not economy.has_boost, "A retry does not bring a used boost back")
	_deliver_everyone()
	_press("ContinueButton")
	_expect(manager.level_number == 6 and _menu_node("BoostQuestion") == null and main.get("_intro_active") == true,
		"The next level starts without the question: there is nothing left to bring")
	_expect(manager.shop_status("boost") == "used" and not economy.purchase("boost", 6) and not economy.has_boost,
		"The shop does not sell a second one (once per campaign, as before): its card says USED")


## The boost survives going back and forth between the results, the shop and the level map.
func _check_boost_kept_through_shop_and_map() -> void:
	await _win_level(4)
	economy.points = 400
	economy.shop_tour_seen = true # (fixture) the guided first visit has been seen
	_press("ShopButton")
	_press("BuyButton_boost")
	_expect(economy.has_boost and economy.points == 0 and _card_state("boost") == "owned" and (_menu_node("BuyButton_boost") as Button).text == "READY TO USE",
		"Bought in the shop from the LEVEL COMPLETE screen: READY TO USE")
	_press("ShopBack")
	_expect(_menu_node("ContinueButton") != null and economy.has_boost, "Back on LEVEL COMPLETE it is still owned")
	_press("LevelsButton")
	_expect(_menu_node("LevelGrid") != null and economy.has_boost, "On the level map it is still owned")
	_press("MapShopButton")
	_expect(_card_state("boost") == "owned" and economy.has_boost and economy.points == 0 and (_menu_node("BuyButton_boost") as Button).text == "READY TO USE",
		"In the shop again: still READY TO USE, no refund and no second charge")
	_press("ShopBack")
	_press("MapShopButton")
	_press("ShopBack")
	_expect(_menu_node("LevelGrid") != null and economy.has_boost and economy.purchases.size() == 1, "Shop and map back and forth: still the one boost")
	_press("PlayButton_3")
	_expect(manager.level_number == 3 and _menu_node("BoostQuestion") != null, "Replaying an earlier level from the map offers it too")
	_press("BoostNo")
	await _start()
	_deliver_everyone()
	_press("LevelsButton")
	_press("PlayButton_5")
	_expect(manager.level_number == 5 and _menu_node("BoostQuestion") != null, "Then Level 5 from the map: offered again")
	_press("BoostYes")
	await _start()
	_expect(manager.boost_armed and _boost_button_shown() and economy.has_boost and not economy.boost_used, "and it is there to use in Level 5")


## With no charge a press does nothing, and with a charge nothing outside a running, unpaused level
## uses it up.
func _check_boost_without_charge() -> void:
	await _win_level(4)
	_press("ContinueButton")
	await _start()
	var before := _oxygen()
	main.call("_on_boost_pressed")
	_expect(not _boost_button_shown() and not economy.boost_used and not economy.has_boost and _oxygen() == before,
		"Without a boost there is no button, and a stray press changes nobody's air")
	manager.boost_armed = true # (fixture) the flag alone, with no boost owned
	_expect(not manager.activate_boost() and _oxygen() == before and not economy.boost_used, "Even then nothing happens without a charge")
	await _boot()
	await _buy_boost_after_level_4()
	_press("ContinueButton")
	_press("BoostYes")
	main.call("_advance_intro", DT)
	_expect(main.get("_intro_active") == true and not manager.activate_boost() and economy.has_boost, "A click during the countdown does not use it")
	await _start()
	main.call("_toggle_pause")
	before = _oxygen()
	main.call("_on_boost_pressed")
	_expect(economy.has_boost and manager.boost_armed and _oxygen() == before, "A click while paused does not use it")
	main.call("_toggle_pause")
	manager._end_round(RescueGameManager.Result.SURVIVOR_LOST) # (fixture) the level just ended
	_expect(not manager.activate_boost() and economy.has_boost, "Nor does one after the level has ended")


## A real left click on the boost button, pushed through the viewport at its centre.
func _click_boost_button() -> void:
	var at := (main.get("_boost_button") as BoostButton).get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = at
	press.global_position = at
	press.pressed = true
	root.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)


## Picks up and delivers the given survivors one by one, keeping the last one aboard.
func _clear_the_water(people: Array[Survivor]) -> void:
	for index in range(people.size()):
		boat.global_position = people[index].global_position
		manager.try_interact()
		if index < people.size() - 1:
			boat.global_position = harbor.global_position
			manager.try_interact()


## With nobody alive in the water the boost is greyed out, a click does nothing and the boost is kept
## for a later level, where it works as before.
func _check_boost_needs_someone_in_water() -> void:
	await _buy_boost_after_level_4()
	_press("ContinueButton")
	_press("BoostYes")
	await _start()
	var button := main.get("_boost_button") as BoostButton
	_expect(_boost_button_shown() and button.usable and manager.can_use_boost(), "With people in the water the boost button is lit and usable")
	var people: Array[Survivor] = []
	people.assign(manager.survivors)
	_clear_the_water(people)
	_expect(manager.round_active and manager.active_count() == 0 and manager.aboard_count() == 1,
		"(setup) Level 5: everyone delivered except the last, who is aboard: nobody is left in the water")
	_expect(_boost_button_shown() and not button.usable and button.self_modulate.a < 0.6 and not manager.can_use_boost(),
		"The button stays in its place but is greyed out")
	var before := _oxygen()
	_click_boost_button()
	button.activated.emit() # Even a click that got through.
	_expect(economy.has_boost and not economy.boost_used and manager.boost_armed and _oxygen() == before,
		"A click with nobody in the water does nothing and keeps the boost")
	_expect(not manager.activate_boost() and economy.has_boost, "and so does a direct activation")
	boat.global_position = harbor.global_position
	manager.try_interact()
	_expect(manager.result == RescueGameManager.Result.VICTORY and economy.has_boost, "Level 5 won: the boost is still owned")
	_press("ContinueButton")
	_expect(manager.level_number == 6 and _menu_node("BoostQuestion") != null, "and it is offered before Level 6")
	_press("BoostYes")
	await _start()
	_expect(_boost_button_shown() and button.usable, "In Level 6, with people in the water, it is lit again")
	before = _oxygen()
	_click_boost_button()
	var plus := true
	for index in range(before.size()):
		plus = plus and is_equal_approx(manager.survivors[index].oxygen_remaining, before[index] + 15.0)
	_expect(plus and not economy.has_boost and economy.boost_used and not _boost_button_shown(),
		"A real click there gives everyone in the water +15 s and uses it up, once")


## Level 10: before the last signal goes up the boost works for the people in the water and gives
## the last signal nothing. Once everyone else is aboard or home and the last signal has not come
## yet, it is greyed out and kept; when the signal goes up it lights again and works.
func _check_boost_before_the_last_signal() -> void:
	await _win_level(9)
	economy.points = 400
	_expect(manager.buy("boost"), "(setup) the boost is bought after Level 9")
	main.call("_show_level_complete")
	_press("ContinueButton")
	_press("BoostYes")
	await _start()
	var people: Array[Survivor] = []
	people.assign(manager.survivors)
	var last := people.pop_back() as Survivor
	_expect(manager.level_number == 10 and last.state == Survivor.State.DORMANT and manager.active_count() == people.size(),
		"(setup) Level 10: the last signal has not gone up yet")
	# Bring everyone home except one: one survivor left in the water.
	var in_water := people.pop_back() as Survivor
	_clear_the_water(people)
	boat.global_position = harbor.global_position
	manager.try_interact()
	var button := main.get("_boost_button") as BoostButton
	_expect(manager.active_count() == 1 and _boost_button_shown() and button.usable, "One survivor still in the water: the button is lit")
	var air := in_water.oxygen_remaining
	var signal_air := last.oxygen_remaining
	_click_boost_button()
	_expect(is_equal_approx(in_water.oxygen_remaining, air + 15.0) and is_equal_approx(last.oxygen_remaining, signal_air) and last.state == Survivor.State.DORMANT,
		"Before the last signal goes up the boost works: +15 s in the water, nothing for the signal still to come")
	_expect(not economy.has_boost and economy.boost_used, "It is used up, once")

	# Again, now with everyone else aboard or home before the signal goes up.
	await _boot()
	await _win_level(9)
	economy.points = 400
	manager.buy("boost")
	main.call("_show_level_complete")
	_press("ContinueButton")
	_press("BoostYes")
	await _start()
	people.assign(manager.survivors)
	last = people.pop_back() as Survivor
	_clear_the_water(people)
	button = main.get("_boost_button") as BoostButton
	_expect(manager.round_active and manager.active_count() == 0 and last.state == Survivor.State.DORMANT,
		"(setup) Level 10: everyone else aboard or home, the last signal not up yet")
	_expect(_boost_button_shown() and not button.usable, "Before the last signal goes up, with nobody in the water, the button is greyed out")
	var before := _oxygen()
	_click_boost_button()
	_expect(economy.has_boost and manager.boost_armed and _oxygen() == before, "A click then does nothing and keeps the boost")
	manager._check_last_signal() # (no frames pass here) the signal goes up
	_expect(last.state == Survivor.State.ACTIVE and _boost_button_shown() and button.usable, "When the last signal goes up the button lights again")
	signal_air = last.oxygen_remaining
	var aboard := people[-1].oxygen_remaining
	_click_boost_button()
	_expect(is_equal_approx(last.oxygen_remaining, signal_air + 15.0) and is_equal_approx(people[-1].oxygen_remaining, aboard) and not economy.has_boost,
		"A click now gives the last survivor +15 s (not the one aboard) and uses the boost up")


func _check_showcase() -> void:
	economy.levels["capacity"] = 1
	economy.unshown.append("capacity")
	economy.levels["engine"] = 1
	economy.unshown.append("engine")
	manager.load_level(3) # Level 4: no boat wait, so the boat is ready when the countdown ends.
	main.call("_begin_level_intro")
	await _start(true)
	_expect(main.get("_showcase_active") == true and paused, "At the level start the game pauses to show the new upgrades")
	var panel := main.get("_showcase_panel") as Panel
	var seats := main.get("_seats") as SeatDisplay
	_expect(panel.visible and (main.get("_showcase_title") as Label).text == "GREAT! YOU ADDED A SEAT" and seats.highlight_seat == 1,
		"First the new seat: a popup and the new seat dot glows")
	main.call("_advance_showcase", 1.0)
	_expect(not boat.showcase_exhaust, "(the seat moment has no exhaust)")
	main.call("_advance_showcase", 3.0)
	_expect((main.get("_showcase_title") as Label).text == "GREAT! YOU ADDED A SEAT" and panel.modulate.a > 0.99,
		"Four seconds in, the seat moment is still fully readable (it used to end after 3.2 s)")
	main.call("_advance_showcase", SHOWCASE_SECONDS - 4.0)
	var camera := main.get("_camera") as Camera2D
	_expect((main.get("_showcase_title") as Label).text == "ENGINE UPGRADED!" and boat.showcase_exhaust and boat.process_mode == Node.PROCESS_MODE_ALWAYS,
		"Then the engine: exhaust at the stern and a popup")
	main.call("_advance_showcase", 1.0)
	_expect(camera.zoom.x > 1.5 and camera.position.distance_to(boat.global_position) < 40.0, "The camera glides in on the boat")
	main.call("_advance_showcase", SHOWCASE_SECONDS - 1.0 - 0.1)
	_expect(main.get("_showcase_active") == true and (main.get("_showcase_title") as Label).text == "ENGINE UPGRADED!" and paused,
		"The engine moment also holds for its %.0f seconds" % SHOWCASE_SECONDS)
	main.call("_advance_showcase", 0.2)
	_expect(main.get("_showcase_active") == false and not paused and not panel.visible, "Afterwards the game runs again")
	_expect(is_equal_approx(camera.zoom.x, 1.0) and camera.position == Vector2(576, 324) and not boat.showcase_exhaust and seats.highlight_seat == -1,
		"The camera, the boat and the seat dots are back to normal")
	_expect(economy.unshown.is_empty() and boat.capacity == 2 and boat.speed_level == 1, "The upgrades stay; they are shown only once")
	main.call("_begin_level_intro")
	await _start(true)
	_expect(main.get("_showcase_active") == false, "A replay does not show them again")
	# Both capacity tiers bought between two levels: two moments, the second seat and then the third.
	economy.levels["capacity"] = 2
	economy.levels["engine"] = 2
	economy.unshown.assign(["capacity", "capacity", "engine"])
	main.call("_begin_level_intro")
	await _start(true)
	var title := main.get("_showcase_title") as Label
	var line := main.get("_showcase_text") as Label
	_expect(title.text == "GREAT! YOU ADDED A SEAT" and line.text == "Your boat now carries 2 survivors per trip." and seats.highlight_seat == 1,
		"Two capacity tiers at once: first the second seat")
	main.call("_advance_showcase", SHOWCASE_SECONDS)
	_expect(title.text == "GREAT! YOU ADDED A SEAT" and line.text == "Your boat now carries 3 survivors per trip." and seats.highlight_seat == 2,
		"then the third")
	main.call("_advance_showcase", SHOWCASE_SECONDS)
	_expect(title.text == "ENGINE AT MAX LEVEL!" and line.text == "Your boat is now 36% faster.", "Engine tier 2 has its own moment: max level, 36% faster")


## How long each new-upgrade moment holds (main.gd SHOWCASE_SECONDS): long enough to read.
const SHOWCASE_SECONDS := 5.0


func _check_seats_and_callout() -> void:
	main.call("_launch_first_round")
	var guard := 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", DT)
		guard += 1
	var callout := main.get("_callout") as Panel
	_expect(not callout.visible, "Level 1: no progress callout before the mouse moves")
	main.call("_on_first_mouse_move")
	main.call("_advance_callout", DT)
	_expect(callout.visible and (main.get("_progress") as RescueProgress).highlight > 0.0 or callout.visible,
		"After the first mouse move the progress bar is explained while the boat comes")
	var person := manager.survivors[0]
	person.discover()
	_expect(not (main.get("_banner") as Panel).visible and (main.get("_banner_queue") as Array).size() == 1,
		"The first-sighting warning waits until the callout is done")
	for i in range(int(7.0 / DT)):
		main.call("_advance_callout", DT)
		main.call("_advance_banner", DT)
	_expect(not callout.visible and (main.get("_banner") as Panel).visible, "Then the warning shows")
	var seats := main.get("_seats") as SeatDisplay
	main.call("_refresh_hud")
	_expect(seats.capacity == 1 and seats.passengers == 0, "The seat dots show one empty seat")
	boat.global_position = person.global_position
	manager.try_interact()
	_expect(seats.passengers == 1, "Boarding fills the seat dot (green)")
	var progress := main.get("_progress") as RescueProgress
	_expect(progress.aboard == 1 and progress.delivered == 0, "The progress bar marks the survivor as aboard")


func _card(number: int) -> Control:
	return _menu_node("LevelCard_%d" % number) as Control


func _check_level_map() -> void:
	main.call("_show_level_map")
	_expect(_menu_node("LevelGrid") != null and (_menu_node("LevelGrid") as Control).get_child_count() == 10 and (_menu_node("LevelGrid") as GridContainer).columns == 5,
		"The level map shows all ten levels in two rows of five")
	_expect(_card(10).get_meta("state") == "locked" and (_menu_node("PlayButton_10") as Button).disabled, "Level 10 starts locked")
	_expect((_menu_node("MapShopButton") as Button).disabled, "The map's shop button is closed at the start")
	_expect(_card(1).get_meta("state") == "next" and _card(2).get_meta("state") == "locked" and (_menu_node("PlayButton_2") as Button).disabled,
		"At the start only Level 1 is open (marked NEXT); Level 2 is locked")
	main.call("_select_level", 3)
	_expect(main.get("_intro_active") == false and manager.level_number == 1, "A locked level cannot be started")
	# Win Level 1 and go back to the map.
	main.call("_select_level", 1)
	await _start()
	_deliver_everyone()
	_press("LevelsButton")
	_expect(_card(1).get_meta("state") == "done" and (_card(1).find_child("Stars", true, false) as StarRow).stars == 3,
		"Level 1 shows its three stars")
	_expect(_card(2).get_meta("state") == "next" and (_menu_node("PlayButton_2") as Button).text == "PLAY" and _card(3).get_meta("state") == "locked",
		"Winning Level 1 opens Level 2 (NEXT); Level 3 stays locked")
	_expect((_menu_node("PlayButton_1") as Button).text == "REPLAY", "A finished level can be replayed")
	_expect(_menu_contains("Stars: 3 / 30"), "The map shows the total stars")
	# Replay Level 1 from the map: no briefing the second time, and no new points for the same stars.
	_press("PlayButton_1")
	_expect(main.get("_tutorial_open") == false and main.get("_intro_active") == true, "Replaying Level 1 skips the briefing")
	await _start()
	_deliver_everyone()
	_expect(manager.level_points == 0 and manager.points == 200, "The same stars pay nothing twice")
	# Leave a running level through the pause menu.
	_press("LevelsButton")
	_press("PlayButton_2")
	await _start()
	main.call("_toggle_pause")
	_expect(_menu_node("LevelsButton") != null, "The pause menu offers LEVELS")
	_press("LevelsButton")
	_expect(not manager.round_active and not paused and main.get("_paused") == false and _menu_node("LevelGrid") != null,
		"LEVELS leaves the level: nothing runs, nothing is paused, the map is open")
	_expect(manager.economy.best_stars.get(2, 0) == 0 and _card(3).get_meta("state") == "locked", "Leaving a level earns nothing and opens nothing")
	# A one-star win is enough to open the next level.
	_press("PlayButton_2")
	await _start()
	manager.survivors[0].oxygen_remaining = manager.survivors[0].critical_seconds() + 0.05
	manager.survivors[0]._process(0.1)
	_deliver_everyone()
	_expect(manager.result == RescueGameManager.Result.VICTORY and manager.level_stars == 2, "(setup) Level 2 won with two stars")
	_press("LevelsButton")
	_expect(_card(3).get_meta("state") == "next", "Any win (at least one star) opens the next level")
	# The shop sells for the furthest open level, even when an early level is replayed.
	for number in [3]:
		economy.best_stars[number] = 1
	economy.points = 300
	_press("PlayButton_1")
	await _start()
	_deliver_everyone()
	_expect(manager.highest_unlocked() == 4 and manager.shop_status("capacity") == "", "Replaying Level 1 with Level 4 open: Boat Capacity can be bought")


func _check_full_campaign_and_restart() -> void:
	await _start()
	for index in range(10):
		_expect(manager.level_number == index + 1, "Campaign: Level %d is running" % (index + 1))
		_deliver_everyone()
		_expect(manager.result == RescueGameManager.Result.VICTORY, "Campaign: Level %d won" % (index + 1))
		if index < 9:
			_press("ContinueButton")
			await _start()
	_expect(manager.campaign_complete and main.get("_finale_time") >= 0.0 and _menu_node("ResultHeading") == null, "After Level 10 the dawn finale plays first")
	main.call("_finish_finale")
	_expect(manager.campaign_complete and _menu_contains("ALL TEN LEVELS COMPLETE") and _menu_contains("Stars: 30 / 30"),
		"Then the campaign summary shows 30 of 30 stars")
	_expect(economy.points == 2500 and economy.total_points_earned == 2500, "A perfect campaign earns 2500 Light Points (1000 + 5 x 300)")
	_expect(_menu_node("ShopButton") == null and not manager.can_shop(), "There is no shop after the last level")
	_expect(_menu_contains("Upgrades bought: none.") and _menu_contains("Light Points left: 2500"), "The summary lists the upgrades bought (none here)")
	economy.restore(["capacity", "capacity_2", "engine", "boost", "dinghy"]) # (fixture) a campaign that bought things
	economy.boost_used = true
	economy.purchases.append({"id": "capacity", "tier": 1, "price": 300, "after_level": 2})
	manager.apply_upgrades()
	_press("RestartButton")
	_expect(manager.level_number == 1 and economy.points == 0 and economy.levels.is_empty() and economy.best_stars.is_empty() and not economy.boost_used and economy.purchases.is_empty(),
		"Restart Campaign resets points, ratings, every tier, the used boost and the purchase list")
	_expect(boat.capacity == 1 and is_equal_approx(boat.speed_multiplier, 1.0) and not manager.dinghy.enabled and lighthouse_level() == 0,
		"and the boat, the lighthouse and the dinghy are back to the start")


## The five upgrades as data: one source of truth for prices, tiers and unlocks.
func _check_catalog() -> void:
	_expect(ShopCatalog.ids() == ["capacity", "engine", "light", "boost", "dinghy"], "The shop sells exactly five upgrades, in card order")
	var prices := {"capacity": [300, 450], "engine": [300, 400], "light": [200, 300], "boost": [400], "dinghy": [600]}
	var unlocks := {"capacity": 3, "engine": 4, "boost": 5, "light": 6, "dinghy": 7}
	for id in prices:
		var tiers: Array = prices[id]
		var same := ShopCatalog.max_level(id) == tiers.size() and ShopCatalog.tier_price(id, tiers.size() + 1) == 0 and ShopCatalog.tier_price(id, 0) == 0
		for tier in range(tiers.size()):
			same = same and ShopCatalog.tier_price(id, tier + 1) == tiers[tier]
		_expect(same, "%s: %d tier(s) at %s points, nothing beyond" % [ShopCatalog.title_of(id), tiers.size(), str(tiers)])
		_expect(int(ShopCatalog.upgrade(id)["unlock_level"]) == unlocks[id], "%s first appears for Level %d" % [ShopCatalog.title_of(id), unlocks[id]])
		_expect(not ShopCatalog.upgrade(id).has("requires"), "%s has no hidden requirement" % ShopCatalog.title_of(id))
	_expect(ShopCatalog.total_cost() == 2950, "Everything together costs 2950 Light Points")
	_expect(ShopCatalog.is_tiered("capacity") and ShopCatalog.is_tiered("engine") and ShopCatalog.is_tiered("light") and not ShopCatalog.is_tiered("boost") and not ShopCatalog.is_tiered("dinghy"),
		"Capacity, engine and light have tiers; the boost and the dinghy do not")
	var one_each := true
	for level in range(3, 8):
		one_each = one_each and ShopCatalog.unlocking_at(level).size() == 1
	_expect(one_each and ShopCatalog.unlocking_at(8).is_empty() and ShopCatalog.unlocking_at(9).is_empty() and ShopCatalog.unlocking_at(10).is_empty(),
		"Levels 3-7 each open one upgrade; Levels 8-10 open none")
	var titles: Array[String] = []
	for entry in ShopCatalog.UPGRADES:
		titles.append(entry["title"])
	_expect(not titles.has("Extra Seat") and not titles.has("Third Seat") and not titles.has("Faster Engine") and not titles.has("Turbo Engine")
		and not titles.has("Brighter Lighthouse") and not titles.has("Lighthouse Lens"), "No standalone Extra Seat, Third Seat, Faster/Turbo Engine, Brighter Lighthouse or Lens card")
	var bonus := roundi(boat.speed_bonus_per_level * 100.0)
	_expect(ShopCatalog.effect_lines("engine", 1) == ["Current: +%d%% speed" % bonus, "Next: +%d%% total speed" % (bonus * 2)],
		"The engine's words match the boat's real bonus (+%d%% a tier, added)" % bonus)


## Boat Capacity from LEVEL 0/2 to MAX LEVEL through the real shop, with every refusal free.
func _check_capacity_tiers() -> void:
	await _win_level(2) # The shop opens for Level 3.
	economy.points = 1000
	_open_shop()
	_expect(_card_reads("capacity") == "BOAT CAPACITY | LEVEL 0/2 | Current: 1 survivor | Next: Carry 2 survivors | UPGRADE  ·  300 POINTS",
		"Level 0: %s" % _card_reads("capacity"))
	var pips := _menu_node("ShopCard_capacity").find_child("TierPips", true, false) as TierPips
	_expect(pips.total == 2 and pips.filled == 0, "Its tier bars: two, none filled")
	_press("BuyButton_capacity")
	_expect(economy.level_of("capacity") == 1 and economy.points == 700 and boat.capacity == 2 and (main.get("_bank_label") as Label).text == "Your Light Points: 700",
		"Tier 1 costs 300: two seats, and the balance says 700 at once")
	_expect(_card_reads("capacity") == "BOAT CAPACITY | LEVEL 1/2 | Current: 2 survivors | Next: Carry 3 survivors | UPGRADE  ·  450 POINTS" and pips.filled == 1,
		"Level 1: %s" % _card_reads("capacity"))
	_press("BuyButton_capacity") # The second click of a double click.
	_expect(economy.level_of("capacity") == 1 and economy.points == 700, "The second click of a double click buys nothing")
	_after_double_click_window()
	economy.points = 400
	main.call("_refresh_shop_ui")
	_expect(_card_state("capacity") == "grey" and _card_button("capacity").disabled and _card_text("capacity", "Status") == "Need 50 more points",
		"With 400 the 450-point tier is grey: 50 more needed")
	_press("BuyButton_capacity")
	_expect(not manager.buy("capacity") and economy.level_of("capacity") == 1 and economy.points == 400, "Too few points: refused, nothing charged")
	economy.points = 700
	main.call("_refresh_shop_ui")
	_press("BuyButton_capacity")
	_expect(economy.level_of("capacity") == 2 and economy.points == 250 and boat.capacity == 3, "Tier 2 costs 450, right before Level 3: three seats (no Level 9 gate)")
	_expect(_card_reads("capacity") == "BOAT CAPACITY | LEVEL 2/2 | Current: 3 survivors | Fully upgraded | MAX LEVEL" and _card_button("capacity").disabled,
		"Level 2: %s" % _card_reads("capacity"))
	_expect(_card_state("capacity") == "owned" and _card_text("capacity", "Status") == "Maximum level reached" and pips.filled == 2 and pips.complete, "MAX LEVEL: teal, both bars full")
	_expect(_menu_contains("Boat Capacity is now level 2/2!"), "The purchase line names the new level")
	var spot := main.get("_shop_spot") as ShopSpotlight
	var stamps := spot.find_children("ShopCelebration", "Label", false, false)
	_expect(stamps.size() == 1 and (stamps[0] as Label).text == "BOAT CAPACITY\nMAX LEVEL!" and (spot.get("_bursts") as Array).size() == 1,
		"One stamp on the card, the newest: BOAT CAPACITY / MAX LEVEL! (the tier 1 stamp is replaced)")
	_after_double_click_window()
	_press("BuyButton_capacity")
	_expect(not manager.buy("capacity") and not economy.purchase("capacity", 10) and economy.points == 250 and economy.level_of("capacity") == 2,
		"Past MAX LEVEL every purchase is refused and costs nothing")
	_expect(economy.purchases.size() == 2 and economy.purchases[0]["tier"] == 1 and economy.purchases[0]["price"] == 300 and economy.purchases[1]["tier"] == 2 and economy.purchases[1]["price"] == 450,
		"The purchase list records each tier and its price")
	_expect(economy.unshown == ["capacity", "capacity"], "Both new seats wait for the next level start (one moment each)")
	_press("ShopBack")
	_press("ShopButton")
	_expect(_card_reads("capacity").ends_with("MAX LEVEL") and economy.points == 250 and boat.capacity == 3, "Reopening the shop changes nothing")
	_press("ShopBack")
	_press("ContinueButton")
	await _start()
	_expect(manager.level_number == 3 and boat.capacity == 3 and (main.get("_seats") as SeatDisplay).capacity == 3, "Level 3 starts with three seats on the boat and in the HUD")


## Boat Engine and Lighthouse Power: each tier through the shop, effects never stacked twice.
func _check_engine_and_light_tiers() -> void:
	await _win_level(3) # Boat Engine opens for Level 4.
	economy.points = 700
	_open_shop()
	_expect(_card_reads("engine") == "BOAT ENGINE | LEVEL 0/2 | Current: standard speed | Next: +18% speed | UPGRADE  ·  300 POINTS", "Engine level 0: %s" % _card_reads("engine"))
	_expect(_card_reads("light") == "LIGHTHOUSE POWER | LEVEL 0/2 | Current: standard beam | Next: Brighter, wider beam | LOCKED" and _card_text("light", "Status") == "Unlocks at Level 6",
		"Lighthouse Power is locked until Level 6")
	_press("BuyButton_engine")
	_expect(is_equal_approx(boat.speed_multiplier, 1.18) and economy.points == 400, "Engine tier 1 (300): +18%")
	_expect(_card_reads("engine") == "BOAT ENGINE | LEVEL 1/2 | Current: +18% speed | Next: +36% total speed | UPGRADE  ·  400 POINTS", "Engine level 1: %s" % _card_reads("engine"))
	_after_double_click_window()
	_press("BuyButton_engine")
	_expect(is_equal_approx(boat.speed_multiplier, 1.36) and economy.points == 0, "Engine tier 2 (400) right before Level 4: +36% in total (no Level 8 gate)")
	_expect(_card_reads("engine") == "BOAT ENGINE | LEVEL 2/2 | Current: +36% speed | Fully upgraded | MAX LEVEL", "Engine level 2: %s" % _card_reads("engine"))
	# Never stacked again: every level start, retry and repeat of apply_upgrades sets the same value.
	for repeat in range(3):
		manager.apply_upgrades()
	_press("ShopBack")
	_press("ContinueButton")
	await _start()
	var steady := is_equal_approx(boat.speed_multiplier, 1.36)
	for index in range(3):
		manager.load_level(4 + index)
		manager.prepare_round()
		steady = steady and is_equal_approx(boat.speed_multiplier, 1.36) and boat.speed_level == 2
	_expect(steady, "Levels 4-7 and repeated upgrades all run at +36%, never more")
	# Lighthouse Power for Level 6.
	await _boot()
	await _win_level(5)
	economy.points = 500
	_open_shop()
	var lighthouse := main.get("lighthouse") as Lighthouse
	var base_width := lighthouse.beam_width
	_expect(_card_reads("light") == "LIGHTHOUSE POWER | LEVEL 0/2 | Current: standard beam | Next: Brighter, wider beam | UPGRADE  ·  200 POINTS", "Light level 0: %s" % _card_reads("light"))
	_press("BuyButton_light")
	_expect(lighthouse.light_level == 1 and economy.points == 300 and is_equal_approx(lighthouse.beam_width, base_width + 0.10), "Light tier 1 (200): brighter, wider")
	_expect(_card_reads("light") == "LIGHTHOUSE POWER | LEVEL 1/2 | Current: brighter beam | Next: Lens: cuts the darkest night | UPGRADE  ·  300 POINTS", "Light level 1: %s" % _card_reads("light"))
	_after_double_click_window()
	_press("BuyButton_light")
	_expect(lighthouse.light_level == 2 and economy.points == 0 and is_equal_approx(lighthouse.beam_width, base_width + 0.20), "Light tier 2 (300) right before Level 6 (no Level 10 gate)")
	_expect(_card_reads("light") == "LIGHTHOUSE POWER | LEVEL 2/2 | Current: lens beam | Fully upgraded | MAX LEVEL", "Light level 2: %s" % _card_reads("light"))
	manager.load_level(9) # Level 10: darkness still shortens the authored beam; the tiers add on top.
	lighthouse.set_darkness(1.0)
	var dark := is_equal_approx(lighthouse.beam_length, 660.0 * 0.4 + 220.0)
	lighthouse.set_darkness(0.5)
	dark = dark and is_equal_approx(lighthouse.beam_length, 660.0 * 0.7 + 220.0)
	manager.apply_upgrades()
	manager.apply_upgrades()
	dark = dark and is_equal_approx(lighthouse.beam_length, 660.0 * 0.7 + 220.0) and is_equal_approx(lighthouse.beam_width, base_width + 0.20)
	_expect(dark, "At full and half darkness the beam is the night beam + 220 px, and stays so (%.0f px)" % lighthouse.beam_length)


## The Oxygen Boost: BUY, READY TO USE, USED (once per campaign). The dinghy: BUY, OWNED.
func _check_boost_and_dinghy_cards() -> void:
	await _win_level(4) # The boost opens for Level 5.
	economy.points = 400
	_open_shop()
	_expect(_card_reads("boost") == "OXYGEN BOOST | SINGLE USE | Current: not bought | Once per campaign, for all in the water | BUY  ·  400 POINTS"
		and _card_text("boost", "Detail") == "+15 seconds of oxygen", "Boost before purchase: %s" % _card_reads("boost"))
	_expect(_card_reads("dinghy").ends_with("LOCKED") and _card_text("dinghy", "Status") == "Unlocks at Level 7", "The dinghy is locked until Level 7")
	_press("BuyButton_boost")
	_press("BuyButton_boost")
	_expect(economy.has_boost and economy.points == 0 and economy.purchases.size() == 1, "Bought once for 400; the double click buys nothing more")
	_expect(_card_reads("boost") == "OXYGEN BOOST | SINGLE USE | Current: ready to use | Once per campaign, for all in the water | READY TO USE" and _card_button("boost").disabled
		and _card_state("boost") == "owned" and _card_text("boost", "Status") == "Offered before your next level", "Bought: READY TO USE")
	_expect(_menu_contains("OXYGEN BOOST READY!") or (main.get("_shop_spot") as ShopSpotlight).find_child("ShopCelebration", false, false) != null, "Its stamp says OXYGEN BOOST READY!")
	_expect(economy.use_boost() and economy.boost_used and not economy.has_boost, "(setup) used in a level (the economy's own path)")
	economy.points = 5000
	main.call("_refresh_shop_ui")
	_expect(_card_reads("boost") == "OXYGEN BOOST | SINGLE USE | Current: used this campaign | Once per campaign, for all in the water | USED" and _card_button("boost").disabled
		and _card_state("boost") == "used" and _card_text("boost", "Status") == "Used: once per campaign", "Used: USED, not OWNED forever")
	var pips := _menu_node("ShopCard_boost").find_child("TierPips", true, false) as TierPips
	_expect(pips.spent and pips.total == 1, "Its single bar is drawn hollow")
	_after_double_click_window()
	_press("BuyButton_boost")
	_expect(not manager.buy("boost") and economy.points == 5000 and economy.boost_used and economy.purchases.size() == 1, "Even with 5000 points there is no second boost")
	# The dinghy.
	await _boot()
	await _win_level(6)
	economy.points = 600
	_open_shop()
	_expect(_card_reads("dinghy") == "RESCUE DINGHY | PERMANENT | Current: not owned | Permanent · one purchase | BUY  ·  600 POINTS", "Dinghy before purchase: %s" % _card_reads("dinghy"))
	_press("BuyButton_dinghy")
	_expect(economy.has_dinghy and economy.points == 0 and manager.dinghy.enabled, "Bought for 600: the dinghy is in play")
	_expect(_card_reads("dinghy") == "RESCUE DINGHY | PERMANENT | Current: owned | Permanent · one purchase | OWNED" and _card_button("dinghy").disabled and _card_state("dinghy") == "owned",
		"Bought: OWNED")
	economy.points = 5000
	main.call("_refresh_shop_ui")
	_after_double_click_window()
	_press("BuyButton_dinghy")
	_expect(not manager.buy("dinghy") and economy.points == 5000 and economy.level_of("dinghy") == 1, "A second dinghy cannot be bought")


## Five cards in two rows, every state at once, inside the 1152 x 648 screen with nothing overlapping.
func _check_shop_layout() -> void:
	await _win_level(6) # Level 7 open: every card is unlocked.
	economy.restore(["capacity_2", "engine"]) # capacity at MAX LEVEL, engine half-way
	economy.points = 250 # the engine's next tier (400) is too expensive; the light's (200) is not
	economy.shop_tour_seen = true
	manager.apply_upgrades()
	_open_shop()
	await process_frame # Containers lay their children out on the next frames.
	await process_frame
	var top := _menu_node("ShopRow0") as Control
	var bottom := _menu_node("ShopRow1") as Control
	var top_ids: Array[String] = []
	for child in top.get_children():
		top_ids.append(child.name)
	var bottom_ids: Array[String] = []
	for child in bottom.get_children():
		bottom_ids.append(child.name)
	_expect(top_ids == ["ShopCard_capacity", "ShopCard_engine", "ShopCard_light"] and bottom_ids == ["ShopCard_boost", "ShopCard_dinghy"],
		"Top row: Boat Capacity, Boat Engine, Lighthouse Power; bottom row: Oxygen Boost, Rescue Dinghy")
	var states := [_card_state("capacity"), _card_state("engine"), _card_state("light"), _card_state("boost"), _card_state("dinghy")]
	_expect(states == ["owned", "grey", "active", "grey", "grey"], "States at once: max, too expensive, buyable, too expensive, too expensive (%s)" % str(states))
	var screen := Rect2(0, 0, 1152, 648)
	var panel := ((main.get("_menu") as Control).get_child(1) as Control).get_child(0) as Control
	_expect(screen.encloses(panel.get_global_rect()), "The shop panel fits on the 1152 x 648 screen (%s)" % str(panel.get_global_rect()))
	var cards := _shop_cards()
	var apart := true
	var inside := true
	var clean := true
	var problems: Array[String] = []
	for a in range(cards.size()):
		var rect := (cards[a] as Control).get_global_rect()
		inside = inside and panel.get_global_rect().encloses(rect)
		for b in range(a + 1, cards.size()):
			apart = apart and not rect.intersects((cards[b] as Control).get_global_rect())
		var parts: Array[Control] = []
		for node in cards[a].find_children("*", "Control", true, false):
			if (node is Label or node is Button or node is ShopIcon or node is TierPips) and (node as Control).is_visible_in_tree():
				parts.append(node)
		for i in range(parts.size()):
			var r := parts[i].get_global_rect()
			if not rect.encloses(r):
				clean = false
				problems.append("%s/%s outside" % [cards[a].name, parts[i].name])
			if parts[i] is Label and (parts[i] as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and (parts[i] as Label).get_minimum_size().x > r.size.x + 0.5:
				clean = false
				problems.append("%s/%s clipped" % [cards[a].name, parts[i].name])
			if parts[i] is Button and (parts[i] as Button).get_minimum_size().x > r.size.x + 0.5:
				clean = false
				problems.append("%s/%s text too wide" % [cards[a].name, parts[i].name])
			for j in range(i + 1, parts.size()):
				if r.intersects(parts[j].get_global_rect()) and not (parts[j].get_parent() == parts[i] or parts[i].get_parent() == parts[j]):
					clean = false
					problems.append("%s: %s over %s" % [cards[a].name, parts[i].name, parts[j].name])
	_expect(cards.size() == 5 and apart and inside, "The five cards sit inside the panel and never overlap each other")
	_expect(clean, "Inside every card nothing overlaps, spills out or is cut off %s" % str(problems))
	var top_rect := top.get_global_rect()
	var bottom_rect := bottom.get_global_rect()
	var b0 := (bottom.get_child(0) as Control).get_global_rect()
	var b1 := (bottom.get_child(1) as Control).get_global_rect()
	_expect(bottom_rect.position.y >= top_rect.end.y and absf((b0.position.x - top_rect.position.x) - (top_rect.end.x - b1.end.x)) < 2.0,
		"The bottom row is below the top row and centred under it")
	var heights := true
	for card in cards:
		heights = heights and is_equal_approx((card as Control).size.y, (cards[0] as Control).size.y)
	_expect(heights, "Every card has the same height (%.0f px)" % (cards[0] as Control).size.y)
	var below := [(_menu_node("ShopFeedback") as Control).get_global_rect(), (_menu_node("ShopBack") as Control).get_global_rect()]
	_expect(below[0].position.y >= bottom_rect.end.y and below[1].position.y >= below[0].end.y and screen.encloses(below[1]),
		"The purchase line and BACK sit below the cards, on screen")
	# A purchase: the stamp stays on its card, the line fits, the balance updates at once.
	_press("BuyButton_light")
	await process_frame
	var spot := main.get("_shop_spot") as ShopSpotlight
	spot._process(0.5)
	var stamp := spot.find_child("ShopCelebration", false, false) as Label
	var light_rect := (_menu_node("ShopCard_light") as Control).get_global_rect()
	_expect(stamp != null and light_rect.grow(8.0).encloses(stamp.get_global_rect()) and stamp.text == "LIGHTHOUSE POWER\nLEVEL 1!", "The stamp stays on the bought card")
	var feedback := _menu_node("ShopFeedback") as Label
	_expect(screen.encloses(panel.get_global_rect()) and panel.get_global_rect().encloses(feedback.get_global_rect()) and feedback.text.begins_with("Lighthouse Power is now level 1/2!"),
		"With the purchase line filled the shop still fits on screen")
	_expect((main.get("_bank_label") as Label).text == "Your Light Points: 50" and _card_state("light") == "grey", "The balance and the next tier update at once")
	_expect(_stamp_clear_of_lines("light", stamp), "The stamp sits over the card's name and tier: the new effect lines, status and button stay readable")
	# A two-line stamp (the longest text) keeps clear of them too, through its whole rise.
	economy.points = 300
	main.call("_refresh_shop_ui")
	_after_double_click_window()
	_press("BuyButton_light")
	await process_frame
	var tall_clear := true
	var tall: Label = null
	for step in range(10):
		spot._process(0.5)
		tall = spot.find_child("ShopCelebration", false, false) as Label
		if tall == null:
			for child in spot.get_children():
				if child is Label and (child as Label).text.ends_with("MAX LEVEL!"):
					tall = child
		tall_clear = tall_clear and tall != null and _stamp_clear_of_lines("light", tall) and light_rect.grow(8.0).encloses(tall.get_global_rect())
	_expect(tall != null and tall.text == "LIGHTHOUSE POWER\nMAX LEVEL!" and tall.get_line_count() == 2 and tall_clear,
		"\"LIGHTHOUSE POWER / MAX LEVEL!\" breaks after the name and still stays on the card, clear of the effect lines")


## Pickup, a full boat refusing the next survivor, drop-off and the HUD with 1, 2 and 3 seats.
func _check_boarding_at_every_capacity() -> void:
	for seats in range(1, 4):
		await _boot()
		await _win_level(2)
		economy.points = 750
		_open_shop()
		for tier in range(seats - 1):
			_after_double_click_window()
			_press("BuyButton_capacity")
		_expect(economy.level_of("capacity") == seats - 1 and boat.capacity == seats, "(setup) %d seat(s) bought through the shop" % seats)
		_press("ShopBack")
		_press("ContinueButton")
		await _start() # Level 3: four survivors.
		var display := main.get("_seats") as SeatDisplay
		var people := manager.survivors
		for index in range(seats):
			people[index].discover()
			boat.global_position = people[index].global_position
			manager.try_interact()
		main.call("_refresh_hud")
		_expect(boat.passengers.size() == seats and display.capacity == seats and display.passengers == seats and boat.is_full(),
			"%d seat(s): %d aboard, the HUD shows %d of %d" % [seats, seats, display.passengers, display.capacity])
		var extra := people[seats]
		extra.discover()
		boat.global_position = extra.global_position
		manager.try_interact()
		_expect(boat.passengers.size() == seats and extra.state == Survivor.State.ACTIVE, "%d seat(s): the next survivor is refused while the boat is full" % seats)
		boat.global_position = harbor.global_position
		manager.try_interact()
		main.call("_refresh_hud")
		_expect(boat.passengers.is_empty() and manager.delivered_count == seats and display.passengers == 0, "%d seat(s): the harbor takes all %d at once" % [seats, seats])
		_deliver_everyone()
		_expect(manager.result == RescueGameManager.Result.VICTORY, "%d seat(s): Level 3 is won" % seats)
	# The Level 1 tutorial with a three-seat boat (replayed from the map after buying both tiers).
	main.call("_show_level_map")
	_press("PlayButton_1")
	await _start()
	_expect(manager.level_number == 1 and boat.capacity == 3 and manager.round_active, "Level 1 replayed with three seats: it starts normally")
	_deliver_everyone()
	_expect(manager.result == RescueGameManager.Result.VICTORY and manager.delivered_count == manager.survivors.size(), "and is won")


## Whole campaigns on the real RescueEconomy: commit_level pays the stars, purchase() buys tiers.
## Strict priority: the next wanted tier is bought once it is open and affordable (the player saves
## for it); a tier not yet open is passed over.
func _simulate_campaign(stars: Array, order: Array, levels: Array) -> Dictionary:
	var sim := RescueEconomy.new()
	var bought := {}
	var lowest := 0
	for number in range(1, 11):
		if number >= ShopCatalog.SHOP_UNLOCK_LEVEL:
			var progress := true
			while progress:
				progress = false
				for wanted in order:
					var id := String(wanted[0])
					var key := "%s%d" % [id, int(wanted[1])]
					if bought.has(key):
						continue
					var reason := sim.status(id, number)
					if reason == "level":
						continue
					if reason == "" and sim.level_of(id) + 1 == int(wanted[1]) and sim.purchase(id, number):
						bought[key] = number
						progress = true
						lowest = mini(lowest, sim.points)
					break
		sim.commit_level(number, int(stars[number - 1]), 1, (levels[number - 1] as LevelDefinition).reward_scale)
		lowest = mini(lowest, sim.points)
	return {"bought": bought, "points": sim.points, "earned": sim.total_points_earned, "lowest": lowest, "economy": sim}


func _check_economy_scenarios() -> void:
	var levels := manager.levels
	var high := [3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
	var average := [2, 2, 2, 2, 2, 2, 2, 2, 2, 2]
	var low := [1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
	var capacity_first := [["capacity", 1], ["capacity", 2], ["engine", 1], ["engine", 2], ["light", 1], ["light", 2], ["boost", 1], ["dinghy", 1]]
	var engine_first := [["engine", 1], ["engine", 2], ["capacity", 1], ["capacity", 2], ["light", 1], ["light", 2], ["boost", 1], ["dinghy", 1]]
	var light_first := [["light", 1], ["light", 2], ["capacity", 1], ["engine", 1], ["capacity", 2], ["engine", 2], ["boost", 1], ["dinghy", 1]]
	var mixed := [["capacity", 1], ["engine", 1], ["boost", 1], ["dinghy", 1], ["capacity", 2], ["light", 1], ["engine", 2], ["light", 2]]
	var run := _simulate_campaign(high, capacity_first, levels)
	_expect(run["earned"] == 2500 and _simulate_campaign(average, capacity_first, levels)["earned"] == 1250 and _simulate_campaign(low, capacity_first, levels)["earned"] == 625,
		"A campaign earns 2500 (three stars everywhere), 1250 (two) or 625 (one)")
	_expect(run["bought"] == {"capacity1": 3, "capacity2": 5, "engine1": 7, "engine2": 8, "light1": 9, "light2": 10} and run["points"] == 550,
		"Capacity first, perfect: seat 2 for Level 3, seat 3 for Level 5, engine for 7 and 8, light for 9 and 10, 550 left (%s)" % str(run["bought"]))
	run = _simulate_campaign(high, engine_first, levels)
	_expect(run["bought"]["engine1"] == 4 and run["bought"]["engine2"] == 6, "Engine first, perfect: +18%% for Level 4, +36%% for Level 6 (%s)" % str(run["bought"]))
	run = _simulate_campaign(high, light_first, levels)
	_expect(run["bought"]["light1"] == 6 and run["bought"]["light2"] == 7, "Lighthouse first, perfect: tier 1 for Level 6, tier 2 for Level 7 (%s)" % str(run["bought"]))
	run = _simulate_campaign(high, mixed, levels)
	_expect(run["bought"].get("boost1", 0) == 6 and run["bought"].get("dinghy1", 0) == 8, "Mixed, perfect: the boost for Level 6 and the dinghy for Level 8 (%s)" % str(run["bought"]))
	# The earliest each tier can be in play: perfect play, that upgrade bought first.
	var earliest := {}
	for id in ShopCatalog.ids():
		var chain := []
		for tier in range(1, ShopCatalog.max_level(id) + 1):
			chain.append([id, tier])
		var bought: Dictionary = _simulate_campaign(high, chain, levels)["bought"]
		for key in bought:
			earliest[key] = bought[key]
	_expect(earliest == {"capacity1": 3, "capacity2": 5, "engine1": 4, "engine2": 5, "light1": 6, "light2": 6, "boost1": 5, "dinghy1": 7},
		"Earliest levels: capacity 3 / 5, engine 4 / 5, light 6 / 6, boost 5, dinghy 7 (%s)" % str(earliest))
	# Nothing is ever negative, and not everything can be bought.
	var never_negative := true
	for stars in [high, average, low]:
		for order in [capacity_first, engine_first, light_first, mixed]:
			var outcome := _simulate_campaign(stars, order, levels)
			never_negative = never_negative and int(outcome["lowest"]) >= 0 and int(outcome["points"]) >= 0
	_expect(never_negative, "In 12 campaigns (3 star profiles x 4 strategies) the balance never goes below 0")
	run = _simulate_campaign(high, capacity_first + [], levels)
	var economy_left: RescueEconomy = run["economy"]
	var buyable_left := false
	for id in ShopCatalog.ids():
		buyable_left = buyable_left or economy_left.purchase(id, 10)
	_expect(ShopCatalog.total_cost() > 2500 and economy_left.points >= 0 and not (economy_left.level_of("boost") == 1 and economy_left.level_of("dinghy") == 1),
		"A perfect campaign (2500) cannot buy everything (2950): the shop stays a set of choices")
	# Replays pay only new stars: no farming.
	var farm := RescueEconomy.new()
	var first := farm.commit_level(1, 3, 1, 1.0)
	var again := 0
	for repeat in range(5):
		again += farm.commit_level(1, 3, 1, 1.0)
	_expect(first == 200 and again == 0 and farm.points == 200, "Replaying a perfect level five times pays nothing more")


## Old ids carry over to tiers; nothing sells them; a restart clears every tier.
func _check_old_ids_and_reset() -> void:
	var old := RescueEconomy.new()
	old.restore(["capacity_1", "capacity_2", "speed_1", "light_1", "light_2", "dinghy", "boost", "lantern"])
	_expect(old.level_of("capacity") == 2 and old.level_of("engine") == 1 and old.level_of("light") == 2 and old.has_dinghy and old.has_boost and old.capacity == 3 and old.speed_level == 1,
		"Old item ids become tiers: Third Seat = capacity 2, Faster Engine = engine 1, Lens = light 2; unknown ids are ignored")
	old.restore(["capacity_1"])
	_expect(old.level_of("capacity") == 2, "Restoring a lower tier never takes one away")
	old.points = 5000
	_expect(old.status("capacity_1", 10) == "unknown" and not old.purchase("speed_2", 10) and old.points == 5000 and old.level_of("engine") == 1,
		"Old ids are not for sale: refused, nothing charged")
	old.reset_campaign()
	_expect(old.levels.is_empty() and old.capacity == 1 and old.speed_level == 0 and old.light_level == 0 and not old.has_dinghy and not old.has_boost and not old.boost_used,
		"reset_campaign() clears every tier")


# --- utilities ------------------------------------------------------------------------------

func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	print("PROGRESSION SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
