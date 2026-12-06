class_name Walker
extends CharacterBody3D
## A Quester in the world. The one you control moves by keys or click/tap;
## the others are companions (driven by World's companion AI, the way other
## players' consoles would drive them). The host decides what happens; this
## only performs it, through a Puppet: swings, flinches, blocking, lying down.

const HEIGHT := 1.25
## How each calling looks: model and the gear it carries.
const LOOKS := {
	"warden": {"model": "Knight", "gear": ["1H_Sword", "Round_Shield"], "attack": "1H_Melee_Attack_Chop"},
	"scout": {"model": "Rogue_Hooded", "gear": ["Knife", "Knife_Offhand"], "attack": "Dualwield_Melee_Attack_Stab"},
	"herbalist": {"model": "Mage", "gear": ["2H_Staff"], "attack": "1H_Melee_Attack_Chop"},
}
const DEFAULT_LOOK := {"model": "Barbarian", "gear": ["1H_Axe"], "attack": "1H_Melee_Attack_Chop"}

var quester_id: String
var speed := 6.0
var locked := false
var downed := false
## Where to walk (click/tap, follower trail, AI). Null = stand still.
var target: Variant = null
## Last direction faced, on the ground plane.
var facing := Vector3(0, 0, -1)
var puppet: Puppet
var look: Dictionary
var _label: Label3D
var _status: Label3D
var _ring: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _ring_tween: Tween


static func make(q: Dictionary) -> Walker:
	var w := Walker.new()
	w.quester_id = q.id
	w.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	w.collision_layer = 4
	w.collision_mask = 1
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.1
	shape.shape = cap
	shape.position.y = 0.55
	w.add_child(shape)

	w.look = LOOKS.get(q.get("calling", ""), DEFAULT_LOOK)
	w.puppet = Puppet.make("res://assets/kaykit/characters/%s.glb" % w.look.model, w.look.gear, HEIGHT)
	w.add_child(w.puppet)

	# The parry cue: a ring that closes in on you as a blow winds up.
	w._ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.7
	w._ring.mesh = torus
	w._ring.position.y = 0.06
	w._ring_mat = World.glow(Color("e8e8e8"), 1.5)
	w._ring.material_override = w._ring_mat
	w._ring.visible = false
	w.add_child(w._ring)

	w._label = w._make_label(q.name, HEIGHT + 0.35, 34)
	w._status = w._make_label("", HEIGHT + 0.62, 30)
	w._status.modulate = Color("f2c14e")
	return w


func _make_label(text: String, y: float, size: int) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = size
	l.pixel_size = 0.004
	l.outline_size = 10
	l.position.y = y
	l.no_depth_test = true
	add_child(l)
	return l


func set_controlled(on: bool) -> void:
	_label.modulate = Color("f2c14e") if on else Color(1, 1, 1, 0.85)


## Another player's Quester: their name in a different colour.
func set_guest(owner: String) -> void:
	_label.text = "%s (%s)" % [_label.text, owner]
	_label.modulate = Color("9fd3ff")


func set_status(text: String) -> void:
	_status.text = text


## Steady: hold a block until the next blow resolves.
func set_guard(on: bool) -> void:
	if downed:
		return
	if on:
		puppet.hold("Blocking", "Block")
	elif puppet.holding() == "Blocking":
		puppet.release()


func set_downed(value: bool) -> void:
	if value == downed:
		return
	downed = value
	hide_ring()
	if downed:
		puppet.hold("Lie_Idle", "Lie_Down")
	else:
		puppet.release("Lie_StandUp")


func face(dir: Vector3) -> void:
	dir.y = 0
	if dir.length() < 0.01 or downed:
		return
	facing = dir.normalized()
	puppet.rotation.y = atan2(facing.x, facing.z)


## The basic attack, timed so the blow lands on the host's hit frame.
func play_swing(contact_s: float) -> void:
	puppet.act(look.attack, contact_s)


func play(anim_name: String, contact_s := -1.0) -> void:
	puppet.act(anim_name, contact_s)


func play_flinch() -> void:
	puppet.flash(Color("ff4a3a"))
	if puppet.holding() == "":
		puppet.act("Hit_A")


func play_block_hit() -> void:
	puppet.flash(Color("9fd3ff"), 0.2)
	puppet.act("Block_Hit")


## Shows the closing ring: it reaches your feet on the hit frame and turns
## gold for the last `window_s` seconds, when a guard press parries.
func show_ring(total_s: float, window_s: float) -> void:
	if _ring_tween:
		_ring_tween.kill()
	_ring.visible = true
	_ring.scale = Vector3.ONE * 2.6
	_ring_mat.albedo_color = Color("e8e8e8")
	_ring_mat.emission = Color("e8e8e8")
	_ring_tween = create_tween()
	_ring_tween.tween_property(_ring, "scale", Vector3.ONE * 0.55, total_s)
	_ring_tween.parallel().tween_callback(func():
		_ring_mat.albedo_color = Color("f2c14e")
		_ring_mat.emission = Color("f2c14e")).set_delay(maxf(0.0, total_s - window_s))
	_ring_tween.tween_interval(0.12)
	_ring_tween.tween_callback(hide_ring)


func hide_ring() -> void:
	if _ring_tween:
		_ring_tween.kill()
	_ring.visible = false


## dir: steering this frame (zero for none). push: wind and the like.
func step(delta: float, dir := Vector3.ZERO, push := Vector3.ZERO) -> void:
	var move := Vector3.ZERO
	if not locked:
		if dir != Vector3.ZERO:
			move = dir
			target = null
		elif target != null:
			var to: Vector3 = target - global_position
			to.y = 0
			if to.length() > 0.2:
				move = to.normalized() * minf(1.0, to.length() * 1.5)
			else:
				target = null
		if move.length() > 0.05:
			face(move)
	else:
		push = Vector3.ZERO
	velocity = move * speed + push
	move_and_slide()
	global_position.y = 0
	puppet.locomote(Vector2(velocity.x, velocity.z).length() if not locked else 0.0)
