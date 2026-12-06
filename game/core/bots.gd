class_name Bots
extends RefCounted
## Simple Quester bots for solo play, simulation and AFK players. They pick
## the biggest dice pool, help when they can, and recover conditions on the
## Players' Turn.

const RECOVERY_ORDER := ["hurt", "sick", "hungry", "angry", "tired"]


static func _sender(q: Dictionary) -> Dictionary:
	return {"role": "quester", "id": q.id}


static func _dice(q: Dictionary, r: String) -> int:
	return int(Resolve.build_pool(q, {"actorId": q.id, "with": r}, []).dice)


static func _rating(q: Dictionary, r: String) -> int:
	return int(q.abilities[r]) if Resolve.is_ability(r) else QuesterRules.skill_rating(q, r)


## Returns {sender, intent} for one move a bot Quester wants to make, or {}.
## only_ids: restrict to these Questers (e.g. AFK players); empty = all.
static func move(state: Dictionary, rng: Dictionary, only_ids: Array = []) -> Dictionary:
	var standing: Array = []
	for id in state.order:
		var q: Dictionary = state.questers[id]
		if not q.downed and (only_ids.is_empty() or only_ids.has(id)):
			standing.append(q)
	if standing.is_empty():
		return {}

	match Session.awaiting(state):
		"declare-or-engage":
			var ob: Dictionary = Mission.current_obstacle(state.mission)
			if ob.has("conflict"):
				var skill: String = ob.conflict.skill
				var captain: Dictionary = standing[0]
				for q in standing:
					if _rating(q, skill) > _rating(captain, skill):
						captain = q
				return {"sender": _sender(captain), "intent": {"type": "engage", "captainId": captain.id}}
			var best_q: Dictionary = {}
			var best_with := ""
			var best_dice := -1
			for q in standing:
				for s in ob.skills:
					var d := _dice(q, s)
					if d > best_dice:
						best_q = q
						best_with = s
						best_dice = d
			var helpers := standing.filter(func(h): return h.id != best_q.id and Resolve.can_help(h, best_with) == "").size()
			var odds := Dice.chance_to_pass(best_dice + helpers, int(ob.ob))
			var decl := {
				"actorId": best_q.id,
				"with": best_with,
				"tapWild": odds < 0.5 and int(best_q.wild) > 0,
				"ember": odds < 0.35 and int(best_q.embers) > 0 and not QuesterRules.has_condition(best_q, "angry"),
			}
			# Earn a check when the odds are already good.
			if odds > 0.85:
				decl.traitAgainst = best_q.traits[0]
			return {"sender": _sender(best_q), "intent": {"type": "declareTest", "decl": decl}}

		"help-or-roll":
			var pt: Dictionary = state.pendingTest
			var ob: Dictionary = Mission.current_obstacle(state.mission)
			for h in standing:
				if h.id == pt.decl.actorId or pt.helpers.any(func(x): return x.helperId == h.id):
					continue
				var options: Array = [pt.decl.with] + ob.skills.filter(func(s): return s != pt.decl.with)
				for o in options:
					if Resolve.can_help(h, o) == "":
						return {"sender": _sender(h), "intent": {"type": "offerHelp", "help": {"helperId": h.id, "with": o}}}
			return {"sender": {"role": "quester", "id": pt.decl.actorId}, "intent": {"type": "roll"}}

		"script":
			var cs: Dictionary = state.conflict
			if cs.scripts.has("party"):
				return {}
			var ids: Array = cs.party.memberIds.filter(func(id): return not state.questers[id].downed)
			var by: Dictionary = {}
			for q in standing:
				if ids.has(q.id):
					by = q
					break
			if by.is_empty():
				return {}
			return {"sender": _sender(by), "intent": {"type": "script", "side": "party", "actions": Conflict.auto_script(rng, cs, "party", ids)}}

		"players-turn":
			for q in standing:
				if int(state.actionsTaken.get(q.id, 0)) >= 1:
					continue
				# Only attempt recoveries the dice can actually reach.
				for c in RECOVERY_ORDER:
					if not QuesterRules.has_condition(q, c):
						continue
					if c == "tired" and QuesterRules.has_condition(q, "hungry"):
						continue
					var rule: Dictionary = QuesterRules.CONDITION_RULES[c]
					var w: String = rule.recoverWith[0]
					for r in rule.recoverWith:
						if _dice(q, r) > _dice(q, w):
							w = r
					if _dice(q, w) >= int(rule.recoverOb):
						return {"sender": _sender(q), "intent": {"type": "playersTurnAction", "actorId": q.id,
							"action": {"kind": "recover", "condition": c, "with": w}}}
				return {"sender": _sender(q), "intent": {"type": "playersTurnAction", "actorId": q.id,
					"action": {"kind": "pursue", "with": "lore", "ob": 2, "note": "works toward their Goal (%s)" % q.goal}}}
	return {}
