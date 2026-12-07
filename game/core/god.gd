class_name God
extends RefCounted
## God mode: the host plays the Pit (Homeland's god, boiled down). Chaos is
## earned from what players do below (grabs, bonks, wipes, hauls carried
## out) and spent on miracles cast into a floor someone is on. Pure rules on
## the world and zone dictionaries; the host applies them and routes events.


static func chaos(v: Dictionary) -> int:
	return int(v.get("god", {}).get("chaos", WorldDef.CHAOS_START))


static func _set_chaos(v: Dictionary, n: int) -> void:
	if not v.has("god"):
		v.god = {"chaos": WorldDef.CHAOS_START, "cast": 0}
	v.god.chaos = clampi(n, 0, WorldDef.CHAOS_MAX)


## What players did feeds the god. Returns the chaos gained.
static func earn(v: Dictionary, evs: Array) -> int:
	var gain := 0
	for e in evs:
		gain += int(WorldDef.CHAOS_FOR.get(e.get("t", ""), 0))
		if e.get("t", "") == "banked":
			gain += maxi(1, int(e.amount) / 10)
			if e.has("waves_left"):
				gain += maxi(3, WorldDef.CHAOS_CLOSE_CALL - 2 * int(e.waves_left))
			gain += WorldDef.CHAOS_PER_FLOOR_FALLEN * int(e.get("floors", 0))
		if e.get("t", "") == "packFound" and not e.get("own", true):
			gain += WorldDef.CHAOS_RESCUE
	if gain > 0:
		_set_chaos(v, chaos(v) + gain)
	return gain


## Can this miracle be cast into this zone now? "" if so, or why not.
static func why_not(v: Dictionary, z: Dictionary, id: String) -> String:
	var m: Dictionary = WorldDef.MIRACLES.get(id, {})
	if m.is_empty():
		return "No such miracle."
	if not Zone.dungeon(z):
		return "Miracles only work in the Pit."
	if z.order.is_empty():
		return "Nobody's down there."
	if chaos(v) < int(m.cost):
		return "Not enough chaos (%d / %d)." % [chaos(v), int(m.cost)]
	if id == "shake" and Collapse.done(z):
		return "There's nothing left to shake."
	if id == "brace" and (not Collapse.active(z) or Collapse.done(z)):
		return "The floor isn't crumbling."
	return ""


## Casts a miracle into zone `z`. `at`: the spot aimed at; `target`: the
## player character aimed at. Returns events (or a rejection).
static func cast(v: Dictionary, z: Dictionary, id: String, at := Vector2.ZERO, target := "") -> Array:
	var why := why_not(v, z, id)
	if why != "":
		return [{"t": "rejected", "why": why}]
	var m: Dictionary = WorldDef.MIRACLES[id]
	if m.aim == "player" and not (z.creatures.has(target) and z.creatures[target].kind == "quester"):
		return [{"t": "rejected", "why": "Point at a player."}]
	_set_chaos(v, chaos(v) - int(m.cost))
	v.god.cast = int(v.god.get("cast", 0)) + 1
	var spot := _open_spot(z, at)
	var text: String = m.text
	var events: Array = []
	match id:
		"bait":
			var gen: Dictionary = WorldDef.MAPS[z.map].gen.get("junk", {})
			var t := Loot.roll(z.rng, 2, float(gen.get("mult", 1.0)))
			t.rarity = 3  # Unhinged, and shiny: greed does the rest
			if not t.traits.has("glittered"):
				t.traits.append("glittered")
			t.value = Loot.value(t)
			t.id = "bait%d" % int(v.god.cast)
			t.kind = "junk"
			t.name = Loot.title(t)
			t.pos = [spot.x, spot.y]
			z.creatures[t.id] = Zone._thing_creature(v, t)
		"wake":
			var members: Array = WorldDef.GROUPS["caller_pack"]
			for k in members.size():
				var mem: Array = members[k]
				var mid := "god%d_%d" % [int(v.god.cast), k]
				var pos: Vector2 = spot + Vector2(mem[1], mem[2])
				if not FloorGen.walkable(z.def, pos):
					pos = spot
				var mon := Zone._monster(mid, mem[0], pos)
				mon.mode = "fight"
				z.creatures[mid] = mon
		"mark":
			var who: Dictionary = z.creatures[target]
			text = text % who.name
			for c in z.creatures.values():
				if c.kind == "monster" and Zone.alive(c) and c.state != "flee":
					c.full_until = 0
					c.mode = "fight"
					c.target = target
					c.marked = target
		"bless":
			for c in z.creatures.values():
				if c.kind == "object" and c.thing.kind == "junk" and c.state != "gone":
					Loot.bless(c.thing)
		"shake":
			events.append_array(Collapse.shake(z))
		"brace":
			events.append_array(Collapse.brace(z))
	events.push_front({"t": "miracle", "id": id, "name": m.name, "text": text, "x": spot.x, "z": spot.y, "target": target,
		"chaos": chaos(v)})
	return events


## The nearest open floor to where the god pointed.
static func _open_spot(z: Dictionary, at: Vector2) -> Vector2:
	if not z.def.has("grid") or FloorGen.walkable(z.def, at):
		return at
	var c := FloorGen.cell(z.def, at)
	for r in range(1, 12):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var n := c + Vector2i(dx, dy)
				if FloorGen.open_cell(z.def, n):
					return FloorGen.centre(z.def, n)
	return Zone._v2(z.def.arrive)


## What God sees of a floor: everything the eye draws, as plain data, so a
## God on another console (a dedicated server's God) sees exactly what the
## host's own does. `why`: each miracle -> "" (castable) or why not.
static func view(v: Dictionary, z: Dictionary) -> Dictionary:
	var out := {"map": z.map, "name": WorldDef.MAPS[z.map].name, "chaos": chaos(v),
		"grid": z.def.get("grid", {}), "exits": [], "junk": [], "monsters": [], "players": [],
		"gone": [], "cracked": [], "crumble_in": -1, "why": {}}
	for e in z.def.get("exits", []):
		out.exits.append({"id": e.id, "x": float(e.pos[0]), "z": float(e.pos[1]), "stairs": e.get("stairs", false)})
	for c in z.creatures.values():
		if c.get("state", "") == "gone":
			continue
		match c.kind:
			"object":
				if c.thing.get("kind", "") == "junk":
					out.junk.append({"x": c.pos.x, "z": c.pos.y, "rarity": int(c.thing.get("rarity", -1))})
			"monster":
				if Zone.alive(c) and c.state != "flee":
					out.monsters.append({"x": c.pos.x, "z": c.pos.y, "hunting": c.mode == "fight", "marked": c.get("marked", "") != ""})
	for id in z.order:
		var q: Dictionary = z.creatures[id]
		var lead: bool = Zone.mine(z, q.owner).find(id) == 0
		out.players.append({"id": id, "name": q.name, "x": q.pos.x, "z": q.pos.y, "down": q.state == "downed",
			"carry": WorldState.carried(z.world, q.owner) if lead else 0})
	var pic := Collapse.picture(z)
	out.gone = pic.get("gone", [])
	out.cracked = pic.get("cracked", [])
	if Collapse.active(z) and not Collapse.done(z):
		out.crumble_in = maxi(0, (int(z.crumble.next) - int(z.tick)) / Zone.TICK_RATE)
	for id in WorldDef.MIRACLES:
		out.why[id] = why_not(v, z, id)
	return out
