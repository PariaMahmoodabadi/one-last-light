extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/tools/defect_evidence.gd -- [seeds]
## Before/after evidence for the two Phase 2 defects, written to run unchanged on the Phase 2 commit
## (977d247, copied into a worktree of it) and on the current code:
## 1. Level 10: how many seeded layouts have fewer than three live whirlpools (Phase 2's "reduced").
## 2. Level 3: how many seeded layouts x states show the whirlpool tip over a survivor (its painted
##    figure and AIR readout), the island, tower, harbor, HUD bars or the whirlpool's eye.
## Seeds: Phase 2 seeds layout.rng directly; the current code takes next_layout_seed. Either way
## every seed is a different layout; the counts are what compare.

var main: Node
var manager: RescueGameManager


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager")
	var arguments := OS.get_cmdline_user_args()
	var seeds := int(arguments[0]) if arguments.size() > 0 else 120
	var phase := "current" if "next_layout_seed" in manager else "phase 2 (977d247)"
	# 1. Level 10.
	manager.load_level(9)
	var short: Array[String] = []
	var sources: Dictionary = {}
	for layout_seed in range(1, seeds + 1):
		_seed(layout_seed)
		manager.prepare_round()
		var live := manager.active_whirlpools().size()
		var source := str(manager.get("hazard_layout_source"))
		sources[source] = int(sources.get(source, 0)) + 1
		if live != 3:
			short.append("%d (%d live, %s)" % [layout_seed, live, source])
	print("EVIDENCE %s, Level 10: %d of %d seeded layouts have fewer than 3 live whirlpools %s; sources %s" % [phase, short.size(), seeds, str(short.slice(0, 12)), str(sources)])
	for layout_seed in [11, 44, 55]:
		_seed(layout_seed)
		manager.prepare_round()
		print("EVIDENCE %s, Level 10 seed %d: %d live whirlpools (%s)" % [phase, layout_seed, manager.active_whirlpools().size(), str(manager.get("hazard_layout_source"))])
	# 2. Level 3.
	var covered := 0
	var shown := 0
	var examples: Array[String] = []
	var kinds: Dictionary = {}
	for layout_seed in range(1, seeds + 1):
		for state in ["start", "all found", "all found, red"]:
			main.call("_leave_level")
			manager.load_level(2)
			_seed(layout_seed)
			manager.start_round()
			if state != "start":
				for person in manager.survivors:
					person.discover()
					person.visible = true # (fixture) everyone found at once
					if state == "all found, red":
						person.oxygen_remaining = person.oxygen_duration * Survivor.CRITICAL_RATIO * 0.5 # (fixture)
			main.call("_show_whirlpool_tip")
			var tip := main.get("_whirlpool_tip") as Control
			if tip == null or not tip.visible:
				continue
			shown += 1
			var rect := tip.get_global_rect()
			var hit: Array[String] = []
			for area in _must_avoid():
				if rect.intersects(area[1]):
					hit.append(area[0])
					kinds[area[0].get_slice(" ", 0)] = int(kinds.get(area[0].get_slice(" ", 0), 0)) + 1
			if not hit.is_empty():
				covered += 1
				if examples.size() < 8:
					examples.append("seed %d (%s): %s" % [layout_seed, state, ", ".join(hit)])
			main.call("_hide_whirlpool_tip")
	print("EVIDENCE %s, Level 3: the tip covered something in %d of %d shown tips (%d layouts x 3 states); by kind %s; e.g. %s" % [phase, covered, shown, seeds, str(kinds), str(examples)])
	main.queue_free()
	quit(0)


func _seed(layout_seed: int) -> void:
	if "next_layout_seed" in manager:
		manager.set("next_layout_seed", layout_seed)
	else:
		manager.layout.rng.seed = layout_seed


## [what, rect]: the same areas as layout_suite's _tip_must_avoid, computed the same way in both versions.
func _must_avoid() -> Array:
	var areas: Array = []
	for person in manager.survivors:
		if person.state != Survivor.State.ACTIVE and person.state != Survivor.State.DORMANT:
			continue
		areas.append(["survivor %02d" % person.survivor_id, Rect2(person.global_position + Vector2(-41, -41), Vector2(82, 86))])
		areas.append(["readout %02d" % person.survivor_id, Rect2(person.global_position + Vector2(-32, -16), Vector2(64, 58))])
	areas.append(["island/tower", manager.lighthouse.art_rect()])
	areas.append(["lighthouse-label", manager.lighthouse.label_rect()])
	areas.append(["harbor", Rect2(manager.harbor.global_position - Vector2(80, 80), Vector2(200, 160))])
	areas.append(["harbor-sign", manager.harbor.sign_rect()])
	areas.append(["header", GameArt.HEADER_RECT])
	areas.append(["footer", Rect2(GameArt.HEADER_RECT.position.x, 582, GameArt.HEADER_RECT.size.x, 55)])
	var pool: Whirlpool = manager.whirlpools[0]
	var r := pool.outer_radius()
	areas.append(["whirlpool-eye", Rect2(pool.global_position - Vector2(r, r) * 0.45, Vector2(r, r) * 0.9)])
	return areas
