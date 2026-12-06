class_name InputRepeat
extends RefCounted
## Homeland's key repeat for menus: a held direction fires once at once,
## then again after 10 frames, then every 3 frames (at 30 a second).

const FIRST := 10
const EVERY := 3

var _held := {}  # name -> frames held


## Feed one frame of a button's state. True when it should fire.
func feed(name: String, down: bool) -> bool:
	if not down:
		_held.erase(name)
		return false
	var n: int = _held.get(name, -1) + 1
	_held[name] = n
	return n == 0 or (n >= FIRST and (n - FIRST) % EVERY == 0)


func reset() -> void:
	_held.clear()
