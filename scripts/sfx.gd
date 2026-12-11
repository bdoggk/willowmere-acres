extends Node
## Procedurally generated ambience and sound effects (no audio files needed).

const RATE := 22050

var engine: AudioStreamPlayer
var rain: AudioStreamPlayer
var wind: AudioStreamPlayer
var crickets: AudioStreamPlayer
var chirps: Array = []
var blip: AudioStreamPlayer
var pop: AudioStreamPlayer
var chop: AudioStreamPlayer
var thud: AudioStreamPlayer
var bird_t := 2.0
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	for bn in ["Ambience", "Effects"]:
		if AudioServer.get_bus_index(bn) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bn)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	engine = _player(_engine_wav(), -60.0, true, "Effects")
	rain = _player(_noise_wav(2.0, 0.55, 0.35), -60.0, true, "Ambience")
	wind = _player(_noise_wav(3.0, 0.97, 0.25), -24.0, true, "Ambience")
	crickets = _player(_cricket_wav(), -60.0, true, "Ambience")
	for i in range(3):
		chirps.append(_player(_chirp_wav(i), -14.0, false, "Ambience"))
	blip = _player(_blip_wav(660.0, 0.07), -16.0, false, "Effects")
	pop = _player(_blip_wav(420.0, 0.12), -12.0, false, "Effects")
	chop = _player(_knock_wav(0.16, 210.0, 0.55), -6.0, false, "Effects")
	thud = _player(_knock_wav(0.7, 70.0, 0.9), -4.0, false, "Effects")
	apply_volumes()

## Applies the volume sliders from the settings menu (0-100 each).
func apply_volumes() -> void:
	for pair in [["Master", G.vol_master], ["Ambience", G.vol_amb], ["Effects", G.vol_sfx]]:
		var i := AudioServer.get_bus_index(pair[0])
		var v: float = pair[1] / 100.0
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v, 0.001)))

func _player(wav: AudioStreamWAV, vol: float, autoplay: bool = true, bus: String = "Master") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = wav
	p.volume_db = vol
	p.bus = bus
	add_child(p)
	if autoplay:
		p.play()
	return p

func _to_wav(samples: PackedFloat32Array, loop: bool) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w

func _engine_wav() -> AudioStreamWAV:
	var n := RATE
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		var t := float(i) / RATE
		var base := 48.0
		var v := sin(TAU * base * t) * 0.5 + sin(TAU * base * 2.0 * t) * 0.3 + sin(TAU * base * 3.0 * t) * 0.15
		var pulse := 0.6 + 0.4 * sin(TAU * 12.0 * t)
		lp = lp * 0.9 + rng.randf_range(-1, 1) * 0.1
		s[i] = (v * pulse + lp * 0.6) * 0.5
	return _to_wav(s, true)

func _noise_wav(seconds: float, smooth: float, amp: float) -> AudioStreamWAV:
	var n := int(RATE * seconds)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	for i in range(n):
		lp = lp * smooth + rng.randf_range(-1, 1) * (1.0 - smooth)
		s[i] = lp * amp / maxf(1.0 - smooth, 0.08)
	# crossfade the ends so the loop is seamless
	var fade := int(RATE * 0.2)
	for i in range(fade):
		var k := float(i) / fade
		s[i] = s[i] * k + s[n - fade + i] * (1.0 - k)
	s.resize(n - fade)
	return _to_wav(s, true)

func _cricket_wav() -> AudioStreamWAV:
	var n := RATE * 2
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var t := float(i) / RATE
		var gate := 1.0 if fmod(t, 0.5) < 0.12 and fmod(t * 30.0, 1.0) < 0.6 else 0.0
		var gate2 := 1.0 if fmod(t + 0.21, 0.66) < 0.1 and fmod(t * 34.0, 1.0) < 0.5 else 0.0
		s[i] = sin(TAU * 4400.0 * t) * gate * 0.12 + sin(TAU * 3900.0 * t) * gate2 * 0.08
	return _to_wav(s, true)

func _chirp_wav(kind: int) -> AudioStreamWAV:
	var notes: Array = [[2800.0, 3600.0, 0.09, 3], [3400.0, 2400.0, 0.12, 2], [2200.0, 4200.0, 0.06, 5]][kind]
	var s := PackedFloat32Array()
	var phase := 0.0
	for r in range(int(notes[3])):
		var len := int(RATE * float(notes[2]))
		for i in range(len):
			var k := float(i) / len
			var f := lerpf(notes[0], notes[1], k)
			phase += TAU * f / RATE
			s.append(sin(phase) * sin(PI * k) * 0.35)
		for i in range(int(RATE * 0.05)):
			s.append(0.0)
	return _to_wav(s, false)

func _blip_wav(freq: float, dur: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in range(n):
		var k := float(i) / n
		s[i] = sin(TAU * freq * (1.0 + k * 0.5) * float(i) / RATE) * (1.0 - k) * 0.4
	return _to_wav(s, false)

## A woody knock: a short burst of filtered noise over a falling low tone.
func _knock_wav(dur: float, freq: float, body: float) -> AudioStreamWAV:
	var n := int(RATE * dur)
	var s := PackedFloat32Array()
	s.resize(n)
	var lp := 0.0
	var ph := 0.0
	for i in range(n):
		var k := float(i) / n
		lp = lp * 0.6 + rng.randf_range(-1, 1) * 0.4
		ph += TAU * freq * (1.0 - k * 0.45) / RATE
		var env := exp(-k * 7.0)
		s[i] = (lp * (1.0 - body) * exp(-k * 18.0) + sin(ph) * body * env) * 0.8
	return _to_wav(s, false)

func play_chop() -> void:
	chop.pitch_scale = rng.randf_range(0.85, 1.1)
	chop.play()

func play_thud() -> void:
	thud.pitch_scale = rng.randf_range(0.9, 1.05)
	thud.play()

func play_blip() -> void:
	blip.pitch_scale = rng.randf_range(0.9, 1.15)
	blip.play()

func play_pop() -> void:
	pop.pitch_scale = rng.randf_range(0.85, 1.2)
	pop.play()

func _fade(p: AudioStreamPlayer, target: float, delta: float) -> void:
	p.volume_db = move_toward(p.volume_db, target, delta * 30.0)

func update(delta: float, driving: bool, speed: float, day_f: float, weather: String, active: bool) -> void:
	var on := active
	_fade(engine, (-14.0 + minf(absf(speed), 10.0) * 0.5) if (driving and on) else -60.0, delta)
	engine.pitch_scale = 0.8 + minf(absf(speed), 11.0) * 0.06
	_fade(rain, -10.0 if (weather == "rain" and on) else -60.0, delta)
	_fade(wind, (-20.0 if weather in ["rain", "snow", "cloud"] else -26.0) if on else -40.0, delta)
	_fade(crickets, -22.0 if (day_f < 0.3 and on and weather != "snow" and weather != "rain") else -60.0, delta)
	if on and day_f > 0.5 and weather == "sun" or (on and day_f > 0.5 and weather == "cloud" and rng.randf() < 0.3):
		bird_t -= delta
		if bird_t <= 0:
			bird_t = rng.randf_range(1.5, 6.0)
			var p: AudioStreamPlayer = chirps[rng.randi() % chirps.size()]
			p.pitch_scale = rng.randf_range(0.85, 1.2)
			p.volume_db = rng.randf_range(-22.0, -12.0)
			p.play()
