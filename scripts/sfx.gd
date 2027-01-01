extends Node
## Everything you hear but the music (that's music.gd): footsteps, tools, animals, people,
## the menus, the tractor and the weather. The sounds are made by tools/audio/effects.py.

const JINGLES := ["level", "morning", "sleep", "built", "letter", "friend", "cheers"]
const READY := ["step_grass", "step_dirt", "step_wood", "step_snow", "hoe", "seeds", "water", "harvest", "fert", "chop", "tap", "tool", "toast", "open", "close", "coin", "buy", "nope", "pickup",
	"talk", "bird", "moo", "oink", "baa", "cluck", "quack", "peep", "bark", "pant", "hearts", "engine_start", "lever", "door_open", "door_close", "rooster", "owl", "frog", "rocket", "boom", "crackle", "carve", "roll", "bells", "hoof", "snort", "neigh", "gull", "pick", "rock_break", "crystal"]
const DIR := "res://audio/"
const STEREO := 10          # how many plain sounds can play at once
const PLACED := 12          # and how many that come from somewhere in the world

var m: Node
var music: Node
var rng := RandomNumberGenerator.new()
var streams := {}           # name -> its takes
var last_take := {}
var flat: Array[AudioStreamPlayer] = []
var spots: Array[AudioStreamPlayer3D] = []
var engine: AudioStreamPlayer
var rain: AudioStreamPlayer
var wind: AudioStreamPlayer
var crickets: AudioStreamPlayer
var lake: AudioStreamPlayer3D
var fire: AudioStreamPlayer3D
var sea: AudioStreamPlayer
var cave: AudioStreamPlayer
var muffle: AudioEffectLowPassFilter
var bird_t := 2.0
var night_t := 8.0
var beast_t := 4.0
var gull_t := 2.0
var odd_t := 30.0
var step_n := 0
var crowed := 0
var later := ""             # a small sound to play if nothing better comes along this frame
var busy_at := -10.0        # when the last proper sound played
var babble: Array = []      # people speaking: {who, left, t, at}

## How each person sounds: pitch, and how quickly they chatter.
const VOICES := {"farmer": [1.12, 1.0], "rosa": [1.10, 1.1], "bakery": [0.98, 0.9], "inn": [1.28, 1.25], "chef": [0.66, 0.95], "weaver": [1.02, 0.8], "school": [0.74, 0.9], "linden": [0.82, 1.15], "nell": [1.16, 1.15], "gus": [0.60, 0.8]}
const CRY := {"cow": "moo", "pig": "oink", "sheep": "baa", "chicken": "cluck", "duck": "quack", "dog": "bark", "horse": "neigh"}

func _ready() -> void:
	m = get_parent()
	for bn in ["Ambience", "Effects", "Music"]:
		if AudioServer.get_bus_index(bn) == -1:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bn)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	# the outdoors through the walls of a house
	muffle = AudioEffectLowPassFilter.new()
	muffle.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(AudioServer.get_bus_index("Ambience"), muffle)
	for i in range(STEREO):
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		flat.append(p)
	for i in range(PLACED):
		spots.append(_placed("Effects", 6.0, 60.0))
	engine = _loop("engine", "Effects")
	rain = _loop("rain", "Ambience")
	wind = _loop("wind", "Ambience")
	crickets = _loop("crickets", "Ambience")
	sea = _loop("sea", "Ambience")
	cave = _loop("cave", "Effects")
	lake = _placed("Ambience", 9.0, 55.0)
	lake.stream = _looped("lake")
	lake.position = m.POND + Vector3(0, 0.5, 0)
	fire = _placed("Effects", 2.2, 14.0)
	fire.stream = _looped("fire")
	# nothing may ever crackle, however much happens at once
	var lim := AudioEffectHardLimiter.new()
	lim.ceiling_db = -0.5
	AudioServer.add_bus_effect(0, lim)
	music = preload("res://scripts/music.gd").new()
	music.m = m
	add_child(music)
	# in memory before play starts, so nothing hitches the first time it's heard
	for n in READY:
		_take(n)
	apply_volumes()
	G.toast.connect(func(_t): soft("toast"))
	G.sound.connect(func(n: String): play(n))
	G.leveled.connect(func(_lv): play("level", -2.0, 0.0))
	get_tree().node_added.connect(_on_node)

## Every button in every menu taps softly.
func _on_node(n: Node) -> void:
	if n is BaseButton:
		n.pressed.connect(func(): soft("tap"))

## Applies the volume sliders from the settings menu (0-100 each).
func apply_volumes() -> void:
	for pair in [["Master", G.vol_master], ["Ambience", G.vol_amb], ["Effects", G.vol_sfx], ["Music", G.vol_music]]:
		var i := AudioServer.get_bus_index(pair[0])
		var v: float = pair[1] / 100.0
		AudioServer.set_bus_mute(i, v <= 0.001)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(v * v, 0.0001)) + 4.0 * (1.0 - v) if v < 1.0 else 0.0)

func _placed(bus: String, near: float, far: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.bus = bus
	p.unit_size = near
	p.max_distance = far
	p.attenuation_filter_cutoff_hz = 9000.0
	p.panning_strength = 0.7
	add_child(p)
	return p

func _looped(name: String) -> AudioStream:
	var s := load(DIR + "loop_%s.ogg" % name) as AudioStreamOggVorbis
	s.loop = true
	return s

func _loop(name: String, bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = _looped(name)
	p.volume_db = -60.0
	p.bus = bus
	add_child(p)
	return p

## One of the takes of a sound, never the same one twice running.
func _take(name: String) -> AudioStream:
	if not streams.has(name):
		var list := []
		if ResourceLoader.exists(DIR + name + ".ogg"):
			list.append(load(DIR + name + ".ogg"))
		var i := 1
		while ResourceLoader.exists(DIR + "%s_%d.ogg" % [name, i]):
			list.append(load(DIR + "%s_%d.ogg" % [name, i]))
			i += 1
		if list.is_empty():
			push_error("ISSUE no such sound: " + name)
		streams[name] = list
	var l: Array = streams[name]
	if l.is_empty():
		return null
	var k := rng.randi() % l.size()
	if l.size() > 1 and k == int(last_take.get(name, -1)):
		k = (k + 1) % l.size()
	last_take[name] = k
	return l[k]

func _free(list: Array) -> Node:
	var best: Node = list[0]
	for p in list:
		if not p.playing:
			return p
		if p.get_playback_position() > best.get_playback_position():
			best = p
	return best

## Plays a sound. wobble: how much its pitch may vary, so repeats don't sound like a machine.
func play(name: String, vol: float = 0.0, wobble: float = 0.05, pitch: float = 1.0) -> void:
	var s := _take(name)
	if s == null:
		return
	var p: AudioStreamPlayer = _free(flat)
	p.stream = s
	p.volume_db = vol
	p.pitch_scale = pitch * rng.randf_range(1.0 - wobble, 1.0 + wobble)
	p.play()
	if name in JINGLES:
		music.duck(s.get_length() - 0.5)
	if not name.begins_with("step") and not name.begins_with("bird"):
		busy_at = G.ticks() / 1000.0
		later = ""

## Plays a sound from a place in the world.
func at(name: String, pos: Vector3, vol: float = 0.0, pitch: float = 1.0, bus: String = "Effects") -> void:
	var s := _take(name)
	if s == null:
		return
	var p: AudioStreamPlayer3D = _free(spots)
	p.stream = s
	p.bus = bus
	p.volume_db = vol
	p.pitch_scale = pitch * rng.randf_range(0.95, 1.05)
	p.global_position = pos
	p.play()

## A little tap or chime that steps aside when something louder answers the same press.
func soft(name: String) -> void:
	if later == "" or name == "toast":
		later = name

## An animal says something. Little ones are higher and quieter.
func cry(kind: String, pos: Vector3, young: bool = false, vol: float = 0.0) -> void:
	if kind == "chicken" and young:
		at("peep", pos, vol)
	else:
		at(CRY[kind], pos, vol - (3.0 if young else 0.0), (1.55 if young else 1.0) * rng.randf_range(0.95, 1.06))

## Someone murmurs away for a while. pos: a place in the world, or null when they're in a menu.
func speak(who: String, secs: float, pos: Variant = null) -> void:
	for b in babble:
		if b["who"] == who:
			b["left"] = secs
			b["at"] = pos
			return
	babble.append({"who": who, "left": secs, "t": 0.0, "at": pos, "sung": 0})

func _babbling(delta: float) -> void:
	for b in babble.duplicate():
		b["left"] -= delta
		b["t"] -= delta
		if b["t"] > 0.0:
			continue
		if b["left"] < 0.0:
			babble.erase(b)
			continue
		var v: Array = VOICES.get(b["who"], [1.0, 1.0])
		b["sung"] += 1
		# up and down like a sentence, with a breath now and then
		var lilt := 1.0 + 0.10 * sin(b["sung"] * 1.9) + (0.10 if b["left"] < 0.2 else 0.0)
		if b["at"] == null:
			play("talk", -3.0, 0.05, v[0] * lilt)
		else:
			at("talk", b["at"], 0.0, v[0] * lilt)
		b["t"] = (0.125 if b["sung"] % 6 != 0 else 0.27) / float(v[1]) * rng.randf_range(0.9, 1.15)

## What's underfoot at p.
func ground(p: Vector3) -> String:
	if m.indoors:
		return "dirt" if m.neighbours.here == "mine" else "wood"
	if m.neighbours.here == "cove" and m.neighbours.cove.on_jetty:
		return "wood"
	if G.season() == 3 and G.weather != "rain":
		return "snow"
	if m.on_path(p) or not m._cell_at(p).is_empty():
		return "dirt"
	return "grass"

func step(p: Vector3, quick: bool) -> void:
	play("step_" + ground(p), (2.0 if quick else 0.0) - 1.0, 0.08)

# ---------------------------------------------------------------- old friends
func play_chop() -> void:
	play("chop", 0.0, 0.08)

func play_thud() -> void:
	play("thud", 4.0)

func play_pop() -> void:
	play("tool")

func _fade(p: Node, target: float, delta: float) -> void:
	# only when it changes: every set makes the mixer swap its notes, even for the same number
	if p.volume_db != target:
		p.volume_db = move_toward(p.volume_db, target, delta * 30.0)
	if p.volume_db > -55.0 and not p.playing:
		p.play()
	elif p.volume_db <= -59.0 and p.playing:
		p.stop()

func update(delta: float, driving: bool, speed: float, day_f: float, weather: String, active: bool) -> void:
	var on := active
	var now := G.ticks() / 1000.0
	if later != "":
		if now - busy_at > 0.12:
			play(later, 0.0, 0.03)
		later = ""
	_babbling(delta)
	var inside: bool = m.started and m.indoors
	var hour := G.time / 60.0
	muffle.cutoff_hz = lerpf(muffle.cutoff_hz, 900.0 if inside else 20000.0, clampf(delta * 5.0, 0.0, 1.0))
	_fade(engine, -10.0 + minf(absf(speed), 10.0) * 0.35 if (driving and on) else -60.0, delta * 3.0)
	var pitch := 0.85 + minf(absf(speed), 11.0) * 0.075
	if engine.playing and absf(engine.pitch_scale - pitch) > 0.002:
		engine.pitch_scale = pitch
	_fade(rain, (0.0 if not inside else -3.0) if (weather == "rain" and on) else -60.0, delta)
	_fade(wind, ((0.0 if weather in ["rain", "snow", "cloud"] else -6.0) - (6.0 if inside else 0.0)) if on else -60.0, delta)
	var dark := day_f < 0.3
	var warm: bool = G.season() != 3 and weather != "snow"
	_fade(crickets, (-2.0 if G.season() == 1 else -6.0) if (dark and on and warm and weather != "rain") else -60.0, delta)
	var there: String = m.neighbours.here if m.started else ""
	# the sea is loudest at the water's edge
	var off := 0.0
	if there == "cove":
		off = clampf((m.player.global_position.z - m.neighbours.cove.n.global_position.z + 9.0) / 40.0, 0.0, 1.0)
	_fade(sea, lerpf(2.0, -12.0, off) if there == "cove" and on else -60.0, delta)
	_fade(cave, 0.0 if there == "mine" and inside and on else -60.0, delta * 2.0)
	_fade(lake, 2.0 if m.started and not inside and G.season() != 3 else -60.0, delta)
	if inside and m.room.hearth != Vector3.INF:
		fire.global_position = m.room.global_transform * m.room.hearth
		_fade(fire, 5.0, delta)
	else:
		_fade(fire, -60.0, delta * 3.0)
	if not on or inside:
		return
	# birdsong by day: a lively dawn, a quiet winter
	if day_f > 0.4 and weather in ["sun", "cloud"]:
		bird_t -= delta * (2.0 if hour < 9.0 else 1.0) * (0.35 if G.season() == 3 else 1.0) * (0.5 if weather == "cloud" else 1.0)
		if bird_t <= 0.0:
			bird_t = rng.randf_range(2.0, 8.0)
			var a := rng.randf() * TAU
			at("bird", m.rig.global_position + Vector3(cos(a) * 14.0, 6.0, sin(a) * 14.0), rng.randf_range(0.0, 7.0), 1.0, "Ambience")
	if not m.started:
		return
	if there == "cove" and day_f > 0.3:
		gull_t -= delta
		if gull_t <= 0.0:
			gull_t = rng.randf_range(5.0, 16.0)
			var a := rng.randf() * TAU
			at("gull", m.rig.global_position + Vector3(cos(a) * 16.0, 7.0, sin(a) * 16.0 - 8.0), rng.randf_range(0.0, 7.0), 1.0, "Ambience")
	odd_t -= delta
	if odd_t <= 0.0:
		odd_t = rng.randf_range(35.0, 80.0)
		if weather == "rain":
			play("thunder", rng.randf_range(-6.0, 0.0), 0.15)
		elif day_f > 0.6 and G.season() == 0 and hour < 12.0:
			play("cuckoo", -2.0, 0.01)
		elif day_f > 0.6 and G.season() in [0, 1] and weather == "sun":
			at("bee", m.player.global_position + Vector3(rng.randf_range(-2, 2), 1.0, rng.randf_range(-2, 2)), 2.0, 1.0, "Ambience")
	if dark and weather != "rain":
		night_t -= delta
		if night_t <= 0.0:
			night_t = rng.randf_range(9.0, 26.0)
			if warm and G.season() < 2 and m.player.global_position.distance_to(m.POND) < 45.0:
				at("frog", m.POND + Vector3(rng.randf_range(-8, 8), 0.3, rng.randf_range(-8, 8)), 6.0, 1.0, "Ambience")
			elif rng.randf() < 0.45:
				play("owl", -1.0, 0.04)
	# the cockerel, once each morning, from the coop
	if crowed != G.day and G.chickens > 0 and hour >= 6.05 and hour < 9.0:
		crowed = G.day
		if hour < 7.5:
			at("rooster", m.COOP + Vector3(0, 2.0, 0), 8.0)
	# now and then an animal near you has something to say
	beast_t -= delta
	if beast_t <= 0.0:
		beast_t = rng.randf_range(4.0, 11.0)
		_chatter(hour)

func _chatter(hour: float) -> void:
	var near := []
	var pp: Vector3 = m.player.global_position
	if hour > 5.6 and hour < 20.4:
		for set_ in [["cow", m.cows], ["pig", m.pigs], ["sheep", m.flock], ["chicken", m.hens], ["duck", m.life.ducks]]:
			for a in set_[1]:
				if is_instance_valid(a) and a.is_visible_in_tree() and a.global_position.distance_to(pp) < 26.0:
					near.append([set_[0], a, false])
		for k in m.babies:
			for a in m.babies[k]:
				if is_instance_valid(a) and a.global_position.distance_to(pp) < 20.0:
					near.append([k, a, true])
	if near.is_empty():
		return
	var c: Array = near[rng.randi() % near.size()]
	cry(c[0], c[1].global_position + Vector3(0, 0.7, 0), c[2], -2.0)
