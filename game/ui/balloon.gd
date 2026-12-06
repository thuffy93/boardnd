class_name Balloon
extends PanelContainer
## Homeland's speech balloon: over the speaker, with a name tab, typing out
## with a blip per letter. Markup (as Homeland's control codes):
##   {s:N}  type N letters a second from here on
##   {w:N}  pause N frames
##   ▼      wait for a press, then start a fresh page
##   ■      clear and carry straight on with a fresh page
##   ★      at the end: stay up afterwards (e.g. before a choice)
## A balloon you must page (your own scene) waits for a press at the end
## and then emits `paged`; others' close 90 frames after they finish.
## An unanswered page moves on after 30 seconds.

signal paged

const SPEED := 45.0  # letters a second unless told otherwise
const LINGER := 3.0  # Homeland: hides 90 frames after it finishes
const PAGE_TIMEOUT := 30.0
const SILENT := " .,!?;:-—…\"'()\n"

var mode := "talk"  # talk | mine (a scene you page) | theirs (someone else's scene)
var _name: Label
var _text: Label
var _mark: Label
var _node: Node3D
var _pages: Array = []  # [{text, marks, wait}]
var _page := 0
var _shown := 0.0
var _speed := SPEED
var _pause := 0.0
var _hold := false
var _done_t := 0.0
var _waiting := false
var _blip := 0
var _mark_i := 0


func _ready() -> void:
	var bs := UiKit.panel_style(0.92)
	bs.bg_color = Color("f4ead2")
	bs.border_color = Color("6b4a2e")
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(14)
	bs.content_margin_left = 14
	bs.content_margin_right = 14
	bs.content_margin_top = 8
	bs.content_margin_bottom = 10
	add_theme_stylebox_override("panel", bs)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(380, 0)
	visible = false
	var box := VBoxContainer.new()
	add_child(box)
	_name = UiKit.label("", 14, Color("6b4a2e"))
	box.add_child(_name)
	_text = UiKit.label("", 16, Color("2a2420"))
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(356, 0)
	box.add_child(_text)
	_mark = UiKit.label("▼", 14, Color("6b4a2e"))
	_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mark.visible = false
	box.add_child(_mark)


## Splits marked-up text into pages: [{text, marks: [{at, s|w}], wait}].
## `wait` is true when the page ends on ▼ (wait for a press).
static func parse(raw: String) -> Dictionary:
	var hold := raw.ends_with("★")
	raw = raw.replace("★", "")
	var pages: Array = []
	var cur := ""
	var marks: Array = []
	var i := 0
	while i < raw.length():
		var ch := raw[i]
		if ch == "{":
			var close := raw.find("}", i)
			if close > i:
				var code := raw.substr(i + 1, close - i - 1)
				var kv := code.split(":")
				if kv.size() == 2 and kv[0] in ["s", "w"]:
					marks.append({"at": cur.length(), kv[0]: float(kv[1])})
					i = close + 1
					continue
		if ch == "▼" or ch == "■":
			pages.append({"text": cur, "marks": marks, "wait": ch == "▼"})
			cur = ""
			marks = []
			i += 1
			continue
		cur += ch
		i += 1
	if cur != "" or pages.is_empty():
		pages.append({"text": cur, "marks": marks, "wait": false})
	return {"pages": pages, "hold": hold}


func show_line(speaker: String, raw: String, node: Variant, how := "talk") -> void:
	var p := parse(raw)
	_pages = p.pages
	_hold = p.hold
	mode = how
	_name.text = speaker
	_node = node
	_speed = SPEED * Settings.text_mult()
	visible = true
	_start_page(0)


func _start_page(i: int) -> void:
	_page = i
	_text.text = _pages[i].text
	_text.visible_characters = 0
	_shown = 0.0
	_pause = 0.0
	_mark_i = 0
	_done_t = 0.0
	_waiting = false
	_mark.visible = false


func typing() -> bool:
	return visible and int(_shown) < _text.text.length()


## Is the balloon waiting for this player to press on?
func wants_press() -> bool:
	return visible and (_waiting or (typing() and mode == "mine"))


## A press: finish the page if it's still typing, else page on.
func press() -> void:
	if not visible:
		return
	if typing():
		_shown = _text.text.length()
		_text.visible_characters = -1
		_pause = 0.0
		return
	if _waiting:
		_advance()


func _advance() -> void:
	_waiting = false
	_mark.visible = false
	if _page + 1 < _pages.size():
		_start_page(_page + 1)
		return
	if mode == "mine":
		paged.emit()
		if not _hold:
			visible = false


func close() -> void:
	visible = false
	_waiting = false


func _process(delta: float) -> void:
	if not visible:
		return
	var page: Dictionary = _pages[_page]
	var text: String = page.text
	if int(_shown) < text.length():
		if _pause > 0.0:
			_pause -= delta
		else:
			var before := int(_shown)
			_shown += delta * _speed
			# Apply codes we've reached, letter by letter.
			var marks: Array = page.marks
			while _mark_i < marks.size() and int(marks[_mark_i].at) <= int(_shown):
				var m: Dictionary = marks[_mark_i]
				if m.has("s"):
					_speed = maxf(1.0, float(m.s) * Settings.text_mult())
				if m.has("w"):
					_pause = float(m.w) / 30.0
					_shown = float(m.at)
				_mark_i += 1
			for k in range(before, mini(int(_shown), text.length())):
				if not SILENT.contains(text[k]):
					_blip += 1
					if _blip % 2 == 0:
						Sound.sfx("blip", 0.35)
		_text.visible_characters = int(_shown)
	else:
		_text.visible_characters = -1
		_done_t += delta
		var last := _page + 1 >= _pages.size()
		if not last or mode == "mine":
			# Wait for the press (with Homeland's bobbing mark), or time out.
			_waiting = true
			_mark.visible = true
			_mark.position.y = 0.0
			_mark.modulate.a = 1.0 if int(_done_t * 5.0) % 2 == 0 else 0.4
			if _done_t >= PAGE_TIMEOUT and (page.wait or mode == "mine"):
				_advance()
			elif not page.wait and not last:
				_advance()  # ■: carry straight on
		elif mode == "talk" and not _hold and _done_t >= LINGER:
			visible = false
	_place()


func _place() -> void:
	var cam := get_viewport().get_camera_3d()
	var vs := get_viewport().get_visible_rect().size
	var at := vs * Vector2(0.5, 0.3)
	if is_instance_valid(_node) and cam and not cam.is_position_behind(_node.global_position):
		at = cam.unproject_position(_node.global_position + Vector3(0, 2.2, 0))
	reset_size()
	var bsz := size
	position = Vector2(clampf(at.x - bsz.x / 2.0, 8, vs.x - bsz.x - 8), clampf(at.y - bsz.y - 10, 50, vs.y - bsz.y - 220))
