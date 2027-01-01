# RetroLCD - Copyright (C) 2026 Jarek Porombka (GNU GPLv3)
# If you use or enjoy this source code, feel free to buy me a coffee! :)
# https://ko-fi.com/jarekporombka | https://paypal.me/jarekporombka

class_name SoundManager
extends Node

## Proceduralny syntezator klasycznych dzwiekow 8-bit / piezo LCD (AudioStreamWAV).
## Jesli wrzucisz wlasne pliki (.wav/.ogg/.mp3) do assets/sfx/, gra uzyje ich automatycznie.

const SAMPLE_RATE: int = 22050

var _players: Array[AudioStreamPlayer] = []
var _sfx_move: AudioStream
var _sfx_rotate: AudioStream
var _sfx_soft_drop: AudioStream
var _sfx_hard_drop: AudioStream
var _sfx_lock: AudioStream
var _sfx_clear_1: AudioStream
var _sfx_clear_2: AudioStream
var _sfx_clear_4: AudioStream
var _sfx_level_up: AudioStream
var _sfx_start: AudioStream
var _sfx_pause: AudioStream
var _sfx_gameover: AudioStream
var _sfx_btn: AudioStream
var _sfx_boot: AudioStream


func _ready() -> void:
	for _i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_sfx_move = _load_or_build("move", _build_square_tone(640.0, 0.028, 0.25))
	_sfx_rotate = _load_or_build("rotate", _build_sequence([[784.0, 0.030], [1046.5, 0.042]], 0.25))
	_sfx_soft_drop = _load_or_build("soft_drop", _build_square_tone(360.0, 0.022, 0.25))
	_sfx_hard_drop = _load_or_build("hard_drop", _build_sequence([[220.0, 0.035], [140.0, 0.055]], 0.40))
	_sfx_lock = _load_or_build("lock", _build_square_tone(260.0, 0.038, 0.35))
	_sfx_clear_1 = _load_or_build("clear1", _build_sequence([[523.25, 0.06], [659.25, 0.06], [783.99, 0.11]], 0.25))
	_sfx_clear_2 = _load_or_build("clear2", _build_sequence([[587.33, 0.055], [739.99, 0.055], [880.0, 0.055], [1174.66, 0.13]], 0.25))
	_sfx_clear_4 = _load_or_build("clear4", _build_sequence([
		[523.25, 0.055], [659.25, 0.055], [783.99, 0.055], [1046.5, 0.08],
		[783.99, 0.05], [1046.5, 0.18]
	], 0.25))
	_sfx_level_up = _load_or_build("level_up", _build_sequence([
		[440.0, 0.055], [554.37, 0.055], [659.25, 0.055], [880.0, 0.14]
	], 0.25))
	_sfx_start = _load_or_build("start", _build_sequence([
		[523.25, 0.065], [659.25, 0.065], [783.99, 0.065], [1046.5, 0.14]
	], 0.25))
	_sfx_pause = _load_or_build("pause", _build_sequence([[880.0, 0.045], [660.0, 0.065]], 0.25))
	_sfx_gameover = _load_or_build("gameover", _build_sequence([
		[523.25, 0.10], [493.88, 0.10], [440.0, 0.10], [392.0, 0.12], [329.63, 0.24]
	], 0.35))
	_sfx_btn = _load_or_build("btn", _build_square_tone(920.0, 0.022, 0.25))
	# Kultowy 2-nutowy dzwiek startowy Game Boya (C6 -> C7 "ba-ding!")
	_sfx_boot = _load_or_build("boot", _build_sequence([[1046.5, 0.085], [2093.0, 0.34]], 0.25))


func _load_or_build(base_name: String, fallback: AudioStream) -> AudioStream:
	for ext in ["wav", "ogg", "mp3"]:
		var path := "res://assets/sfx/%s.%s" % [base_name, ext]
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is AudioStream:
				return res
	return fallback


func _play(stream: AudioStream, volume_db: float = -8.0) -> void:
	if not GameState.sound_enabled or stream == null:
		return
	for p in _players:
		if not p.playing:
			p.stream = stream
			p.volume_db = volume_db
			p.play()
			return
	_players[0].stream = stream
	_players[0].volume_db = volume_db
	_players[0].play()


func play_move() -> void:
	_play(_sfx_move, -13.0)


func play_rotate() -> void:
	_play(_sfx_rotate, -10.0)


func play_soft_drop() -> void:
	_play(_sfx_soft_drop, -14.0)


func play_hard_drop() -> void:
	_play(_sfx_hard_drop, -7.0)


func play_lock() -> void:
	_play(_sfx_lock, -11.0)


func play_clear(lines_count: int) -> void:
	if lines_count >= 4:
		_play(_sfx_clear_4, -6.0)
	elif lines_count >= 2:
		_play(_sfx_clear_2, -7.0)
	else:
		_play(_sfx_clear_1, -8.0)


func play_level_up() -> void:
	_play(_sfx_level_up, -7.0)


func play_start() -> void:
	_play(_sfx_start, -7.0)


func play_pause() -> void:
	_play(_sfx_pause, -9.0)


func play_gameover() -> void:
	_play(_sfx_gameover, -7.0)


func play_btn() -> void:
	_play(_sfx_btn, -12.0)


func play_boot() -> void:
	_play(_sfx_boot, -9.0)


func _build_square_tone(freq: float, duration: float, duty: float = 0.25) -> AudioStreamWAV:
	var n := int(maxf(1.0, round(duration * SAMPLE_RATE)))
	var samples := PackedFloat32Array()
	samples.resize(n)
	for i in range(n):
		var t := float(i) / float(SAMPLE_RATE)
		var phase := fmod(t * freq, 1.0)
		var raw := 1.0 if phase < duty else -1.0
		var env := 1.0
		var attack := minf(0.004, duration * 0.15)
		var release := minf(0.015, duration * 0.45)
		if t < attack:
			env = t / maxf(attack, 0.0001)
		elif t > duration - release:
			env = maxf(0.0, (duration - t) / maxf(release, 0.0001))
		samples[i] = raw * env * 0.55
	return _make_wav(samples)


func _build_sequence(notes: Array, duty: float = 0.25) -> AudioStreamWAV:
	var total_dur := 0.0
	for item in notes:
		total_dur += float(item[1])
	var total_n := int(maxf(1.0, round(total_dur * SAMPLE_RATE)))
	var samples := PackedFloat32Array()
	samples.resize(total_n)
	var cursor := 0
	for item in notes:
		var freq := float(item[0])
		var dur := float(item[1])
		var seg_n := int(round(dur * SAMPLE_RATE))
		for i in range(seg_n):
			if cursor + i >= total_n:
				break
			var t := float(i) / float(SAMPLE_RATE)
			var phase := fmod(t * freq, 1.0)
			var raw := 1.0 if phase < duty else -1.0
			var env := 1.0
			if t < 0.003:
				env = t / 0.003
			elif t > dur - 0.012:
				env = maxf(0.0, (dur - t) / 0.012)
			samples[cursor + i] = raw * env * 0.55
		cursor += seg_n
	return _make_wav(samples)


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var peak := 0.001
	for s in samples:
		peak = maxf(peak, absf(s))
	var gain := minf(1.0, 0.85 / peak)

	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := clampf(samples[i] * gain, -1.0, 1.0)
		var v := int(round(s * 32767.0))
		data[i * 2] = v & 0xFF
		data[i * 2 + 1] = (v >> 8) & 0xFF

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = data
	return wav
