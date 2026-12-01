extends Node

const SAMPLE_RATE: int = 22050
const POOL_SIZE: int = 8

var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _streams: Dictionary = {}


func _ready() -> void:
	for i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_players.append(p)

	_streams["click"] = _gen_click()
	_streams["hover"] = _gen_hover()
	_streams["hit"] = _gen_hit()
	_streams["wrong"] = _gen_wrong()
	_streams["shift"] = _gen_shift()
	_streams["defeat"] = _gen_defeat()
	_streams["clear"] = _gen_clear()
	_streams["whoosh"] = _gen_whoosh()
	_streams["whistle"] = _gen_whistle()
	_streams["death"] = _gen_death()


func play_click() -> void:
	_play("click", -4.0)


func play_hover() -> void:
	_play("hover", -10.0)


func play_hit() -> void:
	_play("hit", -3.0, randf_range(0.95, 1.08))


func play_wrong() -> void:
	_play("wrong", -3.0)


func play_shift() -> void:
	_play("shift", -2.5, randf_range(0.96, 1.04))


func play_defeat() -> void:
	_play("defeat", -2.0, randf_range(0.94, 1.06))


func play_clear() -> void:
	_play("clear", -3.0)


func play_whoosh() -> void:
	_play("whoosh", -6.0)


func play_whistle() -> void:
	_play("whistle", -5.0)


func play_death() -> void:
	_play("death", -1.0)


func _play(key: String, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if not _streams.has(key) or _players.is_empty():
		return
	var player := _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _streams[key]
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var clamped := clampf(samples[i], -1.0, 1.0)
		data.encode_s16(i * 2, int(clamped * 32767.0))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav


func _square(phase: float, duty: float = 0.5) -> float:
	return 1.0 if fposmod(phase, 1.0) < duty else -1.0


func _triangle(phase: float) -> float:
	return 4.0 * absf(fposmod(phase, 1.0) - 0.5) - 1.0


func _gen_click() -> AudioStreamWAV:
	var dur := 0.055
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(880.0, 1320.0, t)
		phase += freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.5)
		samples[i] = _square(phase, 0.25) * env * 0.28
	return _make_wav(samples)


func _gen_hover() -> AudioStreamWAV:
	var dur := 0.028
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		phase += 720.0 / float(SAMPLE_RATE)
		var env := 1.0 - t
		samples[i] = _triangle(phase) * env * 0.2
	return _make_wav(samples)


func _gen_hit() -> AudioStreamWAV:
	var dur := 0.09
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var noise_val := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(560.0, 130.0, pow(t, 0.65))
		phase += freq / float(SAMPLE_RATE)
		if i % 4 == 0:
			noise_val = randf_range(-1.0, 1.0)
		var tone := _square(phase, 0.25) * pow(1.0 - t, 1.2)
		var punch := noise_val * maxf(0.0, 1.0 - t * 3.5) * 0.55
		samples[i] = (tone * 0.75 + punch) * 0.34
	return _make_wav(samples)


func _gen_wrong() -> AudioStreamWAV:
	var dur := 0.16
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := 165.0 if t < 0.45 else 118.0
		phase += freq / float(SAMPLE_RATE)
		var env := 1.0 - pow(t, 2.0)
		samples[i] = _square(phase, 0.5) * env * 0.28
	return _make_wav(samples)


func _gen_shift() -> AudioStreamWAV:
	var dur := 0.12
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := 620.0 if t < 0.4 else 980.0
		phase += freq / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.1)
		samples[i] = _square(phase, 0.25) * env * 0.28
	return _make_wav(samples)


func _gen_defeat() -> AudioStreamWAV:
	var dur := 0.24
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var noise_val := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(380.0, 68.0, pow(t, 0.7))
		phase += freq / float(SAMPLE_RATE)
		var step := 3 + int(t * 10.0)
		if i % step == 0:
			noise_val = randf_range(-1.0, 1.0)
		var env := pow(1.0 - t, 1.3)
		samples[i] = (_square(phase, 0.5) * 0.45 + noise_val * 0.55) * env * 0.34
	return _make_wav(samples)


func _gen_clear() -> AudioStreamWAV:
	var notes: Array[float] = [523.25, 659.25, 783.99, 1046.50]
	var note_dur := 0.065
	var note_samples := int(SAMPLE_RATE * note_dur)
	var total := note_samples * notes.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	for n in range(notes.size()):
		var freq: float = notes[n]
		for j in range(note_samples):
			var idx := n * note_samples + j
			var local_t := float(j) / float(note_samples)
			phase += freq / float(SAMPLE_RATE)
			var env := pow(1.0 - local_t * 0.65, 1.4)
			samples[idx] = _square(phase, 0.25) * env * 0.26
	return _make_wav(samples)


func _gen_whoosh() -> AudioStreamWAV:
	var dur := 0.26
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var noise_val := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(110.0, 190.0, sin(t * PI))
		phase += freq / float(SAMPLE_RATE)
		if i % 6 == 0:
			noise_val = randf_range(-1.0, 1.0)
		var env := sin(t * PI)
		samples[i] = (_triangle(phase) * 0.4 + noise_val * 0.6) * env * 0.25
	return _make_wav(samples)


func _gen_whistle() -> AudioStreamWAV:
	var dur := 0.42
	var count := int(SAMPLE_RATE * dur)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var p1 := 0.0
	var p2 := 0.0
	for i in range(count):
		var t := float(i) / float(count)
		var vib := sin(t * TAU * 7.0) * 6.0
		p1 += (587.33 + vib) / float(SAMPLE_RATE)
		p2 += (739.99 + vib) / float(SAMPLE_RATE)
		var attack := minf(1.0, t * 10.0)
		var release := minf(1.0, (1.0 - t) * 4.0)
		var env := attack * release
		samples[i] = (_square(p1, 0.25) * 0.55 + _square(p2, 0.25) * 0.45) * env * 0.22
	return _make_wav(samples)


func _gen_death() -> AudioStreamWAV:
	var notes: Array[float] = [392.0, 349.23, 311.13, 233.08]
	var note_dur := 0.14
	var note_samples := int(SAMPLE_RATE * note_dur)
	var total := note_samples * notes.size()
	var samples := PackedFloat32Array()
	samples.resize(total)
	var phase := 0.0
	var noise_val := 0.0
	for n in range(notes.size()):
		var base_freq: float = notes[n]
		for j in range(note_samples):
			var idx := n * note_samples + j
			var local_t := float(j) / float(note_samples)
			var freq := base_freq
			if n == notes.size() - 1:
				freq = lerpf(base_freq, base_freq * 0.65, local_t)
			phase += freq / float(SAMPLE_RATE)
			if idx % 5 == 0:
				noise_val = randf_range(-1.0, 1.0)
			var env := pow(1.0 - local_t * 0.5, 1.2)
			var impact := noise_val * maxf(0.0, 1.0 - float(idx) / float(SAMPLE_RATE * 0.08)) * 0.5
			samples[idx] = (_square(phase, 0.5) * 0.65 + impact) * env * 0.30
	return _make_wav(samples)
