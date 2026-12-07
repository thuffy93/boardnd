class_name Loot
extends RefCounted
## Loot as unique instances (docs/PIT.md): a base kind, a rarity, rolled
## traits, and a history that grows as it's carried. Floors roll finds;
## a find becomes a real, numbered instance of its world when someone grabs
## it. Every field is flat, so an instance maps 1:1 onto a table (a save, an
## onchain table, a token's metadata).
##
##   {uid, base, name, model, slot, rarity, traits, value,
##    world, found_by, found_on, fell, rescued_by}


## Rolls a find for a floor: a base by weight, a rarity by the floor's luck,
## 0-2 traits. Value is base × floor mult × rarity × traits.
static func roll(rng: Dictionary, luck: int, mult: float) -> Dictionary:
	var picks: Array = []
	for i in WorldDef.JUNK.size():
		picks.append([i, int(WorldDef.JUNK[i][3])])
	var base: int = Rng.pick_weighted(rng, picks)
	var j: Array = WorldDef.JUNK[base]
	var tiers: Array = []
	for r in WorldDef.RARITIES.size():
		tiers.append([r, int(WorldDef.RARITIES[r].odds[clampi(luck, 0, 2)])])
	var it := {"base": base, "name": j[0], "model": j[1], "slot": j[4], "rarity": int(Rng.pick_weighted(rng, tiers)),
		"traits": [], "fell": 0, "mult": mult}
	var rollable: Array = []
	for t in WorldDef.TRAITS:
		if int(WorldDef.TRAITS[t].roll) > 0:
			rollable.append([t, int(WorldDef.TRAITS[t].roll)])
	for slot in 2:
		if Rng.next_int(rng, 100) < WorldDef.TRAIT_CHANCE:
			var t: String = Rng.pick_weighted(rng, rollable)
			if not it.traits.has(t):
				it.traits.append(t)
	it.value = value(it)
	return it


static func value(it: Dictionary) -> int:
	var v := float(WorldDef.JUNK[int(it.base)][2]) * float(it.get("mult", 1.0))
	v *= float(WorldDef.RARITIES[int(it.rarity)].mult)
	for t in it.get("traits", []):
		v *= float(WorldDef.TRAITS[t].mult)
	return maxi(1, int(round(v)))


## "Haunted Glittered Sus Stick".
static func title(it: Dictionary) -> String:
	if not it.has("base"):
		return String(it.get("name", "?"))
	var words: Array = it.get("traits", []).map(func(t): return WorldDef.TRAITS[t].name)
	words.append(String(WorldDef.JUNK[int(it.base)][0]))
	return " ".join(words)


static func rarity_name(it: Dictionary) -> String:
	return WorldDef.RARITIES[int(it.get("rarity", 0))].name


static func color(it: Dictionary) -> Color:
	return Color(WorldDef.RARITIES[int(it.get("rarity", 0))].color)


## Grabbed: it becomes a numbered instance of this world, with a finder.
static func stamp(v: Dictionary, it: Dictionary, finder: String, map: String) -> Dictionary:
	var out := it.duplicate(true)
	if out.has("uid"):
		return out  # found before (it fell, or was spilled): keeps its history
	v.next_item = int(v.get("next_item", 1))
	out.uid = "%s-%d" % [world_id(v), int(v.next_item)]
	v.next_item = int(v.next_item) + 1
	out.world = world_id(v)
	out.found_by = finder
	out.found_on = map
	out.erase("id")
	out.erase("pos")
	out.erase("kind")
	return out


static func world_id(v: Dictionary) -> String:
	if not v.has("id"):
		v.id = "w%d" % int(v.get("seed", 0))
	return String(v.id)


## Carried down another floor: count it, and two floors earns Fell Far.
static func fell(it: Dictionary) -> void:
	it.fell = int(it.get("fell", 0)) + 1
	if int(it.fell) >= WorldDef.FELL_FAR_AT and it.has("traits") and not it.traits.has("fell_far"):
		it.traits.append("fell_far")


## Blessed: one tier up (up to the top), worth more.
static func bless(it: Dictionary) -> void:
	if not it.has("base"):
		it.value = int(it.value) * 2  # a spilled sack: just worth more
		return
	it.rarity = mini(int(it.rarity) + 1, WorldDef.RARITIES.size() - 1)
	it.value = value(it)
