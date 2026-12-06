class_name Narrate
extends RefCounted
## Turns events into plain text for logs and the event feed.
## With bbcode = true, lit dice are highlighted for a RichTextLabel.

const PHASE_TITLES := {
	"lobby": "Back in the Hollow",
	"keepersTurn": "The Keeper's Turn",
	"playersTurn": "The Players' Turn",
	"debrief": "Debrief",
}


static func faces(fs: Array, bbcode := false) -> String:
	var out := ""
	for f in fs:
		if int(f) >= Dice.SUCCESS_MIN:
			out += ("[color=#ffd36b][b]%d[/b][/color] " % f) if bbcode else ("[%d]" % f)
		else:
			out += ("[color=#7a7a7a]%d[/color] " % f) if bbcode else (" %d " % f)
	return out.strip_edges() if bbcode else out


static func line(e: Dictionary, s: Dictionary, bbcode := false) -> String:
	var name := func(id) -> String:
		if s.questers.has(id):
			return s.questers[id].name
		if s.conflict != null and s.conflict.foeRoster.has(id):
			return s.conflict.foeRoster[id].name
		# The conflict may already be over when its last volley is narrated.
		if s.mission != null:
			for o in s.mission.def.library.values():
				if o.has("conflict"):
					for f in o.conflict.foes:
						if f.id == id:
							return f.name
		return str(id)
	var lib: Dictionary = s.mission.def.library if s.mission != null else {}
	match e.t:
		"joined":
			return "%s joins the Hollow." % name.call(e.questerId)
		"missionStarted":
			return "=== %s ===\n%s" % [e.title, e.brief]
		"obstaclePresented":
			var o = lib.get(e.obstacleId)
			if o == null:
				return "Obstacle: %s" % e.obstacleId
			var req: String
			if o.has("conflict"):
				req = "CONFLICT (%s, %s)" % [o.conflict.kind, o.conflict.skill]
			else:
				req = "Ob %d: %s" % [o.ob, " / ".join(o.skills)]
			return "-- %s [%s] --\n%s\n   %s" % [o.title, o.kind, o.text, req]
		"pathCleared":
			return "The path ahead is clear."
		"testDeclared":
			return "%s steps up with %s." % [name.call(e.actorId), e.with]
		"helpOffered":
			return "  %s helps (%s)." % [name.call(e.helperId), e.with]
		"tested":
			var parts := ", ".join(e.pool.parts.map(func(p): return "%s %s%d" % [p.label, "+" if int(p.dice) >= 0 else "", p.dice]))
			var why := ("%s: %s\n" % [name.call(e.actorId), e.purpose]) if e.context == "playersTurn" else ""
			return "%s  %s rolls %dD (%s%s) vs Ob %d: %s = %d -> %s" % [
				why, name.call(e.actorId), e.pool.dice, parts, ", 6s explode" if e.pool.explode else "",
				e.ob, faces(e.roll.faces, bbcode), e.roll.successes, "PASS" if e.passed else "FAIL"]
		"skillAdvanced":
			return "  * %s's %s rises to %d!" % [name.call(e.questerId), e.skill, e.rating]
		"wildTaxed":
			return "  %s's Wild is taxed (now %d)." % [name.call(e.questerId), e.wild]
		"checkEarned":
			return "  %s earns a check, hindered by being %s." % [name.call(e.questerId), e.trait]
		"failurePending":
			return "  The Keeper decides the cost of failure..."
		"twisted":
			return "  TWIST: things get worse."
		"conditionGained":
			match e.result:
				"downed":
					return "  %s collapses: DOWNED for the rest of the mission." % name.call(e.questerId)
				"already":
					return "  %s is already %s." % [name.call(e.questerId), e.condition]
			return "  %s is now %s." % [name.call(e.questerId), String(e.condition).to_upper()]
		"conditionRecovered":
			return "  %s is no longer %s." % [name.call(e.questerId), e.condition]
		"obstacleCleared":
			return "  Cleared: %s." % e.how
		"conflictStarted":
			var p: Dictionary = e.rolls[0]
			var f: Dictionary = e.rolls[1]
			return "  %s! Questers' disposition %d; foes' %d." % [String(e.kind).to_upper(), p.total, f.total]
		"scripted":
			return "  The Questers script their volley." if e.side == "party" else "  The Keeper scripts the foes' volley."
		"volley":
			var lines: Array = ["  Volley %d:" % e.volley]
			for x in e.exchanges:
				lines.append(_exchange(x, name, bbcode))
			return "\n".join(lines)
		"conflictEnded":
			match e.result.winner:
				"party":
					return "  The Questers win%s." % (" cleanly" if e.result.compromise == "none" else ", with a %s compromise" % e.result.compromise)
				"foes":
					return "  The Questers are driven off!"
			return "  Both sides break at once."
		"compromiseOwed":
			return "  The victory costs %d condition%s." % [e.count, "s" if int(e.count) > 1 else ""]
		"phase":
			return "== %s ==" % PHASE_TITLES[e.phase]
		"checkSpent":
			return "  (%s spends a check; %d left)" % [name.call(e.questerId), e.left]
		"awarded":
			var got: Array = []
			if int(e.embers) > 0:
				got.append("%d Ember" % e.embers)
			if int(e.resolve) > 0:
				got.append("%d Resolve" % e.resolve)
			return "  %s receives %s: %s." % [name.call(e.questerId), " and ".join(got), e.reason]
		"wildRestored":
			return "  %s's Wild returns in the safety of home." % name.call(e.questerId)
	return str(e)


static func _exchange(x: Dictionary, name: Callable, bbcode: bool) -> String:
	var p := "%s %s %s" % [name.call(x.party.actorId), x.party.action, faces(x.party.roll.faces, bbcode)]
	var f := "%s %s %s" % [name.call(x.foes.actorId), x.foes.action, faces(x.foes.roll.faces, bbcode)]
	var ch: Array = []
	for c in x.changes:
		if c.effect != "none" and int(c.amount) > 0:
			ch.append("%s %s %d" % [c.side, c.effect, c.amount])
	return "    %s  vs  %s  => %s  [Questers %d | foes %d]" % [
		p, f, ", ".join(ch) if not ch.is_empty() else "no effect", x.dispositions.party, x.dispositions.foes]
