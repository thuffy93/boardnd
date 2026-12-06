class_name Commands
extends Node
## The command menus (Homeland's ring menus and backpack), built on the
## HUD's MenuStack. R (or a right click) opens the ring around the Quester
## you control: fight commands when you're in a fight, otherwise the field
## ring. Everything chosen becomes an ordinary request to the host.

var world: Node


static func make(w: Node) -> Commands:
	var c := Commands.new()
	c.world = w
	return c


func _me() -> Dictionary:
	return Game.zone.creatures.get(world.controlled, {})


func _menus() -> MenuStack:
	return world.hud.menus


func _anchor() -> Node3D:
	return world.walkers.get(world.controlled)


func open_ring() -> void:
	var me := _me()
	if me.is_empty() or _menus().is_open():
		return
	var entries: Array
	if Zone.bound(me):
		var tech := Zone.technique(me)
		entries = [
			{"id": "attack", "label": "Attack", "glyph": "⚔"},
			{"id": "technique", "label": tech.get("name", "Technique"), "glyph": "✦",
				"enabled": not tech.is_empty() and int(me.wild) > 0, "detail": "Costs 1 Wild (%d left)" % int(me.wild)},
			{"id": "guard", "label": "Guard", "glyph": "⛨"},
			{"id": "items", "label": "Item", "glyph": "◆", "enabled": _usable(me).size() > 0},
			{"id": "flee", "label": "Flee", "glyph": "➜"},
		]
	else:
		entries = [
			{"id": "items", "label": "Backpack", "glyph": "◆", "detail": "%d / %d" % [Items.bag(me.sheet).size(), ValeDef.BAG_SIZE]},
			{"id": "gear", "label": "Gear", "glyph": "⛨"},
			{"id": "status", "label": "Status", "glyph": "♥"},
			{"id": "journal", "label": "Journal", "glyph": "✎"},
			{"id": "chat", "label": "Chat", "glyph": "…"},
			{"id": "options", "label": "Options", "glyph": "⚙"},
		]
	var ring := RingMenu.make(me.name, entries, _anchor())
	ring.chosen.connect(_ring_chosen)
	_menus().push(ring)


func _usable(me: Dictionary) -> Array:
	return Items.bag(me.sheet).filter(func(i): return Items.def(i).get("kind", "") == "use")


func _ring_chosen(id: String) -> void:
	var me := _me()
	match id:
		"attack", "technique", "guard", "flee":
			_menus().clear()
			Game.request(world.controlled, {"type": id})
		"items":
			_open_bag(Zone.bound(me))
		"gear":
			_open_gear()
		"status":
			_open_status()
		"journal":
			_menus().clear()
			world.hud.toggle_journal(Game.vale)
		"chat":
			_menus().clear()
			world.hud.open_chat()
		"options":
			_menus().push(OptionsMenu.new())


# ---------------------------------------------------------------- backpack

func _stat_text(change: Dictionary) -> String:
	var names := {"atk": "attack", "dmg": "damage", "def": "defence", "spd": "speed", "life": "max health",
		"parry": "parry window", "exp": "Exp", "shelter": "weather"}
	var parts: Array = []
	for k in change:
		var d: float = change[k]
		if k in ["parry", "exp", "shelter"]:
			parts.append("%s ×%.1f" % [names[k], 1.0 + d])
		else:
			parts.append("%+d %s" % [int(d), names[k]])
	return "Wearing it: " + ", ".join(parts) if not parts.is_empty() else ""


func _open_bag(fighting: bool) -> void:
	var me := _me()
	var rows: Array = []
	for i in Items.bag(me.sheet).size():
		var id: String = Items.bag(me.sheet)[i]
		var it := Items.def(id)
		var detail: String = it.get("text", "")
		var change := _stat_text(Items.change(me.sheet, id))
		if change != "":
			detail += "\n" + change
		rows.append({"id": "%d:%s" % [i, id], "label": it.get("name", id), "detail": detail,
			"enabled": not fighting or it.get("kind", "") == "use"})
	var list := ListMenu.make("%s's backpack" % me.name, rows)
	list.chosen.connect(func(row_id: String): _item_ring(row_id.get_slice(":", 1), fighting))
	_menus().push(list)


func _item_ring(item: String, fighting: bool) -> void:
	var me := _me()
	var it := Items.def(item)
	var entries: Array = []
	if it.get("kind", "") == "use":
		entries.append({"id": "use", "label": "Use", "glyph": "✚"})
	if Items.is_wearable(item):
		entries.append({"id": "equip", "label": "Equip", "glyph": "⛨", "enabled": not fighting})
	if not fighting:
		entries.append({"id": "give", "label": "Give", "glyph": "➜", "enabled": not _near(me, Zone.GIVE_RANGE, false).is_empty()})
		if it.get("kind", "") != "valuable":
			entries.append({"id": "drop", "label": "Throw away", "glyph": "✕"})
	var ring := RingMenu.make(it.get("name", item), entries, _anchor())
	ring.chosen.connect(func(what: String): _item_action(item, what))
	_menus().push(ring)


func _near(me: Dictionary, reach: float, include_self: bool) -> Array:
	var z: Dictionary = Game.zone
	var out: Array = []
	for id in z.order:
		var q: Dictionary = z.creatures[id]
		if q.kind != "quester" or q.state == "downed" or (q.id == me.id and not include_self):
			continue
		if me.pos.distance_to(q.pos) <= reach:
			out.append(q)
	return out


func _item_action(item: String, what: String) -> void:
	var me := _me()
	match what:
		"use":
			var who := _near(me, 4.0, true)
			if who.size() <= 1:
				_send({"type": "use_item", "item": item, "target": me.id})
				return
			_pick_quester("Use on whom?", who, func(qid): _send({"type": "use_item", "item": item, "target": qid}))
		"equip":
			_send({"type": "equip", "item": item})
		"drop":
			_send({"type": "drop", "item": item})
		"give":
			_pick_quester("Give to whom?", _near(me, Zone.GIVE_RANGE, false), func(qid): _send({"type": "give", "item": item, "to": qid}))


func _pick_quester(title: String, who: Array, then: Callable) -> void:
	var rows: Array = []
	for q in who:
		rows.append({"id": q.id, "label": "%s  (%d/%d)" % [q.name, int(q.hp), int(q.hpMax)]})
	var list := ListMenu.make(title, rows)
	list.chosen.connect(func(qid): then.call(qid))
	_menus().push(list)


func _send(req: Dictionary) -> void:
	_menus().clear()
	Game.request(world.controlled, req)


# ---------------------------------------------------------------- gear & status

func _open_gear() -> void:
	var me := _me()
	var rows: Array = []
	for slot in ValeDef.SLOTS:
		var id: String = Items.gear(me.sheet).get(slot, "")
		var it := Items.def(id)
		rows.append({"id": slot, "label": "%s:  %s" % [slot.capitalize(), it.get("name", "—")],
			"detail": it.get("text", "Nothing worn. Equip something from the backpack."), "enabled": id != ""})
	var list := ListMenu.make("%s's gear (choose to take off)" % me.name, rows)
	list.chosen.connect(func(slot): _send({"type": "unequip", "slot": slot}))
	_menus().push(list)


func _open_status() -> void:
	var me := _me()
	var s: Dictionary = me.sheet
	var lv := Growth.level(s)
	var next := "max level" if lv >= ValeDef.LEVEL_MAX else "%d to level %d" % [Growth.exp_for(s, lv + 1) - Growth.exp_of(s), lv + 1]
	var rows: Array = [
		{"id": "a", "label": "Level %d  ·  %d Exp (%s)" % [lv, Growth.exp_of(s), next]},
		{"id": "b", "label": "Life %d / %d" % [int(me.hp), int(me.hpMax)]},
		{"id": "c", "label": "Attack %d  ·  Damage %d-%d" % [int(me.atk), int(me.dmg[0]), int(me.dmg[1])]},
		{"id": "d", "label": "Defence %d  ·  Speed %d" % [int(me.def), int(me.spd)]},
		{"id": "e", "label": "Wild %d / %d" % [int(me.wild), int(me.wildMax)]},
	]
	_menus().push(ListMenu.make(me.name, rows))
