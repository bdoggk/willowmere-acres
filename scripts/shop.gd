extends Room
## Inside the village: Mabel's bakery, the Brambly Inn and Odessa's Weaving Shed.
## Everything that goes on over the counter is in G (shop_want, buy_treat, use_style);
## the evening singing at the inn is acted out here.

const Town := preload("res://scripts/town.gd")

var kind := ""                # bakery, inn or loom
var town: Node3D
var folk: Array = []          # {id, node, parts, ..., room, guest}
var sing_t := 0.0
var line := 0

func build_at(at: Vector3, step: Vector3, yaw: float) -> void:
	name = "Shop_" + kind
	half = {"bakery": Vector2(4.8, 3.9), "inn": Vector2(6.4, 4.9), "loom": Vector2(4.8, 3.9)}[kind]
	tall = 3.6 if kind != "inn" else 3.9
	begin(at)
	outside = step
	out_yaw = yaw
	match kind:
		"bakery":
			_bakery()
		"inn":
			_inn()
		"loom":
			_loom()
	finish()

# ------------------------------------------------------------------ the shell
func _shell(floor_m: Material, wall: Material, board: String, beam: String) -> void:
	var hx := half.x
	var hz := half.y
	var white := B.mat("fdf8ec", 0.65)
	B.mesh_inst(self, B.box_mesh(Vector3(hx * 2.0 + 0.6, 0.2, hz * 2.0 + 0.6)), Vector3(0, -0.1, 0), floor_m)
	B.mesh_inst(self, B.box_mesh(Vector3(hx * 2.0 + 0.6, 0.2, hz * 2.0 + 0.6)), Vector3(0, tall + 0.1, 0), B.mat("fbf3e2", 0.95))
	walls(wall)
	for sd in [[Vector3(0, 0, -hz), hx * 2.0, 0.0], [Vector3(0, 0, hz), hx * 2.0, PI], [Vector3(-hx, 0, 0), hz * 2.0, PI / 2.0], [Vector3(hx, 0, 0), hz * 2.0, -PI / 2.0]]:
		var g := _group(sd[0], sd[2])
		var ln: float = sd[1]
		var cnt := int(ln / 0.3)
		for k in range(cnt):
			_soft(g, Vector3(ln / cnt - 0.012, 0.95, 0.05), Vector3(-ln * 0.5 + (k + 0.5) * ln / cnt, 0.52, 0.02), B.mat(board, 0.7), 0.02)
		_soft(g, Vector3(ln, 0.09, 0.11), Vector3(0, 1.03, 0.04), white, 0.03)
		_soft(g, Vector3(ln, 0.17, 0.09), Vector3(0, 0.085, 0.035), white, 0.03)
		_soft(g, Vector3(ln, 0.16, 0.16), Vector3(0, tall - 0.07, 0.04), white, 0.05)
	for z in [-hz * 0.55, 0.0, hz * 0.55]:
		_soft(self, Vector3(hx * 2.0, 0.24, 0.26), Vector3(0, tall - 0.12, z), B.mat(beam, 0.8), 0.06)
	for z in [-hz * 0.28, hz * 0.28]:
		bulbs(Vector3(-hx + 0.2, tall - 0.28, z), Vector3(hx - 0.2, tall - 0.28, z), 4, 16)

func _pendant(p: Vector3, hex: String, reach: float, day_e: float, night_e: float) -> void:
	B.cyl(self, 0.01, 0.01, 0.8, Vector3(p.x, tall - 0.4, p.z), B.mat("4a2e1c"), Vector3.ZERO, 6)
	B.cyl(self, 0.09, 0.34, 0.25, Vector3(p.x, tall - 0.85, p.z), B.mat(hex, 0.5), Vector3.ZERO, 28)
	B.sphere(self, 0.1, Vector3(p.x, tall - 0.97, p.z), shades).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp(Vector3(p.x, tall - 1.2, p.z), "ffd199", reach, day_e, night_e, true)

## A counter from a to b along x, panelled at the front.
func _counter(at: Vector3, ln: float, hex: String, panel: String, rot_y: float = 0.0) -> Node3D:
	var g := _group(at, rot_y)
	_soft(g, Vector3(ln, 0.92, 0.62), Vector3(0, 0.47, 0), B.mat(hex, 0.65), 0.05)
	_soft(g, Vector3(ln + 0.14, 0.09, 0.8), Vector3(0, 0.97, 0.02), B.mat("c98f5c", 0.5), 0.035)
	var cnt := int(ln / 0.7)
	for k in range(cnt):
		_soft(g, Vector3(ln / cnt - 0.12, 0.62, 0.05), Vector3(-ln * 0.5 + (k + 0.5) * ln / cnt, 0.46, 0.305), B.mat(panel, 0.65), 0.02)
	B.solid(self, Vector3(ln + 0.1, 1.5, 0.75), at + Vector3(0, 0.75, 0), rot_y)
	return g

## A round table with chairs drawn up at the given angles; returns where they'd sit.
func _table(at: Vector3, cloth: String, angles: Array) -> Array:
	var g := _group(at)
	var wood := B.mat("c98f5c", 0.65)
	B.cyl(g, 0.09, 0.13, 0.7, Vector3(0, 0.37, 0), wood, Vector3.ZERO, 18)
	B.cyl(g, 0.28, 0.38, 0.08, Vector3(0, 0.05, 0), wood, Vector3.ZERO, 24)
	var cl := _gingham(cloth)
	B.cyl(g, 0.72, 0.72, 0.05, Vector3(0, 0.74, 0), cl, Vector3.ZERO, 36)
	for k in range(22):
		var a := k * TAU / 22.0
		_soft(g, Vector3(0.215, 0.17 + (k % 2) * 0.03, 0.03), Vector3(cos(a) * 0.715, 0.67, sin(a) * 0.715), cl, 0.012, Vector3(0, PI / 2.0 - a, 0))
	B.cyl(g, 0.05, 0.07, 0.16, Vector3(0, 0.85, 0), B.mat("fbeed2", 0.35), Vector3.ZERO, 18)
	Nature.posy(g, Vector3(0, 0.9, 0), 0.05, 6, 0.2)
	B.solid_cyl(self, 0.72, 1.0, at + Vector3(0, 0.5, 0))
	var out := []
	for a in angles:
		var dir := Vector3(sin(a), 0, cos(a))
		_seat(at + dir * 1.05, float(a) + PI)
		out.append([at + dir * 1.03, float(a) + PI])
	return out

func _seat(at: Vector3, rot_y: float) -> void:
	var g := _group(at, rot_y)
	var wood := B.mat("e0b684", 0.7)
	_soft(g, Vector3(0.48, 0.06, 0.46), Vector3(0, 0.40, 0), wood, 0.028)
	_soft(g, Vector3(0.42, 0.07, 0.40), Vector3(0, 0.45, 0), _cloth("8fb8b4", 2.0), 0.034)
	for sx in [-0.19, 0.19]:
		for sz in [-0.18, 0.18]:
			B.cyl(g, 0.028, 0.022, 0.4, Vector3(sx, 0.2, sz), wood, Vector3.ZERO, 10)
		B.cyl(g, 0.024, 0.028, 0.58, Vector3(sx, 0.68, -0.22), wood, Vector3(-0.1, 0, 0), 10)
	for y in [0.68, 0.88]:
		_soft(g, Vector3(0.46, 0.11, 0.04), Vector3(0, y, -0.225 - (y - 0.68) * 0.1), wood, 0.018, Vector3(-0.1, 0, 0))
	B.solid(self, Vector3(0.46, 1.0, 0.46), at + Vector3(0, 0.5, 0))

func _keeper(id: String, at: Vector3, turn: float) -> void:
	var h: Dictionary = town.person(self, id, at, turn)
	h["room"] = true
	folk.append(h)
	h["entry"] = {}

# ------------------------------------------------------------------ Hollis Bakery
func _bakery() -> void:
	var tiles := _drawn(1.1, 64, func(u: float, v: float) -> Color:
		var f := Vector2(fmod(u * 2.0, 1.0), fmod(v * 2.0, 1.0)) - Vector2(0.5, 0.5)
		var c := Color("f6e6cc") if (int(u * 2.0) + int(v * 2.0)) % 2 == 0 else Color("e2a184")
		return c.darkened(0.12) if maxf(absf(f.x), absf(f.y)) > 0.475 else c)
	_shell(tiles, B.mat("fdebd3", 0.95), "f0b9a4", "c98f5c")
	var hz := half.y
	_window(Vector3(-half.x, 1.95, 1.0), PI / 2.0, 1.7, 1.4, "f0a99a")
	_window(Vector3(half.x, 1.95, 1.4), -PI / 2.0, 1.7, 1.4, "f0a99a")
	# the oven, with the morning's embers still glowing
	var o := _group(Vector3(-3.0, 0, -hz + 0.65))
	var brick := B.wmat("stone", "e6a88c", 0.9, 0.9, 0.6, 0.12)
	_soft(o, Vector3(2.5, 1.9, 1.3), Vector3(0, 0.95, 0), brick, 0.12)
	_soft(o, Vector3(1.5, tall - 1.8, 0.95), Vector3(0, 1.8 + (tall - 1.8) * 0.5, -0.12), brick, 0.1)
	_soft(o, Vector3(2.7, 0.13, 1.45), Vector3(0, 1.9, 0.02), B.mat("c98f5c", 0.7), 0.05)
	var glowing := StandardMaterial3D.new()
	glowing.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glowing.albedo_color = Color("e8743a")
	B.cyl(o, 0.52, 0.52, 0.04, Vector3(0, 1.08, 0.645), B.mat("4a2c22", 1.0), Vector3(PI / 2.0, 0, 0), 32)
	_soft(o, Vector3(1.04, 0.36, 0.04), Vector3(0, 0.92, 0.645), B.mat("4a2c22", 1.0), 0.01)
	B.sphere(o, 0.36, Vector3(0, 0.82, 0.66), glowing, Vector3(1.15, 0.45, 0.12), 22).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in range(9):
		var a := PI * (k + 0.5) / 9.0
		_soft(o, Vector3(0.17, 0.2, 0.12), Vector3(-cos(a) * 0.6, 1.08 + sin(a) * 0.6, 0.67), B.mat("f0dcc0", 0.9), 0.035, Vector3(0, 0, atan2(cos(a), sin(a))))
	for k in range(3):
		Bakes.loaf(o, Vector3(-0.28 + k * 0.28, 0.8, 0.70), 1, k)
	_soft(o, Vector3(1.3, 0.09, 0.4), Vector3(0, 0.72, 0.78), B.mat("f0dcc0", 0.9), 0.03)
	B.cyl(o, 0.02, 0.02, 1.7, Vector3(1.05, 1.1, 0.80), B.mat("e0b684", 0.7), Vector3(-0.12, 0, 0.05), 10)
	_soft(o, Vector3(0.32, 0.4, 0.03), Vector3(1.01, 2.02, 0.90), B.mat("e0b684", 0.7), 0.014, Vector3(-0.12, 0, 0.05))
	B.solid(self, Vector3(2.6, 3.0, 1.5), o.position + Vector3(0, 1.5, 0))
	fire = OmniLight3D.new()
	fire.light_color = Color("ff9c50")
	fire.omni_range = 5.0
	fire.position = Vector3(0, 1.0, 1.3)
	o.add_child(fire)
	hearth = o.position + Vector3(0, 0.9, 0.5)
	# shelves of bread behind the counter
	var top := B.mat("c98f5c", 0.55)
	for y in [1.35, 1.85, 2.35]:
		_soft(self, Vector3(4.6, 0.06, 0.42), Vector3(2.0, y, -hz + 0.24), top, 0.022)
		for k in range(8):
			var x := 0.0 + k * 0.57
			if y > 2.2 and k % 3 == 1:
				B.cyl(self, 0.14, 0.12, 0.26, Vector3(x, y + 0.16, -hz + 0.24), B.mat(["8fb8b4", "f3cf7c", "e79a8f"][k % 3], 0.4), Vector3.ZERO, 20)
			else:
				Bakes.loaf(self, Vector3(x, y + 0.03, -hz + 0.26), (k + int(y * 3.0)) % 3, 0.2 * (k % 3) - 0.2)
	# the counter, its glass case and the till
	var c := _counter(Vector3(1.75, 0, -1.25), 4.3, "8fc4b8", "a9d4ca")
	var pane := StandardMaterial3D.new()
	pane.albedo_color = Color(0.85, 0.95, 0.97, 0.16)
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.roughness = 0.05
	_soft(c, Vector3(2.0, 0.62, 0.62), Vector3(-1.05, 1.34, 0.0), pane, 0.04).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			B.cyl(c, 0.018, 0.018, 0.64, Vector3(-1.05 + sx * 0.99, 1.34, sz * 0.30), B.mat("e0b65a", 0.35, 0.6), Vector3.ZERO, 8)
	_soft(c, Vector3(2.06, 0.035, 0.68), Vector3(-1.05, 1.66, 0), B.mat("e0b65a", 0.35, 0.6), 0.014)
	Bakes.cake(c, Vector3(-1.72, 1.01, 0.02), 2, "f0c79a", "ffd9e0", "dc4b50")
	Bakes.cake(c, Vector3(-1.22, 1.01, 0.02), 1, "8a5a3c", "fff6ee", "5f3f86")
	for k in range(6):
		Bakes.tart(c, Vector3(-0.86 + (k % 3) * 0.24, 1.02, -0.12 + 0.25 * (k / 3)), 0.105, "dc4b50" if k % 2 else "5f3f86")
		Bakes.bun(c, Vector3(-0.14 + (k % 2) * 0.0, 1.02, -0.2 + 0.2 * (k / 2)), ["fff6ee", "ffd9e0", "f7e3a0"][k % 3])
	var tl := _group(Vector3(1.6, 1.02, 0.0), PI, c)
	_soft(tl, Vector3(0.5, 0.2, 0.42), Vector3(0, 0.1, 0), B.mat("e0705e", 0.4), 0.05)
	_soft(tl, Vector3(0.44, 0.24, 0.16), Vector3(0, 0.3, -0.12), B.mat("e88a7a", 0.4), 0.06, Vector3(-0.35, 0, 0))
	B.sphere(tl, 0.045, Vector3(0.29, 0.18, 0), B.mat("e0b65a", 0.3, 0.6), Vector3.ONE, 12)
	_keeper("bakery", Vector3(2.4, 0, -2.2), 0.0)
	_spot(Vector3(1.75, 0, -1.1), 2.6, "Mabel's counter", town.counter)
	spots[-1]["cond"] = func(): return folk[0]["node"].visible
	# sacks of flour, a basket of long loaves, and a table by the window
	for s in [[Vector3(-4.2, 0, -1.35), 0.0], [Vector3(-3.55, 0, -1.6), 0.4], [Vector3(-4.25, 0, -0.65), 0.9]]:
		B.sphere(self, 0.36, s[0] + Vector3(0, 0.3, 0), _cloth("f3e6cc", 2.0), Vector3(0.95, 1.05, 0.85), 22)
		B.sphere(self, 0.14, s[0] + Vector3(0, 0.72, 0), _cloth("f3e6cc", 2.0), Vector3(1.1, 0.7, 1.0), 16)
		B.cyl(self, 0.11, 0.11, 0.05, s[0] + Vector3(0, 0.64, 0), B.mat("d9584a", 0.8), Vector3.ZERO, 16)
	B.solid(self, Vector3(1.2, 1.0, 1.5), Vector3(-4.1, 0.5, -1.0))
	_table(Vector3(3.0, 0, 1.8), "e79a8f", [-1.4, 1.4])
	Bakes.cake(self, Vector3(2.85, 0.77, 2.05), 1, "f0c79a", "fff6ee", "dc4b50")
	var bk := _group(Vector3(-3.9, 0, 2.7))
	B.cyl(bk, 0.4, 0.3, 0.62, Vector3(0, 0.31, 0), B.tmat("planks", "c99c60", 0.3, 0.9), Vector3.ZERO, 22)
	for k in range(9):
		var a := k * 2.4
		B.capsule(bk, 0.065, 0.95, Vector3(cos(a) * 0.17, 0.72, sin(a) * 0.17), B.mat(["d9974c", "e3ad66"][k % 2], 0.8), Vector3(sin(a) * 0.22, 0, -cos(a) * 0.22))
	B.solid_cyl(self, 0.42, 1.0, bk.position + Vector3(0, 0.5, 0))
	_soft(self, Vector3(1.6, 0.03, 0.9), Vector3(0, 0.015, hz - 0.75), _cloth("d9705a", 3.0), 0.012)
	door(1.3, 2.4, "e0705e", "f0957f")
	_picture(Vector3(-2.1, 2.1, hz - 0.03), PI, 0.8, 0.6, "f7e3b0", 2)
	_picture(Vector3(2.4, 2.1, hz - 0.03), PI, 0.55, 0.7, "fbeed2", 1)
	_pot_plant(Vector3(half.x - 0.45, 0, hz - 0.45), 1.3, "f3cf7c", "7fb863")
	_pendant(Vector3(1.7, 0, -0.6), "e0705e", 7.0, 0.8, 2.2)
	_pendant(Vector3(-1.6, 0, 1.3), "8fc4b8", 6.5, 0.6, 1.8)
	dog_spot = Vector3(-1.9, 0, 0.4)

# ------------------------------------------------------------------ the Brambly Inn
func _inn() -> void:
	_shell(B.tmat("planks", "c98f5c", 0.85, 0.95), B.mat("f8e6c8", 0.95), "a98fc4", "8f6440")
	var hx := half.x
	var hz := half.y
	_window(Vector3(-4.3, 2.05, -hz), 0.0, 1.5, 1.35, "a98fc4")
	_window(Vector3(-hx, 2.0, 0.6), PI / 2.0, 1.8, 1.4, "a98fc4")
	var g := fireplace()
	_picture(Vector3(0, 2.95, -hz + 0.64), 0.0, 1.1, 0.7, "cfe6ee", 0)
	for sx in [-0.9, -0.6, 0.7, 0.95]:
		B.cyl(g, 0.045, 0.045, 0.22, Vector3(sx, 2.06, 0.6), B.mat("fdf3dc", 0.6), Vector3.ZERO, 14)
		B.sphere(g, 0.022, Vector3(sx, 2.2, 0.6), shades, Vector3(1, 1.8, 1), 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.sphere(g, 0.12, Vector3(0.05, 2.07, 0.6), B.mat("7fb3a6", 0.4), Vector3(1.3, 1, 1), 18)      # a jug
	B.solid(self, Vector3(2.5, 3, 0.95), Vector3(0, 1.5, -hz + 0.45))
	_rug(Vector3(0, 0, -2.2), 1.9, 0.72, ["7a5a9a", "f6e7c4", "a98fc4", "f6e7c4", "e8b56a", "f6e7c4", "7a5a9a"])
	_armchair(Vector3(-1.75, 0, -2.75), 0.8, "a98fc4", "f3cf7c")
	_armchair(Vector3(1.75, 0, -2.75), -0.8, "8fb8b4", "e79a8f")
	_spot(Vector3(-1.75, 0, -2.75), 1.9, "Warm yourself by the fire", func(): G.warm_up(); blink())
	spots[-1]["cond"] = func(): return not G.town_today()["fire"]
	# the bar down the right side, with Dottie behind it
	var bx := 3.9
	var c := _counter(Vector3(bx, 0, -1.9), 4.4, "8d62a8", "a07abb", -PI / 2.0)
	for k in range(3):
		var tap := _group(Vector3(-0.35 + k * 0.35, 1.0, 0.0), 0.0, c)
		B.cyl(tap, 0.035, 0.05, 0.3, Vector3(0, 0.15, 0), B.mat("e0b65a", 0.3, 0.6), Vector3.ZERO, 14)
		B.cyl(tap, 0.02, 0.03, 0.2, Vector3(0, 0.4, 0), B.mat(["d9584a", "f3cf7c", "7fa86a"][k], 0.5), Vector3.ZERO, 12)
		B.cyl(tap, 0.018, 0.018, 0.12, Vector3(0, 0.24, 0.07), B.mat("e0b65a", 0.3, 0.6), Vector3(PI / 2.0, 0, 0), 10)
	for k in range(4):
		_mug(c, Vector3(0.75 + 0.2 * k, 1.02, 0.05 - 0.13 * (k % 2)), k)
	Bakes.cake(c, Vector3(-1.4, 1.01, 0.0), 1, "f0c79a", "fff6ee", "5f3f86")
	# stools along it
	for k in range(4):
		var p := Vector3(bx - 0.85, 0, -3.4 + k * 1.0)
		B.cyl(self, 0.2, 0.2, 0.08, p + Vector3(0, 0.68, 0), _cloth("f3cf7c", 2.0), Vector3.ZERO, 22)
		B.cyl(self, 0.04, 0.05, 0.62, p + Vector3(0, 0.34, 0), B.mat("c98f5c", 0.6), Vector3.ZERO, 12)
		B.cyl(self, 0.2, 0.22, 0.05, p + Vector3(0, 0.03, 0), B.mat("c98f5c", 0.6), Vector3.ZERO, 20)
		B.solid_cyl(self, 0.2, 1.0, p + Vector3(0, 0.5, 0))
	# barrels and shelves of mugs and bottles on the wall behind
	for y in [1.5, 2.05, 2.6]:
		_soft(self, Vector3(0.34, 0.06, 4.0), Vector3(hx - 0.18, y, -2.0), B.mat("b07d52", 0.6), 0.022)
		for k in range(12):
			var p := Vector3(hx - 0.2, y + 0.03, -3.8 + k * 0.33)
			if y < 1.8:
				_mug(self, p, k)
			elif (k + int(y * 2.0)) % 3 == 0:
				B.sphere(self, 0.1, p + Vector3(0, 0.1, 0), B.mat(["e79a8f", "8fb8b4"][k % 2], 0.3), Vector3(1, 1.1, 1), 16)
			else:
				var bt := B.mat(["6f9a5c", "8d62a8", "e0a24a", "5f8fae"][k % 4], 0.15)
				B.cyl(self, 0.06, 0.06, 0.24, p + Vector3(0, 0.12, 0), bt, Vector3.ZERO, 14)
				B.cyl(self, 0.022, 0.03, 0.13, p + Vector3(0, 0.29, 0), bt, Vector3.ZERO, 10)
	for z in [-3.3, -2.4, -1.5]:
		B.cyl(self, 0.38, 0.38, 0.6, Vector3(hx - 0.42, 0.62, z), B.mat("b98955", 0.8), Vector3(0, 0, PI / 2.0), 24)
		for x in [-0.2, 0.2]:
			B.cyl(self, 0.39, 0.39, 0.05, Vector3(hx - 0.42 + x, 0.62, z), B.mat("7d8f98", 0.4, 0.4), Vector3(0, 0, PI / 2.0), 24)
	_keeper("inn", Vector3(5.0, 0, -1.6), -PI / 2.0)
	_spot(Vector3(bx - 0.2, 0, -1.6), 2.5, "Dottie's bar", town.counter)
	spots[-1]["cond"] = func(): return folk[0]["node"].visible
	# two tables where the village sits of an evening
	var places := _table(Vector3(-4.0, 0, -1.7), "a98fc4", [2.35, -0.9]) + _table(Vector3(-3.7, 0, 2.3), "e79a8f", [0.9, -2.2])
	var who := ["bakery", "weaver", "school", "chef"]
	for k in range(4):
		var at: Vector3 = places[k][0]
		_keeper(who[k], at + Vector3(0, -0.10, 0), places[k][1])
		folk[-1]["seat"] = true
		folk[-1]["guest"] = true
		Folk.lap(folk[-1]["parts"], true)
		var h: Dictionary = folk[-1]
		var id: String = who[k]
		_spot(at, 1.7, "Talk to %s" % G.CUSTOMERS[id]["name"], func(): town.nb._talk(h))
		spots[-1]["cond"] = func(): return h["node"].visible and sing_t <= 0.0
	for p in [Vector3(-3.75, 0.77, -1.45), Vector3(-4.25, 0.77, -1.95), Vector3(-3.45, 0.77, 2.5), Vector3(-3.95, 0.77, 2.05)]:
		_mug(self, p, int(p.x * -10.0))
	_spot(Vector3(0, 0, -0.9), 2.4, "Join in the singing", _sing)
	spots[-1]["cond"] = func(): return G.song_time() and not G.town_today()["song"] and singers().size() > 1
	# stairs up to the bedrooms
	var wood := B.mat("b07d52", 0.65)
	for k in range(9):
		_soft(self, Vector3(1.5, 0.3 + k * 0.3, 0.36), Vector3(hx - 0.8, (0.3 + k * 0.3) * 0.5, 1.45 + k * 0.33), B.mat("c98f5c", 0.7), 0.03)
		_soft(self, Vector3(1.0, 0.03, 0.34), Vector3(hx - 0.8, 0.31 + k * 0.3, 1.45 + k * 0.33), _cloth("a98fc4", 2.0), 0.012)
		B.cyl(self, 0.03, 0.03, 0.85, Vector3(hx - 1.5, 0.72 + k * 0.3, 1.45 + k * 0.33), B.mat("fdf8ec", 0.6), Vector3.ZERO, 10)
	B.cyl(self, 0.045, 0.045, 3.7, Vector3(hx - 1.5, 2.35, 2.77), wood, Vector3(0.738 - PI / 2.0 + PI, 0, 0), 12)
	B.cyl(self, 0.09, 0.1, 1.25, Vector3(hx - 1.5, 0.62, 1.2), wood, Vector3.ZERO, 16)
	B.sphere(self, 0.13, Vector3(hx - 1.5, 1.32, 1.2), wood, Vector3.ONE, 18)
	B.solid(self, Vector3(1.7, 3.0, 3.5), Vector3(hx - 0.8, 1.5, 3.0))
	_soft(self, Vector3(1.7, 0.03, 0.9), Vector3(0, 0.015, hz - 0.75), _cloth("7a5a9a", 3.0), 0.012)
	door(2.0, 2.6, "8d62a8", "a07abb")
	_picture(Vector3(-2.4, 2.15, hz - 0.03), PI, 0.9, 0.7, "f7e3b0", 0)
	_picture(Vector3(-hx + 0.03, 2.2, -2.6), PI / 2.0, 0.6, 0.75, "fbeed2", 1)
	_pot_plant(Vector3(-hx + 0.45, 0, hz - 0.45), 1.5, "e8a59a", "7fb863")
	_pendant(Vector3(-3.8, 0, 0.3), "8d62a8", 8.0, 0.6, 2.0)
	_pendant(Vector3(2.4, 0, -1.4), "f3cf7c", 8.0, 0.6, 2.0)
	_lamp(Vector3(1.0, 2.6, 2.8), "ffd9a8", 6.5, 0.3, 1.0)
	dog_spot = Vector3(0.6, 0, -2.9)

func _mug(p: Node3D, at: Vector3, k: int) -> void:
	var mt := B.mat(["e79a8f", "f3cf7c", "8fb8b4", "fdf8ec", "a98fc4"][absi(k) % 5], 0.35)
	B.cyl(p, 0.055, 0.05, 0.13, at + Vector3(0, 0.065, 0), mt, Vector3.ZERO, 16)
	B.sphere(p, 0.05, at + Vector3(0, 0.13, 0), B.mat("fff6e0", 0.8), Vector3(1, 0.45, 1), 14)
	var grip := TorusMesh.new()
	grip.inner_radius = 0.022
	grip.outer_radius = 0.038
	B.mesh_inst(p, grip, at + Vector3(0.065, 0.07, 0), mt, Vector3(PI / 2.0, 0, 0))

# ------------------------------------------------------------------ the Weaving Shed
func _loom() -> void:
	_shell(B.tmat("planks", "e3bd8d", 0.85, 0.95), B.mat("f1f0dc", 0.95), "a9cbb0", "c98f5c")
	var hx := half.x
	var hz := half.y
	_window(Vector3(-hx, 1.95, 0.7), PI / 2.0, 1.8, 1.45, "c9b4e4")
	# the loom, with half a blanket on it
	var l := _group(Vector3(-2.9, 0, -2.5), 0.35)
	var wood := B.mat("d9a875", 0.7)
	for sx in [-1.0, 1.0]:
		for sz in [-0.55, 0.55]:
			_soft(l, Vector3(0.12, 1.75 if sz < 0 else 1.0, 0.12), Vector3(sx * 0.95, 0.87 if sz < 0 else 0.5, sz), wood, 0.04)
		_soft(l, Vector3(0.1, 0.12, 1.3), Vector3(sx * 0.95, 0.95, 0), wood, 0.04)
		_soft(l, Vector3(0.1, 0.12, 1.3), Vector3(sx * 0.95, 0.25, 0), wood, 0.04)
	for b in [[1.72, -0.55], [0.95, 0.55], [0.95, -0.55]]:
		B.cyl(l, 0.07, 0.07, 1.95, Vector3(0, b[0], b[1]), wood, Vector3(0, 0, PI / 2.0), 16)
	var stripes := ["9a7fc0", "f6e7c4", "ee9fb0", "f6e7c4", "7fb3a6", "f3cf7c", "f6e7c4", "9a7fc0"]
	for k in range(8):
		_soft(l, Vector3(1.5, 0.03, 0.082), Vector3(0, 1.03, 0.52 - k * 0.08), _cloth(stripes[k], 3.0), 0.01)
	for k in range(6):       # and what is done hangs down in front
		_soft(l, Vector3(1.5, 0.082, 0.03), Vector3(0, 0.98 - k * 0.08, 0.63), _cloth(stripes[k + 2], 3.0), 0.01)
	for k in range(26):
		B.box(l, Vector3(0.012, 0.012, 0.55), Vector3(-0.72 + k * 0.0576, 1.03, -0.33), B.mat("fdf6e6", 0.9))
	_soft(l, Vector3(1.65, 0.34, 0.05), Vector3(0, 1.18, -0.18), wood, 0.02)
	_soft(l, Vector3(1.3, 0.09, 0.4), Vector3(0, 0.55, 1.15), wood, 0.03)
	for sx in [-0.5, 0.5]:
		_soft(l, Vector3(0.07, 0.52, 0.34), Vector3(sx, 0.27, 1.15), wood, 0.02)
	B.solid(self, Vector3(2.2, 1.8, 1.5), l.position + Vector3(0, 0.9, 0), 0.35)
	# papers pinned up along the back wall
	var papers: Array = G.TOWN["styles"]["paper"]
	for k in range(papers.size()):
		var at := Vector3(-0.75 + k * 0.93, 2.2, -hz + 0.03)
		_soft(self, Vector3(0.8, 1.42, 0.04), at, B.mat("d9a875", 0.7), 0.015)
		B.mesh_inst(self, B.box_mesh(Vector3(0.68, 1.3, 0.02)), at + Vector3(0, 0, 0.02), m.home._wallpaper(String(papers[k]["kind"]), papers[k]["cols"], 80))
	# cubby holes full of wool
	var s := _group(Vector3(-hx + 0.28, 0, 2.7), PI / 2.0)
	_soft(s, Vector3(1.9, 2.3, 0.06), Vector3(0, 1.2, -0.2), B.mat("fbeed2", 0.8), 0.02)
	for k in range(5):
		_soft(s, Vector3(0.05, 2.3, 0.42), Vector3(-0.93 + k * 0.465, 1.2, 0), wood, 0.02)
		_soft(s, Vector3(1.94, 0.05, 0.44), Vector3(0, 0.1 + k * 0.55, 0), wood, 0.02)
	var wools := ["e88a7a", "f3cf7c", "8fc4a8", "8fbfe8", "c9a4e8", "ee9fb0", "fdf6e6", "e8a85a", "7fb3c8", "b06a98"]
	for j in range(4):
		for k in range(4):
			var p := Vector3(-0.70 + k * 0.465, 0.27 + j * 0.55, 0.02)
			for q in range(3):
				Town.yarn(s, p + Vector3([-0.1, 0.1, 0.0][q], [0.0, 0.0, 0.16][q], 0), 0.105, wools[(j * 4 + k * 3 + q / 2) % 10])
	B.solid(self, Vector3(0.6, 2.4, 2.0), s.position + Vector3(0, 1.2, 0))
	# the counter
	var c := _counter(Vector3(1.9, 0, -1.2), 3.4, "c9b4e4", "d9c8ee")
	for k in range(4):
		_soft(c, Vector3(0.62, 0.1, 0.44), Vector3(-1.2, 1.065 + k * 0.1, 0), _cloth(["8fbfe8", "fdf6e6", "ee9fb0", "f3cf7c"][k], 2.0), 0.045, Vector3(0, 0.05 * (k % 3), 0))
	for k in range(4):
		Town.roll(c, Vector3(-0.45 + k * 0.29, 1.14, 0), ["e88a7a", "8fc4a8", "f3cf7c", "c9a4e8"][k], 0.62)
	Town.yarn(c, Vector3(1.05, 1.15, 0.05), 0.14, "ee9fb0")
	Town.yarn(c, Vector3(1.33, 1.13, 0.1), 0.12, "7fb3c8")
	for a in [0.4, -0.4]:
		B.cyl(c, 0.008, 0.012, 0.42, Vector3(1.05, 1.24, 0.05), B.mat("e0b684", 0.5), Vector3(0.3, 0, a), 8)
	_keeper("weaver", Vector3(2.1, 0, -2.25), 0.0)
	_spot(Vector3(1.9, 0, -1.05), 2.6, "Odessa's counter", town.counter)
	spots[-1]["cond"] = func(): return folk[0]["node"].visible
	# rugs hung on the right wall and one underfoot
	var rugs: Array = G.TOWN["styles"]["rug"]
	for k in range(3):
		var at := _group(Vector3(hx - 0.05, 2.0, -0.6 + k * 1.45), -PI / 2.0)
		var turn := _group(Vector3.ZERO, 0.0, at)
		turn.rotation.x = PI / 2.0
		_rug(Vector3.ZERO, 0.66, 1.0, rugs[k + 1]["cols"], turn)
	_rug(Vector3(-0.3, 0, 1.0), 1.5, 0.75, rugs[4]["cols"])
	# folded quilts on a bench
	var bn := _group(Vector3(hx - 0.55, 0, 2.6), -PI / 2.0)
	_soft(bn, Vector3(1.8, 0.09, 0.6), Vector3(0, 0.46, 0), wood, 0.03)
	for sx in [-0.7, 0.7]:
		_soft(bn, Vector3(0.09, 0.44, 0.5), Vector3(sx, 0.23, 0), wood, 0.03)
	var quilts: Array = G.TOWN["styles"]["quilt"]
	for k in range(3):
		_soft(bn, Vector3(0.52, 0.2, 0.48), Vector3(-0.58 + k * 0.58, 0.6, 0), m.home._quilt(quilts[k + 1]["cols"], 63), 0.08)
	B.solid(self, Vector3(0.7, 1.0, 1.9), bn.position + Vector3(0, 0.5, 0))
	_soft(self, Vector3(1.6, 0.03, 0.8), Vector3(0, 0.015, hz - 0.6), _cloth("7fa86a", 3.0), 0.012)
	door(1.3, 2.4, "7fa86a", "98bd84")
	_picture(Vector3(2.2, 2.1, hz - 0.03), PI, 0.8, 0.6, "f3dff0", 1)
	_pot_plant(Vector3(-hx + 0.45, 0, -0.9), 1.2, "c9b4e4", "7fb863")
	_pendant(Vector3(1.8, 0, -0.5), "9a7fc0", 7.0, 0.8, 2.2)
	_pendant(Vector3(-1.9, 0, 0.8), "7fa86a", 6.5, 0.7, 1.9)
	dog_spot = Vector3(-1.6, 0, 1.0)

# ------------------------------------------------------------------ the people in it
## Who's in the room and ready to sing.
func singers() -> Array:
	return folk.filter(func(h): return h["node"].visible).map(func(h): return h["id"])

## Decides who's about: the keeper all day, and at the inn everybody else after supper.
func dress() -> void:
	for h in folk:
		var on: bool = not town.gone(h["id"])
		if h.get("guest", false):
			on = on and G.song_time()
		(h["node"] as Node3D).visible = on

func arrive() -> void:
	dress()

func tick(delta: float) -> void:
	dress()
	var hello: Array = G.TOWN["shops"][kind]["hello"]
	for i in range(folk.size()):
		var h: Dictionary = folk[i]
		if not h["node"].visible:
			continue
		var words: String = hello[G.day % hello.size()] if not h.has("guest") else ["Budge up, make room!", "Evening, neighbour!", "You found us!", "Try the pie!"][(i + G.day) % 4]
		town.nb.tick_person(h, delta, words)
		if h.has("seat"):
			_sit(h)
	if sing_t > 0.0:
		_sway(delta)

## Knees bent, hands on the table.
func _sit(h: Dictionary) -> void:
	var p: Dictionary = h["parts"]
	for limb in ["leg_l", "leg_r"]:
		p[limb].rotation.x = -1.45
		Folk.set_bend(p, limb, 1.3)
	for s in ["arm_l", "arm_r"]:
		if s == "arm_r" and float(h["wave"]) > 0.0:
			continue
		p[s].rotation = Vector3(-0.55, 0.0, 0.0)
		Folk.set_bend(p, s, -0.95)

func _sing() -> void:
	if not G.sing_along(singers()):
		return
	sing_t = 12.0
	line = 0
	m.sfx.play("cheers", -4.0, 0.0)
	m.sfx.music.duck(5.0)

func _sway(delta: float) -> void:
	sing_t -= delta
	var words: Array = G.TOWN["song"]["words"]
	var here := folk.filter(func(h): return h["node"].visible)
	var at := mini(int((12.0 - sing_t) / 2.4), words.size() - 1)
	if at >= line and not here.is_empty() and sing_t > 0.3:
		# a line each, going round the room
		Folk.say(here[at % here.size()]["bub"], words[at], 2.3)
		line = at + 1
	for h in here:
		var p: Dictionary = h["parts"]
		(p["root"] as Node3D).rotation.z = sin(G.ticks() / 1000.0 * 3.4) * 0.09 * clampf(sing_t, 0.0, 1.0)
		p["talk"] = 0.3
		p["joy"] = 0.5
	if sing_t <= 0.0:
		for h in folk:
			(h["parts"]["root"] as Node3D).rotation.z = 0.0
			h["parts"]["joy"] = 2.0

func depart() -> void:
	sing_t = 0.0
	for h in folk:
		(h["parts"]["root"] as Node3D).rotation.z = 0.0
