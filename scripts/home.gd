extends Room
## Inside the farmhouse: one cosy room with a bed, a kitchen, a hearth and a reading nook.
## It sits far below the farm, out of sight; main.gd moves the farmer in and out.
## Each spot in the room opens the part of the home menu it belongs to.

const HALF := Vector2(5.6, 4.2)           # half the room's width and depth
const TALL := 3.7

var paper_mat: StandardMaterial3D
var quilt_mat: StandardMaterial3D
var rug_at: Node3D
var shown := ""                           # the paper, rug and quilt that are up now

func _init() -> void:
	name = "Home"

## The wallpaper: a repeat 80 cm across, drawn from its pattern and five colours.
func _wallpaper(kind: String, hex: Array, px: int = 192) -> StandardMaterial3D:
	var cs := hex.map(func(x): return Color(x))
	return _drawn(0.8, px, func(u: float, v: float) -> Color:
		var c: Color = cs[0]
		match kind:
			"stripe":
				var f := fmod(u * 4.0, 1.0)
				c = cs[1] if f < 0.5 else cs[0]
				if absf(f - 0.56) < 0.018 or absf(f - 0.94) < 0.018:
					c = cs[2]
				return c
			"check":
				var k := (0.5 if fmod(u * 5.0, 1.0) < 0.5 else 0.0) + (0.5 if fmod(v * 5.0, 1.0) < 0.5 else 0.0)
				return cs[0].lerp(cs[1], k)
		c = c.lerp(cs[1], smoothstep(-0.15, 0.15, sin(u * TAU * 2.0)))
		for s in [Vector2(0.25, 0.25), Vector2(0.75, 0.75)]:
			var p := Vector2(u, v) - (s as Vector2)
			match kind:
				"daisy":
					for k in range(9):
						var d := p.rotated(-k * TAU / 9.0)
						if ((d - Vector2(0.066, 0)) * Vector2(1.0, 2.6)).length() < 0.046:
							c = cs[3]
					if p.length() < 0.03:
						c = cs[4]
				"star":
					# five points: inside the line from a tip to the next notch
					var a := absf(wrapf(atan2(p.x, -p.y), -PI / 5.0, PI / 5.0))
					var tip := Vector2(0.062, 0)
					var notch := Vector2.from_angle(PI / 5.0) * 0.031
					if (notch - tip).cross(Vector2.from_angle(a) * p.length() - tip) > 0.0:
						c = cs[3]
				_:
					# two leaves on a short stem
					if absf(p.x) < 0.007 and p.y > 0.0 and p.y < 0.1:
						c = cs[2]
					for sd in [-1.0, 1.0]:
						var l := (p - Vector2(sd * 0.035, 0.055)).rotated(sd * 0.7)
						if (l * Vector2(1.0, 2.4)).length() < 0.034:
							c = cs[2]
					# five round petals
					for k in range(5):
						if (p - Vector2.from_angle(k * TAU / 5.0 - PI / 2.0) * 0.028).length() < 0.021:
							c = cs[3]
					if p.length() < 0.014:
						c = cs[4]
		if kind == "star" or kind == "daisy":
			for s in [Vector2(0.75, 0.25), Vector2(0.25, 0.75)]:
				if (Vector2(u, v) - (s as Vector2)).length() < 0.014:
					c = cs[4]
		return c)

func _quilt(cols: Array, px: int = 126) -> StandardMaterial3D:
	return _drawn(1.26, px, func(u: float, v: float) -> Color:
		var i := int(u * 3.0)
		var j := int(v * 3.0)
		var f := Vector2(fmod(u * 3.0, 1.0), fmod(v * 3.0, 1.0)) - Vector2(0.5, 0.5)
		var c := Color(cols[j * 3 + i])
		# a diamond on every other patch, and stitching round each one
		if (i + j) % 2 == 0 and absf(f.x) + absf(f.y) < 0.3:
			c = Color(cols[(j * 3 + i + 4) % 9])
		if maxf(absf(f.x), absf(f.y)) > 0.47:
			c = c.darkened(0.1)
		return c)

func build() -> void:
	half = HALF
	tall = TALL
	begin(m.HOUSE)
	outside = m.HOUSE + Vector3(0, 0, 9.5)
	dog_spot = Vector3(1.75, 0, -2.55)
	dog_lift = 0.08
	_shell()
	_hearth()
	_bedroom()
	_wardrobe()
	_kitchen()
	_table()
	_nook()
	_hall()
	restyle()
	finish()

func _shell() -> void:
	var hx := HALF.x
	var hz := HALF.y
	var white := B.mat("fdf8ec", 0.65)
	B.mesh_inst(self, B.box_mesh(Vector3(hx * 2.0 + 0.6, 0.2, hz * 2.0 + 0.6)), Vector3(0, -0.1, 0), B.tmat("planks", "dcb083", 0.85, 0.95))
	B.mesh_inst(self, B.box_mesh(Vector3(hx * 2.0 + 0.6, 0.2, hz * 2.0 + 0.6)), Vector3(0, TALL + 0.1, 0), B.mat("fbf3e2", 0.95))
	paper_mat = StandardMaterial3D.new()
	quilt_mat = StandardMaterial3D.new()
	walls(paper_mat)
	# painted wainscot boards with a rail, a skirting board and a cornice
	var board := B.mat("a9c4b0", 0.7)
	for sd in [[Vector3(0, 0, -hz), hx * 2.0, 0.0], [Vector3(0, 0, hz), hx * 2.0, PI], [Vector3(-hx, 0, 0), hz * 2.0, PI / 2.0], [Vector3(hx, 0, 0), hz * 2.0, -PI / 2.0]]:
		var g := _group(sd[0], sd[2])
		var ln: float = sd[1]
		var n := int(ln / 0.28)
		for k in range(n):
			_soft(g, Vector3(ln / n - 0.012, 1.0, 0.05), Vector3(-ln * 0.5 + (k + 0.5) * ln / n, 0.55, 0.02), board, 0.02)
		_soft(g, Vector3(ln, 0.09, 0.11), Vector3(0, 1.08, 0.04), white, 0.03)
		_soft(g, Vector3(ln, 0.17, 0.09), Vector3(0, 0.085, 0.035), white, 0.03)
		_soft(g, Vector3(ln, 0.16, 0.16), Vector3(0, TALL - 0.07, 0.04), white, 0.05)
	# honey-coloured beams
	for z in [-2.4, 0.0, 2.4]:
		_soft(self, Vector3(hx * 2.0, 0.24, 0.26), Vector3(0, TALL - 0.12, z), B.mat("b98352", 0.8), 0.06)
	_window(Vector3(-3.95, 2.0, -hz), 0.0, 1.5, 1.35, "f0b9a8")
	_window(Vector3(3.6, 2.12, -hz), 0.0, 1.5, 1.15, "f7e3b0")
	_window(Vector3(-hx, 1.95, 1.3), PI / 2.0, 1.9, 1.5, "f0b9a8")
	# strings of bulbs swagged between the beams
	for z in [-1.2, 1.2]:
		for k in range(17):
			var t := k / 16.0
			var y := TALL - 0.3 - sin(fmod(t * 4.0, 1.0) * PI) * 0.22
			var b := B.sphere(self, 0.035, Vector3(lerpf(-hx + 0.2, hx - 0.2, t), y, z), shades, Vector3(1, 1.25, 1), 8)
			b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _hearth() -> void:
	var g := fireplace()
	# on the mantelpiece: a clock, candles, a vase and a little framed hen
	_soft(g, Vector3(0.34, 0.3, 0.16), Vector3(0, 2.1, 0.62), B.mat("8fb8b4", 0.6), 0.07)
	B.cyl(g, 0.105, 0.105, 0.03, Vector3(0, 2.12, 0.71), B.mat("fdf8ec", 0.6), Vector3(PI / 2.0, 0, 0), 22)
	B.box(g, Vector3(0.012, 0.075, 0.008), Vector3(0, 2.15, 0.73), B.mat("4a2e1c"))
	B.box(g, Vector3(0.055, 0.012, 0.008), Vector3(0.025, 2.12, 0.73), B.mat("4a2e1c"))
	for sx in [-0.95, -0.8, 0.98]:
		var ch := 0.2 if sx != -0.8 else 0.14
		B.cyl(g, 0.045, 0.045, ch, Vector3(sx, 1.95 + ch * 0.5, 0.6), B.mat("fdf3dc", 0.6), Vector3.ZERO, 14)
		B.sphere(g, 0.022, Vector3(sx, 1.99 + ch, 0.6), shades, Vector3(1, 1.8, 1), 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.sphere(g, 0.1, Vector3(0.62, 2.04, 0.6), B.mat("e8a59a", 0.45), Vector3(1, 1.1, 1), 18)
	var fl := []
	for k in range(5):
		var a := k * 2.4
		fl.append([Transform3D(Basis.from_euler(Vector3(sin(a) * 0.3, a, -cos(a) * 0.3)), Vector3(0.62 + cos(a) * 0.03, 2.08, 0.6 + sin(a) * 0.03)), Color(["fff6e0", "f7cf6a", "ff9fa8"][k % 3]).srgb_to_linear()])
	Nature.scatter(g, Nature.flower("daisy", 0.3, 0.07), fl, B.plant_mat(0.0), false)
	_picture(Vector3(0, 2.86, -HALF.y + 0.64), 0.0, 0.95, 0.62, "cfe6ee", 0)
	B.solid(self, Vector3(2.5, 3, 0.95), Vector3(0, 1.5, -HALF.y + 0.45))
	# basket of logs, and the rug and armchairs by the fire
	var bk := _group(Vector3(-1.75, 0, -HALF.y + 0.5))
	B.cyl(bk, 0.32, 0.26, 0.36, Vector3(0, 0.18, 0), B.tmat("planks", "c99c60", 0.3, 0.9), Vector3.ZERO, 18)
	for k in range(4):
		B.cyl(bk, 0.07, 0.07, 0.6, Vector3(-0.12 + (k % 2) * 0.2, 0.42 + (k / 2) * 0.1, -0.05 + (k % 3) * 0.06), B.tmat("bark", "a07a56", 1.0, 0.95), Vector3(0.9, k * 0.5, 0), 12)
	rug_at = _group(Vector3(0, 0, -1.15))
	_armchair(Vector3(-1.75, 0, -1.55), 0.85, "8fb8b4", "f3cf7c")
	_spot(Vector3(-1.75, 0, -1.55), 1.7, "Doze by the fire", G.nap)
	# Biscuit's cushion
	_soft(self, Vector3(1.15, 0.2, 0.95), Vector3(1.75, 0.1, -2.6), _cloth("d9705a", 2.0), 0.095)
	_soft(self, Vector3(0.85, 0.1, 0.66), Vector3(1.75, 0.19, -2.6), _cloth("fbeed2", 2.0), 0.05)

func _bedroom() -> void:
	var g := _group(Vector3(-HALF.x + 1.45, 0, -2.45))     # headboard on the left wall, feet to the room
	var wood := B.mat("d9a875", 0.7)
	_soft(g, Vector3(0.16, 1.45, 1.95), Vector3(-1.35, 0.72, 0), wood, 0.07)
	B.cyl(g, 0.62, 0.62, 0.15, Vector3(-1.35, 1.4, 0), wood, Vector3(0, 0, PI / 2.0), 28)
	_soft(g, Vector3(0.14, 0.75, 1.95), Vector3(1.32, 0.42, 0), wood, 0.06)
	for sz in [-0.93, 0.93]:
		_soft(g, Vector3(2.6, 0.22, 0.1), Vector3(0, 0.38, sz), wood, 0.04)
		B.sphere(g, 0.09, Vector3(1.32, 0.86, sz * 0.97), wood)
		B.sphere(g, 0.1, Vector3(-1.35, 1.52, sz * 0.97), wood)
	_soft(g, Vector3(2.55, 0.34, 1.76), Vector3(0, 0.52, 0), B.mat("fdf8ec", 0.95), 0.12)
	_soft(g, Vector3(1.85, 0.3, 2.0), Vector3(0.33, 0.64, 0), quilt_mat, 0.14)
	_soft(g, Vector3(0.4, 0.32, 1.98), Vector3(-0.52, 0.66, 0), _cloth("fbeed2", 2.0), 0.14)
	for sz in [-0.44, 0.44]:
		_soft(g, Vector3(0.52, 0.24, 0.74), Vector3(-1.0, 0.8, sz), _cloth("fdf8ec", 2.0), 0.115, Vector3(0, 0, -0.35))
	_soft(g, Vector3(0.36, 0.2, 0.42), Vector3(-0.72, 0.86, 0), _cloth("e79a8f", 2.0), 0.095, Vector3(0, 0, -0.5))
	B.solid(self, Vector3(2.85, 1.0, 1.95), g.position + Vector3(0, 0.5, 0))
	_spot(g.position + Vector3(0.6, 0, 0.7), 2.3, "Go to bed", func(): m.hud.open("home", "Rest"))
	# night table with a lamp and a book
	var n := _group(Vector3(-HALF.x + 0.42, 0, -1.05))
	_soft(n, Vector3(0.58, 0.62, 0.55), Vector3(0, 0.36, 0), B.mat("f3cf7c", 0.7), 0.05)
	_soft(n, Vector3(0.66, 0.06, 0.62), Vector3(0, 0.69, 0), wood, 0.025)
	B.sphere(n, 0.03, Vector3(0.31, 0.45, 0), wood)
	B.sphere(n, 0.12, Vector3(-0.05, 0.82, 0), B.mat("8fb8b4", 0.4), Vector3(1, 0.95, 1), 18)
	B.cyl(n, 0.02, 0.02, 0.16, Vector3(-0.05, 0.98, 0), wood, Vector3.ZERO, 8)
	B.cyl(n, 0.12, 0.21, 0.24, Vector3(-0.05, 1.14, 0), shades, Vector3.ZERO, 22).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_soft(n, Vector3(0.18, 0.04, 0.24), Vector3(0.18, 0.74, 0.14), B.mat("d9705a", 0.8), 0.012, Vector3(0, 0.4, 0))
	B.solid(self, Vector3(0.6, 0.8, 0.6), n.position + Vector3(0, 0.4, 0))
	_lamp(n.position + Vector3(0.15, 1.3, 0.05), "ffc98a", 3.6, 0.15, 1.3)
	_rug(Vector3(-2.35, 0, -0.55), 0.8, 0.62, ["8fa7cf", "f6e7c4", "8fa7cf", "fbf3e2"])
	_picture(Vector3(-HALF.x + 0.03, 2.35, -2.45), PI / 2.0, 0.5, 0.62, "fbeed2", 1)

## A tall standing mirror and a rail of clothes: change how you look here.
func _wardrobe() -> void:
	var wood := B.mat("d9a875", 0.7)
	var g := _group(Vector3(-HALF.x + 0.26, 0, -0.32), PI / 2.0)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color("dcebea")
	glass.metallic = 0.55
	glass.roughness = 0.12
	for s in [[Vector3(0.62, 1.62, 0.07), 0.0, wood], [Vector3(0.49, 1.48, 0.075), 0.006, glass]]:
		var w: Vector3 = s[0]
		_soft(g, w, Vector3(0, 0.95, float(s[1])), s[2], 0.03, Vector3(-0.08, 0, 0))
	for sx in [-0.36, 0.36]:
		_soft(g, Vector3(0.06, 1.1, 0.06), Vector3(sx, 0.55, 0), wood, 0.025)
		_soft(g, Vector3(0.07, 0.06, 0.46), Vector3(sx, 0.04, 0.04), wood, 0.025)
		B.sphere(g, 0.045, Vector3(sx, 1.12, 0), B.mat("e0705e", 0.6))
	# a little bow on top
	for s in [-1.0, 1.0]:
		B.sphere(g, 0.075, Vector3(s * 0.075, 1.79, -0.06), B.mat("e0705e", 0.8), Vector3(1.1, 0.7, 0.4), 16)
	B.sphere(g, 0.035, Vector3(0, 1.79, -0.05), B.mat("c85a4a", 0.8))
	B.solid(self, Vector3(0.4, 1.8, 0.8), g.position + Vector3(0, 0.9, 0))
	_spot(g.position + Vector3(0.35, 0, 0), 1.5, "Change your look", func(): m.hud.open("look"))

func _kitchen() -> void:
	var teal := B.mat("7fb0a8", 0.65)
	var teal_lt := B.mat("93c0b6", 0.65)
	var top := B.mat("c98f5c", 0.55)
	var brass := B.mat("e0b65a", 0.35, 0.6)
	# counters along the back wall, turning the corner to the stove
	var c := _group(Vector3(3.55, 0, -HALF.y + 0.36))
	_soft(c, Vector3(4.0, 0.86, 0.66), Vector3(0, 0.45, 0), teal, 0.05)
	_soft(c, Vector3(4.1, 0.09, 0.76), Vector3(0, 0.93, 0.02), top, 0.035)
	for k in range(5):
		var x := -1.65 + k * 0.72
		_soft(c, Vector3(0.62, 0.62, 0.05), Vector3(x, 0.42, 0.33), teal_lt, 0.02)
		B.sphere(c, 0.035, Vector3(x + 0.2, 0.62, 0.38), brass, Vector3.ONE, 10)
	# butler sink with an arched tap
	_soft(c, Vector3(0.8, 0.26, 0.6), Vector3(0.05, 0.88, 0.1), B.mat("fdf8ec", 0.25), 0.05)
	_soft(c, Vector3(0.66, 0.02, 0.42), Vector3(0.05, 1.005, 0.08), B.mat("a9cdd6", 0.15), 0.008)
	B.cyl(c, 0.025, 0.03, 0.3, Vector3(0.05, 1.15, -0.2), brass, Vector3.ZERO, 10)
	B.cyl(c, 0.022, 0.022, 0.22, Vector3(0.05, 1.29, -0.1), brass, Vector3(PI / 2.0, 0, 0), 10)
	B.cyl(c, 0.022, 0.022, 0.08, Vector3(0.05, 1.26, 0.0), brass, Vector3.ZERO, 10)
	# bread on a board, a mixing bowl and jars of preserves
	_soft(c, Vector3(0.52, 0.03, 0.32), Vector3(-0.95, 0.99, 0.08), B.mat("e0b684", 0.7), 0.012)
	_soft(c, Vector3(0.36, 0.17, 0.19), Vector3(-0.97, 1.08, 0.08), B.mat("d79a52", 0.8), 0.08)
	for k in range(3):
		_soft(c, Vector3(0.02, 0.012, 0.13), Vector3(-1.07 + k * 0.1, 1.165, 0.08), B.mat("f3d197", 0.9), 0.005, Vector3(0, 0.5, 0))
	for k in range(4):
		var jx := -1.75 + k * 0.15
		B.cyl(c, 0.06, 0.06, 0.17, Vector3(jx, 1.06, -0.16), B.mat(["e0a23a", "c8464a", "8fa64a", "d9705a"][k], 0.2), Vector3.ZERO, 14)
		B.cyl(c, 0.066, 0.066, 0.035, Vector3(jx, 1.16, -0.16), B.mat("fdf8ec", 0.9), Vector3.ZERO, 14)
	B.cyl(c, 0.2, 0.11, 0.17, Vector3(0.95, 1.06, 0.05), B.mat("f7e3b0", 0.35), Vector3.ZERO, 24)
	B.cyl(c, 0.18, 0.18, 0.01, Vector3(0.95, 1.146, 0.05), B.mat("fbf3e2", 0.9), Vector3.ZERO, 24)
	B.cyl(c, 0.018, 0.012, 0.32, Vector3(1.06, 1.23, 0.02), top, Vector3(0.2, 0, -0.6), 8)
	B.solid(self, Vector3(4.1, 1.2, 0.8), c.position + Vector3(0, 0.6, 0))
	# the cream range on the right wall, with a kettle and a stew pot
	var s := _group(Vector3(HALF.x - 0.42, 0, -2.45), -PI / 2.0)
	var cream := B.mat("fbeed2", 0.35)
	_soft(s, Vector3(1.25, 0.95, 0.8), Vector3(0, 0.5, 0), cream, 0.08)
	_soft(s, Vector3(1.3, 0.07, 0.84), Vector3(0, 0.98, 0), B.mat("4f5459", 0.4, 0.3), 0.03)
	for sx in [-0.3, 0.3]:
		_soft(s, Vector3(0.52, 0.5, 0.05), Vector3(sx, 0.46, 0.4), B.mat("d9705a", 0.45), 0.02)
		_soft(s, Vector3(0.34, 0.035, 0.05), Vector3(sx, 0.77, 0.46), brass, 0.015)
		B.cyl(s, 0.2, 0.2, 0.025, Vector3(sx, 1.025, 0.02), B.mat("33363a", 0.5, 0.3), Vector3.ZERO, 22)
	for k in range(4):
		B.cyl(s, 0.035, 0.035, 0.04, Vector3(-0.42 + k * 0.28, 0.88, 0.42), brass, Vector3(PI / 2.0, 0, 0), 12)
	B.sphere(s, 0.18, Vector3(-0.3, 1.18, 0.02), B.mat("d9705a", 0.25), Vector3(1, 0.85, 1), 22)
	B.cyl(s, 0.018, 0.035, 0.2, Vector3(-0.12, 1.22, 0.02), B.mat("d9705a", 0.25), Vector3(0, 0, -0.9), 10)
	B.sphere(s, 0.03, Vector3(-0.3, 1.35, 0.02), B.mat("4a2e1c", 0.6), Vector3.ONE, 10)
	B.cyl(s, 0.2, 0.18, 0.22, Vector3(0.3, 1.15, 0.02), B.mat("8fa7cf", 0.3), Vector3.ZERO, 24)
	B.cyl(s, 0.21, 0.21, 0.035, Vector3(0.3, 1.27, 0.02), B.mat("a3b8da", 0.3), Vector3.ZERO, 24)
	B.sphere(s, 0.035, Vector3(0.3, 1.32, 0.02), brass, Vector3.ONE, 10)
	# a plaster hood with a wooden lip
	_soft(s, Vector3(1.45, 0.14, 0.85), Vector3(0, 2.3, -0.02), top, 0.05)
	B.cyl(s, 0.32, 0.85, TALL - 2.35, Vector3(0, 2.35 + (TALL - 2.35) * 0.5, -0.05), B.mat("fbf3e2", 0.95), Vector3(0, PI / 4.0, 0), 4).scale = Vector3(1, 1, 0.62)
	B.solid(self, Vector3(0.9, 1.3, 1.35), s.position + Vector3(0, 0.65, 0))
	_spot(s.position, 2.4, "Cook in the kitchen", func(): m.hud.open("home", "Kitchen"))
	# round-shouldered mint fridge
	var f := _group(Vector3(HALF.x - 0.42, 0, -1.2), -PI / 2.0)
	_soft(f, Vector3(0.9, 1.95, 0.78), Vector3(0, 1.02, 0), B.mat("b9ddc8", 0.3), 0.17)
	_soft(f, Vector3(0.88, 0.025, 0.02), Vector3(0, 1.42, 0.385), B.mat("8fb8a2", 0.5), 0.006)
	for y in [1.22, 1.62]:
		_soft(f, Vector3(0.05, 0.26, 0.06), Vector3(-0.32, y, 0.42), B.mat("dfe5e6", 0.2, 0.8), 0.02)
	for k in range(3):
		_soft(f, Vector3(0.13, 0.16, 0.008), Vector3(0.05 + (k % 2) * 0.17, 1.68 - k * 0.12, 0.392), B.mat(["fdf8ec", "f7cf6a", "e8a59a"][k], 0.9), 0.003, Vector3(0, 0, 0.12 - k * 0.1))
	B.solid(self, Vector3(0.85, 2, 0.95), f.position + Vector3(0, 1, 0))
	# open shelves by the window with plates and mugs
	for y in [1.62, 2.12]:
		for x in [2.1, 5.02]:
			_soft(self, Vector3(0.95, 0.05, 0.28), Vector3(x, y, -HALF.y + 0.16), top, 0.02)
			for k in range(4):
				var hx: float = x - 0.33 + k * 0.22
				if y > 2.0:
					B.cyl(self, 0.1, 0.1, 0.025, Vector3(hx, y + 0.13, -HALF.y + 0.1), B.mat(["fdf8ec", "a9cdd6", "f7e3b0", "e8b9ae"][k], 0.35), Vector3(PI / 2.0 - 0.15, 0, 0), 22)
				else:
					B.cyl(self, 0.055, 0.05, 0.11, Vector3(hx, y + 0.08, -HALF.y + 0.17), B.mat(["e79a8f", "f3cf7c", "8fb8b4", "fdf8ec"][k], 0.4), Vector3.ZERO, 16)
	_soft(self, Vector3(2.2, 0.02, 0.8), Vector3(3.6, 0.012, -2.75), _gingham("d9705a", 0.3), 0.008)

func _table() -> void:
	var p := Vector3(3.35, 0, 0.95)
	var g := _group(p)
	var wood := B.mat("c98f5c", 0.65)
	B.cyl(g, 0.95, 0.95, 0.08, Vector3(0, 0.88, 0), wood, Vector3.ZERO, 40)
	B.cyl(g, 0.11, 0.16, 0.8, Vector3(0, 0.44, 0), wood, Vector3.ZERO, 18)
	B.cyl(g, 0.34, 0.44, 0.09, Vector3(0, 0.05, 0), wood, Vector3.ZERO, 24)
	# gingham cloth with a soft hanging edge
	var cl := _gingham("e79a8f")
	B.cyl(g, 1.0, 1.0, 0.025, Vector3(0, 0.935, 0), cl, Vector3.ZERO, 40)
	for k in range(28):
		var a := k * TAU / 28.0
		_soft(g, Vector3(0.235, 0.24 + (k % 2) * 0.03, 0.03), Vector3(cos(a) * 1.0, 0.83, sin(a) * 1.0), cl, 0.012, Vector3(0, PI / 2.0 - a, 0))
	# a berry pie, two places laid and a jug of flowers
	B.cyl(g, 0.21, 0.17, 0.07, Vector3(0.32, 0.985, 0.18), B.mat("8fa7cf", 0.3), Vector3.ZERO, 24)
	B.cyl(g, 0.185, 0.185, 0.03, Vector3(0.32, 1.02, 0.18), B.mat("a3344a", 0.35), Vector3.ZERO, 24)
	for k in range(5):
		for r in [0.0, PI / 2.0]:
			var off := (k - 2) * 0.075
			_soft(g, Vector3(sqrt(maxf(0.004, 0.19 * 0.19 - off * off)) * 2.0, 0.018, 0.034), Vector3(0.32, 1.042, 0.18) + Vector3(0, 0, off).rotated(Vector3.UP, r), B.mat("e6b36a", 0.8), 0.007, Vector3(0, r, 0))
	for sz in [-1.0, 1.0]:
		B.cyl(g, 0.17, 0.13, 0.02, Vector3(-0.3, 0.957, sz * 0.62), B.mat("fdf8ec", 0.3), Vector3.ZERO, 24)
		B.cyl(g, 0.055, 0.048, 0.11, Vector3(0.05, 1.0, sz * 0.7), B.mat("8fb8b4", 0.35), Vector3.ZERO, 16)
	B.cyl(g, 0.07, 0.1, 0.24, Vector3(-0.22, 1.06, 0.0), B.mat("fbeed2", 0.35), Vector3.ZERO, 20)
	var fl := []
	for k in range(9):
		var a := k * 2.4
		var t := 0.16 + 0.05 * k
		fl.append([Transform3D(Basis.from_euler(Vector3(sin(a) * t, a, -cos(a) * t)), Vector3(-0.22 + cos(a) * 0.03, 1.12, sin(a) * 0.03)), Color(["ff8f9a", "ffd36a", "fff6e8", "c7a4ec"][k % 4]).srgb_to_linear()])
	Nature.scatter(g, Nature.flower("round", 0.24, 0.08), fl, B.plant_mat(0.0), true)
	B.solid_cyl(self, 1.0, 1.0, p + Vector3(0, 0.5, 0))
	for ch in [[Vector3(0, 0, -1.25), 0.0], [Vector3(0, 0, 1.25), PI]]:
		_chair(p + ch[0], ch[1])
	# the pendant lamp hanging over it
	B.cyl(self, 0.01, 0.01, 1.0, p + Vector3(0, TALL - 0.5, 0), B.mat("4a2e1c"), Vector3.ZERO, 6)
	B.cyl(self, 0.1, 0.4, 0.28, p + Vector3(0, TALL - 1.0, 0), B.mat("d9705a", 0.5), Vector3.ZERO, 28)
	B.sphere(self, 0.11, p + Vector3(0, TALL - 1.14, 0), shades).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp(p + Vector3(0, TALL - 1.35, 0), "ffd199", 7.5, 0.55, 2.4, true)

func _nook() -> void:
	# a cushioned window seat under the big left window
	var wood := B.mat("d9a875", 0.7)
	var g := _group(Vector3(-HALF.x + 0.42, 0, 1.3), PI / 2.0)
	_soft(g, Vector3(2.3, 0.46, 0.8), Vector3(0, 0.25, 0), B.mat("fdf8ec", 0.7), 0.05)
	for k in range(3):
		_soft(g, Vector3(0.66, 0.3, 0.04), Vector3(-0.73 + k * 0.73, 0.25, 0.4), B.mat("a9c4b0", 0.7), 0.015)
	_soft(g, Vector3(2.26, 0.2, 0.78), Vector3(0, 0.56, 0), _cloth("e79a8f", 1.6), 0.095)
	for k in [[-0.85, "f3cf7c", 0.3], [-0.45, "fbeed2", -0.1], [0.86, "8fb8b4", -0.3]]:
		_soft(g, Vector3(0.46, 0.44, 0.17), Vector3(k[0], 0.86, -0.2), _cloth(k[1], 2.0), 0.08, Vector3(-0.3, k[2], 0))
	# an open book left face down
	for sx in [-1.0, 1.0]:
		_soft(g, Vector3(0.16, 0.02, 0.24), Vector3(0.3 + sx * 0.075, 0.7, 0.12), B.mat("8fa7cf", 0.8), 0.008, Vector3(0, 0, -sx * 0.45))
	B.solid(self, Vector3(0.85, 0.9, 2.3), g.position + Vector3(0, 0.45, 0))
	_spot(g.position, 2.0, "Read by the window", G.read_book)
	# tall bookcase in the corner
	var s := _group(Vector3(-HALF.x + 0.3, 0, 3.45), PI / 2.0)
	_soft(s, Vector3(1.3, 2.3, 0.06), Vector3(0, 1.2, -0.2), B.mat("fbeed2", 0.8), 0.02)
	for sx in [-0.65, 0.65]:
		_soft(s, Vector3(0.07, 2.4, 0.42), Vector3(sx, 1.2, 0), wood, 0.025)
	for y in [0.1, 0.62, 1.14, 1.66, 2.38]:
		_soft(s, Vector3(1.36, 0.06, 0.44), Vector3(0, y, 0), wood, 0.025)
	_books(s, Vector3(-0.6, 0.13, 0.02), 1.18, 1, 0.4)
	_books(s, Vector3(-0.6, 0.65, 0.02), 0.75, 2, 0.4)
	_books(s, Vector3(-0.2, 1.17, 0.02), 0.8, 3, 0.4)
	_books(s, Vector3(-0.6, 1.69, 0.02), 0.7, 4, 0.42)
	B.sphere(s, 0.13, Vector3(0.4, 0.78, 0.02), B.mat("8fa7cf", 0.4), Vector3.ONE, 18)     # a little globe
	B.sphere(s, 0.12, Vector3(-0.42, 1.28, 0.02), B.mat("e8a59a", 0.45), Vector3(1, 1.05, 1), 18)
	B.solid(self, Vector3(0.6, 2.4, 1.4), s.position + Vector3(0, 1.2, 0))
	_pot_plant(Vector3(-HALF.x + 0.35, 2.4, 3.45), 0.9, "e8a59a", "7fb863")

func _hall() -> void:
	var z := HALF.y
	var white := B.mat("fdf8ec", 0.6)
	var wood := B.mat("d9a875", 0.7)
	# the front door: the same pair of red leaves as outside
	var d := _group(Vector3(0, 0, z), PI)
	for lx in [-0.45, 0.45]:
		_soft(d, Vector3(0.88, 2.6, 0.09), Vector3(lx, 1.3, 0.03), B.mat("d9705a", 0.6), 0.03)
		_soft(d, Vector3(0.58, 0.62, 0.04), Vector3(lx, 2.08, 0.075), shades, 0.02)
		_soft(d, Vector3(0.04, 0.62, 0.05), Vector3(lx, 2.08, 0.085), white, 0.012)
		_soft(d, Vector3(0.58, 0.04, 0.05), Vector3(lx, 2.08, 0.085), white, 0.012)
		for y in [0.5, 1.28]:
			_soft(d, Vector3(0.58, 0.6, 0.04), Vector3(lx, y, 0.08), B.mat("e58670", 0.6), 0.018)
		B.sphere(d, 0.05, Vector3(signf(lx) * 0.1, 1.2, 0.14), B.mat("e0b65a", 0.3, 0.7), Vector3.ONE, 14)
	for sx in [-1.0, 1.0]:
		_soft(d, Vector3(0.17, 2.75, 0.13), Vector3(sx * 0.98, 1.37, 0.05), white, 0.035)
	_soft(d, Vector3(2.25, 0.2, 0.15), Vector3(0, 2.78, 0.05), white, 0.05)
	# a wreath over the doors
	for k in range(14):
		var a := k * TAU / 14.0
		B.sphere(d, 0.075, Vector3(cos(a) * 0.2, 3.15 + sin(a) * 0.2, 0.06), B.mat("7fa863" if k % 3 else "e8a59a", 0.85), Vector3(1, 1, 0.7), 10)
	_soft(self, Vector3(1.5, 0.03, 0.8), Vector3(0, 0.015, z - 0.65), _cloth("b98955", 3.0), 0.012)
	_spot(Vector3(0, 0, z - 0.1), 2.1, "Go outside", m.leave_room)
	# pegs with a straw hat, a scarf and a raincoat; boots underneath
	var h := _group(Vector3(1.95, 0, z), PI)
	_soft(h, Vector3(1.4, 0.14, 0.05), Vector3(0, 2.0, 0.03), wood, 0.02)
	for k in range(4):
		B.cyl(h, 0.022, 0.03, 0.12, Vector3(-0.5 + k * 0.34, 2.0, 0.1), wood, Vector3(PI / 2.0 - 0.2, 0, 0), 10)
	B.cyl(h, 0.27, 0.27, 0.03, Vector3(-0.5, 1.92, 0.12), B.tmat("straw", "ecc97e", 1.5, 0.95), Vector3(PI / 2.0 - 0.15, 0, 0), 26)
	B.sphere(h, 0.15, Vector3(-0.5, 1.93, 0.16), B.tmat("straw", "ecc97e", 1.5, 0.95), Vector3(1, 1, 0.75), 18)
	_soft(h, Vector3(0.44, 0.85, 0.16), Vector3(0.2, 1.52, 0.12), B.mat("f3cf5a", 0.45), 0.075)
	for sx in [-1.0, 1.0]:
		B.capsule(h, 0.07, 0.62, Vector3(0.2 + sx * 0.25, 1.58, 0.13), B.mat("f3cf5a", 0.45), Vector3(0, 0, sx * 0.12))
		_soft(h, Vector3(0.09, 0.7, 0.04), Vector3(0.53 + sx * 0.045, 1.62 - sx * 0.05, 0.1 + sx * 0.012), _gingham("d9705a", 0.12), 0.015)
		B.cyl(h, 0.075, 0.075, 0.3, Vector3(0.12 + sx * 0.11, 0.18, 0.18), B.mat("6f9d8a", 0.35), Vector3.ZERO, 14)
		_soft(h, Vector3(0.15, 0.12, 0.27), Vector3(0.12 + sx * 0.11, 0.07, 0.26), B.mat("6f9d8a", 0.35), 0.055)
	# paint pots, swatches and a sketch on an easel: choosing how the place looks
	var e := _group(Vector3(4.6, 0, 3.15), PI + 0.75)
	for sx in [-0.28, 0.28]:
		B.cyl(e, 0.022, 0.026, 1.75, Vector3(sx * 1.1, 0.86, 0), wood, Vector3(-0.12, 0, sx * -0.35), 8)
	B.cyl(e, 0.022, 0.026, 1.6, Vector3(0, 0.78, -0.35), wood, Vector3(0.3, 0, 0), 8)
	_soft(e, Vector3(0.85, 0.05, 0.12), Vector3(0, 0.82, 0.06), wood, 0.02)
	_soft(e, Vector3(0.82, 0.66, 0.04), Vector3(0, 1.18, 0.02), B.mat("fdf8ec", 0.9), 0.015, Vector3(-0.12, 0, 0))
	# the sketch is a little house
	var sk := _group(Vector3(0, 1.17, 0.045), 0.0, e)
	sk.rotation.x = -0.12
	_soft(sk, Vector3(0.34, 0.24, 0.01), Vector3(0, -0.08, 0), B.mat("f3cf7c", 0.9), 0.004)
	B.cyl(sk, 0.0, 0.29, 0.2, Vector3(0, 0.13, 0), B.mat("7fa8b4", 0.9), Vector3.ZERO, 4).scale = Vector3(1, 1, 0.04)
	_soft(sk, Vector3(0.08, 0.14, 0.014), Vector3(0, -0.13, 0.003), B.mat("d9705a", 0.9), 0.004)
	for k in range(3):
		var pc: String = ["8fb8b4", "e79a8f", "f3cf7c"][k]
		var pp := Vector3(-0.62 + k * 0.27, 0, 0.32 + (k % 2) * 0.16)
		B.cyl(e, 0.11, 0.11, 0.2, pp + Vector3(0, 0.1, 0), B.mat("dfe5e6", 0.3, 0.5), Vector3.ZERO, 18)
		B.cyl(e, 0.112, 0.112, 0.09, pp + Vector3(0, 0.11, 0), B.mat(pc, 0.7), Vector3.ZERO, 18)
		B.cyl(e, 0.095, 0.095, 0.01, pp + Vector3(0, 0.198, 0), B.mat(pc, 0.3), Vector3.ZERO, 18)
	B.solid(self, Vector3(1.0, 1.7, 0.7), e.position + Vector3(0, 0.85, 0), e.rotation.y)
	_spot(e.position, 2.6, "Decorate your home", func(): m.hud.open("home", "Decorate"))
	# writing desk with the farm journal
	var w := _group(Vector3(-2.75, 0, z - 0.4), PI)
	_soft(w, Vector3(1.5, 0.08, 0.72), Vector3(0, 0.86, 0), wood, 0.03)
	_soft(w, Vector3(0.44, 0.7, 0.62), Vector3(0.48, 0.47, 0), B.mat("e8b9ae", 0.7), 0.04)
	for y in [0.32, 0.62]:
		_soft(w, Vector3(0.36, 0.24, 0.03), Vector3(0.48, y, 0.31), B.mat("f0c9be", 0.7), 0.012)
		B.sphere(w, 0.028, Vector3(0.48, y, 0.345), B.mat("e0b65a", 0.3, 0.6), Vector3.ONE, 10)
	for sz in [-0.28, 0.28]:
		B.cyl(w, 0.035, 0.028, 0.82, Vector3(-0.65, 0.41, sz), wood, Vector3.ZERO, 10)
	for sx in [-1.0, 1.0]:
		_soft(w, Vector3(0.24, 0.035, 0.32), Vector3(-0.15 + sx * 0.122, 0.92, 0.08), B.mat("fdf8ec", 0.9), 0.014, Vector3(0, 0, sx * 0.07))
		for k in range(4):
			_soft(w, Vector3(0.16, 0.003, 0.01), Vector3(-0.15 + sx * 0.122, 0.942 + 0.0, 0.0 + k * 0.05), B.mat("a89a88", 0.9), 0.001, Vector3(0, 0, sx * 0.07))
	B.cyl(w, 0.05, 0.045, 0.12, Vector3(0.32, 0.96, -0.12), B.mat("8fb8b4", 0.4), Vector3.ZERO, 16)
	for k in range(3):
		B.cyl(w, 0.009, 0.009, 0.2, Vector3(0.31 + k * 0.015, 1.06, -0.12), B.mat(["d9705a", "f3cf7c", "7fa863"][k], 0.7), Vector3((k - 1) * 0.15, 0, (k - 1) * 0.2), 6)
	B.solid(self, Vector3(1.5, 1.0, 0.75), w.position + Vector3(0, 0.5, 0))
	_spot(w.position, 1.9, "Look through the farm journal", func(): m.hud.open("home", "Journal"))
	_picture(Vector3(-2.75, 2.05, z - 0.03), PI, 0.75, 0.6, "f7e3b0", 2)
	_pot_plant(Vector3(-1.45, 0, z - 0.4), 1.15, "8fb8b4", "6fae52")
	_pot_plant(Vector3(HALF.x - 0.4, 0, 2.2), 1.3, "f3cf7c", "7fb863")
	_lamp(Vector3(-2.6, 2.7, 1.6), "ffd9a8", 6.5, 0.35, 1.25)

## Puts up whatever paper, rug and quilt you've picked from the Weaving Shed.
func restyle() -> void:
	var p := G.style_now("paper")
	var r := G.style_now("rug")
	var q := G.style_now("quilt")
	var now := "%s|%s|%s" % [p["id"], r["id"], q["id"]]
	if now == shown:
		return
	var was := shown.split("|")
	shown = now
	for pair in [[paper_mat, 0, p, func(): return _wallpaper(String(p["kind"]), p["cols"])], [quilt_mat, 2, q, func(): return _quilt(q["cols"])]]:
		if was.size() == 3 and was[pair[1]] == pair[2]["id"]:
			continue
		var fresh: StandardMaterial3D = pair[3].call()
		var mt: StandardMaterial3D = pair[0]
		for prop in ["albedo_texture", "uv1_triplanar", "uv1_world_triplanar", "uv1_scale", "roughness"]:
			mt.set(prop, fresh.get(prop))
	if was.size() < 3 or was[1] != r["id"]:
		for c in rug_at.get_children():
			c.queue_free()
		_rug(Vector3.ZERO, 1.75, 0.68, r["cols"], rug_at)

# ------------------------------------------------------------------ living in it
func bed_pos() -> Vector3:
	return position + Vector3(-2.35, 0, -0.55)

