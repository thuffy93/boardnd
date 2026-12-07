class_name PitTests
extends RefCounted
## Headless checks for the Pit run: junk on every floor, grabbed by walking
## over it and carried until you climb out; monsters that bonk instead of
## fighting; helping each other up.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_floors_have_junk()
	_walking_over_junk_grabs_it()
	_a_bonk_downs_you_and_spills()
	_a_bonked_monster_loses_interest()
	_just_helped_up_is_safe_a_moment()
	_a_fallen_leader_doesnt_pin_the_chain()
	_climbing_out_banks_the_haul()
	_god_earns_from_the_pit()
	_miracles_need_chaos_and_a_floor()
	_wake_mark_bless_collapse()
	_the_clock_starts_the_crumble()
	_waves_close_on_the_way_out()
	_junk_and_monsters_fall_with_the_tiles()
	_a_chain_falls_together()
	_off_the_bottom_is_the_abyss()
	_climbing_out_mid_collapse_banks()
	_drama_pays_more_than_cruelty()
	_finds_are_unique_instances()
	_rarer_deeper()
	_spills_are_whole_pieces()
	_falls_survive_a_rescue()


func _world() -> Dictionary:
	return WorldState.create(1, ZoneTests.party(3))


func _open(v: Dictionary, map: String, seed := 1) -> Dictionary:
	var z := Zone.create(v, map, seed)
	Zone.enter(z, v.accounts.host.sheets, "host")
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


func _junk(z: Dictionary) -> Array:
	return z.creatures.values().filter(func(c): return c.kind == "object" and c.thing.kind == "junk" and c.state != "gone")


## A floor with nothing hunting, so a test controls who meets whom.
func _quiet(map: String, seed := 1) -> Dictionary:
	var v := _world()
	var z := _open(v, map, seed)
	for id in z.creatures.keys():
		if z.creatures[id].kind == "monster":
			z.creatures.erase(id)
	return z


func _floors_have_junk() -> void:
	var z := _quiet("cave1", 3)
	var j := _junk(z)
	_check.call(j.size() == int(WorldDef.MAPS.cave1.gen.junk.count), "every floor has its junk")
	_check.call(j.all(func(c): return FloorGen.walkable(z.def, c.pos)), "all of it where you can reach it")
	var deep := _quiet("cave3", 3)
	var sum := func(list: Array) -> float:
		var t := 0.0
		for c in list:
			t += float(c.thing.value)
		return t / maxf(1.0, list.size())
	_check.call(sum.call(_junk(deep)) > sum.call(j), "deeper junk is worth more")


func _walking_over_junk_grabs_it() -> void:
	var z := _quiet("cave1", 3)
	var j: Dictionary = _junk(z)[0]
	z.creatures.f.pos = j.pos
	var ev := Zone.tick(z)
	_check.call(_has(ev, "grabbed", {"id": "f", "value": int(j.thing.value)}) and j.state == "gone", "walk over junk and it's yours")
	_check.call(WorldState.carried(z.world, "host") == int(j.thing.value) and WorldState.bol(z.world, "host") == WorldState.bol(_world(), "host"),
		"carried, not banked")


func _a_bonk_downs_you_and_spills() -> void:
	var z := _quiet("cave1", 3)
	WorldState.add_carried(z.world, "host", 40)
	var f: Dictionary = z.creatures.f
	var m := Zone._monster("mob", "minion", f.pos + Vector2(3, 0))
	m.mode = "fight"
	z.creatures.mob = m
	var ev := []
	for i in 60:
		ev.append_array(Zone.tick(z))
		if _has(ev, "bonk"):
			break
	_check.call(_has(ev, "bonk", {"id": "f", "by": "mob"}) and f.state == "downed", "a monster's touch bonks you flat")
	_check.call(not _has(ev, "bound") and not _has(ev, "windup"), "no duel: just the bonk")
	_check.call(WorldState.carried(z.world, "host") == 20 and _has(ev, "spilled", {"value": 20}), "half what you carried spills")
	var spill: Dictionary = _junk(z).filter(func(c): return c.thing.get("spilled", false))[0]
	z.creatures.s.pos = spill.pos
	_check.call(not _has(Zone.tick(z), "grabbed"), "not grabbable the same instant")
	ev = []
	for i in WorldDef.BONK_REST + 1:
		ev.append_array(Zone.tick(z))
	_check.call(_has(ev, "grabbed", {"id": "s", "value": 20}), "then anyone can grab it")


func _a_bonked_monster_loses_interest() -> void:
	var z := _quiet("cave1", 3)
	var f: Dictionary = z.creatures.f
	var m := Zone._monster("mob", "minion", f.pos + Vector2(1, 0))
	m.mode = "fight"
	z.creatures.mob = m
	Zone.tick(z)
	_check.call(m.mode == "return" and int(m.full_until) > int(z.tick), "after a bonk it heads home")
	_check.call(Zone._wake(z, m, "noticed").is_empty(), "and won't notice anyone for a while")


func _just_helped_up_is_safe_a_moment() -> void:
	var z := _quiet("cave1", 3)
	var f: Dictionary = z.creatures.f
	for id in ["s", "m"]:
		z.creatures[id].pos = f.pos + Vector2(0, 40)  # out of it
	f.state = "downed"
	f.hp = 0
	Zone._revive(f, 0.5, "s")
	var m := Zone._monster("mob", "minion", f.pos + Vector2(0.5, 0))
	m.mode = "fight"
	z.creatures.mob = m
	var ev := []
	for i in Zone.SAFE_TICKS - 5:
		ev.append_array(Zone.tick(z))
	_check.call(not _has(ev, "bonk"), "just helped up, nothing bonks you for a moment")
	for i in 20:
		ev.append_array(Zone.tick(z))
	_check.call(_has(ev, "bonk", {"id": "f"}), "then it can again")


func _a_fallen_leader_doesnt_pin_the_chain() -> void:
	var z := _quiet("cave1", 3)
	var f: Dictionary = z.creatures.f
	var s: Dictionary = z.creatures.s
	s.pos = f.pos + Vector2(1, 0)
	Zone.request(z, "f", {"type": "link", "target": "s"})
	_check.call(Zone._ahead(z, s) == f, "the second follows the first")
	f.state = "downed"
	_check.call(Zone._ahead(z, s) == null, "with the leader down, the second leads")
	_check.call(Zone._ahead(z, f) == s, "and tows the fallen")


func _climbing_out_banks_the_haul() -> void:
	var z := _quiet("cave1", 3)
	WorldState.add_carried(z.world, "host", 33)
	var bol0 := WorldState.bol(z.world, "host")
	var out: Dictionary = z.def.exits.filter(func(e): return e.id == "out")[0]
	z.creatures.f.pos = Zone._v2(out.pos)
	var ev := Zone.request(z, "f", {"type": "travel"})
	_check.call(_has(ev, "travel", {"to": "town"}) and _has(ev, "banked", {"amount": 33}), "climb out and the haul is banked")
	_check.call(WorldState.bol(z.world, "host") == bol0 + 33 and WorldState.carried(z.world, "host") == 0, "coin in the purse, nothing carried")


func _god_earns_from_the_pit() -> void:
	var v := _world()
	var c0 := God.chaos(v)
	God.earn(v, [{"t": "grabbed"}, {"t": "bonk"}, {"t": "banked", "amount": 50}])
	_check.call(God.chaos(v) == c0 + 1 + 1 + 5, "grabs, bonks and hauls feed the god")
	for i in 100:
		God.earn(v, [{"t": "wiped"}])
	_check.call(God.chaos(v) == WorldDef.CHAOS_MAX, "chaos has a ceiling")


func _miracles_need_chaos_and_a_floor() -> void:
	var v := _world()
	var town := _open(v, "town")
	_check.call(God.why_not(v, town, "bait") != "", "no miracles in town")
	var z := _quiet("cave1", 3)
	z.world.god = {"chaos": 5, "cast": 0}
	_check.call(God.cast(z.world, z, "bait", z.creatures.f.pos)[0].t == "rejected", "not without the chaos")
	z.world.god.chaos = 100
	var n := _junk(z).size()
	var ev := God.cast(z.world, z, "bait", z.creatures.f.pos + Vector2(3, 0))
	_check.call(_has(ev, "miracle", {"id": "bait"}) and _junk(z).size() == n + 1 and God.chaos(z.world) == 90,
		"golden bait drops shiny junk and costs chaos")
	var bait: Dictionary = _junk(z).filter(func(c): return c.id.begins_with("bait"))[0]
	_check.call(FloorGen.walkable(z.def, bait.pos), "where someone can reach it")


func _wake_mark_bless_collapse() -> void:
	var z := _quiet("cave1", 3)
	z.world.god = {"chaos": 200, "cast": 0}
	God.cast(z.world, z, "wake", z.creatures.f.pos + Vector2(6, 0))
	var mons: Array = z.creatures.values().filter(func(c): return c.kind == "monster")
	_check.call(not mons.is_empty() and mons.all(func(m): return m.mode == "fight"), "wake raises a pack already hunting")
	_check.call(God.cast(z.world, z, "mark", Vector2.ZERO, "nobody")[0].t == "rejected", "mark needs a player")
	God.cast(z.world, z, "mark", Vector2.ZERO, "s")
	_check.call(mons.all(func(m): return m.marked == "s"), "marked: everything hunts them")
	var before: Array = _junk(z).map(func(c): return [int(c.thing.rarity), int(c.thing.value)])
	God.cast(z.world, z, "bless")
	var after: Array = _junk(z).map(func(c): return [int(c.thing.rarity), int(c.thing.value)])
	var ok := true
	for i in before.size():
		var top: bool = before[i][0] == WorldDef.RARITIES.size() - 1
		if not top and (after[i][0] != before[i][0] + 1 or after[i][1] <= before[i][1]):
			ok = false
	_check.call(ok, "blessed junk goes up a rarity, and is worth more")
	_check.call(God.cast(z.world, z, "brace")[0].t == "rejected", "nothing to brace before it crumbles")
	var ev := God.cast(z.world, z, "shake")
	_check.call(_has(ev, "miracle", {"id": "shake"}) and Collapse.active(z), "shake starts the collapse")
	var due := int(z.crumble.next)
	God.cast(z.world, z, "brace")
	_check.call(int(z.crumble.next) == due + WorldDef.CRUMBLE_EVERY, "brace holds the next wave off")
	God.cast(z.world, z, "shake")
	_check.call(int(z.crumble.next) <= int(z.tick) + WorldDef.CRACK_TICKS, "shake brings it right back")


# ---------------------------------------------------------------- the collapse

## A crumbling floor, nothing hunting; ticks until wave `n` has dropped.
func _crumbling(map := "cave1") -> Dictionary:
	var z := _quiet(map, 3)
	Collapse.start(z, true)
	return z


func _until_drop(z: Dictionary) -> Array:
	var ev := []
	for i in WorldDef.CRUMBLE_EVERY + WorldDef.CRACK_TICKS + 2:
		ev.append_array(Zone.tick(z))
		if _has(ev, "collapseWave", {"phase": "drop"}):
			break
	return ev


func _the_clock_starts_the_crumble() -> void:
	var z := _quiet("cave1", 3)
	var ev := []
	for i in int(WorldDef.MAPS.cave1.gen.clock.warn) * Zone.TICK_RATE + 1:
		ev.append_array(Zone.tick(z))
	_check.call(_has(ev, "floorClock", {"crumble": true}) and Collapse.active(z), "linger and the floor starts cracking")


func _waves_close_on_the_way_out() -> void:
	var z := _crumbling()
	var out: Dictionary = z.def.exits.filter(func(e): return e.id == "out")[0]
	var exit_cell := FloorGen.cell(z.def, Zone._v2(out.pos))
	var dist := FloorGen._distances(z.def, exit_cell)
	var mean := func(w: Array) -> float:
		var t := 0.0
		for c in w:
			t += float(dist[c])
		return t / w.size()
	var waves: Array = z.crumble.waves
	var ok := true
	for k in waves.size() - 1:
		if mean.call(waves[k + 1]) > mean.call(waves[k]):
			ok = false
	_check.call(ok and waves.size() >= 3, "each wave is nearer the way out than the last")
	_check.call(waves[-1] == [exit_cell], "the way out's own tile goes last")
	var ev := []
	for i in WorldDef.CRACK_TICKS + 1:
		ev.append_array(Zone.tick(z))
	_check.call(_has(ev, "collapseWave", {"phase": "crack", "wave": 0}) and _has(ev, "collapseWave", {"phase": "drop", "wave": 0}),
		"a wave cracks first, then drops")
	var cracked_before_drop := ev.find(ev.filter(func(e): return e.t == "collapseWave" and e.phase == "crack")[0]) \
		< ev.find(ev.filter(func(e): return e.t == "collapseWave" and e.phase == "drop")[0])
	_check.call(cracked_before_drop, "(in that order)")


func _junk_and_monsters_fall_with_the_tiles() -> void:
	var z := _crumbling()
	var c: Vector2i = z.crumble.waves[0][0]
	var at := FloorGen.centre(z.def, c)
	var t := {"id": "testjunk", "kind": "junk", "name": "Test Rock", "model": "", "value": 7, "pos": [at.x, at.y]}
	z.creatures.testjunk = Zone._thing_creature(z.world, t)
	z.creatures.testjunk.unbind = 99999  # nobody grabs it first
	var m := Zone._monster("mob", "minion", at)
	z.creatures.mob = m
	var ev := _until_drop(z)
	ev.append_array(Zone.tick(z))
	_check.call(z.creatures.testjunk.state == "gone" and m.state == "gone", "what was on the tiles is gone")
	var below: Array = z.world.falling.get("cave2", [])
	_check.call(below.any(func(w): return w.kind == "junk" and w.thing.name == "Test Rock" and int(w.thing.fell) == 1)
		and below.any(func(w): return w.kind == "monster"), "and waits on the floor below")
	var z2 := _quiet("cave2", 3)
	z2.world = z.world
	ev = Zone.tick(z2)
	var landed: Array = z2.creatures.values().filter(func(x): return x.kind == "object" and x.thing.get("name", "") == "Test Rock")
	_check.call(_has(ev, "landed") and landed.size() == 1 and FloorGen.walkable(z2.def, landed[0].pos), "it lands somewhere on 2F")


func _a_chain_falls_together() -> void:
	var v := _world()
	WorldState.add_account(v, "wren", [WorldDef.new_character("wren/guest", "Wren", "scout")])
	var z := _open(v, "cave1", 3)
	Zone.enter(z, v.accounts.wren.sheets, "wren")
	for id in z.creatures.keys():
		if z.creatures[id].kind == "monster":
			z.creatures.erase(id)
	var w: Dictionary = z.creatures["wren/guest"]
	var f: Dictionary = z.creatures.f
	w.pos = f.pos + Vector2(1, 0)
	Zone.request(z, "f", {"type": "link", "target": "wren/guest"})
	Zone.request(z, "wren/guest", {"type": "link", "target": "f"})
	_check.call(WorldState.chain_of(v, "f").has("wren/guest"), "(holding hands)")
	WorldState.add_carried(v, "host", 12, {"name": "Sus Stick", "value": 12, "fell": 0})
	Collapse.start(z, true)
	var c: Vector2i = z.crumble.waves[0][0]
	f.pos = FloorGen.centre(z.def, c)
	var ev := _until_drop(z)
	_check.call(_has(ev, "fell", {"owner": "host", "to": "cave2"}) and _has(ev, "fell", {"owner": "wren", "to": "cave2"}),
		"one steps on a hole and the chain falls together")
	_check.call(_has(ev, "travel", {"owner": "wren", "to": "cave2", "how": "fell"}), "down to the next floor")
	_check.call(WorldState.carried(v, "host") == 12 and int(v.accounts.host.haul[0].fell) == 1, "keeping what they carry, which counts the fall")


func _off_the_bottom_is_the_abyss() -> void:
	var z := _crumbling("cave3")
	WorldState.add_carried(z.world, "host", 30)
	var f: Dictionary = z.creatures.f
	f.pos = FloorGen.centre(z.def, z.crumble.waves[0][0])
	var ev := _until_drop(z)
	_check.call(_has(ev, "fell", {"owner": "host", "to": "abyss"}), "nothing below 3F: the abyss")
	_check.call(_has(ev, "wiped") and _has(ev, "packLeft", {"owner": "host"}) and _has(ev, "travel", {"to": "town"}),
		"it ends like a wipe: home, the pack left behind")
	_check.call(z.world.get("rescues", []).size() == 1 and WorldState.carried(z.world, "host") == 0, "and a rescue request goes up")


func _climbing_out_mid_collapse_banks() -> void:
	var z := _crumbling()
	WorldState.add_carried(z.world, "host", 21, {"name": "Rock That Looks Like Dad", "value": 21, "fell": 2})
	_until_drop(z)
	var out: Dictionary = z.def.exits.filter(func(e): return e.id == "out")[0]
	z.creatures.f.pos = Zone._v2(out.pos)
	var ev := Zone.request(z, "f", {"type": "travel"})
	_check.call(_has(ev, "banked", {"amount": 21, "fell": 2}), "climb out mid-collapse and it banks")
	_check.call(z.world.accounts.host.trophies.size() == 1, "and junk that fell floors is kept as a trophy")


func _drama_pays_more_than_cruelty() -> void:
	# A wipe.
	var z := _quiet("cave1", 3)
	z.world.god = {"chaos": 0, "cast": 0}
	for id in Zone.mine(z, "host"):
		z.creatures[id].state = "downed"
	God.earn(z.world, Zone.tick(z))
	var wipe := God.chaos(z.world)
	# Out with one wave left to fall: a close call.
	var c := _crumbling()
	c.world.god = {"chaos": 0, "cast": 0}
	while c.crumble.waves.size() - int(c.crumble.i) > 1:
		_until_drop(c)
	WorldState.add_carried(c.world, "host", 10)
	var out: Dictionary = c.def.exits.filter(func(e): return e.id == "out")[0]
	c.creatures.f.pos = Zone._v2(out.pos)
	var ev := Zone.request(c, "f", {"type": "travel"})
	_check.call(_has(ev, "banked", {"waves_left": 1}), "banking mid-collapse is marked a close call")
	God.earn(c.world, ev)
	_check.call(God.chaos(c.world) > wipe * 3 and God.chaos(c.world) >= 15, "a close call pays God far more than a wipe")
	# Fell a floor, and made it out.
	var v := _world()
	v.god = {"chaos": 0, "cast": 0}
	WorldState.add_carried(v, "host", 10)
	WorldState.fall_haul(v, "host")
	WorldState.fall_haul(v, "host")
	God.earn(v, WorldState.bank(v, "host"))
	_check.call(God.chaos(v) == 1 + 2 * WorldDef.CHAOS_PER_FLOOR_FALLEN, "falls survived pay per floor")


func _falls_survive_a_rescue() -> void:
	var v := _world()
	WorldState.add_account(v, "wren", [WorldDef.new_character("wren/guest", "Wren", "scout")])
	v.god = {"chaos": 0, "cast": 0}
	var z := _open(v, "cave3", 3)
	for id in z.creatures.keys():
		if z.creatures[id].kind == "monster":
			z.creatures.erase(id)
	WorldState.add_carried(v, "host", 25, {"name": "Golden Axe of Some Guy", "value": 25, "fell": 2})
	Collapse.start(z, true)
	z.creatures.f.pos = FloorGen.centre(z.def, z.crumble.waves[0][0])
	_until_drop(z)
	_check.call(v.rescues.size() == 1 and v.rescues[0].haul[0].fell == 2, "off 3F: the pack keeps the junk and its falls")
	# Wren goes down and brings it home.
	var z2 := Zone.create(v, "cave3", 9)
	Zone.enter(z2, v.accounts.wren.sheets, "wren")
	var pack: Dictionary = z2.creatures.values().filter(func(c): return c.kind == "object" and c.thing.get("action", "") == "rescue")[0]
	z2.creatures["wren/guest"].pos = pack.pos
	var ev := Zone.request(z2, "wren/guest", {"type": "interact", "target": pack.id})
	_check.call(_has(ev, "packFound", {"own": false}), "(a friend found it)")
	var t: Array = v.accounts.host.get("trophies", [])
	_check.call(t.size() == 1 and int(t[0].fell) == 2 and t[0].rescued and t[0].rescued_by == "Wren",
		"brought home, the owner's trophy keeps its falls, and who saved it")
	var c0 := God.chaos(v)
	God.earn(v, ev)
	_check.call(God.chaos(v) == c0 + WorldDef.CHAOS_RESCUE, "a rescue pays God")


func _finds_are_unique_instances() -> void:
	var z := _quiet("cave1", 3)
	var js := _junk(z)
	_check.call(js.all(func(c): return c.thing.has("rarity") and c.thing.has("traits") and c.thing.has("slot")),
		"every find has a rarity, traits and a wear slot")
	_check.call(js.all(func(c): return int(c.thing.value) == Loot.value(c.thing)), "its value follows from them")
	for k in 2:
		z.creatures.f.pos = js[k].pos
		Zone.tick(z)
	var haul: Array = z.world.accounts.host.haul
	_check.call(haul.size() == 2 and haul[0].uid != haul[1].uid and haul[0].uid.begins_with(Loot.world_id(z.world) + "-"),
		"grabbed, each becomes a numbered instance of this world")
	_check.call(haul[0].found_by == "host" and haul[0].found_on == "cave1" and not haul[0].has("pos"), "with who found it, and where")
	# Two falls earn Fell Far.
	WorldState.fall_haul(z.world, "host")
	WorldState.fall_haul(z.world, "host")
	_check.call(haul[0].traits.has("fell_far") and int(haul[0].fell) == 2, "carried down two floors: Fell Far")
	var again := Loot.stamp(z.world, haul[0], "wren", "cave2")
	_check.call(again.uid == haul[0].uid and again.found_by == "host", "found again, it keeps its history")


func _rarer_deeper() -> void:
	var rng := Rng.create(7)
	var avg := func(luck: int) -> float:
		var t := 0.0
		for i in 400:
			t += float(Loot.roll(rng, luck, 1.0).rarity)
		return t / 400.0
	_check.call(avg.call(2) > avg.call(0) + 0.3, "deeper floors roll rarer finds")


func _spills_are_whole_pieces() -> void:
	var z := _quiet("cave1", 3)
	var v: Dictionary = z.world
	var a := {"uid": "x-1", "name": "A", "value": 10}
	var b := {"uid": "x-2", "name": "B", "value": 30}
	WorldState.add_carried(v, "host", 40, [a, b])
	var f: Dictionary = z.creatures.f
	var m := Zone._monster("mob", "minion", f.pos + Vector2(1, 0))
	m.mode = "fight"
	z.creatures.mob = m
	var ev := Zone.tick(z)
	_check.call(_has(ev, "spilled", {"value": 30}) and v.accounts.host.haul == [a] and WorldState.carried(v, "host") == 10,
		"a bonk spills whole pieces, the last grabbed first")
	var sack: Dictionary = _junk(z).filter(func(c): return c.thing.get("spilled", false))[0]
	for i in WorldDef.BONK_REST + 1:
		Zone.tick(z)
	z.creatures.s.pos = sack.pos
	Zone.tick(z)
	_check.call(v.accounts.host.haul.any(func(it): return it.uid == "x-2"), "and whoever grabs the sack gets that very piece")
