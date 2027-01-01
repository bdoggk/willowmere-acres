class_name Glasshouse
extends Node3D
## What's inside the greenhouse besides the beds: ten big pots of fruit that ripens all year
## round, and the comforts you can add. What's planted is G.pots; the plants and prices are in
## data/glasshouse.json. The house itself is built by woodwork.gd.

const XS := [-19.5, -17.0, -14.5, -12.0, -9.5]
const Z_N := -3.72
const Z_S := 6.72
const CHAIR := Vector3(-21.55, 0, -3.35)
const STOVE := Vector3(-21.6, 0, 6.6)
const TALL := {"lemon": 1.45, "fig": 1.25, "banana": 1.2, "pineapple": 0.95, "dragonfruit": 1.26, "vanilla": 1.46}
const BENCH := Vector3(-21.6, 0, 1.5)

var m: Node3D
var holders: Array = []
var labels: Array = []          # the pots' entries among the things you can use
var extras := {}
var flock: Array = []
var fog: Array = []
var glow: OmniLight3D
var ember: StandardMaterial3D
var shown := ""

static var _meshes := {}
static var _paint: StandardMaterial3D

static func at(i: int) -> Vector3:
	return Vector3(XS[i % 5], 0, Z_N if i < 5 else Z_S)

func _init() -> void:
	name = "Glasshouse"

func build() -> void:
	var clay := B.mat("dd8d69", 0.8)
	var rim := B.mat("e9a586", 0.8)
	var blue := B.mat("8fbfb8", 0.6)
	var rim2 := B.mat("a9d2cb", 0.6)
	for i in range(int(G.GLASS["pots"])):
		var p := at(i)
		var odd := i % 2 == 1
		B.mesh_inst(self, B.round_cyl(0.40, 0.29, 0.5, 28), p + Vector3(0, 0.27, 0), blue if odd else clay)
		B.mesh_inst(self, B.round_cyl(0.44, 0.43, 0.13, 28), p + Vector3(0, 0.47, 0), rim2 if odd else rim)
		B.cyl(self, 0.37, 0.37, 0.03, p + Vector3(0, 0.538, 0), B.mat("7a5640", 0.95), Vector3.ZERO, 24)
		B.solid_cyl(self, 0.38, 1.2, p + Vector3(0, 0.6, 0))
		var h := Node3D.new()
		h.position = p + Vector3(0, 0.52, 0)
		h.rotation.y = i * 1.9
		add_child(h)
		holders.append(h)

func register(list: Array) -> void:
	var here := func(): return G.built.get("greenhouse", false)
	list.append({"pos": BENCH, "r": 2.3, "label": "Potting bench", "act": func(): m.hud.open("glass"), "cond": here})
	for i in range(int(G.GLASS["pots"])):
		var it := {"pos": at(i), "r": 1.9, "label": "Plant something", "act": use_pot.bind(i), "cond": here}
		labels.append(it)
		list.append(it)
	list.append({"pos": CHAIR, "r": 1.9, "label": "Sit in the hanging chair", "act": sit, "cond": func(): return G.glass_has("chair")})
	_relabel()

func use_pot(i: int) -> void:
	var p: Dictionary = G.pots[i]
	if p.is_empty():
		m.hud.glass_pot = i
		m.hud.open("glass", "Saplings")
	elif p["ready"]:
		if G.pick_pot(i):
			m.sparks.burst("leaf", at(i) + Vector3(0, 1.0, 0))
			m.sparks.burst("gold", at(i) + Vector3(0, 1.0, 0))
	else:
		var n := G.pot_wait(i)
		G.say("%s: %s %s." % [G.GLASS["plants"][p["k"]]["name"], G.GLASS["plants"][p["k"]]["fruit"], "tomorrow" if n == 1 else "in %d nights" % n])

func sit() -> void:
	var x := G.glass_extra("chair")
	if int(G.enjoyed.get("glass_chair", 0)) == G.day:
		G.say("Still the best seat on the farm.")
		return
	if G.time + float(x["minutes"]) >= G.PASS_OUT:
		G.say("It's late. Time for bed.")
		return
	G.enjoyed["glass_chair"] = G.day
	G.pass_time(float(x["minutes"]))
	G.fun = minf(100.0, G.fun + float(x["fun"]))
	G.say("You sway among the lemon leaves and think of nothing at all. Fun +%d" % int(x["fun"]))

func _relabel() -> void:
	for i in range(labels.size()):
		var p: Dictionary = G.pots[i]
		var d: Dictionary = {} if p.is_empty() else G.GLASS["plants"][p["k"]]
		labels[i]["label"] = "Plant something" if p.is_empty() else ("Pick the %s" % d["fruit"] if p["ready"] else String(d["name"]))

func refresh() -> void:
	if not G.built.get("greenhouse", false):
		# a new farm, before the glass goes up
		for c in get_children():
			c.queue_free()
		holders = []
		extras = {}
		flock = []
		fog = []
		glow = null
		shown = ""
		return
	if holders.is_empty():
		build()
	var now := "%s|%s" % [G.pots, G.glass_extras]
	if now == shown:
		return
	shown = now
	_relabel()
	for i in range(holders.size()):
		var h: Node3D = holders[i]
		var p: Dictionary = G.pots[i]
		var want := ""
		if not p.is_empty():
			var q := clampf(float(p["g"]) / float(G.GLASS["plants"][p["k"]]["first"]), 0.0, 1.0)
			want = "%s|%d|%s" % [p["k"], 3 if p["ready"] or q > 0.9 or int(G.picked.get(p["k"], 0)) > 0 and q >= 0.3 else int(q * 2.99), p["ready"]]
		if h.get_meta("is", "") == want:
			continue
		h.set_meta("is", want)
		for c in h.get_children():
			c.queue_free()
		if want != "":
			var s := want.split("|")
			var g := plant(s[0], s[2] == "true")
			g.scale = Vector3.ONE * [0.34, 0.55, 0.78, 1.0][int(s[1])]
			h.add_child(g)
	for x in G.GLASS["extras"]:
		var id: String = x["id"]
		if (id in G.glass_extras) == extras.has(id):
			continue
		if extras.has(id):
			extras[id].queue_free()
			extras.erase(id)
			if id == "wings":
				flock = []
			elif id == "mist":
				fog = []
			elif id == "warm":
				glow = null
		else:
			var n := Node3D.new()
			add_child(n)
			extras[id] = n
			call("_" + id, n)

# ------------------------------------------------------------------ the plants
## One plant, full grown, its roots at the origin. Parts are merged so ten of them stay light.
static func plant(k: String, fruit: bool) -> Node3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.roughness = 0.7
	var g := Node3D.new()
	for part in ["green", "fruit"] if fruit else ["green"]:
		var key: String = k + part
		if not _meshes.has(key):
			_meshes[key] = B.merge(_bits(k, part == "fruit"))
		B.mesh_inst(g, _meshes[key], Vector3.ZERO, _paint)
	if k == "pineapple":
		for c in g.get_children():
			(c as Node3D).scale = Vector3.ONE * 1.25
	if k == "lemon":
		var leaf := Nature.puff_mat("puffleaf_a", 0.0, 0.8)
		leaf.set_shader_parameter("tint", Color("6fae4c"))
		leaf.set_shader_parameter("blossom", 0.10)
		leaf.set_shader_parameter("blossom_col", Color("fffaf0"))
		for q in [[Vector3(0, 0.72, 0), 1.25], [Vector3(0.05, 1.05, -0.02), 0.85]]:
			B.mesh_inst(g, Nature.shrub_mesh(), q[0], leaf).scale = Vector3.ONE * float(q[1])
	return g

static func _bits(k: String, fruit: bool) -> Array:
	var out := []
	var add := func(mesh: Mesh, pos: Vector3, hex: String, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> void:
		out.append([mesh, B.xf(pos, rot, scl), Color(hex)])
	var stem := func(a: Vector3, b: Vector3, r: float, hex: String) -> void:
		var bs := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
		out.append([B.cyl_mesh(r * 0.85, r, a.distance_to(b), 10), Transform3D(bs, (a + b) * 0.5), Color(hex)])
		out.append([B.sph_mesh(r * 0.86, r * 1.72, 10), Transform3D(Basis.IDENTITY, b), Color(hex)])
	match k:
		"lemon":
			if not fruit:
				stem.call(Vector3.ZERO, Vector3(0.02, 0.5, 0), 0.055, "9c7350")
				stem.call(Vector3(0.02, 0.5, 0), Vector3(0.04, 0.95, 0), 0.045, "9c7350")
			else:
				for i in range(11):
					var a := i * 2.4
					var y := 0.78 + 0.055 * i
					var r := 0.53 if y < 1.1 else 0.53 - (y - 1.1) * 0.55
					var p := Vector3(cos(a) * r, y, sin(a) * r)
					add.call(B.sph_mesh(0.085, 0.17, 16), p, "ffd93b", Vector3.ZERO, Vector3(1, 1.15, 1))
					add.call(B.sph_mesh(0.032, 0.064, 10), p - Vector3(0, 0.098, 0), "ffcf2e")
		"fig":
			var tips := []
			for i in range(5):
				var a := i * TAU / 5.0 + 0.3
				var r := 0.34 if i % 2 else 0.24
				var tip := Vector3(cos(a) * r, 0.85 + 0.16 * (i % 3), sin(a) * r)
				tips.append([tip, a])
				if not fruit:
					stem.call(Vector3(cos(a) * 0.05, 0, sin(a) * 0.05), tip * Vector3(0.55, 0.6, 0.55), 0.036, "a88c70")
					stem.call(tip * Vector3(0.55, 0.6, 0.55), tip, 0.028, "a88c70")
			for t in tips:
				var tip: Vector3 = t[0]
				if fruit:
					for s in [-1.0, 1.0]:
						var p := tip * Vector3(0.95, 0.76, 0.95) + Vector3(cos(float(t[1]) + s) * 0.10, 0.02 * s, sin(float(t[1]) + s) * 0.10)
						add.call(B.sph_mesh(0.072, 0.144, 14), p, "7c4a86")
						add.call(B.cyl_mesh(0.016, 0.05, 0.09, 10), p + Vector3(0, 0.075, 0), "93a860")
				else:
					for j in range(5):
						var b := float(t[1]) + j * TAU / 5.0
						# a fig leaf is a hand: three rounded fingers
						for f in [-0.55, 0.0, 0.55]:
							add.call(B.leaf_mesh(0.36 if f == 0.0 else 0.28, 0.19, 0.12), tip + Vector3(0, 0.10 - 0.09 * (j % 3), 0), ["5f9f4b", "72b458", "83c267"][j % 3], Vector3(0.55 - 0.45 * (j % 3), b + f, 0))
		"banana":
			if fruit:
				# one fat bunch on an arching stalk
				stem.call(Vector3(0.03, 1.15, 0.05), Vector3(0.16, 1.22, 0.27), 0.03, "a4b85a")
				stem.call(Vector3(0.16, 1.22, 0.27), Vector3(0.20, 0.72, 0.34), 0.028, "a4b85a")
				for row in range(4):
					for j in range(8):
						var a := j * TAU / 8.0 + row * 0.35
						var r := 0.115 - row * 0.012
						var p := Vector3(0.18 + cos(a) * r, 1.10 - row * 0.105, 0.31 + sin(a) * r)
						add.call(B.sph_mesh(0.036, 0.19, 10), p, "ffd84a", Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5))
						add.call(B.sph_mesh(0.013, 0.03, 6), p + Vector3(cos(a) * 0.045, 0.085, sin(a) * 0.045), "8a6a34")
				add.call(B.sph_mesh(0.055, 0.19, 12), Vector3(0.20, 0.66, 0.34), "a34a6a")
			else:
				stem.call(Vector3.ZERO, Vector3(0.01, 0.6, 0.0), 0.105, "a9b86a")
				stem.call(Vector3(0.01, 0.6, 0.0), Vector3(0.03, 1.15, 0.03), 0.088, "b5c878")
				for i in range(10):
					# the newest leaves stand up, the oldest arch right over
					var a := i * 2.4
					var up := 0.12 + 0.11 * i
					add.call(B.leaf_mesh(0.95 - 0.012 * i, 0.36, 0.2), Vector3(0.03 + sin(a) * 0.03, 1.10 + 0.02 * i, 0.03 + cos(a) * 0.03), ["6fb84c", "84c75a", "5fa645"][i % 3], Vector3(-up, a, 0))
		"pineapple":
			if fruit:
				add.call(B.sph_mesh(0.165, 0.42, 20), Vector3(0, 0.50, 0), "eda63a")
				for row in range(6):
					for j in range(9):
						var a := (j + 0.5 * (row % 2)) * TAU / 9.0
						var h := -0.15 + row * 0.06
						var r := 0.165 * sqrt(maxf(0.0, 1.0 - pow(h / 0.21, 2.0)))
						add.call(B.sph_mesh(0.036, 0.05, 8), Vector3(cos(a) * r, 0.50 + h, sin(a) * r), "d98a2c" if (row + j) % 3 else "f6c04a")
				for i in range(12):
					add.call(B.leaf_mesh(0.27 - 0.008 * i, 0.06, 0.3), Vector3(0, 0.66, 0), "5d9c50" if i % 2 else "7ab85f", Vector3(-0.55 - 0.07 * i, i * 2.4, 0))
			else:
				stem.call(Vector3.ZERO, Vector3(0, 0.32, 0), 0.05, "7fa45a")
				for i in range(20):
					add.call(B.leaf_mesh(0.68 - 0.012 * i, 0.085, 0.35), Vector3(0, 0.03 + 0.006 * i, 0), ["5d9c50", "73b05c", "8ac06a"][i % 3], Vector3(-0.35 - 0.035 * i, i * 2.4, 0))
		"dragonfruit":
			for i in range(8):
				var a := i * TAU / 8.0 + 0.2
				var d := Vector3(cos(a), 0, sin(a))
				var long := 0.42 if i % 2 else 0.34
				var pts := [d * 0.06 + Vector3(0, 0.95, 0), d * 0.17 + Vector3(0, 1.22, 0), d * 0.33 + Vector3(0, 1.20, 0), d * 0.44 + Vector3(0, 1.0, 0), d * 0.48 + Vector3(0, 1.16 - long * 1.1, 0)]
				if fruit:
					if i % 2 == 0:
						var p: Vector3 = pts[4] + Vector3(0, -0.1, 0)
						add.call(B.sph_mesh(0.095, 0.23, 16), p, "f0488a")
						for j in range(8):
							add.call(B.leaf_mesh(0.10, 0.055, 0.2), p + Vector3(0, 0.05 - 0.045 * (j % 3), 0) + Vector3(sin(j * 2.4), 0, cos(j * 2.4)) * 0.075, "a8d060", Vector3(-0.9, j * 2.4, 0))
				else:
					for j in range(4):
						stem.call(pts[j], pts[j + 1], 0.052 - 0.004 * j, "5fa65a" if i % 2 else "74b868")
			if not fruit:
				stem.call(Vector3.ZERO, Vector3(0, 1.02, 0), 0.05, "c29a6c")
				for i in range(4):
					var a := i * TAU / 4.0
					stem.call(Vector3(cos(a) * 0.07, 0, sin(a) * 0.07), Vector3(cos(a) * 0.07, 0.98, sin(a) * 0.07), 0.045, "68ac5c")
		"vanilla":
			if not fruit:
				stem.call(Vector3.ZERO, Vector3(0, 1.45, 0), 0.055, "9a7a52")
				for i in range(40):
					add.call(B.sph_mesh(0.035, 0.05, 6), Vector3(cos(i * 2.4) * 0.05, 0.1 + i * 0.033, sin(i * 2.4) * 0.05), "8fa85a" if i % 2 else "a4b86a")
			var was := Vector3(0.09, 0, 0)
			for i in range(18):
				var a := i * 0.75
				var p := Vector3(cos(a) * 0.095, 0.06 + i * 0.078, sin(a) * 0.095)
				var o := Vector3(cos(a), 0, sin(a))
				if not fruit:
					stem.call(was, p, 0.02, "7ab45a")
					add.call(B.leaf_mesh(0.30, 0.15, 0.1), p, "63aa52" if i % 2 else "7cc065", Vector3(0.75 - 0.3 * (i % 3), PI / 2.0 - a, 0))
					if i % 4 == 2:
						# a pale five-petalled orchid with a ruffled trumpet
						var c := p + o * 0.16 + Vector3(0, 0.08, 0)
						for j in range(5):
							add.call(B.sph_mesh(0.05, 0.02, 10), c + Vector3(-sin(a) * cos(j * TAU / 5.0), sin(j * TAU / 5.0), cos(a) * cos(j * TAU / 5.0)) * 0.05, "fdf6cf", Vector3.ZERO, Vector3(1.0, 2.6, 1.0))
						add.call(B.sph_mesh(0.032, 0.064, 10), c + o * 0.035, "ffd65a")
				elif i % 3 == 1 and i > 3:
					for j in range(4):
						add.call(B.sph_mesh(0.016, 0.25, 8), p + o * (0.10 + 0.012 * j) + Vector3(-sin(a) * (j - 1.5) * 0.035, -0.12, cos(a) * (j - 1.5) * 0.035), "8a5a34" if j % 2 else "a07a3c", Vector3(0, 0, (j - 1.5) * 0.08))
				was = p
	return out

# ------------------------------------------------------------------ the comforts
func _mist(n: Node3D) -> void:
	var copper := B.mat("d98a5c", 0.35, 0.5)
	for z in [-2.25, 5.25]:
		B.cyl(n, 0.035, 0.035, 14.4, Vector3(-15.0, 2.95, z), copper, Vector3(0, 0, PI / 2.0), 12)
		for x in XS:
			B.cyl(n, 0.05, 0.03, 0.12, Vector3(x, 2.88, z), copper, Vector3.ZERO, 12)
			B.cyl(n, 0.008, 0.008, 0.5, Vector3(x + 1.0, 3.2, z), copper, Vector3.ZERO, 6)
		var p := CPUParticles3D.new()
		p.amount = 70
		p.lifetime = 1.6
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(6.2, 0.05, 0.3)
		p.direction = Vector3.DOWN
		p.spread = 35.0
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 1.1
		p.gravity = Vector3(0, -0.9, 0)
		p.scale_amount_min = 0.5
		p.scale_amount_max = 1.3
		p.mesh = B.sph_mesh(0.022, 0.044, 6)
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.86, 0.96, 1.0, 0.6)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		p.material_override = mt
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.position = Vector3(-15.0, 2.8, z)
		n.add_child(p)
		fog.append(p)

func _warm(n: Node3D) -> void:
	n.position = STOVE
	var iron := B.mat("5f6f78", 0.5, 0.2)
	var trim := B.mat("e2b855", 0.35, 0.6)
	for k in range(3):
		var a := k * TAU / 3.0 + 0.5
		B.cyl(n, 0.035, 0.05, 0.2, Vector3(cos(a) * 0.2, 0.1, sin(a) * 0.2), iron, Vector3.ZERO, 10)
	B.sphere(n, 0.34, Vector3(0, 0.52, 0), iron, Vector3(1, 1.1, 1), 28)
	B.mesh_inst(n, B.round_cyl(0.27, 0.27, 0.07, 28), Vector3(0, 0.88, 0), iron)
	B.cyl(n, 0.335, 0.335, 0.03, Vector3(0, 0.62, 0), trim, Vector3.ZERO, 30)
	B.cyl(n, 0.07, 0.07, 2.5, Vector3(0, 2.1, 0), iron, Vector3.ZERO, 16)
	B.cyl(n, 0.12, 0.12, 0.06, Vector3(0, 1.5, 0), trim, Vector3.ZERO, 18)
	ember = StandardMaterial3D.new()
	ember.albedo_color = Color("ffb35c")
	ember.emission_enabled = true
	ember.emission = Color("ff8a34")
	# the little round door looks out at the middle of the room
	var d := Node3D.new()
	d.position = Vector3(0, 0.48, 0)
	d.rotation.y = 2.3
	n.add_child(d)
	B.cyl(d, 0.17, 0.17, 0.05, Vector3(0, 0, 0.315), trim, Vector3(PI / 2.0, 0, 0), 28)
	B.cyl(d, 0.135, 0.135, 0.055, Vector3(0, 0, 0.32), ember, Vector3(PI / 2.0, 0, 0), 28)
	for x in [-0.045, 0.045]:
		B.box(d, Vector3(0.018, 0.25, 0.02), Vector3(x, 0, 0.35), iron)
	glow = OmniLight3D.new()
	glow.light_color = Color("ffa860")
	glow.omni_range = 5.0
	glow.position = Vector3(0.5, 0.8, -0.5)
	n.add_child(glow)
	B.solid_cyl(n, 0.36, 1.6, Vector3(0, 0.8, 0))

func _chair(n: Node3D) -> void:
	n.position = CHAIR
	var cane := B.mat("d9a875", 0.8)
	var dark := B.mat("c08a58", 0.8)
	var iron := B.mat("7fb3a6", 0.5)
	# a hooked stand, and the basket swinging from it
	B.mesh_inst(n, B.round_cyl(0.5, 0.52, 0.06, 32), Vector3(-0.1, 0.04, -0.1), iron)
	var s := Node3D.new()
	s.position = Vector3(0, 2.05, 0)
	s.rotation.y = 2.3 - PI / 2.0
	n.add_child(s)
	Critters._tube(s, [Vector3(0, -2.0, -0.55), Vector3(0, -1.0, -0.66), Vector3(0, -0.2, -0.52), Vector3(0, 0.05, -0.22), Vector3(0, 0.0, 0.0)], 0.035, 0.03, iron, 12)
	var b := Node3D.new()
	b.name = "swing"
	s.add_child(b)
	b.set_meta("swing", true)
	B.cyl(b, 0.01, 0.01, 0.34, Vector3(0, -0.17, 0), iron, Vector3.ZERO, 6)
	for k in range(9):
		# ribs of cane curving round from the crown to the seat
		var a := PI + (k - 4) * 0.40
		var pts := []
		for j in range(8):
			var q := j / 7.0
			pts.append(Vector3(sin(a) * sin(q * PI * 0.92) * 0.48, -0.34 - q * 1.05, cos(a) * sin(q * PI * 0.92) * 0.44))
		Critters._tube(b, pts, 0.016, 0.016, cane if k % 2 else dark, 8)
	for j in range(1, 7):
		var q := j / 7.0
		var pts := []
		for k in range(15):
			var a := PI + (k - 7) * 0.235
			pts.append(Vector3(sin(a) * sin(q * PI * 0.92) * 0.48, -0.34 - q * 1.05, cos(a) * sin(q * PI * 0.92) * 0.44))
		Critters._tube(b, pts, 0.014, 0.014, dark, 6)
	B.sphere(b, 0.40, Vector3(0, -1.22, 0.02), B.tmat("fabric", "f6c9c0", 3.0, 0.95), Vector3(1, 0.36, 0.95), 26)
	B.sphere(b, 0.2, Vector3(0.14, -0.99, -0.16), B.tmat("fabric", "f3cf7c", 3.0, 0.95), Vector3(1, 1, 0.5), 20)
	B.sphere(b, 0.19, Vector3(-0.15, -1.0, -0.17), B.tmat("fabric", "9fd0c4", 3.0, 0.95), Vector3(1, 1, 0.5), 20)
	B.solid_cyl(n, 0.45, 1.6, Vector3(0, 0.8, 0))

func _wings(n: Node3D) -> void:
	# their little house on the west wall, over the bench
	var h := Node3D.new()
	h.position = Vector3(-22.25, 1.85, 1.5)
	h.rotation.y = PI / 2.0
	n.add_child(h)
	B.mesh_inst(h, B.round_box(Vector3(0.42, 0.6, 0.2), 0.04), Vector3.ZERO, B.mat("f6c9b4", 0.8))
	for s in [-1.0, 1.0]:
		B.mesh_inst(h, B.round_box(Vector3(0.36, 0.05, 0.3), 0.02), Vector3(s * 0.13, 0.36, 0.02), B.mat("7fb3a6", 0.8), Vector3(0, 0, -s * 0.6))
	for k in range(3):
		B.mesh_inst(h, B.round_box(Vector3(0.05, 0.32, 0.03), 0.02), Vector3((k - 1) * 0.11, -0.05, 0.1), B.mat("7a5640", 0.9))
	var kinds := ["cabbage_white", "peacock_butterfly", "common_blue", "swallowtail"]
	for k in range(12):
		var b := Critters.model(kinds[k % 4])
		b.scale = Vector3.ONE * 0.09
		n.add_child(b)
		flock.append({"n": b, "at": k * 2.63, "sp": 0.16 + 0.05 * (k % 3), "rest": k % 4 == 1, "pot": (k * 3) % 10})

func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	var pp: Vector3 = m.player.global_position
	var near: bool = pp.distance_squared_to(Vector3(-15, 0, 1.5)) < 900.0
	var t := G.ticks() / 1000.0
	for p in fog:
		p.emitting = near and G.time > 330.0 and G.time < 560.0
	if glow:
		var dk: float = 1.0 - float(m.day_f)
		glow.light_energy = (0.35 + 0.9 * dk) * (1.0 + 0.12 * sin(t * 9.0) * sin(t * 5.3))
		glow.visible = near
		ember.emission_energy_multiplier = 1.2 + 0.4 * sin(t * 7.0)
	if not near:
		return
	if extras.has("chair"):
		for c in extras["chair"].find_children("swing", "Node3D", true, false):
			(c as Node3D).rotation.x = sin(t * 1.1) * 0.045
	for f in flock:
		var b: Node3D = f["n"]
		if f["rest"]:
			# some have found a leaf they like
			var on: String = G.pots[f["pot"]].get("k", "")
			b.position = at(f["pot"]) + Vector3(0.05, TALL.get(on, 0.0) + 0.57, 0.05)
			b.rotation.y = float(f["at"])
			Critters.flap(b, t, 1.6, 0.5, 0.6)
			continue
		var q: float = t * float(f["sp"]) + float(f["at"])
		var was := b.position
		b.position = Vector3(-15.0 + 5.6 * sin(q * 1.3 + float(f["at"])), 1.55 + 0.45 * sin(q * 3.1) + 0.12 * sin(t * 7.0 + float(f["at"])), 1.5 + 4.2 * sin(q * 1.9))
		var d := b.position - was
		if Vector2(d.x, d.z).length() > 0.0005:
			b.rotation.y = lerp_angle(b.rotation.y, atan2(d.x, d.z), 0.1)
		Critters.flap(b, t + float(f["at"]), 16.0, 0.8, 0.3)
