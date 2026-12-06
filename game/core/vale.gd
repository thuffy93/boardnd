class_name Vale
extends RefCounted
## The persistent world (Homeland's world state, above any one zone).
##
## Holds what outlives a map: story flags, incident progress, the day and
## stage, the purse, the party's sheets, and the news. Zones read and write
## its flags; everything that changes the story goes through apply() so
## incidents notice. Pure data and functions: the host owns it, clients only
## see the events it returns.


## A new world. `party`, if given, becomes the host player's account.
static func create(seed: int, party: Array = []) -> Dictionary:
	var v := {
		"seed": seed,
		"day": 1,
		"stage": 0,
		"flags": {},
		"bol": ValeDef.START_BOL,
		## Each player's characters and where they were: name -> {sheets, map, x, z}.
		"accounts": {},
		"incidents": {},
		"news": [],
		"ended": false,
	}
	for id in ValeDef.INCIDENTS:
		var inc: Dictionary = ValeDef.INCIDENTS[id]
		v.incidents[id] = {"state": "open", "known": inc.get("known", false)}
	_log(v, "Day 1. The Waystone has gone dark.")
	if not party.is_empty():
		add_account(v, "host", party)
	return v


static func add_account(v: Dictionary, name: String, sheets: Array) -> Dictionary:
	var arrive: Array = ValeDef.MAPS.hollow.arrive
	v.accounts[name] = {"sheets": sheets.duplicate(true), "map": "hollow", "x": float(arrive[0]), "z": float(arrive[1])}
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


## Can `rating` (a Callable: name -> int, for whoever acts) meet `needs`?
static func meets(v: Dictionary, needs: Dictionary, rating: Callable) -> bool:
	if not holds(v, needs):
		return false
	for k in needs:
		if k in ["flag", "not"]:
			continue
		if k == "bol":
			if int(v.bol) < int(needs.bol):
				return false
		elif int(rating.call(k)) < int(needs[k]):
			return false
	return true


static func outcomes(v: Dictionary) -> Dictionary:
	var out := {}
	for id in v.incidents:
		out[id] = v.incidents[id].state
	return out


## The incident's steps as [{text, done}], for the journal.
static func steps(v: Dictionary, id: String) -> Array:
	return ValeDef.INCIDENTS[id].steps.map(func(s): return {"text": s.text, "done": flag(v, s.when)})


static func days_left(v: Dictionary) -> int:
	return ValeDef.LAST_DAY - int(v.day)


## One line per incident for the notice board, Homeland-style.
static func board(v: Dictionary) -> Array:
	var out: Array = []
	for id in ValeDef.INCIDENTS:
		var inc: Dictionary = ValeDef.INCIDENTS[id]
		out.append({"id": id, "line": inc.board[v.incidents[id].state], "state": v.incidents[id].state})
	return out


# ---------------------------------------------------------------- changes

## Applies story effects (the zone-level ones are handled by the caller and
## skipped here). Returns events.
static func apply(v: Dictionary, ops: Array) -> Array:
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
			v.bol = maxi(0, int(v.bol) + int(op.bol))
			events.append({"t": "purse", "bol": v.bol, "change": int(op.bol)})
		elif op.has("news"):
			_log(v, op.news)
	events.append_array(_progress(v))
	return events


static func set_flag(v: Dictionary, f: String) -> Array:
	return apply(v, [{"set": f}])


static func learn(v: Dictionary, id: String) -> Array:
	var inc: Dictionary = v.incidents[id]
	if inc.known:
		return []
	inc.known = true
	return [{"t": "learned", "incident": id, "title": ValeDef.INCIDENTS[id].title}]


## Checks every open incident against the flags. Doing a step is also how
## you find out about an incident you hadn't heard of.
static func _progress(v: Dictionary) -> Array:
	var events: Array = []
	for id in ValeDef.INCIDENTS:
		var inc: Dictionary = v.incidents[id]
		if inc.state != "open":
			continue
		var def: Dictionary = ValeDef.INCIDENTS[id]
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
			_log(v, "Day %d. %s" % [v.day, def.board.done])
			events.append({"t": "incident", "incident": id, "state": "done", "title": def.title})
	return events


## Night falls and a new day begins. Incidents left too long fail, stages
## turn over, beaten foes rise again where their trouble isn't solved. On
## the morning after the last day, the world ends.
static func new_day(v: Dictionary) -> Array:
	var events: Array = []
	v.day = int(v.day) + 1
	# Beaten foes only stay down for the day.
	for f in v.flags.keys():
		if String(f).ends_with("Down"):
			v.flags.erase(f)
	events.append({"t": "day", "day": v.day})
	for id in ValeDef.INCIDENTS:
		var inc: Dictionary = v.incidents[id]
		var def: Dictionary = ValeDef.INCIDENTS[id]
		if inc.state == "open" and def.has("fail_day") and int(v.day) >= int(def.fail_day):
			inc.state = "failed"
			inc.known = true
			_log(v, "Day %d. %s" % [v.day, def.board.failed])
			events.append({"t": "incident", "incident": id, "state": "failed", "title": def.title})
			events.append_array(apply(v, def.get("fail_ops", [])))
	var stage := 0
	for d in ValeDef.STAGE_DAYS:
		if int(v.day) >= int(d):
			stage += 1
	if stage != int(v.stage):
		v.stage = stage
		for s in range(1, stage + 1):
			v.flags["stage%d" % s] = true
		_log(v, "Day %d. The Vale is changing." % v.day)
		events.append({"t": "stage", "stage": stage})
	if int(v.day) > ValeDef.LAST_DAY:
		for id in v.incidents:
			if v.incidents[id].state == "open":
				v.incidents[id].state = "failed"
		v.ended = true
		var end := ValeDef.ending(outcomes(v))
		_log(v, "The Festival of Lamps. %s" % end.title)
		events.append({"t": "ending", "title": end.title, "text": end.text, "outcomes": outcomes(v)})
	else:
		_log(v, "Day %d dawns. %d days to the Festival." % [v.day, days_left(v)])
	return events


static func _log(v: Dictionary, line: String) -> void:
	v.news.append(line)
	if v.news.size() > 40:
		v.news.pop_front()
