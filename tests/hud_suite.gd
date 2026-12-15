extends SceneTree
## godot --headless --fixed-fps 60 --path . --script res://tests/hud_suite.gd
## Covers the top HUD and the player-facing guidance added on top of the rules:
## - the HUD has no clock and shows one heart per life (Levels 1-2: one, Levels 3-5: two);
## - losing a survivor hides a heart and plays the big heart-break, then either the GAME LOST
##   screen (last life) or, with a life left, a short freeze and the level carries on;
## - the Level 1 guided tour: movement hint when the boat arrives, E prompts at a survivor and
##   at the harbor, nothing of it in other levels;
## - the first-sighting warning (Levels 1 and 3) and which levels make the boat wait for the mouse;
## - the background no longer draws the fog and storm placeholders;
## - how long the notice line and the gold banner stay (5-7 s, by length), that a less urgent
##   notice still cannot cover a fresh urgent one, and that the banner never shares its spot
##   with the Level 1 progress callout;
## - the LEVEL COMPLETE screen of Levels 1-9: no star reasons, no survivor count, evenly stacked;
## - Level 1's MOVE YOUR MOUSE and MOVE YOUR BOAT hints stay at least 5 s however soon the player
##   acts, remember an early action, still react at once after 5 s, pause with the game, restart
##   on a retry, and never hold back aiming or steering;
## - nothing covers anything else (the UI overlap audit): MOVE YOUR BOAT and the E prompts make room
##   for the gold banner, the callout and the survivors' AIR readouts; speech bubbles keep off the
##   HARBOR sign and out from under the banner; the heart-break caption keeps off the LIGHTHOUSE
##   label; the Oxygen Boost hint keeps off the AIR readouts; and the bottom line starts every attempt
##   empty. Every duration and fade involved is unchanged.
## Main's _process is off; the suite steps every animation by hand.

const STEP := 1.0 / 60.0
const SCREEN := Rect2(0, 0, 1152, 648)
const LIVES := [1, 1, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
## Lines the LEVEL COMPLETE screen used to show; none of them may come back.
const REMOVED_RESULT_TEXT := ["Finished: +1 star", "+1 star", "Nobody drowned", "air turned red", "missed", "delivered", "0 lost"]
const REQUIRED_HUD_TEXT := ["ONE LAST LIGHT", "LEVEL 1"]
## The bar is icons now: none of the old captions remain.
const FORBIDDEN_HUD_TEXT := ["TIME", "ABOARD", "DELIVERED", "LOST", "STAR BANK", "SURVIVOR HEARTS", "LIVES", "FOG", "STORM", "EMERGENCY"]
const WIDGETS := ["Seats", "LifeHearts", "Progress", "Points"]
## The Oxygen Boost hint's usual place, to the right of its button at (36, 452).
const BOOST_HINT_USUAL := Rect2(122, 462, 250, 58)
const WARNING_1 := "Careful! If one person drowns, the game is lost."

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var harbor: Harbor
var tour: TourOverlay
var heart_break: HeartBreak
var sections_started: int = 0
var sections_done: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Display: %s" % DisplayServer.get_name())
	await _boot(1)
	if main == null:
		_finish()
		return
	_check_hud_text_and_background()
	await _check_lives_per_level()
	await _boot(1)
	await _check_level_one_tour()
	await _boot(1)
	await _check_level_one_heart_break_and_retry()
	await _boot(3)
	await _check_level_three_two_lives()
	await _boot(2)
	await _check_no_tour_outside_level_one()
	await _check_boat_wait_by_level()
	await _boot(2)
	await _check_notice_line()
	await _boot(1)
	await _check_banner_waits_for_callout()
	await _boot(1)
	await _check_results_screens()
	await _boot(1)
	await _check_mouse_hint_minimum()
	await _boot(1)
	await _check_boat_hint_minimum()
	await _boot(1)
	_check_move_hint_clear_of_banner()
	await _boot(1)
	_check_move_hint_banner_mid_hint()
	await _boot(1)
	_check_move_hint_nowhere_clear()
	await _boot(1)
	_check_prompt_placement()
	await _boot(1)
	_check_bubbles_clear()
	await _boot(1)
	_check_heart_caption_clear()
	await _boot(1)
	_check_notice_cleared_between_attempts()
	await _boot(5)
	_check_boost_hint_clear()
	_finish()


# --- helpers --------------------------------------------------------------------------------

func _boot(level_number: int) -> void:
	if is_instance_valid(main):
		main.queue_free()
		await process_frame
	paused = false
	main = null
	var scene := load("res://scenes/main.tscn") as PackedScene
	if scene == null:
		_expect(false, "Main scene loads")
		return
	main = scene.instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	manager = main.get("manager") as RescueGameManager
	boat = main.get("boat") as RescueBoat
	harbor = main.get("harbor") as Harbor
	tour = main.get("_tour") as TourOverlay
	heart_break = main.get("_heart_break") as HeartBreak
	if level_number != 1:
		manager.load_level(level_number - 1) # Fixture: jump straight to the level under test.


## Launch (or replay) the loaded level and play its countdown by hand.
func _launch() -> void:
	if main.get("_tutorial_open") == true:
		main.call("_launch_first_round")
	else:
		main.call("_begin_level_intro")
	var guard := 0
	while main.get("_intro_active") == true and guard < 400:
		main.call("_advance_intro", STEP)
		guard += 1
	if main.get("_showcase_active") == true: # (a new mechanic's teaching moment is skipped)
		main.call("_end_showcase", true)


## Level 1-3: the first mouse move, then the 5 s wait and the 3 s sail-in, stepped by hand.
func _bring_boat_in() -> void:
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	var guard := 0
	while (main.get("_boat_delay") >= 0.0 or main.get("_late_arrival") == true) and guard < 1200:
		main.call("_advance_late_arrival", STEP)
		guard += 1
	if main.get("_showcase_active") == true: # (a new mechanic's teaching moment is skipped)
		main.call("_end_showcase", true)


func _step_tour(seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		main.call("_advance_tour", STEP)
		left -= STEP


func _step_heart_break() -> void:
	var guard := 0
	while heart_break.is_playing() and guard < 400:
		main.call("_advance_heart_break", STEP)
		guard += 1


func _lose(person: Survivor) -> void:
	person.oxygen_remaining = 0.001
	person._process(0.01)


func _hearts() -> Array:
	return main.get("_hearts")


func _visible_hearts() -> int:
	var count := 0
	for heart: LifeHeart in _hearts():
		if heart.visible:
			count += 1
	return count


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


func _menu_node(node_name: String) -> Node:
	var menu := main.get("_menu") as Control
	return null if menu == null else menu.find_child(node_name, true, false)


func _top_panel() -> Control:
	return (main.get("_hud") as CanvasLayer).get_child(0) as Control


## Steps the MOVE YOUR MOUSE cue by hand (no frames pass, so nothing else moves it on).
func _step_cue(seconds: float) -> void:
	var cue := main.get("_cue") as MouseCue
	for i in range(roundi(seconds / STEP)):
		cue._process(STEP)


## A real mouse motion pushed through the viewport, as the player's mouse would send it.
func _move_mouse_to(point: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)


## Level 1 lost on purpose, the heart-break played, then RETRY LEVEL 1 and its countdown.
func _lose_and_retry() -> void:
	_lose(manager.survivors[0])
	_step_heart_break()
	var retry := (main.get("_menu") as Control).find_child("ReplayButton", true, false) as Button
	retry.pressed.emit()
	_launch()


## Steps main's whole _process (the notice line counts down there).
func _step_main(seconds: float) -> void:
	for i in range(roundi(seconds / STEP)):
		main.call("_process", STEP)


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


# --- sections -------------------------------------------------------------------------------

func _check_hud_text_and_background() -> void:
	sections_started += 1
	var texts: Array[String] = []
	for label: Label in _top_panel().find_children("*", "Label", true, false):
		texts.append(label.text.to_upper())
	for wanted in REQUIRED_HUD_TEXT:
		_expect(wanted in texts, "The top HUD shows %s" % wanted)
	for banned in FORBIDDEN_HUD_TEXT:
		var found := false
		for text in texts:
			found = found or banned in text
		_expect(not found, "The top HUD no longer shows %s" % banned)
	for widget in WIDGETS:
		_expect(_top_panel().find_child(widget, false, false) != null, "The top bar has its %s icon widget" % widget)
	_expect(main.get("_stat_labels") == null, "There are no numeric caption readouts (and no clock)")
	var source: String = main.get_script().source_code
	_expect(not ("FOG" in source) and not ("STORM" in source) and not ("Weather areas" in source),
		"The background no longer draws the fog and storm placeholders")
	var no_clock := true
	for level in manager.levels:
		no_clock = no_clock and not level.time_limit_enabled
	_expect(no_clock, "No level fails on time")
	sections_done += 1


func _check_lives_per_level() -> void:
	sections_started += 1
	var panel := _top_panel().get_global_rect()
	for index in range(manager.levels.size()):
		manager.load_level(index)
		var hearts := _hearts()
		var row := main.get("_hearts_row") as Control
		_expect(hearts.size() == LIVES[index] and row.get_child_count() == LIVES[index] and _visible_hearts() == LIVES[index],
			"Level %d shows %d full heart(s)" % [index + 1, LIVES[index]])
		var inside := true
		for heart: LifeHeart in hearts:
			inside = inside and panel.encloses(heart.get_global_rect())
		var clear := true
		for widget in ["Seats", "Progress", "Points"]:
			var rect := (_top_panel().find_child(widget, false, false) as Control).get_global_rect()
			for heart: LifeHeart in hearts:
				clear = clear and not rect.intersects(heart.get_global_rect())
		_expect(inside and clear, "Level %d: the hearts sit inside the bar and clear of the other icons" % (index + 1))
		var progress := main.get("_progress") as RescueProgress
		_expect(progress.total == manager.survivors_total and progress.required == manager.level.required_deliveries() and progress.delivered == 0,
			"Level %d: the progress bar counts %d survivors, %d needed to win" % [index + 1, manager.survivors_total, manager.level.required_deliveries()])
		_expect((main.get("_round_label") as Label).text == "LEVEL %d" % (index + 1) and _top_panel().find_child("LevelPips", true, false) == null,
			"Level %d: the bar says LEVEL %d, with no row of level dots" % [index + 1, index + 1])
	manager.load_level(0)
	sections_done += 1


func _check_level_one_tour() -> void:
	sections_started += 1
	_launch()
	_expect(manager.round_active and not boat.controls_enabled and not tour.move_showing, "Level 1: no movement hint before the boat arrives")
	var person := manager.survivors[0]
	person.discover()
	var banner := main.get("_banner") as Panel
	_expect(banner.visible and (main.get("_banner_label") as Label).text == "Careful! If one person drowns, the game is lost.",
		"Level 1: the first sighting shows the one-life warning")
	var warning_seconds: float = main.call("reading_seconds", (main.get("_banner_label") as Label).text)
	_expect(warning_seconds >= 5.0 and warning_seconds <= 7.0, "It is given %.1f s on screen (5-7 s)" % warning_seconds)
	for i in range(int(5.0 / STEP)):
		main.call("_advance_banner", STEP)
	_expect(banner.visible and banner.modulate.a > 0.99, "After 5 seconds it is still fully readable")
	for i in range(int((warning_seconds - 5.0 + 0.2) / STEP)):
		main.call("_advance_banner", STEP)
	_expect(not banner.visible, "Then it fades out and disappears by itself")
	person.discovered = false
	person.discover()
	_expect(not banner.visible, "It is shown only once per attempt")

	_bring_boat_in()
	_expect(boat.controls_enabled and tour.move_showing, "When the boat has arrived, the movement hint appears")
	_step_tour(0.6)
	_expect(tour.visible and tour.move_alpha > 0.9 and tour.prompt_text == "", "The screen dims around the boat and the hint is fully shown, with no E prompt yet")
	_step_tour(2.0)
	_expect(tour.move_showing, "The hint waits for the player")
	_step_tour(3.0)
	_expect(tour.move_showing and not tour.move_done, "Past its 5-second minimum it still waits for the player")
	Input.action_press("move_left")
	_step_tour(STEP)
	Input.action_release("move_left")
	_expect(not tour.move_showing, "After the minimum, the first steering key dismisses the hint at once")
	_step_tour(0.5)
	_expect(tour.move_alpha == 0.0, "The dim and the hint fade out")

	boat.global_position = person.global_position + Vector2(20, 0)
	_step_tour(0.3)
	_expect(tour.prompt_text == "Press Shift to pick up the survivor" and tour.prompt_alpha > 0.9, "Beside the survivor an E prompt says to pick them up")
	boat.global_position = person.global_position + Vector2(200, 0)
	_step_tour(0.3)
	_expect(tour.prompt_text == "", "Out of range the prompt goes away")
	boat.global_position = person.global_position + Vector2(20, 0)
	manager.try_interact()
	_step_tour(0.3)
	_expect(boat.passengers.size() == 1 and tour.prompt_text == "", "After pickup the pickup prompt is gone")
	_expect(not harbor.calling, "(main's _process is stepped by hand here)")
	main.call("_process", STEP)
	_expect(harbor.calling, "With every seat taken the harbor blinks to call the boat back")
	var other := manager.survivors[1]
	boat.global_position = other.global_position
	manager.try_interact()
	var bubble_found := false
	for node in main.get_node("World").get_children():
		bubble_found = bubble_found or (node is FloatingText and (node as FloatingText).text.begins_with("Boat full"))
	_expect(bubble_found and other.state == Survivor.State.ACTIVE, "E at another survivor with a full boat: a \"Boat full\" bubble, nobody boards")
	boat.global_position = harbor.global_position
	main.call("_process", STEP)
	_expect(not harbor.calling, "In the harbor the blinking stops")
	_step_tour(0.3)
	_expect(tour.prompt_text == "Press Shift to drop off the survivor", "Back at the harbor an E prompt says to drop them off")
	main.call("_toggle_pause")
	main.call("_advance_tour", STEP)
	_expect(not tour.visible, "The tour is hidden while paused")
	main.call("_toggle_pause")
	manager.try_interact()
	_expect(manager.delivered_count == 1 and manager.round_active, "Dropping off the first of two: Level 1 goes on")
	boat.global_position = manager.survivors[1].global_position
	manager.try_interact()
	boat.global_position = harbor.global_position
	manager.try_interact()
	_expect(manager.result == RescueGameManager.Result.VICTORY, "Dropping off the second wins Level 1")
	main.call("_advance_tour", STEP)
	_expect(not tour.visible and tour.prompt_text == "", "Nothing of the tour is left on the results screen")
	sections_done += 1


func _check_level_one_heart_break_and_retry() -> void:
	sections_started += 1
	_launch()
	_bring_boat_in()
	_lose(manager.survivors[0])
	_expect(not manager.round_active and manager.result == RescueGameManager.Result.SURVIVOR_LOST, "Level 1: one drowned survivor loses the game")
	_expect(_visible_hearts() == 0 and heart_break.is_playing() and main.get("_menu") == null,
		"The heart disappears from the bar and the big heart-break plays first")
	_expect(not paused, "Nothing needs freezing: the round is already over")
	main.call("_advance_heart_break", HeartBreak.RISE + HeartBreak.HOLD * 0.5)
	_expect(heart_break.is_playing() and main.get("_menu") == null, "Mid-animation there is still no menu")
	_step_heart_break()
	_expect(not heart_break.is_playing() and _menu_contains("GAME LOST") and _menu_contains("RETRY LEVEL 1"),
		"Then the GAME LOST screen offers RETRY LEVEL 1")
	_expect(_menu_contains("Level 1 has 1 life: one drowned survivor ends the level. Stars are only earned for a won level."),
		"It explains the life rule and why there are no stars")
	var retry := (main.get("_menu") as Control).find_child("ReplayButton", true, false) as Button
	retry.pressed.emit()
	_expect(_visible_hearts() == 1 and not heart_break.is_playing(), "Retry brings the heart back")
	_launch()
	_expect(manager.round_active and manager.lost_count == 0, "The retried level runs again")
	sections_done += 1


func _check_level_three_two_lives() -> void:
	sections_started += 1
	_launch()
	_expect(_visible_hearts() == 2, "Level 3 starts with two hearts")
	manager.survivors[0].discover()
	_expect((main.get("_banner_label") as Label).text == "Careful! If two people drown, the game is lost.",
		"Level 3: the first sighting shows the two-lives warning")
	_bring_boat_in()
	var other := manager.survivors[2]
	_lose(manager.survivors[0])
	_expect(manager.round_active and manager.result == RescueGameManager.Result.NONE and _visible_hearts() == 1,
		"The first loss costs one heart and the level goes on")
	_expect(heart_break.is_playing() and paused and main.get("_heart_freeze") == true and main.get("_menu") == null,
		"The heart-break plays over a frozen game, without a menu")
	var oxygen := other.oxygen_remaining
	await physics_frame
	await physics_frame
	_expect(is_equal_approx(oxygen, other.oxygen_remaining), "Oxygen does not drain during the heart-break")
	var esc := InputEventAction.new()
	esc.action = "pause_game"
	esc.pressed = true
	main.call("_unhandled_input", esc)
	_expect(main.get("_paused") == false, "Esc does not open the pause menu during the heart-break")
	_step_heart_break()
	_expect(not paused and main.get("_heart_freeze") == false and manager.round_active and main.get("_menu") == null,
		"Afterwards the game simply continues")
	_lose(manager.survivors[1])
	_expect(not manager.round_active and manager.result == RescueGameManager.Result.SURVIVOR_LOST and _visible_hearts() == 0,
		"The second loss ends Level 3")
	_step_heart_break()
	_expect(_menu_contains("GAME LOST") and _menu_contains("Two survivors drowned") and _menu_contains("RETRY LEVEL 3"),
		"The GAME LOST screen follows the second heart-break")
	sections_done += 1


func _check_no_tour_outside_level_one() -> void:
	sections_started += 1
	_launch()
	_bring_boat_in()
	main.call("_advance_tour", STEP)
	_expect(not tour.move_showing and not tour.visible, "Level 2 has no movement hint")
	var person := manager.survivors[0]
	person.discover()
	_expect(not (main.get("_banner") as Panel).visible, "Level 2 has no first-sighting warning")
	boat.global_position = person.global_position
	_step_tour(0.3)
	_expect(tour.prompt_text == "" and not tour.visible, "Level 2 has no E prompts")
	sections_done += 1


func _check_boat_wait_by_level() -> void:
	sections_started += 1
	for index in range(manager.levels.size()):
		manager.load_level(index)
		_launch()
		var waits := index < 3
		_expect((not boat.controls_enabled and main.get("_awaiting_mouse") == true) == waits,
			"Level %d: after the countdown the boat %s" % [index + 1, "waits for the mouse" if waits else "is ready at once"])
		manager._end_round(RescueGameManager.Result.SURVIVOR_LOST)
		_step_heart_break()
	sections_done += 1


## The notice line in the bottom bar: 5-7 s by length, paused with the game, one line only, and the
## same rule as before for which notice wins (a less urgent one waits 2.5 s after an urgent one).
func _check_notice_line() -> void:
	sections_started += 1
	_launch()
	var notice := main.get("_notice") as Label
	var context := main.get("_context") as Label
	var aim := "Aim the light with your mouse to find the survivors."
	_expect(manager.round_active and notice.text == aim, "Level 2 starts with the aiming notice in the bottom bar")
	var short := "Delivered 1 to the harbor."
	var long := "Survivor 03 aboard. Oxygen secured. 2/2 seats occupied."
	var in_range := true
	for message in [short, aim, long, "You lost a life. Keep going: one more loss ends the game.", "Boat full. Return to the harbor and press Shift to unload."]:
		var seconds: float = main.call("reading_seconds", message)
		in_range = in_range and seconds >= 5.0 and seconds <= 7.0
	_expect(in_range, "Every gameplay notice stays between 5 and 7 seconds")
	var short_time: float = main.call("reading_seconds", short)
	var long_time: float = main.call("reading_seconds", long)
	_expect(long_time > short_time + 0.5, "A longer notice stays longer (%.1f s against %.1f s)" % [long_time, short_time])
	manager.notification.emit(short, "success")
	_step_main(4.8)
	_expect(notice.text == short and notice.self_modulate == Color("7fe0cc"), "A short notice is still there, in its colour, after 4.8 s (it used to go after 2.5 s)")
	_step_main(short_time - 4.8 + 0.1)
	_expect(notice.text == "", "It goes by itself after %.1f s" % short_time)
	manager.notification.emit(long, "success")
	_step_main(short_time + 0.2)
	_expect(notice.text == long, "A longer notice is still there when a short one would be gone")
	_step_main(long_time - short_time)
	_expect(notice.text == "", "and goes after %.1f s" % long_time)
	# Which notice wins is unchanged.
	var drowned := "Survivor 02 lost. Their oxygen ran out."
	var spotted := "Survivor spotted · air left 0:40."
	manager.notification.emit(drowned, "danger")
	_step_main(1.0)
	manager.notification.emit(spotted, "info")
	_expect(notice.text == drowned and notice.self_modulate == Color("fa958a"), "A less urgent notice cannot cover a fresh danger notice")
	_step_main(1.6)
	_expect(notice.text == drowned, "The danger notice is still up 2.6 s later")
	manager.notification.emit(spotted, "info")
	_expect(notice.text == spotted, "After 2.5 s a newer notice replaces it, as before: one line, never two at once")
	manager.notification.emit(short, "success")
	_expect(notice.text == short, "A notice as urgent or more replaces the last one at once")
	main.call("_toggle_pause")
	_step_main(10.0)
	_expect(notice.text == short, "While the game is paused a notice does not run out")
	main.call("_toggle_pause")
	await process_frame
	var bar := (notice.get_parent() as Control).get_global_rect()
	_expect(bar.encloses(notice.get_global_rect()) and not context.get_global_rect().intersects(notice.get_global_rect()),
		"The notice line sits inside the bottom bar, clear of the hint above it")
	manager.notification.emit(drowned, "danger")
	manager._end_round(RescueGameManager.Result.SURVIVOR_LOST)
	_step_heart_break()
	_launch()
	_expect(manager.round_active and notice.text == aim, "A new round starts with a clean line: the aiming notice shows at once")
	sections_done += 1


## Level 1: someone is seen before the first mouse move, so the warning is up when the progress
## callout arrives. The two share the spot under the top bar and are never shown together.
func _check_banner_waits_for_callout() -> void:
	sections_started += 1
	_launch()
	var banner := main.get("_banner") as Panel
	var callout := main.get("_callout") as Panel
	manager.survivors[0].discover()
	var warning := (main.get("_banner_label") as Label).text
	_expect(banner.visible and not callout.visible, "Level 1: seen before the first mouse move, the warning shows at once")
	main.call("_advance_banner", 1.0)
	main.call("_on_first_mouse_move")
	main.call("_advance_callout", STEP)
	main.call("_advance_banner", STEP)
	var queue := main.get("_banner_queue") as Array
	_expect(callout.visible and not banner.visible and queue.size() == 1 and queue[0] == warning,
		"The progress callout takes the spot and the warning waits for it")
	var apart := true
	var guard := 0
	while callout.visible and guard < 900:
		main.call("_advance_callout", STEP)
		main.call("_advance_banner", STEP)
		apart = apart and not (callout.visible and banner.visible)
		guard += 1
	_expect(apart, "The callout and the warning are never on screen together")
	_expect(banner.visible and banner.modulate.a > 0.99 and (main.get("_banner_label") as Label).text == warning,
		"After the callout the warning shows again, fully")
	var shown := 0.0
	while banner.visible and shown < 10.0:
		main.call("_advance_banner", STEP)
		shown += STEP
	var expected: float = main.call("reading_seconds", warning)
	_expect(absf(shown - expected) < 0.1, "and stays its whole %.1f s (%.1f s)" % [expected, shown])
	sections_done += 1


## The LEVEL COMPLETE screen of every level that has one (Level 15 ends in the finale and the
## campaign summary): what stays, what is gone, and an even stack with no empty line left behind.
## Level 10 is left out: its last signal only appears once the others are home.
func _check_results_screens() -> void:
	sections_started += 1
	for number in range(1, manager.levels.size()):
		if manager.levels[number - 1].last_signal_count() > 0:
			continue
		var label := "Level %d" % number
		manager.load_level(number - 1)
		_launch()
		_bring_boat_in()
		manager.survivors[0].discover() # A banner still running when the level ends.
		_deliver_everyone()
		await process_frame
		await process_frame
		var heading := _menu_node("ResultHeading") as Label
		_expect(manager.result == RescueGameManager.Result.VICTORY and heading != null and heading.text == "LEVEL %d COMPLETE" % number,
			"%s: the results screen says LEVEL %d COMPLETE" % [label, number])
		var row := _menu_node("StarRow") as StarRow
		_expect(row != null and manager.level_stars == 3 and row.stars == 3, "%s: three star icons for a perfect rescue" % label)
		var earned := _menu_node("PointsEarned") as Label
		var bank := _menu_node("BankLabel") as Label
		_expect(earned != null and earned.text == "+%d Light Points" % manager.level_points and bank != null and bank.text == "Your Light Points: %d" % manager.points,
			"%s: the Light Points earned and the balance" % label)
		var cont := _menu_node("ContinueButton") as Button
		_expect(_menu_node("ShopButton") != null and _menu_node("LevelsButton") != null and cont != null and cont.text == "CONTINUE TO LEVEL %d" % (number + 1),
			"%s: SHOP, LEVELS and CONTINUE TO LEVEL %d" % [label, number + 1])
		var announced := manager.shop_just_opened or not manager.unlocked_items.is_empty()
		var panel_ok := (_menu_node("UnlockPanel") != null) == announced
		if number == 3:
			panel_ok = panel_ok and announced and (_menu_node("UnlockTitle") as Label).text == "SHOP UNLOCKED!"
		_expect(panel_ok, "%s: the unlock panel shows exactly when something was unlocked%s" % [label, " (SHOP UNLOCKED!)" if number == 3 else ""])
		var found: Array[String] = []
		for fragment in REMOVED_RESULT_TEXT:
			if _menu_contains(fragment):
				found.append(fragment)
		_expect(_menu_node("RatingReasons") == null and found.is_empty(),
			"%s: no star reasons and no survivor count on the screen%s" % [label, "" if found.is_empty() else " (found: %s)" % ", ".join(found)])
		_expect(manager.delivered_count == manager.survivors_total and manager.lost_count == 0 and not manager.any_critical and manager.economy.best_stars.get(number, 0) == 3,
			"%s: the counts and the rating behind the stars are still kept" % label)
		var box := main.get("_menu_box") as VBoxContainer
		var gap := box.get_theme_constant("separation")
		var even := true
		var previous: Control = null
		for child in box.get_children():
			var control := child as Control
			if control == null or not control.visible:
				continue
			if previous != null:
				even = even and is_equal_approx(control.position.y - previous.get_rect().end.y, gap)
			previous = control
		var empty := false
		for text: Label in box.find_children("*", "Label", true, false):
			empty = empty or text.text.strip_edges() == ""
		_expect(even and not empty, "%s: everything is stacked %d px apart, with no empty line left" % [label, gap])
		var pair := bank.position.y - earned.get_rect().end.y
		_expect(earned.get_parent() == bank.get_parent() and is_equal_approx(pair, 4.0) and earned.get_global_rect().end.y > row.get_global_rect().end.y,
			"%s: the balance sits right under the points earned (%d px), below the stars" % [label, pair])
		var menu_panel := box.get_parent().get_parent() as Control
		_expect(SCREEN.encloses(menu_panel.get_global_rect()), "%s: the results screen fits on screen" % label)
		_expect(not (main.get("_banner") as Panel).visible, "%s: no gameplay banner is left behind the results" % label)
	sections_done += 1


# --- utilities ------------------------------------------------------------------------------

## MOVE YOUR MOUSE: a mouse move straight away counts at once for the game (the boat's wait starts)
## and is remembered by the cue, which still stays 5 s from when it appeared and then fades by
## itself. Aiming is never held back; the 5 s stop with the game; a retry starts afresh; and a move
## after 5 s lets the cue go at once.
func _check_mouse_hint_minimum() -> void:
	sections_started += 1
	var cue := main.get("_cue") as MouseCue
	var lighthouse := main.get("lighthouse") as Lighthouse
	_launch()
	_expect(cue.is_playing() and cue.hold and main.get("_awaiting_mouse") == true,
		"Level 1: MOVE YOUR MOUSE starts with the round and waits for the mouse")
	_step_cue(cue.start_delay) # The GO! flash clears; the cue starts to appear (its 5 s count from here).
	_step_cue(0.4)
	_expect(cue.visible and cue.modulate.a > 0.99, "0.4 s after it appears the cue is fully shown")
	var anchor: Vector2 = main.get("_mouse_anchor")
	_move_mouse_to(anchor + Vector2(120, 40))
	_expect(main.get("_awaiting_mouse") == false and is_equal_approx(main.get("_boat_delay"), manager.level.boat_delay_after_mouse),
		"A real mouse move then counts at once: the boat's %.0f s wait starts immediately" % manager.level.boat_delay_after_mouse)
	_expect(cue.is_playing() and not cue.hold and cue.modulate.a > 0.99,
		"Immediate mouse movement does not dismiss MOVE YOUR MOUSE: the move is remembered and the cue stays")
	var callout := main.get("_callout") as Panel
	var cue_box := cue.get_global_transform_with_canvas() * cue.box_rect()
	var island_top := lighthouse.get_global_transform_with_canvas().origin.y - 55.0 # The island's halo.
	_expect(callout.visible and cue_box.position.y >= callout.get_global_rect().end.y + 3.0 and cue_box.end.y < island_top and SCREEN.encloses(cue_box),
		"The progress callout, now up at the same time, sits above the cue without touching it (gap %.0f px), and the cue stays clear of the island" % (cue_box.position.y - callout.get_global_rect().end.y))

	# Aiming while the cue is up: the beam turns towards the pointer at full speed.
	var wanted := (lighthouse.get_global_mouse_position() - lighthouse.global_position).angle()
	lighthouse.beam_angle = wanted + PI * 0.75
	lighthouse._process(0.1)
	var gap := absf(wrapf(lighthouse.beam_angle - wanted, -PI, PI))
	_expect(lighthouse.enabled and lighthouse.is_processing() and lighthouse.can_process() and is_equal_approx(gap, PI * 0.75 - lighthouse.rotation_speed * 0.1),
		"While the cue is up the lighthouse aims at the mouse as usual (turned %.2f rad in 0.1 s)" % (PI * 0.75 - gap))

	# Paused: the cue's 5 s stop with the game.
	_step_cue(1.0) # 1.4 s after it appeared
	var before := cue.elapsed
	main.call("_toggle_pause")
	for i in range(30):
		await process_frame
	_expect(cue.elapsed == before and not cue.can_process() and cue.is_playing(), "While paused the cue's minimum time does not run")
	main.call("_toggle_pause")

	_step_cue(3.5) # 4.9 s after it appeared, no further mouse movement
	_expect(cue.is_playing() and cue.modulate.a > 0.99, "4.9 s after it appeared the cue is still fully shown")
	_step_cue(0.4) # 5.3 s
	_expect(cue.is_playing() and cue.modulate.a < 0.99, "From 5 s it fades out by itself: the early move did not have to be repeated")
	_step_cue(0.5) # 5.8 s
	_expect(not cue.is_playing() and not cue.visible, "and it is gone 0.7 s later")
	_expect(is_equal_approx(main.get("_boat_delay"), manager.level.boat_delay_after_mouse),
		"The cue never touched the boat's wait (still counted from the first move)")

	# A retry starts the cue and its minimum afresh: nothing of the earlier move is carried over.
	_lose_and_retry()
	_expect(cue.is_playing() and cue.hold and is_equal_approx(cue.elapsed, -cue.start_delay) and main.get("_awaiting_mouse") == true,
		"After a retry the cue starts again from the beginning and waits for the mouse")
	_step_cue(cue.start_delay + 6.0)
	_expect(cue.is_playing() and cue.modulate.a > 0.99, "Without a mouse move it stays past 5 s, waiting for the player")
	anchor = main.get("_mouse_anchor")
	_move_mouse_to(anchor + Vector2(-90, 60))
	_step_cue(0.3)
	_expect(main.get("_awaiting_mouse") == false and cue.is_playing() and cue.modulate.a < 0.99,
		"A mouse move after 5 s dismisses the cue at once: it starts fading straight away")
	_step_cue(0.5)
	_expect(not cue.is_playing(), "and it is gone after its 0.7 s fade")
	sections_done += 1


## MOVE YOUR BOAT: a real WASD or arrow key straight away steers the boat at once and is remembered
## by the hint, which stays 5 s from when it appeared and then goes by itself. The 5 s stop with
## the game, a retry starts afresh, and a key after 5 s dismisses the hint at once.
func _check_boat_hint_minimum() -> void:
	sections_started += 1
	_launch()
	_bring_boat_in()
	_expect(boat.controls_enabled and tour.move_showing and tour.move_shown_seconds == 0.0 and not tour.move_done,
		"Level 1: MOVE YOUR BOAT appears when the boat has arrived")
	var moved := await _hold_key(KEY_A, 20)
	_expect(moved.x < -2.0 and boat.velocity.x < 0.0, "The A key straight away steers the boat at once (%.0f px in 20 frames)" % -moved.x)
	_expect(tour.move_showing and tour.move_done,
		"Immediate WASD input does not dismiss MOVE YOUR BOAT: the key is remembered and the hint stays")

	# Paused: the hint's 5 s stop with the game.
	var shown := tour.move_shown_seconds
	main.call("_toggle_pause")
	for i in range(60):
		main.call("_advance_tour", STEP)
	_expect(tour.move_shown_seconds == shown and tour.move_showing, "While paused the hint's minimum time does not run")
	main.call("_toggle_pause")

	_step_tour(4.5)
	_expect(tour.move_shown_seconds < 5.0 and tour.move_showing and tour.move_alpha > 0.99 and tour.prompt_text == "",
		"%.2f s after it appeared the hint is still fully shown (and no E prompt yet)" % tour.move_shown_seconds)
	_step_tour(0.25)
	_expect(not tour.move_showing, "Once it has been up 5 s it goes by itself: the key did not have to be pressed again")
	_step_tour(0.4)
	_expect(tour.move_alpha == 0.0, "The dim and the hint fade out as before")

	# A retry starts the hint and its minimum afresh: nothing of the earlier key is carried over.
	_lose_and_retry()
	_expect(not tour.move_showing and not tour.move_done and tour.move_shown_seconds == 0.0, "After a retry the hint is reset")
	_bring_boat_in()
	_expect(tour.move_showing and not tour.move_done and tour.move_shown_seconds == 0.0, "The retried level shows it again from the beginning")
	moved = await _hold_key(KEY_RIGHT, 6)
	_expect(moved.x > 0.0 and tour.move_showing and tour.move_done,
		"Immediate arrow input steers at once and does not dismiss the hint either: it is remembered")
	_step_tour(4.7)
	_expect(tour.move_shown_seconds < 5.0 and tour.move_showing, "It stays until it has been up 5 s")
	_step_tour(0.25)
	_expect(not tour.move_showing, "Then it goes by itself")

	# Once more: no key for 5 s, then a key after the minimum dismisses it at once.
	_lose_and_retry()
	_bring_boat_in()
	_step_tour(5.5)
	_expect(tour.move_showing and not tour.move_done, "Without steering it stays past 5 s, waiting for the player")
	moved = await _hold_key(KEY_UP, 1)
	_expect(not tour.move_showing, "An arrow key after 5 s dismisses the hint at once")
	sections_done += 1


# --- UI overlap audit -------------------------------------------------------------------------
# No frames pass in these sections (everything is stepped by hand), so nothing the tree runs on its
# own (the beam, oxygen) moves anything meanwhile. Survivors are put on fixed spots, so the random
# layout cannot make a check pass or fail by chance.

## Level 1, the reported overlap: someone is seen just as the progress callout ends, so the gold
## warning is up when the boat arrives and MOVE YOUR BOAT appears. The panel used to sit over the boat,
## partly under the banner. Now it sits under the boat, both whole; it stays there until it goes; the
## banner, the hint's 5 s and the fades keep their times; pause and retry leave nothing behind.
func _check_move_hint_clear_of_banner() -> void:
	sections_started += 1
	var banner := main.get("_banner") as Panel
	var callout := main.get("_callout") as Panel
	_expect((main.get("_hud") as CanvasLayer).layer > (main.get("_tour_layer") as CanvasLayer).layer,
		"The HUD (banner, callout, title card) draws over the tour layer, so the tour has to keep out of its way")
	_launch()
	_place_survivors([Vector2(330, 260), Vector2(520, 470)])
	main.call("_on_first_mouse_move")
	_step_level_one(6.6)
	_expect(not callout.visible and not banner.visible and not tour.move_showing and main.get("_late_arrival") == true,
		"Level 1, 6.6 s after the first mouse move: the callout has gone and the boat is sailing in")
	manager.survivors[0].discover()
	var warning := (main.get("_banner_label") as Label).text
	var expected: float = main.call("reading_seconds", warning)
	var banner_up := 0.0
	var guard := 0
	while not tour.move_showing and guard < 600:
		_step_level_one(STEP)
		banner_up += STEP
		guard += 1
	var panel := tour.move_panel_rect()
	var banner_box := banner.get_global_rect()
	_expect(warning == WARNING_1 and tour.move_showing and banner.visible and banner.modulate.a > 0.99,
		"Someone seen then: the warning is fully up when MOVE YOUR BOAT appears (%.1f s into its %.1f s)" % [banner_up, expected])
	_expect(_panel_under_boat() and not panel.intersects(banner_box),
		"The hint sits under the boat instead, clear of the banner (%.0f px apart)" % (panel.position.y - banner_box.end.y))
	_expect(TourOverlay.SEA.encloses(panel) and panel.position.y >= boat.global_position.y + TourOverlay.MOVE_LIFT - 0.5,
		"It stays inside the chart and clear of the spotlight on the boat")
	_expect(_clear_of_readouts(panel), "and clear of every survivor's AIR readout")
	var apart := true
	var steady := true
	guard = 0
	while banner.visible and guard < 600:
		_step_level_one(STEP)
		banner_up += STEP
		apart = apart and not tour.move_panel_rect().intersects(banner.get_global_rect())
		steady = steady and _panel_under_boat()
		guard += 1
	_expect(apart and steady, "While both are up they never overlap, and the panel never jumps back over the boat")
	_expect(absf(banner_up - expected) < 0.1, "The warning still gets its whole %.1f s (%.1f s)" % [expected, banner_up])
	_expect(tour.move_showing and tour.move_alpha > 0.99 and _panel_under_boat(),
		"After the banner has gone the hint is still fully shown, still under the boat (%.1f s up)" % tour.move_shown_seconds)
	main.call("_toggle_pause")
	main.call("_advance_tour", STEP)
	_expect(not tour.visible, "Paused: the tour is hidden")
	main.call("_toggle_pause")
	_step_level_one(STEP)
	_expect(tour.visible and tour.move_showing and _panel_under_boat(), "Resumed: the hint is back where it was")
	_expect(is_equal_approx(TourOverlay.MIN_MOVE_SECONDS, 5.0) and is_equal_approx(TourOverlay.FADE_IN, 0.45) and is_equal_approx(TourOverlay.FADE_OUT, 0.35)
		and is_equal_approx(main.get("BANNER_FADE_SECONDS"), 0.6),
		"The hint's 5 s minimum, its fades and the banner's fade are unchanged")
	_lose_and_retry()
	_expect(not tour.move_showing and not tour.is_move_panel_below(), "After a retry nothing of it is left")
	_place_survivors([Vector2(330, 260), Vector2(520, 470)])
	_bring_boat_in()
	main.call("_advance_tour", STEP)
	_expect(tour.move_showing and not tour.is_move_panel_below() and not banner.visible,
		"With no banner up the retried level shows the hint over the boat again")
	sections_done += 1


## Level 1: with nothing in the way MOVE YOUR BOAT sits over the boat as before. A banner that comes
## up while it is shown moves it under the boat once; it stays there, and still goes when the player
## steers after its 5 s.
func _check_move_hint_banner_mid_hint() -> void:
	sections_started += 1
	var banner := main.get("_banner") as Panel
	_launch()
	_place_survivors([Vector2(330, 260), Vector2(520, 470)])
	main.call("_on_first_mouse_move")
	var guard := 0
	while not tour.move_showing and guard < 900:
		_step_level_one(STEP)
		guard += 1
	var panel := tour.move_panel_rect()
	_expect(tour.move_showing and not banner.visible and not tour.is_move_panel_below() and panel.end.y <= boat.global_position.y - TourOverlay.MOVE_LIFT + 0.5,
		"Level 1 with no banner up: MOVE YOUR BOAT sits over the boat, as before")
	_step_level_one(1.0)
	manager.survivors[0].discover()
	_step_level_one(STEP)
	_expect(banner.visible and _panel_under_boat() and not tour.move_panel_rect().intersects(banner.get_global_rect()),
		"A banner that comes up while the hint is shown moves it under the boat, clear of the banner")
	var steady := true
	guard = 0
	while banner.visible and guard < 600:
		_step_level_one(STEP)
		steady = steady and _panel_under_boat() and not tour.move_panel_rect().intersects(banner.get_global_rect())
		guard += 1
	_expect(steady and tour.move_showing, "It stays there, clear, until the banner has gone, and the hint is still up")
	Input.action_press("move_left")
	_step_level_one(STEP)
	Input.action_release("move_left")
	_expect(not tour.move_showing and tour.move_shown_seconds >= TourOverlay.MIN_MOVE_SECONDS,
		"Past its 5 s, the first steering key still dismisses it at once")
	sections_done += 1


## Level 1, the rare case with no clear spot: the banner is over the space above the boat and a
## survivor's AIR readout is in the space below it (too low to move past). MOVE YOUR BOAT then still
## never goes under the banner (which would hide its title), even where that would cover fewer pixels:
## it covers part of the readout, as little as it can.
func _check_move_hint_nowhere_clear() -> void:
	sections_started += 1
	var banner := main.get("_banner") as Panel
	_launch()
	_place_survivors([Vector2(795, 450), Vector2(330, 260)])
	manager.survivors[0].discover() # Seen before the mouse moves: the warning waits for the callout.
	main.call("_on_first_mouse_move")
	var guard := 0
	while not tour.move_showing and guard < 900:
		_step_level_one(STEP)
		guard += 1
	var at := boat.global_position
	var left := clampf(at.x - TourOverlay.MOVE_PANEL.x * 0.5, TourOverlay.SEA.position.x + 8, TourOverlay.SEA.end.x - TourOverlay.MOVE_PANEL.x - 8)
	var above := Rect2(Vector2(left, at.y - TourOverlay.MOVE_LIFT - TourOverlay.MOVE_PANEL.y), TourOverlay.MOVE_PANEL)
	var below := Rect2(Vector2(left, at.y + TourOverlay.MOVE_LIFT), TourOverlay.MOVE_PANEL)
	var under_banner := above.intersection(banner.get_global_rect()).get_area()
	var readout := _readout_cover(below)
	var panel := tour.move_panel_rect()
	_expect(banner.visible and tour.move_showing and under_banner > 0.0 and readout > under_banner,
		"Level 1: the banner is over the space above the boat, and more of an AIR readout is in the space below (%.0f against %.0f px²)" % [readout, under_banner])
	_expect(panel == below and not panel.intersects(banner.get_global_rect()),
		"MOVE YOUR BOAT still does not go under the banner (it would hide its title): it sits under the boat")
	sections_done += 1


## Level 1's E prompts keep clear of the survivor's AIR readout and of the banner: over the boat as
## before when that is clear, under the boat when the space above is taken, and pushed further down
## past the readout when the boat is just under the survivor at the top of the chart.
func _check_prompt_placement() -> void:
	sections_started += 1
	var banner := main.get("_banner") as Panel
	_launch()
	_place_survivors([Vector2(300, 330), Vector2(900, 470)])
	_bring_boat_in()
	_step_tour(5.2)
	Input.action_press("move_left")
	_step_tour(STEP)
	Input.action_release("move_left")
	var person := manager.survivors[0]
	person.discover()
	_finish_banner()
	_expect(not tour.move_showing and not banner.visible, "(the movement hint and the first-sighting warning are over)")
	boat.global_position = person.global_position + Vector2(24, 0)
	_step_tour(0.3)
	var prompt := tour.prompt_rect()
	_expect(tour.prompt_text == "Press Shift to pick up the survivor" and prompt.end.y <= boat.global_position.y and not prompt.intersects(person.readout_rect()),
		"Beside a survivor the pickup prompt sits over the boat as before, clear of their AIR readout")
	boat.global_position = person.global_position + Vector2(0, 30)
	_step_tour(STEP)
	prompt = tour.prompt_rect()
	_expect(tour.prompt_text != "" and prompt.position.y > boat.global_position.y and not prompt.intersects(person.readout_rect()) and TourOverlay.SEA.encloses(prompt),
		"Just under the survivor it goes under the boat instead, off their readout and inside the chart")
	person.global_position = Vector2(330, 190)
	boat.global_position = Vector2(352, 192)
	main.call("_show_banner", WARNING_1, true)
	_step_tour(STEP)
	prompt = tour.prompt_rect()
	_expect(tour.prompt_text != "" and not prompt.intersects(banner.get_global_rect()) and not prompt.intersects(person.readout_rect()) and TourOverlay.SEA.encloses(prompt),
		"At the top of the chart with the banner up it goes under the boat, past the readout, clear of the banner")
	boat.global_position = person.global_position
	manager.try_interact()
	boat.global_position = harbor.global_position
	_step_tour(0.3)
	prompt = tour.prompt_rect()
	_expect(tour.prompt_text == "Press Shift to drop off the survivor" and not prompt.intersects(harbor.sign_rect()) and TourOverlay.SEA.encloses(prompt),
		"At the harbor the drop-off prompt sits under the HARBOR sign without touching it")
	sections_done += 1


## Speech bubbles keep clear of what they would cover: the drop-off "Bye!" rises from just above the
## HARBOR sign (also while it blinks BRING THEM HERE), and near the top of the chart, while the banner
## or the callout is up, "Got you!" sits under the boat pointing up instead of hiding behind them.
func _check_bubbles_clear() -> void:
	sections_started += 1
	var banner := main.get("_banner") as Panel
	var callout := main.get("_callout") as Panel
	_launch()
	_place_survivors([Vector2(700, 420), Vector2(420, 205)])
	_bring_boat_in()
	var person := manager.survivors[0]
	boat.global_position = person.global_position
	manager.try_interact()
	boat.global_position = harbor.global_position
	_clear_bubbles()
	manager.try_interact()
	var bubble := _last_bubble()
	var path := Rect2() if bubble == null else FloatingText.life_rect(bubble.text, bubble.position)
	_expect(bubble != null and bubble.text.begins_with("Bye") and not bubble.tail_up and not path.intersects(harbor.sign_rect()),
		"At the drop-off the \"Bye!\" bubble rises clear of the HARBOR sign (%.0f px above it)" % (harbor.sign_rect().position.y - path.end.y))
	_expect(TourOverlay.SEA.encloses(path), "and stays inside the chart")
	harbor.set_calling(true)
	_clear_bubbles()
	main.call("_float_text", "Bye, everyone! You're safe.", HudIcons.GOLD)
	bubble = _last_bubble()
	path = FloatingText.life_rect(bubble.text, bubble.position)
	_expect(not path.intersects(harbor.sign_rect()) and TourOverlay.SEA.encloses(path),
		"While the harbor blinks BRING THEM HERE the longer bubble rises clear of that too")
	harbor.set_calling(false)
	_expect(callout.visible and not banner.visible, "(the progress callout is up)")
	boat.global_position = Vector2(576, 200)
	_clear_bubbles()
	main.call("_float_text", "Got you!", Color("6fe39a"))
	bubble = _last_bubble()
	path = FloatingText.life_rect(bubble.text, bubble.position, true)
	_expect(bubble.tail_up and not path.intersects(callout.get_global_rect()) and path.position.y >= boat.global_position.y + 12.0,
		"Under the progress callout \"Got you!\" sits under the boat pointing up, clear of the callout and the hull")
	while callout.visible:
		main.call("_advance_callout", STEP)
	boat.global_position = Vector2(420, 205)
	_clear_bubbles()
	main.call("_float_text", "Got you!", Color("6fe39a"))
	bubble = _last_bubble()
	_expect(not bubble.tail_up and bubble.position.y < boat.global_position.y, "With nothing over it the bubble rises above the boat as before")
	main.call("_show_banner", WARNING_1, true)
	boat.global_position = manager.survivors[1].global_position
	_clear_bubbles()
	manager.try_interact()
	bubble = _last_bubble()
	path = Rect2() if bubble == null else FloatingText.life_rect(bubble.text, bubble.position, true)
	_expect(bubble != null and bubble.text == "Got you!" and bubble.tail_up and not path.intersects(banner.get_global_rect()) and TourOverlay.SEA.encloses(path) and path.position.y >= boat.global_position.y + 12.0,
		"A pickup near the top while the banner is up: \"Got you!\" under the boat, clear of the banner, inside the chart")
	_expect(is_equal_approx(FloatingText.DURATION, 3.0) and is_equal_approx(FloatingText.MAX_DURATION, 5.0) and is_equal_approx(FloatingText.RISE_SPEED, 9.0),
		"Bubbles stay at least 3 s (up to 5 s for long text) and rise slowly")
	sections_done += 1


## The heart-break's caption sits under the heart and clear of the LIGHTHOUSE label in every level (it
## used to print across it), inside the chart; the animation keeps its times.
func _check_heart_caption_clear() -> void:
	sections_started += 1
	var lighthouse := main.get("lighthouse") as Lighthouse
	_launch()
	_bring_boat_in()
	_lose(manager.survivors[0])
	var caption := heart_break.caption_rect()
	_expect(heart_break.is_playing() and heart_break.caption.begins_with("Survivor") and not caption.intersects(lighthouse.label_rect()),
		"Level 1 lost: the caption \"%s\" is clear of the LIGHTHOUSE label (%.0f px below it)" % [heart_break.caption, caption.position.y - lighthouse.label_rect().end.y])
	heart_break.caption = "Survivor 12 drowned  ·  2 lives left" # (fixture) the longest caption a level can show
	var clear := true
	for index in range(manager.levels.size()):
		manager.load_level(index)
		clear = clear and not heart_break.caption_rect().intersects(lighthouse.label_rect())
	caption = heart_break.caption_rect()
	_expect(clear, "Levels 1-10: even the longest caption never touches the LIGHTHOUSE label")
	_expect(TourOverlay.SEA.encloses(caption) and caption.position.y >= HeartBreak.CENTER.y + HeartBreak.HEART_SIZE.y * 0.5,
		"It sits under the heart, inside the chart")
	_expect(is_equal_approx(HeartBreak.DURATION, 1.6) and is_equal_approx(HeartBreak.RISE, 0.4) and is_equal_approx(HeartBreak.SPLIT, 0.7),
		"The heart-break keeps its 1.6 s and its phases")
	sections_done += 1


## The bottom line starts every attempt empty: the last attempt's news ("Survivor 01 drowned...") no
## longer sits under the retry's countdown or behind the level map; the new round's notices still show.
func _check_notice_cleared_between_attempts() -> void:
	sections_started += 1
	var notice := main.get("_notice") as Label
	_launch()
	_bring_boat_in()
	_lose(manager.survivors[0])
	var news := notice.text
	_expect(news != "", "Level 1 lost: the bottom line says what happened (\"%s\")" % news)
	_step_heart_break()
	var retry := (main.get("_menu") as Control).find_child("ReplayButton", true, false) as Button
	retry.pressed.emit()
	_expect(main.get("_intro_active") == true and notice.text == "", "During the retry's countdown the line is empty, not the last attempt's news")
	_launch()
	_expect(manager.round_active and notice.text != news, "The retried round starts without it")
	manager.notification.emit("Delivered 1 to the harbor.", "success")
	_expect(notice.text == "Delivered 1 to the harbor.", "Notices of the new round show as usual")
	main.call("_leave_level")
	_expect(notice.text == "", "Leaving the level empties it too")
	sections_done += 1


## Level 5: the Oxygen Boost hint keeps off the AIR readouts. It moves lower beside its button, or
## above it, when a survivor in view is where it would go, and takes the place that covers least when
## every one is taken. Survivors not yet seen do not move it. It keeps its 4 s and stays put meanwhile.
func _check_boost_hint_clear() -> void:
	sections_started += 1
	_launch()
	manager.boost_armed = true # (fixture) the boost taken into the level
	main.call("_advance_boost_button", STEP)
	var button := main.get("_boost_button") as BoostButton
	_expect(button.visible and button.get_global_rect() == Rect2(36, 452, 76, 86), "Level 5 with the boost: the button is in its place")
	for k in range(manager.survivors.size()):
		var person := manager.survivors[k]
		person.global_position = Vector2(640 + 110 * (k % 4), 260 + 120 * (k / 4))
		person.discover()
	var critical := manager.survivors[0]
	_cross_into_red(critical)
	_expect(button.hint_visible() and button.hint_rect() == BOOST_HINT_USUAL, "With nobody near it the hint sits in its usual place, beside the button")
	var blocker := manager.survivors[1]
	blocker.global_position = Vector2(300, 440)
	_cross_into_red(critical)
	var spot := button.hint_rect()
	_expect(button.hint_visible() and spot != BOOST_HINT_USUAL and _clear_of_readouts(spot) and not spot.intersects(button.get_global_rect()) and TourOverlay.SEA.encloses(spot),
		"Someone in view where it would go: the hint moves (to %s), off every AIR readout and the button, inside the chart" % spot.position)
	var held := true
	for i in range(roundi(4.4 / STEP)):
		button.advance(STEP)
		held = held and button.hint_rect() == spot
	_expect(held and button.hint_visible(), "It stays where it is for the whole hint (still up after 4.4 s)")
	for i in range(roundi(0.2 / STEP)):
		button.advance(STEP)
	_expect(not button.hint_visible(), "and goes after its 4.5 s")
	blocker.global_position = Vector2(250, 470)
	_cross_into_red(critical)
	spot = button.hint_rect()
	_expect(spot.end.y <= button.global_position.y and _clear_of_readouts(spot) and TourOverlay.SEA.encloses(spot),
		"Both places beside the button taken: the hint sits above the button, still clear")
	manager.survivors[2].global_position = Vector2(300, 360)
	_cross_into_red(critical)
	var covers: Array[float] = []
	for corner: Vector2 in BoostButton.HINT_SPOTS:
		covers.append(_readout_cover(Rect2(button.global_position + corner, BoostButton.HINT_SIZE)))
	var chosen := _readout_cover(button.hint_rect())
	_expect(covers.min() > 0.0 and is_equal_approx(chosen, covers.min()),
		"Every place taken: it takes the one that covers least (%.0f of %s px²)" % [chosen, covers])
	manager.survivors[2].global_position = Vector2(860, 500)
	blocker.global_position = Vector2(300, 440)
	blocker.reset_survivor() # Back in the dark: not seen yet.
	_cross_into_red(critical)
	_expect(button.hint_rect() == BOOST_HINT_USUAL, "Someone not yet seen does not move it: where it goes gives nobody away")
	sections_done += 1


## MOVE YOUR BOAT is drawn under the boat (not only flagged so).
func _panel_under_boat() -> bool:
	return tour.is_move_panel_below() and tour.move_panel_rect().position.y > boat.global_position.y


## Steps the callout, the banner, the boat's late arrival and the tour together, as main's _process does.
func _step_level_one(seconds: float) -> void:
	for i in range(roundi(seconds / STEP)):
		main.call("_advance_callout", STEP)
		main.call("_advance_banner", STEP)
		main.call("_advance_late_arrival", STEP)
		main.call("_advance_tour", STEP)


func _place_survivors(points: Array) -> void:
	for index in range(points.size()):
		manager.survivors[index].global_position = points[index]


func _finish_banner() -> void:
	var guard := 0
	while (main.get("_banner") as Panel).visible and guard < 900:
		main.call("_advance_banner", STEP)
		guard += 1


## Whether rect is clear of the AIR readout of every survivor in view.
func _clear_of_readouts(rect: Rect2) -> bool:
	return is_zero_approx(_readout_cover(rect))


## How much of the AIR readouts of the survivors in view rect covers, in square pixels.
func _readout_cover(rect: Rect2) -> float:
	var area := 0.0
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE and person.visible:
			area += rect.intersection(person.readout_rect()).get_area()
	return area


## Lets a survivor's air cross into the red (the boost hint's cue), from just above it.
func _cross_into_red(person: Survivor) -> void:
	person.oxygen_remaining = person.critical_seconds() + 0.05
	person._process(0.1)


func _clear_bubbles() -> void:
	for node in main.get_node("World").get_children():
		if node is FloatingText:
			main.get_node("World").remove_child(node)
			node.queue_free()


func _last_bubble() -> FloatingText:
	var found: FloatingText = null
	for node in main.get_node("World").get_children():
		if node is FloatingText:
			found = node
	return found


## Holds a real key (as a physical key event) for some physics frames while the tour is stepped
## alongside, then lets go. Returns how far the boat moved meanwhile.
func _hold_key(keycode: Key, frames: int) -> Vector2:
	var start := boat.global_position
	_key(keycode, true)
	for i in range(frames):
		await physics_frame
		main.call("_advance_tour", STEP)
	_key(keycode, false)
	await physics_frame
	return boat.global_position - start


func _key(keycode: Key, pressed: bool) -> void:
	var key := InputEventKey.new()
	key.keycode = keycode
	key.physical_keycode = keycode
	key.pressed = pressed
	Input.parse_input_event(key)
	Input.flush_buffered_events()


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	Input.action_release("move_left")
	_expect(sections_started == sections_done and sections_done >= 20, "Every test section ran to its end (%d of %d)" % [sections_done, sections_started])
	print("HUD SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	if is_instance_valid(main):
		main.queue_free()
	quit(0 if failures.is_empty() else 1)
