class_name BoostButton
extends Control
## Level HUD: the armed Oxygen Boost. Click to use it. It shakes and shows a hint every time a
## survivor's heart turns red, until it is used. While nobody is in the water it is greyed out and
## a click does nothing (set_usable).
##
## The hint bubble normally sits to the right of the button. main hands over keep_out (the AIR
## readouts of survivors in view, HUD panels that are up) before each nudge(); if the bubble would
## cover one of them, it sits lower beside the button or above it instead, whichever covers nothing
## (or least), and stays there for the rest of that hint.

signal activated
## The "+" was clicked while the boost is not added to this level yet (see armed).
signal add_requested

const SIZE := Vector2(76, 86)
const USABLE_TIP := "Oxygen Boost: +15 s for everyone in the water"
const WAITING_TIP := "Oxygen Boost: nobody is in the water right now. It is kept for later."
## Greyed and faded while it cannot be used.
const WAITING_TINT := Color(0.62, 0.66, 0.68, 0.5)
const HINT_SIZE := Vector2(250, 58)
## Top-left corners for the hint bubble, in the button's own coordinates, best first: beside the
## button (its usual place), beside it but lower (still pointing at the button, above the chart's
## bottom edge), then above the button pointing down at it.
const HINT_SPOTS: Array[Vector2] = [Vector2(86, 10), Vector2(86, 52), Vector2(0, -68)]

## False while nobody is in the water: drawn greyed out, and a click does not activate it.
var usable: bool = true
## False: the boost is not added to this level yet. The button shows the charges left and a "+";
## a click asks to add one (add_requested). True: it is added and a click uses it (activated).
var armed: bool = true
## Charges left in the pack, shown while not armed.
var charges: int = 0
const ADD_TIP := "Oxygen Boost: click + to add it to this level"
var _shake: float = 0.0
var _hint: float = 0.0
var _time: float = 0.0
## Rects in global coordinates the hint should not cover (set by main before nudge()).
var keep_out: Array[Rect2] = []
## Index into HINT_SPOTS for the hint being shown.
var _hint_spot: int = 0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tooltip_text = USABLE_TIP


## Greys the button out (and lets clicks do nothing) while there is nobody to give the air to.
func set_usable(value: bool) -> void:
	if not armed:
		value = true # Adding a charge is always possible; only using it needs someone in the water.
	if usable == value:
		return
	usable = value
	self_modulate = Color.WHITE if usable else WAITING_TINT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if usable else Control.CURSOR_ARROW
	tooltip_text = USABLE_TIP if usable else WAITING_TIP
	if not usable: # A hint to click it would now be wrong.
		_shake = 0.0
		_hint = 0.0
	queue_redraw()


## Switches between "+ to add" (armed false) and "+15 s to use" (armed true).
func set_state(is_armed: bool, left: int) -> void:
	if armed == is_armed and charges == left:
		return
	armed = is_armed
	charges = left
	if not armed:
		usable = true
		self_modulate = Color.WHITE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tooltip_text = ADD_TIP
	else:
		tooltip_text = USABLE_TIP if usable else WAITING_TIP
	queue_redraw()


## The headline of the hint: why the player should use the boost now.
var _hint_title := "Someone is running out of air!"
## Seconds the gold rim keeps blinking after a nudge.
var _blink: float = 0.0


## Shakes, blinks and shows the hint. seconds > 0: someone is down to that much air (30 s, 15 s).
func nudge(seconds: int = 0) -> void:
	_shake = 1.2
	_hint = 4.5
	_blink = 4.0
	_hint_title = "Under %d s of air!" % seconds if seconds > 0 else "Someone is running out of air!"
	_hint_spot = _best_hint_spot()
	queue_redraw()


## The hint bubble, in global coordinates: where it is drawn while hint_visible().
func hint_rect() -> Rect2:
	return Rect2(global_position + HINT_SPOTS[_hint_spot], HINT_SIZE)


## The first spot whose bubble covers nothing in keep_out; if every spot covers something, the one
## that covers the least.
func _best_hint_spot() -> int:
	var best := 0
	var best_cover := INF
	for index in range(HINT_SPOTS.size()):
		var box := Rect2(global_position + HINT_SPOTS[index], HINT_SIZE)
		var cover := 0.0
		for rect in keep_out:
			cover += box.intersection(rect).get_area()
		if cover < best_cover:
			best = index
			best_cover = cover
		if cover == 0.0:
			break
	return best


func is_shaking() -> bool:
	return _shake > 0.0


func hint_visible() -> bool:
	return _hint > 0.0


func advance(delta: float) -> void:
	_time += delta
	_shake = maxf(_shake - delta, 0.0)
	_hint = maxf(_hint - delta, 0.0)
	_blink = maxf(_blink - delta, 0.0)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if not armed:
			add_requested.emit()
		elif usable:
			activated.emit()


func _draw() -> void:
	var offset := Vector2(sin(_time * 55.0) * 5.0 * minf(_shake, 1.0), 0)
	var rotation_now := sin(_time * 40.0) * 0.12 * minf(_shake, 1.0)
	draw_set_transform(SIZE * 0.5 + offset, rotation_now, Vector2.ONE)
	# The design's card: dark grey with a light rim (gold while it shakes), Oxygen-Tank.png on it.
	var blinking := _blink > 0.0 and fmod(_time, 0.5) < 0.3
	var panel := GameArt.style(Color(GameArt.CARD_FILL, 0.95), HudIcons.GOLD if _shake > 0.0 or blinking else GameArt.LIGHT, 12, 3 if blinking else 2)
	if blinking:
		draw_style_box(GameArt.style(Color(HudIcons.GOLD, 0.25), Color(HudIcons.GOLD, 0.0), 16, 0), Rect2(-SIZE * 0.5 - Vector2(6, 6), SIZE + Vector2(12, 12)))
	draw_style_box(panel, Rect2(-SIZE * 0.5, SIZE))
	HudIcons.oxygen_tank(self, Vector2(0, -9), 48.0, HudIcons.TEAL)
	if armed:
		draw_string(ThemeDB.fallback_font, Vector2(-SIZE.x * 0.5, 34), "+15 s", HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 15, HudIcons.GOLD)
	else:
		# Not added yet: how many charges are left, and a gold "+" in the corner to add one.
		draw_string(ThemeDB.fallback_font, Vector2(-SIZE.x * 0.5, 34), "%d LEFT" % charges, HORIZONTAL_ALIGNMENT_CENTER, SIZE.x, 14, HudIcons.TEXT)
		var corner := Vector2(SIZE.x * 0.5 - 4, -SIZE.y * 0.5 + 4)
		var pulse := 1.0 + 0.08 * sin(_time * 5.0)
		draw_circle(corner, 13.0 * pulse, HudIcons.GOLD)
		draw_circle(corner, 13.0 * pulse, Color(0.1, 0.1, 0.1), false, 2.0)
		draw_rect(Rect2(corner - Vector2(7, 1.75), Vector2(14, 3.5)), Color(0.1, 0.1, 0.1))
		draw_rect(Rect2(corner - Vector2(1.75, 7), Vector2(3.5, 14)), Color(0.1, 0.1, 0.1))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _hint > 0.0:
		var alpha := clampf(_hint / 0.5, 0.0, 1.0)
		var box := Rect2(HINT_SPOTS[_hint_spot], HINT_SIZE)
		var bubble := StyleBoxFlat.new()
		bubble.bg_color = Color(0.12, 0.12, 0.12, 0.94 * alpha)
		bubble.border_color = Color(HudIcons.GOLD, alpha)
		bubble.set_border_width_all(2)
		bubble.set_corner_radius_all(10)
		draw_style_box(bubble, box)
		draw_colored_polygon(_hint_tail(box), Color(HudIcons.GOLD, alpha))
		draw_string(ThemeDB.fallback_font, box.position + Vector2(0, 24), _hint_title, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 14, Color(HudIcons.GOLD, alpha))
		var action := "Click to give everyone +15 s" if armed else "Click + then use your Oxygen Boost"
		draw_string(ThemeDB.fallback_font, box.position + Vector2(0, 44), action, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, Color(HudIcons.TEXT, alpha))


## The bubble's little pointer at the button: from its left side when it sits beside the button,
## from its bottom edge when it sits above.
func _hint_tail(box: Rect2) -> PackedVector2Array:
	if box.position.x >= SIZE.x:
		var y := box.position.y
		return PackedVector2Array([Vector2(box.position.x, y + 20), Vector2(box.position.x - 8, y + 28), Vector2(box.position.x, y + 36)])
	var x := SIZE.x * 0.5
	return PackedVector2Array([Vector2(x - 8, box.end.y), Vector2(x, box.end.y + 8), Vector2(x + 8, box.end.y)])
