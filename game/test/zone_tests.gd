class_name ZoneTests
extends RefCounted
## Headless checks for the zone simulation and the persistent Vale.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_getting_close_binds()
	_attack_is_a_turn_and_its_target_is_answered()
	_others_are_answered_by_speed()
	_parry_timing()
	_steady_softens()
	_techniques()
	_idle_pressure_and_flee()
	_downed_and_revived()
	_storm_exposure_and_shelter()
	_bramble_needs_a_scout_or_a_blade()
	_gravel_listens_to_the_right_speaker()
	_waystone_needs_oil()
	_beaten_bones_lie_down_for_the_day()
	_wipe_wakes_the_party_at_home()
	_same_seed_same_story()
	ValeTests.new().run(check)
	NetTests.new().run(check)
	EngineTests.new().run(check)


func _vale() -> Dictionary:
	return Vale.create(1, Json.load_file("res://content/sample_party.json"))

## Opens a map with the host player's party in it.
func _open(v: Dictionary, map: String, seed := 1, at: Variant = null) -> Dictionary:
	var z := Zone.create(v, map, seed)
	Zone.enter(z, v.accounts.host.sheets, "host", at)
	z.scenes.clear()  # scenes are tested on their own
	return z



func _zone(map := "barrows", seed := 1, v: Dictionary = {}) -> Dictionary:
	return _open(v if not v.is_empty() else _vale(), map, seed)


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


## Puts the barrow bones in a fight with Bramm bound to it, the others far away.
func _fight(seed := 1) -> Dictionary:
	var z := _zone("barrows", seed)
	var bones: Dictionary = z.creatures.bones1
	bones.mode = "fight"
	for id in ["pip", "sorrel"]:
		_place(z, id, Vector2(15, 0))
	_place(z, "bramm", bones.pos + Vector2(0, 1.5))
	_ticks(z, 1)
	return z


## Runs until the bones winds up on someone; returns that windup event.
func _until_windup(z: Dictionary, limit := 200) -> Dictionary:
	for i in limit:
		for e in Zone.tick(z):
			if e.t == "windup":
				return e
	return {}


func _getting_close_binds() -> void:
	var z := _fight()
	var bramm: Dictionary = z.creatures.bramm
	_check.call(Zone.bound(bramm) and bramm.foe == "bones1", "coming within reach binds you into the fight")
	_check.call(z.creatures.bones1.target == "bramm", "the first one bound becomes its target")
	Zone.request(z, "bramm", {"type": "move", "x": 0.0, "z": 0.0})
	_check.call(bramm.pos.distance_to(z.creatures.bones1.pos) <= Zone.BIND_RANGE, "a bound Quester can't just walk off")


func _attack_is_a_turn_and_its_target_is_answered() -> void:
	var z := _fight()
	var ev := Zone.request(z, "bramm", {"type": "attack"})
	_check.call(_has(ev, "swing"), "attack starts a swing")
	var before := _ticks(z, Zone.ATTACK_HIT - 1)
	_check.call(not _has(before, "hit", {"by": "bramm"}) and not _has(before, "miss"), "nothing lands before the hit frame")
	var rest := _ticks(z, Zone.ATTACK_DUR - Zone.ATTACK_HIT + 1)
	_check.call(_has(rest, "windup", {"target": "bramm"}), "its target's every turn is answered")
	_check.call(z.creatures.bramm.state == "brace", "while it winds up, you brace")


func _others_are_answered_by_speed() -> void:
	_check.call(Zone.reply_chance(8, 6) < Zone.reply_chance(6, 6) and Zone.reply_chance(6, 6) < Zone.reply_chance(4, 6),
		"the quicker you are, the less often it answers you")
	var answered := 0
	var asked := 0
	for seed in range(1, 80):
		var z := _fight(seed)
		_place(z, "pip", z.creatures.bones1.pos + Vector2(1.2, 1.0))
		_ticks(z, 1)
		z.creatures.bones1.met.append("pip")  # not a first meeting
		Zone.request(z, "pip", {"type": "attack"})
		var ev := _ticks(z, Zone.ATTACK_DUR + 1)
		asked += 1
		if _has(ev, "windup", {"target": "pip"}):
			answered += 1
			_check.call(z.creatures.bones1.target == "pip", "answering someone new makes them its target")
	_check.call(answered > 0 and answered < asked / 2, "quick Pip is only sometimes answered (%d/%d)" % [answered, asked])


func _parry_timing() -> void:
	# In the window: no damage, the bones reels.
	var z := _fight(3)
	var w := _until_windup(z)
	var bones: Dictionary = z.creatures.bones1
	_ticks(z, int(w.ticks) - bones.t - 3)
	Zone.request(z, "bramm", {"type": "guard"})
	var ev := _ticks(z, 4)
	_check.call(_has(ev, "parry", {"id": "bramm"}) and not _has(ev, "hit", {"id": "bramm"}), "a guard in the window parries")
	_check.call(bones.state == "stagger" and bones.hp < bones.hpMax, "a parry staggers it and lands a riposte")
	# Too early: only a block (or nothing, against a leap).
	z = _fight(3)
	w = _until_windup(z)
	Zone.request(z, "bramm", {"type": "guard"})
	Zone.request(z, "bramm", {"type": "guard"})  # no second chance
	ev = _ticks(z, int(w.ticks) + 1)
	_check.call(not _has(ev, "parry"), "pressing early doesn't parry, and mashing doesn't help")


func _steady_softens() -> void:
	var z := _fight()
	var bramm: Dictionary = z.creatures.bramm
	Zone.request(z, "bramm", {"type": "guard"})
	_check.call(bramm.state == "act" and bramm.act.kind == "steady", "guard on your own turn steadies you")
	_ticks(z, Zone.STEADY_DUR)
	_check.call(bramm.steady, "steady holds until the next blow")


func _techniques() -> void:
	var z := _fight()
	var bramm: Dictionary = z.creatures.bramm
	_check.call(Zone.technique(bramm).id == "double", "Bramm the fighter knows Double Strike")
	_check.call(Zone.technique(z.creatures.pip).id == "feint", "Pip the scout knows Feint")
	_check.call(Zone.technique(z.creatures.sorrel).id == "mend", "Sorrel the healer knows Mend")
	var ev := Zone.request(z, "bramm", {"type": "technique"})
	_check.call(_has(ev, "technique", {"tech": "double"}) and bramm.wild == 2, "a technique costs a Wild")
	_ticks(z, 13)
	ev = Zone.request(z, "bramm", {"type": "attack"})
	_check.call(_has(ev, "beat") and bramm.act.hits.size() == 3, "pressing on the beat adds a finisher")
	# Feint is never answered.
	z = _fight()
	_place(z, "pip", z.creatures.bones1.pos + Vector2(1.0, 1.0))
	_ticks(z, 1)
	z.creatures.bones1.target = "pip"
	Zone.request(z, "pip", {"type": "technique"})
	ev = _ticks(z, 20)
	_check.call(not _has(ev, "windup"), "a feint leaves it no opening to answer")
	# Mend heals the most hurt friend nearby.
	z = _zone()
	_calm(z)
	z.creatures.bramm.hp = 5
	_place(z, "sorrel", z.creatures.bramm.pos + Vector2(1, 0))
	Zone.request(z, "sorrel", {"type": "technique"})
	ev = _ticks(z, 40)
	_check.call(_has(ev, "healed", {"id": "bramm"}) and z.creatures.bramm.hp > 5, "Mend heals the most hurt friend")


func _idle_pressure_and_flee() -> void:
	var z := _fight()
	var ev := _ticks(z, Zone.IDLE_PRESSURE + 2)
	_check.call(_has(ev, "windup", {"target": "bramm"}), "standing still in a fight gets you bitten anyway")
	var fled := false
	for seed in range(1, 40):
		z = _fight(seed)
		Zone.request(z, "bramm", {"type": "flee"})
		ev = _ticks(z, Zone.FLEE_DUR)
		if _has(ev, "fled", {"id": "bramm"}):
			fled = not Zone.bound(z.creatures.bramm)
			break
	_check.call(fled, "fleeing can get you out of a fight")


func _downed_and_revived() -> void:
	var z := _zone("barrows")
	_calm(z)
	var pip: Dictionary = z.creatures.pip
	var ev := Zone._damage(z, pip, 999, "bones1", false)
	_check.call(_has(ev, "downed", {"id": "pip"}) and pip.state == "downed", "0 HP downs a Quester")
	_place(z, "pip", Vector2(10, -10))
	_place(z, "sorrel", Vector2(10.5, -10))
	ev = Zone.request(z, "sorrel", {"type": "interact", "target": "pip"})
	_check.call(_has(ev, "acting", {"kind": "revive"}), "standing beside a downed friend starts a revive")
	ev = _ticks(z, Zone.REVIVE_TICKS)
	_check.call(_has(ev, "revived", {"id": "pip"}) and pip.cond.has("hurt"), "revived Questers get back up Hurt")


func _storm_exposure_and_shelter() -> void:
	var z := _zone("road")
	_calm(z)
	var w: Dictionary = z.def.weather
	_place(z, "bramm", Vector2(0, -27))  # mid-storm, in the open
	_place(z, "pip", Zone._v2(w.shelters[1]))  # in a tent
	_place(z, "sorrel", Vector2(0, 0))  # by the gate
	var ev := _ticks(z, 240)
	_check.call(_has(ev, "condition", {"id": "bramm", "cond": "tired"}), "standing in the storm wears you down: Tired")
	_check.call(not _has(ev, "condition", {"id": "pip"}), "shelter keeps you safe")
	_check.call(not _has(ev, "condition", {"id": "sorrel"}), "no weather outside the storm")
	_check.call(_has(ev, "wind", {"state": "warn"}) and _has(ev, "wind", {"state": "gust"}), "gusts are announced before they hit")


func _bramble_needs_a_scout_or_a_blade() -> void:
	var z := _zone("road")
	var at: Vector2 = z.creatures.bramble.pos
	_place(z, "bramm", at + Vector2(0, 1.5))
	_place(z, "pip", at + Vector2(0.5, 1.5))
	var ev := Zone.request(z, "bramm", {"type": "interact", "target": "bramble"})
	_check.call(_has(ev, "rejected"), "Bramm can't find a way through")
	ev = Zone.request(z, "pip", {"type": "interact", "target": "bramble"})
	ev.append_array(_ticks(z, Zone.SEARCH_TICKS))
	_check.call(_has(ev, "cleared") and Vale.flag(z.vale, "brambleOpen"), "Pip the scout finds the gap")
	z = _zone("road")
	ev = Zone._damage(z, z.creatures.bramble, 999, "bramm", false)
	_check.call(_has(ev, "cleared") and Vale.flag(z.vale, "brambleOpen"), "or you hack through")
	z = _open(z.vale, "road", 2)
	_check.call(not z.creatures.has("bramble"), "and it stays open when you come back")


func _gravel_listens_to_the_right_speaker() -> void:
	var z := _zone("road")
	var g: Dictionary = z.creatures.gravel
	_place(z, "bramm", g.pos + Vector2(0, 2))
	_place(z, "sorrel", g.pos + Vector2(0.5, 2))
	var ev := Zone.request(z, "bramm", {"type": "interact", "target": "gravel"})
	_check.call(_has(ev, "dialogue"), "talking to Gravel opens a conversation")
	ev = Zone.request(z, "bramm", {"type": "talk", "choice": "flatter"})
	_check.call(_has(ev, "talkResult", {"win": false}) and z.creatures.bramm.cond.has("angry"), "Bramm can't flatter; it backfires")
	ev = Zone.request(z, "sorrel", {"type": "talk", "choice": "fever"})
	_check.call(_has(ev, "talkResult", {"win": true}) and Vale.flag(z.vale, "hasOil"), "Sorrel's heart wins Gravel over")
	_check.call(_has(ev, "aside", {"id": "gravel"}) and g.state == "aside", "and he steps off the bridge")
	_check.call(_has(ev, "step", {"incident": "dark_road"}), "lamp oil is a step on the Dark Road")


func _waystone_needs_oil() -> void:
	var z := _zone("rise")
	var at: Vector2 = z.creatures.waystone.pos
	_place(z, "pip", at + Vector2(0, 1.5))
	var ev := Zone.request(z, "pip", {"type": "interact", "target": "waystone"})
	_check.call(_has(ev, "rejected"), "no oil, no light")
	Vale.set_flag(z.vale, "hasOil")
	ev = Zone.request(z, "pip", {"type": "interact", "target": "waystone"})
	ev.append_array(_ticks(z, 90))
	_check.call(_has(ev, "waystoneLit") and Vale.flag(z.vale, "waystoneLit"), "with oil, the waystone relights")
	_check.call(_has(ev, "incident", {"incident": "dark_road", "state": "done"}), "and the Dark Road is done")
	_check.call(not Vale.flag(z.vale, "hasOil"), "the oil is used up")
	z = _open(z.vale, "rise", 3)
	_place(z, "pip", z.creatures.camp.pos)
	ev = Zone.request(z, "pip", {"type": "interact", "target": "camp"})
	_check.call(_has(ev, "campOpen"), "a lit Waystone is somewhere to camp")
	ev = Zone.request(z, "pip", {"type": "sleep", "choices": {"pip": "journal"}})
	_check.call(_has(ev, "ember", {"id": "pip"}) and _has(ev, "asleep", {"owner": "host", "map": "rise"}), "you turn in for the night (a journal earns an Ember)")
	_place(z, "pip", z.creatures.waywarp.pos + Vector2(0, 1))
	ev = Zone.request(z, "pip", {"type": "interact", "target": "waywarp"})
	_check.call(_has(ev, "travel", {"to": "hollow", "how": "lantern"}), "a lit Waystone carries you home by lantern-light")


func _beaten_bones_lie_down_for_the_day() -> void:
	var z := _zone("barrows")
	var bones: Dictionary = z.creatures.bones1
	bones.mode = "fight"
	var ev := Zone._damage(z, bones, 200, "bramm", false)
	_check.call(_has(ev, "flee", {"how": "collapse"}), "beaten bones collapse")
	ev = _ticks(z, 60)
	_check.call(_has(ev, "gone"), "and lie still")
	var v: Dictionary = z.vale
	_check.call(not _open(v, "barrows", 2).creatures.has("bones1"), "they stay down for the rest of the day")
	Vale.new_day(v)
	_check.call(_open(v, "barrows", 3).creatures.has("bones1"), "but rise again the next day while the barrow is unquiet")


func _wipe_wakes_the_party_at_home() -> void:
	var z := _zone("barrows")
	for id in z.order:
		Zone._damage(z, z.creatures[id], 999, "bones1", false)
	var ev := _ticks(z, 1)
	_check.call(_has(ev, "wiped"), "a downed party is a wipe")
	_check.call(Zone.standing_party(z).size() == 3 and z.creatures.bramm.cond.has("hurt"), "everyone wakes, Hurt")
	_check.call(_has(ev, "travel", {"to": "hollow", "how": "wake", "owner": "host"}), "at the inn")


func _same_seed_same_story() -> void:
	var logs: Array = []
	for run in 2:
		var z := _zone("barrows", 77)
		z.creatures.bones1.mode = "fight"
		_place(z, "bramm", z.creatures.bones1.pos + Vector2(0, 1.4))
		var log: Array = []
		for i in 300:
			if i % 25 == 0:
				log.append_array(Zone.request(z, "bramm", {"type": "attack"}))
			log.append_array(Zone.tick(z))
		logs.append(JSON.stringify(log))
	_check.call(logs[0] == logs[1], "same seed and requests give the same fight")
