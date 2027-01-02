extends Node
## The band. Picks a tune for the season, the weather, the hour and where you are, plays it
## once through, then leaves a while for birdsong before the next one.
## The tunes are written in tools/audio/music.py.

const SEASON := ["spring", "summer", "autumn", "winter"]
const LEVEL := -3.0
const PLACES := ["home", "fair", "village", "inn", "cove", "mine", "festival"]     # tunes that belong to a place, not the hour

var m: Node
var p: AudioStreamPlayer
var cur := ""               # the tune playing now ("" between tunes)
var rest := 1.5             # seconds of quiet left
var fading := false
var kept := []              # the outdoor tune you left at the door: [name, seconds in]
var played := 0
var hush := 0.0             # seconds to keep quiet for a jingle

func _ready() -> void:
	p = AudioStreamPlayer.new()
	p.bus = "Music"
	add_child(p)

func at_home() -> bool:
	return m.indoors and (m.room == m.home or m.room == m.loft)

## What suits this moment.
func wanted() -> String:
	if not m.started:
		return "title"
	if at_home():
		return record if record != "" and m.room.has_piece("gramophone") else "home"
	if m.neighbours.here == "town" and G.fest_open() and not m.indoors:
		return "festival"
	if m.neighbours.here == "town":
		if m.indoors and m.room.get("kind") == "inn" and G.song_time():
			return "inn"
		if m.indoors or G.weather != "rain" and G.time < 18.75 * 60.0:
			return "village"
	if m.neighbours.here == "mine" and m.indoors:
		return "mine"
	if m.neighbours.here == "cove" and G.weather != "rain" and G.time < 20.0 * 60.0:
		return "cove"
	if G.fair_open() and m.player.global_position.distance_to(m.FAIR_AT) < 32.0:
		return "fair"
	if G.event_on("pumpkins"):
		return "pumpkin"
	if G.event_open() and m.player.global_position.distance_to(m.festive.heart()) < 32.0:
		return "fair"
	var hour := G.time / 60.0
	if G.weather == "rain":
		return "rain"
	if hour >= 18.75 or hour < 5.5:
		return "evening"
	# the Willowmere tune comes round again every third time
	return "title" if played % 3 == 2 else SEASON[G.season()]

## Whether changing from a to b shouldn't wait for the tune to end.
func _at_once(a: String, b: String) -> bool:
	if a == b:
		return false
	return b in PLACES or a in PLACES or (a == "title" and played == 0)

const RECORDS := [["", "The house tune"], ["spring", "Spring in the valley"], ["summer", "Long summer days"], ["autumn", "Falling leaves"], ["winter", "First snow"], ["rain", "Rain on the roof"], ["evening", "Fireflies"], ["village", "The village green"], ["inn", "The song at the inn"], ["fair", "Fair day"], ["festival", "Dancing in the square"], ["cove", "Salt on the breeze"], ["mine", "Lanterns below"], ["title", "The Willowmere tune"]]
var spun := ""              # the tune playing, if it is a record
var record := ""            # what's on the gramophone

## The next record on the pile goes on the gramophone.
func next_record() -> void:
	var k := 0
	for i in range(RECORDS.size()):
		if RECORDS[i][0] == record:
			k = (i + 1) % RECORDS.size()
	record = RECORDS[k][0]
	rest = 0.4
	G.say("On the gramophone: %s" % RECORDS[k][1])

func start(name: String, from: float = 0.0) -> void:
	cur = name
	fading = false
	p.stream = load("res://audio/music_%s.ogg" % name)
	p.volume_db = LEVEL if from <= 0.0 else -40.0
	p.play(from)

func _process(delta: float) -> void:
	var want := wanted()
	var disc: bool = want == record and at_home()       # a record plays on and on
	hush = maxf(0.0, hush - delta)
	if cur != "" and not p.playing:
		# finished: a breather, longer out in the fields than at the fair
		if cur == "title" and not m.started:
			rest = 5.0
		else:
			rest = {"home": 9.0, "fair": 4.0, "festival": 1.5, "village": 9.0, "inn": 4.0, "cove": 14.0, "mine": 12.0}.get(cur, randf_range(16.0, 38.0))
			if not cur in PLACES:
				played += 1
		cur = ""
	if cur == "":
		rest -= delta
		if (want in PLACES or disc) and rest > (2.0 if disc else 9.0):
			rest = 1.0
		if rest <= 0.0 and hush <= 0.0:
			if not kept.is_empty() and not want in PLACES and not disc:
				start(kept[0], kept[1])
				kept = []
			else:
				start(want)
				spun = want if disc else ""
		return
	if not fading and (_at_once(cur, want) or cur != want and (disc or spun == cur)):
		fading = true
	if fading:
		p.volume_db = move_toward(p.volume_db, -50.0, delta * 24.0)
		if p.volume_db <= -49.0:
			if spun == cur:
				rest = 0.6
			elif cur in SEASON + ["rain", "evening", "pumpkin"] or (cur == "title" and m.started and played > 0):
				kept = [cur, p.get_playback_position()]
			elif cur == "title":
				played = 1
				rest = 6.0
			if cur != "title" or played > 1:
				rest = 0.6
			p.stop()
			cur = ""
			fading = false
		return
	var level := -26.0 if hush > 0.0 else LEVEL
	if p.volume_db != level:
		p.volume_db = move_toward(p.volume_db, level, delta * 14.0)

## A jingle is playing: the band drops back.
func duck(secs: float) -> void:
	hush = maxf(hush, secs)

## A new day starts with a clean sheet: nothing from last night carries on.
func new_day() -> void:
	kept = []
	hush = 5.0
	if cur != "" and cur != "home":
		p.stop()
		cur = ""
		rest = 6.0
