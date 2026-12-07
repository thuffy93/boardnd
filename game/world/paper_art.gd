class_name PaperArt
extends RefCounted
## Pop-up-book cutouts painted in code (docs/PIT.md, art route A): each
## picture is a list of simple shapes, inked, then trimmed with a cream
## paper margin like something cut out of a storybook with scissors.
## Placeholder art that real drawings replace later: what matters here is
## how flat cards read in the 3D world, not the drawing.
##
## Coordinates are canvas pixels, y down. A critter's canvas has its feet at
## the bottom; `anchors` say where wearables attach (canvas pixels).

const PAPER := Color("fbf3df")
const INK := Color("2b2230")
const MARGIN := 5.0  # the paper border, px
const INK_W := 2.2  # the ink line around each piece, px

const CRITTER_SIZE := Vector2i(200, 250)

## The cast: original object-head critters. `body`: shirt, trousers, hands.
const CRITTERS := {
	"toaster": {"name": "Toastling", "body": ["8fd3b6", "4a6fa5", "f6e7c8"]},
	"teapot": {"name": "Teapot", "body": ["f28c8c", "6b5b95", "f6e7c8"]},
	"cabbage": {"name": "Cabbage", "body": ["f4a259", "3d5a80", "f6e7c8"]},
}
## More heads, for townsfolk (on the same body, in their own colours).
const FOLK_HEADS := ["mug", "boot", "lightbulb"]

## Who in town is what: a head and body colours [shirt, trousers, hands].
const FOLK := {
	"elder": ["lightbulb", ["8e7cc3", "4b3f72", "f6e7c8"]],
	"villager": ["cabbage", ["e9c46a", "6d597a", "f6e7c8"]],
	"hiring": ["mug", ["e76f51", "264653", "f6e7c8"]],
	"keeper": ["boot", ["90be6d", "577590", "f6e7c8"]],
	"miller": ["mug", ["f4f1de", "81b29a", "f6e7c8"]],
	"merchant": ["teapot", ["2a9d8f", "e9c46a", "f6e7c8"]],
	"farmhand": ["boot", ["f4a261", "2a9d8f", "f6e7c8"]],
	"gatekeeper": ["lamp"],
	"thief": ["crow"],
}

## Monsters: bedtime things gone wrong (docs/PIT.md). A WorldDef.MONSTERS
## type -> its picture and how big it stands next to a critter.
const BEASTS := {
	"skeleton": {"name": "Too-Big Teddy", "scale": 1.35},
	"minion": {"name": "Sock Goblin", "scale": 0.85},
	"caller": {"name": "Shushing Ghost", "scale": 1.1},
	"skulker": {"name": "Dust Bunny", "scale": 0.8},
	"thief": {"name": "Bandit Crow", "scale": 1.0},
	"gatekeeper": {"name": "The Lamp that Watches", "scale": 1.3},
}

## Where wearables go on every critter (they share a body).
const ANCHORS := {"head": Vector2(100, 58), "back": Vector2(100, 138), "hand": Vector2(146, 196)}

## Wearables: canvas size, the pixel that sits on the anchor, the slot
## (matching the loot slots), and how far in front of (+) or behind (-)
## the body card it stands.
const WEARABLES := {
	"party_hat": {"name": "Party Hat", "slot": "head", "size": Vector2i(80, 92), "pivot": Vector2(40, 84), "z": 0.02},
	"sock_cape": {"name": "Sock Cape", "slot": "back", "size": Vector2i(140, 150), "pivot": Vector2(70, 8), "z": -0.02},
	"spoon": {"name": "Big Spoon", "slot": "hand", "size": Vector2i(64, 134), "pivot": Vector2(32, 96), "z": 0.03},
}

static var _cache := {}


## A critter (or townsfolk head on the critter body); `body` overrides
## its colours.
static func critter(id: String, body: Array = []) -> Texture2D:
	return _cached("c:%s:%s" % [id, ",".join(body)], func(): return _paint(CRITTER_SIZE, _critter_shapes(id, body)))


## A monster, by its WorldDef.MONSTERS type (or a beast picture id).
static func beast(id: String) -> Texture2D:
	return _cached("b:" + id, func(): return _paint(CRITTER_SIZE, _beast_shapes(id)))


## A townsperson's picture by their id in the map (FOLK; a mug otherwise).
static func folk(id: String) -> Texture2D:
	var f: Array = FOLK.get(id, ["mug", ["c9b8a0", "6b705c", "f6e7c8"]])
	if f[0] in ["lamp", "crow"]:
		return beast({"lamp": "gatekeeper", "crow": "thief"}[f[0]])
	return critter(f[0], f[1] if f.size() > 1 else [])


static func wearable(id: String) -> Texture2D:
	return _cached("w:" + id, func(): return _paint(WEARABLES[id].size, _wear_shapes(id)))


static func _cached(key: String, make: Callable) -> Texture2D:
	if not _cache.has(key):
		_cache[key] = make.call()
	return _cache[key]


# ---------------------------------------------------------------- shapes
# A shape: {k: kind, ..., c: Color, flat: no ink line and no margin (for
# faces and details drawn on a piece)}.

static func _c(x: float, y: float, r: float, col: String, flat := false) -> Dictionary:
	return {"k": "circle", "p": Vector2(x, y), "r": r, "c": Color(col), "flat": flat}


static func _e(x: float, y: float, rx: float, ry: float, col: String, flat := false) -> Dictionary:
	return {"k": "ellipse", "p": Vector2(x, y), "rx": rx, "ry": ry, "c": Color(col), "flat": flat}


static func _b(x: float, y: float, hw: float, hh: float, r: float, col: String, flat := false) -> Dictionary:
	return {"k": "box", "p": Vector2(x, y), "h": Vector2(hw, hh), "r": r, "c": Color(col), "flat": flat}


static func _s(x0: float, y0: float, x1: float, y1: float, r: float, col: String, flat := false) -> Dictionary:
	return {"k": "seg", "a": Vector2(x0, y0), "b": Vector2(x1, y1), "r": r, "c": Color(col), "flat": flat}


static func _p(points: Array, col: String, flat := false) -> Dictionary:
	return {"k": "poly", "pts": points.map(func(q): return Vector2(q[0], q[1])), "c": Color(col), "flat": flat}


## Two dot eyes with a shine, a smile and pink cheeks, centred on (x, y).
static func _face(x: float, y: float, gap := 15.0) -> Array:
	return [
		_c(x - gap, y, 5.5, "2b2230", true), _c(x + gap, y, 5.5, "2b2230", true),
		_c(x - gap + 1.8, y - 2.0, 1.8, "ffffff", true), _c(x + gap + 1.8, y - 2.0, 1.8, "ffffff", true),
		_c(x - gap - 8, y + 9, 5.0, "ff9fb2", true), _c(x + gap + 8, y + 9, 5.0, "ff9fb2", true),
		_s(x - 6, y + 10, x, y + 13, 1.6, "2b2230", true), _s(x, y + 13, x + 6, y + 10, 1.6, "2b2230", true),
	]


static func _body(shirt: String, pants: String, hands: String) -> Array:
	return [
		_s(87, 200, 85, 232, 9, pants), _s(113, 200, 115, 232, 9, pants),
		_e(80, 238, 14, 7, "5a3e36"), _e(120, 238, 14, 7, "5a3e36"),
		_s(72, 152, 56, 192, 8, shirt), _s(128, 152, 144, 192, 8, shirt),
		_c(55, 197, 9, hands), _c(145, 197, 9, hands),
		_b(100, 176, 31, 36, 13, shirt),
		_s(100, 152, 100, 204, 1.4, "00000030", true),  # a fold down the front
	]


static func _critter_shapes(id: String, body: Array = []) -> Array:
	var b: Array = body if not body.is_empty() else CRITTERS.get(id, {"body": ["c9b8a0", "6b705c", "f6e7c8"]}).body
	var out := _body(b[0], b[1], b[2])
	match id:
		"toaster":
			out.append_array([
				_b(90, 56, 13, 16, 6, "e0b36a"), _b(90, 52, 9, 10, 4, "f3d39a", true),  # the toast, popping
				_b(100, 102, 47, 40, 13, "c3cad3"),
				_s(80, 66, 96, 66, 2.4, "6d7480", true), _s(104, 66, 120, 66, 2.4, "6d7480", true),
				_b(100, 134, 40, 4, 3, "a9b0bb", true),
				_s(147, 92, 158, 92, 4, "8a8f99"),
			])
			out.append_array(_face(100, 100))
		"teapot":
			out.append_array([
				_s(140, 112, 168, 82, 8, "c7a4e0"), _c(169, 80, 6, "c7a4e0"),
				_s(60, 88, 44, 100, 6, "c7a4e0"), _s(44, 100, 60, 124, 6, "c7a4e0"),
				_e(100, 106, 46, 37, "c7a4e0"),
				_e(100, 72, 26, 10, "a986c6"), _c(100, 60, 7, "f2c14e"),
				_s(62, 118, 138, 118, 3, "e9d5f5", true),  # a painted band
			])
			out.append_array(_face(100, 100))
		"cabbage":
			out.append_array([
				_c(66, 108, 25, "5fa652"), _c(134, 108, 25, "5fa652"),
				_c(100, 104, 46, "7cc26b"),
				_c(100, 78, 30, "93d47f"),
				_s(100, 60, 100, 82, 1.6, "c4ecb3", true), _s(78, 100, 64, 92, 1.6, "c4ecb3", true),
				_s(122, 100, 136, 92, 1.6, "c4ecb3", true),
			])
			out.append_array(_face(100, 106))
		"mug":
			out.append_array([
				_s(140, 84, 158, 96, 7, "7ec8e3"), _s(158, 96, 140, 122, 7, "7ec8e3"),
				_b(100, 104, 42, 40, 9, "7ec8e3"),
				_e(100, 68, 38, 7, "6f4e37", true),
				_b(100, 128, 42, 5, 2, "f4f1de", true),
			])
			out.append_array(_face(100, 100))
		"boot":
			out.append_array([
				_e(126, 132, 30, 14, "8b5a2b"),
				_b(96, 98, 36, 46, 10, "8b5a2b"),
				_b(96, 56, 38, 6, 3, "6b4220"),
				_s(84, 116, 108, 128, 1.8, "f4e1c1", true), _s(108, 116, 84, 128, 1.8, "f4e1c1", true),
			])
			out.append_array(_face(96, 90, 13.0))
		"lightbulb":
			out.append_array([
				_b(100, 136, 20, 10, 3, "b0b6c0"),
				_c(100, 88, 44, "fff3a6"),
				_s(84, 136, 116, 136, 1.4, "7d8590", true), _s(84, 130, 116, 130, 1.4, "7d8590", true),
				_s(92, 118, 100, 108, 1.4, "e0a800", true), _s(100, 108, 108, 118, 1.4, "e0a800", true),
			])
			out.append_array(_face(100, 82))
	return out


static func _eye(x: float, y: float, r: float, look := Vector2(1.5, 1.0)) -> Array:
	return [_c(x, y, r, "ffffff"), _c(x + look.x, y + look.y, r * 0.5, "2b2230", true),
		_c(x + look.x + r * 0.18, y + look.y - r * 0.2, r * 0.15, "ffffff", true)]


## The monsters. Every one is still somebody's bedtime toy, sock or lamp.
static func _beast_shapes(id: String) -> Array:
	var out: Array = []
	match id:
		"skeleton":  # Too-Big Teddy: one button eye, one stitched X
			out = [
				_e(74, 226, 22, 16, "a5764f"), _e(126, 226, 22, 16, "a5764f"),
				_e(48, 160, 18, 30, "a5764f"), _e(152, 160, 18, 30, "a5764f"),
				_e(100, 172, 52, 56, "a5764f"),
				_e(100, 182, 30, 34, "d9b38c", true),
				_c(62, 46, 18, "a5764f"), _c(138, 46, 18, "a5764f"),
				_c(62, 46, 9, "d9b38c", true), _c(138, 46, 9, "d9b38c", true),
				_c(100, 84, 46, "a5764f"),
				_e(100, 102, 20, 14, "d9b38c"), _e(100, 96, 7, 5, "3b2a24", true),
				_s(100, 101, 100, 110, 1.5, "3b2a24", true),
				_c(80, 76, 8, "2b2230"), _c(82, 73, 2, "ffffff", true),
				_s(114, 68, 128, 82, 2.2, "2b2230", true), _s(128, 68, 114, 82, 2.2, "2b2230", true),
				_s(100, 150, 100, 210, 1.2, "6e4a2f", true),
				_s(94, 160, 106, 160, 1.2, "6e4a2f", true), _s(94, 176, 106, 176, 1.2, "6e4a2f", true),
				_s(94, 192, 106, 192, 1.2, "6e4a2f", true),
			]
		"minion":  # Sock Goblin: a stripy sock with googly eyes and a jagged grin
			out = [
				_s(66, 150, 46, 176, 5, "e85d75"), _s(134, 150, 154, 176, 5, "e85d75"),
				_e(116, 214, 52, 26, "e85d75"),
				_s(100, 80, 100, 200, 42, "e85d75"),
			]
			for y in [92, 132, 172]:
				out.append(_b(100, y, 40, 7, 2, "ffd6e0", true))
			out.append(_e(116, 222, 44, 14, "c94060", true))
			out.append_array(_eye(84, 98, 14, Vector2(2, 2)))
			out.append_array(_eye(118, 102, 11, Vector2(-2, 2)))
			out.append(_p([[78, 124], [124, 124], [116, 140], [108, 130], [100, 142], [92, 130], [84, 140]], "2b2230", true))
		"caller":  # Shushing Ghost: a bedsheet librarian, finger to its lips
			out = [
				_c(100, 30, 14, "dfe3f5"),
				_e(100, 96, 56, 60, "eef0ff"),
				_b(100, 166, 56, 56, 8, "eef0ff"),
			]
			for x in [58, 86, 114, 142]:
				out.append(_c(x, 220, 15, "eef0ff"))
			# One sheet, not three pieces: paint the fills again over the seams.
			for sh in out.slice(1):
				var f: Dictionary = sh.duplicate()
				f.flat = true
				out.append(f)
			out.append_array([
				_c(80, 94, 13, "2b2230", true), _c(80, 94, 10, "eef0ff", true), _c(80, 96, 4, "2b2230", true),
				_c(120, 94, 13, "2b2230", true), _c(120, 94, 10, "eef0ff", true), _c(120, 96, 4, "2b2230", true),
				_s(93, 94, 107, 94, 1.8, "2b2230", true),
				_e(100, 126, 8, 6, "2b2230", true),
				_s(140, 180, 104, 124, 8, "eef0ff"), _c(102, 120, 6, "eef0ff"),
			])
		"skulker":  # Dust Bunny: a grey fluff with long ears and beady eyes
			out = [
				_e(78, 70, 11, 40, "9a9aa6"), _e(122, 66, 11, 44, "9a9aa6"),
				_e(78, 72, 5, 30, "d6b8c4", true), _e(122, 68, 5, 34, "d6b8c4", true),
				_e(80, 232, 18, 9, "8a8a96"), _e(120, 232, 18, 9, "8a8a96"),
			]
			for a in 14:  # the fluff
				var ang := TAU * a / 14.0
				out.append(_c(100 + cos(ang) * 50, 170 + sin(ang) * 52, 16, "9a9aa6"))
			out.append(_c(100, 170, 52, "a8a8b4"))
			out.append_array([
				_c(84, 160, 5, "c0392b", true), _c(116, 160, 5, "c0392b", true),
				_c(85, 158, 1.6, "ffffff", true), _c(117, 158, 1.6, "ffffff", true),
				_s(92, 182, 108, 182, 1.6, "4a4a55", true),
			])
		"thief":  # Bandit Crow: a red mask and a stolen spoon's gleam in its eye
			out = [
				_s(88, 196, 84, 236, 3, "f2a541"), _s(112, 196, 116, 236, 3, "f2a541"),
				_e(100, 160, 48, 58, "2f3142"),
				_e(64, 164, 20, 42, "262838"),
				_c(100, 88, 38, "2f3142"),
				_p([[130, 80], [178, 92], [130, 104]], "f2c14e"),
				_b(100, 82, 40, 9, 4, "d62828"),
				_s(62, 82, 48, 100, 3, "d62828"),
			]
			out.append_array(_eye(114, 82, 7, Vector2(1.5, 0.5)))
			out.append(_e(100, 176, 26, 30, "454860", true))
		"gatekeeper":  # The Lamp that Watches: one great eye on its shade
			out = [
				_e(100, 238, 40, 8, "c9a227"),
				_s(100, 236, 100, 120, 6, "c9a227"),
				_s(100, 170, 70, 196, 4, "c9a227"), _s(100, 170, 130, 196, 4, "c9a227"),
				_p([[44, 128], [156, 128], [130, 32], [70, 32]], "f6d27a"),
			]
			for x in range(52, 152, 12):
				out.append(_c(x, 132, 5, "e07a5f", true))
			out.append_array([
				_e(100, 82, 26, 18, "ffffff"), _c(100, 84, 11, "3d5a80", true), _c(100, 84, 6, "2b2230", true),
				_c(104, 80, 2.5, "ffffff", true),
				_s(74, 62, 92, 66, 2, "2b2230", true), _s(108, 66, 126, 62, 2, "2b2230", true),
			])
	return out


static func _wear_shapes(id: String) -> Array:
	match id:
		"party_hat":
			return [
				_p([[14, 84], [66, 84], [40, 16]], "ff6fa8"),
				_c(31, 70, 4, "ffe066", true), _c(48, 60, 4, "ffe066", true), _c(38, 45, 3.5, "ffe066", true),
				_c(51, 77, 3.5, "ffe066", true),
				_b(40, 82, 26, 4, 2, "ffe066"),
				_c(40, 14, 9, "fff3b0"),
			]
		"sock_cape":
			var out: Array = [_p([[46, 4], [94, 4], [122, 126], [18, 126]], "9b5de5"),
				_e(70, 128, 52, 16, "9b5de5")]
			for i in 4:  # stripes, narrowing up the cape
				var y := 26.0 + i * 26.0
				var hw := 24.0 + (y - 4.0) * 0.23 - 5.0
				out.append(_b(70, y, hw, 5, 2, "f7f052", true))
			out.append(_e(70, 132, 40, 8, "7b3fc4", true))  # the heel
			return out
		"spoon":
			return [
				_s(32, 126, 32, 62, 5.5, "d9dee6"),
				_e(32, 34, 19, 27, "e6ebf2"),
				_e(26, 26, 5, 10, "ffffff", true),
			]
	return []


# ---------------------------------------------------------------- painting

## Paints shapes onto a transparent canvas: first every piece grown by the
## paper margin (the scissors' cut), then each piece in order with its ink
## line, then a little paper grain.
static func _paint(size: Vector2i, shapes: Array) -> ImageTexture:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for s in shapes:
		if not s.flat:
			_fill(img, s, MARGIN + INK_W, PAPER)
	for s in shapes:
		if not s.flat:
			_fill(img, s, INK_W, INK)
		_fill(img, s, 0.0, s.c)
	_grain(img)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _fill(img: Image, s: Dictionary, grow: float, col: Color) -> void:
	var r := _bounds(s).grow(grow + 2.0)
	var x0 := maxi(0, int(r.position.x))
	var y0 := maxi(0, int(r.position.y))
	var x1 := mini(img.get_width() - 1, int(r.end.x))
	var y1 := mini(img.get_height() - 1, int(r.end.y))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var cover := clampf(0.5 - (_sd(s, Vector2(x + 0.5, y + 0.5)) - grow), 0.0, 1.0)
			if cover <= 0.0:
				continue
			var a := cover * col.a
			var was := img.get_pixel(x, y)
			if was.a <= 0.0:
				img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
			else:
				var mixed := Color(was.r, was.g, was.b).lerp(Color(col.r, col.g, col.b), a)
				mixed.a = maxf(was.a, a)
				img.set_pixel(x, y, mixed)


static func _bounds(s: Dictionary) -> Rect2:
	match s.k:
		"circle":
			return Rect2(s.p - Vector2.ONE * s.r, Vector2.ONE * s.r * 2.0)
		"ellipse":
			return Rect2(s.p - Vector2(s.rx, s.ry), Vector2(s.rx, s.ry) * 2.0)
		"box":
			return Rect2(s.p - s.h, s.h * 2.0)
		"seg":
			return Rect2(s.a, Vector2.ZERO).expand(s.b).grow(s.r)
		"poly":
			var r := Rect2(s.pts[0], Vector2.ZERO)
			for q in s.pts:
				r = r.expand(q)
			return r
	return Rect2()


## Signed distance from p to the shape's edge (negative inside).
static func _sd(s: Dictionary, p: Vector2) -> float:
	match s.k:
		"circle":
			return p.distance_to(s.p) - s.r
		"ellipse":
			var q: Vector2 = (p - s.p) / Vector2(s.rx, s.ry)
			return (q.length() - 1.0) * minf(s.rx, s.ry)
		"box":
			var q: Vector2 = (p - s.p).abs() - s.h + Vector2.ONE * s.r
			return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - s.r
		"seg":
			var ab: Vector2 = s.b - s.a
			var t := clampf((p - s.a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			return p.distance_to(s.a + ab * t) - s.r
		"poly":
			var pts: Array = s.pts
			var d := INF
			var inside := false
			var j := pts.size() - 1
			for i in pts.size():
				var a: Vector2 = pts[i]
				var b: Vector2 = pts[j]
				var e := b - a
				var t := clampf((p - a).dot(e) / maxf(e.length_squared(), 0.0001), 0.0, 1.0)
				d = minf(d, p.distance_to(a + e * t))
				if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
					inside = not inside
				j = i
			return -d if inside else d
	return INF


## Paper isn't flat colour: a faint, fixed speckle (the same every time).
static func _grain(img: Image) -> void:
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var n := float(((x * 73856093) ^ (y * 19349663)) & 255) / 255.0
			var k := 1.0 + (n - 0.5) * 0.07
			img.set_pixel(x, y, Color(c.r * k, c.g * k, c.b * k, c.a))
