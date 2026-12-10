class_name HudIcons
extends RefCounted
## Small pictograms shared by the HUD, the shop and the result screens. Stars, the Light Points
## lighthouse, the shop's pictures and the oxygen tank are the designer's art (GameArt); the person and
## the side-on boat are still drawn with canvas primitives (the bundled font has no emoji or symbol
## glyphs, and Web builds have no fallback).

const TEAL := Color("7fe0cc")
const GOLD := Color("ffda92")
const TEXT := Color("e4ece8")
const MUTED := Color("91abb7")
const RED := Color("d9363e")


static func star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(10):
		var radius := outer if index % 2 == 0 else inner
		points.append(center + Vector2.from_angle(-PI * 0.5 + index * PI / 5.0) * radius)
	return points


## A star `size` px in radius: Star.png / Empty-Star.png, or the big pair when drawn large.
static func star(item: CanvasItem, center: Vector2, size: float, filled: bool, color: Color = GOLD) -> void:
	var height := size * 1.85
	var big := height > 30.0
	var texture: Texture2D
	if filled:
		texture = GameArt.STAR_BIG if big else GameArt.STAR
	else:
		texture = GameArt.STAR_BIG_EMPTY if big else GameArt.STAR_EMPTY
	var tint := Color.WHITE if color == GOLD or not filled else color
	GameArt.draw_centered(item, texture, center, height, tint)


## The header's lighthouse: the Light Points currency.
static func light_point(item: CanvasItem, center: Vector2, size: float, alpha: float = 1.0) -> void:
	GameArt.draw_centered(item, GameArt.ICON_LIGHTHOUSE, center, size, Color(1, 1, 1, alpha))


## A person (head and shoulders), used by the progress bar.
static func person(item: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var s := size / 20.0
	item.draw_circle(center + Vector2(0, -4) * s, 4.5 * s, color)
	item.draw_colored_polygon(PackedVector2Array([
		center + Vector2(-8, 9) * s, center + Vector2(-6, 3) * s, center + Vector2(-2, 1) * s,
		center + Vector2(2, 1) * s, center + Vector2(6, 3) * s, center + Vector2(8, 9) * s]), color)


## A side-on lifeboat (white hull, red band), used by the seat display.
static func boat(item: CanvasItem, center: Vector2, size: float, alpha: float = 1.0) -> void:
	var s := size / 24.0
	var hull := PackedVector2Array([center + Vector2(-12, -1) * s, center + Vector2(12, -1) * s, center + Vector2(8, 6) * s, center + Vector2(-9, 6) * s])
	item.draw_colored_polygon(hull, Color("f6f3ec", alpha))
	item.draw_line(center + Vector2(-11, 1) * s, center + Vector2(11, 1) * s, Color(RED, alpha), 2.2 * s, true)
	item.draw_rect(Rect2(center + Vector2(-4, -6) * s, Vector2(8, 5) * s), Color("c9d6d8", alpha))


## Shop item pictures, one per ShopCatalog.Kind, from the design: the 3-seat boat (Boat Capacity),
## the boat with a wake (Boat Engine), the lighthouse and a beam (Lighthouse Power), the Little-Boat
## (Rescue Dinghy) and the Oxygen-Tank (Oxygen Boost). `color` is TEAL while the item can be had;
## any other colour greys the picture.
static func shop_item(item: CanvasItem, kind: int, center: Vector2, size: float, color: Color) -> void:
	var s := size / 40.0
	var tint := Color.WHITE if color == TEAL else Color(0.62, 0.62, 0.62, 0.8)
	match kind:
		ShopCatalog.Kind.CAPACITY:
			_boat_art(item, GameArt.BOATS[2], center, 46.0 * s, tint)
		ShopCatalog.Kind.SPEED:
			for row in range(3):
				var y := (-6 + row * 6) * s
				item.draw_line(center + Vector2(12, y), center + Vector2(22 - row * 2, y), Color(color, 0.9), 2.2 * s, true)
			_boat_art(item, GameArt.BOATS[0], center + Vector2(-4, 0) * s, 38.0 * s, tint)
		ShopCatalog.Kind.LIGHT:
			var beam: Texture2D = GameArt.BEAMS[2]
			item.draw_texture_rect(beam, Rect2(center + Vector2(-6, -14) * s, Vector2(28, 28) * s), false, Color(tint, tint.a * 1.6))
			GameArt.draw_centered(item, GameArt.TOWER, center + Vector2(-8, 1) * s, 34.0 * s, tint)
		ShopCatalog.Kind.DINGHY:
			_boat_art(item, GameArt.DINGHY, center, 34.0 * s, tint)
		ShopCatalog.Kind.BOOST:
			oxygen_tank(item, center, size, color)


## A top-down boat picture turned to point up-left a little, `width` px long.
static func _boat_art(item: CanvasItem, texture: Texture2D, center: Vector2, width: float, tint: Color) -> void:
	var scale := width / texture.get_width()
	item.draw_set_transform(center, -0.35, Vector2.ONE * scale)
	item.draw_texture(texture, -texture.get_size() * 0.5, tint)
	item.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Oxygen-Tank.png, `size` px high.
static func oxygen_tank(item: CanvasItem, center: Vector2, size: float, color: Color) -> void:
	var tint := Color.WHITE if color == TEAL else Color(0.62, 0.62, 0.62, 0.8)
	GameArt.draw_centered(item, GameArt.OXYGEN_TANK, center, size, tint)
