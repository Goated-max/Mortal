class_name AudioManager
extends Node
## Lightweight procedural SFX synthesizer for GL Compatibility Android builds.
## Generates tiny 16-bit mono PCM AudioStreamWAV buffers once at startup—
## zero external audio assets, zero runtime allocations, 6-voice player pool.

const SAMPLE_RATE: int = 22050
const VOICE_COUNT: int = 6

var _players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _sfx_whoosh_light: AudioStreamWAV
var _sfx_whoosh_heavy: AudioStreamWAV
var _sfx_hit_light: AudioStreamWAV
var _sfx_hit_heavy: AudioStreamWAV
var _sfx_block: AudioStreamWAV
var _sfx_round: AudioStreamWAV
var _sfx_fight: AudioStreamWAV
var _sfx_ko: AudioStreamWAV
var _sfx_dash: AudioStreamWAV
var _sfx_fireball: AudioStreamWAV
var _sfx_super: AudioStreamWAV
var _sfx_finish_him: AudioStreamWAV
var _sfx_ui_click: AudioStreamWAV


func _ready() -> void:
	_rng.randomize()
	for i in VOICE_COUNT:
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		add_child(p)
		_players.append(p)

	_sfx_whoosh_light = _gen_whoosh(0.11, 0.30, 0.18)
	_sfx_whoosh_heavy = _gen_whoosh(0.18, 0.42, 0.34)
	_sfx_hit_light = _gen_hit(0.12, 165.0, 58.0, 0.45, 0.55)
	_sfx_hit_heavy = _gen_hit(0.20, 125.0, 38.0, 0.65, 0.78)
	_sfx_block = _gen_block(0.09)
	_sfx_round = _gen_gong(0.65, 196.0, 0.36)
	_sfx_fight = _gen_fight_sting(0.32)
	_sfx_ko = _gen_ko_boom(0.85)
	_sfx_dash = _gen_whoosh(0.09, 0.34, 0.46)
	_sfx_fireball = _gen_fireball(0.24)
	_sfx_super = _gen_super_sting(0.45)
	_sfx_finish_him = _gen_gong(0.95, 110.0, 0.48)
	_sfx_ui_click = _gen_click(0.045)


func play_whoosh(heavy: bool = false) -> void:
	_play(_sfx_whoosh_heavy if heavy else _sfx_whoosh_light, -5.0 if heavy else -8.0, _rng.randf_range(0.92, 1.12))


func play_hit(heavy: bool = false) -> void:
	_play(_sfx_hit_heavy if heavy else _sfx_hit_light, 0.0 if heavy else -2.5, _rng.randf_range(0.93, 1.07))


func play_block() -> void:
	_play(_sfx_block, -1.5, _rng.randf_range(0.94, 1.08))


func play_round_start() -> void:
	_play(_sfx_round, -2.0, 1.0)


func play_fight() -> void:
	_play(_sfx_fight, -1.0, 1.0)


func play_ko() -> void:
	_play(_sfx_ko, 1.0, 1.0)


func play_dash() -> void:
	_play(_sfx_dash, -4.5, _rng.randf_range(0.95, 1.15))


func play_fireball() -> void:
	_play(_sfx_fireball, -1.5, _rng.randf_range(0.95, 1.08))


func play_super() -> void:
	_play(_sfx_super, 0.5, 1.0)


func play_finish_him() -> void:
	_play(_sfx_finish_him, 0.5, 1.0)


func play_ui_click() -> void:
	_play(_sfx_ui_click, -6.0, 1.0)


func _play(stream: AudioStreamWAV, volume_db: float, pitch: float) -> void:
	if stream == null or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_voice]
	_next_voice = (_next_voice + 1) % _players.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()


func _make_wav(samples: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = samples
	return wav


func _gen_whoosh(duration: float, peak_amp: float, smooth: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var prev: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var env: float = sin(t * PI)
		var noise: float = _rng.randf_range(-1.0, 1.0)
		var alpha: float = lerpf(smooth * 0.5, smooth * 1.4, t)
		prev = lerpf(prev, noise, clampf(alpha, 0.05, 0.95))
		var sample: float = prev * env * peak_amp
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_hit(duration: float, start_hz: float, end_hz: float, noise_amt: float, gain: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var freq: float = lerpf(start_hz, end_hz, pow(t, 0.55))
		phase += TAU * freq / float(SAMPLE_RATE)
		var body_env: float = pow(1.0 - t, 2.2)
		var snap_env: float = pow(1.0 - t, 8.0)
		var s: float = (sin(phase) * body_env + _rng.randf_range(-1.0, 1.0) * snap_env * noise_amt) * gain
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_block(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		phase_a += TAU * 320.0 / float(SAMPLE_RATE)
		phase_b += TAU * 710.0 / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 4.0)
		var s: float = (sin(phase_a) * 0.55 + sin(phase_b) * 0.30 + _rng.randf_range(-0.25, 0.25) * (1.0 - t)) * env * 0.72
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_gong(duration: float, base_hz: float, gain: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		p1 += TAU * base_hz / float(SAMPLE_RATE)
		p2 += TAU * (base_hz * 1.498) / float(SAMPLE_RATE)
		p3 += TAU * (base_hz * 2.0) / float(SAMPLE_RATE)
		var attack: float = minf(t * 24.0, 1.0)
		var decay: float = pow(1.0 - t, 1.9)
		var s: float = (sin(p1) * 0.58 + sin(p2) * 0.26 + sin(p3) * 0.16) * attack * decay * gain
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_fight_sting(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var freq: float = 293.66 if t < 0.36 else 440.0
		p1 += TAU * freq / float(SAMPLE_RATE)
		p2 += TAU * (freq * 1.5) / float(SAMPLE_RATE)
		var local_t: float = (t / 0.36) if t < 0.36 else ((t - 0.36) / 0.64)
		var env: float = minf(local_t * 22.0, 1.0) * pow(1.0 - local_t, 1.6)
		var s: float = (sin(p1) * 0.65 + sin(p2) * 0.35) * env * 0.42
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_ko_boom(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var p_sub: float = 0.0
	var p_bell: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var sub_f: float = lerpf(110.0, 32.0, pow(t, 0.5))
		p_sub += TAU * sub_f / float(SAMPLE_RATE)
		p_bell += TAU * 146.83 / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.55)
		var noise: float = _rng.randf_range(-1.0, 1.0) * pow(1.0 - t, 6.0) * 0.42
		var s: float = (sin(p_sub) * 0.72 + sin(p_bell) * 0.25 + noise) * env * 0.85
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_fireball(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var freq: float = lerpf(620.0, 190.0, pow(t, 0.6))
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = minf(t * 18.0, 1.0) * pow(1.0 - t, 1.7)
		var s: float = (sin(phase) * 0.58 + _rng.randf_range(-1.0, 1.0) * 0.25) * env * 0.65
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_super_sting(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var p1: float = 0.0
	var p2: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		var f1: float = lerpf(130.0, 520.0, pow(t, 0.45))
		p1 += TAU * f1 / float(SAMPLE_RATE)
		p2 += TAU * (f1 * 1.5) / float(SAMPLE_RATE)
		var env: float = minf(t * 24.0, 1.0) * pow(1.0 - t, 1.35)
		var s: float = (sin(p1) * 0.6 + sin(p2) * 0.35 + _rng.randf_range(-1.0, 1.0) * 0.14) * env * 0.78
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)


func _gen_click(duration: float) -> AudioStreamWAV:
	var count: int = int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase: float = 0.0
	for i in count:
		var t: float = float(i) / float(maxi(count - 1, 1))
		phase += TAU * lerpf(980.0, 520.0, t) / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 3.5)
		var s: float = sin(phase) * env * 0.35
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data)
