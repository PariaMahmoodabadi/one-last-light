extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/tools/layout_report.gd -- [seeds]
## Prints, per level, how the procedural layout fares over many seeds: random or fallback, how many
## rock layouts were drawn, and the time one attempt's generation takes.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	var manager: RescueGameManager = main.get("manager")
	var seeds := 100
	var only := 0
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() > 0:
		seeds = int(arguments[0])
	if arguments.size() > 1:
		only = int(arguments[1])
	for index in range(manager.levels.size()):
		if only != 0 and index + 1 != only:
			continue
		manager.load_level(index)
		var sources := {}
		var draws := 0
		var worst_draws := 0
		var slowest := 0.0
		var started := Time.get_ticks_usec()
		for layout_seed in range(1, seeds + 1):
			manager.next_layout_seed = layout_seed
			var t := Time.get_ticks_usec()
			manager.prepare_round()
			slowest = maxf(slowest, (Time.get_ticks_usec() - t) / 1000.0)
			sources[manager.hazard_layout_source] = int(sources.get(manager.hazard_layout_source, 0)) + 1
			if manager.hazard_layout_source != "random":
				print("  fallback at seed %d" % layout_seed)
			draws += manager.layout_rock_draws
			worst_draws = maxi(worst_draws, manager.layout_rock_draws)
		print("LAYOUT Level %d: %s, rock draws mean %.2f max %d, generation mean %.0f ms, slowest %.0f ms" % [
			index + 1, str(sources), float(draws) / seeds, worst_draws, (Time.get_ticks_usec() - started) / 1000.0 / seeds, slowest])
	main.queue_free()
	quit(0)
