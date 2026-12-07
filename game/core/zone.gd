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
		_unbind(z, z.creatures[id])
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
		"hp": st.hpMax, "hpMax": st.hpMax, "def": st.def, "spd": st.spd, "speed": st.speed,
		"state": "idle", "t": 0, "act": {}, "mode": st.get("move", "lurk"), "rest": st.get("move", "lurk"),
		"home": pos, "status": {},
		"target": "", "bound": [], "met": [], "idle": 0,
	}


static func _quester_from_sheet(s: Dictionary) -> Dictionary:
	var c := {
		"id": s.id, "kind": "quester", "name": s.name, "sheet": s.duplicate(true),
		"pos": Vector2.ZERO, "facing": Vector2(0, -1),
		"speed": float(Growth.class_def(s).move),
		"state": "idle", "t": 0, "act": {}, "status": s.get("status", {}).duplicate(),
		"foe": "", "unbind": 0, "steady": false, "parry": "", "owner": "",
		"rank": 0, "lent": [], "offer": "", "offer_until": 0,
	}
	Items.bag(c.sheet)
	Items.gear(c.sheet)
	c.sheet.erase("status")
	derive(c)
	c.hp = clampi(int(s.get("hp", c.hpMax)), 1, int(c.hpMax))
	c.pow = clampi(int(s.get("pow", c.powMax)), 0, int(c.powMax))
	return c


## Works out a character's numbers from their class, level and gear. Call
## after a level or a change of gear; Life and POW rise with their maximums.
static func derive(c: Dictionary) -> void:
	var s: Dictionary = c.sheet
	var st := Growth.stats(s)
	var old_max: int = int(c.get("hpMax", 0))
	var old_pow: int = int(c.get("powMax", 0))
	var rank := int(c.get("rank", 0))
	c.hpMax = int(round((int(st.life) + int(Items.bonus(s, "life"))) * (1.0 + WorldDef.CHAIN_LIFE * pow(rank, 0.6))))
	c.powMax = int(round((int(st.pow) + int(Items.bonus(s, "pow"))) * (1.0 + WorldDef.CHAIN_POW * rank)))
	c.power = int(st.power) + int(Items.bonus(s, "power"))
	c.wisdom = int(st.wisdom) + int(Items.bonus(s, "wisdom"))
	c.spd = int(st.speed) + int(Items.bonus(s, "speed"))
	c.def = int(Items.bonus(s, "def")) + int(c.spd) / 6
	c.dmg = [maxi(1, int(round(c.power * 0.7))), maxi(2, int(round(c.power * 0.9)))]
	c.level = Growth.level(s)
	c.techs = Growth.techniques(s)
	for t in c.get("lent", []):
		if not c.techs.has(t):
			c.techs.append(t)
	if old_max > 0 and c.has("hp"):
		c.hp = clampi(int(c.hp) + maxi(0, int(c.hpMax) - old_max), 1 if c.state != "downed" else 0, int(c.hpMax))
	if old_pow > 0 and c.has("pow"):
		c.pow = clampi(int(c.pow) + maxi(0, int(c.powMax) - old_pow), 0, int(c.powMax))


static func parry_window(c: Dictionary) -> int:
	return int(round(PARRY_WINDOW * (2 if c.steady else 1) * Items.bonus(c.sheet, "parry")))


# ---------------------------------------------------------------- queries

static func stats(m: Dictionary) -> Dictionary:
	return WorldDef.MONSTERS[m.type]


static func has(c: Dictionary, status: String) -> bool:
	return c.get("status", {}).has(status)


static func max_hp(c: Dictionary) -> int:
	return int(c.hpMax)


static func move_speed(c: Dictionary) -> float:
	if has(c, "sleep") or has(c, "paralysis"):
		return 0.0
	return float(c.speed)


## Asleep or paralysed: no turns at all.
static func held(c: Dictionary) -> bool:
	return has(c, "sleep") or has(c, "paralysis")


static func can_act(c: Dictionary) -> bool:
	return c.state == "idle" and not held(c)


static func bound(c: Dictionary) -> bool:
	return c.get("foe", "") != ""


static func alive(c: Dictionary) -> bool:
	return c.state not in ["gone", "flee"]


## Monsters that are awake and fighting.
static func hostiles(z: Dictionary) -> Array:
	return z.creatures.values().filter(func(c): return c.kind == "monster" and alive(c) and c.mode == "fight")


## The technique a request means: the one named, else the first known.
static func technique(c: Dictionary, id := "") -> Dictionary:
	var techs: Array = c.get("techs", [])
	if id == "" and not techs.is_empty():
		id = techs[0]
	if not techs.has(id):
		return {}
	var t: Dictionary = WorldDef.TECHNIQUES[id].duplicate(true)
	t.id = id
	return t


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


static func _roll(z: Dictionary, range_: Array) -> int:
	var lo: int = range_[0]
	var hi: int = range_[1]
	return lo + Rng.next_int(z.rng, hi - lo + 1)


static func _chance(z: Dictionary, p: float) -> bool:
	return Rng.next_int(z.rng, 1000) < int(p * 1000)


## Chance the monster answers someone who isn't its target (Homeland's curve).
static func reply_chance(quester_spd: int, monster_spd: int) -> float:
	var d := float(quester_spd - monster_spd)
	var xs: Array = REPLY_XS
	var ys: Array = REPLY_YS
	var sit_out: float = ys[0]
	if d >= xs[-1]:
		sit_out = ys[-1]
	elif d > xs[0]:
		for i in range(xs.size() - 1):
			if d >= xs[i] and d <= xs[i + 1]:
				sit_out = lerpf(ys[i], ys[i + 1], (d - xs[i]) / (xs[i + 1] - xs[i]))
				break
	return 1.0 - sit_out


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
			# Homeland trusts the console with its own position. Bound
			# characters may only shuffle within the fight.
			var towed: bool = c.state == "downed" and _ahead(z, c) != null
			if (c.state in ["downed", "act", "brace", "hurt"] or held(c)) and not towed:
				return []
			var p := Vector2(req.x, req.z)
			if bound(c) and p.distance_to(z.creatures[c.foe].pos) > BIND_RANGE:
				return []
			var ahead = _ahead(z, c)
			if ahead != null and not bound(c) and not bound(ahead) \
					and p.distance_to(ahead.pos) > WorldDef.LINK_FOLLOW and p.distance_to(ahead.pos) > c.pos.distance_to(ahead.pos):
				return []  # holding hands: you can't pull away from the one ahead
			c.pos = p
			if req.has("fx"):
				var f := Vector2(req.fx, req.fz)
				if f.length() > 0.01:
					c.facing = f.normalized()
			return []
		"attack":
			return _attack(z, c)
		"technique":
			return _technique(z, c, String(req.get("tech", "")), String(req.get("target", "")))
		"guard":
			# One defend button: a parry while braced, otherwise steady yourself.
			if c.state == "brace":
				return _parry(z, c)
			if can_act(c) and bound(c):
				_start_act(c, {"kind": "steady", "dur": STEADY_DUR})
				return [{"t": "steady", "id": id}]
			return []
		"link":
			return _link(z, c, String(req.get("target", "")))
		"unlink":
			return _unlink(z, c)
		"flee":
			if not can_act(c) or not bound(c):
				return []
			_start_act(c, {"kind": "flee", "dur": FLEE_DUR})
			return [{"t": "acting", "id": id, "kind": "flee", "dur": FLEE_DUR}]
		"interact":
			return _interact(z, c, req.target)
		"talk":
			return _talk(z, c, req.choice)
		"travel":
			return _travel(z, c)
		"use_item":
			return _use_item(z, c, String(req.get("item", "")), String(req.get("target", c.id)))
		"equip":
			return _equip(z, c, String(req.get("item", "")))
		"unequip":
			if bound(c) or not Items.unequip(c.sheet, String(req.get("slot", ""))):
				return []
			derive(c)
			return [{"t": "equipped", "id": c.id, "slot": req.slot, "item": ""}]
		"drop":
			var item: String = req.get("item", "")
			if Items.def(item).get("kind", "") == "valuable":
				return [_no("Too precious to throw away.")]
			if not Items.take(c.sheet, item):
				return []
			return [{"t": "dropped", "id": c.id, "item": item}]
		"give":
			return _give(z, c, String(req.get("item", "")), String(req.get("to", "")))
		"dismiss":
			return _dismiss(z, c)
		"page", "skip":
			return []
	return [_no("unknown request %s" % req.type)]


# ---------------------------------------------------------------- items

## Using an item. In a fight it's a turn like any other (Homeland's
## UseItem state): it takes a moment, and the monster may answer it.
static func _use_item(z: Dictionary, c: Dictionary, item: String, target_id: String) -> Array:
	var it := Items.def(item)
	if it.get("kind", "") != "use" or not Items.bag(c.sheet).has(item):
		return []
	if not can_act(c):
		return []
	var t = z.creatures.get(target_id)
	var wants_down: bool = it.has("revive")
	if t == null or t.kind != "quester" or (t.state == "downed") != wants_down or c.pos.distance_to(t.pos) > 4.0:
		return [_no("Out of reach." if t == null or c.pos.distance_to(t.pos) > 4.0 else "That won't help them now.")]
	if bound(c):
		_start_act(c, {"kind": "item", "item": item, "target": target_id, "dur": ITEM_TICKS})
		return [{"t": "acting", "id": c.id, "kind": "item", "item": item, "dur": ITEM_TICKS}]
	return _item_effect(z, c, item, t)


static func _item_effect(z: Dictionary, c: Dictionary, item: String, t: Dictionary) -> Array:
	var it := Items.def(item)
	if (t.state == "downed") != it.has("revive"):
		return []
	if not Items.take(c.sheet, item):
		return []
	var events: Array = [{"t": "itemUsed", "id": c.id, "item": item, "name": it.name, "target": t.id}]
	if it.has("revive"):
		events.append_array(_revive(t, float(it.revive), c.id))
	if it.has("heal"):
		events.append_array(_heal(t, int(it.heal), c.id))
	if it.has("pow"):
		t.pow = mini(int(t.powMax), int(t.pow) + int(it.pow))
		events.append({"t": "powUp", "id": t.id, "amount": int(it.pow), "pow": t.pow})
	for s in it.get("cure", []):
		events.append_array(_cure(t, s))
	return events


static func _heal(t: Dictionary, amount: int, by: String) -> Array:
	var got := mini(amount, max_hp(t) - int(t.hp))
	t.hp = int(t.hp) + got
	return [{"t": "healed", "id": t.id, "by": by, "amount": got, "hp": t.hp}]


static func _revive(t: Dictionary, frac: float, by: String) -> Array:
	if t.state != "downed":
		return []
	t.state = "idle"
	t.hp = maxi(1, int(max_hp(t) * frac))
	t.status.clear()
	t.safe_until = -1  # set by the zone tick: a moment's grace to get away
	return [{"t": "revived", "id": t.id, "by": by, "hp": t.hp}]


static func _equip(z: Dictionary, c: Dictionary, item: String) -> Array:
	if bound(c):
		return [_no("Not in the middle of a fight!")]
	if not Items.equip(c.sheet, item):
		return []
	derive(c)
	for s in Items.wards(c.sheet):
		_cure(c, s)
	return [{"t": "equipped", "id": c.id, "slot": Items.def(item).kind, "item": item, "name": Items.def(item).name}]


## Handing something to another character nearby: yours, or another player's.
static func _give(z: Dictionary, c: Dictionary, item: String, to: String) -> Array:
	var t = z.creatures.get(to)
	if t == null or t.kind != "quester" or t.id == c.id or c.pos.distance_to(t.pos) > GIVE_RANGE:
		return [_no("Nobody close enough to take it.")]
	if bound(c):
		return [_no("Not in the middle of a fight!")]
	if Items.bag(t.sheet).size() >= WorldDef.BAG_SIZE:
		return [_no("%s can't carry any more." % t.name)]
	if not Items.take(c.sheet, item):
		return []
	Items.add(t.sheet, item)
	return [{"t": "gave", "id": c.id, "to": t.id, "item": item, "name": Items.def(item).name}]


## An item finds its way to `c`, or to whoever of theirs has room.
static func _receive_item(z: Dictionary, c: Dictionary, item: String) -> Array:
	var takers: Array = [c]
	takers.append_array(mine(z, c.owner).map(func(id): return z.creatures[id]).filter(func(q): return q.id != c.id))
	for q in takers:
		if Items.add(q.sheet, item):
			return [{"t": "gotItem", "id": q.id, "item": item, "name": Items.def(item).name}]
	return [{"t": "bagFull", "id": c.id, "item": item, "name": Items.def(item).name}]


## Exp for each of these characters.
static func _award(z: Dictionary, qs: Array, amount: int, split := true) -> Array:
	var events: Array = []
	var each := Growth.share(amount, qs.size()) if split else amount
	for q in qs:
		var got := int(round(each * Items.bonus(q.sheet, "exp"))) if each > 0 else each
		var evs := Growth.add_exp(q.sheet, q.id, got)
		if evs.any(func(e): return e.t in ["level", "levelDown"]):
			derive(q)
		events.append_array(evs)
	return events


## Finishing an incident is worth Exp to the party that did it.
static func _incident_exp(z: Dictionary, owner: String, events: Array) -> Array:
	if owner == "":
		return []
	var out: Array = []
	for e in events:
		if e.t == "incident" and e.state == "done":
			out.append_array(_award(z, mine(z, owner).map(func(id): return z.creatures[id]), WorldDef.INCIDENT_EXP, false))
	return out


static func _no(why: String) -> Dictionary:
	return {"t": "rejected", "why": why}


static func _start_act(c: Dictionary, act: Dictionary) -> void:
	c.state = "act"
	c.t = 0
	c.act = act


# ---------------------------------------------------------------- fighting

## Who an attack would land on: the foe if bound, else an obstacle in reach.
static func _attack_target(z: Dictionary, c: Dictionary) -> Variant:
	if bound(c):
		return z.creatures[c.foe]
	for t in z.creatures.values():
		if t.has("thing") and t.thing.kind == "obstacle" and t.state != "gone" and c.pos.distance_to(t.pos) <= 2.8:
			return t
	return null


static func _attack(z: Dictionary, c: Dictionary) -> Array:
	# A press during a combo's beat window earns the bonus hit.
	if c.state == "act" and c.act.has("beat") and not c.act.get("pressed", false):
		c.act.pressed = true  # one try only: no mashing
		var w: Array = c.act.beat
		if c.t >= int(w[0]) and c.t <= int(w[1]):
			c.act.hits.append(int(c.act.bonus_hit))
			c.act.dur = maxi(int(c.act.dur), int(c.act.bonus_hit) + 6)
			return [{"t": "beat", "id": c.id}]
		return []
	if not can_act(c):
		return []
	var target = _attack_target(z, c)
	_start_act(c, {"kind": "attack", "dur": ATTACK_DUR, "hits": [ATTACK_HIT], "scale": 1.0,
		"target": target.id if target != null else ""})
	var events: Array = [{"t": "swing", "id": c.id, "hits": [ATTACK_HIT]}]
	# Holding hands, a swing drains POW; with too little left it's free.
	var cost := link_cost(c)
	if cost > 0 and int(c.pow) >= cost:
		c.pow = int(c.pow) - cost
		events.append({"t": "linkCost", "id": c.id, "pow": cost})
	return events


## A technique, paid for in POW. Support techniques pick the ally that needs
## them most unless the request names one.
static func _technique(z: Dictionary, c: Dictionary, tech_id: String, target_id: String) -> Array:
	if not can_act(c):
		return []
	var tech := technique(c, tech_id)
	if tech.is_empty():
		return [_no("%s doesn't know that." % c.name)]
	if has(c, "silence"):
		return [_no("%s is silenced!" % c.name)]
	if int(c.pow) < int(tech.pow):
		return [_no("%s needs %d POW." % [c.name, int(tech.pow)])]
	var act: Dictionary = tech.duplicate(true)
	act.kind = tech.id
	if tech.has("heal_at") or tech.has("revive_at"):
		var reviving: bool = tech.has("revive_at")
		var picks: Array = z.order.map(func(i): return z.creatures[i]).filter(func(q):
			return (q.state == "downed") == reviving and c.pos.distance_to(q.pos) <= SUPPORT_RANGE \
				and (reviving or q.hp < max_hp(q)))
		if target_id != "":
			picks = picks.filter(func(q): return q.id == target_id)
		if picks.is_empty():
			return [_no("Nobody nearby needs that." if not reviving else "Nobody nearby has fallen.")]
		picks.sort_custom(func(a, b): return float(a.hp) / a.hpMax < float(b.hp) / b.hpMax)
		act.target = picks[0].id
	else:
		var target = _attack_target(z, c)
		if target == null:
			return [_no("Nothing to use %s on." % tech.name)]
		act.target = target.id
	c.pow = int(c.pow) - int(tech.pow)
	_start_act(c, act)
	return [{"t": "technique", "id": c.id, "tech": tech.id, "name": tech.name, "target": act.target,
		"hits": act.get("hits", []), "beat": act.get("beat", []), "dur": act.dur, "pow": c.pow}]


static func _parry(z: Dictionary, c: Dictionary) -> Array:
	if c.parry != "":
		return []
	var m = z.creatures.get(c.foe)
	if m == null or m.state != "attack" or m.act.target != c.id:
		return []
	var mv: Dictionary = stats(m).moves[m.act.move]
	var remaining: int = int(mv.windup) - int(m.t)
	var window := parry_window(c)
	c.parry = "ok" if remaining >= 0 and remaining <= window else "early"
	return []


# ---------------------------------------------------------------- things

static func _interact(z: Dictionary, c: Dictionary, target_id: String) -> Array:
	var target = z.creatures.get(target_id)
	if target == null or not can_act(c):
		return []
	var it := interactable(z, c)
	if it.get("id", "") != target_id:
		return [_no("Too far away.")]
	if target.kind == "quester":
		# Helping someone up mid-fight is an action too, and can be answered.
		_start_act(c, {"kind": "revive", "target": target_id, "dur": REVIVE_TICKS})
		return [{"t": "acting", "id": c.id, "kind": "revive", "target": target_id, "dur": REVIVE_TICKS}]
	if bound(c):
		return [_no("Not in the middle of a fight!")]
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
		if op.has("status"):
			events.append_array(_add_status(z, c, op.status))
		elif op.has("damage"):
			events.append_array(_damage(z, c, int(op.damage), z.talking.get(c.owner, {}).get("npc", "")))
		elif op.has("heal"):
			for q in mine(z, c.owner).map(func(id): return z.creatures[id]):
				events.append_array(_revive(q, 1.0, c.id))
				events.append_array(_heal(q, max_hp(q), c.id))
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
		elif op.has("exp"):
			events.append_array(_award(z, [c], int(op.exp), false))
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
	events.append_array(_incident_exp(z, c.get("owner", ""), told))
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
	# Hirelings come at the hirer's level, more or less.
	var lv := maxi(1, int(c.level) - 1)
	s.exp = Growth.exp_for(s, lv)
	s.level = lv
	var q := _quester_from_sheet(s)
	q.owner = c.owner
	q.pos = c.pos + Vector2(1.2, 0.8)
	z.creatures[id] = q
	z.order.append(id)
	return [{"t": "hired", "owner": c.owner, "id": id, "name": q.name, "class": cls}]


## A hireling leaves the party for good.
static func _dismiss(z: Dictionary, c: Dictionary) -> Array:
	if not String(c.id).get_file().begins_with("hire") or bound(c):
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
			if c.kind == "monster":
				for qid in c.bound.duplicate():
					_unbind(z, z.creatures[qid])
					if z.creatures[qid].state == "brace":
						z.creatures[qid].state = "idle"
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
		c.hp = max_hp(c)
		c.pow = c.powMax
		for s in c.status.keys():
			events.append_array(_cure(c, s))
	return events


static func _travel(z: Dictionary, c: Dictionary) -> Array:
	var e := exit_at(z, c.pos)
	if e.is_empty():
		return []
	if not hostiles(z).filter(func(m): return m.bound.size() > 0).is_empty():
		return [_no("You can't leave in the middle of a fight!")]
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

static func _add_status(z: Dictionary, c: Dictionary, status: String) -> Array:
	if not c.has("status") or c.state in ["downed", "gone"]:
		return []
	if c.kind == "quester" and chain_wards(z, c).has(status):
		return [{"t": "warded", "id": c.id, "status": status}]
	var fresh: bool = not c.status.has(status)
	c.status[status] = int(WorldDef.STATUSES[status].dur)
	if status in ["sleep", "paralysis"] and c.state == "act":
		c.state = "idle"
		c.act = {}
	if status in ["sleep", "paralysis"] and c.kind == "monster" and c.state == "attack":
		# Put down mid-swing: the blow never lands.
		var q = z.creatures.get(c.act.get("target", ""))
		if q != null and q.state == "brace":
			q.state = "idle"
		c.state = "idle"
		c.act = {}
	return [{"t": "status", "id": c.id, "status": status, "name": WorldDef.STATUSES[status].name}] if fresh else []


static func _cure(c: Dictionary, status: String) -> Array:
	if not c.get("status", {}).has(status):
		return []
	c.status.erase(status)
	return [{"t": "recovered", "id": c.id, "status": status}]


## Statuses wear off; poison bites on its beat.
static func _tick_status(z: Dictionary, c: Dictionary) -> Array:
	var events: Array = []
	for s in c.status.keys():
		c.status[s] = int(c.status[s]) - 1
		var def: Dictionary = WorldDef.STATUSES[s]
		if s == "poison" and int(c.status[s]) % int(def.every) == 0 and int(c.get("hp", 0)) > 1:
			c.hp = maxi(1, int(c.hp) - int(def.dmg))
			events.append({"t": "hit", "id": c.id, "by": "poison", "amount": int(def.dmg), "crit": false, "guarded": false, "hp": c.hp})
		if int(c.status[s]) <= 0:
			events.append_array(_cure(c, s))
	return events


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
				if alive(c) and not c.status.is_empty():
					events.append_array(_tick_status(z, c))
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
	if c.state == "downed":
		return events
	if not c.status.is_empty():
		events.append_array(_tick_status(z, c))
	# POW comes back slowly out of a fight.
	if not dungeon(z) and not bound(c) and int(c.pow) < int(c.powMax) and int(z.tick) % WorldDef.POW_REGEN_EVERY == 0:
		c.pow = int(c.pow) + 1
	match c.state:
		"hurt":
			c.t -= 1
			if c.t <= 0:
				c.state = "idle"
		"act":
			c.t += 1
			var act: Dictionary = c.act
			if act.has("hits") and act.hits.has(c.t):
				events.append_array(_quester_hit(z, c, act.hits.find(c.t)))
			if act.has("heal_at") and c.t == int(act.heal_at):
				var t = z.creatures.get(act.target)
				if t != null and t.state != "downed":
					events.append_array(_heal(t, 10 + int(c.wisdom) * 2, c.id))
			if act.has("revive_at") and c.t == int(act.revive_at):
				var t = z.creatures.get(act.target)
				if t != null:
					events.append_array(_revive(t, 0.4, c.id))
			if c.state == "act" and c.t >= int(act.dur):
				c.state = "idle"
				events.append_array(_finish_act(z, c))
	return events


## One hit of an attack or technique. A spell's damage comes from Wisdom
## and always lands; a weapon's from Power, and Speed decides whether it
## connects. An area technique ripples out to every foe near the target.
static func _quester_hit(z: Dictionary, c: Dictionary, index: int) -> Array:
	var act: Dictionary = c.act
	var target = z.creatures.get(act.get("target", ""))
	if target == null or target.state in ["gone", "flee"] or int(target.get("hp", 0)) <= 0:
		return [{"t": "whiff", "id": c.id}] if index == 0 else []
	if target.pos != c.pos:
		c.facing = (target.pos - c.pos).normalized()
	var base: Array = c.dmg
	if act.get("spell", false):
		base = [int(round(c.wisdom * 1.2)), int(round(c.wisdom * 1.5))]
	var scale := float(act.get("scale", 1.0))
	var dmg := maxi(1, int(round(_roll(z, base) * scale))) if scale > 0.0 else 0
	if target.kind == "object":
		return _damage(z, target, maxi(1, dmg), c.id)
	# One hidden d20 decides whether a combo connects; later hits follow it.
	if index == 0:
		var d20 := Rng.next_int(z.rng, 20) + 1
		var staggered: bool = target.state == "stagger" or held(target)
		var aim := 3 + int(c.spd) / 4
		act.landed = act.get("sure", false) or act.get("spell", false) or staggered \
			or (d20 != 1 and d20 + aim >= 8 + int(target.def))
		if act.landed and has(c, "blind") and not act.get("spell", false):
			act.landed = not _chance(z, float(WorldDef.STATUSES.blind.miss))
		act.crit = d20 == 20 and not act.get("spell", false)
	if not act.get("landed", false):
		return [{"t": "miss", "id": c.id, "target": target.id}] if index == 0 else []
	var crit: bool = act.get("crit", false) and index == 0
	var events: Array = []
	var hit_list: Array = [target]
	if act.has("area"):
		for m in hostiles(z):
			if m.id != target.id and m.pos.distance_to(target.pos) <= float(act.area):
				hit_list.append(m)
	for t in hit_list:
		if dmg > 0:
			events.append_array(_damage(z, t, dmg * (2 if crit else 1), c.id, crit))
		elif t.kind == "monster" and t.mode != "fight":
			events.append_array(_wake(z, t, "hurt"))
		if act.has("status") and alive(t) and _chance(z, float(act.get("chance", 1.0))):
			events.append_array(_add_status(z, t, act.status))
		if act.has("stagger") and alive(t) and t.state == "idle":
			t.state = "stagger"
			t.t = 0
			t.act = {"dur": int(act.stagger), "target": c.id}
	return events


static func _finish_act(z: Dictionary, c: Dictionary) -> Array:
	var act: Dictionary = c.act
	var events: Array = []
	match act.kind:
		"revive":
			# Homeland lets you get back up by paying Exp.
			var t: Dictionary = z.creatures[act.target]
			if t.state == "downed":
				events.append_array(_revive(t, 0.4, c.id))
				var lv := Growth.level(t.sheet)
				var cost := (Growth.exp_for(t.sheet, lv + 1) - Growth.exp_for(t.sheet, lv)) / 10
				if cost > 0:
					events.append_array(_award(z, [t], -cost, false))
		"use":
			var t: Dictionary = z.creatures[act.target]
			var thing: Dictionary = t.thing
			var events2: Array = []
			if thing.has("text"):
				events2.append({"t": "say", "id": t.id, "name": t.name, "text": thing.text})
			var ops: Array = thing.get("ops", []).duplicate()
			if thing.has("scene"):
				ops.append({"scene": thing.scene})
			events2.append_array(_ops(z, c, ops))
			return events2
		"item":
			var t = z.creatures.get(act.target)
			if t != null:
				events.append_array(_item_effect(z, c, act.item, t))
		"steady":
			c.steady = true
		"flee":
			if not bound(c):
				return []
			var m: Dictionary = z.creatures[c.foe]
			var p := clampf(0.5 + 0.08 * (int(c.spd) - int(m.spd)), 0.15, 0.9)
			if _chance(z, p):
				var away: Vector2 = c.pos - m.pos
				away = away.normalized() if away.length() > 0.1 else Vector2(0, 1)
				_unbind(z, c)
				c.unbind = int(z.tick) + FLEE_COOLDOWN
				var to: Vector2 = c.pos + away * 4.0
				return [{"t": "fled", "id": c.id, "x": to.x, "z": to.y}]
			events.append({"t": "fleeFail", "id": c.id})
			events.append_array(_respond(z, m, c, true))
			return events
	# The turn is over. Now the monster may answer.
	if bound(c) and not act.get("no_reply", false):
		events.append_array(_respond(z, z.creatures[c.foe], c, false))
	return events


## Homeland's response roll: does the monster answer this character's turn?
static func _respond(z: Dictionary, m: Dictionary, c: Dictionary, forced: bool) -> Array:
	if m.state != "idle" or c.state != "idle" or held(m):
		return []
	var answers: bool = forced or m.target == c.id or not m.met.has(c.id)
	if not answers:
		answers = _chance(z, reply_chance(int(c.spd), int(m.spd)))
	if not m.met.has(c.id):
		m.met.append(c.id)
	if not answers:
		return []
	return _monster_start(z, m, c)


static func _monster_start(z: Dictionary, m: Dictionary, c: Dictionary) -> Array:
	var st: Dictionary = stats(m)
	var pairs: Array = []
	for k in st.moves:
		pairs.append([k, int(st.moves[k].weight)])
	var move: String = Rng.pick_weighted(z.rng, pairs)
	m.target = c.id
	m.state = "attack"
	m.t = 0
	m.idle = 0
	m.act = {"move": move, "target": c.id}
	if c.pos != m.pos:
		m.facing = (c.pos - m.pos).normalized()
	c.state = "brace"
	c.parry = ""
	var mv: Dictionary = st.moves[move]
	return [{"t": "windup", "id": m.id, "move": move, "anim": mv.get("anim", ""), "target": c.id, "ticks": int(mv.windup),
		"window": parry_window(c), "breaks_guard": mv.get("breaks_guard", false)}]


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
	events.append_array(_incident_exp(z, owner, told))
	return events


static func _unbind(z: Dictionary, c: Dictionary) -> void:
	if not bound(c):
		return
	var m = z.creatures.get(c.foe)
	if m != null and m.has("bound"):
		m.bound.erase(c.id)
		if m.target == c.id:
			m.target = m.bound[0] if not m.bound.is_empty() else ""
	c.foe = ""
	c.steady = false


## Applies damage from `by` to `c`, handling falls, defeat and obstacles.
static func _damage(z: Dictionary, c: Dictionary, amount: int, by: String, crit := false, guarded := false) -> Array:
	var events: Array = []
	c.hp = maxi(0, int(c.hp) - amount)
	events.append({"t": "hit", "id": c.id, "by": by, "amount": amount, "crit": crit, "guarded": guarded, "hp": c.hp})
	# A blow wakes a sleeper.
	if c.has("status") and amount > 0:
		events.append_array(_cure(c, "sleep"))
	match c.kind:
		"quester":
			var by_name: String = z.creatures[by].name if z.creatures.has(by) else "Something"
			z.recap.append("%s hit %s for %d%s." % [by_name, c.name, amount, " (guarded)" if guarded else ""])
			if c.hp <= 0:
				z.recap.append("%s fell." % c.name)
			if z.recap.size() > 8:
				z.recap = z.recap.slice(z.recap.size() - 8)
			if c.hp <= 0:
				c.state = "downed"
				c.act = {}
				c.status.clear()
				_unbind(z, c)
				events.append({"t": "downed", "id": c.id})
			elif not guarded and c.state == "idle":
				c.state = "hurt"
				c.t = FLINCH
		"monster":
			if c.mode != "fight" and c.state != "flee" and c.hp > 0:
				events.append_array(_wake(z, c, "hurt"))
			var st := stats(c)
			if c.state != "flee" and c.hp <= int(c.hpMax * float(st.flee_at)):
				c.state = "flee"
				c.t = 0
				c.mode = "flee"
				c.status.clear()
				for id in c.bound.duplicate():
					var q: Dictionary = z.creatures[id]
					_unbind(z, q)
					if q.state == "brace":
						q.state = "idle"
				events.append({"t": "flee", "id": c.id, "how": st.beaten})
				var winner = z.creatures.get(by)
				var owner: String = winner.get("owner", "") if winner != null else ""
				var told := WorldState.apply(z.world, st.get("defeat_ops", []), owner)
				events.append_array(told)
				events.append_array(_spoils(z, c, by, told))
		"object":
			if c.thing.kind == "obstacle" and c.hp <= 0:
				var who: String = z.creatures[by].name if z.creatures.has(by) else "Someone"
				var owner: String = z.creatures[by].get("owner", "") if z.creatures.has(by) else ""
				events.append_array(_clear_obstacle(z, c, "%s %s" % [who, c.thing.hack_text], owner))
	return events


## A beaten foe: Exp for everyone who stood near the fight (split by the
## square root of how many), the full coin drop for every player near
## (Homeland's rule), and maybe something it dropped for whoever won.
static func _spoils(z: Dictionary, m: Dictionary, by: String, told: Array) -> Array:
	var st := stats(m)
	var events: Array = []
	var near: Array = standing_party(z).filter(func(q): return q.pos.distance_to(m.pos) <= 16.0)
	events.append_array(_award(z, near, int(st.get("exp", 0))))
	var coin: Array = st.get("coin", [0, 0])
	if int(coin[1]) > 0:
		var amount := _roll(z, coin)
		var paid: Array = []
		for q in near:
			if not paid.has(q.owner):
				paid.append(q.owner)
				if dungeon(z):
					events.append_array(WorldState.add_carried(z.world, q.owner, amount))
				else:
					events.append_array(WorldState.add_bol(z.world, q.owner, amount))
	var winner = z.creatures.get(by)
	if winner == null or winner.kind != "quester":
		winner = _nearest(m.pos, near)
	if winner != null:
		events.append_array(_incident_exp(z, winner.owner, told))
		var drops: Array = st.get("drops", [])
		if not drops.is_empty():
			var item: String = Rng.pick_weighted(z.rng, drops)
			if item != "":
				events.append_array(_receive_item(z, winner, item))
	return events


## How a monster behaves (Homeland's movement modes). Out of a fight each
## monster keeps its own resting mode (WorldDef.MONSTERS `move`):
##   lurk:   dormant at home until someone comes within sight
##   wander: drifts about its home, and notices whoever comes within sight
##   watch:  keeps its distance and tracks you; fights if you close in, if
##           it's hurt, or if an ally calls
##   run:    keeps away from you; fights only when caught
## Once it's in a fight (mode "fight") it chases, binds whoever comes within
## reach, and calls allies within its `call` radius. Lose it past its
## `leash` and it gives up and walks home (mode "return").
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
		"attack":
			m.t += 1
			var mv: Dictionary = st.moves[m.act.move]
			if m.t == int(mv.windup):
				events.append_array(_monster_hit(z, m, mv))
			elif m.t >= int(mv.windup) + int(mv.recover):
				m.state = "idle"
				var q = z.creatures.get(m.act.target)
				if q != null and q.state == "brace":
					q.state = "idle"
			return events
		"stagger":
			m.t += 1
			if m.t >= int(m.act.dur):
				m.state = "idle"
			return events

	if held(m):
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
			var events: Array = [{"t": "vanish", "id": j.id, "kind": "junk"},
				{"t": "grabbed", "id": q.id, "name": j.thing.name, "value": value}]
			events.append_array(WorldState.add_carried(z.world, q.owner, value,
				{"name": j.thing.name, "value": value, "fell": int(j.thing.get("fell", 0))}))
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
	var spill := int(WorldState.carried(z.world, q.owner) * WorldDef.BONK_SPILL)
	if spill > 0:
		events.append_array(WorldState.add_carried(z.world, q.owner, -spill))
		var n := 0
		while z.creatures.has("spill%d" % n):
			n += 1
		var t := {"id": "spill%d" % n, "kind": "junk", "name": "%s's spilled loot" % q.name, "model": "decoration/props/sack.gltf",
			"value": spill, "pos": [q.pos.x, q.pos.y], "spilled": true}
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
	return [{"t": "spawned", "ids": ids, "text": "You hear something coming."}]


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
					and not held(o) and o.pos.distance_to(m.pos) <= call:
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


static func _monster_hit(z: Dictionary, m: Dictionary, mv: Dictionary) -> Array:
	var q = z.creatures.get(m.act.target)
	if q == null or q.state != "brace":
		return [{"t": "whiff", "id": m.id}]
	var events: Array = []
	var heavy: bool = mv.get("breaks_guard", false)
	if q.parry == "ok":
		# A clean parry: no damage, the monster reels, and you get a riposte.
		q.steady = false
		m.state = "stagger"
		m.t = 0
		m.act = {"dur": 45 if heavy else 30, "target": q.id}
		events.append({"t": "parry", "id": q.id, "foe": m.id, "big": heavy})
		events.append_array(_damage(z, m, int(q.dmg[0]) * (2 if heavy else 1), q.id))
		if q.state == "brace":
			q.state = "idle"
		return events
	var d20 := Rng.next_int(z.rng, 20) + 1
	var blind := has(m, "blind") and _chance(z, float(WorldDef.STATUSES.blind.miss))
	if blind or d20 + 5 < 10 + int(q.def):
		q.steady = false
		return [{"t": "miss", "id": m.id, "target": q.id}]
	var amount := _roll(z, mv.dmg)
	var guarded := false
	if q.steady:
		amount = int(ceil(amount * (0.5 if heavy else 0.25)))
		guarded = true
		if heavy:
			events.append({"t": "guardBroken", "id": q.id})
	elif q.parry == "early":
		if heavy:
			events.append({"t": "guardBroken", "id": q.id})
		else:
			amount = int(floor(amount * 0.5))
			guarded = true
	q.steady = false
	events.append_array(_damage(z, q, amount, m.id, false, guarded))
	if mv.has("status") and q.state != "downed" and not guarded and _chance(z, float(mv.get("chance", 1.0))):
		events.append_array(_add_status(z, q, mv.status))
	return events


## Everyone here has fallen: Homeland sends you home. Above ground going
## home costs half your coin. Underground (the hybrid study's faint rule)
## your banked coin is safe, but each player leaves their bag and the coin
## they carried behind in a pack on this floor, and a rescue request goes
## up. Gear stays on; valuables go to the lost-property keeper.
static func _wipe(z: Dictionary) -> Array:
	z.wiped_at = int(z.tick)  # nobody grabs anything on the way out
	var events: Array = [{"t": "wiped", "map": z.map, "recap": z.recap.duplicate()}]
	z.recap.clear()
	if dungeon(z):
		for o in owners(z):
			events.append_array(_leave_pack(z, o))
	for id in z.order:
		var c: Dictionary = z.creatures[id]
		_unbind(z, c)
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
		return [{"t": "say", "id": "keeper", "name": "Lost Property", "text": "\"Nothing here for you.\""}]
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
		events.append({"t": "say", "id": "keeper", "name": "Lost Property", "text": "\"The rest will keep. Come back with room.\""})
	return events


## A player's sheets as they stand now (level, gear, Life, POW, statuses).
static func sheets(z: Dictionary, owner: String) -> Array:
	var out: Array = []
	for id in mine(z, owner):
		var c: Dictionary = z.creatures[id]
		var s: Dictionary = c.sheet.duplicate(true)
		s.hp = maxi(1, int(c.hp))
		s.pow = int(c.pow)
		s.status = c.status.duplicate()
		out.append(s)
	return out


# ---------------------------------------------------------------- hand-holding

## The POW a plain attack costs while holding hands (0 when not).
static func link_cost(c: Dictionary) -> int:
	var rank := int(c.get("rank", 0))
	if rank <= 0:
		return 0
	return maxi(1, int(int(c.get("level", 1)) * (0.2 + 0.05 * rank)))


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


## The statuses a chain keeps off: any member's wards protect them all.
static func chain_wards(z: Dictionary, c: Dictionary) -> Array:
	var out: Array = Items.wards(c.sheet)
	for m in chain_here(z, c):
		if m != c:
			out.append_array(Items.wards(m.sheet))
	return out


## Reaching out to someone. Your own characters take your hand at once;
## another player's must take it back (reach out to whoever offered).
static func _link(z: Dictionary, c: Dictionary, target_id: String) -> Array:
	var t = z.creatures.get(target_id)
	if t == null or t.kind != "quester" or t == c:
		return []
	if c.state == "downed" or t.state == "downed" or bound(c) or bound(t):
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
		var ch := chain_here(z, c)
		var rank := 0
		var lent: Array = []
		if c.state != "downed":
			for m in ch:
				if m != c and m.state != "downed":
					rank += 1
					var t: String = WorldDef.CLASSES.get(m.sheet.get("class", ""), {}).get("lends", "")
					if t != "" and not lent.has(t):
						lent.append(t)
		if rank == int(c.rank) and lent == c.lent:
			continue
		var life := float(c.hp) / maxf(1.0, float(c.hpMax))
		var power := float(c.pow) / maxf(1.0, float(c.powMax))
		c.rank = rank
		c.lent = lent
		var hp_was := int(c.hp)
		derive(c)
		c.pow = clampi(int(round(power * c.powMax)), 0, int(c.powMax))
		c.hp = 0 if hp_was <= 0 else clampi(int(round(life * c.hpMax)), 1, int(c.hpMax))
		events.append({"t": "rank", "id": id, "rank": rank, "hpMax": c.hpMax, "powMax": c.powMax})
	return events
