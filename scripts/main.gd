extends Node2D
## Assembles presentation; gameplay state belongs to GameManager and scene actors.

const SEA_RECT := Rect2(24, 116, 1104, 452)
const INK := Color("0d1c29")
const PANEL := GameArt.PANEL_FILL
## Fill of the floating notices (banner, callout, title card, upgrade moment), a shade under PANEL.
const OVERLAY := Color8(30, 30, 31, 242)
const TEXT := Color("e4ece8")
const MUTED := Color("91abb7")
const TEAL := Color("7fe0cc")
const GOLD := Color("ffda92")
## Top bar, left to right: the boat's seats, the lives, the level progress bar and the Light Points,
## all drawn as icons. The level dots and number sit top right.
## Header.png's layout at the design's 0.6, inside the header panel (GameArt.HEADER_RECT): the boat
## and its seats on the left, the hearts, the rescue bar in the middle, the Light Points on the right.
const HEART_SIZE := 16.0
const HEART_PITCH := 17.0
const SEATS_POS := Vector2(10, 7)
const HEARTS_POS := Vector2(210, 20)
const PROGRESS_POS := Vector2(457, 11)
const POINTS_POS := Vector2(1038, 9)
const MENU_WIDTH := 660.0
## Level-Complete-page.png: a 1200 x 600 panel at 0.6.
const RESULTS_WIDTH := 720.0
## Level-Complete-page.png's three buttons (248 x 53 at 0.6).
const RESULT_BUTTON := Vector2(149, 32)
const SHOP_WIDTH := 900.0
## Half a line under a NEW shop card: why the new item helps.
const NEW_NOTES := {
	"capacity": "More people per trip: fewer trips home.",
	"boost": "One click in a level: +15 s of air for all.",
	"engine": "A faster boat; rocks hurt the engine less.",
	"light": "Your beam reaches much further at night.",
	"dinghy": "A helper boat fetches people near the harbor.",
}
## Shop cards: three on top (Boat Capacity, Boat Engine, Lighthouse Power), two centred below.
const SHOP_CARD_WIDTH := 266.0
const SHOP_ROWS := [["capacity", "engine", "light"], ["boost", "dinghy"]]
## A second press on the card just bought, this soon after, is the rest of a double click: it must
## not buy the next tier too. Only that card, only this briefly; every other press goes through.
const SHOP_DOUBLE_CLICK_MSEC := 350
var _last_purchase_id: String = ""
var _last_purchase_msec: int = -100000
## Seconds each "new upgrade" moment stays on screen at a level start. The game is paused
## meanwhile, so it keeps to the short end of the reading range below.
const SHOWCASE_SECONDS := 6.0
const PROGRESS_CALLOUT_SECONDS := 6.5
## Temporary messages (the notice line in the bottom bar, the gold banner) stay up long enough
## to read: a base plus time per character, from 5 s for a short line to 7 s for a long one.
const READ_BASE_SECONDS := 4.0
const READ_CHARS_PER_SECOND := 20.0
const READ_MIN_SECONDS := 5.0
const READ_MAX_SECONDS := 7.0
## A newer but less urgent notice may replace a more urgent one after this long. Notices stay up
## longer than this, but which message wins is the same as when they lasted only this long.
const NOTICE_GUARD_SECONDS := 2.5
## Space between a speech bubble moved out of the way and the HARBOR sign under it.
const BUBBLE_SIGN_GAP := 4.0
## Where a speech bubble starts below the boat when the space above is under a HUD panel: low enough
## that, risen and with its tail, it still ends just under the hull.
const BUBBLE_BELOW_BOAT := 74.0
const NUMBER_WORDS := ["ZERO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN", "ELEVEN", "TWELVE", "THIRTEEN", "FOURTEEN", "FIFTEEN"]
const TUTORIAL_BODY_HEIGHT := 120.0
const TUTORIAL_BUTTON_WIDTH := 170.0
const ARROW_SVG := '<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 16 16"><path d="M2 8h11M9 3.5 13.5 8 9 12.5" fill="none" stroke="white" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>'
## Level-start intro: a three-second countdown while the main boat sails in from above the chart.
const INTRO_DURATION := 3.0
const GO_DURATION := 0.7
const COUNTDOWN_CENTER := Vector2(576, 226)
const ARRIVAL_START_Y := SEA_RECT.position.y - 76.0
## Pointer distance (px) that counts as the player's first deliberate mouse movement.
const FIRST_MOUSE_MOVE_DISTANCE := 24.0
## Night: the ocean art is shaded with NIGHT_SEA by up to NIGHT_TINT of the level's darkness.
const NIGHT_SEA := Color("03090e")
const NIGHT_TINT := 0.8
## The colour the illustrated rocks, island and harbor are shaded towards at full night.
const NIGHT_OBJECTS := Color(0.42, 0.47, 0.58)
const DAWN_SEA := Color("1f4c60")
## Level title card (Levels 6-10): shown under the countdown, then held and faded after GO.
const TITLE_HOLD_SECONDS := 1.6
const TITLE_FADE_SECONDS := 0.8
## The finale after Level 10: night lifts, the beam sweeps once round, then the summary.
const FINALE_SECONDS := 5.0
## Clicking within this distance of a lit survivor sends the Rescue Dinghy.
const DINGHY_CLICK_RADIUS := 26.0

@onready var manager: RescueGameManager = $GameManager
@onready var boat: RescueBoat = $World/PlayerBoat
@onready var lighthouse: Lighthouse = $World/Lighthouse
@onready var harbor: Harbor = $World/Harbor

var _hud: CanvasLayer
var _seats: SeatDisplay
var _progress: RescueProgress
var _points_badge: PointsBadge
var _context: Label
var _notice: Label
var _round_label: Label
## The header's "ONE LAST LIGHT" title; while the engine is damaged (Levels 8-10) the header shows
## _engine_label ("ENGINE 75%") in its place, so the indicator never covers the chart.
var _title_label: Label
var _engine_label: Label
var _menu: Control
var _menu_box: VBoxContainer
var _hearts: Array[LifeHeart] = []
var _hearts_row: Control
var _cue: MouseCue
var _bank_label: Label
var _shop_feedback: Label
var _shop_widgets: Dictionary = {}
var _continue_button: Button
var _notice_time: float = 0.0
var _notice_guard: float = 0.0
var _notice_priority: int = 0
var _paused: bool = false
var _tutorial_open: bool = false
var _tutorial_step: int = 0
## The one-page briefing is shown the first time Level 1 is chosen on the level map.
var _briefing_seen: bool = false
var _arrow_textures: Dictionary = {}
var _countdown: Control
var _countdown_number: Label
var _countdown_caption: Label
var _intro_active: bool = false
var _intro_elapsed: float = 0.0
var _go_remaining: float = 0.0
## Late boat arrival (levels with boat_waits_for_mouse): waiting for the first mouse move,
## then a delay, then the same sail-in as the countdown, while the round is already running.
var _awaiting_mouse: bool = false
var _mouse_anchor := Vector2.ZERO
var _boat_delay: float = -1.0
var _late_arrival: bool = false
## A life was lost: the big heart-break plays. While it plays mid-level the game is frozen.
var _heart_break: HeartBreak
var _heart_freeze: bool = false
var _results_pending: bool = false
## The boat sank with lives left: the level restarts once the heart-break is over.
var _restart_pending: bool = false
## This attempt is the automatic restart after a sinking (the first-whirlpool tip is not repeated).
var _restarted_after_accident: bool = false
## The first-whirlpool tip (Level 3): its panel and the seconds it has left.
var _whirlpool_tip: PanelContainer
var _whirlpool_tip_time: float = 0.0
## The tip found no free spot yet and waits (see _whirlpool_tip_spot); tried again every half second.
var _whirlpool_tip_deferred: bool = false
var _whirlpool_tip_retry: float = 0.0
## How often the tip had to wait this session (tests expect none).
var whirlpool_tip_deferrals: int = 0
## Level 1 guided tour and the first-sighting warning.
var _tour_layer: CanvasLayer
var _tour: TourOverlay
var _banner: Panel
var _banner_label: Label
var _banner_time: float = 0.0
var _sighting_shown: bool = false
## How long the gold banner fades out at the end of its time (it stays reading_seconds in all).
const BANNER_FADE_SECONDS := 0.6
## Level 3's first-whirlpool tip.
const WHIRLPOOL_TIP_TITLE := "WATCH OUT! WHIRLPOOLS PULL YOUR BOAT IN!"
const WHIRLPOOL_TIP_NOTE := "Cross its dashed ring: back to the pier, and anyone aboard drowns."
var _banner_queue: Array[String] = []
var _last_full_bubble: int = -100000
## Level 1: the progress bar is explained while the boat is on its way.
var _callout: Panel
var _callout_time: float = 0.0
## Oxygen Boost button (only while the boost is armed for the level).
var _boost_button: BoostButton
## "New upgrade" moments shown when the boat is ready at a level start.
var _camera: Camera2D
var _showcase_queue: Array[String] = []
var _showcase_item: String = ""
var _showcase_time: float = 0.0
var _showcase_active: bool = false
## Mechanics already explained in this game session (see _new_mechanics).
var _taught: Dictionary = {}
## The whirlpool tip waits until the level-start moments are over.
var _whirlpool_tip_pending: bool = false
var _showcase_panel: Panel
var _showcase_title: Label
var _showcase_text: Label
## Levels 6-10: flares, the title card, the finale, the dinghy hover and where the shop returns to.
var _flares: DistressFlares
var _title_card: Panel
var _title_heading: Label
var _title_text: Label
var _title_time: float = -1.0
var _drawn_darkness: float = 0.0
var _dawn: float = 0.0
var _finale_time: float = -1.0
var _finale_from: float = 0.0
var _finale_angle: float = 0.0
var _finale_panel: Control
var _shop_from_map: bool = false
var _in_shop: bool = false
## The shop's guided first visit (see _start_shop_tour). TRY: tooltips gone, the shop works normally.
enum ShopTour { OFF, POINTS, SEAT, TRY, NEWS }
const SHOP_TOUR_ITEM := "capacity"
const SHOP_TOUR_PITCH := "Upgrade Boat Capacity to rescue two people at once!"
const SHOP_TOUR_TIERS := "Upgrades have levels. Each level costs more than the last, up to MAX LEVEL."
const SHOP_TOUR_SHORT := "The first level costs %d LP. Win more stars to earn the rest."
var _shop_tour: int = ShopTour.OFF
var _shop_spot: ShopSpotlight
var _shop_back: Button


func _ready() -> void:
	# The art is drawn smaller than its source pixels: mipmaps keep it smooth (World inherits this).
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_build_hud()
	_build_countdown()
	_build_cue()
	_build_tour_and_feedback()
	for layer: CanvasLayer in [_hud, _tour_layer]:
		for child in layer.get_children():
			if child is CanvasItem:
				(child as CanvasItem).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	manager.notification.connect(_on_notification)
	manager.survivor_lost.connect(_on_survivor_lost)
	manager.survivor_spotted.connect(_on_survivor_spotted)
	manager.survivor_critical.connect(_on_survivor_critical)
	manager.air_warning.connect(_on_air_warning)
	manager.survivor_boarded.connect(_on_survivor_boarded)
	manager.survivors_delivered.connect(_on_survivors_delivered)
	manager.boat_full_refused.connect(_on_boat_full_refused)
	manager.boost_applied.connect(_on_boost_applied)
	manager.state_changed.connect(_on_state_changed)
	manager.level_loaded.connect(_on_level_loaded)
	manager.round_started.connect(_on_round_started)
	manager.round_ended.connect(_show_results)
	manager.last_signal_raised.connect(_on_last_signal_raised)
	manager.dinghy_delivered.connect(_on_dinghy_delivered)
	manager.boat_sinking.connect(_on_boat_sinking)
	manager.boat_sank.connect(_on_boat_sank)
	manager.engine_damaged.connect(_on_engine_damaged)
	var sail_in := PackedVector2Array()
	for step in range(25):
		sail_in.append(_arrival_position(step / 24.0))
	manager.arrival_path = sail_in # Random rocks keep clear of the boat's sail-in.
	manager.configure(boat, lighthouse, harbor, $World/Survivors)
	_flares = DistressFlares.new()
	_flares.manager = manager
	$World.add_child(_flares)
	$World.move_child(_flares, $World/Survivors.get_index())
	boat.visible = not _boat_waits() # Level 1 opens with the lighthouse only.
	_show_level_map()
	queue_redraw()


func _process(delta: float) -> void:
	_advance_intro(delta)
	_advance_late_arrival(delta)
	_advance_heart_break(delta)
	_advance_tour(delta)
	_advance_banner(delta)
	_advance_showcase(delta)
	_advance_callout(delta)
	_advance_boost_button(delta)
	_advance_title_card(delta)
	_advance_finale(delta)
	_advance_whirlpool_tip(delta)
	_redraw_sea_if_needed()
	_refresh_hud()
	harbor.set_boat_present(harbor.contains_point(boat.global_position))
	# Every seat taken: the harbor blinks until the boat is back there.
	harbor.set_calling(manager.round_active and boat.is_full() and not harbor.contains_point(boat.global_position))
	if not _paused and manager.round_active:
		_notice_guard = maxf(_notice_guard - delta, 0.0)
		_notice_time = maxf(_notice_time - delta, 0.0)
		if _notice_time == 0.0:
			_notice.text = ""
			_notice.self_modulate = MUTED


func _input(event: InputEvent) -> void:
	if _awaiting_mouse and event is InputEventMouseMotion and manager.round_active and not _paused:
		# Measured from where the pointer was when the wait began, so a tiny jiggle does not count.
		if (event as InputEventMouseMotion).position.distance_to(_mouse_anchor) >= FIRST_MOUSE_MOVE_DISTANCE:
			_on_first_mouse_move()


func _unhandled_input(event: InputEvent) -> void:
	# F11 switches between fullscreen and a window. The picture always scales to fit (canvas_items).
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F11:
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()
		return
	if _shop_tour_blocking() and event.is_action_pressed("ui_cancel"):
		_skip_shop_tour() # Esc skips the shop tour, like its SKIP button.
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause_game") and manager.round_active and not _heart_freeze and not _showcase_active:
		_toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") and manager.round_active and not _paused:
		manager.try_interact()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if _try_send_dinghy(get_canvas_transform().affine_inverse() * (event as InputEventMouseButton).position):
			get_viewport().set_input_as_handled()


func _draw() -> void:
	# Background.png's dark frame and Workspace.png's ocean, placed exactly as in the design (0.6).
	draw_rect(Rect2(0, 0, 1152, 648), GameArt.BACKGROUND_COLOR)
	var workspace := GameArt.WORKSPACE
	draw_texture_rect(workspace, Rect2(GameArt.canvas_to_screen(GameArt.WORKSPACE_POS), workspace.get_size() * GameArt.CANVAS_SCALE), false)
	# Night darkens the water (the beam then stands out more); the finale's dawn brightens it again.
	var night := _drawn_darkness * NIGHT_TINT * (1.0 - _dawn)
	if night > 0.0:
		draw_rect(Rect2(0, 0, 1152, 648), Color(NIGHT_SEA, night))
	if _dawn > 0.0:
		draw_rect(Rect2(0, 0, 1152, 648), Color(DAWN_SEA, 0.25 * _dawn))
		# First light on the eastern horizon behind the harbor.
		for band in range(6):
			var width := 60.0 + band * 55.0
			draw_rect(Rect2(SEA_RECT.end.x - width, SEA_RECT.position.y, width, SEA_RECT.size.y), Color(1.0, 0.78, 0.5, 0.035 * _dawn))
	# The water outside the search area cannot be reached: it is dimmed, with a faint line at the edge,
	# so the boundary reads as the chart's edge rather than an invisible wall.
	var outside := Color(GameArt.BACKGROUND_COLOR, 0.38)
	draw_rect(Rect2(0, 0, 1152, SEA_RECT.position.y), outside)
	draw_rect(Rect2(0, SEA_RECT.end.y, 1152, 648 - SEA_RECT.end.y), outside)
	draw_rect(Rect2(0, SEA_RECT.position.y, SEA_RECT.position.x, SEA_RECT.size.y), outside)
	draw_rect(Rect2(SEA_RECT.end.x, SEA_RECT.position.y, 1152 - SEA_RECT.end.x, SEA_RECT.size.y), outside)
	draw_rect(SEA_RECT, Color(1, 1, 1, 0.10), false, 1.0)


func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.name = "HUD"
	_hud.layer = 20
	add_child(_hud)
	# Header.png: one translucent bar across the top of the ocean.
	var top := _panel_at(GameArt.HEADER_RECT, PANEL)
	top.name = "TopBar"
	top.add_theme_stylebox_override("panel", GameArt.header_style())
	_hud.add_child(top)
	var title := _label("ONE LAST LIGHT", 12, MUTED)
	title.position = Vector2(292, 19)
	top.add_child(title)
	_title_label = title
	_engine_label = _label("ENGINE 75%", 13, Color("ff9a5c"))
	_engine_label.name = "EngineStatus"
	_engine_label.position = Vector2(292, 18)
	_engine_label.visible = false
	top.add_child(_engine_label)
	_round_label = _label("LEVEL 1", 14, TEXT)
	_round_label.name = "LevelLabel"
	_round_label.position = Vector2(780, 17)
	_round_label.size = Vector2(120, 20)
	_round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_round_label)
	_seats = SeatDisplay.new()
	_seats.name = "Seats"
	_seats.position = SEATS_POS
	top.add_child(_seats)
	_hearts_row = Control.new()
	_hearts_row.name = "LifeHearts"
	_hearts_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hearts_row.position = HEARTS_POS
	_hearts_row.draw.connect(_draw_heart_slots)
	top.add_child(_hearts_row)
	_progress = RescueProgress.new()
	_progress.name = "Progress"
	_progress.position = PROGRESS_POS
	top.add_child(_progress)
	_points_badge = PointsBadge.new()
	_points_badge.name = "Points"
	_points_badge.position = POINTS_POS
	top.add_child(_points_badge)
	# The controls hint and the notice line, in a bar styled like the header.
	var bottom := _panel_at(Rect2(GameArt.HEADER_RECT.position.x, 582, GameArt.HEADER_RECT.size.x, 55), PANEL)
	bottom.name = "BottomBar"
	bottom.add_theme_stylebox_override("panel", GameArt.header_style())
	_hud.add_child(bottom)
	_context = _label("", 15, TEXT)
	_context.position = Vector2(16, 5)
	_context.size.x = 1080
	bottom.add_child(_context)
	_notice = _label("", 12, Color.WHITE)
	_notice.position = Vector2(16, 30)
	_notice.size.x = 1080
	bottom.add_child(_notice)


## One heart per life of the current level (allowed_losses + 1). Rebuilt whenever a level is
## loaded; each drowned survivor then hides the rightmost heart still showing.
func _rebuild_hearts() -> void:
	for heart in _hearts:
		if is_instance_valid(heart):
			_hearts_row.remove_child(heart) # Out of the tree now, so counts never see a stale heart.
			heart.queue_free()
	_hearts.clear()
	var count: int = manager.level.lives() if manager.level != null else 1
	for index in range(count):
		var heart := LifeHeart.new()
		heart.name = "Life%d" % (index + 1)
		heart.size = Vector2(HEART_SIZE, HEART_SIZE)
		heart.position = Vector2(index * HEART_PITCH, 0)
		_hearts_row.add_child(heart)
		_hearts.append(heart)
	_hearts_row.queue_redraw()


## Empty-Heart.png in every heart's slot: a lost life leaves its empty heart behind.
func _draw_heart_slots() -> void:
	for heart in _hearts:
		if is_instance_valid(heart):
			GameArt.draw_fitted(_hearts_row, GameArt.HEART_EMPTY, Rect2(heart.position, heart.size).grow(-1.0))


## Hearts still showing: the level's lives less drowned survivors and boats lost to whirlpools.
func lives_left() -> int:
	return mini(manager.lives_left(), _hearts.size())


func _level_title() -> String:
	return manager.level.title.to_upper() if manager.level != null else ""


func _on_level_loaded(_level: LevelDefinition) -> void:
	harbor.set_level_number(manager.level_number)
	_rebuild_hearts()
	_refresh_hud()
	queue_redraw()


func _on_state_changed() -> void:
	_refresh_hud()
	_refresh_shop_ui()


func _refresh_hud() -> void:
	if _seats == null or manager.level == null:
		return
	_seats.set_state(boat.capacity, boat.passengers.size())
	# A last signal that has not gone up yet is not on the bar: it appears with the flare.
	_progress.set_state(manager.revealed_total(), manager.delivered_count, manager.aboard_count(), manager.lost_count, manager.revealed_required())
	_points_badge.set_points(manager.points)
	for index in range(_hearts.size()):
		_hearts[index].visible = index < lives_left()
	_context.text = manager.context_hint()
	var hover := _dinghy_hint()
	if hover != "":
		_context.text = hover
	_round_label.text = "LEVEL %d" % manager.level_number
	# Levels with engine damage: the header shows the engine's health all the time, in place of the
	# title: green while sound, orange, then red as it takes hits; it pulses once it is damaged.
	var gauge := manager.level != null and manager.level.engine_damage and (manager.round_active or manager.sinking or _intro_active)
	_engine_label.visible = gauge
	_title_label.visible = not gauge
	if gauge:
		var percent := manager.engine_percent()
		_engine_label.text = "ENGINE %d%%" % percent
		_engine_label.add_theme_color_override("font_color", Color("6fe39a") if percent >= 100 else (Color("ffb35c") if percent > 50 else Color("ff5a4a")))
		# A slow, soft pulse (no movement) once damaged, so it reads as a warning without flashing.
		_engine_label.modulate.a = 1.0 if percent >= 100 else 0.7 + 0.3 * absf(sin(Time.get_ticks_msec() / 450.0))
	if _boost_button != null:
		_sync_boost_button()


func _on_notification(message: String, tone: String) -> void:
	var priority := 0 if tone == "info" else 1
	if tone == "danger":
		priority = 2
	if priority < _notice_priority and _notice_guard > 0.0:
		return
	_notice_priority = priority
	_notice.text = message
	_notice_time = reading_seconds(message)
	_notice_guard = NOTICE_GUARD_SECONDS
	match tone:
		"success": _notice.self_modulate = TEAL
		"warning": _notice.self_modulate = GOLD
		"danger": _notice.self_modulate = Color("fa958a")
		_: _notice.self_modulate = MUTED


## How long a temporary message stays on screen: longer text, more time (READ_* above).
static func reading_seconds(text: String) -> float:
	return clampf(READ_BASE_SECONDS + text.length() / READ_CHARS_PER_SECOND, READ_MIN_SECONDS, READ_MAX_SECONDS)


func _on_round_started() -> void:
	if manager.level.show_mouse_cue and not _is_replay():
		_cue.play(manager.level.boat_waits_for_mouse)
	_notice_time = 0.0
	_notice_guard = 0.0
	_notice_priority = 0
	_paused = false
	_tutorial_open = false
	get_tree().paused = false
	_clear_menu()


## Pre-launch briefing: one short page, then Launch Rescue. It is still built as a list of pages
## (title, icon, lines), so more pages can be added later without touching the screen code.
func _tutorial_content() -> Array:
	return [
		{
			"title": "Your Mission",
			"icon": 0,
			"lines": [
				"People are drowning. Rescue them with your boat.",
				"Steer with WASD or the arrow keys. Aim the lighthouse with your mouse.",
				"Press Shift to pick people up, and Shift at the harbor to drop them off.",
			],
		},
	]


## The tutorial is pure UI. Until Launch Rescue, the manager keeps the clock, oxygen,
## both boats and the lighthouse stopped, and every gameplay input checks round_active.
func _show_tutorial() -> void:
	_tutorial_open = true
	_tutorial_step = 0
	_render_tutorial_step()


func _render_tutorial_step() -> void:
	var step: Dictionary = _tutorial_content()[_tutorial_step]
	var page_count := _tutorial_content().size()
	_open_menu()
	# A single-page briefing needs no step counter or progress bar.
	if page_count > 1:
		var counter := _add_menu_label("Step %d of %d" % [_tutorial_step + 1, page_count], 14, TEAL)
		counter.name = "TutorialStepLabel"
	var icon := TutorialIcon.new(step["icon"])
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_box.add_child(icon)
	var title := _add_menu_label(step["title"], 32, TEXT)
	title.name = "TutorialTitle"
	if page_count > 1:
		_menu_box.add_child(_tutorial_progress(_tutorial_step))
	_menu_box.add_child(_tutorial_body(step["lines"]))
	_menu_box.add_child(HSeparator.new())
	_menu_box.add_child(_tutorial_navigation(_tutorial_step))


func _tutorial_progress(current: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "TutorialProgress"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for index in range(_tutorial_content().size()):
		var state := "upcoming"
		var color := Color("2d4655")
		if index < current:
			state = "done"
			color = TEAL.darkened(0.3)
		elif index == current:
			state = "current"
			color = GOLD
		var segment := Panel.new()
		segment.name = "Segment%d" % (index + 1)
		segment.custom_minimum_size = Vector2(56, 6)
		segment.mouse_filter = Control.MOUSE_FILTER_IGNORE
		segment.set_meta("state", state)
		segment.add_theme_stylebox_override("panel", _style(color, color, 3))
		row.add_child(segment)
	return row


## A fixed-height block keeps the navigation buttons in the same place on every step.
func _tutorial_body(lines: Array) -> VBoxContainer:
	var body := VBoxContainer.new()
	body.name = "TutorialBody"
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.custom_minimum_size.y = TUTORIAL_BODY_HEIGHT
	body.add_theme_constant_override("separation", 12)
	for line in lines:
		var label := _label(line, 17, TEXT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(label)
	return body


## Back sits left (absent on step 1); Next or Launch Rescue always sits right.
func _tutorial_navigation(step: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "TutorialNav"
	row.custom_minimum_size.y = 50 # Launch Rescue is taller; this stops the modal shifting on step 4.
	row.add_theme_constant_override("separation", 12)
	if step > 0:
		var back := _button("Back", _tutorial_back)
		back.name = "TutorialBack"
		back.custom_minimum_size.x = TUTORIAL_BUTTON_WIDTH
		_add_button_arrow(back, false)
		row.add_child(back)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	var is_last := step == _tutorial_content().size() - 1
	var forward := _button("Launch Rescue" if is_last else "Next", _launch_first_round if is_last else _tutorial_next)
	forward.name = "TutorialLaunch" if is_last else "TutorialNext"
	forward.custom_minimum_size.x = TUTORIAL_BUTTON_WIDTH
	if is_last:
		_emphasize_button(forward)
	else:
		_add_button_arrow(forward, true)
	row.add_child(forward)
	forward.grab_focus.call_deferred()
	return row


func _tutorial_next() -> void:
	_go_to_tutorial_step(_tutorial_step + 1)


func _tutorial_back() -> void:
	_go_to_tutorial_step(_tutorial_step - 1)


func _go_to_tutorial_step(step: int) -> void:
	if not _tutorial_open:
		return
	_tutorial_step = clampi(step, 0, _tutorial_content().size() - 1)
	_render_tutorial_step()


func _launch_first_round() -> void:
	# Only the open tutorial may launch, so a repeated press cannot start a second round.
	if not _tutorial_open or manager.round_active:
		return
	_tutorial_open = false
	_briefing_seen = true
	_begin_level_intro()


## --- Level map (main menu) --------------------------------------------------------------------
## Every level as a card: its best rating, PLAY / REPLAY, or locked until the level before it has at
## least one star. The furthest open level is marked NEXT. Opening the map leaves any running level.
func _show_level_map() -> void:
	_leave_level()
	manager.return_to_map()
	_open_menu(SHOP_WIDTH)
	var map_margin := 40 if manager.levels.size() <= 10 else 18
	(_menu_box.get_parent() as MarginContainer).add_theme_constant_override("margin_top", map_margin)
	(_menu_box.get_parent() as MarginContainer).add_theme_constant_override("margin_bottom", map_margin)
	_menu_box.add_theme_constant_override("separation", 8)
	var heading := _add_menu_label("ONE LAST LIGHT", 28, GameArt.LIGHT)
	heading.name = "MapHeading"
	var total := manager.economy.total_stars()
	var header := HBoxContainer.new()
	header.name = "MapHeader"
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 18)
	_menu_box.add_child(header)
	var summary := _label("Choose a level   ·   Stars: %d / %d   ·   Light Points: %d" % [total, manager.levels.size() * 3, manager.points], 15, TEXT)
	summary.name = "MapSummary"
	summary.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(summary)
	# The shop is reachable from the map once it has opened (after the first win of Level 3).
	var shop := _button("SHOP" if manager.shop_unlocked() else "SHOP  ·  OPENS AFTER LEVEL 3", _show_shop.bind(true))
	shop.name = "MapShopButton"
	shop.custom_minimum_size = Vector2(140 if manager.shop_unlocked() else 250, 32)
	shop.add_theme_font_size_override("font_size", 13)
	shop.disabled = not manager.can_shop()
	_make_shop_button(shop)
	header.add_child(shop)
	var grid := GridContainer.new()
	grid.name = "LevelGrid"
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 11)
	grid.add_theme_constant_override("v_separation", 11 if manager.levels.size() <= 10 else 7)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_box.add_child(grid)
	var next := manager.highest_unlocked()
	var focus: Button = null
	for level in manager.levels:
		var card := _level_card(level, next)
		grid.add_child(card)
		if level.level_number == next:
			focus = card.find_child("PlayButton_%d" % level.level_number, true, false) as Button
	_add_menu_label("A level opens when you win the one before it. Replaying pays only for stars you did not have yet.", 12, MUTED)
	if focus != null:
		focus.grab_focus()


func _level_card(level: LevelDefinition, next: int) -> PanelContainer:
	var number := level.level_number
	var open := manager.is_unlocked(number)
	var best: int = manager.economy.best_stars.get(number, 0)
	var card := PanelContainer.new()
	card.name = "LevelCard_%d" % number
	# Levels-page.png: a 251 x 271 card at 0.6, stars in the middle, a pill button at the bottom.
	# Three rows (more than ten levels) use a shorter card so the map still fits on screen.
	var compact := manager.levels.size() > 10
	card.custom_minimum_size = Vector2(146, 124) if compact else Vector2(151, 163)
	var state := "locked" if not open else ("next" if number == next and best == 0 else ("done" if best > 0 else "open"))
	card.set_meta("state", state)
	var style := GameArt.card_style()
	if state == "next":
		style.border_color = GameArt.STAR_YELLOW
		style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", style)
	card.modulate = Color.WHITE if open else Color(0.62, 0.62, 0.62, 0.85)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2 if compact else 4)
	margin.add_child(box)
	var tag_text := "NEXT" if state == "next" else ("FINALE" if level.finale else "LEVEL %d" % number)
	var tag := _label(tag_text, 11, GameArt.STAR_YELLOW if state == "next" or level.finale else MUTED)
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(tag)
	var number_label := _label(str(number), 20 if compact else 24, GameArt.LIGHT if open else MUTED)
	number_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(number_label)
	var title := _label(level.title, 12, GameArt.LIGHT if open else MUTED)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var row := StarRow.new()
	row.name = "Stars"
	row.stars = best
	row.previous_best = best
	row.star_size = 10.0
	row.spacing = 24.0
	row.custom_minimum_size = Vector2(100, 16 if compact else 20)
	box.add_child(row)
	var info := _label("", 10, MUTED)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var shown := level.survivor_count() - level.last_signal_count() # The last signal stays a surprise.
	info.text = "%d survivors · %d %s" % [shown, level.lives(), "life" if level.lives() == 1 else "lives"] if open else "Win Level %d first" % (number - 1)
	box.add_child(info)
	var button := _button("PLAY" if open and best == 0 else ("REPLAY" if open else "LOCKED"), _select_level.bind(number))
	button.name = "PlayButton_%d" % number
	button.custom_minimum_size = Vector2(115, 25)
	button.add_theme_font_size_override("font_size", 12)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.size_flags_vertical = Control.SIZE_SHRINK_END | Control.SIZE_EXPAND
	button.disabled = not open
	if state == "next":
		_emphasize_button(button)
		button.custom_minimum_size.y = 27
		button.add_theme_font_size_override("font_size", 13)
	box.add_child(button)
	return card


func _select_level(number: int) -> void:
	if _intro_active or not manager.select_level(number):
		return
	if number == 1 and not _briefing_seen:
		_show_tutorial()
	else:
		_begin_level_intro()


## Stops whatever is running (countdown, level, pause, boat wait, effects) without a result.
func _leave_level() -> void:
	_intro_active = false
	_go_remaining = 0.0
	_countdown.visible = false
	_cue.stop()
	_reset_late_arrival()
	_reset_feedback()
	if manager.round_active:
		manager.abort_round()
	_tutorial_open = false
	_paused = false
	get_tree().paused = false
	_stop_finale()


## --- Level results and campaign screens -------------------------------------------------------
## The manager decides what happened; these screens only show it and forward the player's choice.
func _show_results() -> void:
	_cue.stop()
	_reset_late_arrival()
	_tour.clear()
	# The round is over: a gameplay banner still counting down is not left behind the results.
	_banner_time = 0.0
	_banner.visible = false
	_banner_queue.clear()
	if _heart_break.is_playing():
		_results_pending = true # The failure screen follows the heart-break.
		return
	match manager.result:
		RescueGameManager.Result.VICTORY:
			if manager.campaign_complete and manager.level.finale:
				_start_finale()
			elif manager.campaign_complete:
				_show_campaign_complete()
			else:
				_show_level_complete()
		_:
			_show_failure()


func _stars_text(count: int) -> String:
	return "%d star%s" % [count, "" if count == 1 else "s"]


func _show_level_complete() -> void:
	var level := manager.level
	_open_menu(RESULTS_WIDTH)
	var heading := _add_menu_label("LEVEL %d COMPLETE" % level.level_number, 14, GameArt.LIGHT)
	heading.name = "ResultHeading"
	# Level-Complete-page.png: three big stars (Big-Star / Big-Empty-Star) across the middle.
	var row := StarRow.new()
	row.name = "StarRow"
	row.stars = manager.level_stars
	row.previous_best = manager.level_stars if manager.level_points == 0 else _previous_best_stars()
	row.star_size = 43.0
	row.spacing = 89.0
	row.custom_minimum_size = Vector2(270, 90)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_menu_box.add_child(row)
	# The points earned and the new balance read as one pair under the stars.
	var points := VBoxContainer.new()
	points.name = "PointsSummary"
	points.add_theme_constant_override("separation", 4)
	_menu_box.add_child(points)
	var earned := _label("+%d Light Points" % manager.level_points if manager.level_points > 0 else "No new stars this time, so no new points", 24 if manager.level_points > 0 else 16, GOLD)
	earned.name = "PointsEarned"
	earned.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	points.add_child(earned)
	_bank_label = _label("", 17, GOLD)
	_bank_label.name = "BankLabel"
	_bank_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	points.add_child(_bank_label)
	if manager.shop_just_opened or not manager.unlocked_items.is_empty():
		_menu_box.add_child(_unlock_panel())
	_add_next_teaser()
	_menu_box.add_child(HSeparator.new())
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 11)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	_menu_box.add_child(buttons)
	# Levels 1-3 teach the basics: the shop is shown, but opens with the first win of Level 3.
	var shop := _button("SHOP" if manager.shop_unlocked() else "SHOP  ·  OPENS AFTER LEVEL 3", _show_shop)
	shop.name = "ShopButton"
	shop.disabled = not manager.can_shop()
	if manager.shop_just_opened:
		_emphasize_button(shop)
	buttons.add_child(shop)
	var map := _button("LEVELS", _show_level_map)
	map.name = "LevelsButton"
	buttons.add_child(map)
	_continue_button = _button("CONTINUE TO LEVEL %d" % (level.level_number + 1), _continue_campaign)
	_continue_button.name = "ContinueButton"
	buttons.add_child(_continue_button)
	for button: Button in [shop, map, _continue_button]:
		button.custom_minimum_size = RESULT_BUTTON # Wider only if the label needs it.
		button.add_theme_font_size_override("font_size", 13)
	_make_shop_button(shop)
	_refresh_shop_ui()
	if manager.shop_just_opened:
		shop.grab_focus()
	else:
		_continue_button.grab_focus()


## The rating held before this attempt.
func _previous_best_stars() -> int:
	return manager.level_previous_best


## "SHOP UNLOCKED!" after the first win of Level 3, "NEW IN THE SHOP" after every later first win
## that makes an item buyable. Shown once, on the results screen of that win. The SHOP UNLOCKED!
## version is three short lines on purpose: the shop's guided first visit explains the rest.
func _unlock_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "UnlockPanel"
	var style := _style(GameArt.CARD_FILL, GOLD, GameArt.CARD_RADIUS)
	style.set_border_width_all(2)
	panel.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	panel.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	margin.add_child(row)
	var first_item := ShopCatalog.upgrade(manager.unlocked_items[0]) if not manager.unlocked_items.is_empty() else {}
	var icon := ShopIcon.new(int(first_item.get("kind", ShopCatalog.Kind.CAPACITY)))
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override("separation", 2)
	row.add_child(texts)
	if manager.shop_just_opened:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		var title := _label("SHOP UNLOCKED!", 24, GOLD)
		title.name = "UnlockTitle"
		texts.add_child(title)
		var pitch := _label("Upgrade your boat with Light Points!", 16, TEXT)
		pitch.name = "UnlockText"
		texts.add_child(pitch)
		if not first_item.is_empty():
			var offer := _label("%s available — %d LP" % [first_item["title"], ShopCatalog.tier_price(first_item["id"], 1)], 14, TEAL)
			offer.name = "UnlockOffer"
			texts.add_child(offer)
	else:
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := _label("NEW IN THE SHOP", 22, GOLD)
		title.name = "UnlockTitle"
		texts.add_child(title)
		var lines: Array[String] = []
		for id in manager.unlocked_items:
			var entry := ShopCatalog.upgrade(id)
			var price := manager.economy.next_price(id)
			var afford := "You can buy it now." if manager.shop_status(id) == "" else "%d more points needed." % maxi(price - manager.points, 0)
			lines.append("%s (%d): %s %s" % [entry["title"], price, entry["detail"], afford])
		var text := _label("\n".join(lines), 13, TEXT)
		text.name = "UnlockText"
		text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text.custom_minimum_size.x = 480
		texts.add_child(text)
	_animate_unlock_panel(panel, style)
	return panel


## Fades in just after the results, its gold border warming up, then glows twice. Only colours
## animate: the results screen's layout never moves, so nothing can overlap.
func _animate_unlock_panel(panel: PanelContainer, style: StyleBoxFlat) -> void:
	var border := style.border_color
	style.border_color = Color(border, 0.0)
	panel.modulate = Color(1, 1, 1, 0)
	var tween := panel.create_tween()
	tween.tween_interval(0.2)
	tween.tween_property(panel, "modulate", Color.WHITE, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(style, "border_color", border, 0.7).set_trans(Tween.TRANS_SINE)
	for glow in range(2):
		tween.tween_property(panel, "modulate", Color(1.12, 1.08, 0.92), 0.45)
		tween.tween_property(panel, "modulate", Color.WHITE, 0.45)


## A line about the next level, so there is a reason to press Continue (Levels 6-10 have teasers).
func _add_next_teaser() -> void:
	if manager.is_last_level:
		return
	var next := manager.levels[manager.level_index + 1]
	if next.teaser == "":
		return
	var title := _add_menu_label("NEXT  ·  LEVEL %d  ·  %s" % [next.level_number, next.title.to_upper()], 13, TEAL)
	title.name = "NextTitle"
	var line := _add_menu_label(next.teaser, 14, MUTED)
	line.name = "NextTeaser"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


## Five upgrade cards, always visible: Boat Capacity, Boat Engine and Lighthouse Power on top, the
## Oxygen Boost and the Rescue Dinghy centred below. A card is grey while its next step cannot be
## bought (locked, or too expensive), in colour as soon as it can, and says MAX LEVEL, READY TO USE,
## USED or OWNED once there is nothing left to buy.
func _show_shop(from_map: bool = false) -> void:
	if not manager.can_shop():
		return
	_open_menu(SHOP_WIDTH)
	_in_shop = true
	_shop_from_map = from_map
	_menu_box.add_theme_constant_override("separation", 8)
	var heading := _add_menu_label("SHOP", 24, GOLD)
	heading.name = "ShopHeading"
	_bank_label = _add_menu_label("", 17, GOLD)
	_bank_label.name = "BankLabel"
	_bank_label.size_flags_horizontal = Control.SIZE_SHRINK_CENTER # So the tour's spotlight hugs the balance.
	var optional := _add_menu_label("Upgrades are optional: every level can be won with the boat you start with.", 12, MUTED)
	optional.name = "ShopOptional"
	var grid := VBoxContainer.new()
	grid.name = "ShopGrid"
	grid.add_theme_constant_override("separation", 10)
	_menu_box.add_child(grid)
	for row_ids in SHOP_ROWS:
		var row := HBoxContainer.new()
		row.name = "ShopRow%d" % grid.get_child_count()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 12)
		grid.add_child(row)
		for id in row_ids:
			row.add_child(_shop_card(ShopCatalog.upgrade(id)))
		# A container sets its children's scale back to 1 whenever it lays them out: grow NEW cards after.
		row.sort_children.connect(func() -> void: _scale_new_cards.call_deferred())
	_shop_feedback = _add_menu_label("", 13, MUTED)
	_shop_feedback.name = "ShopFeedback"
	_shop_feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var back := _button("BACK", _leave_shop)
	back.name = "ShopBack"
	_menu_box.add_child(back)
	_shop_back = back
	_shop_spot = ShopSpotlight.new()
	_menu.add_child(_shop_spot) # Last child: drawn over the shop panel.
	_refresh_shop_ui()
	if not manager.economy.shop_tour_seen:
		_start_shop_tour()
	elif not _new_shop_items().is_empty():
		_start_new_item_spotlight()
	else:
		back.grab_focus()


## One card: icon, name, tier and its bars, what it does, what it does now, what the next step adds,
## a status line and the button. _refresh_shop_ui fills in everything that depends on the economy.
func _shop_card(entry: Dictionary) -> PanelContainer:
	var id := String(entry["id"])
	var card := PanelContainer.new()
	card.name = "ShopCard_%s" % id
	card.custom_minimum_size = Vector2(SHOP_CARD_WIDTH, 0)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	card.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	margin.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	box.add_child(header)
	var icon := ShopIcon.new(int(entry["kind"]))
	icon.name = "Icon"
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(icon)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 1)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(names)
	var title := _label(String(entry["title"]).to_upper(), 15, TEXT)
	title.name = "Title"
	names.add_child(title)
	var tier_row := HBoxContainer.new()
	tier_row.add_theme_constant_override("separation", 8)
	names.add_child(tier_row)
	var tier := _label("", 12, TEAL)
	tier.name = "Tier"
	tier_row.add_child(tier)
	var pips := TierPips.new()
	pips.total = ShopCatalog.max_level(id)
	pips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tier_row.add_child(pips)
	var detail := _label(entry["detail"], 12, MUTED)
	detail.name = "Detail"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = SHOP_CARD_WIDTH - 20.0
	box.add_child(detail)
	var current := _label("", 12, TEXT)
	current.name = "Current"
	box.add_child(current)
	var next := _label("", 12, TEAL)
	next.name = "Next"
	box.add_child(next)
	var status := _label("", 12, GOLD)
	status.name = "Status"
	box.add_child(status)
	var button := _button("", _on_shop_pressed.bind(id))
	button.name = "BuyButton_%s" % id
	button.custom_minimum_size.y = 32
	button.add_theme_font_size_override("font_size", 13)
	box.add_child(button)
	_shop_widgets[id] = {"card": card, "button": button, "status": status, "icon": icon, "tier": tier,
		"pips": pips, "current": current, "next": next, "header": header, "detail": detail}
	return card


func _leave_shop() -> void:
	if _shop_tour_blocking():
		return # Behind the tour's overlay: SKIP or the tooltip's own button comes first.
	if _shop_from_map:
		_show_level_map()
	else:
		_show_level_complete()


func _on_shop_pressed(id: String) -> void:
	# While a tour tooltip is up nothing behind it can be bought, not even by a stray signal.
	if _shop_tour_blocking():
		return
	if id == _last_purchase_id and Time.get_ticks_msec() - _last_purchase_msec < SHOP_DOUBLE_CLICK_MSEC:
		return
	# The manager is the single authority: a locked or maxed upgrade or too few points is refused
	# and costs nothing.
	if manager.buy(id):
		_last_purchase_id = id
		_last_purchase_msec = Time.get_ticks_msec()
	else:
		_refresh_shop_ui()
		return
	if is_instance_valid(_shop_feedback):
		var title := ShopCatalog.title_of(id)
		var level := manager.economy.level_of(id)
		if id == "boost":
			_shop_feedback.text = "Oxygen Boost bought: 3 charges!"
		elif ShopCatalog.is_tiered(id):
			_shop_feedback.text = "%s is now level %d/%d!" % [title, level, ShopCatalog.max_level(id)]
		else:
			_shop_feedback.text = "%s bought!" % title
		_shop_feedback.add_theme_color_override("font_color", TEAL)
		_end_shop_tour() # Buying is the tour's last lesson.
		_celebrate_purchase(id)
	_refresh_shop_ui()


## A gold flash on the card, sparks and "BOAT CAPACITY LEVEL 1!" stamped over its name and tier.
func _celebrate_purchase(id: String) -> void:
	var widgets: Dictionary = _shop_widgets.get(id, {})
	var card := widgets.get("card") as Control
	if not is_instance_valid(card) or not is_instance_valid(_shop_spot):
		return
	_shop_spot.celebrate(card, _purchase_stamp(id), widgets.get("header") as Control)
	var flash := card.create_tween()
	flash.tween_property(card, "modulate", Color.WHITE, 0.6).from(Color(1.45, 1.35, 1.05)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## "BOAT CAPACITY LEVEL 1!", "BOAT ENGINE MAX LEVEL!", "OXYGEN BOOST READY!", "RESCUE DINGHY
## UNLOCKED!". Too long for one line on the card, it breaks after the name ("LIGHTHOUSE POWER /
## MAX LEVEL!"), never inside "MAX LEVEL".
func _purchase_stamp(id: String) -> String:
	var title := ShopCatalog.title_of(id).to_upper()
	var news := "READY!"
	if id != "boost" and not ShopCatalog.is_tiered(id):
		news = "UNLOCKED!"
	elif ShopCatalog.is_tiered(id):
		var level := manager.economy.level_of(id)
		news = "MAX LEVEL!" if level >= ShopCatalog.max_level(id) else "LEVEL %d!" % level
	var line := "%s %s" % [title, news]
	var room := clampf(SHOP_CARD_WIDTH + 2.0 * ShopSpotlight.PAD - 24.0, 120.0, 260.0) # The stamp's width (ShopSpotlight.celebrate).
	if ThemeDB.fallback_font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, ShopSpotlight.STAMP_FONT_SIZE).x > room:
		return "%s\n%s" % [title, news]
	return line


## --- The shop's guided first visit ------------------------------------------------------------
## Runs on the first shop visit of a campaign (from the results screen or the map); a campaign
## restart clears RescueEconomy.shop_tour_seen. Three steps, each moved on by the player:
## POINTS: the screen dims, a spotlight on the Light Points balance, NEXT.
## SEAT: the spotlight glides to Boat Capacity (golden glow, the rest dimmed), GOT IT. Its note says
##   that upgrades have levels, that each level costs more and that they stop at MAX LEVEL.
## TRY: the tooltip goes, a soft highlight stays on Boat Capacity and the shop works as always.
##   Buying is never forced: BACK leaves as usual, and buying anything ends the tour.
## While a tooltip is up the overlay swallows every click and no shop button can take keyboard
## focus, so nothing can be bought or left by accident. SKIP (or Esc) ends the tour at once.
## --- NEW items: every item that opens later gets the same zoom-in once ------------------------
## NEWS: one item at a time, the spotlight on its card, its name and half a line, GOT IT moves on.
## SKIP (or Esc) ends it; every item it covered counts as shown.
var _news_queue: Array[String] = []
var _news_total := 0
## The first visit: after the NEW items, back to the tour's TRY step.
var _news_then_try := false


## Items open in the shop that have never had their spotlight (in shop order).
func _new_shop_items() -> Array[String]:
	var ids: Array[String] = []
	if not manager.shop_unlocked():
		return ids
	for row: Array in SHOP_ROWS:
		for id: String in row:
			var entry := ShopCatalog.upgrade(id)
			if int(entry["unlock_level"]) <= manager.next_level_number() and manager.economy.level_of(id) == 0 and not manager.economy.spotlit.has(id):
				ids.append(id)
	return ids


func _start_new_item_spotlight() -> void:
	_news_queue = _new_shop_items()
	_news_total = _news_queue.size()
	_shop_tour = ShopTour.NEWS
	_lock_shop_focus(true)
	_show_next_new_item()


func _show_next_new_item() -> void:
	if _shop_tour != ShopTour.NEWS or not is_instance_valid(_shop_spot):
		return
	if _news_queue.is_empty():
		if _news_then_try:
			_enter_shop_tour_try()
		else:
			_end_shop_tour()
		return
	var id: String = _news_queue.pop_front()
	manager.economy.spotlit.append(id)
	var entry := ShopCatalog.upgrade(id)
	_shop_spot.focus_on(_shop_widgets[id]["card"], true)
	var number := _news_total - _news_queue.size()
	_shop_spot.show_tip(_shop_tour_tip("NEW: " + String(entry["title"]).to_upper(), String(NEW_NOTES.get(id, entry["detail"])),
		"GOT IT" if _news_queue.is_empty() else "NEXT", _show_next_new_item, 2 if _news_queue.is_empty() else 1, number, _news_total))


func _start_shop_tour() -> void:
	manager.economy.shop_tour_seen = true # Seen once it starts: leaving or skipping never brings it back.
	manager.economy.spotlit.append(SHOP_TOUR_ITEM) # The tour itself is Boat Capacity's spotlight.
	_shop_tour = ShopTour.POINTS
	_lock_shop_focus(true)
	_shop_spot.focus_on(_bank_label, true)
	_shop_spot.show_tip(_shop_tour_tip("These are your Light Points!", "", "NEXT", _shop_tour_next, 1))


func _shop_tour_next() -> void:
	if _shop_tour != ShopTour.POINTS or not is_instance_valid(_shop_spot):
		return
	_shop_tour = ShopTour.SEAT
	var note := SHOP_TOUR_TIERS
	if manager.shop_status(SHOP_TOUR_ITEM) == "points":
		note += " " + SHOP_TOUR_SHORT % manager.economy.next_price(SHOP_TOUR_ITEM)
	_shop_spot.focus_on(_shop_tour_card(), true)
	_shop_spot.show_tip(_shop_tour_tip(SHOP_TOUR_PITCH, note, "GOT IT", _shop_tour_got_it, 2))


func _shop_tour_got_it() -> void:
	if _shop_tour != ShopTour.SEAT or not is_instance_valid(_shop_spot):
		return
	# Every other item that opened with the shop (Oxygen Boost) gets its zoom-in now, on the
	# first visit too; then the tour's TRY step on Boat Capacity follows.
	if not _new_shop_items().is_empty():
		_news_then_try = true
		_start_new_item_spotlight()
		return
	_enter_shop_tour_try()


## TRY: the tooltip goes, a soft highlight stays on Boat Capacity and the shop works as always.
func _enter_shop_tour_try() -> void:
	_news_then_try = false
	_shop_tour = ShopTour.TRY
	_lock_shop_focus(false)
	_shop_spot.focus_on(_shop_tour_card(), false)
	_shop_spot.hide_tip()
	var buy: Button = _shop_widgets[SHOP_TOUR_ITEM]["button"]
	if not buy.disabled:
		buy.grab_focus()
	elif is_instance_valid(_shop_back):
		_shop_back.grab_focus()


func _skip_shop_tour() -> void:
	if _shop_tour_blocking():
		# SKIP means "seen": nothing it would still have shown comes back on the next visit.
		for id in _new_shop_items():
			manager.economy.spotlit.append(id)
		_news_then_try = false
		_news_queue.clear()
		_end_shop_tour()


func _end_shop_tour() -> void:
	if _shop_tour == ShopTour.OFF:
		return
	_shop_tour = ShopTour.OFF
	_lock_shop_focus(false)
	if is_instance_valid(_shop_spot):
		_shop_spot.clear()
	var focused := get_viewport().gui_get_focus_owner()
	if (focused == null or not focused.is_visible_in_tree() or focused.focus_mode == Control.FOCUS_NONE) and is_instance_valid(_shop_back):
		_shop_back.grab_focus()


func _shop_tour_blocking() -> bool:
	return _shop_tour == ShopTour.POINTS or _shop_tour == ShopTour.SEAT or _shop_tour == ShopTour.NEWS


func _shop_tour_card() -> Control:
	return _shop_widgets[SHOP_TOUR_ITEM]["card"]


## Shop buttons leave the keyboard focus chain while a tooltip is up, so Enter or Space can only
## press the tooltip's own buttons.
func _lock_shop_focus(locked: bool) -> void:
	var mode := Control.FOCUS_NONE if locked else Control.FOCUS_ALL
	for id in _shop_widgets:
		var button: Button = _shop_widgets[id]["button"]
		if is_instance_valid(button):
			button.focus_mode = mode
	if is_instance_valid(_shop_back):
		_shop_back.focus_mode = mode


## One tooltip: a line (and an optional note), SKIP on the left, the step and NEXT / GOT IT on the right.
func _shop_tour_tip(text: String, note: String, action: String, callback: Callable, number: int, step_shown: int = -1, steps: int = 2) -> PanelContainer:
	var tip := PanelContainer.new()
	tip.name = "ShopTourTip"
	var style := _style(ShopSpotlight.TIP_FILL, GOLD, 10)
	style.set_border_width_all(2)
	style.shadow_color = Color(0, 0, 0, 0.4)
	style.shadow_size = 12
	tip.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	tip.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var line := _label(text, 18, TEXT)
	line.name = "ShopTourText"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 330
	box.add_child(line)
	if note != "":
		var small := _label(note, 13, MUTED)
		small.name = "ShopTourNote"
		small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		small.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		small.custom_minimum_size.x = 330
		box.add_child(small)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var skip := _button("SKIP", _skip_shop_tour)
	skip.name = "ShopTourSkip"
	skip.custom_minimum_size = Vector2(72, 36)
	skip.add_theme_font_size_override("font_size", 12)
	skip.add_theme_color_override("font_color", MUTED)
	skip.add_theme_color_override("font_hover_color", TEXT)
	skip.add_theme_stylebox_override("normal", _style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 6))
	skip.add_theme_stylebox_override("hover", _style(Color(1, 1, 1, 0.06), GameArt.BUTTON_BORDER, GameArt.BUTTON_RADIUS))
	skip.add_theme_stylebox_override("pressed", _style(Color(1, 1, 1, 0.03), GameArt.BUTTON_BORDER, GameArt.BUTTON_RADIUS))
	row.add_child(skip)
	var step := _label("%d / %d" % [number if step_shown < 0 else step_shown, steps], 12, MUTED)
	step.name = "ShopTourStep"
	step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(step)
	var forward := _button(action, callback)
	forward.name = "ShopTourNext" if number == 1 else "ShopTourGotIt"
	_emphasize_button(forward)
	forward.custom_minimum_size = Vector2(130, 40)
	forward.add_theme_font_size_override("font_size", 15)
	if number == 1:
		_add_button_arrow(forward, true)
	row.add_child(forward)
	_focus_when_ready.call_deferred(forward)
	return tip


## NEW cards are drawn 8 % bigger (around their centre); the others at their normal size.
func _scale_new_cards() -> void:
	for id in _shop_widgets:
		var card: Control = _shop_widgets[id]["card"]
		if is_instance_valid(card):
			card.pivot_offset = card.size * 0.5
			card.scale = Vector2.ONE * (1.08 if card.get_meta("fresh", false) else 1.0)


## A deferred grab_focus that does nothing if the step moved on before it ran.
func _focus_when_ready(control: Control) -> void:
	if is_instance_valid(control) and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
		control.grab_focus()


## Keeps every price, tier, state and the balance equal to the real economy. Called after every
## purchase, so the next tier's price and effect appear at once.
func _refresh_shop_ui() -> void:
	if is_instance_valid(_bank_label) and manager.level != null and (_in_shop or manager.result == RescueGameManager.Result.VICTORY):
		_bank_label.text = "Your Light Points: %d" % manager.points
	for id in _shop_widgets:
		var widgets: Dictionary = _shop_widgets[id]
		var button: Button = widgets["button"]
		if not is_instance_valid(button):
			continue
		var entry := ShopCatalog.upgrade(id)
		var reason := manager.shop_status(id)
		var level := manager.economy.level_of(id)
		var top := ShopCatalog.max_level(id)
		var price := manager.economy.next_price(id)
		var card: PanelContainer = widgets["card"]
		var status: Label = widgets["status"]
		var pips: TierPips = widgets["pips"]
		var active := reason == ""
		var done := reason in ["max", "owned", "ready"]
		var tiered := ShopCatalog.is_tiered(id)
		var verb := "UPGRADE" if tiered else "BUY"
		var lines: Array[String] = ShopCatalog.effect_lines(id, level)
		if id == "boost":
			var charges := manager.economy.boost_charges
			lines = ["Current: " + ("%d of %d charges left" % [charges, RescueEconomy.BOOST_CHARGES] if charges > 0 else ("all charges used" if level > 0 else "not bought")), "3 charges · +15 s for all in the water"]
		elif not tiered:
			lines = ["Current: " + ("owned" if level > 0 else "not owned"), "Permanent · one purchase"]
		(widgets["tier"] as Label).text = "LEVEL %d/%d" % [level, top] if tiered else ("3 CHARGES" if id == "boost" else "PERMANENT")
		(widgets["current"] as Label).text = lines[0]
		(widgets["next"] as Label).text = lines[1]
		pips.filled = (1 if reason == "ready" else 0) if id == "boost" else mini(level, top)
		pips.complete = done
		pips.spent = reason == "used"
		match reason:
			"max":
				status.text = "Maximum level reached"
				button.text = "MAX LEVEL"
			"owned":
				status.text = "Waits in the harbor every level"
				button.text = "OWNED"
			"ready":
				status.text = "Click the tank in a level: +15 s for all"
				button.text = "%d LEFT" % manager.economy.boost_charges
			"used":
				status.text = "Used: once per campaign"
				button.text = "USED"
			"level":
				status.text = "Unlocks at Level %d" % entry["unlock_level"]
				button.text = "LOCKED"
			"points":
				status.text = "Need %d more points" % (price - manager.points)
				button.text = "%s  ·  %d POINTS" % [verb, price]
			_:
				status.text = "Ready to upgrade" if tiered else "Ready to buy"
				button.text = "%s  ·  %d POINTS" % [verb, price]
		# An upgrade the furthest open level just unlocked carries a NEW tag until its first purchase.
		var fresh: bool = reason in ["", "points"] and level == 0 and int(entry["unlock_level"]) == manager.next_level_number()
		if fresh:
			status.text = "NEW  ·  " + status.text
		# A NEW card is drawn bigger, in a gold frame, with half a line on what it does.
		# (In place of the usual description, so every card keeps the same height.)
		var detail := widgets["detail"] as Label
		detail.text = String(NEW_NOTES.get(id, entry["detail"])) if fresh else String(entry["detail"])
		detail.add_theme_color_override("font_color", GOLD if fresh else MUTED)
		card.set_meta("fresh", fresh)
		card.z_index = 1 if fresh else 0
		button.disabled = not active
		card.set_meta("state", "owned" if done else ("used" if reason == "used" else ("active" if active else "grey")))
		var card_style := GameArt.card_style()
		if done:
			card_style.border_color = GameArt.PERSON_GREEN.lightened(0.35)
		elif fresh:
			card_style.border_color = GOLD
		elif active:
			card_style.border_color = GameArt.STAR_YELLOW
		card.add_theme_stylebox_override("panel", card_style)
		card.modulate = Color.WHITE if active or done else Color(0.62, 0.62, 0.62, 0.85)
		(widgets["icon"] as ShopIcon).active = active or done
	_scale_new_cards.call_deferred()


func _show_failure() -> void:
	_open_menu(RESULTS_WIDTH)
	var heading := _add_menu_label("GAME LOST  ·  LEVEL %d" % manager.level_number, 14, Color("fa958a"))
	heading.name = "ResultHeading"
	var reason := ""
	if manager.result == RescueGameManager.Result.TIME_RAN_OUT:
		reason = "Time ran out"
	elif manager.result == RescueGameManager.Result.BOAT_SUNK:
		reason = "Your boat sank in a whirlpool"
	else:
		if manager.lost_ids.size() > 1:
			reason = "%s survivors drowned" % NUMBER_WORDS[mini(manager.lost_ids.size(), NUMBER_WORDS.size() - 1)].capitalize()
		elif not manager.lost_ids.is_empty():
			reason = "Survivor %02d was lost" % manager.lost_ids[0]
		else:
			reason = "A survivor was lost"
	var why := _add_menu_label(reason, 28, Color("fa958a"))
	why.name = "FailureReason"
	var lives := manager.level.lives()
	var rule_text := ""
	if manager.result == RescueGameManager.Result.BOAT_SUNK or (manager.result == RescueGameManager.Result.SURVIVOR_LOST and manager.accidents > 0):
		# A boat lost to a whirlpool costs a life too, so the plain "N drowned survivors" rule would not add up.
		rule_text = "Level %d has %d %s: each drowned survivor or sunken boat costs one. Stars are only earned for a won level." % [
			manager.level_number, lives, "life" if lives == 1 else "lives"]
	elif manager.result == RescueGameManager.Result.SURVIVOR_LOST:
		rule_text = "Level %d has %d %s: %s ends the level. Stars are only earned for a won level." % [
			manager.level_number, lives, "life" if lives == 1 else "lives",
			"one drowned survivor" if lives == 1 else "%s drowned survivors" % NUMBER_WORDS[mini(lives, NUMBER_WORDS.size() - 1)].to_lower()]
	if rule_text != "":
		var rule := _add_menu_label(rule_text, 14, MUTED)
		rule.name = "LivesRule"
		rule.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_menu_label("%d of %d delivered   ·   %d lost   ·   %d still in the water   ·   %d aboard" % [manager.delivered_count, manager.revealed_total(), manager.lost_count, manager.active_count(), manager.aboard_count()], 16, TEXT)
	_bank_label = _add_menu_label("", 18, GOLD)
	_bank_label.name = "BankLabel"
	_bank_label.text = "Light Points: %d  ·  upgrades are kept" % manager.points
	_menu_box.add_child(HSeparator.new())
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_menu_box.add_child(buttons)
	var map := _button("LEVELS", _show_level_map)
	map.name = "LevelsButton"
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(map)
	var retry := _button("RETRY LEVEL %d" % manager.level_number, _retry_round)
	retry.name = "ReplayButton"
	retry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(retry)
	retry.grab_focus()


func _show_campaign_complete() -> void:
	var economy := manager.economy
	_open_menu(SHOP_WIDTH)
	var heading := _add_menu_label("ALL %s LEVELS COMPLETE" % NUMBER_WORDS[mini(manager.levels.size(), NUMBER_WORDS.size() - 1)], 26, GOLD)
	heading.name = "ResultHeading"
	var final_text := "Every survivor made it home. The light stayed on."
	if manager.lost_count > 0:
		final_text = "The sea took %d tonight, but %d made it home. The light stayed on." % [manager.lost_count, manager.delivered_count]
	var message := _add_menu_label(final_text, 17, TEXT)
	message.name = "VictoryMessage"
	var ribbon := CampaignRibbon.new()
	ribbon.name = "CampaignRibbon"
	var best: Array[int] = []
	var perfect := 0
	for level in manager.levels:
		var stars := int(economy.best_stars.get(level.level_number, 0))
		best.append(stars)
		if stars >= 3:
			perfect += 1
	ribbon.set_stars(best)
	ribbon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_menu_box.add_child(ribbon)
	var stats := _add_menu_label("Survivors rescued: %d     Stars: %d / %d     Light Points earned: %d" % [economy.total_rescued, economy.total_stars(), manager.levels.size() * 3, economy.total_points_earned], 16, TEAL)
	stats.name = "CampaignStats"
	var flawless := _add_menu_label("Perfect levels (three stars): %d of %d" % [perfect, manager.levels.size()] + ("   ·   A flawless campaign!" if perfect == manager.levels.size() else ""), 14, GOLD if perfect == manager.levels.size() else TEXT)
	flawless.name = "PerfectLevels"
	var upgrades := _add_menu_label(_upgrade_summary(), 14, MUTED)
	upgrades.name = "UpgradeSummary"
	upgrades.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_menu_label("Replay any level to improve its stars.", 12, MUTED)
	_menu_box.add_child(HSeparator.new())
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_menu_box.add_child(buttons)
	var map := _button("LEVELS", _show_level_map)
	map.name = "LevelsButton"
	map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(map)
	var restart := _button("RESTART CAMPAIGN", _restart_campaign)
	restart.name = "RestartButton"
	restart.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(restart)
	restart.grab_focus()


func _upgrade_summary() -> String:
	var economy := manager.economy
	var parts: Array[String] = []
	for id in ShopCatalog.ids():
		var level := economy.level_of(id)
		if level == 0:
			continue
		if ShopCatalog.is_tiered(id):
			parts.append("%s %d/%d" % [ShopCatalog.title_of(id), level, ShopCatalog.max_level(id)])
		elif id == "boost":
			parts.append("Oxygen Boost (%d %s left)" % [economy.boost_charges, "charge" if economy.boost_charges == 1 else "charges"])
		else:
			parts.append(ShopCatalog.title_of(id))
	if parts.is_empty():
		return "Upgrades bought: none.   Light Points left: %d" % economy.points
	return "Upgrades bought: " + ", ".join(parts) + ".   Light Points left: %d" % economy.points


## Forward from a won level. The manager refuses a second call, so a double click cannot skip a level.
func _continue_campaign() -> void:
	if _intro_active:
		return
	if manager.advance_level():
		_begin_level_intro()


func _retry_round() -> void:
	_begin_level_intro()


func _restart_campaign() -> void:
	if _intro_active:
		return
	manager.restart_campaign()
	_begin_level_intro()


func _toggle_pause() -> void:
	_paused = not _paused
	get_tree().paused = _paused
	if _paused:
		_open_menu()
		_add_menu_label("OPERATIONS PAUSED", 12, TEAL)
		_add_menu_label("Take a breath", 32, TEXT)
		_add_menu_label("The level clock, oxygen, lighthouse and boat are paused.", 16, MUTED)
		var resume := _button("RESUME RESCUE", _toggle_pause)
		_menu_box.add_child(resume)
		var map := _button("LEVELS  (leave this level)", _show_level_map)
		map.name = "LevelsButton"
		_menu_box.add_child(map)
		_add_menu_label("WASD / ARROWS  Move  ·  SHIFT  Rescue / unload  ·  ESC  Resume", 12, MUTED)
		resume.grab_focus()
	else:
		_clear_menu()


## --- Level start intro --------------------------------------------------------------------
## Runs from Launch Rescue (and every Replay) until the last countdown tick. The manager has
## prepared the round but keeps it stopped, so the clock, oxygen, both boats and the lighthouse
## stay inactive. One elapsed-time value drives the number, the boat and the overlay, so the
## sequence takes three seconds at any frame rate. Gameplay is switched on exactly once, in
## _finish_intro, after the boat has reached its berth.
func _begin_level_intro(after_accident: bool = false) -> void:
	if _intro_active:
		return
	_clear_menu()
	_cue.stop()
	_reset_late_arrival()
	_reset_feedback()
	manager.prepare_round(after_accident)
	_restarted_after_accident = after_accident
	_intro_elapsed = 0.0
	_go_remaining = 0.0
	_intro_active = true
	_apply_arrival(0.0)
	boat.visible = not _boat_waits()
	_update_countdown_display()
	_show_title_card()


func _advance_intro(delta: float) -> void:
	if _intro_active:
		_intro_elapsed = minf(_intro_elapsed + delta, INTRO_DURATION)
		if _intro_elapsed < INTRO_DURATION:
			if not _boat_waits():
				_apply_arrival(delta)
			_update_countdown_display()
		else:
			_finish_intro()
	elif _go_remaining > 0.0:
		_go_remaining = maxf(_go_remaining - delta, 0.0)
		_update_go_display()


func _finish_intro() -> void:
	_intro_active = false
	if _boat_waits():
		# The round starts with the lighthouse only; the boat stays out of sight above the chart.
		manager.begin_round()
		boat.controls_enabled = false
		_awaiting_mouse = true
		_mouse_anchor = get_viewport().get_mouse_position()
		_go_remaining = GO_DURATION
		_update_go_display()
		return
	# Land exactly on the berth with the normal start heading, so activation causes no jump.
	boat.global_position = manager.boat_spawn
	boat.heading = PI
	boat.velocity = Vector2.ZERO
	boat.queue_redraw()
	manager.begin_round()
	_go_remaining = GO_DURATION
	_update_go_display()
	_on_boat_ready()


## --- Lives, heart-break, tour and warnings ----------------------------------------------------
func _build_tour_and_feedback() -> void:
	_tour_layer = CanvasLayer.new()
	_tour_layer.name = "TourLayer"
	_tour_layer.layer = 19 # Above the world, below the HUD bars and menus.
	add_child(_tour_layer)
	_tour = TourOverlay.new()
	_tour.name = "Tour"
	_tour.boat = boat
	_tour_layer.add_child(_tour)
	_banner = _panel_at(Rect2(276, 122, 600, 44), PANEL)
	_banner.name = "WarningBanner"
	var border := _style(OVERLAY, GOLD, 8)
	border.set_border_width_all(2)
	_banner.add_theme_stylebox_override("panel", border)
	_banner.visible = false
	_hud.add_child(_banner)
	_banner_label = _label("", 17, GOLD)
	_banner_label.name = "WarningText"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.position = Vector2.ZERO
	_banner_label.size = _banner.size
	_banner.add_child(_banner_label)
	_build_callout()
	_build_showcase()
	_build_title_card()
	_build_finale_panel()
	_boost_button = BoostButton.new()
	_boost_button.name = "BoostButton"
	_boost_button.position = Vector2(36, 452)
	_boost_button.visible = false
	_boost_button.activated.connect(_on_boost_pressed)
	_boost_button.add_requested.connect(_on_boost_add_pressed)
	_hud.add_child(_boost_button)
	_camera = Camera2D.new()
	_camera.name = "Camera"
	_camera.position = Vector2(576, 324)
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = 1152
	_camera.limit_bottom = 648
	add_child(_camera)
	_camera.make_current()
	_heart_break = HeartBreak.new()
	_heart_break.name = "HeartBreak"
	_hud.add_child(_heart_break)
	_heart_break.finished.connect(_on_heart_break_finished)


func _reset_feedback() -> void:
	_tour.clear()
	# A new attempt starts with an empty status line: the last attempt's news ("Survivor 02 lost...")
	# must not sit under the countdown of the next one.
	_notice.text = ""
	_notice.self_modulate = MUTED
	_notice_time = 0.0
	_notice_guard = 0.0
	_notice_priority = 0
	_title_time = -1.0
	if _title_card != null:
		_title_card.visible = false
	_stop_finale()
	_banner_time = 0.0
	_banner.visible = false
	_banner_queue.clear()
	_callout_time = 0.0
	_callout.visible = false
	_progress.highlight = 0.0
	if _showcase_active:
		_end_showcase(false)
	_sighting_shown = false
	_results_pending = false
	_restart_pending = false
	_hide_whirlpool_tip()
	if _heart_freeze:
		_heart_freeze = false
		get_tree().paused = _paused
	if _heart_break.is_playing():
		_heart_break.finish()


func _on_survivor_lost(survivor: Survivor) -> void:
	var game_over := manager.lost_count + manager.accidents > manager.level.allowed_losses
	var left := lives_left()
	var caption := ("Survivor %02d drowned in the whirlpool" if manager.whirlpool_drowning else "Survivor %02d drowned") % survivor.survivor_id
	if not game_over:
		caption += "  ·  %d %s left" % [left, "life" if left == 1 else "lives"]
		# Mid-level loss: freeze the game for the moment, then play on.
		_heart_freeze = true
		get_tree().paused = true
	_tour.clear()
	_heart_break.play(caption)


func _advance_heart_break(delta: float) -> void:
	_heart_break.advance(delta)


func _on_heart_break_finished() -> void:
	if _restart_pending:
		# A whirlpool took the boat and a life is left: the level starts again from its countdown.
		_restart_pending = false
		_begin_level_intro(true)
		return
	if _heart_freeze:
		_heart_freeze = false
		get_tree().paused = _paused
		_on_notification("You lost a life. Keep going: one more loss ends the game." if lives_left() == 1 else "You lost a life. Keep going.", "warning")
	if _results_pending:
		_results_pending = false
		_show_results()


## --- Whirlpools ---------------------------------------------------------------------------------
## The boat reached an eye: the speech bubbles and hints go, the sinking plays in the world.
func _on_boat_sinking(_whirlpool: Whirlpool) -> void:
	_tour.clear()
	_cue.stop()
	_hide_whirlpool_tip()
	_float_text("Caught in the whirlpool!", Color("fa958a"))


## The whirlpool spun the boat back to its starting pier and the level goes on. Passengers who were
## aboard drown right after this (each breaks a heart through _on_survivor_lost).
func _on_boat_sank(drowned: int) -> void:
	if drowned == 0:
		_float_text("Back at the pier!", Color("fa958a"))
	else:
		_float_text("Back at the pier · %d fell overboard" % drowned, Color("fa958a"))


## Level 3's first whirlpool: a short two-line tip beside it, gone after a reading time. It never
## stops the game; it sits on the side of the whirlpool that keeps it clear of every survivor.
func _show_whirlpool_tip() -> void:
	_hide_whirlpool_tip()
	if manager.whirlpools.is_empty():
		return # (Whirlpools start at Level 5 now; nothing to explain without one.)
	var first: Whirlpool = manager.whirlpools[0]
	_whirlpool_tip = PanelContainer.new()
	_whirlpool_tip.name = "WhirlpoolTip"
	_whirlpool_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var border := _style(OVERLAY, GOLD, 8)
	border.set_border_width_all(2)
	border.content_margin_left = 14
	border.content_margin_right = 14
	border.content_margin_top = 6
	border.content_margin_bottom = 7
	_whirlpool_tip.add_theme_stylebox_override("panel", border)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 2)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_whirlpool_tip.add_child(lines)
	var title := _label(WHIRLPOOL_TIP_TITLE, 15, GOLD)
	title.name = "WhirlpoolTipTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(title)
	var note := _label(WHIRLPOOL_TIP_NOTE, 13, TEXT)
	note.name = "WhirlpoolTipNote"
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(note)
	_tour_layer.add_child(_whirlpool_tip)
	_whirlpool_tip.reset_size()
	var spot := _whirlpool_tip_spot(first.global_position, first.outer_radius(), _whirlpool_tip.get_combined_minimum_size())
	_whirlpool_tip_time = reading_seconds(WHIRLPOOL_TIP_TITLE + " " + WHIRLPOOL_TIP_NOTE)
	if spot == Vector2.INF:
		# Nowhere on the chart is free of everything it must not cover (never seen in testing): wait
		# and try again shortly, instead of covering a survivor or the island.
		_whirlpool_tip.visible = false
		_whirlpool_tip_deferred = true
		whirlpool_tip_deferrals += 1
		return
	_whirlpool_tip.position = spot
	_whirlpool_tip_deferred = false
	_whirlpool_tip.visible = true


## Where the Level 3 tip goes. Its whole painted panel (border included) must cover none of:
## any survivor's painted area (whirlpool_tip_blocked: swimmer, AIR bar and text, red ring, oxygen
## pulse; found or not yet, since one may be found while the tip is up), the whirlpool's eye, the
## island and tower art and the lighthouse label, the harbor (ring, dock, sign), the HUD panels that
## are up and the strip where the gold banner appears, and it stays on the chart. Of the free spots
## the one nearest the whirlpool wins: first the twelve beside it (below, above, right, left, the
## diagonals, below and above slid sideways), then a scan of the whole chart; rocks are covered
## only if no free spot avoids them. Vector2.INF if nothing is free (the tip then waits).
func _whirlpool_tip_spot(centre: Vector2, radius: float, size: Vector2) -> Vector2:
	var chart := whirlpool_tip_chart()
	var gap := 8.0
	var near := radius * 0.7
	var spots := [
		Vector2(centre.x - size.x * 0.5, centre.y + radius + gap),
		Vector2(centre.x - size.x * 0.5, centre.y - radius - gap - size.y),
		Vector2(centre.x + radius + gap, centre.y - size.y * 0.5),
		Vector2(centre.x - radius - gap - size.x, centre.y - size.y * 0.5),
		Vector2(centre.x + near, centre.y + near),
		Vector2(centre.x - near - size.x, centre.y + near),
		Vector2(centre.x + near, centre.y - near - size.y),
		Vector2(centre.x - near - size.x, centre.y - near - size.y),
	]
	for shift in [-0.4, 0.4]: # Below and above again, slid sideways by 40% of the tip's width.
		spots.append(Vector2(centre.x - size.x * (0.5 + shift), centre.y + radius + gap))
		spots.append(Vector2(centre.x - size.x * (0.5 + shift), centre.y - radius - gap - size.y))
	var step := 8.0
	var y := chart.position.y
	while y <= chart.end.y - size.y:
		var x := chart.position.x
		while x <= chart.end.x - size.x:
			spots.append(Vector2(x, y))
			x += step
		y += step
	var blocked := whirlpool_tip_blocked(centre, radius)
	var rocks: Array[Rect2] = []
	for rock in manager.active_rocks():
		rocks.append(rock.art_rect())
	var best := Vector2.INF
	var best_score := INF
	for index in range(spots.size()):
		var spot: Vector2 = spots[index]
		var clamped := Vector2(clampf(spot.x, chart.position.x, chart.end.x - size.x), clampf(spot.y, chart.position.y, chart.end.y - size.y))
		var rect := Rect2(clamped, size)
		var free := true
		for area in blocked:
			if rect.intersects(area):
				free = false
				break
		if not free:
			continue
		var rock_cover := 0.0
		for area in rocks:
			rock_cover += rect.intersection(area).get_area()
		# Nearest the whirlpool, the twelve spots beside it first; a covered rock costs a lot.
		var score := rect.get_center().distance_to(centre) + (0.0 if index < 12 else 400.0) + rock_cover
		if score < best_score:
			best_score = score
			best = clamped
	return best


## Where the Level 3 tip may go: the chart, below the strip where the gold banner appears.
func whirlpool_tip_chart() -> Rect2:
	return Rect2(SEA_RECT.position + Vector2(6, 66), SEA_RECT.size - Vector2(12, 72))


## Everything the Level 3 tip must leave uncovered (see _whirlpool_tip_spot).
func whirlpool_tip_blocked(centre: Vector2, radius: float) -> Array[Rect2]:
	var blocked: Array[Rect2] = [Rect2(centre - Vector2(radius, radius) * 0.45, Vector2(radius, radius) * 0.9),
		lighthouse.label_rect().grow(6.0), lighthouse.art_rect().grow(4.0),
		Rect2(harbor.global_position - Vector2(80, 80), Vector2(200, 160)), harbor.sign_rect().grow(4.0),
		_banner.get_global_rect().grow(4.0)]
	for panel: Control in [_callout, _title_card, _showcase_panel, _boost_button]:
		if panel != null and panel.visible:
			blocked.append(panel.get_global_rect())
	for person in manager.survivors:
		if person.state == Survivor.State.ACTIVE or person.state == Survivor.State.DORMANT:
			blocked.append(person.painted_rect())
	return blocked


func _advance_whirlpool_tip(delta: float) -> void:
	if _whirlpool_tip == null:
		return
	if _whirlpool_tip_deferred:
		_whirlpool_tip_retry -= delta
		if _whirlpool_tip_retry <= 0.0 and manager.round_active:
			_whirlpool_tip_retry = 0.5
			var first: Whirlpool = manager.whirlpools[0]
			var spot := _whirlpool_tip_spot(first.global_position, first.outer_radius(), _whirlpool_tip.size)
			if spot != Vector2.INF:
				_whirlpool_tip.position = spot
				_whirlpool_tip.visible = true
				_whirlpool_tip_deferred = false
		return
	if not _paused and not _heart_freeze and not _showcase_active:
		_whirlpool_tip_time = maxf(_whirlpool_tip_time - delta, 0.0)
	_whirlpool_tip.modulate.a = clampf(_whirlpool_tip_time / BANNER_FADE_SECONDS, 0.0, 1.0)
	if _whirlpool_tip_time <= 0.0:
		_hide_whirlpool_tip()


func _hide_whirlpool_tip() -> void:
	if _whirlpool_tip != null and is_instance_valid(_whirlpool_tip):
		_tour_layer.remove_child(_whirlpool_tip)
		_whirlpool_tip.queue_free()
	_whirlpool_tip = null
	_whirlpool_tip_time = 0.0
	_whirlpool_tip_deferred = false


func _on_survivor_spotted(_survivor: Survivor) -> void:
	if _sighting_shown or manager.level.first_sighting_message == "" or _is_replay():
		return
	_sighting_shown = true
	_show_banner(manager.level.first_sighting_message)


## Shows a gold banner under the top bar, or queues it while the progress callout uses that spot.
func _show_banner(text: String, immediate: bool = false) -> void:
	if _callout_time > 0.0 and not immediate:
		_banner_queue.append(text)
		return
	_banner_label.text = text
	_banner_time = reading_seconds(text)
	_banner.visible = true
	_banner.modulate.a = 1.0


func _advance_banner(delta: float) -> void:
	if _banner_time <= 0.0:
		if not _banner_queue.is_empty() and _callout_time <= 0.0:
			_show_banner(_banner_queue.pop_front())
		return
	if not _paused and not _heart_freeze:
		_banner_time = maxf(_banner_time - delta, 0.0)
	_banner.modulate.a = clampf(_banner_time / BANNER_FADE_SECONDS, 0.0, 1.0)
	_banner.visible = _banner_time > 0.0


## The tour only ever shows in a running, unpaused level that has show_tour.
func _advance_tour(delta: float) -> void:
	var live := manager.round_active and not _paused and not _heart_freeze and not _showcase_active and manager.level.show_tour and not _is_replay()
	_tour.visible = live
	if not live:
		return
	_tour.keep_out = _keep_out_rects()
	_tour.hud_rects = _hud_rects()
	if _tour.move_showing and boat.controls_enabled and Input.get_vector("move_left", "move_right", "move_up", "move_down") != Vector2.ZERO:
		_tour.dismiss_move_hint() # The boat already steers; the hint goes once it has been up 5 s.
	var prompt := ""
	if boat.controls_enabled and not _tour.move_showing:
		if harbor.contains_point(boat.global_position) and not boat.passengers.is_empty():
			prompt = "Press Shift to drop off the survivor%s" % ("" if boat.passengers.size() == 1 else "s")
		elif not boat.is_full() and manager.nearest_survivor() != null:
			prompt = "Press Shift to pick up the survivor"
	_tour.set_prompt(prompt)
	_tour.advance(delta)


## What a floating hint must leave clear: the HUD panels that are up over the chart (the gold banner,
## the progress callout, the title card) and the air readout of every survivor in view. The tour then
## puts its panel below the boat instead, and the boost hint moves to another spot by its button.
## Survivors still hidden in the dark are left out, so a hint's position never gives them away.
func _keep_out_rects() -> Array[Rect2]:
	var rects := _hud_rects()
	for survivor in manager.survivors:
		if survivor.state == Survivor.State.ACTIVE and survivor.visible:
			rects.append(survivor.readout_rect())
	return rects


## The HUD panels that are up over the chart: the gold banner, the progress callout, the title card.
func _hud_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for panel: Control in [_banner, _callout, _title_card]:
		if panel != null and panel.visible:
			rects.append(panel.get_global_rect())
	return rects


## --- Progress callout (Level 1) ------------------------------------------------------------
func _build_callout() -> void:
	_callout = _panel_at(Rect2(366, 74, 420, 62), PANEL) # Right under the header's rescue bar.
	_callout.name = "ProgressCallout"
	var border := _style(OVERLAY, GOLD, 8)
	border.set_border_width_all(2)
	_callout.add_theme_stylebox_override("panel", border)
	_callout.visible = false
	_hud.add_child(_callout)
	var first := _label("This bar shows your rescue progress.", 15, GOLD)
	first.name = "CalloutTitle"
	first.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	first.position = Vector2(0, 8)
	first.size = Vector2(420, 20)
	_callout.add_child(first)
	var second := _label("Green: saved   ·   Red: drowned   ·   Fill it with green to win!", 13, TEXT)
	second.name = "CalloutText"
	second.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	second.position = Vector2(0, 33)
	second.size = Vector2(420, 20)
	_callout.add_child(second)


func _start_progress_callout() -> void:
	# The callout and the banner share the spot under the top bar. A banner already up (someone was
	# seen before the first mouse move) goes back to the front of the queue and shows again, in
	# full, once the callout is done, like a banner that arrives during the callout.
	if _banner_time > 0.0:
		_banner_queue.push_front(_banner_label.text)
		_banner_time = 0.0
		_banner.visible = false
	_callout_time = PROGRESS_CALLOUT_SECONDS
	_callout.visible = true
	_callout.modulate.a = 1.0


func _advance_callout(delta: float) -> void:
	if _callout_time <= 0.0:
		return
	if not _paused and not _heart_freeze and not _showcase_active:
		_callout_time = maxf(_callout_time - delta, 0.0)
	_callout.modulate.a = clampf(_callout_time / 0.5, 0.0, 1.0)
	_callout.visible = _callout_time > 0.0
	_progress.highlight = (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)) * clampf(_callout_time / 0.5, 0.0, 1.0)
	_progress.queue_redraw()


## --- Short speech bubbles over the boat -------------------------------------------------------
func _on_survivor_boarded(_survivor: Survivor) -> void:
	if manager.engine_repaired_by_pickup:
		_float_text("Got you! ENGINE RESTORED!", Color("6fe39a"))
	else:
		_float_text("Got you!", Color("6fe39a"))


func _on_engine_damaged() -> void:
	_float_text("ENGINE -%d%%! Slower now" % roundi(boat.damage_per_hit * 100.0), Color("ff9a5c"))


func _on_survivors_delivered(count: int) -> void:
	_float_text("Bye! You're safe." if count == 1 else "Bye, everyone! You're safe.", HudIcons.GOLD)


func _on_boat_full_refused() -> void:
	var now := Time.get_ticks_msec()
	if now - _last_full_bubble < 900:
		return # Holding or hammering E does not stack bubbles.
	_last_full_bubble = now
	_float_text("Boat full! Unload at the harbor first.", Color("fa958a"))


func _float_text(text: String, color: Color) -> void:
	var bubble := FloatingText.new(text, color)
	# Half its widest (it pops in a quarter larger), so all of it stays inside the chart.
	var half := FloatingText.life_rect(text, Vector2.ZERO).size.x * 0.5
	bubble.position = boat.global_position + Vector2(0, -52)
	bubble.position.x = clampf(bubble.position.x, 30.0 + half, 1122.0 - half)
	# A bubble that would rise across the HARBOR sign (the "Bye!" at every drop-off) starts just above
	# the sign instead, so the two never print on top of each other.
	var sign := harbor.sign_rect()
	var path := FloatingText.life_rect(text, bubble.position)
	if path.intersects(sign):
		bubble.position.y -= path.end.y - (sign.position.y - BUBBLE_SIGN_GAP)
		path = FloatingText.life_rect(text, bubble.position)
	# Near the top of the chart the gold banner or the progress callout (drawn over the world) would
	# hide it: then it sits under the boat instead, pointing up at it, and rises to just below the hull.
	if _hud_covers(path):
		bubble.tail_up = true
		bubble.position.y = boat.global_position.y + BUBBLE_BELOW_BOAT
	$World.add_child(bubble)


## Whether a HUD panel that is up over the chart (the gold banner, the progress callout) covers rect.
func _hud_covers(rect: Rect2) -> bool:
	for panel: Control in [_banner, _callout]:
		if panel != null and panel.visible and panel.get_global_rect().intersects(rect):
			return true
	return false


## --- Oxygen Boost ----------------------------------------------------------------------------
func _on_survivor_critical(_survivor: Survivor) -> void:
	if _boost_button.visible:
		_boost_button.keep_out = _keep_out_rects()
		_boost_button.nudge()


## Under 30 s, then 15 s of air: the boost button blinks, shakes and says to use it.
func _on_air_warning(_survivor: Survivor, seconds: int) -> void:
	if _boost_button.visible:
		_boost_button.keep_out = _keep_out_rects()
		_boost_button.nudge(seconds)


func _on_boost_pressed() -> void:
	if _paused or _heart_freeze or _showcase_active:
		return
	manager.activate_boost()


## One click on the boost: with someone in the water a charge is used at once (+15 s for everyone);
## during the countdown, before anyone is in the water, the charge is only added to the level.
func _on_boost_add_pressed() -> void:
	if _paused or _heart_freeze or _showcase_active:
		return
	var now := manager.round_active and manager.active_count() > 0
	if manager.arm_boost(not now):
		if now:
			manager.activate_boost()
		_sync_boost_button()


func _on_boost_applied(seconds: float) -> void:
	_sync_boost_button()
	_show_banner("+%d s OXYGEN FOR EVERYONE IN THE WATER!" % int(seconds), true)


func _advance_boost_button(delta: float) -> void:
	_sync_boost_button()
	if _boost_button.visible and not _paused:
		_boost_button.advance(delta)


## The boost button at the start of every level while charges are left: "N LEFT" with a "+" until a
## charge is added to the level, then "+15 s" to use it. Gone once used, or with no charge left.
func _sync_boost_button() -> void:
	var running := manager.round_active or _intro_active
	_boost_button.visible = running and (manager.boost_armed or manager.economy.has_boost)
	_boost_button.set_state(manager.boost_armed, manager.economy.boost_charges)
	_boost_button.set_usable(manager.active_count() > 0) # Greyed out while nobody is in the water.


## --- New upgrades, shown once when the boat is ready ------------------------------------------
func _build_showcase() -> void:
	_showcase_panel = _panel_at(Rect2(286, 432, 580, 116), PANEL)
	_showcase_panel.name = "UpgradeShowcase"
	var border := _style(OVERLAY, GOLD, 10)
	border.set_border_width_all(2)
	_showcase_panel.add_theme_stylebox_override("panel", border)
	_showcase_panel.visible = false
	_hud.add_child(_showcase_panel)
	_showcase_title = _label("", 24, GOLD)
	_showcase_title.name = "ShowcaseTitle"
	_showcase_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_showcase_title.position = Vector2(0, 12)
	_showcase_title.size = Vector2(580, 30)
	_showcase_panel.add_child(_showcase_title)
	_showcase_text = _label("", 16, TEXT)
	_showcase_text.name = "ShowcaseText"
	_showcase_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_showcase_text.position = Vector2(20, 48)
	_showcase_text.size = Vector2(540, 60)
	_showcase_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_showcase_panel.add_child(_showcase_text)


## The boat has its controls: show what was bought since the last level (once), then the tour.
func _on_boat_ready() -> void:
	# Level 3's whirlpool tip comes once the boat can move, when it is about to matter.
	# (Shown after the moments below, so the two panels never overlap.)
	_whirlpool_tip_pending = manager.level.whirlpool_intro and not manager.whirlpools.is_empty() and not _restarted_after_accident and manager.round_active and not _is_replay()
	if _whirlpool_tip_pending:
		pass
	elif _restarted_after_accident and not manager.whirlpools.is_empty():
		# After a sinking: a one-line reminder once the boat is back, after the boat's own start line
		# (deferred), so it is the one left on the status line.
		var left := lives_left()
		_on_notification.call_deferred("Keep outside the whirlpools' dashed rings  ·  %d %s left." % [left, "life" if left == 1 else "lives"], "warning")
	_showcase_queue.assign(_new_mechanics())
	_showcase_queue.append_array(manager.economy.unshown)
	manager.economy.unshown.clear()
	if _showcase_queue.is_empty():
		_after_showcase()
		return
	_showcase_active = true
	get_tree().paused = true
	_next_showcase()


## What this level adds that the player has not been shown yet (once per game session, on the first
## level that has it): each becomes a "mech:<name>" moment, the camera on it, the game paused.
func _new_mechanics() -> Array[String]:
	var level := manager.level
	var before: LevelDefinition = manager.levels[manager.level_number - 2] if manager.level_number >= 2 else null
	var found: Array[String] = []
	var wanted := {
		"air": level.air_scale < 1.0 and (before == null or before.air_scale >= 1.0),
		"whirlpool": not manager.whirlpools.is_empty() and manager.active_whirlpools().size() > 0,
		"engine": level.engine_damage,
		"dark": level.darkness > 0.0,
		"flares": level.flare_interval > 0.0,
		"night": level.darkness_end > level.darkness,
		"boost": manager.economy.has_boost,
	}
	for key: String in ["air", "whirlpool", "engine", "boost", "dark", "flares", "night"]:
		if wanted[key] and not _taught.has(key):
			_taught[key] = true
			found.append("mech:" + key)
	return found


## Texts of a mechanic moment: [title, explanation].
const MECHANIC_TEXT := {
	"air": ["LESS AIR FROM HERE ON", "Survivors hold their breath for less time: upgrades help."],
	"whirlpool": ["WATCH OUT: WHIRLPOOL!", "Touch the dashed ring and you sink back to the pier."],
	"engine": ["ROCKS DAMAGE THE ENGINE", "Each rock hit costs 25 % engine and slows the boat."],
	"boost": ["YOUR OXYGEN BOOST", "Click the tank: +15 s of air for everyone in the water."],
	"dark": ["NIGHT HAS FALLEN", "Your beam reaches less far in the dark."],
	"flares": ["DISTRESS FLARES", "A red flare shows where someone is waiting."],
	"night": ["THE NIGHT GETS DARKER", "The beam shrinks as the sky darkens: hurry."],
}


func _next_showcase() -> void:
	if _showcase_queue.is_empty():
		_end_showcase(true)
		return
	_showcase_item = _showcase_queue.pop_front()
	_showcase_time = 0.0
	if _showcase_item.begins_with("mech:"):
		var words: Array = MECHANIC_TEXT[_showcase_item.trim_prefix("mech:")]
		_showcase_panel.visible = true
		_showcase_title.text = words[0]
		_showcase_text.text = words[1]
		return
	var entry := ShopCatalog.upgrade(_showcase_item)
	# One queue entry per tier bought: with both tiers queued, the first shows tier 1, the second tier 2.
	var tier := maxi(manager.economy.level_of(_showcase_item) - _showcase_queue.count(_showcase_item), 1)
	_showcase_panel.visible = true
	match int(entry.get("kind", -1)):
		ShopCatalog.Kind.CAPACITY:
			var seats := manager.economy.starting_capacity + tier
			_showcase_title.text = "GREAT! YOU ADDED A SEAT"
			_showcase_text.text = "Your boat now carries %d survivors per trip." % seats
			_seats.highlight_seat = seats - 1
		ShopCatalog.Kind.SPEED:
			_showcase_title.text = "ENGINE AT MAX LEVEL!" if tier >= ShopCatalog.max_level(_showcase_item) else "ENGINE UPGRADED!"
			_showcase_text.text = "Your boat is now %d%% faster." % roundi(tier * boat.speed_bonus_per_level * 100.0)
			boat.process_mode = Node.PROCESS_MODE_ALWAYS
			boat.showcase_exhaust = true
		ShopCatalog.Kind.LIGHT:
			if tier >= ShopCatalog.max_level(_showcase_item):
				_showcase_title.text = "LIGHTHOUSE AT MAX POWER!"
				_showcase_text.text = "The beam cuts through the darkest night."
			else:
				_showcase_title.text = "LIGHTHOUSE POWERED UP!"
				_showcase_text.text = "The beam reaches further."
		ShopCatalog.Kind.DINGHY:
			_showcase_title.text = "RESCUE DINGHY READY!"
			_showcase_text.text = "It fetches survivors in its orange ring on its own."
		_:
			_showcase_title.text = "%s READY!" % String(entry.get("title", "UPGRADE")).to_upper()
			_showcase_text.text = String(entry.get("detail", ""))


## Steps the current moment: the camera glides in on what changed, holds, and glides back.
func _advance_showcase(delta: float) -> void:
	if not _showcase_active:
		return
	_showcase_time += delta
	var mechanic := _showcase_item.trim_prefix("mech:") if _showcase_item.begins_with("mech:") else ""
	var kind := int(ShopCatalog.upgrade(_showcase_item).get("kind", -1)) if mechanic == "" else -1
	var focus := Vector2(576, 324)
	var zoom_to := 1.0
	if mechanic != "":
		match mechanic:
			"whirlpool":
				focus = manager.active_whirlpools()[0].global_position if not manager.active_whirlpools().is_empty() else focus
				zoom_to = 1.8
			"engine":
				focus = boat.global_position.lerp(_nearest_rock_to(boat.global_position), 0.5)
				zoom_to = 1.6
			"flares":
				# Someone the beam has not found yet: that is who fires the flares.
				for person in manager.survivors:
					if person.state == Survivor.State.ACTIVE and not person.discovered:
						focus = person.global_position
						break
				zoom_to = 1.5
			"dark", "night":
				focus = lighthouse.global_position
				zoom_to = 1.5
	elif kind == ShopCatalog.Kind.SPEED or kind == ShopCatalog.Kind.CAPACITY:
		focus = boat.global_position
		zoom_to = 2.0 if kind == ShopCatalog.Kind.SPEED else 1.5
	elif kind == ShopCatalog.Kind.LIGHT:
		focus = lighthouse.global_position
		zoom_to = 1.5
	elif kind == ShopCatalog.Kind.DINGHY:
		focus = manager.dinghy.global_position
		zoom_to = 1.6
	var k := smoothstep(0.0, 0.6, _showcase_time) * (1.0 - smoothstep(SHOWCASE_SECONDS - 0.6, SHOWCASE_SECONDS, _showcase_time))
	_camera.position = Vector2(576, 324).lerp(focus, k)
	_camera.zoom = Vector2.ONE * lerpf(1.0, zoom_to, k)
	_showcase_panel.modulate.a = clampf(minf(_showcase_time / 0.3, (SHOWCASE_SECONDS - _showcase_time) / 0.3), 0.0, 1.0)
	if mechanic == "flares" and _flares != null:
		_flares.queue_redraw()
	if _showcase_time >= SHOWCASE_SECONDS:
		_finish_showcase_item()
		_next_showcase()


func _nearest_rock_to(point: Vector2) -> Vector2:
	var best := point
	var best_distance := INF
	for rock in manager.rocks:
		if rock.position.x < -1000.0:
			continue
		var distance := rock.global_position.distance_to(point)
		if distance < best_distance:
			best_distance = distance
			best = rock.global_position
	return best


func _finish_showcase_item() -> void:
	boat.showcase_exhaust = false
	boat.process_mode = Node.PROCESS_MODE_INHERIT
	boat.queue_redraw()
	_seats.highlight_seat = -1
	_seats.queue_redraw()
	_camera.position = Vector2(576, 324)
	_camera.zoom = Vector2.ONE


## Also used by tests to skip the moments. continue_level: go on to the tour afterwards.
func _end_showcase(continue_level: bool) -> void:
	_finish_showcase_item()
	_showcase_queue.clear()
	_showcase_item = ""
	_showcase_active = false
	_showcase_panel.visible = false
	get_tree().paused = _paused or _heart_freeze
	if continue_level:
		_after_showcase()


func _after_showcase() -> void:
	if _whirlpool_tip_pending and manager.round_active:
		_whirlpool_tip_pending = false
		_show_whirlpool_tip()
	if manager.level.show_tour and not _is_replay():
		_tour.show_move_hint()


func _boat_waits() -> bool:
	return manager.level != null and manager.level.boat_waits_for_mouse and not _is_replay()


## A level already won before: played again from the map (or retried after a win), it skips the
## teaching (title card, tour, mouse cue, first-sighting line, whirlpool tip) and the boat's wait.
func _is_replay() -> bool:
	return manager.level != null and int(manager.economy.best_stars.get(manager.level_number, 0)) > 0


func _reset_late_arrival() -> void:
	if _awaiting_mouse or _boat_delay >= 0.0 or _late_arrival:
		boat.global_position = manager.boat_spawn # Never left parked above the chart.
		boat.heading = PI
		boat.velocity = Vector2.ZERO
	_awaiting_mouse = false
	_boat_delay = -1.0
	_late_arrival = false
	boat.visible = true


func _on_first_mouse_move() -> void:
	_awaiting_mouse = false
	_cue.dismiss() # Remembered: the hint itself stays until it has been up its minimum time.
	if manager.level.show_progress_callout:
		_start_progress_callout()
	_boat_delay = manager.level.boat_delay_after_mouse


## Counts down the delay after the first mouse move, then sails the boat in exactly like the
## countdown arrival. Both halves stop while the game is paused or the round is over.
func _advance_late_arrival(delta: float) -> void:
	if _paused or _heart_freeze or _showcase_active or not manager.round_active:
		return
	if _boat_delay >= 0.0:
		_boat_delay -= delta
		if _boat_delay < 0.0:
			_boat_delay = -1.0
			_late_arrival = true
			_intro_elapsed = 0.0
			_apply_arrival(0.0)
			boat.visible = true
	elif _late_arrival:
		_intro_elapsed = minf(_intro_elapsed + delta, INTRO_DURATION)
		if _intro_elapsed < INTRO_DURATION:
			_apply_arrival(delta)
		else:
			_late_arrival = false
			boat.global_position = manager.boat_spawn
			boat.heading = PI
			boat.velocity = Vector2.ZERO
			boat.controls_enabled = true
			boat.queue_redraw()
			_on_notification("Your rescue boat is here. Steer with WASD or the arrow keys.", "success")
			_on_boat_ready()


## The boat is moved by this script while its player controls are off. Its speed, collision and
## handling settings are never touched; velocity is only set so the normal wake is drawn.
func _apply_arrival(delta: float) -> void:
	var progress := sin(_intro_elapsed / INTRO_DURATION * PI * 0.5) # Decelerates into the berth.
	var next := _arrival_position(progress)
	boat.velocity = (next - boat.global_position) / delta if delta > 0.0 else Vector2.ZERO
	boat.global_position = next
	boat.heading = _arrival_heading(progress)
	boat.queue_redraw()


## Bezier control points: start above the chart's top edge, then slide down the open water east
## of the reefs and bend into the berth, well clear of the reefs, the island and the dock.
func _arrival_points() -> PackedVector2Array:
	var berth := manager.boat_spawn
	return PackedVector2Array([
		Vector2(berth.x + 36.0, ARRIVAL_START_Y),
		Vector2(berth.x + 68.0, 140.0),
		Vector2(berth.x + 56.0, 262.0),
		berth,
	])


func _arrival_position(progress: float) -> Vector2:
	var points := _arrival_points()
	return points[0].bezier_interpolate(points[1], points[2], points[3], progress)


## Faces the direction of travel, then swings round to the normal start heading in the last
## moments, when the boat has all but stopped at its berth.
func _arrival_heading(progress: float) -> float:
	var points := _arrival_points()
	var travel := points[0].bezier_derivative(points[1], points[2], points[3], progress).angle()
	return lerp_angle(travel, PI, smoothstep(0.85, 1.0, progress))


func _build_cue() -> void:
	_cue = MouseCue.new()
	_cue.name = "MouseCue"
	_cue.start_delay = GO_DURATION + 0.1 # Appears once the GO! flash has cleared the same patch of sea.
	lighthouse.add_child(_cue)


func _build_countdown() -> void:
	_countdown = Control.new()
	_countdown.name = "Countdown"
	_countdown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_countdown.mouse_filter = Control.MOUSE_FILTER_IGNORE # Never a modal; the world stays visible.
	_countdown.visible = false
	_hud.add_child(_countdown)
	_countdown_caption = _label("RESCUE BEGINS IN", 16, TEAL)
	_countdown_caption.name = "CountdownCaption"
	_countdown_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_caption.size = Vector2(400, 24)
	_countdown_caption.position = COUNTDOWN_CENTER + Vector2(-200, -104)
	_countdown.add_child(_countdown_caption)
	_countdown_number = _label("3", 150, GOLD)
	_countdown_number.name = "CountdownNumber"
	_countdown_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_countdown_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_countdown_number.add_theme_constant_override("outline_size", 12)
	_countdown_number.add_theme_color_override("font_outline_color", INK)
	_countdown_number.size = Vector2(440, 220)
	_countdown_number.position = COUNTDOWN_CENTER - _countdown_number.size * 0.5
	_countdown_number.pivot_offset = _countdown_number.size * 0.5
	_countdown.add_child(_countdown_number)


## Each number pops in slightly large, settles, and dims a little before the next one.
func _update_countdown_display() -> void:
	var tick := fposmod(_intro_elapsed, 1.0)
	_countdown.visible = true
	_countdown_caption.visible = true
	_countdown_number.text = str(clampi(ceili(INTRO_DURATION - _intro_elapsed), 1, ceili(INTRO_DURATION)))
	_countdown_number.add_theme_color_override("font_color", GOLD)
	_countdown_number.scale = Vector2.ONE * lerpf(1.3, 1.0, ease(minf(tick / 0.25, 1.0), 0.35))
	_countdown_number.modulate.a = lerpf(1.0, 0.4, smoothstep(0.7, 1.0, tick))


## "GO!" appears after gameplay has already started and fades out; it never delays anything.
func _update_go_display() -> void:
	_countdown.visible = _go_remaining > 0.0
	if not _countdown.visible:
		return
	var fade := _go_remaining / GO_DURATION
	_countdown_caption.visible = false
	_countdown_number.text = "GO!"
	_countdown_number.add_theme_color_override("font_color", TEAL)
	_countdown_number.scale = Vector2.ONE * lerpf(1.35, 1.0, fade)
	_countdown_number.modulate.a = clampf(fade * 1.6, 0.0, 1.0)


## --- Levels 6-10: night, title card, flares, last signal, dinghy and the finale ---------------

## The water follows the level's darkness (and the finale's dawn); redraw only when it changed.
func _redraw_sea_if_needed() -> void:
	var target := manager.darkness
	if _finale_time >= 0.0:
		target = lerpf(_finale_from, 0.0, smoothstep(0.0, 3.0, _finale_time))
	if absf(target - _drawn_darkness) > 0.002:
		_drawn_darkness = target
		_shade_world_for_night()
		queue_redraw()


## The illustrated rocks, harbor and island darken with the sea at night (the beam does not), so the
## light still stands out and the chart reads as one picture.
func _shade_world_for_night() -> void:
	var shade := Color.WHITE.lerp(NIGHT_OBJECTS, _drawn_darkness * NIGHT_TINT)
	$World/Rocks.modulate = shade
	harbor.modulate = Color.WHITE.lerp(shade, 0.6)
	lighthouse.art_tint = shade
	# Whirlpools darken less than the rocks: they must stay readable without the beam.
	manager.whirlpool_root.modulate = Color.WHITE.lerp(shade, 0.45)


func _build_title_card() -> void:
	_title_card = _panel_at(Rect2(256, 468, 640, 84), PANEL)
	_title_card.name = "LevelTitleCard"
	var border := _style(Color(OVERLAY, 0.9), GOLD, 10)
	border.set_border_width_all(2)
	_title_card.add_theme_stylebox_override("panel", border)
	_title_card.visible = false
	_hud.add_child(_title_card)
	_title_heading = _label("", 21, GOLD)
	_title_heading.name = "TitleHeading"
	_title_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_heading.position = Vector2(0, 10)
	_title_heading.size = Vector2(640, 28)
	_title_card.add_child(_title_heading)
	_title_text = _label("", 15, TEXT)
	_title_text.name = "TitleText"
	_title_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_text.position = Vector2(16, 42)
	_title_text.size = Vector2(608, 36)
	_title_card.add_child(_title_text)


## Levels with an opening line show it under the countdown; it stays a moment after GO, then fades.
func _show_title_card() -> void:
	if manager.level == null or manager.level.intro_text == "" or _is_replay():
		_title_time = -1.0
		_title_card.visible = false
		return
	_title_heading.text = "LEVEL %d  ·  %s" % [manager.level_number, _level_title()]
	_title_text.text = manager.level.intro_text
	_title_time = 0.0
	_title_card.visible = true
	_title_card.modulate.a = 1.0


func _advance_title_card(delta: float) -> void:
	if _title_time < 0.0:
		return
	if _intro_active:
		_title_card.modulate.a = 1.0
		return
	if _showcase_active:
		# A new-upgrade moment uses the same spot after GO: the card waits, hidden, until it is
		# over, then holds and fades as usual once play starts. The two never overlap.
		_title_card.modulate.a = 0.0
		return
	if not _paused:
		_title_time += delta
	# Once play has started it is see-through, so a survivor under it is never fully hidden.
	_title_card.modulate.a = 0.8 * clampf(1.0 - (_title_time - TITLE_HOLD_SECONDS) / TITLE_FADE_SECONDS, 0.0, 1.0)
	if _title_time >= TITLE_HOLD_SECONDS + TITLE_FADE_SECONDS:
		_title_time = -1.0
		_title_card.visible = false


func _on_last_signal_raised(_survivor: Survivor) -> void:
	_show_banner("ONE LAST SIGNAL!   Someone is still out there.", true)


func _on_dinghy_delivered(_survivor: Survivor) -> void:
	_float_text_at("Safe! The dinghy is back.", HudIcons.GOLD, manager.dinghy.global_position)


## The lit survivor under the pointer, if the dinghy could be sent to someone there.
func _dinghy_target_at(point: Vector2) -> Survivor:
	if manager.dinghy == null or not manager.dinghy.enabled or not manager.round_active:
		return null
	var best: Survivor = null
	var closest := DINGHY_CLICK_RADIUS
	for survivor in manager.survivors:
		if survivor.state != Survivor.State.ACTIVE or not survivor.discovered:
			continue
		var distance := survivor.global_position.distance_to(point)
		if distance <= closest:
			closest = distance
			best = survivor
	return best


## A left click on a lit survivor sends the dinghy, or says why it cannot go.
func _try_send_dinghy(point: Vector2) -> bool:
	if _paused or _heart_freeze or _showcase_active or _intro_active:
		return false
	var target := _dinghy_target_at(point)
	if target == null:
		return false
	match manager.dinghy_refusal(target):
		"":
			manager.dispatch_dinghy(target)
		"busy":
			_on_notification("The dinghy is already out. Wait until it is back at the harbor.", "warning")
		"range":
			_on_notification("Too far for the dinghy: it only reaches the orange ring around the harbor.", "warning")
		_:
			return false
	return true


## The bottom bar explains the dinghy while the pointer rests on a lit survivor.
func _dinghy_hint() -> String:
	var target := _dinghy_target_at(get_global_mouse_position())
	if target == null:
		return ""
	match manager.dinghy_refusal(target):
		"":
			return "Click to send the dinghy  ·  survivor %02d  ·  air left %s" % [target.survivor_id, target.air_text()]
		"busy":
			return "The dinghy is out  ·  it takes one survivor at a time"
		"range":
			return "Survivor %02d is beyond the dinghy's reach  ·  fetch them with your boat" % target.survivor_id
	return ""


func _float_text_at(text: String, color: Color, where: Vector2) -> void:
	var bubble := FloatingText.new(text, color)
	# Half its widest (it pops in a quarter larger), so all of it stays inside the chart.
	var half := FloatingText.life_rect(text, Vector2.ZERO).size.x * 0.5
	bubble.position = where + Vector2(0, -40)
	bubble.position.x = clampf(bubble.position.x, 30.0 + half, 1122.0 - half)
	$World.add_child(bubble)


func _build_finale_panel() -> void:
	_finale_panel = Control.new()
	_finale_panel.name = "FinalePanel"
	_finale_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_finale_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_finale_panel.visible = false
	_hud.add_child(_finale_panel)
	var title := _label("DAWN BREAKS", 64, GOLD)
	title.name = "FinaleTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", INK)
	title.position = Vector2(0, 180)
	title.size = Vector2(1152, 80)
	_finale_panel.add_child(title)
	var line := _label("The longest night is over. The last light held.", 20, TEXT)
	line.name = "FinaleText"
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.add_theme_constant_override("outline_size", 6)
	line.add_theme_color_override("font_outline_color", INK)
	line.position = Vector2(0, 268)
	line.size = Vector2(1152, 30)
	_finale_panel.add_child(line)


## After the last delivery of Level 10: the night lifts, the beam sweeps once round the whole sea
## and "DAWN BREAKS" rises, then the campaign summary. About five seconds, no input needed.
func _start_finale() -> void:
	# The stage belongs to the dawn: no leftover banner or title card.
	_banner_time = 0.0
	_banner_queue.clear()
	_banner.visible = false
	_title_time = -1.0
	_title_card.visible = false
	_finale_time = 0.0
	_finale_from = manager.darkness
	_finale_angle = lighthouse.beam_angle
	_finale_panel.visible = true
	_finale_panel.modulate.a = 0.0


func _advance_finale(delta: float) -> void:
	if _finale_time < 0.0:
		return
	_finale_time += delta
	var night := lerpf(_finale_from, 0.0, smoothstep(0.0, 3.0, _finale_time))
	lighthouse.set_darkness(night)
	lighthouse.beam_angle = _finale_angle + TAU * smoothstep(0.0, 3.6, _finale_time)
	lighthouse.queue_redraw()
	_dawn = smoothstep(0.8, 3.4, _finale_time)
	_finale_panel.modulate.a = clampf((_finale_time - 1.2) / 0.8, 0.0, 1.0)
	queue_redraw()
	if _finale_time >= FINALE_SECONDS:
		_finish_finale()


## Also used by tests to skip the animation.
func _finish_finale() -> void:
	if _finale_time < 0.0:
		return
	_finale_time = -1.0
	_finale_panel.visible = false
	_show_campaign_complete()


## Leaves the dawn look behind (a new level, the map, a restart).
func _stop_finale() -> void:
	_finale_time = -1.0
	_dawn = 0.0
	if _finale_panel != null:
		_finale_panel.visible = false
	queue_redraw()


func _open_menu(width: float = MENU_WIDTH) -> void:
	_clear_menu()
	_menu = Control.new()
	_menu.name = "RoundMenu"
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud.add_child(_menu)
	_menu.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# The menu designs dim the game with a dark shade and float a grey panel over it.
	var shade := ColorRect.new()
	shade.color = GameArt.SHADE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(shade)
	# A fresh copy of the screen (game and shade) for the glass panel to blur. A child of the shade,
	# so it is taken right after the shade is drawn and the menu keeps its two children.
	var backdrop := BackBufferCopy.new()
	backdrop.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	shade.add_child(backdrop)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel", GameArt.panel_style())
	panel.material = GameArt.glass_material()
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)
	_menu_box = VBoxContainer.new()
	_menu_box.add_theme_constant_override("separation", 14)
	margin.add_child(_menu_box)


func _clear_menu() -> void:
	_in_shop = false
	_shop_tour = ShopTour.OFF
	_shop_spot = null
	_shop_back = null
	_shop_feedback = null
	_shop_widgets.clear()
	_continue_button = null
	_bank_label = null
	if is_instance_valid(_menu):
		_menu.hide()
		_menu.queue_free()
	_menu = null


func _add_menu_label(content: String, font_size: int, color: Color) -> Label:
	var label := _label(content, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu_box.add_child(label)
	return label


func _label(content: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## The SHOP button stands out from the others once the shop is open: bigger gold letters in a
## gold-rimmed, warmer pill.
func _make_shop_button(button: Button) -> void:
	if not manager.shop_unlocked():
		return
	button.add_theme_font_size_override("font_size", 19)
	button.add_theme_color_override("font_color", GOLD)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	var fill := GameArt.BUTTON_FILL.lerp(Color(GOLD, 1.0), 0.18)
	var normal := _style(fill, GOLD, GameArt.BUTTON_RADIUS)
	normal.set_border_width_all(2)
	button.add_theme_stylebox_override("normal", normal)
	var hover := _style(fill.lightened(0.15), Color.WHITE, GameArt.BUTTON_RADIUS)
	hover.set_border_width_all(2)
	button.add_theme_stylebox_override("hover", hover)


func _button(content: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = content
	button.custom_minimum_size.y = 44
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", GameArt.LIGHT)
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_focus_color", Color.WHITE)
	button.add_theme_color_override("font_disabled_color", Color(GameArt.LIGHT, 0.4))
	# Botton-Template.png: a dark pill with a thin light-grey rim.
	button.add_theme_stylebox_override("normal", _style(GameArt.BUTTON_FILL, GameArt.BUTTON_BORDER, GameArt.BUTTON_RADIUS))
	button.add_theme_stylebox_override("hover", _style(GameArt.BUTTON_FILL.lightened(0.12), GameArt.LIGHT, GameArt.BUTTON_RADIUS))
	button.add_theme_stylebox_override("pressed", _style(GameArt.BUTTON_FILL.darkened(0.25), GameArt.LIGHT, GameArt.BUTTON_RADIUS))
	var focus := _style(Color(0, 0, 0, 0), GameArt.STAR_YELLOW, GameArt.BUTTON_RADIUS)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("disabled", _style(Color(GameArt.BUTTON_FILL, 0.6), Color(GameArt.BUTTON_BORDER, 0.35), GameArt.BUTTON_RADIUS))
	button.pressed.connect(callback)
	return button


## The bundled UI font has no arrow glyphs and Web builds have no system fonts to fall
## back on, so "←" and "→" would render as missing-glyph boxes there. Draw them instead.
func _add_button_arrow(button: Button, points_right: bool) -> void:
	if not _arrow_textures.has(points_right):
		var image := Image.new()
		if image.load_svg_from_string(ARROW_SVG, 1.5) != OK:
			return # No arrow is better than a broken one; the button text still works.
		if not points_right:
			image.flip_x()
		_arrow_textures[points_right] = ImageTexture.create_from_image(image)
	button.icon = _arrow_textures[points_right]
	button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT if points_right else HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_color_override("icon_%s_color" % state, TEXT)


## The call to action (Launch Rescue, the next level, the newly opened shop): the design's pill,
## filled with the star yellow.
func _emphasize_button(button: Button) -> void:
	button.custom_minimum_size.y = 50
	button.add_theme_font_size_override("font_size", 17)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color8(28, 27, 19))
	for state in ["normal", "hover", "pressed"]:
		var fill := GameArt.STAR_YELLOW if state == "normal" else (GameArt.STAR_YELLOW.lightened(0.18) if state == "hover" else GameArt.STAR_YELLOW.darkened(0.15))
		var style := _style(fill, GameArt.LIGHT if state == "hover" else GameArt.STAR_YELLOW.lightened(0.3), GameArt.BUTTON_RADIUS)
		style.set_border_width_all(2 if state == "hover" else 1)
		button.add_theme_stylebox_override(state, style)
	var focus := _style(Color(0, 0, 0, 0), Color.WHITE, GameArt.BUTTON_RADIUS)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)


func _panel_at(rect: Rect2, color: Color) -> Panel:
	var panel := Panel.new()
	panel.position = rect.position
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _style(color, GameArt.PANEL_BORDER, GameArt.PANEL_RADIUS))
	if color.a < 1.0:
		panel.material = GameArt.glass_material()
	return panel


func _style(background: Color, border: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	return style


## Tutorial pictograms from the design: the drowning person (the mission), the lighthouse and its
## beam, the boat at the harbor ring, and the star.
class TutorialIcon extends Control:
	var kind: int = 0

	func _init(icon_kind: int) -> void:
		kind = icon_kind
		custom_minimum_size = Vector2(56, 56)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := Vector2(28, 28)
		match kind:
			0: # The mission: someone in the water.
				GameArt.draw_centered(self, GameArt.SURVIVOR, c, 50.0)
			1: # The lighthouse and its beam.
				draw_texture_rect(GameArt.BEAMS[1], Rect2(Vector2(22, 8), Vector2(34, 30)), false)
				GameArt.draw_centered(self, GameArt.TOWER, Vector2(20, 26), 48.0)
			2: # The boat in the harbor ring.
				GameArt.draw_centered(self, GameArt.HARBOR_RING, c + Vector2(4, 0), 50.0)
				GameArt.draw_centered(self, GameArt.BOATS[0], c, 16.0)
			3: # Upgrades: a star.
				GameArt.draw_centered(self, GameArt.STAR_BIG, c, 46.0)
