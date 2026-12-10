extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/tools/oxygen_report.gd -- [seeds]
## The oxygen pressure of every level over many seeded layouts (Phase 4 audit): for the starting
## boat (and the best upgrades reachable there), the best plan's tightest share of air at a pickup
## (LevelPlanner, real routes), the beginner model's share, and how many budgets the geometry
## raised above the level file's own.

const BEST := [[1, 0], [1, 0], [2, 0], [2, 1], [3, 2], [2, 2], [3, 1], [3, 2], [3, 2], [3, 2]]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var manager: RescueGameManager = main.get("manager")
	var boat := manager.boat
	var hull := (boat.get_node("CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	var planner := LevelPlanner.new(RoutePlanner.new(boat, main.get_node("World"), hull.radius, 10.0), manager.harbor.global_position + Vector2(-38, 0))
	var seeds := 30
	for argument in OS.get_cmdline_user_args():
		seeds = int(argument)
	for index in range(manager.levels.size()):
		manager.load_level(index)
		var level := manager.level
		var start_sum := 0.0
		var start_worst := INF
		var best_sum := 0.0
		var raised := 0
		var total := 0
		var air_sum := 0.0
		for layout_seed in range(1, seeds + 1):
			manager.next_layout_seed = layout_seed
			manager.prepare_round()
			planner.set_keep_out(WhirlpoolLayout.route_keep_out(manager.active_whirlpools()))
			var list: Array = []
			var authored: Array = []
			for k in range(manager.survivors.size()):
				var person := manager.survivors[k]
				if person.state == Survivor.State.ACTIVE:
					list.append({"id": person.survivor_id, "position": person.position, "oxygen": person.oxygen_duration})
					authored.append(level.survivors[k].oxygen_seconds)
					air_sum += person.oxygen_duration
			var air: Array = list.map(func(p: Dictionary) -> float: return p["oxygen"])
			air.sort()
			authored.sort()
			for k in range(air.size()):
				total += 1
				if air[k] > authored[k] + 0.1:
					raised += 1
			var wait := 1.0 + level.boat_delay_after_mouse + 3.0 if level.boat_waits_for_mouse else 0.0
			var plan := planner.best_plan(list, 1, boat.base_speed, wait, true)
			start_sum += plan["min_ratio"]
			start_worst = minf(start_worst, plan["min_ratio"])
			var config: Array = BEST[index]
			var fast := planner.best_plan(list, config[0], boat.base_speed * (1.0 + config[1] * boat.speed_bonus_per_level), wait, true)
			best_sum += fast["min_ratio"]
		print("OXYGEN Level %d: starting boat tightest air share mean %.0f%% worst %.0f%% | best loadout %s mean %.0f%% | budgets raised by geometry %d/%d | mean air %.0f s" % [
			index + 1, start_sum / seeds * 100.0, start_worst * 100.0, str(BEST[index]), best_sum / seeds * 100.0, raised, total, air_sum / total])
	main.queue_free()
	quit(0)
