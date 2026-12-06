class_name ValeTests
extends RefCounted
## Headless checks for the open world: places, incidents in any order, the
## days and stages, and how the world ends.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_exits_join_the_places()
	_rumours_teach_you_about_incidents()
	_three_ways_to_lamp_oil()
	_the_mill_step_by_step()
	_bones_on_the_hill_by_talk_or_by_knife()
	_left_alone_things_get_worse()
	_the_world_ends_on_the_festival()


func _vale() -> Dictionary:
	return Vale.create(1, Json.load_file("res://content/sample_party.json"))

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
	var v := _vale()
	var z := _open(v, "hollow", 1)
	for e in z.def.exits:
		_check.call(ValeDef.MAPS.has(e.to), "the Hollow's %s exit leads somewhere" % e.id)
		var back: Array = ValeDef.MAPS[e.to].exits.filter(func(x): return x.to == "hollow")
		_check.call(not back.is_empty(), "and %s leads back" % e.to)
	for m in ValeDef.MAPS:
		for e in ValeDef.MAPS[m].exits:
			var there: Dictionary = ValeDef.MAPS[e.to]
			var b: Array = there.bounds
			var at := Zone._v2(e.arrive)
			_check.call(Rect2(b[0], b[1], b[2], b[3]).has_point(at), "%s -> %s arrives inside the map" % [m, e.to])
			for x in there.exits:
				_check.call(at.distance_to(Zone._v2(x.pos)) > Zone.EXIT_RANGE + 1.5, "%s -> %s doesn't arrive in an exit" % [m, e.to])
	z.creatures.pip.pos = Zone._v2(z.def.exits[1].pos)
	var ev := Zone.request(z, "pip", {"type": "travel"})
	_check.call(_has(ev, "travel", {"to": "mire"}), "walking into an exit travels")
	z = _open(v, "barrows", 2)
	z.creatures.bones1.mode = "fight"
	z.creatures.bramm.pos = z.creatures.bones1.pos + Vector2(0, 1)
	_ticks(z, 1)
	z.creatures.pip.pos = Zone._v2(z.def.exits[0].pos)
	ev = Zone.request(z, "pip", {"type": "travel"})
	_check.call(_has(ev, "rejected"), "but not while a friend is in a fight")


func _rumours_teach_you_about_incidents() -> void:
	var v := _vale()
	_check.call(v.incidents.dark_road.known and not v.incidents.mill.known, "you start knowing only the Dark Road")
	var z := _open(v, "hollow", 1)
	var ev := _talk(z, "pip", "tamsin")
	_check.call(_has(ev, "say") and _has(ev, "learned", {"incident": "mill"}), "Tamsin's rumour tells you about the mill")
	ev = _talk(z, "pip", "tamsin")
	_check.call(_has(ev, "learned", {"incident": "bones"}), "and next time, about the barrow hills")
	v = _vale()
	z = _open(v, "barrows", 1)
	_at(z, "pip", "stone")
	ev = Zone.request(z, "pip", {"type": "interact", "target": "stone"})
	_check.call(_has(ev, "learned", {"incident": "bones"}) and Vale.flag(v, "stoneRead"), "or you find out by going there yourself")


func _three_ways_to_lamp_oil() -> void:
	# Gravel: covered in ZoneTests. Nettle sells it.
	var v := _vale()
	var z := _open(v, "mire", 1)
	var ev := _talk(z, "pip", "nettle", "oil")
	_check.call(_has(ev, "talkResult", {"win": true}) and Vale.flag(v, "hasOil") and v.bol == 4, "Nettle sells lamp oil for 8 Bol")
	# Hob gives it once his wheel turns.
	v = _vale()
	z = _open(v, "mill", 1)
	Vale.set_flag(v, "jamCleared")
	ev = _talk(z, "pip", "hob")
	_check.call(Vale.flag(v, "hasOil") and Vale.flag(v, "millDone"), "Hob pays you in oil for fixing the mill")
	_check.call(_has(ev, "incident", {"incident": "mill", "state": "done"}), "which finishes the Silent Mill")


func _the_mill_step_by_step() -> void:
	var v := _vale()
	var z := _open(v, "mill", 1)
	var ev := _talk(z, "pip", "hob")
	_check.call(_has(ev, "learned", {"incident": "mill"}) and not Vale.flag(v, "hasOil"), "Hob explains, but has nothing to give yet")
	z.creatures.pip.pos = z.creatures.logjam.pos + Vector2(4, 0)
	ev = _ticks(z, 2)
	_check.call(Vale.flag(v, "weirSeen") and _has(ev, "step", {"incident": "mill"}), "finding the logjam is a step")
	_at(z, "pip", "logjam")
	ev = Zone.request(z, "pip", {"type": "interact", "target": "logjam"})
	_check.call(_has(ev, "rejected"), "Pip can't shift the logs")
	_at(z, "bramm", "logjam")
	ev = Zone.request(z, "bramm", {"type": "interact", "target": "logjam"})
	ev.append_array(_ticks(z, 60))
	_check.call(_has(ev, "cleared") and Vale.flag(v, "jamCleared"), "Bramm heaves them loose")


func _bones_on_the_hill_by_talk_or_by_knife() -> void:
	# By talk: Sorrel's lore unsettles Rook.
	var v := _vale()
	var z := _open(v, "mire", 1)
	var ev := _talk(z, "sorrel", "rook", "lore")
	_check.call(Vale.flag(v, "hasLantern") and _has(ev, "learned", {"incident": "bones"}), "Rook gives up the grave-lantern")
	z = _open(v, "barrows", 2)
	_check.call(z.creatures.has("bones1"), "the bones are still up")
	_at(z, "sorrel", "mouth", Vector2(1.0, 0.5))
	ev = Zone.request(z, "sorrel", {"type": "interact", "target": "mouth"})
	ev.append_array(_ticks(z, Zone.USE_TICKS))
	_check.call(Vale.flag(v, "bonesDone") and _has(ev, "vanish", {"id": "bones1"}), "returning it lays the dead to rest")
	_check.call(v.incidents.bones.state == "done", "Bones on the Hill is done")
	_check.call(not _open(v, "barrows", 3).creatures.has("bones1"), "for good")
	# By knife: Rook fights, and drops it when beaten.
	v = _vale()
	z = _open(v, "mire", 1)
	ev = _talk(z, "bramm", "rook", "fight")
	_check.call(_has(ev, "hostile", {"id": "rook"}) and z.creatures.rook.kind == "monster", "picking a fight turns Rook into a foe")
	ev = _ticks(z, 2)
	_check.call(_has(ev, "bound", {"id": "bramm", "foe": "rook"}), "and you're in it")
	ev = Zone._damage(z, z.creatures.rook, 150, "bramm")
	_check.call(_has(ev, "flee", {"how": "yield"}) and Vale.flag(v, "hasLantern"), "beaten, he yields the lantern")


func _left_alone_things_get_worse() -> void:
	var v := _vale()
	_check.call(not _open(v, "barrows", 1).creatures.has("bones2"), "one skeleton on the hill at first")
	Vale.new_day(v)
	var ev := Vale.new_day(v)
	_check.call(_has(ev, "stage", {"stage": 1}) and _open(v, "barrows", 1).creatures.has("bones2"), "by day 3 a second has risen")
	Vale.new_day(v)
	ev = Vale.new_day(v)
	_check.call(_has(ev, "incident", {"incident": "mill", "state": "failed"}) and Vale.flag(v, "millFailed"), "on day 5 an unfixed mill is lost")
	_check.call(not _open(v, "mill", 1).creatures.has("hob"), "and Hob has gone")
	_check.call(_open(v, "road", 1).creatures.has("roadbones"), "and the dead walk the Old Root Road")
	var lines: Array = Vale.board(v).map(func(b): return b.line)
	_check.call(lines.has(ValeDef.INCIDENTS.mill.board.failed), "the notice board says so")


func _the_world_ends_on_the_festival() -> void:
	var v := _vale()
	for f in ["hasOil", "waystoneLit", "jamCleared", "millDone", "stoneRead", "hasLantern", "bonesDone"]:
		Vale.set_flag(v, f)
	var ev: Array = []
	for d in ValeDef.LAST_DAY:
		ev = Vale.new_day(v)
	_check.call(_has(ev, "ending", {"title": "The Bright Vale"}) and v.ended, "solve everything: the Bright Vale")
	v = _vale()
	for d in ValeDef.LAST_DAY:
		ev = Vale.new_day(v)
	_check.call(_has(ev, "ending", {"title": "The Long Dark"}), "solve nothing: the Long Dark")
