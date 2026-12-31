extends Node3D
## Birthday parties on the green by Rosa's stand: a round table with a cake and candles,
## balloons, presents, paper hats and a song. Whose day it is comes from G.birthday(); the
## words are in data/birthdays.json. The bunting and the banner belong to fair.gd, and
## life.gd walks everybody there.

const SPOT := Vector3(18.4, 0, -27.6)
const HEAD := Vector3(0, 0.3, -1.42)            # the birthday person's place, on a little stage behind the cake
const PLACES := [Vector3(-1.65, 0, 0.75), Vector3(1.65, 0, 0.75), Vector3(-1.6, 0, -0.7), Vector3(1.6, 0, -0.7), Vector3(1.12, 0, -1.95)]
const SONG := 9.6                               # seconds, the length of cheers.ogg's tune

var m: Node3D
var root: Node3D
var body: StaticBody3D
var flames: Array = []
var slices: Array = []
var parcels: Array = []
var balloons: Array = []
var sing_t := -1.0          # seconds into the song, below 0 when nobody is singing
var verse := -1
var rosa_home := Vector3.INF

func _init() -> void:
	name = "Party"

func build() -> void:
	root = Node3D.new()
	root.position = SPOT
	add_child(root)
	var white := B.mat("fdf6e6", 0.7)
	B.mesh_inst(root, B.round_cyl(0.78, 0.86, 0.62, 40), Vector3(0, 0.42, 0), B.mat("f7d5cf", 0.95))
	B.mesh_inst(root, B.round_cyl(0.80, 0.80, 0.05, 40), Vector3(0, 0.75, 0), white)
	for k in range(24):
		var a := k * TAU / 24.0
		B.sphere(root, 0.085, Vector3(cos(a) * 0.79, 0.70, sin(a) * 0.79), B.mat("8fc4b8" if k % 2 else "fdf6e6", 0.9), Vector3(1, 1.1, 1), 14)
	# the cake: two tiers on a stand, with piping, berries and candles
	B.cyl(root, 0.10, 0.17, 0.08, Vector3(0, 0.81, 0), white, Vector3.ZERO, 22)
	B.cyl(root, 0.40, 0.38, 0.025, Vector3(0, 0.86, 0), white, Vector3.ZERO, 36)
	var sponge := B.mat("f9c6cf", 0.65)
	var cream := B.mat("fffaf0", 0.55)
	B.mesh_inst(root, B.round_cyl(0.32, 0.325, 0.2, 36), Vector3(0, 0.97, 0), sponge)
	B.mesh_inst(root, B.round_cyl(0.20, 0.205, 0.17, 32), Vector3(0, 1.15, 0), cream)
	for t in [[0.32, 0.885, 26, cream, 0.030], [0.315, 1.07, 26, cream, 0.028], [0.20, 1.235, 16, sponge, 0.026]]:
		for k in range(int(t[2])):
			var a: float = k * TAU / float(t[2])
			B.sphere(root, t[4], Vector3(cos(a) * float(t[0]), t[1], sin(a) * float(t[0])), t[3], Vector3.ONE, 10)
	for k in range(8):
		var a := (k + 0.5) * TAU / 8.0
		B.sphere(root, 0.032, Vector3(cos(a) * 0.262, 1.095, sin(a) * 0.262), B.mat("dc4b50", 0.3), Vector3(1, 0.9, 1), 12)
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color("ffd98a")
	flame.emission_enabled = true
	flame.emission = Color("ffb040")
	flame.emission_energy_multiplier = 2.4
	for k in range(6):
		var a := k * TAU / 5.0
		var p := Vector3(cos(a) * 0.125, 1.24, sin(a) * 0.125) if k < 5 else Vector3(0, 1.24, 0)
		B.cyl(root, 0.013, 0.013, 0.13, p + Vector3(0, 0.06, 0), B.mat(["7fbfe0", "f9cf62", "97cc7e", "ee7a6a", "d7a0e0", "fdf6e6"][k], 0.5), Vector3.ZERO, 10)
		var f := B.sphere(root, 0.019, p + Vector3(0, 0.155, 0), flame, Vector3(1, 1.9, 1), 10)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flames.append(f)
	# a striped stage, so the birthday person can see over the icing
	for k in range(16):
		var a := k * TAU / 16.0
		B.mesh_inst(root, B.round_box(Vector3(0.205, 0.27, 0.05), 0.02), Vector3(cos(a) * 0.49, 0.135, HEAD.z + sin(a) * 0.49), B.mat("ee8a7a" if k % 2 else "fdf6e6", 0.85), Vector3(0, PI / 2.0 - a, 0))
	B.mesh_inst(root, B.round_cyl(0.54, 0.54, 0.05, 36), Vector3(0, 0.275, HEAD.z), B.mat("f9cf62", 0.85))
	# plates round the table, each with a slice once the cake is cut
	for k in range(6):
		var a := k * TAU / 6.0 + 0.5
		var g := Node3D.new()
		g.position = Vector3(cos(a) * 0.59, 0.778, sin(a) * 0.59)
		g.rotation.y = -a
		root.add_child(g)
		B.cyl(g, 0.105, 0.085, 0.014, Vector3(0, 0.007, 0), B.mat("8fbfc8", 0.3), Vector3.ZERO, 24)
		var sl := Node3D.new()
		g.add_child(sl)
		B.mesh_inst(sl, B.round_box(Vector3(0.10, 0.075, 0.06), 0.014), Vector3(0, 0.05, 0), sponge)
		B.mesh_inst(sl, B.round_box(Vector3(0.102, 0.02, 0.062), 0.008), Vector3(0, 0.088, 0), cream)
		B.sphere(sl, 0.02, Vector3(-0.02, 0.105, 0), B.mat("dc4b50", 0.3), Vector3.ONE, 10)
		slices.append(sl)
	# presents: some were here already, and there's room for yours
	for q in [[Vector3(-1.02, 0.15, 1.18), Vector3(0.36, 0.30, 0.32), ["8dc3ee", "fdf6e6"], 0.3], [Vector3(-0.62, 0.11, 1.42), Vector3(0.28, 0.22, 0.28), ["f7d267", "ee7f6a"], -0.4], [Vector3(-1.0, 0.41, 1.16), Vector3(0.25, 0.20, 0.23), ["f59ab0", "fff4d6"], 0.8],
			[Vector3(0.98, 0.16, 1.22), Vector3(0.34, 0.32, 0.34), ["9ccf7c", "f59ab0"], -0.25], [Vector3(0.6, 0.11, 1.46), Vector3(0.30, 0.22, 0.24), ["a99be0", "fdf6e6"], 0.4]]:
		parcels.append(m.festive._present(root, q[0], q[1], q[2], q[3]))
	# two bunches of balloons, clear of everybody's faces
	for s in [-1.0, 1.0]:
		var tie := Vector3(s * 0.74, 0.76, -0.1)
		B.sphere(root, 0.035, tie, white, Vector3.ONE, 10)
		for k in range(4):
			var b := Node3D.new()
			b.position = tie
			root.add_child(b)
			var up := Vector3(s * (0.20 + 0.27 * (k % 2)), 1.72 + 0.24 * k - 0.30 * (k % 2), -0.42 + 0.22 * (k % 3))
			var bm := B.mat(["ee7a6a", "f9cf62", "7fbfe0", "97cc7e", "d7a0e0", "f7b6d0"][(k + (3 if s > 0 else 0)) % 6], 0.22)
			B.sphere(b, 0.19, up, bm, Vector3(1, 1.2, 1), 22)
			B.sphere(b, 0.03, up - Vector3(0, 0.235, 0), bm, Vector3(1, 0.7, 1), 8)
			var tail := up - Vector3(0, 0.24, 0)
			var st := B.box(b, Vector3(0.008, 0.008, tail.length()), tail * 0.5, white)
			st.basis = Basis.looking_at(tail.normalized(), Vector3.RIGHT)
			balloons.append(b)
	body = B.solid_cyl(self, 0.86, 1.2, SPOT + Vector3(0, 0.6, 0))
	body.collision_layer = 0
	root.visible = false
	B.no_gi(root)

func register(list: Array) -> void:
	list.append({"pos": SPOT + Vector3(0, 0, 0.9), "r": 2.3, "label": "Sing and cut the cake", "act": sing, "cond": func(): return G.party_on() and not G.party_state()["sung"] and sing_t < 0.0})
	list.append({"pos": SPOT + HEAD, "r": 2.6, "label": "Talk to Rosa", "act": func(): m.hud.open("market", "Rosa"), "cond": func(): return rosa_there()})

## Is Rosa on the green? For her own birthday, and for yours.
func rosa_there() -> bool:
	return G.party_on() and G.birthday() in ["rosa", "you"]

func reset() -> void:
	sing_t = -1.0
	verse = -1

func singing() -> bool:
	return sing_t >= 0.0

## Where villager k stands at today's party.
func place(id: String) -> Vector3:
	var who := G.birthday()
	if id == who:
		return SPOT + HEAD
	var i := 0
	for v in m.life.villagers:
		if v["id"] == id:
			break
		if v["id"] != who:
			i += 1
	return SPOT + PLACES[i]

## The way there from the end of the road, round the table and the hay bales.
func way(id: String, from_x: float, road_z: float) -> Array:
	var to := place(id)
	var s := -1.0 if to.x < SPOT.x - 0.01 else 1.0
	var out := [Vector3(from_x, 0, road_z), Vector3(SPOT.x + s * 1.2 + (3.0 if from_x > 0 else -3.0), 0, road_z), Vector3(SPOT.x + s * 1.75, 0, SPOT.z + 2.4)]
	if to.z < SPOT.z:
		out.append(Vector3(SPOT.x + s * 1.75, 0, SPOT.z - 0.3))
	if to.y > 0.0:
		out.append(Vector3(to.x + 0.75, 0, to.z))
	out.append(to)
	return out

## Everybody at the party, as [parts, bubble, id].
func _guests() -> Array:
	var out := []
	for v in m.life.villagers:
		if (v["node"] as Node3D).visible and v.get("still", false):
			out.append([v["parts"], v["bub"], v["id"]])
	if rosa_there():
		out.append([m.rosa, m.rosa_bub, "rosa"])
	return out

func sing() -> void:
	if singing() or not G.party_on():
		return
	sing_t = 0.0
	verse = -1
	G.sound.emit("cheers")

func _blow_out() -> void:
	sing_t = -1.0
	if not G.party_on() or m.player.global_position.distance_to(SPOT) > 14.0 or m.indoors:
		return
	if G.party_cake():
		G.sound.emit("friend")
		m.sparks.burst("confetti", SPOT + Vector3(0, 1.2, 0))
		m.sparks.burst("confetti", SPOT + Vector3(-0.8, 1.0, 0.6))
		m.sparks.burst("confetti", SPOT + Vector3(0.8, 1.0, 0.6))
		m.hearts(SPOT + HEAD + Vector3(0, 1.8, 0))
		for g in _guests():
			g[0]["joy"] = 4.0

## Rosa steps down from the stand for a party of her own, or yours.
func _seat_rosa() -> void:
	var n: Node3D = m.rosa["node"]
	if rosa_home == Vector3.INF:
		rosa_home = n.position
	n.position = SPOT + HEAD if rosa_there() else rosa_home

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_seat_rosa()
	var on: bool = m.started and G.party_on()
	Folk.party_hat(m.rosa, on)
	if on != root.visible:
		root.visible = on
		var tl: Vector3 = m.tractor.global_transform.affine_inverse() * body.global_position
		var under: bool = absf(tl.x) < m.tractor.HALF.x + 1.6 and absf(tl.z - m.tractor.MID_Z) < m.tractor.HALF.y + 1.6
		body.collision_layer = B.LAYER_SOLID if on and not under else 0
	if not on:
		sing_t = -1.0
		return
	var st := G.party_state()
	var t := G.ticks() / 1000.0
	for k in range(flames.size()):
		flames[k].visible = not st["sung"]
		flames[k].scale = Vector3(1, 1.9 + 0.35 * sin(t * 11.0 + k * 1.9), 1)
	for s in slices:
		s.visible = st["sung"]
	for k in range(parcels.size()):
		parcels[k].visible = k < 3 or k - 3 < int(st["gifts"]) or G.birthday() == "you"
	for k in range(balloons.size()):
		balloons[k].rotation = Vector3(sin(t * 0.9 + k * 1.3) * 0.035, 0, cos(t * 0.8 + k * 1.7) * 0.045)
	if singing():
		sing_t += delta
		var gs := _guests()
		for g in gs:
			g[0]["talk"] = maxf(float(g[0]["talk"]), 0.3)
			g[0]["joy"] = maxf(float(g[0]["joy"]), 0.4)
		var words: Array = G.BDAYS["song"]
		var v := mini(int(sing_t / SONG * words.size()), words.size() - 1)
		if v != verse and not gs.is_empty():
			verse = v
			# one voice leads each line, and everybody comes in on the last
			for k in range(gs.size()):
				if v == words.size() - 1 or k == v % gs.size():
					Folk.say(gs[k][1], String(words[v]), SONG / words.size())
		if sing_t >= SONG:
			_blow_out()
