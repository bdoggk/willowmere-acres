class_name Dishes
## Everything in the cookbook, as it comes to the table. A recipe's "look" in data/recipes.json
## says which of these it is and in what colours. A dish sits on y 0 and is about 40 cm across.

static func make(look: Array) -> Node3D:
	var g := Node3D.new()
	var c: Array = look.slice(1)
	while c.size() < 3:
		c.append(c[-1])
	match String(look[0]):
		"soup":
			_bowl(g, "8fb8b4", c[0])
			for k in range(7):
				var a := k * 2.4
				var r := 0.025 + 0.012 * k
				B.sphere(g, 0.017 + 0.004 * (k % 3), Vector3(cos(a) * r, 0.098, sin(a) * r), B.mat(c[1 + k % 2], 0.5), Vector3(1, 0.55, 1), 12)
			_spoon(g, Vector3(0.21, 0.012, 0.02))
		"salad":
			_bowl(g, "f3cf7c", c[0])
			for k in range(16):
				var a := k * 2.4
				var r := 0.022 * sqrt(float(k)) * 1.35
				var leaf := B.sphere(g, 0.045, Vector3(cos(a) * r, 0.115 + 0.02 * sin(k * 1.9), sin(a) * r), B.mat([c[0], "a9d46a", "6fae45"][k % 3], 0.7), Vector3(1.0, 0.28, 0.75), 12)
				leaf.rotation = Vector3(0.5 * sin(k), a, 0.4 * cos(k * 1.3))
			for k in range(7):
				var a := k * 0.9 + 0.3
				B.sphere(g, 0.026, Vector3(cos(a) * 0.075, 0.143, sin(a) * 0.075), B.mat([c[1], "f59a45", "ffd23f"][k % 3], 0.35), Vector3(1, 0.8, 1), 14)
		"toast":
			_plate(g)
			B.mesh_inst(g, B.round_box(Vector3(0.2, 0.035, 0.19), 0.017), Vector3(0, 0.045, 0), B.mat(c[0], 0.85), Vector3(0, 0.3, 0))
			B.mesh_inst(g, B.round_box(Vector3(0.17, 0.012, 0.16), 0.005), Vector3(0, 0.063, 0), B.mat("f6dba6", 0.9), Vector3(0, 0.3, 0))
			for sd in [-1.0, 1.0]:
				var p := Vector3(sd * 0.045, 0.072, sd * -0.022)
				B.sphere(g, 0.052, p, B.mat("fffdf4", 0.4), Vector3(1.05, 0.22, 0.95), 20)
				B.sphere(g, 0.025, p + Vector3(0, 0.009, 0), B.mat(c[1], 0.25), Vector3(1, 0.65, 1), 16)
			_sprig(g, Vector3(0.12, 0.03, 0.1))
		"fish":
			_plate(g, 1.25)
			var body := B.mat(c[0], 0.5)
			B.sphere(g, 0.075, Vector3(-0.01, 0.06, 0), body, Vector3(1.75, 0.42, 0.85), 26)
			for sd in [-1.0, 1.0]:
				B.sphere(g, 0.04, Vector3(0.145, 0.055, sd * 0.03), body, Vector3(1.0, 0.25, 0.7), 14).rotation.y = -sd * 0.6
				B.mesh_inst(g, B.round_box(Vector3(0.012, 0.008, 0.08), 0.004), Vector3(sd * 0.032, 0.09, 0), B.mat("8a5634", 0.8), Vector3(0, 0.45, 0))
			B.sphere(g, 0.009, Vector3(-0.105, 0.08, 0.026), B.mat("2b1a16", 0.2), Vector3.ONE, 10)
			for k in range(3):
				B.cyl(g, 0.034, 0.034, 0.01, Vector3(-0.07 + k * 0.055, 0.03 + k * 0.004, 0.105), B.mat("ffe25e" if k % 2 == 0 else "fff3a8", 0.4), Vector3(0.18, 0, 0.1), 20)
			for k in range(5):
				B.sphere(g, 0.025, Vector3(-0.08 + k * 0.042, 0.035, -0.1), B.mat(c[1], 0.7), Vector3(1.1, 0.8, 0.9), 14)
			_sprig(g, Vector3(0.09, 0.05, 0.09))
		"pizza":
			B.cyl(g, 0.24, 0.24, 0.018, Vector3(0, 0.009, 0), B.mat("c99a68", 0.85), Vector3.ZERO, 36)
			B.mesh_inst(g, B.round_cyl(0.21, 0.21, 0.035, 36), Vector3(0, 0.034, 0), B.mat(c[0], 0.8))
			B.cyl(g, 0.178, 0.178, 0.01, Vector3(0, 0.052, 0), B.mat(c[1], 0.6), Vector3.ZERO, 32)
			B.cyl(g, 0.168, 0.168, 0.01, Vector3(0, 0.056, 0), B.mat("ffe39a", 0.6), Vector3.ZERO, 32)
			for k in range(8):
				var a := k * TAU / 8.0 + 0.2
				var r := 0.125 if k % 2 == 0 else 0.06
				B.cyl(g, 0.026, 0.026, 0.01, Vector3(cos(a) * r, 0.064, sin(a) * r), B.mat("c9432f", 0.5), Vector3.ZERO, 16)
				_leaf(g, Vector3(cos(a + 0.4) * 0.1, 0.066, sin(a + 0.4) * 0.1), a)
		"pie":
			B.cyl(g, 0.205, 0.15, 0.06, Vector3(0, 0.03, 0), B.mat("e8705e", 0.35), Vector3.ZERO, 34)
			B.cyl(g, 0.18, 0.17, 0.02, Vector3(0, 0.064, 0), B.mat(c[1], 0.3), Vector3.ZERO, 32)
			for k in range(20):
				var a := k * TAU / 20.0
				B.sphere(g, 0.032, Vector3(cos(a) * 0.187, 0.068, sin(a) * 0.187), B.mat(c[0], 0.75), Vector3(1, 0.75, 1), 12)
			for q in range(2):
				for k in range(4):
					var x := -0.105 + k * 0.07
					var ln := 2.0 * sqrt(0.18 * 0.18 - x * x)
					B.mesh_inst(g, B.round_box(Vector3(0.026, 0.014, ln), 0.006), Vector3(x, 0.08 + q * 0.007, 0).rotated(Vector3.UP, 0.4 + q * PI / 2.0), B.mat(c[0], 0.75), Vector3(0, 0.4 + q * PI / 2.0, 0))
		"stack":
			_plate(g)
			for k in range(5):
				B.mesh_inst(g, B.round_cyl(0.115, 0.115, 0.03, 30), Vector3(sin(k * 2.0) * 0.008, 0.045 + k * 0.029, cos(k * 1.7) * 0.008), B.mat(c[0] if k % 2 == 0 else Color(c[0]).lightened(0.14).to_html(false), 0.8))
			B.sphere(g, 0.085, Vector3(0, 0.177, 0), B.mat("c9762e", 0.12), Vector3(1.05, 0.12, 0.95), 26)
			for a in [0.5, 2.3, 4.4]:
				B.capsule(g, 0.013, 0.1, Vector3(cos(a) * 0.115, 0.13, sin(a) * 0.115), B.mat("c9762e", 0.12))
			B.mesh_inst(g, B.round_box(Vector3(0.05, 0.026, 0.05), 0.008), Vector3(0, 0.196, 0), B.mat(c[1], 0.35), Vector3(0, 0.5, 0))
			_berries(g, Vector3(0.14, 0.035, 0.06), "e8455a")
		"omelette":
			_plate(g, 1.15)
			B.sphere(g, 0.13, Vector3(0, 0.055, 0.015), B.mat(c[0], 0.55), Vector3(1.15, 0.4, 0.62), 26)
			B.sphere(g, 0.125, Vector3(0, 0.043, 0.045), B.mat("ffe58c", 0.55), Vector3(1.15, 0.22, 0.55), 26)
			for k in range(4):
				_mushroom(g, Vector3(-0.08 + k * 0.053, 0.05, 0.1 - absf(k - 1.5) * 0.012), c[1])
			_sprig(g, Vector3(-0.06, 0.1, 0.0))
		"jug":
			var gl := StandardMaterial3D.new()
			gl.albedo_color = Color(0.9, 0.97, 1.0, 0.34)
			gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			gl.roughness = 0.05
			for q in [[Vector3(-0.07, 0, 0), 1.0, 0.24], [Vector3(0.11, 0, 0.07), 0.62, 0.15], [Vector3(0.18, 0, -0.06), 0.62, 0.15]]:
				var s: float = q[1]
				var tall: float = q[2]
				B.mesh_inst(g, B.round_cyl(0.078 * s, 0.07 * s, tall * 0.8, 28), q[0] + Vector3(0, tall * 0.42, 0), B.mat(c[0], 0.15))
				B.mesh_inst(g, B.round_cyl(0.088 * s, 0.08 * s, tall, 28), q[0] + Vector3(0, tall * 0.5, 0), gl)
				B.cyl(g, 0.045 * s, 0.045 * s, 0.014, q[0] + Vector3(0.03 * s, tall * 0.84, 0.03 * s), B.mat(c[1], 0.4), Vector3(0.5, 0, -0.3), 22)
				B.cyl(g, 0.037 * s, 0.037 * s, 0.0155, q[0] + Vector3(0.03 * s, tall * 0.84, 0.03 * s), B.mat("fff3a8", 0.4), Vector3(0.5, 0, -0.3), 22)
			var hd := TorusMesh.new()
			hd.inner_radius = 0.05
			hd.outer_radius = 0.07
			B.mesh_inst(g, hd, Vector3(-0.165, 0.13, 0), B.mat("dff0f4", 0.15), Vector3(PI / 2.0, 0, 0))
			_leaf(g, Vector3(-0.09, 0.215, 0.03), 0.6)
			_leaf(g, Vector3(-0.05, 0.215, 0.05), 2.4)
		"jar":
			B.mesh_inst(g, B.round_cyl(0.075, 0.075, 0.15, 28), Vector3(0, 0.077, 0), B.mat(c[0], 0.18))
			B.cyl(g, 0.055, 0.07, 0.02, Vector3(0, 0.16, 0), B.mat("f4d9d4", 0.15), Vector3.ZERO, 26)
			B.sphere(g, 0.084, Vector3(0, 0.17, 0), B.mat(c[1], 0.9), Vector3(1, 0.32, 1), 26)
			for k in range(12):
				var a := k * TAU / 12.0
				B.sphere(g, 0.02, Vector3(cos(a) * 0.078, 0.158, sin(a) * 0.078), B.mat(c[1] if k % 2 else "fdf6e6", 0.9), Vector3(1, 1.1, 1), 10)
			B.cyl(g, 0.0725, 0.0725, 0.012, Vector3(0, 0.163, 0), B.mat("fdf6e6", 0.8), Vector3.ZERO, 26)
			B.mesh_inst(g, B.round_box(Vector3(0.085, 0.06, 0.012), 0.005), Vector3(0, 0.08, 0.073), B.mat("fff6e0", 0.9))
			B.sphere(g, 0.014, Vector3(0, 0.08, 0.08), B.mat(c[0], 0.5), Vector3(1, 1.1, 0.4), 12)
			B.mesh_inst(g, B.round_box(Vector3(0.12, 0.025, 0.1), 0.011), Vector3(0.14, 0.013, 0.06), B.mat("d9974c", 0.85), Vector3(0, 0.5, 0))
			B.sphere(g, 0.045, Vector3(0.14, 0.03, 0.06), B.mat(c[0], 0.2), Vector3(1, 0.2, 0.85), 18)
		"mash":
			B.mesh_inst(g, B.round_box(Vector3(0.36, 0.08, 0.26), 0.035), Vector3(0, 0.04, 0), B.mat(c[1], 0.35))
			B.mesh_inst(g, B.round_box(Vector3(0.31, 0.06, 0.21), 0.028), Vector3(0, 0.07, 0), B.mat("f3c878", 0.8))
			for i in range(5):
				for j in range(3):
					B.sphere(g, 0.035, Vector3(-0.12 + i * 0.06, 0.1, -0.06 + j * 0.06), B.mat(c[0] if (i + j) % 2 == 0 else "f0c469", 0.75), Vector3(0.95, 0.75, 0.95), 14)
			_sprig(g, Vector3(0.02, 0.13, 0.0))
		"cakes":
			_plate(g, 1.1)
			for k in range(5):
				var a := k * TAU / 4.0 + 0.5
				var p := Vector3(cos(a) * 0.075, 0.03, sin(a) * 0.075) if k < 4 else Vector3(0, 0.075, 0)
				B.mesh_inst(g, B.round_cyl(0.045, 0.036, 0.045, 22), p + Vector3(0, 0.022, 0), B.mat(c[0], 0.8))
				B.sphere(g, 0.044, p + Vector3(0, 0.047, 0), B.mat(c[1], 0.12), Vector3(1, 0.4, 1), 18)
				B.sphere(g, 0.01, p + Vector3(0.006, 0.066, 0), B.mat("fff6e0", 0.5), Vector3(1.4, 0.6, 0.8), 8)
		"pot":
			B.mesh_inst(g, B.round_cyl(0.15, 0.13, 0.13, 32), Vector3(0, 0.068, 0), B.mat("5f8fa6", 0.35))
			B.cyl(g, 0.137, 0.137, 0.012, Vector3(0, 0.133, 0), B.mat(c[0], 0.35), Vector3.ZERO, 30)
			for sd in [-1.0, 1.0]:
				B.mesh_inst(g, B.round_box(Vector3(0.05, 0.022, 0.07), 0.01), Vector3(sd * 0.165, 0.105, 0), B.mat("5f8fa6", 0.35))
			for k in range(12):
				var a := k * 2.4
				var r := 0.031 * sqrt(float(k))
				B.mesh_inst(g, B.round_box(Vector3(0.034, 0.026, 0.034), 0.01), Vector3(cos(a) * r, 0.137, sin(a) * r), B.mat([c[1], c[2], "b98458"][k % 3], 0.6), Vector3(0.2, a, 0.15))
			_sprig(g, Vector3(0, 0.15, 0.02))
		"biscuits":
			_plate(g, 1.1)
			for k in range(7):
				var a := k * TAU / 6.0
				var p := Vector3(cos(a) * 0.085, 0.037, sin(a) * 0.085) if k < 6 else Vector3(0.0, 0.06, 0.0)
				B.mesh_inst(g, B.round_cyl(0.048, 0.048, 0.02, 24), p, B.mat(c[0], 0.85), Vector3(0.12 * sin(a), 0, 0.12 * cos(a)))
				for q in range(3):
					B.sphere(g, 0.007, p + Vector3(cos(q * 2.1 + k) * 0.02, 0.012, sin(q * 2.1 + k) * 0.02), B.mat(c[1], 0.6), Vector3.ONE, 8)
			for k in range(6):
				B.sphere(g, 0.011, Vector3(0.17 + 0.006 * sin(k * 2.0), 0.03 + k * 0.004, -0.07 + k * 0.018), B.mat(c[1], 0.6), Vector3.ONE, 8)
			B.capsule(g, 0.004, 0.13, Vector3(0.17, 0.028, 0.06), B.mat("6fae52", 0.7), Vector3(PI / 2.0, 0, 0))
		"pasta":
			_bowl(g, "fdf6e6", c[1])
			for k in range(17):
				var a := k * 2.4
				var r := 0.021 * sqrt(float(k)) * 1.3
				B.capsule(g, 0.017, 0.052, Vector3(cos(a) * r, 0.105 + 0.012 * (4.0 - sqrt(float(k))), sin(a) * r), B.mat(c[0], 0.5), Vector3(PI / 2.0, a * 1.7, 0))
			for k in range(6):
				var a := k * 1.05
				B.sphere(g, 0.019, Vector3(cos(a) * 0.055, 0.147, sin(a) * 0.055), B.mat(c[1], 0.4), Vector3(1.2, 0.35, 1), 12)
			_leaf(g, Vector3(0.01, 0.163, 0.0), 0.4)
			_leaf(g, Vector3(-0.02, 0.163, 0.02), 2.4)
			_spoon(g, Vector3(0.22, 0.012, 0.02))
		"cake":
			_plate(g, 1.1)
			for k in range(2):
				B.mesh_inst(g, B.round_cyl(0.125, 0.125, 0.055, 32), Vector3(0, 0.055 + k * 0.075, 0), B.mat("e6b063", 0.85))
				B.mesh_inst(g, B.round_cyl(0.13, 0.13, 0.03, 32), Vector3(0, 0.09 + k * 0.075, 0), B.mat(c[0], 0.5))
				for q in range(8):
					var a := q * TAU / 8.0 + k * 0.4
					var r := 0.12 if k == 0 else 0.085
					_strawberry(g, Vector3(cos(a) * r, 0.092 + k * 0.095, sin(a) * r), c[1])
			_strawberry(g, Vector3(0, 0.2, 0), c[1], 1.4)
		"ice":
			B.cyl(g, 0.09, 0.03, 0.09, Vector3(0, 0.115, 0), B.mat("cfe6ee", 0.1), Vector3.ZERO, 28)
			B.cyl(g, 0.013, 0.013, 0.06, Vector3(0, 0.045, 0), B.mat("cfe6ee", 0.1), Vector3.ZERO, 14)
			B.cyl(g, 0.055, 0.06, 0.014, Vector3(0, 0.007, 0), B.mat("cfe6ee", 0.1), Vector3.ZERO, 26)
			B.sphere(g, 0.055, Vector3(-0.036, 0.185, 0.01), B.mat(c[0], 0.6), Vector3.ONE, 22)
			B.sphere(g, 0.055, Vector3(0.04, 0.185, 0.005), B.mat(c[1], 0.6), Vector3.ONE, 22)
			B.sphere(g, 0.052, Vector3(0, 0.25, 0), B.mat(c[0], 0.6), Vector3.ONE, 22)
			_strawberry(g, Vector3(0, 0.305, 0), "e8455a", 1.1)
			B.cyl(g, 0.011, 0.011, 0.13, Vector3(0.07, 0.265, -0.02), B.mat("e0a55a", 0.8), Vector3(0.1, 0, -0.45), 12)
		"pumpkin":
			for k in range(9):
				var a := k * TAU / 9.0
				B.sphere(g, 0.075, Vector3(cos(a) * 0.085, 0.085, sin(a) * 0.085), B.mat(c[0], 0.55), Vector3(1, 1.1, 1), 18)
			B.cyl(g, 0.098, 0.09, 0.02, Vector3(0, 0.155, 0), B.mat("fbd58c", 0.7), Vector3.ZERO, 28)
			B.cyl(g, 0.086, 0.086, 0.012, Vector3(0, 0.162, 0), B.mat(c[1], 0.3), Vector3.ZERO, 28)
			B.sphere(g, 0.03, Vector3(0.01, 0.168, 0), B.mat("fff6e0", 0.4), Vector3(1.3, 0.12, 0.8), 14)
			var lid := Node3D.new()
			lid.position = Vector3(0.2, 0.045, 0.06)
			lid.rotation = Vector3(0, 0, -0.55)
			g.add_child(lid)
			B.sphere(lid, 0.07, Vector3.ZERO, B.mat(c[0], 0.55), Vector3(1, 0.4, 1), 22)
			B.cyl(lid, 0.01, 0.015, 0.05, Vector3(0, 0.045, 0), B.mat("7a8f4a", 0.8), Vector3(0, 0, 0.3), 10)
		"mug":
			B.mesh_inst(g, B.round_cyl(0.075, 0.068, 0.14, 28), Vector3(0, 0.07, 0), B.mat(c[0], 0.3))
			B.cyl(g, 0.064, 0.064, 0.008, Vector3(0, 0.137, 0), B.mat(c[1], 0.4), Vector3.ZERO, 26)
			var h := TorusMesh.new()
			h.inner_radius = 0.026
			h.outer_radius = 0.046
			B.mesh_inst(g, h, Vector3(0.082, 0.072, 0), B.mat(c[0], 0.3), Vector3(PI / 2.0, 0, 0))
			for a in [0.0, 2.1, 4.2]:
				B.sphere(g, 0.02, Vector3(cos(a) * 0.025, 0.145, sin(a) * 0.025), B.mat("ffffff" if a > 0.0 else "ffd9de", 0.8), Vector3(1, 0.7, 1), 14)
			B.sphere(g, 0.021, Vector3(-0.011, 0.08, 0.067), B.mat("fdf6e6", 0.4), Vector3(1, 1, 0.4), 14)
			B.sphere(g, 0.021, Vector3(0.011, 0.08, 0.067), B.mat("fdf6e6", 0.4), Vector3(1, 1, 0.4), 14)
			B.sphere(g, 0.022, Vector3(0, 0.064, 0.067), B.mat("fdf6e6", 0.4), Vector3(0.95, 1.05, 0.4), 14)
			_bit(g, Vector3(0.14, 0.012, 0.09))
		"bread":
			B.mesh_inst(g, B.round_box(Vector3(0.42, 0.02, 0.24), 0.01), Vector3(0, 0.01, 0), B.mat("b98458", 0.85))
			B.sphere(g, 0.12, Vector3(-0.03, 0.075, 0), B.mat(c[0], 0.85), Vector3(1.25, 0.68, 0.85), 26)
			for k in range(3):
				B.mesh_inst(g, B.round_box(Vector3(0.02, 0.012, 0.1), 0.005), Vector3(-0.09 + k * 0.055, 0.148 - absf(k - 1.0) * 0.008, 0), B.mat("fbe3b8", 0.9), Vector3(0, 0.5, 0))
			for k in range(22):
				var a := k * 2.4
				var r := 0.018 * sqrt(float(k))
				var y := 0.075 + 0.0816 * sqrt(maxf(0.0, 1.0 - pow(cos(a) * r * 1.2 / 0.15, 2.0) - pow(sin(a) * r / 0.102, 2.0)))
				B.sphere(g, 0.007, Vector3(-0.03 + cos(a) * r * 1.2, y, sin(a) * r), B.mat(c[1] if k % 3 else "f6dba6", 0.5), Vector3(1.5, 0.6, 0.8), 8)
			B.mesh_inst(g, B.round_box(Vector3(0.022, 0.11, 0.15), 0.01), Vector3(0.155, 0.07, 0.0), B.mat("fbe3b8", 0.9), Vector3(0, 0, -0.35))
		"feast":
			B.mesh_inst(g, B.round_box(Vector3(0.62, 0.02, 0.38), 0.01), Vector3(0, 0.01, 0), B.mat("d9a875", 0.8))
			for q in [[["pumpkin", "f0953c", "ffc266"], Vector3(-0.17, 0.02, -0.04), 0.72], [["fish", "ff9d7a", "f6e39a"], Vector3(0.13, 0.02, 0.08), 0.72], [["pie", "e0a55a", "ffd23f"], Vector3(0.15, 0.02, -0.1), 0.52], [["salad", "8cc152", "e8503c"], Vector3(-0.1, 0.02, 0.12), 0.45]]:
				var n := make(q[0])
				n.position = q[1]
				n.scale = Vector3.ONE * float(q[2])
				g.add_child(n)
	return g

static func _plate(g: Node3D, wide: float = 1.0) -> void:
	B.cyl(g, 0.17 * wide, 0.11 * wide, 0.022, Vector3(0, 0.011, 0), B.mat("fdf6e6", 0.3), Vector3.ZERO, 36)
	B.cyl(g, 0.158 * wide, 0.158 * wide, 0.004, Vector3(0, 0.022, 0), B.mat("8fb8d8", 0.3), Vector3.ZERO, 36)
	B.cyl(g, 0.146 * wide, 0.146 * wide, 0.006, Vector3(0, 0.023, 0), B.mat("fffaf0", 0.3), Vector3.ZERO, 36)

static func _bowl(g: Node3D, glaze: String, fill: String) -> void:
	B.cyl(g, 0.15, 0.075, 0.09, Vector3(0, 0.055, 0), B.mat(glaze, 0.3), Vector3.ZERO, 36)
	B.cyl(g, 0.07, 0.08, 0.015, Vector3(0, 0.0075, 0), B.mat(glaze, 0.3), Vector3.ZERO, 28)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.136
	rim.outer_radius = 0.154
	B.mesh_inst(g, rim, Vector3(0, 0.1, 0), B.mat("fdf6e6", 0.3))
	B.cyl(g, 0.138, 0.138, 0.012, Vector3(0, 0.099, 0), B.mat(fill, 0.35), Vector3.ZERO, 34)

static func _spoon(g: Node3D, p: Vector3) -> void:
	B.sphere(g, 0.024, p + Vector3(0, 0, -0.08), B.mat("ecc873", 0.35), Vector3(0.8, 0.3, 1.2), 14)
	B.capsule(g, 0.006, 0.15, p + Vector3(0, 0, 0.015), B.mat("ecc873", 0.35), Vector3(PI / 2.0, 0, 0))

static func _leaf(g: Node3D, p: Vector3, turn: float) -> void:
	B.sphere(g, 0.021, p, B.mat("5da23f", 0.7), Vector3(1.3, 0.18, 0.7), 12).rotation.y = turn

static func _sprig(g: Node3D, p: Vector3) -> void:
	for k in range(5):
		B.sphere(g, 0.014, p + Vector3(cos(k * 1.26) * 0.013, 0.004 * (k % 2), sin(k * 1.26) * 0.013), B.mat("6fae45" if k % 2 else "8cc152", 0.7), Vector3(1, 0.7, 1), 10)

static func _berries(g: Node3D, p: Vector3, hex: String) -> void:
	for k in range(3):
		B.sphere(g, 0.018, p + Vector3(cos(k * 2.1) * 0.017, 0, sin(k * 2.1) * 0.017), B.mat(hex, 0.3), Vector3.ONE, 14)

static func _strawberry(g: Node3D, p: Vector3, hex: String, s: float = 1.0) -> void:
	B.sphere(g, 0.023 * s, p + Vector3(0, 0.012 * s, 0), B.mat(hex, 0.3), Vector3(1, 1.15, 1), 16)
	B.sphere(g, 0.016 * s, p + Vector3(0, 0.034 * s, 0), B.mat("6fae45", 0.7), Vector3(1, 0.3, 1), 10)

static func _mushroom(g: Node3D, p: Vector3, hex: String) -> void:
	B.cyl(g, 0.009, 0.011, 0.025, p + Vector3(0, 0.01, 0), B.mat("fbeed2", 0.8), Vector3.ZERO, 12)
	B.sphere(g, 0.025, p + Vector3(0, 0.024, 0), B.mat(hex, 0.7), Vector3(1, 0.65, 1), 14)

static func _bit(g: Node3D, p: Vector3) -> void:
	B.mesh_inst(g, B.round_cyl(0.045, 0.045, 0.02, 22), p, B.mat("f0cf94", 0.85))
	for k in range(3):
		B.sphere(g, 0.007, p + Vector3(cos(k * 2.1) * 0.02, 0.011, sin(k * 2.1) * 0.02), B.mat("8a5a3c", 0.6), Vector3.ONE, 8)

## Its picture on the page.
static func pic(id: String, size: float, known: bool = true) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://icons/dishes/%s.png" % id)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size * 0.75)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not known:
		t.modulate = Color(0.35, 0.25, 0.2, 0.28)
	return t
