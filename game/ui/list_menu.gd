class_name ListMenu
extends PanelContainer
## A list menu (Homeland's backpack list: up to 12 rows, a cursor that
## slides between them over 2 frames, and a detail line for the row under
## the cursor, e.g. what equipping it would change).
##
## rows: [{id, label, enabled?, detail?}]. Emits chosen(id).

signal chosen(id: String)

const ROW_H := 30.0
const SLIDE_S := 2.0 / 30.0

var title := ""
var rows: Array = []
var selected := 0
var _box: VBoxContainer
var _cursor: ColorRect
var _detail: Label
var _labels: Array = []


static func make(menu_title: String, entries: Array) -> ListMenu:
	var m := ListMenu.new()
	m.title = menu_title
	m.rows = entries
	return m


func _ready() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style(0.94))
	set_anchors_preset(Control.PRESET_CENTER_LEFT)
	position = Vector2(20, 86)  # where Homeland put the backpack
	custom_minimum_size = Vector2(300, 0)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 6)
	add_child(outer)
	outer.add_child(UiKit.label(title, 18, UiKit.LIT))
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(280, ROW_H * maxi(1, rows.size()))
	outer.add_child(holder)
	_cursor = ColorRect.new()
	_cursor.color = Color(0.95, 0.76, 0.3, 0.28)
	_cursor.size = Vector2(280, ROW_H)
	holder.add_child(_cursor)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 0)
	holder.add_child(_box)
	if rows.is_empty():
		_box.add_child(UiKit.label("(nothing)", 16, UiKit.MUTED))
	for r in rows:
		var l := UiKit.label(r.label, 16, UiKit.TEXT if r.get("enabled", true) else UiKit.MUTED)
		l.custom_minimum_size = Vector2(280, ROW_H)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_box.add_child(l)
		_labels.append(l)
	_detail = UiKit.label("", 14, UiKit.MUTED)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.custom_minimum_size = Vector2(280, 0)
	outer.add_child(_detail)
	_show()


func current() -> Dictionary:
	return rows[selected] if not rows.is_empty() else {}


func menu_input(action: String) -> bool:
	match action:
		"up":
			_move(-1)
		"down":
			_move(1)
		"ok":
			var r := current()
			if r.is_empty():
				return true
			if r.get("enabled", true):
				Sound.sfx("ui_ok")
				chosen.emit(r.id)
			else:
				Sound.sfx("ui_no")
		"left", "right":
			pass
		_:
			return false
	return true


## A tap or click: on a row chooses it ("hit"); elsewhere on the panel does
## nothing ("ring"); off the panel backs out ("miss").
func menu_point(pos: Vector2) -> String:
	for i in _labels.size():
		if _labels[i].get_global_rect().has_point(pos):
			if i != selected:
				selected = i
				_show()
			menu_input("ok")
			return "hit"
	return "ring" if get_global_rect().has_point(pos) else "miss"


func _move(d: int) -> void:
	if rows.size() < 2:
		return
	selected = posmod(selected + d, rows.size())
	Sound.sfx("ui_move")
	_show()


func _show() -> void:
	if _cursor == null:
		return
	var t := create_tween()
	t.tween_property(_cursor, "position:y", selected * ROW_H, SLIDE_S)
	_detail.text = current().get("detail", "")
