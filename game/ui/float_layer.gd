class_name FloatLayer
extends Control
## Draws FloatLines over the creatures they belong to, in screen space.
## Damage numbers sit on a dark rounded box; other lines are outlined.

const STEP := 1.0 / 30.0
const HEAD := 2.1  # metres above the feet

var lines := FloatLines.new()
var _anchors := {}  # key -> Node3D
var _acc := 0.0
var _font: Font
var _box: StyleBoxFlat


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	_box = StyleBoxFlat.new()
	_box.bg_color = Color(0, 0, 0, 0.72)
	_box.set_corner_radius_all(6)


func add(key: String, anchor: Node3D, text: String, color: Color, pop := false) -> void:
	_anchors[key] = anchor
	lines.add(key, text, color, pop)


func _process(delta: float) -> void:
	_acc += delta
	while _acc >= STEP:
		_acc -= STEP
		lines.step()
	for key in _anchors.keys():
		if not lines.stacks.has(key):
			_anchors.erase(key)
	queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# Homeland's sizes are for a 480-line screen: scale to ours.
	var k := get_viewport_rect().size.y / 480.0
	var placed: Array[Vector2] = []
	for key in lines.stacks:
		var a = _anchors.get(key)
		if not is_instance_valid(a) or cam.is_position_behind(a.global_position):
			continue
		var base := cam.unproject_position(a.global_position + Vector3(0, HEAD, 0))
		# Creatures standing together would pile their stacks into one
		# column: fan each later stack out to the side instead.
		var side := 0
		while side < 6 and placed.any(func(q: Vector2): return absf(q.x - base.x) < 64.0 * k and absf(q.y - base.y) < 40.0 * k):
			side += 1
			base.x += (64.0 * k) * side * (1 if side % 2 == 1 else -1)
		placed.append(base)
		for l in lines.stacks[key]:
			var fs := int(round(FloatLines.font_size(l) * k))
			var text: String = l.text
			var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			var p := base + Vector2(-w / 2.0, float(l.y) * k * 1.3)
			var col: Color = l.color
			col.a = FloatLines.alpha(l)
			if l.pop:
				_box.bg_color.a = 0.72 * col.a / FloatLines.ALPHA
				draw_style_box(_box, Rect2(p + Vector2(-6, -fs * 0.95), Vector2(w + 12, fs * 1.25)))
			else:
				draw_string_outline(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 5, Color(0, 0, 0, col.a))
			draw_string(_font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
