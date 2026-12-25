class_name GameAudio
extends Node
## All the sound in one place: the engine hum, the crash, and little beeps.
## The beeps are made from maths in code (no sound files needed).
## The engine and crash are the Kenney starter-kit sounds (CC0).

const ENGINE := preload("res://assets/audio/engine.ogg")
const IMPACT := preload("res://assets/audio/impact.ogg")

var car: Car   # the car whose speed drives the engine pitch

var _engine := AudioStreamPlayer.new()
var _pool: Array[AudioStreamPlayer] = []
var _sounds := {}


func _ready() -> void:
	var engine_stream: AudioStreamOggVorbis = ENGINE.duplicate()
	engine_stream.loop = true
	_engine.stream = engine_stream
	_engine.volume_db = -20.0
	add_child(_engine)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)

	_sounds["impact"] = IMPACT
	_sounds["heart"] = _tone(600.0, 950.0, 0.30, 0.5)
	_sounds["turbo"] = _tone(200.0, 1000.0, 0.55, 0.45, 0.35)
	_sounds["shield"] = _tone(500.0, 1200.0, 0.45, 0.4)
	_sounds["good"] = _tone(700.0, 1100.0, 0.35, 0.5)
	_sounds["bad"] = _tone(350.0, 70.0, 0.7, 0.5, 0.25)
	_sounds["bump"] = _tone(150.0, 60.0, 0.2, 0.6, 0.4)
	_sounds["repaired"] = _tone(400.0, 800.0, 0.35, 0.5)
	_sounds["lap"] = _tone(880.0, 880.0, 0.25, 0.45)
	_sounds["finish"] = _tone(500.0, 1000.0, 0.8, 0.5)
	_sounds["gull"] = _squawk()
	_sounds["crab"] = _clicks()
	_sounds["cart"] = _beeps()


## Start the engine hum (call once the player has pressed something to start).
func start_engine() -> void:
	_engine.play()


func play(sound: String, volume_db := 0.0) -> void:
	if not _sounds.has(sound):
		return
	for p in _pool:
		if not p.playing:
			p.stream = _sounds[sound]
			p.volume_db = volume_db
			p.play()
			return


func _process(delta: float) -> void:
	if car == null:
		return
	# Engine: higher pitch and louder as the car speeds up.
	var fraction := clampf(car.speed / Settings.TOP_SPEED, 0.0, 1.4)
	_engine.pitch_scale = lerpf(_engine.pitch_scale, 0.6 + fraction * 1.8, delta * 4.0)
	_engine.volume_db = lerpf(_engine.volume_db, -22.0 + fraction * 12.0, delta * 4.0)


## Seagull: a rough, warbling cry that drops in pitch.
func _squawk() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 0.5)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		var hz := lerpf(1700.0, 900.0, t) + sin(t * 70.0) * 260.0
		phase += TAU * hz / rate
		var wave := signf(sin(phase)) * 0.4 + sin(phase * 0.5) * 0.4 + randf_range(-0.15, 0.15)
		var fade := minf(t * 20.0, 1.0) * (1.0 - t)
		data.encode_s16(i * 2, int(clampf(wave * fade * 0.4, -1.0, 1.0) * 32767.0))
	return _wav(data, rate)


## Crab: a quick rattle of tiny clicks.
func _clicks() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 0.4)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var in_click := fmod(t, 0.09) < 0.012
		var wave := randf_range(-1.0, 1.0) * 0.5 if in_click else 0.0
		data.encode_s16(i * 2, int(wave * 32767.0))
	return _wav(data, rate)


## Golf cart: a cheerful double "beep beep".
func _beeps() -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * 0.45)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / rate
		var on := t < 0.16 or (t > 0.25 and t < 0.41)
		var wave := (signf(sin(TAU * 520.0 * t)) * 0.5 + sin(TAU * 780.0 * t) * 0.3) if on else 0.0
		data.encode_s16(i * 2, int(wave * 0.35 * 32767.0))
	return _wav(data, rate)


func _wav(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav


## A simple beep that slides from one pitch to another (optionally with some hiss).
func _tone(from_hz: float, to_hz: float, seconds: float, volume: float, hiss := 0.0) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in count:
		var t := float(i) / count
		phase += TAU * lerpf(from_hz, to_hz, t) / rate
		var fade := minf(t * 30.0, 1.0) * (1.0 - t)   # quick start, slow fade out
		var wave := sin(phase) + hiss * randf_range(-1.0, 1.0)
		data.encode_s16(i * 2, int(clampf(wave * fade * volume, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	return wav
