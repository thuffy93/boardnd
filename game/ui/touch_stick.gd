class_name TouchStick
extends Control
## An on-screen stick for walking on phones (docs/WEB.md). Put a thumb
## down anywhere in its area and drag: `vector` is the direction, from
## nothing at the centre to full speed at RADIUS. Tapping the world to walk
## somewhere still works everywhere else.

const RADIUS := 70.0
const DEAD := 0.15

var vector := Vector2.ZERO
var _finger := -1
var _origin := Vector2.ZERO
var _knob := Vector2.ZERO


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(RADIUS * 3, RADIUS * 3)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_origin = event.position
			_knob = Vector2.ZERO
		elif not event.pressed and event.index == _finger:
			_release()
		accept_event()
	elif event is InputEventScreenDrag and event.index == _finger:
		_knob = (event.position - _origin).limit_length(RADIUS)
		var v := _knob / RADIUS
		vector = v if v.length() > DEAD else Vector2.ZERO
		queue_redraw()
		accept_event()
	elif event is InputEventMouseButton or event is InputEventMouseMotion:
		accept_event()  # touches arrive as mouse too: keep them off the world


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree():
		_release()


func _release() -> void:
	_finger = -1
	vector = Vector2.ZERO
	_knob = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0 if _finger == -1 else _origin
	draw_circle(c, RADIUS, Color(1, 1, 1, 0.10))
	draw_arc(c, RADIUS, 0, TAU, 48, Color(1, 1, 1, 0.35), 2.0)
	draw_circle(c + _knob, RADIUS * 0.4, Color(1, 1, 1, 0.45))
