class_name LevelPlanner
extends RefCounted
## Test support: the best rescue plan for a level, from real route lengths.
## A plan is an ordered list of survivors cut into trips of at most `capacity`. For every ordering
## and every cut the planner replays the trips and keeps the plan whose tightest oxygen reserve is
## largest. All times are seconds.

const PICKUP_STANDOFF := 34.0 ## The boat stops about this far from a survivor, inside the 48 px pickup ring.
const TURN_FACTOR := 1.06 ## Keyboard steering is 8-way, so real paths are a little longer than the geometric ones.
const TRIP_OVERHEAD := 3.0 ## Reading the oxygen timers and unloading in the harbor.
const PICKUP_OVERHEAD := 1.0

var routes: RoutePlanner
var harbor_gate: Vector2
var _cache: Dictionary = {}


func _init(planner: RoutePlanner, gate: Vector2) -> void:
	routes = planner
	harbor_gate = gate


## The whirlpools of this attempt: routes keep out of them (see WhirlpoolLayout.route_keep_out).
func set_keep_out(circles: Array) -> void:
	routes.set_keep_out(circles)
	_cache.clear()


## Route length in pixels between two points, from the real collision-aware route.
func distance(a: Vector2, b: Vector2) -> float:
	var key := "%d,%d>%d,%d" % [roundi(a.x), roundi(a.y), roundi(b.x), roundi(b.y)]
	if _cache.has(key):
		return _cache[key]
	var length := 0.0
	var at := a
	for point in routes.route(a, b):
		length += at.distance_to(point)
		at = point
	_cache[key] = length
	return length


## Leg length ending (or starting) at a survivor, shortened by the pickup standoff.
func leg(a: Vector2, b: Vector2, a_is_survivor: bool, b_is_survivor: bool) -> float:
	var length := distance(a, b)
	if a_is_survivor:
		length -= PICKUP_STANDOFF
	if b_is_survivor:
		length -= PICKUP_STANDOFF
	return maxf(length, 0.0)


## people: Array of {id, position, oxygen}. Returns the plan with the largest minimum reserve:
## {trips: Array[Array[int]], pickup_times: {id: seconds}, reserves: {id: seconds}, min_reserve, total_time}.
## by_ratio: maximise the smallest share of air left at pickup (the three-star rule: nobody picked
## up after their air turned red at 25%) instead of the smallest number of seconds left.
## Up to EXHAUSTIVE_LIMIT survivors every ordering and every cut is tried (Levels 1-5). Beyond that
## (Levels 6-10, 7-8 survivors) the planner starts from "least air first" and "nearest first" and
## improves the order by swaps and moves until nothing helps (a local search: good, not proven best).
const EXHAUSTIVE_LIMIT := 6


## damage (Levels 8-10, optional): the boat hits a rock on purpose once (see _replay), so the plan
## allows for the detour to the rock, the stop and the slower engine until the next pickup:
## {trip: index of the trip, when: "out" (before its first pickup) or "back" (after its last, so the
## way home and the next trip's way out are slow), via: approach point, hit: where the boat stops
## against the rock, factor: the damaged speed share, stop: seconds the hit costs}.
func best_plan(people: Array, capacity: int, speed: float, search_delay: float = 0.0, by_ratio: bool = false, damage: Dictionary = {}) -> Dictionary:
	if people.size() > EXHAUSTIVE_LIMIT:
		return _search_plan(people, capacity, speed, search_delay, by_ratio, damage)
	var best: Dictionary = {}
	var key := "min_ratio" if by_ratio else "min_reserve"
	for order in _permutations(people.size()):
		for cut_mask in range(1 << maxi(people.size() - 1, 0)):
			var plan := _replay(people, order, cut_mask, capacity, speed, search_delay, damage)
			if plan.is_empty():
				continue
			if best.is_empty() or plan[key] > best[key]:
				best = plan
	return best


func _search_plan(people: Array, capacity: int, speed: float, search_delay: float, by_ratio: bool, damage: Dictionary = {}) -> Dictionary:
	var key := "min_ratio" if by_ratio else "min_reserve"
	var masks := _cut_masks(people.size(), capacity)
	var starts: Array = []
	var by_air: Array = range(people.size())
	by_air.sort_custom(func(a: int, b: int) -> bool: return people[a]["oxygen"] < people[b]["oxygen"])
	starts.append(by_air)
	var by_distance: Array = range(people.size())
	by_distance.sort_custom(func(a: int, b: int) -> bool: return distance(harbor_gate, people[a]["position"]) < distance(harbor_gate, people[b]["position"]))
	starts.append(by_distance)
	var best: Dictionary = {}
	for start in starts:
		var order: Array = start.duplicate()
		var current := _best_cut(people, order, masks, capacity, speed, search_delay, key, damage)
		var improved := true
		var sweeps := 0
		while improved and sweeps < 12:
			improved = false
			sweeps += 1
			for i in range(order.size()):
				for j in range(order.size()):
					if i == j:
						continue
					for move in [0, 1]: # 0: swap i and j, 1: move i to position j
						if move == 0 and j < i:
							continue
						var candidate: Array = order.duplicate()
						if move == 0:
							var held = candidate[i]
							candidate[i] = candidate[j]
							candidate[j] = held
						else:
							var item = candidate.pop_at(i)
							candidate.insert(j, item)
						var plan := _best_cut(people, candidate, masks, capacity, speed, search_delay, key, damage)
						if not plan.is_empty() and (current.is_empty() or plan[key] > current[key] + 0.0001):
							current = plan
							order = candidate
							improved = true
		if not current.is_empty() and (best.is_empty() or current[key] > best[key]):
			best = current
	return best


func _best_cut(people: Array, order: Array, masks: Array, capacity: int, speed: float, search_delay: float, key: String, damage: Dictionary = {}) -> Dictionary:
	var best: Dictionary = {}
	for mask in masks:
		var plan := _replay(people, order, mask, capacity, speed, search_delay, damage)
		if not plan.is_empty() and (best.is_empty() or plan[key] > best[key]):
			best = plan
	return best


## Every way to cut `count` survivors in a row into trips of at most `capacity`, as cut masks
## (bit k set: a new trip starts at survivor k + 1).
func _cut_masks(count: int, capacity: int) -> Array:
	var masks: Array = []
	_compose(count, capacity, 0, 0, masks)
	return masks


func _compose(remaining: int, capacity: int, used: int, mask: int, masks: Array) -> void:
	if remaining == 0:
		masks.append(mask)
		return
	for part in range(1, mini(capacity, remaining) + 1):
		var next_mask := mask
		if part < remaining:
			next_mask |= 1 << (used + part - 1)
		_compose(remaining - part, capacity, used + part, next_mask, masks)


func _replay(people: Array, order: Array, cut_mask: int, capacity: int, speed: float, search_delay: float, damage: Dictionary = {}) -> Dictionary:
	var trips: Array = [[]]
	for index in range(order.size()):
		if index > 0 and (cut_mask >> (index - 1)) & 1 == 1:
			trips.append([])
		trips[trips.size() - 1].append(order[index])
	for trip in trips:
		if trip.size() > capacity:
			return {}
	var clock := search_delay
	var pickups: Dictionary = {}
	var reserves: Dictionary = {}
	var min_reserve := INF
	var min_ratio := INF
	var ids: Array = []
	var damaged := false # Sailing on a damaged engine until the next pickup.
	var slow: float = damage.get("factor", 1.0)
	for trip_index in range(trips.size()):
		var trip: Array = trips[trip_index]
		var here := harbor_gate
		var here_is_survivor := false
		var trip_ids: Array = []
		if not damage.is_empty() and int(damage["trip"]) == trip_index and damage["when"] == "out":
			clock += distance(here, damage["via"]) * TURN_FACTOR / speed + _ram_seconds(damage, speed)
			here = damage["hit"]
			damaged = true
		for person_index in trip:
			var person: Dictionary = people[person_index]
			var pace := speed * (slow if damaged else 1.0)
			clock += leg(here, person["position"], here_is_survivor, true) * TURN_FACTOR / pace + PICKUP_OVERHEAD
			damaged = false # The pickup repairs the engine.
			pickups[person["id"]] = clock
			reserves[person["id"]] = person["oxygen"] - clock
			min_reserve = minf(min_reserve, reserves[person["id"]])
			min_ratio = minf(min_ratio, reserves[person["id"]] / maxf(person["oxygen"], 0.01))
			here = person["position"]
			here_is_survivor = true
			trip_ids.append(person["id"])
		if not damage.is_empty() and int(damage["trip"]) == trip_index and damage["when"] == "back":
			clock += leg(here, damage["via"], here_is_survivor, false) * TURN_FACTOR / speed + _ram_seconds(damage, speed)
			here = damage["hit"]
			here_is_survivor = false
			damaged = true
		clock += leg(here, harbor_gate, here_is_survivor, false) * TURN_FACTOR / (speed * (slow if damaged else 1.0)) + TRIP_OVERHEAD
		ids.append(trip_ids)
	return {"trips": ids, "pickup_times": pickups, "reserves": reserves, "min_reserve": min_reserve, "min_ratio": min_ratio, "total_time": clock}


## The run-up from the approach point into the rock, and what the hit itself costs.
func _ram_seconds(damage: Dictionary, speed: float) -> float:
	return (damage["via"] as Vector2).distance_to(damage["hit"]) / speed + float(damage.get("stop", 2.0))


func _permutations(count: int) -> Array:
	var result: Array = []
	_permute(range(count), 0, result)
	return result


func _permute(items: Array, start: int, result: Array) -> void:
	if start >= items.size() - 1:
		result.append(items.duplicate())
		return
	for index in range(start, items.size()):
		var swapped := items.duplicate()
		var held = swapped[start]
		swapped[start] = swapped[index]
		swapped[index] = held
		_permute(swapped, start + 1, result)
