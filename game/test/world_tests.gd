class_name WorldTests
extends RefCounted
## Headless checks for the open world: places, incidents in any order, the
## stages that resolving them brings, and how the world ends.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_exits_join_the_places()
	_rumours_teach_you_about_incidents()
	_three_ways_to_lamp_oil()
	_the_mill_step_by_step()
	_graves_by_talk_or_by_knife()
	_resolving_moves_the_world_on()
	_the_world_ends_when_everything_resolves()


func _world() -> Dictionary:
	return WorldState.create(1, ZoneTests.party())


## Opens a map with the host player's party in it.
func _open(v: Dictionary, map: String, seed := 1, at: Variant = null) -> Dictionary:
	var z := Zone.create(v, map, seed)
	Zone.enter(z, v.accounts.host.sheets, "host", at)
	z.scenes.clear()  # scenes are tested on their own
	return z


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


func _at(z: Dictionary, id: String, thing: String, off := Vector2(0, 1.2)) -> void:
	z.creatures[id].pos = z.creatures[thing].pos + off


## Talks to someone, taking a conversation choice if one opens.
func _talk(z: Dictionary, who: String, npc: String, choice := "") -> Array:
	_at(z, who, npc)
	var ev := Zone.request(z, who, {"type": "interact", "target": npc})
	if choice != "":
		ev.append_array(Zone.request(z, who, {"type": "talk", "choice": choice}))
	return ev


func _exits_join_the_places() -> void:
	var v := _world()
	var home := WorldState.home_map()
	_check.call(home == "town", "the world has a hub")
	var z := _open(v, home, 1)
	for e in z.def.exits:
		_check.call(WorldDef.MAPS.has(e.to), "the hub's %s exit leads somewhere" % e.id)
		var back: Array = WorldDef.MAPS[e.to].exits.filter(func(x): return x.to == home)
		_check.call(not back.is_empty(), "and %s leads back" % e.to)
	for m in WorldDef.MAPS:
		for e in WorldDef.MAPS[m].exits:
			var there: Dictionary = WorldDef.MAPS[e.to]
			if not e.has("arrive"):
				# Into a generated floor: you arrive at its start, wherever that is.
				_check.call(there.has("gen"), "%s -> %s: only generated floors pick the arrival" % [m, e.to])
				continue
			var b: Array = there.bounds
			var at := Zone._v2(e.arrive)
			_check.call(Rect2(b[0], b[1], b[2], b[3]).has_point(at), "%s -> %s arrives inside the map" % [m, e.to])
			for x in there.exits:
				_check.call(at.distance_to(Zone._v2(x.pos)) > Zone.EXIT_RANGE + 1.5, "%s -> %s doesn't arrive in an exit" % [m, e.to])
		for t in WorldDef.MAPS[m].things:
			if t.kind == "npc":
				_check.call(WorldDef.TALKS.has(t.talk), "%s has something to say" % t.id)
			if t.kind == "monster":
				_check.call(WorldDef.MONSTERS.has(t.type), "%s is a known monster" % t.id)
		for sp in WorldDef.MAPS[m].get("spawns", []):
			for row in sp.table:
				_check.call(row[0] == "" or WorldDef.GROUPS.has(row[0]), "%s spawns known groups" % m)
	z.creatures.s.pos = Zone._v2(z.def.exits[1].pos)
	var ev := Zone.request(z, "s", {"type": "travel"})
	_check.call(_has(ev, "travel", {"to": "marsh"}), "walking into an exit travels")
	z = _open(v, "hills", 2)
	z.creatures.bones1.mode = "fight"
	z.creatures.f.pos = z.creatures.bones1.pos + Vector2(0, 1)
	_ticks(z, 1)
	z.creatures.s.pos = Zone._v2(z.def.exits[0].pos)
	ev = Zone.request(z, "s", {"type": "travel"})
	_check.call(_has(ev, "rejected"), "but not while a friend is in a fight")


func _rumours_teach_you_about_incidents() -> void:
	var v := _world()
	_check.call(v.incidents.altar.known and not v.incidents.mill.known, "you start knowing only the main incident")
	var z := _open(v, "town", 1)
	var ev := _talk(z, "s", "villager")
	_check.call(_has(ev, "say") and _has(ev, "learned", {"incident": "mill"}), "a rumour tells you about the mill")
	ev = _talk(z, "s", "villager")
	_check.call(_has(ev, "learned", {"incident": "graves"}), "and next time, about the graves")
	v = _world()
	z = _open(v, "hills", 1)
	_at(z, "s", "stone")
	ev = Zone.request(z, "s", {"type": "interact", "target": "stone"})
	_check.call(_has(ev, "learned", {"incident": "graves"}) and WorldState.flag(v, "stoneRead"), "or you find out by going there yourself")


func _three_ways_to_lamp_oil() -> void:
	# The gatekeeper: covered in ZoneTests. The merchant sells it.
	var v := _world()
	var z := _open(v, "marsh", 1)
	var ev := _talk(z, "s", "merchant", "oil")
	_check.call(_has(ev, "talkResult", {"win": true}) and WorldState.flag(v, "hasOil") and WorldState.bol(v, "host") == WorldDef.START_BOL - 12,
		"the merchant sells lamp oil")
	# The miller gives it once the wheel turns.
	v = _world()
	z = _open(v, "farm", 1)
	WorldState.set_flag(v, "jamCleared")
	ev = _talk(z, "s", "miller")
	_check.call(WorldState.flag(v, "hasOil") and WorldState.flag(v, "millDone"), "the miller pays you in oil")
	_check.call(_has(ev, "incident", {"incident": "mill", "state": "done"}), "which finishes the mill")


func _the_mill_step_by_step() -> void:
	var v := _world()
	var z := _open(v, "farm", 1)
	var ev := _talk(z, "s", "miller")
	_check.call(_has(ev, "learned", {"incident": "mill"}) and not WorldState.flag(v, "hasOil"), "the miller explains, but has nothing to give yet")
	z.creatures.s.pos = z.creatures.logjam.pos + Vector2(4, 0)
	ev = _ticks(z, 2)
	_check.call(WorldState.flag(v, "weirSeen") and _has(ev, "step", {"incident": "mill"}), "finding the logjam is a step")
	ev = Zone._damage(z, z.creatures.logjam, 999, "f")
	_check.call(_has(ev, "cleared") and WorldState.flag(v, "jamCleared"), "breaking it up clears the stream")


func _graves_by_talk_or_by_knife() -> void:
	# By talk: knowing what the stone says unsettles the thief.
	var v := _world()
	var z := _open(v, "marsh", 1)
	var ev := _talk(z, "m", "thief", "curse")
	_check.call(_has(ev, "talkResult", {"win": false}), "the thief laughs at a story you can't back up")
	WorldState.set_flag(v, "stoneRead")
	ev = Zone.request(z, "m", {"type": "talk", "choice": "curse"})
	_check.call(WorldState.flag(v, "hasLantern"), "once you've read the stone, the thief gives up the lantern")
	z = _open(v, "hills", 2)
	_check.call(z.creatures.has("bones1"), "the dead are still up")
	_at(z, "m", "tomb", Vector2(1.0, 0.5))
	ev = Zone.request(z, "m", {"type": "interact", "target": "tomb"})
	ev.append_array(_ticks(z, Zone.USE_TICKS))
	_check.call(WorldState.flag(v, "gravesDone") and _has(ev, "vanish", {"id": "bones1"}), "returning it lays the dead to rest")
	_check.call(v.incidents.graves.state == "done", "Restless Graves is done")
	_check.call(not _open(v, "hills", 3).creatures.has("bones1"), "for good")
	# By knife: the thief fights, and drops it when beaten.
	v = _world()
	z = _open(v, "marsh", 1)
	ev = _talk(z, "f", "thief", "fight")
	_check.call(_has(ev, "hostile", {"id": "thief"}) and z.creatures.thief.kind == "monster", "picking a fight turns the thief into a foe")
	ev = _ticks(z, 2)
	_check.call(_has(ev, "bound", {"id": "f", "foe": "thief"}), "and you're in it")
	ev = Zone._damage(z, z.creatures.thief, 150, "f")
	_check.call(_has(ev, "flee", {"how": "yield"}) and WorldState.flag(v, "hasLantern"), "beaten, the thief yields the lantern")


func _resolving_moves_the_world_on() -> void:
	var v := _world()
	_check.call(int(v.stage) == 0 and not _open(v, "hills", 1).creatures.has("bones2"), "one skeleton on the hill at first")
	var ev := WorldState.apply(v, [{"set": "hasOil"}, {"set": "altarLit"}])
	_check.call(_has(ev, "stage", {"stage": 1}), "resolving an incident moves the world to its next stage")
	_check.call(_open(v, "hills", 1).creatures.has("bones2") and _open(v, "road", 1).creatures.has("roadbones"),
		"and trouble left alone grows: more dead walk")
	ev = WorldState.apply(v, [{"set": "stoneRead"}, {"set": "hasLantern"}, {"set": "gravesDone"}])
	_check.call(_has(ev, "stage", {"stage": 2}) and _has(ev, "incident", {"incident": "mill", "state": "failed"}),
		"at stage 2 an unfixed mill is lost")
	_check.call(WorldState.flag(v, "millFailed") and not _open(v, "farm", 1).creatures.has("miller"), "and the miller has gone")
	var lines: Array = WorldState.board(v).map(func(b): return b.line)
	_check.call(lines.has(WorldDef.INCIDENTS.mill.board.failed), "the notice board says so")


func _the_world_ends_when_everything_resolves() -> void:
	var v := _world()
	var ev := WorldState.apply(v, [{"set": "jamCleared"}, {"set": "millDone"}, {"set": "altarLit"}, {"set": "gravesDone"}])
	_check.call(_has(ev, "ending", {"title": "Ending: All Set Right"}) and v.ended, "settle everything: the best ending")
	v = _world()
	ev = WorldState.apply(v, [{"set": "altarLit"}, {"set": "gravesDone"}])
	_check.call(_has(ev, "ending", {"title": "Ending: Mostly Well"}), "a failure along the way: another ending")
	_check.call(v.incidents.mill.state == "failed", "with the incident you left behind failed")
