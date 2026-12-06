class_name Dice
extends RefCounted
## Dice pools: d6, a 4-6 is a success ("lit").

const SUCCESS_MIN := 4


## Returns {faces, exploded, successes}. With explode, each 6 adds a die (chains).
static func roll_pool(rng: Dictionary, dice: int, explode := false) -> Dictionary:
	var faces: Array = []
	var exploded := 0
	var to_roll := maxi(0, dice)
	while to_roll > 0:
		to_roll -= 1
		var f := Rng.roll_d6(rng)
		faces.append(f)
		if explode and f == 6:
			to_roll += 1
			exploded += 1
	return {"faces": faces, "exploded": exploded, "successes": count_successes(faces)}


static func count_successes(faces: Array) -> int:
	var n := 0
	for f in faces:
		if int(f) >= SUCCESS_MIN:
			n += 1
	return n


## Probability that `dice` d6 produce at least `ob` successes (no explosions).
static func chance_to_pass(dice: int, ob: int) -> float:
	if ob <= 0:
		return 1.0
	if dice < ob:
		return 0.0
	var p := 0.0
	for k in range(ob, dice + 1):
		p += _binom(dice, k)
	return p / pow(2.0, dice)


static func _binom(n: int, k: int) -> float:
	var r := 1.0
	for i in range(1, k + 1):
		r = (r * (n - k + i)) / i
	return r
