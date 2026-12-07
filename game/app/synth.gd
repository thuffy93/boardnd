class_name Synth
extends RefCounted
## Makes the game's placeholder sounds and music in code (no audio files),
## so the sound engine has something to play until real audio exists.
## Everything is 16-bit mono at RATE; music loops seamlessly.

const RATE := 22050

const NOTES := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


static func hz(semitones_from_a4: float) -> float:
	return 440.0 * pow(2.0, semitones_from_a4 / 12.0)


## Semitones from A4 for e.g. "C4", "G#3".
static func note(n: String) -> float:
	var base: int = NOTES[n.left(1)]
	var i := 1
	if n[1] == "#":
		base += 1
		i = 2
	var octave := int(n.substr(i))
	return float(base - 9 + (octave - 4) * 12)


static func _wav(buf: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = bytes
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = buf.size()
	return w


static func _tone(buf: PackedFloat32Array, at: float, dur: float, f: float, vol: float, shape := "sine", attack := 0.005, decay := 6.0, sweep := 0.0) -> void:
	var start := int(at * RATE)
	var n := int(dur * RATE)
	var ph := 0.0
	for i in n:
		var idx := (start + i) % buf.size()
		var t := float(i) / RATE
		var env := minf(1.0, t / attack) * exp(-t * decay)
		ph += (f + sweep * t) / RATE
		var x: float = ph - floor(ph)
		var s := 0.0
		match shape:
			"sine": s = sin(x * TAU)
			"tri": s = 1.0 - 4.0 * absf(x - 0.5)
			"square": s = 1.0 if x < 0.5 else -1.0
			"saw": s = 2.0 * x - 1.0
		buf[idx] += s * env * vol


static func _noise(buf: PackedFloat32Array, at: float, dur: float, vol: float, decay := 20.0, smooth := 0.0, seed := 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var start := int(at * RATE)
	var last := 0.0
	for i in int(dur * RATE):
		var t := float(i) / RATE
		var s := rng.randf_range(-1, 1)
		last = lerpf(s, last, smooth)
		buf[(start + i) % buf.size()] += last * exp(-t * decay) * vol


static func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


# ---------------------------------------------------------------- effects

static func sfx(name: String) -> AudioStreamWAV:
	var b := _buf(0.6)
	match name:
		"bonk":
			# A cartoon boing: a square note sliding down, with a knock.
			b = _buf(0.45)
			_noise(b, 0, 0.05, 0.5, 60)
			_tone(b, 0.01, 0.4, 520, 0.35, "square", 0.002, 7, -850.0)
		"crumble":
			# Floor giving way: a low rolling rumble with a crack on top.
			b = _buf(0.9)
			_noise(b, 0, 0.85, 0.55, 3.5, 0.9, 7)
			_noise(b, 0, 0.06, 0.45, 50, 0.0, 3)
			_tone(b, 0, 0.8, 70, 0.3, "tri", 0.01, 4, -30.0)
		"fall":
			# A cartoon whistle down.
			b = _buf(0.7)
			_tone(b, 0, 0.65, 1400, 0.22, "sine", 0.01, 2.5, -1600.0)
		"blip":
			b = _buf(0.04)
			_tone(b, 0, 0.04, 1250, 0.25, "square", 0.002, 60)
		"ui_move":
			b = _buf(0.05)
			_tone(b, 0, 0.05, 900, 0.3, "tri", 0.002, 50)
		"ui_ok":
			b = _buf(0.18)
			_tone(b, 0, 0.08, 880, 0.3, "tri", 0.002, 25)
			_tone(b, 0.07, 0.11, 1320, 0.3, "tri", 0.002, 20)
		"ui_no", "ui_cancel":
			b = _buf(0.18)
			_tone(b, 0, 0.08, 660, 0.3, "tri", 0.002, 25)
			_tone(b, 0.07, 0.11, 440, 0.3, "tri", 0.002, 20)
		"swing":
			b = _buf(0.2)
			_noise(b, 0, 0.2, 0.35, 18, 0.7, 3)
		"hit":
			b = _buf(0.25)
			_noise(b, 0, 0.12, 0.6, 30, 0.2, 5)
			_tone(b, 0, 0.2, 140, 0.6, "sine", 0.002, 18, -200)
		"crit":
			b = _buf(0.4)
			_noise(b, 0, 0.15, 0.6, 25, 0.1, 6)
			_tone(b, 0, 0.25, 120, 0.6, "sine", 0.002, 14, -150)
			_tone(b, 0.02, 0.35, 1760, 0.25, "sine", 0.002, 10)
		"parry":
			_tone(b, 0, 0.5, 1800, 0.35, "sine", 0.001, 9)
			_tone(b, 0, 0.5, 2710, 0.2, "sine", 0.001, 12)
		"guard":
			b = _buf(0.2)
			_noise(b, 0, 0.1, 0.4, 40, 0.5, 8)
			_tone(b, 0, 0.15, 300, 0.4, "tri", 0.001, 25)
		"heal":
			_tone(b, 0, 0.5, 520, 0.25, "sine", 0.05, 4, 500)
			_tone(b, 0.1, 0.45, 780, 0.15, "sine", 0.05, 5, 500)
		"down":
			_tone(b, 0, 0.6, 400, 0.35, "tri", 0.005, 3, -500)
		"pickup":
			b = _buf(0.35)
			for i in 3:
				_tone(b, i * 0.07, 0.15, hz(note(["C6", "E6", "G6"][i])), 0.25, "tri", 0.002, 18)
		"whoosh":
			b = _buf(0.7)
			_noise(b, 0, 0.7, 0.3, 3, 0.85, 9)
		"chime":
			b = _buf(1.6)
			_tone(b, 0, 1.6, hz(note("E5")), 0.3, "sine", 0.002, 2.5)
			_tone(b, 0, 1.6, hz(note("E5")) * 2.76, 0.12, "sine", 0.002, 4)
		_:
			_tone(b, 0, 0.1, 600, 0.2)
	return _wav(b, false)


# ---------------------------------------------------------------- music

## A looping track. Each is a few bars over a chord progression: a soft pad,
## a plucked arpeggio and a bass, varied by mood.
static func music(track: String) -> AudioStreamWAV:
	var spec: Dictionary = {
		"home": {"bpm": 92, "chords": [["C4", "E4", "G4"], ["A3", "C4", "E4"], ["F3", "A3", "C4"], ["G3", "B3", "D4"]], "arp": "tri", "pad": 0.10, "arp_vol": 0.16, "div": 2},
		"field": {"bpm": 100, "chords": [["D4", "F#4", "A4"], ["B3", "D4", "F#4"], ["G3", "B3", "D4"], ["A3", "C#4", "E4"]], "arp": "tri", "pad": 0.09, "arp_vol": 0.15, "div": 2},
		"eerie": {"bpm": 70, "chords": [["A3", "C4", "E4"], ["F3", "A3", "C4"], ["D3", "F3", "A3"], ["E3", "G#3", "B3"]], "arp": "sine", "pad": 0.12, "arp_vol": 0.10, "div": 1},
		"battle": {"bpm": 144, "chords": [["E3", "G3", "B3"], ["C3", "E3", "G3"], ["D3", "F#3", "A3"], ["B2", "D#3", "F#3"]], "arp": "square", "pad": 0.05, "arp_vol": 0.09, "div": 4, "drums": true},
		"danger": {"bpm": 76, "chords": [["E2", "A#2", "E3"], ["E2", "A#2", "E3"]], "arp": "sine", "pad": 0.14, "arp_vol": 0.0, "div": 1, "heart": true},
		"event": {"bpm": 80, "chords": [["F3", "A3", "C4"], ["G3", "B3", "D4"], ["E3", "G3", "C4"], ["A3", "C4", "E4"]], "arp": "sine", "pad": 0.12, "arp_vol": 0.06, "div": 1},
	}.get(track, {})
	if spec.is_empty():
		return null
	var beat := 60.0 / float(spec.bpm)
	var bar := beat * 4.0
	var chords: Array = spec.chords
	var b := _buf(bar * chords.size())
	for ci in chords.size():
		var t0 := ci * bar
		var ch: Array = chords[ci]
		for n in ch:
			_tone(b, t0, bar, hz(note(n)), float(spec.pad), "sine", bar * 0.3, 0.6)
			_tone(b, t0, bar, hz(note(n)) * 1.003, float(spec.pad) * 0.5, "tri", bar * 0.3, 0.6)
		_tone(b, t0, beat * 2, hz(note(ch[0]) - 12), 0.18, "sine", 0.01, 1.5)
		_tone(b, t0 + beat * 2, beat * 2, hz(note(ch[0]) - 12), 0.15, "sine", 0.01, 1.5)
		if float(spec.arp_vol) > 0.0:
			var steps: int = 4 * int(spec.div)
			for k in steps:
				var n: String = ch[[0, 1, 2, 1][k % 4]]
				var up := 12.0 if (k / 4) % 2 == 1 else 0.0
				_tone(b, t0 + k * beat / int(spec.div), beat * 0.9, hz(note(n) + up), float(spec.arp_vol), spec.arp, 0.004, 7.0)
		if spec.get("drums", false):
			for k in 4:
				_tone(b, t0 + k * beat, 0.2, 110, 0.35, "sine", 0.001, 16, -160)
				_noise(b, t0 + k * beat + beat / 2.0, 0.05, 0.12, 60, 0.0, 11 + k)
		if spec.get("heart", false):
			for k in 4:
				_tone(b, t0 + k * beat, 0.15, 70, 0.45, "sine", 0.002, 20)
				_tone(b, t0 + k * beat + 0.18, 0.12, 64, 0.3, "sine", 0.002, 22)
	return _wav(b, true)


## A short one-shot fanfare (Homeland's jingle slot).
static func jingle(name: String) -> AudioStreamWAV:
	var seq: Array = {
		"fanfare": ["C5", "E5", "G5", "C6"],
		"levelup": ["G4", "C5", "E5", "G5", "E5", "G5"],
		"item": ["E5", "G5", "C6"],
		"done": ["F4", "A4", "C5", "F5"],
	}.get(name, ["C5", "G5"])
	var step := 0.13
	var b := _buf(step * seq.size() + 1.4)
	for i in seq.size():
		var last := i == seq.size() - 1
		_tone(b, i * step, 1.4 if last else 0.3, hz(note(seq[i])), 0.25, "tri", 0.003, 2.5 if last else 7.0)
		_tone(b, i * step, 1.4 if last else 0.3, hz(note(seq[i])) * 2.0, 0.08, "sine", 0.003, 3.0 if last else 9.0)
	return _wav(b, false)
