class_name FloorGen
extends RefCounted
## Generated dungeon floors (the hybrid study, docs/HYBRID_STUDY.md §5 Q5).
##
## A floor is rooms joined by one-tile corridors on a grid of TILE-sized
## cells, built fresh from a seed each time its zone opens. The generator
## guarantees a path from the start to the stairs, adds one extra corridor
## so the floor has a loop (jaquaying: never a single route), and gives each
## floor one reward room (a cache) and one setback room (a crowded spawn),
## the five-room dungeon's beats. Every other room rolls the floor's spawn
## table, as Homeland's weighted spawn events do.
##
## The output is an ordinary map definition (WorldDef.MAPS shape) plus a
## `grid`: rows of '#' (rock) and '.' (floor). Zones and the client read the
## grid for walls; everything else treats a floor like any other map.

const TILE := 2.5
const ROCK := "#"
const OPEN := "."


## A floor for the map `id`, from its static `spec` (WorldDef.MAPS[id]).
static func generate(id: String, spec: Dictionary, seed: int) -> Dictionary:
	var g: Dictionary = spec.gen
	var rng := Rng.create(seed)
	var w: int = g.get("w", 28)
	var h: int = g.get("h", 22)
	var cells: Array = []
	for y in h:
		var row: Array = []
		row.resize(w)
		row.fill(ROCK)
		cells.append(row)

	var rooms := _place_rooms(rng, w, h, int(g.get("rooms", 6)))
	for r in rooms:
		_carve_rect(cells, r)
	# Join each room to the next one along: a guaranteed chain through all.
	rooms.sort_custom(func(a: Rect2i, b: Rect2i): return a.position.x < b.position.x)
	for i in range(1, rooms.size()):
		_corridor(rng, cells, _mid(rooms[i - 1]), _mid(rooms[i]))
	# One more between rooms that aren't neighbours: a loop.
	if rooms.size() >= 4:
		var a := Rng.next_int(rng, rooms.size() - 2)
		var b := a + 2 + Rng.next_int(rng, rooms.size() - a - 2)
		_corridor(rng, cells, _mid(rooms[a]), _mid(rooms[b]))

	var x0 := -w * TILE / 2.0
	var z0 := -h * TILE / 2.0
	var rows: Array = cells.map(func(r): return "".join(r))
	var def := {
		"name": spec.name, "palette": spec.get("palette", "cave"), "floor": g.get("floor", 1),
		"bounds": [x0, z0, w * TILE, h * TILE],
		"grid": {"w": w, "h": h, "tile": TILE, "x0": x0, "z0": z0, "rows": rows},
		"exits": [], "things": [], "spawns": [],
		"dungeon": true, "clock": g.get("clock", {}),
	}

	# The start is the first room; the stairs go in the room farthest from it
	# by walking distance, so the way down is always the long way round.
	var start: Rect2i = rooms[0]
	var dist := _distances(def, _mid(start))
	var order := range(1, rooms.size())
	order.sort_custom(func(a, b): return int(dist.get(_mid(rooms[a]), 0)) > int(dist.get(_mid(rooms[b]), 0)))
	var far: Rect2i = rooms[order[0]]
	def.arrive = _pos(def, _mid(start))
	if g.has("back"):
		# The way out sits in the start room's corner, clear of where you stand.
		var corner := start.position
		def.exits.append({"id": "out", "to": g.back, "pos": _arr(_pos(def, corner)), "label": g.get("back_label", "Way out"),
			"arrive": g.get("back_arrive", null)})
	if g.has("next"):
		def.exits.append({"id": "down", "to": g.next, "pos": _arr(_pos(def, _mid(far))), "label": "Stairs down", "stairs": true})

	# Set pieces: the goal (if any) waits in the far room, beside the stairs;
	# then a reward room and a setback room among the rest.
	var rest: Array = order.slice(1)
	for t in g.get("goal", []):
		var gt: Dictionary = t.duplicate(true)
		gt.pos = _arr(_pos(def, _mid(far) + Vector2i(-1, -1)))
		def.things.append(gt)
	if not rest.is_empty() and g.has("cache"):
		var r: Rect2i = rooms[rest.pop_back()]
		var items: Array = []
		for i in int(g.cache.get("count", 2)):
			var it: String = Rng.pick_weighted(rng, g.cache.table)
			if it != "":
				items.append(it)
		def.things.append({"id": "cache", "kind": "use", "name": "Cache", "pos": _arr(_pos(def, _mid(r))),
			"action": "loot", "items": items, "prompt": "Open the cache", "look": "cache"})
	if g.has("junk"):
		# Junk everywhere but the start room: rarer finds lie deeper in.
		var picks: Array = []
		for j in WorldDef.JUNK:
			picks.append([j, int(j[3])])
		for i in int(g.junk.count):
			var room: Rect2i = rooms[1 + Rng.next_int(rng, rooms.size() - 1)]
			var cell := room.position + Vector2i(Rng.next_int(rng, room.size.x), Rng.next_int(rng, room.size.y))
			var j: Array = Rng.pick_weighted(rng, picks)
			var value := maxi(1, int(round(float(j[2]) * float(g.junk.get("mult", 1.0)))))
			def.things.append({"id": "junk%d" % i, "kind": "junk", "name": j[0], "model": j[1], "value": value,
				"pos": _arr(_pos(def, cell))})
	if not rest.is_empty() and g.has("house"):
		var r: Rect2i = rooms[rest.pop_front()]
		def.spawns.append({"at": _arr(_pos(def, _mid(r))), "table": g.house, "house": true})
	for i in rest:
		def.spawns.append({"at": _arr(_pos(def, _mid(rooms[i]))), "table": g.spawn})
	if g.has("guard"):
		# Something always stands between you and the stairs.
		def.spawns.append({"at": _arr(_pos(def, _mid(far) + Vector2i(1, 1))), "table": g.guard})
	def.rooms = rooms.map(func(r: Rect2i): return [r.position.x, r.position.y, r.size.x, r.size.y])
	return def


# ---------------------------------------------------------------- building

static func _place_rooms(rng: Dictionary, w: int, h: int, want: int) -> Array:
	var rooms: Array = []
	var tries := 0
	while rooms.size() < want and tries < want * 40:
		tries += 1
		var rw := 4 + Rng.next_int(rng, 4)
		var rh := 4 + Rng.next_int(rng, 3)
		var r := Rect2i(1 + Rng.next_int(rng, w - rw - 2), 1 + Rng.next_int(rng, h - rh - 2), rw, rh)
		if rooms.any(func(o: Rect2i): return o.grow(2).intersects(r)):
			continue
		rooms.append(r)
	return rooms


static func _carve_rect(cells: Array, r: Rect2i) -> void:
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			cells[y][x] = OPEN


## An L-shaped corridor one cell wide, turning at a random corner.
static func _corridor(rng: Dictionary, cells: Array, a: Vector2i, b: Vector2i) -> void:
	var bend := Vector2i(b.x, a.y) if Rng.next_int(rng, 2) == 0 else Vector2i(a.x, b.y)
	for leg in [[a, bend], [bend, b]]:
		var p: Vector2i = leg[0]
		var to: Vector2i = leg[1]
		var d := Vector2i(signi(to.x - p.x), signi(to.y - p.y))
		cells[p.y][p.x] = OPEN
		while p != to:
			p += d
			cells[p.y][p.x] = OPEN


static func _mid(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


static func _arr(v: Vector2) -> Array:
	return [v.x, v.y]


# ---------------------------------------------------------------- queries

## The middle of a cell, in world units.
static func _pos(def: Dictionary, cell: Vector2i) -> Vector2:
	var g: Dictionary = def.grid
	return Vector2(g.x0 + (cell.x + 0.5) * g.tile, g.z0 + (cell.y + 0.5) * g.tile)


static func centre(def: Dictionary, cell: Vector2i) -> Vector2:
	return _pos(def, cell)


static func cell(def: Dictionary, pos: Vector2) -> Vector2i:
	var g: Dictionary = def.grid
	return Vector2i(int(floor((pos.x - g.x0) / g.tile)), int(floor((pos.y - g.z0) / g.tile)))


static func open_cell(def: Dictionary, c: Vector2i) -> bool:
	var g: Dictionary = def.grid
	if c.x < 0 or c.y < 0 or c.x >= int(g.w) or c.y >= int(g.h):
		return false
	return String(g.rows[c.y])[c.x] == OPEN


## Can something stand here? Maps without a grid are open inside their bounds.
static func walkable(def: Dictionary, pos: Vector2) -> bool:
	if not def.has("grid"):
		var b: Array = def.bounds
		return Rect2(b[0], b[1], b[2], b[3]).has_point(pos)
	return open_cell(def, cell(def, pos))


const _DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]


## A diagonal step needs both sides open, so nothing cuts a corner.
static func can_step(def: Dictionary, from: Vector2i, d: Vector2i) -> bool:
	if not open_cell(def, from + d):
		return false
	if d.x != 0 and d.y != 0:
		return open_cell(def, from + Vector2i(d.x, 0)) and open_cell(def, from + Vector2i(0, d.y))
	return true


## Walking distance in steps from `from` to every reachable cell.
static func _distances(def: Dictionary, from: Vector2i) -> Dictionary:
	var dist := {from: 0}
	var queue: Array = [from]
	while not queue.is_empty():
		var c: Vector2i = queue.pop_front()
		for d in _DIRS:
			if can_step(def, c, d) and not dist.has(c + d):
				dist[c + d] = int(dist[c]) + 1
				queue.append(c + d)
	return dist


static func reachable(def: Dictionary, a: Vector2, b: Vector2) -> bool:
	return _distances(def, cell(def, a)).has(cell(def, b))
