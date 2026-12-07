class_name Zone
extends RefCounted
## The host simulation for one map (Homeland's zone).
##
## Runs at 30 ticks a second, as Homeland does. Clients report their own
## characters' positions and send action *requests*; the host runs each
## action as a timed state and reports what happened as events. Clients only
## perform. Everything particular to a place comes from WorldDef.MAPS; the
## story state that outlives a map lives in the world state (z.world).
##
## Fights follow Homeland's model: come within BIND_RANGE of a hostile monster
## and you are bound into the fight where you stand. Each action you take is
## a turn, and only then may the monster respond. It always answers its
## current target (and anyone it meets for the first time); others only
## sometimes, by Speed. Nobody waits for anyone. Our one addition: the
## monster's wind-up is a timing cue. Press guard in the window to parry.
##
## Characters have Homeland's five stats: Life, POW (spent on techniques),
## Power (weapon damage), Speed (who answers whom, hitting, fleeing) and
## Wisdom (spell damage and healing). Statuses are mechanical.

const TICK_RATE := 30
const BIND_RANGE := 3.0
const BONK_RANGE := 1.3
const GRAB_RANGE := 1.4
const SAFE_TICKS := 60  # just helped up: nothing bonks you for 2 s
const INTERACT_RANGE := 2.4
const EXIT_RANGE := 2.6
const ATTACK_DUR := 18
const ATTACK_HIT := 7
const STEADY_DUR := 10
const FLEE_DUR := 12
const FLEE_COOLDOWN := 90
const FLINCH := 8
const REVIVE_TICKS := 50
const USE_TICKS := 30
const LIGHT_TICKS := 60
const PARRY_WINDOW := 7  # ticks before the hit frame
const IDLE_PRESSURE := 75  # a monster won't wait forever
const SEEN_RANGE := 7.0
const SUPPORT_RANGE := 6.0
const ITEM_TICKS := 18
const GIVE_RANGE := 3.0
## Dungeon floors (docs/HYBRID_STUDY.md) keep Homeland's rules: the same
## walking and fighting as everywhere. What changes is the place. POW doesn't
## come back underground (what you bring down is what you have), and if you
## linger on a floor its clock brings more monsters.
## Homeland's response curve: Speed difference -> chance the monster sits out.
const REPLY_XS := [-4.0, -0.7, 0.7, 3.5]
const REPLY_YS := [0.4, 0.69, 0.71, 0.95]


# ---------------------------------------------------------------- setup

## Opens one map, empty of players. The host's zone manager keeps it alive
## while anyone is in it; players come and go with enter() and leave(),
## each owning their own characters. Beaten monsters stay down only as long
## as the zone stays open.
static func create(v: Dictionary, map_id: String, seed: int) -> Dictionary:
	var def: Dictionary = WorldDef.MAPS[map_id]
	if def.has("gen"):
		# A dungeon floor is built fresh each time its zone opens.
		def = FloorGen.generate(map_id, def, seed)
		_place_packs(v, map_id, def)
	var z := {
		"tick": 0,
		"rng": Rng.create(seed),
		"world": v,
		"map": map_id,
		"def": def,
		"creatures": {},
		"order": [],
		"talking": {},  # owner -> {npc, speaker}
		"scenes": {},  # owner -> the scene running for them (see Scene)
		"clock": 0,  # dungeon floors: ticks spent here with someone in it
		"spawned": 0,
		"recap": [],  # the last blows that landed on the party, for a faint's recap
	}
	for t in def.things:
		if not WorldState.holds(v, t.get("if", {})):
			continue
		var c := _thing_creature(v, t)
		z.creatures[c.id] = c
	_spawn(z)
	return z


## Rolls each spawn point's table: one group (or nothing) per point.
static func _spawn(z: Dictionary) -> void:
	var points: Array = z.def.get("spawns", [])
	for i in points.size():
		var sp: Dictionary = points[i]
		if not WorldState.holds(z.world, sp.get("if", {})):
			continue
		var group: String = Rng.pick_weighted(z.rng, sp.table)
		if group == "":
			continue
		var at := _v2(sp.at)
		var members: Array = WorldDef.GROUPS[group]
		for k in members.size():
			var mem: Array = members[k]
			var id := "sp%d_%d" % [i, k]
			var pos := at + Vector2(mem[1], mem[2])
			# A thing of its own, so story changes can lay it to rest too.
			var t := {"id": id, "kind": "monster", "type": mem[0], "pos": [pos.x, pos.y], "if": sp.get("if", {})}
			var c := _monster(id, mem[0], pos)
			c.thing = t
			z.creatures[id] = c


## A player's characters arrive, standing at `at` (the map's default if null).
static func enter(z: Dictionary, sheets: Array, owner: String, at: Variant = null) -> Array:
	var p: Vector2 = _v2(at if at != null else z.def.arrive)
	var ids: Array = []
	var i := 0
	for s in sheets:
		var q := _quester_from_sheet(s)
		q.owner = owner
		q.pos = p + Vector2(0, 1.2 * i)
		z.creatures[q.id] = q
		z.order.append(q.id)
		ids.append(q.id)
		i += 1
	var events: Array = [{"t": "arrive", "owner": owner, "ids": ids}]
	if z.def.has("seen"):
		events.append_array(WorldState.set_flag(z.world, z.def.seen))
	for trig in z.def.get("scenes", []):
		if trig.on != "enter" or ids.is_empty() or not WorldState.holds(z.world, trig.get("if", {})):
			continue
		if trig.has("once"):
			if WorldState.flag(z.world, trig.once):
				continue
			events.append_array(WorldState.set_flag(z.world, trig.once))
		events.append_array(Scene.start(z, owner, trig.scene, ids[0]))
		break
	return events


## A player's characters leave the map. Returns their sheets as they stand.
static func leave(z: Dictionary, owner: String) -> Array:
	var out := sheets(z, owner)
	for id in mine(z, owner):
		for m in z.creatures.values():
			if m.kind == "monster":
				m.met.erase(id)
		z.creatures.erase(id)
		z.order.erase(id)
	z.talking.erase(owner)
	z.scenes.erase(owner)
	return out


## The characters this player owns in this zone.
static func mine(z: Dictionary, owner: String) -> Array:
	return z.order.filter(func(id): return z.creatures[id].get("owner", "") == owner)


static func owners(z: Dictionary) -> Array:
	var out: Array = []
	for id in z.order:
		var o: String = z.creatures[id].get("owner", "")
		if not out.has(o):
			out.append(o)
	return out


static func _v2(a: Variant) -> Vector2:
	return a if a is Vector2 else Vector2(a[0], a[1])


static func _thing_creature(v: Dictionary, t: Dictionary) -> Dictionary:
	var pos := _v2(t.pos)
	var c := {"id": t.id, "kind": "object", "name": t.get("name", ""), "pos": pos, "state": "idle", "status": {}, "thing": t}
	match t.kind:
		"monster":
			c = _monster(t.id, t.type, pos)
			c.thing = t
		"npc":
			c.kind = "npc"
			if t.has("aside_if") and WorldState.flag(v, t.aside_if):
				c.state = "aside"
				c.pos = _v2(t.aside_pos)
		"obstacle":
			c.hp = int(t.hp)
			c.hpMax = int(t.hp)
			c.def = 0
	return c


static func _monster(id: String, type: String, pos: Vector2) -> Dictionary:
	var st: Dictionary = WorldDef.MONSTERS[type]
	return {
		"id": id, "kind": "monster", "type": type, "name": st.name, "pos": pos, "facing": Vector2(0, 1),
		"speed": st.speed,
		"state": "idle", "t": 0, "act": {}, "mode": st.get("move", "lurk"), "rest": st.get("move", "lurk"),
		"home": pos, "status": {},
		"target": "", "met": [], "idle": 0,
	}


static func _quester_from_sheet(s: Dictionary) -> Dictionary:
	var c := {
		"id": s.id, "kind": "quester", "name": s.name, "sheet": s.duplicate(true),
		"pos": Vector2.ZERO, "facing": Vector2(0, -1),
		"speed": float(WorldDef.CLASSES[s.get("class", "fighter")].move),
		"state": "idle", "t": 0, "act": {}, "status": {}, "unbind": 0, "owner": "",
		"rank": 0, "offer": "", "offer_until": 0,
		"hpMax": WorldDef.LIFE, "hp": WorldDef.LIFE,  # up, or bonked flat: no health to manage
	}
	Items.bag(c.sheet)
	return c


# ---------------------------------------------------------------- queries

static func stats(m: Dictionary) -> Dictionary:
	return WorldDef.MONSTERS[m.type]


static func has(c: Dictionary, status: String) -> bool:
	return c.get("status", {}).has(status)


static func max_hp(c: Dictionary) -> int:
	return int(c.hpMax)


static func move_speed(c: Dictionary) -> float:
	return float(c.speed)


static func can_act(c: Dictionary) -> bool:
	return c.state == "idle"


static func alive(c: Dictionary) -> bool:
	return c.state not in ["gone", "flee"]


## Monsters that are awake and fighting.
static func hostiles(z: Dictionary) -> Array:
	return z.creatures.values().filter(func(c): return c.kind == "monster" and alive(c) and c.mode == "fight")


static func dungeon(z: Dictionary) -> bool:
	return z.def.get("dungeon", false)


static func standing_party(z: Dictionary) -> Array:
	return z.order.map(func(id): return z.creatures[id]).filter(func(c): return c.state != "downed")


static func _nearest(from: Vector2, list: Array) -> Variant:
	var best = null
	var best_d := INF
	for c in list:
		var d: float = from.distance_to(c.pos)
		if d < best_d:
			best = c
			best_d = d
	return best


## Does any of this player's characters here carry `item`?
static func _carrier(z: Dictionary, owner: String) -> Callable:
	return func(item: String) -> bool:
		return mine(z, owner).any(func(id): return Items.bag(z.creatures[id].sheet).has(item))


static func _meets(z: Dictionary, c: Dictionary, needs: Dictionary) -> bool:
	return WorldState.meets(z.world, needs, c.owner, _carrier(z, c.owner))


## What E would do for this character right now: {id, prompt, ok}. Empty if
## nothing is in reach. Clients use it for the prompt; the host to validate.
static func interactable(z: Dictionary, c: Dictionary) -> Dictionary:
	var here: Vector2 = c.pos
	for id in z.order:
		var d: Dictionary = z.creatures[id]
		if id != c.id and d.state == "downed" and here.distance_to(d.pos) < INTERACT_RANGE:
			return {"id": id, "prompt": "Help %s up" % d.name, "ok": true}
	var best := {}
	var best_d := INF
	for t in z.creatures.values():
		if not t.has("thing") or t.kind == "monster" or t.state == "gone" or t.thing.kind == "junk":
			continue
		var reach: float = t.thing.get("reach", INTERACT_RANGE) + (0.5 if t.thing.kind == "obstacle" else 0.0)
		var d: float = here.distance_to(t.pos)
		if d > reach or d >= best_d:
			continue
		var it := {"id": t.id, "ok": true}
		match t.thing.kind:
			"npc":
				it.prompt = "Talk to %s" % t.name
			"obstacle":
				# Obstacles are cleared by hitting them, not by E.
				it.prompt = t.thing.prompt
				it.ok = false
			"use":
				it.prompt = t.thing.prompt
				if not _meets(z, c, t.thing.get("needs", {})):
					it.ok = false
					it.prompt = t.thing.get("refuse", "Not yet.")
		best = it
		best_d = d
	return best


## The exit this character is standing in, if any.
static func exit_at(z: Dictionary, pos: Vector2) -> Dictionary:
	for e in z.def.exits:
		if pos.distance_to(_v2(e.pos)) <= EXIT_RANGE:
			return e
	return {}


# ---------------------------------------------------------------- requests

## A client's request for one of its characters. Returns events; a refused
## request returns a single {"t": "rejected", ...} event with the reason.
static func request(z: Dictionary, id: String, req: Dictionary) -> Array:
	var c = z.creatures.get(id)
	if c == null or c.kind != "quester":
		return [_no("no such character")]
	if Scene.running(z, c.owner):
		match req.type:
			"page":
				return Scene.page(z, c.owner)
			"skip":
				return Scene.skip(z, c.owner)
		return []
	match req.type:
		"move":
			# Homeland trusts the console with its own position.
			var towed: bool = c.state == "downed" and _ahead(z, c) != null
			if c.state in ["downed", "act"] and not towed:
				return []
			var p := Vector2(req.x, req.z)
			var ahead = _ahead(z, c)
			if ahead != null and p.distance_to(ahead.pos) > WorldDef.LINK_FOLLOW and p.distance_to(ahead.pos) > c.pos.distance_to(ahead.pos):
				return []  # holding hands: you can't pull away from the one ahead
			c.pos = p
			if req.has("fx"):
				var f := Vector2(req.fx, req.fz)
				if f.length() > 0.01:
					c.facing = f.normalized()
			return []
		"link":
			return _link(z, c, String(req.get("target", "")))
		"unlink":
			return _unlink(z, c)
		"interact":
			return _interact(z, c, req.target)
		"talk":
			return _talk(z, c, req.choice)
		"travel":
			return _travel(z, c)
		"dismiss":
			return _dismiss(z, c)
		"page", "skip":
			return []
	return [_no("unknown request %s" % req.type)]


# ---------------------------------------------------------------- getting up

static func _revive(t: Dictionary, frac: float, by: String) -> Array:
	if t.state != "downed":
		return []
	t.state = "idle"
	t.hp = maxi(1, int(max_hp(t) * frac))
	t.status.clear()
	t.safe_until = -1  # set by the zone tick: a moment's grace to get away
	return [{"t": "revived", "id": t.id, "by": by, "hp": t.hp}]


## An item finds its way to `c`, or to whoever of theirs has room.
static func _receive_item(z: Dictionary, c: Dictionary, item: String) -> Array:
	var takers: Array = [c]
	takers.append_array(mine(z, c.owner).map(func(id): return z.creatures[id]).filter(func(q): return q.id != c.id))
	for q in takers:
		if Items.add(q.sheet, item):
			return [{"t": "gotItem", "id": q.id, "item": item, "name": Items.def(item).name}]
	return [{"t": "bagFull", "id": c.id, "item": item, "name": Items.def(item).name}]


static func _no(why: String) -> Dictionary:
	return {"t": "rejected", "why": why}


static func _start_act(c: Dictionary, act: Dictionary) -> void:
	c.state = "act"
	c.t = 0
	c.act = act


# ---------------------------------------------------------------- things

static func _interact(z: Dictionary, c: Dictionary, target_id: String) -> Array:
	var target = z.creatures.get(target_id)
	if target == null or not can_act(c):
		return []
	var it := interactable(z, c)
	if it.get("id", "") != target_id:
		return [_no("Too far away.")]
	if target.kind == "quester":
		# Helping someone up takes a moment.
		_start_act(c, {"kind": "revive", "target": target_id, "dur": REVIVE_TICKS})
		return [{"t": "acting", "id": c.id, "kind": "revive", "target": target_id, "dur": REVIVE_TICKS}]
	if not it.ok:
		return [_no(it.prompt)]
	var t: Dictionary = target.thing
	match t.kind:
		"npc":
			return _start_talk(z, c, target)
		"use":
			match t.action:
				"rest":
					return _rest(z, c.owner, target_id)
				"board":
					return [{"t": "board"}]
				"rescue":
					return _pick_up_pack(z, c, target)
				"warp":
					var out: Array = []
					for o in _chain_owners(z, c):
						out.append_array(_leave(z, o, t.to, _v2(t.arrive), "lamp"))
					return out
				"loot":
					var events: Array = [{"t": "looted", "id": c.id, "thing": target_id}]
					for item in t.items:
						events.append_array(_receive_item(z, c, item))
					if t.has("once"):
						events.append_array(_ops(z, c, [{"set": t.once}]))
					else:
						# A floor's cache is used up for as long as the floor lasts.
						target.state = "gone"
						events.append({"t": "vanish", "id": target_id, "kind": "use"})
					return events
				"read":
					var events: Array = [{"t": "say", "id": target_id, "name": t.name, "text": t.text}]
					events.append_array(_ops(z, c, t.get("ops", [])))
					return events
				"use":
					var dur := int(t.get("ticks", USE_TICKS))
					_start_act(c, {"kind": "use", "target": target_id, "dur": dur})
					return [{"t": "acting", "id": c.id, "kind": "use", "target": target_id, "dur": dur}]
	return []


static func _start_talk(z: Dictionary, c: Dictionary, npc: Dictionary) -> Array:
	var v: Dictionary = z.world
	for entry in WorldDef.TALKS[npc.thing.talk]:
		if not WorldState.holds(v, entry.get("if", {})):
			continue
		if entry.has("once") and WorldState.flag(v, entry.once):
			continue
		if entry.has("line"):
			var events: Array = [{"t": "say", "id": npc.id, "name": npc.name, "text": entry.line}]
			var ops: Array = entry.get("ops", []).duplicate()
			if entry.has("once"):
				ops.append({"set": entry.once})
			events.append_array(_ops(z, c, ops))
			return events
		z.talking[c.owner] = {"npc": npc.id, "speaker": c.id}
		var choices: Array = []
		for ch in entry.choices:
			choices.append({"id": ch.id, "text": ch.text})
		return [{"t": "dialogue", "npc": npc.id, "name": npc.name, "speaker": c.id, "text": entry.greeting, "choices": choices}]
	return []


static func _talk(z: Dictionary, c: Dictionary, choice_id: String) -> Array:
	var talk: Dictionary = z.talking.get(c.owner, {})
	if talk.is_empty():
		return []
	var npc = z.creatures.get(talk.npc)
	if npc == null or npc.kind != "npc" or c.pos.distance_to(npc.pos) > npc.thing.get("reach", INTERACT_RANGE) + 1.0:
		z.talking.erase(c.owner)
		return [_no("Too far away.")]
	var choice = null
	for entry in WorldDef.TALKS[npc.thing.talk]:
		for ch in entry.get("choices", []):
			if ch.id == choice_id:
				choice = ch
	if choice == null:
		return [_no("unknown choice")]
	var win := _meets(z, c, choice.get("needs", {}))
	var events: Array = [{"t": "talkResult", "npc": npc.id, "speaker": c.id, "win": win, "text": choice.win if win else choice.lose}]
	if win:
		z.talking.erase(c.owner)
	events.append_array(_ops(z, c, choice.get("win_ops" if win else "lose_ops", [])))
	return events


## Applies effects: the ones that touch this zone here, the rest via the
## world state.
static func _ops(z: Dictionary, c: Dictionary, ops: Array) -> Array:
	var events: Array = []
	var story: Array = []
	var scene_ops: Array = []
	for op in ops:
		if op.has("heal"):
			for q in mine(z, c.owner).map(func(id): return z.creatures[id]):
				events.append_array(_revive(q, 1.0, c.id))
		elif op.has("fight"):
			events.append_array(_turn_hostile(z, op.fight, c))
		elif op.has("give"):
			events.append_array(_receive_item(z, c, op.give))
		elif op.has("take"):
			for q in mine(z, c.owner).map(func(id): return z.creatures[id]):
				if Items.take(q.sheet, op.take):
					events.append({"t": "lostItem", "id": q.id, "item": op.take, "name": Items.def(op.take).name})
					break
		elif op.has("hire"):
			events.append_array(_hire(z, c, op.hire))
		elif op.has("sell"):
			var total := 0
			for q in mine(z, c.owner).map(func(id): return z.creatures[id]):
				total += Items.valuables_worth(q.sheet)
				Items.bag(q.sheet).assign(Items.bag(q.sheet).filter(func(i): return Items.def(i).get("kind", "") != "valuable"))
			if total > 0:
				story.append({"bol": total})
			else:
				events.append(_no("You've nothing worth selling."))
		elif op.has("reclaim"):
			events.append_array(_reclaim(z, c))
		elif op.has("scene"):
			scene_ops.append(op.scene)
		else:
			story.append(op)
	var told := WorldState.apply(z.world, story, c.get("owner", ""))
	events.append_array(told)
	events.append_array(_refresh(z))
	for sc in scene_ops:
		events.append_array(Scene.start(z, c.owner, sc, c.id))
	return events


## A hireling joins this player's party (a stand-in for Homeland's
## house-sitters: other players' characters left behind in the world).
static func _hire(z: Dictionary, c: Dictionary, cls: String) -> Array:
	var party := mine(z, c.owner)
	if party.size() >= WorldDef.PARTY_MAX:
		return [_no("Your party is full.")]
	var prefix: String = "" if c.owner == "host" else c.owner + "/"
	var n := 1
	while z.creatures.has("%shire%d" % [prefix, n]):
		n += 1
	var id := "%shire%d" % [prefix, n]
	var s := WorldDef.new_character(id, "%s %d" % [WorldDef.CLASSES[cls].name, n], cls)
	var q := _quester_from_sheet(s)
	q.owner = c.owner
	q.pos = c.pos + Vector2(1.2, 0.8)
	z.creatures[id] = q
	z.order.append(id)
	return [{"t": "hired", "owner": c.owner, "id": id, "name": q.name, "class": cls}]


## A hireling leaves the party for good.
static func _dismiss(z: Dictionary, c: Dictionary) -> Array:
	if not String(c.id).get_file().begins_with("hire"):
		return [_no("%s can't leave now." % c.name)]
	WorldState.unlink(z.world, c.id)
	z.creatures.erase(c.id)
	z.order.erase(c.id)
	return [{"t": "dismissed", "owner": c.owner, "id": c.id, "name": c.name}]


## A person picks a fight: they become a monster, already in the fight.
static func _turn_hostile(z: Dictionary, id: String, provoker: Dictionary) -> Array:
	var npc: Dictionary = z.creatures[id]
	var m := _monster(id, id, npc.pos)
	m.thing = npc.thing
	m.mode = "fight"
	m.facing = (provoker.pos - npc.pos).normalized()
	z.creatures[id] = m
	z.talking.erase(provoker.owner)
	return [{"t": "hostile", "id": id}]


## After the story changes, people step aside and things that no longer
## belong here go away (cleared obstacles, the dead laid to rest...).
static func _refresh(z: Dictionary) -> Array:
	var v: Dictionary = z.world
	var events: Array = []
	for c in z.creatures.values():
		if not c.has("thing") or c.state == "gone":
			continue
		var t: Dictionary = c.thing
		if c.kind == "npc" and t.has("aside_if") and c.state != "aside" and WorldState.flag(v, t.aside_if):
			c.state = "aside"
			c.pos = _v2(t.aside_pos)
			events.append({"t": "aside", "id": c.id, "x": c.pos.x, "z": c.pos.y})
		if not WorldState.holds(v, t.get("if", {})):
			if c.kind == "monster" and c.state == "flee":
				continue
			c.state = "gone"
			events.append({"t": "vanish", "id": c.id, "kind": t.kind})
	return events


## Resting at a healer: everyone of yours is back on their feet with full
## Life and POW, and every status cured.
static func _rest(z: Dictionary, owner: String, at: String) -> Array:
	var events: Array = [{"t": "rested", "owner": owner, "at": at}]
	for id in mine(z, owner):
		var c: Dictionary = z.creatures[id]
		events.append_array(_revive(c, 1.0, at))
	return events


static func _travel(z: Dictionary, c: Dictionary) -> Array:
	var e := exit_at(z, c.pos)
	if e.is_empty():
		return []
	var arrive: Variant = null
	if e.get("arrive") != null:
		arrive = _v2(e.arrive)
	var events: Array = []
	if dungeon(z) and not WorldDef.MAPS[e.to].has("gen"):
		events.append_array(WorldState.bank(z.world, c.owner))  # out alive
	for o in _chain_owners(z, c):
		if dungeon(z) and not WorldDef.MAPS[e.to].has("gen") and o != c.owner:
			events.append_array(WorldState.bank(z.world, o))
		events.append_array(_leave(z, o, e.to, arrive, "stairs" if e.get("stairs", false) else "walk"))
	# Out while the floor comes down: a close call (how many waves were left).
	if Collapse.active(z) and not Collapse.done(z):
		for ev in events:
			if ev.t == "banked":
				ev.waves_left = z.crumble.waves.size() - int(z.crumble.i)
	return events


## Asks the host to send this player's characters on to another place. The
## host's zone manager does the moving (Zone.leave here, Zone.enter there).
## A null `arrive` means the place's own start (a generated floor's is only
## known once it's built).
static func _leave(z: Dictionary, owner: String, to: String, arrive: Variant, how: String) -> Array:
	var ev := {"t": "travel", "owner": owner, "from": z.map, "to": to, "how": how, "name": WorldDef.MAPS[to].name}
	if arrive != null:
		ev.x = arrive.x
		ev.z = arrive.y
	return [ev]


# ---------------------------------------------------------------- statuses

# ---------------------------------------------------------------- tick

static func tick(z: Dictionary) -> Array:
	var events: Array = []
	z.tick = int(z.tick) + 1
	events.append_array(Scene.tick(z))
	for c in z.creatures.values():
		match c.kind:
			"quester":
				events.append_array(_tick_quester(z, c))
			"monster":
				events.append_array(_tick_monster(z, c))
			"object":
				if c.thing.kind == "junk" and c.state != "gone":
					events.append_array(_grab_junk(z, c))
					continue
				if c.thing.has("seen") and c.state != "gone" and not WorldState.flag(z.world, c.thing.seen):
					for q in standing_party(z):
						if q.pos.distance_to(c.pos) <= SEEN_RANGE:
							events.append_array(WorldState.set_flag(z.world, c.thing.seen))
							break
	events.append_array(_restack(z))
	if dungeon(z) and not z.order.is_empty():
		events.append_array(_clock(z))
		events.append_array(Collapse.tick(z))
	if not z.order.is_empty() and standing_party(z).is_empty():
		events.append_array(_wipe(z))
	return events


static func _tick_quester(z: Dictionary, c: Dictionary) -> Array:
	var events: Array = []
	if c.state != "act":
		return events
	c.t += 1
	if c.t >= int(c.act.dur):
		c.state = "idle"
		events.append_array(_finish_act(z, c))
	return events


static func _finish_act(z: Dictionary, c: Dictionary) -> Array:
	var act: Dictionary = c.act
	match act.kind:
		"revive":
			var t: Dictionary = z.creatures[act.target]
			return _revive(t, 1.0, c.id)
		"use":
			var t: Dictionary = z.creatures[act.target]
			var thing: Dictionary = t.thing
			var events: Array = []
			if thing.has("text"):
				events.append({"t": "say", "id": t.id, "name": t.name, "text": thing.text})
			var ops: Array = thing.get("ops", []).duplicate()
			if thing.has("scene"):
				ops.append({"scene": thing.scene})
			events.append_array(_ops(z, c, ops))
			return events
	return []


static func _clear_obstacle(z: Dictionary, t: Dictionary, how: String, owner := "") -> Array:
	if t.state == "gone":
		return []
	t.state = "gone"
	t.hp = 0
	var events: Array = [{"t": "cleared", "id": t.id, "how": how}]
	var ops: Array = [{"set": t.thing.sets}]
	if t.thing.has("seen"):
		ops.push_front({"set": t.thing.seen})
	var told := WorldState.apply(z.world, ops, owner)
	events.append_array(told)
	return events


## How a monster behaves (Homeland's movement modes). Out of a hunt each
## monster keeps its own resting mode (WorldDef.MONSTERS `move`):
##   lurk:   dormant at home until someone comes within sight
##   wander: drifts about its home, and notices whoever comes within sight
##   watch:  keeps its distance and tracks you; hunts if you close in
##   run:    keeps away from you; hunts only when cornered
## Hunting (mode "fight"), it chases and bonks whoever it touches. Lose it
## past its `leash` and it gives up and walks home (mode "return").
static func _tick_monster(z: Dictionary, m: Dictionary) -> Array:
	var st: Dictionary = stats(m)
	var events: Array = []
	match m.state:
		"gone":
			return events
		"flee":
			m.t += 1
			if m.t > 45:
				m.state = "gone"
				events.append({"t": "gone", "id": m.id})
			return events
		"stagger":
			m.t += 1
			if m.t >= int(m.act.dur):
				m.state = "idle"
			return events

	var party := standing_party(z)
	var sight := float(st.get("aggro", 0.0))
	var near = _nearest(m.pos, party)
	var dist: float = m.pos.distance_to(near.pos) if near != null else INF

	match m.mode:
		"lurk":
			if dist <= sight:
				events.append_array(_wake(z, m, "noticed"))
			return events
		"return":
			if dist <= sight * 0.6:
				events.append_array(_wake(z, m, "noticed"))
				return events
			if _step(z, m, m.home, 0.8, 0.3):
				m.mode = m.rest
				m.met.clear()
				events.append({"t": "settle", "id": m.id, "mode": m.mode})
			return events
		"wander":
			if dist <= sight:
				events.append_array(_wake(z, m, "noticed"))
				return events
			_wander(z, m, st)
			return events
		"watch":
			if dist <= BIND_RANGE + 0.5:
				events.append_array(_wake(z, m, "cornered"))
			elif dist <= sight:
				# Keep a set distance, facing whoever it's watching.
				var keep := float(st.get("keep", 6.0))
				var away: Vector2 = (m.pos - near.pos).normalized()
				if dist < keep - 1.0:
					_step(z, m, m.pos + away * 2.0, 0.6, 0.1)
				elif dist > keep + 1.5:
					_step(z, m, near.pos + away * keep, 0.6, 0.1)
				m.facing = -away
			else:
				_wander(z, m, st)
			return events
		"run":
			if dist <= BIND_RANGE:
				events.append_array(_wake(z, m, "cornered"))
			elif dist <= sight:
				var away: Vector2 = (m.pos - near.pos).normalized()
				_step(z, m, m.pos + away * 3.0, 1.0, 0.1)
			else:
				_wander(z, m, st)
			return events

	# Hunting. No duels: whoever it touches is bonked flat.
	for q in party:
		if int(q.get("safe_until", 0)) == -1:
			q.safe_until = int(z.tick) + SAFE_TICKS
		if q.pos.distance_to(m.pos) <= BONK_RANGE and int(q.get("safe_until", 0)) <= int(z.tick):
			return _bonk(z, m, q)
	# Marked by the god: it hunts that one, wherever they go.
	var marked = z.creatures.get(m.get("marked", ""))
	if marked != null and marked.state != "downed" and z.order.has(marked.id):
		_step(z, m, marked.pos, 1.0, 0.6)
		return events
	var leash := float(st.get("leash", 14.0))
	if near == null or dist > leash or m.pos.distance_to(m.home) > leash * 2.0:
		# Lost them: give up and walk home. A person who picked a fight
		# (no sight of their own) just stands their ground.
		if sight > 0.0:
			m.mode = "return"
			m.target = ""
			events.append({"t": "giveUp", "id": m.id})
		return events
	_step(z, m, near.pos, 1.0, 0.6)
	return events


# ---------------------------------------------------------------- junk & bonks

## Walking over junk picks it up: carried until you climb out.
static func _grab_junk(z: Dictionary, j: Dictionary) -> Array:
	if int(j.get("unbind", 0)) > int(z.tick) or int(z.get("wiped_at", -100)) > int(z.tick) - 30:
		return []
	for q in standing_party(z):
		if q.pos.distance_to(j.pos) <= GRAB_RANGE:
			j.state = "gone"
			var value := int(j.thing.value)
			# A find becomes a numbered instance of this world; a spilled sack
			# hands back the pieces that fell out of someone's haul.
			var items: Array = j.thing.items if j.thing.has("items") else [Loot.stamp(z.world, j.thing, q.owner, z.map)]
			var events: Array = [{"t": "vanish", "id": j.id, "kind": "junk"},
				{"t": "grabbed", "id": q.id, "name": j.thing.name, "value": value, "rarity": int(j.thing.get("rarity", 0))}]
			events.append_array(WorldState.add_carried(z.world, q.owner, value, items))
			return events
	return []


## A monster touches you: you go down, and some of what you carry spills
## onto the floor for anyone to grab. The monster loses interest a while.
static func _bonk(z: Dictionary, m: Dictionary, q: Dictionary) -> Array:
	var events: Array = [{"t": "bonk", "id": q.id, "by": m.id}]
	z.recap.append("%s bonked %s." % [m.name, q.name])
	if z.recap.size() > 8:
		z.recap = z.recap.slice(z.recap.size() - 8)
	q.hp = 0
	q.state = "downed"
	q.act = {}
	q.status.clear()
	events.append({"t": "downed", "id": q.id})
	var sp := WorldState.spill(z.world, q.owner)
	var spill := int(sp.amount)
	if spill > 0:
		var acct: Dictionary = z.world.accounts[q.owner]
		events.append({"t": "purse", "owner": q.owner, "bol": int(acct.get("bol", 0)), "change": -spill, "carried": int(acct.dive)})
		var n := 0
		while z.creatures.has("spill%d" % n):
			n += 1
		var t := {"id": "spill%d" % n, "kind": "junk", "name": "%s's spilled loot" % q.name, "model": "decoration/props/sack.gltf",
			"value": spill, "pos": [q.pos.x, q.pos.y], "spilled": true, "items": sp.items}
		var jc := _thing_creature(z.world, t)
		jc.unbind = int(z.tick) + WorldDef.BONK_REST  # not grabbable the same instant
		z.creatures[jc.id] = jc
		events.append({"t": "spilled", "id": q.id, "thing": t, "value": spill})
	# Satisfied: it stands a moment, then wanders home.
	m.state = "stagger"
	m.t = 0
	m.act = {"dur": WorldDef.BONK_REST}
	m.target = ""
	m.mode = "return"
	m.full_until = int(z.tick) + WorldDef.BONK_FULL
	m.marked = ""
	events.append({"t": "giveUp", "id": m.id})
	return events


# ---------------------------------------------------------------- dungeon floors

## The floor clock: linger past `warn` seconds and more of the floor's
## monsters come looking, every `every` seconds, from wherever is farthest
## from you.
static func _clock(z: Dictionary) -> Array:
	var clock: Dictionary = z.def.get("clock", {})
	if clock.is_empty():
		return []
	z.clock = int(z.clock) + 1
	var t := int(z.clock)
	var warn := int(clock.warn) * TICK_RATE
	if t == warn:
		return Collapse.start(z)
	if t <= warn or (t - warn) % (int(clock.every) * TICK_RATE) != 0:
		return []
	var standing := standing_party(z)
	var points: Array = z.def.spawns.filter(func(sp): return not sp.get("house", false))
	if points.is_empty() or standing.is_empty():
		return []
	points.sort_custom(func(a, b):
		return _v2(a.at).distance_to(_nearest(_v2(a.at), standing).pos) > _v2(b.at).distance_to(_nearest(_v2(b.at), standing).pos))
	var sp: Dictionary = points[0]
	var group := ""
	for i in 8:
		group = Rng.pick_weighted(z.rng, sp.table)
		if group != "":
			break
	if group == "":
		return []
	z.spawned = int(z.spawned) + 1
	var ids: Array = []
	var at := _v2(sp.at)
	var members: Array = WorldDef.GROUPS[group]
	for k in members.size():
		var mem: Array = members[k]
		var id := "clk%d_%d" % [z.spawned, k]
		var pos := at + Vector2(mem[1], mem[2])
		if not FloorGen.walkable(z.def, pos):
			pos = at
		var m := _monster(id, mem[0], pos)
		m.mode = "fight"  # they come looking
		z.creatures[id] = m
		ids.append(id)
	return [{"t": "spawned", "ids": ids, "text": "You hear something squeaking closer."}]


## A monster joins the fight, and calls its allies nearby to join it.
static func _wake(z: Dictionary, m: Dictionary, why: String) -> Array:
	if m.mode == "fight" or not alive(m) or int(m.get("full_until", 0)) > int(z.tick):
		return []
	var from: String = m.mode
	m.mode = "fight"
	var events: Array = [{"t": "aggro", "id": m.id, "from": from, "why": why}]
	var call := float(stats(m).get("call", 0.0))
	if call > 0.0 and why != "called":
		var called: Array = []
		for o in z.creatures.values():
			if o.kind == "monster" and o.id != m.id and alive(o) and o.mode != "fight" \
					and o.pos.distance_to(m.pos) <= call:
				called.append(o.id)
				events.append_array(_wake(z, o, "called"))
		if not called.is_empty():
			events.append({"t": "callAllies", "id": m.id, "ids": called})
	return events


## Walks toward `to` at a fraction of its speed, inside the map. True once
## it's within `close` of it.
static func _step(z: Dictionary, m: Dictionary, to: Vector2, pace: float, close: float) -> bool:
	var d: Vector2 = to - m.pos
	if d.length() <= close:
		return true
	m.facing = d.normalized()
	var next: Vector2 = m.pos + m.facing * minf(float(m.speed) * pace / TICK_RATE, d.length())
	if z.def.has("grid"):
		# Rock walls: slide along them, or stop.
		if not FloorGen.walkable(z.def, next):
			var slide_x := Vector2(next.x, m.pos.y)
			var slide_z := Vector2(m.pos.x, next.y)
			next = slide_x if FloorGen.walkable(z.def, slide_x) else (slide_z if FloorGen.walkable(z.def, slide_z) else m.pos)
		m.pos = next
		return m.pos.distance_to(to) <= close
	m.pos = next
	var b: Array = z.def.bounds
	m.pos.x = clampf(m.pos.x, b[0] + 1.0, b[0] + b[2] - 1.0)
	m.pos.y = clampf(m.pos.y, b[1] + 1.0, b[1] + b[3] - 1.0)
	return m.pos.distance_to(to) <= close


## Drifts between points near home, pausing at each.
static func _wander(z: Dictionary, m: Dictionary, st: Dictionary) -> void:
	if int(m.get("pause", 0)) > 0:
		m.pause = int(m.pause) - 1
		return
	if not m.has("goal") or _step(z, m, m.goal, 0.4, 0.3):
		var r := float(st.get("roam", 4.0))
		var a := Rng.next_int(z.rng, 360) * PI / 180.0
		m.goal = m.home + Vector2(cos(a), sin(a)) * r * (0.3 + Rng.next_int(z.rng, 70) / 100.0)
		m.pause = 30 + Rng.next_int(z.rng, 60)


## Everyone here has fallen: Homeland sends you home. Above ground going
## home costs half your coin. Underground your banked coin is safe, but each
## player leaves their bag and what they carried behind in a pack on this
## floor, and a rescue request goes up.
static func _wipe(z: Dictionary) -> Array:
	z.wiped_at = int(z.tick)  # nobody grabs anything on the way out
	var events: Array = [{"t": "wiped", "map": z.map, "recap": z.recap.duplicate()}]
	z.recap.clear()
	if dungeon(z):
		for o in owners(z):
			events.append_array(_leave_pack(z, o))
	for id in z.order:
		var c: Dictionary = z.creatures[id]
		c.state = "idle"
		c.status.clear()
		c.hp = maxi(1, int(max_hp(c) * 0.5))
	var home := WorldState.home_map()
	var arrive := _v2(WorldDef.MAPS[home].arrive)
	for o in owners(z):
		var lost := WorldState.bol(z.world, o) / 2 if not dungeon(z) else 0
		if lost > 0:
			events.append_array(WorldState.add_bol(z.world, o, -lost))
		events.append_array(_leave(z, o, home, arrive, "wake"))
	return events


## One player's faint underground: their pack stays where they fell.
static func _leave_pack(z: Dictionary, owner: String) -> Array:
	var v: Dictionary = z.world
	var items: Array = []
	var safe: Array = []
	var first: Dictionary = {}
	for id in mine(z, owner):
		var q: Dictionary = z.creatures[id]
		if first.is_empty():
			first = q
		for it in Items.bag(q.sheet):
			(safe if Items.def(it).get("kind", "") == "valuable" else items).append(it)
		Items.bag(q.sheet).clear()
	var coin := WorldState.carried(v, owner)
	var haul: Array = v.accounts.get(owner, {}).get("haul", []).duplicate(true)  # each piece keeps its falls
	WorldState.drop_haul(v, owner)
	if not safe.is_empty():
		WorldState.add_lost(v, owner, safe, 0)
	if items.is_empty() and coin <= 0:
		return [{"t": "packLeft", "owner": owner, "items": 0, "bol": 0, "safe": safe.size()}]
	var r := WorldState.post_rescue(v, owner, first.get("name", owner), z.map, items, coin, haul)
	# It lies right where they fell, on this very floor, for as long as it lasts.
	var t := _pack_thing(r, first.pos)
	var pc := _thing_creature(v, t)
	z.creatures[pc.id] = pc
	return [{"t": "packLeft", "owner": owner, "items": items.size(), "bol": coin, "safe": safe.size(), "id": pc.id, "map": z.map,
		"name": WorldDef.MAPS[z.map].name}]


static func _pack_thing(r: Dictionary, pos: Vector2) -> Dictionary:
	return {"id": "pack%d" % int(r.id), "kind": "use", "name": "%s's pack" % r.name, "pos": [pos.x, pos.y],
		"action": "rescue", "rescue": int(r.id), "owner": r.owner, "look": "pack",
		"prompt": "Pick up %s's pack" % r.name}


## A fresh floor shows every pack still waiting on it, each in a room of its
## own, and the room has filled with monsters: the way back in is dangerous.
static func _place_packs(v: Dictionary, map_id: String, def: Dictionary) -> void:
	var rooms: Array = def.get("rooms", [])
	if rooms.size() < 3:
		return
	for r in v.get("rescues", []):
		if r.map != map_id:
			continue
		var room: Array = rooms[1 + int(r.id) % (rooms.size() - 1)]
		var at := FloorGen.centre(def, Vector2i(int(room[0]) + int(room[2]) / 2, int(room[1]) + int(room[3]) / 2))
		var spot := at + Vector2(FloorGen.TILE, 0)
		if not FloorGen.walkable(def, spot):
			spot = at
		def.things.append(_pack_thing(r, spot))
		var house: Array = WorldDef.MAPS[map_id].gen.get("house", [])
		if not house.is_empty():
			def.spawns.append({"at": [at.x, at.y], "table": house, "house": true, "pack": true})


## Finding a pack. Your own: everything back in your bag (the coin carried
## again, until you're out). Someone else's: it goes to the lost-property
## keeper for them, and the news says who brought it back. Rescuers keep
## nothing from it.
static func _pick_up_pack(z: Dictionary, c: Dictionary, target: Dictionary) -> Array:
	var v: Dictionary = z.world
	var r := WorldState.rescue(v, int(target.thing.rescue))
	target.state = "gone"
	var events: Array = [{"t": "vanish", "id": target.id, "kind": "use"}]
	if r.is_empty():
		events.append(_no("It's empty. Someone got here first."))
		return events
	WorldState.close_rescue(v, int(r.id))
	if r.owner == c.owner:
		for it in r.items:
			events.append_array(_receive_item(z, c, it))
		events.append_array(WorldState.add_carried(v, c.owner, int(r.bol)))
		var mine_acct: Dictionary = v.accounts[c.owner]
		if not mine_acct.has("haul"):
			mine_acct.haul = []
		mine_acct.haul.append_array(r.get("haul", []))  # carried again, falls and all
		events.append({"t": "packFound", "id": c.id, "owner": r.owner, "own": true, "name": r.name})
		WorldState._log(v, "%s went back down and found their own pack." % r.name)
	else:
		WorldState.add_lost(v, r.owner, r.items, int(r.bol))
		# Brought home: its junk is banked as theirs, still counting its falls.
		var saved: Array = r.get("haul", []).duplicate(true)
		for it in saved:
			it.rescued = true
			it.rescued_by = c.name
		WorldState.add_trophies(v, r.owner, saved)
		var acct: Dictionary = v.accounts.get(c.owner, {})
		acct.rescues = int(acct.get("rescues", 0)) + 1
		events.append({"t": "packFound", "id": c.id, "owner": r.owner, "own": false, "name": r.name, "by": c.owner})
		WorldState._log(v, "%s found %s's pack on %s and sent it home." % [c.name, r.name, WorldDef.MAPS[z.map].name])
	return events


## The lost-property keeper hands over what's been kept for you.
static func _reclaim(z: Dictionary, c: Dictionary) -> Array:
	var v: Dictionary = z.world
	var l: Dictionary = v.get("lost", {}).get(c.owner, {})
	if l.is_empty() or (l.items.is_empty() and int(l.bol) == 0):
		return [{"t": "say", "id": "keeper", "name": "Lost & Found", "text": "\"Nothing here for you. Not even a sock.\""}]
	var events: Array = []
	var left: Array = []
	for it in l.items:
		var got := _receive_item(z, c, it)
		if got.any(func(e): return e.t == "bagFull"):
			left.append(it)
		else:
			events.append_array(got)
	events.append_array(WorldState.add_bol(v, c.owner, int(l.bol)))
	if left.is_empty():
		v.lost.erase(c.owner)
	else:
		v.lost[c.owner] = {"items": left, "bol": 0}
		events.append({"t": "say", "id": "keeper", "name": "Lost & Found", "text": "\"The rest will keep. Come back with room.\""})
	return events


## A player's sheets as they stand now.
static func sheets(z: Dictionary, owner: String) -> Array:
	var out: Array = []
	for id in mine(z, owner):
		out.append(z.creatures[id].sheet.duplicate(true))
	return out


# ---------------------------------------------------------------- hand-holding

## This character's chain, as the members here in this zone (head first).
static func chain_here(z: Dictionary, c: Dictionary) -> Array:
	var out: Array = []
	for id in WorldState.chain_of(z.world, c.id):
		if z.creatures.has(id) and z.creatures[id].kind == "quester":
			out.append(z.creatures[id])
	return out


## The one ahead of this character in its chain, if they're here.
## Who this one follows in its chain: the nearest standing member ahead
## (the fallen are skipped, so whoever is behind a fallen leader leads now
## and can turn back to help). The fallen are towed by the nearest standing
## member, ahead of them or, failing that, behind.
static func _ahead(z: Dictionary, c: Dictionary) -> Variant:
	var ch := chain_here(z, c)
	var i := ch.find(c)
	for k in range(i - 1, -1, -1):
		if ch[k].state != "downed":
			return ch[k]
	if c.state == "downed":
		for k in range(i + 1, ch.size()):
			if ch[k].state != "downed":
				return ch[k]
	return null


## Everyone whose characters go along when this one travels: its owner
## first, then the owners of anyone it holds hands with here.
static func _chain_owners(z: Dictionary, c: Dictionary) -> Array:
	var out: Array = [c.owner]
	for m in chain_here(z, c):
		if not out.has(m.owner):
			out.append(m.owner)
	return out


## Reaching out to someone. Your own characters take your hand at once;
## another player's must take it back (reach out to whoever offered).
static func _link(z: Dictionary, c: Dictionary, target_id: String) -> Array:
	var t = z.creatures.get(target_id)
	if t == null or t.kind != "quester" or t == c:
		return []
	if c.state == "downed" or t.state == "downed":
		return [_no("Not now.")]
	if c.pos.distance_to(t.pos) > WorldDef.LINK_RANGE:
		return [_no("Too far away.")]
	var ch := WorldState.chain_of(z.world, c.id)
	if not ch.is_empty() and ch.has(t.id):
		return [_no("You're already holding hands.")]
	var taking: bool = t.get("offer", "") == c.id and int(t.get("offer_until", 0)) >= int(z.tick)
	if t.owner != c.owner and not taking:
		c.offer = t.id
		c.offer_until = int(z.tick) + WorldDef.OFFER_TICKS
		return [{"t": "linkOffer", "id": c.id, "to": t.id, "owner": t.owner}]
	# Who leads: whoever held out the hand; otherwise a newcomer joins the
	# end of a chain, and between two on their own, whoever reached out.
	var ok: bool
	if taking or (ch.is_empty() and not WorldState.chain_of(z.world, t.id).is_empty()):
		ok = WorldState.link(z.world, c.id, t.id)
	else:
		ok = WorldState.link(z.world, t.id, c.id)
	if not ok:
		return [_no("That's as long as a chain can get.")]
	t.offer = ""
	c.offer = ""
	return [{"t": "linked", "id": c.id, "to": t.id, "chain": WorldState.chain_of(z.world, c.id).duplicate()}] + _restack(z)


static func _unlink(z: Dictionary, c: Dictionary) -> Array:
	c.offer = ""
	if not WorldState.unlink(z.world, c.id):
		return []
	return [{"t": "unlinked", "id": c.id}] + _restack(z)


## Works out every character's rank (how many others hold hands with it
## here, fallen ones not counting) and what its chain lends it. Life and
## POW keep their share of the new maximums, as Homeland's do.
static func _restack(z: Dictionary) -> Array:
	var events: Array = []
	for id in z.order:
		var c: Dictionary = z.creatures[id]
		var rank := 0
		if c.state != "downed":
			rank = chain_here(z, c).filter(func(m): return m != c and m.state != "downed").size()
		if rank == int(c.rank):
			continue
		c.rank = rank
		events.append({"t": "rank", "id": id, "rank": rank})
	return events
