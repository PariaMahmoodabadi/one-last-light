class_name FloatingText
extends Node2D
## A short speech bubble ("Got you!", "Bye!") that rises from the boat and fades, then frees itself.
## Normally it sits above the boat with its tail pointing down; with tail_up it sits under the boat
## and points up at it (main does that when a HUD panel covers the space above).

const DURATION := 1.4
const RISE_SPEED := 22.0
const POP := 0.25 ## Pops in this much larger, then settles.
const FONT_SIZE := 16

var text: String = ""
var color: Color = Color.WHITE
var elapsed: float = 0.0
var tail_up: bool = false


func _init(content: String = "", tint: Color = Color.WHITE) -> void:
	text = content
	color = tint
	z_index = 30


## Everything a bubble with this text, started at `at`, covers before it is gone (it pops in a little
## larger, then rises), in the same coordinates as `at`.
static func life_rect(content: String, at: Vector2, pointing_up: bool = false) -> Rect2:
	var scale_max := 1.0 + POP
	var width := (ThemeDB.fallback_font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 20.0) * scale_max
	var top := at.y - RISE_SPEED * DURATION - (21.0 if pointing_up else 14.0) * scale_max
	var bottom := at.y + (12.0 if pointing_up else 19.0) * scale_max
	return Rect2(at.x - width * 0.5, top, width, bottom - top)


func _process(delta: float) -> void:
	elapsed += delta
	position.y -= RISE_SPEED * delta
	if elapsed >= DURATION:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var alpha := 1.0 - smoothstep(DURATION * 0.6, DURATION, elapsed)
	var pop := 1.0 + POP * (1.0 - smoothstep(0.0, 0.18, elapsed))
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x + 20.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * pop)
	var bubble := StyleBoxFlat.new()
	bubble.bg_color = Color(0.12, 0.12, 0.12, 0.9 * alpha)
	bubble.border_color = Color(color, alpha)
	bubble.set_border_width_all(2)
	bubble.set_corner_radius_all(10)
	draw_style_box(bubble, Rect2(Vector2(-width * 0.5, -14), Vector2(width, 26)))
	if tail_up:
		draw_colored_polygon(PackedVector2Array([Vector2(-6, -14), Vector2(6, -14), Vector2(0, -21)]), Color(color, alpha))
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(-6, 12), Vector2(6, 12), Vector2(0, 19)]), Color(color, alpha))
	draw_string(font, Vector2(-width * 0.5, 5), text, HORIZONTAL_ALIGNMENT_CENTER, width, FONT_SIZE, Color(color, alpha))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
