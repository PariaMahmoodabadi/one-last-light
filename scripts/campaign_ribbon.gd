class_name CampaignRibbon
extends Control
## Campaign summary: one small badge per level with its number, title initials and best rating.

const BADGE := Vector2(56, 62)
const GAP := 6.0

var stars: Array[int] = []
var _time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_stars(values: Array[int]) -> void:
	stars = values
	custom_minimum_size = Vector2(values.size() * BADGE.x + maxi(values.size() - 1, 0) * GAP, BADGE.y)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	if _time < 2.5:
		queue_redraw()


func _draw() -> void:
	var width := stars.size() * BADGE.x + maxi(stars.size() - 1, 0) * GAP
	var left := (size.x - width) * 0.5
	for index in range(stars.size()):
		var rect := Rect2(Vector2(left + index * (BADGE.x + GAP), 0), BADGE)
		# Badges light up one after another.
		var lit := clampf((_time - 0.12 * index) / 0.3, 0.0, 1.0)
		var perfect := stars[index] >= 3
		var box := StyleBoxFlat.new()
		box.bg_color = GameArt.CARD_FILL.lerp(Color8(66, 66, 64), lit * (1.0 if perfect else 0.4))
		box.border_color = (HudIcons.GOLD if perfect else HudIcons.TEAL) if stars[index] > 0 else GameArt.CARD_BORDER.darkened(0.4)
		box.set_border_width_all(2 if perfect else 1)
		box.set_corner_radius_all(8)
		draw_style_box(box, rect)
		draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 26), str(index + 1), HORIZONTAL_ALIGNMENT_CENTER, BADGE.x, 20, Color(HudIcons.TEXT, 0.4 + 0.6 * lit))
		for star in range(3):
			var center := rect.position + Vector2(BADGE.x * 0.5 + (star - 1) * 15.0, 46)
			HudIcons.star(self, center, 6.0, star < stars[index] and lit > 0.5)
