class_name TierPips
extends Control
## A shop card's tier progress: one rounded bar per tier, filled gold for each tier owned. A used
## Oxygen Boost shows its bar hollow. Drawing only; the card sets the numbers.

const GOLD := Color("ffda92")
const TEAL := Color("7fe0cc")
const EMPTY := Color8(72, 72, 72)
const BAR := Vector2(26, 6)
const GAP := 6.0

var total: int = 2:
	set(value):
		total = maxi(value, 1)
		custom_minimum_size = Vector2(total * BAR.x + (total - 1) * GAP, BAR.y + 2.0)
		queue_redraw()
var filled: int = 0:
	set(value):
		filled = clampi(value, 0, total)
		queue_redraw()
## Maxed or owned: the bars turn teal like the card's border.
var complete: bool = false:
	set(value):
		complete = value
		queue_redraw()
var spent: bool = false:
	set(value):
		spent = value
		queue_redraw()


func _init() -> void:
	name = "TierPips"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	total = 2


func _draw() -> void:
	var width := total * BAR.x + (total - 1) * GAP
	var x := (size.x - width) * 0.5
	var y := (size.y - BAR.y) * 0.5
	for index in range(total):
		var rect := Rect2(Vector2(x + index * (BAR.x + GAP), y), BAR)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(3)
		if spent:
			style.bg_color = Color(0, 0, 0, 0)
			style.border_color = EMPTY.lightened(0.25)
			style.set_border_width_all(1)
		elif index < filled:
			style.bg_color = TEAL if complete else GOLD
		else:
			style.bg_color = EMPTY
		draw_style_box(style, rect)
