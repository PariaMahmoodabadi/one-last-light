class_name GameArt
extends RefCounted
## The designer's artwork and the measurements that place it in the game.
##
## Every image comes from the two design archives: tools/import_art.py crops each element of the
## 1920 x 1080 design canvases to its visible pixels and writes it to assets/art/. The game runs at
## 1152 x 648, the same 16:9 at CANVAS_SCALE, so an element drawn at CANVAS_SCALE sits exactly where
## the design shows it. Gameplay objects (island, rocks, boats) are instead scaled so the art matches
## their unchanged collision shapes. The numbers below are measured from the art (see
## art_source/metrics.json); the UI colours are sampled from the menu designs.

const CANVAS_SCALE := 0.6

# --- World ------------------------------------------------------------------------------------
const BACKGROUND_COLOR := Color8(20, 21, 22)
const WORKSPACE := preload("res://assets/art/world/workspace.png")
const WORKSPACE_POS := Vector2(8, 8) # Top-left of the cropped texture on the 1920 canvas.

const ISLAND := preload("res://assets/art/world/island.png")
const TOWER := preload("res://assets/art/world/lighthouse_tower.png")
## Texture top-left corners on the 1920 canvas: the tower stands where the design puts it.
const ISLAND_POS := Vector2(834, 500)
const TOWER_POS := Vector2(865, 518)
## The island's visible centre on the 1920 canvas (836..1086 x 502..705), the collision centre.
const ISLAND_CENTER := Vector2(961, 603.5)
## The lamp at the top of the tower, on the 1920 canvas.
const LAMP := Vector2(959, 541)
## The island art at this scale is about as large as the island's 48 px collision circle.
const ISLAND_SCALE := 0.46

## Light--01, Light-02, Light-03: the beam at Lighthouse Power 0, 1 and 2. Each is a soft cone that
## starts at APEX (in texture pixels) and runs BEAM_LENGTH pixels to the right, BEAM_HALF_ANGLE wide.
const BEAMS: Array[Texture2D] = [
	preload("res://assets/art/world/beam_1.png"),
	preload("res://assets/art/world/beam_2.png"),
	preload("res://assets/art/world/beam_3.png"),
]
const BEAM_APEX: Array[Vector2] = [Vector2(2, 188), Vector2(2, 237.5), Vector2(2, 287.5)]
const BEAM_LENGTH := 948.0
const BEAM_HALF_ANGLE: Array[float] = [0.1937, 0.2435, 0.2925]

## The Pier.png design split in two: the dashed delivery ring and the wooden dock.
const HARBOR_RING := preload("res://assets/art/world/harbor_ring.png")
const HARBOR_RING_CENTER := Vector2(109, 109) # In texture pixels (canvas 1681, 540 minus 1572, 431).
const HARBOR_RING_RADIUS := 107.0
const PIER_DOCK := preload("res://assets/art/world/pier_dock.png")
const PIER_DOCK_SIZE := Vector2(156, 133)
## Where "LEVEL 01" sits on the dock in the design (Level-Status.png), in dock texture pixels.
const LEVEL_PLATE_CENTER := Vector2(1852 - 1759, 538.5 - 466)
const LEVEL_PLATE_COLOR := Color8(210, 210, 210)

# --- Boats ------------------------------------------------------------------------------------
## 1-Seat-Boat, 2-Seat-Boat, 3-Seat-Boat: the bow points left (-x) in the art.
const BOATS: Array[Texture2D] = [
	preload("res://assets/art/boats/boat_1_seats.png"),
	preload("res://assets/art/boats/boat_2_seats.png"),
	preload("res://assets/art/boats/boat_3_seats.png"),
]
## The yellow seats, from the texture centre, in texture pixels, in the order they fill up.
const BOAT_SEATS: Array[Vector2] = [Vector2(-14, -11), Vector2(-14, 10), Vector2(-30, 0)]
## About 54 x 20 px: as close to the design's size as the boat's unchanged 12 px collision circle allows.
const BOAT_SCALE := 0.40
const DINGHY := preload("res://assets/art/boats/dinghy.png")
const DINGHY_SCALE := 0.42

# --- Rocks ------------------------------------------------------------------------------------
const ROCKS: Array[Texture2D] = [
	preload("res://assets/art/rocks/rock_01.png"),
	preload("res://assets/art/rocks/rock_02.png"),
	preload("res://assets/art/rocks/rock_03.png"),
	preload("res://assets/art/rocks/rock_04.png"),
	preload("res://assets/art/rocks/rock_05.png"),
	preload("res://assets/art/rocks/rock_06.png"),
	preload("res://assets/art/rocks/rock_07.png"),
	preload("res://assets/art/rocks/rock_08.png"),
]
## The solid stone (without its ripple lines): centre in texture pixels and the radius of a circle
## of the same area. A rock is drawn so this radius equals its collision radius.
const ROCK_BODY_CENTER: Array[Vector2] = [
	Vector2(52.2, 53.4), Vector2(54.3, 63.6), Vector2(46.1, 46.8), Vector2(37.1, 31.4),
	Vector2(37.2, 39.5), Vector2(33.0, 34.3), Vector2(57.8, 51.4), Vector2(59.3, 46.2),
]
const ROCK_BODY_RADIUS: Array[float] = [35.0, 45.6, 31.5, 26.8, 27.0, 26.9, 42.9, 42.9]

# --- Survivors --------------------------------------------------------------------------------
const SURVIVOR := preload("res://assets/art/survivors/drowning_person.png")
const AIR_BAR := preload("res://assets/art/survivors/air_bar.png")
const AIR_BAR_INNER := Rect2(2, 2, 73, 13) # The visible bar inside its 2 px margin.

# --- HUD --------------------------------------------------------------------------------------
const HEADER_RECT := Rect2(11, 11, 1130, 55) # Header.png's panel (19..1901 x 19..111) at 0.6.
const HEADER_FILL := Color8(42, 42, 42, 153)
const HEADER_BORDER := Color8(210, 210, 210, 128)
const HEART := preload("res://assets/art/hud/heart.png")
const HEART_EMPTY := preload("res://assets/art/hud/heart_empty.png")
const PERSON_PICKED_UP := preload("res://assets/art/hud/person_picked_up.png")
const PERSON_AVAILABLE := preload("res://assets/art/hud/person_available.png")
const PROGRESS_BAR := preload("res://assets/art/hud/progress_bar.png")
const PROGRESS_BAR_INNER := Rect2(2, 2, 298, 15)
## Lifted off Header.png (it has them painted in): the boat, the person and the lighthouse.
const ICON_BOAT := preload("res://assets/art/hud/icon_boat.png")
const ICON_PERSON := preload("res://assets/art/hud/icon_person.png")
const ICON_LIGHTHOUSE := preload("res://assets/art/hud/icon_lighthouse.png")

# --- Menus ------------------------------------------------------------------------------------
const STAR := preload("res://assets/art/ui/star.png")
const STAR_EMPTY := preload("res://assets/art/ui/star_empty.png")
const STAR_BIG := preload("res://assets/art/ui/star_big.png")
const STAR_BIG_EMPTY := preload("res://assets/art/ui/star_big_empty.png")
const BUTTON := preload("res://assets/art/ui/button.png")
const OXYGEN_TANK := preload("res://assets/art/ui/oxygen_tank.png")

## Sampled from Levels-Page.png, Level-Complete-page.png and Botton-Template.png.
## The panels are 80 % glass (see glass_material): the game shows through, softly blurred.
const SHADE := Color8(20, 21, 22, 110)
const PANEL_FILL := Color8(38, 38, 39, 204)
const PANEL_BORDER := Color8(126, 126, 126)
const CARD_FILL := Color8(47, 47, 47, 204)
const CARD_BORDER := Color8(129, 129, 129)
const BUTTON_FILL := Color8(42, 42, 42)
const BUTTON_BORDER := Color8(127, 127, 127)
const LIGHT := Color8(210, 210, 210)
const STAR_YELLOW := Color8(216, 193, 30)
const PERSON_GREEN := Color8(51, 130, 18)
const HEART_RED := Color8(247, 38, 63)
## Corner radii of the design at 0.6: the big panels, the level cards, the pill buttons.
const PANEL_RADIUS := 9
const CARD_RADIUS := 12
const BUTTON_RADIUS := 12

# --- Whirlpools (Phase 2, from Level 3) ---------------------------------------------------------
## HUrricane02.png: the vortex with its loose water streaks. The streaks mark the edge of the pull,
## its dark eye is the core that sinks the boat. Measured on the cropped texture (431 x 440):
const WHIRLPOOL_STREAKS := preload("res://assets/art/hazards/whirlpool_02.png")
const WHIRLPOOL_STREAKS_EYE := Vector2(212.7, 209.3)
## Radius of the eye (dark centre) and the reach of the outer streaks (95th percentile), in texture px.
const WHIRLPOOL_STREAKS_EYE_RADIUS := 40.6
const WHIRLPOOL_STREAKS_REACH := 235.0
## HUrricane01.png: the solid vortex body, turned faster on top of the first for a churning centre.
const WHIRLPOOL_BODY := preload("res://assets/art/hazards/whirlpool_01.png")
const WHIRLPOOL_BODY_EYE := Vector2(226.8, 226.3)
const WHIRLPOOL_BODY_EYE_RADIUS := 56.3


## Converts a point on the 1920 x 1080 design canvas to the 1152 x 648 game screen.
static func canvas_to_screen(point: Vector2) -> Vector2:
	return point * CANVAS_SCALE


## Draws a texture centred on `center`, `height` px high (aspect kept), optionally tinted.
static func draw_centered(item: CanvasItem, texture: Texture2D, center: Vector2, height: float, tint: Color = Color.WHITE) -> void:
	var size := texture.get_size() * (height / texture.get_height())
	item.draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, tint)


## Draws a texture fitted inside `rect` (aspect kept, centred).
static func draw_fitted(item: CanvasItem, texture: Texture2D, rect: Rect2, tint: Color = Color.WHITE) -> void:
	var scale := minf(rect.size.x / texture.get_width(), rect.size.y / texture.get_height())
	var size := texture.get_size() * scale
	item.draw_texture_rect(texture, Rect2(rect.get_center() - size * 0.5, size), false, tint)


## A bar drawn from its own art: the whole bar faint as the track, then the left `ratio` of it in
## `color` (the art is white, so the tint is the colour). `inner` is the bar inside its margin.
static func draw_bar(item: CanvasItem, texture: Texture2D, inner: Rect2, rect: Rect2, ratio: float, color: Color, track: Color) -> void:
	var margin_scale := rect.size / inner.size
	var full := Rect2(rect.position - inner.position * margin_scale, texture.get_size() * margin_scale)
	item.draw_texture_rect(texture, full, false, track)
	ratio = clampf(ratio, 0.0, 1.0)
	if ratio <= 0.0:
		return
	var source := Rect2(Vector2.ZERO, Vector2(inner.position.x + inner.size.x * ratio, texture.get_height()))
	var target := Rect2(full.position, Vector2(source.size.x * margin_scale.x, full.size.y))
	item.draw_texture_rect_region(texture, target, source, color)


## Flat panel styles reproducing the design's panels, cards and pill buttons (1 px light border).
static func style(fill: Color, border: Color, radius: int, border_width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.anti_aliasing = true
	return box


static var _glass: ShaderMaterial


## The frosted-glass material for the design's panels (header, menus, banners): an 80 % fill over a
## blurred copy of the game behind it.
static func glass_material() -> ShaderMaterial:
	if _glass == null:
		_glass = ShaderMaterial.new()
		_glass.shader = preload("res://shaders/glass_panel.gdshader")
		_glass.set_shader_parameter("fill_alpha", PANEL_FILL.a)
	return _glass


static func panel_style() -> StyleBoxFlat:
	return style(PANEL_FILL, PANEL_BORDER, PANEL_RADIUS)


static func card_style() -> StyleBoxFlat:
	return style(CARD_FILL, CARD_BORDER, CARD_RADIUS)


static func header_style() -> StyleBoxFlat:
	return style(HEADER_FILL, HEADER_BORDER, 8)
