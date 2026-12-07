class_name Host
extends RefCounted
## The world host (Homeland's server module), independent of any transport.
##
## Owns the persistent world state, a zone manager (zones open when someone enters,
## sleep when empty, and are evicted when they've been empty a while), and a
## record per connected client. Clients send messages in; the host answers
## through `outbox` ([client id, message] pairs) for a transport to deliver.
## Solo play, LAN play and the tests all drive this same object.
##
## Like Homeland's host it validates every message: a client must have
## logged in, may only command its own Questers, and only in the zone they
## stand in. Each client hears only about the zone it is in: events, then
## per-tick changes to the creatures it can see (movement is only sent when
## it changes, and never echoed back to the player who reported it).

const ZONES_PER_STEP := 5  # Homeland updates at most 5 zones a frame, round-robin
const EVICT_AFTER := 30 * 120  # ticks a zone may sit empty before it's dropped
const SAVE_VERSION := 2

var world: Dictionary
var zones := {}  # map id -> zone
var _idle := {}  # map id -> ticks spent empty
var _sent := {}  # map id -> {creature id -> public fields last sent}
var _world_sent := {}
var clients := {}  # client id -> {name, state, map}
var outbox: Array = []
var _seed := 0
var _rr := 0
var steps := 0


static func new_world(seed: int) -> Host:
	var h := Host.new()
	h._seed = seed
	h.world = WorldState.create(seed)
	return h


# ---------------------------------------------------------------- sessions

## A transport says a client has connected (nothing happens until login).
func connect_client(cid: int) -> void:
	clients[cid] = {"name": "", "state": "none", "map": ""}


## A client has gone: its Questers leave the world and its account is kept.
func disconnect_client(cid: int) -> void:
	var cl = clients.get(cid)
	if cl == null:
		return
	if cl.state == "in":
		# Logging off lets go of every hand you held.
		var ids: Array = world.accounts.get(cl.name, {}).get("sheets", []).map(func(s): return s.id)
		var z = zones.get(cl.map)
		if z != null:
			ids.append_array(Zone.mine(z, cl.name))
		_store(cl)
		_leave_zone(cid)
		for id in ids:
			WorldState.unlink(world, id)
		_sync_world()
	if god_cid == cid:
		god_cid = -1  # the seat is free again
	_god_watch.erase(cid)
	clients.erase(cid)


func receive(cid: int, msg: Dictionary) -> void:
	var cl = clients.get(cid)
	if cl == null:
		return
	match msg.get("t", ""):
		"login":
			if cl.state != "none":
				return
			_login(cid, String(msg.get("name", "")).strip_edges().left(16), msg.get("sheets", []), String(msg.get("key", "")))
		"req":
			if cl.state != "in":
				return
			_request(cid, msg)
		"chat":
			if cl.state != "in":
				return
			var z: Dictionary = zones[cl.map]
			var ids := Zone.mine(z, cl.name)
			var text := String(msg.get("text", "")).left(120)
			if not ids.is_empty() and text != "":
				_to_zone(cl.map, {"t": "ev", "evs": [{"t": "say", "id": ids[0], "name": z.creatures[ids[0]].name, "text": text, "chat": true}]})
		"god":
			if cl.state == "in":
				_god_msg(cid, msg)
		"ping":
			_send(cid, {"t": "pong", "n": msg.get("n", 0)})
		"bye":
			disconnect_client(cid)


const LOCAL_CID := 1  # the console running the host (Game.LOCAL)


## Each guest account has a key, made when it's created and given only to
## that player (`welcome`). Their console keeps it and sends it back on
## login. Nobody else can take the name, and a player whose connection
## dropped can come straight back even before the host notices the old
## connection is gone: the right key replaces it (docs/WEB.md, reconnect).
func _login(cid: int, name: String, sheets: Array, key := "") -> void:
	# "host" is the hosting console's own account: a guest can't take it
	# (on a dedicated server nobody can; its ids aren't prefixed).
	if cid != LOCAL_CID and name.to_lower() == "host":
		_send(cid, {"t": "refused", "why": "That name is taken. Pick another."})
		return
	if name == "":
		_send(cid, {"t": "refused", "why": "Pick a name."})
		return
	var acct = world.accounts.get(name)
	var keyed: bool = cid != LOCAL_CID and acct != null and String(acct.get("key", "")) != ""
	if keyed and key != String(acct.key):
		_send(cid, {"t": "refused", "why": "That name belongs to someone else in this world."})
		return
	for other in clients.keys():
		if other != cid and clients[other].name == name and clients[other].state == "in":
			if not keyed:
				_send(cid, {"t": "refused", "why": "That name is already in this world."})
				return
			disconnect_client(other)  # their old connection, still hanging on
	if acct == null:
		if sheets.is_empty():
			_send(cid, {"t": "refused", "why": "No character to bring."})
			return
		acct = WorldState.add_account(world, name, _own_ids(name, sheets))
	if cid != LOCAL_CID and String(acct.get("key", "")) == "":
		acct.key = Crypto.new().generate_random_bytes(16).hex_encode()
	var cl: Dictionary = clients[cid]
	cl.name = name
	cl.state = "in"
	_send(cid, {"t": "welcome", "name": name, "ids": acct.sheets.map(func(s): return s.id), "world": _world_lite(),
		"key": String(acct.get("key", ""))})
	_enter_zone(cid, acct.map, Vector2(acct.x, acct.z), "arrive")


## Questers' ids must be unique in the world; a guest's carry their name.
func _own_ids(name: String, sheets: Array) -> Array:
	var out: Array = []
	for s in sheets:
		var c: Dictionary = s.duplicate(true)
		if name != "host":
			c.id = "%s/%s" % [name, c.id]
		out.append(c)
	return out


func _request(cid: int, msg: Dictionary) -> void:
	var cl: Dictionary = clients[cid]
	var z: Dictionary = zones[cl.map]
	var id: String = msg.get("id", "")
	var req: Dictionary = msg.get("req", {})
	var c = z.creatures.get(id)
	var rid: int = msg.get("rid", 0)
	# The host's only check of who may act on what: your own Quester, here.
	if c == null or c.kind != "quester" or c.owner != cl.name:
		if rid != 0:
			_send(cid, {"t": "ack", "rid": rid, "id": id})
		return
	var evs := Zone.request(z, id, req)
	_route(cl.map, evs)
	if rid != 0:
		_send(cid, {"t": "ack", "rid": rid, "id": id})


# ---------------------------------------------------------------- zones

func _zone(map: String) -> Dictionary:
	if not zones.has(map):
		_seed += 1
		zones[map] = Zone.create(world, map, _seed)
		_sent[map] = {}
	_idle[map] = 0
	return zones[map]


func _enter_zone(cid: int, map: String, at: Variant, how: String) -> void:
	var cl: Dictionary = clients[cid]
	var acct: Dictionary = world.accounts[cl.name]
	var z := _zone(map)
	cl.map = map
	acct.map = map
	if at != null and not FloorGen.walkable(z.def, at):
		at = null  # a floor rebuilt since you stood there: start at its start
	if z.def.has("grid") and (how == "fell" or Collapse.gone(z, at if at != null else Zone._v2(z.def.arrive))):
		at = Collapse.spot(z)  # dropped in from above, or the start has crumbled
	var evs := Zone.enter(z, acct.sheets, cl.name, at)
	# Everyone gets the full picture once on arrival (Homeland's object
	# appearance messages); after that, only what changes. A generated
	# floor's layout only exists here, so it travels with the picture.
	var msg := {"t": "zone", "map": map, "how": how, "tick": z.tick, "order": z.order.duplicate(),
		"creatures": _public_all(z), "world": _world_lite()}
	if z.def.has("grid"):
		msg.def = z.def.duplicate(true)
		msg.crumble = Collapse.picture(z)
	_send(cid, msg)
	for other in clients:
		if other != cid and clients[other].state == "in" and clients[other].map == map:
			_send(other, {"t": "appear", "map": map, "ids": evs[0].ids, "creatures": evs[0].ids.map(func(i): return _public(z.creatures[i]))})
	_route(map, evs.slice(1))


func _leave_zone(cid: int) -> void:
	var cl: Dictionary = clients[cid]
	var z = zones.get(cl.map)
	if z == null:
		return
	var ids := Zone.mine(z, cl.name)
	world.accounts[cl.name].sheets = Zone.leave(z, cl.name)
	for id in ids:
		_sent[cl.map].erase(id)
	# Everyone else sees them go; the traveller is already fading out.
	for other in clients:
		if other != cid and clients[other].state == "in" and clients[other].map == cl.map:
			_send(other, {"t": "depart", "map": cl.map, "ids": ids})


## Keep an account's sheets and place up to date (for saving).
func _store(cl: Dictionary) -> void:
	var z = zones.get(cl.map)
	if z == null:
		return
	var acct: Dictionary = world.accounts[cl.name]
	var ids := Zone.mine(z, cl.name)
	if ids.is_empty():
		return
	acct.sheets = Zone.sheets(z, cl.name)
	acct.map = cl.map
	acct.x = z.creatures[ids[0]].pos.x
	acct.z = z.creatures[ids[0]].pos.y


func _client_named(name: String) -> int:
	for cid in clients:
		if clients[cid].name == name and clients[cid].state == "in":
			return cid
	return -1


## Sends events to everyone in the zone, then acts on the ones that are
## the host's to carry out: travel between zones, and a party changing.
func _route(map: String, evs: Array) -> void:
	if evs.is_empty():
		return
	God.earn(world, evs)
	_to_zone(map, {"t": "ev", "evs": evs})
	for e in evs:
		match e.t:
			"travel":
				var cid := _client_named(e.owner)
				if cid >= 0 and clients[cid].map == map:
					_leave_zone(cid)
					var at: Variant = null
					if e.has("x"):
						at = Vector2(e.x, e.z)
					_enter_zone(cid, e.to, at, e.how)
			"hired":
				# The newcomer appears for everyone here, like an arrival.
				var z: Dictionary = zones[map]
				var pub := _public(z.creatures[e.id])
				_sent[map][e.id] = pub.duplicate(true)
				_to_zone(map, {"t": "appear", "map": map, "ids": [e.id], "creatures": [pub]})
			"dismissed":
				_sent[map].erase(e.id)
				_to_zone(map, {"t": "depart", "map": map, "ids": [e.id]})
	_sync_world()


# ---------------------------------------------------------------- god mode

## Who plays God: a client id, or -1 for nobody. A listen host is its own
## God. On a dedicated server the God is the player named by `god_name`
## (the server's --god flag; their account key guards the name), or, with
## no name set, whoever claims the empty seat first (G). The seat frees up
## when they log off.
var god_cid := -1
var god_name := ""
var _god_watch := {}  # client id -> the floor its eye is on
const GOD_VIEW_EVERY := 5  # host steps between views sent (6 a second)


func _god_msg(cid: int, msg: Dictionary) -> void:
	var cl: Dictionary = clients[cid]
	match String(msg.get("do", "")):
		"claim":
			if god_cid == -1 and (god_name == "" or god_name == cl.name):
				god_cid = cid
			_send(cid, {"t": "god", "role": god_cid == cid,
				"why": "" if god_cid == cid else "Someone else is God here." if god_cid != -1 else "This world's God is %s." % god_name})
		"release":
			if god_cid == cid:
				god_cid = -1
				_god_watch.erase(cid)
				_send(cid, {"t": "god", "role": false, "why": ""})
		"watch":
			if god_cid == cid:
				_god_watch[cid] = String(msg.get("map", ""))
		"close":
			_god_watch.erase(cid)
		"cast":
			if god_cid != cid:
				return
			var why := god_cast(String(msg.get("map", "")), String(msg.get("id", "")),
				Vector2(float(msg.get("x", 0.0)), float(msg.get("z", 0.0))), String(msg.get("target", "")))
			_send(cid, {"t": "god", "role": true, "cast": String(msg.get("id", "")), "why": why})


## Sends each watching God the floor it's looking at.
func _god_views() -> void:
	if _god_watch.is_empty() or steps % GOD_VIEW_EVERY != 0:
		return
	var floors := god_floors()
	for cid in _god_watch.keys():
		if not clients.has(cid) or cid != god_cid:
			_god_watch.erase(cid)
			continue
		var map: String = _god_watch[cid]
		if not floors.has(map):
			map = floors[0] if not floors.is_empty() else ""
		var view := God.view(world, zones[map]) if map != "" else {"chaos": God.chaos(world)}
		_send(cid, {"t": "godView", "floors": floors, "view": view})


## The host's own hand: a miracle cast into an occupied floor. Returns ""
## when it worked, or why it didn't.
func god_cast(map: String, id: String, at := Vector2.ZERO, target := "") -> String:
	var z: Dictionary = zones.get(map, {})
	if z.is_empty():
		return "Nobody's down there."
	var evs := God.cast(world, z, id, at, target)
	if not evs.is_empty() and evs[0].t == "rejected":
		return evs[0].why
	_route(map, evs)
	return ""


## The floors with players on them right now, shallowest first.
func god_floors() -> Array:
	var out: Array = []
	for map in zones:
		if Zone.dungeon(zones[map]) and not zones[map].order.is_empty():
			out.append(map)
	out.sort()
	return out


# ---------------------------------------------------------------- the beat

## One host frame (30 a second): update up to ZONES_PER_STEP occupied zones,
## round-robin, then send each client what changed where it is.
func step() -> void:
	steps += 1
	WorldState.tick_time(world)  # unanswered rescue requests lapse
	var live: Array = zones.keys().filter(func(m): return not zones[m].order.is_empty())
	live.sort()
	var n := mini(ZONES_PER_STEP, live.size())
	for i in n:
		var map: String = live[(_rr + i) % live.size()]
		_route(map, Zone.tick(zones[map]))
	if not live.is_empty():
		_rr = (_rr + n) % live.size()
	for map in zones.keys():
		if zones[map].order.is_empty():
			_idle[map] = int(_idle.get(map, 0)) + 1
			if _idle[map] > EVICT_AFTER or Collapse.done(zones[map]):  # nothing left of it
				zones.erase(map)
				_sent.erase(map)
		else:
			_deltas(map)
	_sync_world()
	_god_views()


## What a client may see of a creature.
static func _public(c: Dictionary) -> Dictionary:
	return c.duplicate(true)


func _public_all(z: Dictionary) -> Dictionary:
	var out := {}
	for id in z.creatures:
		out[id] = _public(z.creatures[id])
		_sent[z.map][id] = out[id].duplicate(true)
	return out


func _deltas(map: String) -> void:
	var z: Dictionary = zones[map]
	var sent: Dictionary = _sent[map]
	var changes := {}
	for id in z.creatures:
		var c: Dictionary = z.creatures[id]
		var last: Dictionary = sent.get(id, {})
		var diff := {}
		for k in c:
			if k == "sheet" and last.has("sheet") and c.kind == "quester" and c.sheet.hash() == last.sheet.hash():
				continue
			if not last.has(k) or typeof(last[k]) != typeof(c[k]) or last[k] != c[k]:
				diff[k] = c[k].duplicate(true) if c[k] is Dictionary or c[k] is Array else c[k]
		if not diff.is_empty():
			changes[id] = diff
			for k in diff:
				last[k] = diff[k].duplicate(true) if diff[k] is Dictionary or diff[k] is Array else diff[k]
			sent[id] = last
	if changes.is_empty():
		return
	for cid in clients:
		var cl: Dictionary = clients[cid]
		if cl.state != "in" or cl.map != map:
			continue
		# Never echo a player's own reported movement back to them.
		var mine := {}
		for id in changes:
			var d: Dictionary = changes[id]
			if z.creatures[id].get("owner", "") == cl.name:
				d = d.duplicate()
				d.erase("pos")
				d.erase("facing")
				if d.is_empty():
					continue
			mine[id] = d
		if not mine.is_empty():
			_send(cid, {"t": "delta", "map": map, "tick": z.tick, "c": mine})


func _world_lite() -> Dictionary:
	var purses := {}
	for n in world.accounts:
		purses[n] = {"bol": int(world.accounts[n].get("bol", 0)), "dive": int(world.accounts[n].get("dive", 0)),
			"rescues": int(world.accounts[n].get("rescues", 0))}
	var lost := {}
	for n in world.get("lost", {}):
		lost[n] = {"items": world.lost[n].items.size(), "bol": int(world.lost[n].bol)}
	return {"stage": world.stage, "flags": world.flags.duplicate(), "accounts": purses,
		"incidents": world.incidents.duplicate(true), "news": world.news.duplicate(), "ended": world.ended,
		"chains": world.get("chains", []).duplicate(true), "chaos": God.chaos(world),
		"rescues": world.get("rescues", []).map(func(r): return {"name": r.name, "map": r.map, "owner": r.owner}), "lost": lost}


func _sync_world() -> void:
	var lite := _world_lite()
	if lite.hash() == _world_sent.hash():
		return
	_world_sent = lite
	for cid in clients:
		if clients[cid].state == "in":
			_send(cid, {"t": "world", "world": lite.duplicate(true)})


func _send(cid: int, msg: Dictionary) -> void:
	outbox.append([cid, msg])


func _to_zone(map: String, msg: Dictionary) -> void:
	for cid in clients:
		if clients[cid].state == "in" and clients[cid].map == map:
			_send(cid, msg.duplicate(true))


# ---------------------------------------------------------------- saving

## The whole world as text-safe data (Vector2s survive via var_to_str).
func save_data() -> Dictionary:
	for cid in clients:
		if clients[cid].state == "in":
			_store(clients[cid])
	return {"version": SAVE_VERSION, "seed": _seed, "world": world.duplicate(true)}


func save_to(path: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(var_to_str(save_data()))
	return OK


static func load_from(path: String) -> Host:
	if not FileAccess.file_exists(path):
		return null
	var data = str_to_var(FileAccess.get_file_as_string(path))
	if not (data is Dictionary) or int(data.get("version", 0)) != SAVE_VERSION:
		return null
	var h := Host.new()
	h._seed = int(data.seed)
	h.world = data.world
	return h
