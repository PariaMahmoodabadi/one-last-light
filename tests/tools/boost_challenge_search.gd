extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/tools/boost_challenge_search.gd -- <level> [seeds] [first seed]
## Finds seeded layouts where the Oxygen Boost decides three stars for a starting boat that rescues
## "nearest first" (one per trip). Candidates from the planner are confirmed by playing them with
## RescueBot (keys and E on the real scene): without the boost someone is picked up in the red and
## nobody drowns; +15 s, pressed just before that pickup, would lift everyone clear. Margins keep the
## result robust against steering noise.

const RED_MARGIN := 0.02 ## Share of air below the red line without the boost.
const LIFT_MARGIN := 0.05 ## Share of air above the red line with +15 s.
const SAFE_MARGIN := 0.03 ## Everyone else stays this far above it.

var main: Node
var manager: RescueGameManager
var bot: RescueBot
var shares: Dictionary = {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager")
	bot = RescueBot.new(self, manager, main.get_node("World"))
	var arguments := OS.get_cmdline_user_args()
	var number := int(arguments[0]) if arguments.size() > 0 else 6
	var seeds := int(arguments[1]) if arguments.size() > 1 else 200
	var first := int(arguments[2]) if arguments.size() > 2 else 1
	var found := 0
	for layout_seed in range(first, first + seeds):
		main.call("_leave_level")
		manager.economy.reset_campaign()
		manager.load_level(number - 1)
		manager.next_layout_seed = layout_seed
		manager.start_round()
		for person in manager.survivors: # Survivors are made per level.
			if not person.picked_up.is_connected(_record):
				person.picked_up.connect(_record)
		main.call("_hide_whirlpool_tip")
		manager.lighthouse.set_process(false)
		bot.refresh_routes()
		bot.failed = false
		var list := bot.people()
		var order: Array = range(list.size())
		order.sort_custom(func(a: int, b: int) -> bool: return bot.planner.distance(bot.planner.harbor_gate, list[a]["position"]) < bot.planner.distance(bot.planner.harbor_gate, list[b]["position"]))
		var replay := bot.planner._replay(list, order, (1 << maxi(list.size() - 1, 0)) - 1, 1, manager.boat.base_speed, RescueBot.DECISION_SECONDS)
		var near := false
		for entry: Dictionary in list:
			var share: float = replay["reserves"][entry["id"]] / entry["oxygen"]
			near = near or (share < Survivor.CRITICAL_RATIO + 0.08 and share > -0.1)
		if not near:
			continue
		var trips: Array = []
		for index: int in order:
			trips.append([list[index]["id"]])
		shares.clear()
		await bot.play({"trips": trips})
		await bot.finish_last_signal(1, manager.boat.base_speed)
		if OS.get_environment("CHALLENGE_DEBUG") != "":
			var low: Array = []
			for id in shares:
				low.append("%02d:%.0f%%" % [id, shares[id][0] / shares[id][1] * 100.0])
			print("  seed %d: lost %d result %d failed %s %s | planned %s" % [layout_seed, manager.lost_count, manager.result, bot.fail_reason, str(low), str(list.map(func(e: Dictionary) -> String: return "%02d:%.0f%%" % [e["id"], replay["reserves"][e["id"]] / e["oxygen"] * 100.0]))])
		if manager.lost_count > 0 or manager.result != RescueGameManager.Result.VICTORY or bot.failed:
			continue
		var red: Array = []
		var ok := true
		for id in shares:
			var air: float = shares[id][0]
			var base: float = shares[id][1]
			var share := air / base
			if share < Survivor.CRITICAL_RATIO - RED_MARGIN and (air + RescueGameManager.BOOST_SECONDS) / base > Survivor.CRITICAL_RATIO + LIFT_MARGIN:
				red.append(id)
			elif share < Survivor.CRITICAL_RATIO + SAFE_MARGIN:
				ok = false
		if ok and not red.is_empty():
			found += 1
			print("CHALLENGE Level %d seed %d: nearest-first (played) picks up %s in the red, stars %d; +%d s just before that pickup lifts everyone clear (order %s, shares %s)" % [
				number, layout_seed, str(red), manager.level_stars, int(RescueGameManager.BOOST_SECONDS), str(trips.map(func(t: Array) -> int: return t[0])),
				str(red.map(func(id: int) -> String: return "%02d %.0f%%" % [id, shares[id][0] / shares[id][1] * 100.0]))])
			if found >= 5:
				break
	print("CHALLENGE search: %d found in Level %d" % [found, number])
	bot.release()
	main.queue_free()
	quit(0)


func _record(person: Survivor) -> void:
	shares[person.survivor_id] = [person.oxygen_remaining, person.base_oxygen]
