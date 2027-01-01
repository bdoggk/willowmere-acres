extends "res://scripts/shop.gd"
## The village museum: bugs under glass bells, a wall of water for the fish, cushions for the
## buried treasure, and frames for your sketches. It starts out empty, and everything in it is
## something you brought (G.museum). Linden Penhallow keeps the desk.

const TANK := Vector3(0, 0.75, -5.75)       # middle of the tank's floor
const TANK_HALF := Vector3(5.6, 1.15, 0.85)

var places := {}              # creature or find -> where it goes: {at, turn, plate}
var shown := {}               # what's been put out -> its node
var fish: Array = []          # {node, a, r, y, z, v}
var bubbles: Array = []
var boards := {}              # wing -> its Label3D
var tank_mat: ShaderMaterial

func build_at(at: Vector3, step: Vector3, yaw: float) -> void:
	name = "Museum"
	half = Vector2(8.6, 6.9)
	tall = 4.3
	begin(at)
	outside = step
	out_yaw = yaw
	var tiles := _drawn(2.0, 128, func(u: float, v: float) -> Color:
		var f := Vector2(fmod(u * 2.0, 1.0), fmod(v * 2.0, 1.0)) - Vector2(0.5, 0.5)
		var c := Color("f3e7cf") if (int(u * 2.0) + int(v * 2.0)) % 2 == 0 else Color("c3d3bd")
		if absf(f.x) + absf(f.y) < 0.16:
			c = Color("d98f6a")
		return c.darkened(0.10) if maxf(absf(f.x), absf(f.y)) > 0.485 else c)
	_shell(tiles, B.mat("f7ecd4", 0.95), "9db894", "b98955")
	_tank()
	_treasures()
	_bug_tables()
	_cases()
	_gallery()
	_desk()
	var hz := half.y
	for x in [-5.2, 5.2]:
		_window(Vector3(x, 2.1, hz), PI, 1.8, 1.5, "9db894")
	for k in range(5):
		_soft(self, Vector3(2.3, 0.02, 1.9), Vector3(0, 0.012, 5.6 - k * 1.85), _cloth("c9584a", 3.0), 0.008)
		_soft(self, Vector3(1.9, 0.022, 1.9), Vector3(0, 0.013, 5.6 - k * 1.85), _cloth("d9705a", 3.0), 0.008)
	# a long padded bench to sit and watch the fish from
	var bn := _group(Vector3(0, 0, -1.9))
	_soft(bn, Vector3(2.3, 0.14, 0.62), Vector3(0, 0.46, 0), _cloth("5f8f6c", 2.0), 0.06)
	_soft(bn, Vector3(2.35, 0.07, 0.66), Vector3(0, 0.37, 0), B.mat("b98955", 0.6), 0.03)
	for sx in [-0.95, 0.95]:
		for sz in [-0.22, 0.22]:
			B.cyl(bn, 0.04, 0.03, 0.36, Vector3(sx, 0.18, sz), B.mat("b98955", 0.6), Vector3.ZERO, 12)
	B.solid(self, Vector3(2.3, 1.0, 0.62), Vector3(0, 0.5, -1.9))
	_spot(Vector3(0, 0, -2.6), 2.3, "Watch the fish", _watch)
	spots[-1]["cond"] = func(): return not fish.is_empty()
	door(2.0, 2.7, "5f8f6c", "7fab88")
	for sx in [-1.0, 1.0]:
		_pot_plant(Vector3(sx * 2.0, 0, hz - 0.5), 1.5, "d98f6a", "7fb863")
	_pendant(Vector3(-5.2, 0, 1.0), "5f8f6c", 9.0, 0.9, 2.2)
	_pendant(Vector3(5.2, 0, 1.0), "5f8f6c", 9.0, 0.9, 2.2)
	_lamp(Vector3(0, 3.3, 3.4), "ffdfb0", 8.0, 0.5, 1.5)
	dog_spot = Vector3(1.9, 0, -0.4)
	finish()

func _board(wing: String, at: Vector3, rot_y: float) -> void:
	var g := _group(at, rot_y)
	for sx in [-0.9, 0.9]:
		B.cyl(g, 0.012, 0.012, maxf(0.1, tall - at.y - 0.3), Vector3(sx, (tall - at.y) * 0.5 + 0.1, 0), B.mat("5b6a72", 0.5, 0.3), Vector3.ZERO, 6)
	_soft(g, Vector3(2.5, 0.52, 0.07), Vector3.ZERO, B.mat("b98955", 0.6), 0.03)
	_soft(g, Vector3(2.36, 0.40, 0.08), Vector3.ZERO, B.mat("5f8f6c", 0.8), 0.03)
	for sd in [0.0, PI]:
		var l := _text(g, "", 46, "fffaf0")
		l.position = Vector3(0, 0, 0.046).rotated(Vector3.UP, sd)
		l.rotation.y = sd
		boards[wing] = boards.get(wing, []) + [l]

func _text(p: Node3D, words: String, size: int, hex: String) -> Label3D:
	var l := Label3D.new()
	l.font = B.font("Fredoka", 600)
	l.text = words
	l.font_size = size
	l.pixel_size = 0.0042
	l.outline_size = 0
	l.modulate = Color(hex)
	p.add_child(l)
	return l

## A little brass plate that says what it is, once it's here.
func _plate(p: Node3D, at: Vector3, rot: Vector3, w: float = 0.56) -> Label3D:
	var g := _group(at, 0.0, p)
	g.rotation = rot
	_soft(g, Vector3(w, 0.13, 0.02), Vector3.ZERO, B.mat("f0d48c", 0.5), 0.01)
	var l := _text(g, "?", 20, "6a4a30")
	l.position.z = 0.013
	l.width = (w - 0.03) / l.pixel_size
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l

func _place(id: String, on: Node3D, at: Vector3, turn: float, size: float, plate: Label3D, near: Vector3) -> void:
	places[id] = {"on": on, "at": at, "turn": turn, "size": size, "plate": plate}
	_spot(near, 1.35, "Look at the %s" % G.wild_name(id).to_lower(), func(): G.say("%s: %s" % [G.wild_name(id), G.CREATURES[id]["note"]]))
	spots[-1]["cond"] = func(): return id in G.museum

# ------------------------------------------------------------------ the wings
func _bug_tables() -> void:
	var ids := G.wing_ids("bugs")
	for r in range(3):
		var g := _group(Vector3(5.45, 0, -3.0 + r * 2.25))
		var wood := B.mat("c98f5c", 0.6)
		_soft(g, Vector3(4.9, 0.08, 0.72), Vector3(0, 0.82, 0), wood, 0.03)
		_soft(g, Vector3(4.7, 0.16, 0.6), Vector3(0, 0.72, 0), B.mat("9db894", 0.7), 0.03)
		for sx in [-2.2, 0.0, 2.2]:
			for sz in [-0.24, 0.24]:
				B.cyl(g, 0.045, 0.032, 0.68, Vector3(sx, 0.34, sz), wood, Vector3.ZERO, 12)
		B.solid(self, Vector3(4.9, 1.3, 0.72), g.position + Vector3(0, 0.65, 0))
		for k in range(6):
			var id: String = ids[r * 6 + k]
			var c := _group(Vector3(-2.0 + k * 0.8, 0.86, -0.04), 0.0, g)
			B.cyl(c, 0.30, 0.31, 0.06, Vector3(0, 0.03, 0), B.mat("a8744a", 0.5), Vector3.ZERO, 32)
			# a cushion of moss, with a pebble and a sprig
			B.sphere(c, 0.27, Vector3(0, 0.05, 0), B.tmat("fabric", "8fb563", 4.0, 1.0), Vector3(1, 0.22, 1), 26)
			B.sphere(c, 0.05, Vector3(0.15, 0.10, -0.10), B.mat("c9bfb0", 0.8), Vector3(1.3, 0.8, 1), 14)
			for q in range(3):
				B.sphere(c, 0.05, Vector3(-0.15 + q * 0.03, 0.12 + q * 0.05, -0.12), B.mat("7fa84e", 0.8), Vector3(1.0, 0.25, 0.5), 12).rotation = Vector3(0, q * 1.3, 0.5)
			_bell(c)
			var pl := _plate(g, Vector3(c.position.x, 0.895, 0.335), Vector3(-0.9, 0, 0), 0.70)
			_place(id, c, Vector3(0, 0.17, 0.02), 0.45, 0.30, pl, g.position + Vector3(c.position.x, 0, 0.5))
	_board("bugs", Vector3(5.2, 3.35, 3.1), 0.0)

## The shell shelf and the gem case: two long cloth-topped tables by the front window.
func _cases() -> void:
	for r in range(2):
		var wing: String = ["shells", "gems"][r]
		var ids := G.wing_ids(wing)
		var g := _group(Vector3(-5.45, 0, 3.15 + r * 1.95))
		var wood := B.mat("c98f5c", 0.6)
		_soft(g, Vector3(4.9, 0.08, 0.78), Vector3(0, 0.82, 0), wood, 0.03)
		_soft(g, Vector3(4.7, 0.16, 0.66), Vector3(0, 0.72, 0), B.mat(["8fc4d4", "b79ad0"][r], 0.7), 0.03)
		_soft(g, Vector3(4.76, 0.03, 0.66), Vector3(0, 0.87, -0.02), B.tmat("soil", "f2dcb0", 2.0, 1.0) if r == 0 else _cloth("6a5690", 3.0), 0.012)
		for sx in [-2.2, 0.0, 2.2]:
			for sz in [-0.26, 0.26]:
				B.cyl(g, 0.045, 0.032, 0.68, Vector3(sx, 0.34, sz), wood, Vector3.ZERO, 12)
		B.solid(self, Vector3(4.9, 1.3, 0.78), g.position + Vector3(0, 0.65, 0))
		for k in range(ids.size()):
			var x := -2.08 + k * 0.594
			var c := _group(Vector3(x, 0.88, -0.06), 0.0, g)
			if r == 0:
				B.sphere(c, 0.22, Vector3(0, 0, 0), B.tmat("soil", "f6e4bd", 3.0, 1.0), Vector3(1, 0.20, 0.9), 24)
			else:
				_soft(c, Vector3(0.44, 0.10, 0.42), Vector3(0, 0.045, 0), _cloth("f3e4f4", 4.0), 0.045)
			var pl := _plate(g, Vector3(x, 0.895, 0.345), Vector3(-0.9, 0, 0), 0.54)
			_place(ids[k], c, Vector3(0, 0.04 if r == 0 else 0.09, 0), 0.2, 0.40, pl, g.position + Vector3(x, 0, 0.55))
	_board("shells", Vector3(-6.75, 3.0, 5.6), 0.0)
	_board("gems", Vector3(-4.05, 3.0, 5.6), 0.0)

static var _glass: StandardMaterial3D
func _bell(c: Node3D) -> void:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.88, 0.97, 1.0, 0.13)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.04
		_glass.metallic_specular = 0.7
	var tube := CylinderMesh.new()
	tube.top_radius = 0.27
	tube.bottom_radius = 0.27
	tube.height = 0.30
	tube.radial_segments = 32
	tube.cap_bottom = false
	tube.cap_top = false
	B.mesh_inst(c, tube, Vector3(0, 0.21, 0), _glass, Vector3.ZERO, false)
	var dome := SphereMesh.new()
	dome.radius = 0.27
	dome.height = 0.27
	dome.is_hemisphere = true
	dome.radial_segments = 32
	B.mesh_inst(c, dome, Vector3(0, 0.36, 0), _glass, Vector3.ZERO, false).scale.y = 0.8
	B.sphere(c, 0.035, Vector3(0, 0.60, 0), B.mat("e0b65a", 0.3, 0.3), Vector3.ONE, 14)

func _treasures() -> void:
	var ids := G.wing_ids("finds")
	for k in range(ids.size()):
		var at := Vector3(-7.25 + (k % 4) * 1.42, 0, -2.9 + (k / 4) * 2.15)
		var g := _group(at)
		_soft(g, Vector3(0.66, 0.12, 0.66), Vector3(0, 0.06, 0), B.mat("e9dcc4", 0.8), 0.03)
		_soft(g, Vector3(0.50, 0.80, 0.50), Vector3(0, 0.50, 0), B.mat("f6eedd", 0.8), 0.04)
		_soft(g, Vector3(0.64, 0.10, 0.64), Vector3(0, 0.93, 0), B.mat("e9dcc4", 0.8), 0.03)
		_soft(g, Vector3(0.50, 0.11, 0.50), Vector3(0, 1.01, 0), _cloth(["c9584a", "5f8fa8", "8d62a8", "d9a03c"][k % 4], 2.5), 0.05)
		for sx in [-0.24, 0.24]:
			for sz in [-0.24, 0.24]:
				B.sphere(g, 0.028, Vector3(sx, 1.01, sz), B.mat("e0b65a", 0.4, 0.3), Vector3.ONE, 10)
		B.solid(self, Vector3(0.62, 1.4, 0.62), at + Vector3(0, 0.7, 0))
		var pl := _plate(g, Vector3(0, 0.72, 0.262), Vector3.ZERO, 0.48)
		_place(ids[k], g, Vector3(0, 1.05, 0), 0.0, 0.52, pl, at + Vector3(0, 0, 0.45))
	_board("finds", Vector3(-5.1, 3.35, 3.1), 0.0)

func _gallery() -> void:
	var ids := G.wing_ids("animals")
	for k in range(ids.size()):
		var left := k < 5
		var g := _group(Vector3((-half.x if left else half.x), 2.2, -4.0 + (k % 5) * 1.75), PI / 2.0 if left else -PI / 2.0)
		_soft(g, Vector3(1.16, 1.3, 0.07), Vector3(0, 0, 0.03), B.mat("b98955", 0.55), 0.03)
		_soft(g, Vector3(1.02, 1.16, 0.06), Vector3(0, 0, 0.045), B.mat("fbf5e6", 0.95), 0.01)
		_soft(g, Vector3(0.86, 0.96, 0.04), Vector3(0, 0.05, 0.060), B.mat("e6dac2", 0.95), 0.01)
		var pl := _plate(g, Vector3(0, -0.53, 0.085), Vector3.ZERO, 0.62)
		_place(ids[k], g, Vector3(0, 0.05, 0.085), 0.0, 0.82, pl, g.position * Vector3(1, 0, 1) + Vector3(0.9 if left else -0.9, 0, 0))
	# one sign on each side
	_board("animals", Vector3(-half.x + 0.55, 3.35, -0.5), PI / 2.0)
	_board("animals", Vector3(half.x - 0.55, 3.35, -0.5), -PI / 2.0)

# ------------------------------------------------------------------ the water
func _tank() -> void:
	var h := TANK_HALF
	var g := _group(TANK)
	# the stone base and the wooden frame
	_soft(g, Vector3(h.x * 2.0 + 0.5, 0.75, h.z * 2.0 + 0.4), Vector3(0, -0.375, 0), B.tmat("stone", "dccfb8", 0.7, 0.9), 0.06)
	_soft(g, Vector3(h.x * 2.0 + 0.6, 0.12, h.z * 2.0 + 0.5), Vector3(0, 0.0, 0), B.mat("b98955", 0.6), 0.04)
	_soft(g, Vector3(h.x * 2.0 + 0.6, 0.30, h.z * 2.0 + 0.5), Vector3(0, h.y * 2.0 + 0.15, 0), B.mat("b98955", 0.6), 0.06)
	for k in range(5):
		_soft(g, Vector3(0.14, h.y * 2.0, 0.14), Vector3(-h.x + k * h.x * 0.5, h.y, h.z), B.mat("c9996a", 0.6), 0.04)
	B.solid(self, Vector3(h.x * 2.0 + 0.6, 3.0, h.z * 2.0 + 0.6), TANK + Vector3(0, 0.75, 0))
	# water going from light to deep, with sunbeams wandering down it
	tank_mat = ShaderMaterial.new()
	tank_mat.shader = Shader.new()
	tank_mat.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float day = 1.0;
void fragment() {
	vec3 c = mix(vec3(0.38, 0.78, 0.80), vec3(0.10, 0.36, 0.50), smoothstep(0.0, 1.0, UV.y));
	float x = UV.x * 26.0 + UV.y * 3.5;
	float b = sin(x + TIME * 0.25) * sin(x * 0.63 - TIME * 0.19) + 0.4 * sin(x * 2.1 + TIME * 0.33);
	c += vec3(0.20, 0.26, 0.20) * smoothstep(0.25, 1.1, b) * (1.0 - UV.y);
	ALBEDO = c * mix(0.62, 1.0, day);
}
"""
	var back := QuadMesh.new()
	back.size = Vector2(h.x * 2.0, h.y * 2.0)
	B.mesh_inst(g, back, Vector3(0, h.y, -h.z + 0.02), tank_mat, Vector3.ZERO, false)
	_soft(g, Vector3(h.x * 2.0, 0.16, h.z * 2.0), Vector3(0, 0.12, 0), B.mat("f0dcb0", 0.95), 0.03)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for k in range(16):
		var x := r.randf_range(-h.x + 0.3, h.x - 0.3)
		B.sphere(g, r.randf_range(0.08, 0.26), Vector3(x, 0.22, r.randf_range(-h.z + 0.25, h.z * 0.4)), B.mat(["b9b0a4", "a3b0ae", "cbbfae"][k % 3], 0.8), Vector3(1.3, 0.8, 1), 18)
	# ribbons of weed
	for k in range(13):
		var x := -h.x + 0.5 + k * (h.x * 2.0 - 1.0) / 12.0 + r.randf_range(-0.2, 0.2)
		var z := r.randf_range(-h.z + 0.15, -h.z * 0.3)
		for j in range(3):
			var tall_ := r.randf_range(0.6, 1.6)
			var w := B.sphere(g, 0.5, Vector3(x + j * 0.12, 0.15 + tall_ * 0.5, z + j * 0.05), B.mat(["6fae5a", "8cc46a", "4f9468"][(k + j) % 3], 0.8), Vector3(0.10, tall_, 0.05), 14)
			w.rotation.z = (j - 1) * 0.12
	# a sunken pot for somebody to hide behind
	var pot := Critters.model("clay_pot")
	pot.position = Vector3(3.3, 0.22, 0.1)
	pot.rotation = Vector3(0.3, 0.5, 1.25)
	pot.scale = Vector3.ONE * 0.75
	g.add_child(pot)
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 1, 1, 0.45)
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for k in range(20):
		var b := B.sphere(g, 0.022 + 0.008 * (k % 3), Vector3.ZERO, bm, Vector3.ONE, 10)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bubbles.append([b, [-3.9, 0.6, 4.1][k % 3] + r.randf_range(-0.08, 0.08), r.randf()])
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.72, 0.94, 0.98, 0.10)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.roughness = 0.04
	var front := QuadMesh.new()
	front.size = Vector2(h.x * 2.0, h.y * 2.0)
	B.mesh_inst(g, front, Vector3(0, h.y, h.z + 0.01), pane, Vector3.ZERO, false)
	for x in [-3.4, 0.0, 3.4]:
		var l := OmniLight3D.new()
		l.light_color = Color("d6fbf6")
		l.omni_range = 3.4
		l.light_energy = 1.5
		l.light_specular = 0.1
		l.position = Vector3(x, h.y * 2.0 - 0.25, 0.25)
		g.add_child(l)
	boards["fish"] = []
	var bd := _group(Vector3(0, TANK.y + h.y * 2.0 + 0.15, TANK.z + h.z + 0.27))
	_soft(bd, Vector3(3.1, 0.42, 0.05), Vector3.ZERO, B.mat("5f8f6c", 0.8), 0.02)
	var l2 := _text(bd, "", 46, "fffaf0")
	l2.position.z = 0.032
	boards["fish"].append(l2)

func _add_fish(id: String) -> void:
	var k: int = G.FISHES.keys().find(id)
	var f := Fishes.model(id)
	var piv := Node3D.new()
	add_child(piv)
	piv.add_child(f)
	var big := clampf(0.30 + float(G.FISHES[id]["size"][1]) / 170.0, 0.32, 0.95)
	f.scale = Vector3.ONE * big
	B.no_gi(piv)
	var deep := 0.45 + 0.62 * float((k * 11) % 28) / 28.0 * 2.0
	fish.append({"node": piv, "x": -4.8 + fmod(k * 3.7, 9.6), "dir": 1.0 if k % 2 else -1.0, "turn": 0.0, "y": deep, "z": [-0.25, 0.1, 0.42][k % 3], "v": 0.22 + 0.05 * (k % 5), "big": big, "seed": k * 1.7})
	shown[id] = piv

func _swim(delta: float) -> void:
	var t := G.ticks() / 1000.0
	for f in fish:
		var lim: float = TANK_HALF.x - 0.2 - float(f["big"]) * 0.5
		f["x"] = float(f["x"]) + delta * float(f["v"]) * float(f["dir"])
		if absf(f["x"]) > lim:
			f["x"] = clampf(f["x"], -lim, lim)
			f["dir"] = -float(f["dir"])
		# turns smoothly round at the ends
		f["turn"] = move_toward(float(f["turn"]), 0.0 if f["dir"] > 0.0 else PI, delta * 2.6)
		var n: Node3D = f["node"]
		n.position = TANK + Vector3(f["x"], float(f["y"]) + sin(t * 0.7 + float(f["seed"])) * 0.07, f["z"])
		n.rotation.y = float(f["turn"]) + sin(t * 3.2 + float(f["seed"])) * 0.07
	for b in bubbles:
		var q := fmod(t * 0.16 + float(b[2]), 1.0)
		(b[0] as Node3D).position = Vector3(float(b[1]) + sin(t * 2.0 + float(b[2]) * 30.0) * 0.04, 0.2 + q * (TANK_HALF.y * 2.0 - 0.3), 0.3)

func _watch() -> void:
	if int(G.enjoyed.get("aquarium", 0)) == G.day:
		G.say("Round and round they go. Somebody waves a fin at you.")
		return
	G.enjoyed["aquarium"] = G.day
	G.pass_time(15)
	G.fun = minf(100, G.fun + 8 + fish.size())
	G.say("You sit and watch the fish go by. Fun +%d" % (8 + fish.size()))

# ------------------------------------------------------------------ the desk
func _desk() -> void:
	var at := Vector3(4.9, 0, 4.9)
	var c := _counter(at, 2.7, "5f8f6c", "7fab88", 0.0)
	_soft(c, Vector3(0.44, 0.07, 0.32), Vector3(-0.45, 1.05, 0.05), B.mat("8d5a3c", 0.7), 0.02, Vector3(0, 0.15, 0))
	_soft(c, Vector3(0.40, 0.05, 0.28), Vector3(-0.45, 1.09, 0.05), B.mat("fbf3df", 0.95), 0.015, Vector3(0, 0.15, 0))
	B.cyl(c, 0.05, 0.06, 0.12, Vector3(0.05, 1.08, 0.1), B.mat("5f8fa8", 0.4), Vector3.ZERO, 16)
	for k in range(3):
		B.cyl(c, 0.008, 0.008, 0.2, Vector3(0.04 + k * 0.012, 1.18, 0.1), B.mat(["f3cf7c", "d9584a", "7fa86a"][k], 0.7), Vector3(0.1, 0, 0.25 * (1 - k)), 6)
	# a reading glass and a globe
	var tm := TorusMesh.new()
	tm.inner_radius = 0.085
	tm.outer_radius = 0.11
	B.mesh_inst(c, tm, Vector3(-0.95, 1.03, 0.12), B.mat("e0b65a", 0.35, 0.3))
	B.cyl(c, 0.018, 0.022, 0.2, Vector3(-1.1, 1.03, 0.24), B.mat("8d5a3c", 0.6), Vector3(PI / 2.0, 0, 0) + Vector3(0, -0.9, 0), 10)
	B.cyl(c, 0.10, 0.13, 0.05, Vector3(0.95, 1.05, 0), B.mat("b98955", 0.6), Vector3.ZERO, 20)
	B.sphere(c, 0.19, Vector3(0.95, 1.28, 0), B.mat("7fc0d8", 0.35), Vector3.ONE, 26)
	for k in range(6):
		var a := k * 2.1
		var d := Vector3(cos(a) * 0.8, 0.5 * sin(a * 1.7), sin(a) * 0.8).normalized()
		B.sphere(c, 0.075, Vector3(0.95, 1.28, 0) + d * 0.128, B.mat("8fbf6a", 0.7), Vector3.ONE, 14)
	_keeper("linden", Vector3(4.9, 0, 3.95), 0.0)
	_spot(at + Vector3(0, 0, 0.15), 2.7, "Linden's desk", town.counter)
	spots[-1]["cond"] = func(): return folk[0]["node"].visible

# ------------------------------------------------------------------ putting things out
func dress() -> void:
	super.dress()
	var put := 0
	for id in G.museum:
		if shown.has(id):
			continue
		if put >= 2:
			break       # the rest in the next few frames, so the door opens without a hitch
		put += 1
		if G.FISHES.has(id):
			_add_fish(id)
			continue
		var p: Dictionary = places[id]
		var n := Node3D.new()
		(p["on"] as Node3D).add_child(n)
		n.position = p["at"]
		if G.CREATURES[id]["group"] == "animals":
			preload("res://scripts/wild.gd").page(n, id, p["size"])
		else:
			var c := Critters.model(id)
			n.add_child(c)
			c.rotation.y = p["turn"]
			c.scale = Vector3.ONE * float(p["size"])
			if G.CREATURES[id]["group"] == "bugs":
				var wide: bool = G.CREATURES[id]["look"]["kind"] in ["butterfly", "dragon"]
				if wide:
					c.scale *= 1.25
					c.rotation = Vector3(0.75, 0.15, 0)
					c.position.y = 0.10
				n.set_meta("bug", c)
		var pl: Label3D = p["plate"]
		pl.text = G.wild_name(id)
		pl.font_size = int(minf(20.0, (pl.width * pl.pixel_size + 0.03) * 520.0 / pl.text.length()))
		shown[id] = n
	# somebody started a new farm: clear the shelves
	for id in shown.keys():
		if not id in G.museum:
			(shown[id] as Node3D).queue_free()
			fish = fish.filter(func(f): return f["node"] != shown[id])
			if places.has(id):
				(places[id]["plate"] as Label3D).text = "?"
			shown.erase(id)
	for w in boards:
		var ids := G.wing_ids(w)
		var n := ids.filter(func(k): return k in G.museum).size()
		for l in boards[w]:
			(l as Label3D).text = "%s  %s" % [G.WILD["wings"][w]["name"], "%d / %d" % [n, ids.size()] if n < ids.size() else "★"]

func tick(delta: float) -> void:
	dress()
	var h: Dictionary = folk[0]
	if h["node"].visible:
		var hello: Array = G.TOWN["museum"]["hello"]
		town.nb.tick_person(h, delta, hello[G.day % hello.size()])
	_swim(delta)
	tank_mat.set_shader_parameter("day", m.day_f)
	var t := G.ticks() / 1000.0
	for id in shown:
		var n: Node3D = shown[id]
		if n.has_meta("bug"):
			Critters.flap(n.get_meta("bug"), t + id.hash() % 50, 1.6, 0.25, 0.25)
