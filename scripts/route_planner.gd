class_name RoutePlanner
extends RefCounted
## Visibility graph over the level's static colliders, queried with the real boat hull. Every edge is
## checked with the boat's own physics body, so routes are collision-free by construction.
## Used by the Rescue Dinghy to find its way, and by the balance suite's bot.

const CIRCLE_STEPS := 12
const CLEARANCE := 2.0

var _boat: CharacterBody2D
var _world: Node2D
var _radius: float
## Extra room kept beside every rock, on top of the hull. Steering by keys wobbles, so routes need slack.
var _margin: float
var _graph := AStar2D.new()
var _built := false
## Circles that routes keep out of besides the colliders (the whirlpools): [centre, radius], with the
## hull and the margin added on top. A segment that starts inside one may leave it.
var _keep_out: Array = []
## The physics answer for every segment tested since the colliders last moved: {Vector4(start,
## finish): clear}. The colliders do not move while a layout's whirlpools are drawn, so a new draw
## re-tests only the segments it has not seen (those touching its own waypoints).
var _physics_cache: Dictionary = {}
## Bumped by colliders_changed() whenever rocks move; every planner then forgets its graph and its
## cache before the next query, including planners nobody told directly (the tests' own planners).
static var _collider_generation: int = 0
var _seen_generation: int = 0
## The round colliders (rocks, the island) as [centre, radius]. A segment must keep the hull plus
## the margin clear of each, measured geometrically: the physics test alone (test_move's margin
## only governs its recovery) let routes pass within 2 px of a rock, which from Level 8 means a
## damaged engine for anyone who follows them.
var _circles: Array = []
var _circles_ready := false


func _init(boat: CharacterBody2D, world: Node2D, hull_radius: float, margin: float = 0.15) -> void:
	_boat = boat
	_world = world
	_radius = hull_radius
	_margin = margin


## Replaces the keep-out circles (see _keep_out). The graph is rebuilt on the next route.
func set_keep_out(circles: Array) -> void:
	_keep_out = circles.duplicate(true)
	_graph.clear()
	_built = false


## The colliders moved (a new rock layout): the graph is rebuilt on the next route.
static func colliders_changed() -> void:
	_collider_generation += 1


func invalidate() -> void:
	_graph.clear()
	_built = false
	_physics_cache.clear()
	_circles_ready = false


func keep_out() -> Array:
	return _keep_out


func clear_segment(start: Vector2, finish: Vector2) -> bool:
	if _seen_generation != _collider_generation:
		_seen_generation = _collider_generation
		invalidate()
	for circle: Array in _keep_out:
		var centre: Vector2 = circle[0]
		var reach: float = float(circle[1]) + _radius + _margin
		var from_start := start.distance_to(centre)
		var closest := Geometry2D.get_closest_point_to_segment(centre, start, finish).distance_to(centre)
		if from_start >= reach and closest < reach:
			return false
		# Starting inside the keep-out (a survivor close to it): leave it, never cut across the middle.
		if from_start < reach and closest < from_start * 0.9:
			return false
	if not _circles_ready:
		_read_circles()
	for circle: Array in _circles:
		var centre: Vector2 = circle[0]
		var reach: float = float(circle[1]) + _radius + _margin
		var closest := Geometry2D.get_closest_point_to_segment(centre, start, finish).distance_to(centre)
		var from := start.distance_to(centre)
		# A segment that starts too close (after a pickup beside a rock) may still move away, but
		# not deeper in towards the rock.
		if closest < reach and closest < from - 2.0:
			return false
	var key := Vector4(start.x, start.y, finish.x, finish.y)
	if _physics_cache.has(key):
		return _physics_cache[key]
	var pose := _boat.global_transform
	pose.origin = start
	var clear := not _boat.test_move(pose, finish - start, null, _margin, true)
	_physics_cache[key] = clear
	return clear


func route(start: Vector2, finish: Vector2) -> PackedVector2Array:
	if _seen_generation != _collider_generation:
		_seen_generation = _collider_generation
		invalidate()
	if clear_segment(start, finish):
		return PackedVector2Array([finish])
	if not _built:
		_build_graph()
	var start_id := _add_endpoint(start)
	var finish_id := _add_endpoint(finish)
	var path := _graph.get_point_path(start_id, finish_id)
	_graph.remove_point(start_id)
	_graph.remove_point(finish_id)
	if not path.is_empty():
		path.remove_at(0)
	return path


## Builds the graph now (about a tenth of a second), so the first route later costs nothing.
func warm_up() -> void:
	if _seen_generation != _collider_generation:
		_seen_generation = _collider_generation
		invalidate()
	if not _built:
		_build_graph()


func _add_endpoint(point: Vector2) -> int:
	var neighbors := _graph.get_point_ids()
	var id := _graph.get_available_point_id()
	_graph.add_point(id, point)
	for other in neighbors:
		if clear_segment(point, _graph.get_point_position(other)):
			_graph.connect_points(id, other)
	return id


func _build_graph() -> void:
	_built = true
	for node in _world.find_children("*", "CollisionShape2D", true, false):
		var collider := node as CollisionShape2D
		var body := collider.get_parent() as StaticBody2D
		if collider.disabled or body == null or (body.collision_layer & _boat.collision_mask) == 0:
			continue
		if collider.shape is CircleShape2D:
			var circle := collider.shape as CircleShape2D
			var scale_factor := collider.global_scale.abs()
			# Tangent chords between adjacent vertices clear the rock plus the hull.
			var radius := (circle.radius * maxf(scale_factor.x, scale_factor.y) + _radius + _margin + CLEARANCE) / cos(PI / CIRCLE_STEPS)
			for step in range(CIRCLE_STEPS):
				var point := collider.global_position + Vector2.from_angle(TAU * step / CIRCLE_STEPS) * radius
				_add_waypoint(point)
		elif collider.shape is RectangleShape2D:
			var rectangle := collider.shape as RectangleShape2D
			var half_size := rectangle.size * 0.5 * collider.global_scale.abs() + Vector2.ONE * (_radius + _margin + CLEARANCE)
			for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				var offset: Vector2 = half_size * corner
				_add_waypoint(collider.global_position + offset.rotated(collider.global_rotation))
	for circle: Array in _keep_out:
		var radius := (float(circle[1]) + _radius + _margin + CLEARANCE) / cos(PI / CIRCLE_STEPS)
		for step in range(CIRCLE_STEPS):
			_add_waypoint((circle[0] as Vector2) + Vector2.from_angle(TAU * step / CIRCLE_STEPS) * radius)


func _read_circles() -> void:
	_circles_ready = true
	_circles.clear()
	for node in _world.find_children("*", "CollisionShape2D", true, false):
		var collider := node as CollisionShape2D
		var body := collider.get_parent() as StaticBody2D
		if collider.disabled or body == null or (body.collision_layer & _boat.collision_mask) == 0 or not collider.shape is CircleShape2D:
			continue
		var scale_factor := collider.global_scale.abs()
		_circles.append([collider.global_position, (collider.shape as CircleShape2D).radius * maxf(scale_factor.x, scale_factor.y)])


func _add_waypoint(point: Vector2) -> void:
	# Another rock, the boundary or a whirlpool can cover a candidate on a nearby shape.
	for circle: Array in _keep_out:
		if point.distance_to(circle[0]) < float(circle[1]) + _radius + _margin:
			return
	if clear_segment(point, point):
		_add_endpoint(point)
