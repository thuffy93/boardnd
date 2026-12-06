class_name Mission
extends RefCounted
## Missions: an ordered path of obstacles the Keeper puts in the party's way,
## plus a library of twists to inject when a test fails.
##
## MissionDef (content/missions/*.json): {id, title, brief, path: [ids],
##   library: {id: ObstacleDef}}
## ObstacleDef: {id, kind, title, text, ob, skills: [], twists: [],
##   conflict?: {kind, skill, foes: [Foe]}}
## Mission state: {def, queue, current, done: [{id, result}]}


static func start(def: Dictionary) -> Dictionary:
	for id in def.path:
		assert(def.library.has(id), "mission %s: path names unknown obstacle %s" % [def.id, id])
	return {"def": def, "queue": def.path.duplicate(), "current": null, "done": []}


static func current_obstacle(m: Variant) -> Variant:
	if m == null or m.current == null:
		return null
	return m.def.library.get(m.current)


static func load_def(path: String) -> Dictionary:
	return Json.load_file(path)
