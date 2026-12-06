class_name Rng
extends RefCounted
## Seeded, serializable PRNG (mulberry32).
##
## The whole state is one u32 inside a Dictionary ({"state": int}) that lives
## in the session state, so replaying a session's intents from the same seed
## reproduces every die. Bit-for-bit identical to the TypeScript reference.
##
## GDScript ints are 64-bit, so all arithmetic is masked to 32 bits, and
## imul splits the multiply so no intermediate exceeds 2^49.

const M := 0xFFFFFFFF


static func create(seed: int) -> Dictionary:
	return {"state": seed & M}


## 32-bit multiply, low 32 bits (JavaScript's Math.imul, unsigned).
static func imul(a: int, b: int) -> int:
	a &= M
	b &= M
	return ((a * (b & 0xFFFF)) + (((a * (b >> 16)) & 0xFFFF) << 16)) & M


## Advances the generator and returns a u32. Mutates rng.
static func next_u32(rng: Dictionary) -> int:
	var s: int = (int(rng.state) + 0x6D2B79F5) & M
	rng.state = s
	var t := s
	t = imul(t ^ (t >> 15), t | 1)
	t = t ^ ((t + imul(t ^ (t >> 7), t | 61)) & M)
	return (t ^ (t >> 14)) & M


## Uniform integer in [0, n).
static func next_int(rng: Dictionary, n: int) -> int:
	assert(n > 0, "next_int: n must be positive")
	return next_u32(rng) % n


static func roll_d6(rng: Dictionary) -> int:
	return next_int(rng, 6) + 1


static func pick(rng: Dictionary, items: Array) -> Variant:
	assert(not items.is_empty(), "pick: empty list")
	return items[next_int(rng, items.size())]


## items: Array of [item, weight] pairs with integer weights.
static func pick_weighted(rng: Dictionary, items: Array) -> Variant:
	var total := 0
	for pair in items:
		total += int(pair[1])
	var r := next_int(rng, total)
	for pair in items:
		if r < int(pair[1]):
			return pair[0]
		r -= int(pair[1])
	assert(false, "pick_weighted: unreachable")
	return null
