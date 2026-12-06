extends SceneTree
## Headless test runner, no add-ons needed:
##   godot --headless --path game -s res://test/run_tests.gd
##
## 1. Unit checks on the rules.
## 2. Replay: every golden fixture's intents, applied by the GDScript
##    session, must reproduce the TypeScript reference's event log, final
##    Questers and RNG state exactly.
## 3. Autoplay: the GDScript auto-Keeper and bots, from the same seeds, must
##    make the very same moves the reference made.

const FIXTURES := "res://test/fixtures"

var _passed := 0
var _failed := 0


func _init() -> void:
	_unit_tests()
	ZoneTests.new().run(_check)
	var files := Array(DirAccess.get_files_at(FIXTURES)).filter(func(f): return f.ends_with(".json"))
	files.sort()
	for f in files:
		var fx: Dictionary = Json.load_file("%s/%s" % [FIXTURES, f])
		_replay(f, fx)
		_autoplay(f, fx)
	print("\n%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", what)


func _unit_tests() -> void:
	# Reference values from the TypeScript mulberry32.
	var r := Rng.create(1)
	_check(Rng.next_u32(r) == 2693262067, "mulberry32(1) first value")
	_check(Rng.imul(0xFFFFFFFF, 0xFFFFFFFF) == 1, "imul wraps")
	_check(Dice.count_successes([1, 2, 3, 4, 5, 6]) == 3, "4-6 succeed")
	_check(is_equal_approx(Dice.chance_to_pass(4, 2), 11.0 / 16.0), "odds 4D vs Ob 2")
	_check(Dice.chance_to_pass(2, 3) == 0.0, "odds impossible")

	var party: Array = Json.load_file("res://content/sample_party.json")
	var bramm: Dictionary = party[0].duplicate(true)
	bramm.conditions = ["tired", "hurt"]
	_check(int(Resolve.build_pool(bramm, {"actorId": "bramm", "with": "fighter"}, []).dice) == 1, "tired + hurt on fighter")
	_check(Resolve.build_pool(bramm, {"actorId": "bramm", "with": "lore"}, []).beginnersLuck, "beginner's luck")

	var s := Session.create("t", 1)
	for q in party:
		s = Session.apply(s, {"role": "quester", "id": q.id}, {"type": "join", "quester": q}).state
	var mission: Dictionary = Json.load_file("res://content/missions/unlit_waystone.json")
	var bad := Session.apply(s, {"role": "quester", "id": "pip"}, {"type": "startMission", "mission": mission})
	_check(not bad.ok, "only the Keeper starts missions")
	var before := JSON.stringify(s)
	Session.apply(s, {"role": "keeper"}, {"type": "startMission", "mission": mission})
	_check(JSON.stringify(s) == before, "apply does not mutate its input")

	for a in Conflict.ACTIONS:
		for b in Conflict.ACTIONS:
			var ab := Conflict.interaction(a, b)
			var ba := Conflict.interaction(b, a)
			_check(ab.kind == ba.kind and ab.a == ba.b and ab.b == ba.a, "table symmetric %s/%s" % [a, b])


func _replay(name: String, fx: Dictionary) -> void:
	var s := Session.create("fixture", fx.seed)
	for i in fx.steps.size():
		var step: Dictionary = fx.steps[i]
		var r := Session.apply(s, step.sender, step.intent)
		if not r.ok:
			_check(false, "%s replay step %d (%s) rejected: %s" % [name, i, step.intent.type, r.error])
			return
		s = r.state
	_check(Json.diff(s.log, fx.events) == "", "%s replay events: %s" % [name, Json.diff(s.log, fx.events)])
	_check(Json.diff(s.questers, fx.questers) == "", "%s replay questers: %s" % [name, Json.diff(s.questers, fx.questers)])
	_check(int(s.rng.state) == int(fx.rng), "%s replay rng state" % name)


func _autoplay(name: String, fx: Dictionary) -> void:
	# Lambdas capture locals by value in GDScript, so state lives in ctx.
	var ctx := {"s": Session.create("fixture", fx.seed), "steps": [], "name": name}
	var bot_rng := Rng.create(fx.botSeed)
	var party: Array = Json.load_file("res://content/sample_party.json")
	var mission: Dictionary = Json.load_file("res://content/missions/unlit_waystone.json")
	for q in party:
		_send(ctx, {"role": "quester", "id": q.id}, {"type": "join", "quester": q})
	_send(ctx, {"role": "keeper"}, {"type": "startMission", "mission": mission})
	var guard := 0
	while ctx.s.phase != "lobby" and guard < 1000:
		guard += 1
		var k := Keeper.auto_keeper(ctx.s)
		if not k.is_empty():
			if not _send(ctx, {"role": "keeper"}, k):
				return
			continue
		var b := Bots.move(ctx.s, bot_rng)
		if b.is_empty():
			_check(false, "%s autoplay stuck at %s" % [name, Session.awaiting(ctx.s)])
			return
		if not _send(ctx, b.sender, b.intent):
			return
	var d := Json.diff(ctx.steps, fx.steps)
	_check(d == "", "%s autoplay moves: %s" % [name, d])


func _send(ctx: Dictionary, sender: Dictionary, intent: Dictionary) -> bool:
	var r := Session.apply(ctx.s, sender, intent)
	if not r.ok:
		_check(false, "%s autoplay rejected %s: %s" % [ctx.name, intent.type, r.error])
		return false
	ctx.s = r.state
	ctx.steps.append({"sender": sender, "intent": intent})
	return true
