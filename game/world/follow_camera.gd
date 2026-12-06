class_name FollowCamera
extends Camera3D
## Homeland's camera: a telephoto lens (10 degree field of view) far back,
## pitched down 40 degrees, hard-locked to the leader with no lag. Every
## change (combat zoom, cut-ins) is an eased tween over a few frames, and
## shake is a small random offset of the look-at point.

const FOV := 10.0
const DISTANCE := 82.0
const PITCH := -40.0
const HEIGHT := 0.8  # look a little above the feet
const FIGHT_DISTANCE := 62.0

var target: Node3D
var distance := DISTANCE
var pitch := PITCH
var yaw := 0.0
var _shake := 0.0
var _tween: Tween
var _shake_tween: Tween
## Scene focus: 0 = follow the leader, 1 = look at `focus_point`.
var focus_weight := 0.0
var focus_point := Vector3.ZERO
var _focus_tween: Tween


func _ready() -> void:
	fov = FOV
	near = 4.0
	far = 260.0


func _process(_delta: float) -> void:
	if target == null:
		return
	var look := target.global_position + Vector3(0, HEIGHT, 0)
	if focus_weight > 0.0:
		look = look.lerp(focus_point + Vector3(0, HEIGHT, 0), focus_weight)
	if _shake > 0.0:
		look += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * _shake
	var p := deg_to_rad(pitch)
	var back := Vector3(0, -sin(p), cos(p)).rotated(Vector3.UP, deg_to_rad(yaw))
	global_position = look + back * distance
	look_at(look, Vector3.UP)


## Eases distance/pitch to new values over `frames` (at 30 fps).
func ease_to(dist: float, pit: float, frames: int) -> Tween:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "distance", dist, frames / 30.0)
	_tween.parallel().tween_property(self, "pitch", pit, frames / 30.0)
	return _tween


## A scene points the camera somewhere, easing over `frames` (30 fps).
func focus(at: Vector3, frames: int) -> void:
	if _focus_tween:
		_focus_tween.kill()
	if focus_weight > 0.0:
		# Already looking elsewhere: slide the point itself.
		_focus_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_focus_tween.tween_property(self, "focus_point", at, frames / 30.0)
		return
	focus_point = at
	_focus_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "focus_weight", 1.0, frames / 30.0)


func unfocus(frames: int) -> void:
	if _focus_tween:
		_focus_tween.kill()
	_focus_tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_focus_tween.tween_property(self, "focus_weight", 0.0, frames / 30.0)


func fight_zoom(on: bool) -> void:
	if on and not Settings.fight_zoom:
		return
	ease_to(FIGHT_DISTANCE if on else DISTANCE, PITCH, 6 if on else 16)


## The encounter cut-in: snap to a low, close angle, hold, then ease back.
func cut_in(hold_s := 0.7) -> void:
	if not Settings.fight_zoom:
		return
	if _tween:
		_tween.kill()
	distance = 34.0
	pitch = -11.0
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_interval(hold_s)
	_tween.tween_property(self, "distance", FIGHT_DISTANCE, 0.4)
	_tween.parallel().tween_property(self, "pitch", PITCH, 0.4)


## Shake that fades out linearly, like Homeland's earthquakes.
func shake(amount: float, seconds := 0.4) -> void:
	if _shake_tween:
		_shake_tween.kill()
	_shake = amount
	_shake_tween = create_tween()
	_shake_tween.tween_property(self, "_shake", 0.0, seconds)
