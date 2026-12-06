class_name Zone
extends RefCounted
## The host simulation for one map of the Vale (Homeland's zone).
##
## Runs at 30 ticks a second, as Homeland does. Clients report their own
## Questers' positions and send action *requests*; the host runs each action
## as a timed state and reports what happened as events. Clients only perform.
## Everything particular to a place comes from ValeDef.MAPS; the story state
## that outlives a map lives in the Vale (z.vale).
##
## Fights follow Homeland's model: come within BIND_RANGE of a hostile monster
## and you are bound into the fight where you stand. Each action you take is
## a turn, and only then may the monster respond. It always answers its
## current target (and anyone it meets for the first time); others only
## sometimes, by Speed. Nobody waits for anyone. Our one addition: the
## monster's wind-up is a timing cue. Press guard in the window to parry.
##
## Weather, obstacles and talk never roll. Exposure, stats and choices decide.

const TICK_RATE := 30
const BIND_RANGE := 3.0
const INTERACT_RANGE := 2.4
const EXIT_RANGE := 2.6
const ATTACK_DUR := 18
const ATTACK_HIT := 7
const STEADY_DUR := 10
const FLEE_DUR := 12
const FLEE_COOLDOWN := 90
const FLINCH := 8
const REVIVE_TICKS := 50
const SEARCH_TICKS := 40
const USE_TICKS := 30
const PARRY_WINDOW := 7  # ticks before the hit frame
const IDLE_PRESSURE := 75  # a monster won't wait forever
const TIRED_AT := 200
const SICK_AT := 400
const EXPOSURE_CAP := 450
const SEEN_RANGE := 7.0
const KIN_SPEED := {"hedgehog": 5.6, "shrew": 6.6, "vole": 6.0, "toad": 5.2, "newt": 6.2}
## Homeland's response curve: Speed difference -> chance the monster sits out.
const REPLY_XS := [-4.0, -0.7, 0.7, 3.5]
const REPLY_YS := [0.4, 0.69, 0.71, 0.95]


# ---------------------------------------------------------------- setup

## Opens one map of the Vale, empty of Questers. The host's zone manager
## keeps it alive while anyone is in it; players come and go with enter()
## and leave(), each owning their own Questers.
static func create(v: Dictionary, map_id: String, seed: int) -> Dictionary:
	var def: Dictionary = ValeDef.MAPS[map_id]
	var z := {
		"tick": 0,
		"rng": Rng.create(seed),
		"vale": v,
		"map": map_id,
		"def": def,
		"creatures": {},
		"order": [],
		"gust": "calm",
		"talking": {},  # owner -> {npc, speaker}
		"camp": {},  # owner -> the camp spot they're sleeping at
		"scenes": {},  # owner -> the scene running for them (see Scene)
	}
	for t in def.things:
		if not Vale.holds(v, t.get("if", {})):
			continue
		var c := _thing_creature(v, t)
		z.creatures[c.id] = c
	return z


## A player's Questers arrive, standing at `at` (the map's default if null).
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
		events.append_array(Vale.set_flag(z.vale, z.def.seen))
	for trig in z.def.get("scenes", []):
		if trig.on != "enter" or ids.is_empty() or not Vale.holds(z.vale, trig.get("if", {})):
			continue
		if trig.has("once"):
			if Vale.flag(z.vale, trig.once):
				continue
			events.append_array(Vale.set_flag(z.vale, trig.once))
		events.append_array(Scene.start(z, owner, trig.scene, ids[0]))
		break
	return events


## A player's Questers leave the map. Returns their sheets as they stand.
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
	z.camp.erase(owner)
	z.scenes.erase(owner)
	return out


## The Questers this player owns in this zone.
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
	var c := {"id": t.id, "kind": "object", "name": t.get("name", ""), "pos": pos, "state": "idle", "cond": [], "thing": t}
	match t.kind:
		"monster":
			c = _monster(t.id, t.type, pos)
			c.thing = t
		"npc":
			c.kind = "npc"
			if t.has("aside_if") and Vale.flag(v, t.aside_if):
				c.state = "aside"
				c.pos = _v2(t.aside_pos)
		"obstacle":
			c.hp = int(t.hp)
			c.hpMax = int(t.hp)
			c.def = 0
	return c


static func _monster(id: String, type: String, pos: Vector2) -> Dictionary:
	var st: Dictionary = ValeDef.MONSTERS[type]
	return {
		"id": id, "kind": "monster", "type": type, "name": st.name, "pos": pos, "facing": Vector2(0, 1),
		"hp": st.hpMax, "hpMax": st.hpMax, "def": st.def, "spd": st.spd, "speed": st.speed,
		"state": "idle", "t": 0, "act": {}, "mode": "lurk", "home": pos, "cond": [],
		"target": "", "bound": [], "met": [], "idle": 0,
	}


static func _quester_from_sheet(s: Dictionary) -> Dictionary:
	var c := {
		"id": s.id, "kind": "quester", "name": s.name, "sheet": s.duplicate(true),
		"pos": Vector2.ZERO, "facing": Vector2(0, -1),
		"speed": KIN_SPEED.get(s.kin, 6.0), "wild": int(s.wild),
		"state": "idle", "t": 0, "act": {},
		"cond": s.conditions.duplicate(), "exposure": int(s.get("exposure", 0)), "expo_frac": 0.0,
		"foe": "", "unbind": 0, "steady": false, "parry": "", "owner": "",
	}
	Items.bag(c.sheet)
	Items.gear(c.sheet)
	derive(c)
	c.hp = clampi(int(s.get("hp", c.hpMax)), 1, int(c.hpMax))
	return c


## Works out a Quester's numbers from their sheet: abilities and skills,
## then their level's fixed gains, then what they wear. Call after a level
## or a change of gear; health rises with max health, never falls below 1.
static func derive(c: Dictionary) -> void:
	var s: Dictionary = c.sheet
	var g := Growth.gains_at(s, Growth.level(s))
	var base := maxi(QuesterRules.skill_rating(s, "fighter"), QuesterRules.skill_rating(s, "hunter"))
	var brawn: int = int(s.abilities.brawn)
	var old_max: int = int(c.get("hpMax", 0))
	c.hpMax = 12 + brawn * 4 + int(g.life) + int(Items.bonus(s, "life"))
	c.atk = base + int(g.atk) + int(Items.bonus(s, "atk"))
	var d := 2 + base + int(g.atk) + int(Items.bonus(s, "dmg"))
	c.dmg = [d, d + 2]
	c.def = brawn / 2 + int(g.def) + int(Items.bonus(s, "def"))
	c.spd = int(s.abilities.wits) * 2 + int(g.spd) + int(Items.bonus(s, "spd"))
	c.wildMax = int(s.wildMax) + int(g.wild)
	if old_max > 0 and c.has("hp"):
		c.hp = clampi(int(c.hp) + maxi(0, int(c.hpMax) - old_max), 1 if c.state != "downed" else 0, int(c.hpMax))


static func parry_window(c: Dictionary) -> int:
	return int(round(PARRY_WINDOW * (2 if c.steady else 1) * Items.bonus(c.sheet, "parry")))


# ---------------------------------------------------------------- queries

static func stats(m: Dictionary) -> Dictionary:
	return ValeDef.MONSTERS[m.type]


static func rating(c: Dictionary, what: String) -> int:
	var s: Dictionary = c.sheet
	return int(s.abilities[what]) if Resolve.is_ability(what) else QuesterRules.skill_rating(s, what)


static func has(c: Dictionary, cond: String) -> bool:
	return c.cond.has(cond)


static func max_hp(c: Dictionary) -> int:
	return int(c.hpMax * 0.75) if has(c, "hurt") else int(c.hpMax)


static func move_speed(c: Dictionary) -> float:
	var s: float = c.speed
	if has(c, "tired"):
		s *= 0.75
	return s


static func can_act(c: Dictionary) -> bool:
	return c.state == "idle"


static func bound(c: Dictionary) -> bool:
	return c.get("foe", "") != ""


static func alive(c: Dictionary) -> bool:
	return c.state not in ["gone", "flee"]


## Monsters that are awake and fighting.
static func hostiles(z: Dictionary) -> Array:
	return z.creatures.values().filter(func(c): return c.kind == "monster" and alive(c) and c.mode == "fight")


## The technique this Quester knows, from their best fighting-ish skill.
static func technique(c: Dictionary) -> Dictionary:
	var best := ""
	var best_r := 0
	for skill in ValeDef.TECHNIQUES:
		var r := rating(c, skill)
		if skill == "fighter" and r < 2:
			continue
		if r > best_r:
			best = skill
			best_r = r
	return ValeDef.TECHNIQUES.get(best, {})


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


static func _rater(c: Dictionary) -> Callable:
	return func(what: String) -> int: return rating(c, what)


## What E would do for this Quester right now: {id, prompt, ok}. Empty if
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
		if not t.has("thing") or t.kind == "monster" or t.state == "gone":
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
				it.prompt = t.thing.prompt
			"use":
				it.prompt = t.thing.prompt
				if not Vale.meets(z.vale, t.thing.get("needs", {}), _rater(c)):
					it.ok = false
					it.prompt = t.thing.get("refuse", "Not yet.")
		best = it
		best_d = d
	return best


## The exit this Quester is standing in, if any.
static func exit_at(z: Dictionary, pos: Vector2) -> Dictionary:
	for e in z.def.exits:
		if pos.distance_to(_v2(e.pos)) <= EXIT_RANGE:
			return e
	return {}


# ---------------------------------------------------------------- requests

## A client's request for one of its Questers. Returns events; a refused
## request returns a single {"t": "rejected", ...} event with the reason.
static func request(z: Dictionary, id: String, req: Dictionary) -> Array:
	var c = z.creatures.get(id)
	if c == null or c.kind != "quester":
		return [_no("no such Quester")]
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
			# Questers may only shuffle within the fight.
			if c.state in ["downed", "act", "brace", "hurt"]:
				return []
			var p := Vector2(req.x, req.z)
			if bound(c) and p.distance_to(z.creatures[c.foe].pos) > BIND_RANGE:
				return []
			c.pos = p
			if req.has("fx"):
				var f := Vector2(req.fx, req.fz)
				if f.length() > 0.01:
					c.facing = f.normalized()
			return []
		"attack":
			return _attack(z, c)
		"technique":
			return _technique(z, c)
		"guard":
			# One defend button: a parry while braced, otherwise steady yourself.
			if c.state == "brace":
				return _parry(z, c)
			if can_act(c) and bound(c):
				_start_act(c, {"kind": "steady", "dur": STEADY_DUR})
				return [{"t": "steady", "id": id}]
			return []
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
		"sleep":
			return _sleep(z, c.owner, req.get("choices", {}))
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
		"page", "skip":
			return []
	return [_no("unknown request %s" % req.type)]


# ---------------------------------------------------------------- items

const ITEM_TICKS := 18
const GIVE_RANGE := 3.0


## Using an item. In a fight it's a turn like any other (Homeland's
## UseItem state): it takes a moment, and the monster may answer it.
static func _use_item(z: Dictionary, c: Dictionary, item: String, target_id: String) -> Array:
	var it := Items.def(item)
	if it.get("kind", "") != "use" or not Items.bag(c.sheet).has(item):
		return []
	if not can_act(c):
		return []
	var t = z.creatures.get(target_id)
	if t == null or t.kind != "quester" or t.state == "downed" or c.pos.distance_to(t.pos) > 4.0:
		return [_no("Out of reach.")]
	if bound(c):
		_start_act(c, {"kind": "item", "item": item, "target": target_id, "dur": ITEM_TICKS})
		return [{"t": "acting", "id": c.id, "kind": "item", "item": item, "dur": ITEM_TICKS}]
	return _item_effect(z, c, item, t)


static func _item_effect(z: Dictionary, c: Dictionary, item: String, t: Dictionary) -> Array:
	if not Items.take(c.sheet, item):
		return []
	var it := Items.def(item)
	var events: Array = [{"t": "itemUsed", "id": c.id, "item": item, "name": it.name, "target": t.id}]
	if it.has("heal"):
		var amount := mini(int(it.heal), max_hp(t) - int(t.hp))
		t.hp = int(t.hp) + amount
		events.append({"t": "healed", "id": t.id, "by": c.id, "amount": amount, "hp": t.hp})
	if it.has("wild"):
		t.wild = mini(int(t.wildMax), int(t.wild) + int(it.wild))
	for cond in it.get("cure", []):
		if has(t, cond):
			t.cond.erase(cond)
			t.exposure = 0
			events.append({"t": "recovered", "id": t.id, "cond": cond})
	return events


static func _equip(z: Dictionary, c: Dictionary, item: String) -> Array:
	if bound(c):
		return [_no("Not in the middle of a fight!")]
	if not Items.equip(c.sheet, item):
		return []
	derive(c)
	return [{"t": "equipped", "id": c.id, "slot": Items.def(item).kind, "item": item, "name": Items.def(item).name}]


## Handing something to another Quester nearby: yours, or another player's.
static func _give(z: Dictionary, c: Dictionary, item: String, to: String) -> Array:
	var t = z.creatures.get(to)
	if t == null or t.kind != "quester" or t.id == c.id or c.pos.distance_to(t.pos) > GIVE_RANGE:
		return [_no("Nobody close enough to take it.")]
	if bound(c):
		return [_no("Not in the middle of a fight!")]
	if Items.bag(t.sheet).size() >= ValeDef.BAG_SIZE:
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


## Exp for everyone of this player's party standing here.
static func _award(z: Dictionary, qs: Array, amount: int, split := true) -> Array:
	var events: Array = []
	var each := Growth.share(amount, qs.size()) if split else amount
	for q in qs:
		var got := int(round(each * Items.bonus(q.sheet, "exp")))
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
			out.append_array(_award(z, mine(z, owner).map(func(id): return z.creatures[id]), ValeDef.INCIDENT_EXP, false))
	return out


static func _no(why: String) -> Dictionary:
	return {"t": "rejected", "why": why}


static func _start_act(c: Dictionary, act: Dictionary) -> void:
	c.state = "act"
	c.t = 0
	c.act = act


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
	return [{"t": "swing", "id": c.id, "hits": [ATTACK_HIT]}]


static func _technique(z: Dictionary, c: Dictionary) -> Array:
	if not can_act(c):
		return []
	var tech := technique(c)
	if tech.is_empty():
		return [_no("%s has no technique." % c.name)]
	if int(c.wild) <= 0:
		return [_no("%s is out of Wild." % c.name)]
	var act: Dictionary = tech.duplicate(true)
	act.kind = tech.id
	if tech.id == "mend":
		var hurt: Array = standing_party(z).filter(func(q): return q.hp < max_hp(q) and c.pos.distance_to(q.pos) <= 5.0)
		if hurt.is_empty():
			return [_no("Nobody nearby needs mending.")]
		hurt.sort_custom(func(a, b): return float(a.hp) / a.hpMax < float(b.hp) / b.hpMax)
		act.target = hurt[0].id
	else:
		var target = _attack_target(z, c)
		if target == null:
			return [_no("Nothing to use %s on." % tech.name)]
		act.target = target.id
	c.wild = int(c.wild) - 1
	_start_act(c, act)
	return [{"t": "technique", "id": c.id, "tech": tech.id, "name": tech.name, "target": act.target,
		"hits": act.get("hits", []), "beat": act.get("beat", []), "dur": act.dur}]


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


static func _interact(z: Dictionary, c: Dictionary, target_id: String) -> Array:
	var target = z.creatures.get(target_id)
	if target == null or not can_act(c):
		return []
	var it := interactable(z, c)
	if it.get("id", "") != target_id:
		return [_no("Too far away.")]
	if target.kind == "quester":
		if has(c, "angry"):
			return [_no("%s is too angry to help anyone up." % c.name)]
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
		"obstacle":
			# A trained eye (or a strong back) finds the way; anyone can hack at it.
			if not _meets_any(c, t.find):
				return [_no("%s %s" % [c.name, t.refuse])]
			var dur := SEARCH_TICKS if not t.find.has("brawn") else 60
			_start_act(c, {"kind": "search", "target": target_id, "dur": dur})
			return [{"t": "acting", "id": c.id, "kind": "search", "target": target_id, "dur": dur}]
		"use":
			match t.action:
				"sleep":
					z.camp[c.owner] = target_id
					return [{"t": "campOpen", "id": target_id, "name": t.name}]
				"board":
					return [{"t": "board"}]
				"warp":
					return _leave(z, c.owner, t.to, _v2(t.arrive), "lantern")
				"loot":
					var events: Array = [{"t": "looted", "id": c.id, "thing": target_id}]
					for item in t.items:
						events.append_array(_receive_item(z, c, item))
					events.append_array(_ops(z, c, [{"set": t.once}]))
					return events
				"read":
					var events: Array = [{"t": "say", "id": target_id, "name": t.name, "text": t.text}]
					events.append_array(_ops(z, c, t.get("ops", [])))
					return events
				"relight", "give":
					var dur := USE_TICKS
					if t.action == "relight":
						dur = maxi(30, 90 - 20 * rating(c, "lamplighter"))
					_start_act(c, {"kind": t.action, "target": target_id, "dur": dur})
					return [{"t": "acting", "id": c.id, "kind": t.action, "target": target_id, "dur": dur}]
	return []


static func _meets_any(c: Dictionary, needs: Dictionary) -> bool:
	for k in needs:
		if rating(c, k) >= int(needs[k]):
			return true
	return false


static func _start_talk(z: Dictionary, c: Dictionary, npc: Dictionary) -> Array:
	var v: Dictionary = z.vale
	for entry in ValeDef.TALKS[npc.thing.talk]:
		if not Vale.holds(v, entry.get("if", {})):
			continue
		if entry.has("once") and Vale.flag(v, entry.once):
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
	for entry in ValeDef.TALKS[npc.thing.talk]:
		for ch in entry.get("choices", []):
			if ch.id == choice_id:
				choice = ch
	if choice == null:
		return [_no("unknown choice")]
	var win := Vale.meets(z.vale, choice.get("needs", {}), _rater(c))
	var events: Array = [{"t": "talkResult", "npc": npc.id, "speaker": c.id, "win": win, "text": choice.win if win else choice.lose}]
	if win:
		z.talking.erase(c.owner)
	events.append_array(_ops(z, c, choice.get("win_ops" if win else "lose_ops", [])))
	return events


## Applies effects: the ones that touch this zone here, the rest via the Vale.
static func _ops(z: Dictionary, c: Dictionary, ops: Array) -> Array:
	var events: Array = []
	var story: Array = []
	var scene_ops: Array = []
	for op in ops:
		if op.has("cond"):
			events.append_array(_add_cond(c, op.cond))
		elif op.has("damage"):
			events.append_array(_damage(z, c, int(op.damage), z.talking.get(c.owner, {}).get("npc", "")))
		elif op.has("cure"):
			for q in mine(z, c.owner).map(func(id): return z.creatures[id]):
				if has(q, op.cure):
					q.cond.erase(op.cure)
					q.exposure = 0
					events.append({"t": "recovered", "id": q.id, "cond": op.cure})
		elif op.has("fight"):
			events.append_array(_turn_hostile(z, op.fight, c))
		elif op.has("give"):
			events.append_array(_receive_item(z, c, op.give))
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
				events.append({"t": "rejected", "why": "You've nothing worth selling."})
		elif op.has("scene"):
			scene_ops.append(op.scene)
		else:
			story.append(op)
	var told := Vale.apply(z.vale, story)
	events.append_array(told)
	events.append_array(_incident_exp(z, c.owner, told))
	events.append_array(_refresh(z))
	for sc in scene_ops:
		events.append_array(Scene.start(z, c.owner, sc, c.id))
	return events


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
	var v: Dictionary = z.vale
	var events: Array = []
	for c in z.creatures.values():
		if not c.has("thing") or c.state == "gone":
			continue
		var t: Dictionary = c.thing
		if c.kind == "npc" and t.has("aside_if") and c.state != "aside" and Vale.flag(v, t.aside_if):
			c.state = "aside"
			c.pos = _v2(t.aside_pos)
			events.append({"t": "aside", "id": c.id, "x": c.pos.x, "z": c.pos.y})
		if not Vale.holds(v, t.get("if", {})):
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


static func _travel(z: Dictionary, c: Dictionary) -> Array:
	var e := exit_at(z, c.pos)
	if e.is_empty():
		return []
	if not hostiles(z).filter(func(m): return m.bound.size() > 0).is_empty():
		return [_no("You can't leave in the middle of a fight!")]
	return _leave(z, c.owner, e.to, _v2(e.arrive), "walk")


## Asks the host to send this player's Questers on to another place. The
## host's zone manager does the moving (Zone.leave here, Zone.enter there).
static func _leave(z: Dictionary, owner: String, to: String, arrive: Vector2, how: String) -> Array:
	return [{"t": "travel", "owner": owner, "from": z.map, "to": to, "x": arrive.x, "z": arrive.y, "how": how, "name": ValeDef.MAPS[to].name}]


## A player turns in for the night: each Quester's pick at the fire. The day
## only turns when everyone in the world is asleep (the host decides).
static func _sleep(z: Dictionary, owner: String, choices: Dictionary) -> Array:
	if not z.camp.has(owner):
		return []
	var spot: Vector2 = z.creatures[z.camp[owner]].pos
	z.camp.erase(owner)
	var events: Array = []
	const CURES := {"rest": "tired", "tend": "hurt", "remedy": "sick", "calm": "angry"}
	for id in mine(z, owner):
		var c: Dictionary = z.creatures[id]
		var pick: String = choices.get(id, "rest")
		if CURES.has(pick) and has(c, CURES[pick]):
			c.cond.erase(CURES[pick])
			events.append({"t": "recovered", "id": id, "cond": CURES[pick]})
		elif pick == "journal":
			c.sheet.embers = int(c.sheet.embers) + 1
			events.append({"t": "ember", "id": id})
		c.state = "idle"
		c.hp = max_hp(c)
		c.wild = c.wildMax
		c.exposure = 0
	events.append({"t": "asleep", "owner": owner, "map": z.map, "x": spot.x, "z": spot.y + 1.5})
	return events


# ---------------------------------------------------------------- tick

static func tick(z: Dictionary) -> Array:
	var events: Array = []
	z.tick = int(z.tick) + 1
	events.append_array(_weather(z))
	events.append_array(Scene.tick(z))
	for c in z.creatures.values():
		match c.kind:
			"quester":
				events.append_array(_tick_quester(z, c))
			"monster":
				events.append_array(_tick_monster(z, c))
			"object":
				if c.thing.has("seen") and c.state != "gone" and not Vale.flag(z.vale, c.thing.seen):
					for q in standing_party(z):
						if q.pos.distance_to(c.pos) <= SEEN_RANGE:
							events.append_array(Vale.set_flag(z.vale, c.thing.seen))
							break
	if not z.order.is_empty() and standing_party(z).is_empty():
		events.append_array(_wipe(z))
	return events


static func _weather(z: Dictionary) -> Array:
	var w: Dictionary = z.def.get("weather", {})
	if w.get("kind", "") != "storm":
		return []
	var period := int(w.period)
	var gust_len := int(w.gust)
	# A Vale left dark too long gets stormier.
	if Vale.flag(z.vale, "stage2") and not Vale.flag(z.vale, "waystoneLit"):
		gust_len += 15
	var cycle := int(z.tick) % period
	var gust := "calm"
	if cycle >= period - gust_len:
		gust = "gust"
	elif cycle >= period - gust_len - int(w.warn):
		gust = "warn"
	if gust != z.gust:
		z.gust = gust
		return [{"t": "wind", "state": gust}]
	return []


static func _area(w: Dictionary) -> Rect2:
	var a: Array = w.area
	return Rect2(a[0], a[1], a[2], a[3])


static func in_weather(z: Dictionary, pos: Vector2) -> bool:
	var w: Dictionary = z.def.get("weather", {})
	return not w.is_empty() and _area(w).has_point(pos)


static func in_storm(z: Dictionary, pos: Vector2) -> bool:
	return z.def.get("weather", {}).get("kind", "") == "storm" and in_weather(z, pos)


static func sheltered(z: Dictionary, pos: Vector2) -> bool:
	var w: Dictionary = z.def.get("weather", {})
	for p in w.get("shelters", []):
		if pos.distance_to(_v2(p)) <= float(w.radius):
			return true
	return false


static func _tick_quester(z: Dictionary, c: Dictionary) -> Array:
	var events: Array = []
	# Weather wears you down; no roll, just exposure.
	if c.state != "downed":
		var before: int = c.exposure
		var w: Dictionary = z.def.get("weather", {})
		if in_weather(z, c.pos):
			if sheltered(z, c.pos):
				c.exposure = maxi(0, c.exposure - 3)
			else:
				var add := 0.0
				if w.kind == "storm":
					add = float(w.gust_rate) if z.gust == "gust" else float(w.rate)
				elif int(z.tick) % int(w.rate_every) == 0:
					add = 1.0
				# A wind charm slows exposure: carry the fraction over.
				c.expo_frac = float(c.get("expo_frac", 0.0)) + add * Items.bonus(c.sheet, "shelter")
				var whole := int(c.expo_frac)
				c.expo_frac -= whole
				c.exposure = mini(EXPOSURE_CAP, c.exposure + whole)
		elif int(z.tick) % 2 == 0:
			c.exposure = maxi(0, c.exposure - 1)
		if before < TIRED_AT and c.exposure >= TIRED_AT:
			events.append_array(_add_cond(c, "tired"))
		if before < SICK_AT and c.exposure >= SICK_AT:
			events.append_array(_add_cond(c, "sick"))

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
				events.append_array(_mend(z, c))
			if c.state == "act" and c.t >= int(act.dur):
				c.state = "idle"
				events.append_array(_finish_act(z, c))
	return events


static func _quester_hit(z: Dictionary, c: Dictionary, index: int) -> Array:
	var act: Dictionary = c.act
	var target = z.creatures.get(act.get("target", ""))
	if target == null or target.state in ["gone", "flee"] or int(target.get("hp", 0)) <= 0:
		return [{"t": "whiff", "id": c.id}] if index == 0 else []
	if target.pos != c.pos:
		c.facing = (target.pos - c.pos).normalized()
	var dmg := maxi(1, int(round(_roll(z, c.dmg) * float(act.get("scale", 1.0)))) - (1 if has(c, "sick") else 0))
	if target.kind == "object":
		return _damage(z, target, dmg, c.id)
	# One hidden d20 decides whether a combo connects; later hits follow it.
	if index == 0:
		var d20 := Rng.next_int(z.rng, 20) + 1
		var staggered: bool = target.state == "stagger"
		act.landed = act.get("sure", false) or staggered or (d20 != 1 and d20 + int(c.atk) >= 8 + int(target.def))
		act.crit = d20 == 20
	if not act.get("landed", false):
		return [{"t": "miss", "id": c.id, "target": target.id}] if index == 0 else []
	var crit: bool = act.get("crit", false) and index == 0
	return _damage(z, target, dmg * (2 if crit else 1), c.id, crit)


static func _mend(z: Dictionary, c: Dictionary) -> Array:
	var t = z.creatures.get(c.act.target)
	if t == null or t.state == "downed":
		return []
	var amount := mini(4 + 2 * rating(c, "healer"), max_hp(t) - int(t.hp))
	t.hp = int(t.hp) + amount
	return [{"t": "healed", "id": t.id, "by": c.id, "amount": amount, "hp": t.hp}]


static func _finish_act(z: Dictionary, c: Dictionary) -> Array:
	var act: Dictionary = c.act
	var events: Array = []
	match act.kind:
		"revive":
			var t: Dictionary = z.creatures[act.target]
			if t.state == "downed":
				t.state = "idle"
				t.hp = maxi(1, int(max_hp(t) * 0.4))
				events.append({"t": "revived", "id": t.id, "by": c.id})
				events.append_array(_add_cond(t, "hurt"))
		"search":
			var t: Dictionary = z.creatures[act.target]
			return _clear_obstacle(z, t, "%s %s" % [c.name, t.thing.find_text], c.owner)
		"relight":
			var events2: Array = [{"t": "waystoneLit", "id": c.id}]
			var ops: Array = [{"clear": "hasOil"}, {"set": "waystoneLit"}]
			var scene: String = z.creatures[act.target].thing.get("scene", "")
			if scene != "":
				ops.append({"scene": scene})
			events2.append_array(_ops(z, c, ops))
			return events2
		"item":
			var t = z.creatures.get(act.target)
			if t != null and t.state != "downed":
				events.append_array(_item_effect(z, c, act.item, t))
		"give":
			var t: Dictionary = z.creatures[act.target]
			var events2: Array = [{"t": "say", "id": t.id, "name": t.name, "text": t.thing.text}]
			events2.append_array(_ops(z, c, t.thing.get("ops", [])))
			return events2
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


## Homeland's response roll: does the monster answer this Quester's turn?
static func _respond(z: Dictionary, m: Dictionary, c: Dictionary, forced: bool) -> Array:
	if m.state != "idle" or c.state != "idle":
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
	var told := Vale.apply(z.vale, ops)
	events.append_array(told)
	events.append_array(_incident_exp(z, owner, told))
	return events


static func _add_cond(c: Dictionary, cond: String) -> Array:
	if has(c, cond):
		return []
	c.cond.append(cond)
	return [{"t": "condition", "id": c.id, "cond": cond}]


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


## Applies damage from `by` to `c`, handling downs, defeat and obstacles.
static func _damage(z: Dictionary, c: Dictionary, amount: int, by: String, crit := false, guarded := false) -> Array:
	var events: Array = []
	c.hp = maxi(0, int(c.hp) - amount)
	events.append({"t": "hit", "id": c.id, "by": by, "amount": amount, "crit": crit, "guarded": guarded, "hp": c.hp})
	match c.kind:
		"quester":
			if c.hp <= 0:
				c.state = "downed"
				c.act = {}
				_unbind(z, c)
				events.append({"t": "downed", "id": c.id})
			elif not guarded and c.state == "idle":
				c.state = "hurt"
				c.t = FLINCH
		"monster":
			var st := stats(c)
			if c.state != "flee" and c.hp <= int(c.hpMax * float(st.flee_at)):
				c.state = "flee"
				c.t = 0
				c.mode = "flee"
				for id in c.bound.duplicate():
					var q: Dictionary = z.creatures[id]
					_unbind(z, q)
					if q.state == "brace":
						q.state = "idle"
				events.append({"t": "flee", "id": c.id, "how": st.beaten})
				var ops: Array = [{"set": c.id + "Down"}]
				ops.append_array(st.get("defeat_ops", []))
				var told := Vale.apply(z.vale, ops)
				events.append_array(told)
				events.append_array(_spoils(z, c, by, told))
		"object":
			if c.thing.kind == "obstacle" and c.hp <= 0:
				var who: String = z.creatures[by].name if z.creatures.has(by) else "Someone"
				var owner: String = z.creatures[by].get("owner", "") if z.creatures.has(by) else ""
				events.append_array(_clear_obstacle(z, c, "%s %s" % [who, c.thing.hack_text], owner))
	return events


## A beaten foe: Exp for everyone who stood near the fight (split by the
## square root of how many), and maybe something it dropped.
static func _spoils(z: Dictionary, m: Dictionary, by: String, told: Array) -> Array:
	var st := stats(m)
	var events: Array = []
	var near: Array = standing_party(z).filter(func(q): return q.pos.distance_to(m.pos) <= 16.0)
	events.append_array(_award(z, near, int(st.get("exp", 0))))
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


static func _tick_monster(z: Dictionary, m: Dictionary) -> Array:
	var st: Dictionary = stats(m)
	var events: Array = []
	var dt := 1.0 / TICK_RATE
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

	var party := standing_party(z)
	if m.mode == "lurk":
		for q in party:
			if q.pos.distance_to(m.pos) <= float(st.aggro):
				m.mode = "fight"
				events.append({"t": "aggro", "id": m.id})
				break
		return events

	# Bind anyone who comes close: they're in the fight now.
	for q in party:
		if not bound(q) and int(q.unbind) <= int(z.tick) and q.pos.distance_to(m.pos) <= BIND_RANGE:
			q.foe = m.id
			m.bound.append(q.id)
			if m.target == "":
				m.target = q.id
			events.append({"t": "bound", "id": q.id, "foe": m.id})
	if m.bound.is_empty():
		var chase = _nearest(m.pos, party)
		if chase == null or m.pos.distance_to(chase.pos) > 14.0:
			if float(st.aggro) > 0.0:
				m.mode = "lurk"
				m.pos = m.home
				m.met.clear()
				events.append({"t": "settle", "id": m.id})
			return events
		var to: Vector2 = chase.pos - m.pos
		m.facing = to.normalized()
		if to.length() > 2.0:
			m.pos += m.facing * float(m.speed) * dt
			var b: Array = z.def.bounds
			m.pos.x = clampf(m.pos.x, b[0] + 1.0, b[0] + b[2] - 1.0)
			m.pos.y = clampf(m.pos.y, b[1] + 1.0, b[1] + b[3] - 1.0)
		return events
	# In a fight it only answers turns, but it won't wait forever on
	# someone just standing there.
	var target = z.creatures.get(m.target)
	if target != null:
		if target.pos != m.pos:
			m.facing = (target.pos - m.pos).normalized()
		if target.state == "idle":
			m.idle += 1
			if m.idle >= IDLE_PRESSURE:
				events.append_array(_monster_start(z, m, target))
		else:
			m.idle = 0
	return events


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
	if d20 + 5 < 10 + int(q.def):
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
	return events


## Everyone here down: nobody dies in the Vale. They wake at the inn, hurt.
static func _wipe(z: Dictionary) -> Array:
	var events: Array = [{"t": "wiped", "map": z.map}]
	for id in z.order:
		var c: Dictionary = z.creatures[id]
		_unbind(z, c)
		c.state = "idle"
		c.hp = maxi(1, int(max_hp(c) * 0.5))
		c.exposure = 0
		events.append_array(_add_cond(c, "hurt"))
		# Homeland's price for falling: Exp, and maybe a level with it.
		var lv := Growth.level(c.sheet)
		var loss := (Growth.exp_for(c.sheet, lv + 1) - Growth.exp_for(c.sheet, lv)) / 4
		if loss > 0:
			var evs := Growth.add_exp(c.sheet, c.id, -loss)
			if evs.any(func(e): return e.t == "levelDown"):
				derive(c)
			events.append_array(evs)
	for o in owners(z):
		events.append_array(_leave(z, o, "hollow", Vector2(-6.0, -1.0), "wake"))
	return events


## A player's sheets as they stand now (health, conditions, Wild, Embers).
static func sheets(z: Dictionary, owner: String) -> Array:
	var out: Array = []
	for id in mine(z, owner):
		var c: Dictionary = z.creatures[id]
		var s: Dictionary = c.sheet.duplicate(true)
		s.conditions = c.cond.duplicate()
		s.wild = c.wild
		s.hp = maxi(1, int(c.hp))
		s.exposure = c.exposure
		out.append(s)
	return out
