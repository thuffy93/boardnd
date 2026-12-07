class_name ZoneTests
extends RefCounted
## Headless checks for the zone simulation: fights, techniques, statuses,
## falling, and the things in the world.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_getting_close_binds()
	_attack_is_a_turn_and_its_target_is_answered()
	_others_are_answered_by_speed()
	_parry_timing()
	_steady_softens()
	_stats_come_from_class_and_level()
	_techniques_cost_pow()
	_support_techniques()
	_area_techniques_ripple()
	_statuses()
	_idle_pressure_and_flee()
	_falling_and_getting_up()
	_obstacles_are_cleared_by_hitting()
	_the_gatekeeper_listens_to_the_story()
	_the_altar_needs_oil_and_opens_the_lamps()
	_resting_and_hiring()
	_beaten_monsters_return_with_the_zone()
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


## A test party: a fighter, a scout and a mage, at `level`.
static func party(level := 1) -> Array:
	var out: Array = []
	for pair in [["f", "Fen", "fighter"], ["s", "Sky", "scout"], ["m", "Mo", "mage"]]:
		var s := WorldDef.new_character(pair[0], pair[1], pair[2])
		s.level = level
		s.exp = Growth.exp_for(s, level)
		out.append(s)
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


## Puts the hills skeleton in a fight with the fighter bound to it, the
## others far away.
func _fight(seed := 1, level := 1) -> Dictionary:
	var z := _zone("hills", seed, _world(level))
	var sk: Dictionary = z.creatures.bones1
	sk.mode = "fight"
	for id in ["s", "m"]:
		_place(z, id, Vector2(15, 0))
	_place(z, "f", sk.pos + Vector2(0, 1.5))
	_ticks(z, 1)
	return z


## Runs until the skeleton winds up on someone; returns that windup event.
func _until_windup(z: Dictionary, limit := 200) -> Dictionary:
	for i in limit:
		for e in Zone.tick(z):
			if e.t == "windup":
				return e
	return {}


func _getting_close_binds() -> void:
	var z := _fight()
	var f: Dictionary = z.creatures.f
	_check.call(Zone.bound(f) and f.foe == "bones1", "coming within reach binds you into the fight")
	_check.call(z.creatures.bones1.target == "f", "the first one bound becomes its target")
	Zone.request(z, "f", {"type": "move", "x": 0.0, "z": 0.0})
	_check.call(f.pos.distance_to(z.creatures.bones1.pos) <= Zone.BIND_RANGE, "a bound character can't just walk off")


func _attack_is_a_turn_and_its_target_is_answered() -> void:
	var z := _fight()
	var ev := Zone.request(z, "f", {"type": "attack"})
	_check.call(_has(ev, "swing"), "attack starts a swing")
	var before := _ticks(z, Zone.ATTACK_HIT - 1)
	_check.call(not _has(before, "hit", {"by": "f"}) and not _has(before, "miss"), "nothing lands before the hit frame")
	var rest := _ticks(z, Zone.ATTACK_DUR - Zone.ATTACK_HIT + 1)
	_check.call(_has(rest, "windup", {"target": "f"}), "its target's every turn is answered")
	_check.call(z.creatures.f.state == "brace", "while it winds up, you brace")


func _others_are_answered_by_speed() -> void:
	_check.call(Zone.reply_chance(12, 9) < Zone.reply_chance(9, 9) and Zone.reply_chance(9, 9) < Zone.reply_chance(6, 9),
		"the quicker you are, the less often it answers you")
	var answered := 0
	var asked := 0
	for seed in range(1, 80):
		var z := _fight(seed)
		_place(z, "s", z.creatures.bones1.pos + Vector2(1.2, 1.0))
		_ticks(z, 1)
		z.creatures.bones1.met.append("s")  # not a first meeting
		Zone.request(z, "s", {"type": "attack"})
		var ev := _ticks(z, Zone.ATTACK_DUR + 1)
		asked += 1
		if _has(ev, "windup", {"target": "s"}):
			answered += 1
			_check.call(z.creatures.bones1.target == "s", "answering someone new makes them its target")
	_check.call(answered > 0 and answered < asked / 2, "the quick scout is only sometimes answered (%d/%d)" % [answered, asked])


func _parry_timing() -> void:
	var z := _fight(3)
	var w := _until_windup(z)
	var sk: Dictionary = z.creatures.bones1
	_ticks(z, int(w.ticks) - sk.t - 3)
	Zone.request(z, "f", {"type": "guard"})
	var ev := _ticks(z, 4)
	_check.call(_has(ev, "parry", {"id": "f"}) and not _has(ev, "hit", {"id": "f"}), "a guard in the window parries")
	_check.call(sk.state == "stagger" and sk.hp < sk.hpMax, "a parry staggers it and lands a riposte")
	z = _fight(3)
	w = _until_windup(z)
	Zone.request(z, "f", {"type": "guard"})
	Zone.request(z, "f", {"type": "guard"})  # no second chance
	ev = _ticks(z, int(w.ticks) + 1)
	_check.call(not _has(ev, "parry"), "pressing early doesn't parry, and mashing doesn't help")


func _steady_softens() -> void:
	var z := _fight()
	var f: Dictionary = z.creatures.f
	Zone.request(z, "f", {"type": "guard"})
	_check.call(f.state == "act" and f.act.kind == "steady", "guard on your own turn steadies you")
	_ticks(z, Zone.STEADY_DUR)
	_check.call(f.steady, "steady holds until the next blow")


func _stats_come_from_class_and_level() -> void:
	var z := _zone("town", 1, _world(1))
	var f: Dictionary = z.creatures.f
	var m: Dictionary = z.creatures.m
	_check.call(f.hpMax > m.hpMax and m.powMax > f.powMax and m.wisdom > f.wisdom and f.power > m.power,
		"a fighter has the Life and Power, a mage the POW and Wisdom")
	_check.call(z.creatures.s.spd > f.spd, "a scout is quick")
	var z5 := _zone("town", 1, _world(5))
	_check.call(z5.creatures.f.hpMax > f.hpMax and z5.creatures.f.power > f.power, "levels add the class's fixed growth")
	_check.call(m.techs == ["heal", "fire"] and z5.creatures.m.techs.has("raise") and not m.techs.has("raise"),
		"techniques are learned at set levels")
	Items.add(f.sheet, "blade")
	Zone.request(z, "f", {"type": "equip", "item": "blade"})
	_check.call(int(f.power) == int(Growth.stats(f.sheet).power) + 4, "a weapon adds Power")


func _techniques_cost_pow() -> void:
	var z := _fight()
	var f: Dictionary = z.creatures.f
	var pow0: int = f.pow
	var ev := Zone.request(z, "f", {"type": "technique", "tech": "double"})
	_check.call(_has(ev, "technique", {"tech": "double"}) and f.pow == pow0 - 4, "a technique costs its POW")
	_ticks(z, 13)
	ev = Zone.request(z, "f", {"type": "attack"})
	_check.call(_has(ev, "beat") and f.act.hits.size() == 3, "pressing on the beat adds a finisher")
	z = _fight()
	z.creatures.f.pow = 1
	ev = Zone.request(z, "f", {"type": "technique", "tech": "double"})
	_check.call(_has(ev, "rejected") and z.creatures.f.state == "idle", "not enough POW, no technique")
	ev = Zone.request(z, "f", {"type": "technique", "tech": "fire"})
	_check.call(_has(ev, "rejected"), "you can only use what your class has learned")
	# A spell always lands, and its damage comes from Wisdom.
	z = _fight()
	_place(z, "m", z.creatures.bones1.pos + Vector2(-1.2, 1.0))
	_ticks(z, 1)
	Zone.request(z, "m", {"type": "technique", "tech": "fire"})
	ev = _ticks(z, 30)
	_check.call(_has(ev, "hit", {"id": "bones1", "by": "m"}), "Fire always lands")
	# POW comes back slowly out of a fight.
	z = _zone("town")
	var m: Dictionary = z.creatures.m
	m.pow = 0
	_ticks(z, WorldDef.POW_REGEN_EVERY * 3)
	_check.call(m.pow == 3, "POW comes back out of a fight")


func _support_techniques() -> void:
	var z := _zone("town")
	z.creatures.f.hp = 5
	_place(z, "m", z.creatures.f.pos + Vector2(1, 0))
	Zone.request(z, "m", {"type": "technique", "tech": "heal"})
	var ev := _ticks(z, 40)
	_check.call(_has(ev, "healed", {"id": "f"}) and z.creatures.f.hp > 5, "Heal finds the most hurt friend")
	z = _zone("town", 1, _world(4))
	Zone._damage(z, z.creatures.s, 999, "x")
	_place(z, "m", z.creatures.s.pos + Vector2(1, 0))
	Zone.request(z, "m", {"type": "technique", "tech": "raise"})
	ev = _ticks(z, 50)
	_check.call(_has(ev, "revived", {"id": "s"}) and z.creatures.s.state == "idle", "Raise gets a fallen friend up")


func _area_techniques_ripple() -> void:
	var z := _zone("hills", 1, _world(5))
	var a: Dictionary = z.creatures.bones1
	var b := Zone._monster("extra", "minion", a.pos + Vector2(2, 0))
	z.creatures.extra = b
	a.mode = "fight"
	b.mode = "fight"
	_place(z, "f", a.pos + Vector2(0, 1.5))
	_ticks(z, 1)
	Zone.request(z, "f", {"type": "technique", "tech": "sweep"})
	var ev := _ticks(z, 28)
	var landed := _has(ev, "hit", {"id": "bones1", "by": "f"})
	_check.call(not landed or _has(ev, "hit", {"id": "extra", "by": "f"}), "an area technique hits every foe near its target")


func _statuses() -> void:
	# Poison bites on its beat and wears off.
	var z := _zone("town")
	var f: Dictionary = z.creatures.f
	var ev := Zone._add_status(z, f, "poison")
	_check.call(_has(ev, "status", {"id": "f", "status": "poison"}), "a status takes hold")
	var hp0: int = f.hp
	ev = _ticks(z, 60)
	_check.call(f.hp < hp0 and _has(ev, "hit", {"by": "poison"}), "poison bites")
	ev = _ticks(z, int(WorldDef.STATUSES.poison.dur))
	_check.call(_has(ev, "recovered", {"id": "f", "status": "poison"}) and not Zone.has(f, "poison"), "statuses wear off")
	# Sleep: no turns until a blow wakes you.
	Zone._add_status(z, f, "sleep")
	_check.call(not Zone.can_act(f) and Zone.move_speed(f) == 0.0, "asleep, you can't act or move")
	ev = Zone._damage(z, f, 1, "x")
	_check.call(_has(ev, "recovered", {"status": "sleep"}) and not Zone.held(f), "a blow wakes a sleeper")
	f.state = "idle"
	# Silence stops techniques; a ward keeps a status off; an antidote cures.
	Zone._add_status(z, f, "silence")
	ev = Zone.request(z, "f", {"type": "technique", "tech": "double"})
	_check.call(_has(ev, "rejected"), "silenced, no techniques")
	Items.add(f.sheet, "ward")
	Zone.request(z, "f", {"type": "equip", "item": "ward"})
	ev = Zone._add_status(z, f, "poison")
	_check.call(_has(ev, "warded") and not Zone.has(f, "poison"), "a ward keeps poison off")
	var s: Dictionary = z.creatures.s
	Zone._add_status(z, s, "poison")
	Items.add(s.sheet, "antidote")
	Zone.request(z, "s", {"type": "use_item", "item": "antidote", "target": "s"})
	_check.call(not Zone.has(s, "poison"), "an antidote cures poison")
	# Lull puts a foe to sleep: it can't answer.
	var won := false
	for seed in range(1, 20):
		z = _fight(seed, 4)
		_place(z, "s", z.creatures.bones1.pos + Vector2(1.2, 1.0))
		_ticks(z, 1)
		Zone.request(z, "s", {"type": "technique", "tech": "lull"})
		ev = _ticks(z, 20)
		if _has(ev, "status", {"id": "bones1", "status": "sleep"}):
			Zone.request(z, "f", {"type": "attack"})
			z.creatures.bones1.hp = 9999
			ev = _ticks(z, 6)
			won = not _has(ev, "windup") and Zone.held(z.creatures.bones1)
			break
	_check.call(won, "a sleeping foe can't answer")


func _idle_pressure_and_flee() -> void:
	var z := _fight()
	var ev := _ticks(z, Zone.IDLE_PRESSURE + 2)
	_check.call(_has(ev, "windup", {"target": "f"}), "standing still in a fight gets you hit anyway")
	var fled := false
	for seed in range(1, 40):
		z = _fight(seed)
		Zone.request(z, "f", {"type": "flee"})
		ev = _ticks(z, Zone.FLEE_DUR)
		if _has(ev, "fled", {"id": "f"}):
			fled = not Zone.bound(z.creatures.f)
			break
	_check.call(fled, "fleeing can get you out of a fight")


func _falling_and_getting_up() -> void:
	var z := _zone("hills", 1, _world(3))
	_calm(z)
	var s: Dictionary = z.creatures.s
	var ev := Zone._damage(z, s, 999, "bones1", false)
	_check.call(_has(ev, "downed", {"id": "s"}) and s.state == "downed", "0 Life and you fall")
	_place(z, "s", Vector2(10, -10))
	_place(z, "f", Vector2(10.5, -10))
	var exp0 := Growth.exp_of(s.sheet)
	ev = Zone.request(z, "f", {"type": "interact", "target": "s"})
	_check.call(_has(ev, "acting", {"kind": "revive"}), "standing beside a fallen friend starts a hand up")
	ev = _ticks(z, Zone.REVIVE_TICKS)
	_check.call(_has(ev, "revived", {"id": "s"}) and Growth.exp_of(s.sheet) < exp0, "a hand up costs the fallen some Exp")
	Zone._damage(z, s, 999, "x")
	Items.add(z.creatures.f.sheet, "revivestone")
	ev = Zone.request(z, "f", {"type": "use_item", "item": "revivestone", "target": "s"})
	_check.call(_has(ev, "revived", {"id": "s"}) and s.hp == int(s.hpMax * 0.5), "a revive stone gets them up at half Life")


func _obstacles_are_cleared_by_hitting() -> void:
	var z := _zone("road")
	_calm(z)
	var at: Vector2 = z.creatures.thicket.pos
	_place(z, "f", at + Vector2(0, 1.5))
	var it := Zone.interactable(z, z.creatures.f)
	_check.call(it.id == "thicket" and not it.ok, "an obstacle isn't used with E")
	var ev := Zone.request(z, "f", {"type": "attack"})
	ev.append_array(_ticks(z, Zone.ATTACK_DUR))
	_check.call(_has(ev, "hit", {"id": "thicket"}), "attacking it chips away at it")
	ev = Zone._damage(z, z.creatures.thicket, 999, "f", false)
	_check.call(_has(ev, "cleared") and WorldState.flag(z.world, "thicketCut"), "until it's cleared")
	z = _open(z.world, "road", 2)
	_check.call(not z.creatures.has("thicket"), "and it stays cleared when you come back")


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
	me.hp = 3
	me.pow = 0
	Zone._add_status(z, me, "poison")
	_place(z, "hero", z.creatures.healer.pos + Vector2(0, 1.2))
	ev = Zone.request(z, "hero", {"type": "interact", "target": "healer"})
	_check.call(_has(ev, "rested") and me.hp == me.hpMax and me.pow == me.powMax and me.status.is_empty(),
		"resting at the healer restores everything")


func _beaten_monsters_return_with_the_zone() -> void:
	var z := _zone("hills")
	var sk: Dictionary = z.creatures.bones1
	sk.mode = "fight"
	_place(z, "f", sk.pos + Vector2(0, 3))
	var ev := Zone._damage(z, sk, 200, "f", false)
	_check.call(_has(ev, "flee", {"how": "collapse"}), "a beaten skeleton collapses")
	_check.call(_has(ev, "purse", {"owner": "host"}), "and drops coin for the party")
	ev = _ticks(z, 60)
	_check.call(_has(ev, "gone"), "and lies still")
	_check.call(_open(z.world, "hills", 2).creatures.has("bones1"), "when the zone opens again, it's back")


func _wipe_sends_you_home_poorer() -> void:
	var z := _zone("hills")
	var bol0 := WorldState.bol(z.world, "host")
	for id in z.order:
		Zone._damage(z, z.creatures[id], 999, "bones1", false)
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
	var ev := Zone._damage(z, mob, 5, "f")
	_check.call(_has(ev, "aggro", {"id": "mob", "why": "hurt"}) and mob.mode == "fight", "hit it and it fights")


func _runners_run() -> void:
	var z := _arena("skulker")
	var mob: Dictionary = z.creatures.mob
	_place(z, "f", mob.pos + Vector2(5, 0))
	_ticks(z, 30)
	_check.call(mob.mode == "run" and mob.pos.distance_to(z.creatures.f.pos) > 7.0, "a runner keeps away")
	_place(z, "f", mob.pos + Vector2(1.5, 0))
	var ev := _ticks(z, 2)
	_check.call(_has(ev, "aggro", {"why": "cornered"}) and _has(ev, "bound", {"id": "f", "foe": "mob"}), "caught, it has to fight")


func _allies_answer_a_call() -> void:
	var z := _arena("minion")
	z.creatures.pal = Zone._monster("pal", "caller", Vector2(-4, -10))
	z.creatures.far = Zone._monster("far", "minion", Vector2(10, -16))
	var ev := Zone._damage(z, z.creatures.mob, 3, "f")
	_check.call(_has(ev, "callAllies", {"id": "mob"}) and z.creatures.pal.mode == "fight", "a monster in a fight calls its allies in")
	_check.call(z.creatures.far.mode != "fight", "only the ones within earshot")
	var lurk := _arena("skeleton")
	lurk.creatures.pal = Zone._monster("pal", "minion", Vector2(-8, -10))
	ev = Zone._damage(lurk, lurk.creatures.mob, 3, "f")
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
