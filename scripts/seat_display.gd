class_name SeatDisplay
extends Control
## HUD: the header's boat and one person per seat (Header.png). An empty seat is Availeble-Person.png;
## a boarded survivor turns it into the green Picked-up-Person.png with a short pop. A newly bought
## seat can be highlighted (pulsing glow).

const PERSON_HEIGHT := 17.0
const PITCH := 15.0
## Where the first person stands, right of the boat (Header.png at 0.6).
const FIRST_SEAT := Vector2(95, 22)

var capacity: int = 1
var passengers: int = 0
var highlight_seat: int = -1
var _pops: Dictionary = {}
var _time: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(110, 40)
	size = custom_minimum_size


func set_state(new_capacity: int, new_passengers: int) -> void:
	if new_passengers > passengers:
		for index in range(passengers, mini(new_passengers, new_capacity)):
			_pops[index] = 0.0
	capacity = new_capacity
	passengers = new_passengers
	custom_minimum_size.x = FIRST_SEAT.x + 8.0 + (capacity - 1) * PITCH
	size.x = custom_minimum_size.x
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	for key in _pops.keys():
		_pops[key] += delta
		if _pops[key] > 0.45:
			_pops.erase(key)
	if not _pops.is_empty() or highlight_seat >= 0:
		queue_redraw()


func _draw() -> void:
	GameArt.draw_fitted(self, GameArt.ICON_BOAT, Rect2(2, 9, 78, 24))
	for index in range(capacity):
		var center := FIRST_SEAT + Vector2(index * PITCH, 0)
		var scale_now := 1.0
		if _pops.has(index):
			scale_now = 1.0 + 0.6 * sin(clampf(_pops[index] / 0.45, 0.0, 1.0) * PI)
		if index == highlight_seat:
			var glow := 0.5 + 0.5 * sin(_time * 7.0)
			draw_circle(center, PERSON_HEIGHT * (0.6 + 0.4 * glow), Color(HudIcons.GOLD, 0.25 + 0.3 * glow))
		var texture := GameArt.PERSON_PICKED_UP if index < passengers else GameArt.PERSON_AVAILABLE
		GameArt.draw_centered(self, texture, center, PERSON_HEIGHT * scale_now)
		if index >= passengers and index == highlight_seat:
			draw_arc(center, PERSON_HEIGHT * 0.62, 0.0, TAU, 20, HudIcons.GOLD, 1.4, true)
