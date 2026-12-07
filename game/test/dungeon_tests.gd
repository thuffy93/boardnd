class_name DungeonTests
extends RefCounted
## Headless checks for the Mystery Dungeon prototype (docs/HYBRID_STUDY.md):
## generated floors under Homeland's rules, POW as the belly, the floor
## clock, and the faint-and-rescue loop.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_floors_are_seeded_and_sound()
	_the_cave_joins_the_world()
	_walls_stop_monsters()
	_a_cache_is_used_up()
	_walking_underground_costs_pow()
	_lingering_brings_the_clock()
	_coin_found_below_is_carried()
	_a_faint_below_leaves_a_pack()
	_going_back_for_your_own_pack()
	_a_friend_brings_it_home()
	_a_fresh_floor_keeps_the_pack()
	_unanswered_requests_lapse()


func _world() -> Dictionary:
	return WorldState.create(1, ZoneTests.party(3))


func _open(v: Dictionary, map: String, seed := 1, at: Variant = null) -> Dictionary:
	var z := Zone.create(v, map, seed)
	Zone.enter(z, v.accounts.host.sheets, "host", at)
	z.scenes.clear()
	return z


func _has(events: Array, t: String, extra := {}) -> bool:
	for e in events:
		if e.get("t", "") != t:
			continue
		var ok := true
		for k in extra:
			if e.get(k) != extra[k]:
				ok = false
		if ok:
			return true
	return false


## Open cells minus one, against the corridors: a floor with a loop has more
## connections than a tree of its rooms would.
func _has_loop(def: Dictionary) -> bool:
	# Remove any one corridor cell: with a loop, some removal still leaves the
	# start and the stairs joined. Cheaper proxy: count room-to-room links.
	var g: Dictionary = def.grid
	var edges := 0
	var nodes := 0
	for y in int(g.h):
		for x in int(g.w):
			if not FloorGen.open_cell(def, Vector2i(x, y)):
				continue
			nodes += 1
			if FloorGen.open_cell(def, Vector2i(x + 1, y)):
				edges += 1
			if FloorGen.open_cell(def, Vector2i(x, y + 1)):
				edges += 1
	return edges >= nodes  # a tree has exactly nodes - 1


func _floors_are_seeded_and_sound() -> void:
	var spec: Dictionary = WorldDef.MAPS.cave1
	var a := FloorGen.generate("cave1", spec, 7)
	var b := FloorGen.generate("cave1", spec, 7)
	var c := FloorGen.generate("cave1", spec, 8)
	_check.call(a.grid.rows == b.grid.rows, "the same seed builds the same floor")
	_check.call(a.grid.rows != c.grid.rows, "another seed builds another floor")
	var bad := []
	for seed in range(1, 41):
		for id in ["cave1", "cave2", "cave3"]:
			var d := FloorGen.generate(id, WorldDef.MAPS[id], seed)
			var start := Zone._v2(d.arrive)
			if not FloorGen.walkable(d, start):
				bad.append("%s/%d start" % [id, seed])
			for e in d.exits:
				if not FloorGen.reachable(d, start, Zone._v2(e.pos)):
					bad.append("%s/%d exit %s" % [id, seed, e.id])
				if start.distance_to(Zone._v2(e.pos)) <= Zone.EXIT_RANGE + 1.0:
					bad.append("%s/%d starts in exit %s" % [id, seed, e.id])
			for t in d.things:
				if not FloorGen.reachable(d, start, Zone._v2(t.pos)):
					bad.append("%s/%d thing %s" % [id, seed, t.id])
			for sp in d.spawns:
				if not FloorGen.walkable(d, Zone._v2(sp.at)):
					bad.append("%s/%d spawn" % [id, seed])
			if not _has_loop(d):
				bad.append("%s/%d no loop" % [id, seed])
			if d.rooms.size() < 4:
				bad.append("%s/%d only %d rooms" % [id, seed, d.rooms.size()])
	_check.call(bad.is_empty(), "every floor over 40 seeds: walkable start, reachable exits and things, a loop, 4+ rooms %s" % [bad.slice(0, 5)])
	var d3 := FloorGen.generate("cave3", WorldDef.MAPS.cave3, 3)
	_check.call(d3.things.any(func(t): return t.id == "farmhand"), "the farmhand waits on the third floor")
	_check.call(d3.exits.all(func(e): return e.id != "down"), "and the third floor is the bottom")
	_check.call(d3.spawns.any(func(s): return s.get("house", false)), "every floor has a setback room")
	_check.call(d3.things.any(func(t): return t.id == "cache"), "and a reward room")


func _the_cave_joins_the_world() -> void:
	var v := _world()
	var z := _open(v, "hills", 1)
	var exit: Dictionary = z.def.exits.filter(func(e): return e.to == "cave1")[0]
	z.creatures.f.pos = Zone._v2(exit.pos)
	var ev := Zone.request(z, "f", {"type": "travel"})
	_check.call(_has(ev, "travel", {"to": "cave1"}) and not ev[0].has("x"), "the hills lead into the cave, to wherever its floor starts")
	z = _open(v, "cave1", 5)
	_check.call(z.def.has("grid") and z.def.dungeon, "a cave zone is a generated floor")
	_check.call(z.creatures.f.pos == Zone._v2(z.def.arrive), "you arrive at the floor's start")
	var down: Dictionary = z.def.exits.filter(func(e): return e.id == "down")[0]
	z.creatures.f.pos = Zone._v2(down.pos)
	ev = Zone.request(z, "f", {"type": "travel"})
	_check.call(_has(ev, "travel", {"to": "cave2", "how": "stairs"}), "the stairs lead down")
	var out: Dictionary = z.def.exits.filter(func(e): return e.id == "out")[0]
	z.creatures.f.pos = Zone._v2(out.pos)
	ev = Zone.request(z, "f", {"type": "travel"})
	_check.call(_has(ev, "travel", {"to": "hills"}) and ev[0].has("x"), "and the way out leads back to the hills")
	# Through a host: the layout travels with the zone picture.
	var h := Host.new_world(4)
	h.connect_client(1)
	h.receive(1, {"t": "login", "name": "p", "sheets": [WorldDef.new_character("a", "A", "fighter")]})
	h._leave_zone(1)
	h.outbox.clear()
	h._enter_zone(1, "cave1", null, "walk")
	var pic: Array = h.outbox.filter(func(o): return o[1].t == "zone")
	_check.call(not pic.is_empty() and pic[0][1].has("def") and pic[0][1].def.has("grid"), "the host sends the floor's layout to the client")
	_check.call(h.zones.cave1.creatures["p/a"].pos == Zone._v2(h.zones.cave1.def.arrive), "and puts the player at its start")
	h._leave_zone(1)
	h._enter_zone(1, "cave1", Vector2(-1000, -1000), "arrive")
	_check.call(h.zones.cave1.creatures["p/a"].pos == Zone._v2(h.zones.cave1.def.arrive), "a stale spot on a rebuilt floor falls back to the start")


func _walls_stop_monsters() -> void:
	var v := _world()
	var z := _open(v, "cave1", 2)
	var m := Zone._monster("t", "minion", Zone._v2(z.def.arrive))
	z.creatures.t = m
	var into_rock := false
	for i in 600:
		Zone._step(z, m, m.pos + Vector2(1000, 37), 1.0, 0.1)
		if not FloorGen.walkable(z.def, m.pos):
			into_rock = true
	_check.call(not into_rock, "a monster walking at a wall never ends up inside the rock")


func _a_cache_is_used_up() -> void:
	var v := _world()
	var z := _open(v, "cave1", 3)
	var cache = z.creatures.get("cache")
	_check.call(cache != null, "the floor has a cache")
	if cache == null:
		return
	z.creatures.f.pos = cache.pos + Vector2(0.5, 0)
	var ev := Zone.request(z, "f", {"type": "interact", "target": "cache"})
	_check.call(_has(ev, "looted") and _has(ev, "vanish", {"id": "cache"}), "opening the cache empties it")
	_check.call(not WorldState.flag(v, "cache"), "without leaving a mark on the world")
	ev = Zone.request(z, "f", {"type": "interact", "target": "cache"})
	_check.call(not _has(ev, "looted"), "and it can't be opened twice")


## Walks `who` `steps` times by `each` units (moves as a client reports them).
func _walk(z: Dictionary, who: String, steps: int, each := 2.0) -> Array:
	var ev: Array = []
	for i in steps:
		var p: Vector2 = z.creatures[who].pos + Vector2(each, 0)
		ev.append_array(Zone.request(z, who, {"type": "move", "x": p.x, "z": p.y}))
	return ev


func _no_monsters(z: Dictionary) -> void:
	for id in z.creatures.keys():
		if z.creatures[id].kind == "monster":
			z.creatures.erase(id)


func _walking_underground_costs_pow() -> void:
	var v := _world()
	var z := _open(v, "town", 1)
	var f: Dictionary = z.creatures.f
	var before: int = f.pow
	_walk(z, "f", 30)
	_check.call(int(f.pow) == before, "walking in the open costs nothing")
	z = _open(v, "cave1", 1)
	_no_monsters(z)
	f = z.creatures.f
	before = f.pow
	_walk(z, "f", int(Zone.BELLY_STEP / 2.0))
	_check.call(int(f.pow) == before - 1, "underground, every %d units walked costs 1 POW" % int(Zone.BELLY_STEP))
	f.pow = 3
	for i in 300:
		Zone.tick(z)
	_check.call(int(f.pow) == 3, "and POW doesn't come back by itself down there")
	var ev := _walk(z, "f", int(Zone.BELLY_STEP / 2.0) * 3)
	_check.call(int(f.pow) == 0 and _has(ev, "hungry", {"id": "f", "starving": true}), "run out and you're told you're starving")
	var hp: int = f.hp
	ev = _walk(z, "f", int(Zone.BELLY_STEP / 2.0))
	_check.call(int(f.hp) == hp - Zone.STARVE_DMG and _has(ev, "hit", {"by": "hunger"}), "then walking costs Life")
	f.hp = 1
	f.state = "idle"  # the last pang's flinch is over
	ev = _walk(z, "f", int(Zone.BELLY_STEP / 2.0))
	_check.call(f.state == "downed", "and you can starve")
	f.state = "idle"
	f.hp = 20
	z.creatures.f.sheet.bag.append("bread")
	Zone.request(z, "f", {"type": "use_item", "item": "bread", "target": "f"})
	_check.call(int(f.pow) == mini(20, int(f.powMax)), "trail bread fills you back up")
	var bound_pow: int = f.pow
	var m := Zone._monster("x", "minion", f.pos)
	m.mode = "fight"
	z.creatures.x = m
	f.foe = "x"
	_walk(z, "f", 12, 0.1)
	f.foe = ""
	_check.call(int(f.pow) == bound_pow, "shuffling in a fight costs nothing")


func _lingering_brings_the_clock() -> void:
	var v := _world()
	var z := _open(v, "cave1", 4)
	_no_monsters(z)
	var clock: Dictionary = z.def.clock
	var warn := int(clock.warn) * Zone.TICK_RATE
	var every := int(clock.every) * Zone.TICK_RATE
	z.clock = warn - 1
	var ev := Zone.tick(z)
	_check.call(_has(ev, "floorClock"), "linger and you're warned")
	z.clock = warn + every - 1
	ev = Zone.tick(z)
	var came: Array = z.creatures.values().filter(func(c): return c.kind == "monster")
	_check.call(_has(ev, "spawned") and not came.is_empty() and came.all(func(m): return m.mode == "fight"),
		"then more monsters come looking")
	var party_at: Vector2 = z.creatures.f.pos
	_check.call(came.all(func(m): return FloorGen.walkable(z.def, m.pos) and m.pos.distance_to(party_at) > 8.0),
		"from somewhere away from you, on open ground")
	var town := _open(v, "town", 1)
	for i in 50:
		Zone.tick(town)
	_check.call(int(town.clock) == 0, "places above ground have no clock")


## A world with a second player, "ann", whose one fighter is `a`.
func _two(v: Dictionary) -> void:
	WorldState.add_account(v, "ann", [WorldDef.new_character("ann/a", "Ann", "fighter")])


func _wipe_out(z: Dictionary, owner: String) -> Array:
	for id in Zone.mine(z, owner):
		z.creatures[id].hp = 0
		z.creatures[id].state = "downed"
	return Zone.tick(z)


func _coin_found_below_is_carried() -> void:
	var v := _world()
	var z := _open(v, "cave1", 6)
	_no_monsters(z)
	var bol := WorldState.bol(v, "host")
	var m := Zone._monster("x", "skulker", z.creatures.f.pos + Vector2(1, 0))
	z.creatures.x = m
	m.mode = "fight"
	var ev := Zone._damage(z, m, 999, "f")
	_check.call(WorldState.bol(v, "host") == bol and WorldState.carried(v, "host") > 0, "coin found underground is carried, not banked")
	var carried := WorldState.carried(v, "host")
	var out: Dictionary = z.def.exits.filter(func(e): return e.id == "out")[0]
	z.creatures.f.pos = Zone._v2(out.pos)
	ev = Zone.request(z, "f", {"type": "travel"})
	_check.call(_has(ev, "banked") and WorldState.bol(v, "host") == bol + carried and WorldState.carried(v, "host") == 0,
		"walk out alive and it's yours")


func _a_faint_below_leaves_a_pack() -> void:
	var v := _world()
	var z := _open(v, "cave2", 7)
	_no_monsters(z)
	var f: Dictionary = z.creatures.f
	f.sheet.bag.assign(["salve", "bread", "moonstone"])
	f.sheet.gear.weapon = "blade"
	v.accounts.host.dive = 9
	var bol := WorldState.bol(v, "host")
	var fell_at: Vector2 = z.creatures.s.pos
	for id in Zone.mine(z, "host"):
		z.creatures[id].hp = 3
		Zone._damage(z, z.creatures[id], 5, "hunger")
	var ev := Zone.tick(z)
	_check.call(_has(ev, "wiped") and _has(ev, "travel", {"to": "town"}), "a wipe underground still sends you home")
	_check.call(WorldState.bol(v, "host") == bol, "but your banked coin is safe")
	_check.call(f.sheet.bag.is_empty() and f.sheet.gear.weapon == "blade", "the bag stays behind; what you wear comes home")
	_check.call(v.lost.host.items == ["moonstone"], "valuables go straight to the lost-property keeper")
	var r: Dictionary = v.rescues[0] if not v.rescues.is_empty() else {}
	_check.call(not r.is_empty() and r.items.has("salve") and r.items.has("bread") and int(r.bol) == 9 and r.map == "cave2",
		"the rest, and the coin you carried, are left in a pack: a rescue request")
	var pack = z.creatures.get("pack%d" % int(r.get("id", 0)))
	_check.call(pack != null and pack.pos.distance_to(fell_at) < 2.0, "the pack lies where you fell")
	var w: Dictionary = ev.filter(func(e): return e.t == "wiped")[0]
	_check.call(w.recap.any(func(l): return "Hunger hit" in l) and w.recap.any(func(l): return "fell" in l), "and you're told what happened")
	_check.call(WorldState.rescue_lines(v).size() == 1, "the notice board posts the request")


func _going_back_for_your_own_pack() -> void:
	var v := _world()
	var z := _open(v, "cave1", 8)
	_no_monsters(z)
	z.creatures.f.sheet.bag.assign(["salve", "tonic"])
	v.accounts.host.dive = 5
	_wipe_out(z, "host")
	var sheets := Zone.leave(z, "host")
	for q in sheets:
		q.hp = 20
	v.accounts.host.sheets = sheets
	# Straight back down, while the floor is still the same floor.
	Zone.enter(z, sheets, "host")
	var pack: Dictionary = z.creatures.values().filter(func(c): return c.get("thing", {}).get("action", "") == "rescue")[0]
	z.creatures.f.pos = pack.pos + Vector2(0.5, 0)
	var ev := Zone.request(z, "f", {"type": "interact", "target": pack.id})
	var bags: Array = []
	for id in Zone.mine(z, "host"):
		bags.append_array(z.creatures[id].sheet.bag)
	_check.call(_has(ev, "packFound", {"own": true}) and bags.has("salve") and bags.has("tonic"), "go back for your own pack and it's all yours again")
	_check.call(WorldState.carried(v, "host") == 5 and v.rescues.is_empty(), "the coin carried again, and the request closed")


func _a_friend_brings_it_home() -> void:
	var v := _world()
	_two(v)
	var z := _open(v, "cave1", 9)
	_no_monsters(z)
	z.creatures.f.sheet.bag.assign(["salve"])
	v.accounts.host.dive = 7
	_wipe_out(z, "host")
	Zone.leave(z, "host")
	Zone.enter(z, v.accounts.ann.sheets, "ann")
	var pack: Dictionary = z.creatures.values().filter(func(c): return c.get("thing", {}).get("action", "") == "rescue")[0]
	var a: Dictionary = z.creatures["ann/a"]
	a.pos = pack.pos + Vector2(0.5, 0)
	var ev := Zone.request(z, "ann/a", {"type": "interact", "target": pack.id})
	_check.call(_has(ev, "packFound", {"own": false}) and Items.bag(a.sheet).is_empty(), "a friend who finds it keeps nothing")
	_check.call(v.lost.host.items == ["salve"] and int(v.lost.host.bol) == 7, "it goes to the lost-property keeper for you")
	_check.call(int(v.accounts.ann.rescues) == 1 and v.news.back().contains("sent it home"), "and the rescuer is credited in the news")
	var town := _open(v, "town", 1)
	var f: Dictionary = town.creatures.f
	var bol := WorldState.bol(v, "host")
	f.pos = town.creatures.keeper.pos + Vector2(0.8, 0)
	Zone.request(town, "f", {"type": "interact", "target": "keeper"})
	ev = Zone.request(town, "f", {"type": "talk", "choice": "reclaim"})
	var bags: Array = []
	for id in Zone.mine(town, "host"):
		bags.append_array(town.creatures[id].sheet.bag)
	_check.call(bags.has("salve") and WorldState.bol(v, "host") == bol + 7 and not v.lost.has("host"), "collect it in town")
	ev = Zone.request(town, "f", {"type": "interact", "target": "keeper"})
	ev = Zone.request(town, "f", {"type": "talk", "choice": "reclaim"})
	_check.call(_has(ev, "say"), "and then there's nothing more to collect")


func _a_fresh_floor_keeps_the_pack() -> void:
	var v := _world()
	var r := WorldState.post_rescue(v, "ann", "Ann", "cave2", ["salve"], 4)
	var z := _open(v, "cave2", 11)
	var pack = z.creatures.get("pack%d" % int(r.id))
	_check.call(pack != null and FloorGen.walkable(z.def, pack.pos), "a pack still waiting turns up on the rebuilt floor")
	_check.call(pack != null and FloorGen.reachable(z.def, Zone._v2(z.def.arrive), pack.pos), "where you can reach it")
	var house: Array = z.def.spawns.filter(func(sp): return sp.get("pack", false))
	_check.call(not house.is_empty() and Zone._v2(house[0].at).distance_to(pack.pos) < 4.0, "in a room full of monsters")
	_check.call(_open(v, "cave1", 11).creatures.values().all(func(c): return c.get("thing", {}).get("action", "") != "rescue"),
		"and only on the floor where it was lost")


func _unanswered_requests_lapse() -> void:
	var v := _world()
	WorldState.post_rescue(v, "ann", "Ann", "cave1", ["salve"], 4)
	for i in 10:
		WorldState.tick_time(v)
	_check.call(v.rescues.size() == 1, "a request waits a while")
	v.time = int(v.rescues[0].expires) - 1
	var ev := WorldState.tick_time(v)
	_check.call(v.rescues.is_empty() and _has(ev, "rescueLapsed") and v.news.back().contains("gone"), "then lapses, and the pack is gone")
