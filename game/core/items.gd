class_name Items
extends RefCounted
## Bags and gear on a Quester's sheet (pure data, like the rest of core/).
##
## sheet.bag is a list of item ids (at most WorldDef.BAG_SIZE); sheet.gear is
## {weapon, shield, charm} -> item id or "". Homeland's item kinds: weapons,
## shields and charms are worn; "use" items are consumed; valuables are only
## for selling, and are never lost.


static func def(id: String) -> Dictionary:
	return WorldDef.ITEMS.get(id, {})


static func bag(s: Dictionary) -> Array:
	if not s.has("bag"):
		s.bag = []
	return s.bag


static func gear(s: Dictionary) -> Dictionary:
	if not s.has("gear"):
		s.gear = {"weapon": "", "shield": "", "charm": ""}
	return s.gear


static func is_wearable(id: String) -> bool:
	return def(id).get("kind", "") in WorldDef.SLOTS


## Adds an item to the bag. False if the bag is full.
static func add(s: Dictionary, id: String) -> bool:
	if bag(s).size() >= WorldDef.BAG_SIZE:
		return false
	bag(s).append(id)
	return true


static func take(s: Dictionary, id: String) -> bool:
	var i := bag(s).find(id)
	if i < 0:
		return false
	bag(s).remove_at(i)
	return true


## Wears an item from the bag; what was in that slot goes back to the bag.
static func equip(s: Dictionary, id: String) -> bool:
	if not is_wearable(id) or not bag(s).has(id):
		return false
	var slot: String = def(id).kind
	take(s, id)
	var old: String = gear(s).get(slot, "")
	gear(s)[slot] = id
	if old != "":
		bag(s).append(old)
	return true


static func unequip(s: Dictionary, slot: String) -> bool:
	var id: String = gear(s).get(slot, "")
	if id == "" or bag(s).size() >= WorldDef.BAG_SIZE:
		return false
	gear(s)[slot] = ""
	bag(s).append(id)
	return true


## Statuses something worn keeps off.
static func wards(s: Dictionary) -> Array:
	var out: Array = []
	for slot in WorldDef.SLOTS:
		out.append_array(def(gear(s).get(slot, "")).get("ward", []))
	return out


## The sum of a stat over everything worn (multipliers multiply).
static func bonus(s: Dictionary, stat: String) -> float:
	var mult := stat in ["parry", "exp"]
	var total := 1.0 if mult else 0.0
	for slot in WorldDef.SLOTS:
		var it := def(gear(s).get(slot, ""))
		if it.has(stat):
			total = total * float(it[stat]) if mult else total + float(it[stat])
	return total


## What wearing `id` instead of the current item would change, for the
## equipment screen (Homeland's FrameEquipStatChange): {stat: delta}.
static func change(s: Dictionary, id: String) -> Dictionary:
	if not is_wearable(id):
		return {}
	var after := s.duplicate(true)
	bag(after).append(id)
	equip(after, id)
	var out := {}
	for k in ["life", "pow", "power", "speed", "wisdom", "def", "parry", "exp"]:
		var d := bonus(after, k) - bonus(s, k)
		if absf(d) > 0.001:
			out[k] = d
	return out


static func valuables_worth(s: Dictionary) -> int:
	var total := 0
	for id in bag(s):
		total += int(def(id).get("worth", 0))
	return total
