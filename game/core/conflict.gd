class_name Conflict
extends RefCounted
## Conflicts: fights, chases and arguments fought in volleys.
##
## Each side secretly scripts three actions, which are then revealed and
## resolved pairwise. Strikes and feints lower the other side's disposition;
## guards restore your own; a press wins position (bonus dice on your side's
## next action). A side at 0 loses; the winner pays a compromise based on
## how much disposition it lost.

const ACTIONS := ["strike", "guard", "feint", "press"]
const VOLLEY_SIZE := 3
const MAX_POSITION := 3
const DEFAULT_PREFS := {"strike": 3, "guard": 2, "feint": 1, "press": 2}

## TABLE[a][b] = [kind, effect for a, effect for b]. For "versus", the effect
## is what the winner gets; for "independent", each side applies its own.
const TABLE := {
	"strike": {
		"strike": ["independent", "attack", "attack"],
		"guard": ["versus", "attack", "restore"],
		"feint": ["independent", "attack", "none"],
		"press": ["versus", "attack", "position"],
	},
	"guard": {
		"strike": ["versus", "restore", "attack"],
		"guard": ["independent", "restore", "restore"],
		"feint": ["independent", "none", "attack"],
		"press": ["versus", "restore", "position"],
	},
	"feint": {
		"strike": ["independent", "none", "attack"],
		"guard": ["independent", "attack", "none"],
		"feint": ["versus", "attack", "attack"],
		"press": ["independent", "attack", "none"],
	},
	"press": {
		"strike": ["versus", "position", "attack"],
		"guard": ["versus", "position", "restore"],
		"feint": ["independent", "none", "attack"],
		"press": ["versus", "position", "position"],
	},
}


static func interaction(a: String, b: String) -> Dictionary:
	var row: Array = TABLE[a][b]
	return {"kind": row[0], "a": row[1], "b": row[2]}


static func other_side(side: String) -> String:
	return "foes" if side == "party" else "party"


## args: {kind, skill, questers: Array, foes: Array, captainId}.
## Returns {state, rolls}.
static func start_conflict(rng: Dictionary, args: Dictionary) -> Dictionary:
	var captain = null
	for q in args.questers:
		if q.id == args.captainId:
			captain = q
	assert(captain != null, "captain not in party")
	var skill: String = args.skill
	var standing: Array = args.questers.filter(func(q): return not q.downed)
	var helpers: Array = []
	for q in standing:
		if q.id != captain.id and not QuesterRules.has_condition(q, "angry") and QuesterRules.skill_rating(q, skill) > 0:
			helpers.append({"helper": q, "with": skill})
	var pool := Resolve.build_pool(captain, {"actorId": captain.id, "with": skill}, helpers)
	var party_roll := Dice.roll_pool(rng, int(pool.dice))
	var hungry := standing.filter(func(q): return QuesterRules.has_condition(q, "hungry")).size()
	var party_base := 1
	for q in standing:
		party_base = maxi(party_base, int(q.abilities.brawn))
	var party_total := maxi(1, int(party_roll.successes) + party_base - hungry)

	var foe_dice := 0
	var foe_base := 0
	var names: Array = []
	var roster := {}
	var foe_ids: Array = []
	for f in args.foes:
		foe_dice = maxi(foe_dice, int(f.nature))
		foe_base = maxi(foe_base, int(f.nature) + int(f.dispositionBonus))
		names.append(f.name)
		roster[f.id] = f
		foe_ids.append(f.id)
	var foe_roll := Dice.roll_pool(rng, foe_dice)
	foe_base += args.foes.size() - 1
	var foe_total := maxi(1, int(foe_roll.successes) + foe_base)

	var state := {
		"kind": args.kind,
		"captainId": captain.id,
		"skill": skill,
		"party": {
			"name": "Questers", "disposition": party_total, "start": party_total,
			"memberIds": standing.map(func(q): return q.id), "position": 0,
		},
		"foes": {
			"name": " & ".join(names), "disposition": foe_total, "start": foe_total,
			"memberIds": foe_ids, "position": 0,
		},
		"foeRoster": roster,
		"volley": 1,
		"scripts": {},
		"result": null,
	}
	return {
		"state": state,
		"rolls": [
			{"side": "party", "dice": pool.dice, "roll": party_roll, "base": party_base, "penalty": hungry, "total": party_total},
			{"side": "foes", "dice": foe_dice, "roll": foe_roll, "base": foe_base, "penalty": 0, "total": foe_total},
		],
	}


## Returns "" if the script is legal, else why not.
static func validate_script(state: Dictionary, side: String, script: Array, questers: Dictionary) -> String:
	if state.result != null:
		return "the conflict is over"
	if script.size() != VOLLEY_SIZE:
		return "a volley needs exactly %d actions" % VOLLEY_SIZE
	var members: Array = state[side].memberIds
	for s in script:
		if not ACTIONS.has(s.action):
			return "unknown action %s" % s.action
		if not members.has(s.actorId):
			return "%s is not on the %s side" % [s.actorId, side]
		if side == "party" and questers.has(s.actorId) and questers[s.actorId].downed:
			return "%s is downed" % s.actorId
	# Everyone standing must act once before anyone acts twice.
	var standing: Array = members
	if side == "party":
		standing = members.filter(func(id): return not (questers.has(id) and questers[id].downed))
	var first_n: Array = []
	for i in mini(standing.size(), VOLLEY_SIZE):
		var id = script[i].actorId
		if first_n.has(id):
			return "everyone on a side must act once before anyone acts twice"
		first_n.append(id)
	return ""


static func auto_script(rng: Dictionary, state: Dictionary, side: String, actor_ids: Array = []) -> Array:
	var ids: Array = actor_ids if not actor_ids.is_empty() else state[side].memberIds
	var out: Array = []
	for i in VOLLEY_SIZE:
		var actor_id = ids[i % ids.size()]
		var foe = state.foeRoster.get(actor_id)
		var w: Dictionary = (foe.prefers if foe != null else DEFAULT_PREFS).duplicate()
		# Hurt sides guard more.
		var s: Dictionary = state[side]
		if int(s.disposition) * 2 < int(s.start):
			w.guard = int(w.guard) + 2
		var pairs: Array = ACTIONS.map(func(a): return [a, int(w[a])])
		out.append({"action": Rng.pick_weighted(rng, pairs), "actorId": actor_id})
	return out


static func _action_dice(state: Dictionary, side: String, s: Dictionary, questers: Dictionary) -> int:
	var dice: int
	if side == "party":
		var q: Dictionary = questers[s.actorId]
		# Standing, not-Angry teammates back the actor up: +1D each.
		var backers: Array = []
		for id in state.party.memberIds:
			if id == q.id or not questers.has(id):
				continue
			var h: Dictionary = questers[id]
			if not h.downed and not QuesterRules.has_condition(h, "angry"):
				backers.append({"helper": h, "with": Resolve.governing_ability(state.skill)})
		dice = int(Resolve.build_pool(q, {"actorId": q.id, "with": state.skill}, backers).dice)
	else:
		var f: Dictionary = state.foeRoster[s.actorId]
		dice = int(f.nature)
		if f.get("strongAt") == s.action:
			dice += 1
		if f.get("weakAt") == s.action:
			dice -= 1
	dice += int(state[side].position)
	state[side].position = 0
	return maxi(1, dice)


static func _apply(state: Dictionary, side: String, effect: String, amount: int) -> void:
	if amount <= 0 or effect == "none":
		return
	var other := other_side(side)
	if effect == "attack":
		state[other].disposition = maxi(0, int(state[other].disposition) - amount)
	elif effect == "restore":
		state[side].disposition = mini(int(state[side].start), int(state[side].disposition) + amount)
	elif effect == "position":
		state[side].position = mini(MAX_POSITION, amount)


## Resolves the scripted volley in place; both scripts must be set.
## Returns one report per exchange played (stops early when a side breaks).
static func resolve_volley(rng: Dictionary, state: Dictionary, questers: Dictionary) -> Array:
	var ps: Array = state.scripts.party
	var fs: Array = state.scripts.foes
	var reports: Array = []
	var i := 0
	while i < VOLLEY_SIZE and state.result == null:
		var pa: Dictionary = ps[i]
		var fa: Dictionary = fs[i]
		var ix := interaction(pa.action, fa.action)
		var p_dice := _action_dice(state, "party", pa, questers)
		var f_dice := _action_dice(state, "foes", fa, questers)
		var changes: Array = []
		var p_roll: Dictionary
		var f_roll: Dictionary
		var winner := ""
		if ix.kind == "independent":
			p_roll = Dice.roll_pool(rng, p_dice)
			f_roll = Dice.roll_pool(rng, f_dice)
			# Effects land simultaneously.
			_apply(state, "party", ix.a, int(p_roll.successes))
			_apply(state, "foes", ix.b, int(f_roll.successes))
			changes.append({"side": "party", "effect": ix.a, "amount": 0 if ix.a == "none" else int(p_roll.successes)})
			changes.append({"side": "foes", "effect": ix.b, "amount": 0 if ix.b == "none" else int(f_roll.successes)})
		else:
			var v := Resolve.roll_versus(rng, p_dice, f_dice)
			p_roll = v.a
			f_roll = v.b
			winner = "party" if v.winner == "a" else "foes"
			var effect: String = ix.a if winner == "party" else ix.b
			_apply(state, winner, effect, int(v.margin))
			changes.append({"side": winner, "effect": effect, "amount": int(v.margin)})
		var report := {
			"index": i,
			"party": {"action": pa.action, "actorId": pa.actorId, "dice": p_dice, "roll": p_roll},
			"foes": {"action": fa.action, "actorId": fa.actorId, "dice": f_dice, "roll": f_roll},
			"kind": ix.kind,
			"changes": changes,
			"dispositions": {"party": state.party.disposition, "foes": state.foes.disposition},
		}
		if winner != "":
			report.winner = winner
		reports.append(report)
		state.result = _check_end(state)
		i += 1
	state.scripts = {}
	if state.result == null:
		state.volley = int(state.volley) + 1
	return reports


static func _check_end(state: Dictionary) -> Variant:
	var p_down: bool = int(state.party.disposition) <= 0
	var f_down: bool = int(state.foes.disposition) <= 0
	if not p_down and not f_down:
		return null
	if p_down and f_down:
		return {"winner": "mutual", "compromise": "major"}
	var winner := "foes" if p_down else "party"
	var w: Dictionary = state[winner]
	var frac := float(w.disposition) / float(w.start)
	var compromise := "none" if frac >= 0.75 else ("minor" if frac >= 0.25 else "major")
	return {"winner": winner, "compromise": compromise}
