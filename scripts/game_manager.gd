class_name RescueGameManager
extends Node
## Runs the ten-level campaign: builds each level from its LevelDefinition, coordinates pickup and
## delivery (by the boat and the Rescue Dinghy), applies the win and fail rules, the night and the
## finale's last signal, and owns the economy between levels.

signal state_changed
signal notification(message: String, tone: String)
## A level was built: its survivors exist, nothing else has started.
signal level_loaded(level: LevelDefinition)
signal round_prepared
signal round_started
## Emitted exactly once per attempt, whatever the outcome.
signal round_ended
## A survivor's oxygen ran out (emitted before the win/fail check of that loss).
signal survivor_lost(survivor: Survivor)
## A survivor was seen for the first time in this attempt.
signal survivor_spotted(survivor: Survivor)
## A survivor was taken aboard / passengers were delivered at the harbor (for the speech bubbles).
signal survivor_boarded(survivor: Survivor)
signal survivors_delivered(count: int)
## E was pressed for a pickup while every seat is taken.
signal boat_full_refused
## A survivor in the water reached the critical (red) oxygen level.
signal survivor_critical(survivor: Survivor)
## The Oxygen Boost was used: every survivor in the water got extra seconds.
signal boost_applied(seconds: float)
## A last-signal survivor is now in the water (the finale's twist).
signal last_signal_raised(survivor: Survivor)
## The Rescue Dinghy took a survivor aboard / landed them at the harbor.
signal dinghy_pickup(survivor: Survivor)
signal dinghy_delivered(survivor: Survivor)
## The boat's centre reached a whirlpool's core: the attempt stops and the boat starts to sink.
signal boat_sinking(whirlpool: Whirlpool)
## The boat is under: one life is gone. game_over: that was the last one (result is BOAT_SUNK and
## round_ended follows); otherwise the game restarts the level with the lives that are left.
signal boat_sank(game_over: bool)
## Levels 8-10: a hard rock hit damaged the engine (RescueBoat.engine_damaged).
signal engine_damaged
## The engine is sound again. by_rescue: the boat took a survivor aboard (the normal repair);
## otherwise nobody was left in the water to rescue and the harbor crew fixed it at the drop-off.
signal engine_restored(by_rescue: bool)

enum Result { NONE, VICTORY, SURVIVOR_LOST, TIME_RAN_OUT, BOAT_SUNK }

const SURVIVOR_SCENE := preload("res://scenes/survivor.tscn")
const WHIRLPOOL_SCENE := preload("res://scenes/whirlpool.tscn")
## Random survivor layouts tried per attempt, and whirlpool draws around each, before the level's
## verified fallback spots are used.
const SURVIVOR_TRIES := 8
const WHIRLPOOL_TRIES := 48
## Random rock layouts tried per attempt (each with its survivor and whirlpool draws) before the
## verified fallback (the scene's rocks, the level file's survivors, whirlpool_fallback).
const ROCK_TRIES := 40
## Room beside every rock and whirlpool keep-out that fair routes leave (see configure).
const ROUTE_MARGIN := 16.0
## A whirlpool may lengthen the route to a survivor to at most this share of the route among the
## rocks alone (or SurvivorLayout.DETOUR × the straight line, which the air budgets already allow).
const WHIRLPOOL_DETOUR := 1.15

@export var economy: RescueEconomy = RescueEconomy.new()
@export var levels: Array[LevelDefinition] = [
	preload("res://resources/levels/level_1.tres"),
	preload("res://resources/levels/level_2.tres"),
	preload("res://resources/levels/level_3.tres"),
	preload("res://resources/levels/level_4.tres"),
	preload("res://resources/levels/level_5.tres"),
	preload("res://resources/levels/level_6.tres"),
	preload("res://resources/levels/level_7.tres"),
	preload("res://resources/levels/level_8.tres"),
	preload("res://resources/levels/level_9.tres"),
	preload("res://resources/levels/level_10.tres"),
]
@export var boat_spawn: Vector2 = Vector2(1020, 342)
## Every attempt scatters the survivors at random (see SurvivorLayout). Off: the level file's spots.
@export var randomize_layouts: bool = true

var boat: RescueBoat
var lighthouse: Lighthouse
var harbor: Harbor
var survivor_root: Node2D
var dinghy: RescueDinghy
var survivors: Array[Survivor] = []
## The level's whirlpools (Levels 3-10), built once per level and moved for every attempt.
var whirlpools: Array[Whirlpool] = []
var whirlpool_root: Node2D
var whirlpool_layout: WhirlpoolLayout
## Where this attempt's layout came from: "random" (rocks, survivors and every whirlpool drawn from
## layout_seed, the normal case) or "fallback" (the scene's rocks, the level file's survivors and
## its verified whirlpool spots, only when no random layout fits at all). Both keep every count.
var hazard_layout_source: String = ""
## Boats lost to whirlpools since the level was chosen. Each costs a life, and the count survives
## the automatic restarts. It is back at zero after a manual retry, a new level or the level map.
var accidents: int = 0
## The boat is going under (between boat_sinking and boat_sank).
var sinking: bool = false
var _hazard_routes: RoutePlanner
var _rock_routes: RoutePlanner
var clock := LevelClock.new()
var level_index: int = 0
var level: LevelDefinition
var result: Result = Result.NONE
var delivered_count: int = 0
var lost_count: int = 0
var lost_ids: Array[int] = []
var round_active: bool = false
## The rating (1-3 stars) and the Light Points of the level that just succeeded.
var level_stars: int = 0
var level_points: int = 0
## True once a survivor was picked up with air already in the red zone: costs the third star.
var any_critical: bool = false
## The last boat pickup repaired a damaged engine (read by the speech bubble right after it).
var engine_repaired_by_pickup: bool = false
## --- Procedural layout (rocks, survivors, whirlpools) ---
## The seed of this attempt's layout: rocks, survivors and whirlpools all follow from it, so
## next_layout_seed = layout_seed before a restart rebuilds exactly the same sea.
var layout_seed: int = 0
## If >= 0, the next attempt uses this seed instead of drawing a new one (tests, replays of a bug).
var next_layout_seed: int = -1
## Rock layouts drawn for this attempt (1 = the first one fitted), and attempts in this session that
## fell back to the verified layout (each is also reported with push_warning).
var layout_rock_draws: int = 0
var layout_fallbacks: int = 0
## What LayoutValidator found wrong with this attempt's layout (checked when validate_layouts).
var layout_problems: Array[String] = []
var validate_layouts: bool = OS.is_debug_build()
var rock_layout: RockLayout
var rocks: Array[NavigationRock] = []
## Each scene rock as placed in main.tscn: [position, radius, art index] (the fallback layout).
var _scene_rocks: Array = []
## The boat's sail-in path (set by main), which rocks keep clear of.
var arrival_path: PackedVector2Array = PackedVector2Array()
var campaign_complete: bool = false
## The Oxygen Boost is brought into this attempt (the player said yes before the level).
var boost_armed: bool = false
const BOOST_SECONDS := 15.0
var _warning_cooldown: float = 0.0
var layout: SurvivorLayout
## How dark the sea is right now (0 = clear night). Follows the level's ramp while the round runs.
var darkness: float = 0.0
## A round is prepared and its countdown is playing: no shopping, nothing running yet.
var countdown_pending: bool = false
## Filled when a level is won: the rating held before this attempt, whether this was the first win
## (which unlocks the next level), the shop items that win made buyable, and whether it opened the shop.
var level_previous_best: int = 0
var level_first_clear: bool = false
var unlocked_items: Array[String] = []
var shop_just_opened: bool = false
## The dinghy waits this far from the harbor's centre, beside the dock.
const DINGHY_DOCK_OFFSET := Vector2(22, 40)
## Seconds a player needs before the boat can move in a level whose boat waits (mouse + delay + sail-in).
const WAIT_MOUSE_SECONDS := 1.0
const WAIT_SAIL_IN_SECONDS := 3.0

var time_remaining: float:
	get: return clock.remaining
var elapsed_time: float:
	get: return clock.elapsed()
var level_number: int:
	get: return level.level_number if level != null else 1
var is_last_level: bool:
	get: return level_index >= levels.size() - 1
var points: int:
	get: return economy.points
var speed_level: int:
	get: return economy.speed_level
var survivors_total: int:
	get: return survivors.size()


func configure(player: RescueBoat, beacon: Lighthouse, dock: Harbor, spawn_root: Node2D) -> void:
	boat = player
	lighthouse = beacon
	harbor = dock
	survivor_root = spawn_root
	layout = SurvivorLayout.new(spawn_root.get_parent())
	whirlpool_layout = WhirlpoolLayout.new(layout)
	rock_layout = RockLayout.new(layout.rng)
	var world := spawn_root.get_parent() as Node2D
	rocks.clear()
	_scene_rocks.clear()
	for node in world.get_node("Rocks").get_children():
		if node is NavigationRock:
			var rock := node as NavigationRock
			rocks.append(rock)
			_scene_rocks.append([rock.position, rock.radius, rock.art_index()])
	# World/SeaClip clips the whirlpools to the chart (SurvivorLayout.SEA): one near an edge has its
	# outer streaks pass under the chart's border, not over the dimmed water around it.
	whirlpool_root = world.get_node_or_null("SeaClip/Whirlpools") as Node2D
	if whirlpool_root == null:
		whirlpool_root = Node2D.new()
		whirlpool_root.name = "Whirlpools"
		world.add_child(whirlpool_root)
	var hull := (boat.get_node("CollisionShape2D") as CollisionShape2D).shape as CircleShape2D
	# Fairness is judged on routes that keep ROUTE_MARGIN px beside every rock and pull: what a
	# player steering with eight-way keys can actually hold (a narrower channel would make rock hits,
	# from Level 8 engine damage, all but certain).
	_hazard_routes = RoutePlanner.new(boat, world, hull.radius, ROUTE_MARGIN)
	_rock_routes = RoutePlanner.new(boat, world, hull.radius, ROUTE_MARGIN)
	if not boat.sank.is_connected(_on_boat_sank):
		boat.sank.connect(_on_boat_sank)
	if not boat.engine_damage_changed.is_connected(_on_engine_damage_changed):
		boat.engine_damage_changed.connect(_on_engine_damage_changed)
	dinghy = RescueDinghy.new()
	spawn_root.get_parent().add_child(dinghy)
	# The planner checks every segment with the boat's own collision shape, so its waypoints must be
	# sized for that hull. With a smaller radius every waypoint beside a rock failed that check, the
	# graph stayed almost empty, and the dinghy sailed straight through rocks (and would through
	# whirlpools).
	dinghy.setup(harbor.global_position + DINGHY_DOCK_OFFSET, harbor.global_position, RoutePlanner.new(boat, world, hull.radius, 6.0))
	dinghy.survivor_taken.connect(_on_dinghy_pickup)
	dinghy.survivor_landed.connect(_on_dinghy_delivered)
	economy.reset_campaign()
	load_level(0)


## Builds the chosen level: frees every survivor of the previous one and creates exactly this level's
## survivors, stopped and at full oxygen. Nothing carries over between levels.
func load_level(index: int) -> void:
	level_index = clampi(index, 0, levels.size() - 1)
	level = levels[level_index]
	round_active = false
	boat.repair_engine() # A new level starts with a sound engine.
	_clear_survivors()
	_build_whirlpools()
	accidents = 0
	sinking = false
	for spec in level.survivors:
		var person := SURVIVOR_SCENE.instantiate() as Survivor
		person.name = "Survivor%02d" % spec.survivor_id
		person.survivor_id = spec.survivor_id
		person.oxygen_duration = spec.oxygen_seconds
		person.position = spec.position
		survivor_root.add_child(person)
		person.discovered_now.connect(_on_survivor_discovered)
		person.lost.connect(_on_survivor_lost)
		person.turned_critical.connect(_on_survivor_critical)
		survivors.append(person)
	result = Result.NONE
	delivered_count = 0
	lost_count = 0
	lost_ids.clear()
	level_stars = 0
	level_points = 0
	any_critical = false
	boost_armed = false
	countdown_pending = false
	_clear_win_report()
	clock.reset(level.time_limit)
	_apply_darkness(level.darkness_at(0.0))
	apply_upgrades()
	_set_running(false)
	level_loaded.emit(level)
	state_changed.emit()


## Exactly this level's whirlpools, at its fallback spots until an attempt places them.
func _build_whirlpools() -> void:
	for whirlpool in whirlpools:
		if is_instance_valid(whirlpool):
			whirlpool_root.remove_child(whirlpool)
			whirlpool.queue_free()
	whirlpools.clear()
	for index in range(level.whirlpool_count):
		var whirlpool := WHIRLPOOL_SCENE.instantiate() as Whirlpool
		whirlpool.name = "Whirlpool%d" % (index + 1)
		whirlpool.strength = level.whirlpool_strength
		if index < level.whirlpool_fallback.size():
			whirlpool.position = level.whirlpool_fallback[index]
		whirlpool_root.add_child(whirlpool)
		whirlpools.append(whirlpool)
	boat.whirlpools = whirlpools


func _clear_survivors() -> void:
	for person in survivors:
		if is_instance_valid(person):
			survivor_root.remove_child(person) # Gone from the tree at once, so nothing counts it twice.
			person.queue_free()
	survivors.clear()


## The core check runs with the boat's physics: once the boat's centre is in an eye, it sinks.
func _physics_process(_delta: float) -> void:
	var afloat := round_active and not sinking and boat.controls_enabled and boat.visible
	for whirlpool in whirlpools:
		var active := afloat and whirlpool.visible
		whirlpool.pulling = active and whirlpool.in_pull(boat.global_position)
		if active and whirlpool.in_core(boat.global_position):
			_start_sinking(whirlpool)
			return


func _process(delta: float) -> void:
	if not round_active:
		return
	clock.advance(delta)
	if level.time_limit_enabled and time_remaining <= 0.0:
		_end_round(Result.TIME_RAN_OUT)
		return
	_apply_darkness(level.darkness_at(elapsed_time))
	_check_last_signal()
	_warning_cooldown = maxf(0.0, _warning_cooldown - delta)
	for survivor in survivors:
		if survivor.state != Survivor.State.ACTIVE:
			continue
		var near_boat := boat.global_position.distance_to(survivor.global_position) <= boat.proximity_radius
		survivor.update_visibility(near_boat or lighthouse.is_illuminated(survivor.global_position), delta)


## Prepare and begin in one step. The game UI calls the two halves separately so a short
## intro can play between them; tests and scripted runs use this directly.
func start_round() -> void:
	prepare_round()
	begin_round()


## Resets the current level to its launch state with every gameplay system still stopped: clock at
## full time, oxygen full, the boat at the harbor, and the beam facing the harbor. Upgrades and the
## banked stars are untouched; stars from an unfinished attempt are dropped.
## after_accident: the automatic restart after the boat sank, which keeps the lives already lost.
## Every other call (a manual retry, a new level) starts with all the level's lives.
func prepare_round(after_accident: bool = false) -> void:
	if not after_accident:
		accidents = 0
	sinking = false
	round_active = false
	result = Result.NONE
	delivered_count = 0
	lost_count = 0
	lost_ids.clear()
	level_stars = 0
	level_points = 0
	any_critical = false
	_clear_win_report()
	clock.reset(level.time_limit)
	_warning_cooldown = 0.0
	boat.reset_boat(boat_spawn)
	_apply_darkness(level.darkness_at(0.0))
	apply_upgrades()
	_lay_out_attempt()
	for index in range(survivors.size()):
		survivors[index].reset_survivor()
		if level.survivors[index].last_signal:
			survivors[index].set_dormant()
	dinghy.reset()
	dinghy.router.set_keep_out(WhirlpoolLayout.route_keep_out(active_whirlpools()))
	if dinghy.enabled:
		dinghy.router.warm_up()
	lighthouse.point_at(harbor.global_position)
	_set_running(false)
	countdown_pending = true
	# Debug builds re-check every random layout on the live scene (LayoutValidator); a broken rule is
	# an error in the log, never a silent unfair level. Release builds skip the check.
	layout_problems.clear()
	if validate_layouts and hazard_layout_source == "random":
		layout_problems = LayoutValidator.check(self)
		for problem in layout_problems:
			push_error("Level %d, layout seed %d: %s" % [level.level_number, layout_seed, problem])
	round_prepared.emit()
	state_changed.emit()


## Switches every gameplay system on: clock, oxygen, the boat and the lighthouse.
func begin_round() -> void:
	if round_active:
		return
	countdown_pending = false
	_set_running(true)
	round_started.emit()
	state_changed.emit()
	notification.emit("Aim the light with your mouse to find the survivors.", "info")


func try_interact() -> void:
	if not round_active or get_tree().paused:
		return
	if harbor.contains_point(boat.global_position) and not boat.passengers.is_empty():
		var count := boat.unload_passengers().size()
		delivered_count += count
		notification.emit("Delivered %d to the harbor." % count, "success")
		survivors_delivered.emit(count)
		if boat.engine_damaged and active_count() == 0:
			# Completion-safe repair: nobody is in the water, so no rescue could ever fix the engine.
			# (A last signal still to go up would then be reached at full speed.)
			_repair_engine(false)
		state_changed.emit()
		_check_round_completion()
		return
	if boat.is_full():
		_feedback("Boat full. Return to the harbor and press E to unload.", "warning")
		boat_full_refused.emit()
		return
	var nearest := nearest_survivor()
	if nearest == null:
		_feedback("Steer within the pickup ring of a survivor and press E.", "info")
		return
	var late := nearest.is_critical()
	if boat.try_board(nearest):
		if late:
			any_critical = true
		notification.emit("Survivor %02d aboard. Oxygen secured. %d/%d seats occupied." % [nearest.survivor_id, boat.passengers.size(), boat.capacity], "success")
		# The boat's own successful rescue (ACTIVE -> ON_BOAT) is what repairs a damaged engine. A
		# refused pickup (boat full, nobody in the ring) returns above and repairs nothing.
		engine_repaired_by_pickup = boat.engine_damaged
		if boat.engine_damaged:
			_repair_engine(true)
		survivor_boarded.emit(nearest)
		state_changed.emit()


## The speed a last signal's air is fitted for: the starting boat's, and on levels with engine damage
## the damaged one (the boat may be, or become, damaged on the way out).
func _signal_speed() -> float:
	return boat.base_speed * (level.engine_damage_speed if level.engine_damage else 1.0)


func _repair_engine(by_rescue: bool) -> void:
	boat.repair_engine()
	if by_rescue:
		notification.emit("ENGINE RESTORED! Rescue successful — full speed recovered.", "success")
	else:
		notification.emit("ENGINE RESTORED! Nobody left to rescue — the harbor crew fixed it.", "success")
	engine_restored.emit(by_rescue)


func _on_engine_damage_changed(damaged: bool) -> void:
	if damaged and round_active:
		notification.emit("ENGINE DAMAGED! Speed reduced until your next rescue.", "danger")
		engine_damaged.emit()
		state_changed.emit()


func nearest_survivor() -> Survivor:
	var nearest: Survivor = null
	var closest_distance := boat.pickup_radius
	for survivor in survivors:
		if survivor.state != Survivor.State.ACTIVE:
			continue
		var distance := boat.global_position.distance_to(survivor.global_position)
		if distance <= closest_distance:
			closest_distance = distance
			nearest = survivor
	return nearest


func active_count() -> int:
	var count := 0
	for survivor in survivors:
		if survivor.state == Survivor.State.ACTIVE:
			count += 1
	return count


## Survivors the player knows about: everyone except a last signal that has not gone up yet.
func revealed_total() -> int:
	var count := 0
	for survivor in survivors:
		if survivor.state != Survivor.State.DORMANT:
			count += 1
	return count


## Deliveries needed to win among the survivors revealed so far (the HUD's gold tick).
func revealed_required() -> int:
	return maxi(revealed_total() - allowed_losses_left(), 0)


## Lives left in this attempt: the level's lives, less the drowned survivors and the sunken boats.
func lives_left() -> int:
	return maxi(level.lives() - lost_count - accidents, 0) if level != null else 0


## Survivors that may still drown before the level is lost (a sunken boat used one up).
func allowed_losses_left() -> int:
	return maxi(level.allowed_losses - accidents, 0)


## Survivors aboard the boat or the dinghy (safe, not delivered yet).
func aboard_count() -> int:
	return boat.passengers.size() + (dinghy.carrying() if dinghy != null else 0)


func context_hint() -> String:
	if not round_active:
		return ""
	if harbor.contains_point(boat.global_position) and not boat.passengers.is_empty():
		return "Press E to Unload  ·  %d aboard" % boat.passengers.size()
	if boat.is_full():
		return "BOAT FULL  ·  Return to the harbor on the right and press E"
	var nearest := nearest_survivor()
	if nearest != null:
		return "Press E to Rescue  ·  air left %s" % nearest.air_text()
	return "WASD / arrows  Move     Mouse  Aim light     E  Rescue / unload     Esc  Pause"


## --- Campaign flow -------------------------------------------------------------------------

## This attempt's whirlpools and survivors. Without whirlpools: a fresh random survivor layout, or
## the level file's if none fits (or randomising is off), exactly as before whirlpools existed.
## With whirlpools: the survivors are drawn exactly as without them, then the whirlpools are placed
## around them (WhirlpoolLayout, which keeps them out of every pull), and the pair is kept only if
## every survivor can still be reached without a long detour (whirlpool_layout_fair). That is tried
## SURVIVOR_TRIES × WHIRLPOOL_TRIES times at most. If no draw fits every whirlpool, the best fair
## draw with fewer is used (the others sit this attempt out, hidden and without pull), so the
## survivors keep their fitted air. Only if no random survivor layout fits at all (as without
## whirlpools) do the level file's survivors and the level's verified fallback spots come in.
## One attempt's sea, generated jointly from one seed: the rocks first (RockLayout), then the
## survivors on the open water between them (SurvivorLayout), then the whirlpools clear of both
## (WhirlpoolLayout), and finally the whole layout is checked on the real geometry: every survivor
## reachable by a collision-free route that keeps out of every pull and is short enough for the air
## budget's planning model (whirlpool_layout_fair). A draw that fails any rule is thrown away and
## drawn again: SURVIVOR_TRIES × WHIRLPOOL_TRIES per rock layout, ROCK_TRIES rock layouts. Every
## hazard count is kept exactly: there is no mode with fewer rocks or whirlpools. Only if nothing
## fits does the verified fallback (the scene's rocks, the level file's survivors and fallback
## whirlpool spots, same counts) take over; that is reported (push_warning, layout_fallbacks).
func _lay_out_attempt() -> void:
	layout_seed = next_layout_seed if next_layout_seed >= 0 else int(layout.rng.randi() & 0x7fffffff)
	next_layout_seed = -1
	# The level is mixed in, so one seed never gives two levels the same rocks.
	layout.rng.seed = hash([layout_seed, level.level_number])
	layout_rock_draws = 0
	if randomize_layouts:
		for rock_try in range(ROCK_TRIES):
			layout_rock_draws += 1
			if not rock_layout.place(rocks, mini(level.rock_count, rocks.size()), rock_context()):
				continue
			_rocks_moved()
			if _draw_survivors_and_whirlpools():
				hazard_layout_source = "random"
				return
		layout_fallbacks += 1
		push_warning("Level %d, layout seed %d: no random layout satisfied every rule in %d rock layouts; using the verified fallback layout." % [level.level_number, layout_seed, ROCK_TRIES])
	_restore_scene_rocks()
	hazard_layout_source = "fallback"
	_set_whirlpool_spots(Array(level.whirlpool_fallback))
	_scatter_survivors([])


## Survivors, then whirlpools, on the rocks just placed. True when a layout passed every rule (the
## survivors and whirlpools are then in place).
func _draw_survivors_and_whirlpools() -> bool:
	var gap := whirlpools[0].outer_radius() + WhirlpoolLayout.SURVIVOR_MARGIN if not whirlpools.is_empty() else 0.0
	for attempt in range(SURVIVOR_TRIES):
		var pairs := _random_pairs()
		if pairs.size() != level.survivors.size():
			return false # These rocks leave no room for the survivors: draw new rocks.
		var positions: Array = []
		for pair: Dictionary in pairs:
			positions.append(pair["position"])
		if whirlpools.is_empty():
			_set_whirlpool_spots([])
			if whirlpool_layout_fair(positions):
				_scatter_survivors(pairs)
				return true
			continue
		for draw in range(WHIRLPOOL_TRIES):
			var spots := whirlpool_layout.place(whirlpools.size(), harbor.global_position, positions, gap)
			if spots.size() != whirlpools.size():
				continue # Every whirlpool, or none of this draw.
			_set_whirlpool_spots(spots)
			if whirlpool_layout_fair(positions):
				_scatter_survivors(_fit_air_on_routes(pairs))
				return true
	return false


## Levels with an oxygen profile (LevelDefinition.route_air_share): every budget refitted on this
## attempt's real routes from the boat's berth (around the rocks and whirlpools just placed, the
## same routes whirlpool_layout_fair measured). Last-signal survivors keep theirs (fitted when the
## signal goes up). Other levels: the pairs unchanged.
func _fit_air_on_routes(pairs: Array) -> Array:
	if level.route_air_share <= 0.0:
		return pairs
	var legs: Array = []
	var budgets: Array = []
	var indices: Array = []
	for index in range(pairs.size()):
		var pair: Dictionary = pairs[index]
		if pair.get("reserve", false):
			continue
		var length := _route_length(_hazard_routes, boat_spawn, pair["position"])
		legs.append(length * SurvivorLayout.TURN / boat.base_speed)
		budgets.append(pair.get("budget", pair["oxygen"]))
		indices.append(index)
	var damage := level.engine_damage_speed if level.engine_damage else 1.0
	var air := SurvivorLayout.fit_air_routes(legs, budgets, _start_wait(), level.search_seconds, level.route_air_share,
		level.air_order == LevelDefinition.AirOrder.MOST_URGENT_FIRST, damage)
	var fitted: Array = []
	for pair: Dictionary in pairs:
		fitted.append(pair.duplicate())
	for k in range(indices.size()):
		fitted[indices[k]]["oxygen"] = air[k]
	return fitted


## Seconds before the boat can move in this level (the Levels 1-3 wait for the mouse and sail-in).
func _start_wait() -> float:
	return WAIT_MOUSE_SECONDS + level.boat_delay_after_mouse + WAIT_SAIL_IN_SECONDS if level.boat_waits_for_mouse else 0.0


## What a rock must keep clear of (RockLayout.valid).
func rock_context() -> Dictionary:
	var blocked: Array[Rect2] = [GameArt.HEADER_RECT, Rect2(GameArt.HEADER_RECT.position.x, 582, GameArt.HEADER_RECT.size.x, 55)]
	if level != null and level.show_mouse_cue:
		blocked.append(SurvivorLayout.CUE_AREA)
	return {"harbor": harbor.global_position, "island": lighthouse.art_rect(), "arrival": arrival_path, "blocked": blocked}


## Rocks moved or resized: physics sees them now (not at the next frame), and the route graphs
## built over the old rocks are dropped.
func _rocks_moved() -> void:
	for rock in rocks:
		rock.force_update_transform()
	RoutePlanner.colliders_changed()
	_rock_routes.invalidate()
	_hazard_routes.invalidate()
	if dinghy != null:
		dinghy.router.invalidate()


func _restore_scene_rocks() -> void:
	for index in range(rocks.size()):
		var home: Array = _scene_rocks[index]
		rocks[index].place(home[0], home[1], home[2])
		rocks[index].set_active(index < level.rock_count)
	_rocks_moved()


## The rocks of this attempt that are in play.
func active_rocks() -> Array[NavigationRock]:
	var active: Array[NavigationRock] = []
	for rock in rocks:
		if rock.is_active():
			active.append(rock)
	return active


## The first spots.size() whirlpools go there and are active; any others sit this attempt out.
func _set_whirlpool_spots(spots: Array) -> void:
	for index in range(whirlpools.size()):
		var active := index < spots.size()
		whirlpools[index].visible = active
		if active:
			whirlpools[index].position = spots[index]


## The whirlpools taking part in this attempt (all of them unless a layout had to leave some out).
func active_whirlpools() -> Array[Whirlpool]:
	var active: Array[Whirlpool] = []
	for whirlpool in whirlpools:
		if whirlpool.visible:
			active.append(whirlpool)
	return active


## True if, with the whirlpools where they are now, every point can be reached from the boat's berth
## by a route that keeps clear of each pull, and that route is at most WHIRLPOOL_DETOUR times the
## route among the rocks alone (or within the DETOUR the air budgets already allow for).
func whirlpool_layout_fair(points: Array) -> bool:
	_hazard_routes.set_keep_out(WhirlpoolLayout.route_keep_out(active_whirlpools()))
	for point: Vector2 in points:
		var around := _route_length(_hazard_routes, boat_spawn, point)
		if around < 0.0:
			return false
		# Oxygen feasibility on the real geometry: the air budgets plan every trip as DETOUR × the
		# straight line from the harbor (SurvivorLayout.fit_air), so no real route may be longer.
		if around > harbor.global_position.distance_to(point) * SurvivorLayout.DETOUR:
			return false
		var among_rocks := maxf(_route_length(_rock_routes, boat_spawn, point), 0.0)
		if around > maxf(among_rocks * WHIRLPOOL_DETOUR, boat_spawn.distance_to(point) * SurvivorLayout.DETOUR):
			return false
	return true


## Length of the route from a to b, or -1 if there is none.
static func _route_length(routes: RoutePlanner, a: Vector2, b: Vector2) -> float:
	var path := routes.route(a, b)
	if path.is_empty() or not path[path.size() - 1].is_equal_approx(b):
		return -1.0
	var length := 0.0
	var at := a
	for point in path:
		length += at.distance_to(point)
		at = point
	return length


## A random survivor layout for this attempt (clear of the whirlpools), or [] if none fits.
func _random_pairs() -> Array:
	if not randomize_layouts:
		return []
	var specs := level.survivors
	var budgets: Array = []
	for spec in specs:
		budgets.append(spec.oxygen_seconds)
	var wait := WAIT_MOUSE_SECONDS + level.boat_delay_after_mouse + WAIT_SAIL_IN_SECONDS if level.boat_waits_for_mouse else 0.0
	var pairs := layout.generate(budgets, harbor.global_position, lighthouse.global_position, boat.base_speed, wait, level.show_mouse_cue, layout_options())
	if pairs.size() != specs.size():
		if whirlpools.is_empty():
			push_warning("Level %d: no random layout satisfied every rule; using the level file's layout." % level.level_number)
		return []
	return pairs


## Puts the survivors on the given layout, or on the level file's spots if it is empty.
func _scatter_survivors(pairs: Array) -> void:
	var specs := level.survivors
	for index in range(survivors.size()):
		if index < pairs.size():
			survivors[index].configure(pairs[index]["position"], pairs[index]["oxygen"])
		else:
			survivors[index].configure(specs[index].position, specs[index].oxygen_seconds)


## What the level asks of the random layout (all defaults in Levels 1-5).
func layout_options() -> Dictionary:
	var options := {}
	if not is_equal_approx(level.min_spacing, SurvivorLayout.MIN_SPACING):
		options["spacing"] = level.min_spacing
	if level.cluster_size > 1:
		options["cluster"] = level.cluster_size
	if level.air_order == LevelDefinition.AirOrder.MOST_URGENT_FIRST:
		options["urgent"] = true
	if level.search_seconds > 0.0:
		options["search"] = level.search_seconds
	if level.last_signal_count() > 0:
		var reserve: Array = []
		for spec in level.survivors:
			reserve.append(spec.last_signal)
		options["reserve"] = reserve
	return options


## The boat, the lighthouse and the dinghy take their values from the tiers the economy owns. Each
## value is set from the tier level (never added to), so calling this again changes nothing.
func apply_upgrades() -> void:
	boat.apply_upgrades(economy.capacity, economy.speed_level)
	boat.engine_damage_enabled = level != null and level.engine_damage
	boat.damage_speed_multiplier = level.engine_damage_speed if level != null else 1.0
	lighthouse.apply_light_level(economy.light_level)
	if dinghy != null:
		dinghy.enabled = economy.has_dinghy
		dinghy.visible = dinghy.enabled


func _apply_darkness(value: float) -> void:
	darkness = value
	lighthouse.set_darkness(value)


## The finale's twist: once nobody else is in the water, every last-signal survivor goes in, with
## air fitted to where the boat is at that moment (it may have to unload first).
func _check_last_signal() -> void:
	if not round_active:
		return
	var dormant: Array[Survivor] = []
	for survivor in survivors:
		if survivor.state == Survivor.State.ACTIVE:
			return
		if survivor.state == Survivor.State.DORMANT:
			dormant.append(survivor)
	for survivor in dormant:
		var air := SurvivorLayout.fit_signal_air(survivor.base_oxygen, boat.global_position, survivor.global_position, harbor.global_position, _signal_speed(), level.search_seconds)
		survivor.awaken(air)
		last_signal_raised.emit(survivor)
		notification.emit("A last signal! Someone is still out there · air %s." % survivor.air_text(), "warning")
	if not dormant.is_empty():
		state_changed.emit()


## --- Rescue Dinghy ---------------------------------------------------------------------------

## Why the dinghy cannot fetch this survivor now ("" if it can). See RescueDinghy.refusal.
func dinghy_refusal(survivor: Survivor) -> String:
	if not round_active:
		return "round"
	return dinghy.refusal(survivor)


func dispatch_dinghy(survivor: Survivor) -> bool:
	if get_tree().paused or dinghy_refusal(survivor) != "":
		return false
	dinghy.dispatch(survivor)
	notification.emit("Dinghy launched for survivor %02d." % survivor.survivor_id, "info")
	state_changed.emit()
	return true


func _on_dinghy_pickup(survivor: Survivor) -> void:
	if not round_active:
		return
	if survivor.is_critical():
		any_critical = true
	notification.emit("The dinghy has survivor %02d. Bringing them home." % survivor.survivor_id, "success")
	dinghy_pickup.emit(survivor)
	state_changed.emit()


func _on_dinghy_delivered(survivor: Survivor) -> void:
	if not round_active:
		return
	delivered_count += 1
	notification.emit("The dinghy delivered survivor %02d to the harbor." % survivor.survivor_id, "success")
	dinghy_delivered.emit(survivor)
	state_changed.emit()
	_check_round_completion()


## The shop sells for the furthest level the player has opened (replaying an early level does not
## hide upgrades that a later level already unlocked).
func next_level_number() -> int:
	return highest_unlocked()


## The shop opens for good once Level 3 is unlocked (the first win of Level 2).
func shop_unlocked() -> bool:
	return highest_unlocked() >= ShopCatalog.SHOP_UNLOCK_LEVEL


## The shop is open between levels: after a won level and on the level map. Never during a level,
## its countdown, on the GAME LOST screen or on the campaign summary.
func can_shop() -> bool:
	return shop_unlocked() and not round_active and not countdown_pending and not campaign_complete and not sinking \
		and result != Result.SURVIVOR_LOST and result != Result.TIME_RAN_OUT and result != Result.BOAT_SUNK


func shop_status(id: String) -> String:
	return economy.status(id, next_level_number())


## Buys the next tier of an upgrade. The single authority for every purchase: a second press, a
## locked or maxed upgrade, too few points or a closed shop is refused and costs nothing.
func buy(id: String) -> bool:
	if not can_shop():
		return false
	if not economy.purchase(id, next_level_number()):
		return false
	apply_upgrades()
	var level := economy.level_of(id)
	if ShopCatalog.is_tiered(id):
		notification.emit("%s upgraded to level %d/%d." % [ShopCatalog.title_of(id), level, ShopCatalog.max_level(id)], "success")
	else:
		notification.emit("%s bought." % ShopCatalog.title_of(id), "success")
	state_changed.emit()
	return true


## The rating of a won attempt: one star for finishing, one if nobody drowned, one if everyone you
## picked up still had air above the red zone. The two bonus stars are independent.
func rate_attempt() -> int:
	var rating := 1
	if lost_count == 0:
		rating += 1
	if not any_critical:
		rating += 1
	return rating


## The Oxygen Boost can be used right now: a running level, the boost brought along and still owned,
## and someone alive in the water to give the air to. Survivors aboard, home or lost do not count,
## and neither does a last signal that has not gone up yet.
func can_use_boost() -> bool:
	return round_active and boost_armed and economy.has_boost and active_count() > 0


## Uses the armed Oxygen Boost: +15 s for every survivor still in the water. Once per campaign. With
## nobody in the water it does nothing and the boost is kept for later.
func activate_boost() -> bool:
	if not can_use_boost() or not economy.use_boost():
		return false
	boost_armed = false
	for survivor in survivors:
		survivor.add_oxygen(BOOST_SECONDS)
	boost_applied.emit(BOOST_SECONDS)
	notification.emit("Oxygen Boost: +%d s for everyone in the water." % int(BOOST_SECONDS), "success")
	state_changed.emit()
	return true


## Moves on from a won level. Only legal after victory, once.
func advance_level() -> bool:
	if result != Result.VICTORY or round_active or campaign_complete:
		return false
	load_level(level_index + 1)
	return true


## Level N is open once Level N-1 has been won (at least one star). Level 1 is always open.
func is_unlocked(number: int) -> bool:
	return number == 1 or int(economy.best_stars.get(number - 1, 0)) >= 1


## The furthest level the player can play: the "you are here" of the level map.
func highest_unlocked() -> int:
	var number := 1
	while number < levels.size() and is_unlocked(number + 1):
		number += 1
	return number


## The level map's choice. Refused while a round runs or for a locked level.
func select_level(number: int) -> bool:
	if round_active or number < 1 or number > levels.size() or not is_unlocked(number):
		return false
	campaign_complete = false
	load_level(number - 1)
	return true


## Leaving a level for the map: stops everything without a result (no stars, no failure screen).
func abort_round() -> void:
	_set_running(false)
	result = Result.NONE
	countdown_pending = false
	state_changed.emit()


## The level map is open: nothing runs and nothing is pending, so the shop may open there.
func return_to_map() -> void:
	if round_active:
		_set_running(false)
	result = Result.NONE
	countdown_pending = false
	campaign_complete = false
	state_changed.emit()


func replay_level() -> void:
	prepare_round()


## Intentional full reset: stars, upgrades, totals and progress.
func restart_campaign() -> void:
	economy.reset_campaign()
	campaign_complete = false
	load_level(0)


## Win: everything the level requires is delivered. Aboard is not delivered. Fail: the objective is
## out of reach because too many survivors were lost, or the clock ran out.
func _check_round_completion() -> void:
	if not round_active:
		return
	if lost_count + accidents > level.allowed_losses:
		_end_round(Result.SURVIVOR_LOST)
	elif delivered_count + lost_count == survivors.size() and delivered_count >= level.required_deliveries():
		_end_round(Result.VICTORY)


func _end_round(outcome: Result) -> void:
	if not round_active:
		return
	result = outcome
	countdown_pending = false
	_set_running(false)
	if outcome == Result.VICTORY:
		level_stars = rate_attempt()
		level_previous_best = int(economy.best_stars.get(level_number, 0))
		level_first_clear = level_previous_best == 0
		level_points = economy.commit_level(level_number, level_stars, delivered_count, level.reward_scale)
		campaign_complete = is_last_level
		if level_first_clear and not is_last_level:
			unlocked_items = ShopCatalog.unlocking_at(level_number + 1)
			shop_just_opened = level_number + 1 == ShopCatalog.SHOP_UNLOCK_LEVEL
	state_changed.emit()
	round_ended.emit()


func _clear_win_report() -> void:
	level_previous_best = 0
	level_first_clear = false
	unlocked_items.clear()
	shop_just_opened = false


func _set_running(running: bool) -> void:
	round_active = running
	boat.controls_enabled = running
	# Only a running attempt can damage the engine (not the sail-in, the sinking or the results).
	boat.engine_damage_armed = running
	boat.velocity = Vector2.ZERO
	lighthouse.enabled = running
	if dinghy != null:
		dinghy.running = running
		dinghy.queue_redraw()
	for survivor in survivors:
		survivor.set_process(running)


## --- Whirlpool accidents -----------------------------------------------------------------------
## The boat reached an eye. The attempt stops at once (no oxygen, clock, beam or dinghy runs while it
## sinks) and the boat goes under. Survivors aboard are not drowned: the restart puts everyone
## back in the water, so no survivor_lost is ever emitted for them.
func _start_sinking(whirlpool: Whirlpool) -> void:
	if sinking or not round_active:
		return
	sinking = true
	_set_running(false)
	boat.start_sinking(whirlpool.global_position)
	for each in whirlpools:
		each.pulling = false
	notification.emit("The whirlpool pulled your boat under!", "danger")
	boat_sinking.emit(whirlpool)
	state_changed.emit()


## The sinking animation ended: exactly one life is gone. With none left the level is lost (the
## GAME LOST screen); otherwise the game restarts the level (prepare_round(true)).
func _on_boat_sank() -> void:
	if not sinking:
		return
	sinking = false
	accidents += 1
	var game_over := lost_count + accidents > level.allowed_losses
	if game_over:
		result = Result.BOAT_SUNK
		countdown_pending = false
	state_changed.emit()
	boat_sank.emit(game_over)
	if game_over:
		round_ended.emit()


func _on_survivor_discovered(survivor: Survivor) -> void:
	survivor_spotted.emit(survivor)
	notification.emit("Survivor spotted · air left %s." % survivor.air_text(), "info")


func _on_survivor_critical(survivor: Survivor) -> void:
	if not round_active:
		return
	survivor_critical.emit(survivor)


func _on_survivor_lost(survivor: Survivor) -> void:
	if not round_active:
		return
	lost_count += 1
	lost_ids.append(survivor.survivor_id)
	notification.emit("Survivor %02d lost. Their oxygen ran out." % survivor.survivor_id, "danger")
	state_changed.emit()
	survivor_lost.emit(survivor)
	_check_round_completion()


func _feedback(message: String, tone: String) -> void:
	if _warning_cooldown <= 0.0:
		notification.emit(message, tone)
		_warning_cooldown = 0.7
