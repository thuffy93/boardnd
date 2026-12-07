class_name Commands
extends Node
## Everything you do in the world goes through Homeland's ring menus, built
## on the HUD's MenuStack:
## - the act button (E, a tap on something) talks to a person, or opens a
##   ring around whatever else is in front of you: a thing, a foe, a friend. With nothing there,
##   it opens your own ring (backpack, techniques, gear, status...).
## - in a fight, the fight ring stays up around you for as long as the fight
##   lasts. When a blow winds up at you it swings to Guard by itself, so the
##   same confirm press is your parry.
## Everything chosen becomes an ordinary request to the host.

## How close a foe or a friend must be for the act button to pick them.
const FOE_REACH := 7.0
const FRIEND_REACH := 2.6

var world: Node
var _fight_ring: RingMenu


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


# ---------------------------------------------------------------- what's in front of you

## What the act button would pick right now: {id, kind} or {} for nothing.
## kind: thing (a person or thing to use), down (a fallen friend), foe,
## obstacle, friend.
func target() -> Dictionary:
	var z: Dictionary = Game.zone
	var me := _me()
	if z.is_empty() or me.is_empty():
		return {}
	var it := Zone.interactable(z, me)
	if not it.is_empty():
		var t: Dictionary = z.creatures[it.id]
		if t.kind == "quester":
			return {"id": it.id, "kind": "down"}
		return {"id": it.id, "kind": "obstacle" if t.thing.kind == "obstacle" else "thing"}
	# Monsters aren't fought, only run from: never a target.
	var best = null
	for id in z.order:
		var q: Dictionary = z.creatures[id]
		if id != me.id and q.state != "downed" and me.pos.distance_to(q.pos) <= FRIEND_REACH \
				and (best == null or me.pos.distance_to(q.pos) < me.pos.distance_to(best.pos)):
			best = q
	if best != null:
		return {"id": best.id, "kind": "friend"}
	return {}


## The act button: a ring for what's in front of you, or your own ring.
func act() -> void:
	var me := _me()
	if me.is_empty() or _menus().is_open():
		return
	if Zone.bound(me):
		fight_ring()
		return
	var t := target()
	if t.is_empty():
		open_ring()
	else:
		act_on(t.id)


## Acting on someone or something: people you just talk to; everything
## else opens its ring.
func act_on(id: String) -> void:
	var t: Dictionary = Game.zone.creatures.get(id, {})
	# A friend: one press does the obvious thing (help up, take or let go
	# of a hand). No ring: the game is one button.
	if t.get("kind", "") == "quester":
		var me := _me()
		if t.state == "downed":
			_send({"type": "interact", "target": id})
		elif WorldState.chain_of(Game.zone.world, me.id).has(id):
			_send({"type": "unlink"})
		else:
			_send({"type": "link", "target": id})
		return
	if t.get("kind", "") == "monster":
		world.hud.toast("You can't fight it. Run!")
		return
	if t.has("thing") and t.kind != "monster" and t.thing.kind == "npc":
		var it := Zone.interactable(Game.zone, _me())
		if it.get("id", "") == id and not it.ok:
			world.hud.toast(it.prompt)
		else:
			Game.request(world.controlled, {"type": "interact", "target": id})
		return
	target_ring(id)


## The ring around someone or something. Its commands depend on what it is.
func target_ring(id: String) -> void:
	var z: Dictionary = Game.zone
	var me := _me()
	var t: Dictionary = z.creatures.get(id, {})
	if t.is_empty() or me.is_empty():
		return
	var entries: Array = []
	var title: String = t.name
	if t.kind == "quester" and t.state == "downed":
		entries.append({"id": "up", "label": "Help up", "glyph": "✋", "detail": "Costs %s some Exp" % t.name})
		var raise := _support_techs(me, "revive_at")
		entries.append({"id": "tech", "label": "Technique", "glyph": "✦", "enabled": not raise.is_empty(),
			"detail": "POW %d / %d" % [int(me.pow), int(me.powMax)]})
		entries.append({"id": "item", "label": "Item", "glyph": "◆", "enabled": not _items_for(me, "revive").is_empty()})
	elif t.kind == "quester":
		var together: bool = WorldState.chain_of(Game.zone.world, me.id).has(id)
		if together:
			entries.append({"id": "unlink", "label": "Let go", "glyph": "✋", "detail": "Walk on your own again"})
		else:
			var offered: bool = t.get("offer", "") == me.id
			entries.append({"id": "link", "label": "Take hand" if offered else "Join hands", "glyph": "✋",
				"detail": ("%s is holding out a hand" % t.name) if offered else (
					"Stronger together; swings cost POW" if t.owner == me.owner else "Hold out a hand to %s" % t.name)})
		entries.append({"id": "give", "label": "Give", "glyph": "➜", "enabled": not Items.bag(me.sheet).is_empty()})
		entries.append({"id": "tech", "label": "Technique", "glyph": "✦", "enabled": not _support_techs(me, "heal_at").is_empty(),
			"detail": "POW %d / %d" % [int(me.pow), int(me.powMax)]})
		entries.append({"id": "item", "label": "Item", "glyph": "◆", "enabled": not _items_for(me, "heal").is_empty()})
		if Game.mine.has(id):
			entries.append({"id": "lead", "label": "Lead", "glyph": "⚑", "detail": "Take control of %s" % t.name})
	elif t.kind == "monster":
		entries.append({"id": "fight", "label": "Fight", "glyph": "⚔"})
		entries.append({"id": "look", "label": "Look", "glyph": "◉", "detail": _read_monster(t)})
	elif t.has("thing"):
		var it := Zone.interactable(z, me)
		match t.thing.kind:
			"npc":
				entries.append({"id": "use", "label": "Talk", "glyph": "…", "enabled": it.get("ok", false)})
			"obstacle":
				entries.append({"id": "break", "label": "Break", "glyph": "⚔", "detail": t.thing.get("prompt", "")})
			_:
				var ok: bool = it.get("id", "") == id and it.get("ok", false)
				var verb: String = String(t.thing.get("prompt", "Use")).trim_prefix("E").strip_edges()
				entries.append({"id": "use", "label": _verb(t.thing), "glyph": "✋", "enabled": ok,
					"detail": verb if ok else it.get("prompt", "Not from here.")})
				entries.append({"id": "look", "label": "Look", "glyph": "◉", "detail": t.thing.get("look", t.name)})
	var ring := RingMenu.make(title, entries, _node(id))
	ring.chosen.connect(func(what: String): _target_chosen(id, what))
	_menus().push(ring)


func _verb(thing: Dictionary) -> String:
	match String(thing.get("action", "")):
		"rest":
			return "Rest"
		"board":
			return "Read"
		"warp":
			return "Travel"
		"loot":
			return "Search"
	return "Use"


## A plain reading of what a monster is doing (its movement mode).
func _read_monster(m: Dictionary) -> String:
	var life := float(m.hp) / maxf(1.0, float(m.hpMax))
	var shape := "unhurt" if life > 0.9 else ("hurt" if life > 0.4 else "badly hurt")
	var doing := {
		"lurk": "It lies still... for now.",
		"wander": "It's wandering about.",
		"watch": "It's watching you, keeping its distance.",
		"run": "It's skittish. It'll bolt if you come close.",
		"return": "It's heading home.",
		"fight": "It's after you!",
	}
	return "%s  (%s)" % [doing.get(m.mode, ""), shape]


func _target_chosen(id: String, what: String) -> void:
	var me := _me()
	match what:
		"use", "up":
			_send({"type": "interact", "target": id})
		"fight", "break":
			_menus().clear()
			world.engage = id
		"look":
			pass  # the detail line under the ring says it
		"lead":
			_menus().clear()
			world._set_controlled(id)
		"link":
			_send({"type": "link", "target": id})
		"unlink":
			_send({"type": "unlink"})
		"give":
			_open_bag_for(func(item): _send({"type": "give", "item": item, "to": id}), "Give %s what?" % Game.zone.creatures[id].name)
		"tech":
			var want := "revive_at" if Game.zone.creatures[id].state == "downed" else "heal_at"
			_tech_ring(_support_techs(me, want), id)
		"item":
			var want := "revive" if Game.zone.creatures[id].state == "downed" else "heal"
			_item_pick_ring(_items_for(me, want), id)


func _node(id: String) -> Node3D:
	var n = world._node_of(id)
	return n if n is Node3D else _anchor()


# ---------------------------------------------------------------- the fight ring

## The ring that stays up around you through a fight.
func fight_ring() -> void:
	if is_instance_valid(_fight_ring) and _menus().menus.has(_fight_ring):
		return
	_menus().clear()
	var me := _me()
	_fight_ring = RingMenu.make(me.get("name", ""), _fight_entries(), _anchor())
	_fight_ring.sticky = true
	_fight_ring.live = _fight_entries
	_fight_ring.chosen.connect(_fight_chosen)
	_menus().push(_fight_ring)


func fight_ring_open() -> bool:
	return is_instance_valid(_fight_ring) and _menus().menus.has(_fight_ring)


func close_fight_ring() -> void:
	if fight_ring_open():
		_menus().clear()
	_fight_ring = null


## Called every frame in a fight: a blow winding up at you swings the ring
## to Guard; when it's past, the ring swings back.
func update_fight_ring() -> void:
	if not fight_ring_open():
		return
	var me := _me()
	_fight_ring.anchor = _anchor()
	_fight_ring.title = me.get("name", "")
	if _menus().top() != _fight_ring:
		return
	if me.get("state", "") == "brace":
		_fight_ring.focus("guard", true)
	elif _fight_ring.holding_focus():
		_fight_ring.drop_focus()


func _fight_entries() -> Array:
	var me := _me()
	if me.is_empty():
		return []
	var acting := Zone.can_act(me)
	var combo: bool = me.state == "act" and me.act.has("beat") and not me.act.get("pressed", false)
	var foe: Dictionary = Game.zone.creatures.get(me.get("foe", ""), {})
	var entries: Array = [
		{"id": "attack", "label": "Attack" if not combo else "Attack again!", "glyph": "⚔", "enabled": acting or combo,
			"detail": "%s  ·  Life %d / %d" % [foe.get("name", ""), int(foe.get("hp", 0)), int(foe.get("hpMax", 0))] if not foe.is_empty() else ""},
		{"id": "techniques", "label": "Technique", "glyph": "✦", "enabled": acting and not me.get("techs", []).is_empty(),
			"detail": "POW %d / %d" % [int(me.pow), int(me.powMax)]},
		{"id": "guard", "label": "Guard" if me.state != "brace" else "Guard now!", "glyph": "⛨",
			"enabled": acting or me.state == "brace",
			"detail": "Press as the ring at your feet turns gold" if me.state == "brace" else "Brace for the next blow"},
		{"id": "items", "label": "Item", "glyph": "◆", "enabled": acting and not _usable(me).is_empty()},
	]
	var it := Zone.interactable(Game.zone, me)
	if not it.is_empty() and Game.zone.creatures[it.id].kind == "quester":
		entries.append({"id": "up", "label": "Help up", "glyph": "✋", "enabled": acting,
			"detail": Game.zone.creatures[it.id].name})
	entries.append({"id": "flee", "label": "Flee", "glyph": "➜", "enabled": acting})
	return entries


func _fight_chosen(id: String) -> void:
	var me := _me()
	match id:
		"attack", "guard", "flee":
			Game.request(world.controlled, {"type": id})
		"techniques":
			_tech_ring(me.get("techs", []), "")
		"items":
			_item_pick_ring(_usable(me), "")
		"up":
			var it := Zone.interactable(Game.zone, me)
			if not it.is_empty():
				Game.request(world.controlled, {"type": "interact", "target": it.id})


# ---------------------------------------------------------------- your own ring

func open_ring() -> void:
	var me := _me()
	if me.is_empty() or _menus().is_open():
		return
	if Zone.bound(me):
		fight_ring()
		return
	var entries: Array = [
		{"id": "items", "label": "Backpack", "glyph": "◆", "detail": "%d / %d" % [Items.bag(me.sheet).size(), WorldDef.BAG_SIZE]},
		{"id": "techniques", "label": "Technique", "glyph": "✦",
			"enabled": not me.get("techs", []).is_empty(), "detail": "POW %d / %d" % [int(me.pow), int(me.powMax)]},
		{"id": "gear", "label": "Gear", "glyph": "⛨"},
		{"id": "status", "label": "Status", "glyph": "♥"},
	]
	if not WorldState.chain_of(Game.zone.world, me.id).is_empty():
		entries.append({"id": "unlink", "label": "Let go", "glyph": "✋", "detail": "Holding hands with %d" % int(me.get("rank", 0))})
	entries += [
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
		"techniques":
			_tech_ring(me.get("techs", []), "")
		"items":
			_open_bag(false)
		"gear":
			_open_gear()
		"status":
			_open_status()
		"journal":
			_menus().clear()
			world.hud.toggle_journal(Game.story)
		"chat":
			_menus().clear()
			world.hud.open_chat()
		"options":
			_menus().push(OptionsMenu.new())
		"unlink":
			_send({"type": "unlink"})


# ---------------------------------------------------------------- techniques & items as rings

## Techniques this character knows with a given support flag.
func _support_techs(me: Dictionary, flag: String) -> Array:
	return me.get("techs", []).filter(func(t): return WorldDef.TECHNIQUES[t].has(flag))


## Items to use on a friend: "revive" ones for the fallen, the rest
## (Life, POW, cures) for the standing.
func _items_for(me: Dictionary, what: String) -> Array:
	return _usable(me).filter(func(i): return Items.def(i).has("revive") == (what == "revive"))


func _tech_text(d: Dictionary) -> String:
	var what := "Heals an ally" if d.has("heal_at") else ("Revives a fallen ally" if d.has("revive_at") else "")
	if what == "":
		what = ("Spell" if d.get("spell", false) else "Attack") + (", hits all nearby" if d.has("area") else "") \
			+ (", may inflict %s" % WorldDef.STATUSES[d.status].name.to_lower() if d.has("status") else "")
	return "%d POW  ·  %s" % [int(d.pow), what]


## Homeland's technique ring: what this character knows, and its POW cost.
## `on` aims a support technique at someone; otherwise it finds its own mark.
func _tech_ring(techs: Array, on: String) -> void:
	var me := _me()
	var entries: Array = []
	for t in techs:
		var d: Dictionary = WorldDef.TECHNIQUES[t]
		entries.append({"id": t, "label": d.name, "glyph": String(d.name).left(1), "detail": _tech_text(d),
			"enabled": int(me.pow) >= int(d.pow) and (Zone.can_act(me))})
	var ring := RingMenu.make("Techniques", entries, _node(on) if on != "" else _anchor())
	ring.chosen.connect(func(t): _send({"type": "technique", "tech": t, "target": on}))
	_menus().push(ring)


## A ring of items to use, on `on` (or on yourself / whoever needs it).
func _item_pick_ring(items: Array, on: String) -> void:
	var entries: Array = []
	var seen := {}
	for i in items:
		if seen.has(i):
			continue
		seen[i] = true
		var d := Items.def(i)
		var n: int = items.count(i)
		entries.append({"id": i, "label": d.get("name", i) + (" ×%d" % n if n > 1 else ""), "glyph": String(d.get("name", i)).left(1),
			"detail": d.get("text", "")})
	var ring := RingMenu.make("Items", entries, _node(on) if on != "" else _anchor())
	ring.chosen.connect(func(item): _item_action(item, "use", on))
	_menus().push(ring)


# ---------------------------------------------------------------- backpack

func _stat_text(change: Dictionary) -> String:
	var names := {"life": "max Life", "pow": "max POW", "power": "Power", "speed": "Speed", "wisdom": "Wisdom",
		"def": "defence", "parry": "parry window", "exp": "Exp"}
	var parts: Array = []
	for k in change:
		var d: float = change[k]
		if k in ["parry", "exp"]:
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


func _item_action(item: String, what: String, on := "") -> void:
	var me := _me()
	match what:
		"use":
			if on != "":
				_send({"type": "use_item", "item": item, "target": on})
				return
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


## Who to use something on: a ring of names around you.
func _pick_quester(title: String, who: Array, then: Callable) -> void:
	var entries: Array = []
	for q in who:
		entries.append({"id": q.id, "label": q.name, "glyph": String(q.name).left(1),
			"detail": "Life %d / %d" % [int(q.hp), int(q.hpMax)]})
	var ring := RingMenu.make(title, entries, _anchor())
	ring.chosen.connect(func(qid): then.call(qid))
	_menus().push(ring)


## The backpack, to choose something to hand over.
func _open_bag_for(then: Callable, title: String) -> void:
	var me := _me()
	var rows: Array = []
	for i in Items.bag(me.sheet).size():
		var id: String = Items.bag(me.sheet)[i]
		rows.append({"id": "%d:%s" % [i, id], "label": Items.def(id).get("name", id), "detail": Items.def(id).get("text", "")})
	var list := ListMenu.make(title, rows)
	list.chosen.connect(func(row_id: String): then.call(row_id.get_slice(":", 1)))
	_menus().push(list)


## Sends a request and closes the menus, back down to the fight ring if
## there is one.
func _send(req: Dictionary) -> void:
	while _menus().is_open() and _menus().top() != _fight_ring:
		_menus().pop()
	Game.request(world.controlled, req)


# ---------------------------------------------------------------- gear & status

func _open_gear() -> void:
	var me := _me()
	var rows: Array = []
	for slot in WorldDef.SLOTS:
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
	var next := "max level" if lv >= WorldDef.LEVEL_MAX else "%d to level %d" % [Growth.exp_for(s, lv + 1) - Growth.exp_of(s), lv + 1]
	var rows: Array = [
		{"id": "a", "label": "Level %d  ·  %d Exp (%s)" % [lv, Growth.exp_of(s), next]},
		{"id": "b", "label": "Life %d / %d" % [int(me.hp), int(me.hpMax)]},
		{"id": "c", "label": "POW %d / %d" % [int(me.pow), int(me.powMax)]},
		{"id": "d", "label": "Power %d (hits for %d-%d)  ·  Wisdom %d" % [int(me.power), int(me.dmg[0]), int(me.dmg[1]), int(me.wisdom)]},
		{"id": "e", "label": "Speed %d  ·  Defence %d" % [int(me.spd), int(me.def)]},
		{"id": "f", "label": "%s  ·  Techniques: %s" % [Growth.class_def(s).name,
			", ".join(me.get("techs", []).map(func(t): return WorldDef.TECHNIQUES[t].name))]},
	]
	if String(me.id).get_file().begins_with("hire"):
		rows.append({"id": "dismiss", "label": "Dismiss %s from the party" % me.name, "enabled": not Zone.bound(me)})
	var list := ListMenu.make(me.name, rows)
	list.chosen.connect(func(id):
		if id == "dismiss":
			_send({"type": "dismiss"}))
	_menus().push(list)
