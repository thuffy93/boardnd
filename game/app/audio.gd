extends Node
## Autoload "Audio": Homeland's sound system, shaped the same way.
##
## - Music: two channels so tracks crossfade (2 s, as Homeland's switches).
##   The game asks for a *slot*: field, battle, danger, event; each slot
##   names a track. Jingles (level up, an item, a lamp lit) play over the
##   top while the music ducks, then it comes back.
## - Effects: a fixed pool of players. The same sound started within a frame
##   of itself merges into one, keeping the louder (so multi-hits and
##   several Questers' footfalls don't stack into noise).
##
## Sounds are synthesized (Synth) until real audio exists. With no audio
## device (headless runs) it keeps the state but makes no sound.

const CROSSFADE := 2.0
const POOL := 16
const MUSIC_DB := -8.0

var slot := ""
var track := ""
var enabled := true
var _music: Array[AudioStreamPlayer] = []
var _front := 0
var _jingle: AudioStreamPlayer
var _pool: Array[AudioStreamPlayer] = []
var _cache := {}
var _ledger := SfxLedger.new()
var _fades := {}  # player -> tween
var _ducked := false


func _ready() -> void:
	enabled = DisplayServer.get_name() != "headless" and AudioServer.get_driver_name() != "Dummy"
	for bus in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.volume_db = -80.0
		p.bus = "Music"
		add_child(p)
		_music.append(p)
	_jingle = AudioStreamPlayer.new()
	_jingle.volume_db = -4.0
	_jingle.bus = "Music"
	_jingle.finished.connect(_unduck)
	add_child(_jingle)
	for i in POOL:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_pool.append(p)
	Settings.load_from()
	Settings.apply()


## Real audio, when it exists, replaces the synthesized placeholder:
## res://audio/music/<track>, res://audio/jingles/<name>, res://audio/sfx/<name>
## as .ogg, .wav or .mp3. Music files should be imported with looping on.
static func asset_path(kind: String, name: String) -> String:
	for ext in ["ogg", "wav", "mp3"]:
		var p := "res://audio/%s/%s.%s" % [kind, name, ext]
		if ResourceLoader.exists(p):
			return p
	return ""


func _stream(key: String, make: Callable) -> AudioStream:
	if not _cache.has(key):
		var kind: String = {"m": "music", "j": "jingles", "s": "sfx"}[key.get_slice(":", 0)]
		var path := asset_path(kind, key.get_slice(":", 1))
		_cache[key] = load(path) if path != "" else make.call()
	return _cache[key]


# ---------------------------------------------------------------- music

## Switches the music to a slot's track (crossfading). Same track: nothing.
func music(new_slot: String, new_track := "") -> void:
	slot = new_slot
	var t := new_track if new_track != "" else new_slot
	if t == track:
		return
	track = t
	if not enabled:
		return
	var old := _music[_front]
	_front = 1 - _front
	var p := _music[_front]
	p.stream = _stream("m:" + t, func(): return Synth.music(t))
	if p.stream == null:
		_fade(old, -80.0, CROSSFADE)
		return
	p.volume_db = -60.0
	p.play()
	_fade(p, MUSIC_DB if not _ducked else -30.0, CROSSFADE)
	_fade(old, -80.0, CROSSFADE, true)


func jingle(name: String) -> void:
	if not enabled:
		return
	_jingle.stream = _stream("j:" + name, func(): return Synth.jingle(name))
	_jingle.play()
	_ducked = true
	_fade(_music[_front], -30.0, 0.2)


func _unduck() -> void:
	_ducked = false
	_fade(_music[_front], MUSIC_DB, 1.0)


func _fade(p: AudioStreamPlayer, db: float, seconds: float, stop_after := false) -> void:
	if _fades.has(p) and _fades[p].is_valid():
		_fades[p].kill()
	var tw := create_tween()
	tw.tween_property(p, "volume_db", db, seconds)
	if stop_after:
		tw.tween_callback(p.stop)
	_fades[p] = tw


# ---------------------------------------------------------------- effects

## Plays an effect at a volume from 0 to 1.
func sfx(name: String, volume := 1.0) -> void:
	var frame := Engine.get_process_frames()
	var verdict := _ledger.admit(name, volume, frame)
	if not enabled:
		return
	if verdict.merge >= 0:
		var p := _pool[verdict.merge]
		if verdict.louder:
			p.volume_db = linear_to_db(volume)
		return
	var idx := _free_player()
	var p := _pool[idx]
	p.stream = _stream("s:" + name, func(): return Synth.sfx(name))
	p.volume_db = linear_to_db(maxf(volume, 0.001))
	p.play()
	_ledger.started(name, volume, frame, idx)


func _free_player() -> int:
	for i in _pool.size():
		if not _pool[i].playing:
			return i
	return _ledger.oldest()
