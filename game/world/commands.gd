class_name Commands
extends Node
## One button. The act button (E, or a tap on something) does the obvious
## thing for whatever is in front of you:
## - a fallen friend: help them up;
## - a friend: hold hands, take an offered hand, or let go;
## - a person: talk; a thing: use it (a pack, the board, a door);
## - a monster: nothing. You can't fight. Run!
## With nothing in front of you it opens your own small ring (let go,
## journal, chat, options). Everything becomes an ordinary host request.

## How close a friend must be for the act button to pick them.
const FRIEND_REACH := 2.6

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


## What the act button would pick right now: {id, kind} or {} for nothing.
## kind: thing (a person or thing to use), down (a fallen friend),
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
	var best = null
	for id in z.order:
		var q: Dictionary = z.creatures[id]
		if id != me.id and q.state != "downed" and me.pos.distance_to(q.pos) <= FRIEND_REACH \
				and (best == null or me.pos.distance_to(q.pos) < me.pos.distance_to(best.pos)):
			best = q
	if best != null:
		return {"id": best.id, "kind": "friend"}
	return {}


## The act button.
func act() -> void:
	var me := _me()
	if me.is_empty() or _menus().is_open():
		return
	var t := target()
	if t.is_empty():
		open_ring()
	else:
		act_on(t.id)


## Acting on someone or something: one press, the obvious thing.
func act_on(id: String) -> void:
	var t: Dictionary = Game.zone.creatures.get(id, {})
	if t.is_empty():
		return
	if t.kind == "quester":
		var me := _me()
		if t.state == "downed":
			_send({"type": "interact", "target": id})
		elif WorldState.chain_of(Game.zone.world, me.id).has(id):
			_send({"type": "unlink"})
		else:
			_send({"type": "link", "target": id})
		return
	if t.kind == "monster":
		world.hud.toast("You can't fight it. Run!")
		return
	var it := Zone.interactable(Game.zone, _me())
	if it.get("id", "") == id and not it.ok:
		world.hud.toast(it.prompt)
		return
	_send({"type": "interact", "target": id})


## Your own ring: the few things that aren't about what's in front of you.
func open_ring() -> void:
	var me := _me()
	if me.is_empty() or _menus().is_open():
		return
	var entries: Array = []
	if not WorldState.chain_of(Game.zone.world, me.id).is_empty():
		entries.append({"id": "unlink", "label": "Let go", "glyph": "✋", "detail": "Holding hands with %d" % int(me.get("rank", 0))})
	if String(me.id).get_file().begins_with("hire"):
		entries.append({"id": "dismiss", "label": "Send home", "glyph": "⌂", "detail": "%s leaves the party" % me.name})
	entries += [
		{"id": "journal", "label": "Storybook", "glyph": "✎"},
		{"id": "chat", "label": "Chat", "glyph": "…"},
		{"id": "options", "label": "Options", "glyph": "⚙"},
	]
	var ring := RingMenu.make(me.name, entries, _anchor())
	ring.chosen.connect(_ring_chosen)
	_menus().push(ring)


func _ring_chosen(id: String) -> void:
	match id:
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
		"dismiss":
			_send({"type": "dismiss"})


func _send(req: Dictionary) -> void:
	_menus().clear()
	Game.request(world.controlled, req)
