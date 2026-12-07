class_name WorldState
extends RefCounted
## The persistent world (Homeland's world state, above any one zone).
##
## Holds what outlives a map: story flags, incident progress, the stage,
## every player's account (characters, coin, where they stand) and the news.
## Zones read and write its flags; everything that changes the story goes
## through apply() so incidents notice. Pure data and functions: the host
## owns it, clients only see the events it returns.
##
## There is no clock. As Homeland's world does, it moves on when incidents
## resolve: each one resolved (done or failed) is a stage, an incident left
## open too long fails when the world reaches its fail_stage, and when every
## incident has resolved the world reaches its ending.


## A new world. `party`, if given, becomes the host player's account.
static func create(seed: int, party: Array = []) -> Dictionary:
	var v := {
		"seed": seed,
		"stage": 0,
		"flags": {},
		## Each player's characters, coin and place: name -> {sheets, bol, map, x, z}.
		"accounts": {},
		"incidents": {},
		"news": [],
		"ended": false,
		"time": 0,  # host ticks the world has run (rescue requests expire by it)
		"rescues": [],  # packs left on dungeon floors, waiting to be found
		"lost": {},  # name -> {items, bol}: what the lost-property keeper holds
		"next_rescue": 1,
		"chains": [],  # hand-holding chains: arrays of character ids, the head first
	}
	for id in WorldDef.INCIDENTS:
		var inc: Dictionary = WorldDef.INCIDENTS[id]
		v.incidents[id] = {"state": "open", "known": inc.get("known", false)}
	_log(v, "A new world begins.")
	if not party.is_empty():
		add_account(v, "host", party)
	return v


static func home_map() -> String:
	for id in WorldDef.MAPS:
		if WorldDef.MAPS[id].get("home", false):
			return id
	return WorldDef.MAPS.keys()[0]


static func add_account(v: Dictionary, name: String, sheets: Array) -> Dictionary:
	var home := home_map()
	var arrive: Array = WorldDef.MAPS[home].arrive
	v.accounts[name] = {"sheets": sheets.duplicate(true), "bol": WorldDef.START_BOL, "map": home,
		"x": float(arrive[0]), "z": float(arrive[1])}
	return v.accounts[name]


# ---------------------------------------------------------------- queries

static func flag(v: Dictionary, f: String) -> bool:
	return v.flags.get(f, false)


## Does a condition hold? {"flag": f or [..], "not": f or [..]}
static func holds(v: Dictionary, cond: Dictionary) -> bool:
	for f in _as_list(cond.get("flag", [])):
		if not flag(v, f):
			return false
	for f in _as_list(cond.get("not", [])):
		if flag(v, f):
			return false
	return true


static func _as_list(x: Variant) -> Array:
	return x if x is Array else [x]


static func bol(v: Dictionary, owner: String) -> int:
	return int(v.accounts.get(owner, {}).get("bol", 0))


## Can this player meet `needs`? Story flags, their coin, and an item one of
## them carries (`has_item`: Callable id -> bool).
static func meets(v: Dictionary, needs: Dictionary, owner: String, has_item: Callable) -> bool:
	if not holds(v, needs):
		return false
	if needs.has("bol") and bol(v, owner) < int(needs.bol):
		return false
	if needs.has("item") and not has_item.call(String(needs.item)):
		return false
	return true


## The story's outcomes. Job-board requests are side work: they don't move
## the world's stage or count toward its ending.
static func outcomes(v: Dictionary) -> Dictionary:
	var out := {}
	for id in v.incidents:
		if story(id):
			out[id] = v.incidents[id].state
	return out


static func story(id: String) -> bool:
	return WorldDef.INCIDENTS[id].get("kind", "") != "request"


## The incident's steps as [{text, done}], for the journal.
static func steps(v: Dictionary, id: String) -> Array:
	return WorldDef.INCIDENTS[id].steps.map(func(s): return {"text": s.text, "done": flag(v, s.when)})


## One line per incident for the notice board, Homeland-style.
static func board(v: Dictionary) -> Array:
	var out: Array = []
	for id in WorldDef.INCIDENTS:
		var inc: Dictionary = WorldDef.INCIDENTS[id]
		out.append({"id": id, "line": inc.board[v.incidents[id].state], "state": v.incidents[id].state})
	return out


## Coin picked up in a dungeon and not yet carried out.
static func carried(v: Dictionary, owner: String) -> int:
	return int(v.accounts.get(owner, {}).get("dive", 0))


## Open rescue requests, for the notice board.
static func rescue_lines(v: Dictionary) -> Array:
	return v.get("rescues", []).map(func(r): return "RESCUE: %s fell on %s. Their pack is still down there." % [r.name, WorldDef.MAPS[r.map].name])


# ---------------------------------------------------------------- changes

## Applies story effects for `owner` (the zone-level ones are handled by the
## caller and skipped here). Returns events.
static func apply(v: Dictionary, ops: Array, owner := "") -> Array:
	var events: Array = []
	for op in ops:
		if op.has("set"):
			if not flag(v, op.set):
				v.flags[op.set] = true
				events.append({"t": "flag", "flag": op.set, "on": true})
		elif op.has("clear"):
			if flag(v, op.clear):
				v.flags.erase(op.clear)
				events.append({"t": "flag", "flag": op.clear, "on": false})
		elif op.has("learn"):
			events.append_array(learn(v, op.learn))
		elif op.has("bol"):
			events.append_array(add_bol(v, owner, int(op.bol)))
		elif op.has("news"):
			_log(v, op.news)
	events.append_array(_progress(v))
	return events


static func add_bol(v: Dictionary, owner: String, amount: int) -> Array:
	var acct = v.accounts.get(owner)
	if acct == null or amount == 0:
		return []
	acct.bol = maxi(0, int(acct.get("bol", 0)) + amount)
	return [{"t": "purse", "owner": owner, "bol": acct.bol, "change": amount}]


## Coin found in a dungeon is carried, not banked, until you walk out.
## `items`: the loot instance(s) picked up with it (a Dictionary or an Array).
static func add_carried(v: Dictionary, owner: String, amount: int, items: Variant = []) -> Array:
	var acct = v.accounts.get(owner)
	if acct == null or amount == 0:
		return []
	acct.dive = maxi(0, int(acct.get("dive", 0)) + amount)
	# The haul: what you carry, piece by piece (each counts the floors it fell).
	if not acct.has("haul"):
		acct.haul = []
	if items is Dictionary:
		items = [] if items.is_empty() else [items]
	acct.haul.append_array(items)
	var total := func() -> int:
		var t := 0
		for it in acct.haul:
			t += int(it.value)
		return t
	while not acct.haul.is_empty() and total.call() > int(acct.dive):
		acct.haul.pop_back()  # spilled
	return [{"t": "purse", "owner": owner, "bol": int(acct.get("bol", 0)), "change": amount, "carried": acct.dive}]


## Out of the dungeon alive: what you carried is yours.
static func bank(v: Dictionary, owner: String) -> Array:
	var amount := carried(v, owner)
	if amount <= 0:
		return []
	var acct: Dictionary = v.accounts[owner]
	acct.dive = 0
	var haul: Array = acct.get("haul", [])
	acct.haul = []
	var floors := int(acct.get("dive_fell", 0))  # floors you fell this dive
	acct.dive_fell = 0
	var fell := 0
	for it in haul:
		fell = maxi(fell, int(it.get("fell", 0)))
	add_trophies(v, owner, haul)
	var events := add_bol(v, owner, amount)
	events.append({"t": "banked", "owner": owner, "amount": amount, "items": haul.size(), "fell": fell, "floors": floors})
	return events


## Trophies: banked junk that fell floors to get here (kept, capped).
static func add_trophies(v: Dictionary, owner: String, items: Array) -> void:
	var acct = v.accounts.get(owner)
	if acct == null:
		return
	if not acct.has("trophies"):
		acct.trophies = []
	for it in items:
		if int(it.get("fell", 0)) > 0:
			acct.trophies.append(it)
	while acct.trophies.size() > 50:
		acct.trophies.pop_front()


## Bonked: about half of what you carry spills. Whole pieces fall out, last
## grabbed first; returns {amount, items} (amount alone if the haul is bare).
static func spill(v: Dictionary, owner: String) -> Dictionary:
	var acct = v.accounts.get(owner)
	if acct == null:
		return {"amount": 0, "items": []}
	var want := int(int(acct.get("dive", 0)) * WorldDef.BONK_SPILL)
	var haul: Array = acct.get("haul", [])
	var out: Array = []
	var amount := 0
	while amount < want and not haul.is_empty():
		var it: Dictionary = haul.pop_back()
		out.append(it)
		amount += int(it.value)
	if out.is_empty():
		amount = want
	amount = mini(amount, int(acct.get("dive", 0)))
	acct.dive = int(acct.get("dive", 0)) - amount
	return {"amount": amount, "items": out}


## Falling a floor: everything you carry has fallen one more.
static func fall_haul(v: Dictionary, owner: String) -> void:
	var acct = v.accounts.get(owner)
	if acct == null:
		return
	for it in acct.get("haul", []):
		Loot.fell(it)
	acct.dive_fell = int(acct.get("dive_fell", 0)) + 1


## Clears what you carried (it's in your pack now, or gone).
static func drop_haul(v: Dictionary, owner: String) -> void:
	var acct = v.accounts.get(owner)
	if acct != null:
		acct.dive = 0
		acct.haul = []
		acct.dive_fell = 0


## The fallen leave their pack on the floor: a rescue request anyone can
## answer until it expires. Returns the request.
static func post_rescue(v: Dictionary, owner: String, name: String, map: String, items: Array, bol: int, haul := []) -> Dictionary:
	var r := {"id": int(v.get("next_rescue", 1)), "owner": owner, "name": name, "map": map,
		"items": items.duplicate(), "bol": bol, "haul": haul.duplicate(true), "expires": int(v.get("time", 0)) + WorldDef.RESCUE_TICKS}
	v.next_rescue = int(r.id) + 1
	if not v.has("rescues"):
		v.rescues = []
	v.rescues.append(r)
	_log(v, "%s fell on %s and left their pack behind." % [name, WorldDef.MAPS[map].name])
	return r


static func rescue(v: Dictionary, id: int) -> Dictionary:
	for r in v.get("rescues", []):
		if int(r.id) == id:
			return r
	return {}


static func close_rescue(v: Dictionary, id: int) -> void:
	v.rescues = v.get("rescues", []).filter(func(r): return int(r.id) != id)


## Into the lost-property keeper's hands, for `owner` to collect in town.
static func add_lost(v: Dictionary, owner: String, items: Array, bol: int) -> void:
	if not v.has("lost"):
		v.lost = {}
	var l: Dictionary = v.lost.get(owner, {"items": [], "bol": 0})
	l.items.append_array(items)
	l.bol = int(l.bol) + bol
	v.lost[owner] = l


## Time passes; requests nobody answered lapse, and the pack is gone.
static func tick_time(v: Dictionary) -> Array:
	v.time = int(v.get("time", 0)) + 1
	var events: Array = []
	for r in v.get("rescues", []).duplicate():
		if int(v.time) >= int(r.expires):
			close_rescue(v, int(r.id))
			_log(v, "Nobody found %s's pack on %s. It's gone." % [r.name, WorldDef.MAPS[r.map].name])
			events.append({"t": "rescueLapsed", "owner": r.owner, "name": r.name})
	return events


static func set_flag(v: Dictionary, f: String) -> Array:
	return apply(v, [{"set": f}])


static func learn(v: Dictionary, id: String) -> Array:
	var inc: Dictionary = v.incidents[id]
	if inc.known:
		return []
	inc.known = true
	return [{"t": "learned", "incident": id, "title": WorldDef.INCIDENTS[id].title}]


## Checks every open incident against the flags. Doing a step is also how
## you find out about an incident you hadn't heard of.
static func _progress(v: Dictionary) -> Array:
	var events: Array = []
	var resolved := false
	for id in WorldDef.INCIDENTS:
		var inc: Dictionary = v.incidents[id]
		if inc.state != "open":
			continue
		var def: Dictionary = WorldDef.INCIDENTS[id]
		var any := false
		for s in def.steps:
			if flag(v, s.when):
				any = true
				if not inc.get("seen_" + s.when, false):
					inc["seen_" + s.when] = true
					events.append({"t": "step", "incident": id, "text": s.text})
		if any and not inc.known:
			events.append_array(learn(v, id))
		if flag(v, def.steps.back().when):
			inc.state = "done"
			resolved = true
			_log(v, def.board.done)
			events.append({"t": "incident", "incident": id, "state": "done", "title": def.title})
	if resolved:
		events.append_array(_advance(v))
	return events


## The world moves on to the stage matching how many incidents have
## resolved. Reaching an incident's fail_stage fails it, which resolves it
## too, so one advance can cascade. When nothing is open, the world ends.
static func _advance(v: Dictionary) -> Array:
	var events: Array = []
	while true:
		var stage: int = outcomes(v).values().filter(func(s): return s != "open").size()
		if stage == int(v.stage):
			break
		v.stage = stage
		for s in range(1, stage + 1):
			v.flags["stage%d" % s] = true
		_log(v, "The world is changing.")
		events.append({"t": "stage", "stage": stage})
		for id in WorldDef.INCIDENTS:
			var inc: Dictionary = v.incidents[id]
			var def: Dictionary = WorldDef.INCIDENTS[id]
			if inc.state == "open" and def.has("fail_stage") and stage >= int(def.fail_stage):
				inc.state = "failed"
				inc.known = true
				_log(v, def.board.failed)
				events.append({"t": "incident", "incident": id, "state": "failed", "title": def.title})
				for op in def.get("fail_ops", []):
					if op.has("set"):
						v.flags[op.set] = true
	if not v.ended and outcomes(v).values().all(func(s): return s != "open"):
		v.ended = true
		var end := WorldDef.ending(outcomes(v))
		_log(v, end.title)
		events.append({"t": "ending", "title": end.title, "text": end.text, "outcomes": outcomes(v)})
	return events


static func _log(v: Dictionary, line: String) -> void:
	v.news.append(line)
	if v.news.size() > 40:
		v.news.pop_front()


# ---------------------------------------------------------------- chains

## The chain this character holds hands in (head first), or [] if none.
static func chain_of(v: Dictionary, id: String) -> Array:
	for ch in v.get("chains", []):
		if ch.has(id):
			return ch
	return []


## `a` takes `b`'s hand: a (with any chain of its own) joins the end of b's
## chain. False if it would be too long, or they already hold hands.
static func link(v: Dictionary, a: String, b: String) -> bool:
	if not v.has("chains"):
		v.chains = []
	var ca := chain_of(v, a)
	var cb := chain_of(v, b)
	if not ca.is_empty() and ca == cb:
		return false
	var joined: Array = (cb if not cb.is_empty() else [b]) + (ca if not ca.is_empty() else [a])
	if joined.size() > WorldDef.CHAIN_MAX:
		return false
	v.chains.erase(ca)
	v.chains.erase(cb)
	v.chains.append(joined)
	return true


## Lets go: the character leaves its chain; a chain of one is no chain.
static func unlink(v: Dictionary, id: String) -> bool:
	var ch := chain_of(v, id)
	if ch.is_empty():
		return false
	ch.erase(id)
	if ch.size() < 2:
		v.chains.erase(ch)
	return true
