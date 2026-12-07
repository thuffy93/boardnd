class_name UiKit
extends RefCounted
## Shared colours and widget helpers. Placeholder look until art direction.

const BG := Color("1d1b22")
const PANEL := Color("2a2731")
const LIT := Color("f2c14e")
const DIM := Color("4a4652")
const TEXT := Color("ece6da")
const MUTED := Color("9b94a3")
const BAD := Color("e07a5f")
const COUNSEL := Color("b39ddb")


static func panel_style(alpha := 1.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(PANEL, alpha)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(14)
	return sb


static func label(text: String, size := 16, color := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func button(text: String, on_press: Callable, enabled := true) -> Button:
	var b := Button.new()
	b.text = text
	b.disabled = not enabled
	b.custom_minimum_size = Vector2(0, 44)  # finger-sized
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(on_press)
	return b


static func option(items: Array, selected := 0) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(str(it))
	o.select(clampi(selected, 0, items.size() - 1))
	o.custom_minimum_size = Vector2(0, 40)
	o.add_theme_font_size_override("font_size", 16)
	return o


static func clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()
