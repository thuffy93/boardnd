class_name Hud
extends CanvasLayer
## Everything drawn over the world: where you are, the party's health and
## statuses, what you can do right here, talk panels, banners,
## and the story feed. No dice and no numbers you have to act on: the world
## shows what matters.
## Empty areas let clicks through to the world, for tap-to-walk.

signal talk_chosen(choice_id: String)
signal touch_action(action: String, pressed: bool)
signal new_world
signal ended
signal title_chosen(action: String, data: Dictionary)
signal chat_sent(text: String)

var _god: GodPanel = null
var _place: Label
var _party: HBoxContainer
var _feed: RichTextLabel
var _feed_panel: PanelContainer
var _banner: Label
var _prompt: Label
var _toast: Label
var _fader: ColorRect
var _talk: PanelContainer
var _banner_tween: Tween
var _toast_tween: Tween
var _day: Label
var _area: Label
var _area_tween: Tween
var _journal: PanelContainer
var _ending: PanelContainer
var balloon: Balloon
var floats: FloatLayer
var menus: MenuStack
var _levelup: PanelContainer
var _level_queue: Array = []
var _level_wait := 0.0
var _level_show := 0.0
var _cards := {}
var _roster := ""
var _purse: Label
var _title: PanelContainer
var _chat: LineEdit
var _root: Control


func _ready() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var top := HBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16
	top.offset_right = -16
	top.offset_top = 10
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top)
	_place = _shadowed(UiKit.label("", 24))
	_place.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(_place)
	_day = _shadowed(UiKit.label("", 16, UiKit.LIT))
	_day.autowrap_mode = TextServer.AUTOWRAP_OFF
	_day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_day)
	var help := _shadowed(UiKit.label("WASD/click: walk · walk over junk to grab it · E: hold hands, help up, talk · climb out to bank it · Tab: switch · T: chat", 14, UiKit.MUTED))
	help.autowrap_mode = TextServer.AUTOWRAP_OFF
	top.add_child(help)
	var journal := UiKit.button("Journal", func(): touch_action.emit("journal", true))
	journal.custom_minimum_size = Vector2(90, 36)
	journal.focus_mode = Control.FOCUS_NONE
	top.add_child(journal)
	var story := UiKit.button("Story", func(): _feed_panel.visible = not _feed_panel.visible)
	story.custom_minimum_size = Vector2(80, 36)
	story.focus_mode = Control.FOCUS_NONE
	top.add_child(story)

	_banner = _shadowed(UiKit.label("", 30, UiKit.LIT))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 64
	_banner.offset_left = -420
	_banner.offset_right = 420
	_banner.modulate.a = 0
	root.add_child(_banner)

	_party = HBoxContainer.new()
	_party.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_party.offset_left = 16
	_party.offset_bottom = -12
	_party.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_party.add_theme_constant_override("separation", 8)
	_party.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_party)

	_prompt = _shadowed(UiKit.label("", 19))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.offset_left = -380
	_prompt.offset_right = 380
	_prompt.offset_top = -205
	_prompt.offset_bottom = -170
	root.add_child(_prompt)

	_toast = _shadowed(UiKit.label("", 17, UiKit.BAD))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Under the banners: lower down it landed on the ring's labels, which
	# sit just below the middle of the screen where you always are.
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -380
	_toast.offset_right = 380
	_toast.offset_top = 166
	_toast.offset_bottom = 200
	root.add_child(_toast)

	_feed_panel = PanelContainer.new()
	_feed_panel.add_theme_stylebox_override("panel", UiKit.panel_style(0.85))
	_feed_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_feed_panel.offset_left = 12
	_feed_panel.offset_right = 380
	_feed_panel.offset_top = 56
	_feed_panel.offset_bottom = -160
	_feed_panel.visible = false
	root.add_child(_feed_panel)
	_feed = RichTextLabel.new()
	_feed.bbcode_enabled = true
	_feed.scroll_following = true
	for k in ["normal_font_size", "bold_font_size", "italics_font_size"]:
		_feed.add_theme_font_size_override(k, 14)
	_feed.add_theme_color_override("default_color", UiKit.TEXT)
	_feed_panel.add_child(_feed)

	_talk = _side_panel(root)
	_journal = _side_panel(root)
	_journal.offset_top = -300
	_journal.offset_bottom = 260

	# The area name, drawn big near the top only when you arrive somewhere.
	_area = _shadowed(UiKit.label("", 40, Color("f4ead2")))
	_area.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_area.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_area.offset_top = 110
	_area.offset_left = -500
	_area.offset_right = 500
	_area.modulate.a = 0
	root.add_child(_area)

	floats = FloatLayer.new()
	root.add_child(floats)

	# A speech balloon that hangs over whoever is talking.
	balloon = Balloon.new()
	root.add_child(balloon)

	_levelup = PanelContainer.new()
	_levelup.add_theme_stylebox_override("panel", UiKit.panel_style(0.95))
	# At the left edge, clear of the banners and of the fight in the middle
	# of the screen (it used to sit right on top of it).
	_levelup.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_levelup.offset_left = 16
	_levelup.offset_right = 380
	_levelup.offset_top = -120
	_levelup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_levelup.visible = false
	root.add_child(_levelup)

	_ending = PanelContainer.new()
	_ending.add_theme_stylebox_override("panel", UiKit.panel_style(0.96))
	_ending.set_anchors_preset(Control.PRESET_CENTER)
	_ending.offset_left = -360
	_ending.offset_right = 360
	_ending.offset_top = -230
	_ending.offset_bottom = 230
	_ending.visible = false
	root.add_child(_ending)

	_chat = LineEdit.new()
	_chat.placeholder_text = "Say something (Enter to send, Esc to cancel)"
	_chat.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_chat.offset_left = -300
	_chat.offset_right = 300
	_chat.offset_top = -150
	_chat.offset_bottom = -116
	_chat.max_length = 120
	_chat.visible = false
	_chat.text_submitted.connect(func(t):
		_chat.visible = false
		_chat.release_focus()
		if t.strip_edges() != "":
			chat_sent.emit(t.strip_edges()))
	_chat.gui_input.connect(func(ev):
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE:
			_chat.visible = false
			_chat.release_focus())
	root.add_child(_chat)

	_root = root
	menus = MenuStack.new()
	root.add_child(menus)
	if DisplayServer.is_touchscreen_available():
		_build_touch_buttons(root)

	_fader = ColorRect.new()
	_fader.color = Color(0, 0, 0, 0)
	_fader.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fader.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_fader)


func _side_panel(root: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UiKit.panel_style(0.94))
	p.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	p.offset_left = -560
	p.offset_right = -16
	p.offset_top = -200
	p.offset_bottom = 200
	p.visible = false
	root.add_child(p)
	return p


func _build_touch_buttons(root: Control) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grid.offset_left = -260
	grid.offset_top = -290
	grid.offset_right = -16
	grid.offset_bottom = -16
	root.add_child(grid)
	# Everything else is done on rings: tap something, or press Act.
	for a in [["switch", "Switch"], ["journal", "Journal"], ["menu", "Menu"], ["act", "Act"]]:
		var b := Button.new()
		b.text = a[1]
		b.custom_minimum_size = Vector2(110, 96 if a[0] == "act" else 72)
		b.button_down.connect(func(): touch_action.emit(a[0], true))
		b.button_up.connect(func(): touch_action.emit(a[0], false))
		grid.add_child(b)


func _shadowed(l: Label) -> Label:
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- feed & flashes

func log_line(text: String) -> void:
	_feed.append_text(text + "\n")


func feed_text() -> String:
	return _feed.get_parsed_text()


func banner(text: String, color := UiKit.LIT) -> void:
	# An alert outranks the area's name card: the two used to overlap.
	if _area.modulate.a > 0.0:
		if _area_tween:
			_area_tween.kill()
		_area_tween = create_tween()
		_area_tween.tween_property(_area, "modulate:a", 0.0, 0.2)
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	if _banner_tween:
		_banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.25)
	_banner_tween.tween_interval(2.4)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.6)


func toast(text: String) -> void:
	_toast.text = text
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(3.0)
	_toast_tween.tween_callback(func(): _toast.text = "")


func prompt(text: String) -> void:
	_prompt.text = text


func fade(to_black: bool, seconds := 0.5) -> Signal:
	var t := create_tween()
	t.tween_property(_fader, "color:a", 1.0 if to_black else 0.0, seconds)
	return t.finished


func set_place(text: String, v: Dictionary = {}) -> void:
	_place.text = text
	if not v.is_empty():
		_day.text = "   Stage %d" % int(v.get("stage", 0))


## Homeland's area-name card: fade in, hold, fade out, only on arrival.
func area_banner(text: String) -> void:
	_area.text = text
	if _area_tween:
		_area_tween.kill()
	_area.modulate.a = 0
	_area_tween = create_tween()
	_area_tween.tween_interval(0.3)
	_area_tween.tween_property(_area, "modulate:a", 1.0, 0.5)
	_area_tween.tween_interval(2.0)
	_area_tween.tween_property(_area, "modulate:a", 0.0, 1.0)


func toggle_god() -> void:
	if _god == null:
		_god = GodPanel.new()
		add_child(_god)
		_god.hide()
	_god.visible = not _god.visible
	Sound.sfx("chime")


func panel_open() -> bool:
	return (_god != null and _god.visible) or _talk.visible or _journal.visible or _ending.visible or _chat.visible or (_title != null and _title.visible) or menus.is_open()


func open_chat() -> void:
	_chat.text = ""
	_chat.visible = true
	_chat.grab_focus.call_deferred()


## The title: continue the saved world, start a new one, host, or join.
func show_title(has_save: bool) -> void:
	if _title:
		_title.queue_free()
	_title = PanelContainer.new()
	_title.add_theme_stylebox_override("panel", UiKit.panel_style(0.97))
	_title.set_anchors_preset(Control.PRESET_CENTER)
	_title.offset_left = -260
	_title.offset_right = 260
	_title.offset_top = -230
	_title.offset_bottom = 230
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_title.add_child(box)
	box.add_child(UiKit.label("Untitled", 34, UiKit.LIT))
	box.add_child(UiKit.label("A Homeland-shaped test world.", 15, UiKit.MUTED))
	var classes: Array = WorldDef.CLASSES.keys()
	var cls := UiKit.option(classes.map(func(k): return WorldDef.CLASSES[k].name), 0)
	var pick := func() -> Dictionary: return {"class": classes[cls.selected]}
	if has_save:
		box.add_child(UiKit.button("Continue", func(): title_chosen.emit("continue", {})))
	box.add_child(UiKit.label("A new world, starting as:", 15, UiKit.MUTED))
	box.add_child(cls)
	box.add_child(UiKit.button("New world", func(): title_chosen.emit("new", pick.call())))
	box.add_child(UiKit.button("Host this world for friends", func(): title_chosen.emit("host", pick.call())))
	box.add_child(UiKit.button("Options", func(): menus.push(OptionsMenu.new())))
	box.add_child(UiKit.label("Join a friend's world", 18, UiKit.LIT))
	var addr := LineEdit.new()
	addr.text = "127.0.0.1"
	addr.placeholder_text = "Address"
	box.add_child(addr)
	var nm := LineEdit.new()
	nm.text = "Wren"
	nm.placeholder_text = "Your name"
	nm.max_length = 16
	box.add_child(nm)
	box.add_child(UiKit.button("Join (as the class above)", func(): title_chosen.emit("join", {
		"address": addr.text.strip_edges(), "name": nm.text.strip_edges(),
		"class": classes[cls.selected]})))
	_root.add_child(_title)
	_root.move_child(_title, _root.get_child_count() - 2)  # under the fader
	_root.move_child(menus, _root.get_child_count() - 2)  # menus (options) above it


func hide_title() -> void:
	if _title:
		_title.visible = false


func close_all() -> void:
	_talk.visible = false
	_journal.visible = false
	_ending.visible = false
	balloon.close()
	menus.clear()
	_chat.visible = false
	hide_title()


func clear_feed() -> void:
	_feed.clear()


# ---------------------------------------------------------------- balloons

## Speech over the speaker's head, typed out a letter at a time.
func say(speaker: String, text: String, node: Variant, how := "talk") -> void:
	balloon.show_line(speaker, text, node, how)


## Homeland's level-up window: gains that arrive close together (within 50
## frames) are shown together; it closes itself after 90 frames.
func level_up(who: String, level: int, gains: Dictionary, learned: Array = []) -> void:
	_level_queue.append({"who": who, "level": level, "gains": gains, "learned": learned})
	_level_wait = 50.0 / 30.0


func level_window_open() -> bool:
	return _levelup.visible or not _level_queue.is_empty()


func _process(delta: float) -> void:
	if not _level_queue.is_empty():
		_level_wait -= delta
		if _level_wait <= 0.0:
			_show_levels()
	if _levelup.visible:
		_level_show -= delta
		if _level_show <= 0.0:
			_levelup.visible = false


func _show_levels() -> void:
	UiKit.clear(_levelup)
	var box := VBoxContainer.new()
	_levelup.add_child(box)
	var best := {}
	for l in _level_queue:
		if not best.has(l.who) or l.level > best[l.who].level:
			var prev: Dictionary = best.get(l.who, {"gains": {}, "learned": []})
			var merged: Dictionary = prev.gains.duplicate()
			for k in l.gains:
				merged[k] = int(merged.get(k, 0)) + int(l.gains[k])
			best[l.who] = {"level": l.level, "gains": merged, "learned": prev.learned + l.get("learned", [])}
	for who in best:
		var b: Dictionary = best[who]
		box.add_child(UiKit.label("%s reached level %d!" % [who, b.level], 22, UiKit.LIT))
		var names := {"life": "Life", "pow": "POW", "power": "Power", "speed": "Speed", "wisdom": "Wisdom"}
		var parts: Array = []
		for k in names:
			if b.gains.has(k):
				parts.append("%s +%d" % [names[k], b.gains[k]])
		if not parts.is_empty():
			box.add_child(UiKit.label("   " + ", ".join(parts), 16))
		for t in b.learned:
			box.add_child(UiKit.label("   Learned %s!" % t, 16, UiKit.LIT))
	_level_queue.clear()
	_levelup.visible = true
	_level_show = 75.0 / 30.0
	Sound.jingle("levelup")


# ---------------------------------------------------------------- journal & board

## The journal: what you know about, step by step, plus the news board.
func toggle_journal(v: Dictionary, board := false) -> void:
	if _journal.visible:
		_journal.visible = false
		return
	UiKit.clear(_journal)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_journal.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	box.add_child(UiKit.label("The notice board" if board else "Journal", 22, UiKit.LIT))
	box.add_child(UiKit.label("Stage %d. The world moves on as troubles are settled." % int(v.get("stage", 0)), 15, UiKit.MUTED))
	if board:
		for b in WorldState.board(v):
			var col := UiKit.TEXT if b.state == "open" else (Color("7cc47f") if b.state == "done" else UiKit.BAD)
			box.add_child(UiKit.label("• " + b.line, 16, col))
		for line in WorldState.rescue_lines(v):
			box.add_child(UiKit.label("• " + line, 16, UiKit.LIT))
		var mine: Dictionary = v.get("lost", {}).get(Game.client.name if Game.client else "", {})
		if not mine.is_empty():
			box.add_child(UiKit.label("The lost-property keeper has %d of your things%s." % [int(mine.items),
				" and %d Bol" % int(mine.bol) if int(mine.bol) > 0 else ""], 15, UiKit.LIT))
		box.add_child(UiKit.label("News", 18, UiKit.LIT))
		var news: Array = v.news.slice(maxi(0, v.news.size() - 8))
		news.reverse()
		for line in news:
			box.add_child(UiKit.label(line, 14, UiKit.MUTED))
	else:
		for id in WorldDef.INCIDENTS:
			var inc: Dictionary = v.incidents[id]
			if not inc.known:
				continue
			var def: Dictionary = WorldDef.INCIDENTS[id]
			var state: String = {"open": "", "done": "  (done)", "failed": "  (failed)"}[inc.state]
			box.add_child(UiKit.label(def.title + state, 18, UiKit.LIT if inc.state == "open" else UiKit.MUTED))
			box.add_child(UiKit.label(def.summary, 14, UiKit.MUTED))
			for st in WorldState.steps(v, id):
				box.add_child(UiKit.label(("  ✓ " if st.done else "  ○ ") + st.text, 15, Color("7cc47f") if st.done else UiKit.TEXT))
		var unknown: int = v.incidents.values().filter(func(i): return not i.known).size()
		if unknown > 0:
			box.add_child(UiKit.label("People in town may know of other troubles.", 14, UiKit.MUTED))
		var items: Array = []
		for f in v.flags:
			if String(f).begins_with("has") and v.flags[f]:
				items.append({"hasOil": "Lamp oil", "hasLantern": "Old lantern"}.get(f, f))
		if not items.is_empty():
			box.add_child(UiKit.label("Carrying: " + ", ".join(items), 15, UiKit.LIT))
	box.add_child(UiKit.button("Close (M)", func(): _journal.visible = false))
	_journal.visible = true


# ---------------------------------------------------------------- ending

func show_ending(title: String, text: String, outcomes: Dictionary, _v: Dictionary) -> void:
	await get_tree().create_timer(1.2).timeout
	close_all()
	UiKit.clear(_ending)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_ending.add_child(box)
	box.add_child(UiKit.label("The world has reached an ending", 16, UiKit.MUTED))
	box.add_child(UiKit.label(title, 30, UiKit.LIT))
	box.add_child(UiKit.label(text, 17))
	for id in WorldDef.INCIDENTS:
		var ok: bool = outcomes.get(id) == "done"
		box.add_child(UiKit.label(("✓ " if ok else "✗ ") + WorldDef.INCIDENTS[id].title, 16, Color("7cc47f") if ok else UiKit.BAD))
	box.add_child(UiKit.label("Every world can end differently.", 14, UiKit.MUTED))
	box.add_child(UiKit.button("Begin a new world", func():
		_ending.visible = false
		new_world.emit()))
	_ending.visible = true
	ended.emit()


## Autoplay's hand on open panels.
func autoplay_panels(_controlled: String, _z: Dictionary) -> void:
	if _journal.visible:
		_journal.visible = false
	elif _talk.visible:
		close_talk()


# ---------------------------------------------------------------- party

func refresh_party(z: Dictionary, controlled: String, v: Dictionary = {}) -> void:
	var key := ",".join(z.order) + "|" + controlled
	if key != _roster:
		_roster = key
		UiKit.clear(_party)
		_cards.clear()
		for id in z.order:
			_cards[id] = _make_card(id == controlled)
			_party.add_child(_cards[id].card)
		_purse = UiKit.label("", 15, UiKit.LIT)
		_purse.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_purse.autowrap_mode = TextServer.AUTOWRAP_OFF
		_party.add_child(_purse)
	for id in z.order:
		_update_card(_cards[id], z.creatures[id])
	_purse.text = ""
	if not v.is_empty() and Game.client:
		var me: Dictionary = v.accounts.get(Game.client.name, {})
		_purse.text = "%d Bol banked" % int(me.get("bol", 0))
		if int(me.get("dive", 0)) > 0:
			_purse.text = "CARRYING %d\n%s" % [int(me.dive), _purse.text]
		_purse.add_theme_font_size_override("font_size", 22 if int(me.get("dive", 0)) > 0 else 15)


func _make_card(lit: bool) -> Dictionary:
	var card := PanelContainer.new()
	var style := UiKit.panel_style(0.88)
	if lit:
		style.border_color = UiKit.LIT
		style.set_border_width_all(2)
	card.add_theme_stylebox_override("panel", style)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.custom_minimum_size = Vector2(150, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	card.add_child(box)
	var name := UiKit.label("", 17)
	box.add_child(name)
	var hp := Gauge.new()
	hp.custom_minimum_size.y = 10
	box.add_child(hp)
	var xp := Gauge.new()
	xp.grows = false
	xp.color = UiKit.LIT
	xp.low_at = -1.0
	xp.custom_minimum_size.y = 4
	box.add_child(xp)
	var pow := Gauge.new()
	pow.grows = false
	pow.color = Color("7fa8ff")
	pow.low_at = -1.0
	pow.custom_minimum_size.y = 6
	box.add_child(pow)
	var info := UiKit.label("", 13, UiKit.MUTED)
	box.add_child(info)
	var status := UiKit.label("", 14, UiKit.BAD)
	box.add_child(status)
	return {"card": card, "name": name, "hp": hp, "xp": xp, "pow": pow, "info": info, "status": status}


func _update_card(k: Dictionary, c: Dictionary) -> void:
	var downed: bool = c.state == "downed"
	var s: Dictionary = c.sheet
	k.name.text = "%s  Lv %d%s" % [c.name, Growth.level(s), "  (fallen!)" if downed else ""]
	k.name.add_theme_color_override("font_color", UiKit.BAD if downed else UiKit.TEXT)
	k.hp.set_values(float(c.hp), float(c.hpMax))
	k.xp.set_values(Growth.progress(s), 1.0)
	k.pow.set_values(float(c.get("pow", 0)), float(maxi(1, int(c.get("powMax", 1)))))
	k.info.text = "Life %d/%d · POW %d/%d" % [int(c.hp), int(c.hpMax), int(c.get("pow", 0)), int(c.get("powMax", 0))]
	if int(c.get("rank", 0)) > 0:
		k.info.text += " · ✋%d" % int(c.rank)
	var notes: Array = c.get("status", {}).keys().map(func(x): return WorldDef.STATUSES[x].name)
	k.status.text = ", ".join(notes)
	k.status.visible = k.status.text != ""


# ---------------------------------------------------------------- talk

func open_talk(npc_name: String, speaker_name: String, text: String, choices: Array) -> void:
	UiKit.clear(_talk)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_talk.add_child(box)
	box.add_child(UiKit.label(npc_name, 20, UiKit.LIT))
	box.add_child(UiKit.label(text, 17))
	box.add_child(UiKit.label("%s speaks for the party. (Tab to let someone else talk.)" % speaker_name, 14, UiKit.MUTED))
	for ch in choices:
		box.add_child(UiKit.button(ch.text, func(): talk_chosen.emit(ch.id)))
	box.add_child(UiKit.button("Walk away", close_talk))
	_talk.visible = true


func talk_reply(text: String) -> void:
	if not _talk.visible:
		return
	var box: VBoxContainer = _talk.get_child(0)
	var reply := UiKit.label(text, 16, UiKit.LIT)
	box.add_child(reply)
	box.move_child(reply, 2)


func close_talk() -> void:
	_talk.visible = false
