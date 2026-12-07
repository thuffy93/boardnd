class_name Puppet
extends Node3D
## A posable character model: wraps one of the animated character models,
## restyles it (toon shading, outline, blob shadow), and plays animations.
##
## Presentation only. Walker and World tell it what is happening; it decides
## nothing. Timed actions are stretched so their contact frame lands exactly
## on the host's hit frame (Homeland schedules animation beats the same way).

const OUTLINE_COLOR := Color(0.07, 0.05, 0.06)
const LOOPING := ["Idle", "Idle_B", "Idle_Combat", "2H_Melee_Idle", "Unarmed_Idle", "Walking_A", "Walking_B",
	"Running_A", "Running_B", "Lie_Idle", "Blocking", "Spellcasting", "Sit_Floor_Idle", "Skeletons_Inactive_Floor_Pose"]
## Where in each attack animation the blow connects (fraction of its length).
const CONTACT := {
	"1H_Melee_Attack_Chop": 0.42, "1H_Melee_Attack_Slice_Diagonal": 0.38, "1H_Melee_Attack_Slice_Horizontal": 0.38,
	"1H_Melee_Attack_Stab": 0.4, "1H_Melee_Attack_Jump_Chop": 0.55, "2H_Melee_Attack_Chop": 0.45,
	"Dualwield_Melee_Attack_Stab": 0.35, "Spellcast_Shoot": 0.45, "Unarmed_Melee_Attack_Punch_A": 0.4,
	"Block_Attack": 0.35,
}

var anim: AnimationPlayer
var model: Node3D
var walk_speed := 2.2
var idle_anim := "Idle"
var _held := ""  # a looping pose that overrides locomotion (lying down, blocking)
var _oneshot := false
var _mats: Array[StandardMaterial3D] = []
var _base_colors: Array[Color] = []
var _flash_tween: Tween
static var _outline: StandardMaterial3D
static var _blob_tex: Texture2D
static var _blob_mat: StandardMaterial3D


## path: a .glb under assets/. gear: names of the hand/head/chest meshes to
## keep (the rest of the model's built-in gear is hidden). height: world units.
static func make(path: String, gear: Array, height := 1.25, outline := true) -> Puppet:
	var p := Puppet.new()
	p.model = load(path).instantiate()
	p.add_child(p.model)
	var raw_height := 2.2
	p.model.scale = Vector3.ONE * (height / raw_height)
	p.walk_speed = 2.2 * height / 1.25
	for att in p.model.find_children("*", "BoneAttachment3D", true, false):
		for m in att.get_children():
			if m is MeshInstance3D and m.get_parent().name in ["handslot_l", "handslot_r"]:
				m.visible = m.name in gear
	for m: MeshInstance3D in p.model.find_children("*", "MeshInstance3D", true, false):
		m.layers = 2  # characters get their own key light (see World lighting)
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i)
			if src is StandardMaterial3D:
				var mat: StandardMaterial3D = src.duplicate()
				mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
				mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
				mat.rim_enabled = true
				mat.rim = 0.25
				mat.rim_tint = 0.6
				if outline:
					mat.next_pass = _outline_mat()
				m.set_surface_override_material(i, mat)
				p._mats.append(mat)
				p._base_colors.append(mat.albedo_color)
	p.anim = p.model.find_children("*", "AnimationPlayer", true, false)[0]
	for a in LOOPING:
		if p.anim.has_animation(a):
			p.anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	p.anim.animation_finished.connect(p._on_finished)
	p.anim.play(p.idle_anim)
	p.anim.seek(randf() * 1.0, true)  # props and people don't move in lockstep
	p._add_blob_shadow(height)
	return p


static func _outline_mat() -> StandardMaterial3D:
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = 0.035
		_outline.albedo_color = OUTLINE_COLOR
	return _outline


## A soft dark disc projected onto the ground under the character, as Homeland
## does instead of real shadows. It wraps over uneven ground for free.
func _add_blob_shadow(height: float) -> void:
	if _blob_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(0, 0, 0, 0.62))
		g.set_color(1, Color(0, 0, 0, 0))
		var gt := GradientTexture2D.new()
		gt.gradient = g
		gt.fill = GradientTexture2D.FILL_RADIAL
		gt.fill_from = Vector2(0.5, 0.5)
		gt.fill_to = Vector2(0.5, 0.0)
		gt.width = 64
		gt.height = 64
		_blob_tex = gt
	# A flat disc just above the ground (every place is flat): works on every
	# renderer, where a Decal needs Forward+/Mobile and costs more.
	if _blob_mat == null:
		_blob_mat = StandardMaterial3D.new()
		_blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_blob_mat.albedo_texture = _blob_tex
		_blob_mat.disable_receive_shadows = true
		_blob_mat.render_priority = -1
	var q := QuadMesh.new()
	q.size = Vector2.ONE * height * 0.8
	q.orientation = PlaneMesh.FACE_Y
	var d := MeshInstance3D.new()
	d.mesh = q
	d.material_override = _blob_mat
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	d.position.y = 0.03
	d.layers = 1
	add_child(d)


# ---------------------------------------------------------------- animation

## Called every frame with the character's ground speed.
func locomote(speed: float) -> void:
	if _oneshot or _held != "":
		return
	var want := idle_anim
	var rate := 1.0
	if speed > 0.15:
		want = "Running_A" if speed > walk_speed * 1.6 else "Walking_A"
		# Match the stride to the speed (Homeland rounds to half steps).
		var base := walk_speed * (2.2 if want == "Running_A" else 1.0)
		rate = clampf(round(speed / base * 2.0) / 2.0, 0.5, 3.0)
	if anim.current_animation != want:
		anim.play(want, 0.15)
	anim.speed_scale = rate


## Plays an animation once, then returns to locomotion. If `contact_s` is
## given, the animation is retimed so its contact frame lands then.
func act(anim_name: String, contact_s := -1.0) -> void:
	if not anim.has_animation(anim_name):
		return
	var rate := 1.0
	if contact_s > 0.0 and CONTACT.has(anim_name):
		var contact_at: float = anim.get_animation(anim_name).length * CONTACT[anim_name]
		rate = clampf(contact_at / contact_s, 0.6, 3.0)
	_oneshot = true
	anim.play(anim_name, 0.08)
	anim.seek(0.0, true)
	anim.speed_scale = rate


## Holds a looping pose (or the last frame of a one-shot) until released.
func hold(anim_name: String, intro := "") -> void:
	if _held == anim_name:
		return
	_held = anim_name
	_oneshot = false
	anim.speed_scale = 1.0
	if intro != "" and anim.has_animation(intro):
		anim.play(intro, 0.1)
		anim.queue(anim_name)
	else:
		anim.play(anim_name, 0.15)


func release(outro := "") -> void:
	if _held == "":
		return
	_held = ""
	anim.speed_scale = 1.0
	if outro != "" and anim.has_animation(outro):
		_oneshot = true
		anim.play(outro, 0.1)
	else:
		anim.play(idle_anim, 0.2)


func holding() -> String:
	return _held


## Whether this puppet has a move by that name (the paper ones fake them all).
func can(anim_name: String) -> bool:
	return anim != null and anim.has_animation(anim_name)


func _on_finished(_name: StringName) -> void:
	if _oneshot:
		_oneshot = false
		anim.speed_scale = 1.0
		anim.play(_held if _held != "" else idle_anim, 0.15)


# ---------------------------------------------------------------- tints

## A quick colour flash (hurt: red, healed: green, parry: gold).
func flash(color: Color, seconds := 0.25) -> void:
	if _flash_tween:
		_flash_tween.kill()
	for m in _mats:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 1.6
	_flash_tween = create_tween()
	_flash_tween.tween_method(func(e: float):
		for m in _mats:
			m.emission_energy_multiplier = e, 1.6, 0.0, seconds)
	_flash_tween.tween_callback(func():
		for m in _mats:
			m.emission_enabled = false)
