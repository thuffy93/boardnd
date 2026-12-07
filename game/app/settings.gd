class_name Settings
extends RefCounted
## Player options, kept in user://settings.cfg (Homeland's options: music
## and effect volume, battle zoom; plus text speed and fullscreen).
## Static, so anything can read them; apply() pushes them to the engine.

const PATH := "user://settings.cfg"
const TEXT_SPEEDS := [0.5, 1.0, 1.5, 2.0, 100.0]
const TEXT_SPEED_NAMES := ["Slow", "Normal", "Fast", "Faster", "Instant"]

static var music := 0.8
static var effects := 0.9
static var text_speed := 1  # index into TEXT_SPEEDS
static var fight_zoom := true
static var fullscreen := false
## How often each how-to hint has been shown: hints teach, then step aside.
static var taught := {}


static func text_mult() -> float:
	return TEXT_SPEEDS[clampi(text_speed, 0, TEXT_SPEEDS.size() - 1)]


static func to_dict() -> Dictionary:
	return {"music": music, "effects": effects, "text_speed": text_speed, "fight_zoom": fight_zoom, "fullscreen": fullscreen, "taught": taught}


static func from_dict(d: Dictionary) -> void:
	music = clampf(float(d.get("music", music)), 0.0, 1.0)
	effects = clampf(float(d.get("effects", effects)), 0.0, 1.0)
	text_speed = clampi(int(d.get("text_speed", text_speed)), 0, TEXT_SPEEDS.size() - 1)
	fight_zoom = bool(d.get("fight_zoom", fight_zoom))
	fullscreen = bool(d.get("fullscreen", fullscreen))
	if d.get("taught") is Dictionary:
		taught = d.taught.duplicate()


static func save(path := PATH) -> Error:
	var cf := ConfigFile.new()
	var d := to_dict()
	for k in d:
		cf.set_value("options", k, d[k])
	return cf.save(path)


static func load_from(path := PATH) -> void:
	var cf := ConfigFile.new()
	if cf.load(path) != OK:
		return
	var d := {}
	for k in cf.get_section_keys("options") if cf.has_section("options") else []:
		d[k] = cf.get_value("options", k)
	from_dict(d)


## Pushes the options to the audio buses and the window.
static func apply() -> void:
	for pair in [["Music", music], ["Effects", effects]]:
		var i := AudioServer.get_bus_index(pair[0])
		if i >= 0:
			AudioServer.set_bus_volume_db(i, linear_to_db(maxf(float(pair[1]), 0.0001)))
			AudioServer.set_bus_mute(i, float(pair[1]) <= 0.001)
	if DisplayServer.get_name() != "headless":
		var want := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != want:
			DisplayServer.window_set_mode(want)
