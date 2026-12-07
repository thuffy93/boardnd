class_name ChainTests
extends RefCounted
## Headless checks for hand-holding chains (Homeland's, our numbers): who
## can join hands, what rank does to Life and POW, the POW a linked swing
## costs, what a chain lends and shares, walking and travelling together.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_your_own_join_at_once()
	_rank_raises_the_maximums()
	_a_linked_swing_costs_pow()
	_chains_lend_and_share()
	_trailing_the_one_ahead()
	_the_fallen_are_towed_and_dont_count()
	_another_player_takes_your_hand()
	_a_chain_travels_together()
	_letting_go()
	_over_the_network()


func _world(level := 1) -> Dictionary:
	return WorldState.create(1, ZoneTests.party(level))


func _open(v: Dictionary, map := "town") -> Dictionary:
	var z := Zone.create(v, map, 1)
	Zone.enter(z, v.accounts.host.sheets, "host")
	z.scenes.clear()
	return z


func _has(events: Array, t: String, extra := {}) -> bool:
	for e in events:
		if e.get("t", "") != t:
			continue
		var ok := true
		for k in extra:
			if e.get(k) != extra[k]:
				ok = false
		if ok:
			return true
	return false


func _join(z: Dictionary, a: String, b: String) -> Array:
	z.creatures[a].pos = z.creatures[b].pos + Vector2(1, 0)
	return Zone.request(z, a, {"type": "link", "target": b})


func _your_own_join_at_once() -> void:
	var v := _world()
	var z := _open(v)
	var ev := _join(z, "f", "s")
	_check.call(_has(ev, "linked") and WorldState.chain_of(v, "f") == ["f", "s"], "your own characters join hands at once, whoever reached out leading")
	_check.call(z.creatures.f.rank == 1 and z.creatures.s.rank == 1, "each one's rank is how many others hold on")
	z.creatures.m.pos = z.creatures.s.pos + Vector2(6, 0)
	ev = Zone.request(z, "m", {"type": "link", "target": "s"})
	_check.call(not _has(ev, "linked") and _has(ev, "rejected"), "you have to be close to reach")
	ev = _join(z, "m", "s")
	_check.call(WorldState.chain_of(v, "f") == ["f", "s", "m"] and z.creatures.f.rank == 2, "a third joins the end of the chain")


func _rank_raises_the_maximums() -> void:
	var v := _world(5)
	var z := _open(v)
	var f: Dictionary = z.creatures.f
	var life0: int = f.hpMax
	var pow0: int = f.powMax
	f.hp = int(life0 / 2.0)
	_join(z, "s", "f")
	_check.call(f.hpMax > life0 and f.powMax > pow0, "holding hands raises max Life and POW (%d->%d, %d->%d)" % [life0, f.hpMax, pow0, f.powMax])
	_check.call(absf(float(f.hp) / f.hpMax - 0.5) < 0.05, "and Life keeps its share of the new maximum")
	var one: int = f.hpMax
	_join(z, "m", "s")
	_check.call(f.hpMax - one < one - life0, "each more hand adds a little less Life")
	Zone.request(z, "s", {"type": "unlink"})
	Zone.request(z, "m", {"type": "unlink"})
	_check.call(f.hpMax == life0 and f.powMax == pow0 and f.rank == 0, "letting go brings them back down")


func _a_linked_swing_costs_pow() -> void:
	var v := _world(10)
	var z := _open(v)
	var f: Dictionary = z.creatures.f
	_check.call(Zone.link_cost(f) == 0, "alone, swings are free")
	_join(z, "s", "f")
	var cost := Zone.link_cost(f)
	_check.call(cost >= 1, "holding hands, a swing costs POW (%d)" % cost)
	var before: int = f.pow
	var ev := Zone.request(z, "f", {"type": "attack"})
	_check.call(f.pow == before - cost and _has(ev, "linkCost", {"id": "f"}), "and it's paid when you swing")
	Zone.tick(z)
	f.state = "idle"
	f.pow = 0
	ev = Zone.request(z, "f", {"type": "attack"})
	_check.call(_has(ev, "swing") and f.pow == 0, "with nothing left the swing still happens, free")


func _chains_lend_and_share() -> void:
	var v := _world()
	var z := _open(v)
	_check.call(not z.creatures.f.techs.has("heal"), "a fighter knows no heal")
	_join(z, "m", "f")
	_check.call(z.creatures.f.techs.has("heal") and z.creatures.m.techs.has(WorldDef.CLASSES.fighter.lends), "holding hands, each class lends its technique")
	Items.add(z.creatures.m.sheet, "ward")
	Zone.request(z, "m", {"type": "equip", "item": "ward"})
	var warded: Array = Items.wards(z.creatures.m.sheet)
	_check.call(not warded.is_empty(), "the mage wears a ward")
	var ev := Zone._add_status(z, z.creatures.f, warded[0])
	_check.call(_has(ev, "warded", {"id": "f"}), "and its ward keeps the whole chain safe")
	Zone.request(z, "m", {"type": "unlink"})
	_check.call(not z.creatures.f.techs.has("heal"), "let go, and the loan ends")


func _trailing_the_one_ahead() -> void:
	var v := _world()
	var z := _open(v)
	_join(z, "f", "s")
	var s: Dictionary = z.creatures.s
	var at: Vector2 = s.pos
	Zone.request(z, "s", {"type": "move", "x": at.x + 6.0, "z": at.y})
	_check.call(s.pos == at, "the one behind can't pull away from the one ahead")
	Zone.request(z, "s", {"type": "move", "x": z.creatures.f.pos.x + 0.5, "z": z.creatures.f.pos.y})
	_check.call(s.pos != at, "but can close in")
	var f: Dictionary = z.creatures.f
	Zone.request(z, "f", {"type": "move", "x": f.pos.x - 8.0, "z": f.pos.y})
	_check.call(f.pos.distance_to(s.pos) > 5.0, "the head walks where it likes (the rest follow)")


func _the_fallen_are_towed_and_dont_count() -> void:
	var v := _world()
	var z := _open(v)
	_join(z, "f", "s")
	var s: Dictionary = z.creatures.s
	s.hp = 0
	s.state = "downed"
	Zone.tick(z)
	_check.call(z.creatures.f.rank == 0 and s.rank == 0, "a fallen member doesn't count")
	var p: Vector2 = z.creatures.f.pos + Vector2(1.0, 0)
	Zone.request(z, "s", {"type": "move", "x": p.x, "z": p.y})
	_check.call(s.pos == p, "but is towed along, not left behind")
	z.creatures.m.pos = s.pos + Vector2(3, 3)
	Zone.request(z, "m", {"type": "move", "x": p.x + 2, "z": p.y})
	_check.call(z.creatures.m.pos != p, "(a fallen one not holding hands stays put)")


func _another_player_takes_your_hand() -> void:
	var v := _world()
	WorldState.add_account(v, "wren", [WorldDef.new_character("wren/guest", "Wren", "scout")])
	var z := _open(v)
	Zone.enter(z, v.accounts.wren.sheets, "wren")
	var ev := _join(z, "f", "wren/guest")
	_check.call(_has(ev, "linkOffer", {"id": "f", "to": "wren/guest", "owner": "wren"}) and WorldState.chain_of(v, "f").is_empty(),
		"another player's character only gets an offer")
	ev = Zone.request(z, "wren/guest", {"type": "link", "target": "f"})
	_check.call(_has(ev, "linked") and WorldState.chain_of(v, "f").has("wren/guest"), "they take it by reaching back")
	Zone.request(z, "f", {"type": "unlink"})
	_join(z, "f", "wren/guest")
	for i in WorldDef.OFFER_TICKS + 2:
		Zone.tick(z)
	ev = Zone.request(z, "wren/guest", {"type": "link", "target": "f"})
	_check.call(not _has(ev, "linked"), "an offer left hanging lapses")


func _a_chain_travels_together() -> void:
	var v := _world()
	WorldState.add_account(v, "wren", [WorldDef.new_character("wren/guest", "Wren", "scout")])
	var z := _open(v)
	Zone.enter(z, v.accounts.wren.sheets, "wren")
	_join(z, "f", "wren/guest")
	Zone.request(z, "wren/guest", {"type": "link", "target": "f"})
	var ex: Array = WorldDef.MAPS.town.exits.filter(func(e): return e.to == "farm")[0].pos
	z.creatures["wren/guest"].pos = Vector2(ex[0], ex[1])
	var ev := Zone.request(z, "wren/guest", {"type": "travel"})
	_check.call(_has(ev, "travel", {"owner": "wren", "to": "farm"}) and _has(ev, "travel", {"owner": "host", "to": "farm"}),
		"walking out, the whole chain goes (other players' characters too)")


func _letting_go() -> void:
	var v := _world()
	var z := _open(v)
	_join(z, "s", "f")
	_join(z, "m", "s")
	var ev := Zone.request(z, "s", {"type": "unlink"})
	_check.call(_has(ev, "unlinked", {"id": "s"}) and WorldState.chain_of(v, "f") == ["f", "m"], "the middle one lets go; the others still hold")
	Zone.request(z, "m", {"type": "unlink"})
	_check.call(WorldState.chain_of(v, "f").is_empty() and v.chains.is_empty(), "a chain of one is no chain")


func _over_the_network() -> void:
	var net := NetTests.Net.new()
	var a := net.join(1, "host", ZoneTests.party())
	var b := net.join(2, "wren", [WorldDef.new_character("guest", "Wren", "scout")])
	var wid: String = b.mine[0]
	var fp: Vector2 = net.host.zones.town.creatures.f.pos
	b.request(wid, {"type": "move", "x": fp.x + 1.0, "z": fp.y})
	net.pump()
	b.request(wid, {"type": "link", "target": "f"})
	net.pump()
	net.steps(1)
	_check.call(a.zone.creatures[wid].get("offer", "") == "f", "the offer shows on the other player's screen")
	a.request("f", {"type": "link", "target": wid})
	net.pump()
	net.steps(2)
	_check.call(a.story.chains.size() == 1 and b.story.chains[0].has("f"), "both players see the chain")
	_check.call(int(b.zone.creatures[wid].rank) == 1, "and its rank")
	var ex: Array = WorldDef.MAPS.town.exits.filter(func(e): return e.to == "farm")[0].pos
	# Wren held out the hand, so Wren leads.
	_check.call(b.story.chains[0][0] == wid, "whoever held out the hand leads")
	b.request(wid, {"type": "move", "x": float(ex[0]), "z": float(ex[1])})
	net.pump()
	b.request(wid, {"type": "travel"})
	net.pump()
	a.arrive()
	b.arrive()
	_check.call(a.zone.map == "farm" and b.zone.map == "farm" and b.zone.creatures.has("f"), "the host sends both players on together")
	net.host.disconnect_client(2)
	net.pump()
	_check.call(WorldState.chain_of(net.host.world, "f").is_empty() and a.story.chains.is_empty(), "logging off lets go")
