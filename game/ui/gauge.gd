class_name Gauge
extends Control
## A health gauge in Homeland's manner: its length grows with the maximum,
## so a tougher character has a longer bar. A hit snaps the bar down and
## leaves a pale chip that drains after a beat; healing fills it smoothly.

const PX_PER_POINT := 4.0
const MIN_W := 70.0
const MAX_W := 250.0
const CHIP_HOLD := 0.4

var value := 0.0
var max_value := 1.0
var color := Color("7cc47f")
var low_color := Color("e07a5f")
var low_at := 0.35
var grows := true
var _front := -1.0
var _chip := -1.0
var _wait := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_values(v: float, m: float) -> void:
	if _front < 0.0:
		_front = v
		_chip = v
	if v < value:
		_wait = CHIP_HOLD
	value = v
	max_value = maxf(1.0, m)
	var w := clampf(MIN_W + m * PX_PER_POINT, MIN_W, MAX_W) if grows else MIN_W * 2.0
	custom_minimum_size = Vector2(w, custom_minimum_size.y if custom_minimum_size.y > 0 else 10.0)


func _process(delta: float) -> void:
	if value < _front:
		_front = value
	elif value > _front:
		_front = move_toward(_front, value, maxf(max_value * 1.2, 20.0) * delta)
	if _chip > _front:
		if _wait > 0.0:
			_wait -= delta
		else:
			_chip = move_toward(_chip, _front, max_value * 0.8 * delta)
	else:
		_chip = _front
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0, 0, 0, 0.55))
	var w := size.x
	draw_rect(Rect2(0, 0, w * clampf(_chip / max_value, 0, 1), size.y), Color("f4ead2"))
	var c := low_color if value / max_value < low_at else color
	draw_rect(Rect2(0, 0, w * clampf(_front / max_value, 0, 1), size.y), c)
	draw_rect(r, Color(0, 0, 0, 0.85), false, 1.0)
