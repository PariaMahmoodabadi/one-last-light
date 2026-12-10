class_name NavigationRock
extends StaticBody2D
## The exported radius controls both the navigation obstacle and its drawing: the rock art is
## scaled so its solid stone has the collision circle's area and is centred on it.

@export var radius: float = 25.0
## Which of the eight rock illustrations to show; -1 picks one from the rock's place in the scene.
@export_range(-1, 7) var variant: int = -1


func _ready() -> void:
	collision_layer = 1
	collision_mask = 2
	var circle := CircleShape2D.new()
	circle.radius = radius
	$CollisionShape2D.shape = circle
	queue_redraw()


func art_index() -> int:
	return variant if variant >= 0 else get_index() % GameArt.ROCKS.size()


## Moves the rock for a new layout (RockLayout): collision circle and art together.
func place(at: Vector2, new_radius: float, new_variant: int) -> void:
	position = at
	radius = new_radius
	variant = new_variant
	var shape := $CollisionShape2D as CollisionShape2D
	if shape.shape is CircleShape2D:
		(shape.shape as CircleShape2D).radius = radius
	set_active(true)
	queue_redraw()


## An inactive rock (a level with fewer rocks) is neither drawn nor solid.
func set_active(active: bool) -> void:
	visible = active
	($CollisionShape2D as CollisionShape2D).set_deferred("disabled", not active)
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED


func is_active() -> bool:
	return visible and not ($CollisionShape2D as CollisionShape2D).disabled


## The painted rock (not just its collision circle), in global coordinates.
func art_rect() -> Rect2:
	return art_rect_at(global_position, radius, art_index())


static func art_rect_at(at: Vector2, rock_radius: float, index: int) -> Rect2:
	var texture: Texture2D = GameArt.ROCKS[index]
	var scale: float = rock_radius / GameArt.ROCK_BODY_RADIUS[index]
	return Rect2(at - GameArt.ROCK_BODY_CENTER[index] * scale, texture.get_size() * scale)


func _draw() -> void:
	var index := art_index()
	var texture: Texture2D = GameArt.ROCKS[index]
	var scale: float = radius / GameArt.ROCK_BODY_RADIUS[index]
	draw_texture_rect(texture, Rect2(-GameArt.ROCK_BODY_CENTER[index] * scale, texture.get_size() * scale), false)
