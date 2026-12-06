class_name Keeper
extends RefCounted
## The Keeper's Counsel: assistance for the DM.
##
## The human Keeper always decides. Counsel only suggests (twist or
## condition after a failure, who takes a compromise, how foes fight), and
## can run the Keeper outright when nobody hosts (solo play, an AFK Keeper).
##
## A language-model advisor (Claude) can plug in later by producing the same
## advice Dictionaries; whatever it says becomes ordinary intents that the
## host validates like any other move.

## Conditions that fit each kind of obstacle, most fitting first.
const FITTING := {
	"weather": ["tired", "sick", "hungry"],
	"wilderness": ["tired", "hurt", "hungry"],
	"beast": ["hurt", "angry", "tired"],
	"folk": ["angry", "tired", "hungry"],
	"twist": ["hungry", "tired", "hurt"],
}

const AWARD_REASONS := ["played their Belief", "acted on their Instinct", "worked toward their Goal"]


static func _twists_used(state: Dictionary) -> int:
	if state.mission == null:
		return 0
	return state.mission.done.filter(func(d): return d.result == "twisted").size()


static func _fitting_condition(q: Dictionary, kind: String) -> String:
	for c in FITTING[kind] + QuesterRules.CONDITIONS:
		if not QuesterRules.has_condition(q, c):
			return c
	return ""


## Would one more condition down this Quester?
static func _at_risk(q: Dictionary) -> bool:
	return QuesterRules.has_condition(q, "hurt") and QuesterRules.has_condition(q, "sick")


## Returns {choice: "twist"|"condition", twistId?, condition?, rationale}.
static func advise_failure(state: Dictionary) -> Dictionary:
	var pf: Dictionary = state.pendingFailure
	var m: Dictionary = state.mission
	var ob: Dictionary = m.def.library[pf.obstacleId]
	var q: Dictionary = state.questers[pf.actorId]
	var twists: Array = ob.twists.filter(func(id):
		return not m.done.any(func(d): return d.id == id) and m.current != id)
	var cond := _fitting_condition(q, ob.kind)

	if not twists.is_empty() and (_at_risk(q) or cond == ""):
		return {"choice": "twist", "twistId": twists[0],
			"rationale": "%s is one condition from being downed; a twist keeps them in the story." % q.name}
	if not twists.is_empty() and _twists_used(state) < 2 and m.queue.size() <= 2 and q.conditions.size() >= 1:
		return {"choice": "twist", "twistId": twists[0],
			"rationale": "The path is short and %s already carries %s: lengthen the adventure instead of piling on." % [q.name, ", ".join(q.conditions)]}
	if cond != "":
		return {"choice": "condition", "condition": cond,
			"rationale": "They get through, but %s leaves %s %s. Keeps the pace up." % [String(ob.title).to_lower(), q.name, cond]}
	return {"choice": "twist", "twistId": twists[0] if not twists.is_empty() else ob.id,
		"rationale": "Nothing else fits; repeat the obstacle in a new form."}


## Returns {questerId, condition, rationale}.
static func advise_compromise(state: Dictionary) -> Dictionary:
	var everyone: Array = state.order.map(func(id): return state.questers[id])
	var standing: Array = everyone.filter(func(q): return not q.downed and not _at_risk(q))
	var pool: Array = standing if not standing.is_empty() else everyone
	# First Quester with the fewest conditions (stable, like the reference).
	var q: Dictionary = pool[0]
	for x in pool:
		if x.conditions.size() < q.conditions.size():
			q = x
	var cond := _fitting_condition(q, _last_obstacle_kind(state))
	if cond == "":
		cond = "tired"
	return {"questerId": q.id, "condition": cond,
		"rationale": "Spread the cost: %s carries the fewest conditions." % q.name}


static func _last_obstacle_kind(state: Dictionary) -> String:
	if state.mission == null or state.mission.done.is_empty():
		return "beast"
	var last: Dictionary = state.mission.done.back()
	var ob = state.mission.def.library.get(last.id)
	return ob.kind if ob != null else "beast"


## The Keeper's next intent for solo / AFK play, or {} when waiting on players.
static func auto_keeper(state: Dictionary) -> Dictionary:
	var rng := Rng.create(int(state.rng.state) ^ Rng.imul(state.log.size() + 1, 0x9e3779b9))
	match Session.awaiting(state):
		"next-obstacle":
			if state.mission.queue.is_empty():
				return {"type": "endKeepersTurn"}
			return {"type": "nextObstacle"}
		"resolve-failure":
			var a := advise_failure(state)
			if a.choice == "twist":
				return {"type": "resolveFailure", "choice": "twist", "twistId": a.twistId}
			return {"type": "resolveFailure", "choice": "condition", "condition": a.condition}
		"assign-compromise":
			var a := advise_compromise(state)
			return {"type": "assignCondition", "questerId": a.questerId, "condition": a.condition}
		"script":
			if not state.conflict.scripts.has("foes"):
				return {"type": "script", "side": "foes", "actions": Conflict.auto_script(rng, state.conflict, "foes")}
			return {}
		"players-turn":
			var all_acted: bool = state.order.all(func(id):
				return int(state.actionsTaken.get(id, 0)) >= 1 or state.questers[id].downed)
			return {"type": "endPlayersTurn"} if all_acted else {}
		"debrief":
			# One Ember each for standing Questers. A human Keeper judges
			# Beliefs and Goals properly; this is the stand-in.
			var since := _events_since_last_phase(state, "debrief")
			for id in state.order:
				if state.questers[id].downed:
					continue
				if since.any(func(e): return e.t == "awarded" and e.questerId == id):
					continue
				return {"type": "award", "questerId": id, "embers": 1, "reason": Rng.pick(rng, AWARD_REASONS)}
			return {"type": "returnHome"}
	return {}


static func _events_since_last_phase(state: Dictionary, phase: String) -> Array:
	var log: Array = state.log
	for i in range(log.size() - 1, -1, -1):
		var e: Dictionary = log[i]
		if e.t == "phase" and e.phase == phase:
			return log.slice(i)
	return log
