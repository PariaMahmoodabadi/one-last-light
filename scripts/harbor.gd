class_name Harbor
extends Node2D
## Boats may enter this nonblocking safe zone to deliver all passengers.

@export var safe_radius: float = 62.0

var boat_present: bool = false
## The boat is full: the harbor blinks to call it back.
var calling: bool = false
var _time: float = 0.0
## The level shown on the pier, like the design's "LEVEL 01" plate. 0 hides it.
var level_number: int = 0

## The dock's right end sits on the screen's right edge, as in the design (local x of 1152 px).
const DOCK_RIGHT := 114.0
## Pier.png's dock at the design's 0.6.
const DOCK_SCALE := 0.6
## The dock's own physics layer (3): only the boat collides with it, so route checks and the
## survivor/rock layouts (layer 1) never see it.
const DOCK_LAYER := 4


func contains_point(point: Vector2) -> bool:
	return global_position.distance_to(point) <= safe_radius


func set_boat_present(present: bool) -> void:
	if boat_present != present:
		boat_present = present
		queue_redraw()


func set_level_number(number: int) -> void:
	if level_number != number:
		level_number = number
		queue_redraw()


func set_calling(value: bool) -> void:
	if calling != value:
		calling = value
		_time = 0.0
		set_process(calling)
		queue_redraw()


func _ready() -> void:
	set_process(false)
	_add_dock_body()


## The wooden dock is solid: the boat stops at its planks instead of driving over them. The delivery
## ring stays nonblocking, so the boat can always reach the berth in front of the dock.
func _add_dock_body() -> void:
	var body := StaticBody2D.new()
	body.name = "DockBody"
	body.collision_layer = DOCK_LAYER
	body.collision_mask = 0
	var shape := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	var rect := dock_rect()
	box.size = rect.size - Vector2(6, 10)
	shape.shape = box
	shape.position = rect.get_center() + Vector2(3, 0)
	body.add_child(shape)
	add_child(body)


## The dock picture's rectangle, in the harbor's local coordinates.
func dock_rect() -> Rect2:
	var dock_size := GameArt.PIER_DOCK_SIZE * DOCK_SCALE
	return Rect2(Vector2(DOCK_RIGHT - dock_size.x, -dock_size.y * 0.5 - 4.0), dock_size)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


## The HARBOR sign over the ring, with BRING THEM HERE above it while calling, in global coordinates,
## so speech bubbles can keep clear of it.
func sign_rect() -> Rect2:
	var font := ThemeDB.fallback_font
	var top := -79.0 - font.get_ascent(17)
	if calling:
		top = -100.0 - font.get_ascent(11)
	var bottom := -79.0 + 1.0 # Capitals only: nothing hangs below the baseline.
	return get_global_transform() * Rect2(Vector2(-60, top), Vector2(120, bottom - top))


## 0..1, about two blinks a second while calling.
func blink() -> float:
	return 0.5 + 0.5 * sin(_time * TAU * 2.0) if calling else 0.0


func _draw() -> void:
	# Pier.png: the dashed delivery ring (scaled to the real safe radius) and the wooden dock.
	var ring_scale := safe_radius / GameArt.HARBOR_RING_RADIUS
	var dock_rect := dock_rect()
	if calling:
		# Calling the boat back: a gold glow on the berth and the dock, and a ring rippling outwards.
		var glow := blink()
		draw_circle(Vector2.ZERO, safe_radius, Color("ffda92", 0.10 + 0.18 * glow))
		var ripple := fposmod(_time * 0.9, 1.0)
		draw_arc(Vector2.ZERO, safe_radius + 6.0 + ripple * 34.0, 0.0, TAU, 48, Color("ffda92", 0.7 * (1.0 - ripple)), 3.0, true)
	var fill_alpha: float = 0.12 if boat_present else 0.05
	draw_circle(Vector2.ZERO, safe_radius, Color(GameArt.LIGHT, fill_alpha))
	var ring_tint := Color.WHITE.lerp(Color("ffda92"), blink())
	draw_texture_rect(GameArt.HARBOR_RING, Rect2(-GameArt.HARBOR_RING_CENTER * ring_scale, GameArt.HARBOR_RING.get_size() * ring_scale), false, ring_tint)
	# The dock is solid (DockBody); the ring in front of it is not, so the berth is always reachable.
	draw_texture_rect(GameArt.PIER_DOCK, dock_rect, false, Color.WHITE.lerp(Color(1.25, 1.12, 0.85), blink()))
	for corner in [dock_rect.position + Vector2(4, 6), Vector2(dock_rect.position.x + 4, dock_rect.end.y - 6)]:
		draw_circle(corner, 2.5 + 3.0 * blink(), Color("ffe69a", 0.35 + 0.65 * blink()))
	if level_number > 0:
		var font := ThemeDB.fallback_font
		var plate := dock_rect.position + GameArt.LEVEL_PLATE_CENTER * DOCK_SCALE
		draw_string_outline(font, plate + Vector2(-40, 5), "LEVEL %02d" % level_number, HORIZONTAL_ALIGNMENT_CENTER, 80, 13, 3, Color(0.16, 0.09, 0.05, 0.55))
		draw_string(font, plate + Vector2(-40, 5), "LEVEL %02d" % level_number, HORIZONTAL_ALIGNMENT_CENTER, 80, 13, GameArt.LEVEL_PLATE_COLOR)

	var sign_color := GameArt.LIGHT.lerp(Color("ffda92"), blink())
	draw_string_outline(ThemeDB.fallback_font, Vector2(-39, -79), "HARBOR", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, 4, Color(0.02, 0.06, 0.1, 0.6))
	draw_string(ThemeDB.fallback_font, Vector2(-39, -79), "HARBOR",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 17, sign_color)
	if calling:
		draw_string(ThemeDB.fallback_font, Vector2(-60, -100), "BRING THEM HERE",
			HORIZONTAL_ALIGNMENT_CENTER, 120.0, 11, Color("ffda92", 0.6 + 0.4 * blink()))
	draw_string_outline(ThemeDB.fallback_font, Vector2(-55, 83), "[SHIFT] UNLOAD", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, 3, Color(0.02, 0.06, 0.1, 0.6))
	draw_string(ThemeDB.fallback_font, Vector2(-55, 83), "[SHIFT] UNLOAD",
		HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12, Color(GameArt.LIGHT, 0.85))
