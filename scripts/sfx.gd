extends Node
# Tiny sound effects made from maths at start-up, so the game needs no sound files.

const RATE = 22050

var players: Array = []
var sounds: Dictionary = {}
var next_player: int = 0
var music: AudioStreamPlayer
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
const MUSIC_DB = -15.0
const AMB_DB = -21.0
var tunes: Dictionary = {}  # mood name -> tune
var decks: Array = []  # the two music players
var deck: int = 0
var mood: String = ""
var music_on: bool = true
var amb: Dictionary = {}  # background name -> its player
var amb_now: String = ""
var loud: Dictionary = {"boing": -6.0, "tick": -9.0, "squeak": -12.0, "meow": -11.0, "purr": -8.0, "cackle": -7.0, "croak": -9.0, "cheer": -8.0, "yip": -10.0, "chime": -9.0, "whoosh": -6.0, "clunk": -6.0, "ghost": -6.0, "whale": -5.0, "gull": -13.0, "screech": -13.0, "bell": -7.0, "step": -20.0, "hoot": -13.0, "bonk": -15.0, "crunch": -19.0, "squelch": -20.0, "click": -14.0, "thunder": -4.0, "roar": -5.0, "fanfare": -7.0}


func _ready() -> void:
	rng.seed = 12
	for i in range(8):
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
	# Richer versions from the audio folder replace the simple ones above, and add new sounds
	for sound_name in ["shell", "coin", "bark", "whistle", "hit", "dig", "defeat", "fanfare", "sail", "thunder", "night", "step", "click", "roar", "splash", "sparkle", "levelup", "thump", "ghost", "whale", "gull", "bell", "boing", "tick", "squeak", "croak", "chime", "whoosh", "clunk", "cheer", "yip", "crunch", "squelch", "hoot", "bonk", "screech", "meow", "purr", "cackle"]:
		var better: AudioStream = _load(sound_name)
		if better != null:
			sounds[sound_name] = better


# Loads one mp3 from the game's audio folder. Returns null when it is not there.
func _load(file_name: String, loop: bool = false) -> AudioStream:
	var path: String = "res://audio/" + file_name + ".mp3"
	if not FileAccess.file_exists(path):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	if bytes.size() < 200:
		return null
	var stream: AudioStreamMP3 = AudioStreamMP3.new()
	stream.data = bytes
	stream.loop = loop
	return stream


# Music: one tune for each mood (island, sea, night, boss). Two players, so one tune can
# fade out while the next fades in. Falls back to the old built-in tune if the files are missing.
func start_music() -> void:
	for mood_name in ["island", "sea", "night", "boss", "far", "toy", "dino", "spooky"]:
		var tune: AudioStream = _load("music_" + mood_name, true)
		if tune != null:
			tunes[mood_name] = tune
	for amb_name in ["waves", "night", "sea", "birds", "wind", "lava"]:
		var loop: AudioStream = _load("amb_" + amb_name, true)
		if loop != null:
			var ap: AudioStreamPlayer = AudioStreamPlayer.new()
			ap.stream = loop
			ap.volume_db = -60.0
			add_child(ap)
			amb[amb_name] = ap
	if tunes.size() == 0:
		_start_old_music()
		return
	for i in range(2):
		var mp: AudioStreamPlayer = AudioStreamPlayer.new()
		mp.volume_db = -60.0
		add_child(mp)
		decks.append(mp)
	music = decks[0]
	set_mood("island")


# Switches the tune (and the background sounds) to fit what is going on.
func set_mood(new_mood: String, background: String = "waves") -> void:
	if decks.size() == 2 and new_mood != mood and tunes.has(new_mood):
		mood = new_mood
		deck = 1 - deck
		music = decks[deck]
		music.stream = tunes[new_mood]
		music.stream_paused = false
		if music_on:
			music.play()
	if background != amb_now:
		amb_now = background
		for key in amb.keys():
			if key == background and not amb[key].playing:
				amb[key].play()


# Fades the players toward where they should be. Called every frame by the game.
func update_mix(delta: float) -> void:
	for i in range(decks.size()):
		var want: float = MUSIC_DB if (i == deck and music_on) else -60.0
		decks[i].volume_db = move_toward(decks[i].volume_db, want, delta * (30.0 if want < decks[i].volume_db else 45.0))
		if i != deck and decks[i].playing and decks[i].volume_db <= -59.0:
			decks[i].stop()
	for key in amb.keys():
		var ap: AudioStreamPlayer = amb[key]
		var want_amb: float = AMB_DB if key == amb_now else -60.0
		ap.volume_db = move_toward(ap.volume_db, want_amb, delta * 25.0)
		if key != amb_now and ap.playing and ap.volume_db <= -59.0:
			ap.stop()


func toggle_music() -> bool:
	if music == null:
		return false
	if decks.size() == 0:
		music.stream_paused = not music.stream_paused
		return not music.stream_paused
	music_on = not music_on
	if music_on and not music.playing:
		music.play()
	return music_on


# A looping sea tune, written as note numbers (60 is middle C, 0 is a rest).
func _start_old_music() -> void:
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


func play(sound_name: String, vary: float = 0.0, quieter: float = 0.0) -> void:
	if not sounds.has(sound_name):
		return
	var p: AudioStreamPlayer = players[next_player]
	next_player = (next_player + 1) % players.size()
	p.stream = sounds[sound_name]
	p.volume_db = float(loud.get(sound_name, -8.0)) - quieter
	p.pitch_scale = 1.0 + rng.randf_range(-vary, vary)
	p.play()


# For the self-test: how many tunes, background loops and recorded sounds loaded, and whether they decode.
func report() -> String:
	var recorded: int = 0
	var shortest: float = 99.0
	for key in sounds.keys():
		if sounds[key] is AudioStreamMP3:
			recorded += 1
			shortest = minf(shortest, sounds[key].get_length())
	var tune_len: float = 0.0
	for key in tunes.keys():
		tune_len += tunes[key].get_length()
	return "tunes " + str(tunes.size()) + " loops " + str(amb.size()) + " recorded " + str(recorded) + " of " + str(sounds.size()) + " shortest " + str(snappedf(shortest, 0.01)) + " tune seconds " + str(int(tune_len)) + " mood " + mood
