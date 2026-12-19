class_name ShopSpotlight
extends Control
## Drawn over the shop panel: the spotlight of the first-visit shop tour and a short celebration
## for every purchase. It decides nothing; main.gd runs the tour's steps and the manager sells.
## - focus_on(target, dimmed): a soft gold outline pulses around `target`. Dimmed, the rest of the
##   screen darkens, the spotlight glides over from its last target, and the overlay swallows every
##   click (MOUSE_FILTER_STOP), so nothing behind it can be bought or left by accident.
## - show_tip(panel): a tooltip panel beside the target (right, else left, else under or over it),
##   sliding in with a fade and a pointer towards the target.
## - celebrate(target, text, anchor): a gold wash, a ring and sparks, and "BOAT CAPACITY LEVEL 1!"
##   stamped on the card, over `anchor` (the card's name and tier, which the stamp repeats) so the
##   new effect lines, the next price and the button stay readable. A new purchase on the same card
##   replaces that card's stamp (one stamp per card).
## Only the tooltip's own buttons take input. Everything else is drawing.

const DIM := Color(0.02, 0.02, 0.025, 0.52)
const GOLD := Color("ffda92")
const TEAL := Color("7fe0cc")
const INK := Color("0d1c29")
const TIP_FILL := Color(0.14, 0.14, 0.14, 0.97)
const PAD := 8.0
const RADIUS := 12.0
const FADE_SECONDS := 0.25
const GLIDE_SECONDS := 0.4
const PULSE_SECONDS := 1.6
const TIP_GAP := 18.0
const TIP_RISE := 10.0
const EDGE := 16.0
const POINTER := 9.0
const BURST_SECONDS := 1.0
## How long the "... LEVEL 1!" stamp stays on the bought card. Long enough to read; it lets every
## click through and sits on that card only, so the shop stays usable meanwhile.
const BANNER_SECONDS := 5.0
const SPARKS := 12
const STAMP_FONT_SIZE := 20

var target: Control
var dimmed: bool = false
var tip: Control
var _dim_alpha: float = 0.0
var _outline_alpha: float = 0.0
var _hole := Rect2()
var _glide_from := Rect2()
var _glide: float = 1.0
var _tip_alpha: float = 0.0
enum Side { RIGHT, LEFT, BELOW, ABOVE }
var _tip_side: int = Side.RIGHT
var _time: float = 0.0
## One per purchase: {rect, t, label}.
var _bursts: Array[Dictionary] = []


func _init() -> void:
	name = "ShopSpotlight"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Moves the spotlight to `new_target`. From an earlier target it glides; the first one appears in place.
func focus_on(new_target: Control, dim: bool) -> void:
	var had_target := is_instance_valid(target)
	_glide_from = _hole if had_target else _rect_of(new_target)
	_glide = 0.0 if had_target else 1.0
	if not had_target:
		_hole = _glide_from
	target = new_target
	dimmed = dim
	mouse_filter = Control.MOUSE_FILTER_STOP if dim else Control.MOUSE_FILTER_IGNORE
	queue_redraw()


## Ends the spotlight: the dim and the outline fade out and the mouse passes through again.
func clear() -> void:
	target = null
	dimmed = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide_tip()


## True while the overlay blocks the shop (a tooltip step).
func is_blocking() -> bool:
	return dimmed


func show_tip(panel: Control) -> void:
	hide_tip()
	tip = panel
	_tip_alpha = 0.0
	panel.modulate.a = 0.0
	add_child(panel)
	_place_tip()


## The tooltip fades out; its buttons stop taking clicks and focus at once.
func hide_tip() -> void:
	if not is_instance_valid(tip):
		tip = null
		return
	var old := tip
	tip = null
	old.name = "FadingTip" # Frees the name for the next tooltip (siblings cannot share one).
	old.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for button: Button in old.find_children("*", "Button", true, false):
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_NONE
	var fade := old.create_tween()
	fade.tween_property(old, "modulate:a", 0.0, 0.18)
	fade.tween_callback(old.queue_free)
	queue_redraw()


## A short celebration over `around` (a shop card) with a rising label.
func celebrate(around: Control, text: String, anchor: Control = null) -> void:
	var rect := _rect_of(around)
	for index in range(_bursts.size() - 1, -1, -1): # The second tier bought at once: one stamp, the new one.
		if (_bursts[index]["rect"] as Rect2).is_equal_approx(rect):
			var old := _bursts[index]["label"] as Label
			if is_instance_valid(old):
				old.name = "ReplacedCelebration" # Frees the name for the new stamp.
				old.queue_free()
			_bursts.remove_at(index)
	var label := Label.new()
	label.name = "ShopCelebration"
	label.text = text
	label.add_theme_font_size_override("font_size", STAMP_FONT_SIZE)
	label.add_theme_color_override("font_color", GOLD)
	label.add_theme_color_override("font_outline_color", INK)
	label.add_theme_constant_override("outline_size", 6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART # "BOAT CAPACITY / LEVEL 1!" on two lines.
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	label.custom_minimum_size.x = clampf(rect.size.x - 24.0, 120.0, 260.0)
	add_child(label)
	_bursts.append({"rect": rect, "t": 0.0, "label": label, "anchor": anchor})
	queue_redraw()


func is_celebrating() -> bool:
	return not _bursts.is_empty()


func _process(delta: float) -> void:
	_time += delta
	var has_target := is_instance_valid(target)
	_dim_alpha = move_toward(_dim_alpha, 1.0 if dimmed and has_target else 0.0, delta / FADE_SECONDS)
	_outline_alpha = move_toward(_outline_alpha, 1.0 if has_target else 0.0, delta / FADE_SECONDS)
	if has_target:
		_glide = minf(_glide + delta / GLIDE_SECONDS, 1.0)
		var goal := _rect_of(target)
		var k := smoothstep(0.0, 1.0, _glide)
		_hole = Rect2(_glide_from.position.lerp(goal.position, k), _glide_from.size.lerp(goal.size, k))
	if is_instance_valid(tip):
		_tip_alpha = move_toward(_tip_alpha, 1.0, delta / FADE_SECONDS)
		_place_tip()
	for burst in _bursts:
		burst["t"] = float(burst["t"]) + delta
		_place_banner(burst)
	for index in range(_bursts.size() - 1, -1, -1):
		if float(_bursts[index]["t"]) >= BANNER_SECONDS:
			var label := _bursts[index]["label"] as Label
			if is_instance_valid(label):
				label.queue_free()
			_bursts.remove_at(index)
	if has_target or _dim_alpha > 0.0 or _outline_alpha > 0.0 or not _bursts.is_empty() or tip != null:
		queue_redraw()


func _rect_of(control: Control) -> Rect2:
	if not is_instance_valid(control):
		return _hole
	var rect := control.get_global_rect() # Includes a NEW card's larger scale.
	return Rect2(rect.position - global_position, rect.size).grow(PAD)


## Beside the target if there is room (right, then left), else under it, else over it.
func _place_tip() -> void:
	var tip_size := tip.get_combined_minimum_size()
	tip.size = tip_size
	var centre := _hole.get_center()
	var at := Vector2.ZERO
	if size.x - EDGE - (_hole.end.x + TIP_GAP) >= tip_size.x:
		_tip_side = Side.RIGHT
		at = Vector2(_hole.end.x + TIP_GAP, centre.y - tip_size.y * 0.5)
	elif _hole.position.x - TIP_GAP - EDGE >= tip_size.x:
		_tip_side = Side.LEFT
		at = Vector2(_hole.position.x - TIP_GAP - tip_size.x, centre.y - tip_size.y * 0.5)
	elif _hole.end.y + TIP_GAP + tip_size.y <= size.y - EDGE:
		_tip_side = Side.BELOW
		at = Vector2(centre.x - tip_size.x * 0.5, _hole.end.y + TIP_GAP)
	else:
		_tip_side = Side.ABOVE
		at = Vector2(centre.x - tip_size.x * 0.5, _hole.position.y - TIP_GAP - tip_size.y)
	at.x = clampf(at.x, EDGE, maxf(size.x - EDGE - tip_size.x, EDGE))
	at.y = clampf(at.y, EDGE, maxf(size.y - EDGE - tip_size.y, EDGE))
	tip.position = at + _away() * (1.0 - ease(_tip_alpha, 0.4)) * TIP_RISE # Slides in towards the target.
	tip.modulate.a = _tip_alpha


## From the spotlight towards the tooltip.
func _away() -> Vector2:
	match _tip_side:
		Side.RIGHT:
			return Vector2.RIGHT
		Side.LEFT:
			return Vector2.LEFT
		Side.BELOW:
			return Vector2.DOWN
	return Vector2.UP


## The stamp sits on the bought card: it pops in, rises a little and fades.
func _place_banner(burst: Dictionary) -> void:
	var label := burst["label"] as Label
	if not is_instance_valid(label):
		return
	var t := float(burst["t"])
	var rect: Rect2 = burst["rect"]
	label.size = Vector2(label.custom_minimum_size.x, 0.0)
	label.size = label.get_combined_minimum_size()
	label.pivot_offset = label.size * 0.5
	var pop := clampf(t / 0.25, 0.0, 1.0)
	label.scale = Vector2.ONE * lerpf(0.7, 1.0, _back_out(pop)) # A small overshooting pop.
	label.modulate.a = minf(pop * 1.5, 1.0) * clampf((BANNER_SECONDS - t) / 0.45, 0.0, 1.0)
	var centre := rect.get_center()
	var anchor := burst.get("anchor") as Control
	if is_instance_valid(anchor):
		# Over the card's header; a two-line stamp starts near the card's top instead, so it never
		# reaches the effect lines below the description.
		var header := Rect2(anchor.global_position - global_position, anchor.size)
		centre.y = maxf(header.get_center().y, rect.position.y + PAD + 6.0 + label.size.y * 0.5)
	centre -= Vector2(0.0, 10.0 * ease(minf(t / BANNER_SECONDS, 1.0), 0.5))
	label.position = centre - label.size * 0.5


## 0..1 with a slight overshoot past 1 before settling.
static func _back_out(x: float) -> float:
	var s := 1.7
	var u := x - 1.0
	return 1.0 + (s + 1.0) * u * u * u + s * u * u


func _draw() -> void:
	if _dim_alpha > 0.0:
		_draw_dim(_hole, Color(DIM, DIM.a * _dim_alpha))
	if _outline_alpha > 0.0 and _hole.has_area():
		var pulse := 0.5 + 0.5 * sin(_time * TAU / PULSE_SECONDS)
		var strength := _outline_alpha * (1.0 if dimmed else 0.7)
		for ring in range(1, 5): # The soft golden glow: fading rings outside the outline.
			var grow := ring * 3.0
			_outline(_hole.grow(grow), RADIUS + grow, Color(GOLD, 0.14 * strength * (1.0 - ring / 5.0) * (0.55 + 0.45 * pulse)), 3.0)
		_outline(_hole, RADIUS, Color(GOLD, strength * (0.7 + 0.3 * pulse)), 2.0 + pulse)
	if is_instance_valid(tip) and _tip_alpha > 0.0:
		_draw_pointer()
	for burst in _bursts:
		_draw_burst(burst)
		_draw_stamp(burst)


## Everything outside `hole` (a rounded rectangle) darkened: four bands and four corner pieces.
func _draw_dim(hole: Rect2, color: Color) -> void:
	if not hole.has_area():
		draw_rect(Rect2(Vector2.ZERO, size), color)
		return
	draw_rect(Rect2(0, 0, size.x, hole.position.y), color)
	draw_rect(Rect2(0, hole.end.y, size.x, size.y - hole.end.y), color)
	draw_rect(Rect2(0, hole.position.y, hole.position.x, hole.size.y), color)
	draw_rect(Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y), color)
	var r := minf(RADIUS, minf(hole.size.x, hole.size.y) * 0.5)
	_corner(hole.position, hole.position + Vector2(r, r), PI, r, color)
	_corner(Vector2(hole.end.x, hole.position.y), Vector2(hole.end.x - r, hole.position.y + r), PI * 1.5, r, color)
	_corner(hole.end, hole.end - Vector2(r, r), 0.0, r, color)
	_corner(Vector2(hole.position.x, hole.end.y), Vector2(hole.position.x + r, hole.end.y - r), PI * 0.5, r, color)


## The piece between a square corner and its rounded quarter circle.
func _corner(corner: Vector2, centre: Vector2, from_angle: float, r: float, color: Color) -> void:
	var points := PackedVector2Array([corner])
	for step in range(9):
		points.append(centre + Vector2.from_angle(from_angle + step * PI * 0.5 / 8.0) * r)
	draw_colored_polygon(points, color)


func _outline(rect: Rect2, radius: float, color: Color, width: float) -> void:
	var style := StyleBoxFlat.new()
	style.draw_center = false
	style.border_color = color
	style.set_border_width_all(int(round(width)))
	style.set_corner_radius_all(int(radius))
	style.anti_aliasing = true
	draw_style_box(style, rect)


## A small triangle from the tooltip towards the spotlight.
func _draw_pointer() -> void:
	var away := _away()
	var apex := Vector2.ZERO
	var base := Vector2.ZERO
	var across := Vector2.ZERO
	if _tip_side == Side.RIGHT or _tip_side == Side.LEFT:
		var py := clampf(_hole.get_center().y, tip.position.y + 22.0, tip.position.y + tip.size.y - 22.0)
		base = Vector2(tip.position.x if _tip_side == Side.RIGHT else tip.position.x + tip.size.x, py)
		across = Vector2(0.0, POINTER)
	else:
		var px := clampf(_hole.get_center().x, tip.position.x + 22.0, tip.position.x + tip.size.x - 22.0)
		base = Vector2(px, tip.position.y if _tip_side == Side.BELOW else tip.position.y + tip.size.y)
		across = Vector2(POINTER, 0.0)
	apex = base - away * POINTER
	var inner := base + away * POINTER * 0.2 # Tucked under the tooltip's border.
	var points := PackedVector2Array([inner - across, apex, inner + across])
	draw_colored_polygon(points, Color(TIP_FILL, TIP_FILL.a * _tip_alpha))
	draw_polyline(points, Color(GOLD, _tip_alpha), 2.0, true)


## A dark rounded plate behind the stamp, so sparks and card text never show through it.
func _draw_stamp(burst: Dictionary) -> void:
	var label := burst["label"] as Label
	if not is_instance_valid(label) or label.modulate.a <= 0.0:
		return
	var plate_size := (label.size + Vector2(28.0, 14.0)) * label.scale
	var plate := Rect2(label.position + label.size * 0.5 - plate_size * 0.5, plate_size)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(INK, 0.94 * label.modulate.a)
	style.border_color = Color(GOLD, label.modulate.a)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.35 * label.modulate.a)
	style.shadow_size = 10
	style.anti_aliasing = true
	draw_style_box(style, plate)


func _draw_burst(burst: Dictionary) -> void:
	var t := minf(float(burst["t"]) / BURST_SECONDS, 1.0)
	if t >= 1.0:
		return
	var rect: Rect2 = burst["rect"]
	var fade := 1.0 - t
	var wash := StyleBoxFlat.new() # A quick gold wash over the bought card.
	wash.bg_color = Color(GOLD, 0.22 * fade * fade)
	wash.set_corner_radius_all(int(RADIUS))
	draw_style_box(wash, rect)
	_outline(rect.grow(26.0 * ease(t, 0.4)), RADIUS + 26.0 * t, Color(GOLD, 0.9 * fade), 2.0)
	var centre := rect.get_center()
	var spread := 8.0 + 46.0 * ease(t, 0.35)
	for index in range(SPARKS): # Sparks fly out from just beyond the card's edges.
		var direction := Vector2.from_angle(index * TAU / SPARKS + 0.26)
		var at := centre + Vector2(direction.x * (rect.size.x * 0.5 + spread), direction.y * (rect.size.y * 0.5 + spread))
		var spark := 1.0 + 4.5 * fade
		var tone := GOLD if index % 2 == 0 else TEAL
		draw_line(at - Vector2(spark, 0), at + Vector2(spark, 0), Color(tone, fade), 2.0, true)
		draw_line(at - Vector2(0, spark), at + Vector2(0, spark), Color(tone, fade), 2.0, true)
