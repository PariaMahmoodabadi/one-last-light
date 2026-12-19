extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/shop_tour_suite.gd
## The SHOP UNLOCKED! announcement after the first win of Level 3 and the shop's guided first visit:
## its three steps, real mouse clicks (pushed through the viewport, so the overlay must block them),
## the keyboard, SKIP and Esc, buying, leaving, reopening, the map, replays and a campaign restart.
## Main's _process is off; the spotlight and the tweens run on real frames.

const DT := 1.0 / 60.0
const SCREEN := Rect2(0, 0, 1152, 648)

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var harbor: Harbor
var economy: RescueEconomy
## Each check function bumps this as its last line, so a script error that aborts one (and would
## otherwise skip its remaining checks silently) is reported as a failure.
var sections_done: int = 0
const SECTIONS := 8


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _boot()
	if main == null:
		_finish()
		return
	await _check_unlock_panel()
	await _check_full_tour()
	await _boot()
	await _check_skip()
	await _boot()
	await _check_escape_and_keyboard()
	await _boot()
	await _check_leave_without_buying()
	await _boot()
	await _check_from_map_and_short_on_points()
	await _boot()
	await _check_replay_and_restart()
	await _boot()
	await _check_new_items()
	_finish()


# --- checks ---------------------------------------------------------------------------------

func _check_unlock_panel() -> void:
	await _win_level_two()
	var panel := _menu_node("UnlockPanel") as Control
	_expect(panel != null and _text("UnlockTitle") == "SHOP UNLOCKED!", "Winning Level 3 shows SHOP UNLOCKED!")
	_expect(_text("UnlockText") == "Upgrade your boat with Light Points!" and _text("UnlockOffer") == "Boat Capacity available — 450 LP",
		"Two short lines: what the shop is for, and Boat Capacity for 450 LP")
	var labels := panel.find_children("*", "Label", true, false) if panel != null else []
	var longest := 0
	for label: Label in labels:
		longest = maxi(longest, label.text.length())
	_expect(labels.size() == 3 and longest <= 40, "No paragraph: three labels, the longest %d characters" % longest)
	_expect(not _menu_contains("Spend your Light Points") and not _menu_contains("Carry 2 survivors per trip"), "The old explanatory sentences are gone")
	_expect(_menu_node("ShopButton") != null and _menu_node("LevelsButton") != null and (_menu_node("ContinueButton") as Button).text == "CONTINUE TO LEVEL 4",
		"SHOP, LEVELS and CONTINUE TO LEVEL 4 are still there")
	_expect(not (_menu_node("ShopButton") as Button).disabled and (_menu_node("ShopButton") as Button).has_focus(), "SHOP is open and focused")
	_expect(panel.modulate.a < 0.05, "The panel starts invisible (entrance animation)")
	await _frames(12)
	var midway := panel.modulate.a
	await _frames(40)
	_expect(midway < 1.0 and panel.modulate.a > 0.99, "It fades in within a second (alpha %.2f after 0.2 s, %.2f after 0.87 s)" % [midway, panel.modulate.a])
	# Layout: on screen, and the icon and the three lines do not overlap.
	var menu_panel := (main.get("_menu") as Control).get_child(1).get_child(0) as Control
	_expect(SCREEN.encloses(menu_panel.get_global_rect()), "The results screen fits on screen")
	var icon := panel.find_children("*", "ShopIcon", true, false)[0] as Control
	var rects: Array[Rect2] = [icon.get_global_rect()]
	for label: Label in labels:
		rects.append(label.get_global_rect())
	var apart := true
	for a in range(rects.size()):
		apart = apart and panel.get_global_rect().encloses(rects[a])
		for b in range(a + 1, rects.size()):
			apart = apart and not rects[a].intersects(rects[b])
	_expect(apart, "Inside the panel nothing overlaps and nothing spills out")
	var buttons := (_menu_node("ShopButton") as Control).get_global_rect()
	_expect(not panel.get_global_rect().intersects(buttons), "The panel does not overlap the buttons")
	sections_done += 1


## From the results screen: NEXT, GOT IT, buy with a real click, leave, reopen.
func _check_full_tour() -> void:
	var points_before := economy.points
	_press("ShopButton")
	await _frames(3)
	var spot := _spot()
	_expect(_menu_node("ShopGrid") != null and spot != null and _tour() == 1, "The first shop visit starts the tour (step 1)")
	_expect(economy.shop_tour_seen, "It is marked as seen as soon as it starts")
	_expect(spot.is_blocking() and spot.mouse_filter == Control.MOUSE_FILTER_STOP, "Step 1 dims the shop and blocks it")
	_expect(spot.target == _menu_node("BankLabel") and _text("ShopTourText") == "These are your Light Points!", "Step 1 spotlights the Light Points: \"These are your Light Points!\"")
	_expect(_menu_node("ShopTourNext") != null and _menu_node("ShopTourSkip") != null and _text("ShopTourStep") == "1 / 2", "with NEXT, SKIP and a step counter")
	await _frames(20)
	var tip := _menu_node("ShopTourTip") as Control
	_expect(tip.modulate.a > 0.99 and SCREEN.encloses(tip.get_global_rect()), "The tooltip has faded in and is on screen")
	_expect(not tip.get_global_rect().intersects(spot.get("_hole")), "The tooltip does not cover what it points at")
	var hole: Rect2 = spot.get("_hole")
	_expect(hole.encloses((_menu_node("BankLabel") as Control).get_global_rect()) and hole.size.x < 400.0, "The spotlight hugs the balance (%d px wide)" % hole.size.x)
	_expect(_dimmed_alpha(spot) > 0.99, "The background is dimmed")
	# Blocked: a real click on BUY or BACK, and their pressed signals.
	await _click(_menu_node("BuyButton_capacity") as Control)
	await _click(_menu_node("ShopBack") as Control)
	_expect(not economy.owns("capacity") and economy.points == points_before and _menu_node("ShopGrid") != null, "Clicks on BUY and BACK through the overlay do nothing")
	_press("BuyButton_capacity")
	_press("ShopBack")
	_expect(not economy.owns("capacity") and _menu_node("ShopGrid") != null, "Even their pressed signals are refused while a tooltip is up")
	_expect((_menu_node("BuyButton_capacity") as Button).focus_mode == Control.FOCUS_NONE and (_menu_node("ShopBack") as Button).focus_mode == Control.FOCUS_NONE,
		"Shop buttons cannot take keyboard focus behind the tooltip")
	_expect((_menu_node("ShopTourNext") as Button).has_focus(), "NEXT has the keyboard focus")
	# Step 2 by a real click on NEXT.
	await _click(_menu_node("ShopTourNext") as Control)
	_expect(_tour() == 2 and spot.target == _menu_node("ShopCard_capacity"), "Clicking NEXT moves the spotlight to Boat Capacity")
	await _frames(2)
	var card := (_menu_node("ShopCard_capacity") as Control).get_global_rect()
	_expect(not (spot.get("_hole") as Rect2).encloses(card), "The spotlight glides there (not a jump)")
	await _frames(30)
	_expect((spot.get("_hole") as Rect2).encloses(card) and spot.is_blocking(), "and settles around the card, the rest still dimmed")
	_expect(_text("ShopTourText") == "Upgrade Boat Capacity to rescue two people at once!" and _menu_node("ShopTourGotIt") != null and _text("ShopTourStep") == "2 / 2",
		"Step 2: \"Upgrade Boat Capacity to rescue two people at once!\" with GOT IT")
	_expect(_text("ShopTourNote") == "Upgrades have levels. Each level costs more than the last, up to MAX LEVEL.",
		"Its note explains levels, rising prices and MAX LEVEL, and with 450 points says nothing about missing points")
	tip = _menu_node("ShopTourTip") as Control
	_expect(SCREEN.encloses(tip.get_global_rect()) and not tip.get_global_rect().intersects(spot.get("_hole")), "Its tooltip is on screen and beside the card")
	await _click(_menu_node("BuyButton_capacity") as Control)
	_expect(not economy.owns("capacity"), "The spotlit card's BUY still cannot be clicked through the overlay")
	# Step 3: the shop works normally.
	await _click(_menu_node("ShopTourGotIt") as Control)
	await _frames(40)
	_expect(_tour() == 4 and spot.is_blocking() and spot.target == _menu_node("ShopCard_boost") and _text("ShopTourText") == "NEW: OXYGEN BOOST"
		and _text("ShopTourNote") == "One click in a level: +15 s of air for all.", "Then the zoom moves to Oxygen Boost, new with the shop too, with half a line")
	await _click(_menu_node("ShopTourGotIt") as Control)
	_expect(_tour() == 3 and not spot.is_blocking() and spot.mouse_filter == Control.MOUSE_FILTER_IGNORE, "GOT IT removes the overlay")
	_expect(spot.target == _menu_node("ShopCard_capacity") and spot.tip == null, "The tooltip goes; a gentle highlight stays on Boat Capacity")
	await _frames(20)
	_expect(_menu_node("ShopTourTip") == null and _dimmed_alpha(spot) < 0.01, "The tooltip has faded out and the dim is gone")
	_expect((_menu_node("BuyButton_capacity") as Button).has_focus() and (_menu_node("ShopBack") as Button).focus_mode == Control.FOCUS_ALL, "BUY has the focus; BACK is reachable again")
	await _click(_menu_node("BuyButton_capacity") as Control)
	_expect(economy.level_of("capacity") == 1 and economy.points == points_before - 450 and boat.capacity == 2, "A real click on UPGRADE buys Boat Capacity level 1 (450 LP, two seats)")
	_expect(_tour() == 0 and spot.target == null, "Buying ends the tour")
	var banner := _menu_node("ShopCelebration") as Label
	_expect(banner != null and banner.text == "BOAT CAPACITY LEVEL 1!" and spot.is_celebrating(), "\"BOAT CAPACITY LEVEL 1!\" celebrates the purchase")
	_expect(_menu_contains("Boat Capacity is now level 1/2!"), "The usual purchase line is shown too")
	_expect((_menu_node("BuyButton_capacity") as Button).text == "UPGRADE  ·  700 POINTS" and _text_of_card("capacity", "Tier") == "LEVEL 1/2",
		"The card moves on to the next tier at once: LEVEL 1/2, UPGRADE · 700 POINTS")
	await _frames(15)
	_expect(banner.modulate.a > 0.9 and SCREEN.encloses(banner.get_global_rect()), "The banner pops in, on screen")
	await _frames(135)
	_expect(is_instance_valid(banner) and banner.modulate.a > 0.9 and spot.is_celebrating(), "It is still fully readable after 2.5 seconds")
	var bought := (_menu_node("ShopCard_capacity") as Control).get_global_rect()
	_expect(bought.grow(8.0).encloses(banner.get_global_rect()) and banner.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"It stays on the bought card and lets clicks through")
	await _frames(160)
	_expect(_menu_node("ShopCelebration") == null and not spot.is_celebrating(), "and is gone after about five seconds")
	await _click(_menu_node("ShopBack") as Control)
	_expect(_menu_node("ContinueButton") != null, "BACK returns to the results screen")
	_press("ShopButton")
	await _frames(3)
	_expect(_tour() == 0 and _menu_node("ShopTourTip") == null and not _spot().is_blocking() and (_menu_node("ShopBack") as Button).has_focus(),
		"Reopening the shop: no tour, BACK focused")
	sections_done += 1


func _check_skip() -> void:
	await _win_level_two()
	_press("ShopButton")
	await _frames(3)
	_expect(_tour() == 1, "The tour starts on the first visit")
	await _click(_menu_node("ShopTourSkip") as Control)
	_expect(_tour() == 0 and _spot().target == null and not _spot().is_blocking(), "Clicking SKIP ends it at once, without the highlight step")
	await _frames(20)
	_expect(_menu_node("ShopTourTip") == null and (_menu_node("ShopBack") as Button).focus_mode == Control.FOCUS_ALL, "The tooltip is gone and the shop works")
	_press("BuyButton_capacity")
	_expect(economy.owns("capacity"), "Buying works normally after skipping")
	_press("ShopBack")
	_press("ShopButton")
	await _frames(3)
	_expect(_tour() != 1 and _tour() != 2 and _text("ShopTourText") != "These are your Light Points!", "A skipped tour does not come back")
	sections_done += 1


func _check_escape_and_keyboard() -> void:
	await _win_level_two()
	_press("ShopButton")
	await _frames(3)
	# Enter on the focused NEXT works like a click.
	var enter := InputEventAction.new()
	enter.action = "ui_accept"
	enter.pressed = true
	root.push_input(enter)
	enter = enter.duplicate()
	enter.pressed = false
	root.push_input(enter)
	await _frames(2)
	_expect(_tour() == 2 and not economy.owns("capacity"), "Enter presses NEXT (never a shop button)")
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	escape.pressed = true
	root.push_input(escape)
	await _frames(2)
	_expect(_tour() == 0 and not _spot().is_blocking() and _menu_node("ShopGrid") != null, "Esc skips the tour and stays in the shop")
	escape = escape.duplicate()
	root.push_input(escape)
	await _frames(2)
	_expect(_menu_node("ShopGrid") != null, "Esc after the tour does nothing to the shop")
	sections_done += 1


func _check_leave_without_buying() -> void:
	await _win_level_two()
	var points := economy.points
	_press("ShopButton")
	await _frames(3)
	_press("ShopTourNext")
	_press("ShopTourGotIt")
	await _pass_news()
	_expect(_tour() == 3, "Step 3 reached")
	await _click(_menu_node("ShopBack") as Control)
	_expect(_menu_node("ContinueButton") != null and economy.points == points and economy.purchases.is_empty(), "BACK in step 3 leaves without buying anything")
	_press("ShopButton")
	await _frames(3)
	_expect(_tour() == 0, "and the tour is not shown again")
	_press("ShopBack")
	_press("ContinueButton")
	_expect(manager.level_number == 4, "Level 4 can be played without the upgrade")
	sections_done += 1


func _check_from_map_and_short_on_points() -> void:
	_open_through(4)
	economy.points = 100
	main.call("_show_level_map")
	_press("MapShopButton")
	await _frames(3)
	_expect(_menu_node("ShopGrid") != null and _tour() == 1, "The tour also runs when the first visit is from the level map")
	_press("ShopTourNext")
	_expect(_text("ShopTourNote") == "Upgrades have levels. Each level costs more than the last, up to MAX LEVEL. The first level costs 450 LP. Win more stars to earn the rest.",
		"Short on points: step 2 also says what is missing")
	_press("ShopTourGotIt")
	await _pass_news()
	_expect((_menu_node("BuyButton_capacity") as Button).disabled and (_menu_node("ShopBack") as Button).has_focus(), "The UPGRADE button stays grey; BACK has the focus")
	_press("ShopBack")
	_expect(_menu_node("LevelGrid") != null and economy.purchases.is_empty(), "BACK returns to the map")
	sections_done += 1


func _check_replay_and_restart() -> void:
	await _win_level_two()
	_press("ShopButton")
	await _frames(3)
	_press("ShopTourSkip")
	_press("ShopBack")
	# Replaying Level 3 and winning again: no announcement, no tour.
	main.call("_begin_level_intro")
	await _play_current()
	_deliver_everyone()
	_expect(_menu_node("UnlockPanel") == null, "A replay of Level 3 does not announce the shop again")
	_press("ShopButton")
	await _frames(3)
	_expect(_tour() == 0, "nor show the tour")
	_press("ShopBack")
	# An intentional campaign restart starts over, tour included.
	manager.restart_campaign()
	_expect(not economy.shop_tour_seen, "Restart Campaign resets the tour")
	await _win_level_two()
	_press("ShopButton")
	await _frames(3)
	_expect(_tour() == 1, "After a restart the first shop visit shows the tour again")
	sections_done += 1


## Every item that opens later gets the same zoom-in, once: here Boat Engine (opens with Level 5)
## and Oxygen Boost, one after the other, each with half a line.
func _check_new_items() -> void:
	_open_through(5)
	economy.shop_tour_seen = true
	economy.spotlit.assign(["capacity"])
	economy.points = 2000
	main.call("_show_level_map")
	_press("MapShopButton")
	await _frames(3)
	var spot := _spot()
	_expect(_tour() == 4 and spot.is_blocking() and _text("ShopTourText") == "NEW: BOAT ENGINE" and _text("ShopTourStep") == "1 / 2",
		"Entering the shop zooms in on the first new item (Boat Engine, 1 / 2)")
	_expect(_text("ShopTourNote") == "A faster boat; rocks hurt the engine less.", "with half a line on what it does")
	_expect((_menu_node("ShopCard_engine") as Control).scale.x > 1.0, "and its card is drawn bigger")
	_press("ShopTourNext")
	await _frames(40) # The old tooltip fades out first.
	_expect(_text("ShopTourText") == "NEW: OXYGEN BOOST" and _text("ShopTourStep") == "2 / 2", "NEXT moves the zoom to Oxygen Boost (2 / 2) (%s, %s)" % [_text("ShopTourText"), _text("ShopTourStep")])
	_press("ShopTourGotIt")
	await _frames(3)
	_expect(_tour() == 0 and not spot.is_blocking() and economy.spotlit.has("engine") and economy.spotlit.has("boost"), "GOT IT ends it; both count as shown")
	_press("ShopBack")
	_press("MapShopButton")
	await _frames(3)
	_expect(_tour() == 0, "Back in the shop: no zoom again")
	_press("ShopBack")
	_open_through(7)
	_press("MapShopButton")
	await _frames(3)
	_expect(_tour() == 4 and _text("ShopTourText") == "NEW: LIGHTHOUSE POWER" and _text("ShopTourNote") == "Your beam reaches much further at night.",
		"Lighthouse Power gets its zoom once Level 7 is open")
	_press("ShopTourSkip")
	_expect(_tour() == 0 and economy.spotlit.has("light"), "SKIP ends the zoom too")
	sections_done += 1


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
	economy = manager.economy


func _open_through(number: int) -> void:
	for earlier in range(1, number):
		if not economy.best_stars.has(earlier):
			economy.best_stars[earlier] = 3


## Levels 1-2 already won (fixture: 250 points banked); Level 3 won: SHOP UNLOCKED!
## A perfect start earns 400, 50 short of the first seat; the fixture lets the tour end in a purchase.
func _win_level_two() -> void:
	_open_through(3)
	economy.points = maxi(economy.points, 250)
	manager.load_level(2)
	main.call("_begin_level_intro")
	await _play_current()
	_deliver_everyone()
	await _frames(2)


func _play_current() -> void:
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
		for person in manager.survivors:
			if person.state != Survivor.State.ACTIVE or boat.is_full():
				continue
			boat.global_position = person.global_position
			manager.try_interact()
		boat.global_position = harbor.global_position
		manager.try_interact()


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## A real left click (press and release) pushed through the viewport at the control's centre.
func _click(control: Control) -> void:
	if control == null:
		return
	var at := control.get_global_rect().get_center()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = at
	press.global_position = at
	press.pressed = true
	root.push_input(press, true)
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0
	root.push_input(release, true)
	await process_frame


## Clicks through the NEW items' zoom-in (after the tour's GOT IT, Oxygen Boost).
func _pass_news() -> void:
	await _frames(40)
	var guard := 0
	while _tour() == 4 and guard < 6:
		guard += 1
		(_menu_node("ShopTourTip").find_child("ShopTourGotIt" if _menu_node("ShopTourTip").find_child("ShopTourGotIt", true, false) != null else "ShopTourNext", true, false) as Button).pressed.emit()
		await _frames(40)


func _spot() -> ShopSpotlight:
	return _menu_node("ShopSpotlight") as ShopSpotlight


func _tour() -> int:
	return int(main.get("_shop_tour"))


func _dimmed_alpha(spot: ShopSpotlight) -> float:
	return float(spot.get("_dim_alpha"))


func _menu_node(node_name: String) -> Node:
	var menu := main.get("_menu") as Control
	return null if menu == null else menu.find_child(node_name, true, false)


## A label inside one shop card ("Tier", "Current", "Next", "Status").
func _text_of_card(id: String, label_name: String) -> String:
	var card := _menu_node("ShopCard_" + id)
	var label := card.find_child(label_name, true, false) as Label if card != null else null
	return label.text if label != null else ""


func _text(node_name: String) -> String:
	var label := _menu_node(node_name) as Label
	return label.text if label != null else ""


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


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	if sections_done != SECTIONS:
		_expect(false, "All %d check sections ran to the end (%d did; a script error aborted the rest)" % [SECTIONS, sections_done])
	print("SHOP TOUR SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
