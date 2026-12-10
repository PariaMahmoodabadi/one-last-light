class_name RescueProgress
extends Control
## HUD progress for the level, readable for any number of survivors: Header.png's person and
## Picked-up-Bar.png, one continuous bar. Green from the left: delivered. Pale green after it: aboard.
## Red from the right: drowned. Faint white: still in the water. A tick marks the deliveries needed
## to win. "n/N" sits on the right.

const BAR := Rect2(19, 11, 179, 9)
const SAVED := Color("6fe39a")
const ABOARD := Color("6fe39a")
const LOST := Color("e5545c")
const EMPTY := Color(GameArt.LIGHT, 0.32)

var total: int = 1
var delivered: int = 0
var aboard: int = 0
var lost: int = 0
var required: int = 1
var highlight: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(250, 32)
	size = custom_minimum_size


func set_state(new_total: int, new_delivered: int, new_aboard: int, new_lost: int, new_required: int) -> void:
	total = maxi(new_total, 1)
	delivered = new_delivered
	aboard = new_aboard
	lost = new_lost
	required = new_required
	queue_redraw()


func saved_ratio() -> float:
	return float(delivered) / total


func lost_ratio() -> float:
	return float(lost) / total


func _draw() -> void:
	GameArt.draw_centered(self, GameArt.ICON_PERSON, Vector2(9, 16), 17.0, SAVED if delivered == total else Color.WHITE)
	var bar := BAR
	var w := bar.size.x
	var saved_w := saved_ratio()
	var aboard_w := float(aboard) / total
	var lost_w := lost_ratio()
	_segment(bar, 0.0, 1.0, EMPTY)
	if saved_w > 0.0:
		_segment(bar, 0.0, saved_w, SAVED)
	if aboard_w > 0.0:
		_segment(bar, saved_w, saved_w + aboard_w, Color(ABOARD, 0.45))
	if lost_w > 0.0:
		_segment(bar, 1.0 - lost_w, 1.0, LOST)
	# The win line: deliveries needed. With spare lives it sits before the end of the bar.
	if required < total:
		var x := bar.position.x + w * float(required) / total
		draw_line(Vector2(x, bar.position.y - 4), Vector2(x, bar.end.y + 4), HudIcons.GOLD, 2.0, true)
	if highlight > 0.0:
		draw_rect(bar.grow(5.0 + 3.0 * highlight), Color(HudIcons.GOLD, 0.8 * highlight), false, 2.0)
	draw_string(ThemeDB.fallback_font, Vector2(bar.end.x + 8, 21), "%d/%d" % [delivered, total], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, HudIcons.TEXT)


## The part of Picked-up-Bar.png between two shares of its length, tinted: the art's rounded ends
## stay on the ends of the bar, so the coloured parts join into one pill.
func _segment(bar: Rect2, from: float, to: float, color: Color) -> void:
	var texture := GameArt.PROGRESS_BAR
	var inner := GameArt.PROGRESS_BAR_INNER
	var scale := bar.size / inner.size
	var full := Rect2(bar.position - inner.position * scale, texture.get_size() * scale)
	var left := 0.0 if from <= 0.0 else inner.position.x + inner.size.x * from
	var right: float = texture.get_width() if to >= 1.0 else inner.position.x + inner.size.x * to
	if right <= left:
		return
	var source := Rect2(left, 0, right - left, texture.get_height())
	draw_texture_rect_region(texture, Rect2(full.position + Vector2(left * scale.x, 0), Vector2(source.size.x * scale.x, full.size.y)), source, color)
