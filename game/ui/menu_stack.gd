class_name MenuStack
extends Control
## Homeland's per-player menu stack: menus are pushed on top of each other
## and only the one on top owns the controls. Directions repeat like
## Homeland's (InputRepeat); confirm and cancel fire once per press.
##
## A menu is any Control with `menu_input(action: String)`, where action is
## left/right/up/down/ok/cancel. Cancel on a menu that doesn't handle it
## pops it. The stack steps at 30 a second, like the rest of the game.

signal emptied

const STEP := 1.0 / 30.0
const KEYS := {
	"left": [KEY_LEFT, KEY_A], "right": [KEY_RIGHT, KEY_D],
	"up": [KEY_UP, KEY_W], "down": [KEY_DOWN, KEY_S],
	"ok": [KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_J, KEY_SPACE],
	"cancel": [KEY_ESCAPE, KEY_BACKSPACE, KEY_R, KEY_L],
}

var menus: Array = []
var _repeat := InputRepeat.new()
var _acc := 0.0
var _armed := false  # ignore the press that opened the first menu


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return not menus.is_empty()


func top() -> Control:
	return menus.back() if not menus.is_empty() else null


func push(menu: Control) -> void:
	if menus.is_empty():
		_armed = false
	if top():
		top().modulate.a = 0.55
	menus.append(menu)
	add_child(menu)
	_repeat.reset()


func pop() -> void:
	if menus.is_empty():
		return
	var m: Control = menus.pop_back()
	m.queue_free()
	if top():
		top().modulate.a = 1.0
	else:
		emptied.emit()
	_repeat.reset()


func clear() -> void:
	while not menus.is_empty():
		pop()


## Feed one frame of key state (World calls this; tests can too).
func step(down: Dictionary) -> void:
	if menus.is_empty():
		return
	if not _armed:
		# Wait until every button is released before taking presses.
		if down.values().any(func(d): return d):
			return
		_armed = true
	for action in ["left", "right", "up", "down"]:
		if _repeat.feed(action, down.get(action, false)):
			_send(action)
			if menus.is_empty():
				return
	for action in ["ok", "cancel"]:
		var held: bool = down.get(action, false)
		var was: bool = _repeat._held.has(action)
		_repeat.feed(action, held)
		if held and not was:
			_send(action)
			if menus.is_empty():
				return


func _send(action: String) -> void:
	var m := top()
	var handled: bool = m.menu_input(action) if m.has_method("menu_input") else false
	if action == "cancel" and not handled:
		pop()


func _process(delta: float) -> void:
	if menus.is_empty():
		return
	_acc += delta
	while _acc >= STEP:
		_acc -= STEP
		var down := {}
		for action in KEYS:
			down[action] = KEYS[action].any(func(k): return Input.is_physical_key_pressed(k))
		step(down)
		if menus.is_empty():
			_acc = 0.0
			return
