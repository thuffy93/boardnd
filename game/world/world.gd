class_name World
extends Node3D
## The client: draws the world, reads input, drives companions, and performs
## what the host (Game) reports. It never decides an outcome. It reports
## positions and sends requests, exactly as a networked console would.
##
## The world is many places (WorldDef.MAPS) joined by exits. Walk into an exit
## and the host sends the party on; the screen fades, the next place is
## built, and the area's name comes up, as in Homeland.

const FOLLOW_SPACING := 5
const ACT_LABELS := {"revive": "Helping up...", "use": "Working...", "flee": "Backing off...",
	"heal": "Healing...", "raise": "Raising...", "fire": "Casting...", "blaze": "Casting...", "lull": "Casting..."}
## Where each Quester stands in a fight, relative to the foe (party order).
const FLOAT_RANGE := 40.0
const FIGHT_SLOTS := [Vector2(0, 2.5), Vector2(2.0, 1.4), Vector2(-2.0, 1.4)]

var hud: Hud
var camera: FollowCamera
var scenery: Scenery
var walkers: Dictionary = {}  # quester id -> Walker
var controlled := ""
var engage := ""  # creature id the controlled Quester is closing in on to attack

var _trail: Array[Vector3] = []
var _parry_plan := {}  # quester id -> ticks-before-hit at which the AI presses guard (-1: never)
var _busy := false  # travelling, waking, or the world has ended
var _site: Dictionary = {}
var _ai_cooldown := {}  # companion id -> seconds until its next request
var _last_pos := {}  # monster id -> last drawn position (for walk animation)
var _cut_in_for := ""  # the foe the camera last cut in on
var _pointer: MeshInstance3D
var _plan_wait := 0.0
var _last_goal := ""
var _exit_armed := false  # exits only fire once you've stepped clear of where you arrived
var _scene := false  # a scene of ours is running: the controls page it on
var _scene_music: Array = []
var _scene_press := 0.0
var commands: Commands
var _ring_for := ""  # tapped something out of reach: walk up, then open its ring


func _ready() -> void:
	_register_inputs()
	scenery = Scenery.new()
	add_child(scenery)
	scenery.build()
	camera = FollowCamera.new()
	add_child(camera)
	hud = Hud.new()
	add_child(hud)
	hud.talk_chosen.connect(func(choice): Game.request(controlled, {"type": "talk", "choice": choice}))
	hud.touch_action.connect(_on_touch)
	hud.balloon.paged.connect(_on_paged)
	commands = Commands.make(self)
	add_child(commands)
	hud.new_world.connect(func(): _begin(true, false))
	hud.title_chosen.connect(_on_title)
	hud.chat_sent.connect(func(text): Game.chat(text))
	Game.events.connect(_on_events)
	Game.status.connect(func(text): hud.toast(text))
	_pointer = _make_pointer()
	add_child(_pointer)
	_busy = true
	var args := OS.get_cmdline_user_args()
	var join := ""
	var pname := "Wren"
	var cls := "scout"
	for a in args:
		if a.begins_with("--join="):
			join = a.get_slice("=", 1)
		elif a.begins_with("--name="):
			pname = a.get_slice("=", 1)
		elif a.begins_with("--class="):
			cls = a.get_slice("=", 1)
	if Game.autoplay:
		_begin(true, args.has("--host"))
	elif join != "":
		_on_title("join", {"address": join, "name": pname, "class": cls})
	elif args.has("--host"):
		_begin(not Game.has_save(), true)
	else:
		hud.show_title(Game.has_save())
	_handle_dev_args()


func _on_title(action: String, data: Dictionary) -> void:
	match action:
		"continue":
			_begin(false, false)
		"new":
			_begin(true, false, data.get("class", "fighter"), data.get("name", ""))
		"host":
			_begin(not Game.has_save(), true, data.get("class", "fighter"), data.get("name", ""))
		"join":
			_clear_walkers()
			hud.clear_feed()
			if Game.join(data.address, data.name, data.get("class", "fighter")) != OK:
				hud.show_title(Game.has_save())
				hud.toast("Couldn't reach %s." % data.address)


## Starts or continues a world on this console.
func _begin(fresh: bool, listen: bool, cls := "fighter", char_name := "") -> void:
	_clear_walkers()
	hud.close_all()
	hud.clear_feed()
	Game.start_world(fresh, listen, -1, cls, char_name)
	if fresh:
		hud.log_line("[b]A new world.[/b]")
		hud.log_line("Talk to people in town. Press M for your journal.")
	else:
		hud.log_line("[b]Back in the world.[/b]")


func _clear_walkers() -> void:
	for w in walkers.values():
		w.queue_free()
	walkers.clear()
	controlled = ""


## Makes the walkers match who's in the zone: ours, and other players'.
func _sync_walkers() -> void:
	var z: Dictionary = Game.zone
	for id in walkers.keys():
		if not z.creatures.has(id):
			walkers[id].queue_free()
			walkers.erase(id)
	for id in z.order:
		if walkers.has(id):
			continue
		var c: Dictionary = z.creatures[id]
		var w := Walker.make(c.sheet)
		add_child(w)
		walkers[id] = w
		w.global_position = Vector3(c.pos.x, 0, c.pos.y)
		if not Game.mine.has(id):
			w.set_guest(c.get("owner", ""))
	if controlled == "" or not walkers.has(controlled):
		if not Game.mine.is_empty() and walkers.has(Game.mine[0]):
			_set_controlled(Game.mine[0])


## Builds the place the zone is in and puts the party where the host says.
func _enter_map() -> void:
	var z: Dictionary = Game.zone
	_sync_walkers()
	_site = scenery.build_map(z)
	_last_pos.clear()
	_cut_in_for = ""
	_trail.clear()
	for id in z.order:
		var w: Walker = walkers[id]
		var p: Vector2 = z.creatures[id].pos
		w.global_position = Vector3(p.x, 0, p.y)
		w.target = null
		w.set_downed(z.creatures[id].state == "downed")
	engage = ""
	_exit_armed = false
	camera.fight_zoom(false)
	hud.set_place(z.def.name, Game.story)
	hud.area_banner(z.def.name)
	_refresh_ui()


# ---------------------------------------------------------------- frame

func _physics_process(delta: float) -> void:
	var z: Dictionary = Game.zone
	if z.is_empty() or controlled == "" or _busy:
		return
	var me: Dictionary = z.creatures[controlled]

	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3(input.x, 0, input.y)
	if hud.panel_open() or _scene:
		dir = Vector3.ZERO
	_update_music(z, me)
	if dir != Vector3.ZERO:
		engage = ""
		_ring_for = ""
	_drive_engage(z, me)
	_walk_to_ring(z, me)
	# The fight ring is up for exactly as long as the fight.
	if Zone.bound(me) and not _scene and not hud.level_window_open() \
			and not (hud.panel_open() and not hud.menus.is_open()):
		commands.fight_ring()
	elif not Zone.bound(me) and commands.fight_ring_open():
		commands.close_fight_ring()
	commands.update_fight_ring()

	for id in walkers:
		var w: Walker = walkers[id]
		if not z.creatures.has(id):
			continue
		var c: Dictionary = z.creatures[id]
		if not Game.mine.has(id):
			_remote(delta, w, c)
			continue
		w.speed = Zone.move_speed(c)
		w.locked = c.state in ["act", "brace", "hurt", "downed"]
		w.set_downed(c.state == "downed")
		# Holding hands with someone ahead: walk after them (a fallen
		# member is towed along).
		var trailing := _follow_chain(z, w, c)
		if trailing and c.state == "downed":
			w.locked = false
		w.set_guard(c.steady)
		w.set_status(ACT_LABELS.get(c.act.get("kind", ""), "") if c.state == "act" else "")
		if trailing:
			w.step(delta, Vector3.ZERO)
		elif id == controlled:
			if Zone.bound(c):
				_hold_fight_slot(z, w, c)
				if Game.autoplay:
					_fight_ai(delta, z, w, c)
				w.step(delta, Vector3.ZERO)
			else:
				w.step(delta, dir)
		else:
			_companion(delta, z, w, c)
			w.step(delta, Vector3.ZERO)
		Game.request(id, {"type": "move", "x": w.global_position.x, "z": w.global_position.z, "fx": w.facing.x, "fz": w.facing.z})

	_draw_chains(z)
	var lead: Walker = walkers[controlled]
	if _trail.is_empty() or _trail.back().distance_to(lead.global_position) > 0.25:
		_trail.append(lead.global_position)
		if _trail.size() > 400:
			_trail.pop_front()

	camera.target = lead
	scenery.set_palette(scenery.palette_at(z, me.pos))
	_sync_creatures(delta, z)
	_update_prompt(z, me)
	# Walk into a way out and the party goes on.
	if Input.is_action_just_pressed("chat") and not hud.panel_open():
		hud.open_chat()
	var in_exit := not Zone.exit_at(z, me.pos).is_empty()
	if not in_exit:
		_exit_armed = true
	elif _exit_armed and not Zone.bound(me) and me.state == "idle":
		Game.request(controlled, {"type": "travel"})
	if Game.autoplay:
		if _scene:
			_autoplay_scene(delta)
		else:
			_autoplay(delta, z, me)


func _unhandled_input(event: InputEvent) -> void:
	if _scene:
		# Our scene: a press pages it on; Esc skips it (the story still happens).
		if event.is_action_pressed("interact") or \
				(event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			hud.balloon.press()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_scene_request({"type": "skip"})
		return
	if event.is_action_pressed("journal"):
		hud.toggle_journal(Game.story)
		return
	if _busy or hud.level_window_open():
		return
	if hud.panel_open():
		return
	# Everything you do goes through a ring: the act button opens one on
	# whatever is in front of you, the menu button your own.
	if event.is_action_pressed("menu") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT):
		commands.open_ring()
		return
	if event.is_action_pressed("interact"):
		_ring_for = ""
		commands.act()
		return
	if event.is_action_pressed("switch"):
		_switch()
		return
	var pos: Variant = null
	var tap := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		tap = true
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
		tap = true
	if pos == null or controlled == "":
		return
	var hit: Variant = Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(pos), camera.project_ray_normal(pos))
	if hit == null:
		return
	var p := Vector2(hit.x, hit.z)
	engage = ""
	_ring_for = ""
	if tap:
		# Tapping someone or something: walk up to it and open its ring.
		var picked := _picked_at(p)
		if picked == controlled:
			commands.act()
			return
		if picked != "":
			_ring_for = picked
			return
	walkers[controlled].target = hit


## The creature drawn under a tap, if any.
func _picked_at(p: Vector2) -> String:
	var best := ""
	var best_d := INF
	for c in Game.zone.creatures.values():
		if c.get("state", "") == "gone" or (c.kind == "monster" and not Zone.alive(c)):
			continue
		var r := 1.1
		if c.kind == "monster":
			r = 1.6
		elif c.has("thing"):
			r = 2.6 if c.thing.kind == "obstacle" else 1.8
		var d: float = p.distance_to(c.pos)
		if d < r and d < best_d:
			best = c.id
			best_d = d
	return best


## Walks toward what was tapped; once it's in reach, opens its ring.
func _walk_to_ring(z: Dictionary, me: Dictionary) -> void:
	if _ring_for == "":
		return
	var t = z.creatures.get(_ring_for)
	if t == null or t.get("state", "") == "gone" or Zone.bound(me) or hud.panel_open():
		_ring_for = ""
		return
	var reach := Commands.FRIEND_REACH
	if t.kind == "monster":
		reach = Commands.FOE_REACH
	elif t.has("thing"):
		reach = float(t.thing.get("reach", Zone.INTERACT_RANGE)) + (0.5 if t.thing.kind == "obstacle" else 0.0)
	elif t.state == "downed":
		reach = Zone.INTERACT_RANGE
	if me.pos.distance_to(t.pos) <= reach - 0.3:
		walkers[controlled].target = null
		walkers[controlled].face(Vector3(t.pos.x - me.pos.x, 0, t.pos.y - me.pos.y))
		var id := _ring_for
		_ring_for = ""
		commands.act_on(id)
	else:
		walkers[controlled].target = Vector3(t.pos.x, 0, t.pos.y)


func _on_touch(action: String, pressed: bool) -> void:
	if not pressed or hud.panel_open():
		return
	match action:
		"act":
			commands.act()
		"menu":
			commands.open_ring()
		"switch":
			_switch()
		"journal":
			hud.toggle_journal(Game.story)


## A chain member walks after the one ahead of it. True if it's trailing.
func _follow_chain(z: Dictionary, w: Walker, c: Dictionary) -> bool:
	var ahead = Zone._ahead(z, c)
	if ahead == null or Zone.bound(c) or Zone.bound(ahead):
		return false
	var a: Vector3 = walkers[ahead.id].global_position if walkers.has(ahead.id) else Vector3(ahead.pos.x, 0, ahead.pos.y)
	var to: Vector3 = a - w.global_position
	to.y = 0
	if to.length() > 1.3:
		w.target = a - to.normalized() * 1.1
	else:
		w.target = null
		w.face(to)
	return true


## The hands held: a short glowing line between each pair in a chain.
var _chain_lines: Array = []

func _draw_chains(z: Dictionary) -> void:
	var pairs: Array = []
	for ch in z.world.get("chains", []):
		for i in range(1, ch.size()):
			var a = _node_of(ch[i - 1])
			var b = _node_of(ch[i])
			if a is Node3D and b is Node3D and z.creatures.has(ch[i - 1]) and z.creatures.has(ch[i]):
				pairs.append([a, b])
	while _chain_lines.size() < pairs.size():
		var m := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.035
		cyl.bottom_radius = 0.035
		cyl.height = 1.0
		m.mesh = cyl
		m.material_override = glow(Color("ffd27a"), 1.6)
		add_child(m)
		_chain_lines.append(m)
	for i in _chain_lines.size():
		var m: MeshInstance3D = _chain_lines[i]
		m.visible = i < pairs.size()
		if not m.visible:
			continue
		var p: Vector3 = pairs[i][0].global_position + Vector3(0, 0.55, 0)
		var q: Vector3 = pairs[i][1].global_position + Vector3(0, 0.55, 0)
		var d := q - p
		if d.length() < 0.05:
			m.visible = false
			continue
		m.global_position = (p + q) / 2.0
		m.scale = Vector3(1, d.length(), 1)
		m.look_at(q, Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT)
		m.rotate_object_local(Vector3.RIGHT, PI / 2.0)


## Another player's Quester: shown where their console says it is.
func _remote(delta: float, w: Walker, c: Dictionary) -> void:
	var v := Game.client.view(c.id)
	var p: Vector2 = v[0] if not v.is_empty() else c.pos
	var at := Vector3(p.x, 0, p.y)
	if w.global_position.distance_to(at) > 4.0:
		w.global_position = at
	w.speed = maxf(Zone.move_speed(c), w.global_position.distance_to(at) * 6.0)
	w.target = at if w.global_position.distance_to(at) > 0.1 else null
	w.locked = false
	w.set_downed(c.state == "downed")
	w.set_guard(c.steady)
	w.step(delta)
	var f: Vector2 = v[1] if not v.is_empty() else c.facing
	if w.target == null and f.length() > 0.1:
		w.face(Vector3(f.x, 0, f.y))


## Hand control to the next Quester who is still standing.
func _switch() -> void:
	var z: Dictionary = Game.zone
	var order: Array = Game.mine
	var i := order.find(controlled)
	for k in range(1, order.size()):
		var id: String = order[(i + k) % order.size()]
		if z.creatures[id].state != "downed":
			_set_controlled(id)
			hud.toast("You're leading as %s." % z.creatures[id].name)
			return


func _set_controlled(id: String) -> void:
	controlled = id
	engage = ""
	if camera:
		camera.target = walkers[id]
	_trail.clear()
	for wid in walkers:
		walkers[wid].set_controlled(wid == id)
		walkers[wid].target = null
	_refresh_ui()


func _drive_engage(z: Dictionary, me: Dictionary) -> void:
	if engage == "":
		return
	var t = z.creatures.get(engage)
	if t == null or not Zone.alive(t):
		engage = ""
		return
	var w: Walker = walkers[controlled]
	if Zone.bound(me):
		engage = ""  # in the fight now: from here on, every move is a turn
		return
	var to := Vector3(t.pos.x, 0, t.pos.y) - w.global_position
	if t.kind == "monster":
		w.target = Vector3(t.pos.x, 0, t.pos.y)
		return
	if to.length() > 2.2:
		w.target = Vector3(t.pos.x, 0, t.pos.y)
	else:
		w.target = null
		w.face(to)
		if Zone.can_act(me):
			Game.request(controlled, {"type": "move", "x": w.global_position.x, "z": w.global_position.z, "fx": w.facing.x, "fz": w.facing.z})
			Game.request(controlled, {"type": "attack"})


# ---------------------------------------------------------------- companions

## Companions act like other players would: follow, fight, help each other up.
func _companion(delta: float, z: Dictionary, w: Walker, c: Dictionary) -> void:
	_ai_cooldown[c.id] = maxf(0.0, _ai_cooldown.get(c.id, 0.0) - delta)
	if c.state == "downed":
		return
	var here := Vector2(w.global_position.x, w.global_position.z)

	# Help a friend up (mid-fight that's a turn too, and can be answered):
	# by technique if it knows one and has the POW, else by hand.
	if true:
		for id in z.order:
			var d: Dictionary = z.creatures[id]
			if d.state != "downed" or id == c.id or here.distance_to(d.pos) > 12.0:
				continue
			var raise := Zone.technique(c, "raise")
			if not raise.is_empty() and int(c.pow) >= int(raise.pow) and here.distance_to(d.pos) <= Zone.SUPPORT_RANGE:
				if Zone.can_act(c) and _ai_cooldown[c.id] <= 0.0:
					_ai_cooldown[c.id] = 0.5
					Game.request(c.id, {"type": "technique", "tech": "raise", "target": id})
				return
			if here.distance_to(d.pos) > 1.3:
				w.target = Vector3(d.pos.x, 0, d.pos.y)
			elif Zone.can_act(c) and _ai_cooldown[c.id] <= 0.0:
				_ai_cooldown[c.id] = 0.5
				Game.request(c.id, {"type": "interact", "target": id})
			return

	if Zone.bound(c):
		_hold_fight_slot(z, w, c)
		_fight_ai(delta, z, w, c)
		return
	var foe = Zone._nearest(c.pos, Zone.hostiles(z))
	if foe != null and here.distance_to(foe.pos) < 14.0 and int(c.unbind) <= int(z.tick):
		w.target = Vector3(foe.pos.x, 0, foe.pos.y)
		return

	# Otherwise walk in the leader's footsteps.
	var slot: int = Game.mine.filter(func(id): return id != controlled).find(c.id) + 1
	var idx: int = _trail.size() - 1 - slot * FOLLOW_SPACING
	if idx >= 0:
		w.target = _trail[idx]


## Bound Questers step to their place around the foe and face it.
func _hold_fight_slot(z: Dictionary, w: Walker, c: Dictionary) -> void:
	var foe: Dictionary = z.creatures[c.foe]
	var spot: Vector2 = foe.pos + FIGHT_SLOTS[z.order.find(c.id) % FIGHT_SLOTS.size()]
	var here := Vector2(w.global_position.x, w.global_position.z)
	w.target = Vector3(spot.x, 0, spot.y) if here.distance_to(spot) > 0.3 else null
	if w.target == null:
		w.face(Vector3(foe.pos.x - here.x, 0, foe.pos.y - here.y))


## How a companion (or autoplay) fights: the same requests a player sends.
func _fight_ai(_delta: float, z: Dictionary, _w: Walker, c: Dictionary) -> void:
	var foe: Dictionary = z.creatures[c.foe]
	if c.state == "brace":
		var plan: int = _parry_plan.get(c.id, -1)
		if plan >= 0 and foe.state == "attack" and foe.act.target == c.id:
			var mv: Dictionary = Zone.stats(foe).moves[foe.act.move]
			if int(mv.windup) - int(foe.t) <= plan:
				_parry_plan[c.id] = -1
				_fight_press(c.id, {"type": "guard"})
		return
	if c.state == "act" and c.act.has("beat") and not c.act.get("pressed", false):
		if c.t >= int(c.act.beat[0]) + 2:
			_fight_press(c.id, {"type": "attack"})
		return
	if not Zone.can_act(c) or _ai_cooldown.get(c.id, 0.0) > 0.0:
		return
	_ai_cooldown[c.id] = randf_range(0.5, 1.1)
	var hurt_friend := Zone.standing_party(z).any(func(q): return float(q.hp) / q.hpMax < 0.5)
	var heal := Zone.technique(c, "heal")
	var attacks: Array = c.get("techs", []).filter(func(t):
		var d: Dictionary = WorldDef.TECHNIQUES[t]
		return not d.get("support", false) and int(c.pow) >= int(d.pow))
	if not heal.is_empty() and int(c.pow) >= int(heal.pow) and hurt_friend:
		_fight_press(c.id, {"type": "technique", "tech": "heal"})
	elif not attacks.is_empty() and randf() < 0.4:
		_fight_press(c.id, {"type": "technique", "tech": attacks[randi() % attacks.size()]})
	elif float(c.hp) / c.hpMax < 0.3 and randf() < 0.5:
		_fight_press(c.id, {"type": "guard"})
	else:
		_fight_press(c.id, {"type": "attack"})


## The fight AI's "button press". For the character you control (autoplay),
## it goes through the fight ring exactly as a player's would.
func _fight_press(id: String, req: Dictionary) -> void:
	if id != controlled or not commands.fight_ring_open() or hud.menus.top() != commands._fight_ring:
		Game.request(id, req)
		return
	var ring: RingMenu = commands._fight_ring
	if req.type == "technique":
		ring.focus("techniques")
		ring.menu_input("ok")
		var sub = hud.menus.top()
		if sub is RingMenu and sub != ring:
			sub.focus(req.tech)
			sub.menu_input("ok")
			if hud.menus.top() == sub:
				hud.menus.pop()
		return
	ring.focus(req.type)
	ring.menu_input("ok")


## When a blow winds up on an AI-driven Quester, decide when it will guard.
func _plan_parry(id: String, window: int) -> void:
	var r := randf()
	if r < 0.6:
		_parry_plan[id] = randi_range(1, maxi(1, window - 1))
	elif r < 0.85:
		_parry_plan[id] = window + 6  # too early: a block at best
	else:
		_parry_plan[id] = -1


# ---------------------------------------------------------------- host events

func _on_events(evs: Array) -> void:
	var z: Dictionary = Game.zone
	var refresh := false
	for e in evs:
		var line := _narrate(e, z)
		if line != "":
			hud.log_line(line)
			if Game.autoplay:
				print(line)
		match e.t:
			"rejected":
				hud.toast(e.why)
				if Game.autoplay:
					print("  [rejected] ", e.why)
			"swing":
				Sound.sfx("swing", _volume_at(e.id))
				if walkers.has(e.id):
					walkers[e.id].play_swing(float(e.hits[0]) / Zone.TICK_RATE)
			"technique":
				_perform_technique(e)
			"beat":
				_float_text(e.id, "Combo!", UiKit.LIT)
				var bw: Walker = walkers[e.id]
				get_tree().create_timer(0.25).timeout.connect(func(): bw.play("1H_Melee_Attack_Chop", 0.2))
			"steady":
				_float_text(e.id, "Steady", Color("9fd3ff"))
			"parry":
				walkers[e.id].hide_ring()
				walkers[e.id].play("Block_Attack")
				walkers[e.id].puppet.flash(UiKit.LIT, 0.3)
				_float_text(e.id, "Parry!" if not e.big else "Great parry!", UiKit.LIT)
				_puppet_do(e.foe, "Hit_B")
				camera.shake(0.18 if e.big else 0.1, 0.3)
			"bound":
				if e.id == controlled:
					camera.fight_zoom(true)
					if _cut_in_for != e.foe:
						_cut_in_for = e.foe
						camera.cut_in()
						hud.toast("In the fight: each move is a turn. Guard when the ring turns gold!")
			"fled":
				walkers[e.id].hide_ring()
				walkers[e.id].target = Vector3(e.x, 0, e.z)
				_float_text(e.id, "Got away!", Color("bdbdbd"))
				if e.id == controlled:
					camera.fight_zoom(false)
			"fleeFail":
				_float_text(e.id, "Can't get away!", UiKit.BAD)
			"healed":
				refresh = true
				Sound.sfx("heal", _volume_at(e.id))
				_float_text(e.id, "+%d" % e.amount, Color("7cc47f"))
				if walkers.has(e.id):
					walkers[e.id].puppet.flash(Color("7cc47f"), 0.5)
			"acting":
				if walkers.has(e.id):
					walkers[e.id].play({"revive": "Interact", "use": "Interact", "flee": "Dodge_Backward"}.get(e.kind, "Interact"))
			"hit":
				refresh = true
				Sound.sfx("guard" if e.guarded else ("crit" if e.crit else "hit"), _volume_at(e.id))
				var c = z.creatures.get(e.id)
				var foe_side: bool = c != null and c.kind != "quester"
				_float_text(e.id, ("%d" % e.amount) + (" (guarded)" if e.guarded else "") + ("!" if e.crit else ""),
					Color("bdbdbd") if e.guarded else (UiKit.LIT if foe_side else Color("cc4020")))
				if walkers.has(e.id):
					walkers[e.id].hide_ring()
					if e.guarded:
						walkers[e.id].play_block_hit()
					else:
						walkers[e.id].play_flinch()
					if e.id == controlled and int(e.amount) >= 8:
						camera.shake(0.15, 0.35)
				elif c != null and c.kind == "monster" and _site.get(e.id) is Puppet:
					_site[e.id].flash(Color("ffffff"), 0.18)
					if c.state not in ["attack", "flee"]:
						_puppet_do(e.id, "Hit_A")
				elif _site.has(e.id):
					_shake(_site[e.id])
			"miss":
				_float_text(e.target, "miss", Color("bdbdbd"))
				if walkers.has(e.target):
					walkers[e.target].hide_ring()
			"whiff":
				if not walkers.has(e.id):
					_float_text(e.id, "whiff", Color("bdbdbd"))
			"guardBroken":
				_float_text(e.id, "Guard broken!", UiKit.BAD)
			"windup":
				_monster_windup(e)
				if walkers.has(e.target) and Game.mine.has(e.target):
					walkers[e.target].show_ring(float(e.ticks) / Zone.TICK_RATE, float(e.window) / Zone.TICK_RATE)
				if Game.mine.has(e.target) and (e.target != controlled or Game.autoplay):
					_plan_parry(e.target, int(e.window))
			"aggro":
				var p = _site.get(e.id)
				if e.get("from", "lurk") == "lurk":
					hud.banner("%s stirs!" % z.creatures[e.id].name, UiKit.BAD)
					if p is Puppet:
						p.release("Skeletons_Awaken_Floor" if p.anim.has_animation("Skeletons_Awaken_Floor") else "")
				elif e.get("why", "") == "noticed" and _near_me(e.id):
					hud.banner("%s spots you!" % z.creatures[e.id].name, UiKit.BAD)
				_eyes(e.id, 0.7)
			"callAllies":
				if _near_me(e.id):
					hud.banner("%s calls for help!" % z.creatures[e.id].name, UiKit.BAD)
				_puppet_do(e.id, "Cheer")
			"giveUp":
				_eyes(e.id, 0.25)
			"settle":
				var p = _site.get(e.id)
				if e.get("mode", "lurk") == "lurk" and p is Puppet and p.anim.has_animation("Skeletons_Inactive_Floor_Pose"):
					p.position = Vector3(z.creatures[e.id].pos.x, 0, z.creatures[e.id].pos.y)
					p.hold("Skeletons_Inactive_Floor_Pose")
					_eyes(e.id, 0.0)
			"hostile":
				var old = _site.get(e.id)
				if is_instance_valid(old):
					old.queue_free()
				# The event can beat the delta that makes them a monster here:
				# a person who picks a fight fights as the monster named after them.
				var foe: Dictionary = z.creatures[e.id].duplicate()
				foe.type = foe.get("type", e.id)
				foe.mode = "fight"
				_site[e.id] = scenery.make_monster(foe)
				_site[e.id].position = Vector3(foe.pos.x, 0, foe.pos.y)
				hud.close_talk()
				hud.banner("%s attacks!" % z.creatures[e.id].name, UiKit.BAD)
			"flee":
				var p = _site.get(e.id)
				if p is Puppet:
					if e.how == "collapse":
						p.hold("Death_C_Pose" if p.anim.has_animation("Death_C_Pose") else "Death_A_Pose",
							"Death_C_Skeletons" if p.anim.has_animation("Death_C_Skeletons") else "Death_A")
						_eyes(e.id, 0.0)
					else:
						p.hold("Sit_Floor_Idle", "Sit_Floor_Down")
				for id in walkers:
					walkers[id].hide_ring()
					if not walkers[id].downed:
						walkers[id].play("Cheer")
				camera.fight_zoom(false)
			"gone":
				var p = _site.get(e.id)
				if is_instance_valid(p):
					var t := create_tween()
					t.tween_interval(1.0)
					t.tween_property(p, "scale", Vector3(1, 0.01, 1), 0.6)
					t.tween_callback(p.queue_free)
			"vanish":
				_vanish(e)
			"aside":
				_step_aside(e)
			"cleared":
				hud.banner("The way is clear")
				var n = _site.get(e.id)
				if is_instance_valid(n):
					var t := create_tween()
					t.tween_property(n, "scale", Vector3(1, 0.01, 1), 1.0)
					t.tween_callback(n.queue_free)
				var wall = _site.get("wall_" + e.id)
				if is_instance_valid(wall):
					wall.queue_free()
				if e.id == "logjam" and _site.has("wheel"):
					_site.wheel_turning = true
			"downed":
				refresh = true
				Sound.sfx("down", _volume_at(e.id))
				hud.banner("%s is down!" % z.creatures[e.id].name, UiKit.BAD)
				if e.id == controlled:
					_switch()
			"revived", "status", "recovered", "purse", "powUp", "lostItem":
				refresh = true
			"floorClock":
				hud.banner(e.text, UiKit.BAD)
				hud.log_line("[color=#e07a5f]%s Don't linger.[/color]" % e.text)
			"spawned":
				hud.banner(e.text, UiKit.BAD)
				if e.t == "status":
					_float_text(e.id, e.name, UiKit.BAD)
				if e.t == "purse" and e.owner == Game.client.name:
					_float_text(controlled, "%+d Bol" % e.change, Color("f2c14e"))
			"warded":
				_float_text(e.id, "Warded", Color("9fd3ff"))
			"rested":
				refresh = true
				if e.owner == Game.client.name:
					hud.banner("Rested", Color("7cc47f"))
			"linkOffer":
				if Game.client.name == e.owner:
					hud.toast("%s holds out a hand. Open their ring to take it." % z.creatures[e.id].name)
			"linked", "unlinked", "rank":
				_refresh_ui()
			"linkCost":
				if Game.mine.has(e.id):
					_float_text(e.id, "-%d POW" % int(e.pow), Color("7fb2ff"))
			"hired", "dismissed":
				refresh = true
			"dialogue":
				if Game.mine.has(e.speaker):
					hud.open_talk(e.name, z.creatures[e.speaker].name, e.text, e.choices)
			"talkResult":
				hud.talk_reply(e.text)
				refresh = true
				if e.win:
					get_tree().create_timer(2.5).timeout.connect(hud.close_talk)
			"say":
				var how := "talk"
				if e.has("scene"):
					how = "mine" if e.scene == Game.client.name else "theirs"
				hud.say(e.name, e.text, _node_of(e.id), how)
			"sceneStart":
				if e.owner == Game.client.name:
					_scene = true
					_scene_music = []
					hud.menus.clear()
					hud.close_talk()
					engage = ""
					if walkers.has(controlled):
						walkers[controlled].target = null
			"sceneEnd":
				if hud.balloon.mode == ("mine" if e.owner == Game.client.name else "theirs"):
					hud.balloon.close()
				if e.owner == Game.client.name:
					_scene = false
					_scene_music = []
					camera.unfocus(20)
			"camera":
				if e.owner == Game.client.name:
					if e.get("reset", false):
						camera.unfocus(int(e.ticks))
					else:
						camera.focus(Vector3(e.x, 0, e.z), int(e.ticks))
			"fade":
				if e.owner == Game.client.name:
					hud.fade(e.to == "out", float(e.ticks) / Zone.TICK_RATE)
			"music":
				if e.owner == Game.client.name:
					if e.slot == "jingle":
						Sound.jingle(e.track)
					else:
						_scene_music = [e.slot, e.track if e.track != "" else e.slot]
			"sfx":
				Sound.sfx(e.name, _volume_at(e.get("id", "")))
			"gotItem":
				refresh = true
				_float_text(e.id, "+ " + e.name, Color("9fd3ff"))
				if Game.mine.has(e.id):
					Sound.jingle("item")
					_auto_equip(e)
			"bagFull":
				_float_text(e.id, "Bag full!", UiKit.BAD)
			"equipped", "itemUsed", "gave", "dropped":
				refresh = true
				if e.t == "itemUsed":
					Sound.sfx("heal", _volume_at(e.id))
			"exp":
				refresh = true
				if Game.mine.has(e.id) and int(e.amount) > 0:
					_float_text(e.id, "+%d Exp" % int(e.amount), Color("f2c14e"))
			"level":
				refresh = true
				if Game.mine.has(e.id):
					hud.level_up(z.creatures[e.id].name if z.creatures.has(e.id) else e.id, int(e.level), e.gains, e.get("learned", []))
				if walkers.has(e.id):
					walkers[e.id].play("Cheer")
					walkers[e.id].puppet.flash(UiKit.LIT, 0.6)
			"levelDown":
				refresh = true
			"flag":
				refresh = true
				if e.flag == "altarLit" and e.on:
					Sound.sfx("chime")
					if _site.has("altar_lamp"):
						scenery.set_lantern(_site.altar_lamp, true)
				if e.flag == "gravesDone" and _site.has("grave_lantern"):
					for n in _site.grave_lantern:
						n.visible = true
			"learned":
				hud.banner("New: %s" % e.title, Color("9fd3ff"))
				hud.toast("Press M to see it in your journal.")
			"step":
				hud.toast("Journal: %s" % e.text)
			"incident":
				hud.banner(("%s: done!" if e.state == "done" else "%s: failed") % e.title,
					UiKit.LIT if e.state == "done" else UiKit.BAD)
			"stage":
				hud.banner("The world is changing...", Color("c9a0ff"))
			"board":
				hud.toggle_journal(Game.story, true)
			"travel":
				if e.owner == Game.client.name:
					Sound.sfx("whoosh", 0.6)
					_travel(e)
			"entered":
				print("[net] in %s as %s with %d creatures" % [Game.zone.map, Game.client.name, Game.zone.creatures.size()])
				_busy = false
				_enter_map()
			"welcome":
				hud.hide_title()
			"refused":
				hud.show_title(Game.has_save())
				hud.toast(e.why)
			"disconnected":
				_busy = true
				_clear_walkers()
				hud.show_title(Game.has_save())
			"appear":
				_sync_walkers()
				refresh = true
				var who: Dictionary = z.creatures[e.ids[0]]
				if who.get("owner", "") != Game.client.name:
					hud.toast("%s has arrived." % who.name)
					print("[net] %s (%s) arrived" % [who.name, who.get("owner", "")])
			"depart":
				print("[net] %s left" % ", ".join(e.ids))
				_sync_walkers()
			"wiped":
				hud.banner("Everything goes dark...", UiKit.BAD)
				# What happened, so a faint is never a mystery.
				if not e.get("recap", []).is_empty() and Zone.mine(z, Game.client.name).size() > 0:
					hud.log_line("[color=#e07a5f]What happened:[/color]")
					for rl in e.recap:
						hud.log_line("   " + rl)
			"packLeft":
				if e.owner == Game.client.name:
					refresh = true
					if int(e.items) > 0 or int(e.bol) > 0:
						hud.log_line("[color=#f2c14e]Your pack (%d things%s) is still on %s. Go back for it, or a friend can find it for you. It's on the notice board.[/color]"
							% [int(e.items), ", %d Bol" % int(e.bol) if int(e.bol) > 0 else "", e.name])
					if int(e.safe) > 0:
						hud.log_line("Your valuables were taken to the lost-property keeper in town.")
			"packFound":
				refresh = true
				if e.own:
					hud.banner("Your pack! Everything's here.", UiKit.LIT)
				else:
					hud.banner("Found %s's pack. Sent home to them." % e.name, UiKit.LIT)
			"banked":
				if e.owner == Game.client.name:
					refresh = true
					hud.banner("Made it out: %d Bol banked" % int(e.amount), UiKit.LIT)
			"ending":
				_busy = true
				hud.show_ending(e.title, e.text, e.outcomes, Game.story)
	if refresh:
		_refresh_ui()


func _narrate(e: Dictionary, z: Dictionary) -> String:
	var n := func(id) -> String: return z.creatures[id].name if z.creatures.has(id) else str(id)
	match e.t:
		"status":
			return "[color=#e07a5f]%s is %s.[/color]" % [n.call(e.id), String(e.name).to_lower()]
		"downed":
			return "[color=#e07a5f]%s goes down![/color]" % n.call(e.id)
		"revived":
			return "%s is back on their feet." % n.call(e.id)
		"linked":
			var names: Array = e.chain.filter(func(id): return z.creatures.has(id)).map(func(id): return z.creatures[id].name)
			return "%s hold hands." % " and ".join(names)
		"unlinked":
			return "%s lets go." % n.call(e.id)
		"hired":
			return "%s joins the party." % e.name
		"dismissed":
			return "%s leaves the party." % e.name
		"rested":
			return "The party rests and recovers." if e.owner == Game.client.name else ""
		"aggro":
			match e.get("why", ""):
				"called":
					return ""
				"hurt", "cornered":
					return "%s turns to fight!" % n.call(e.id) if e.get("from", "") in ["watch", "run"] else ""
			return "%s clatters up out of the earth." % n.call(e.id) if e.get("from", "lurk") == "lurk" else "%s spots the party." % n.call(e.id)
		"callAllies":
			return "%s calls %d more to the fight!" % [n.call(e.id), e.ids.size()]
		"giveUp":
			return "%s gives up the chase." % n.call(e.id)
		"flee":
			return "%s is beaten." % n.call(e.id)
		"cleared":
			return e.how
		"say":
			return "[i]%s: %s[/i]" % [e.name, Balloon.parse(e.text).pages.map(func(p): return p.text).reduce(func(x, y): return x + " " + y)]
		"gotItem":
			return "%s gets %s." % [n.call(e.id), e.name]
		"bagFull":
			return "%s has no room for %s." % [n.call(e.id), e.name]
		"equipped":
			return "%s puts on %s." % [n.call(e.id), e.name] if e.item != "" else "%s takes off their %s gear." % [n.call(e.id), e.slot]
		"itemUsed":
			return "%s uses %s%s." % [n.call(e.id), e.name, "" if e.target == e.id else " on " + n.call(e.target)]
		"gave":
			return "%s hands %s to %s." % [n.call(e.id), e.name, n.call(e.to)]
		"level":
			return "[b][color=#f2c14e]%s reaches level %d![/color][/b]" % [n.call(e.id), e.level]
		"levelDown":
			return "[color=#e07a5f]%s falls back to level %d.[/color]" % [n.call(e.id), e.level]
		"looted":
			return ""
		"talkResult":
			return "[i]%s[/i]" % e.text
		"wiped":
			if WorldDef.MAPS[e.map].has("gen"):
				return "[color=#e07a5f]Everyone has fallen... You wake in town. Your banked coin is safe.[/color]"
			return "[color=#e07a5f]Everyone has fallen... You wake in town, and half your coin is gone.[/color]"
		"recovered":
			return "%s is no longer %s." % [n.call(e.id), String(WorldDef.STATUSES[e.status].name).to_lower()]
		"lostItem":
			return "%s hands over %s." % [n.call(e.id), e.name]
		"learned":
			return "[color=#9fd3ff]New in your journal: %s.[/color]" % e.title
		"incident":
			return "[b]%s: %s.[/b]" % [e.title, "done" if e.state == "done" else "failed"]
		"ending":
			return "[b]%s.[/b] %s" % [e.title, e.text]
		"stage":
			return "[color=#c9a0ff]The world is changing. Trouble left alone grows.[/color]"
		"travel":
			return "The party heads for %s." % e.name if e.how == "walk" else ""
	return ""


func _refresh_ui() -> void:
	if not Game.zone.is_empty():
		var z: Dictionary = Game.zone
		hud.refresh_party({"order": Game.mine.filter(func(id): return z.creatures.has(id)), "creatures": z.creatures}, controlled, Game.story)


func _update_prompt(z: Dictionary, me: Dictionary) -> void:
	var text := ""
	var near_foe = Zone._nearest(me.pos, Zone.hostiles(z))
	var it := {}
	if me.state == "downed":
		text = "%s has fallen. Tab to switch; a friend can help them up from their ring." % me.name
	elif me.state == "brace":
		var foe: Dictionary = z.creatures[me.foe]
		var heavy: bool = Zone.stats(foe).moves.get(foe.act.get("move", ""), {}).get("breaks_guard", false)
		text = "Guard when the ring at your feet turns gold!" + ("  It's a heavy blow!" if heavy else "")
	elif Zone.bound(me):
		text = "Choose from the ring: turn it, and confirm (E) or tap."
	elif Zone._ahead(z, me) != null:
		text = "Holding hands: %s leads. Let go from your ring (R) to walk alone." % Zone._ahead(z, me).name
	else:
		var t := commands.target()
		if not t.is_empty():
			it = {"id": t.id, "ok": true}
			var c: Dictionary = z.creatures[t.id]
			text = "E  %s" % c.name
			if t.kind == "foe":
				text = "E  %s (keep your distance, or fight)" % c.name
			elif t.kind == "thing":
				var near := Zone.interactable(z, me)
				text = ("E  " if near.ok else "") + near.prompt
			elif t.kind == "obstacle":
				text = "E  %s" % c.thing.prompt.trim_prefix("J").strip_edges()
	hud.prompt(text)
	# Homeland's pointed-at marker: a little bobbing gem over what E would use.
	var node = _node_of(it.get("id", "")) if it.get("ok", false) else null
	_pointer.visible = node != null
	if node != null:
		var top := 2.3 if not walkers.has(it.id) else 0.9
		_pointer.global_position = node.global_position + Vector3(0, top + sin(Time.get_ticks_msec() / 200.0) * 0.12, 0)
		_pointer.rotation.y += 0.05


func _interact() -> void:
	var z: Dictionary = Game.zone
	if hud.panel_open() or z.is_empty():
		return
	var it := Zone.interactable(z, z.creatures[controlled])
	if it.is_empty():
		return
	if not it.ok:
		hud.toast(it.prompt)
		return
	Game.request(controlled, {"type": "interact", "target": it.id})


# ---------------------------------------------------------------- scenes, sound

func _scene_request(req: Dictionary) -> void:
	for id in Game.mine:
		if Game.zone.creatures.has(id):
			Game.request(id, req)
			return


func _on_paged() -> void:
	if _scene:
		_scene_request({"type": "page"})


func _autoplay_scene(delta: float) -> void:
	_scene_press -= delta
	if _scene_press <= 0.0 and hud.balloon.wants_press():
		_scene_press = 0.6
		hud.balloon.press()


## Effects are louder near the camera's subject (Homeland only plays what's
## close enough to matter).
func _volume_at(id: String) -> float:
	var n = _node_of(id)
	if n == null or not walkers.has(controlled):
		return 0.8
	var d: float = n.global_position.distance_to(walkers[controlled].global_position)
	return clampf(1.0 - d / 40.0, 0.15, 1.0)


func _update_music(z: Dictionary, me: Dictionary) -> void:
	var fighting := false
	var danger := false
	for id in Game.mine:
		var q = z.creatures.get(id)
		if q == null:
			continue
		if Zone.bound(q):
			fighting = true
			if float(q.hp) / float(q.hpMax) < 0.3:
				danger = true
		if q.state == "downed":
			danger = fighting or danger
	if not _scene_music.is_empty() and not fighting:
		Sound.music(_scene_music[0], _scene_music[1])
		return
	var pick := Sound.slot_for(fighting, danger, false, z.map)
	Sound.music(pick[0], pick[1])


## Autoplay (and only autoplay) puts on gear it picks up, if it's better.
func _auto_equip(e: Dictionary) -> void:
	if not Game.autoplay or not Items.is_wearable(e.item):
		return
	var q = Game.zone.creatures.get(e.id)
	if q == null or Zone.bound(q):
		return
	var gain := Items.change(q.sheet, e.item)
	var score := 0.0
	for k in gain:
		score += gain[k]
	if score > 0.0:
		Game.request(e.id, {"type": "equip", "item": e.item})


# ---------------------------------------------------------------- travel

func _travel(e: Dictionary) -> void:
	_busy = true
	hud.close_all()
	if e.how == "lamp":
		hud.banner("By lamp-light...", UiKit.LIT)
	var slow: bool = e.how == "wake"
	await hud.fade(true, 0.9 if slow else 0.45)
	if slow:
		await get_tree().create_timer(0.6).timeout
	var held := Game.arrive()
	_enter_map()
	await hud.fade(false, 0.6)
	if not Game.story.ended:
		_busy = false
	if not held.is_empty():
		_on_events(held)


# ---------------------------------------------------------------- performing

## Text over a creature (Homeland's floating text): only for things near
## enough to matter; numbers pop as damage.
func _float_text(id: String, text: String, color: Color) -> void:
	var node = _node_of(id)
	if node == null:
		return
	if walkers.has(controlled) and node.global_position.distance_to(walkers[controlled].global_position) > FLOAT_RANGE:
		return
	hud.floats.add(id, node, text, color, text.left(1).is_valid_int())


## Is this creature close enough to the player for a banner to matter?
func _near_me(id: String) -> bool:
	var n = _node_of(id)
	return n != null and walkers.has(controlled) and n.global_position.distance_to(walkers[controlled].global_position) < 18.0


func _node_of(id: String) -> Variant:
	if walkers.has(id):
		return walkers[id]
	var n = _site.get(id)
	return n if is_instance_valid(n) else null


func _sync_creatures(delta: float, z: Dictionary) -> void:
	for c in z.creatures.values():
		# Things left mid-visit (a fallen party's pack) appear for those here.
		if c.kind == "object" and c.state != "gone" and not _site.has(c.id) and c.get("thing", {}).has("look"):
			scenery.thing_node(c)
		if c.kind != "monster" or c.state in ["flee", "gone"]:
			continue
		var node = _site.get(c.id)
		if node == null:
			# Arrived after the place was built (a floor's clock sent it).
			node = scenery.make_monster(c)
			node.position = Vector3(c.pos.x, 0, c.pos.y)
			_site[c.id] = node
		if not (node is Puppet):
			continue
		var v := Game.client.view(c.id)
		var want := Vector3(v[0].x, 0, v[0].y)
		if c.mode != "lurk":
			node.position = node.position.lerp(want, minf(1.0, delta * 12.0))
			var f: Vector2 = v[1]
			if f.length() > 0.1:
				node.rotation.y = lerp_angle(node.rotation.y, atan2(f.x, f.y), minf(1.0, delta * 10.0))
		var speed: float = (node.position - _last_pos.get(c.id, node.position)).length() / maxf(delta, 0.001)
		_last_pos[c.id] = node.position
		node.locomote(speed)
	if _site.get("wheel_turning", false):
		_site.wheel.rotation.x += delta * 1.2


func _puppet_do(id: String, anim_name: String, contact_s := -1.0) -> void:
	var p = _site.get(id)
	if p is Puppet:
		p.act(anim_name, contact_s)


func _eyes(id: String, energy: float) -> void:
	var p = _site.get(id)
	if p is Puppet and p.has_node("Eyes"):
		create_tween().tween_property(p.get_node("Eyes"), "light_energy", energy, 0.6)


## The foe's wind-up is the telegraph: its attack animation, timed to land
## exactly on the hit frame. Heavy blows flash its eyes red.
func _monster_windup(e: Dictionary) -> void:
	var secs := float(e.ticks) / Zone.TICK_RATE
	_puppet_do(e.id, e.anim, secs)
	var p = _site.get(e.id)
	if e.breaks_guard and p is Puppet and p.has_node("Eyes"):
		var eyes: OmniLight3D = p.get_node("Eyes")
		var t := create_tween()
		t.tween_property(eyes, "light_color", Color("ff4040"), 0.15)
		t.tween_interval(secs)
		t.tween_property(eyes, "light_color", Color("7dffb0"), 0.3)


func _perform_technique(e: Dictionary) -> void:
	var w: Walker = walkers[e.id]
	_float_text(e.id, e.name, Color("f2c14e"))
	var first: float = float(e.hits[0]) / Zone.TICK_RATE if not e.hits.is_empty() else -1.0
	match e.tech:
		"double", "flurry":
			w.play("1H_Melee_Attack_Slice_Diagonal", first)
			get_tree().create_timer(float(e.hits[0] + 2) / Zone.TICK_RATE).timeout.connect(
				func(): w.play("1H_Melee_Attack_Slice_Horizontal", float(e.hits[1] - e.hits[0] - 2) / Zone.TICK_RATE))
		"venom", "breaker":
			w.play("1H_Melee_Attack_Stab", first)
		"sweep":
			w.play("2H_Melee_Attack_Spin", first)
		"heal", "raise":
			w.play("Spellcast_Long")
		_:
			w.play("Spellcast_Shoot", first)
	if not e.beat.is_empty() and e.id == controlled:
		# The beat: hit attack again as the ring closes on you.
		w.show_ring(float(e.beat[1]) / Zone.TICK_RATE, float(e.beat[1] - e.beat[0]) / Zone.TICK_RATE)


func _vanish(e: Dictionary) -> void:
	var n = _site.get(e.id)
	if not is_instance_valid(n):
		return
	if n is Puppet and e.kind == "monster":
		n.hold("Death_C_Pose" if n.anim.has_animation("Death_C_Pose") else "Death_A_Pose",
			"Death_C_Skeletons" if n.anim.has_animation("Death_C_Skeletons") else "Death_A")
		_eyes(e.id, 0.0)
	var t := create_tween()
	t.tween_interval(1.4)
	t.tween_property(n, "scale", Vector3(1, 0.01, 1), 0.8)
	t.tween_callback(n.queue_free)
	if e.kind == "monster":
		camera.fight_zoom(false)


func _step_aside(e: Dictionary) -> void:
	var wall = _site.get("wall_" + e.id)
	if is_instance_valid(wall):
		wall.queue_free()
	var k = _site.get(e.id)
	if not (k is Puppet):
		return
	var to := Vector3(e.x, 0, e.z)
	k.rotation.y = atan2(to.x - k.position.x, to.z - k.position.z)
	k.locomote(2.0)
	var t := create_tween()
	t.tween_property(k, "position", to, 1.0)
	t.tween_callback(func():
		k.locomote(0.0)
		k.rotation.y = atan2(-to.x, 0.0))


func _shake(node: Node3D) -> void:
	if not is_instance_valid(node):
		return
	var x := node.position.x
	var t := create_tween()
	t.tween_property(node, "position:x", x + 0.15, 0.05)
	t.tween_property(node, "position:x", x - 0.15, 0.05)
	t.tween_property(node, "position:x", x, 0.05)


func _make_pointer() -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var p := PrismMesh.new()
	p.size = Vector3(0.32, 0.4, 0.32)
	m.mesh = p
	m.rotation.x = PI  # point down
	m.material_override = World.glow(Color("ffe28a"), 2.0)
	m.visible = false
	return m


# ---------------------------------------------------------------- building

static func mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	return m


static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var m := mat(color)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m


func _register_inputs() -> void:
	var keys := {
		"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
		"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
		"interact": [KEY_E, KEY_ENTER, KEY_SPACE, KEY_J], "switch": [KEY_TAB, KEY_Q], "journal": [KEY_M], "chat": [KEY_T], "menu": [KEY_R],
	}
	var pads := {"interact": JOY_BUTTON_A, "menu": JOY_BUTTON_X, "switch": JOY_BUTTON_Y, "journal": JOY_BUTTON_BACK}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
		if pads.has(action):
			var jb := InputEventJoypadButton.new()
			jb.button_index = pads[action]
			InputMap.action_add_event(action, jb)
	for pair in [["move_left", JOY_AXIS_LEFT_X, -1.0], ["move_right", JOY_AXIS_LEFT_X, 1.0], ["move_up", JOY_AXIS_LEFT_Y, -1.0], ["move_down", JOY_AXIS_LEFT_Y, 1.0]]:
		var jm := InputEventJoypadMotion.new()
		jm.axis = pair[1]
		jm.axis_value = pair[2]
		InputMap.action_add_event(pair[0], jm)


# ---------------------------------------------------------------- dev aids

## The next thing autoplay wants: {map, thing, choice}. A full telling,
## taken in an order of its own choosing, through the same inputs a player has.
func _next_goal(v: Dictionary) -> Dictionary:
	var f := func(x): return WorldState.flag(v, x)
	if not f.call("elderIntro"):
		return {"map": "town", "thing": "elder"}
	if not f.call("villagerGraves"):
		return {"map": "town", "thing": "villager"}
	if Game.mine.size() < 2 and WorldState.bol(v, Game.client.name) >= WorldDef.HIRE_COST:
		return {"map": "town", "thing": "hiring", "choice": "mage"}
	if not f.call("millDone") and not f.call("millFailed"):
		if not f.call("jamCleared"):
			return {"map": "farm", "thing": "logjam"}
		return {"map": "farm", "thing": "miller"}
	if not f.call("altarLit"):
		if not f.call("thicketCut"):
			return {"map": "road", "thing": "thicket"}
		if not f.call("gateOpen"):
			return {"map": "road", "thing": "gatekeeper", "choice": "flour" if f.call("millDone") else "pay"}
		return {"map": "altar", "thing": "altarstone"}
	if not f.call("gravesDone"):
		if not f.call("stoneRead"):
			return {"map": "hills", "thing": "stone"}
		if not f.call("hasLantern"):
			return {"map": "marsh", "thing": "thief", "choice": "curse"}
		return {"map": "hills", "thing": "tomb"}
	return {"map": "town", "thing": "healer"}


func _autoplay(delta: float, z: Dictionary, me: Dictionary) -> void:
	if hud.panel_open() and not commands.fight_ring_open():
		hud.autoplay_panels(controlled, z)
		return
	if Game.story.ended:
		return
	if not walkers.has(controlled):
		return
	# Hold hands with the companion once it's hired (it trails behind).
	for id in Game.mine:
		var q = z.creatures.get(id)
		if q != null and id != controlled and q.state != "downed" and not Zone.bound(me) \
				and WorldState.chain_of(z.world, controlled).is_empty() and me.pos.distance_to(q.pos) < WorldDef.LINK_RANGE:
			Game.request(controlled, {"type": "link", "target": id})
			break
	var w: Walker = walkers[controlled]
	# Fight whatever is fighting us.
	var foe = Zone._nearest(me.pos, Zone.hostiles(z))
	if foe != null and me.pos.distance_to(foe.pos) < 16.0:
		if not Zone.bound(me) and int(me.unbind) <= int(z.tick):
			engage = foe.id
		return
	_plan_wait -= delta
	var g := _next_goal(Game.story)
	var gs := "%s/%s on %s" % [g.map, g.thing, z.map]
	if gs != _last_goal:
		_last_goal = gs
		print("  [goal] ", gs, " at ", me.pos.round())
	if z.map != g.map:
		var step := _route(z.map, g.map)
		for e in z.def.exits:
			if e.id == step:
				var via := _path_step(z, me.pos, Zone._v2(e.pos))
				w.target = Vector3(via.x, 0, via.y)
		return
	var t = z.creatures.get(g.thing)
	if t == null or t.state == "gone":
		return
	var stand: Vector2 = t.pos + _approach(z, t)
	if me.pos.distance_to(stand) > 0.9:
		var via := _path_step(z, me.pos, stand)
		w.target = Vector3(via.x, 0, via.y)
		return
	if t.has("thing") and t.thing.kind == "obstacle":
		engage = t.id
		return
	if not Zone.can_act(me) or _plan_wait > 0.0:
		return
	_plan_wait = 0.6
	w.face(Vector3(t.pos.x - me.pos.x, 0, t.pos.y - me.pos.y))
	if g.has("choice"):
		_interact()
		Game.request(controlled, {"type": "talk", "choice": g.choice})
	else:
		_interact()


## Autoplay walks straight where nothing's in the way, and otherwise along
## the map's paths (where nothing grows): the next point to head for on the
## way to `to`, the farthest one along the route it can see.
func _path_step(z: Dictionary, from: Vector2, to: Vector2) -> Vector2:
	# Close by (or with nothing in the way), just walk there: a spot to stand
	# beside a building can read as blocked by the building itself.
	if from.distance_to(to) < 8.0 or _clear_line(from, to):
		return to
	var segs: Array = z.def.get("paths", [])
	if segs.is_empty():
		return to
	var nodes: Array[Vector2] = []
	var edges := {}
	var node_of := func(p: Vector2) -> int:
		for i in nodes.size():
			if nodes[i].distance_to(p) < 1.0:
				return i
		nodes.append(p)
		return nodes.size() - 1
	for sg in segs:
		var a: int = node_of.call(Vector2(sg[0], sg[1]))
		var b: int = node_of.call(Vector2(sg[2], sg[3]))
		edges[a] = edges.get(a, []) + [b]
		edges[b] = edges.get(b, []) + [a]
	var nearest := func(p: Vector2) -> int:
		var best := 0
		for i in nodes.size():
			if nodes[i].distance_to(p) < nodes[best].distance_to(p):
				best = i
		return best
	var start: int = nearest.call(from)
	var goal: int = nearest.call(to)
	var prev := {start: -1}
	var queue := [start]
	while not queue.is_empty():
		var n: int = queue.pop_front()
		if n == goal:
			break
		for m in edges.get(n, []):
			if not prev.has(m):
				prev[m] = n
				queue.append(m)
	if not prev.has(goal):
		return to
	var route: Array[Vector2] = []
	var k := goal
	while k != -1:
		route.push_front(nodes[k])
		k = prev[k]
	route.append(to)
	# The farthest point along the route with nothing in the way.
	for i in range(route.size() - 1, -1, -1):
		if route[i].distance_to(from) > 0.8 and _clear_line(from, route[i]):
			return route[i]
	return route[0]


## Nothing solid between two points, at waist height.
func _clear_line(a: Vector2, b: Vector2) -> bool:
	var space := get_world_3d().direct_space_state
	for side in [-0.3, 0.0, 0.3]:
		var off: Vector2 = (b - a).orthogonal().normalized() * side if a != b else Vector2.ZERO
		var q := PhysicsRayQueryParameters3D.create(Vector3(a.x + off.x, 0.5, a.y + off.y), Vector3(b.x + off.x, 0.5, b.y + off.y), 1)
		if not space.intersect_ray(q).is_empty():
			return false
	return true


## Where to stand to use a thing: on the near side of it, in reach.
func _approach(z: Dictionary, t: Dictionary) -> Vector2:
	match t.id:
		"gatekeeper":
			return Vector2(0, 2.2)
		"logjam":
			return Vector2(0, -1.6)
		"thicket":
			return Vector2(0, 1.8)
		"tomb":
			return Vector2(1.4, 1.0)
		"healer":
			return Vector2(1.2, 0.6)
	var b: Array = z.def.bounds
	var center := Vector2(b[0] + b[2] / 2.0, b[1] + b[3] / 2.0)
	return (center - t.pos).normalized() * 1.4 if center.distance_to(t.pos) > 0.5 else Vector2(0, 1.4)


## The exit to take from `from` toward `to` (breadth-first over the exits).
func _route(from: String, to: String) -> String:
	var first := {}
	var queue: Array = [from]
	var seen := {from: true}
	while not queue.is_empty():
		var m: String = queue.pop_front()
		for e in WorldDef.MAPS[m].exits:
			if seen.has(e.to):
				continue
			seen[e.to] = true
			first[e.to] = first.get(m, e.id)
			if e.to == to:
				return first[e.to]
			queue.append(e.to)
	return ""


## `-- --shot=/path.png [--shot-after=3]` saves a screenshot and quits;
## `--shots=DIR --every=S` saves one every S seconds.
## Dev: skip the scene, then open the command ring and the backpack (for
## screenshots of the menus).
func _demo_menus(at: float) -> void:
	await get_tree().create_timer(at).timeout
	if _scene:
		_scene_request({"type": "skip"})
	# Walk up to the villager and open her ring, as a tap would.
	for i in 200:
		await get_tree().process_frame
		if _scene or controlled == "" or not Game.zone.creatures.has("villager"):
			continue
		var v: Dictionary = Game.zone.creatures.villager
		walkers[controlled].global_position = Vector3(v.pos.x + 1.4, 0, v.pos.y + 0.8)
		if commands.target().get("id", "") == "villager":
			break
	commands.act()
	await get_tree().create_timer(0.6).timeout
	if hud.menus.is_open():
		hud.menus.top().menu_input("right")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--demo-shot="):
			await get_tree().create_timer(1.0).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1))
			get_tree().quit()


## Dev: floating text stacking over a Quester, then the options screen.
func _demo_polish(at: float) -> void:
	await get_tree().create_timer(at).timeout
	if _scene:
		_scene_request({"type": "skip"})
	await get_tree().create_timer(0.8).timeout
	for t in [["14", Color("cc4020")], ["Combo!", UiKit.LIT], ["9", Color("cc4020")], ["+12 Exp", Color("f2c14e")]]:
		_float_text(controlled, t[0], t[1])
		await get_tree().create_timer(0.25).timeout
	await get_tree().create_timer(1.6).timeout
	hud.menus.push(OptionsMenu.new())


## Dev: skip the scene and send the party down into the Hollow Cave
## (`--demo-cave=S`, or `--demo-cave=S --floor=cave3`).
func _demo_cave(at: float) -> void:
	if Game.host == null:
		_begin(true, false)
	await get_tree().create_timer(at).timeout
	if _scene:
		_scene_request({"type": "skip"})
	await get_tree().create_timer(0.5).timeout
	var to := "cave1"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--floor="):
			to = a.get_slice("=", 1)
	var h: Host = Game.host
	var from: String = h.clients[Game.LOCAL].map
	h._route(from, [{"t": "travel", "owner": "host", "from": from, "to": to, "how": "walk", "name": WorldDef.MAPS[to].name}])
	# `--demo-faint=S`: S seconds later the party falls, carrying a few things.
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--demo-faint="):
			await get_tree().create_timer(float(a.get_slice("=", 1))).timeout
			var z: Dictionary = h.zones[to]
			h.world.accounts.host.dive = 12
			for id in Zone.mine(z, "host"):
				z.creatures[id].sheet.bag.append_array(["salve", "bread", "silver"])
				z.creatures[id].hp = 4
				h._route(to, Zone._damage(z, z.creatures[id], 6, "hunger"))
			await get_tree().create_timer(6.0).timeout
			print(hud.feed_text())


func _handle_dev_args() -> void:
	var args := OS.get_cmdline_user_args()
	var shot := ""
	var after := 3.0
	for a in args:
		if a.begins_with("--shot="):
			shot = a.get_slice("=", 1)
		elif a.begins_with("--shot-after="):
			after = float(a.get_slice("=", 1))
	if Game.autoplay:
		hud.ended.connect(func():
			print(hud.feed_text())
			print("ENDING REACHED")
			get_tree().quit(0))
	for a in args:
		if a.begins_with("--demo-menus="):
			_demo_menus(float(a.get_slice("=", 1)))
		if a.begins_with("--demo-polish="):
			_demo_polish(float(a.get_slice("=", 1)))
		if a.begins_with("--demo-cave="):
			_demo_cave(float(a.get_slice("=", 1)))
	if shot != "":
		await get_tree().create_timer(after).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
		get_tree().quit()
	for a in args:
		if a.begins_with("--shots="):
			var dir := a.get_slice("=", 1)
			var every := 2.0
			for b in args:
				if b.begins_with("--every="):
					every = float(b.get_slice("=", 1))
			var n := 0
			while true:
				await get_tree().create_timer(every).timeout
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%03d.png" % [dir, n])
				n += 1
