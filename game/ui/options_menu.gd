class_name OptionsMenu
extends PanelContainer
## The options screen, a menu on the MenuStack: up/down picks a row,
## left/right changes it (with Homeland's key repeat), cancel saves and
## closes. Each row also has < > buttons for the mouse.

const ROWS := ["music", "effects", "text_speed", "fight_zoom", "fullscreen"]
const NAMES := {"music": "Music volume", "effects": "Effects volume", "text_speed": "Text speed",
	"fight_zoom": "Fight zoom", "fullscreen": "Fullscreen"}

var selected := 0
var _values := {}
var _marks := {}


func _ready() -> void:
	add_theme_stylebox_override("panel", UiKit.panel_style(0.96))
	custom_minimum_size = Vector2(460, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	add_child(box)
	box.add_child(UiKit.label("Options", 22, UiKit.LIT))
	for i in ROWS.size():
		var key: String = ROWS[i]
		var row := HBoxContainer.new()
		var mark := UiKit.label("  ", 16, UiKit.LIT)
		row.add_child(mark)
		var name := UiKit.label(NAMES[key], 16)
		name.custom_minimum_size = Vector2(170, 0)
		row.add_child(name)
		row.add_child(UiKit.button("<", func(): _select(i); change(-1)))
		var val := UiKit.label("", 16, UiKit.LIT)
		val.custom_minimum_size = Vector2(110, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		row.add_child(val)
		row.add_child(UiKit.button(">", func(): _select(i); change(1)))
		box.add_child(row)
		_values[key] = val
		_marks[key] = mark
	box.add_child(UiKit.label("↑↓ choose · ←→ change · Esc to save and close", 13, UiKit.MUTED))
	box.add_child(UiKit.button("Done", func():
		var ms = get_parent()
		if ms is MenuStack:
			ms.pop()))
	_refresh()


func _process(_delta: float) -> void:
	position = ((get_viewport_rect().size - size) / 2.0).floor()


func _exit_tree() -> void:
	Settings.save()


func menu_input(action: String) -> bool:
	match action:
		"up":
			_select(selected - 1)
		"down":
			_select(selected + 1)
		"left":
			change(-1)
		"right", "ok":
			change(1)
		_:
			return false
	return true


func _select(i: int) -> void:
	selected = posmod(i, ROWS.size())
	Sound.sfx("ui_move")
	_refresh()


## Changes the selected option one step.
func change(dir: int) -> void:
	match ROWS[selected]:
		"music":
			Settings.music = clampf(snappedf(Settings.music + 0.1 * dir, 0.1), 0.0, 1.0)
		"effects":
			Settings.effects = clampf(snappedf(Settings.effects + 0.1 * dir, 0.1), 0.0, 1.0)
		"text_speed":
			Settings.text_speed = clampi(Settings.text_speed + dir, 0, Settings.TEXT_SPEEDS.size() - 1)
		"fight_zoom":
			Settings.fight_zoom = not Settings.fight_zoom
		"fullscreen":
			Settings.fullscreen = not Settings.fullscreen
	Settings.apply()
	Sound.sfx("ui_ok")
	_refresh()


func _refresh() -> void:
	for i in ROWS.size():
		var key: String = ROWS[i]
		_marks[key].text = "▶ " if i == selected else "  "
	_values.music.text = "%d%%" % int(round(Settings.music * 100))
	_values.effects.text = "%d%%" % int(round(Settings.effects * 100))
	_values.text_speed.text = Settings.TEXT_SPEED_NAMES[Settings.text_speed]
	_values.fight_zoom.text = "On" if Settings.fight_zoom else "Off"
	_values.fullscreen.text = "On" if Settings.fullscreen else "Off"
