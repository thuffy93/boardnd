class_name FloatLines
extends RefCounted
## The rules for text floating over creatures, after Homeland's: up to 3
## lines per creature; a new line pushes the older ones up 18 px, easing at
## 2 px a frame; each line lives 80 frames (Homeland's 120 lingered over a
## crowded fight), at 0.8 alpha until its last 50, then fades; damage numbers pop from 28 px to 18 px over 8 frames.
## Pure bookkeeping, stepped at 30 a second (drawn by FloatLayer).

const MAX_LINES := 3
const SPACING := 18.0
const EASE_PX := 2.0
const LIFE := 80
const FADE := 50
const ALPHA := 0.8  # Homeland's 0xCC
const POP_FRAMES := 8
const POP_SIZE := 28.0
const SIZE := 18.0

var stacks := {}  # key -> [{text, color, pop, age, y, to}] newest last


func add(key: String, text: String, color: Color, pop := false) -> void:
	var s: Array = stacks.get(key, [])
	for l in s:
		l.to = float(l.to) - SPACING
	s.append({"text": text, "color": color, "pop": pop, "age": 0, "y": 0.0, "to": 0.0})
	while s.size() > MAX_LINES:
		s.pop_front()
	stacks[key] = s


func step() -> void:
	for key in stacks.keys():
		var s: Array = stacks[key]
		for l in s:
			l.age = int(l.age) + 1
			l.y = move_toward(float(l.y), float(l.to), EASE_PX)
		s.assign(s.filter(func(l): return int(l.age) < LIFE))
		if s.is_empty():
			stacks.erase(key)


static func alpha(l: Dictionary) -> float:
	var left := LIFE - int(l.age)
	return ALPHA if left >= FADE else ALPHA * float(left) / FADE


static func font_size(l: Dictionary) -> float:
	if not l.pop or int(l.age) >= POP_FRAMES:
		return SIZE
	return lerpf(POP_SIZE, SIZE, float(l.age) / POP_FRAMES)
