class_name GodPanel
extends Control
## The god's screen: a map of each Pit floor with players on it, who's
## carrying what, the monsters and the junk, and the miracles chaos pays
## for. Pick a miracle, then click the map (a spot, or a player) to cast it;
## floor-wide ones cast at once. Everything drawn comes from God.view: built
## here from the host's own zones when this console hosts and holds the God
## seat, or sent by the host (godView) when it's a dedicated server's God.

const MAP_TOP := 120.0
const MAP_BOTTOM := 150.0

var floor_id := ""
var aiming := ""  # a miracle waiting for a click on the map
var _header: Label
var _floors: HBoxContainer
var _miracles: HBoxContainer
var _hint: Label
var _font: Font
var _map_rect := Rect2()
var _shown_for := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font = ThemeDB.fallback_font
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.02, 0.05, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_header = UiKit.label("", 26, UiKit.LIT)
	_header.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header.position = Vector2(24, 16)
	add_child(_header)
	_floors = HBoxContainer.new()
	_floors.position = Vector2(24, 62)
	_floors.add_theme_constant_override("separation", 8)
	add_child(_floors)
	_miracles = HBoxContainer.new()
	_miracles.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_miracles.offset_top = -110
	_miracles.offset_bottom = -64
	_miracles.offset_left = 24
	_miracles.offset_right = -24
	_miracles.alignment = BoxContainer.ALIGNMENT_CENTER
	_miracles.add_theme_constant_override("separation", 10)
	add_child(_miracles)
	_hint = UiKit.label("", 16, UiKit.MUTED)
	_hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_hint.offset_top = -56
	_hint.offset_bottom = -30
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_hint)


## This console's own host holds the God seat (a listen host).
func _local() -> bool:
	return Game.host != null and Game.client != null and Game.host.god_cid == Game.LOCAL


func _floors_now() -> Array:
	if _local():
		return Game.host.god_floors()
	return Game.client.god_floors if Game.client else []


## The floor the eye is on, as God.view gives it ({} for none).
func _view() -> Dictionary:
	if _local():
		var z: Dictionary = Game.host.zones.get(floor_id, {})
		return God.view(Game.host.world, z) if not z.is_empty() else {"chaos": God.chaos(Game.host.world)}
	return Game.client.god_view if Game.client else {}


func _chaos() -> int:
	return int(_view().get("chaos", 0))


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and Game.client and not _local():
		if visible:
			Game.client.god_do("watch", {"map": floor_id})
		else:
			Game.client.god_do("close")


func _process(_delta: float) -> void:
	if not visible:
		return
	var floors := _floors_now()
	if floor_id == "" or not floors.has(floor_id):
		var was := floor_id
		floor_id = floors[0] if not floors.is_empty() else ""
		aiming = ""
		if floor_id != was and Game.client and not _local():
			Game.client.god_do("watch", {"map": floor_id})
	var v := _view()
	var key := ",".join(floors) + "|" + floor_id + "|" + aiming + "|" + str(_chaos()) + "|" + str(v.get("why", {})) + "|" + str(v.get("gone", []).size())
	if key != _shown_for:
		_shown_for = key
		_rebuild(floors)
	queue_redraw()


func _see(f: String) -> void:
	floor_id = f
	aiming = ""
	if Game.client and not _local():
		Game.client.god_do("watch", {"map": f})


func _rebuild(floors: Array) -> void:
	_header.text = "THE PIT'S EYE   ·   Chaos %d / %d" % [_chaos(), WorldDef.CHAOS_MAX]
	UiKit.clear(_floors)
	if floors.is_empty():
		_floors.add_child(UiKit.label("Nobody's in the Pit. Chaos comes from their close calls, falls and rescues down there.", 17, UiKit.MUTED))
	for f in floors:
		var b := UiKit.button(WorldDef.MAPS[f].name, func(): _see(f), f != floor_id)
		_floors.add_child(b)
	UiKit.clear(_miracles)
	var why: Dictionary = _view().get("why", {})
	for id in WorldDef.MIRACLES:
		var m: Dictionary = WorldDef.MIRACLES[id]
		var ok: bool = why.get(id, "no") == ""
		var b := UiKit.button("%s  (%d)" % [m.name, int(m.cost)], func(): _pick(id), ok)
		b.tooltip_text = m.detail
		if aiming == id:
			b.modulate = UiKit.LIT
		_miracles.add_child(b)
	if aiming != "":
		_hint.text = "%s: click %s on the map. Right-click to cancel." % [WorldDef.MIRACLES[aiming].name,
			"a player" if WorldDef.MIRACLES[aiming].aim == "player" else "a spot"]
	else:
		_hint.text = "Chaos grows most from drama: close escapes, falls survived, rescues. Pick a miracle. G closes the eye."


func _pick(id: String) -> void:
	if WorldDef.MIRACLES[id].aim == "":
		_cast(id, Vector2.ZERO, "")
	else:
		aiming = "" if aiming == id else id


func _cast(id: String, at: Vector2, target: String) -> void:
	aiming = ""
	if not _local():
		# A remote God asks the host; its answer comes back as godRole.
		Game.client.god_do("cast", {"map": floor_id, "id": id, "x": at.x, "z": at.y, "target": target})
		return
	cast_result(id, Game.host.god_cast(floor_id, id, at, target))


## How a cast went: "" worked, else why not.
func cast_result(id: String, why: String) -> void:
	if why != "":
		Sound.sfx("ui_no")
		_hint.text = why
	else:
		Sound.sfx("bonk" if id in ["wake", "mark", "shake"] else "chime")


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed):
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		aiming = ""
		accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT or aiming == "" or not _map_rect.has_point(event.position):
		return
	accept_event()
	var at := _to_world(event.position)
	if WorldDef.MIRACLES[aiming].aim == "player":
		var best := ""
		var best_d := 2.5
		for p in _view().get("players", []):
			var d: float = Vector2(p.x, p.z).distance_to(at)
			if d < best_d:
				best = p.id
				best_d = d
		if best == "":
			_hint.text = "Click right on a player."
			return
		_cast(aiming, at, best)
	else:
		_cast(aiming, at, "")


# ---------------------------------------------------------------- the map

func _grid() -> Dictionary:
	return _view().get("grid", {})


func _scale() -> float:
	var g := _grid()
	var avail := Vector2(size.x - 48, size.y - MAP_TOP - MAP_BOTTOM)
	return minf(avail.x / (float(g.w) * float(g.tile)), avail.y / (float(g.h) * float(g.tile)))


func _to_screen(p: Vector2) -> Vector2:
	var g := _grid()
	return _map_rect.position + (p - Vector2(g.x0, g.z0)) * _scale()


func _to_world(s: Vector2) -> Vector2:
	var g := _grid()
	return Vector2(g.x0, g.z0) + (s - _map_rect.position) / _scale()


func _draw() -> void:
	var v := _view()
	var g := _grid()
	if g.is_empty():
		return
	var k := _scale()
	var cell := float(g.tile) * k
	var wpx := float(g.w) * cell
	var hpx := float(g.h) * cell
	_map_rect = Rect2(Vector2((size.x - wpx) / 2.0, MAP_TOP + (size.y - MAP_TOP - MAP_BOTTOM - hpx) / 2.0), Vector2(wpx, hpx))
	var gone := {}
	for xy in v.get("gone", []):
		gone[Vector2i(int(xy[0]), int(xy[1]))] = true
	var cracked := {}
	for xy in v.get("cracked", []):
		cracked[Vector2i(int(xy[0]), int(xy[1]))] = true
	for y in int(g.h):
		var row: String = g.rows[y]
		for x in int(g.w):
			if row[x] == FloorGen.OPEN:
				var c := Vector2i(x, y)
				var col := Color("0b0a0e") if gone.has(c) else Color("b5541c") if cracked.has(c) else Color("51466a")
				draw_rect(Rect2(_map_rect.position + Vector2(x, y) * cell, Vector2(cell, cell) + Vector2.ONE * 0.5), col)
	for e in v.get("exits", []):
		var p := _to_screen(Vector2(e.x, e.z))
		draw_circle(p, cell * 0.45, Color("9fd6ff") if e.stairs else Color("ffe2a8"))
		_text(p + Vector2(0, -cell * 0.7), "Down" if e.id == "down" else "Out", 13, Color("cfe8ff"))
	for j in v.get("junk", []):
		var r := int(j.rarity)
		draw_circle(_to_screen(Vector2(j.x, j.z)), 3.0 + 1.5 * maxf(1.0, r), Loot.color({"rarity": r}) if r >= 0 else Color("ffd84a"))
	for m in v.get("monsters", []):
		var p := _to_screen(Vector2(m.x, m.z))
		draw_circle(p, 7.0, Color("ff3b30") if m.hunting else Color("7a2a2a"))
		if m.marked:
			draw_arc(p, 9.0, 0, TAU, 16, Color("ff3b30"), 2.0)
	for q in v.get("players", []):
		var p := _to_screen(Vector2(q.x, q.z))
		draw_circle(p, 8.0, Color("6b6b6b") if q.down else Color("4ea8ff"))
		draw_arc(p, 8.0, 0, TAU, 20, Color.WHITE, 2.0)
		_text(p + Vector2(0, -14), "%s%s" % [q.name, "  (%d)" % int(q.carry) if int(q.carry) > 0 else ""],
			14, Color.WHITE if not q.down else Color("9b9b9b"))
	if int(v.get("crumble_in", -1)) >= 0:
		_text(Vector2(_map_rect.get_center().x, _map_rect.position.y - 14), "CRUMBLING · next wave in %d" % int(v.crumble_in), 22, UiKit.BAD)
	if aiming != "" and _map_rect.has_point(get_local_mouse_position()):
		draw_arc(get_local_mouse_position(), 14.0, 0, TAU, 24, UiKit.LIT, 2.0)


func _text(center: Vector2, text: String, fs: int, color: Color) -> void:
	var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(_font, center + Vector2(-w / 2.0, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color.BLACK)
	draw_string(_font, center + Vector2(-w / 2.0, fs * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
