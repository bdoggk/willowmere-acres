class_name Furnish
extends RefCounted
## Draws the farmhouse furniture. Each piece in data/furniture.json has a function of the same
## name here. A piece is built round its own middle, standing on the floor and facing +z; on a
## wall, +z points into the room. home.gd places them and moves them about.

var r: Room                    # lends its soft blocks and cloth
var g: Node3D                  # the piece being built
var a := ""                    # its two colours
var b := ""
var lights: Array = []         # [light, by day, by night]
var ticking: Array = []        # moving parts: [node, what]

func _init(room: Room) -> void:
	r = room

func make(id: String, cols: Array) -> Node3D:
	g = Node3D.new()
	a = cols[0] if cols.size() > 0 else "fdf6e6"
	b = cols[1] if cols.size() > 1 else a
	lights = []
	ticking = []
	if has_method("_" + id):
		call("_" + id)
	return g

func _s(size: Vector3, pos: Vector3, hex: String, rad: float = 0.04, rot: Vector3 = Vector3.ZERO, rough: float = 0.7) -> MeshInstance3D:
	return r._soft(g, size, pos, B.mat(hex, rough), rad, rot)

func _c(size: Vector3, pos: Vector3, hex: String, rad: float = 0.1, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return r._soft(g, size, pos, r._cloth(hex, 1.8), rad, rot)

func _leg(p: Vector3, h: float, hex: String, top: float = 0.045, foot: float = 0.03) -> void:
	B.cyl(g, top, foot, h, p + Vector3(0, h * 0.5, 0), B.mat(hex, 0.7), Vector3.ZERO, 12)

func _glow(pos: Vector3, reach: float, day: float, night: float, col: String = "ffcf92") -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(col)
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.position = pos
	g.add_child(l)
	lights.append([l, day, night])

func _shade(top: float, foot: float, h: float, pos: Vector3) -> void:
	B.cyl(g, top, foot, h, pos, r.shades, Vector3.ZERO, 26).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _dark(hex: String, by: float = 0.18) -> String:
	return Color(hex).darkened(by).to_html(false)

# ---------------------------------------------------------------- what came with the house
func _bed() -> void:
	_s(Vector3(0.16, 1.45, 1.95), Vector3(-1.35, 0.72, 0), a, 0.07)
	B.cyl(g, 0.62, 0.62, 0.15, Vector3(-1.35, 1.4, 0), B.mat(a, 0.7), Vector3(0, 0, PI / 2.0), 28)
	_s(Vector3(0.14, 0.75, 1.95), Vector3(1.32, 0.42, 0), a, 0.06)
	for sz in [-0.93, 0.93]:
		_s(Vector3(2.6, 0.22, 0.1), Vector3(0, 0.38, sz), a)
		B.sphere(g, 0.09, Vector3(1.32, 0.86, sz * 0.97), B.mat(a, 0.7))
		B.sphere(g, 0.1, Vector3(-1.35, 1.52, sz * 0.97), B.mat(a, 0.7))
	_s(Vector3(2.55, 0.34, 1.76), Vector3(0, 0.52, 0), "fdf8ec", 0.12, Vector3.ZERO, 0.95)
	r._soft(g, Vector3(1.85, 0.3, 2.0), Vector3(0.33, 0.64, 0), r.get("quilt_mat"), 0.14)
	_c(Vector3(0.4, 0.32, 1.98), Vector3(-0.52, 0.66, 0), "fbeed2", 0.14)
	for sz in [-0.44, 0.44]:
		_c(Vector3(0.52, 0.24, 0.74), Vector3(-1.0, 0.8, sz), "fdf8ec", 0.115, Vector3(0, 0, -0.35))
	_c(Vector3(0.36, 0.2, 0.42), Vector3(-0.72, 0.86, 0), "e79a8f", 0.095, Vector3(0, 0, -0.5))

func _night() -> void:
	_s(Vector3(0.58, 0.62, 0.55), Vector3(0, 0.36, 0), a, 0.05)
	_s(Vector3(0.66, 0.06, 0.62), Vector3(0, 0.69, 0), b, 0.025)
	B.sphere(g, 0.03, Vector3(0.31, 0.45, 0), B.mat(b, 0.7))
	B.sphere(g, 0.12, Vector3(-0.05, 0.82, 0), B.mat("8fb8b4", 0.4), Vector3(1, 0.95, 1), 18)
	B.cyl(g, 0.02, 0.02, 0.16, Vector3(-0.05, 0.98, 0), B.mat(b, 0.7), Vector3.ZERO, 8)
	_shade(0.12, 0.21, 0.24, Vector3(-0.05, 1.14, 0))
	_s(Vector3(0.18, 0.04, 0.24), Vector3(0.18, 0.74, 0.14), "d9705a", 0.012, Vector3(0, 0.4, 0), 0.8)
	_glow(Vector3(0.15, 1.3, 0.05), 3.6, 0.15, 1.3, "ffc98a")

func _mirror() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("dcebea")
	glass.metallic = 0.55
	glass.roughness = 0.12
	_s(Vector3(0.62, 1.62, 0.07), Vector3(0, 0.95, 0), a, 0.03, Vector3(-0.08, 0, 0))
	r._soft(g, Vector3(0.49, 1.48, 0.075), Vector3(0, 0.95, 0.006), glass, 0.03, Vector3(-0.08, 0, 0))
	for sx in [-0.36, 0.36]:
		_s(Vector3(0.06, 1.1, 0.06), Vector3(sx, 0.55, 0), a, 0.025)
		_s(Vector3(0.07, 0.06, 0.46), Vector3(sx, 0.04, 0.04), a, 0.025)
		B.sphere(g, 0.045, Vector3(sx, 1.12, 0), B.mat("e0705e", 0.6))
	for s in [-1.0, 1.0]:
		B.sphere(g, 0.075, Vector3(s * 0.075, 1.79, -0.06), B.mat("e0705e", 0.8), Vector3(1.1, 0.7, 0.4), 16)
	B.sphere(g, 0.035, Vector3(0, 1.79, -0.05), B.mat("c85a4a", 0.8))

func _easel() -> void:
	var wood := B.mat(a, 0.7)
	for sx in [-0.28, 0.28]:
		B.cyl(g, 0.022, 0.026, 1.75, Vector3(sx * 1.1, 0.86, 0), wood, Vector3(-0.12, 0, sx * -0.35), 8)
	B.cyl(g, 0.022, 0.026, 1.6, Vector3(0, 0.78, -0.35), wood, Vector3(0.3, 0, 0), 8)
	_s(Vector3(0.85, 0.05, 0.12), Vector3(0, 0.82, 0.06), a, 0.02)
	_s(Vector3(0.82, 0.66, 0.04), Vector3(0, 1.18, 0.02), "fdf8ec", 0.015, Vector3(-0.12, 0, 0), 0.9)
	# the sketch is a little house
	var sk := r._group(Vector3(0, 1.17, 0.045), 0.0, g)
	sk.rotation.x = -0.12
	r._soft(sk, Vector3(0.34, 0.24, 0.01), Vector3(0, -0.08, 0), B.mat("f3cf7c", 0.9), 0.004)
	B.cyl(sk, 0.0, 0.29, 0.2, Vector3(0, 0.13, 0), B.mat("7fa8b4", 0.9), Vector3.ZERO, 4).scale = Vector3(1, 1, 0.04)
	r._soft(sk, Vector3(0.08, 0.14, 0.014), Vector3(0, -0.13, 0.003), B.mat("d9705a", 0.9), 0.004)
	for k in range(3):
		var pc: String = ["8fb8b4", "e79a8f", "f3cf7c"][k]
		var pp := Vector3(-0.62 + k * 0.27, 0, 0.32 + (k % 2) * 0.16)
		B.cyl(g, 0.11, 0.11, 0.2, pp + Vector3(0, 0.1, 0), B.mat("dfe5e6", 0.3, 0.5), Vector3.ZERO, 18)
		B.cyl(g, 0.112, 0.112, 0.09, pp + Vector3(0, 0.11, 0), B.mat(pc, 0.7), Vector3.ZERO, 18)
		B.cyl(g, 0.095, 0.095, 0.01, pp + Vector3(0, 0.198, 0), B.mat(pc, 0.3), Vector3.ZERO, 18)

func _desk() -> void:
	_s(Vector3(1.5, 0.08, 0.72), Vector3(0, 0.86, 0), a, 0.03)
	_s(Vector3(0.44, 0.7, 0.62), Vector3(0.48, 0.47, 0), "e8b9ae")
	for y in [0.32, 0.62]:
		_s(Vector3(0.36, 0.24, 0.03), Vector3(0.48, y, 0.31), "f0c9be", 0.012)
		B.sphere(g, 0.028, Vector3(0.48, y, 0.345), B.mat("e0b65a", 0.3, 0.6), Vector3.ONE, 10)
	for sz in [-0.28, 0.28]:
		_leg(Vector3(-0.65, 0, sz), 0.82, a, 0.035, 0.028)
	for sx in [-1.0, 1.0]:
		_s(Vector3(0.24, 0.035, 0.32), Vector3(-0.15 + sx * 0.122, 0.92, 0.08), "fdf8ec", 0.014, Vector3(0, 0, sx * 0.07), 0.9)
		for k in range(4):
			_s(Vector3(0.16, 0.003, 0.01), Vector3(-0.15 + sx * 0.122, 0.942, k * 0.05), "a89a88", 0.001, Vector3(0, 0, sx * 0.07), 0.9)
	B.cyl(g, 0.05, 0.045, 0.12, Vector3(0.32, 0.96, -0.12), B.mat("8fb8b4", 0.4), Vector3.ZERO, 16)
	for k in range(3):
		B.cyl(g, 0.009, 0.009, 0.2, Vector3(0.31 + k * 0.015, 1.06, -0.12), B.mat(["d9705a", "f3cf7c", "7fa863"][k], 0.7), Vector3((k - 1) * 0.15, 0, (k - 1) * 0.2), 6)

func _seat(w: float) -> void:
	var c := r._cloth(a, 1.6)
	r._soft(g, Vector3(w, 0.36, 0.9), Vector3(0, 0.34, 0), c, 0.14)
	var n := 1 if w < 1.4 else 2
	var cw := (w - 0.32) / n
	for k in range(n):
		var x := (k - (n - 1) * 0.5) * cw
		r._soft(g, Vector3(cw, 0.2, 0.72), Vector3(x, 0.56, 0.08), c, 0.095)
		r._soft(g, Vector3((w - 0.05) / n, 0.95, 0.3), Vector3((k - (n - 1) * 0.5) * (w - 0.05) / n, 0.82, -0.36), c, 0.145, Vector3(-0.12, 0, 0))
	for sx in [-1.0, 1.0]:
		r._soft(g, Vector3(0.26, 0.5, 0.86), Vector3(sx * (w * 0.5 - 0.04), 0.55, 0.03), c, 0.125)
		for sz in [-0.3, 0.3]:
			_leg(Vector3(sx * (w * 0.5 - 0.14), 0, sz), 0.18, "a8744a")
	_c(Vector3(0.44, 0.42, 0.16), Vector3(0.05 if n == 1 else -0.62, 0.84, -0.08), b, 0.078, Vector3(-0.3, 0, 0.15))

func _armchair() -> void:
	_seat(1.0)

func _table() -> void:
	var wood := B.mat(b, 0.65)
	B.cyl(g, 0.95, 0.95, 0.08, Vector3(0, 0.88, 0), wood, Vector3.ZERO, 40)
	B.cyl(g, 0.11, 0.16, 0.8, Vector3(0, 0.44, 0), wood, Vector3.ZERO, 18)
	B.cyl(g, 0.34, 0.44, 0.09, Vector3(0, 0.05, 0), wood, Vector3.ZERO, 24)
	# gingham cloth with a soft hanging edge
	var cl := r._gingham(a)
	B.cyl(g, 1.0, 1.0, 0.025, Vector3(0, 0.935, 0), cl, Vector3.ZERO, 40)
	for k in range(28):
		var t := k * TAU / 28.0
		r._soft(g, Vector3(0.235, 0.24 + (k % 2) * 0.03, 0.03), Vector3(cos(t) * 1.0, 0.83, sin(t) * 1.0), cl, 0.012, Vector3(0, PI / 2.0 - t, 0))
	# a berry pie, two places laid and a jug of flowers
	var table := g
	g = Node3D.new()
	g.name = "Pie"      # makes way for whatever you cook
	table.add_child(g)
	B.cyl(g, 0.21, 0.17, 0.07, Vector3(0.32, 0.985, 0.18), B.mat("8fa7cf", 0.3), Vector3.ZERO, 24)
	B.cyl(g, 0.185, 0.185, 0.03, Vector3(0.32, 1.02, 0.18), B.mat("a3344a", 0.35), Vector3.ZERO, 24)
	for k in range(5):
		for q in [0.0, PI / 2.0]:
			var off := (k - 2) * 0.075
			_s(Vector3(sqrt(maxf(0.004, 0.19 * 0.19 - off * off)) * 2.0, 0.018, 0.034), Vector3(0.32, 1.042, 0.18) + Vector3(0, 0, off).rotated(Vector3.UP, q), "e6b36a", 0.007, Vector3(0, q, 0), 0.8)
	g = table
	for sz in [-1.0, 1.0]:
		B.cyl(g, 0.17, 0.13, 0.02, Vector3(-0.3, 0.957, sz * 0.62), B.mat("fdf8ec", 0.3), Vector3.ZERO, 24)
		B.cyl(g, 0.055, 0.048, 0.11, Vector3(0.05, 1.0, sz * 0.7), B.mat("8fb8b4", 0.35), Vector3.ZERO, 16)
	B.cyl(g, 0.07, 0.1, 0.24, Vector3(-0.22, 1.06, 0.0), B.mat("fbeed2", 0.35), Vector3.ZERO, 20)
	_flowers(Vector3(-0.22, 1.12, 0), 9, 0.24, 0.08, ["ff8f9a", "ffd36a", "fff6e8", "c7a4ec"])
	for ch in [[-1.25, 0.0], [1.25, PI]]:
		var c := r._group(Vector3(0, 0, ch[0]), ch[1], g)
		var was := g
		g = c
		_chair()
		g = was

func _flowers(at: Vector3, n: int, h: float, size: float, cols: Array) -> void:
	var fl := []
	for k in range(n):
		var t := k * 2.4
		var lean := 0.16 + 0.05 * k
		fl.append([Transform3D(Basis.from_euler(Vector3(sin(t) * lean, t, -cos(t) * lean)), at + Vector3(cos(t) * 0.03, 0, sin(t) * 0.03)), Color(cols[k % cols.size()]).srgb_to_linear()])
	Nature.scatter(g, Nature.flower("round", h, size), fl, B.plant_mat(0.0), true)

func _chair() -> void:
	var wood := B.mat("e0b684", 0.7)      # the seat faces local +z
	_s(Vector3(0.52, 0.07, 0.5), Vector3(0, 0.55, 0), "e0b684", 0.03)
	_c(Vector3(0.46, 0.09, 0.44), Vector3(0, 0.61, 0), "8fb8b4", 0.042)
	for sx in [-0.2, 0.2]:
		for sz in [-0.19, 0.19]:
			B.cyl(g, 0.03, 0.024, 0.54, Vector3(sx, 0.27, sz), wood, Vector3.ZERO, 10)
		B.cyl(g, 0.026, 0.03, 0.62, Vector3(sx, 0.87, -0.23), wood, Vector3(-0.1, 0, 0), 10)
	for y in [0.86, 1.08]:
		_s(Vector3(0.5, 0.12, 0.045), Vector3(0, y, -0.24 - (y - 0.86) * 0.1), "e0b684", 0.02, Vector3(-0.1, 0, 0))

func _bookcase() -> void:
	_s(Vector3(1.3, 2.3, 0.06), Vector3(0, 1.2, -0.2), b, 0.02, Vector3.ZERO, 0.8)
	for sx in [-0.65, 0.65]:
		_s(Vector3(0.07, 2.4, 0.42), Vector3(sx, 1.2, 0), a, 0.025)
	for y in [0.1, 0.62, 1.14, 1.66, 2.38]:
		_s(Vector3(1.36, 0.06, 0.44), Vector3(0, y, 0), a, 0.025)
	r._books(g, Vector3(-0.6, 0.13, 0.02), 1.18, 1, 0.4)
	r._books(g, Vector3(-0.6, 0.65, 0.02), 0.75, 2, 0.4)
	r._books(g, Vector3(-0.2, 1.17, 0.02), 0.8, 3, 0.4)
	r._books(g, Vector3(-0.6, 1.69, 0.02), 0.7, 4, 0.42)
	B.sphere(g, 0.13, Vector3(0.4, 0.78, 0.02), B.mat("8fa7cf", 0.4), Vector3.ONE, 18)     # a little globe
	B.sphere(g, 0.12, Vector3(-0.42, 1.28, 0.02), B.mat("e8a59a", 0.45), Vector3(1, 1.05, 1), 18)
	B.cyl(g, 0.13, 0.09, 0.18, Vector3(0.35, 2.5, 0), B.mat("e8a59a", 0.8), Vector3.ZERO, 18)
	_bush(Vector3(0.35, 2.54, 0), 0.5, "7fb863")

func _bush(pos: Vector3, s: float, leaf: String) -> void:
	var lm := Nature.puff_mat("puffleaf_a", 0.0, 0.7)
	lm.set_shader_parameter("tint", Color(leaf))
	B.mesh_inst(g, Nature.shrub_mesh(), pos, lm).scale = Vector3(0.75, 0.95, 0.75) * s

func _pot(s: float) -> void:
	B.cyl(g, 0.2 * s, 0.14 * s, 0.3 * s, Vector3(0, 0.15 * s, 0), B.mat(a, 0.8), Vector3.ZERO, 22)
	B.cyl(g, 0.22 * s, 0.22 * s, 0.07 * s, Vector3(0, 0.29 * s, 0), B.mat(a, 0.8), Vector3.ZERO, 22)

func _plant() -> void:
	_pot(1.2)
	_bush(Vector3(0, 0.29, 0), 1.2, b)

func _dogbed() -> void:
	_c(Vector3(1.15, 0.2, 0.95), Vector3(0, 0.1, 0), a, 0.095)
	_c(Vector3(0.85, 0.1, 0.66), Vector3(0, 0.19, 0), b, 0.05)

func _hearthrug() -> void:
	pass   # home.gd lays whichever rug you've picked at the Weaving Shed

func _ovalrug() -> void:
	r._rug(Vector3.ZERO, 0.8, 0.62, [a, b, a, "fbf3e2"], g)

func _flower() -> void:
	_picture(0.5, 0.62, 1)

func _hen() -> void:
	_picture(0.75, 0.6, 2)

func _landscape() -> void:
	_picture(1.1, 0.74, 0)

func _picture(w: float, h: float, kind: int) -> void:
	r._picture(Vector3.ZERO, 0.0, w, h, a, kind, g)
	for q in [[Vector3(0, h * 0.5 + 0.035, 0.012), Vector3(w + 0.14, 0.075, 0.06)], [Vector3(0, -h * 0.5 - 0.035, 0.012), Vector3(w + 0.14, 0.075, 0.06)], [Vector3(w * 0.5 + 0.035, 0, 0.012), Vector3(0.075, h + 0.1, 0.06)], [Vector3(-w * 0.5 - 0.035, 0, 0.012), Vector3(0.075, h + 0.1, 0.06)]]:
		_s(q[1], q[0], b, 0.022, Vector3.ZERO, 0.6)

# ---------------------------------------------------------------- from the catalogue
func _sofa() -> void:
	_seat(2.0)
	_c(Vector3(0.44, 0.42, 0.16), Vector3(0.6, 0.84, -0.06), b, 0.078, Vector3(-0.3, 0.1, -0.2))
	# a knitted blanket over one arm
	for k in range(3):
		_c(Vector3(0.36, 0.055, 0.5), Vector3(0.94 + [0.0, 0.17, -0.17][k] * 0.95, [0.82, 0.66, 0.66][k], 0.12), ["fbeed2", "fbeed2", "fbeed2"][k], 0.026, Vector3(0, 0, [0.0, -PI / 2.0, PI / 2.0][k]))

func _rocker() -> void:
	var n := Node3D.new()
	g.add_child(n)
	var was := g
	g = n
	for sx in [-0.31, 0.31]:
		# curved runners made of short rounded lengths
		for k in range(9):
			var t := (k - 4) * 0.155
			_s(Vector3(0.05, 0.05, 0.155), Vector3(sx, 1.0 - cos(t) * 0.96, sin(t) * 0.96), a, 0.022, Vector3(-t, 0, 0))
		for sz in [-0.22, 0.24]:
			_leg(Vector3(sx, 0.06, sz), 0.4, a, 0.028, 0.028)
		_leg(Vector3(sx, 0.48, 0.24), 0.26, a, 0.024, 0.024)
		_s(Vector3(0.08, 0.05, 0.6), Vector3(sx, 0.75, 0.0), a, 0.022)
		B.cyl(n, 0.03, 0.034, 0.86, Vector3(sx, 0.86, -0.32), B.mat(a, 0.7), Vector3(-0.2, 0, 0), 12)
	_s(Vector3(0.66, 0.07, 0.62), Vector3(0, 0.46, 0), a, 0.03)
	_c(Vector3(0.56, 0.11, 0.54), Vector3(0, 0.53, 0.01), "e79a8f", 0.05)
	for k in range(5):
		B.cyl(n, 0.014, 0.014, 0.64, Vector3((k - 2) * 0.115, 0.82, -0.31), B.mat(b, 0.7), Vector3(-0.2, 0, 0), 8)
	_s(Vector3(0.74, 0.16, 0.06), Vector3(0, 1.2, -0.40), a, 0.028, Vector3(-0.2, 0, 0))
	_c(Vector3(0.46, 0.34, 0.10), Vector3(0, 0.80, -0.22), "f7e3b0", 0.05, Vector3(-0.2, 0, 0))
	g = was
	ticking.append([n, "rock"])

func _floorlamp() -> void:
	B.mesh_inst(g, B.round_cyl(0.2, 0.22, 0.05, 26), Vector3(0, 0.025, 0), B.mat("b98955", 0.6))
	B.cyl(g, 0.02, 0.024, 1.5, Vector3(0, 0.78, 0), B.mat("b98955", 0.6), Vector3.ZERO, 12)
	B.sphere(g, 0.045, Vector3(0, 0.82, 0), B.mat("e0b65a", 0.35, 0.6), Vector3.ONE, 14)
	_shade(0.16, 0.27, 0.32, Vector3(0, 1.62, 0))
	for q in [[0.275, 1.465], [0.165, 1.775]]:
		B.cyl(g, q[0], q[0], 0.03, Vector3(0, q[1], 0), B.mat(a, 0.8), Vector3.ZERO, 26)
	for k in range(14):
		var t := k * TAU / 14.0
		B.sphere(g, 0.018, Vector3(cos(t) * 0.265, 1.435, sin(t) * 0.265), B.mat(b, 0.8), Vector3.ONE, 8)
	_glow(Vector3(0, 1.75, 0.1), 5.0, 0.2, 1.7)

func _sidetable() -> void:
	B.mesh_inst(g, B.round_cyl(0.34, 0.34, 0.05, 32), Vector3(0, 0.66, 0), B.mat(a, 0.65))
	_leg(Vector3.ZERO, 0.64, a, 0.04, 0.055)
	for k in range(3):
		var t := k * TAU / 3.0 + 0.5
		_s(Vector3(0.3, 0.05, 0.06), Vector3(cos(t) * 0.16, 0.05, sin(t) * 0.16), a, 0.024, Vector3(0, -t, 0))
	B.cyl(g, 0.29, 0.29, 0.012, Vector3(0, 0.69, 0), r._cloth("fbeed2"), Vector3.ZERO, 30)
	# a round teapot with its cosy band, and two cups
	var china := B.mat("8fb8b4", 0.3)
	B.sphere(g, 0.105, Vector3(-0.04, 0.785, -0.05), china, Vector3(1, 0.86, 1), 22)
	B.sphere(g, 0.022, Vector3(-0.04, 0.885, -0.05), B.mat("f3cf7c", 0.4), Vector3.ONE, 10)
	B.cyl(g, 0.012, 0.022, 0.13, Vector3(0.08, 0.80, -0.05), china, Vector3(0, 0, -0.9), 10)
	var h := B.mesh_inst(g, _ring(0.052, 0.011), Vector3(-0.15, 0.79, -0.05), china, Vector3(PI / 2.0, 0, 0))
	h.scale = Vector3(0.8, 1, 1)
	for q in [Vector3(0.1, 0, 0.13), Vector3(-0.15, 0, 0.14)]:
		B.cyl(g, 0.065, 0.05, 0.012, q + Vector3(0, 0.702, 0), B.mat("fdf8ec", 0.3), Vector3.ZERO, 20)
		B.cyl(g, 0.042, 0.03, 0.06, q + Vector3(0, 0.735, 0), B.mat("fdf8ec", 0.3), Vector3.ZERO, 18)
		B.cyl(g, 0.036, 0.036, 0.005, q + Vector3(0, 0.763, 0), B.mat("b0703f", 0.2), Vector3.ZERO, 18)

func _piano() -> void:
	_s(Vector3(1.55, 1.25, 0.42), Vector3(0, 0.63, -0.15), a, 0.05, Vector3.ZERO, 0.45)
	_s(Vector3(1.62, 0.07, 0.52), Vector3(0, 1.27, -0.14), _dark(a, 0.1), 0.03, Vector3.ZERO, 0.45)
	_s(Vector3(1.55, 0.12, 0.36), Vector3(0, 0.71, 0.18), a, 0.04, Vector3.ZERO, 0.45)
	for sx in [-0.72, 0.72]:
		_s(Vector3(0.1, 0.68, 0.1), Vector3(sx, 0.34, 0.28), a, 0.035)
		_s(Vector3(0.1, 0.14, 0.34), Vector3(sx, 0.82, 0.18), a, 0.035)
	_s(Vector3(1.32, 0.035, 0.20), Vector3(0, 0.785, 0.23), "fdf8ec", 0.012, Vector3.ZERO, 0.3)
	for k in range(23):
		_s(Vector3(0.004, 0.004, 0.19), Vector3(-0.63 + k * 0.0573, 0.803, 0.232), "b9ada0", 0.001)
		if k % 7 not in [2, 6] and k < 22:
			_s(Vector3(0.03, 0.03, 0.11), Vector3(-0.63 + (k + 1) * 0.0573, 0.815, 0.185), "3f3236", 0.008, Vector3.ZERO, 0.3)
	# sheet music, two candles and a jam jar of daisies
	_s(Vector3(0.62, 0.03, 0.05), Vector3(0, 0.95, 0.09), _dark(a, 0.1), 0.012)
	for sx in [-0.115, 0.115]:
		_s(Vector3(0.22, 0.28, 0.01), Vector3(sx, 1.1, 0.075), "fffaf0", 0.004, Vector3(-0.12, 0, 0), 0.9)
		for k in range(4):
			_s(Vector3(0.17, 0.004, 0.004), Vector3(sx, 1.19 - k * 0.055, 0.074 + k * 0.007), "8a7d74", 0.001, Vector3(-0.12, 0, 0))
	for sx in [-0.55, 0.55]:
		B.cyl(g, 0.05, 0.06, 0.03, Vector3(sx, 1.32, -0.12), B.mat("e0b65a", 0.35, 0.6), Vector3.ZERO, 16)
		B.cyl(g, 0.026, 0.026, 0.16, Vector3(sx, 1.41, -0.12), B.mat("fdf3dc", 0.6), Vector3.ZERO, 12)
		B.sphere(g, 0.018, Vector3(sx, 1.515, -0.12), r.shades, Vector3(1, 1.8, 1), 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.cyl(g, 0.055, 0.05, 0.13, Vector3(0.24, 1.37, -0.14), B.mat("cfe6ee", 0.15), Vector3.ZERO, 16)
	_flowers(Vector3(0.24, 1.40, -0.14), 6, 0.2, 0.065, ["fffaf0", "f7cf6a", "ff9fa8"])
	_glow(Vector3(0, 1.6, 0.25), 2.6, 0.05, 0.7)

func _gramophone() -> void:
	_s(Vector3(0.62, 0.6, 0.52), Vector3(0, 0.34, 0), a, 0.05)
	for sx in [-0.145, 0.145]:
		_s(Vector3(0.26, 0.46, 0.03), Vector3(sx, 0.33, 0.265), b, 0.02)
		B.sphere(g, 0.02, Vector3(sx * 0.25, 0.36, 0.29), B.mat("e0b65a", 0.35, 0.6), Vector3.ONE, 10)
	_s(Vector3(0.68, 0.06, 0.58), Vector3(0, 0.66, 0), a, 0.025)
	_s(Vector3(0.46, 0.13, 0.42), Vector3(-0.03, 0.75, 0.02), _dark(a, 0.12), 0.03)
	var plate := Node3D.new()
	plate.position = Vector3(-0.03, 0.83, 0.03)
	g.add_child(plate)
	B.cyl(plate, 0.17, 0.17, 0.012, Vector3.ZERO, B.mat("3a3036", 0.25), Vector3.ZERO, 32)
	B.cyl(plate, 0.055, 0.055, 0.014, Vector3(0, 0.001, 0), B.mat("d9705a", 0.6), Vector3.ZERO, 20)
	B.sphere(plate, 0.012, Vector3(0.1, 0.008, 0), B.mat("5f5258", 0.3), Vector3(1, 0.3, 1), 8)
	ticking.append([plate, "spin"])
	# the horn: a big brass flower
	var brass := B.mat("e8bd55", 0.3, 0.6)
	var last := Vector3(-0.2, 0.84, -0.14)
	for k in range(1, 7):
		var t := k / 6.0
		var p := Vector3(-0.2 + sin(t * 1.4) * 0.12, 0.84 + t * 0.42, -0.14 - sin(t * PI) * 0.09 + t * 0.05)
		var seg := B.cyl(g, 0.018 + t * 0.016, 0.016 + t * 0.014, last.distance_to(p) + 0.02, (last + p) * 0.5, brass, Vector3.ZERO, 14)
		seg.basis = Basis(Quaternion(Vector3.UP, (p - last).normalized()))
		last = p
	var horn := r._group(last, 0.35, g)
	horn.rotation.x = 1.05
	for k in range(5):
		var t := k / 5.0
		B.cyl(horn, 0.05 + 0.26 * pow(t + 0.2, 2.0), 0.05 + 0.26 * t * t, 0.075, Vector3(0, 0.03 + k * 0.07, 0), brass, Vector3.ZERO, 28)
	for k in range(10):
		var t := k * TAU / 10.0
		B.sphere(horn, 0.085, Vector3(cos(t) * 0.27, 0.35, sin(t) * 0.27), B.mat("f0c96a", 0.35, 0.5), Vector3(1, 0.35, 1), 14)
	B.sphere(horn, 0.2, Vector3(0, 0.27, 0), B.mat("a8743a", 0.6), Vector3(1, 0.25, 1), 20)

func _tank() -> void:
	_s(Vector3(1.24, 0.62, 0.5), Vector3(0, 0.33, 0), a, 0.05)
	for sx in [-0.3, 0.3]:
		_s(Vector3(0.54, 0.46, 0.03), Vector3(sx, 0.34, 0.255), b, 0.02)
		B.sphere(g, 0.024, Vector3(sx * 0.25, 0.36, 0.28), B.mat("e0b65a", 0.35, 0.6), Vector3.ONE, 10)
	_s(Vector3(1.3, 0.06, 0.56), Vector3(0, 0.67, 0), a, 0.025)
	# glass, water, sand and weed
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.62, 0.88, 0.92, 0.26)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.roughness = 0.05
	r._soft(g, Vector3(1.16, 0.62, 0.42), Vector3(0, 1.02, 0), water, 0.03).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_s(Vector3(1.14, 0.07, 0.40), Vector3(0, 0.74, 0), "ecd6a4", 0.025, Vector3.ZERO, 0.95)
	for sx in [-0.58, 0.58]:
		for sz in [-0.21, 0.21]:
			_s(Vector3(0.035, 0.68, 0.035), Vector3(sx, 1.03, sz), b, 0.012)
	_s(Vector3(1.22, 0.05, 0.48), Vector3(0, 1.37, 0), a, 0.022)
	B.sphere(g, 0.1, Vector3(0.3, 0.79, -0.06), B.mat("b9ada0", 0.9), Vector3(1.2, 0.8, 1), 16)
	B.sphere(g, 0.07, Vector3(0.42, 0.78, 0.04), B.mat("d8b8a8", 0.9), Vector3(1.1, 0.8, 1), 14)
	for k in range(7):
		var x := -0.44 + k * 0.045 if k < 4 else 0.12 + k * 0.05
		var weed := Node3D.new()
		weed.position = Vector3(x, 0.76, -0.1 + (k % 3) * 0.07)
		g.add_child(weed)
		B.capsule(weed, 0.014, 0.24 + (k % 3) * 0.08, Vector3(0, 0.12, 0), B.mat("7fb863" if k % 2 else "9ccb6e", 0.7))
		ticking.append([weed, "weed"])
	# whoever you've caught lives here, or minnows until you do
	var kinds: Array = G.fish_log.keys().filter(func(k): return G.FISHES.has(k))
	if kinds.is_empty():
		kinds = ["minnow", "stickleback"]
	for k in range(4):
		var f := Fishes.model(kinds[(k * 3 + kinds.size()) % kinds.size()])
		f.scale = Vector3.ONE * (0.24 - k * 0.02)
		g.add_child(f)
		ticking.append([f, "swim"])
	_glow(Vector3(0, 1.25, 0.3), 2.4, 0.15, 0.8, "bfeaf0")

func _clock() -> void:
	_s(Vector3(0.62, 0.34, 0.44), Vector3(0, 0.18, 0), a, 0.05)
	_s(Vector3(0.44, 1.3, 0.34), Vector3(0, 0.95, 0), a, 0.05)
	_s(Vector3(0.62, 0.56, 0.42), Vector3(0, 1.82, 0), a, 0.07)
	B.cyl(g, 0.3, 0.3, 0.38, Vector3(0, 2.06, 0), B.mat(a, 0.7), Vector3(PI / 2.0, 0, 0), 30).scale = Vector3(1, 1, 0.75)
	B.sphere(g, 0.05, Vector3(0, 2.32, 0), B.mat("e0b65a", 0.35, 0.6), Vector3.ONE, 14)
	_s(Vector3(0.28, 0.98, 0.03), Vector3(0, 0.95, 0.165), "5a4038", 0.06)
	B.cyl(g, 0.22, 0.22, 0.02, Vector3(0, 1.84, 0.215), B.mat("fdf8ec", 0.5), Vector3(PI / 2.0, 0, 0), 32)
	for k in range(12):
		var t := k * TAU / 12.0
		B.sphere(g, 0.013 if k % 3 else 0.02, Vector3(sin(t) * 0.18, 1.84 + cos(t) * 0.18, 0.228), B.mat("5a4030", 0.6), Vector3(1, 1, 0.4), 8)
	_hands(Vector3(0, 1.84, 0.232), 0.10, 0.15)
	var pend := Node3D.new()
	pend.position = Vector3(0, 1.36, 0.19)
	g.add_child(pend)
	B.cyl(pend, 0.008, 0.008, 0.62, Vector3(0, -0.31, 0), B.mat("e0b65a", 0.35, 0.6), Vector3.ZERO, 8)
	B.cyl(pend, 0.085, 0.085, 0.02, Vector3(0, -0.64, 0), B.mat("e8bd55", 0.25, 0.7), Vector3(PI / 2.0, 0, 0), 26)
	ticking.append([pend, "pendulum"])

func _hands(at: Vector3, short: float, long: float) -> void:
	for q in [[short, 0.02, "hour"], [long, 0.013, "minute"]]:
		var n := Node3D.new()
		n.position = at
		g.add_child(n)
		r._soft(n, Vector3(q[1], q[0], 0.008), Vector3(0, float(q[0]) * 0.42, 0), B.mat("5a4030", 0.5), 0.003)
		ticking.append([n, q[2]])

func _tree() -> void:
	_pot(1.55)
	B.cyl(g, 0.03, 0.042, 0.8, Vector3(0, 0.82, 0), B.mat("a07a56", 0.9), Vector3(0.03, 0, 0.04), 12)
	_bush(Vector3(-0.02, 1.04, 0), 1.25, "7fb35c")
	for k in range(9):
		var t := k * 2.4
		var y := 1.18 + 0.5 * k / 9.0
		var rr := 0.45 - absf(y - 1.40) * 0.4
		B.sphere(g, 0.05, Vector3(cos(t) * rr, y, sin(t) * rr), B.mat("f7d44e", 0.5), Vector3(0.9, 1.15, 0.9), 14)

func _chest() -> void:
	_s(Vector3(1.16, 0.46, 0.58), Vector3(0, 0.27, 0), a, 0.05)
	_s(Vector3(1.2, 0.12, 0.62), Vector3(0, 0.55, 0), a, 0.055)
	for sx in [-0.36, 0.36]:
		_s(Vector3(0.09, 0.64, 0.64), Vector3(sx, 0.32, 0), _dark(a, 0.14), 0.03)
	_s(Vector3(0.12, 0.12, 0.03), Vector3(0, 0.46, 0.31), "e0b65a", 0.02, Vector3.ZERO, 0.4)
	for k in range(5):
		var t := k * TAU / 5.0
		B.sphere(g, 0.035, Vector3(cos(t) * 0.055, 0.26 + sin(t) * 0.055, 0.293), B.mat(b, 0.8), Vector3(1, 1, 0.25), 12)
	B.sphere(g, 0.028, Vector3(0, 0.26, 0.296), B.mat("f3cf7c", 0.8), Vector3(1, 1, 0.3), 12)
	# folded blankets on top
	for k in range(3):
		_c(Vector3(0.72 - k * 0.05, 0.11, 0.44), Vector3(0.02 * k, 0.665 + k * 0.105, 0), ["e79a8f", "fbeed2", "8fb8b4"][k], 0.05, Vector3(0, 0.06 * (k - 1), 0))

func _screen() -> void:
	for k in range(3):
		var n := r._group(Vector3((k - 1) * 0.55, 0, 0.0), [0.42, -0.42, 0.42][k], g)
		r._soft(n, Vector3(0.58, 1.72, 0.05), Vector3(0, 0.92, 0), B.mat("d9a875", 0.7), 0.024)
		r._soft(n, Vector3(0.46, 1.56, 0.06), Vector3(0, 0.93, 0), B.mat(a, 0.95), 0.02)
		for sz in [-1.0, 1.0]:
			# a blossoming branch climbs across the panels
			for q in range(4):
				var t := (q + k * 1.3) * 1.9
				var c := Vector3(sin(t) * 0.13, 0.45 + q * 0.31 + k * 0.06, sz * 0.034)
				for w in range(5):
					var e := w * TAU / 5.0
					B.sphere(n, 0.04, c + Vector3(cos(e) * 0.05, sin(e) * 0.05, 0), B.mat(b, 0.9), Vector3(1, 1, 0.12), 10)
				B.sphere(n, 0.027, c, B.mat("fff2c4", 0.9), Vector3(1, 1, 0.25), 10)
				B.sphere(n, 0.05, c + Vector3(0.09, -0.11, 0), B.mat("8fae7a", 0.9), Vector3(1.0, 0.5, 0.1), 10)

func _rockinghorse() -> void:
	var n := Node3D.new()
	g.add_child(n)
	var was := g
	g = n
	for sx in [-0.17, 0.17]:
		for k in range(9):
			var t := (k - 4) * 0.135
			_s(Vector3(0.05, 0.05, 0.155), Vector3(sx, 1.04 - cos(t) * 1.0, sin(t) * 1.0), "d9705a", 0.022, Vector3(-t, 0, 0))
	for sz in [-0.3, 0.3]:
		_s(Vector3(0.4, 0.05, 0.06), Vector3(0, 0.12, sz), "d9705a", 0.02)
	var m := B.mat(a, 0.7)
	B.sphere(n, 0.17, Vector3(0, 0.56, 0), m, Vector3(0.95, 0.95, 1.75), 24)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			B.capsule(n, 0.05, 0.42, Vector3(sx * 0.13, 0.32, sz * 0.24), m, Vector3(sz * -0.28, 0, sx * 0.1))
		B.sphere(n, 0.034, Vector3(sx * 0.07, 0.99, 0.30), m, Vector3(0.7, 1.5, 0.6), 10)
		B.sphere(n, 0.022, Vector3(sx * 0.092, 0.90, 0.39), B.mat("2b1a16", 0.2), Vector3(0.6, 1, 1), 12)
		B.sphere(n, 0.028, Vector3(sx * 0.085, 0.83, 0.43), B.mat("f58f8a", 0.9), Vector3(0.4, 0.8, 0.8), 10)
	B.capsule(n, 0.095, 0.42, Vector3(0, 0.75, 0.28), m, Vector3(0.45, 0, 0))
	B.sphere(n, 0.115, Vector3(0, 0.88, 0.37), m, Vector3(0.9, 0.95, 1.1), 20)
	B.sphere(n, 0.08, Vector3(0, 0.82, 0.48), m, Vector3(1, 0.85, 1.0), 18)
	for k in range(6):
		B.sphere(n, 0.055, Vector3(0, 1.01 - k * 0.07, 0.27 - k * 0.045), B.mat(b, 0.9), Vector3(0.7, 1, 1), 12)
	for k in range(4):
		B.sphere(n, 0.06 - k * 0.008, Vector3(0, 0.62 - k * 0.075, -0.32 - k * 0.02), B.mat(b, 0.9), Vector3(0.8, 1.1, 0.8), 12)
	_s(Vector3(0.36, 0.05, 0.26), Vector3(0, 0.72, -0.03), "8fb8b4", 0.024)
	_s(Vector3(0.22, 0.09, 0.22), Vector3(0, 0.76, -0.04), "d9705a", 0.04)
	B.cyl(n, 0.018, 0.018, 0.36, Vector3(0, 0.80, 0.27), B.mat("e0b65a", 0.5), Vector3(0, 0, PI / 2.0), 10)
	g = was
	ticking.append([n, "toy"])

func _roundrug() -> void:
	for k in range(12):
		var t := k * TAU / 12.0
		var p := B.cyl(g, 0.3, 0.31, 0.03, Vector3(cos(t) * 0.75, 0.012 + (k % 2) * 0.004, sin(t) * 0.75), r._cloth(a, 3.0), Vector3(0, -t, 0), 28)
		p.scale = Vector3(1.15, 1, 0.72)
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r._rug(Vector3(0, 0.008, 0), 0.52, 1.0, [b, _dark(b, 0.1), b], g)

func _runner() -> void:
	_c(Vector3(2.7, 0.026, 0.86), Vector3(0, 0.014, 0), b, 0.012)
	for k in range(9):
		_c(Vector3(0.14, 0.028, 0.862), Vector3(-1.2 + k * 0.3, 0.0155, 0), a, 0.012)
	for sx in [-1.0, 1.0]:
		for k in range(12):
			B.capsule(g, 0.009, 0.09, Vector3(sx * 1.385, 0.012, -0.38 + k * 0.069), B.mat(b, 0.95), Vector3(0, 0, PI / 2.0))

func _cuckoo() -> void:
	_s(Vector3(0.34, 0.34, 0.2), Vector3(0, -0.02, 0.11), a, 0.03)
	for sx in [-1.0, 1.0]:
		_s(Vector3(0.34, 0.06, 0.28), Vector3(sx * 0.125, 0.225, 0.12), "d9705a", 0.025, Vector3(0, 0, sx * -0.72))
		B.capsule(g, 0.03, 0.12, Vector3(sx * 0.07, -0.36 - sx * 0.03, 0.12), B.mat("a07a56", 0.8))
		B.cyl(g, 0.004, 0.004, 0.16, Vector3(sx * 0.07, -0.24, 0.12), B.mat("e0b65a", 0.4, 0.5), Vector3.ZERO, 6)
		B.sphere(g, 0.05, Vector3(sx * 0.17, -0.17, 0.2), B.mat("8fae7a", 0.9), Vector3(1.2, 0.7, 0.4), 12)
	B.cyl(g, 0.105, 0.105, 0.02, Vector3(0, -0.05, 0.215), B.mat("fdf8ec", 0.5), Vector3(PI / 2.0, 0, 0), 28)
	for k in range(12):
		var t := k * TAU / 12.0
		B.sphere(g, 0.007, Vector3(sin(t) * 0.085, -0.05 + cos(t) * 0.085, 0.227), B.mat("5a4030", 0.6), Vector3(1, 1, 0.5), 6)
	_hands(Vector3(0, -0.05, 0.23), 0.052, 0.078)
	B.cyl(g, 0.05, 0.05, 0.02, Vector3(0, 0.12, 0.212), B.mat("5a4038", 0.8), Vector3(PI / 2.0, 0, 0), 20)
	var bird := r._group(Vector3(0, 0.12, 0.12), 0.0, g)
	B.sphere(bird, 0.036, Vector3.ZERO, B.mat("8fc4e0", 0.7), Vector3(1, 1, 1.2), 14)
	B.cyl(bird, 0.0, 0.012, 0.035, Vector3(0, 0, 0.052), B.mat("f2a83c", 0.6), Vector3(PI / 2.0, 0, 0), 10)
	for sx in [-1.0, 1.0]:
		B.sphere(bird, 0.007, Vector3(sx * 0.02, 0.014, 0.034), B.mat("2b1a16", 0.2), Vector3.ONE, 8)
	ticking.append([bird, "cuckoo"])

func _sconce() -> void:
	var iron := B.mat(a, 0.5, 0.3)
	r._soft(g, Vector3(0.16, 0.34, 0.03), Vector3(0, 0.02, 0.015), iron, 0.014)
	B.cyl(g, 0.014, 0.014, 0.2, Vector3(0, 0.2, 0.1), iron, Vector3(PI / 2.0, 0, 0), 10)
	B.cyl(g, 0.03, 0.12, 0.09, Vector3(0, 0.12, 0.2), iron, Vector3.ZERO, 20)
	_shade(0.085, 0.085, 0.2, Vector3(0, -0.02, 0.2))
	B.cyl(g, 0.1, 0.07, 0.05, Vector3(0, -0.14, 0.2), iron, Vector3.ZERO, 20)
	_glow(Vector3(0, -0.05, 0.42), 4.2, 0.15, 1.35, b)

func _shelf() -> void:
	_s(Vector3(0.98, 0.05, 0.24), Vector3(0, -0.12, 0.13), a, 0.02)
	for sx in [-0.34, 0.34]:
		_s(Vector3(0.05, 0.2, 0.05), Vector3(sx, -0.22, 0.035), a, 0.02)
		_s(Vector3(0.05, 0.05, 0.2), Vector3(sx, -0.19, 0.11), a, 0.02, Vector3(-0.75, 0, 0))
	B.cyl(g, 0.085, 0.06, 0.13, Vector3(-0.32, -0.03, 0.13), B.mat("e8a59a", 0.7), Vector3.ZERO, 20)
	_bush(Vector3(-0.32, 0.0, 0.13), 0.36, "7fb863")
	for k in range(7):
		B.sphere(g, 0.032, Vector3(-0.42 + sin(k * 1.3) * 0.025, -0.02 - k * 0.055, 0.24), B.mat("8dbb62" if k % 2 else "7fae5a", 0.9), Vector3(1.2, 0.8, 0.6), 10)
	B.cyl(g, 0.05, 0.075, 0.17, Vector3(0.02, -0.01, 0.12), B.mat("8fb8b4", 0.35), Vector3.ZERO, 20)
	B.cyl(g, 0.055, 0.055, 0.13, Vector3(0.24, -0.03, 0.13), B.mat("c8464a", 0.2), Vector3.ZERO, 16)
	B.cyl(g, 0.06, 0.06, 0.03, Vector3(0.24, 0.045, 0.13), B.mat("fdf8ec", 0.9), Vector3.ZERO, 16)
	r._books(g, Vector3(0.32, -0.095, 0.11), 0.16, 7, 0.24)

func _bunting() -> void:
	var last := Vector3(-1.08, 0.18, 0.03)
	var cols := [a, "fdf6e6", b, "f3cf7c"]
	for k in range(1, 13):
		var t := k / 12.0
		var p := Vector3(-1.08 + t * 2.16, 0.18 - sin(t * PI) * 0.2, 0.03)
		var seg := B.cyl(g, 0.007, 0.007, last.distance_to(p) + 0.005, (last + p) * 0.5, B.mat("b98955", 0.9), Vector3.ZERO, 6)
		seg.basis = Basis(Quaternion(Vector3.UP, (p - last).normalized()))
		if k <= 12:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.15, 0.19, 0.012)
			B.mesh_inst(g, pm, (last + p) * 0.5 - Vector3(0, 0.10, -0.004), r._cloth(cols[k % 4], 3.0), Vector3(0, 0, PI + atan2(p.y - last.y, p.x - last.x)))
		last = p
	for sx in [-1.08, 1.08]:
		B.sphere(g, 0.028, Vector3(sx, 0.18, 0.03), B.mat("e0b65a", 0.4, 0.5), Vector3.ONE, 12)

static func _ring(rad: float, thick: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = rad - thick
	t.outer_radius = rad + thick
	t.rings = 20
	t.ring_segments = 8
	return t

# ---------------------------------------------------------------- won at the village festival
func _ducklamp() -> void:
	B.mesh_inst(g, B.round_cyl(0.24, 0.27, 0.12, 30), Vector3(0, 0.06, 0), B.mat("b98458", 0.7))
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(a)
	body.roughness = 0.35
	body.emission_enabled = true
	body.emission = Color(a).lerp(Color("ffb050"), 0.35)
	body.emission_energy_multiplier = 0.32
	B.sphere(g, 0.25, Vector3(0, 0.36, 0), body, Vector3(0.95, 0.85, 1.12), 32)
	B.sphere(g, 0.17, Vector3(0, 0.66, 0.1), body, Vector3.ONE, 28)
	B.sphere(g, 0.1, Vector3(0, 0.44, -0.27), body, Vector3(0.8, 0.9, 1.0), 20).rotation.x = 0.6
	for s in [-1.0, 1.0]:
		B.sphere(g, 0.14, Vector3(s * 0.21, 0.38, -0.02), body, Vector3(0.4, 0.75, 1.15), 20)
		B.sphere(g, 0.022, Vector3(s * 0.075, 0.70, 0.245), B.mat("2f2224", 0.15), Vector3.ONE, 14)
		B.sphere(g, 0.008, Vector3(s * 0.068, 0.708, 0.265), B.mat("ffffff", 0.3), Vector3.ONE, 8)
	B.sphere(g, 0.075, Vector3(0, 0.635, 0.27), B.mat(b, 0.4), Vector3(1.0, 0.42, 1.1), 20)
	for k in range(3):
		B.sphere(g, 0.04, Vector3((k - 1) * 0.03, 0.835 - absf(k - 1.0) * 0.01, 0.06), body, Vector3(0.5, 1.2, 0.6), 12)
	_glow(Vector3(0, 0.9, 0.35), 4.0, 0.25, 1.5, "ffd48a")

func _bigbear() -> void:
	var fur := r._cloth(a, 2.4)
	var pale := r._cloth(b, 2.4)
	B.sphere(g, 0.42, Vector3(0, 0.44, 0), fur, Vector3(1.0, 1.02, 0.9), 34)
	B.sphere(g, 0.31, Vector3(0, 0.42, 0.14), pale, Vector3(0.95, 1.05, 0.85), 30)
	B.sphere(g, 0.34, Vector3(0, 1.06, 0.02), fur, Vector3(1.08, 0.98, 0.95), 34)
	B.sphere(g, 0.155, Vector3(0, 0.99, 0.27), pale, Vector3(1.1, 0.85, 0.85), 26)
	B.sphere(g, 0.05, Vector3(0, 1.05, 0.395), B.mat("4a322c", 0.35), Vector3(1.25, 0.85, 0.7), 18)
	B.mesh_inst(g, B.round_box(Vector3(0.012, 0.06, 0.012), 0.005), Vector3(0, 0.99, 0.402), B.mat("4a322c", 0.7))
	for s in [-1.0, 1.0]:
		B.sphere(g, 0.13, Vector3(s * 0.27, 1.34, 0.0), fur, Vector3(1, 1, 0.6), 24)
		B.sphere(g, 0.08, Vector3(s * 0.27, 1.34, 0.055), pale, Vector3(1, 1, 0.45), 20)
		B.sphere(g, 0.036, Vector3(s * 0.135, 1.13, 0.30), B.mat("2f2224", 0.12), Vector3(1, 1.1, 0.7), 18)
		B.sphere(g, 0.012, Vector3(s * 0.125, 1.145, 0.326), B.mat("ffffff", 0.3), Vector3.ONE, 10)
		B.sphere(g, 0.05, Vector3(s * 0.22, 1.02, 0.275), B.mat("f2a79e", 0.9), Vector3(1, 0.7, 0.3), 14)
		B.sphere(g, 0.155, Vector3(s * 0.41, 0.58, 0.14), fur, Vector3(0.85, 1.55, 0.9), 24).rotation = Vector3(-0.5, 0, s * 0.45)
		B.sphere(g, 0.2, Vector3(s * 0.27, 0.19, 0.33), fur, Vector3(0.92, 0.92, 1.35), 26).rotation.y = s * 0.28
		B.sphere(g, 0.12, Vector3(s * 0.335, 0.20, 0.575), pale, Vector3(1, 1.1, 0.35), 20).rotation.y = s * 0.28
	# a big soft bow
	for s in [-1.0, 1.0]:
		B.sphere(g, 0.11, Vector3(s * 0.12, 0.775, 0.335), B.mat("e0605a", 0.85), Vector3(1.15, 0.75, 0.4), 20).rotation.z = s * 0.3
	B.sphere(g, 0.05, Vector3(0, 0.775, 0.37), B.mat("c94a48", 0.8), Vector3.ONE, 16)

# ---------------- for the room upstairs ----------------
func _canopybed() -> void:
	# the head is at -x, as on the other bed
	var drape := r._cloth(b, 2.2)
	for sx in [-1.17, 1.17]:
		for sz in [-0.87, 0.87]:
			_s(Vector3(0.1, 1.86, 0.1), Vector3(sx, 0.93, sz), a, 0.035)
			B.sphere(g, 0.075, Vector3(sx, 1.9, sz), B.mat(a, 0.7), Vector3.ONE, 16)
	_s(Vector3(0.12, 1.15, 1.74), Vector3(-1.17, 0.6, 0), a, 0.05)
	_s(Vector3(0.1, 0.62, 1.74), Vector3(1.17, 0.34, 0), a, 0.05)
	for sz in [-0.87, 0.87]:
		_s(Vector3(2.3, 0.2, 0.09), Vector3(0, 0.36, sz), a)
		_s(Vector3(2.34, 0.07, 0.07), Vector3(0, 1.82, sz), a, 0.025)
	for sx in [-1.17, 1.17]:
		_s(Vector3(0.07, 0.07, 1.74), Vector3(sx, 1.82, 0), a, 0.025)
	# a canopy that dips between the rails, and curtains gathered at the posts
	for k in range(7):
		var x := -1.02 + k * 0.34
		r._soft(g, Vector3(0.37, 0.05, 1.72), Vector3(x, 1.83 - sin((k + 0.5) / 7.0 * PI) * 0.1, 0), drape, 0.022)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			for k in range(3):
				B.capsule(g, 0.06, 1.35, Vector3(sx * (1.07 - k * 0.09), 1.12, sz * (0.89 + (k % 2) * 0.025)), drape)
			_s(Vector3(0.32, 0.06, 0.15), Vector3(sx * 0.98, 0.95, sz * 0.9), "f3cf7c", 0.025)
	for k in range(9):
		for sz in [-0.9, 0.9]:
			B.sphere(g, 0.028, Vector3(-1.05 + k * 0.262, 1.75 - sin(fmod(k / 4.0, 1.0) * PI) * 0.07, sz), r.shades, Vector3(1, 1.25, 1), 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_s(Vector3(2.22, 0.32, 1.64), Vector3(0, 0.48, 0), "fdf8ec", 0.12, Vector3.ZERO, 0.95)
	_c(Vector3(1.55, 0.28, 1.78), Vector3(0.33, 0.6, 0), b, 0.13)
	_c(Vector3(0.34, 0.3, 1.77), Vector3(-0.42, 0.62, 0), "fbeed2", 0.13)
	for sz in [-0.4, 0.4]:
		_c(Vector3(0.46, 0.22, 0.68), Vector3(-0.85, 0.76, sz), "fdf8ec", 0.1, Vector3(0, 0, -0.35))
	_c(Vector3(0.3, 0.3, 0.34), Vector3(-0.6, 0.84, 0.05), "f3cf7c", 0.13, Vector3(0, 0, -0.5))
	_glow(Vector3(0, 1.5, 0), 2.6, 0.1, 0.9, "ffd49a")

func _beanbag() -> void:
	var c := r._cloth(a, 2.0)
	B.sphere(g, 0.5, Vector3(0, 0.3, 0.05), c, Vector3(1.0, 0.62, 0.95), 32)
	B.sphere(g, 0.36, Vector3(0, 0.55, -0.2), c, Vector3(1.05, 0.85, 0.7), 28)
	B.sphere(g, 0.05, Vector3(0, 0.84, -0.27), B.mat(b, 0.8), Vector3(1, 0.6, 1), 12)
	_c(Vector3(0.36, 0.34, 0.13), Vector3(0.1, 0.66, 0.05), b, 0.06, Vector3(-0.55, 0.1, 0.2))

func _bathtub() -> void:
	# the head end is at -x
	var tub := B.mat(a, 0.3)
	var inside := B.mat("fdfaf2", 0.25)
	var brass := B.mat(b, 0.3, 0.6)
	B.mesh_inst(g, B.round_cyl(0.5, 0.36, 0.54, 40), Vector3(0, 0.43, 0), tub).scale = Vector3(1.68, 1, 0.84)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.455
	rim.outer_radius = 0.535
	rim.rings = 44
	rim.ring_segments = 12
	B.mesh_inst(g, rim, Vector3(0, 0.69, 0), inside).scale = Vector3(1.68, 1.1, 0.86)
	B.cyl(g, 0.465, 0.465, 0.02, Vector3(0, 0.702, 0), B.mat("bfe3ea", 0.15), Vector3.ZERO, 40).scale = Vector3(1.68, 1, 0.86)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			B.cyl(g, 0.05, 0.03, 0.2, Vector3(sx * 0.48, 0.14, sz * 0.22), brass, Vector3(sz * 0.25, 0, -sx * 0.25), 12)
			B.sphere(g, 0.055, Vector3(sx * 0.505, 0.045, sz * 0.245), brass, Vector3(1.1, 0.8, 1.1), 14)
	var foam := B.mat("ffffff", 0.9)
	for k in range(20):
		var x := -0.5 + fmod(k * 0.377, 0.95)
		var z := -0.24 + fmod(k * 0.231, 0.48)
		B.sphere(g, 0.07 + 0.035 * (k % 3), Vector3(x, 0.74, z), foam, Vector3(1, 0.8, 1), 12)
	# taps, and a duck who never leaves
	for sz in [-0.1, 0.1]:
		B.cyl(g, 0.022, 0.022, 0.2, Vector3(0.84, 0.8, sz), brass, Vector3.ZERO, 10)
		B.sphere(g, 0.035, Vector3(0.84, 0.92, sz), brass, Vector3(1.3, 0.7, 1.3), 10)
	B.cyl(g, 0.026, 0.026, 0.24, Vector3(0.74, 0.88, 0), brass, Vector3(0, 0, PI / 2.0), 10)
	B.sphere(g, 0.08, Vector3(0.3, 0.84, 0.1), B.mat("f7cf5a", 0.4), Vector3(1.1, 0.85, 0.9), 18)
	B.sphere(g, 0.052, Vector3(0.24, 0.94, 0.1), B.mat("f7cf5a", 0.4), Vector3.ONE, 16)
	B.sphere(g, 0.022, Vector3(0.185, 0.935, 0.1), B.mat("ee8a3c", 0.5), Vector3(1.3, 0.5, 1), 10)
	_c(Vector3(0.4, 0.05, 0.3), Vector3(-0.3, 0.73, 0.43), "e79a8f", 0.02)
	_c(Vector3(0.4, 0.36, 0.05), Vector3(-0.3, 0.55, 0.47), "e79a8f", 0.02)

func _vanity() -> void:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("dcebea")
	glass.metallic = 0.55
	glass.roughness = 0.12
	_s(Vector3(1.15, 0.07, 0.48), Vector3(0, 0.74, -0.2), b, 0.03)
	_s(Vector3(1.05, 0.2, 0.42), Vector3(0, 0.62, -0.2), a, 0.03)
	for sx in [-0.46, 0.46]:
		for sz in [-0.37, -0.03]:
			_leg(Vector3(sx, 0, sz), 0.55, a)
	for sx in [-0.26, 0.26]:
		_s(Vector3(0.44, 0.13, 0.03), Vector3(sx, 0.62, 0.02), b, 0.012)
		B.sphere(g, 0.022, Vector3(sx, 0.62, 0.05), B.mat("e0b65a", 0.3, 0.6), Vector3.ONE, 10)
	# a round mirror with bulbs about it
	for sx in [-0.16, 0.16]:
		_s(Vector3(0.05, 0.3, 0.04), Vector3(sx, 0.85, -0.38), a, 0.015)
	B.cyl(g, 0.38, 0.38, 0.05, Vector3(0, 1.22, -0.36), B.mat(a, 0.7), Vector3(PI / 2.0, 0, 0), 36)
	B.cyl(g, 0.31, 0.31, 0.06, Vector3(0, 1.22, -0.352), glass, Vector3(PI / 2.0, 0, 0), 36)
	for k in range(11):
		var t := k * PI / 10.0
		B.sphere(g, 0.028, Vector3(cos(t) * 0.345, 1.22 + sin(t) * 0.345, -0.325), r.shades, Vector3.ONE, 10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.cyl(g, 0.05, 0.06, 0.13, Vector3(-0.4, 0.84, -0.22), B.mat("e8a59a", 0.25), Vector3.ZERO, 16)
	B.sphere(g, 0.035, Vector3(-0.4, 0.93, -0.22), B.mat("f3cf7c", 0.3), Vector3.ONE, 12)
	B.cyl(g, 0.07, 0.07, 0.05, Vector3(0.38, 0.8, -0.2), B.mat("b9a7d9", 0.4), Vector3.ZERO, 18)
	_s(Vector3(0.2, 0.025, 0.06), Vector3(0.1, 0.79, -0.08), "d9a875", 0.01, Vector3(0, 0.4, 0))
	# the stool
	for k in range(3):
		var t := k * TAU / 3.0
		_leg(Vector3(cos(t) * 0.14, 0, 0.27 + sin(t) * 0.14), 0.42, a, 0.03, 0.024)
	B.cyl(g, 0.2, 0.2, 0.06, Vector3(0, 0.44, 0.27), B.mat(a, 0.7), Vector3.ZERO, 24)
	B.sphere(g, 0.19, Vector3(0, 0.48, 0.27), r._cloth("e79a8f", 2.0), Vector3(1, 0.35, 1), 24)

func _trainset() -> void:
	_s(Vector3(1.46, 0.07, 1.46), Vector3(0, 0.04, 0), "9db884", 0.035, Vector3.ZERO, 0.95)
	var sleeper := B.mat("b98955", 0.9)
	for k in range(26):
		var t := k * TAU / 26.0
		B.mesh_inst(g, B.box_mesh(Vector3(0.17, 0.016, 0.045)), Vector3(cos(t) * 0.56, 0.082, sin(t) * 0.56), sleeper, Vector3(0, -t, 0))
	for q in [0.515, 0.605]:
		var rail := TorusMesh.new()
		rail.inner_radius = q - 0.009
		rail.outer_radius = q + 0.009
		rail.rings = 40
		rail.ring_segments = 6
		B.mesh_inst(g, rail, Vector3(0, 0.096, 0), B.mat("aeb6bd", 0.35, 0.5))
	# a hill, a house and three trees in the middle
	B.sphere(g, 0.3, Vector3(-0.08, 0.06, -0.06), B.mat("86ad6e", 0.95), Vector3(1, 0.55, 1), 24)
	_s(Vector3(0.13, 0.1, 0.11), Vector3(-0.1, 0.27, -0.06), "fdf3dc", 0.012)
	B.cyl(g, 0.0, 0.115, 0.09, Vector3(-0.1, 0.365, -0.06), B.mat("d9705a", 0.8), Vector3(0, PI / 4.0, 0), 4)
	for q in [Vector3(0.24, 0.08, 0.2), Vector3(0.3, 0.08, 0.05), Vector3(-0.26, 0.08, 0.24)]:
		B.cyl(g, 0.012, 0.015, 0.08, q + Vector3(0, 0.04, 0), sleeper, Vector3.ZERO, 8)
		B.sphere(g, 0.065, q + Vector3(0, 0.13, 0), B.mat("6f9d55", 0.9), Vector3(1, 1.2, 1), 14)
	# the engine and two trucks, on an arm that goes round
	var arm := Node3D.new()
	g.add_child(arm)
	ticking.append([arm, "train"])
	for k in range(3):
		var t := -k * 0.4
		var car := Node3D.new()
		car.position = Vector3(cos(t) * 0.56, 0.1, -sin(t) * 0.56)
		car.rotation.y = t
		arm.add_child(car)
		r._soft(car, Vector3(0.12, 0.05, 0.19), Vector3(0, 0.05, 0), B.mat("55392a", 0.7), 0.012)
		for sx in [-0.06, 0.06]:
			for sz in [-0.055, 0.055]:
				B.cyl(car, 0.027, 0.027, 0.018, Vector3(sx, 0.027, sz), B.mat("3a3330", 0.6), Vector3(0, 0, PI / 2.0), 12)
		if k == 0:
			B.cyl(car, 0.045, 0.045, 0.13, Vector3(0, 0.115, 0.03), B.mat(a, 0.4), Vector3(PI / 2.0, 0, 0), 18)
			r._soft(car, Vector3(0.11, 0.12, 0.08), Vector3(0, 0.13, -0.06), B.mat(a, 0.4), 0.012)
			r._soft(car, Vector3(0.14, 0.02, 0.11), Vector3(0, 0.2, -0.06), B.mat(b, 0.5), 0.008)
			B.cyl(car, 0.022, 0.014, 0.06, Vector3(0, 0.18, 0.06), B.mat("3a3330", 0.6), Vector3.ZERO, 12)
		else:
			r._soft(car, Vector3(0.11, 0.07, 0.16), Vector3(0, 0.105, 0), B.mat(b if k == 1 else a, 0.5), 0.012)
			for z in range(4):
				B.sphere(car, 0.03, Vector3((z % 2 - 0.5) * 0.045, 0.15, (z / 2 - 0.5) * 0.07), B.mat("f7cf6a" if k == 1 else "fdf3dc", 0.8), Vector3.ONE, 10)

func _starlamp() -> void:
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(a)
	gold.roughness = 0.4
	gold.emission_enabled = true
	gold.emission = Color(a).lerp(Color("ffb850"), 0.3)
	gold.emission_energy_multiplier = 0.55
	B.mesh_inst(g, B.round_cyl(0.2, 0.26, 0.1, 30), Vector3(0, 0.05, 0), B.mat(b, 0.5))
	B.cyl(g, 0.025, 0.03, 0.85, Vector3(0, 0.5, 0), B.mat(b, 0.5), Vector3.ZERO, 12)
	# a fat five-pointed star
	var s := Node3D.new()
	s.position = Vector3(0, 1.02, 0)
	g.add_child(s)
	B.sphere(s, 0.17, Vector3.ZERO, gold, Vector3(1, 1, 0.62), 26)
	for k in range(5):
		var t := PI / 2.0 + k * TAU / 5.0
		var d := Vector3(cos(t), sin(t), 0)
		var p := B.mesh_inst(s, B.round_cyl(0.035, 0.125, 0.25, 22), d * 0.19, gold, Vector3(0, 0, t - PI / 2.0))
		p.scale = Vector3(1, 1, 0.62)
	for k in range(3):
		B.sphere(g, 0.045 - k * 0.008, Vector3([-0.13, 0.14, 0.02][k], [0.135, 0.13, 0.12][k], [0.06, 0.03, 0.15][k]), gold, Vector3.ONE, 12)
	_glow(Vector3(0, 1.1, 0.3), 4.5, 0.25, 1.6, "ffdc96")
