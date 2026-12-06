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
	_the_night_needs_everyone()
	_empty_zones_sleep_then_go()
	_round_robin_budget()
	_save_and_continue()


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
	return Json.load_file("res://content/sample_party.json")


func _guest(name: String, calling := "scout") -> Array:
	for s in Json.load_file("res://content/guests.json"):
		if s.calling == calling:
			var g: Dictionary = s.duplicate(true)
			g.name = name
			return [g]
	return []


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
	_check.call(a.mine == ["bramm", "pip", "sorrel"], "logging in gives you your Questers")
	_check.call(a.zone.map == "hollow" and a.zone.creatures.has("wick") and a.zone.creatures.has("bramm"), "and the whole picture of where you are")
	_check.call(a.vale.day == 1 and a.zone.def == ValeDef.MAPS.hollow, "the mirror has the same shape as a host zone")
	var b := net.join(2, "host", _party())
	_check.call(b.refused != "" and not b.in_world(), "a name already in the world is refused")


func _two_players_one_world() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	_check.call(b.mine == ["wren/guest"], "a guest's Quester gets a world-unique id")
	_check.call(b.zone.creatures.has("bramm") and a.zone.creatures.has("wren/guest"), "both players see each other")
	_check.call(_has(net.heard[1], "appear", {"ids": ["wren/guest"]}), "the host tells others when someone appears")
	_check.call(a.zone.creatures["wren/guest"].owner == "wren", "and whose they are")


func _you_command_only_your_own() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	_check.call(not b.request("bramm", {"type": "attack"}), "a client won't even send for someone else's Quester")
	# A dishonest client does it anyway: the host ignores it.
	net.host.receive(2, {"t": "req", "rid": 9, "id": "bramm", "req": {"type": "interact", "target": "wick"}})
	net.pump()
	_check.call(not _has(net.heard[1], "say"), "the host refuses orders for Questers that aren't yours")
	var tz: Vector2 = net.host.zones.hollow.creatures.tamsin.pos
	a.request("pip", {"type": "move", "x": tz.x, "z": tz.y + 1.2})
	net.pump()
	a.request("pip", {"type": "interact", "target": "tamsin"})
	net.pump()
	_check.call(_has(net.heard[1], "say", {"id": "tamsin"}) and _has(net.heard[2], "say", {"id": "tamsin"}), "your own orders work, and everyone nearby hears")


func _wait_for_the_hosts_answer() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	_check.call(a.request("bramm", {"type": "attack"}), "a request goes out")
	_check.call(not a.request("bramm", {"type": "attack"}), "a second waits until the host answers (WaitMessage)")
	net.pump()
	_check.call(not a.waiting.has("bramm") and a.request("bramm", {"type": "guard"}), "the answer frees the Quester to ask again")


func _news_stays_in_its_zone() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	var ex: Array = ValeDef.MAPS.hollow.exits.filter(func(e): return e.to == "mill")[0].pos
	b.request("wren/guest", {"type": "move", "x": float(ex[0]), "z": float(ex[1])})
	net.pump()
	b.request("wren/guest", {"type": "travel"})
	net.pump()
	b.arrive()
	_check.call(b.zone.map == "mill" and not b.zone.creatures.has("bramm"), "Wren walks to Brookmill alone")
	net.heard[2].clear()
	var tz: Vector2 = net.host.zones.hollow.creatures.tamsin.pos
	a.request("pip", {"type": "move", "x": tz.x, "z": tz.y + 1.2})
	a.request("pip", {"type": "interact", "target": "tamsin"})
	net.pump()
	net.steps(3)
	_check.call(not _has(net.heard[2], "say"), "a client only hears about the zone it's in")
	_check.call(b.vale.incidents.mill.known, "but the world's story is shared by all")


func _movement_is_shared_not_echoed() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	_check.call(a.request("bramm", {"type": "move", "x": 2.0, "z": 1.0}), "a move goes out")
	_check.call(not a.request("bramm", {"type": "move", "x": 2.0, "z": 1.0}), "standing still sends nothing")
	net.pump()
	net.steps(1)
	_check.call(b.zone.creatures.bramm.pos == Vector2(2, 1), "others see you move")
	a.zone.creatures.bramm.pos = Vector2(2, 1)
	net.host.zones.hollow.creatures.bramm.hp = 5
	net.steps(1)
	_check.call(a.zone.creatures.bramm.hp == 5 and b.zone.creatures.bramm.hp == 5, "state changes reach everyone")


func _travel_moves_only_you() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	var ex: Array = ValeDef.MAPS.hollow.exits.filter(func(e): return e.to == "barrows")[0].pos
	a.request("bramm", {"type": "move", "x": float(ex[0]), "z": float(ex[1])})
	net.pump()
	a.request("bramm", {"type": "travel"})
	net.pump()
	_check.call(_has(net.heard[1], "travel", {"to": "barrows"}) and not a.pending.is_empty(), "the host sends you on and the next zone waits for you")
	_check.call(a.zone.map == "hollow", "you stay in the old zone until the screen is dark")
	a.arrive()
	_check.call(a.zone.map == "barrows" and a.zone.creatures.has("bones1"), "then the new one takes over")
	_check.call(_has(net.heard[2], "depart") and not b.zone.creatures.has("bramm"), "Wren sees the party leave")
	_check.call(b.zone.map == "hollow" and net.host.zones.has("barrows"), "two zones are live at once")


func _the_night_needs_everyone() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var b := net.join(2, "wren", _guest("Wren"))
	var inn: Vector2 = net.host.zones.hollow.creatures.inn.pos
	a.request("bramm", {"type": "move", "x": inn.x, "z": inn.y + 0.8})
	net.pump()
	a.request("bramm", {"type": "interact", "target": "inn"})
	net.pump()
	a.request("bramm", {"type": "sleep", "choices": {}})
	net.pump()
	_check.call(net.host.vale.day == 1 and _has(net.heard[1], "waitingNight", {"awake": 1}), "one sleeper waits for the others")
	b.request("wren/guest", {"type": "move", "x": inn.x + 0.5, "z": inn.y + 0.8})
	net.pump()
	b.request("wren/guest", {"type": "interact", "target": "inn"})
	net.pump()
	b.request("wren/guest", {"type": "sleep", "choices": {}})
	net.pump()
	_check.call(net.host.vale.day == 2, "when everyone sleeps, the day turns")
	_check.call(_has(net.heard[1], "day", {"day": 2}) and _has(net.heard[2], "travel", {"how": "morning"}), "and everyone wakes to it")
	a.arrive()
	_check.call(a.zone.map == "hollow" and a.vale.day == 2, "the world is rebuilt for the new day")


func _empty_zones_sleep_then_go() -> void:
	var net := Net.new()
	var a := net.join(1, "host", _party())
	var ex: Array = ValeDef.MAPS.hollow.exits.filter(func(e): return e.to == "mill")[0].pos
	a.request("bramm", {"type": "move", "x": float(ex[0]), "z": float(ex[1])})
	net.pump()
	a.request("bramm", {"type": "travel"})
	net.pump()
	a.arrive()
	var hollow: Dictionary = net.host.zones.hollow
	var t0: int = hollow.tick
	net.steps(10)
	_check.call(hollow.order.is_empty() and hollow.tick == t0, "an empty zone sleeps: it isn't updated")
	net.steps(Host.EVICT_AFTER + 2)
	_check.call(not net.host.zones.has("hollow") and net.host.zones.has("mill"), "and is dropped after a while")


func _round_robin_budget() -> void:
	var h := Host.new_world(3)
	var maps: Array = ValeDef.MAPS.keys()
	for i in maps.size():
		var cid := 10 + i
		h.connect_client(cid)
		h.receive(cid, {"t": "login", "name": "p%d" % i, "sheets": _guest("P%d" % i)})
		h._leave_zone(cid)
		h._enter_zone(cid, maps[i], Vector2(ValeDef.MAPS[maps[i]].arrive[0], ValeDef.MAPS[maps[i]].arrive[1]), "arrive")
	var before := {}
	for m in h.zones:
		before[m] = h.zones[m].tick
	h.step()
	var moved: int = h.zones.keys().filter(func(m): return h.zones[m].tick != before[m]).size()
	_check.call(h.zones.size() == 6 and moved == Host.ZONES_PER_STEP, "at most %d zones update per step (%d of %d)" % [Host.ZONES_PER_STEP, moved, h.zones.size()])
	h.step()
	_check.call(h.zones.values().all(func(z): return z.tick >= 1), "round-robin: every zone gets its turn")


func _save_and_continue() -> void:
	var net := Net.new(5)
	var a := net.join(1, "host", _party())
	net.join(2, "wren", _guest("Wren"))
	Vale.set_flag(net.host.vale, "brambleOpen")
	a.request("bramm", {"type": "move", "x": 4.0, "z": 2.0})
	net.steps(2)
	var path := "user://test_vale.world"
	_check.call(net.host.save_to(path) == OK, "the world saves")
	var h := Host.load_from(path)
	_check.call(h != null and Vale.flag(h.vale, "brambleOpen") and h.vale.accounts.has("wren"), "and loads with its story and its players")
	var acct: Dictionary = h.vale.accounts.host
	_check.call(acct.map == "hollow" and Vector2(acct.x, acct.z).distance_to(Vector2(4, 2)) < 0.01, "everyone picks up where they stood")
	var net2 := Net.new()
	net2.host = h
	var a2 := net2.join(1, "host", [])
	_check.call(a2.mine == ["bramm", "pip", "sorrel"] and a2.zone.creatures.bramm.pos.distance_to(Vector2(4, 2)) < 0.01, "a returning player needs to bring nothing")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
