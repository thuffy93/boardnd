class_name Growth
extends RefCounted
## Characters' numbers, levels and Exp (Homeland: a class fixes the growth
## per level, with no points to spend; Exp can be lost, and a level with it).
## Pure functions on a sheet.

const STATS := ["life", "pow", "power", "speed", "wisdom"]


static func class_def(s: Dictionary) -> Dictionary:
	return WorldDef.CLASSES.get(s.get("class", ""), WorldDef.CLASSES.values()[0])


static func level(s: Dictionary) -> int:
	return int(s.get("level", 1))


static func exp_of(s: Dictionary) -> int:
	return int(s.get("exp", 0))


## A stat at a level, before gear: base + rate per level past the first.
static func stat_at(s: Dictionary, stat: String, lv: int) -> int:
	var c := class_def(s)
	return int(c.base[stat]) + int(floor(float(c.rate[stat]) * (lv - 1)))


## All five stats at the sheet's level, before gear.
static func stats(s: Dictionary) -> Dictionary:
	var out := {}
	for k in STATS:
		out[k] = stat_at(s, k, level(s))
	return out


## Techniques known at the sheet's level, in the order the class lists them.
static func techniques(s: Dictionary) -> Array:
	var known: Array = []
	var by: Dictionary = class_def(s).techniques
	for t in by:
		if level(s) >= int(by[t]):
			known.append(t)
	return known


## Total Exp needed to reach `lv`.
static func exp_for(s: Dictionary, lv: int) -> int:
	if lv <= 1:
		return 0
	return int(round(float(class_def(s).mult) * 12.0 * pow(lv - 1, 1.7)))


## Exp an award is worth to each of `n` sharers (Homeland splits by the
## square root of the party, so fighting together still pays).
static func share(amount: int, n: int) -> int:
	return int(round(amount / sqrt(maxf(1.0, n))))


## Adds (or, if negative, takes away) Exp. Returns events: "exp", then a
## "level" per level gained (with what it added), or "levelDown".
static func add_exp(s: Dictionary, id: String, amount: int) -> Array:
	var before := level(s)
	s.exp = clampi(exp_of(s) + amount, 0, exp_for(s, WorldDef.LEVEL_MAX))
	var events: Array = [{"t": "exp", "id": id, "amount": amount, "exp": s.exp}]
	var lv := before
	while lv < WorldDef.LEVEL_MAX and int(s.exp) >= exp_for(s, lv + 1):
		lv += 1
	while lv > 1 and int(s.exp) < exp_for(s, lv):
		lv -= 1
	s.level = lv
	if lv > before:
		for l in range(before + 1, lv + 1):
			var g := {}
			for k in STATS:
				var d := stat_at(s, k, l) - stat_at(s, k, l - 1)
				if d != 0:
					g[k] = d
			var learned: Array = []
			var by: Dictionary = class_def(s).techniques
			for t in by:
				if int(by[t]) == l:
					learned.append(WorldDef.TECHNIQUES[t].name)
			events.append({"t": "level", "id": id, "level": l, "gains": g, "learned": learned})
	elif lv < before:
		events.append({"t": "levelDown", "id": id, "level": lv})
	return events


## Progress through the current level, 0..1, for the HUD.
static func progress(s: Dictionary) -> float:
	var lv := level(s)
	if lv >= WorldDef.LEVEL_MAX:
		return 1.0
	var a := exp_for(s, lv)
	var b := exp_for(s, lv + 1)
	return clampf(float(exp_of(s) - a) / float(maxi(1, b - a)), 0.0, 1.0)
