class_name Session
extends RefCounted
## The session: the authoritative game state the host runs.
##
## Homeland's model: one player's machine is the server, and that player is
## the world's god (here, the Keeper). Clients never change state: they send
## intents, the host checks the sender's role, applies the intent, and
## broadcasts the resulting events. Solo play runs host and client in one
## process.
##
## apply() never mutates its input; it returns a new state or an error, so a
## session is fully described by (seed, intent log).
##
## Sender: {role: "keeper"} or {role: "quester", id}. The host stamps it from
## the connection, never from the payload.
## Intents and events are Dictionaries keyed by "type" / "t" (see apply()).

const PHASES := ["lobby", "keepersTurn", "playersTurn", "debrief"]


static func create(id: String, seed: int) -> Dictionary:
	return {
		"id": id,
		"seed": seed,
		"rng": Rng.create(seed),
		"phase": "lobby",
		"questers": {},
		"order": [],
		"mission": null,
		"pendingTest": null,
		"pendingFailure": null,
		"pendingCompromise": 0,
		"conflict": null,
		"actionsTaken": {},
		"log": [],
	}


## Returns {ok: true, state, events} or {ok: false, error}.
static func apply(prev: Dictionary, sender: Dictionary, intent: Dictionary) -> Dictionary:
	var state: Dictionary = prev.duplicate(true)
	var ctx := _Ctx.new(state)
	var err := _handle(ctx, sender, intent)
	if err != "":
		return {"ok": false, "error": err}
	return {"ok": true, "state": state, "events": ctx.events}


class _Ctx:
	var state: Dictionary
	var events: Array = []

	func _init(s: Dictionary) -> void:
		state = s

	func emit(e: Dictionary) -> void:
		events.append(e)
		state.log.append(e)


static func _keeper_only(s: Dictionary) -> String:
	return "" if s.role == "keeper" else "only the Keeper can do that"


## The Keeper may act for anyone (hot-seat / AFK); a Quester only for themself.
static func _acts_for(s: Dictionary, quester_id: String) -> String:
	if s.role == "keeper" or s.id == quester_id:
		return ""
	return "you can only act for your own Quester"


static func _no_pending(state: Dictionary) -> String:
	if state.pendingTest != null:
		return "a test is already declared"
	if state.pendingFailure != null:
		return "the Keeper must resolve the failed test first"
	if int(state.pendingCompromise) != 0:
		return "the Keeper must assign the compromise first"
	return ""


static func _first(errors: Array) -> String:
	for e in errors:
		if e != "":
			return e
	return ""


static func _handle(c: _Ctx, sender: Dictionary, intent: Dictionary) -> String:
	var state := c.state
	var err := ""
	match intent.type:
		"join":
			var q: Dictionary = intent.quester
			if state.phase != "lobby":
				return "Questers join in the Hollow, between missions"
			err = _acts_for(sender, q.id)
			if err != "":
				return err
			if state.questers.has(q.id):
				return "%s already joined" % q.id
			state.questers[q.id] = q.duplicate(true)
			state.order.append(q.id)
			c.emit({"t": "joined", "questerId": q.id})

		"startMission":
			err = _keeper_only(sender)
			if err != "":
				return err
			if state.phase != "lobby":
				return "a mission is already under way"
			if state.order.is_empty():
				return "no Questers have joined"
			var def: Dictionary = intent.mission
			state.mission = Mission.start(def.duplicate(true))
			c.emit({"t": "missionStarted", "missionId": def.id, "title": def.title, "brief": def.brief})
			_set_phase(c, "keepersTurn")

		"nextObstacle":
			err = _keeper_only(sender)
			if err != "":
				return err
			if state.phase != "keepersTurn" or state.mission == null:
				return "not the Keeper's Turn"
			if state.mission.current != null:
				return "the current obstacle is not cleared"
			if state.conflict != null:
				return "a conflict is under way"
			err = _no_pending(state)
			if err != "":
				return err
			if state.mission.queue.is_empty():
				c.emit({"t": "pathCleared"})
				return ""
			var id = state.mission.queue.pop_front()
			state.mission.current = id
			c.emit({"t": "obstaclePresented", "obstacleId": id})

		"declareTest":
			var r := _testable_obstacle(state)
			if r.has("error"):
				return r.error
			var decl: Dictionary = intent.decl
			err = _first([_acts_for(sender, decl.actorId), _no_pending(state)])
			if err != "":
				return err
			if not state.questers.has(decl.actorId):
				return "no Quester %s" % decl.actorId
			var pool := Resolve.build_pool(state.questers[decl.actorId], decl, [])
			if not pool.problems.is_empty():
				return "; ".join(pool.problems)
			state.pendingTest = {"obstacleId": r.ob.id, "decl": decl.duplicate(true), "helpers": []}
			c.emit({"t": "testDeclared", "actorId": decl.actorId, "with": decl.with, "obstacleId": r.ob.id})

		"offerHelp":
			var pt = state.pendingTest
			if pt == null:
				return "no test to help with"
			var help: Dictionary = intent.help
			err = _acts_for(sender, help.helperId)
			if err != "":
				return err
			if help.helperId == pt.decl.actorId:
				return "you cannot help yourself"
			if pt.helpers.any(func(h): return h.helperId == help.helperId):
				return "already helping"
			var help_ob = Mission.current_obstacle(state.mission)
			var fits: bool = help.with == pt.decl.with or (not Resolve.is_ability(help.with) and help_ob != null and help_ob.skills.has(help.with))
			if not fits:
				return "help with the same skill or ability, or another skill that fits this obstacle"
			if not state.questers.has(help.helperId):
				return "no Quester %s" % help.helperId
			var why := Resolve.can_help(state.questers[help.helperId], help.with)
			if why != "":
				return why
			pt.helpers.append(help.duplicate(true))
			c.emit({"t": "helpOffered", "helperId": help.helperId, "with": help.with})

		"roll":
			var pt = state.pendingTest
			if pt == null:
				return "no test declared"
			err = _acts_for(sender, pt.decl.actorId)
			if err != "":
				return err
			var ob = Mission.current_obstacle(state.mission)
			if ob == null or ob.id != pt.obstacleId:
				return "the obstacle changed"
			var out := _run_test(c, pt.decl, pt.helpers, int(ob.ob), "obstacle", ob.title)
			if out.has("error"):
				return out.error
			state.pendingTest = null
			if out.passed:
				_clear_obstacle(c, "passed", "%s passed" % state.questers[pt.decl.actorId].name)
			else:
				state.pendingFailure = {
					"obstacleId": ob.id, "actorId": pt.decl.actorId,
					"successes": out.roll.successes, "ob": ob.ob,
				}
				c.emit({"t": "failurePending", "actorId": pt.decl.actorId, "obstacleId": ob.id})

		"resolveFailure":
			err = _keeper_only(sender)
			if err != "":
				return err
			var pf = state.pendingFailure
			if pf == null or state.mission == null:
				return "no failed test to resolve"
			if intent.choice == "twist":
				if not state.mission.def.library.has(intent.twistId):
					return "unknown twist %s" % intent.twistId
				state.mission.done.append({"id": pf.obstacleId, "result": "twisted"})
				state.mission.current = intent.twistId
				state.pendingFailure = null
				c.emit({"t": "twisted", "fromId": pf.obstacleId, "toId": intent.twistId})
				c.emit({"t": "obstaclePresented", "obstacleId": intent.twistId})
			else:
				var q: Dictionary = state.questers[pf.actorId]
				var result := QuesterRules.add_condition(q, intent.condition)
				c.emit({"t": "conditionGained", "questerId": q.id, "condition": intent.condition, "result": result})
				state.pendingFailure = null
				_clear_obstacle(c, "passed-with-condition", "%s got through, at a cost" % q.name)

		"assignCondition":
			err = _keeper_only(sender)
			if err != "":
				return err
			if int(state.pendingCompromise) <= 0:
				return "no compromise is owed"
			if not state.questers.has(intent.questerId):
				return "no Quester %s" % intent.questerId
			var q: Dictionary = state.questers[intent.questerId]
			var result := QuesterRules.add_condition(q, intent.condition)
			c.emit({"t": "conditionGained", "questerId": q.id, "condition": intent.condition, "result": result})
			state.pendingCompromise = int(state.pendingCompromise) - 1

		"engage":
			if state.phase != "keepersTurn":
				return "not the Keeper's Turn"
			var ob = Mission.current_obstacle(state.mission)
			if ob == null or not ob.has("conflict"):
				return "this obstacle is not a conflict"
			if state.conflict != null:
				return "already in conflict"
			err = _first([_no_pending(state), _acts_for(sender, intent.captainId)])
			if err != "":
				return err
			var party: Array = []
			for id in state.order:
				if not state.questers[id].downed:
					party.append(state.questers[id])
			if not party.any(func(q): return q.id == intent.captainId):
				return "the captain must be a standing Quester"
			var started := Conflict.start_conflict(state.rng, {
				"kind": ob.conflict.kind, "skill": ob.conflict.skill,
				"questers": party, "foes": ob.conflict.foes, "captainId": intent.captainId,
			})
			state.conflict = started.state
			c.emit({"t": "conflictStarted", "obstacleId": ob.id, "kind": ob.conflict.kind, "rolls": started.rolls})

		"script":
			var cs = state.conflict
			if cs == null or cs.result != null:
				return "no conflict under way"
			var side: String = intent.side
			if side == "foes":
				err = _keeper_only(sender)
				if err != "":
					return err
			elif sender.role == "quester" and not cs.party.memberIds.has(sender.id):
				return "you are not in this conflict"
			if cs.scripts.has(side):
				return "%s already scripted this volley" % side
			var why := Conflict.validate_script(cs, side, intent.actions, state.questers)
			if why != "":
				return why
			cs.scripts[side] = intent.actions.duplicate(true)
			c.emit({"t": "scripted", "side": side})
			if cs.scripts.has("party") and cs.scripts.has("foes"):
				var volley: int = cs.volley
				var exchanges := Conflict.resolve_volley(state.rng, cs, state.questers)
				c.emit({"t": "volley", "volley": volley, "exchanges": exchanges})
				if cs.result != null:
					_finish_conflict(c, cs.result)

		"endKeepersTurn":
			err = _keeper_only(sender)
			if err != "":
				return err
			if state.phase != "keepersTurn":
				return "not the Keeper's Turn"
			if state.conflict != null:
				return "finish the conflict first"
			err = _no_pending(state)
			if err != "":
				return err
			if state.mission != null and state.mission.current != null:
				# Abandoning an obstacle mid-mission is allowed; it is simply not cleared.
				state.mission.current = null
			state.actionsTaken = {}
			for id in state.order:
				state.actionsTaken[id] = 0
			_set_phase(c, "playersTurn")

		"playersTurnAction":
			if state.phase != "playersTurn":
				return "not the Players' Turn"
			err = _acts_for(sender, intent.actorId)
			if err != "":
				return err
			if not state.questers.has(intent.actorId):
				return "no Quester %s" % intent.actorId
			var q: Dictionary = state.questers[intent.actorId]
			if q.downed:
				return "%s is downed" % q.name
			var taken: int = int(state.actionsTaken.get(q.id, 0))
			if taken >= 1 and int(q.checks) <= 0:
				return "%s has no checks left" % q.name
			var a: Dictionary = intent.action
			if a.kind == "recover":
				var cond: String = a.condition
				if not QuesterRules.has_condition(q, cond):
					return "%s is not %s" % [q.name, cond]
				if cond == "tired" and QuesterRules.has_condition(q, "hungry"):
					return "recover from Hungry before Tired"
				var rule: Dictionary = QuesterRules.CONDITION_RULES[cond]
				if not rule.recoverWith.has(a.with):
					return "recover %s with %s" % [cond, " or ".join(rule.recoverWith)]
				_spend_action(c, q, taken)
				var out := _run_test(c, {"actorId": q.id, "with": a.with}, [], int(rule.recoverOb), "playersTurn", "recover from %s" % cond)
				if out.has("error"):
					return out.error
				if out.passed:
					QuesterRules.remove_condition(q, cond)
					c.emit({"t": "conditionRecovered", "questerId": q.id, "condition": cond})
			else:
				if int(a.ob) < 1 or int(a.ob) > 6:
					return "Ob must be 1-6"
				_spend_action(c, q, taken)
				var out := _run_test(c, {"actorId": q.id, "with": a.with}, [], int(a.ob), "playersTurn", a.note)
				if out.has("error"):
					return out.error

		"endPlayersTurn":
			err = _keeper_only(sender)
			if err != "":
				return err
			if state.phase != "playersTurn":
				return "not the Players' Turn"
			_set_phase(c, "debrief")

		"award":
			err = _keeper_only(sender)
			if err != "":
				return err
			if state.phase != "debrief":
				return "rewards are given at the debrief"
			if not state.questers.has(intent.questerId):
				return "no Quester %s" % intent.questerId
			var q: Dictionary = state.questers[intent.questerId]
			var embers: int = int(intent.get("embers", 0))
			var resolve: int = int(intent.get("resolve", 0))
			if embers < 0 or resolve < 0 or embers + resolve <= 0:
				return "award at least one Ember or Resolve"
			q.embers = int(q.embers) + embers
			q.resolve = int(q.resolve) + resolve
			c.emit({"t": "awarded", "questerId": q.id, "embers": embers, "resolve": resolve, "reason": intent.reason})

		"returnHome":
			err = _keeper_only(sender)
			if err != "":
				return err
			if state.phase != "debrief":
				return "finish the debrief first"
			for id in state.order:
				var q: Dictionary = state.questers[id]
				q.downed = false
				if int(q.wild) < int(q.wildMax):
					q.wild = q.wildMax
					c.emit({"t": "wildRestored", "questerId": id})
			state.mission = null
			_set_phase(c, "lobby")

		_:
			return "unknown intent %s" % intent.type
	return ""


static func _set_phase(c: _Ctx, phase: String) -> void:
	c.state.phase = phase
	c.emit({"t": "phase", "phase": phase})


## Returns {ob} or {error}.
static func _testable_obstacle(state: Dictionary) -> Dictionary:
	if state.phase != "keepersTurn":
		return {"error": "not the Keeper's Turn"}
	var ob = Mission.current_obstacle(state.mission)
	if ob == null:
		return {"error": "no obstacle in play"}
	if ob.has("conflict"):
		return {"error": "this obstacle is a conflict: engage it"}
	return {"ob": ob}


static func _spend_action(c: _Ctx, q: Dictionary, taken: int) -> void:
	if taken >= 1:
		q.checks = int(q.checks) - 1
		c.emit({"t": "checkSpent", "questerId": q.id, "left": q.checks})
	c.state.actionsTaken[q.id] = taken + 1


## Builds, validates and rolls a test; applies spends, Wild tax, checks and
## advancement. Returns the test outcome, or {error}.
static func _run_test(c: _Ctx, decl: Dictionary, helps: Array, ob: int, context: String, purpose: String) -> Dictionary:
	var state := c.state
	var actor: Dictionary = state.questers[decl.actorId]
	var helpers: Array = []
	for h in helps:
		helpers.append({"helper": state.questers[h.helperId], "with": h.with})
	var pool := Resolve.build_pool(actor, decl, helpers)
	if not pool.problems.is_empty():
		return {"error": "; ".join(pool.problems)}
	var out := Resolve.roll_test(state.rng, pool, ob)

	if decl.get("ember", false):
		actor.embers = int(actor.embers) - 1
	var resolve: int = int(decl.get("resolve", 0))
	if resolve > 0:
		actor.resolve = int(actor.resolve) - resolve
	c.emit({
		"t": "tested", "actorId": actor.id, "with": decl.with, "pool": pool, "roll": out.roll,
		"ob": ob, "passed": out.passed, "context": context, "purpose": purpose,
	})

	var trait_against: String = decl.get("traitAgainst", "")
	if trait_against != "":
		actor.checks = int(actor.checks) + 1
		c.emit({"t": "checkEarned", "questerId": actor.id, "trait": trait_against})
	if decl.get("tapWild", false) and not out.passed:
		actor.wild = maxi(0, int(actor.wild) - 1)
		c.emit({"t": "wildTaxed", "questerId": actor.id, "wild": actor.wild})
	if not Resolve.is_ability(decl.with):
		var r := QuesterRules.log_skill_test(actor, decl.with, out.passed)
		if r != -1:
			c.emit({"t": "skillAdvanced", "questerId": actor.id, "skill": decl.with, "rating": r})
	return out


static func _clear_obstacle(c: _Ctx, result: String, how: String) -> void:
	var m: Dictionary = c.state.mission
	var id = m.current
	m.done.append({"id": id, "result": result})
	m.current = null
	c.emit({"t": "obstacleCleared", "obstacleId": id, "how": how})


static func _finish_conflict(c: _Ctx, result: Dictionary) -> void:
	var state := c.state
	var cs: Dictionary = state.conflict
	c.emit({"t": "conflictEnded", "result": result})
	var captain: String = cs.captainId
	state.conflict = null
	if result.winner == "party":
		_clear_obstacle(c, "conflict-won", "the Questers won the conflict")
		var owed := 0 if result.compromise == "none" else (1 if result.compromise == "minor" else 2)
		if owed > 0:
			state.pendingCompromise = owed
			c.emit({"t": "compromiseOwed", "count": owed})
	else:
		# A lost (or mutual) conflict is a failed test: the Keeper picks twist or condition.
		var ob = Mission.current_obstacle(state.mission)
		state.pendingFailure = {"obstacleId": ob.id, "actorId": captain, "successes": 0, "ob": 0}
		c.emit({"t": "failurePending", "actorId": captain, "obstacleId": ob.id})


## What is the session waiting for? Used by clients, the UI and the auto-Keeper.
static func awaiting(state: Dictionary) -> String:
	match state.phase:
		"lobby":
			return "join-or-start"
		"playersTurn":
			return "players-turn"
		"debrief":
			return "debrief"
	if state.pendingFailure != null:
		return "resolve-failure"
	if int(state.pendingCompromise) > 0:
		return "assign-compromise"
	if state.conflict != null:
		return "script"
	if state.pendingTest != null:
		return "help-or-roll"
	if state.mission != null and state.mission.current != null:
		return "declare-or-engage"
	return "next-obstacle"
