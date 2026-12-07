class_name Client
extends RefCounted
## A player's console (Homeland's client module), independent of transport.
##
## Keeps a mirror of the zone it's in, built from the host's messages: a full
## picture on arrival, then per-tick changes. The mirror has the same shape
## as a host zone, so the presentation (and Zone's read-only helpers) can use
## it directly. Requests go out with an id; like Homeland's WaitMessage
## state, a Quester with a request in flight can't send another until the
## host answers. Movement is only reported when it changes.

var name := ""
var mine: Array = []  # ids of this player's Questers
var zone: Dictionary = {}  # the mirror
var story: Dictionary = {}  # what the player knows of the world
var pending: Dictionary = {}  # the next zone, held until the screen is dark
var refused := ""
var key := ""  # this account's key on this host (see Host._login)
var god := false  # this player holds the God seat (Host.god_cid)
var god_floors: Array = []
var god_view: Dictionary = {}  # the floor God's eye is on, as the host last sent it
var outbox: Array = []
var waiting := {}  # quester id -> request id in flight
var ping_ms := 0
var _rid := 0
var _last_move := {}
var _ping_at := {}
var _held: Array = []  # events for the zone we're travelling to
## Smoothing for other creatures' movement. `delay` is how far in the past
## (in host ticks) they're drawn: 0 when the host is in this process.
var interp := Interp.new()
var delay := 0.0
var clock := 0.0  # our estimate of the host's tick, advanced every frame


func login(player_name: String, sheets: Array = [], account_key := "") -> void:
	name = player_name
	key = account_key
	outbox.append({"t": "login", "name": player_name, "sheets": sheets, "key": account_key})


func in_world() -> bool:
	return not zone.is_empty()


## Sends a request for one of this player's Questers. Returns false if it
## wasn't sent (not ours, or still waiting on the host's answer).
func request(id: String, req: Dictionary) -> bool:
	if not mine.has(id):
		return false
	if req.type == "move":
		var key := Vector3(snappedf(req.x, 0.01), snappedf(req.z, 0.01), snappedf(atan2(req.get("fx", 0.0), req.get("fz", 0.0)), 0.05))
		if _last_move.get(id) == key:
			return false
		_last_move[id] = key
		var c = zone.get("creatures", {}).get(id)
		if c != null:
			c.pos = Vector2(req.x, req.z)  # our own position is ours to report
			if req.has("fx") and Vector2(req.fx, req.fz).length() > 0.01:
				c.facing = Vector2(req.fx, req.fz).normalized()
		outbox.append({"t": "req", "rid": 0, "id": id, "req": req})
		return true
	if waiting.has(id):
		return false
	_rid += 1
	waiting[id] = _rid
	outbox.append({"t": "req", "rid": _rid, "id": id, "req": req})
	return true


## God's requests: claim or release the seat, say which floor the eye is
## on (or close it), and cast.
func god_do(what: String, extra := {}) -> void:
	var m := {"t": "god", "do": what}
	m.merge(extra)
	outbox.append(m)


func chat(text: String) -> void:
	outbox.append({"t": "chat", "text": text})


func ping(now_ms: int) -> void:
	_ping_at[now_ms] = true
	outbox.append({"t": "ping", "n": now_ms})


## Takes one message from the host. Returns the events it carried (for the
## presentation to perform), with a few of the client's own mixed in.
func receive(msg: Dictionary) -> Array:
	match msg.t:
		"welcome":
			name = msg.name
			mine = msg.ids
			story = msg.world
			key = String(msg.get("key", key))
			return [{"t": "welcome"}]
		"god":
			god = bool(msg.get("role", false))
			return [{"t": "godRole", "role": god, "why": String(msg.get("why", "")), "cast": String(msg.get("cast", ""))}]
		"godView":
			god_floors = msg.get("floors", [])
			god_view = msg.get("view", {})
			return []
		"refused":
			refused = msg.why
			return [{"t": "refused", "why": msg.why}]
		"zone":
			var z := _mirror(msg)
			if zone.is_empty():
				zone = z
				clock = float(z.tick)
				return [{"t": "entered", "how": msg.how}]
			pending = z
			return []
		"appear":
			var z := _for_map(msg.map)
			if z.is_empty():
				return []
			for i in msg.ids.size():
				var id: String = msg.ids[i]
				z.creatures[id] = msg.creatures[i]
				if not z.order.has(id):
					z.order.append(id)
			return _now_or_held(z, [{"t": "appear", "ids": msg.ids}])
		"depart":
			var z := _for_map(msg.map)
			if z.is_empty():
				return []
			for id in msg.ids:
				z.creatures.erase(id)
				z.order.erase(id)
				interp.forget(id)
			return _now_or_held(z, [{"t": "depart", "ids": msg.ids}])
		"delta":
			var z := _for_map(msg.map)
			if z.is_empty():
				return []
			z.tick = msg.tick
			if is_same(z, zone):
				_sync_clock(float(msg.tick))
			for id in msg.c:
				var c = z.creatures.get(id)
				if c == null:
					z.creatures[id] = msg.c[id]
					continue
				for k in msg.c[id]:
					c[k] = msg.c[id][k]
				if msg.c[id].has("pos") and is_same(z, zone) and not mine.has(id):
					interp.push(id, float(msg.tick), c.pos, c.get("facing", Vector2(0, 1)))
			return []
		"world":
			story = msg.world
			if not zone.is_empty():
				zone.world = story
			return []
		"ev":
			for e in msg.evs:
				if e.t == "hired" and e.owner == name and not mine.has(e.id):
					mine.append(e.id)
				elif e.t == "dismissed" and e.owner == name:
					mine.erase(e.id)
			# Once the host has moved us on, what it says is about the new place.
			if not pending.is_empty():
				var now: Array = []
				for e in msg.evs:
					if e.t == "travel" or e.t == "ending":
						now.append(e)
					else:
						_held.append(e)
				return now
			return msg.evs
		"ack":
			if waiting.get(msg.id) == msg.rid:
				waiting.erase(msg.id)
			return []
		"pong":
			ping_ms = Time.get_ticks_msec() - int(msg.n)
			return []
	return []


## Swaps in the zone the host moved us to (call while the screen is dark).
## Returns the events that happened there while we were on the way.
func arrive() -> Array:
	if pending.is_empty():
		return []
	zone = pending
	pending = {}
	interp.clear()
	clock = float(zone.tick)
	_last_move.clear()
	waiting.clear()
	var out := _held
	_held = []
	return out


## Moves our host clock on by a frame's worth of ticks.
func advance(dt: float) -> void:
	clock += dt * Zone.TICK_RATE


## Keeps the clock close to the host's without jumping: small drift is
## eased out, a big gap (a stall, a new zone) snaps.
func _sync_clock(tick: float) -> void:
	if absf(tick - clock) > 15.0:
		clock = tick
	else:
		clock += (tick - clock) * 0.1


## Where to draw a creature that isn't ours: smoothed, a little in the past.
## [pos, facing]; the mirror's own values if there's no history.
func view(id: String) -> Array:
	var c = zone.get("creatures", {}).get(id)
	if c == null:
		return []
	if delay <= 0.0 or mine.has(id):
		return [c.pos, c.get("facing", Vector2(0, 1))]
	var s := interp.sample(id, clock - delay)
	return s if not s.is_empty() else [c.pos, c.get("facing", Vector2(0, 1))]


func _for_map(map: String) -> Dictionary:
	if not pending.is_empty() and pending.map == map:
		return pending
	if not zone.is_empty() and zone.map == map:
		return zone
	return {}


func _now_or_held(z: Dictionary, evs: Array) -> Array:
	if is_same(z, pending):
		_held.append_array(evs)
		return []
	return evs


func _mirror(msg: Dictionary) -> Dictionary:
	return {
		"map": msg.map, "def": msg.get("def", WorldDef.MAPS[msg.map]), "tick": msg.tick,
		"order": msg.order, "creatures": msg.creatures, "world": msg.world,
		"talking": {}, "camp": {}, "crumble": msg.get("crumble", {}),
	}
