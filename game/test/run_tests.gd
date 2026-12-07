extends SceneTree
## Headless test runner, no add-ons needed:
##   godot --headless --path game -s res://test/run_tests.gd
##
## Unit checks on the engine and the world simulation (ZoneTests runs the
## rest: WorldTests, NetTests, EngineTests).

var _passed := 0
var _failed := 0


func _init() -> void:
	_unit_tests()
	ZoneTests.new().run(_check)
	WebTests.new().run(_check)
	print("\n%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		printerr("FAIL: ", what)


func _unit_tests() -> void:
	# Reference values from mulberry32.
	var r := Rng.create(1)
	_check(Rng.next_u32(r) == 2693262067, "mulberry32(1) first value")
	_check(Rng.imul(0xFFFFFFFF, 0xFFFFFFFF) == 1, "imul wraps")
	for id in WorldDef.CLASSES:
		_check(float(WorldDef.CLASSES[id].get("move", 0.0)) > 0.0, "%s walks" % id)
	for id in WorldDef.MONSTERS:
		_check(WorldDef.MONSTERS[id].has("bonk_anim"), "%s knows how to bonk" % id)
