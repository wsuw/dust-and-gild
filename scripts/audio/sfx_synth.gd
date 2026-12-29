class_name SfxSynth
extends Node

const SAMPLE_RATE := 44100

var _bank: Dictionary = {}
var _one_shot_pool: Array[AudioStreamPlayer] = []
var _pool_cursor := 0
var _loop_players: Dictionary = {}
var _muted := false
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_bank = build_wav_bank()
	for i in range(8):
		var p := AudioStreamPlayer.new()
		p.name = "OneShot_%d" % i
		add_child(p)
		_one_shot_pool.append(p)
	for loop_key in ["sand_loop", "spray_loop", "pry_creak"]:
		var lp := AudioStreamPlayer.new()
		lp.name = "Loop_%s" % loop_key
		lp.stream = _bank[loop_key]
		lp.volume_db = -30.0
		add_child(lp)
		_loop_players[loop_key] = lp


func set_muted(muted: bool) -> void:
	_muted = muted
	if _muted:
		for lp in _loop_players.values():
			(lp as AudioStreamPlayer).stop()


func is_muted() -> bool:
	return _muted


func play_sfx(clip_name: String, pitch_jitter: float = 0.06, volume_db: float = -4.0) -> void:
	if _muted or not _bank.has(clip_name) or _one_shot_pool.is_empty():
		return
	var player := _one_shot_pool[_pool_cursor % _one_shot_pool.size()]
	_pool_cursor += 1
	player.stream = _bank[clip_name]
	player.pitch_scale = 1.0 + _rng.randf_range(-pitch_jitter, pitch_jitter)
	player.volume_db = volume_db
	player.play()


func set_loop_active(clip_name: String, active: bool, intensity: float = 1.0) -> void:
	if not _loop_players.has(clip_name):
		return
	var player: AudioStreamPlayer = _loop_players[clip_name]
	if _muted or not active:
		if player.playing:
			player.stop()
		return
	var clamped := clampf(intensity, 0.2, 1.5)
	player.volume_db = lerpf(-16.0, -5.0, clampf(clamped, 0.0, 1.0))
	player.pitch_scale = lerpf(0.92, 1.12, clampf(clamped * 0.7, 0.0, 1.0))
	if not player.playing:
		player.play()


static func build_wav_bank() -> Dictionary:
	return {
		"wood_thud": _synth_wood_thud(),
		"pry_creak": _synth_pry_creak(),
		"pry_snap": _synth_pry_snap(),
		"sand_loop": _synth_sand_loop(),
		"spray_loop": _synth_spray_loop(),
		"loot_chime": _synth_chime([523.25, 659.25, 783.99, 1046.50, 1318.51], 0.95, 0.085),
		"hardware_click": _synth_hardware_click(),
		"stage_complete": _synth_chime([440.0, 554.37, 659.25, 880.0], 0.72, 0.075),
		"bid_paddle": _synth_chime([698.46, 932.33], 0.28, 0.055),
		"gavel_slam": _synth_gavel_slam(),
		"coin_burst": _synth_coin_burst(),
		"ui_click": _synth_ui_click(),
	}


static func _make_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var n := samples.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in range(n):
		var v := clampf(samples[i], -1.0, 1.0)
		var iv := int(round(v * 32767.0))
		bytes.encode_s16(i * 2, iv)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav


static func _synth_wood_thud() -> AudioStreamWAV:
	var dur := 0.24
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 101
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 22.0)
		var body := sin(TAU * (125.0 * exp(-t * 6.0) + 55.0) * t) * 0.75
		var knock := sin(TAU * 310.0 * t) * exp(-t * 48.0) * 0.35
		lp = lp * 0.85 + rng.randf_range(-1.0, 1.0) * 0.15
		out[i] = (body + knock + lp * 0.35) * env * 0.85
	return _make_wav(out, false)


static func _synth_pry_creak() -> AudioStreamWAV:
	var dur := 0.85
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var pulse := 0.5 + 0.5 * sin(TAU * 13.0 * t)
		var freq := 140.0 + 90.0 * sin(TAU * 2.4 * t) + 35.0 * pulse
		phase += TAU * freq / float(SAMPLE_RATE)
		var rasp := sin(phase) * 0.5 + sin(phase * 2.7) * 0.25 + sin(phase * 4.3) * 0.12
		var fade := minf(1.0, minf(t / 0.04, (dur - t) / 0.04))
		out[i] = rasp * (0.35 + 0.45 * pulse) * fade * 0.45
	return _make_wav(out, true)


static func _synth_pry_snap() -> AudioStreamWAV:
	var dur := 0.28
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 202
	var prev := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var crack := (rng.randf_range(-1.0, 1.0) - prev * 0.4) * exp(-t * 42.0)
		prev = crack
		var pop := sin(TAU * 220.0 * exp(-t * 14.0) * t) * exp(-t * 25.0) * 0.65
		var splinter := sin(TAU * 980.0 * t) * exp(-t * 55.0) * 0.35
		out[i] = (crack * 0.85 + pop + splinter) * 0.85
	return _make_wav(out, false)


static func _synth_sand_loop() -> AudioStreamWAV:
	var dur := 1.0
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 303
	var lp := 0.0
	var hp := 0.0
	var last_in := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		hp = 0.82 * (hp + white - last_in)
		last_in = white
		lp = lp * 0.68 + hp * 0.32
		# Gentle cyclic hand-sanding stroke modulation
		var stroke := 0.68 + 0.32 * sin(TAU * 2.0 * t)
		var edge := minf(1.0, minf(t / 0.03, (dur - t) / 0.03))
		out[i] = lp * stroke * edge * 0.55
	return _make_wav(out, true)


static func _synth_spray_loop() -> AudioStreamWAV:
	var dur := 1.0
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var hp := 0.0
	var last_in := 0.0
	var smooth := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var white := rng.randf_range(-1.0, 1.0)
		hp = 0.90 * (hp + white - last_in)
		last_in = white
		smooth = smooth * 0.35 + hp * 0.65
		var hiss := 0.85 + 0.15 * sin(TAU * 5.0 * t)
		var edge := minf(1.0, minf(t / 0.03, (dur - t) / 0.03))
		out[i] = smooth * hiss * edge * 0.36
	return _make_wav(out, true)


static func _synth_chime(freqs: Array, dur: float, step_sec: float) -> AudioStreamWAV:
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for k in range(freqs.size()):
			var start_t := float(k) * step_sec
			if t >= start_t:
				var dt := t - start_t
				var f := float(freqs[k])
				var env := exp(-dt * 5.5) * minf(1.0, dt / 0.008)
				acc += (sin(TAU * f * dt) * 0.72 + sin(TAU * f * 2.0 * dt) * 0.22 + sin(TAU * f * 3.0 * dt) * 0.08) * env
		out[i] = clampf(acc * 0.42, -1.0, 1.0)
	return _make_wav(out, false)


static func _synth_hardware_click() -> AudioStreamWAV:
	var dur := 0.18
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var click1 := sin(TAU * 1650.0 * t) * exp(-t * 65.0) * 0.6
		var click2 := 0.0
		if t > 0.045:
			var dt := t - 0.045
			click2 = (sin(TAU * 2200.0 * dt) * 0.55 + sin(TAU * 880.0 * dt) * 0.35) * exp(-dt * 38.0)
		out[i] = (click1 + click2) * 0.75
	return _make_wav(out, false)


static func _synth_gavel_slam() -> AudioStreamWAV:
	var dur := 0.45
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var lp := 0.0
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var thump := sin(TAU * (95.0 * exp(-t * 7.0) + 42.0) * t) * exp(-t * 10.5) * 0.9
		var wood := sin(TAU * 420.0 * t) * exp(-t * 32.0) * 0.4
		lp = lp * 0.8 + rng.randf_range(-1.0, 1.0) * 0.2
		out[i] = clampf((thump + wood + lp * exp(-t * 28.0) * 0.5) * 0.9, -1.0, 1.0)
	return _make_wav(out, false)


static func _synth_coin_burst() -> AudioStreamWAV:
	var dur := 0.65
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var offsets := [0.0, 0.07, 0.14, 0.22, 0.31]
	var pitches := [2093.0, 2349.3, 2637.0, 3135.9, 3520.0]
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for k in range(offsets.size()):
			if t >= offsets[k]:
				var dt := t - float(offsets[k])
				var f := float(pitches[k])
				var env := exp(-dt * 14.0) * minf(1.0, dt / 0.004)
				acc += (sin(TAU * f * dt) * 0.65 + sin(TAU * f * 1.49 * dt) * 0.35) * env
		out[i] = clampf(acc * 0.38, -1.0, 1.0)
	return _make_wav(out, false)


static func _synth_ui_click() -> AudioStreamWAV:
	var dur := 0.06
	var n := int(SAMPLE_RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		out[i] = sin(TAU * 1180.0 * t) * exp(-t * 95.0) * 0.45
	return _make_wav(out, false)
