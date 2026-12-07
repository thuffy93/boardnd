class_name Collapse
extends RefCounted
## A Pit floor that's been lingered on collapses. When the floor clock warns,
## tiles start to crumble in waves, farthest from the way out first and the
## way out's own tile last. Each wave cracks (a warning) and then drops.
## Whatever stands on a dropped tile falls to the floor below, keeping what
## it carries; a hand-holding chain falls together. Off the bottom floor is
## the abyss: you go home the way a wipe does, your pack left for rescue.
##
## Hooks: `collapseWave` and `fell` events; God's Shake and Brace; each
## carried piece of junk counts the floors it has fallen (`fell`).
##
## State lives on the zone as `crumble`:
##   waves: [[Vector2i...]...], i: next wave, next: tick it drops,
##   cracked: the wave already cracked, gone: {Vector2i: true}


static func active(z: Dictionary) -> bool:
	return z.has("crumble")


static func done(z: Dictionary) -> bool:
	return active(z) and int(z.crumble.i) >= z.crumble.waves.size()


## The floor below this one, or "" at the bottom.
static func below(z: Dictionary) -> String:
	for e in z.def.get("exits", []):
		if e.get("id", "") == "down":
			return e.to
	return ""


static func gone(z: Dictionary, pos: Vector2) -> bool:
	return active(z) and z.crumble.gone.has(FloorGen.cell(z.def, pos))


## Starts the crumble: waves by path distance from the way out.
static func start(z: Dictionary, early := false) -> Array:
	if active(z) or not z.def.has("grid"):
		return []
	var out := {}
	for e in z.def.exits:
		if e.get("id", "") == "out":
			out = e
	if out.is_empty():
		return []
	var exit_cell := FloorGen.cell(z.def, Zone._v2(out.pos))
	var dist := FloorGen._distances(z.def, exit_cell)
	var far := 0
	for c in dist:
		far = maxi(far, int(dist[c]))
	var n := int(WorldDef.CRUMBLE_WAVES)
	var waves: Array = []
	for k in n + 1:
		waves.append([])
	for c in dist:
		if c == exit_cell:
			continue
		var band := mini(n - 1, int(float(dist[c]) * n / float(far + 1)))
		waves[n - 1 - band].append(c)
	waves[n].append(exit_cell)  # the way out goes last
	waves = waves.filter(func(w): return not w.is_empty())
	z.crumble = {"waves": waves, "i": 0, "cracked": -1, "gone": {},
		"next": int(z.tick) + WorldDef.CRACK_TICKS + (0 if early else WorldDef.CRUMBLE_EVERY - WorldDef.CRACK_TICKS)}
	return [{"t": "floorClock", "text": "The floor is cracking! Get out, or go down!", "crumble": true}]


## God's Shake: the next wave comes now (or the crumble starts).
static func shake(z: Dictionary) -> Array:
	if not active(z):
		return start(z, true)
	if done(z):
		return []
	z.crumble.next = mini(int(z.crumble.next), int(z.tick) + WorldDef.CRACK_TICKS)
	return []


## God's Brace: the next wave holds off a while longer.
static func brace(z: Dictionary) -> Array:
	if not active(z) or done(z):
		return []
	z.crumble.next = int(z.crumble.next) + WorldDef.CRUMBLE_EVERY
	if int(z.crumble.cracked) == int(z.crumble.i):
		z.crumble.cracked = -1  # it heals over; it'll crack again before it goes
		return [{"t": "collapseWave", "phase": "mend", "wave": int(z.crumble.i), "cells": _cells(z.crumble.waves[z.crumble.i])}]
	return []


static func _cells(wave: Array) -> Array:
	return wave.map(func(c): return [c.x, c.y])


## Once a tick on a Pit floor with someone on it.
static func tick(z: Dictionary) -> Array:
	var events := land(z)
	if not active(z) or done(z):
		events.append_array(_falls(z))
		return events
	var cr: Dictionary = z.crumble
	var i := int(cr.i)
	if int(cr.cracked) < i and int(z.tick) >= int(cr.next) - WorldDef.CRACK_TICKS:
		cr.cracked = i
		events.append({"t": "collapseWave", "phase": "crack", "wave": i, "cells": _cells(cr.waves[i])})
	if int(z.tick) >= int(cr.next) and int(cr.cracked) == i:
		for c in cr.waves[i]:
			cr.gone[c] = true
		events.append({"t": "collapseWave", "phase": "drop", "wave": i, "cells": _cells(cr.waves[i]),
			"last": i == cr.waves.size() - 1})
		cr.i = i + 1
		cr.next = int(z.tick) + WorldDef.CRUMBLE_EVERY
	events.append_array(_falls(z))
	return events


## Everything on a dropped tile falls.
static func _falls(z: Dictionary) -> Array:
	if not active(z) or z.crumble.gone.is_empty():
		return []
	var events: Array = []
	var to := below(z)
	var owners: Array = []
	for id in z.creatures.keys():
		var c: Dictionary = z.creatures[id]
		if c.get("state", "") == "gone" or c.get("falling", false) or not gone(z, c.pos):
			continue
		match c.kind:
			"quester":
				for o in Zone._chain_owners(z, c):
					if not owners.has(o):
						owners.append(o)
			"monster":
				c.state = "gone"
				events.append({"t": "vanish", "id": c.id, "kind": "fell"})
				if to != "":
					_queue(z.world, to, {"kind": "monster", "type": c.type})
			"object":
				if c.thing.get("kind", "") == "junk":
					c.state = "gone"
					events.append({"t": "vanish", "id": c.id, "kind": "fell"})
					if to != "":
						var t: Dictionary = c.thing.duplicate(true)
						t.fell = int(t.get("fell", 0)) + 1
						_queue(z.world, to, {"kind": "junk", "thing": t})
	if owners.is_empty():
		return events
	for o in owners:
		for id in Zone.mine(z, o):
			z.creatures[id].falling = true
	if to != "":
		for o in owners:
			WorldState.fall_haul(z.world, o)
			events.append({"t": "fell", "owner": o, "from": z.map, "to": to})
			events.append_array(Zone._leave(z, o, to, null, "fell"))
		return events
	# The bottom floor: the abyss.
	for o in owners:
		events.append({"t": "fell", "owner": o, "from": z.map, "to": "abyss"})
	if Zone.owners(z).all(func(o): return owners.has(o)):
		events.append_array(Zone._wipe(z))
		return events
	var home := WorldState.home_map()
	for o in owners:
		events.append_array(Zone._leave_pack(z, o))
		for id in Zone.mine(z, o):
			var q: Dictionary = z.creatures[id]
			q.state = "idle"
			q.hp = maxi(1, int(Zone.max_hp(q) * 0.5))
		events.append_array(Zone._leave(z, o, home, Zone._v2(WorldDef.MAPS[home].arrive), "wake"))
	return events


static func _queue(v: Dictionary, map: String, what: Dictionary) -> void:
	if not v.has("falling"):
		v.falling = {}
	if not v.falling.has(map):
		v.falling[map] = []
	v.falling[map].append(what)


## What fell from above lands here, anywhere the floor still holds.
static func land(z: Dictionary) -> Array:
	var q: Array = z.world.get("falling", {}).get(z.map, [])
	if q.is_empty():
		return []
	z.world.falling.erase(z.map)
	var events: Array = []
	for what in q:
		var at := spot(z)
		z.landed = int(z.get("landed", 0)) + 1
		match what.kind:
			"junk":
				var t: Dictionary = what.thing
				t.id = "fell%d" % int(z.landed)
				t.pos = [at.x, at.y]
				z.creatures[t.id] = Zone._thing_creature(z.world, t)
			"monster":
				var id := "fell%d" % int(z.landed)
				var m := Zone._monster(id, what.type, at)
				m.mode = "fight"
				z.creatures[id] = m
		events.append({"t": "landed", "kind": what.kind, "x": at.x, "z": at.y})
	return events


## A random spot on the floor that's still there.
static func spot(z: Dictionary) -> Vector2:
	var g: Dictionary = z.def.grid
	for i in 200:
		var c := Vector2i(Rng.next_int(z.rng, int(g.w)), Rng.next_int(z.rng, int(g.h)))
		if FloorGen.open_cell(z.def, c) and not (active(z) and z.crumble.gone.has(c)):
			return FloorGen.centre(z.def, c)
	return Zone._v2(z.def.arrive)


## What a newcomer needs to draw the floor: [[x, y]...] cracked and gone.
static func picture(z: Dictionary) -> Dictionary:
	if not active(z):
		return {}
	var cracked: Array = []
	if int(z.crumble.cracked) == int(z.crumble.i) and not done(z):
		cracked = _cells(z.crumble.waves[z.crumble.i])
	return {"gone": _cells(z.crumble.gone.keys()), "cracked": cracked}
