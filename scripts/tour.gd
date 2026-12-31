extends Node3D
## Rosa's tour of a new farm: one lesson at a time (a short video, then you try it yourself),
## with an arrow over the place to go. Lessons and their words are in data/tutorial.json.

var m: Node3D
var arrow: Node3D
var next_t := -1.0                 # counts down to the next lesson's window
var walked := 0.0
var last := Vector3.INF
var hint_t := 0.0

func _init() -> void:
	name = "Tour"

func build() -> void:
	arrow = Node3D.new()
	add_child(arrow)
	var c := B.mat("f3b43c", 0.35).duplicate() as StandardMaterial3D
	c.emission_enabled = true
	c.emission = Color("e08a1e")
	c.emission_energy_multiplier = 0.35
	for part in [[B.cyl_mesh(0.52, 0.02, 0.75, 28), 0.0], [B.cyl_mesh(0.20, 0.20, 0.7, 24), 0.7]]:
		var mi := B.mesh_inst(arrow, part[0], Vector3(0, part[1], 0), c)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arrow.visible = false
	G.did.connect(_did)

static func ids() -> Array:
	return G.TUTORIAL.get("tour", [])

static func lesson(id: String) -> Dictionary:
	return G.TUTORIAL.get("lessons", {}).get(id, {})

func on() -> bool:
	return G.tour.get("on", false) and int(G.tour.get("step", 0)) < ids().size()

func current() -> String:
	return ids()[int(G.tour["step"])] if on() else ""

func begin() -> void:
	G.tour = {"on": true, "step": 0, "got": 0, "seen": G.tour.get("seen", [])}
	walked = 0.0
	last = Vector3.INF
	next_t = -1.0
	m.hud.show_lesson(current())

func stop() -> void:
	G.tour["on"] = false
	next_t = -1.0

func skip() -> void:
	_advance()
	if on():
		m.hud.show_lesson(current())
	else:
		m.hud.close_modal()

func got() -> int:
	return int(G.tour.get("got", 0))

func _did(kind: String, n: int) -> void:
	if not on() or next_t > 0.0:
		return
	var task: Dictionary = lesson(current())["task"]
	if kind != task["do"]:
		return
	G.tour["got"] = mini(got() + n, int(task["n"]))
	if got() >= int(task["n"]):
		next_t = 2.4
		m.sfx.play("level", -3.0, 0.0)
		m.hearts(m.player.global_position + Vector3(0, 1.2, 0))
		G.say(["Well done!", "Lovely work!", "You're a natural!", "That's the way!"][int(G.tour["step"]) % 4])

func _advance() -> void:
	next_t = -1.0
	G.tour["step"] = int(G.tour["step"]) + 1
	G.tour["got"] = 0
	walked = 0.0
	if int(G.tour["step"]) >= ids().size():
		G.tour["on"] = false

func _finish() -> void:
	var gift: Dictionary = G.TUTORIAL.get("gift", {})
	if not G.tour.get("gift", false):
		G.tour["gift"] = true
		G.money += float(gift.get("money", 0))
		G.seeds[gift["seeds"]] = int(G.seeds.get(gift["seeds"], 0)) + int(gift["n"])
		m.sfx.play("built")
	m.hud.open("toured")

## Where the arrow points (Vector3.INF: nowhere in particular).
func target() -> Vector3:
	var at: Variant = lesson(current()).get("at")
	if at is String:
		return m.tractor.global_position
	if at is Array:
		return Vector3(float(at[0]), 0, float(at[1]))
	return Vector3.INF

func _process(delta: float) -> void:
	if not m.started:
		arrow.visible = false
		return
	var busy: bool = m.hud.is_open()
	if not busy:
		_hints(delta)
	if not on():
		_point(m.visits.goal())   # showing a visitor round
		return
	var p: Vector3 = m.player.global_position if not m.driving else m.tractor.global_position
	if not busy:
		if last != Vector3.INF and last.distance_to(p) < 2.0 and current() == "walk":
			walked += last.distance_to(p)
			if walked >= 1.0:
				_did("walk", int(walked))
				walked -= floorf(walked)
		last = p
		# the next lesson waits until you've finished what you're doing
		if next_t > 0.0 and m.fishing.is_empty():
			next_t -= delta
			if next_t <= 0.0:
				_advance()
				if on():
					m.hud.show_lesson(current())
				else:
					_finish()
				return
	_point(target() if next_t <= 0.0 and not (m.driving and current() == "tractor") else Vector3.INF)

func _point(to: Vector3) -> void:
	var p: Vector3 = m.player.global_position if not m.driving else m.tractor.global_position
	arrow.visible = to != Vector3.INF and not m.indoors and m.neighbours.here == ""
	if arrow.visible:
		var t := G.ticks() / 1000.0
		var d := Vector2(p.x - to.x, p.z - to.z).length()
		arrow.scale = Vector3.ONE * clampf(d / 26.0, 0.8, 2.6)
		arrow.position = to + Vector3(0, (3.4 if current() != "tractor" else 4.4) + arrow.scale.y * 0.6 + sin(t * 3.0) * 0.25, 0)
		arrow.rotation.y = t * 1.2

## Which way to go and how far, for the card on screen: {far, turn} or {}.
func bearing() -> Dictionary:
	var to := target()
	if to == Vector3.INF or m.indoors or m.neighbours.here != "" or m.driving and current() == "tractor":
		return {}
	var p: Vector3 = m.player.global_position if not m.driving else m.tractor.global_position
	var d := Vector2(to.x - p.x, to.z - p.z)
	if d.length() < 9.0:
		return {}
	return {"far": int(d.length()), "turn": wrapf(m.yaw - atan2(-d.x, -d.y), -PI, PI)}

## The first time you come by the boat, the woodlot or the board: there's a video about it.
func _hints(delta: float) -> void:
	hint_t -= delta
	if hint_t > 0.0 or next_t > 0.0 or not G.tour.has("seen") or m.indoors or m.driving or m.neighbours.here != "":
		return
	hint_t = 1.0
	for id in G.TUTORIAL["lessons"]:
		var l: Dictionary = lesson(id)
		if l.has("hint") and not (id in G.tour["seen"]):
			var p: Vector3 = m.player.global_position
			if Vector2(p.x - float(l["at"][0]), p.z - float(l["at"][1])).length() < float(l["hint"]):
				G.tour["seen"].append(id)
				hint_t = 20.0
				G.say("New here? There's a short video: %s. Press %s." % [String(l["title"]).to_lower(), G.k("H")])
				return
