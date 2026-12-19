class_name RescueEconomy
extends Resource
## The campaign's currency and what it buys. Each level is rated 1-3 stars; a star is worth
## points only the first time it is earned. Replaying a level for the same rating pays nothing;
## improving it pays the difference. Points buy upgrade tiers (see ShopCatalog). Everything persists
## across levels and replays and is reset only by reset_campaign().

## Light Points a level is worth at 0, 1, 2 and 3 stars.
@export var points_for_stars: Array[int] = [0, 50, 100, 200]
@export_range(1, 12) var starting_capacity: int = 1

var points: int = 0
var total_points_earned: int = 0
var total_rescued: int = 0
## Best rating per level number.
var best_stars: Dictionary = {}
## Upgrade id -> how many of its tiers are owned (0 when absent). The only record of what was bought:
## capacity, speed, light, the dinghy and the boost are all read from it.
var levels: Dictionary = {}
## Tiers bought whose effect has not been shown to the player yet (shown at the next level start):
## one upgrade id per tier, in the order bought, so two tiers bought between levels make two moments.
var unshown: Array[String] = []
## Oxygen Boost charges left. One purchase gives BOOST_CHARGES: each can be added to one level (the
## "+" on the boost button at the start of a level) and used there once.
var boost_charges: int = 0
const BOOST_CHARGES := 3
## One entry per purchase: {id, tier, price, after_level}.
var purchases: Array[Dictionary] = []
## The shop's guided first visit has been shown in this campaign (set when it starts, so leaving or
## skipping it never brings it back). Only reset_campaign() clears it.
var shop_tour_seen: bool = false
## Shop items whose NEW spotlight (zoom in, half a line) has been shown in this campaign.
var spotlit: Array[String] = []

var capacity: int:
	get: return starting_capacity + level_of("capacity")
var speed_level: int:
	get: return level_of("engine")
var light_level: int:
	get: return level_of("light")
var has_dinghy: bool:
	get: return level_of("dinghy") > 0
## At least one charge left: it can be added to a level.
var has_boost: bool:
	get: return boost_charges > 0
## Bought at some point and every charge is spent (the shop sells a new pack then).
var boost_used: bool:
	get: return level_of("boost") > 0 and boost_charges == 0


func _init() -> void:
	resource_local_to_scene = true


func reset_campaign() -> void:
	points = 0
	total_points_earned = 0
	total_rescued = 0
	best_stars.clear()
	levels.clear()
	unshown.clear()
	boost_charges = 0
	purchases.clear()
	shop_tour_seen = false
	spotlit.clear()


func level_of(id: String) -> int:
	return int(levels.get(id, 0))


## Owns at least the first tier (for the boost: bought, used or not).
func owns(id: String) -> bool:
	return level_of(id) > 0


## The price of the next tier, or 0 once there is none.
func next_price(id: String) -> int:
	return ShopCatalog.tier_price(id, level_of(id) + 1)


## Carries old state over: every id (an old item id such as "capacity_2", or an upgrade id) raises
## that upgrade to at least its tier. No points change hands. For fixtures and old saved state.
func restore(owned_ids: Array) -> void:
	for raw in owned_ids:
		var id := String(raw)
		var target: Array = ShopCatalog.LEGACY_IDS.get(id, [id, 1])
		var upgrade_id := String(target[0])
		if ShopCatalog.upgrade(upgrade_id).is_empty():
			continue
		levels[upgrade_id] = clampi(maxi(level_of(upgrade_id), int(target[1])), 0, ShopCatalog.max_level(upgrade_id))
		if upgrade_id == "boost" and boost_charges == 0:
			boost_charges = BOOST_CHARGES


func total_stars() -> int:
	var sum := 0
	for value in best_stars.values():
		sum += value
	return sum


## Light Points a rating is worth. scale: the level's reward_scale (1.0 in Levels 1-5).
func points_for(stars: int, scale: float = 1.0) -> int:
	return roundi(points_for_stars[clampi(stars, 0, points_for_stars.size() - 1)] * scale)


## Called once when a level is won. Returns the points paid (only for stars not earned before).
func commit_level(level_number: int, stars: int, delivered: int, scale: float = 1.0) -> int:
	var before: int = best_stars.get(level_number, 0)
	var gained := maxi(points_for(stars, scale) - points_for(before, scale), 0)
	best_stars[level_number] = maxi(stars, before)
	points += gained
	total_points_earned += gained
	total_rescued += delivered
	return gained


## Why the next tier of an upgrade can or cannot be bought right now, for the shop UI:
## "unknown" (no such upgrade), "level" (its category unlocks later), "max" (a tiered upgrade at its
## last tier), "owned" (the dinghy), "ready" (the boost, charges left), "points" (too expensive) or "" (buyable).
## next_level is the level the player is about to play. Nothing else gates a purchase: once the
## category is open, the next tier needs only the one before it (which owning it implies) and points.
func status(id: String, next_level: int) -> String:
	var entry := ShopCatalog.upgrade(id)
	if entry.is_empty():
		return "unknown"
	var level := level_of(id)
	if int(entry["type"]) == ShopCatalog.Type.CONSUMABLE:
		# The boost pack: not sold again while a charge is left; once all are spent, a new pack is.
		if boost_charges > 0:
			return "ready"
	elif level >= ShopCatalog.max_level(id):
		if int(entry["type"]) == ShopCatalog.Type.PERMANENT:
			return "owned"
		return "max"
	if next_level < int(entry["unlock_level"]):
		return "level"
	if points < next_price(id):
		return "points"
	return ""


## Buys the next tier. Refused (and nothing is charged) unless status() is "".
func purchase(id: String, next_level: int) -> bool:
	if status(id, next_level) != "":
		return false
	var consumable := int(ShopCatalog.upgrade(id)["type"]) == ShopCatalog.Type.CONSUMABLE
	var tier := 1 if consumable else level_of(id) + 1
	var price := ShopCatalog.tier_price(id, tier)
	if price <= 0 or price > points:
		return false
	points -= price
	if consumable:
		levels[id] = level_of(id) + 1 # Packs bought so far.
		boost_charges += BOOST_CHARGES
	else:
		levels[id] = tier
		unshown.append(id)
	purchases.append({"id": id, "tier": tier, "price": price, "after_level": next_level - 1})
	return true


## Takes one charge (adding the boost to a level). False if none is left.
func use_boost() -> bool:
	if not has_boost:
		return false
	boost_charges -= 1
	return true


## Gives a charge back (the boost was added to a level but not used there).
func refund_boost() -> void:
	boost_charges += 1
