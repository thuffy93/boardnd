class_name RingMenu
extends Control
## Homeland's ring menu: the commands sit on a ring around whoever they're
## about (you, a foe, a person, a thing) and the chosen one swings to the
## front. Left/right turn the ring (eased over a few frames), confirm picks,
## cancel backs out. A tap or click on a command picks it straight away;
## a tap off the ring backs out.
##
## items: [{id, label, enabled?, detail?, glyph?}]. Emits chosen(id).
## `live` (optional) rebuilds the items every frame, keeping the selection;
## `sticky` rings ignore cancel (the fight ring stays up for the fight).

signal chosen(id: String)

const RADIUS := 92.0
const TOUCH_R := 30.0  # the smallest hit circle for a finger
const TURN_S := 0.12

var title := ""
var items: Array = []
var anchor: Node3D
var selected := 0
var _angle := 0.0  # the ring's drawn rotation, eased toward the selection
var _tween: Tween
var _font: Font
var live: Callable
var sticky := false
var _hits: Array = []  # [[centre, radius, index]] as last drawn
var _focus_back := ""  # what was selected before something took focus
var _mouse_at := -100000  # when the mouse last moved (ms)


static func make(menu_title: String, entries: Array, at: Node3D) -> RingMenu:
	var r := RingMenu.new()
	r.title = menu_title
	r.items = entries
	r.anchor = at
	return r


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_angle = 0.0
	scale = Vector2.ONE * 0.6
	modulate.a = 0.0
	var t := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "scale", Vector2.ONE, 0.15)
	t.parallel().tween_property(self, "modulate:a", 1.0, 0.1)


func current() -> Dictionary:
	return items[selected] if not items.is_empty() and selected < items.size() else {}


## Swings the ring to a command (e.g. Guard, when a blow is coming).
## `hold` remembers what was there before, for drop_focus().
func focus(id: String, hold := false) -> void:
	for i in items.size():
		if items[i].id == id and i != selected:
			if hold and _focus_back == "":
				_focus_back = current().get("id", "")
			_turn(i - selected, false)
			return


func drop_focus() -> void:
	if _focus_back != "":
		var back := _focus_back
		_focus_back = ""
		focus(back)


func holding_focus() -> bool:
	return _focus_back != ""


## A tap or click at `pos` (screen): "hit" if it chose a command, "ring" if
## it landed on the ring but nothing to choose, "miss" if it was off the ring.
func menu_point(pos: Vector2) -> String:
	for h in _hits:
		if pos.distance_to(h[0]) <= h[1]:
			var i: int = h[2]
			if i != selected:
				_turn(i - selected, false)
			_choose()
			return "hit"
	if pos.distance_to(_center()) <= RADIUS + 34:
		return "ring"
	return "miss"


func _choose() -> void:
	var it := current()
	if it.is_empty():
		return
	if it.get("enabled", true):
		Sound.sfx("ui_ok")
		chosen.emit(it.id)
	else:
		Sound.sfx("ui_no")


func menu_input(action: String) -> bool:
	match action:
		"left", "up":
			_turn(-1)
		"right", "down":
			_turn(1)
		"ok":
			_choose()
		"cancel":
			return sticky
		_:
			return false
	return true


func _turn(dir: int, sound := true) -> void:
	if items.size() < 2:
		return
	selected = posmod(selected + dir, items.size())
	if sound:
		Sound.sfx("ui_move")
	if _tween:
		_tween.kill()
	var target := float(selected)
	# Turn the short way round.
	while target - _angle > items.size() / 2.0:
		target -= items.size()
	while _angle - target > items.size() / 2.0:
		target += items.size()
	_tween = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(self, "_angle", target, TURN_S)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse_at = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	if live.is_valid():
		var keep: String = current().get("id", "")
		items = live.call()
		selected = 0
		for i in items.size():
			if items[i].id == keep:
				selected = i
		if keep != "" and current().get("id", "") != keep:
			_angle = float(selected)
	queue_redraw()


func _center() -> Vector2:
	var cam := get_viewport().get_camera_3d()
	var size := get_viewport_rect().size
	if is_instance_valid(anchor) and cam and not cam.is_position_behind(anchor.global_position):
		return cam.unproject_position(anchor.global_position + Vector3(0, 0.8, 0))
	return size * 0.5


func _draw() -> void:
	var c := _center()
	pivot_offset = c
	# A soft backdrop, but none in a fight: it hid you and the foe.
	if not sticky:
		draw_circle(c, RADIUS + 26, Color(0.08, 0.07, 0.1, 0.3))
	draw_arc(c, RADIUS, 0, TAU, 64, Color(1, 0.85, 0.5, 0.35), 2.0, true)
	var n := items.size()
	_hits.clear()
	var order: Array = []
	for i in n:
		# The selected item sits at the bottom of the ring, nearest the viewer.
		var a := PI / 2.0 + (float(i) - _angle) * TAU / n
		order.append([sin(a), i, a])
	order.sort_custom(func(x, y): return x[0] < y[0])  # far ones first
	for o in order:
		var i: int = o[1]
		var a: float = o[2]
		var p := c + Vector2(cos(a), sin(a) * 0.62) * RADIUS
		var front := (sin(a) + 1.0) / 2.0  # 1 at the front
		var it: Dictionary = items[i]
		var on: bool = i == selected
		var r := 20.0 + 8.0 * front
		_hits.push_front([p, maxf(r + 6.0, TOUCH_R), i])  # front items win overlaps
		var fill := Color("f2c14e") if on else Color(0.18, 0.16, 0.2, 0.9)
		if not it.get("enabled", true):
			fill = fill.darkened(0.5)
		draw_circle(p, r, fill)
		draw_arc(p, r, 0, TAU, 32, Color(0, 0, 0, 0.7), 2.0, true)
		var glyph: String = it.get("glyph", String(it.label).left(1))
		var gs := 18 + int(6 * front)
		var gw := _font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, gs).x
		draw_string(_font, p + Vector2(-gw / 2.0, gs * 0.35), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, gs,
			Color(0.1, 0.08, 0.06) if on else Color(1, 1, 1, 0.6 + 0.4 * front))
	# What a click would pick, while the mouse is in use.
	if Time.get_ticks_msec() - _mouse_at < 2500:
		var mp := get_viewport().get_mouse_position()
		for h in _hits:
			if mp.distance_to(h[0]) <= h[1]:
				draw_arc(h[0], h[1] - 4.0, 0, TAU, 32, Color(1, 1, 1, 0.85), 3.0, true)
				break
	# The chosen command's name, under the ring, and its title above.
	var it := current()
	if not it.is_empty():
		var label: String = it.label
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, 22).x
		var lp := c + Vector2(-w / 2.0, RADIUS * 0.62 + 58)
		draw_rect(Rect2(lp + Vector2(-10, -22), Vector2(w + 20, 30)), Color(0.08, 0.07, 0.1, 0.85))
		draw_string(_font, lp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color("f4ead2") if it.get("enabled", true) else Color(0.6, 0.6, 0.6))
		var detail: String = it.get("detail", "")
		if detail != "":
			var dw := _font.get_string_size(detail, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
			draw_string(_font, c + Vector2(-dw / 2.0, RADIUS * 0.62 + 82), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.95, 0.9, 0.8, 0.9))
	if title != "":
		var tw := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_CENTER, -1, 16).x
		draw_string(_font, c + Vector2(-tw / 2.0, -RADIUS * 0.62 - 40), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("f2c14e"))
