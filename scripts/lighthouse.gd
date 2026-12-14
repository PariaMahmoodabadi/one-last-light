class_name Lighthouse
extends Node2D
## The drawn cone and contact detection use the same mouse-controlled bearing and the same sector.

@export var rotation_speed: float = 6.0 # radians per second
@export var beam_length: float = 660.0
@export var beam_width: float = 0.48

## Shop upgrades: each light level adds this much length and cone width to the authored beam.
@export var length_per_level: float = 110.0
@export var width_per_level: float = 0.10

## Night (LevelDefinition.darkness) shortens the authored beam to this share of its length. The
## shop's light upgrades add their full length on top, so they matter most in the dark.
const NIGHT_SHORTENING := 0.6

var beam_angle: float = -PI
var enabled: bool = true
var light_level: int = 0
## 1.0 in a clear night (Levels 1-5); smaller in the dark.
var night_scale: float = 1.0
## Tint of the island and tower art (main shades them at night; the beam keeps its colour).
var art_tint: Color = Color.WHITE:
	set(value):
		art_tint = value
		queue_redraw()
var _base_length: float = -1.0
var _base_width: float = -1.0


func apply_light_level(level: int) -> void:
	if _base_length < 0.0:
		_base_length = beam_length
		_base_width = beam_width
	light_level = maxi(level, 0)
	beam_length = _base_length * night_scale + length_per_level * light_level
	beam_width = _base_width + width_per_level * light_level
	queue_redraw()


## 0 = clear night (the authored beam), 1 = pitch dark (the authored part of the beam at 40%).
func set_darkness(darkness: float) -> void:
	var factor := 1.0 - NIGHT_SHORTENING * clampf(darkness, 0.0, 1.0)
	if is_equal_approx(factor, night_scale) and _base_length >= 0.0:
		return
	night_scale = factor
	apply_light_level(light_level)


func _process(delta: float) -> void:
	if enabled:
		aim_at(get_global_mouse_position(), delta)


## Snaps the beam to face a world position at once, e.g. the harbor when a round is prepared.
func point_at(point: Vector2) -> void:
	var direction := point - global_position
	if not direction.is_zero_approx():
		beam_angle = direction.angle()
		queue_redraw()


func aim_at(point: Vector2, delta: float) -> void:
	var direction := point - global_position
	if not direction.is_zero_approx():
		beam_angle = rotate_toward(beam_angle, direction.angle(), rotation_speed * delta)
		queue_redraw()


## The island art in global coordinates: captions and hints drawn on the chart keep off it. (The
## island used to carry a LIGHTHOUSE label; the illustrated tower now says what it is.)
## The island and tower artwork as drawn, in global coordinates (for keeping overlays off it).
func art_rect() -> Rect2:
	var scale := GameArt.ISLAND_SCALE
	var island := Rect2((GameArt.ISLAND_POS - GameArt.ISLAND_CENTER) * scale, GameArt.ISLAND.get_size() * scale)
	return get_global_transform() * island.merge(tower_rect())


## The tower is drawn TOWER_GROW times the design's size, standing on the same spot of the island,
## so the lighthouse reads clearly on the chart (the island and its collision stay as they are).
const TOWER_GROW := 1.3


## The tower artwork's rectangle in local coordinates, grown about its foot.
func tower_rect() -> Rect2:
	var scale := GameArt.ISLAND_SCALE
	var base := Rect2((GameArt.TOWER_POS - GameArt.ISLAND_CENTER) * scale, GameArt.TOWER.get_size() * scale)
	var foot := Vector2(base.get_center().x, base.end.y)
	var size := base.size * TOWER_GROW
	return Rect2(foot - Vector2(size.x * 0.5, size.y), size)


## The lamp at the top of the grown tower, in local coordinates.
func lamp_position() -> Vector2:
	var scale := GameArt.ISLAND_SCALE
	var base := Rect2((GameArt.TOWER_POS - GameArt.ISLAND_CENTER) * scale, GameArt.TOWER.get_size() * scale)
	var foot := Vector2(base.get_center().x, base.end.y)
	return foot + ((GameArt.LAMP - GameArt.ISLAND_CENTER) * scale - foot) * TOWER_GROW


func label_rect() -> Rect2:
	var scale := GameArt.ISLAND_SCALE
	var top_left := (Vector2(836, 502) - GameArt.ISLAND_CENTER) * scale
	return get_global_transform() * Rect2(top_left, Vector2(250, 203) * scale)


func is_illuminated(world_position: Vector2) -> bool:
	var offset: Vector2 = world_position - global_position
	if not enabled or offset.length() > beam_length:
		return false
	return absf(wrapf(offset.angle() - beam_angle, -PI, PI)) <= beam_width * 0.5


func _draw() -> void:
	# Island.png and lighthouse.png as the design composes them, scaled so the island is about as big
	# as its 48 px collision circle and centred on it. The beam goes between the sand and the tower.
	var scale := GameArt.ISLAND_SCALE
	draw_texture_rect(GameArt.ISLAND, Rect2((GameArt.ISLAND_POS - GameArt.ISLAND_CENTER) * scale, GameArt.ISLAND.get_size() * scale), false, art_tint)
	_draw_beam()
	draw_texture_rect(GameArt.TOWER, tower_rect(), false, art_tint)
	if enabled:
		# The lamp glows softly, a little brighter with each Lighthouse Power level.
		var lamp := lamp_position()
		var glow := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
		draw_circle(lamp, 7.0 + 2.0 * light_level, Color(1.0, 0.85, 0.4, 0.16 + 0.08 * glow))
		draw_circle(lamp, 3.5, Color(1.0, 0.93, 0.7, 0.55 + 0.2 * glow))


## The beam art (Light--01 / Light-02 / Light-03 for Lighthouse Power 0 / 1 / 2) mapped onto the real
## detection sector: apex on the lighthouse, beam_length long and beam_width wide, so what is lit on
## screen is exactly what is_illuminated() detects. Each fan slice takes the matching slice of the art.
func _draw_beam() -> void:
	var tier := clampi(light_level, 0, GameArt.BEAMS.size() - 1)
	var texture: Texture2D = GameArt.BEAMS[tier]
	var texture_size := texture.get_size()
	var apex_uv: Vector2 = GameArt.BEAM_APEX[tier] / texture_size
	var spread := tan(GameArt.BEAM_HALF_ANGLE[tier]) * GameArt.BEAM_LENGTH
	var steps := 24
	var white := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
	var previous_point := Vector2.ZERO
	var previous_uv := Vector2.ZERO
	for step in range(steps + 1):
		var across := -1.0 + 2.0 * step / steps
		var point := Vector2.from_angle(beam_angle + across * beam_width * 0.5) * beam_length
		var uv := (GameArt.BEAM_APEX[tier] + Vector2(GameArt.BEAM_LENGTH, across * spread)) / texture_size
		if step > 0:
			draw_primitive(PackedVector2Array([Vector2.ZERO, previous_point, point]), white,
				PackedVector2Array([apex_uv, previous_uv, uv]), texture)
		previous_point = point
		previous_uv = uv
	# The art fades out towards its end; a faint rim shows where detection really stops.
	var edge := Color(1.0, 0.82, 0.35, 0.10)
	draw_line(Vector2.ZERO, Vector2.from_angle(beam_angle - beam_width * 0.5) * beam_length, edge, 1.0, true)
	draw_line(Vector2.ZERO, Vector2.from_angle(beam_angle + beam_width * 0.5) * beam_length, edge, 1.0, true)
	draw_arc(Vector2.ZERO, beam_length, beam_angle - beam_width * 0.5, beam_angle + beam_width * 0.5, 24, Color(1.0, 0.82, 0.35, 0.16), 1.5, true)
