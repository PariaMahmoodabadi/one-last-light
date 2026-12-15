class_name RescueDinghy
extends Node2D
## The Rescue Dinghy (shop item "dinghy", from Level 7). A small inflatable that waits at the harbor.
## Clicking a survivor the beam has lit sends it out: it sails there on its own, takes that one person
## aboard and brings them home. Its limits keep the main boat the hero of every rescue:
##   - one seat, and one trip at a time;
##   - slow: SPEED is 70% of the starting boat's speed;
##   - short range: only survivors within RANGE of the harbor;
##   - a click chooses only a survivor currently visible (lit by the beam or the boat);
##   - while docked it sets out on its own for the survivor in range with the least air left.
## The survivor's oxygen keeps running until the dinghy reaches them. The game manager owns the
## rules (counting the delivery, the rating); this node only moves, draws and reports.

signal survivor_taken(survivor: Survivor)
signal survivor_landed(survivor: Survivor)

enum Phase { DOCKED, OUTBOUND, RETURNING }

const SPEED := 70.0
const RANGE := 480.0
const ARRIVAL := 3.0
const TURN_SPEED := 8.0

## Owned and therefore on the chart. A dinghy that is not owned is hidden and never moves.
var enabled: bool = false
## Gameplay is running (the manager switches this with the boat and the lighthouse).
var running: bool = false
var phase: Phase = Phase.DOCKED
var target: Survivor
var passenger: Survivor
var dock := Vector2.ZERO
var harbor_center := Vector2.ZERO
var router: RoutePlanner
var heading: float = PI
var _path := PackedVector2Array()
var _time: float = 0.0


func _init() -> void:
	name = "RescueDinghy"
	z_index = 4
	visible = false


func setup(dock_position: Vector2, harbor_position: Vector2, planner: RoutePlanner) -> void:
	dock = dock_position
	harbor_center = harbor_position
	router = planner
	reset()


## Back at the dock, empty, waiting. Called for every attempt.
func reset() -> void:
	phase = Phase.DOCKED
	target = null
	passenger = null
	_path = PackedVector2Array()
	global_position = dock
	heading = PI
	visible = enabled
	queue_redraw()


func is_docked() -> bool:
	return phase == Phase.DOCKED


func carrying() -> int:
	return 1 if passenger != null else 0


## Why this survivor cannot be fetched right now, or "" if they can:
## "owned" (no dinghy), "busy" (already out), "state" (not in the water), "unseen" (not lit),
## "range" (too far from the harbor).
func refusal(survivor: Survivor, automatic: bool = false) -> String:
	if not enabled:
		return "owned"
	if phase != Phase.DOCKED:
		return "busy"
	if survivor == null or survivor.state != Survivor.State.ACTIVE:
		return "state"
	if not survivor.discovered and not automatic:
		return "unseen"
	if survivor.global_position.distance_to(harbor_center) > RANGE:
		return "range"
	return ""


## automatic: sent by the game itself (the most urgent survivor in range), so an unlit one counts too.
func dispatch(survivor: Survivor, automatic: bool = false) -> bool:
	if refusal(survivor, automatic) != "":
		return false
	target = survivor
	phase = Phase.OUTBOUND
	_path = _route_to(survivor.global_position)
	queue_redraw()
	return true


func _process(delta: float) -> void:
	_time += delta
	if visible:
		queue_redraw()


func _physics_process(delta: float) -> void:
	if not enabled or not running or phase == Phase.DOCKED:
		return
	if phase == Phase.OUTBOUND and (not is_instance_valid(target) or target.state != Survivor.State.ACTIVE):
		# Someone else got there first, or it is too late: come home empty.
		target = null
		_head_home()
	var step := SPEED * delta
	while step > 0.0 and not _path.is_empty():
		var next := _path[0]
		var to_next := next - global_position
		var distance := to_next.length()
		if distance > 0.01:
			heading = lerp_angle(heading, to_next.angle(), minf(TURN_SPEED * delta, 1.0))
		if distance <= step:
			global_position = next
			step -= distance
			_path.remove_at(0)
		else:
			global_position += to_next / distance * step
			step = 0.0
	if _path.is_empty():
		_arrive()


func _arrive() -> void:
	if phase == Phase.OUTBOUND:
		if is_instance_valid(target) and target.state == Survivor.State.ACTIVE and global_position.distance_to(target.global_position) <= ARRIVAL + 1.0:
			if target.pick_up():
				passenger = target
				survivor_taken.emit(passenger)
		target = null
		_head_home()
	elif phase == Phase.RETURNING:
		var landed := passenger
		passenger = null
		phase = Phase.DOCKED
		heading = PI
		if landed != null:
			landed.deliver()
			survivor_landed.emit(landed)


func _head_home() -> void:
	phase = Phase.RETURNING
	_path = _route_to(dock)


func _route_to(point: Vector2) -> PackedVector2Array:
	if router == null:
		return PackedVector2Array([point])
	var path := router.route(global_position, point)
	if path.is_empty() or not path[path.size() - 1].is_equal_approx(point):
		path.append(point)
	return path


func _draw() -> void:
	if not enabled:
		return
	# The reach of the dinghy around the harbor, all through the level: while it is out on a rescue
	# too, so the player always sees which survivors it can fetch.
	if running:
		var centre := harbor_center - global_position
		var alpha := 0.34 if phase == Phase.DOCKED else 0.26
		for segment in range(48):
			var start := segment * TAU / 48.0
			draw_arc(centre, RANGE, start, start + TAU / 96.0, 3, Color(1.0, 0.62, 0.3, alpha), 1.5, true)
	if phase == Phase.OUTBOUND and is_instance_valid(target):
		var aim := target.global_position - global_position
		draw_dashed_line(Vector2.ZERO, aim, Color(1.0, 0.65, 0.35, 0.45), 1.5, 6.0, true)
		var beat := 0.5 + 0.5 * sin(_time * 6.0)
		draw_arc(aim, 20.0 + 3.0 * beat, 0.0, TAU, 28, Color(1.0, 0.65, 0.35, 0.7), 2.0, true)
	draw_set_transform(Vector2.ZERO, heading)
	if phase != Phase.DOCKED:
		draw_line(Vector2(-11, -3), Vector2(-17, -6), Color(0.65, 0.88, 0.91, 0.35), 1.2, true)
		draw_line(Vector2(-11, 3), Vector2(-17, 6), Color(0.65, 0.88, 0.91, 0.35), 1.2, true)
	# Little-Boat.png, the green inflatable; its bow points left in the art, so it turns half a turn.
	draw_set_transform(Vector2.ZERO, heading + PI, Vector2.ONE * GameArt.DINGHY_SCALE)
	draw_texture(GameArt.DINGHY, -GameArt.DINGHY.get_size() * 0.5)
	if passenger != null:
		draw_circle(Vector2.ZERO, 7.5, Color("ff8a2a"))
		draw_circle(Vector2.ZERO, 4.8, Color("f5d7b0"))
	draw_set_transform(Vector2.ZERO)
