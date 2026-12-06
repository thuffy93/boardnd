class_name Resolve
extends RefCounted
## Test resolution: build a dice pool from a Quester's skill (or ability),
## helpers, conditions and spent rewards, then roll it against an obstacle.
##
## decl (a test declaration): {actorId, with, tapWild?, resolve?, ember?, traitAgainst?}
## helpers: Array of {helper: Quester, with: String}

const MAX_RESOLVE_PER_TEST := 3


static func is_ability(r: String) -> bool:
	return QuesterRules.ABILITIES.has(r)


## The ability that governs a skill or ability test (for condition penalties).
static func governing_ability(r: String) -> String:
	return r if is_ability(r) else QuesterRules.SKILL_ABILITY[r]


## Returns "" if the helper can help with `with_`, else the reason not.
static func can_help(helper: Dictionary, with_: String) -> String:
	if helper.downed:
		return "%s is downed" % helper.name
	if QuesterRules.has_condition(helper, "angry"):
		return "%s is Angry and cannot help" % helper.name
	var rating: int = int(helper.abilities[with_]) if is_ability(with_) else QuesterRules.skill_rating(helper, with_)
	if rating <= 0:
		return "%s has no %s to help with" % [helper.name, with_]
	return ""


## Returns {parts: [{label, dice}], dice, beginnersLuck, explode, problems: []}.
static func build_pool(actor: Dictionary, decl: Dictionary, helpers: Array) -> Dictionary:
	var parts: Array = []
	var problems: Array = []
	var beginners_luck := false
	var with_: String = decl.with

	if actor.downed:
		problems.append("%s is downed" % actor.name)

	if is_ability(with_):
		parts.append({"label": with_, "dice": int(actor.abilities[with_])})
	else:
		var rating := QuesterRules.skill_rating(actor, with_)
		if rating > 0:
			parts.append({"label": with_, "dice": rating})
		else:
			var ab: String = QuesterRules.SKILL_ABILITY[with_]
			beginners_luck = true
			parts.append({"label": "beginner's luck (%s/2)" % ab, "dice": ceili(int(actor.abilities[ab]) / 2.0)})

	for h in helpers:
		var why := can_help(h.helper, h.with)
		if why != "":
			problems.append(why)
		else:
			parts.append({"label": "help: %s" % h.helper.name, "dice": 1})

	if decl.get("tapWild", false):
		if int(actor.wild) <= 0:
			problems.append("%s has no Wild left to tap" % actor.name)
		else:
			parts.append({"label": "wild", "dice": int(actor.wild)})

	var resolve: int = int(decl.get("resolve", 0))
	if resolve > 0:
		if resolve > MAX_RESOLVE_PER_TEST:
			problems.append("at most %d Resolve per test" % MAX_RESOLVE_PER_TEST)
		if resolve > int(actor.resolve):
			problems.append("%s has only %d Resolve" % [actor.name, int(actor.resolve)])
		parts.append({"label": "resolve", "dice": resolve})

	var ember: bool = decl.get("ember", false)
	if ember:
		if int(actor.embers) <= 0:
			problems.append("%s has no Embers" % actor.name)
		if QuesterRules.has_condition(actor, "angry"):
			problems.append("%s is Angry and cannot spend Embers" % actor.name)

	var trait_against: String = decl.get("traitAgainst", "")
	if trait_against != "":
		if not actor.traits.has(trait_against):
			problems.append("%s lacks the trait \"%s\"" % [actor.name, trait_against])
		else:
			parts.append({"label": "trait against: %s" % trait_against, "dice": -1})

	var ab := governing_ability(with_)
	if QuesterRules.has_condition(actor, "tired"):
		parts.append({"label": "tired", "dice": -1})
	if QuesterRules.has_condition(actor, "hurt") and ab == "brawn":
		parts.append({"label": "hurt", "dice": -1})
	if QuesterRules.has_condition(actor, "sick") and ab != "brawn":
		parts.append({"label": "sick", "dice": -1})

	var total := 0
	for p in parts:
		total += int(p.dice)
	return {
		"parts": parts,
		"dice": maxi(1, total),
		"beginnersLuck": beginners_luck,
		"explode": ember,
		"problems": problems,
	}


## Returns {pool, roll, ob, passed, margin}.
static func roll_test(rng: Dictionary, pool: Dictionary, ob: int) -> Dictionary:
	var roll := Dice.roll_pool(rng, int(pool.dice), pool.explode)
	return {
		"pool": pool, "roll": roll, "ob": ob,
		"passed": int(roll.successes) >= ob, "margin": int(roll.successes) - ob,
	}


## Opposed roll. Returns {a, b, winner: "a"|"b", margin}. Ties go to the side
## that rolled fewer dice, then to b (the defender).
static func roll_versus(rng: Dictionary, a_dice: int, b_dice: int) -> Dictionary:
	var a := Dice.roll_pool(rng, a_dice)
	var b := Dice.roll_pool(rng, b_dice)
	var winner: String
	if int(a.successes) != int(b.successes):
		winner = "a" if int(a.successes) > int(b.successes) else "b"
	else:
		winner = "a" if a_dice < b_dice else "b"
	return {"a": a, "b": b, "winner": winner, "margin": absi(int(a.successes) - int(b.successes))}
