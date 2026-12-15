class_name ShopCatalog
extends RefCounted
## The single source of truth for the shop: five upgrades, their prices, tiers, unlock levels and
## the words the shop shows for them. RescueEconomy keeps how far each one has been bought; the
## boat, the lighthouse and the dinghy read their effect from that level.
##
## Three upgrades have two tiers (TIERED): each tier is bought on its own, the next one costs more,
## and the card shows LEVEL n/2 until MAX LEVEL. The Oxygen Boost is a pack of three charges (CONSUMABLE,
## used whenever the player likes; a new pack is sold once all three are spent) and the Rescue Dinghy a permanent single purchase (PERMANENT).
##
## unlock_level is first availability only: the category appears in the shop when that level is
## unlocked (the first win of the level before it). After that a tier can be bought whenever the
## previous one is owned and the points are there. There are no other gates.

enum Kind { CAPACITY, SPEED, LIGHT, DINGHY, BOOST }
enum Type { TIERED, CONSUMABLE, PERMANENT }

const SHOP_UNLOCK_LEVEL := 4

## In the order the shop shows them: Boat Capacity, Boat Engine and Lighthouse Power on top,
## Oxygen Boost and Rescue Dinghy below. "tiers": one price per tier, cheapest first.
## "current"/"next": the card's effect lines for each level owned (index = level).
const UPGRADES := [
	{"id": "capacity", "kind": Kind.CAPACITY, "type": Type.TIERED, "title": "Boat Capacity",
		"detail": "Carry more survivors on every trip.", "unlock_level": 4,
		"tiers": [450, 700], "tier_names": ["Extra Seat", "Third Seat"],
		"current": ["1 survivor", "2 survivors", "3 survivors"],
		"next": ["Carry 2 survivors", "Carry 3 survivors"]},
	{"id": "engine", "kind": Kind.SPEED, "type": Type.TIERED, "title": "Boat Engine",
		"detail": "A faster boat; every rock hit hurts the engine less.", "unlock_level": 5,
		"tiers": [450, 650], "tier_names": ["Faster Engine", "Turbo Engine"],
		"current": ["standard speed", "+18% speed", "+36% speed"],
		"next": ["+18% speed", "+36% total speed"]},
	{"id": "light", "kind": Kind.LIGHT, "type": Type.TIERED, "title": "Lighthouse Power",
		"detail": "A longer, wider beam through the night.", "unlock_level": 7,
		"tiers": [350, 550], "tier_names": ["Brighter Lighthouse", "Lighthouse Lens"],
		"current": ["standard beam", "brighter beam", "lens beam"],
		"next": ["Brighter, wider beam", "Lens: cuts the darkest night"]},
	{"id": "boost", "kind": Kind.BOOST, "type": Type.CONSUMABLE, "title": "Oxygen Boost",
		"detail": "3 charges: +15 s of oxygen each, use them when you like", "unlock_level": 4,
		"tiers": [500], "tier_names": ["Oxygen Boost"]},
	{"id": "dinghy", "kind": Kind.DINGHY, "type": Type.PERMANENT, "title": "Rescue Dinghy",
		"detail": "Fetches survivors near the harbor on its own.", "unlock_level": 9,
		"tiers": [900], "tier_names": ["Rescue Dinghy"]},
]

## The eight items of the old shop, each now one tier of an upgrade: old id -> [upgrade id, tier].
## Only used to carry old state over (RescueEconomy.restore); nothing sells these ids.
const LEGACY_IDS := {
	"capacity_1": ["capacity", 1], "capacity_2": ["capacity", 2],
	"speed_1": ["engine", 1], "speed_2": ["engine", 2],
	"light_1": ["light", 1], "light_2": ["light", 2],
	"boost": ["boost", 1], "dinghy": ["dinghy", 1],
}


static func upgrade(id: String) -> Dictionary:
	for entry in UPGRADES:
		if entry["id"] == id:
			return entry
	return {}


static func ids() -> Array[String]:
	var list: Array[String] = []
	for entry in UPGRADES:
		list.append(String(entry["id"]))
	return list


static func title_of(id: String) -> String:
	return String(upgrade(id).get("title", id))


static func is_tiered(id: String) -> bool:
	return int(upgrade(id).get("type", -1)) == Type.TIERED


## How many times the upgrade can be bought: 2 for a tiered one, 1 for the boost and the dinghy.
static func max_level(id: String) -> int:
	return (upgrade(id).get("tiers", []) as Array).size()


## The price of tier `tier` (1-based), or 0 if there is no such tier.
static func tier_price(id: String, tier: int) -> int:
	var tiers: Array = upgrade(id).get("tiers", [])
	return int(tiers[tier - 1]) if tier >= 1 and tier <= tiers.size() else 0


## The old item name of a tier ("Third Seat"), for the upgrade moments and the campaign summary.
static func tier_name(id: String, tier: int) -> String:
	var names: Array = upgrade(id).get("tier_names", [])
	return String(names[tier - 1]) if tier >= 1 and tier <= names.size() else title_of(id)


## Everything bought at once costs this (2950 with the prices above).
static func total_cost() -> int:
	var sum := 0
	for entry in UPGRADES:
		for price in entry["tiers"]:
			sum += int(price)
	return sum


## The card's effect lines for a tiered upgrade at `level`: ["Current: ...", "Next: ..."].
static func effect_lines(id: String, level: int) -> Array[String]:
	var entry := upgrade(id)
	var current: Array = entry.get("current", [])
	var next: Array = entry.get("next", [])
	var lines: Array[String] = ["", ""]
	if current.is_empty():
		return lines
	lines[0] = "Current: " + String(current[clampi(level, 0, current.size() - 1)])
	lines[1] = "Next: " + String(next[level]) if level < next.size() else "Fully upgraded"
	return lines


## Upgrades that first appear in the shop when Level `level_number` is unlocked (Levels 4-9 only:
## Levels 8-10 add no new upgrade).
static func unlocking_at(level_number: int) -> Array[String]:
	var list: Array[String] = []
	for entry in UPGRADES:
		if int(entry["unlock_level"]) == level_number:
			list.append(String(entry["id"]))
	return list
