class_name QuesterRules
extends RefCounted
## Questers (player characters): abilities, skills, conditions, advancement.
##
## A Quester is a Dictionary with camelCase keys (the save/wire format):
## id, name, kin, calling, abilities{brawn,wits,heart}, wild, wildMax,
## skills{}, skillLog{skill:{passes,fails}}, traits[], belief, goal, instinct,
## conditions[], downed, embers, resolve, checks.

const ABILITIES := ["brawn", "wits", "heart"]
const SKILLS := [
	"fighter", "scout", "pathfinder", "healer", "lore", "hunter",
	"crafter", "speaker", "weatherwise", "survivalist", "lamplighter",
]

## The ability a Quester falls back on when untrained in a skill.
const SKILL_ABILITY := {
	"fighter": "brawn", "hunter": "brawn", "pathfinder": "brawn", "survivalist": "brawn",
	"scout": "wits", "lore": "wits", "crafter": "wits", "weatherwise": "wits", "lamplighter": "wits",
	"healer": "heart", "speaker": "heart",
}

const CONDITIONS := ["hungry", "tired", "angry", "hurt", "sick"]

const CONDITION_RULES := {
	"hungry": {
		"summary": "-1 disposition in conflicts; must recover Hungry before Tired.",
		"recoverOb": 1, "recoverWith": ["survivalist", "hunter", "brawn"],
	},
	"tired": {"summary": "-1D on every test.", "recoverOb": 2, "recoverWith": ["heart"]},
	"angry": {
		"summary": "Cannot help others or spend Embers.",
		"recoverOb": 2, "recoverWith": ["heart", "speaker"],
	},
	"hurt": {"summary": "-1D on Brawn-based tests.", "recoverOb": 3, "recoverWith": ["healer", "brawn"]},
	"sick": {"summary": "-1D on Wits- and Heart-based tests.", "recoverOb": 3, "recoverWith": ["healer", "brawn"]},
}

## Beginner's-luck attempts needed to learn a skill at rating 2.
const LEARN_ATTEMPTS := 4
const SKILL_MAX := 6


static func has_condition(q: Dictionary, c: String) -> bool:
	return q.conditions.has(c)


## Returns "added", "already" or "downed". Taking a condition while both
## Hurt and Sick downs the Quester.
static func add_condition(q: Dictionary, c: String) -> String:
	if has_condition(q, "hurt") and has_condition(q, "sick"):
		q.downed = true
		return "downed"
	if has_condition(q, c):
		return "already"
	q.conditions.append(c)
	return "added"


static func remove_condition(q: Dictionary, c: String) -> bool:
	var i: int = q.conditions.find(c)
	if i < 0:
		return false
	q.conditions.remove_at(i)
	return true


static func skill_rating(q: Dictionary, s: String) -> int:
	return int(q.skills.get(s, 0))


## Passes needed to advance from rating R: R. Fails needed: ceil(R/2).
static func advancement_needs(rating: int) -> Dictionary:
	return {"passes": rating, "fails": ceili(rating / 2.0)}


## Records a test of `skill`; advances it if the tally is met.
## Returns the new rating if it changed, else -1.
static func log_skill_test(q: Dictionary, skill: String, passed: bool) -> int:
	if not q.skillLog.has(skill):
		q.skillLog[skill] = {"passes": 0, "fails": 0}
	var log: Dictionary = q.skillLog[skill]
	if passed:
		log.passes = int(log.passes) + 1
	else:
		log.fails = int(log.fails) + 1
	var rating := skill_rating(q, skill)
	if rating == 0:
		if int(log.passes) + int(log.fails) >= LEARN_ATTEMPTS:
			q.skills[skill] = 2
			q.skillLog[skill] = {"passes": 0, "fails": 0}
			return 2
		return -1
	if rating >= SKILL_MAX:
		return -1
	var need := advancement_needs(rating)
	if int(log.passes) >= int(need.passes) and int(log.fails) >= int(need.fails):
		q.skills[skill] = rating + 1
		q.skillLog[skill] = {"passes": 0, "fails": 0}
		return rating + 1
	return -1
