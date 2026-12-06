class_name Host
extends RefCounted
## The world host (Homeland's server module), independent of any transport.
##
## Owns the persistent Vale, a zone manager (zones open when someone enters,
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
const SAVE_VERSION := 1

var vale: Dictionary
var zones := {}  # map id -> zone
var _idle := {}  # map id -> ticks spent empty
var _sent := {}  # map id -> {creature id -> public fields last sent}
var _vale_sent := {}
var clients := {}  # client id -> {name, state, map, asleep}
var outbox: Array = []
var _seed := 0
var _rr := 0
var steps := 0


static func new_world(seed: int) -> Host:
	var h := Host.new()
	h._seed = seed
	h.vale = Vale.create(seed)
	return h


# ---------------------------------------------------------------- sessions

## A transport says a client has connected (nothing happens until login).
func connect_client(cid: int) -> void:
	clients[cid] = {"name": "", "state": "none", "map": "", "asleep": false}


## A client has gone: its Questers leave the world and its account is kept.
func disconnect_client(cid: int) -> void:
	var cl = clients.get(cid)
	if cl == null:
		return
	if cl.state == "in":
		_store(cl)
		_leave_zone(cid)
	clients.erase(cid)
	_check_night()


func receive(cid: int, msg: Dictionary) -> void:
	var cl = clients.get(cid)
	if cl == null:
		return
	match msg.get("t", ""):
		"login":
			if cl.state != "none":
				return
			_login(cid, String(msg.get("name", "")).strip_edges().left(16), msg.get("sheets", []))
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
		"ping":
			_send(cid, {"t": "pong", "n": msg.get("n", 0)})
		"bye":
			disconnect_client(cid)


func _login(cid: int, name: String, sheets: Array) -> void:
	if name == "" or clients.values().any(func(c): return c.name == name and c.state == "in"):
		_send(cid, {"t": "refused", "why": "That name is already in this world." if name != "" else "Pick a name."})
		return
	var acct = vale.accounts.get(name)
	if acct == null:
		if sheets.is_empty():
			_send(cid, {"t": "refused", "why": "No character to bring."})
			return
		acct = Vale.add_account(vale, name, _own_ids(name, sheets))
	var cl: Dictionary = clients[cid]
	cl.name = name
	cl.state = "in"
	_send(cid, {"t": "welcome", "name": name, "ids": acct.sheets.map(func(s): return s.id), "vale": _vale_lite()})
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
		zones[map] = Zone.create(vale, map, _seed)
		_sent[map] = {}
	_idle[map] = 0
	return zones[map]


func _enter_zone(cid: int, map: String, at: Vector2, how: String) -> void:
	var cl: Dictionary = clients[cid]
	var acct: Dictionary = vale.accounts[cl.name]
	var z := _zone(map)
	cl.map = map
	cl.asleep = false
	acct.map = map
	var evs := Zone.enter(z, acct.sheets, cl.name, at)
	# Everyone gets the full picture once on arrival (Homeland's object
	# appearance messages); after that, only what changes.
	_send(cid, {"t": "zone", "map": map, "how": how, "tick": z.tick, "gust": z.gust, "order": z.order.duplicate(),
		"creatures": _public_all(z), "vale": _vale_lite()})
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
	vale.accounts[cl.name].sheets = Zone.leave(z, cl.name)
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
	var acct: Dictionary = vale.accounts[cl.name]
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
## the host's to carry out: travel between zones, and the night.
func _route(map: String, evs: Array) -> void:
	if evs.is_empty():
		return
	_to_zone(map, {"t": "ev", "evs": evs})
	for e in evs:
		match e.t:
			"travel":
				var cid := _client_named(e.owner)
				if cid >= 0 and clients[cid].map == map:
					_leave_zone(cid)
					_enter_zone(cid, e.to, Vector2(e.x, e.z), e.how)
			"asleep":
				var cid := _client_named(e.owner)
				if cid >= 0:
					clients[cid].asleep = true
					clients[cid].wake_at = [e.map, e.x, e.z]
					_check_night()
			"incident", "flag", "learned", "purse", "day", "stage", "ending":
				pass
	_sync_vale()


## The day only turns when everyone in the world has gone to sleep.
func _check_night() -> void:
	var ins: Array = clients.values().filter(func(c): return c.state == "in")
	if ins.is_empty() or ins.any(func(c): return not c.asleep):
		if not ins.is_empty():
			var waiting: int = ins.filter(func(c): return not c.asleep).size()
			for cid in clients:
				if clients[cid].state == "in" and clients[cid].asleep:
					_send(cid, {"t": "ev", "evs": [{"t": "waitingNight", "awake": waiting}]})
		return
	var evs := Vale.new_day(vale)
	# A new day reloads every place: foes rise again, the world's changes show.
	var wake := {}
	for cid in clients:
		if clients[cid].state == "in":
			_store(clients[cid])
			wake[cid] = clients[cid].wake_at
	for cid in wake:
		_send(cid, {"t": "ev", "evs": evs})
	for cid in wake:
		_leave_zone(cid)
	zones.clear()
	_sent.clear()
	for cid in wake:
		var w: Array = wake[cid]
		_send(cid, {"t": "ev", "evs": [{"t": "travel", "owner": clients[cid].name, "to": w[0], "x": w[1], "z": w[2], "how": "morning",
			"name": ValeDef.MAPS[w[0]].name}]})
		_enter_zone(cid, w[0], Vector2(w[1], w[2]), "morning")
	_sync_vale()


# ---------------------------------------------------------------- the beat

## One host frame (30 a second): update up to ZONES_PER_STEP occupied zones,
## round-robin, then send each client what changed where it is.
func step() -> void:
	steps += 1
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
			if _idle[map] > EVICT_AFTER:
				zones.erase(map)
				_sent.erase(map)
		else:
			_deltas(map)
	_sync_vale()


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
			_send(cid, {"t": "delta", "map": map, "tick": z.tick, "gust": z.gust, "c": mine})


func _vale_lite() -> Dictionary:
	return {"day": vale.day, "stage": vale.stage, "flags": vale.flags.duplicate(), "bol": vale.bol,
		"incidents": vale.incidents.duplicate(true), "news": vale.news.duplicate(), "ended": vale.ended}


func _sync_vale() -> void:
	var lite := _vale_lite()
	if lite.hash() == _vale_sent.hash():
		return
	_vale_sent = lite
	for cid in clients:
		if clients[cid].state == "in":
			_send(cid, {"t": "vale", "vale": lite.duplicate(true)})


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
	return {"version": SAVE_VERSION, "seed": _seed, "vale": vale.duplicate(true)}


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
	h.vale = data.vale
	return h
