class_name Scenery
extends Node3D
## Builds and dresses whichever place of the Vale the party is in: lighting
## and atmosphere, ground, the edge of the map and its exits, the dressing
## that makes each place itself, and models for every person, foe and
## object in ValeDef. Presentation only.
##
## Lighting follows Homeland's cheap-but-lovely recipe: no skybox, a flat
## background colour that the depth fog fades into, a world light, and a
## separate key light that only touches characters (render layer 2) so they
## always read clearly. Each place has its own palette.

const W := "res://assets/kaykit/world/"
const S := 3.8  # scenery models are board-game sized; this brings them to character scale
## Background/fog colour, ambient colour and energy, moonlight energy, fog start.
const PALETTES := {
	"hollow": {"bg": Color("2b2643"), "amb": Color("7a7399"), "amb_e": 0.85, "moon": 0.55, "fog": 84.0},
	"road": {"bg": Color("161c33"), "amb": Color("4a5884"), "amb_e": 0.7, "moon": 0.4, "fog": 82.0},
	"storm": {"bg": Color("1c2331"), "amb": Color("55617a"), "amb_e": 0.6, "moon": 0.22, "fog": 76.0},
	"dark": {"bg": Color("0e1222"), "amb": Color("3d4870"), "amb_e": 0.65, "moon": 0.22, "fog": 78.0},
	"rise": {"bg": Color("1d2440"), "amb": Color("6a74a8"), "amb_e": 0.8, "moon": 0.5, "fog": 86.0},
	"mill": {"bg": Color("27384a"), "amb": Color("7d95ad"), "amb_e": 0.9, "moon": 0.6, "fog": 84.0},
	"barrows": {"bg": Color("1d2e2a"), "amb": Color("6a8a80"), "amb_e": 0.8, "moon": 0.42, "fog": 78.0},
	"mire": {"bg": Color("2a3a33"), "amb": Color("6f8a78"), "amb_e": 0.75, "moon": 0.3, "fog": 74.0},
}
const TREES := ["decoration/nature/tree_single_A.gltf", "decoration/nature/tree_single_B.gltf"]

var env: Environment
var moon: DirectionalLight3D
var key: DirectionalLight3D
var lanterns: Array = []
## Per-map nodes World animates: thing id -> node, plus "wall_<id>", "rain"...
var site: Dictionary = {}
var _root: Node3D
var _palette := ""
var _rng := RandomNumberGenerator.new()
var _def: Dictionary
var _avoid: Array = []  # [Vector2, radius] spots scatter must keep clear of


func build() -> void:
	_build_atmosphere()


# ---------------------------------------------------------------- atmosphere

func _build_atmosphere() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 1.0
	env.fog_depth_begin = 56.0
	env.fog_depth_end = 92.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	moon = DirectionalLight3D.new()
	moon.light_color = Color("b9c4ff")
	moon.rotation_degrees = Vector3(-55, 40, 0)
	moon.light_cull_mask = 1
	add_child(moon)
	# The character key light sits up and to the camera's right (Homeland
	# turns it with the camera at +17.5 degrees; ours doesn't rotate).
	key = DirectionalLight3D.new()
	key.light_color = Color("ffe2bd")
	key.light_energy = 0.9
	key.rotation_degrees = Vector3(-35, 17.5, 0)
	key.light_cull_mask = 2
	add_child(key)


func set_palette(name: String, instant := false) -> void:
	if name == _palette and not instant:
		return
	_palette = name
	var p: Dictionary = PALETTES[name]
	if instant:
		_apply(p.bg, p.amb, p.amb_e, p.moon, p.fog)
		return
	var from := {"bg": env.background_color, "amb": env.ambient_light_color, "amb_e": env.ambient_light_energy,
		"moon": moon.light_energy, "fog": env.fog_depth_begin}
	var t := create_tween()
	t.tween_method(func(k: float):
		_apply(from.bg.lerp(p.bg, k), from.amb.lerp(p.amb, k), lerpf(from.amb_e, p.amb_e, k), lerpf(from.moon, p.moon, k),
			lerpf(from.fog, p.fog, k)), 0.0, 1.0, 1.5)


func _apply(bg: Color, amb: Color, amb_e: float, moon_e: float, fog: float) -> void:
	env.background_color = bg
	env.fog_light_color = bg
	env.ambient_light_color = amb
	env.ambient_light_energy = amb_e
	env.fog_depth_begin = fog
	env.fog_depth_end = fog + 34.0
	moon.light_energy = moon_e


## Which palette belongs where the player is standing.
func palette_at(z: Dictionary, pos: Vector2) -> String:
	var def: Dictionary = z.def
	if Zone.in_storm(z, pos):
		return "storm"
	if def.has("dark_from") and pos.y < float(def.dark_from) and not Vale.flag(z.vale, def.lit_by):
		return "dark"
	return def.palette


# ---------------------------------------------------------------- helpers

func model(path: String, pos: Vector3, rot_y := 0.0, scale_ := S, parent: Node = null) -> Node3D:
	var n: Node3D = load(W + path).instantiate()
	n.position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * scale_
	(parent if parent else _root).add_child(n)
	return n


func wall(size: Vector3, pos: Vector3, rot_y := 0.0, parent: Node = null) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = pos
	body.rotation.y = rot_y
	(parent if parent else _root).add_child(body)
	return body


func label(text: String, pos: Vector3, size := 44, parent: Node = null) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.pixel_size = 0.005
	l.outline_size = 10
	l.position = pos
	(parent if parent else _root).add_child(l)
	return l


func mesh(m: Mesh, pos: Vector3, material: Material, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	mi.material_override = material
	(parent if parent else _root).add_child(mi)
	return mi


func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


func _clear_of(p: Vector2, margin := 0.0) -> bool:
	for a in _avoid:
		if p.distance_to(a[0]) < float(a[1]) + margin:
			return false
	for seg in _def.get("paths", []):
		if _seg_dist(p, Vector2(seg[0], seg[1]), Vector2(seg[2], seg[3])) < 3.2 + margin:
			return false
	if _def.has("brook") and absf(p.y - float(_def.brook)) < 2.4:
		return false
	return true


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## A lantern on a post. Lit lanterns cast warm pools of light.
func lantern(pos: Vector3, lit: bool, height := 2.3, big := false, parent: Node = null) -> Dictionary:
	var par: Node = parent if parent else _root
	var k := 2.0 if big else 1.0
	var pm := CylinderMesh.new()
	pm.top_radius = 0.06 * k
	pm.bottom_radius = 0.09 * k
	pm.height = height
	mesh(pm, pos + Vector3(0, height / 2, 0), World.mat(Color("3b2f28")), par)
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 0.24 * k
	cm.height = 0.18 * k
	mesh(cm, pos + Vector3(0, height + 0.38 * k, 0), World.mat(Color("2a2420")), par)
	var bulb := mesh(box(Vector3.ONE * 0.28 * k), pos + Vector3(0, height + 0.15 * k, 0), null, par)
	var light := OmniLight3D.new()
	light.position = bulb.position
	light.light_color = Color("ffb558")
	light.light_energy = 2.2 * k
	light.omni_range = 7.5 * k
	light.omni_attenuation = 1.4
	par.add_child(light)
	var l := {"light": light, "bulb": bulb, "z": pos.z}
	set_lantern(l, lit)
	return l


func set_lantern(l: Dictionary, lit: bool) -> void:
	l.light.visible = lit
	l.bulb.material_override = World.glow(Color("ffcf70"), 2.5) if lit else World.mat(Color("3a3a40"))


# ---------------------------------------------------------------- a whole map

## Tears down the last place and builds this one. Returns `site`.
func build_map(z: Dictionary) -> Dictionary:
	if _root:
		_root.queue_free()
	_root = Node3D.new()
	_root.name = "Map_" + z.map
	add_child(_root)
	site = {}
	lanterns = []
	_def = z.def
	_rng.seed = hash(z.map)
	_avoid = []
	for e in _def.exits:
		_avoid.append([Zone._v2(e.pos), 5.0])
	for t in _def.things:
		_avoid.append([Zone._v2(t.pos), 3.5])
	if _def.has("clearing"):
		_avoid.append([Vector2(_def.clearing[0], _def.clearing[1]), float(_def.clearing[2]) + 1.0])
	_build_ground(z)
	_build_edges(z)
	call("_dress_" + z.map, z)
	_build_things(z)
	_build_weather(z)
	set_palette(_def.palette, true)
	return site


func _build_ground(_z: Dictionary) -> void:
	var sh := Shader.new()
	sh.code = """
shader_type spatial;
render_mode diffuse_toon, specular_disabled;
uniform vec3 grass_a : source_color = vec3(0.33, 0.47, 0.24);
uniform vec3 grass_b : source_color = vec3(0.22, 0.35, 0.18);
uniform vec3 dirt : source_color = vec3(0.52, 0.41, 0.29);
uniform vec3 water : source_color = vec3(0.16, 0.31, 0.42);
uniform vec4 paths[8];
uniform int path_count = 0;
uniform vec3 clearing = vec3(0.0, 0.0, 0.0);
uniform float brook_z = 0.0;
uniform float has_brook = 0.0;
uniform float bog = 0.0;
varying vec3 wpos;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a; float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(p - (a + ab * t));
}
void fragment() {
	vec2 p = wpos.xz;
	float n = noise(p * 0.3) * 0.65 + noise(p * 1.9) * 0.35;
	vec3 g = mix(grass_b, grass_a, n);
	float wob = (noise(p * 1.1) - 0.5) * 0.9;
	float d = 0.0;
	for (int i = 0; i < path_count; i++) {
		d = max(d, 1.0 - smoothstep(1.9 + wob, 2.4 + wob, seg(p, paths[i].xy, paths[i].zw)));
	}
	if (clearing.z > 0.0) {
		d = max(d, 0.9 * (1.0 - smoothstep(clearing.z - 0.8 + wob * 2.0, clearing.z + 0.4 + wob * 2.0, length(p - clearing.xy))));
	}
	vec3 dcol = dirt * (0.82 + 0.32 * noise(p * 2.7));
	vec3 col = mix(g, dcol, d);
	if (bog > 0.0) {
		float pool = smoothstep(0.62, 0.68, noise(p * 0.17 + 3.0)) * (1.0 - d);
		col = mix(col, water * (0.85 + 0.3 * noise(p * 3.0 + TIME * 0.2)), pool);
	}
	if (has_brook > 0.0) {
		float w = 1.0 - smoothstep(1.4 + wob, 1.8 + wob, abs(p.y - brook_z));
		col = mix(col, water * (0.85 + 0.3 * noise(vec2(p.x * 0.8 - TIME * 1.5, p.y * 2.0))), w);
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
}
"""
	var m := ShaderMaterial.new()
	m.shader = sh
	var paths: Array = []
	for seg in _def.get("paths", []):
		paths.append(Vector4(seg[0], seg[1], seg[2], seg[3]))
	while paths.size() < 8:
		paths.append(Vector4.ZERO)
	m.set_shader_parameter("paths", paths)
	m.set_shader_parameter("path_count", _def.get("paths", []).size())
	if _def.has("clearing"):
		m.set_shader_parameter("clearing", Vector3(_def.clearing[0], _def.clearing[1], _def.clearing[2]))
	if _def.has("brook"):
		m.set_shader_parameter("has_brook", 1.0)
		m.set_shader_parameter("brook_z", float(_def.brook))
	if _def.palette == "mire":
		m.set_shader_parameter("bog", 1.0)
		m.set_shader_parameter("grass_a", Color("4a5a36"))
		m.set_shader_parameter("grass_b", Color("2e3d2a"))
	if _def.palette == "barrows":
		m.set_shader_parameter("grass_a", Color("4f6a44"))
		m.set_shader_parameter("grass_b", Color("33463a"))
	var b: Array = _def.bounds
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(b[2] + 80, b[3] + 80)
	pm.subdivide_width = 8
	pm.subdivide_depth = 8
	plane.mesh = pm
	plane.position = Vector3(b[0] + b[2] / 2.0, 0, b[1] + b[3] / 2.0)
	plane.material_override = m
	_root.add_child(plane)


## The edge of the map: a band of woods with gaps at the exits (and a
## signpost at each), held by invisible walls.
func _build_edges(_z: Dictionary) -> void:
	var b: Array = _def.bounds
	var x0: float = b[0]
	var z0: float = b[1]
	var x1: float = b[0] + b[2]
	var z1: float = b[1] + b[3]
	var edges := [
		[Vector2(x0, z0), Vector2(x1, z0), Vector2(0, -1)], [Vector2(x0, z1), Vector2(x1, z1), Vector2(0, 1)],
		[Vector2(x0, z0), Vector2(x0, z1), Vector2(-1, 0)], [Vector2(x1, z0), Vector2(x1, z1), Vector2(1, 0)],
	]
	var exits: Array = _def.exits.map(func(e): return Zone._v2(e.pos))
	for edge in edges:
		var a: Vector2 = edge[0]
		var c: Vector2 = edge[1]
		var out: Vector2 = edge[2]
		var length := a.distance_to(c)
		var dir := (c - a) / length
		# Walls, split around exit gaps.
		var gaps: Array = []
		for e in exits:
			if _seg_dist(e, a, c) < 3.0:
				gaps.append((e - a).dot(dir))
		gaps.sort()
		var cuts: Array = [-2.0]
		for g in gaps:
			cuts.append_array([g - 2.2, g + 2.2])
		cuts.append(length + 2.0)
		for i in range(0, cuts.size(), 2):
			var s0: float = cuts[i]
			var s1: float = cuts[i + 1]
			if s1 - s0 < 0.2:
				continue
			var mid := a + dir * (s0 + s1) / 2.0 + out * 0.6
			var size := Vector3(absf(dir.x) * (s1 - s0) + absf(out.x) * 1.0, 3, absf(dir.y) * (s1 - s0) + absf(out.y) * 1.0)
			wall(size, Vector3(mid.x, 1.5, mid.y))
		# Woods beyond the edge.
		var s := 0.0
		while s < length:
			var near_gap := false
			for g in gaps:
				if absf(s - g) < 3.4:
					near_gap = true
			if not near_gap:
				for row in 3:
					var p := a + dir * (s + _rng.randf_range(-0.6, 0.6)) + out * (1.0 + row * 2.4 + _rng.randf_range(0, 1.2))
					var kind: String = TREES[_rng.randi() % 2] if _def.palette != "barrows" or _rng.randf() < 0.5 else "decoration/nature/tree_single_A_cut.gltf"
					model(kind, Vector3(p.x, 0, p.y), _rng.randf() * TAU, _rng.randf_range(4.0, 5.6))
			s += _rng.randf_range(1.7, 2.5)
	# Hills and crags far out, fading into the fog.
	for i in 10:
		var a2 := TAU * i / 10.0 + _rng.randf() * 0.3
		var r := Vector2(b[2], b[3]) * 0.5 + Vector2(14, 14)
		var center := Vector2(x0 + b[2] / 2.0, z0 + b[3] / 2.0)
		var p := center + Vector2(cos(a2) * r.x, sin(a2) * r.y)
		var kind: String = ["decoration/nature/hills_A_trees.gltf", "decoration/nature/hills_B_trees.gltf",
			"decoration/nature/mountain_A_grass_trees.gltf", "decoration/nature/hills_C_trees.gltf"][_rng.randi() % 4]
		model(kind, Vector3(p.x, -0.2, p.y), _rng.randf() * TAU, _rng.randf_range(5.0, 7.0))
	for e in _def.exits:
		_signpost(e)


func _signpost(e: Dictionary) -> void:
	var p := Zone._v2(e.pos)
	var b: Array = _def.bounds
	var center := Vector2(b[0] + b[2] / 2.0, b[1] + b[3] / 2.0)
	var inward := (center - p).normalized()
	var side := Vector2(-inward.y, inward.x)
	var post_at := p + inward * 3.0 + side * 2.6
	var pm := CylinderMesh.new()
	pm.top_radius = 0.07
	pm.bottom_radius = 0.09
	pm.height = 1.9
	mesh(pm, Vector3(post_at.x, 0.95, post_at.y), World.mat(Color("5a4330")))
	var plank := mesh(box(Vector3(1.2, 0.3, 0.08)), Vector3(post_at.x, 1.65, post_at.y), World.mat(Color("8a6a48")))
	plank.rotation.y = atan2(inward.x, inward.y)
	label("%s" % e.label, Vector3(post_at.x, 2.35, post_at.y), 34)
	# A soft glow on the ground where the path leaves.
	var ring := TorusMesh.new()
	ring.inner_radius = 1.2
	ring.outer_radius = 1.32
	var r := mesh(ring, Vector3(p.x, 0.04, p.y) + Vector3(inward.x, 0, inward.y) * 1.0, World.glow(Color("ffe2a8"), 0.9))
	r.scale = Vector3(1, 0.2, 1)
	site["exit_" + e.id] = r


## Trees and rocks scattered through the open ground, kept off the paths.
func _scatter(count: int, kinds: Array, scale_range := Vector2(3.6, 5.4), solid := true) -> void:
	var b: Array = _def.bounds
	var placed := 0
	var tries := 0
	while placed < count and tries < count * 20:
		tries += 1
		var p := Vector2(_rng.randf_range(b[0] + 2, b[0] + b[2] - 2), _rng.randf_range(b[1] + 2, b[1] + b[3] - 2))
		if not _clear_of(p, 0.5):
			continue
		var kind: String = kinds[_rng.randi() % kinds.size()]
		model(kind, Vector3(p.x, 0, p.y), _rng.randf() * TAU, _rng.randf_range(scale_range.x, scale_range.y))
		if solid and kind.contains("tree"):
			wall(Vector3(0.8, 3, 0.8), Vector3(p.x, 1.5, p.y))
		_avoid.append([p, 1.6])
		placed += 1


# ---------------------------------------------------------------- dressing

func _dress_hollow(z: Dictionary) -> void:
	var homes := [
		["buildings/blue/building_home_A_blue.gltf", -8.0, 5.5], ["buildings/blue/building_tavern_blue.gltf", -10.0, -3.5],
		["buildings/blue/building_home_B_blue.gltf", 9.0, 4.5], ["buildings/blue/building_well_blue.gltf", 4.0, -2.0],
		["buildings/blue/building_blacksmith_blue.gltf", 9.5, -6.0], ["buildings/blue/building_home_A_blue.gltf", -6.5, 11.5],
		["buildings/blue/building_church_blue.gltf", 7.5, 12.0], ["buildings/blue/building_windmill_blue.gltf", -13.5, -12.0],
		["buildings/blue/building_market_blue.gltf", 12.5, -13.0],
	]
	for hm in homes:
		var p := Vector3(hm[1], 0, hm[2])
		var face := atan2(-p.x, -p.z)  # doors toward the green
		model(hm[0], p, face)
		if String(hm[0]).contains("well"):
			wall(Vector3(1.2, 2, 1.2), p + Vector3(0, 1, 0))
		else:
			wall(Vector3(2.6, 3, 2.6), p + Vector3(0, 1.5, 0), face)
		_avoid.append([Vector2(p.x, p.z), 3.0])
	label("The Lantern Inn", Vector3(-10.0, 4.2, -3.5), 38)
	# The great lantern tree on the green: lantern-light travel once the
	# Waystone burns again.
	var tp := Zone._v2(_thing("lamptree_pos", [-1.5, 0.5]))
	model("decoration/nature/tree_single_B.gltf", Vector3(tp.x, 0, tp.y), 0.4, 5.0)
	wall(Vector3(0.9, 3, 0.9), Vector3(tp.x, 1.5, tp.y))
	var lit := Vale.flag(z.vale, "waystoneLit")
	for o in [Vector3(0.8, 3.1, 0.2), Vector3(-0.7, 3.4, 0.6), Vector3(0.2, 3.8, -0.7), Vector3(-0.2, 2.7, 0.9)]:
		var sm := SphereMesh.new()
		sm.radius = 0.15
		sm.height = 0.3
		mesh(sm, Vector3(tp.x, 0, tp.y) + o, World.glow(Color("ffcf70"), 3.5 if lit else 1.2))
	var tl := OmniLight3D.new()
	tl.position = Vector3(tp.x, 3.2, tp.y)
	tl.light_color = Color("ffbe5c")
	tl.light_energy = 3.0 if lit else 1.2
	tl.omni_range = 14.0
	_root.add_child(tl)
	# The notice board by the well.
	var bp := Vector2(3.0, -6.0)
	for x in [-0.6, 0.6]:
		mesh(box(Vector3(0.1, 1.8, 0.1)), Vector3(bp.x + x, 0.9, bp.y), World.mat(Color("5a4330")))
	mesh(box(Vector3(1.5, 0.9, 0.08)), Vector3(bp.x, 1.35, bp.y), World.mat(Color("a8875e")))
	for i in 3:
		mesh(box(Vector3(0.32, 0.4, 0.02)), Vector3(bp.x - 0.45 + i * 0.45, 1.35, bp.y + 0.05), World.mat(Color("efe6cf")))
	wall(Vector3(1.6, 2, 0.4), Vector3(bp.x, 1, bp.y))
	for p in [Vector3(-2.4, 0, -11.0), Vector3(2.4, 0, -11.0), Vector3(11, 0, 2.4), Vector3(-11, 0, -2.4), Vector3(2.4, 0, 11)]:
		lanterns.append(lantern(p, true))
	_scatter(8, ["decoration/nature/rock_single_C.gltf", "decoration/props/barrel.gltf", "decoration/props/crate_A_small.gltf"], Vector2(2.5, 3.5), false)


func _dress_road(z: Dictionary) -> void:
	var d: Dictionary = _def
	var lit := Vale.flag(z.vale, d.lit_by)
	var spec: Array = d.lanterns
	var i := 0
	var lz: float = spec[0]
	while lz > float(spec[1]):
		var side := -1.0 if i % 2 == 0 else 1.0
		lanterns.append(lantern(Vector3(side * 3.0, 0, lz), lit or lz > float(d.dark_from)))
		lz -= float(spec[2])
		i += 1
	for p in d.weather.shelters:
		var face := PI / 2 if float(p[0]) < 0 else -PI / 2
		model("decoration/props/tent.gltf", Vector3(p[0], 0, p[1]), face, 5.2)
	# Gravel's bridge over the brook.
	var gz := -65.0
	mesh(_plane(Vector2(80, 3.0)), Vector3(0, 0.03, gz), _water_mat())
	model("buildings/neutral/building_bridge_A.gltf", Vector3(0, -0.3, gz), 0.0, 3.0)
	var half: float = float(_def.bounds[2]) / 2.0
	for x in [-1.0, 1.0]:
		wall(Vector3(half - 2.2, 3, 2.6), Vector3(x * (2.2 + (half - 2.2) / 2.0), 1.5, gz))
	_avoid.append([Vector2(0, gz), 4.0])
	_scatter(46, TREES + ["decoration/nature/rock_single_C.gltf", "decoration/nature/trees_A_small.gltf"])


func _dress_rise(z: Dictionary) -> void:
	var lit := Vale.flag(z.vale, "waystoneLit")
	model("decoration/nature/rock_single_B.gltf", Vector3(0, 0, -4), 0.6, 9.0)
	var stone := lantern(Vector3(0, 0, -4), lit, 4.2, true)
	site.waystone_lamp = stone
	label("The Waystone", Vector3(0, 6.4, -4), 46)
	wall(Vector3(2.2, 3, 2.2), Vector3(0, 1.5, -4))
	var camp := Node3D.new()
	camp.position = Vector3(0, 0, 1.5)
	_root.add_child(camp)
	model("decoration/props/tent.gltf", Vector3(-2.6, 0, 0.2), 0.5, 4.5, camp)
	model("decoration/props/resource_lumber.gltf", Vector3(0, 0, 0), 0.0, 1.6, camp)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.3
	cone.height = 0.7
	mesh(cone, Vector3(0, 0.55, 0), World.glow(Color("ff8a3d"), 4.0), camp)
	var fire := OmniLight3D.new()
	fire.position = Vector3(0, 1, 0)
	fire.light_color = Color("ff9a4d")
	fire.light_energy = 3.0
	fire.omni_range = 9
	camp.add_child(fire)
	camp.visible = lit
	site.camp_fire = camp
	_scatter(14, ["decoration/nature/rock_single_A.gltf", "decoration/nature/rock_single_D.gltf"] + TREES, Vector2(4.0, 6.0))


func _dress_mill(z: Dictionary) -> void:
	var bz: float = _def.brook
	var turning := Vale.flag(z.vale, "jamCleared")
	model("buildings/blue/building_watermill_blue.gltf", Vector3(9, 0, bz - 2.6), PI, S)
	wall(Vector3(3, 3, 3), Vector3(9, 1.5, bz - 2.6))
	label("Brookmill", Vector3(9, 4.4, bz - 2.6), 38)
	# The wheel itself, turning once the brook runs free.
	var wheel := Node3D.new()
	wheel.position = Vector3(11.4, 1.1, bz - 1.2)
	_root.add_child(wheel)
	var wm := CylinderMesh.new()
	wm.top_radius = 1.25
	wm.bottom_radius = 1.25
	wm.height = 0.35
	var w := mesh(wm, Vector3.ZERO, World.mat(Color("6b4a2e")), wheel)
	w.rotation.z = PI / 2
	for k in 6:
		var spoke := mesh(box(Vector3(0.4, 2.7, 0.12)), Vector3.ZERO, World.mat(Color("8a6a48")), wheel)
		spoke.rotation.x = k * PI / 6
	site.wheel = wheel
	site.wheel_turning = turning
	# A footbridge over the brook, and fences, sacks, a wheelbarrow.
	model("buildings/neutral/building_bridge_A.gltf", Vector3(-4, -0.3, bz), PI / 2, 2.6)
	var x := -22.0
	while x < 22.0:
		if absf(x + 4) > 2.0:
			wall(Vector3(2.0, 3, 1.6), Vector3(x, 1.5, bz))
		x += 2.0
	for p in [Vector3(5.5, 0, 3.5), Vector3(6.2, 0, 4.4)]:
		model("decoration/props/sack.gltf", p, _rng.randf() * TAU, 3.0)
	model("decoration/props/wheelbarrow.gltf", Vector3(2.5, 0, 4.5), 0.8, 3.0)
	for i in 6:
		model("buildings/neutral/fence_wood_straight.gltf", Vector3(-1.5 + i * 2.0, 0, 1.8), 0.0, S * 0.8)
	_scatter(30, TREES + ["decoration/nature/trees_A_small.gltf", "decoration/nature/rock_single_C.gltf"])


func _dress_barrows(z: Dictionary) -> void:
	var quiet := Vale.flag(z.vale, "bonesDone")
	# The great barrow, and the smaller mounds of lesser dead.
	model("decoration/nature/hill_single_A.gltf", Vector3(-18, -0.3, -9), 0.3, 8.0)
	wall(Vector3(9, 3, 7), Vector3(-18, 1.5, -9))
	for p in [Vector3(-22, -0.3, 8), Vector3(-2, -0.3, 11), Vector3(6, -0.3, -12)]:
		model("decoration/nature/hill_single_B.gltf", p, _rng.randf() * TAU, 5.0)
		wall(Vector3(4.5, 3, 4.5), p + Vector3(0, 1.5, 0))
	# The door in the barrow's flank, with its iron hook.
	var door := Vector3(-14.6, 0, -5.4)
	for x in [-1.0, 1.0]:
		mesh(box(Vector3(0.45, 2.2, 0.45)), door + Vector3(x, 1.1, 0), World.mat(Color("6a6e72")))
	mesh(box(Vector3(2.6, 0.45, 0.6)), door + Vector3(0, 2.3, 0), World.mat(Color("6a6e72")))
	mesh(box(Vector3(1.6, 2.0, 0.1)), door + Vector3(0, 1.0, -0.15), World.mat(Color("0b0c0f")))
	var hook_at := door + Vector3(1.7, 1.8, 0.2)
	mesh(box(Vector3(0.05, 0.4, 0.05)), hook_at, World.mat(Color("2a2a2e")))
	var glass := mesh(box(Vector3(0.28, 0.36, 0.28)), hook_at + Vector3(0, -0.35, 0), World.glow(Color("8fd8ff"), 3.0))
	glass.visible = quiet
	var cold := OmniLight3D.new()
	cold.position = hook_at
	cold.light_color = Color("8fd8ff")
	cold.light_energy = 2.0
	cold.omni_range = 7.0
	cold.visible = quiet
	_root.add_child(cold)
	site.grave_lantern = [glass, cold]
	# Gravestones, leaning every which way.
	var stone_mat := World.mat(Color("7d8288"))
	for i in 22:
		var p := Vector2(_rng.randf_range(-24, 6), _rng.randf_range(-14, 14))
		if not _clear_of(p, -1.0):
			continue
		var g := mesh(box(Vector3(0.6, 0.9, 0.18)), Vector3(p.x, 0.4, p.y), stone_mat)
		g.rotation = Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf() * TAU, _rng.randf_range(-0.2, 0.2))
	var sp: Vector2 = Vector2(-4, -8)
	mesh(box(Vector3(0.9, 1.5, 0.25)), Vector3(sp.x, 0.7, sp.y - 0.6), stone_mat).rotation.z = 0.15
	wall(Vector3(1, 2, 0.5), Vector3(sp.x, 1, sp.y - 0.6))
	_scatter(18, ["decoration/nature/tree_single_A_cut.gltf", "decoration/nature/tree_single_B_cut.gltf", "decoration/nature/rock_single_E.gltf"] + TREES)


func _dress_mire(_z: Dictionary) -> void:
	# Nettle's hut, Rook's camp, and the lanterns that keep the mist off.
	model("buildings/blue/building_home_B_blue.gltf", Vector3(-9.5, 0, 11.5), PI * 0.9)
	wall(Vector3(2.6, 3, 2.6), Vector3(-9.5, 1.5, 11.5))
	label("Nettle's", Vector3(-9.5, 4.0, 11.5), 36)
	model("decoration/props/tent.gltf", Vector3(12.5, 0, -10), -0.6, 4.5)
	model("decoration/props/crate_A_small.gltf", Vector3(8.8, 0, -9.6), 0.3, 3.0)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.25
	cone.height = 0.55
	mesh(cone, Vector3(9.5, 0.4, -5.5), World.glow(Color("ff8a3d"), 4.0))
	var fire := OmniLight3D.new()
	fire.position = Vector3(9.5, 1, -5.5)
	fire.light_color = Color("ff9a4d")
	fire.light_energy = 2.5
	fire.omni_range = 7
	_root.add_child(fire)
	for p in _def.weather.shelters:
		if Vector2(p[0], p[1]).distance_to(Vector2(9, -5)) > 1.0:
			lanterns.append(lantern(Vector3(p[0], 0, p[1]), true))
	for i in 30:
		var p := Vector2(_rng.randf_range(-22, 22), _rng.randf_range(-18, 18))
		if _clear_of(p, -1.5):
			var kind: String = ["decoration/nature/waterlily_A.gltf", "decoration/nature/waterlily_B.gltf",
				"decoration/nature/waterplant_A.gltf", "decoration/nature/waterplant_B.gltf", "decoration/nature/waterplant_C.gltf"][_rng.randi() % 5]
			model(kind, Vector3(p.x, 0.02, p.y), _rng.randf() * TAU, 3.2)
	_scatter(34, ["decoration/nature/tree_single_B.gltf", "decoration/nature/trees_B_small.gltf", "decoration/nature/trees_B_medium.gltf"], Vector2(3.8, 5.6))


func _thing(_key: String, fallback: Array) -> Array:
	for t in _def.things:
		if t.id == "lamptree":
			return t.pos
	return fallback


func _plane(size: Vector2) -> PlaneMesh:
	var pm := PlaneMesh.new()
	pm.size = size
	return pm


func _water_mat() -> StandardMaterial3D:
	var m := World.glow(Color("2f5f86"), 0.25)
	m.roughness = 0.2
	return m


# ---------------------------------------------------------------- things

## Models for every person, foe and obstacle the zone has right now.
func _build_things(z: Dictionary) -> void:
	for c in z.creatures.values():
		if not c.has("thing") or c.state == "gone":
			continue
		var t: Dictionary = c.thing
		var at := Vector3(c.pos.x, 0, c.pos.y)
		match t.kind:
			"npc":
				var p := Puppet.make("res://assets/kaykit/characters/%s.glb" % t.look, t.gear, 1.3)
				p.position = at
				p.rotation.y = _face_toward_center(c.pos)
				_root.add_child(p)
				site[c.id] = p
				if t.has("block") and c.state != "aside":
					site["wall_" + c.id] = wall(Vector3(float(t.block), 3, 0.8), at + Vector3(0, 1.5, -0.9))
			"monster":
				site[c.id] = make_monster(c)
				site[c.id].position = at
			"obstacle":
				var n := Node3D.new()
				n.position = at
				_root.add_child(n)
				var width: float = t.width
				var count := int(width)
				for i in count:
					var p := Vector3(-width / 2.0 + 0.5 + i + _rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.6, 0.4))
					if t.id == "logjam":
						model("decoration/props/resource_lumber.gltf", p, _rng.randf() * TAU, 1.6, n)
					else:
						model("decoration/nature/trees_B_small.gltf", p, _rng.randf() * TAU, _rng.randf_range(2.0, 2.6), n)
				site[c.id] = n
				if t.get("block", false):
					site["wall_" + c.id] = wall(Vector3(width, 3, 1.2), at + Vector3(0, 1.5, -0.2))


func make_monster(c: Dictionary) -> Puppet:
	var st: Dictionary = ValeDef.MONSTERS[c.type]
	var folder := "monsters" if String(st.look).begins_with("Skeleton") else "characters"
	var p := Puppet.make("res://assets/kaykit/%s/%s.glb" % [folder, st.look], st.get("gear", []), float(st.height))
	if c.type == "bones":
		_attach(p, "handslot.r", "res://assets/kaykit/gear/sword_1handed.gltf")
	if folder == "monsters":
		p.idle_anim = "Idle_Combat" if p.anim.has_animation("Idle_Combat") else "Idle"
		if c.mode == "lurk" and p.anim.has_animation("Skeletons_Inactive_Floor_Pose"):
			p.hold("Skeletons_Inactive_Floor_Pose")
		var eye := OmniLight3D.new()
		eye.position = Vector3(0, 1.3, 0.3)
		eye.light_color = Color("7dffb0")
		eye.light_energy = 0.0 if c.mode == "lurk" else 0.7
		eye.omni_range = 1.6
		eye.name = "Eyes"
		p.add_child(eye)
	_root.add_child(p)
	return p


func _face_toward_center(pos: Vector2) -> float:
	var b: Array = _def.bounds
	var center := Vector2(b[0] + b[2] / 2.0, b[1] + b[3] / 2.0)
	var to := center - pos
	if _def.palette == "road" or _def.palette == "storm":
		to = Vector2(0, 1)
	return atan2(to.x, to.y)


## Puts a gear model (sword, shield...) in a character's hand.
func _attach(p: Puppet, bone: String, gltf: String) -> void:
	var sk: Skeleton3D = p.model.find_children("*", "Skeleton3D", true, false)[0]
	var att := BoneAttachment3D.new()
	att.bone_name = bone
	sk.add_child(att)
	var g: Node3D = load(gltf).instantiate()
	att.add_child(g)
	for m: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
		m.layers = 2


# ---------------------------------------------------------------- weather

func _build_weather(_z: Dictionary) -> void:
	var w: Dictionary = _def.get("weather", {})
	if w.is_empty():
		return
	var a: Array = w.area
	var center := Vector3(a[0] + a[2] / 2.0, 0, a[1] + a[3] / 2.0)
	if w.kind == "storm":
		var rain := CPUParticles3D.new()
		rain.amount = 700
		rain.lifetime = 0.9
		rain.position = center + Vector3(0, 10, 0)
		rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		rain.emission_box_extents = Vector3(a[2] / 2.0, 0.5, a[3] / 2.0 + 3)
		rain.direction = Vector3(0.1, -1, 0)
		rain.spread = 3
		rain.gravity = Vector3(0, -22, 0)
		rain.initial_velocity_min = 10
		rain.initial_velocity_max = 12
		rain.mesh = box(Vector3(0.025, 0.45, 0.025))
		var rmat := World.mat(Color("a9bde0"))
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rain.material_override = rmat
		_root.add_child(rain)
		var streaks := CPUParticles3D.new()
		streaks.amount = 120
		streaks.lifetime = 0.7
		streaks.position = Vector3(2, 1.2, a[1])
		streaks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		streaks.emission_box_extents = Vector3(8, 1, 2)
		streaks.direction = Vector3(-0.2, 0, 1)
		streaks.spread = 5
		streaks.gravity = Vector3.ZERO
		streaks.initial_velocity_min = 22
		streaks.initial_velocity_max = 28
		streaks.mesh = box(Vector3(0.03, 0.03, 1.4))
		var smat := World.mat(Color("dfe8f5"))
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		streaks.material_override = smat
		streaks.emitting = false
		_root.add_child(streaks)
		site.rain = rain
		site.streaks = streaks
	else:
		# Mist: slow, soft puffs drifting low over the bog.
		var mist := CPUParticles3D.new()
		mist.amount = 90
		mist.lifetime = 9.0
		mist.preprocess = 9.0
		mist.position = center + Vector3(0, 0.6, 0)
		mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		mist.emission_box_extents = Vector3(a[2] / 2.0, 0.3, a[3] / 2.0)
		mist.direction = Vector3(1, 0, 0.3)
		mist.spread = 30
		mist.gravity = Vector3.ZERO
		mist.initial_velocity_min = 0.3
		mist.initial_velocity_max = 0.8
		mist.scale_amount_min = 2.5
		mist.scale_amount_max = 4.5
		var q := QuadMesh.new()
		q.size = Vector2(1, 1)
		mist.mesh = q
		var mm := StandardMaterial3D.new()
		mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mm.albedo_color = Color(0.8, 0.88, 0.82, 0.13)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		mm.albedo_texture = gt
		mist.material_override = mm
		_root.add_child(mist)
