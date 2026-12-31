extends Node3D
## Neighbours dropping in: one walks up the road with a basket, waits by the porch, asks to see
## something on the farm, and stays for tea in the garden. Who comes, and what of it has been
## done, is G.visit; the words and presents are in data/visits.json.

const WAIT := Vector3(1.9, 0, -20.6)        # by the foot of the path
const TEA := Vector3(-16.6, 0, -24.6)
const ROAD_Z := -16.5
const WALK := 1.08                          # metres per game minute, like everyone on the road
const NEAR := 2.1
const SHADE := -0.85         # the sunshade stands behind the table, out of the way of a chat

var m: Node3D
var mode := ""               # "", coming, waiting, following, looking, tea, leaving
var seated := false          # you're at the tea table
var guest := {}              # {id, node, parts, bub, label}
var made := {}               # guests met so far, kept for next time
var trail: Array = []        # where you've walked: they follow in your steps
var at_i := 0
var route: Array = []        # the way home
var look_t := 0.0
var tea_t := 0.0
var line := 0
var wave := 0.0
var phase := 0.0
var side := 1.0
var cups: Array = []
var entry := {}

func _init() -> void:
	name = "Visits"

func build() -> void:
	_build_table()

func register(list: Array) -> void:
	entry = {"pos": Vector3(0, -50, 0), "r": 2.6, "label": "Talk", "act": _talk, "cond": func(): return mode in ["coming", "waiting", "following", "looking"]}
	list.append(entry)

# ------------------------------------------------------------------ the tea table
func _build_table() -> void:
	var n := Node3D.new()
	n.position = TEA
	add_child(n)
	var white := B.mat("fdf6e6", 0.7)
	var cloth := B.mat("f7e3d3", 0.95)
	B.mesh_inst(n, B.round_cyl(0.05, 0.05, 0.72, 14), Vector3(0, 0.36, 0), white)
	B.mesh_inst(n, B.round_cyl(0.16, 0.34, 0.08, 24), Vector3(0, 0.05, 0), white)
	B.mesh_inst(n, B.round_cyl(0.62, 0.62, 0.05, 36), Vector3(0, 0.74, 0), white)
	B.mesh_inst(n, B.round_cyl(0.60, 0.67, 0.16, 36), Vector3(0, 0.70, 0), cloth)
	for k in range(20):
		var a := k * TAU / 20.0
		B.sphere(n, 0.055, Vector3(cos(a) * 0.655, 0.625, sin(a) * 0.655), B.mat("e8968a" if k % 2 else "fdf6e6", 0.9), Vector3(1, 1, 1), 12)
	# teapot, cake stand and two cups
	var china := B.mat("8fbfc8", 0.25)
	var gold := B.mat("f3cf7c", 0.4)
	B.sphere(n, 0.125, Vector3(0, 0.90, -0.24), china, Vector3(1.05, 0.88, 1.05), 26)
	B.cyl(n, 0.07, 0.075, 0.03, Vector3(0, 1.0, -0.24), B.mat("fdf6e6", 0.3), Vector3.ZERO, 20)
	B.sphere(n, 0.025, Vector3(0, 1.03, -0.24), gold, Vector3.ONE, 12)
	B.cyl(n, 0.018, 0.034, 0.17, Vector3(0.155, 0.935, -0.24), china, Vector3(0, 0, -0.85), 12)
	var grip := TorusMesh.new()
	grip.inner_radius = 0.045
	grip.outer_radius = 0.068
	B.mesh_inst(n, grip, Vector3(-0.15, 0.91, -0.24), china, Vector3(PI / 2.0, 0, 0))
	B.cyl(n, 0.03, 0.06, 0.1, Vector3(0, 0.84, 0.2), white, Vector3.ZERO, 14)
	B.cyl(n, 0.19, 0.17, 0.02, Vector3(0, 0.895, 0.2), white, Vector3.ZERO, 26)
	B.mesh_inst(n, B.round_cyl(0.13, 0.135, 0.1, 26), Vector3(0, 0.95, 0.2), B.mat("e8b87c", 0.85))
	B.mesh_inst(n, B.round_cyl(0.135, 0.13, 0.035, 26), Vector3(0, 1.005, 0.2), B.mat("ffd9e0", 0.6))
	for k in range(6):
		var a := k * TAU / 6.0
		B.sphere(n, 0.022, Vector3(cos(a) * 0.09, 1.035, 0.2 + sin(a) * 0.09), B.mat("dc4b50", 0.35), Vector3.ONE, 12)
	for s in [-1.0, 1.0]:
		var c := _cup()
		c.position = Vector3(s * 0.40, 0.785, 0.02)
		n.add_child(c)
		cups.append(c)
		_chair(n, s)
	# a scalloped sunshade, for all weathers
	B.mesh_inst(n, B.round_cyl(0.032, 0.032, 1.85, 12), Vector3(0, 1.18, SHADE), white, Vector3.ZERO).scale.y = 1.24
	var pr := 1.7
	for k in range(12):
		var a := k * TAU / 12.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for r in range(6):
			var q := []
			for v in [[r / 6.0, a], [r / 6.0, a + TAU / 12.0], [(r + 1) / 6.0, a + TAU / 12.0], [(r + 1) / 6.0, a]]:
				q.append(Vector3(cos(v[1]) * v[0] * pr, 0.6 * (1.0 - v[0] * v[0]), sin(v[1]) * v[0] * pr))
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3(q[t].x * 0.7, 1.0, q[t].z * 0.7).normalized())
				st.add_vertex(q[t])
		var pm := B.mat("8fbfc8" if k % 2 == 0 else "fdf6e6", 0.9).duplicate() as StandardMaterial3D
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		B.mesh_inst(n, st.commit(), Vector3(0, 2.25, SHADE), pm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for h in [0.25, 0.75]:
			var sa: float = a + h * TAU / 12.0
			var sc := B.cyl(n, 0.22, 0.22, 0.03, Vector3(cos(sa) * pr * 0.985, 2.24, SHADE + sin(sa) * pr * 0.985), pm, Vector3.ZERO, 18)
			sc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			sc.basis = Basis(Vector3.UP, PI / 2.0 - sa) * Basis(Vector3.RIGHT, PI / 2.0)
	B.sphere(n, 0.075, Vector3(0, 2.89, SHADE), gold, Vector3.ONE, 16)
	B.solid_cyl(n, 0.72, 1.0, Vector3(0, 0.5, 0))
	B.no_gi(n)

func _cup() -> Node3D:
	var c := Node3D.new()
	var china := B.mat("fdf6e6", 0.25)
	B.cyl(c, 0.055, 0.036, 0.07, Vector3(0, 0.045, 0), china, Vector3.ZERO, 20)
	B.cyl(c, 0.048, 0.048, 0.004, Vector3(0, 0.0805, 0), B.mat("b8743c", 0.2), Vector3.ZERO, 20)
	B.cyl(c, 0.056, 0.056, 0.012, Vector3(0, 0.068, 0), B.mat("8fbfc8", 0.3), Vector3.ZERO, 20)
	return c

func _chair(n: Node3D, s: float) -> void:
	var c := Node3D.new()
	c.position = Vector3(s * 1.12, 0, 0)
	c.rotation.y = -s * PI / 2.0      # looks at the table
	n.add_child(c)
	var white := B.mat("fdf6e6", 0.7)
	B.mesh_inst(c, B.round_cyl(0.27, 0.27, 0.05, 28), Vector3(0, 0.44, 0), white)
	B.mesh_inst(c, B.round_cyl(0.25, 0.26, 0.06, 28), Vector3(0, 0.485, 0), B.mat("e8968a" if s > 0 else "f3cf7c", 0.95))
	for q in [[-0.17, -0.17], [0.17, -0.17], [-0.17, 0.17], [0.17, 0.17]]:
		B.mesh_inst(c, B.round_cyl(0.025, 0.02, 0.44, 10), Vector3(q[0], 0.22, q[1]), white)
	# a round back with a heart of spindles
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.215
	hoop.outer_radius = 0.262
	B.mesh_inst(c, hoop, Vector3(0, 0.78, -0.25), white, Vector3(PI / 2.0 - 0.12, 0, 0))
	for k in [-1, 0, 1]:
		B.mesh_inst(c, B.round_cyl(0.016, 0.016, 0.44 - 0.06 * absf(k), 8), Vector3(k * 0.1, 0.76, -0.25), white, Vector3(-0.12, 0, 0))
	B.solid_cyl(c, 0.26, 0.9, Vector3(0, 0.45, 0))

# ------------------------------------------------------------------ who's here
func calling(id: String) -> bool:
	return guest.get("id", "") == id and mode in ["waiting", "following", "looking"] and not G.visit.get("gone", true)

## A word for the corner of the screen.
func tag() -> String:
	if guest.is_empty() or mode in ["", "leaving", "coming"]:
		return ""
	var who := G.first_name(guest["id"])
	if not G.visit["met"]:
		return "%s is at the door" % who
	if mode == "following" and not G.visit["shown"]:
		return "Show %s %s" % [who, G.visit_place()["what"]]
	return "%s is visiting" % who

## Where the arrow should point: the place they want to see, or nowhere.
func goal() -> Vector3:
	if mode != "following" or G.visit["shown"]:
		return Vector3.INF
	return _place()

func _place() -> Vector3:
	var at: Array = G.visit_place()["at"]
	return Vector3(float(at[0]), 0, float(at[1]))

func _come(id: String) -> void:
	if not made.has(id):
		var n := Node3D.new()
		add_child(n)
		var parts: Dictionary = Folk.make(n, id)
		Folk.give(parts)
		Folk.wrap_up(parts)
		made[id] = {"id": id, "node": n, "parts": parts, "bub": Folk.bubble(n, _tall(id))}
	guest = made[id]
	(guest["node"] as Node3D).visible = true
	Folk.dress_for(guest["parts"], G.weather == "rain", G.season() == 3)
	(guest["parts"]["carry"] as Node3D).visible = not G.visit["met"]
	entry["label"] = "Talk to %s" % G.CUSTOMERS[id]["name"]
	side = 1.0 if absi(hash(id)) % 2 == 0 else -1.0
	mode = "coming"

func _tall(id: String) -> float:
	return 2.52 if id == "chef" else 2.29

func _way_in() -> Array:
	return [Vector3(102.0 * side, 0, ROAD_Z), Vector3(WAIT.x + 1.5 * side, 0, ROAD_Z), WAIT]

## The day ends, or another game is loaded.
func reset() -> void:
	if seated:
		_stand_up()
	if not guest.is_empty():
		_put_down()
		(guest["node"] as Node3D).visible = false
	guest = {}
	mode = ""
	trail = []
	route = []
	wave = 0.0

func _say(words: String, secs: float = 4.0) -> void:
	Folk.say(guest["bub"], words, secs)
	guest["parts"]["talk"] = minf(secs * 0.6, 2.2)
	guest["parts"]["joy"] = 1.6
	m.sfx.speak(String(guest["id"]), 1.3, _pos() + Vector3(0, 1.5, 0))

func _pos() -> Vector3:
	return (guest["node"] as Node3D).global_position

func _talk() -> void:
	if mode == "coming":
		mode = "waiting"
	m.hud.villager_id = String(guest["id"])
	m.hud.open("villager")
	wave = 1.4
	guest["parts"]["talk"] = 2.6
	guest["parts"]["joy"] = 1.6
	m.sfx.speak(String(guest["id"]), 1.5)
	if not G.visit["met"]:
		m.hud.villager_line = G.visit_greet()
		(guest["parts"]["carry"] as Node3D).visible = false
		m.hud.refresh()

# ------------------------------------------------------------------ showing them round
func follow() -> void:
	trail = [_pos()]
	at_i = 0
	mode = "following"
	G.say("Lead the way! %s will follow you." % G.first_name(guest["id"]))

func wait() -> void:
	mode = "waiting"

## Every step you take is somewhere they can walk too.
func _tread(p: Vector3) -> void:
	if trail.is_empty() or (trail[-1] as Vector3).distance_to(p) > 0.5:
		trail.append(Vector3(p.x, 0, p.z))

func _with_you() -> bool:
	return not m.driving and not m.indoors and not m.pond.aboard and m.neighbours.here == ""

func _follow(delta: float) -> bool:
	if not _with_you():
		return false
	var node: Node3D = guest["node"]
	var pp: Vector3 = m.player.global_position
	_tread(pp)
	var gap := Vector2(pp.x - node.position.x, pp.z - node.position.z).length()
	if gap > 30.0:
		# left behind while you were driving: they've caught up, just behind you
		at_i = trail.size() - 1
		node.position = Vector3(pp.x, 0, pp.z) - Vector3(sin(m.player.face), 0, cos(m.player.face)) * 3.0
		trail = [node.position]
		at_i = 0
		return false
	var pl := _place()
	if not G.visit["shown"] and Vector2(pp.x - pl.x, pp.z - pl.z).length() < float(G.visit_place()["r"]) and gap < 6.0:
		_arrived()
		return false
	if gap < NEAR or at_i >= trail.size():
		return false
	return _step(trail, delta, 4.0 if gap < 4.0 else 7.0)

## Along a line of points from at_i on. False at the end of it.
func _step(path: Array, delta: float, speed: float) -> bool:
	var node: Node3D = guest["node"]
	var left := speed * delta
	var was := node.position
	while left > 0.0 and at_i < path.size():
		var to: Vector3 = path[at_i] - node.position
		to.y = 0.0
		if to.length() <= left:
			node.position += to
			left -= to.length()
			at_i += 1
		else:
			node.position += to.normalized() * left
			left = 0.0
	node.position.y = m.pond.deck(node.position)
	var d := node.position - was
	if Vector2(d.x, d.z).length() > 0.001:
		_turn(d, delta)
	phase += delta * (5.2 + speed * 0.9)
	return true

func _turn(dir: Vector3, delta: float) -> void:
	var n: Node3D = guest["node"]
	n.rotation.y = lerp_angle(n.rotation.y, atan2(dir.x, dir.z), clampf(delta * 7.0, 0.0, 1.0))

func _arrived() -> void:
	mode = "looking"
	look_t = 6.0
	G.visit_shown()
	_say(G.VISITS["people"][guest["id"]]["joy"][G.visit["wish"]], 5.0)
	wave = 0.0
	guest["parts"]["joy"] = 4.0
	m.hearts(_pos() + Vector3(0, 1.7, 0))

# ------------------------------------------------------------------ tea
func tea() -> void:
	if seated or not _with_you() or not G.visit_tea():
		return
	m.hud.close_modal()
	m._stop_fishing()
	mode = "tea"
	seated = true
	tea_t = 0.0
	line = 0
	wave = 0.0
	guest["bub"]["t"] = 0.0
	m.player.collision_layer = 0
	Wardrobe.sit(m.player.parts)
	var n: Node3D = guest["node"]
	n.position = TEA + Vector3(1.10, -0.10, 0)
	n.rotation.y = -PI / 2.0
	trail = []
	Folk.lap(guest["parts"], true)
	(guest["parts"]["brolly"] as Node3D).visible = false
	# each picks up a cup
	for k in range(2):
		var p: Dictionary = m.player.parts if k == 0 else guest["parts"]
		(cups[k] as Node3D).reparent(p["hand_r"], false)
		(cups[k] as Node3D).position = Vector3(0, -0.06, 0.07)
	sit_you()
	m.yaw = -PI / 2.0
	m.pitch = 0.10
	m.player.face = PI / 2.0
	m.rig.global_position = m.player.global_position + Vector3(0, m.EYE, 0)
	m.dog.position = TEA + Vector3(-0.5, 0, 1.7)
	m.dog.target = m.dog.position
	m.neighbours._blink()
	m.sfx.play("water", -8.0)

## Where you stand when you get up.
func beside() -> Vector3:
	return TEA + Vector3(-1.3, 0, 1.3)

func choice() -> Dictionary:
	return {"label": "Finish your tea", "act": finish} if tea_t > 2.0 else {}

func sit_you() -> void:
	m.player.global_position = TEA + Vector3(-1.10, -0.10, 0)
	m.player.face = PI / 2.0
	_sitting(m.player.parts, tea_t + 1.6)

## Knees bent, and a sip now and then.
func _sitting(p: Dictionary, t: float) -> void:
	for limb in ["leg_l", "leg_r"]:
		p[limb].rotation.x = -1.45
		Folk.set_bend(p, limb, 1.3)
	var sip := smoothstep(0.55, 0.9, sin(t * 1.25))
	p["busy_r"] = true
	p["arm_r"].rotation = Vector3(lerpf(-0.55, -1.05, sip), 0.0, 0.05 - 0.22 * sip)
	Folk.set_bend(p, "arm_r", lerpf(-1.05, -1.55, sip))
	var hold: Node3D = p["hand_r"]
	for c in hold.get_children():
		if c in cups:
			(c as Node3D).rotation.x = -(p["arm_r"].rotation.x + float(p["bend"]["arm_r"])) - 0.45 * sip
	p["arm_l"].rotation = Vector3(-0.45, 0.0, 0.0)
	Folk.set_bend(p, "arm_l", -0.75)

func _put_down() -> void:
	for k in range(2):
		var c: Node3D = cups[k]
		if c.get_parent() != get_child(0):
			c.reparent(get_child(0), false)
			c.transform = Transform3D(Basis(), Vector3((-1.0 if k == 0 else 1.0) * 0.40, 0.785, 0.02))
	Folk.lap(guest["parts"], false)

func _stand_up() -> void:
	seated = false
	Wardrobe.stand(m.player.parts)
	m.player.collision_layer = 1
	m.player.global_position = beside()

func finish() -> void:
	if not seated:
		return
	_stand_up()
	_put_down()
	Folk.dress_for(guest["parts"], G.weather == "rain", G.season() == 3)
	(guest["node"] as Node3D).position = TEA + Vector3(1.3, 0, 1.3)
	m.hearts(_pos() + Vector3(0, 1.7, 0))
	var t: Dictionary = G.VISITS["tea"]
	G.say("Tea with %s.  Fun +%d, friendship +%d" % [G.first_name(guest["id"]), int(t["fun"]), int(G.VISITS["friend_tea"])])
	goodbye()

func goodbye() -> void:
	if guest.is_empty() or mode == "leaving":
		return
	G.visit["gone"] = true
	_say(G.VISITS["people"][guest["id"]]["bye"] if G.visit["met"] else "Nobody home? I'll try another day.", 4.5)
	wave = 3.0
	look_t = 2.6
	mode = "leaving"
	# back the way you came together, then out by the road
	route = []
	if _pos().distance_to(WAIT) > 14.0 and _pos().distance_to(TEA) > 6.0:
		for k in range(mini(at_i, trail.size()) - 1, -1, -1):
			route.append(trail[k])
	route.append(Vector3(WAIT.x + 1.5 * side, 0, ROAD_Z))
	route.append(Vector3(102.0 * side, 0, ROAD_Z))
	at_i = 0

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if not m.started:
		return
	var v: Dictionary = G.visit
	if guest.is_empty():
		if G.visitor() == "" or v["gone"]:
			return
		if G.time > float(v["until"]) and not v["met"]:
			v["gone"] = true       # been and gone while the clock jumped
			return
		var early := life_len() / WALK
		if G.time < float(v["at"]) - early:
			return
		_come(v["id"])
	var node: Node3D = guest["node"]
	var parts: Dictionary = guest["parts"]
	var pp: Vector3 = m.player.global_position
	var d := Vector2(pp.x - node.position.x, pp.z - node.position.z).length()
	var close: bool = d < 6.0 and not m.indoors and m.neighbours.here == ""
	var moving := false
	match mode:
		"coming":
			var gone_m := (G.time - float(v["at"])) * WALK + life_len()
			if gone_m >= life_len():
				node.position = WAIT
				mode = "waiting"
				if not v["met"]:
					m.sfx.play("tap", 2.0)
					get_tree().create_timer(0.28).timeout.connect(func(): m.sfx.play("tap", 2.0))
					get_tree().create_timer(0.56).timeout.connect(func(): m.sfx.play("tap", 2.0))
					G.say("Knock, knock! %s is at your door." % G.CUSTOMERS[guest["id"]]["name"])
			else:
				var r: Array = m.life._along(_way_in(), gone_m)
				node.position = r[0]
				_turn(r[1], delta)
				phase += delta * 6.5
				moving = true
		"waiting":
			_turn(pp - node.position if close else Vector3(0, 0, -1), delta)
			if G.time > float(v["until"]) and not m.hud.is_open():
				goodbye()
		"following":
			moving = _follow(delta)
			if mode == "following" and not moving and close:
				_turn(pp - node.position, delta)
			if G.time > maxf(float(v["until"]), 1200.0) and not m.hud.is_open():
				goodbye()
		"looking":
			look_t -= delta
			_turn(_place() - node.position if look_t > 1.5 else pp - node.position, delta)
			if look_t <= 0.0:
				_say("Shall we have a cup of tea?" if not v["tea"] else "Lovely!", 4.0)
				trail = [node.position]
				at_i = 0
				mode = "following"
		"tea":
			tea_t += delta
			var lines: Array = G.VISITS["people"][guest["id"]]["tea"]
			if line < lines.size() and tea_t > 1.2 + line * 4.6:
				_say(lines[line], 4.0)
				line += 1
		"leaving":
			look_t -= delta
			if look_t > 0.0:
				_turn(pp - node.position if close else Vector3(side, 0, 0), delta)
			else:
				moving = _step(route, delta, 1.9)
				if at_i >= route.size() or not close and (m.indoors or d > 60.0):
					reset()
					return
	if not moving:
		phase = lerpf(phase, round(phase / PI) * PI, clampf(delta * 6.0, 0.0, 1.0))
	# the first time you come near they beam, wave and call out
	if mode in ["coming", "waiting"] and close and not v["met"] and int(guest.get("hello", 0)) != G.day:
		guest["hello"] = G.day
		wave = 2.4
		_say("Hello! It's only me!", 3.4)
	entry["pos"] = node.position
	(guest["bub"]["node"] as Node3D).position.y = (_tall(guest["id"]) if mode != "tea" else _tall(guest["id"]) - 0.42) + (0.42 if (parts["brolly"] as Node3D).visible else 0.0)
	Folk.update_bubble(guest["bub"], delta)
	parts["busy_r"] = wave > 0.0
	Folk.animate(parts, delta, phase, moving)
	if mode == "tea":
		_sitting(parts, tea_t)
	Folk.look_at(parts, m.face_pos() if close and not moving and not (mode == "looking" and look_t > 1.5) else null, delta)
	if wave > 0.0:
		wave -= delta
		if not (parts["brolly"] as Node3D).visible and mode != "tea":
			parts["arm_r"].rotation = Vector3(lerp_angle(parts["arm_r"].rotation.x, -2.5, clampf(delta * 10.0, 0.0, 1.0)), 0.0, 0.25 + sin(wave * 10.0) * 0.22)
			Folk.set_bend(parts, "arm_r", -0.35)

func life_len() -> float:
	return m.life._path_len(_way_in())
