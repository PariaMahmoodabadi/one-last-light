class_name DistressFlares
extends Node2D
## Distress flares (LevelDefinition.flare_interval, Levels 6-10). A survivor the beam has not found
## yet fires a flare every few seconds: a red spark climbs from the water and bursts. It shows WHERE
## someone is, never how much air they have left; the beam is still needed for that. A last-signal
## survivor fires one every SIGNAL_INTERVAL seconds from the moment the signal goes up until found.
## Flares are staggered per survivor so they never all fire at once. Drawing only; no gameplay.

const FLARE_SECONDS := 1.5
const SIGNAL_INTERVAL := 2.0
const RISE := 46.0
const RED := Color("ff5a4a")
const SPARK := Color("ffcf8a")

var manager: RescueGameManager
var _time: float = 0.0
var _was_running := false


func _init() -> void:
	name = "DistressFlares"
	z_index = 3


func _process(delta: float) -> void:
	var running := manager != null and manager.round_active
	if running:
		_time += delta
	if running or _was_running:
		queue_redraw() # One more redraw after the round ends clears the last flare.
	_was_running = running


## Seconds between this survivor's flares right now, or 0 if they fire none.
func interval_for(index: int) -> float:
	var survivor := manager.survivors[index]
	if survivor.state != Survivor.State.ACTIVE or survivor.discovered:
		return 0.0
	if manager.level.survivors[index].last_signal:
		return SIGNAL_INTERVAL
	var interval := manager.level.flare_interval
	if interval <= 0.0:
		return 0.0
	if manager.level.flare_beyond_beam_only and survivor.global_position.distance_to(manager.lighthouse.global_position) <= manager.lighthouse.beam_length:
		return 0.0
	return interval


## 0..1 progress of this survivor's current flare, or -1 between flares.
func flare_progress(index: int) -> float:
	var interval := interval_for(index)
	if interval <= 0.0:
		return -1.0
	var offset := fposmod(manager.survivors[index].survivor_id * 1.37, interval)
	var t := fposmod(_time - offset, interval)
	return t / FLARE_SECONDS if t < FLARE_SECONDS else -1.0


func _draw() -> void:
	if manager == null or manager.level == null or not manager.round_active:
		return
	for index in range(manager.survivors.size()):
		var progress := flare_progress(index)
		if progress < 0.0:
			continue
		var at := manager.survivors[index].position
		# A ring on the water where the flare was fired.
		draw_arc(at, 8.0 + progress * 30.0, 0.0, TAU, 28, Color(RED, 0.55 * (1.0 - progress)), 2.0, true)
		var climb := minf(progress / 0.55, 1.0)
		var top := at + Vector2(0, -RISE * ease(climb, 0.4))
		if progress < 0.55:
			draw_line(at, top, Color(SPARK, 0.45), 1.5, true)
			draw_circle(top, 3.0, SPARK)
		else:
			# The burst: a red star of short rays, fading.
			var burst := (progress - 0.55) / 0.45
			for ray in range(8):
				var direction := Vector2.from_angle(ray * TAU / 8.0)
				draw_line(top + direction * (3.0 + 6.0 * burst), top + direction * (7.0 + 14.0 * burst), Color(RED, 1.0 - burst), 2.0, true)
			draw_circle(top, 4.0 * (1.0 - burst) + 1.0, Color(SPARK, 1.0 - burst))
