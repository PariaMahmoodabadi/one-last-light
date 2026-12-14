class_name TourOverlay
extends Node2D
## Level 1 guided tour, drawn in screen space just under the HUD. Two independent parts:
## - the movement hint: the screen dims except a spotlight on the boat, and a panel above the
##   boat shows the WASD and arrow keys until the player first steers, and for at least
##   MIN_MOVE_SECONDS (an earlier steer is remembered; steering itself is never held back);
## - the E prompt: a small key-cap bubble above the boat ("pick up" / "drop off").
## Both go below the boat instead when there is no room above it or when they would cover one of
## the keep_out rects main hands over every frame (HUD panels drawn over this layer, such as the gold
## banner, and survivors' air readouts). Neither takes input. advance() is public so tests can step
## it by hand.

const DIM := Color(0.03, 0.03, 0.035, 0.66)
const PANEL_BG := Color(0.13, 0.13, 0.13, 0.92)
const PANEL_BORDER := Color("7fe0cc")
const KEY_BG := Color8(42, 42, 42)
const KEY_BORDER := Color("e4ece8")
const GOLD := Color("ffda92")
const TEXT := Color("e4ece8")
const MUTED := Color("b8cdd2")
const SEA := Rect2(24, 116, 1104, 452)
const SPOT_RADIUS := 62.0
const MOVE_PANEL := Vector2(330, 128)
const PROMPT_PANEL := Vector2(300, 46)
## Gap between the boat and each panel: the movement panel clears the spotlight ring.
const MOVE_LIFT := SPOT_RADIUS + 10.0
const PROMPT_LIFT := 30.0
## Space kept between a panel and anything in keep_out it is moved past.
const KEEP_OUT_GAP := 6.0
## When no spot is clear, a pixel under a HUD panel counts this much more than a pixel of a readout:
## the HUD panel would hide this panel's own title, so going under one is only the very last resort.
const HUD_WEIGHT := 1000.0
const FADE_IN := 0.45
const FADE_OUT := 0.35
## The movement hint stays at least this long after it appears, even if the player steers at once.
const MIN_MOVE_SECONDS := 5.0

var boat: Node2D
## Movement hint: 0 = hidden, fades towards 1 while shown.
var move_alpha: float = 0.0
var move_showing: bool = false
## Seconds the movement hint has been up (counted in advance(), so not while the tour is paused).
var move_shown_seconds: float = 0.0
## The player has steered; the hint goes as soon as it has been up MIN_MOVE_SECONDS.
var move_done: bool = false
var prompt_text: String = ""
var prompt_alpha: float = 0.0
## Screen rects the panels must not cover; main refreshes them every frame.
var keep_out: Array[Rect2] = []
## The HUD panels among keep_out (drawn over this layer: the banner, the callout, the title card).
var hud_rects: Array[Rect2] = []
var _shown_prompt: String = ""
var _time: float = 0.0
## Once the movement panel has had to go below the boat it stays there until the hint is gone, so it
## never jumps back while it is being read (for example when the banner it made room for fades).
var _move_below: bool = false


func _ready() -> void:
	set_process(false)


func show_move_hint() -> void:
	move_showing = true
	move_shown_seconds = 0.0
	move_done = false
	_move_below = false
	queue_redraw()


## The player has steered. Remembered, so it never has to be repeated: the hint fades out now if it
## has been up MIN_MOVE_SECONDS, otherwise as soon as it has.
func dismiss_move_hint() -> void:
	if not move_showing:
		return
	move_done = true
	if move_shown_seconds >= MIN_MOVE_SECONDS:
		move_showing = false


func is_move_hint_visible() -> bool:
	return move_showing or move_alpha > 0.0


## Empty text hides the prompt (with a short fade).
func set_prompt(text: String) -> void:
	prompt_text = text
	if text != "":
		_shown_prompt = text


func clear() -> void:
	move_showing = false
	move_alpha = 0.0
	move_shown_seconds = 0.0
	move_done = false
	prompt_text = ""
	prompt_alpha = 0.0
	_shown_prompt = ""
	_move_below = false
	queue_redraw()


func advance(delta: float) -> void:
	_time += delta
	if move_showing:
		move_shown_seconds += delta
		_update_move_side()
		if move_done and move_shown_seconds >= MIN_MOVE_SECONDS:
			move_showing = false
	move_alpha = move_toward(move_alpha, 1.0 if move_showing else 0.0, delta / (FADE_IN if move_showing else FADE_OUT))
	prompt_alpha = move_toward(prompt_alpha, 1.0 if prompt_text != "" else 0.0, delta / 0.2)
	queue_redraw()


func _draw() -> void:
	if not is_instance_valid(boat):
		return
	var at := boat.global_position
	if move_alpha > 0.0:
		_draw_move_hint(at, move_alpha)
	if prompt_alpha > 0.0 and _shown_prompt != "":
		_draw_prompt(at, prompt_alpha)


## Where the movement panel is drawn for the boat's current position (screen coordinates).
func move_panel_rect() -> Rect2:
	return _panel_rect(boat.global_position, MOVE_PANEL, MOVE_LIFT, _move_below)


## Where the E prompt is drawn for the boat's current position (screen coordinates).
func prompt_rect() -> Rect2:
	return _panel_rect(boat.global_position, PROMPT_PANEL, PROMPT_LIFT)


func is_move_panel_below() -> bool:
	return _move_below


func _update_move_side() -> void:
	if not _move_below and is_instance_valid(boat):
		_move_below = move_panel_rect().position.y > boat.global_position.y


## A panel goes above the boat, lift pixels clear of it. It goes below instead when there is no room
## above, when the space above would cover a keep_out rect, or when prefer_below asks for it; below,
## it is moved further down past any keep_out rect it would still cover. If there is no clear spot
## below either, it takes whichever side (above, or below at the plain lift) hides the least, among
## those that fit on the chart: never a HUD panel if the other side only covers a readout, otherwise
## the smaller area; a tie goes to the side prefer_below asks for.
func _panel_rect(at: Vector2, panel_size: Vector2, lift: float, prefer_below: bool = false) -> Rect2:
	var left := clampf(at.x - panel_size.x * 0.5, SEA.position.x + 8, SEA.end.x - panel_size.x - 8)
	var above := Rect2(Vector2(left, at.y - lift - panel_size.y), panel_size)
	var above_fits := above.position.y >= SEA.position.y + 8
	if above_fits and not prefer_below and _covering(above) == null:
		return above
	var below := Rect2(Vector2(left, at.y + lift), panel_size)
	for _step in range(keep_out.size()):
		var hit: Variant = _covering(below)
		if hit == null:
			break
		var blocker: Rect2 = hit
		below.position.y = blocker.end.y + KEEP_OUT_GAP
	if below.end.y <= SEA.end.y - 8 and _covering(below) == null:
		return below
	var plain_below := Rect2(Vector2(left, at.y + lift), panel_size)
	if not above_fits:
		return plain_below
	if plain_below.end.y > SEA.end.y - 8:
		return above
	var cover_above := _hidden_area(above)
	var cover_below := _hidden_area(plain_below)
	if cover_below < cover_above or (prefer_below and cover_below == cover_above):
		return plain_below
	return above


## What box would hide where no spot is clear: the area of keep_out it covers, in square pixels,
## each pixel under a HUD panel counted HUD_WEIGHT times.
func _hidden_area(box: Rect2) -> float:
	return _covered_area(box, keep_out) + _covered_area(box, hud_rects) * (HUD_WEIGHT - 1.0)


## How much of rects box would cover, in square pixels.
func _covered_area(box: Rect2, rects: Array[Rect2]) -> float:
	var area := 0.0
	for rect in rects:
		area += box.intersection(rect).get_area()
	return area


## The first keep_out rect that box would cover, or null.
func _covering(box: Rect2) -> Variant:
	for rect in keep_out:
		if box.intersects(rect):
			return rect
	return null


func _draw_move_hint(at: Vector2, alpha: float) -> void:
	# Dim everything except a soft spotlight around the boat: one very wide ring whose inner edge
	# is the spotlight, plus a thin feathered ring.
	var width := 2600.0
	draw_arc(at, SPOT_RADIUS + width * 0.5, 0.0, TAU, 96, Color(DIM, DIM.a * alpha), width, true)
	draw_arc(at, SPOT_RADIUS - 6.0, 0.0, TAU, 96, Color(DIM, DIM.a * alpha * 0.45), 12.0, true)
	var pulse := 0.5 + 0.5 * sin(_time * 4.0)
	draw_arc(at, SPOT_RADIUS - 2.0, 0.0, TAU, 64, Color(PANEL_BORDER, alpha * (0.45 + 0.4 * pulse)), 2.0, true)

	var box := _panel_rect(at, MOVE_PANEL, MOVE_LIFT, _move_below)
	_draw_panel(box, alpha)
	var font := ThemeDB.fallback_font
	draw_string(font, box.position + Vector2(0, 26), "MOVE YOUR BOAT", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 18, Color(GOLD, alpha))
	# WASD cluster on the left, arrow keys on the right, "or" between them.
	var key := 24.0
	var gap := 4.0
	var left := box.position + Vector2(box.size.x * 0.27, 44)
	var right := box.position + Vector2(box.size.x * 0.73, 44)
	var bounce := Vector2(0, -2.0 * pulse)
	_draw_key(left + Vector2(-key * 0.5, 0) + bounce, key, "W", alpha)
	_draw_key(left + Vector2(-key * 1.5 - gap, key + gap), key, "A", alpha)
	_draw_key(left + Vector2(-key * 0.5, key + gap), key, "S", alpha)
	_draw_key(left + Vector2(key * 0.5 + gap, key + gap), key, "D", alpha)
	_draw_key(right + Vector2(-key * 0.5, 0) + bounce, key, "", alpha, -PI * 0.5)
	_draw_key(right + Vector2(-key * 1.5 - gap, key + gap), key, "", alpha, PI)
	_draw_key(right + Vector2(-key * 0.5, key + gap), key, "", alpha, PI * 0.5)
	_draw_key(right + Vector2(key * 0.5 + gap, key + gap), key, "", alpha, 0.0)
	draw_string(font, Vector2(box.position.x, left.y + key + 6), "or", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 13, Color(MUTED, alpha))
	draw_string(font, box.position + Vector2(0, box.size.y - 12), "Use WASD or the arrow keys to steer.", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 12, Color(MUTED, alpha))


func _draw_prompt(at: Vector2, alpha: float) -> void:
	var box := _panel_rect(at, PROMPT_PANEL, PROMPT_LIFT)
	_draw_panel(box, alpha)
	var key := 28.0
	var wide := 54.0 # The Shift key is drawn wide, like on a keyboard.
	var key_pos := box.position + Vector2(10, (box.size.y - key) * 0.5)
	var pulse := 0.5 + 0.5 * sin(_time * 5.0)
	_draw_key(key_pos, key, "SHIFT", alpha, NAN, Color(GOLD, alpha * (0.6 + 0.4 * pulse)), wide)
	draw_string(ThemeDB.fallback_font, Vector2(key_pos.x + wide + 10, box.position.y + box.size.y * 0.5 + 5), _shown_prompt,
		HORIZONTAL_ALIGNMENT_LEFT, box.size.x - wide - 30, 14, Color(TEXT, alpha))


func _draw_panel(box: Rect2, alpha: float) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(PANEL_BG, PANEL_BG.a * alpha)
	style.border_color = Color(PANEL_BORDER, alpha * 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	draw_style_box(style, box)


## A key cap. With an arrow angle it draws an arrow instead of a letter (the bundled font has no
## arrow glyphs, so they are drawn as triangles).
func _draw_key(top_left: Vector2, key: float, letter: String, alpha: float, arrow_angle: float = NAN, border: Color = Color(0, 0, 0, 0), width: float = 0.0) -> void:
	if width <= 0.0:
		width = key
	var style := StyleBoxFlat.new()
	style.bg_color = Color(KEY_BG, alpha)
	style.border_color = border if border.a > 0.0 else Color(KEY_BORDER, alpha * 0.85)
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.border_width_bottom = 4
	draw_style_box(style, Rect2(top_left, Vector2(width, key)))
	var center := top_left + Vector2(width * 0.5, key * 0.5 - 1.0)
	if not is_nan(arrow_angle):
		var tri := PackedVector2Array([Vector2(6, 0), Vector2(-4, -5.5), Vector2(-4, 5.5)])
		var rotated := PackedVector2Array()
		for point in tri:
			rotated.append(center + point.rotated(arrow_angle))
		draw_colored_polygon(rotated, Color(TEXT, alpha))
	elif letter != "":
		draw_string(ThemeDB.fallback_font, Vector2(top_left.x, center.y + 5), letter, HORIZONTAL_ALIGNMENT_CENTER, width, 12 if letter.length() > 1 else 14, Color(TEXT, alpha))
