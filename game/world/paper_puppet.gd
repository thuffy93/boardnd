class_name PaperPuppet
extends Puppet
## A pop-up-book cutout standing in the 3D world (docs/PIT.md, route A):
## a flat card that always faces the camera, with wearables as more cards
## layered on it. It plays the same parts as the 3D Puppet, as paper would:
## turning flips the card over, walking wobbles it side to side, acting is
## a hop, getting bonked tips it flat on its back.

const FLIP_SPEED := 9.0  # card widths a second, through edge-on
const WOBBLE := 0.16  # radians either way at a full stride
const LIE_SPEED := 5.0
const TURN_HOLD := 0.12  # seconds a new heading must hold to flip

var _pivot: Node3D
var _cards: Array[Sprite3D] = []
var _px := 0.0  # world units per canvas pixel
var _side := 1.0  # +1 faces screen-right, -1 screen-left
var _turning := 0.0  # how long a new heading has held
var _flip := 1.0
var _stride := 0.0
var _moving := 0.0
var _lie := 0.0
var _hop := 0.0
var _breath := randf() * TAU


## Cutouts unless the game was started with --kaykit (the old 3D models).
static func enabled() -> bool:
	return not "--kaykit" in OS.get_cmdline_user_args()


## critter: a PaperArt.CRITTERS id; wear: PaperArt.WEARABLES ids.
static func paper(critter: String, wear: Array, height := 1.25) -> PaperPuppet:
	return picture(PaperArt.critter(critter), wear, height)


## Any painted card (PaperArt.beast, PaperArt.folk...) as a puppet.
static func picture(tex: Texture2D, wear: Array = [], height := 1.25) -> PaperPuppet:
	var p := PaperPuppet.new()
	var size := PaperArt.CRITTER_SIZE
	p._px = height * 1.22 / float(size.y)
	p.walk_speed = 2.2 * height / 1.25
	p._pivot = Node3D.new()
	p.add_child(p._pivot)
	var body := p._card(tex, Vector2(size) / 2.0, Vector2(size) / 2.0, 0.0)
	body.position.y = float(size.y) * p._px / 2.0
	for id in wear:
		if not PaperArt.WEARABLES.has(id):
			continue
		var w: Dictionary = PaperArt.WEARABLES[id]
		var card := p._card(PaperArt.wearable(id), PaperArt.ANCHORS[w.slot], w.pivot, float(w.z), Vector2(w.size))
		card.position.y += float(size.y) * p._px / 2.0
	p._add_blob_shadow(height)
	return p


## A card whose pixel `pivot` sits on the body's pixel `at`.
func _card(tex: Texture2D, at: Vector2, pivot: Vector2, z: float, own := Vector2.ZERO) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = _px
	s.double_sided = true
	s.shaded = false
	s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.layers = 2
	s.modulate = Color(0.93, 0.93, 0.93)
	var body := Vector2(PaperArt.CRITTER_SIZE)
	if own == Vector2.ZERO:
		s.position = Vector3.ZERO
	else:
		# body pixel -> card space (y up, centred), minus the wearable's own offset
		var a := Vector2(at.x - body.x / 2.0, body.y / 2.0 - at.y)
		var o := Vector2(pivot.x - own.x / 2.0, own.y / 2.0 - pivot.y)
		s.position = Vector3((a.x - o.x) * _px, (a.y - o.y) * _px, z)
	_pivot.add_child(s)
	_cards.append(s)
	return s


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var yaw := cam.global_rotation.y
	# Which way we face on screen: the walker turns us; we flip to match.
	var facing := global_basis.z
	# A turn must hold a moment before the card flips, and a flip always
	# finishes: a heading that jitters can't leave the card edge-on.
	var side := facing.dot(cam.global_basis.x)
	if absf(side) > 0.25 and signf(side) != _side and absf(_flip) >= 1.0:
		_turning += delta
		if _turning >= TURN_HOLD:
			_side = signf(side)
	else:
		_turning = 0.0
	_flip = move_toward(_flip, _side, FLIP_SPEED * delta)
	_lie = move_toward(_lie, 1.0 if _flat() else 0.0, LIE_SPEED * delta)
	_hop = maxf(0.0, _hop - delta * 4.0)
	_breath += delta * 2.2
	var wobble := sin(_stride) * WOBBLE * _moving
	var bob := absf(sin(_stride)) * 0.07 * _moving + sin(_hop * PI) * 0.35
	var squash := 1.0 + sin(_breath) * 0.015 * (1.0 - _moving) - sin(_hop * PI) * 0.08
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -_lie * PI * 0.5) * Basis(Vector3.BACK, wobble)
	# Edge-on at the middle of a flip: never quite zero, or the basis breaks.
	var fx := _flip if absf(_flip) > 0.04 else 0.04 * signf(_side)
	_pivot.global_basis = b.scaled_local(Vector3(fx, squash, 1.0))
	_pivot.global_position = global_position + Vector3.UP * bob


# ---------------------------------------------------------------- the parts

func locomote(speed: float) -> void:
	var on := speed > 0.15 and not _flat()
	_moving = move_toward(_moving, 1.0 if on else 0.0, 0.2)
	if on:
		_stride += get_process_delta_time() * clampf(speed, 2.0, 9.0) * 2.0


func act(anim_name: String, _contact_s := -1.0) -> void:
	if anim_name.begins_with("Hit"):
		_hop = 0.35  # a small jolt
	else:
		_hop = 1.0


func can(_anim_name: String) -> bool:
	return true  # every move is played as paper would


## Lying down, knocked out, or a lurker asleep on the floor: tipped flat.
func _flat() -> bool:
	return _held.begins_with("Lie") or _held.begins_with("Death") or _held.contains("Inactive")


func hold(anim_name: String, _intro := "") -> void:
	_held = anim_name


func release(_outro := "") -> void:
	if _held != "":
		_held = ""
		_hop = 0.6  # pop back up


func flash(color: Color, seconds := 0.25) -> void:
	if _flash_tween:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(t: float):
		for c in _cards:
			c.modulate = Color(0.93, 0.93, 0.93).lerp(color, t), 1.0, 0.0, seconds)
