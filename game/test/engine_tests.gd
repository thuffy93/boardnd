class_name EngineTests
extends RefCounted
## Headless checks for the engine pieces modelled on Homeland: scenes,
## items and gear, growth, held travel events, menus and key repeat, the
## sound pool, and balloon markup.

var _check: Callable


func run(check: Callable) -> void:
	_check = check
	_scenes_lock_their_player_and_page_on()
	_scenes_skip_but_the_story_happens()
	_scenes_time_out()
	_bags_and_gear()
	_gear_changes_how_you_play()
	_items_in_and_out_of_a_fight()
	_giving_selling_and_loot()
	_growth_tables()
	_exp_from_foes_and_incidents()
	_travel_holds_the_new_places_news()
	_key_repeat()
	_menu_stack()
	_ring_menus()
	_sound_merging()
	_balloon_markup()
	_smoothing()
	_floating_text()
	_settings()


func _world() -> Dictionary:
	return WorldState.create(1, ZoneTests.party())


func _open(v: Dictionary, map: String, keep_scenes := false) -> Dictionary:
	var z := Zone.create(v, map, 1)
	Zone.enter(z, v.accounts.host.sheets, "host")
	if not keep_scenes:
		z.scenes.clear()
	return z


func _ticks(z: Dictionary, n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append_array(Zone.tick(z))
	return out


func _has(events: Array, t: String, extra := {}) -> bool:
	for e in events:
		if e.t != t:
			continue
		var ok := true
		for k in extra:
			if e.get(k) != extra[k]:
				ok = false
		if ok:
			return true
	return false


func _bag(z: Dictionary, id: String) -> Array:
	return Items.bag(z.creatures[id].sheet)


# ---------------------------------------------------------------- scenes

func _scenes_lock_their_player_and_page_on() -> void:
	var v := _world()
	var z := Zone.create(v, "town", 1)
	var ev := Zone.enter(z, v.accounts.host.sheets, "host")
	_check.call(_has(ev, "sceneStart", {"owner": "host", "scene": "welcome"}), "arriving in town the first time starts a scene")
	_check.call(_has(ev, "say", {"id": "elder", "scene": "host"}) and _has(ev, "camera", {"owner": "host"}), "it points the camera and the elder speaks")
	_check.call(Zone.request(z, "f", {"type": "attack"}).is_empty() and Scene.running(z, "host"), "your characters can't act during your scene")
	_check.call(Zone.request(z, "f", {"type": "page"}).is_empty(), "a page right away is ignored (debounce)")
	_ticks(z, Scene.PAGE_DEBOUNCE)
	ev = Zone.request(z, "f", {"type": "page"})
	_check.call(_has(ev, "say", {"id": "elder"}) or _has(ev, "camera"), "a page moves the scene on")
	var guard := 0
	while Scene.running(z, "host") and guard < 40:
		_ticks(z, 40)
		Zone.request(z, "f", {"type": "page"})
		guard += 1
	_check.call(not Scene.running(z, "host"), "paging through, the scene ends")
	_check.call(_bag(z, "f").has("salve"), "and its effects happen (the elder gives a salve)")
	Zone.leave(z, "host")
	ev = Zone.enter(z, v.accounts.host.sheets, "host")
	_check.call(not _has(ev, "sceneStart"), "a once-only scene doesn't play again")
	# '$lead' is the character who set the scene off.
	var a := _open(_world(), "altar", true)
	WorldState.set_flag(a.world, "hasOil")
	a.creatures.s.pos = a.creatures.altarstone.pos + Vector2(0, 1.5)
	Zone.request(a, "s", {"type": "interact", "target": "altarstone"})
	ev = _ticks(a, 60 + 120)
	_check.call(_has(ev, "say", {"id": "s"}), "'$lead' is the one who set the scene off")


func _scenes_skip_but_the_story_happens() -> void:
	var v := _world()
	var z := Zone.create(v, "town", 1)
	Zone.enter(z, v.accounts.host.sheets, "host")
	var ev := Zone.request(z, "s", {"type": "skip"})
	_check.call(_has(ev, "sceneEnd", {"owner": "host"}) and not _has(ev, "say"), "skipping ends the scene without the talk")
	_check.call(_bag(z, "f").has("salve"), "but the salve is still given")
	_check.call(_has(ev, "camera", {"reset": true}), "and the camera comes home")


func _scenes_time_out() -> void:
	var v := _world()
	var z := Zone.create(v, "town", 1)
	Zone.enter(z, v.accounts.host.sheets, "host")
	var ev := _ticks(z, Scene.PAGE_TIMEOUT * 5 + 300)
	_check.call(not Scene.running(z, "host") and _has(ev, "sceneEnd"), "an unanswered page moves on by itself (30 s per page)")


# ---------------------------------------------------------------- items

func _bags_and_gear() -> void:
	var s: Dictionary = ZoneTests.party()[0]
	_check.call(Items.add(s, "club") and Items.equip(s, "club"), "wear a club from the bag")
	_check.call(Items.gear(s).weapon == "club" and not Items.bag(s).has("club"), "it moves from bag to hand")
	Items.add(s, "blade")
	_check.call(Items.change(s, "blade") == {"power": 2.0}, "the gear screen shows what a swap would change")
	Items.equip(s, "blade")
	_check.call(Items.gear(s).weapon == "blade" and Items.bag(s).has("club"), "swapping puts the old one back in the bag")
	for i in WorldDef.BAG_SIZE:
		Items.add(s, "salve")
	_check.call(Items.bag(s).size() == WorldDef.BAG_SIZE and not Items.add(s, "salve"), "a bag holds %d things" % WorldDef.BAG_SIZE)
	_check.call(not Items.unequip(s, "weapon"), "you can't take something off into a full bag")


func _gear_changes_how_you_play() -> void:
	var v := _world()
	var z := _open(v, "hills")
	var b: Dictionary = z.creatures.f
	var hp0: int = b.hpMax
	Items.add(b.sheet, "lifestone")
	Zone.request(z, "f", {"type": "equip", "item": "lifestone"})
	_check.call(int(b.hpMax) == hp0 + 15 and int(b.hp) == int(b.hpMax), "a life stone adds max Life, and Life with it")
	var w0 := Zone.parry_window(b)
	Items.add(b.sheet, "buckler")
	Zone.request(z, "f", {"type": "equip", "item": "buckler"})
	_check.call(Zone.parry_window(b) == w0 * 2, "a buckler doubles the parry window (%d -> %d)" % [w0, Zone.parry_window(b)])
	var spd0: int = b.spd
	Items.add(b.sheet, "swiftcharm")
	Zone.request(z, "f", {"type": "equip", "item": "swiftcharm"})
	_check.call(int(b.spd) == spd0 + 3, "a swift charm adds Speed")
	var m: Dictionary = z.creatures.m
	var wis0: int = m.wisdom
	Items.add(m.sheet, "wand")
	Zone.request(z, "m", {"type": "equip", "item": "wand"})
	_check.call(int(m.wisdom) == wis0 + 4, "a wand adds Wisdom")


func _items_in_and_out_of_a_fight() -> void:
	var v := _world()
	var z := _open(v, "hills")
	var b: Dictionary = z.creatures.f
	b.hp = 5
	Items.add(b.sheet, "salve")
	var ev := Zone.request(z, "f", {"type": "use_item", "item": "salve"})
	_check.call(_has(ev, "healed", {"id": "f", "amount": 30}) and not _bag(z, "f").has("salve"), "a salve heals at once out of a fight, and is used up")
	b.pow = 0
	Items.add(b.sheet, "tonic")
	ev = Zone.request(z, "f", {"type": "use_item", "item": "tonic"})
	_check.call(_has(ev, "powUp") and int(b.pow) == mini(12, int(b.powMax)), "a tonic restores POW")
	# In a fight it's a turn: it takes a moment, then the foe may answer.
	b.pos = z.creatures.bones1.pos + Vector2(0, 2)
	_ticks(z, 3)
	_check.call(Zone.bound(b), "the fighter is in a fight")
	_ticks(z, 80)
	b.hp = 5
	b.state = "idle"
	z.creatures.bones1.state = "idle"
	Items.add(b.sheet, "salve")
	ev = Zone.request(z, "f", {"type": "use_item", "item": "salve"})
	_check.call(_has(ev, "acting", {"kind": "item"}) and _bag(z, "f").has("salve"), "in a fight, using an item is an action")
	ev = _ticks(z, Zone.ITEM_TICKS)
	_check.call(_has(ev, "healed", {"id": "f"}) and _has(ev, "windup", {"target": "f"}), "it heals when done, and the foe answers the turn")
	Items.add(b.sheet, "club")
	ev = Zone.request(z, "f", {"type": "equip", "item": "club"})
	_check.call(_has(ev, "rejected"), "no changing gear mid-fight")


func _giving_selling_and_loot() -> void:
	var v := _world()
	var z := _open(v, "marsh")
	var b: Dictionary = z.creatures.f
	Items.add(b.sheet, "moonstone")
	_check.call(_has(Zone.request(z, "f", {"type": "drop", "item": "moonstone"}), "rejected"), "valuables can't be thrown away")
	Items.add(b.sheet, "tonic")
	z.creatures.s.pos = b.pos + Vector2(1, 0)
	var ev := Zone.request(z, "f", {"type": "give", "item": "tonic", "to": "s"})
	_check.call(_has(ev, "gave", {"to": "s"}) and _bag(z, "s").has("tonic"), "hand a tonic to a friend")
	z.creatures.m.pos = b.pos + Vector2(9, 0)
	_check.call(_has(Zone.request(z, "f", {"type": "give", "item": "moonstone", "to": "m"}), "rejected"), "but only to someone close")
	var bol0 := WorldState.bol(v, "host")
	b.pos = z.creatures.merchant.pos + Vector2(0, 1.2)
	Zone.request(z, "f", {"type": "interact", "target": "merchant"})
	ev = Zone.request(z, "f", {"type": "talk", "choice": "sell"})
	_check.call(WorldState.bol(v, "host") == bol0 + 20 and not _bag(z, "f").has("moonstone"), "the merchant buys valuables for their worth")
	Zone.request(z, "f", {"type": "interact", "target": "merchant"})
	ev = Zone.request(z, "f", {"type": "talk", "choice": "sell"})
	_check.call(_has(ev, "rejected"), "with nothing to sell, the merchant says so")
	b.pos = z.creatures.stump.pos + Vector2(0, 1.2)
	ev = Zone.request(z, "f", {"type": "interact", "target": "stump"})
	_check.call(_has(ev, "gotItem", {"item": "ward"}) and _has(ev, "vanish", {"id": "stump"}), "the hollow stump holds a ward, once")
	var full := _open(_world(), "hills")
	var fb: Dictionary = full.creatures.f
	for id in full.order:
		for i in WorldDef.BAG_SIZE:
			Items.add(full.creatures[id].sheet, "salve")
	fb.pos = full.creatures.cairn.pos + Vector2(0, 1.2)
	ev = Zone.request(full, "f", {"type": "interact", "target": "cairn"})
	_check.call(_has(ev, "bagFull"), "with every bag full, loot is left behind")


# ---------------------------------------------------------------- growth

func _growth_tables() -> void:
	var s: Dictionary = ZoneTests.party()[0]
	var ok := true
	for lv in range(2, WorldDef.LEVEL_MAX + 1):
		ok = ok and Growth.exp_for(s, lv) > Growth.exp_for(s, lv - 1)
	_check.call(ok and Growth.exp_for(s, 1) == 0, "each level needs more Exp than the last")
	var ev := Growth.add_exp(s, "f", Growth.exp_for(s, 3))
	_check.call(Growth.level(s) == 3 and ev.filter(func(e): return e.t == "level").size() == 2, "enough Exp for two levels gives two level-ups")
	_check.call(_has(ev, "level", {"level": 2}) and ev[1].gains.has("life"), "each says what it gained")
	_check.call(_has(ev, "level", {"level": 3}) and ev[2].learned == ["Breaker"], "and what technique was learned")
	ev = Growth.add_exp(s, "f", -Growth.exp_of(s))
	_check.call(Growth.level(s) == 1 and _has(ev, "levelDown"), "Exp can be lost, and levels with it")
	_check.call(Growth.share(100, 1) == 100 and Growth.share(100, 4) == 50, "Exp is split by the square root of the party")
	var m: Dictionary = ZoneTests.party()[2]
	_check.call(Growth.exp_for(m, 10) > Growth.exp_for(s, 10), "classes grow at their own pace")


func _exp_from_foes_and_incidents() -> void:
	var v := _world()
	var z := _open(v, "hills")
	var m: Dictionary = z.creatures.bones1
	for id in z.order:
		z.creatures[id].pos = m.pos + Vector2(0, 3)
	var ev := Zone._damage(z, m, int(m.hp), "f")
	var each := Growth.share(int(WorldDef.MONSTERS.skeleton.exp), 3)
	_check.call(_has(ev, "flee") and _has(ev, "exp", {"id": "s", "amount": each}), "a beaten foe gives everyone near %d Exp" % each)
	var lucky := _open(_world(), "hills")
	for id in lucky.order:
		lucky.creatures[id].pos = lucky.creatures.bones1.pos + Vector2(0, 3)
	Items.add(lucky.creatures.s.sheet, "luckyknife")
	Zone.request(lucky, "s", {"type": "equip", "item": "luckyknife"})
	ev = Zone._damage(lucky, lucky.creatures.bones1, 999, "f")
	_check.call(_has(ev, "exp", {"id": "s", "amount": int(round(each * 1.5))}), "the lucky knife earns half again")
	# Hanging the lantern back finishes the graves: Exp to the party that did it.
	WorldState.set_flag(v, "hasLantern")
	var b: Dictionary = z.creatures.f
	b.pos = z.creatures.tomb.pos + Vector2(1.2, 0)
	b.foe = ""
	b.state = "idle"
	Zone.request(z, "f", {"type": "interact", "target": "tomb"})
	ev = _ticks(z, Zone.USE_TICKS + 1)
	_check.call(_has(ev, "incident", {"state": "done"}) and _has(ev, "exp", {"id": "m", "amount": WorldDef.INCIDENT_EXP}), "finishing an incident is worth Exp")


# ---------------------------------------------------------------- client

func _travel_holds_the_new_places_news() -> void:
	var c := Client.new()
	c.mine = ["f"]
	c.receive({"t": "zone", "map": "town", "how": "arrive", "tick": 0, "order": [], "creatures": {}, "world": {}})
	c.receive({"t": "zone", "map": "hills", "how": "walk", "tick": 0, "order": [], "creatures": {"x": {"id": "x"}}, "world": {}})
	var now := c.receive({"t": "ev", "evs": [{"t": "say", "id": "x", "text": "hi"}, {"t": "ending", "title": "E", "text": ""}]})
	_check.call(now.size() == 1 and now[0].t == "ending", "while travelling, the new place's events wait (the ending doesn't)")
	c.receive({"t": "delta", "map": "hills", "tick": 3, "c": {"x": {"hp": 4}}})
	var held := c.arrive()
	_check.call(held.size() == 1 and held[0].t == "say" and c.zone.creatures.x.hp == 4, "on arrival they play, and the new place is up to date")


# ---------------------------------------------------------------- ui logic

func _key_repeat() -> void:
	var r := InputRepeat.new()
	var fired: Array = []
	for f in 20:
		if r.feed("left", true):
			fired.append(f)
	_check.call(fired == [0, 10, 13, 16, 19], "a held key fires at once, after 10 frames, then every 3 (%s)" % [fired])
	r.feed("left", false)
	_check.call(r.feed("left", true), "letting go and pressing again fires at once")


class DummyMenu:
	extends Control
	var got: Array = []

	func menu_input(a: String) -> bool:
		got.append(a)
		return a != "cancel"


func _menu_stack() -> void:
	var ms := MenuStack.new()
	var a := DummyMenu.new()
	var b := DummyMenu.new()
	ms.push(a)
	ms.step({"ok": true})
	_check.call(a.got.is_empty(), "the press that opened a menu doesn't also choose in it")
	ms.step({})
	ms.step({"ok": true})
	_check.call(a.got == ["ok"], "then presses reach it")
	ms.push(b)
	ms.step({"right": true})
	_check.call(b.got == ["right"] and a.got == ["ok"], "only the menu on top gets the controls")
	ms.step({"cancel": true})
	_check.call(ms.top() == a, "an unhandled cancel pops back to the menu below")
	ms.clear()
	_check.call(not ms.is_open(), "and the stack can be cleared")
	ms.free()


func _ring_menus() -> void:
	var items := [{"id": "attack", "label": "Attack"}, {"id": "techniques", "label": "Technique"},
		{"id": "guard", "label": "Guard"}, {"id": "flee", "label": "Flee", "enabled": false}]
	var r := RingMenu.make("Fen", items, null)
	var got: Array = []
	r.chosen.connect(func(id): got.append(id))
	r.menu_input("ok")
	_check.call(got == ["attack"], "confirm picks what's at the front")
	r.focus("guard", true)
	_check.call(r.current().id == "guard" and r.holding_focus(), "a blow coming swings the ring to Guard")
	r.menu_input("ok")
	_check.call(got.back() == "guard", "so the same press guards (and parries)")
	r.drop_focus()
	_check.call(r.current().id == "attack", "and it swings back after")
	r.focus("flee")
	r.menu_input("ok")
	_check.call(got.size() == 2, "a command you can't use isn't chosen")
	_check.call(not r.menu_input("cancel"), "an ordinary ring can be backed out of")
	r.sticky = true
	_check.call(r.menu_input("cancel"), "the fight ring can't")
	var n := [3]
	r.live = func():
		var out: Array = []
		for i in n[0]:
			out.append({"id": "c%d" % i, "label": "C%d" % i})
		return out
	r._process(0.0)
	r.focus("c2")
	n[0] = 4
	r._process(0.0)
	_check.call(r.items.size() == 4 and r.current().id == "c2", "a live ring updates its commands but keeps your place")
	r.free()


func _sound_merging() -> void:
	var l := SfxLedger.new()
	_check.call(l.admit("hit", 0.5, 100).merge == -1, "a sound plays")
	l.started("hit", 0.5, 100, 3)
	var v := l.admit("hit", 0.9, 101)
	_check.call(v.merge == 3 and v.louder, "the same sound a frame later merges, and the louder wins")
	_check.call(l.admit("hit", 0.2, 101).merge == 3 and not l.admit("hit", 0.2, 101).louder, "a quieter one just merges")
	_check.call(l.admit("hit", 0.5, 103).merge == -1 and l.admit("swing", 0.5, 100).merge == -1, "later, or a different sound, plays")
	_check.call(Sound.slot_for(true, false, false, "road") == ["battle", "battle"] and Sound.slot_for(false, false, false, "town")[1] == "home", "music follows the situation")


func _balloon_markup() -> void:
	var p := Balloon.parse("Hello{w:20} there.▼{s:12}Slow{s:45} now.■Next★")
	_check.call(p.hold and p.pages.size() == 3, "▼ and ■ make pages; ★ keeps the balloon up")
	_check.call(p.pages[0].text == "Hello there." and p.pages[0].wait and p.pages[0].marks == [{"at": 5, "w": 20.0}], "{w:N} pauses where it stands")
	_check.call(p.pages[1].text == "Slow now." and p.pages[1].marks[1] == {"at": 4, "s": 45.0} and not p.pages[1].wait, "{s:N} changes the typing speed; ■ doesn't wait")
	_check.call(p.pages[2].text == "Next", "the last page")


# ---------------------------------------------------------------- polish

func _smoothing() -> void:
	var it := Interp.new()
	it.push("w", 10, Vector2(0, 0), Vector2(0, 1))
	it.push("w", 12, Vector2(2, 0), Vector2(1, 0))
	_check.call(it.sample("w", 11)[0] == Vector2(1, 0), "between two samples, a creature is drawn between them")
	_check.call(it.sample("w", 9)[0] == Vector2(0, 0), "before the first, it waits there")
	var ahead: Vector2 = it.sample("w", 13)[0]
	_check.call(ahead.is_equal_approx(Vector2(3, 0)), "past the newest, it carries on briefly (%s)" % ahead)
	_check.call(it.sample("w", 40)[0].is_equal_approx(Vector2(2 + Interp.MAX_EXTRAPOLATE, 0)), "but not forever")
	it.push("w", 14, Vector2(30, 0), Vector2(1, 0))
	_check.call(it.sample("w", 16)[0] == Vector2(30, 0), "a big jump is a teleport: no carrying on")
	var c := Client.new()
	c.delay = 3.0
	c.mine = ["me"]
	c.receive({"t": "zone", "map": "town", "how": "arrive", "tick": 100, "order": [],
		"creatures": {"x": {"id": "x", "pos": Vector2.ZERO, "facing": Vector2(0, 1)}}, "world": {}})
	for t in [101, 102, 103, 104]:
		c.receive({"t": "delta", "map": "town", "tick": t, "c": {"x": {"pos": Vector2(t - 100, 0)}}})
	c.clock = 104.0
	_check.call(c.view("x")[0] == Vector2(1, 0) and c.zone.creatures.x.pos == Vector2(4, 0), "a joiner draws others 3 ticks in the past; the mirror stays current")


func _floating_text() -> void:
	var f := FloatLines.new()
	f.add("bones", "12", Color.RED, true)
	_check.call(FloatLines.font_size(f.stacks.bones[0]) == FloatLines.POP_SIZE, "a damage number pops in big")
	for i in FloatLines.POP_FRAMES:
		f.step()
	_check.call(FloatLines.font_size(f.stacks.bones[0]) == FloatLines.SIZE, "and settles after 8 frames")
	f.add("bones", "7", Color.RED, true)
	f.add("bones", "Combo!", Color.YELLOW)
	f.add("bones", "3", Color.RED, true)
	_check.call(f.stacks.bones.size() == 3 and f.stacks.bones[0].text == "7", "only 3 lines per creature: the oldest goes")
	_check.call(f.stacks.bones[0].to == -36.0 and f.stacks.bones[2].to == 0.0, "new lines push older ones up 18 px each")
	f.step()
	_check.call(f.stacks.bones[0].y == -2.0, "easing up 2 px a frame")
	_check.call(FloatLines.alpha(f.stacks.bones[2]) == FloatLines.ALPHA, "a fresh line is at full strength")
	for i in FloatLines.LIFE - FloatLines.FADE / 2:
		f.step()
	_check.call(f.stacks.has("bones") and FloatLines.alpha(f.stacks.bones.back()) < FloatLines.ALPHA * 0.6, "late in life it fades")
	for i in FloatLines.LIFE:
		f.step()
	_check.call(not f.stacks.has("bones"), "and is gone after 120 frames")


func _settings() -> void:
	var keep := Settings.to_dict()
	Settings.from_dict({"music": 0.3, "effects": 2.0, "text_speed": 4, "fight_zoom": false})
	_check.call(Settings.effects == 1.0 and Settings.text_mult() == 100.0 and not Settings.fight_zoom, "options are read and kept in range")
	var path := "user://test_settings.cfg"
	Settings.save(path)
	Settings.from_dict(keep)
	Settings.load_from(path)
	_check.call(is_equal_approx(Settings.music, 0.3) and Settings.text_speed == 4, "options survive a save and load")
	Settings.from_dict(keep)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check.call(Balloon.parse("x").pages.size() == 1, "balloons still parse with options applied")
