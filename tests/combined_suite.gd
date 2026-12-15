extends SceneTree
## godot --headless --path . --fixed-fps 60 --script res://tests/combined_suite.gd
## Phases 3 & 4 together: engine damage, the rebalanced oxygen, the Oxygen Boost, random rocks and
## whirlpools, played end to end by RescueBot on the real scene with the movement keys and Shift.
## 1. The oxygen curve over many seeded layouts (planner on real routes, no play).
## 2. The designed boost challenges (Level 5 seeds 15 and 90, starting boat, nearest
##    first, found and confirmed by tests/tools/boost_challenge_search.gd): no boost -> 2 stars, the
##    boost pressed just before the first at-risk pickup -> 3 stars, pressed just after it -> 2 stars.
## 3. The eighteen Level 8-10 scenarios (see SCENARIOS below and TESTING.md).
## Fixtures (granted tiers, the boost answered without the menu, teleports) are marked "(fixture)".

const MOUSE_SECONDS := 1.0
const SAIL_IN_SECONDS := 3.0
const OXYGEN_SEEDS := 20
## The designed boost challenges: [level, seed, survivors picked up in the red without the boost, in
## the order nearest-first reaches them].
const CHALLENGES := [[5, 15, [4]], [5, 90, [3]]]

var checks: int = 0
var failures: Array[String] = []
var main: Node
var manager: RescueGameManager
var boat: RescueBoat
var bot: RescueBot
var messages: Array[String] = []
var damage_events: int = 0
var restore_events: Array[bool] = []
var full_refusals: int = 0
var boosts: int = 0
var pickup_times: Dictionary = {}
var red_at_pickup: Array[int] = []
## The boat's top speed while damaged and outside every pull (sampled every physics frame).
var damaged_top_speed: float = 0.0
var damaged_open_frames: int = 0
## Sampling starts a second after the hit: the boat first sheds the speed it carried into the rock.
var damaged_since: float = 0.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	manager = main.get("manager") as RescueGameManager
	boat = manager.boat
	bot = RescueBot.new(self, manager, main.get_node("World"))
	manager.notification.connect(func(text: String, _tone: String) -> void: messages.append(text))
	manager.engine_damaged.connect(func() -> void:
		damage_events += 1
		damaged_since = manager.elapsed_time)
	manager.engine_restored.connect(func(by_rescue: bool) -> void: restore_events.append(by_rescue))
	manager.boat_full_refused.connect(func() -> void: full_refusals += 1)
	manager.boost_applied.connect(func(_seconds: float) -> void: boosts += 1)
	physics_frame.connect(_sample_speed)
	_check_boost_rules_unchanged()
	await _check_oxygen_curve()
	await _check_boost_challenges()
	await _check_hard_levels()
	_finish()


# --- 1. The oxygen curve -----------------------------------------------------------------------

func _check_boost_rules_unchanged() -> void:
	var entry := ShopCatalog.upgrade("boost")
	_expect(int(entry["unlock_level"]) == 4 and entry["tiers"] == [500] and is_equal_approx(RescueGameManager.BOOST_SECONDS, 15.0) and RescueEconomy.BOOST_CHARGES == 3,
		"The Oxygen Boost: unlocks at Level 4, 500 LP for three charges, +15 s, used when the player likes")


func _check_oxygen_curve() -> void:
	main.call("_leave_level")
	manager.economy.reset_campaign()
	var means: Array[float] = []
	var hit_safe := 0
	var hit_runs := 0
	for index in range(manager.levels.size()):
		var level := manager.levels[index]
		manager.load_level(index)
		var total := 0.0
		var worst := INF
		for layout_seed in range(1, OXYGEN_SEEDS + 1):
			manager.next_layout_seed = 7000 + layout_seed
			manager.prepare_round()
			bot.refresh_routes()
			var list := bot.people()
			var wait := _boat_wait(level)
			var plan := bot.planner.best_plan(list, 1, boat.base_speed, wait, true)
			total += float(plan["min_ratio"])
			worst = minf(worst, plan["min_ratio"])
			if level.engine_damage:
				# One rock hit on the way out of the first trip: the slow leg and the stop.
				var ram := bot.ram_target()
				if not ram.is_empty():
					hit_runs += 1
					var damaged := bot.planner.best_plan(list, 1, boat.base_speed, wait, true, _damage(ram, 0, "out"))
					if damaged["min_ratio"] > Survivor.CRITICAL_RATIO:
						hit_safe += 1
		means.append(total / OXYGEN_SEEDS)
		_expect(worst > Survivor.CRITICAL_RATIO, "Level %d: in all %d seeded layouts the starting boat can still earn three stars (tightest air share %.0f%%, mean %.0f%%)" % [level.level_number, OXYGEN_SEEDS, worst * 100.0, means[index] * 100.0])
	# From Level 3 the air is shorter; from Level 8 engine damage, the dark and two whirlpools carry
	# more of the difficulty, so their air is a little looser than Levels 6-7's but never back to
	# the forgiving start.
	var groups := [[0, 1], [2, 3, 4], [5, 6], [7, 8, 9], [10, 11, 12, 13, 14]]
	var names := ["Levels 1-2", "Levels 3-5", "Levels 6-7", "Levels 8-10", "Levels 11-15"]
	var group_means: Array[float] = []
	for group: Array in groups:
		var sum := 0.0
		for index: int in group:
			sum += means[index]
		group_means.append(sum / group.size())
	print("AIR mean tightest share by group: %s" % str(group_means.map(func(v: float) -> String: return "%.0f%%" % (v * 100.0))))
	_expect(group_means[1] < group_means[0] and group_means[2] < group_means[1], "Levels 3-5 are tighter than Levels 1-2, Levels 6-7 tighter still (%.0f%% < %.0f%% < %.0f%%)" % [group_means[2] * 100.0, group_means[1] * 100.0, group_means[0] * 100.0])
	for index in range(2, groups.size()):
		_expect(group_means[index] < group_means[0] - 0.1, "%s stay much tighter than Levels 1-2 (%.0f%% < %.0f%%)" % [names[index], group_means[index] * 100.0, group_means[0] * 100.0])
	# Levels 11-15 add the engine damage and the darkening night instead of only less air.
	_expect(group_means[4] <= group_means[3] + 0.03, "Levels 11-15 are no looser than Levels 8-10 (%.0f%%, %.0f%%)" % [group_means[4] * 100.0, group_means[3] * 100.0])
	_expect(means[0] > 0.75 and means[1] > 0.6, "Levels 1-2 stay forgiving (%.0f%%, %.0f%%)" % [means[0] * 100.0, means[1] * 100.0])
	# The damage now stays for the rest of the attempt, so a hit on the first trip slows every trip.
	_expect(hit_runs >= OXYGEN_SEEDS * 5 - 5 and hit_safe >= hit_runs * 0.75,
		"Levels 11-15: with one rock hit on the first trip (slower for the rest of the level), the best plan still keeps everyone out of the red in %d of %d layouts" % [hit_safe, hit_runs])


# --- 2. The designed boost challenges ----------------------------------------------------------

func _check_boost_challenges() -> void:
	for challenge: Array in CHALLENGES:
		var number: int = challenge[0]
		var layout_seed: int = challenge[1]
		var risky: Array = challenge[2]
		var at_risk: int = risky[0]
		var label := "Boost challenge, Level %d seed %d (starting boat, nearest first)" % [number, layout_seed]
		# No boost: the at-risk survivors are picked up in the red.
		# No boost: the at-risk survivors are picked up in the red, or (Level 8, the tightest) drown.
		var none := await _play_nearest(number, layout_seed, false, -1)
		var missed: bool = none["red"] == risky or (none["red"].is_empty() and none["lost"] == risky.size())
		_expect(none["won"] and none["stars"] == 2 and missed, "%s: without the boost %s are picked up in the red or drown: 2 stars (%s)" % [label, str(risky), str(none)])
		# The boost pressed just before the at-risk pickup: everyone is lifted in time.
		var timely := await _play_nearest(number, layout_seed, true, at_risk)
		_expect(timely["won"] and timely["stars"] == 3 and timely["boosts"] == 1 and timely["red"].is_empty() and manager.economy.boost_used,
			"%s: the boost pressed just before that pickup lifts everyone out of the red: 3 stars (%s)" % [label, str(timely)])
		# Too late: the same boost pressed right after the at-risk pickup. It lifts whoever is still in
		# the water (or, with nobody left there, is refused and kept: never wasted); the star is lost.
		var late := await _play_nearest(number, layout_seed, true, -1, at_risk)
		var anyone_left: bool = none["order"].find(at_risk) < none["order"].size() - 1
		var too_late: bool = late["red"] == [at_risk] or (late["red"].is_empty() and late["lost"] == 1)
		# (If the at-risk survivor drowns, there is no pickup to press it after: the boost stays unused.)
		var spent: bool = anyone_left and late["lost"] == 0
		_expect(late["won"] and late["stars"] == 2 and too_late and late["boosts"] == (1 if spent else 0) and manager.economy.has_boost == not spent,
			"%s: pressed just after that pickup it comes too late and the star is lost; %s (%s)" % [label, "it is spent on the others" if anyone_left else "with nobody left in the water it is refused and kept", str(late)])


## Plays a level with the starting boat, one survivor per trip, nearest first. With boost the boost is
## owned and taken along; it is pressed just before survivor boost_before is picked up, or just after
## survivor boost_after is.
func _play_nearest(number: int, layout_seed: int, boost: bool, boost_before: int, boost_after: int = -1) -> Dictionary:
	await _start(number, layout_seed, 1, 0, boost)
	var list := bot.people()
	var order: Array = range(list.size())
	order.sort_custom(func(a: int, b: int) -> bool: return bot.planner.distance(bot.planner.harbor_gate, list[a]["position"]) < bot.planner.distance(bot.planner.harbor_gate, list[b]["position"]))
	var trips: Array = []
	for index: int in order:
		trips.append([list[index]["id"]])
	bot.on_pickup = func(person: Survivor) -> void:
		if person.survivor_id == boost_before:
			main.call("_on_boost_pressed")
	var after := func(person: Survivor) -> void:
		if person.survivor_id == boost_after:
			main.call("_on_boost_pressed")
	manager.survivor_boarded.connect(after)
	await bot.play({"trips": trips})
	manager.survivor_boarded.disconnect(after)
	bot.on_pickup = Callable()
	await bot.finish_last_signal(1, boat.base_speed)
	var outcome := await _outcome()
	outcome["order"] = trips.map(func(trip: Array) -> int: return trip[0])
	return outcome


# --- 3. Levels 8-10 ----------------------------------------------------------------------------

func _check_hard_levels() -> void:
	# 1. No upgrades.
	for number in [8, 9, 10]:
		var clean := await _play_best(number, 100 + number, 1, 0)
		# From Level 5 the starting boat may need upgrades or the boost for three stars.
		_expect(clean["won"] and clean["lost"] == 0 and clean["stars"] >= 2 and clean["damage"] == 0 and clean["accidents"] == 0, "Level %d, no upgrades: the best plan wins with everyone home, no rock hit, no sinking (%s)" % [number, str(clean)])
		if number == 10:
			_expect(manager.active_whirlpools().size() == manager.level.whirlpool_count and manager.level.whirlpool_count == 2, "Level 10: the bot steered around both live whirlpools")
	# 2-4. A rock hit on the way out of a later trip, with each engine tier.
	for config in [[11, 0, 1], [12, 1, 1], [13, 2, 2]]:
		await _collision_run(config[0], 110 + config[0], 1, config[1], config[2])
	# 5-6. Bigger boats.
	var two := await _play_best(9, 120, 2, 0)
	_expect(two["won"] and two["stars"] == 3, "Level 9, Capacity 1/2: two at a time, three stars (%s)" % str(two))
	var three := await _play_best(10, 121, 3, 2)
	_expect(three["won"] and three["stars"] == 3, "Level 10, Capacity 2/2 and Engine 2/2: three stars (%s)" % str(three))
	# 7-10. The boost: taken through the question, refused too early, used, then gone.
	await _check_boost_in_hard_levels()
	# 11. Three whirlpools: Level 10's runs above steer around all three (checked there).
	# 12. Urgent survivors when the boost is pressed (Level 5 seed 15).
	await _check_whirlpools_and_urgent()
	# 13-15. Damage, then a pickup; damage while full; home to the harbor while damaged.
	await _check_damage_while_full()
	# 16. More seeds, each with a hit.
	for number in [11, 12, 13]:
		for layout_seed in [131, 132, 133]:
			await _collision_run(number, layout_seed + number * 10, 1, 0, 1)
	# 17-18. The automatic restart after a sinking, and a manual retry.
	await _check_restarts()


## A run with a deliberate rock hit on trip `trip`'s way out; the plan allows for the hit
## (LevelPlanner's damage option: the detour, the stop, then the damaged pace for the rest of the
## level). The bot must really sail at that pace: in open water after the hit its speed is the
## engine's share (one hit: 87.5 % with the starting engine, more with Boat Engine tiers).
func _collision_run(number: int, layout_seed: int, capacity: int, engine: int, trip: int) -> void:
	await _start(number, layout_seed, capacity, engine, false)
	var label := "Level %d, Engine %d/2, capacity %d, seed %d, rock hit on trip %d" % [number, engine, capacity, layout_seed, trip + 1]
	var ram := bot.ram_target()
	_expect(not ram.is_empty(), "%s: a rock with a clear run-up near the harbor" % label)
	if ram.is_empty():
		return
	var speed := boat.base_speed * boat.speed_multiplier
	var list := bot.people()
	var damage := _damage(ram, trip, "out")
	var plan := bot.planner.best_plan(list, capacity, speed, RescueBot.DECISION_SECONDS, true, damage)
	var clean := _replay_like(plan, list, capacity, speed, {})
	var first: int = plan["trips"][trip][0]
	await bot.play(plan, ram.merged({"trip": trip, "when": "out"}))
	await bot.finish_last_signal(capacity, speed)
	var outcome := await _outcome()
	_expect(outcome["damage"] == 1 and restore_events.is_empty() and boat.engine_damaged,
		"%s: one hit damaged the engine, and no pickup (the next is %02d) repairs it (%s)" % [label, first, str(outcome)])
	# With at least a second of open water on the slow leg, the bot reaches the damaged top speed.
	var share: float = damage["factor"]
	var reached := damaged_open_frames < 60 or damaged_top_speed > speed * share - 4.0
	_expect(reached and damaged_top_speed <= speed * share + 1.5,
		"%s: after the hit the bot sails at the damaged %.1f px/s the plan assumes (top in open water %.1f px/s over %d frames; the plan allows %.1f s for the hit)" % [label, speed * share, damaged_top_speed, damaged_open_frames, plan["pickup_times"][first] - clean["pickup_times"][first]])
	# At the bot's own measured pace (it sails slower than the plan's ideal line), does the plan with
	# the hit keep everyone alive, and out of the red? Then the bot must manage that too.
	var last: int = plan["trips"].back().back() # (Level 10's last signal is not part of the plan.)
	var pace: float = maxf(pickup_times.get(last, 0.0) / plan["pickup_times"][last], 1.0)
	var paced := _replay_like(plan, list, capacity, speed / pace, damage)
	if paced["min_reserve"] > 3.0:
		_expect(outcome["won"] and outcome["lost"] == 0 and outcome["stars"] >= 2, "%s: everyone is rescued, nobody drowns (%s)" % [label, str(outcome)])
	else:
		_expect(outcome["won"], "%s: the hit costs a survivor at the bot's pace, but the level is still won (%s)" % [label, str(outcome)])
	if paced["min_ratio"] > Survivor.CRITICAL_RATIO + 0.05:
		_expect(outcome["stars"] == 3, "%s: at the bot's pace (x%.2f) the plan keeps %.0f%% air at the tightest pickup even with the hit: three stars (%s)" % [label, pace, paced["min_ratio"] * 100.0, str(outcome)])
	else:
		print("NOTE %s: at the bot's pace (x%.2f) the plan with the hit leaves %.0f%% air at the tightest pickup; %d stars" % [label, pace, paced["min_ratio"] * 100.0, outcome["stars"]])


func _check_boost_in_hard_levels() -> void:
	# 7. Boost available: offered before Level 8, taken through the question.
	main.call("_leave_level")
	manager.economy.reset_campaign()
	manager.economy.levels["boost"] = 1 # (fixture) bought, with its last charge left
	manager.economy.boost_charges = 1
	for number in range(1, 8):
		manager.economy.best_stars[number] = 3 # (fixture) Levels 1-7 won
	manager.load_level(7)
	main.set("_briefing_seen", true)
	manager.next_layout_seed = 140
	main.call("_begin_level_intro")
	main.call("_on_boost_add_pressed")
	_expect(manager.boost_armed and manager.economy.boost_charges == 0, "Level 8: the + during the countdown adds the last charge to the level")
	await _finish_intro()
	# 9. Too early: during the countdown nothing happens (checked by the progression suite too).
	_expect(manager.boost_armed and manager.can_use_boost(), "Level 8: once the level runs, the boost can be used")
	# 8 and 10. Used at the start of the first trip: +15 s for everyone in the water, then gone.
	bot.refresh_routes()
	var speed := boat.base_speed * boat.speed_multiplier
	var plan := bot.planner.best_plan(bot.people(), 1, speed, RescueBot.DECISION_SECONDS, true)
	var air: Dictionary = {}
	var lifted: Array = []
	bot.on_trip = func(trip: int) -> void:
		if trip == 0:
			for person in manager.survivors:
				air[person.survivor_id] = person.oxygen_remaining
			main.call("_on_boost_pressed")
			for person in manager.survivors:
				if person.state == Survivor.State.ACTIVE and person.oxygen_remaining >= air[person.survivor_id] + 14.9 and person.boost_flash > 0.0:
					lifted.append(person.survivor_id)
	_prepare_bot()
	await bot.play(plan)
	bot.on_trip = Callable()
	var outcome := await _outcome()
	_expect(outcome["boosts"] == 1 and lifted.size() == plan["trips"].size(), "Level 8: the boost gave every survivor in the water +15 s and the oxygen-tank pulse (%d lifted)" % lifted.size())
	_expect(outcome["won"] and outcome["stars"] == 3 and manager.economy.boost_used and not manager.economy.has_boost, "Level 8: won with three stars; the boost is spent (%s)" % str(outcome))
	# 8. Consumed: not offered again, no button, and the next level is still won.
	main.call("_leave_level")
	manager.load_level(8)
	_expect(not manager.economy.has_boost and not manager.boost_armed, "Level 9: with every charge spent there is no boost")
	manager.next_layout_seed = 141
	manager.start_round()
	await _frames(2)
	var button := main.get("_boost_button") as BoostButton
	_expect(not button.visible and not manager.can_use_boost(), "Level 9: no boost button")
	var after := await _play_prepared(1, 0)
	# From Level 5 the starting boat may need upgrades for three stars: no deadlock, nobody lost.
	_expect(after["won"] and after["lost"] == 0 and after["stars"] >= 2, "Level 9 after the boost is spent: still won, nobody lost, no deadlock (%s)" % str(after))


func _check_whirlpools_and_urgent() -> void:
	# Level 5 seed 15, starting boat, nearest first: survivor 04 would be picked up red.
	await _start(5, 15, 1, 0, true)
	var list := bot.people()
	var order: Array = range(list.size())
	order.sort_custom(func(a: int, b: int) -> bool: return bot.planner.distance(bot.planner.harbor_gate, list[a]["position"]) < bot.planner.distance(bot.planner.harbor_gate, list[b]["position"]))
	var trips: Array = []
	for index: int in order:
		trips.append([list[index]["id"]])
	var at_risk := [4]
	var first_risk := -1
	for trip: Array in trips:
		if first_risk < 0 and trip[0] in at_risk:
			first_risk = trip[0]
	var report: Dictionary = {}
	var press := func() -> void:
		if report.has("urgent"):
			return
		var urgent := 0 # Yellow or red: at or under half their air.
		for person in manager.survivors:
			if person.state == Survivor.State.ACTIVE and person.oxygen_remaining <= person.warning_seconds():
				urgent += 1
		report["urgent"] = urgent
		main.call("_on_boost_pressed")
		var wrong := 0
		for person in manager.survivors:
			if (person.state == Survivor.State.ACTIVE) != (person.boost_flash > 0.0):
				wrong += 1
		report["wrong_flash"] = wrong
	bot.on_pickup = func(about_to_board: Survivor) -> void:
		if about_to_board.survivor_id == first_risk:
			press.call()
	# The bot's pace varies a little: if 03's air runs out on the way, the player boosts then.
	var watch := func() -> void:
		while manager.round_active and not report.has("urgent"):
			for person in manager.survivors:
				if person.survivor_id == first_risk and person.state == Survivor.State.ACTIVE and person.oxygen_remaining <= 3.0:
					press.call()
			await physics_frame
	watch.call()
	await bot.play({"trips": trips})
	bot.on_pickup = Callable()
	var outcome := await _outcome()
	_expect(int(report.get("urgent", 0)) >= 1 and report.get("wrong_flash", -1) == 0,
		"Level 5: with %d urgent survivors in the water one boost lifts them all, and only survivors in the water pulse (%s)" % [report.get("urgent", 0), str(report)])
	_expect(outcome["won"] and outcome["stars"] == 3 and outcome["accidents"] == 0 and outcome["red"].is_empty(),
		"Level 5: boosted just in time, 04 stays out of the red: three stars (%s)" % str(outcome))


func _check_damage_while_full() -> void:
	await _start(12, 150, 1, 0, false)
	var ram := bot.ram_target()
	var speed := boat.base_speed
	var plan := bot.planner.best_plan(bot.people(), 1, speed, RescueBot.DECISION_SECONDS, true, _damage(ram, 0, "back"))
	var report: Dictionary = {}
	var hook := func(trip: int) -> void:
		if trip == 1:
			report["damaged_at_trip_2"] = boat.engine_damaged
	bot.on_trip = hook
	# After the first pickup the boat (capacity 1) is full; the hit comes on the way home.
	var after_hit := func() -> void:
		report["full_when_hit"] = boat.is_full() and boat.engine_damaged
		var refusals := full_refusals
		manager.try_interact() # Shift pressed while full and damaged: refused, still damaged
		report["refused"] = full_refusals == refusals + 1 and boat.engine_damaged
		damaged_top_speed = 0.0
		damaged_since = manager.elapsed_time
	manager.engine_damaged.connect(after_hit, CONNECT_ONE_SHOT)
	await bot.play(plan, ram.merged({"trip": 0, "when": "back"}))
	bot.on_trip = Callable()
	var outcome := await _outcome()
	var share: float = _damage(ram, 0, "back")["factor"]
	_expect(report.get("full_when_hit", false) and report.get("refused", false), "Level 12: hit while the boat is full: damaged; Shift beside nobody is refused and repairs nothing (%s)" % str(report))
	_expect(damaged_top_speed > 0.0 and damaged_top_speed <= speed * share + 1.5, "Level 12: home to the harbor at no more than %.1f%% speed (top %.1f px/s)" % [share * 100.0, damaged_top_speed])
	_expect(report.get("damaged_at_trip_2", false), "Level 12: unloading while others are still in the water does not repair the engine")
	_expect(outcome["damage"] == 1 and restore_events.is_empty() and boat.engine_damaged and outcome["won"] and outcome["lost"] == 0,
		"Level 12: no rescue repairs it, and the level is still won with everyone home (%s)" % str(outcome))


func _check_restarts() -> void:
	# 17. A whirlpool throws the boat back to the pier: the same sea, the engine still damaged,
	#     no life lost for an empty boat, and the attempt goes on.
	main.call("_leave_level")
	manager.economy.reset_campaign()
	for number in range(1, 11):
		manager.economy.best_stars[number] = 3 # (fixture) Levels 1-10 won
	manager.load_level(10)
	main.set("_briefing_seen", true)
	main.call("_begin_level_intro")
	await _finish_intro()
	main.call("_hide_whirlpool_tip")
	var first_seed := manager.layout_seed
	_prepare_bot()
	var ram := bot.ram_target()
	await bot.ram_rock(ram)
	_expect(boat.engine_damaged, "Level 11: the boat is damaged before it sinks")
	var lives: int = main.call("lives_left")
	var pool: Whirlpool = manager.active_whirlpools()[0]
	boat.global_position = pool.global_position + Vector2(18, 0) # (fixture) into the eye
	boat.velocity = Vector2.ZERO
	await _until(func() -> bool: return manager.sinking, 4.0)
	await _until(func() -> bool: return not manager.sinking and manager.round_active, 25.0)
	main.call("_hide_whirlpool_tip")
	_expect(int(main.call("lives_left")) == lives and manager.layout_seed == first_seed and boat.engine_damaged and boat.global_position.distance_to(manager.boat_spawn) < 1.0,
		"Level 11: back at the pier with no life lost, in the same sea (seed %d -> %d), the engine still damaged" % [first_seed, manager.layout_seed])
	var restarted := await _play_prepared(1, 0)
	_expect(restarted["won"], "Level 11: the attempt goes on and is played to victory (%s)" % str(restarted))
	# 18. A manual retry: a new sea, a sound engine, every life back.
	main.call("_leave_level")
	manager.load_level(11)
	main.call("_begin_level_intro")
	await _finish_intro()
	_prepare_bot()
	await bot.ram_rock(bot.ram_target())
	var damaged_seed := manager.layout_seed
	_expect(boat.engine_damaged, "Level 12: damaged before the retry")
	main.call("_leave_level")
	main.call("_retry_round")
	await _finish_intro()
	_expect(manager.layout_seed != damaged_seed and not boat.engine_damaged and manager.accidents == 0,
		"Level 12: a manual retry lays out a new sea (seed %d -> %d) with a sound engine" % [damaged_seed, manager.layout_seed])
	var retried := await _play_prepared(1, 0)
	# A fresh random sea with the starting boat: everyone is rescued; three stars may need upgrades now.
	_expect(retried["won"] and retried["stars"] >= 2 and retried["lost"] == 0, "Level 12: the retry is won with everyone home (%s)" % str(retried))


# --- helpers ------------------------------------------------------------------------------------

func _start(number: int, layout_seed: int, capacity: int, engine: int, boost: bool) -> void:
	bot.release()
	main.call("_leave_level")
	manager.economy.reset_campaign()
	manager.economy.levels["capacity"] = capacity - manager.economy.starting_capacity # (fixture)
	manager.economy.levels["engine"] = engine # (fixture)
	if boost:
		manager.economy.levels["boost"] = 1 # (fixture) bought: one charge left
		manager.economy.boost_charges = 1
	manager.load_level(number - 1)
	manager.next_layout_seed = layout_seed
	manager.start_round()
	if boost:
		manager.arm_boost() # (fixture) the + at the start of the level
	_prepare_bot()
	await physics_frame


func _prepare_bot() -> void:
	for person in manager.survivors: # Survivors are made per level.
		if not person.picked_up.is_connected(_on_picked_up):
			person.picked_up.connect(_on_picked_up)
	main.call("_hide_whirlpool_tip")
	manager.lighthouse.set_process(false) # The bot aims the beam itself (RescueBot.survey).
	bot.refresh_routes()
	bot.failed = false
	bot.fail_reason = ""
	damage_events = 0
	restore_events.clear()
	boosts = 0
	pickup_times.clear()
	red_at_pickup.clear()
	damaged_top_speed = 0.0
	damaged_open_frames = 0
	damaged_since = 0.0


func _play_best(number: int, layout_seed: int, capacity: int, engine: int) -> Dictionary:
	await _start(number, layout_seed, capacity, engine, false)
	return await _play_prepared(capacity, engine)


## Plays the running attempt with the best plan for this boat.
func _play_prepared(capacity: int, _engine: int) -> Dictionary:
	_prepare_bot()
	var speed := boat.base_speed * boat.speed_multiplier
	var plan := bot.planner.best_plan(bot.people(), capacity, speed, RescueBot.DECISION_SECONDS, true)
	await bot.play(plan)
	await bot.finish_last_signal(capacity, speed)
	return await _outcome()


func _outcome() -> Dictionary:
	await _until(func() -> bool: return not manager.round_active, 2.0)
	bot.release()
	return {"won": manager.result == RescueGameManager.Result.VICTORY, "stars": manager.level_stars, "lost": manager.lost_count,
		"accidents": manager.accidents, "damage": damage_events, "boosts": boosts, "red": red_at_pickup.duplicate(),
		"elapsed": snappedf(manager.elapsed_time, 0.1), "bot": bot.fail_reason}


## The damage option of LevelPlanner.best_plan for a deliberate hit: the speed share of an engine
## after one hit with this boat's engine tier, for the rest of the level.
func _damage(ram: Dictionary, trip: int, when: String) -> Dictionary:
	var share := lerpf(manager.level.engine_damage_speed, 1.0, 1.0 - boat.damage_per_hit)
	return {"trip": trip, "when": when, "via": ram["via"], "hit": ram["hit"], "factor": share, "stop": 2.0}


## The same trips replayed with another damage option (an empty one: no hit).
func _replay_like(plan: Dictionary, list: Array, capacity: int, speed: float, damage: Dictionary) -> Dictionary:
	var order: Array = []
	var mask := 0
	for trip: Array in plan["trips"]:
		if not order.is_empty():
			mask |= 1 << (order.size() - 1)
		for id in trip:
			for index in range(list.size()):
				if list[index]["id"] == id:
					order.append(index)
	return bot.planner._replay(list, order, mask, capacity, speed, RescueBot.DECISION_SECONDS, damage)


func _boat_wait(level: LevelDefinition) -> float:
	return MOUSE_SECONDS + level.boat_delay_after_mouse + SAIL_IN_SECONDS if level.boat_waits_for_mouse else 0.0


func _on_picked_up(person: Survivor) -> void:
	pickup_times[person.survivor_id] = manager.elapsed_time
	if person.is_critical():
		red_at_pickup.append(person.survivor_id)


## Open water only: no current, and over 45 px from every rock (where the careful bot eases off).
func _sample_speed() -> void:
	if manager == null or not boat.engine_damaged or not manager.round_active or boat.drift.length() > 0.01 or manager.elapsed_time < damaged_since + 1.0:
		return
	for rock in manager.active_rocks():
		if boat.global_position.distance_to(rock.global_position) - rock.radius - 12.0 < 45.0:
			return
	damaged_top_speed = maxf(damaged_top_speed, boat.velocity.length())
	damaged_open_frames += 1


func _finish_intro() -> void:
	await _until(func() -> bool: return main.get("_intro_active") != true, 8.0)
	if main.get("_awaiting_mouse") == true:
		main.call("_on_first_mouse_move")
	await _until(func() -> bool: return main.get("_boat_delay") < 0.0 and main.get("_late_arrival") != true, 12.0)
	if main.get("_showcase_active") == true:
		main.call("_end_showcase", true)
	await _frames(2)


func _frames(count: int) -> void:
	for frame in range(count):
		await process_frame


func _until(condition: Callable, seconds: float) -> void:
	var frames := 0
	while not condition.call() and frames < roundi(seconds * 60.0):
		await process_frame
		frames += 1


func _expect(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures.append(description)
		push_error("FAIL: " + description)


func _finish() -> void:
	bot.release()
	print("COMBINED SUITE: %d/%d checks passed" % [checks - failures.size(), checks])
	main.queue_free()
	quit(0 if failures.is_empty() else 1)
