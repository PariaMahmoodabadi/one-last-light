extends SceneTree
## Authoring aid, not a test: godot --headless --path . --script res://tests/tools/whirlpool_report.gd [-- seeds]
## For every level with whirlpools: how often the random placement succeeds (and how long an
## attempt's layout takes), and a fallback set of spots that satisfies every rule with the level
## file's own survivors (paste into the level's whirlpool_fallback).

var main: Node
var manager: RescueGameManager


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await physics_frame
	manager = main.get("manager")
	var seeds := 60
	for argument in OS.get_cmdline_user_args():
		seeds = int(argument)
	for index in range(manager.levels.size()):
		var level := manager.levels[index]
		if level.whirlpool_count == 0:
			continue
		manager.load_level(index)
		var fallback := _find_fallback(level)
		print("FALLBACK Level %d: %s" % [level.level_number, str(fallback)])
		var random := 0
		var slowest := 0.0
		var total := 0.0
		for layout_seed in range(1, seeds + 1):
			manager.layout.rng.seed = layout_seed
			var started := Time.get_ticks_usec()
			manager.prepare_round()
			var spent := (Time.get_ticks_usec() - started) / 1000.0
			slowest = maxf(slowest, spent)
			total += spent
			if manager.hazard_layout_source == "random":
				random += 1
		print("PLACEMENT Level %d: %d whirlpools, random layout in %d/%d attempts, prepare_round %.0f ms on average, %.0f ms at most" % [
			level.level_number, level.whirlpool_count, random, seeds, total / seeds, slowest])
	quit(0)


## Greedy: each whirlpool goes where it is furthest from every trip line (berth to a level file
## survivor), among the spots that satisfy WhirlpoolLayout's rules, keep those survivors out of the
## pull and leave every route fair. The balance suite then plays the result.
func _find_fallback(level: LevelDefinition) -> Array:
	var chosen: Array = []
	var harbor := manager.harbor.global_position
	var people: Array = []
	for spec in level.survivors:
		people.append(spec.position)
	var gap := manager.whirlpools[0].outer_radius() + WhirlpoolLayout.SURVIVOR_MARGIN
	for count in range(level.whirlpool_count):
		var candidates: Array = []
		for x in range(40, 1120, 10):
			for y in range(125, 562, 10):
				var point := Vector2(x, y)
				if not manager.whirlpool_layout.valid(point, chosen, harbor, people, gap):
					continue
				var score := INF
				for person: Vector2 in people:
					score = minf(score, Geometry2D.get_closest_point_to_segment(point, manager.boat_spawn, person).distance_to(point))
				candidates.append([score, point])
		candidates.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var found := false
		for candidate: Array in candidates:
			var spots := chosen.duplicate()
			spots.append(candidate[1])
			_place(spots)
			if manager.whirlpool_layout_fair(people):
				chosen.append(candidate[1])
				found = true
				break
		if not found:
			return []
	_place(chosen)
	return chosen


func _place(spots: Array) -> void:
	for index in range(manager.whirlpools.size()):
		manager.whirlpools[index].position = spots[index] if index < spots.size() else Vector2(-9999, -9999)
