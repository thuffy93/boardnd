class_name NetTests
extends RefCounted
## Headless checks for the engine's host and clients, joined in memory
## exactly as Game joins them (the same messages ENet would carry).

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_login_and_the_first_picture()
	_two_players_one_world()
	_you_command_only_your_own()
	_wait_for_the_hosts_answer()
	_news_stays_in_its_zone()
	_movement_is_shared_not_echoed()
	_travel_moves_only_you()
	_hiring_shows_for_everyone()
	_empty_zones_sleep_then_go()
	_round_robin_budget()
	_save_and_continue()
	_a_server_god_is_a_player()


## A tiny network: one host, any number of clients, messages delivered.
class Net:
	var host: Host
	var clients := {}  # cid -> Client
	var heard := {}  # cid -> every event that reached that client

	func _init(seed := 1) -> void:
		host = Host.new_world(seed)

	func join(cid: int, name: String, sheets: Array) -> Client:
		var c := Client.new()
		clients[cid] = c
		heard[cid] = []
		host.connect_client(cid)
		c.login(name, sheets)
		pump()
		# Skip the welcome scene, the way a player would.
		if not c.mine.is_empty():
			c.request(c.mine[0], {"type": "skip"})
			pump()
		heard[cid].clear()
		return c

	func pump() -> void:
		for _i in 6:
			var moved := false
			for cid in clients:
				var c: Client = clients[cid]
				var out := c.outbox
				c.outbox = []
				for m in out:
					moved = true
					host.receive(cid, m.duplicate(true))
			var hout := host.outbox
			host.outbox = []
			for pair in hout:
				moved = true
				if clients.has(pair[0]):
					heard[pair[0]].append_array(clients[pair[0]].receive(pair[1].duplicate(true)))
			if not moved:
				return

	func steps(n: int) -> void:
		for i in n:
			host.step()
			pump()


func _party() -> Array:
	return ZoneTests.party()


func _guest(name: String, cls := "scout") -> Array:
	return [WorldDef.new_character("guest", name, cls)]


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


func _login_and_the_first_picture() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	_check.call(a.mine == ["f", "s", "m"], "logging in gives you your characters")
	_check.call(a.zone.map == "town" and a.zone.creatures.has("elder") and a.zone.creatures.has("f"), "and the whole picture of where you are")
	_check.call(a.story.stage == 0 and a.zone.def == WorldDef.MAPS.town, "the mirror has the same shape as a host zone")
	var b := net.join(2, "host", _party())
	_check.call(b.refused != "" and not b.in_world(), "a name already in the world is refused")


func _two_players_one_world() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	_check.call(b.mine == ["wren/guest"], "a guest's character gets a world-unique id")
	_check.call(b.zone.creatures.has("f") and a.zone.creatures.has("wren/guest"), "both players see each other")
	_check.call(_has(net.heard[1], "appear", {"ids": ["wren/guest"]}), "the host tells others when someone appears")
	_check.call(a.zone.creatures["wren/guest"].owner == "wren", "and whose they are")


func _you_command_only_your_own() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	_check.call(not b.request("f", {"type": "attack"}), "a client won't even send for someone else's character")
	# A dishonest client does it anyway: the host ignores it.
	net.host.receive(2, {"t": "req", "rid": 9, "id": "f", "req": {"type": "interact", "target": "elder"}})
	net.pump()
	_check.call(not _has(net.heard[1], "say"), "the host refuses orders for characters that aren't yours")
	var tz: Vector2 = net.host.zones.town.creatures.villager.pos
	a.request("s", {"type": "move", "x": tz.x, "z": tz.y + 1.2})
	net.pump()
	a.request("s", {"type": "interact", "target": "villager"})
	net.pump()
	_check.call(_has(net.heard[1], "say", {"id": "villager"}) and _has(net.heard[2], "say", {"id": "villager"}), "your own orders work, and everyone nearby hears")


func _wait_for_the_hosts_answer() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	_check.call(a.request("f", {"type": "attack"}), "a request goes out")
	_check.call(not a.request("f", {"type": "attack"}), "a second waits until the host answers (WaitMessage)")
	net.pump()
	_check.call(not a.waiting.has("f") and a.request("f", {"type": "guard"}), "the answer frees the character to ask again")


func _news_stays_in_its_zone() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	var ex: Array = WorldDef.MAPS.town.exits.filter(func(e): return e.to == "farm")[0].pos
	b.request("wren/guest", {"type": "move", "x": float(ex[0]), "z": float(ex[1])})
	net.pump()
	b.request("wren/guest", {"type": "travel"})
	net.pump()
	b.arrive()
	_check.call(b.zone.map == "farm" and not b.zone.creatures.has("f"), "Wren walks to the farm alone")
	net.heard[2].clear()
	var tz: Vector2 = net.host.zones.town.creatures.villager.pos
	a.request("s", {"type": "move", "x": tz.x, "z": tz.y + 1.2})
	a.request("s", {"type": "interact", "target": "villager"})
	net.pump()
	net.steps(3)
	_check.call(not _has(net.heard[2], "say"), "a client only hears about the zone it's in")
	_check.call(b.story.incidents.mill.known, "but the world's story is shared by all")


func _movement_is_shared_not_echoed() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	_check.call(a.request("f", {"type": "move", "x": 2.0, "z": 1.0}), "a move goes out")
	_check.call(not a.request("f", {"type": "move", "x": 2.0, "z": 1.0}), "standing still sends nothing")
	net.pump()
	net.steps(1)
	_check.call(b.zone.creatures.f.pos == Vector2(2, 1), "others see you move")
	a.zone.creatures.f.pos = Vector2(2, 1)
	net.host.zones.town.creatures.f.hp = 5
	net.steps(1)
	_check.call(a.zone.creatures.f.hp == 5 and b.zone.creatures.f.hp == 5, "state changes reach everyone")


func _travel_moves_only_you() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	var ex: Array = WorldDef.MAPS.town.exits.filter(func(e): return e.to == "hills")[0].pos
	a.request("f", {"type": "move", "x": float(ex[0]), "z": float(ex[1])})
	net.pump()
	a.request("f", {"type": "travel"})
	net.pump()
	_check.call(_has(net.heard[1], "travel", {"to": "hills"}) and not a.pending.is_empty(), "the host sends you on and the next zone waits for you")
	_check.call(a.zone.map == "town", "you stay in the old zone until the screen is dark")
	a.arrive()
	_check.call(a.zone.map == "hills" and a.zone.creatures.has("bones1"), "then the new one takes over")
	_check.call(_has(net.heard[2], "depart") and not b.zone.creatures.has("f"), "Wren sees the party leave")
	_check.call(b.zone.map == "town" and net.host.zones.has("hills"), "two zones are live at once")


func _hiring_shows_for_everyone() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	var hall: Vector2 = net.host.zones.town.creatures.hiring.pos
	b.request("wren/guest", {"type": "move", "x": hall.x, "z": hall.y + 1.5})
	net.pump()
	b.request("wren/guest", {"type": "interact", "target": "hiring"})
	net.pump()
	b.request("wren/guest", {"type": "talk", "choice": "fighter"})
	net.pump()
	_check.call(b.mine.size() == 2 and b.mine[1].begins_with("wren/"), "a hireling joins your party with a world-unique id")
	_check.call(a.zone.creatures.has(b.mine[1]) and b.zone.creatures.has(b.mine[1]), "and appears for everyone there")
	_check.call(WorldState.bol(b.story, "wren") == WorldDef.START_BOL - WorldDef.HIRE_COST
		and WorldState.bol(a.story, "host") == WorldDef.START_BOL, "coin is each player's own")
	net.host.disconnect_client(2)
	net.pump()
	_check.call(net.host.world.accounts.wren.sheets.size() == 2, "and stays in your account when you log off")


func _empty_zones_sleep_then_go() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var ex: Array = WorldDef.MAPS.town.exits.filter(func(e): return e.to == "farm")[0].pos
	a.request("f", {"type": "move", "x": float(ex[0]), "z": float(ex[1])})
	net.pump()
	a.request("f", {"type": "travel"})
	net.pump()
	a.arrive()
	var town: Dictionary = net.host.zones.town
	var t0: int = town.tick
	net.steps(10)
	_check.call(town.order.is_empty() and town.tick == t0, "an empty zone sleeps: it isn't updated")
	net.steps(Host.EVICT_AFTER + 2)
	_check.call(not net.host.zones.has("town") and net.host.zones.has("farm"), "and is dropped after a while")


func _round_robin_budget() -> void:
	var h := Host.new_world(3)
	var maps: Array = WorldDef.MAPS.keys()
	for i in maps.size():
		var cid := 10 + i
		h.connect_client(cid)
		h.receive(cid, {"t": "login", "name": "p%d" % i, "sheets": _guest("P%d" % i)})
		h._leave_zone(cid)
		h._enter_zone(cid, maps[i], Vector2(WorldDef.MAPS[maps[i]].arrive[0], WorldDef.MAPS[maps[i]].arrive[1]), "arrive")
	var before := {}
	for m in h.zones:
		before[m] = h.zones[m].tick
	h.step()
	var moved: int = h.zones.keys().filter(func(m): return h.zones[m].tick != before[m]).size()
	_check.call(h.zones.size() == maps.size() and moved == Host.ZONES_PER_STEP, "at most %d zones update per step (%d of %d)" % [Host.ZONES_PER_STEP, moved, h.zones.size()])
	h.step()
	_check.call(h.zones.values().all(func(z): return z.tick >= 1), "round-robin: every zone gets its turn")


func _save_and_continue() -> void:
	var net := Net.new(5)
	var a := net.join(1, "host", _party())
	net.join(2, "wren", _guest("Wren"))
	WorldState.set_flag(net.host.world, "thicketCut")
	a.request("f", {"type": "move", "x": 4.0, "z": 2.0})
	net.steps(2)
	var path := "user://test_world.world"
	_check.call(net.host.save_to(path) == OK, "the world saves")
	var h := Host.load_from(path)
	_check.call(h != null and WorldState.flag(h.world, "thicketCut") and h.world.accounts.has("wren"), "and loads with its story and its players")
	var acct: Dictionary = h.world.accounts.host
	_check.call(acct.map == "town" and Vector2(acct.x, acct.z).distance_to(Vector2(4, 2)) < 0.01, "everyone picks up where they stood")
	var net2 := Net.new()
	net2.host = h
	var a2 := net2.join(1, "host", [])
	_check.call(a2.mine == ["f", "s", "m"] and a2.zone.creatures.f.pos.distance_to(Vector2(4, 2)) < 0.01, "a returning player needs to bring nothing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A dedicated server's God is a player in the God seat: one at a time,
## sees the floor it watches, casts through the host, and frees the seat
## when it leaves.
func _a_server_god_is_a_player() -> void:
	var net := Net.new()
	var g := net.join(2, "wren", _guest("Wren"))
	var p := net.join(3, "kai", _guest("Kai"))
	g.god_do("claim")
	p.god_do("claim")
	net.pump()
	_check.call(g.god and not p.god, "the first to claim the seat is God")
	_check.call(_has(net.heard[3], "godRole", {"role": false, "why": "Someone else is God here."}), "the second is told why not")
	net.host._leave_zone(3)
	net.host._enter_zone(3, "cave1", null, "")
	net.pump()
	g.god_do("watch", {"map": "cave1"})
	net.steps(Host.GOD_VIEW_EVERY + 1)
	_check.call(g.god_floors == ["cave1"] and g.god_view.get("map", "") == "cave1", "God sees the floor someone's on")
	_check.call(g.god_view.players.any(func(q): return q.name == "Kai") and not g.god_view.grid.is_empty(), "with its layout and players")
	_check.call(p.god_view.is_empty(), "nobody else gets God's view")
	God._set_chaos(net.host.world, 50)
	var kai: Dictionary = net.host.zones.cave1.creatures[p.mine[0]]
	g.god_do("cast", {"map": "cave1", "id": "bait", "x": kai.pos.x + 2.0, "z": kai.pos.y})
	net.pump()
	_check.call(_has(net.heard[2], "godRole", {"cast": "bait", "why": ""}) and God.chaos(net.host.world) == 50 - int(WorldDef.MIRACLES.bait.cost), "God casts through the host")
	p.god_do("cast", {"map": "cave1", "id": "wake"})
	net.pump()
	_check.call(God.chaos(net.host.world) == 50 - int(WorldDef.MIRACLES.bait.cost), "a player not in the seat can't")
	net.host.disconnect_client(2)
	p.god_do("claim")
	net.pump()
	_check.call(p.god, "the seat frees up when God leaves")
	net.host.god_name = "wren"
	net.host.god_cid = -1
	p.god_do("claim")
	net.pump()
	_check.call(not p.god, "a server can name its God (--god)")
