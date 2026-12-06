class_name Growth
extends RefCounted
## Levels and Exp (Homeland: fixed per-class growth with no points to
## spend; Exp can be lost, and a level with it). Pure functions on a sheet.


static func row(s: Dictionary) -> Dictionary:
	return ValeDef.GROWTH.get(s.get("calling", ""), ValeDef.DEFAULT_GROWTH)


static func level(s: Dictionary) -> int:
	return int(s.get("level", 1))


static func exp_of(s: Dictionary) -> int:
	return int(s.get("exp", 0))


## Total Exp needed to reach `lv`.
static func exp_for(s: Dictionary, lv: int) -> int:
	if lv <= 1:
		return 0
	return int(round(float(row(s).mult) * 12.0 * pow(lv - 1, 1.7)))


## What a level adds over level 1: {life, atk, def, spd, wild}.
static func gains_at(s: Dictionary, lv: int) -> Dictionary:
	var r := row(s)
	var n := lv - 1
	return {
		"life": int(r.life) * n,
		"atk": n / int(r.atk_every),
		"def": n / int(r.def_every),
		"spd": n / int(r.spd_every),
		"wild": n / int(r.wild_every),
	}


## Exp an award is worth to each of `n` sharers (Homeland splits by the
## square root of the party, so fighting together still pays).
static func share(amount: int, n: int) -> int:
	return int(round(amount / sqrt(maxf(1.0, n))))


## Adds (or, if negative, takes away) Exp. Returns events: "exp", then a
## "level" per level gained, or "levelDown" if one was lost.
static func add_exp(s: Dictionary, id: String, amount: int) -> Array:
	var before := level(s)
	s.exp = clampi(exp_of(s) + amount, 0, exp_for(s, ValeDef.LEVEL_MAX))
	var events: Array = [{"t": "exp", "id": id, "amount": amount, "exp": s.exp}]
	var lv := before
	while lv < ValeDef.LEVEL_MAX and int(s.exp) >= exp_for(s, lv + 1):
		lv += 1
	while lv > 1 and int(s.exp) < exp_for(s, lv):
		lv -= 1
	s.level = lv
	if lv > before:
		for l in range(before + 1, lv + 1):
			var a := gains_at(s, l)
			var b := gains_at(s, l - 1)
			var g := {}
			for k in a:
				if a[k] != b[k]:
					g[k] = a[k] - b[k]
			events.append({"t": "level", "id": id, "level": l, "gains": g})
	elif lv < before:
		events.append({"t": "levelDown", "id": id, "level": lv})
	return events


## Progress through the current level, 0..1, for the HUD.
static func progress(s: Dictionary) -> float:
	var lv := level(s)
	if lv >= ValeDef.LEVEL_MAX:
		return 1.0
	var a := exp_for(s, lv)
	var b := exp_for(s, lv + 1)
	return clampf(float(exp_of(s) - a) / float(maxi(1, b - a)), 0.0, 1.0)
