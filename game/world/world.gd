class_name World
extends Node3D
## The client: draws the world, reads input, drives companions, and performs
## what the host (Game) reports. It never decides an outcome. It reports
## positions and sends requests, exactly as a networked console would.
##
## The Vale is many places (ValeDef.MAPS) joined by exits. Walk into an exit
## and the host sends the party on; the screen fades, the next place is
## built, and the area's name comes up, as in Homeland.

const FOLLOW_SPACING := 5
const WIND_PUSH := Vector3(-0.8, 0, 3.4)  # gusts shove you back the way you came
const ACT_LABELS := {"revive": "Helping up...", "search": "Working...", "relight": "Relighting...", "flee": "Backing off...",
	"mend": "Mending...", "give": "..."}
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
	hud.camp_done.connect(func(choices): Game.request(controlled, {"type": "sleep", "choices": choices}))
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
	var calling := "scout"
	for a in args:
		if a.begins_with("--join="):
			join = a.get_slice("=", 1)
		elif a.begins_with("--name="):
			pname = a.get_slice("=", 1)
		elif a.begins_with("--calling="):
			calling = a.get_slice("=", 1)
	if Game.autoplay:
		_begin(true, args.has("--host"))
	elif join != "":
		_on_title("join", {"address": join, "name": pname, "calling": calling})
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
			_begin(true, false)
		"host":
			_begin(not Game.has_save(), true)
		"join":
			_clear_walkers()
			hud.clear_feed()
			if Game.join(data.address, data.name, data.calling) != OK:
				hud.show_title(Game.has_save())
				hud.toast("Couldn't reach %s." % data.address)


## Starts or continues a world on this console.
func _begin(fresh: bool, listen: bool) -> void:
	_clear_walkers()
	hud.close_all()
	hud.clear_feed()
	Game.start_world(fresh, listen)
	if fresh:
		hud.log_line("[b]Day 1. The Waystone has gone dark, and the Festival of Lamps is in seven days.[/b]")
		hud.log_line("Talk to people in the Hollow. Press M for your journal.")
	else:
		hud.log_line("[b]Back in the Vale: day %d.[/b]" % Game.vale.get("day", 1))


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
	hud.set_place(z.def.name, Game.vale)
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
	_drive_engage(z, me)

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
		w.set_guard(c.steady)
		w.set_status(ACT_LABELS.get(c.act.get("kind", ""), "") if c.state == "act" else "")
		var push := Vector3.ZERO
		var ground := Vector2(w.global_position.x, w.global_position.z)
		if z.gust == "gust" and Zone.in_storm(z, ground) and not Zone.sheltered(z, ground):
			push = WIND_PUSH
		if id == controlled:
			if Zone.bound(c):
				_hold_fight_slot(z, w, c)
				if Game.autoplay:
					_fight_ai(delta, z, w, c)
				w.step(delta, Vector3.ZERO)
			else:
				w.step(delta, dir, push)
		else:
			_companion(delta, z, w, c)
			w.step(delta, Vector3.ZERO, push)
		Game.request(id, {"type": "move", "x": w.global_position.x, "z": w.global_position.z, "fx": w.facing.x, "fz": w.facing.z})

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
		if event.is_action_pressed("interact") or event.is_action_pressed("attack") or \
				(event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			hud.balloon.press()
		elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_scene_request({"type": "skip"})
		return
	if event.is_action_pressed("journal"):
		hud.toggle_journal(Game.vale)
		return
	if _busy:
		return
	if (event.is_action_pressed("menu") or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)) \
			and not hud.panel_open() and not hud.level_window_open():
		commands.open_ring()
		return
	if hud.menus.is_open():
		return
	if event.is_action_pressed("attack"):
		_attack()
	elif event.is_action_pressed("interact"):
		_interact()
	elif event.is_action_pressed("switch"):
		_switch()
	elif event.is_action_pressed("guard"):
		_guard()
	elif event.is_action_pressed("technique"):
		_technique()
	elif event.is_action_pressed("flee"):
		Game.request(controlled, {"type": "flee"})
	var pos: Variant = null
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		pos = event.position
	elif event is InputEventScreenTouch and event.pressed:
		pos = event.position
	if pos == null or controlled == "" or hud.panel_open():
		return
	var hit: Variant = Plane(Vector3.UP, 0).intersects_ray(camera.project_ray_origin(pos), camera.project_ray_normal(pos))
	if hit == null:
		return
	# Tapping a foe (or an obstacle) means "go get it".
	var p := Vector2(hit.x, hit.z)
	engage = ""
	for c in Game.zone.creatures.values():
		var foe: bool = c.kind == "monster" or (c.has("thing") and c.thing.kind == "obstacle")
		if foe and Zone.alive(c) and p.distance_to(c.pos) < (1.6 if c.kind == "monster" else 2.6):
			engage = c.id
	if engage == "":
		walkers[controlled].target = hit


func _on_touch(action: String, pressed: bool) -> void:
	if not pressed:
		return
	match action:
		"attack":
			_attack()
		"act":
			_interact()
		"switch":
			_switch()
		"guard":
			_guard()
		"technique":
			_technique()
		"flee":
			Game.request(controlled, {"type": "flee"})
		"journal":
			hud.toggle_journal(Game.vale)


func _attack() -> void:
	if not hud.panel_open():
		Game.request(controlled, {"type": "attack"})


func _guard() -> void:
	if not hud.panel_open():
		Game.request(controlled, {"type": "guard"})


func _technique() -> void:
	if not hud.panel_open():
		Game.request(controlled, {"type": "technique"})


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

	# Help a friend up (mid-fight that's a turn too, and can be answered).
	if not Zone.has(c, "angry"):
		for id in z.order:
			var d: Dictionary = z.creatures[id]
			if d.state != "downed" or id == c.id or here.distance_to(d.pos) > 12.0:
				continue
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
				Game.request(c.id, {"type": "guard"})
		return
	if c.state == "act" and c.act.has("beat") and not c.act.get("pressed", false):
		if c.t >= int(c.act.beat[0]) + 2:
			Game.request(c.id, {"type": "attack"})
		return
	if not Zone.can_act(c) or _ai_cooldown.get(c.id, 0.0) > 0.0:
		return
	_ai_cooldown[c.id] = randf_range(0.5, 1.1)
	var tech := Zone.technique(c)
	var hurt_friend := Zone.standing_party(z).any(func(q): return float(q.hp) / q.hpMax < 0.5)
	if tech.get("id", "") == "mend" and int(c.wild) > 0 and hurt_friend:
		Game.request(c.id, {"type": "technique"})
	elif tech.get("id", "") in ["double", "feint"] and int(c.wild) > 0 and randf() < 0.35:
		Game.request(c.id, {"type": "technique"})
	elif float(c.hp) / c.hpMax < 0.3 and randf() < 0.5:
		Game.request(c.id, {"type": "guard"})
	else:
		Game.request(c.id, {"type": "attack"})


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
					walkers[e.id].play({"revive": "Interact", "search": "PickUp", "relight": "Interact", "give": "Interact",
						"flee": "Dodge_Backward"}.get(e.kind, "Interact"))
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
				hud.banner("%s stirs!" % z.creatures[e.id].name, UiKit.BAD)
				var p = _site.get(e.id)
				if p is Puppet:
					p.release("Skeletons_Awaken_Floor" if p.anim.has_animation("Skeletons_Awaken_Floor") else "")
					_eyes(e.id, 0.7)
			"settle":
				var p = _site.get(e.id)
				if p is Puppet and p.anim.has_animation("Skeletons_Inactive_Floor_Pose"):
					p.position = Vector3(z.creatures[e.id].pos.x, 0, z.creatures[e.id].pos.y)
					p.hold("Skeletons_Inactive_Floor_Pose")
					_eyes(e.id, 0.0)
			"hostile":
				var old = _site.get(e.id)
				if is_instance_valid(old):
					old.queue_free()
				_site[e.id] = scenery.make_monster(z.creatures[e.id])
				_site[e.id].position = Vector3(z.creatures[e.id].pos.x, 0, z.creatures[e.id].pos.y)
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
			"revived", "condition", "recovered", "ember", "purse":
				refresh = true
				if e.t == "condition":
					_float_text(e.id, String(e.cond).capitalize(), UiKit.BAD)
				if e.t == "purse":
					hud.toast("%+d Bol" % e.change)
			"wind":
				_set_wind(e.state)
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
					hud.level_up(z.creatures[e.id].name if z.creatures.has(e.id) else e.id, int(e.level), e.gains)
				if walkers.has(e.id):
					walkers[e.id].play("Cheer")
					walkers[e.id].puppet.flash(UiKit.LIT, 0.6)
			"levelDown":
				refresh = true
			"waystoneLit":
				Sound.sfx("chime")
				if _site.has("waystone_lamp"):
					scenery.set_lantern(_site.waystone_lamp, true)
					_site.camp_fire.visible = true
				if walkers.has(e.id):
					walkers[e.id].play("Cheer")
			"flag":
				refresh = true
				if e.flag == "bonesDone" and _site.has("grave_lantern"):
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
				hud.banner("The Vale is changing...", Color("c9a0ff"))
			"campOpen":
				hud.open_camp({"order": Game.mine, "creatures": z.creatures}, e.name)
			"board":
				hud.toggle_journal(Game.vale, true)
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
				var who: Dictionary = z.creatures[e.ids[0]]
				if who.get("owner", "") != Game.client.name:
					hud.toast("%s has arrived." % who.name)
					print("[net] %s (%s) arrived" % [who.name, who.get("owner", "")])
			"depart":
				print("[net] %s left" % ", ".join(e.ids))
				_sync_walkers()
			"asleep":
				if e.owner == Game.client.name:
					hud.toast("You turn in for the night.")
			"waitingNight":
				hud.toast("Waiting for %d other player%s to sleep..." % [e.awake, "" if e.awake == 1 else "s"])
			"wiped":
				hud.banner("Everything goes dark...", UiKit.BAD)
			"ending":
				_busy = true
				hud.show_ending(e.title, e.text, e.outcomes, Game.vale)
	if refresh:
		_refresh_ui()


func _narrate(e: Dictionary, z: Dictionary) -> String:
	var n := func(id) -> String: return z.creatures[id].name if z.creatures.has(id) else str(id)
	match e.t:
		"condition":
			var why: String = {"tired": "worn down", "sick": "chilled to the bone", "hurt": "hurt", "angry": "fuming"}.get(e.cond, "")
			return "[color=#e07a5f]%s is %s (%s).[/color]" % [n.call(e.id), String(e.cond).capitalize(), why]
		"downed":
			return "[color=#e07a5f]%s goes down![/color]" % n.call(e.id)
		"revived":
			return "%s helps %s back up." % [n.call(e.by), n.call(e.id)]
		"aggro":
			return "%s clatters up out of the earth." % n.call(e.id)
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
		"waystoneLit":
			return "[b]%s relights the Waystone. Down the road, the dead lanterns flicker back to life.[/b]" % n.call(e.id)
		"wiped":
			return "[color=#e07a5f]Everything goes dark... You wake at the inn, hurt, a day later.[/color]"
		"recovered":
			return "%s is no longer %s." % [n.call(e.id), e.cond]
		"ember":
			return "%s writes by the firelight and earns an Ember." % n.call(e.id)
		"learned":
			return "[color=#9fd3ff]New in your journal: %s.[/color]" % e.title
		"incident":
			return "[b]%s: %s.[/b]" % [e.title, "done" if e.state == "done" else "failed"]
		"day":
			return "[b]Day %d dawns. %s[/b]" % [e.day, _days_text(int(e.day))]
		"ending":
			return "[b]The Festival of Lamps: %s.[/b] %s" % [e.title, e.text]
		"stage":
			return "[color=#c9a0ff]The Vale is changing. Trouble left alone grows.[/color]"
		"travel":
			return "The party heads for %s." % e.name if e.how == "walk" else ""
		"wind":
			var near: bool = controlled != "" and Zone.in_storm(z, z.creatures[controlled].pos + Vector2(0, -6))
			return "[color=#9fb4d8]The trees start to roar: a gust is coming![/color]" if e.state == "warn" and near else ""
	return ""


static func _days_text(day: int) -> String:
	var left := ValeDef.LAST_DAY - day
	if left < 0:
		return "The Festival of Lamps!"
	if left == 0:
		return "The Festival of Lamps is tomorrow!"
	return "%d days to the Festival of Lamps." % (left + 1)


func _refresh_ui() -> void:
	if not Game.zone.is_empty():
		var z: Dictionary = Game.zone
		hud.refresh_party({"order": Game.mine.filter(func(id): return z.creatures.has(id)), "creatures": z.creatures}, controlled, Game.vale)


func _update_prompt(z: Dictionary, me: Dictionary) -> void:
	var text := ""
	var near_foe = Zone._nearest(me.pos, Zone.hostiles(z))
	var it := {}
	if me.state == "downed":
		text = "%s is down. Tab to switch; someone needs to help them up." % me.name
	elif me.state == "brace":
		var foe: Dictionary = z.creatures[me.foe]
		var heavy: bool = Zone.stats(foe).moves.get(foe.act.get("move", ""), {}).get("breaks_guard", false)
		text = "Guard (K) when the ring turns gold!" + ("  It's a heavy blow!" if heavy else "")
	elif Zone.bound(me):
		var tech := Zone.technique(me)
		var tech_text: String = "  ·  U %s (%d Wild)" % [tech.name, me.wild] if not tech.is_empty() else ""
		text = "J Attack%s  ·  K Steady  ·  L Flee" % tech_text
	elif near_foe != null and me.pos.distance_to(near_foe.pos) < 7:
		text = "Step in to fight, or keep your distance."
	else:
		it = Zone.interactable(z, me)
		if not it.is_empty():
			text = ("E  " if it.ok else "") + it.prompt
		elif Zone.in_storm(z, me.pos) and not Zone.sheltered(z, me.pos):
			text = "Dash from tent to tent when the wind drops."
		elif Zone.in_weather(z, me.pos) and not Zone.sheltered(z, me.pos) and me.exposure > 60:
			text = "The mist seeps into your bones. Stay near the lanterns."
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
	if e.how == "lantern":
		hud.banner("By lantern-light...", UiKit.LIT)
	var slow: bool = e.how in ["morning", "wake"]
	await hud.fade(true, 0.9 if slow else 0.45)
	if slow:
		await get_tree().create_timer(0.6).timeout
	var held := Game.arrive()
	_enter_map()
	if e.how == "morning" or e.how == "wake":
		hud.banner("Day %d" % Game.vale.day, UiKit.LIT)
	await hud.fade(false, 0.6)
	if not Game.vale.ended:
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


func _node_of(id: String) -> Variant:
	if walkers.has(id):
		return walkers[id]
	var n = _site.get(id)
	return n if is_instance_valid(n) else null


func _sync_creatures(delta: float, z: Dictionary) -> void:
	for c in z.creatures.values():
		if c.kind != "monster" or c.state in ["flee", "gone"]:
			continue
		var node = _site.get(c.id)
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
	match e.tech:
		"double":
			w.play("1H_Melee_Attack_Slice_Diagonal", float(e.hits[0]) / Zone.TICK_RATE)
			get_tree().create_timer(float(e.hits[0] + 2) / Zone.TICK_RATE).timeout.connect(
				func(): w.play("1H_Melee_Attack_Slice_Horizontal", float(e.hits[1] - e.hits[0] - 2) / Zone.TICK_RATE))
		"feint":
			w.play("1H_Melee_Attack_Stab", float(e.hits[0]) / Zone.TICK_RATE)
		"mend":
			w.play("Spellcast_Long")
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


func _set_wind(state: String) -> void:
	if not _site.has("rain"):
		return
	var rain: CPUParticles3D = _site.rain
	var streaks: CPUParticles3D = _site.streaks
	match state:
		"calm":
			rain.direction = Vector3(0.1, -1, 0)
			streaks.emitting = false
		"warn":
			streaks.emitting = true
		"gust":
			rain.direction = Vector3(-0.2, -1, 0.9)
			streaks.emitting = true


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
		"attack": [KEY_J, KEY_SPACE], "guard": [KEY_K, KEY_SHIFT],
		"technique": [KEY_U, KEY_I], "flee": [KEY_L],
		"interact": [KEY_E, KEY_ENTER], "switch": [KEY_TAB, KEY_Q], "journal": [KEY_M], "chat": [KEY_T], "menu": [KEY_R],
	}
	var pads := {"attack": JOY_BUTTON_X, "guard": JOY_BUTTON_RIGHT_SHOULDER, "interact": JOY_BUTTON_A,
		"technique": JOY_BUTTON_B, "flee": JOY_BUTTON_LEFT_SHOULDER, "switch": JOY_BUTTON_Y, "journal": JOY_BUTTON_BACK}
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

## The next thing autoplay wants: {map, thing, who, choice}. A full telling,
## taken in an order of its own choosing, through the same inputs a player has.
func _next_goal(v: Dictionary) -> Dictionary:
	var f := func(x): return Vale.flag(v, x)
	if not f.call("wickIntro"):
		return {"map": "hollow", "thing": "wick"}
	if not f.call("tamsinBones"):
		return {"map": "hollow", "thing": "tamsin"}
	if not f.call("millDone") and not f.call("millFailed"):
		if not f.call("jamCleared"):
			return {"map": "mill", "thing": "logjam", "who": "bramm"}
		return {"map": "mill", "thing": "hob"}
	if not f.call("waystoneLit"):
		if not f.call("hasOil") and not f.call("gravelAside"):
			return {"map": "road", "thing": "gravel", "who": "sorrel", "choice": "fever", "via": "bramble"}
		if not f.call("brambleOpen"):
			return {"map": "road", "thing": "bramble", "who": "pip"}
		if not f.call("gravelAside"):
			return {"map": "road", "thing": "gravel", "who": "sorrel", "choice": "fever"}
		return {"map": "rise", "thing": "waystone"}
	if not f.call("bonesDone"):
		if not f.call("stoneRead"):
			return {"map": "barrows", "thing": "stone"}
		if not f.call("hasLantern"):
			return {"map": "mire", "thing": "rook", "who": "sorrel", "choice": "lore"}
		return {"map": "barrows", "thing": "mouth"}
	return {"map": "hollow", "thing": "inn"}


func _autoplay(delta: float, z: Dictionary, me: Dictionary) -> void:
	if hud.panel_open():
		hud.autoplay_panels(controlled, z)
		return
	if Game.vale.ended:
		return
	if not walkers.has(controlled):
		return
	var w: Walker = walkers[controlled]
	# Fight whatever is fighting us.
	var foe = Zone._nearest(me.pos, Zone.hostiles(z))
	if foe != null and me.pos.distance_to(foe.pos) < 16.0:
		if not Zone.bound(me) and int(me.unbind) <= int(z.tick):
			engage = foe.id
		return
	_plan_wait -= delta
	var g := _next_goal(Game.vale)
	var gs := "%s/%s on %s" % [g.map, g.thing, z.map]
	if gs != _last_goal:
		_last_goal = gs
		print("  [goal] ", gs, " at ", me.pos.round())
	if g.has("via") and not Vale.flag(Game.vale, "brambleOpen"):
		g = {"map": "road", "thing": "bramble", "who": "pip"}
	if z.map != g.map:
		var step := _route(z.map, g.map)
		for e in z.def.exits:
			if e.id == step:
				w.target = Vector3(e.pos[0], 0, e.pos[1])
		return
	var t = z.creatures.get(g.thing)
	if t == null or t.state == "gone":
		return
	var stand: Vector2 = t.pos + _approach(z, t)
	if me.pos.distance_to(stand) > 0.9:
		w.target = Vector3(stand.x, 0, stand.y)
		return
	var who: String = g.get("who", controlled)
	if who != controlled and z.creatures[who].state != "downed":
		_set_controlled(who)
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


## Where to stand to use a thing: on the near side of it, in reach.
func _approach(z: Dictionary, t: Dictionary) -> Vector2:
	match t.id:
		"gravel":
			return Vector2(0, 2.2)
		"logjam":
			return Vector2(0, -1.6)
		"bramble":
			return Vector2(0, 1.8)
		"mouth":
			return Vector2(1.4, 1.0)
		"inn":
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
		for e in ValeDef.MAPS[m].exits:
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
	await get_tree().create_timer(0.8).timeout
	commands.open_ring()
	await get_tree().create_timer(0.4).timeout
	hud.menus.top().menu_input("right")
	await get_tree().create_timer(1.6).timeout
	hud.menus.top().menu_input("left")
	await get_tree().create_timer(0.4).timeout
	commands._ring_chosen("items")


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
