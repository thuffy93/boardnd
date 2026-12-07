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

const PADS := {
	"left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT],
	"up": [JOY_BUTTON_DPAD_UP], "down": [JOY_BUTTON_DPAD_DOWN],
	"ok": [JOY_BUTTON_A], "cancel": [JOY_BUTTON_B],
}

var menus: Array = []
var _repeat := InputRepeat.new()
var _acc := 0.0
var _arming := false  # the next step notes what's already held
var _blocked := {}  # actions held when the first menu opened: ignored until let go
var _pressed := {}  # presses seen as events since the last step (never lose a tap)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return not menus.is_empty()


func top() -> Control:
	return menus.back() if not menus.is_empty() else null


func push(menu: Control) -> void:
	if menus.is_empty():
		_arming = true
		_blocked.clear()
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
	if _arming:
		# A key still held from before the menu opened (the press that
		# opened it, or walking into a fight) is ignored until let go;
		# everything else works at once.
		_arming = false
		for action in down:
			if down[action]:
				_blocked[action] = true
	for action in _blocked.keys():
		if not down.get(action, false):
			_blocked.erase(action)
	for action in _blocked:
		down[action] = false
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


## Taps and clicks go to the menu on top. Off the menu backs out, unless
## the menu won't be cancelled; a right click is cancel.
func _input(event: InputEvent) -> void:
	if menus.is_empty():
		return
	# A fresh press is kept until the next step, so a tap shorter than a
	# frame still counts; it also means the key was let go, so unblock it.
	if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventJoypadButton and event.pressed):
		for action in KEYS:
			if (event is InputEventKey and event.physical_keycode in KEYS[action]) \
					or (event is InputEventJoypadButton and event.button_index in PADS[action]):
				if not _arming:
					_blocked.erase(action)
					_pressed[action] = true
		return
	var pos: Variant = null
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_send("cancel")
			get_viewport().set_input_as_handled()
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			pos = event.position
	elif event is InputEventScreenTouch and event.pressed \
			and not ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true):
		pos = event.position
	if pos == null:
		return
	var m := top()
	if not m.has_method("menu_point"):
		return
	var got: String = m.menu_point(pos)
	if got == "miss":
		_send("cancel")
	get_viewport().set_input_as_handled()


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
			down[action] = KEYS[action].any(func(k): return Input.is_physical_key_pressed(k)) \
				or PADS[action].any(func(b): return Input.is_joy_button_pressed(0, b))
		var taps := _pressed
		_pressed = {}
		for action in taps:
			if not down[action]:
				# Pressed and let go between steps: show the step a press,
				# then a release, so it fires exactly once.
				var once := down.duplicate()
				once[action] = true
				step(once)
				if menus.is_empty():
					_acc = 0.0
					return
		step(down)
		if menus.is_empty():
			_acc = 0.0
			return
