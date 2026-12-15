extends Node
# Tiny sound effects made from maths at start-up, so the game needs no sound files.

const RATE = 22050

var players: Array = []
var sounds: Dictionary = {}
var next_player: int = 0
var music: AudioStreamPlayer
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 12
	for i in range(6):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		players.append(p)
	# Each note: start pitch, end pitch, seconds, kind ("sine", "square", "noise")
	sounds["shell"] = _make([[880.0, 880.0, 0.05, "sine"], [1320.0, 1320.0, 0.09, "sine"]])
	sounds["coin"] = _make([[1200.0, 1200.0, 0.06, "square"], [1600.0, 1600.0, 0.14, "square"]])
	sounds["bark"] = _make([[420.0, 260.0, 0.09, "square"], [0.0, 0.0, 0.05, "sine"], [460.0, 280.0, 0.11, "square"]])
	sounds["whistle"] = _make([[1500.0, 2300.0, 0.16, "sine"], [2300.0, 1800.0, 0.2, "sine"]])
	sounds["hit"] = _make([[200.0, 80.0, 0.18, "square"], [300.0, 300.0, 0.08, "noise"]])
	sounds["dig"] = _make([[300.0, 300.0, 0.07, "noise"], [0.0, 0.0, 0.05, "sine"], [300.0, 300.0, 0.07, "noise"], [0.0, 0.0, 0.05, "sine"], [300.0, 300.0, 0.1, "noise"]])
	sounds["defeat"] = _make([[600.0, 900.0, 0.08, "square"], [900.0, 1400.0, 0.12, "square"]])
	sounds["fanfare"] = _make([[523.0, 523.0, 0.11, "square"], [659.0, 659.0, 0.11, "square"], [784.0, 784.0, 0.11, "square"], [1047.0, 1047.0, 0.32, "square"]])
	sounds["sail"] = _make([[392.0, 392.0, 0.14, "sine"], [523.0, 523.0, 0.14, "sine"], [659.0, 659.0, 0.3, "sine"]])
	sounds["thunder"] = _make([[95.0, 50.0, 0.5, "square"], [70.0, 38.0, 0.9, "sine"]])
	sounds["night"] = _make([[440.0, 330.0, 0.35, "sine"], [330.0, 262.0, 0.45, "sine"]])


# A looping sea tune, written as note numbers (60 is middle C, 0 is a rest).
func start_music() -> void:
	var rate: int = 11025
	var step: float = 0.23
	var melody: Array = [
		72, 0, 76, 79, 81, 0, 79, 76, 74, 0, 77, 81, 79, 0, 76, 0,
		72, 0, 76, 79, 84, 0, 81, 79, 77, 79, 81, 77, 76, 0, 72, 0,
		69, 0, 72, 76, 77, 0, 76, 72, 74, 0, 77, 79, 81, 0, 79, 0,
		84, 0, 81, 79, 77, 0, 76, 74, 72, 74, 76, 79, 72, 0, 0, 0,
	]
	var bass: Array = [48, 53, 50, 55, 48, 57, 53, 55, 45, 53, 50, 57, 53, 50, 55, 48]
	var per_step: int = int(step * rate)
	var total: int = per_step * melody.size()
	var data: PackedByteArray = PackedByteArray()
	data.resize(total * 2)
	var index: int = 0
	for s in range(melody.size()):
		var note: int = melody[s]
		var low: int = bass[(s / 4) % bass.size()]
		var f: float = 0.0
		if note > 0:
			f = 440.0 * pow(2.0, float(note - 69) / 12.0)
		var fb: float = 440.0 * pow(2.0, float(low - 69) / 12.0)
		var bass_pos: int = (s % 4) * per_step
		for i in range(per_step):
			var t: float = float(i) / float(rate)
			var k: float = float(i) / float(per_step)
			var v: float = 0.0
			if f > 0.0:
				var envelope: float = minf(1.0, k * 20.0) * (1.0 - k * 0.7)
				v += (0.5 * sin(TAU * f * t) + 0.15 * sin(TAU * f * 2.0 * t)) * envelope
			var tb: float = float(bass_pos + i) / float(rate)
			var kb: float = float(bass_pos + i) / float(per_step * 4)
			v += 0.3 * sin(TAU * fb * tb) * minf(1.0, kb * 30.0) * (1.0 - kb)
			data.encode_s16(index * 2, int(clampf(v * 0.5, -1.0, 1.0) * 32000.0))
			index += 1
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = total
	music = AudioStreamPlayer.new()
	music.volume_db = -20.0
	music.stream = stream
	add_child(music)
	music.play()


func toggle_music() -> bool:
	if music == null:
		return false
	music.stream_paused = not music.stream_paused
	return not music.stream_paused


func _make(notes: Array) -> AudioStreamWAV:
	var total: int = 0
	for note in notes:
		total += int(float(note[2]) * RATE)
	var data: PackedByteArray = PackedByteArray()
	data.resize(total * 2)
	var index: int = 0
	for note in notes:
		var f0: float = note[0]
		var f1: float = note[1]
		var count: int = int(float(note[2]) * RATE)
		var kind: String = note[3]
		var phase: float = 0.0
		for i in range(count):
			var k: float = float(i) / float(maxi(count, 1))
			var freq: float = lerpf(f0, f1, k)
			phase += TAU * freq / RATE
			var v: float = 0.0
			if freq > 0.0:
				if kind == "sine":
					v = sin(phase)
				elif kind == "square":
					v = 0.6 * sin(phase) + 0.25 * sin(phase * 2.0) + 0.15 * sin(phase * 3.0)
				else:
					v = rng.randf_range(-1.0, 1.0)
			var envelope: float = minf(1.0, k * 12.0) * minf(1.0, (1.0 - k) * 6.0)
			data.encode_s16(index * 2, int(clampf(v * envelope * 0.5, -1.0, 1.0) * 32000.0))
			index += 1
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	return stream


func play(sound_name: String) -> void:
	if not sounds.has(sound_name):
		return
	var p: AudioStreamPlayer = players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = sounds[sound_name]
	p.play()
