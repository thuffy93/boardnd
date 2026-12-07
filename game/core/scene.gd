class_name Scene
extends RefCounted
## Scripted moments, run by the host inside a zone (Homeland's scripted
## events: balloons with control codes, waits, fades, camera moves, music).
##
## A scene belongs to one player: their Questers can't act while it runs
## (only page and skip), but everyone in the zone sees its balloons. The
## presentation commands (camera, fade, music) carry the owner, so only that
## player's screen follows them. Speech waits on the owner's page press, like
## Homeland's shared scenes, or moves on by itself after 30 seconds a page.
##
## Commands (a list of dicts, see WorldDef.SCENES):
##   {say: who, text}      who = creature id or "$lead"; text may hold markup
##   {wait: ticks}
##   {camera: who|[x,z]|"reset", ticks}
##   {fade: "out"|"in", ticks}
##   {music: slot, track?}  {sfx: name}
##   {ops: [...]}          story effects, as in talk and things
##   {if: cond, then: [...], else: [...]}

const PAGE_TIMEOUT := 900  # Homeland: an unanswered page moves on after 30 s
const PAGE_DEBOUNCE := 10


static func start(z: Dictionary, owner: String, scene_id: String, lead: String) -> Array:
	if z.scenes.has(owner) or not WorldDef.SCENES.has(scene_id):
		return []
	z.scenes[owner] = {"id": scene_id, "lead": lead, "stack": [[WorldDef.SCENES[scene_id], 0]], "wait": 0, "say": false, "up": 0}
	var events: Array = [{"t": "sceneStart", "owner": owner, "scene": scene_id}]
	events.append_array(step(z, owner))
	return events


static func running(z: Dictionary, owner: String) -> bool:
	return z.scenes.has(owner)


## The owner pressed on: the balloon they were reading is done.
static func page(z: Dictionary, owner: String) -> Array:
	var sc = z.scenes.get(owner)
	if sc == null or not sc.say or int(sc.up) < PAGE_DEBOUNCE:
		return []
	sc.say = false
	sc.wait = 0
	return step(z, owner)


## Skip to the end: everything that changes the story still happens.
static func skip(z: Dictionary, owner: String) -> Array:
	var sc = z.scenes.get(owner)
	if sc == null:
		return []
	sc.fast = true
	sc.say = false
	sc.wait = 0
	return step(z, owner)


## One host tick for every running scene.
static func tick(z: Dictionary) -> Array:
	var events: Array = []
	for owner in z.scenes.keys():
		var sc: Dictionary = z.scenes[owner]
		sc.up = int(sc.up) + 1
		if sc.say:
			if int(sc.up) >= int(sc.timeout):
				sc.say = false
				events.append_array(step(z, owner))
		elif int(sc.wait) > 0:
			sc.wait = int(sc.wait) - 1
			if sc.wait == 0:
				events.append_array(step(z, owner))
	return events


## Runs commands until one has to wait (or the scene ends).
static func step(z: Dictionary, owner: String) -> Array:
	var events: Array = []
	var sc: Dictionary = z.scenes[owner]
	var fast: bool = sc.get("fast", false)
	while not sc.stack.is_empty():
		var top: Array = sc.stack.back()
		var cmds: Array = top[0]
		if int(top[1]) >= cmds.size():
			sc.stack.pop_back()
			continue
		var cmd: Dictionary = cmds[top[1]]
		top[1] = int(top[1]) + 1
		if cmd.has("say"):
			if fast:
				continue
			var who := _who(z, sc, cmd.say)
			var c = z.creatures.get(who)
			events.append({"t": "say", "id": who, "name": c.name if c != null else "", "text": cmd.text, "scene": owner})
			sc.say = true
			sc.up = 0
			sc.timeout = PAGE_TIMEOUT * (String(cmd.text).count("▼") + 1)
			return events
		elif cmd.has("wait"):
			if fast:
				continue
			sc.wait = int(cmd.wait)
			return events
		elif cmd.has("camera"):
			if fast:
				continue
			var at = cmd.camera
			var e := {"t": "camera", "owner": owner, "ticks": int(cmd.get("ticks", 20))}
			if at is Array:
				e.x = float(at[0])
				e.z = float(at[1])
			elif at == "reset":
				e.reset = true
			else:
				var c = z.creatures.get(_who(z, sc, at))
				if c == null:
					continue
				e.x = c.pos.x
				e.z = c.pos.y
			events.append(e)
		elif cmd.has("fade"):
			if fast:
				continue
			events.append({"t": "fade", "owner": owner, "to": cmd.fade, "ticks": int(cmd.get("ticks", 15))})
			sc.wait = int(cmd.get("ticks", 15))
			return events
		elif cmd.has("music"):
			events.append({"t": "music", "owner": owner, "slot": cmd.music, "track": cmd.get("track", "")})
		elif cmd.has("sfx"):
			if not fast:
				events.append({"t": "sfx", "name": cmd.sfx, "id": _who(z, sc, cmd.get("at", "$lead"))})
		elif cmd.has("ops"):
			var lead = z.creatures.get(sc.lead)
			if lead != null:
				events.append_array(Zone._ops(z, lead, cmd.ops))
		elif cmd.has("if"):
			var branch: Array = cmd.get("then", []) if WorldState.holds(z.world, cmd.if) else cmd.get("else", [])
			sc.stack.append([branch, 0])
	z.scenes.erase(owner)
	if fast:
		events.append({"t": "camera", "owner": owner, "reset": true, "ticks": 10})
		events.append({"t": "fade", "owner": owner, "to": "in", "ticks": 10})
	events.append({"t": "sceneEnd", "owner": owner})
	return events


static func _who(z: Dictionary, sc: Dictionary, who: String) -> String:
	return sc.lead if who == "$lead" else who
