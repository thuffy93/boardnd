class_name ZoneTests
extends RefCounted
## Headless checks for the zone simulation: fights, techniques, statuses,
## falling, and the things in the world.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_falling_and_getting_up()
	_the_gatekeeper_listens_to_the_story()
	_the_altar_needs_oil_and_opens_the_lamps()
	_resting_and_hiring()
	_wipe_sends_you_home_poorer()
	_same_seed_same_story()
	_monsters_wander_and_notice()
	_watchers_keep_their_distance()
	_runners_run()
	_allies_answer_a_call()
	_lose_them_and_they_go_home()
	_spawns_roll_their_tables()
	WorldTests.new().run(check)
	NetTests.new().run(check)
	EngineTests.new().run(check)
	DungeonTests.new().run(check)
	ChainTests.new().run(check)
	PitTests.new().run(check)


## A test party: a fighter, a scout and a mage. (`_level` is a leftover.)
static func party(_level := 1) -> Array:
	var out: Array = []
	for pair in [["f", "Fen", "fighter"], ["s", "Sky", "scout"], ["m", "Mo", "mage"]]:
		out.append(WorldDef.new_character(pair[0], pair[1], pair[2]))
	return out


func _world(level := 1) -> Dictionary:
	return WorldState.create(1, party(level))


## Opens a map with the host player's party in it.
func _open(v: Dictionary, map: String, seed := 1, at: Variant = null) -> Dictionary:
	var z := Zone.create(v, map, seed)
	Zone.enter(z, v.accounts.host.sheets, "host", at)
	z.scenes.clear()  # scenes are tested on their own
	return z


func _zone(map := "hills", seed := 1, v: Dictionary = {}) -> Dictionary:
	return _open(v if not v.is_empty() else _world(), map, seed)


func _place(z: Dictionary, id: String, pos: Vector2, facing := Vector2(0, -1)) -> void:
	z.creatures[id].pos = pos
	z.creatures[id].facing = facing


func _ticks(z: Dictionary, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append_array(Zone.tick(z))
	return out


func _has(events: Array, t: String, extra := {}) -> bool:
	for e in events:
		if e.t != t:
			continue
		var ok := true
		for k in extra:
			if e.get(k) != extra[k]:
				ok = false
		if ok:
			return true
	return false


## Keeps every monster out of it so a test can look at one thing.
func _calm(z: Dictionary) -> void:
	for c in z.creatures.values():
		if c.kind == "monster":
			c.state = "gone"


func _falling_and_getting_up() -> void:
	var z := _zone("hills", 1, _world(3))
	_calm(z)
	var s: Dictionary = z.creatures.s
	s.state = "downed"
	s.hp = 0
	_place(z, "s", Vector2(10, -10))
	_place(z, "f", Vector2(10.5, -10))
	var ev := Zone.request(z, "f", {"type": "interact", "target": "s"})
	_check.call(_has(ev, "acting", {"kind": "revive"}), "standing beside a fallen friend starts a hand up")
	ev = _ticks(z, Zone.REVIVE_TICKS)
	_check.call(_has(ev, "revived", {"id": "s"}) and s.state == "idle", "and they're back on their feet")


func _the_gatekeeper_listens_to_the_story() -> void:
	var z := _zone("road")
	var g: Dictionary = z.creatures.gatekeeper
	_place(z, "f", g.pos + Vector2(0, 2))
	var ev := Zone.request(z, "f", {"type": "interact", "target": "gatekeeper"})
	_check.call(_has(ev, "dialogue"), "talking to the gatekeeper opens a conversation")
	ev = Zone.request(z, "f", {"type": "talk", "choice": "flour"})
	_check.call(_has(ev, "talkResult", {"win": false}), "news you don't have doesn't work")
	WorldState.set_flag(z.world, "millDone")
	ev = Zone.request(z, "f", {"type": "talk", "choice": "flour"})
	_check.call(_has(ev, "talkResult", {"win": true}) and WorldState.flag(z.world, "hasOil"), "the mill's news wins him over")
	_check.call(_has(ev, "aside", {"id": "gatekeeper"}) and g.state == "aside", "and he steps off the bridge")
	_check.call(_has(ev, "step", {"incident": "altar"}), "lamp oil is a step toward the altar")
	# Paying spends this player's own coin.
	z = _zone("road")
	_place(z, "f", z.creatures.gatekeeper.pos + Vector2(0, 2))
	Zone.request(z, "f", {"type": "interact", "target": "gatekeeper"})
	ev = Zone.request(z, "f", {"type": "talk", "choice": "pay"})
	_check.call(_has(ev, "talkResult", {"win": true}) and WorldState.bol(z.world, "host") == WorldDef.START_BOL - 15,
		"paying the toll spends your coin")


func _the_altar_needs_oil_and_opens_the_lamps() -> void:
	var z := _zone("altar")
	var at: Vector2 = z.creatures.altarstone.pos
	_place(z, "s", at + Vector2(0, 1.5))
	var ev := Zone.request(z, "s", {"type": "interact", "target": "altarstone"})
	_check.call(_has(ev, "rejected"), "no oil, no light")
	WorldState.set_flag(z.world, "hasOil")
	ev = Zone.request(z, "s", {"type": "interact", "target": "altarstone"})
	ev.append_array(_ticks(z, 60))
	_check.call(WorldState.flag(z.world, "altarLit") and not WorldState.flag(z.world, "hasOil"), "with oil, the altar lights")
	_check.call(_has(ev, "incident", {"incident": "altar", "state": "done"}), "and the altar incident is done")
	_check.call(_has(ev, "sceneStart", {"scene": "altar_lit"}), "lighting it plays its scene")
	var t := _zone("town", 1, z.world)
	_place(t, "f", t.creatures.lamp.pos + Vector2(0, 1))
	ev = Zone.request(t, "f", {"type": "interact", "target": "lamp"})
	_check.call(_has(ev, "travel", {"to": "altar", "how": "lamp"}), "the town lamp now carries you to the altar")
	var cold := _zone("town")
	_place(cold, "f", cold.creatures.lamp.pos + Vector2(0, 1))
	ev = Zone.request(cold, "f", {"type": "interact", "target": "lamp"})
	_check.call(_has(ev, "rejected"), "but a lamp is cold until its altar burns")


func _resting_and_hiring() -> void:
	var z := Zone.create(WorldState.create(1, [WorldDef.new_character("hero", "Hero", "fighter")]), "town", 1)
	Zone.enter(z, z.world.accounts.host.sheets, "host")
	z.scenes.clear()
	var me: Dictionary = z.creatures.hero
	_place(z, "hero", z.creatures.hiring.pos + Vector2(0, 1.5))
	Zone.request(z, "hero", {"type": "interact", "target": "hiring"})
	var ev := Zone.request(z, "hero", {"type": "talk", "choice": "mage"})
	_check.call(_has(ev, "hired", {"class": "mage"}) and Zone.mine(z, "host").size() == 2, "the hiring hall adds a companion")
	_check.call(WorldState.bol(z.world, "host") == WorldDef.START_BOL - WorldDef.HIRE_COST, "for a price")
	var hire: String = Zone.mine(z, "host")[1]
	ev = Zone.request(z, hire, {"type": "dismiss"})
	_check.call(_has(ev, "dismissed") and Zone.mine(z, "host").size() == 1, "a hireling can be dismissed")
	ev = Zone.request(z, "hero", {"type": "dismiss"})
	_check.call(_has(ev, "rejected"), "but not your own character")
	_place(z, "hero", z.creatures.healer.pos + Vector2(0, 1.2))
	ev = Zone.request(z, "hero", {"type": "interact", "target": "healer"})
	_check.call(_has(ev, "rested"), "you can rest at the healer")


func _wipe_sends_you_home_poorer() -> void:
	var z := _zone("hills")
	var bol0 := WorldState.bol(z.world, "host")
	for id in z.order:
		z.creatures[id].state = "downed"
		z.creatures[id].hp = 0
	var ev := _ticks(z, 1)
	_check.call(_has(ev, "wiped"), "a fallen party is a wipe")
	_check.call(Zone.standing_party(z).size() == 3, "everyone gets back up")
	_check.call(_has(ev, "travel", {"to": "town", "how": "wake", "owner": "host"}), "at home")
	_check.call(WorldState.bol(z.world, "host") == bol0 - bol0 / 2, "and going home costs half your coin")


func _same_seed_same_story() -> void:
	var logs: Array = []
	for run in 2:
		var z := _zone("hills", 77)
		z.creatures.bones1.mode = "fight"
		_place(z, "f", z.creatures.bones1.pos + Vector2(0, 1.4))
		var log: Array = []
		for i in 300:
			if i % 25 == 0:
				log.append_array(Zone.request(z, "f", {"type": "attack"}))
			log.append_array(Zone.tick(z))
		logs.append(JSON.stringify(log))
	_check.call(logs[0] == logs[1], "same seed and requests give the same fight")


# ---------------------------------------------------------------- behaviour

## The town (no monsters of its own) with one monster of `type` at `at`,
## and the party parked far away.
func _arena(type: String, at := Vector2(-10, -10), seed := 1) -> Dictionary:
	var z := _zone("town", seed)
	for id in z.order:
		_place(z, id, Vector2(14, 14))
	z.creatures.mob = Zone._monster("mob", type, at)
	return z


func _monsters_wander_and_notice() -> void:
	var z := _arena("minion")
	var mob: Dictionary = z.creatures.mob
	var moved := false
	var far := 0.0
	for i in 600:
		Zone.tick(z)
		moved = moved or mob.pos != mob.home
		far = maxf(far, mob.pos.distance_to(mob.home))
	_check.call(mob.mode == "wander" and moved, "a wanderer drifts about on its own")
	_check.call(far <= float(WorldDef.MONSTERS.minion.roam) + 0.5, "but stays near home (%.1f)" % far)
	_place(z, "f", mob.pos + Vector2(4, 0))
	var ev := _ticks(z, 1)
	_check.call(_has(ev, "aggro", {"id": "mob", "from": "wander", "why": "noticed"}) and mob.mode == "fight",
		"and comes for whoever it sees")
	var d0: float = mob.pos.distance_to(z.creatures.f.pos)
	_ticks(z, 10)
	_check.call(mob.pos.distance_to(z.creatures.f.pos) < d0, "closing in")


func _watchers_keep_their_distance() -> void:
	var z := _arena("caller")
	var mob: Dictionary = z.creatures.mob
	_place(z, "f", mob.pos + Vector2(3.8, 0))
	_ticks(z, 90)
	var d: float = mob.pos.distance_to(z.creatures.f.pos)
	var keep := float(WorldDef.MONSTERS.caller.keep)
	_check.call(mob.mode == "watch" and d > keep - 1.5, "a watcher backs off to its distance (%.1f)" % d)
	_check.call(mob.facing.dot((z.creatures.f.pos - mob.pos).normalized()) > 0.9, "and keeps its eyes on you")
	_place(z, "f", mob.pos + Vector2(1.0, 0))
	var ev := _ticks(z, 2)
	_check.call(_has(ev, "aggro", {"id": "mob", "why": "cornered"}) and _has(ev, "bonk", {"by": "mob"}), "get right up close and it bonks you")


func _runners_run() -> void:
	var z := _arena("skulker")
	var mob: Dictionary = z.creatures.mob
	_place(z, "f", mob.pos + Vector2(5, 0))
	_ticks(z, 30)
	_check.call(mob.mode == "run" and mob.pos.distance_to(z.creatures.f.pos) > 7.0, "a runner keeps away")
	_place(z, "f", mob.pos + Vector2(1.0, 0))
	var ev := _ticks(z, 3)
	_check.call(_has(ev, "aggro", {"why": "cornered"}) and _has(ev, "bonk", {"id": "f", "by": "mob"}), "cornered, it bonks you")


func _allies_answer_a_call() -> void:
	var z := _arena("minion")
	z.creatures.pal = Zone._monster("pal", "caller", Vector2(-4, -10))
	z.creatures.far = Zone._monster("far", "minion", Vector2(10, -16))
	var ev := Zone._wake(z, z.creatures.mob, "noticed")
	_check.call(_has(ev, "callAllies", {"id": "mob"}) and z.creatures.pal.mode == "fight", "a monster that starts hunting calls its allies in")
	_check.call(z.creatures.far.mode != "fight", "only the ones within earshot")
	var lurk := _arena("skeleton")
	lurk.creatures.pal = Zone._monster("pal", "minion", Vector2(-8, -10))
	ev = Zone._wake(lurk, lurk.creatures.mob, "noticed")
	_check.call(not _has(ev, "callAllies") and lurk.creatures.pal.mode != "fight", "some monsters fight alone")


func _lose_them_and_they_go_home() -> void:
	var z := _arena("minion")
	var mob: Dictionary = z.creatures.mob
	_place(z, "f", mob.pos + Vector2(4, 0))
	_ticks(z, 1)
	mob.pos = mob.home + Vector2(6, 0)  # it chased a way
	_place(z, "f", Vector2(14, 14))
	var ev := _ticks(z, 2)
	_check.call(_has(ev, "giveUp", {"id": "mob"}) and mob.mode == "return", "lose it, and it gives up the chase")
	ev = _ticks(z, 300)
	_check.call(_has(ev, "settle", {"id": "mob", "mode": "wander"}) and mob.pos.distance_to(mob.home) <= float(WorldDef.MONSTERS.minion.roam) + 0.5,
		"and walks home to what it was doing")


func _spawns_roll_their_tables() -> void:
	var seen := {}
	for seed in range(1, 40):
		var z := Zone.create(_world(), "road", seed)
		var ids: Array = z.creatures.keys().filter(func(id): return String(id).begins_with("sp"))
		var types: Array = ids.map(func(id): return z.creatures[id].type)
		types.sort()
		seen[",".join(types)] = true
		for id in ids:
			_check.call(z.creatures[id].kind == "monster" and z.creatures[id].has("thing"), "spawned monsters are real monsters")
	_check.call(seen.size() >= 4, "a place can be different each time it opens (%d mixes)" % seen.size())
	var a := Zone.create(_world(), "road", 9)
	var b := Zone.create(_world(), "road", 9)
	_check.call(a.creatures.keys() == b.creatures.keys(), "the same seed rolls the same")
	var v := _world()
	WorldState.set_flag(v, "gravesDone")
	var h := Zone.create(v, "hills", 3)
	_check.call(h.creatures.keys().filter(func(id): return String(id).begins_with("sp")).is_empty(), "and spawns can depend on the story")
