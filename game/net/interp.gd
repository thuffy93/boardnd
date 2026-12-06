class_name Interp
extends RefCounted
## Smooths movement that arrives over the network. Each creature keeps a
## short history of where the host said it was, stamped with the host's
## tick; the client draws it a little in the past, blending between the two
## samples around that moment, so uneven packet timing doesn't show as
## stutter. Past the newest sample it extrapolates briefly, then holds.

const KEEP := 20  # samples per creature
const MAX_EXTRAPOLATE := 4.0  # ticks

var _hist := {}  # id -> [[tick, Vector2, Vector2 facing], ...] oldest first


func push(id: String, tick: float, pos: Vector2, facing: Vector2) -> void:
	var h: Array = _hist.get(id, [])
	if not h.is_empty() and float(h.back()[0]) >= tick:
		# Same tick (or out of order): just replace the newest.
		if float(h.back()[0]) == tick:
			h.back()[1] = pos
			h.back()[2] = facing
		return
	h.append([tick, pos, facing])
	if h.size() > KEEP:
		h.pop_front()
	_hist[id] = h


func forget(id: String) -> void:
	_hist.erase(id)


func clear() -> void:
	_hist.clear()


func has(id: String) -> bool:
	return _hist.has(id)


## Where to draw `id` at host time `tick`. [pos, facing], or [] if unknown.
func sample(id: String, tick: float) -> Array:
	var h: Array = _hist.get(id, [])
	if h.is_empty():
		return []
	if h.size() == 1 or tick <= float(h[0][0]):
		var first: Array = h[0] if tick <= float(h[0][0]) else h.back()
		return [first[1], first[2]]
	for i in range(h.size() - 1, 0, -1):
		var a: Array = h[i - 1]
		var b: Array = h[i]
		if tick >= float(a[0]) and tick <= float(b[0]):
			var w := (tick - float(a[0])) / maxf(0.0001, float(b[0]) - float(a[0]))
			return [Vector2(a[1]).lerp(b[1], w), b[2] if w > 0.5 else a[2]]
	# Newer than anything we have: carry on a little along the last step.
	var a: Array = h[h.size() - 2]
	var b: Array = h.back()
	var over := minf(tick - float(b[0]), MAX_EXTRAPOLATE)
	var vel: Vector2 = (Vector2(b[1]) - Vector2(a[1])) / maxf(0.0001, float(b[0]) - float(a[0]))
	if vel.length() > 1.5:  # faster than 45 m/s is a teleport, not a walk
		vel = Vector2.ZERO
	return [Vector2(b[1]) + vel * over, b[2]]
