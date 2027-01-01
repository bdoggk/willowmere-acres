class_name Critters
extends RefCounted
## The small wild things and the buried treasures, built from soft rounded shapes. Everything
## faces +z and is about one unit across; wild.gd and the museum scale it. The ten bigger
## animals are sculpted (tools/sculpt/wild.py) and come from Folk.beast.

static func info(id: String) -> Dictionary:
	return G.CREATURES[id]

## Any of them, ready to show. Bugs with wings keep them in the "wings" meta as [pivot, side].
static func model(id: String) -> Node3D:
	var n := Node3D.new()
	var c: Dictionary = info(id)
	match String(c["group"]):
		"bugs":
			_bug(n, c["look"])
		"finds":
			_find(n, id)
		"shells":
			_shell(n, id)
		"gems":
			_gem(n, id)
		_:
			n.set_meta("parts", Folk.beast(n, id, 1 if id == "hare" and G.season() == 3 else 0))
	B.no_gi(n)
	return n

## Beats the wings: amt is how far they open, t the clock.
static func flap(n: Node3D, t: float, speed: float, amt: float, rest: float = 0.0) -> void:
	for w in n.get_meta("wings", []):
		(w[0] as Node3D).rotation.z = (rest + sin(t * speed + float(w[2])) * amt) * float(w[1])

static func pic(id: String, known: bool, w: float) -> TextureRect:
	var t := Fishes.pic("minnow", known, w)
	t.texture = load("res://icons/nature/%s.png" % id)
	t.custom_minimum_size = Vector2(w, w)
	if known:
		# a soft green disc behind, so white wings show up on a white card
		var d := Panel.new()
		d.show_behind_parent = true
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		d.size = Vector2.ONE * w * 0.94
		d.position = Vector2.ONE * w * 0.03
		d.add_theme_stylebox_override("panel", UI.box(Color("dcebcb"), int(w * 0.5)))
		t.add_child(d)
	return t

# ------------------------------------------------------------------ shapes
## A soft, flat, lens-shaped leaf of wing inside a smooth outline (x outwards, z forwards).
static func _wing(pts: Array, thick: float) -> ArrayMesh:
	var line := PackedVector2Array()
	var n := pts.size()
	for i in range(n):
		var a: Vector2 = pts[(i + n - 1) % n]
		var b: Vector2 = pts[i]
		var c: Vector2 = pts[(i + 1) % n]
		var d: Vector2 = pts[(i + 2) % n]
		for k in range(6):
			line.append(b.cubic_interpolate(c, a, d, k / 6.0))
	var mid := Vector2.ZERO
	for p in line:
		mid += p
	mid /= line.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var rings := [[0.0, 1.0], [0.55, 0.85], [0.88, 0.5], [1.0, 0.0]]
	for side in [1.0, -1.0]:
		for r in range(rings.size() - 1):
			for i in range(line.size()):
				var j := (i + 1) % line.size()
				var q := []
				for e in [[i, r], [j, r], [j, r + 1], [i, r + 1]]:
					var p: Vector2 = mid.lerp(line[e[0]], rings[e[1]][0])
					q.append(Vector3(p.x, side * thick * 0.5 * float(rings[e[1]][1]), p.y))
				for o in ([0, 1, 2, 0, 2, 3] if side > 0.0 else [0, 2, 1, 0, 3, 2]):
					st.add_vertex(q[o])
	st.index()
	st.generate_normals()
	return st.commit()

static func _fur(hex: String) -> StandardMaterial3D:
	return B.tmat("fabric", hex, 5.0, 0.95)

static func _tube(p: Node3D, pts: Array, r0: float, r1: float, m: Material, seg: int = 10) -> void:
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var ra := lerpf(r0, r1, float(i) / (pts.size() - 1))
		var rb := lerpf(r0, r1, float(i + 1) / (pts.size() - 1))
		var c := B.cyl(p, rb, ra, a.distance_to(b), (a + b) * 0.5, m, Vector3.ZERO, seg)
		c.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
		B.sphere(p, rb, b, m, Vector3.ONE, seg)

static func _eyes(p: Node3D, at: Vector3, r: float) -> void:
	for sx in [-1.0, 1.0]:
		var q := Vector3(at.x * sx, at.y, at.z)
		B.sphere(p, r, q, B.mat("2b2024", 0.15), Vector3.ONE, 16)
		B.sphere(p, r * 0.34, q + Vector3(sx * r * 0.25, r * 0.55, r * 0.72), B.mat("ffffff", 0.3), Vector3.ONE, 10)

static func _feelers(p: Node3D, at: Vector3, reach: Vector3, r: float, m: Material) -> void:
	for sx in [-1.0, 1.0]:
		var a := Vector3(at.x * sx, at.y, at.z)
		var e := a + Vector3(reach.x * sx, reach.y, reach.z)
		_tube(p, [a, a.lerp(e, 0.5) + Vector3(0, reach.length() * 0.12, 0), e], r, r * 0.7, m, 8)
		B.sphere(p, r * 2.2, e, m, Vector3.ONE, 12)

static func _legs(p: Node3D, w: float, y: float, zs: Array, r: float, m: Material) -> void:
	for z in zs:
		for sx in [-1.0, 1.0]:
			_tube(p, [Vector3(sx * w * 0.5, y, z), Vector3(sx * w * 1.05, y * 1.05, z + signf(z) * 0.03), Vector3(sx * w * 1.25, r, z + signf(z) * 0.07)], r, r * 0.8, m, 8)

# ------------------------------------------------------------------ bugs
static func _bug(n: Node3D, l: Dictionary) -> void:
	var a := B.mat(String(l["a"]), 0.55)
	var b := B.mat(String(l["b"]), 0.55)
	match String(l["kind"]):
		"butterfly":
			_butterfly(n, l)
		"ladybird":
			B.sphere(n, 0.42, Vector3(0, 0.12, -0.05), B.mat(l["a"], 0.28), Vector3(1.0, 0.82, 1.08), 36)
			B.sphere(n, 0.40, Vector3(0, 0.05, -0.03), b, Vector3(0.98, 0.5, 1.08), 24)
			B.mesh_inst(n, B.round_box(Vector3(0.022, 0.06, 0.86), 0.01), Vector3(0, 0.445, -0.06), b, Vector3(0.0, 0, 0))
			for s in [[0.0, 0.62], [0.62, 0.35], [-0.62, 0.35], [0.95, -0.35], [-0.95, -0.35], [0.42, -0.72], [-0.42, -0.72]]:
				var d := Vector3(sin(s[0]) * (1.0 if s[1] > 0 else 1.0), 0, 0)
				var ax := float(s[0]) * 0.62
				var az := float(s[1]) * 0.9
				d = Vector3(sin(ax) * cos(az), cos(ax) * cos(az), sin(az)).normalized()
				var spot := B.sphere(n, 0.088, Vector3(0, 0.12, -0.05) + d * Vector3(0.42, 0.344, 0.4536), b, Vector3(1, 0.22, 1), 18)
				spot.basis = Basis(Quaternion(Vector3.UP, (d / Vector3(1.0, 0.82, 1.08)).normalized())) * Basis.from_scale(Vector3(1, 0.22, 1))
			B.sphere(n, 0.235, Vector3(0, 0.14, 0.40), B.mat(l["b"], 0.4), Vector3(1.05, 0.85, 0.8), 26)
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.075, Vector3(sx * 0.17, 0.25, 0.44), B.mat("fdf6e6", 0.5), Vector3(1, 0.7, 1), 16)
			_eyes(n, Vector3(0.12, 0.17, 0.56), 0.055)
			_feelers(n, Vector3(0.08, 0.28, 0.52), Vector3(0.10, 0.14, 0.14), 0.014, b)
			_legs(n, 0.34, 0.08, [-0.26, 0.0, 0.24], 0.03, b)
		"bee":
			B.sphere(n, 0.34, Vector3(0, 0.30, -0.16), _fur(l["a"]), Vector3(1.0, 0.95, 1.15), 30)
			for z in [-0.33, -0.10]:
				B.sphere(n, 0.345, Vector3(0, 0.30, z), _fur(l["b"]), Vector3(1.03 if z > -0.2 else 0.95, 0.98 if z > -0.2 else 0.90, 0.24), 30)
			B.sphere(n, 0.20, Vector3(0, 0.30, -0.44), _fur(l["c"]), Vector3(1.0, 0.95, 0.75), 22)
			B.sphere(n, 0.28, Vector3(0, 0.32, 0.14), _fur(l["a"]), Vector3(1.08, 1.0, 0.8), 26)
			B.sphere(n, 0.22, Vector3(0, 0.31, 0.36), _fur(l["b"]), Vector3(1.05, 0.98, 0.85), 24)
			_eyes(n, Vector3(0.12, 0.34, 0.51), 0.058)
			_feelers(n, Vector3(0.07, 0.48, 0.46), Vector3(0.08, 0.14, 0.12), 0.014, b)
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.035, Vector3(sx * 0.155, 0.255, 0.52), B.mat("f2a79e", 0.8), Vector3(1, 0.7, 0.5), 12)
			_gauze(n, Vector3(0.10, 0.55, 0.06), [[Vector2(0.44, -0.12), 0.9], [Vector2(0.30, -0.30), 0.62]], "eef6ff", 0.6)
			_legs(n, 0.18, 0.12, [-0.14, 0.02, 0.16], 0.024, b)
		"hopper":
			_tube(n, [Vector3(0, 0.26, 0.22), Vector3(0, 0.27, 0.02), Vector3(0, 0.24, -0.22), Vector3(0, 0.20, -0.46)], 0.135, 0.05, a, 20)
			B.sphere(n, 0.155, Vector3(0, 0.29, 0.20), a, Vector3(0.95, 1.05, 1.1), 24)
			B.sphere(n, 0.145, Vector3(0, 0.30, 0.38), a, Vector3(0.92, 1.1, 0.95), 24)
			B.sphere(n, 0.10, Vector3(0, 0.215, 0.43), b, Vector3(0.9, 0.7, 0.8), 18)
			_eyes(n, Vector3(0.105, 0.345, 0.445), 0.058)
			_feelers(n, Vector3(0.05, 0.42, 0.45), Vector3(0.12, 0.20, 0.20), 0.011, B.mat(l["c"], 0.6))
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.10, Vector3(sx * 0.075, 0.33, -0.16), B.mat(l["c"], 0.5), Vector3(0.45, 0.75, 3.4), 20).rotation.x = -0.10
				# the big folded back legs
				_tube(n, [Vector3(sx * 0.13, 0.24, -0.06), Vector3(sx * 0.19, 0.40, -0.24), Vector3(sx * 0.20, 0.50, -0.34)], 0.062, 0.030, a, 14)
				_tube(n, [Vector3(sx * 0.20, 0.50, -0.34), Vector3(sx * 0.21, 0.24, -0.42), Vector3(sx * 0.21, 0.025, -0.50), Vector3(sx * 0.21, 0.02, -0.42)], 0.024, 0.018, B.mat(l["c"], 0.6), 10)
			_legs(n, 0.15, 0.17, [0.10, 0.28], 0.020, B.mat(l["c"], 0.6))
		"dragon":
			B.sphere(n, 0.115, Vector3(0, 0.30, 0.20), b, Vector3(1.05, 1.05, 1.35), 22)
			for k in range(8):
				B.sphere(n, 0.058 - 0.003 * k, Vector3(0, 0.305, 0.05 - k * 0.075), a if k % 3 != 2 else B.mat(l["c"], 0.5), Vector3(1, 1, 1.0), 16)
			B.sphere(n, 0.09, Vector3(0, 0.30, 0.36), b, Vector3(1.1, 1, 0.9), 18)
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.082, Vector3(sx * 0.075, 0.325, 0.39), B.mat(l["c"], 0.12), Vector3.ONE, 20)
				B.sphere(n, 0.022, Vector3(sx * 0.10, 0.375, 0.445), B.mat("ffffff", 0.3), Vector3.ONE, 10)
			_gauze(n, Vector3(0.05, 0.38, 0.22), [[Vector2(0.55, 0.10), 0.55], [Vector2(0.52, -0.16), 0.62]], "e4f4ff", 0.5)
			_legs(n, 0.07, 0.20, [0.14, 0.22, 0.30], 0.012, B.mat("4a3a38", 0.6))
		"beetle":
			var shell := B.mat(String(l["a"]), 0.18, 0.25)
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.30, Vector3(sx * 0.115, 0.17, -0.14), shell, Vector3(0.78, 0.72, 1.25), 30)
			B.sphere(n, 0.25, Vector3(0, 0.17, 0.20), B.mat(String(l["b"]), 0.2, 0.2), Vector3(1.22, 0.78, 0.62), 28)
			B.sphere(n, 0.16, Vector3(0, 0.17, 0.38), B.mat(String(l["b"]), 0.3), Vector3(1.2, 0.8, 0.8), 22)
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.05, Vector3(sx * 0.16, 0.34, -0.06), B.mat(String(l["c"]), 0.15, 0.2), Vector3(0.7, 0.5, 2.0), 14).rotation.z = -sx * 0.5
			_eyes(n, Vector3(0.13, 0.215, 0.455), 0.045)
			_legs(n, 0.28, 0.12, [-0.28, 0.0, 0.24], 0.028, B.mat(String(l["b"]), 0.4))
			if l.has("horns"):
				for sx in [-1.0, 1.0]:
					_tube(n, [Vector3(sx * 0.09, 0.17, 0.46), Vector3(sx * 0.19, 0.19, 0.58), Vector3(sx * 0.19, 0.22, 0.72), Vector3(sx * 0.07, 0.25, 0.80)], 0.042, 0.020, shell, 14)
					_tube(n, [Vector3(sx * 0.19, 0.20, 0.64), Vector3(sx * 0.10, 0.22, 0.66)], 0.026, 0.012, shell, 10)
			else:
				_feelers(n, Vector3(0.07, 0.24, 0.48), Vector3(0.10, 0.08, 0.10), 0.013, B.mat(String(l["b"]), 0.5))
		"glow":
			for k in range(6):
				var lit := k >= 4
				var gm: StandardMaterial3D = B.mat(l["a"] if k % 2 == 0 else l["c"], 0.6)
				if lit:
					gm = StandardMaterial3D.new()
					gm.albedo_color = Color(String(l["b"]))
					gm.emission_enabled = true
					gm.emission = Color("d8ff60")
					gm.emission_energy_multiplier = 3.0
				B.sphere(n, 0.17 - 0.012 * absf(k - 2), Vector3(0, 0.16, 0.24 - k * 0.14), gm, Vector3(1.1, 0.72, 0.72), 22)
			B.sphere(n, 0.13, Vector3(0, 0.17, 0.36), a, Vector3(1, 0.85, 0.9), 20)
			_eyes(n, Vector3(0.07, 0.20, 0.455), 0.042)
			_feelers(n, Vector3(0.05, 0.27, 0.42), Vector3(0.08, 0.10, 0.10), 0.011, a)
			_legs(n, 0.16, 0.10, [0.05, 0.16, 0.28], 0.020, a)
		"snail":
			var flesh := B.mat(l["c"], 0.45)
			_tube(n, [Vector3(0, 0.05, -0.48), Vector3(0, 0.08, -0.25), Vector3(0, 0.09, 0.10), Vector3(0, 0.12, 0.30), Vector3(0, 0.25, 0.42)], 0.05, 0.115, flesh, 18)
			B.sphere(n, 0.11, Vector3(0, 0.07, 0.0), flesh, Vector3(1.2, 0.6, 3.4), 22)
			for sx in [-1.0, 1.0]:
				_tube(n, [Vector3(sx * 0.05, 0.32, 0.44), Vector3(sx * 0.09, 0.50, 0.50)], 0.024, 0.020, flesh, 10)
			_eyes(n, Vector3(0.09, 0.53, 0.51), 0.044)
			# a fat coil of shell, smaller and further out as it winds in
			var turn := 30
			for k in range(turn):
				var u := float(k) / turn
				var ang := -u * TAU * 1.9 - 1.0
				var r := lerpf(0.215, 0.0, pow(u, 0.8))
				for sx in [-1.0, 1.0]:
					B.sphere(n, lerpf(0.165, 0.07, u), Vector3(sx * lerpf(0.02, 0.14, u), 0.40 + sin(ang) * r, -0.10 + cos(ang) * r), a if int(u * 15.0) % 3 != 0 else b, Vector3(0.9, 1, 1), 16)
		"caterpillar":
			for k in range(8):
				var hump := 0.12 * sin(k * 0.9)
				B.sphere(n, 0.13, Vector3(0, 0.14 + maxf(0.0, hump), 0.36 - k * 0.12), _fur(l["a"] if k in [2, 3, 4, 5] else l["b"]), Vector3(1.15, 1.05, 0.8), 20)
				for q in range(7):
					var ang := (q - 3) * 0.48
					var at := Vector3(sin(ang) * 0.14, 0.14 + maxf(0.0, hump) + cos(ang) * 0.13, 0.36 - k * 0.12)
					_tube(n, [at, at + Vector3(sin(ang) * 0.07, cos(ang) * 0.07, -0.02)], 0.016, 0.005, _fur(l["a"] if k in [2, 3, 4, 5] else l["b"]), 6)
			B.sphere(n, 0.12, Vector3(0, 0.19, 0.46), b, Vector3(1.05, 1, 0.9), 20)
			_eyes(n, Vector3(0.065, 0.22, 0.55), 0.04)
		"louse":
			for k in range(8):
				var s := 1.0 - pow(absf(k - 3.4) / 5.2, 2.0)
				B.sphere(n, 0.27 * s, Vector3(0, 0.10, 0.33 - k * 0.095), a if k % 2 == 0 else b, Vector3(1.05, 0.95, 0.40), 24)
			_eyes(n, Vector3(0.09, 0.16, 0.43), 0.036)
			_feelers(n, Vector3(0.06, 0.14, 0.45), Vector3(0.14, 0.03, 0.14), 0.013, a)
			_legs(n, 0.25, 0.07, [-0.25, -0.15, -0.05, 0.05, 0.15, 0.25], 0.016, a)

## Clear, glassy wings: [middle, length] for the pairs on one side.
static func _gauze(n: Node3D, root: Vector3, pairs: Array, hex: String, seen: float) -> void:
	var g := StandardMaterial3D.new()
	g.albedo_color = Color(Color(hex), seen)
	g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	g.roughness = 0.1
	g.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ws: Array = n.get_meta("wings", [])
	for sx in [-1.0, 1.0]:
		for k in range(pairs.size()):
			var piv := Node3D.new()
			piv.position = Vector3(root.x * sx, root.y, root.z - k * 0.10)
			n.add_child(piv)
			var to: Vector2 = pairs[k][0]
			var w := B.sphere(piv, 0.5, Vector3(to.x * 0.5 * sx, 0, to.y * 0.5), g, Vector3(to.length(), 0.02, to.length() * 0.30 * (1.6 if seen > 0.55 else 1.0)), 24)
			w.rotation.y = -atan2(to.y, to.x) * sx
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			ws.append([piv, sx, k * 1.4])
	n.set_meta("wings", ws)

static var _wings := {}
static func _butterfly(n: Node3D, l: Dictionary) -> void:
	if _wings.is_empty():
		_wings["fore"] = _wing([Vector2(0.02, 0.05), Vector2(0.20, 0.27), Vector2(0.44, 0.38), Vector2(0.52, 0.27), Vector2(0.45, 0.10), Vector2(0.34, -0.03), Vector2(0.10, -0.04)], 0.030)
		_wings["hind"] = _wing([Vector2(0.03, 0.02), Vector2(0.22, 0.02), Vector2(0.38, -0.08), Vector2(0.38, -0.24), Vector2(0.24, -0.36), Vector2(0.10, -0.28)], 0.030)
		_wings["tail"] = _wing([Vector2(0.03, 0.02), Vector2(0.22, 0.02), Vector2(0.38, -0.08), Vector2(0.36, -0.24), Vector2(0.33, -0.38), Vector2(0.36, -0.54), Vector2(0.29, -0.56), Vector2(0.24, -0.38), Vector2(0.10, -0.26)], 0.030)
	var rim := B.mat(l["rim"], 0.7)
	var ws := []
	var dots: Array = l["dots"]
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sx * 0.03, 0.10, 0)
		n.add_child(piv)
		ws.append([piv, sx, 0.0])
		var flip := Basis.from_scale(Vector3(sx, 1, 1))
		for w in [["fore", l["a"], Vector3(0, 0.008, 0)], ["tail" if l.has("tails") else "hind", l["b"], Vector3(0, -0.008, 0)]]:
			var back := B.mesh_inst(piv, _wings[w[0]], w[2], rim)
			back.basis = flip
			# the colour inside the rim, a touch fatter so it shows on both sides
			var mid := Vector3(0.28, 0, 0.14) if w[0] == "fore" else Vector3(0.22, 0, -0.14)
			var s := Vector3(0.80, 1.5, 0.78)
			var inner := B.mesh_inst(piv, _wings["fore" if w[0] == "fore" else "hind"], Vector3.ZERO, B.mat(w[1], 0.7))
			inner.transform = Transform3D(flip * Basis.from_scale(s), (mid - mid * s) * Vector3(sx, 1, 1) + w[2])
		var marks := []
		match int(l["eyes"]):
			0:
				marks = [[Vector2(0.33, 0.15), 0.030, 0], [Vector2(0.25, -0.16), 0.026, 0]]
			1:
				marks = [[Vector2(0.37, 0.25), 0.080, 0], [Vector2(0.37, 0.25), 0.050, 1], [Vector2(0.27, -0.18), 0.075, 0], [Vector2(0.27, -0.18), 0.047, 1]]
			2:
				marks = [[Vector2(0.33, 0.21), 0.050, 0], [Vector2(0.20, 0.11), 0.034, 0], [Vector2(0.26, -0.22), 0.055, 0], [Vector2(0.17, -0.20), 0.040, 1]]
		for k in range(marks.size()):
			var mk: Array = marks[k]
			B.sphere(piv, mk[1], Vector3(float(mk[0].x) * sx, 0.0, mk[0].y), B.mat(dots[mini(mk[2], dots.size() - 1)], 0.6), Vector3(1, 0.022 / float(mk[1]) + 0.05 * (k % 2), 1), 18)
	n.set_meta("wings", ws)
	var body := _fur(l.get("fur", "5a4440"))
	B.capsule(n, 0.042, 0.42, Vector3(0, 0.10, -0.08), body, Vector3(PI / 2.0, 0, 0))
	B.sphere(n, 0.066, Vector3(0, 0.11, 0.06), body, Vector3(1, 1, 1.5), 18)
	B.sphere(n, 0.058, Vector3(0, 0.12, 0.17), body, Vector3.ONE, 18)
	_eyes(n, Vector3(0.036, 0.13, 0.205), 0.024)
	_feelers(n, Vector3(0.022, 0.16, 0.20), Vector3(0.09, 0.10, 0.14), 0.007, B.mat("5a4440", 0.7))

# ------------------------------------------------------------------ out of the ground
static func _find(n: Node3D, id: String) -> void:
	match id:
		"ammonite":
			var stone := B.mat("c9a882", 0.75)
			var pale := B.mat("e6d0ac", 0.75)
			var cnt := 62
			for k in range(cnt):
				var u := float(k) / cnt
				var a := u * TAU * 2.6
				var r := 0.40 * pow(1.0 - u, 0.85)
				B.sphere(n, 0.018 + 0.125 * pow(1.0 - u, 0.9), Vector3(cos(a) * r, 0.5 + sin(a) * r, 0), stone if k % 2 else pale, Vector3(1, 1, 0.9), 14)
		"trilobite":
			var st := B.mat("8a7d78", 0.6)
			var st2 := B.mat("a89a90", 0.6)
			B.mesh_inst(n, B.round_box(Vector3(0.95, 1.0, 0.16), 0.08), Vector3(0, 0.5, -0.10), B.mat("d9c8a8", 0.95), Vector3(0, 0, 0.06))
			for k in range(9):
				var w := 0.33 - 0.022 * k - (0.03 if k == 0 else 0.0)
				for sx in [-1.0, 1.0]:
					_tube(n, [Vector3(0, 0.66 - k * 0.062, 0.06), Vector3(sx * w * 0.7, 0.65 - k * 0.062, 0.035), Vector3(sx * w, 0.60 - k * 0.062, -0.01)], 0.030, 0.016, st2 if k % 2 else st, 10)
				B.sphere(n, 0.066 - 0.003 * k, Vector3(0, 0.66 - k * 0.062, 0.05), st if k % 2 else st2, Vector3(1.1, 0.6, 0.9), 14)
			B.sphere(n, 0.27, Vector3(0, 0.75, 0.0), st, Vector3(1.15, 0.52, 0.34), 26)
			B.sphere(n, 0.10, Vector3(0, 0.78, 0.07), st2, Vector3(1, 1, 0.6), 18)
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.045, Vector3(sx * 0.15, 0.78, 0.075), B.mat("4a403e", 0.3), Vector3.ONE, 14)
		"dino_tooth":
			var iv := B.mat("f3e2bc", 0.3)
			_tube(n, [Vector3(-0.10, 0.22, 0), Vector3(-0.09, 0.45, 0), Vector3(-0.02, 0.66, 0), Vector3(0.10, 0.84, 0), Vector3(0.26, 0.98, 0)], 0.20, 0.025, iv, 24)
			B.sphere(n, 0.21, Vector3(-0.10, 0.16, 0), B.mat("a8845c", 0.85), Vector3(1.05, 0.75, 1.0), 22)
			for k in range(5):
				B.sphere(n, 0.05, Vector3(-0.10 + cos(k * 1.3) * 0.15, 0.24, sin(k * 1.3) * 0.15), B.mat("c9a878", 0.8), Vector3(0.7, 1.7, 0.7), 12)
		"amber":
			var g := StandardMaterial3D.new()
			g.albedo_color = Color("f6a93a8c")
			g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			g.roughness = 0.08
			g.emission_enabled = true
			g.emission = Color("c8660a")
			g.emission_energy_multiplier = 0.35
			B.mesh_inst(n, Nature.puff_mesh([[Vector3(0, 0, 0), 0.34], [Vector3(0.06, 0.20, 0), 0.20]], 36, 22, 0.0, 3, 0.3), Vector3(0, 0.42, 0), g)
			var dk := B.mat("3a2018", 0.6)
			B.sphere(n, 0.055, Vector3(0, 0.45, 0.02), dk, Vector3(0.8, 0.8, 1.6), 14)
			B.sphere(n, 0.038, Vector3(0, 0.46, 0.12), dk, Vector3.ONE, 12)
			for sx in [-1.0, 1.0]:
				B.sphere(n, 0.075, Vector3(sx * 0.08, 0.49, -0.02), B.mat("fbe3b8", 0.4), Vector3(1.1, 0.12, 0.6), 14)
				for z in [-0.05, 0.02, 0.09]:
					_tube(n, [Vector3(sx * 0.03, 0.43, z), Vector3(sx * 0.10, 0.37, z)], 0.008, 0.006, dk, 6)
		"geode":
			B.sphere(n, 0.44, Vector3(0, 0.46, -0.28), B.tmat("stone", "a8988a", 1.5, 0.95), Vector3(1.05, 1, 0.75), 32)
			B.cyl(n, 0.425, 0.455, 0.30, Vector3(0, 0.46, -0.10), B.tmat("stone", "a8988a", 1.5, 0.95), Vector3(PI / 2.0, 0, 0), 40)
			B.cyl(n, 0.415, 0.415, 0.03, Vector3(0, 0.46, 0.06), B.mat("f3ecf6", 0.4), Vector3(PI / 2.0, 0, 0), 40)
			B.cyl(n, 0.345, 0.345, 0.035, Vector3(0, 0.46, 0.063), B.mat("c9a4e8", 0.3), Vector3(PI / 2.0, 0, 0), 40)
			B.cyl(n, 0.28, 0.28, 0.04, Vector3(0, 0.46, 0.066), B.mat("6a4a98", 0.5), Vector3(PI / 2.0, 0, 0), 36)
			var cr := B.mat("a86fd8", 0.08, 0.1)
			var cr2 := B.mat("d3a8f2", 0.08, 0.1)
			for k in range(26):
				var a := k * 2.39996
				var r := 0.30 * sqrt((k + 0.5) / 26.0)
				var c := B.cyl(n, 0.0, 0.045, 0.10 + 0.05 * (k % 3), Vector3(cos(a) * r, 0.46 + sin(a) * r, 0.11), cr if k % 2 else cr2, Vector3.ZERO, 6)
				c.basis = Basis(Quaternion(Vector3.UP, Vector3(-cos(a) * r * 1.6, -sin(a) * r * 1.6, 1.0).normalized()))
		"old_coin":
			var sv := B.mat("e6ebef", 0.3, 0.2)
			var s2 := B.mat("b9c4cf", 0.4, 0.2)
			B.mesh_inst(n, B.round_cyl(0.42, 0.42, 0.09, 44), Vector3(0, 0.46, 0), sv, Vector3(PI / 2.0, 0, 0))
			B.cyl(n, 0.345, 0.345, 0.096, Vector3(0, 0.46, 0), s2, Vector3(PI / 2.0, 0, 0), 40)
			for k in range(20):
				var a := k * TAU / 20.0
				B.sphere(n, 0.019, Vector3(cos(a) * 0.382, 0.46 + sin(a) * 0.382, 0.045), s2, Vector3(1, 1, 0.5), 8)
			B.sphere(n, 0.15, Vector3(0.0, 0.48, 0.045), sv, Vector3(0.85, 1.1, 0.3), 22)
			B.sphere(n, 0.10, Vector3(-0.01, 0.30, 0.045), sv, Vector3(1.6, 0.7, 0.3), 18)
			for k in range(3):
				B.cyl(n, 0.0, 0.042, 0.12, Vector3(-0.08 + k * 0.08, 0.67, 0.05), sv, Vector3.ZERO, 8)
		"horseshoe":
			var ir := B.mat("9a98a6", 0.45, 0.2)
			var pts := []
			for k in range(15):
				var a := lerpf(-0.62, PI + 0.62, k / 14.0)
				pts.append(Vector3(cos(a) * 0.33, 0.50 - sin(a) * 0.36, 0))
			_tube(n, pts, 0.075, 0.075, ir, 14)
			for k in [1, 3, 5, 9, 11, 13]:
				B.sphere(n, 0.026, pts[k] + Vector3(0, 0, 0.068), B.mat("3f3a40", 0.6), Vector3(1, 1, 0.5), 10)
			for e in [pts[0], pts[14]]:
				B.sphere(n, 0.082, e, ir, Vector3(1.1, 1, 0.95), 16)
		"teapot":
			var ch := B.mat("fdf8ef", 0.2)
			var bl := B.mat("5f86c8", 0.3)
			B.sphere(n, 0.34, Vector3(0, 0.40, 0), ch, Vector3(1.05, 0.88, 1.05), 36)
			B.cyl(n, 0.20, 0.24, 0.07, Vector3(0, 0.10, 0), ch, Vector3.ZERO, 30)
			B.sphere(n, 0.21, Vector3(0, 0.66, 0), ch, Vector3(1, 0.42, 1), 28)
			B.cyl(n, 0.225, 0.225, 0.03, Vector3(0, 0.655, 0), bl, Vector3.ZERO, 32)
			B.sphere(n, 0.055, Vector3(0, 0.77, 0), bl, Vector3.ONE, 16)
			_tube(n, [Vector3(0.30, 0.32, 0), Vector3(0.44, 0.40, 0), Vector3(0.50, 0.53, 0), Vector3(0.60, 0.62, 0)], 0.085, 0.048, ch, 18)
			_tube(n, [Vector3(-0.28, 0.55, 0), Vector3(-0.46, 0.58, 0), Vector3(-0.54, 0.44, 0), Vector3(-0.46, 0.28, 0), Vector3(-0.30, 0.26, 0)], 0.035, 0.035, ch, 14)
			for f in [Vector3(-0.02, 0.42, 0.352), Vector3(0.16, 0.34, 0.318), Vector3(-0.17, 0.33, 0.318)]:
				for k in range(5):
					var a := k * TAU / 5.0
					B.sphere(n, 0.030, f + Vector3(cos(a) * 0.038, sin(a) * 0.038, -0.01), bl, Vector3(1, 1, 0.5), 10)
				B.sphere(n, 0.022, f, B.mat("f6c453", 0.5), Vector3(1, 1, 0.6), 10)
		"clay_pot":
			var cl := B.mat("cf8258", 0.85)
			var band := B.mat("fbe3c0", 0.85)
			B.sphere(n, 0.34, Vector3(0, 0.40, 0), cl, Vector3(1, 0.98, 1), 34)
			B.cyl(n, 0.17, 0.20, 0.14, Vector3(0, 0.10, 0), cl, Vector3.ZERO, 28)
			B.cyl(n, 0.235, 0.19, 0.18, Vector3(0, 0.76, 0), cl, Vector3.ZERO, 30)
			B.mesh_inst(n, B.round_cyl(0.265, 0.265, 0.06, 32), Vector3(0, 0.85, 0), cl)
			B.cyl(n, 0.19, 0.19, 0.064, Vector3(0, 0.852, 0), B.mat("6a4030", 1.0), Vector3.ZERO, 26)
			B.cyl(n, 0.343, 0.343, 0.035, Vector3(0, 0.42, 0), band, Vector3.ZERO, 36)
			for k in range(14):
				var a := k * TAU / 14.0
				B.sphere(n, 0.030, Vector3(sin(a) * 0.312, 0.53, cos(a) * 0.312), band, Vector3(1, 1, 1), 10)
			_tube(n, [Vector3(0.10, 0.70, 0.20), Vector3(0.05, 0.60, 0.285), Vector3(0.12, 0.50, 0.325), Vector3(0.06, 0.34, 0.338)], 0.010, 0.006, B.mat("7a4632", 1.0), 6)
		"gold_ring":
			var gd := B.mat("f8c84e", 0.2, 0.25)
			var tm := TorusMesh.new()
			tm.inner_radius = 0.235
			tm.outer_radius = 0.345
			tm.rings = 48
			B.mesh_inst(n, tm, Vector3(0, 0.38, 0), gd, Vector3(PI / 2.0, 0, 0))
			B.cyl(n, 0.13, 0.07, 0.10, Vector3(0, 0.74, 0), gd, Vector3.ZERO, 20)
			B.sphere(n, 0.13, Vector3(0, 0.83, 0), B.mat("e8546a", 0.05, 0.1), Vector3(1, 0.85, 1), 10)
			for k in range(6):
				var a := k * TAU / 6.0
				B.sphere(n, 0.030, Vector3(cos(a) * 0.125, 0.79, sin(a) * 0.125), gd, Vector3(0.8, 1.6, 0.8), 10)
		"iron_key":
			var ir := B.mat("a8948a", 0.5, 0.2)
			var k := Node3D.new()
			k.position = Vector3(0, 0.5, 0)
			k.rotation.z = -0.6
			n.add_child(k)
			_tube(k, [Vector3(0, -0.46, 0), Vector3(0, 0.22, 0)], 0.048, 0.048, ir, 14)
			for p in [Vector3(-0.12, 0.34, 0), Vector3(0.12, 0.34, 0), Vector3(0, 0.46, 0)]:
				var t := TorusMesh.new()
				t.inner_radius = 0.065
				t.outer_radius = 0.135
				B.mesh_inst(k, t, p, ir, Vector3(PI / 2.0, 0, 0))
			for y in [0.20, 0.12, -0.20]:
				B.mesh_inst(k, B.round_cyl(0.07, 0.07, 0.045, 18), Vector3(0, y, 0), ir)
			for b in [[-0.42, 0.20], [-0.31, 0.15]]:
				B.mesh_inst(k, B.round_box(Vector3(b[1], 0.07, 0.06), 0.02), Vector3(float(b[1]) * 0.5 + 0.02, b[0], 0), ir)
		"locket":
			var sv := B.mat("eef2f6", 0.2, 0.2)
			var gd := B.mat("f8c84e", 0.2, 0.25)
			for sx in [-1.0, 1.0]:
				var h := Node3D.new()
				h.position = Vector3(0, 0.36, 0)
				h.rotation.y = -sx * 0.45
				n.add_child(h)
				for q in [[0.0, sv, 1.0], [0.026, B.mat(["f7cfa8", "cfe5c0"][0 if sx < 0 else 1], 0.8), 0.78]]:
					var s: float = q[2]
					for p in [[Vector2(-0.11, 0.09), 0.145], [Vector2(0.11, 0.09), 0.145], [Vector2(0, -0.02), 0.155], [Vector2(0, -0.13), 0.10], [Vector2(0, -0.22), 0.045]]:
						B.sphere(h, float(p[1]) * s, Vector3(sx * 0.25 + float(p[0].x) * s, float(p[0].y) * s, q[0]), q[1], Vector3(1, 1, 0.22), 22)
				# somebody's portrait: a round face and a bun or a beard
				B.sphere(h, 0.062, Vector3(sx * 0.25, 0.03, 0.055), B.mat("f0c4a0", 0.8), Vector3(1, 1.1, 0.3), 16)
				B.sphere(h, 0.07, Vector3(sx * 0.25, 0.07, 0.05), B.mat("6a4634" if sx < 0 else "a06a3c", 0.9), Vector3(1, 0.7, 0.25), 16)
				B.sphere(h, 0.08, Vector3(sx * 0.25, -0.08, 0.048), B.mat("d9705a" if sx < 0 else "6f8fc0", 0.9), Vector3(1.1, 0.7, 0.25), 16)
			B.cyl(n, 0.022, 0.022, 0.28, Vector3(0, 0.38, 0), gd, Vector3.ZERO, 12)
			for k in range(17):
				var a := k / 16.0 * PI
				B.sphere(n, 0.022, Vector3(cos(a) * 0.30, 0.52 + sin(a) * 0.40, -0.02), gd if k % 2 else sv, Vector3.ONE, 10)

# ------------------------------------------------------------------ shells from the cove
## A coiled shell, grown the way real ones are: a tube that winds round and gets bigger by
## `grow` every turn. flat 0 coils like a nautilus; higher climbs to a point.
static func _coil(turns: float, grow: float, out: float, climb: float, fat: float, paint: Callable, tall: float = 1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nt := int(turns * 34.0)
	var ns := 22
	for i in range(nt + 1):
		var t := turns * i / nt
		var w := pow(grow, t - turns)
		var a := t * TAU
		for k in range(ns + 1):
			var s := k * TAU / ns
			var r := (out + cos(s) * fat) * w
			st.set_color(paint.call(t / turns, s / TAU, t))
			st.add_vertex(Vector3(cos(a) * r, (climb - (climb + sin(s) * fat * tall) * w), sin(a) * r))
	for i in range(nt):
		for k in range(ns):
			var a := i * (ns + 1) + k
			for q in [a, a + 1, a + ns + 1, a + 1, a + ns + 2, a + ns + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()

static func _glaze(rough: float = 0.28) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = rough
	m.rim_enabled = true
	m.rim = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## Half a fan-shaped shell, hinge at the bottom, its ribs fanning up, bulging towards +z.
static func _fan(size: float, bulge: float, spread: float, ribs: int, a: Color, b: Color) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := ribs * 8
	var nv := 26
	for i in range(nu + 1):
		var u := i / float(nu)
		var ang := (u - 0.5) * spread
		var rib := cos(u * ribs * TAU)
		var edge := cos(ang * PI / spread * 0.9)
		for j in range(nv + 1):
			var v := j / float(nv)
			var r := size * v * (0.72 + 0.28 * edge) * (1.0 + 0.018 * rib * v)
			var z := bulge * pow(sin(PI * clampf(v * 0.86 + 0.10, 0.0, 1.0)), 0.8) * pow(edge, 0.6) + 0.014 * rib * v
			var c := a.lerp(b, 0.5 + 0.5 * sin(v * 17.0))
			st.set_color(c.darkened(0.10 * (0.5 - 0.5 * rib)).lerp(Color("fffaf0"), 0.35 * (1.0 - v)))
			st.add_vertex(Vector3(sin(ang) * r, cos(ang) * r, z))
	for i in range(nu):
		for j in range(nv):
			var q0 := i * (nv + 1) + j
			for q in [q0, q0 + 1, q0 + nv + 1, q0 + 1, q0 + nv + 2, q0 + nv + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()

static func _shell(n: Node3D, id: String) -> void:
	match id:
		"cockle":
			var back := B.mesh_inst(n, _fan(0.74, 0.30, 2.9, 11, Color("f7dfc4"), Color("e0a982")), Vector3(0.10, 0.08, -0.16), _glaze(), Vector3(-0.35, -0.35, -0.22))
			back.scale = Vector3(1, 0.95, 1)
			B.mesh_inst(n, _fan(0.74, 0.34, 2.9, 11, Color("fdeed8"), Color("eeb994")), Vector3(-0.05, 0.05, 0.02), _glaze(), Vector3(-0.12, 0.15, 0.10))
		"scallop":
			B.mesh_inst(n, _fan(0.84, 0.22, 2.5, 9, Color("ffd2c0"), Color("ee8470")), Vector3(0, 0.06, 0), _glaze(), Vector3(-0.12, 0, 0))
			for sx in [-1.0, 1.0]:
				B.mesh_inst(n, B.round_box(Vector3(0.20, 0.15, 0.06), 0.028), Vector3(sx * 0.13, 0.13, 0.05), B.mat("f4a28c", 0.35), Vector3(0, 0, sx * 0.20))
		"periwinkle":
			var paint := func(_t: float, s: float, turn: float) -> Color:
				return Color("6f86a8").lerp(Color("f1e6d2"), smoothstep(0.2, 0.8, 0.5 + 0.5 * sin(s * 26.0))) if fmod(turn, 9.0) < 8.9 else Color("f1e6d2")
			var c := B.mesh_inst(n, _coil(4.5, 2.1, 0.25, 0.86, 0.27, paint), Vector3(0.02, 0.06, 0), _glaze(), Vector3(0.25, 0.9, -0.5))
			c.scale = Vector3.ONE * 1.05
			B.no_gi(c)
			_mouth(c, 0.25, 0.27, 4.5, 0.0, "5a3f34", 1.0)
		"conch":
			var paint := func(t: float, s: float, _turn: float) -> Color:
				return Color("fff0dc").lerp(Color("f2a07c"), smoothstep(0.35, 0.9, 0.5 + 0.5 * sin(s * 12.0 + t * 30.0)) * 0.8)
			var c := B.mesh_inst(n, _coil(5.0, 1.95, 0.20, 0.72, 0.27, paint, 1.35), Vector3(0.03, 0.12, 0), _glaze(), Vector3(0.1, 0.6, -0.62))
			# little horns round the shoulder, and a flaring pink lip
			for k in range(9):
				var t := 5.0 - k * 0.125
				var w := pow(1.95, t - 5.0)
				var a := t * TAU
				B.sphere(c, 0.075 * w, Vector3(cos(a) * 0.45 * w, 0.72 - 0.60 * w, sin(a) * 0.45 * w), B.mat("f6c9a4", 0.35), Vector3(1.0, 1.35, 1.0), 12)
			_mouth(c, 0.20, 0.27, 5.0, 0.0, "f4788a", 1.35)
			B.sphere(c, 0.11, Vector3(0.13, -0.30, 0.0), B.mat("fbe0c8", 0.35), Vector3(0.8, 2.3, 0.8), 18)
		"nautilus":
			var paint := func(t: float, s: float, turn: float) -> Color:
				var c := Color("fffaf0")
				var lit := smoothstep(0.1, 0.55, sin(turn * TAU * 5.0 + 0.5 * sin(s * TAU)))
				return c.lerp(Color("d9784a"), lit * smoothstep(1.0, 0.86, t) * 0.95)
			var c := B.mesh_inst(n, _coil(2.6, 3.1, 0.34, 0.0, 0.27, paint, 0.86), Vector3(-0.02, 0.40, 0), _glaze(0.16), Vector3(PI / 2.0, 0.0, 0.0))
			c.rotation = Vector3(PI / 2.0, -0.9, 0)
			_mouth(c, 0.34, 0.27, 2.6, 0.0, "f6d9c0", 0.86)
		"sea_glass":
			for q in [[Vector3(-0.20, 0.16, 0.02), "7fd0b4", Vector3(1.25, 0.72, 0.9), 0.3], [Vector3(0.24, 0.14, 0.10), "7fb6e6", Vector3(1.0, 0.66, 1.1), -0.6], [Vector3(0.04, 0.34, -0.14), "f3f6ea", Vector3(1.1, 0.7, 0.8), 0.9]]:
				var m := StandardMaterial3D.new()
				m.albedo_color = Color(Color(q[1]), 0.86)
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				m.roughness = 0.62
				m.emission_enabled = true
				m.emission = Color(q[1])
				m.emission_energy_multiplier = 0.18
				B.sphere(n, 0.24, q[0], m, q[2], 9).rotation = Vector3(0.1, q[3], 0.18)
		"sand_dollar":
			var g := Node3D.new()
			g.position = Vector3(0, 0.44, 0)
			g.rotation = Vector3(-0.15, 0, 0)
			n.add_child(g)
			B.sphere(g, 0.43, Vector3.ZERO, B.mat("f6ead6", 0.8), Vector3(1, 1, 0.20), 40)
			for k in range(5):
				var a := k * TAU / 5.0
				for sd in [-1.0, 1.0]:
					for j in range(6):
						var r := 0.07 + j * 0.036
						var off: float = sd * sin((j + 0.5) / 6.0 * PI) * 0.045
						var d := Vector3(sin(a) * r + cos(a) * off, cos(a) * r - sin(a) * off, 0)
						B.sphere(g, 0.014, d + Vector3(0, 0, 0.43 * 0.20 * sqrt(maxf(0.0, 1.0 - d.length_squared() / 0.185))), B.mat("c9a884", 0.9), Vector3(1, 1, 0.6), 8)
				var h := a + TAU / 10.0
				B.sphere(g, 0.030, Vector3(sin(h) * 0.30, cos(h) * 0.30, 0.060), B.mat("b8906a", 0.9), Vector3(0.7, 0.7, 0.3), 10)
		"cowrie":
			B.sphere(n, 0.34, Vector3(0, 0.30, 0), B.mat("f4dcb6", 0.12), Vector3(1.32, 0.84, 1.0), 40)
			B.sphere(n, 0.33, Vector3(0, 0.345, 0), B.mat("c98a52", 0.12), Vector3(1.29, 0.86, 0.985), 40)
			for k in range(34):
				var y := 1.0 - (k + 0.5) / 34.0 * 0.85
				var a := k * 2.39996
				var r := sqrt(1.0 - y * y)
				var d := Vector3(cos(a) * r, y, sin(a) * r)
				var at := Vector3(d.x * 1.29, d.y * 0.86, d.z * 0.985) * 0.33 + Vector3(0, 0.345, 0)
				var sp := B.sphere(n, 0.030 + 0.012 * (k % 3), at, B.mat("fbe9cc" if k % 4 else "7a4526", 0.12), Vector3(1, 0.14, 1), 12)
				sp.basis = Basis(Quaternion(Vector3.UP, Vector3(d.x / 1.22, d.y / 0.78, d.z / 0.9).normalized())) * Basis.from_scale(Vector3(1, 0.14, 1))

## Closes the open end of a coil with a smooth dark (or pink) hollow.
static func _mouth(c: Node3D, out: float, fat: float, turns: float, lift: float, hex: String, tall: float) -> void:
	var a := turns * TAU
	var d := Vector3(cos(a), 0, sin(a))
	var g := Node3D.new()
	g.position = d * out + Vector3(0, lift, 0)
	g.rotation.y = -a
	c.add_child(g)
	B.sphere(g, fat * 0.93, Vector3.ZERO, B.mat(hex, 0.35), Vector3(1.0, tall, 0.16), 26)
	var t := TorusMesh.new()
	t.inner_radius = fat * 0.90
	t.outer_radius = fat * 1.10
	t.rings = 34
	t.ring_segments = 10
	B.mesh_inst(g, t, Vector3.ZERO, B.mat("fff0e0", 0.3), Vector3(PI / 2.0, 0, 0)).scale = Vector3(1, 1, tall)

# ------------------------------------------------------------------ gems from the mine
## A cut stone with flat faces: profile is [radius, height] from the bottom up.
static func cut(profile: Array, sides: int, twist: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var at := func(j: int, k: int) -> Vector3:
		var a := (k + twist * j) * TAU / sides
		return Vector3(cos(a) * float(profile[j][0]), float(profile[j][1]), sin(a) * float(profile[j][0]))
	for j in range(profile.size() - 1):
		for k in range(sides):
			var p: Array = [at.call(j, k), at.call(j, k + 1), at.call(j + 1, k), at.call(j + 1, k + 1)]
			for tri in [[p[0], p[2], p[1]], [p[1], p[2], p[3]]]:
				var nm: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0])
				if nm.length() < 0.000001:
					continue
				nm = nm.normalized()
				var mid: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
				if nm.dot(Vector3(mid.x, 0, mid.z)) + nm.y * (mid.y - float(profile[profile.size() / 2][1])) < 0.0:
					nm = -nm
				st.set_normal(nm)
				# each face catches the light its own way, as in a drawing of a jewel
				var lum := 0.52 + 0.38 * fposmod(sin(k * 12.9898 + j * 78.233 + sides) * 43758.5, 1.0) + 0.14 * nm.y + 0.10 * nm.z
				st.set_color(Color(lum, lum, lum))
				for v in tri:
					st.add_vertex(v)
	return st.commit()

static func gem_mat(hex: String, glow: float = 0.06) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(hex)
	m.roughness = 0.14
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(hex).lightened(0.15)
	m.emission_energy_multiplier = glow
	m.rim_enabled = true
	m.rim = 0.3
	return m

const GEM_COL := {"quartz": "cfe6f2", "citrine": "ffb52a", "turquoise": "38c8c0", "amethyst": "a765e6", "rose_quartz": "ff8fb4", "emerald": "2fc277", "ruby": "f0344f", "star_sapphire": "3f63ea"}

## One six-sided crystal with a pointed tip, standing at `at` and leaning along `lean`.
static func crystal(p: Node3D, at: Vector3, r: float, h: float, lean: Vector3, m: Material) -> MeshInstance3D:
	var c := B.mesh_inst(p, cut([[r * 0.82, 0.0], [r, h * 0.30], [r * 0.94, h * 0.74], [0.0, h]], 6), at, m)
	c.basis = Basis(Quaternion(Vector3.UP, (Vector3.UP + lean).normalized())) * Basis(Vector3.UP, at.x * 9.0 + at.z * 5.0)
	return c

static func _gem(n: Node3D, id: String) -> void:
	var m := gem_mat(GEM_COL[id])
	var m2 := gem_mat(Color(GEM_COL[id]).lightened(0.22).to_html(false))
	match id:
		"quartz":
			crystal(n, Vector3(0, 0, 0), 0.19, 0.95, Vector3(0.05, 0, 0), m)
			crystal(n, Vector3(0.20, 0, 0.06), 0.13, 0.60, Vector3(0.38, 0, 0.1), m2)
			crystal(n, Vector3(-0.20, 0, 0.05), 0.14, 0.66, Vector3(-0.32, 0, 0.1), m2)
			crystal(n, Vector3(0.04, 0, 0.20), 0.10, 0.36, Vector3(0.0, 0, 0.5), m)
		"citrine":
			crystal(n, Vector3(-0.08, 0, 0), 0.25, 0.80, Vector3(-0.14, 0, 0), m)
			crystal(n, Vector3(0.22, 0, 0.05), 0.20, 0.58, Vector3(0.30, 0, 0.05), m2)
			crystal(n, Vector3(0.03, 0, 0.23), 0.13, 0.34, Vector3(0.05, 0, 0.5), m)
		"turquoise":
			B.sphere(n, 0.40, Vector3(0, 0.34, 0), B.mat(GEM_COL[id], 0.25), Vector3(1.12, 0.84, 0.90), 40)
			var vein := B.mat("7a5236", 0.7)
			for q in [[0.2, 0.9, 0.35], [0.9, -0.5, 0.5], [-0.75, 0.55, 0.6], [1.5, 0.3, -0.2]]:
				var pts := []
				for k in range(9):
					var a := float(q[0]) + k * 0.16
					var y := float(q[1]) * 0.6 + float(q[2]) * sin(k * 0.55) * 0.5
					var d := Vector3(sin(a) * 0.9, y, cos(a) * 0.9).normalized()
					pts.append(Vector3(d.x * 1.12, d.y * 0.84, d.z * 0.90) * 0.397 + Vector3(0, 0.34, 0))
				_tube(n, pts, 0.014, 0.008, vein, 6)
		"amethyst":
			B.sphere(n, 0.40, Vector3(0, 0.10, 0), B.tmat("stone", "9a8fa6", 1.5, 0.95), Vector3(1.1, 0.5, 0.9), 26)
			for k in range(13):
				var a := k * 2.39996
				var r := 0.075 * sqrt(float(k)) * 1.35
				crystal(n, Vector3(cos(a) * r, 0.20 - r * 0.25, sin(a) * r * 0.85), 0.095, 0.60 - r * 0.95, Vector3(cos(a) * r, 0, sin(a) * r) * 1.9, m if k % 3 else m2)
		"rose_quartz":
			B.mesh_inst(n, cut([[0.0, 0.02], [0.30, 0.06], [0.42, 0.30], [0.36, 0.56], [0.18, 0.76], [0.0, 0.80]], 7, 0.5), Vector3.ZERO, m, Vector3(0.1, 0.4, 0.12))
			B.mesh_inst(n, cut([[0.0, 0.0], [0.15, 0.04], [0.19, 0.16], [0.10, 0.30], [0.0, 0.32]], 6, 0.5), Vector3(0.36, 0, 0.20), m2)
		"emerald":
			var g := B.mesh_inst(n, cut([[0.0, -0.20], [0.26, -0.10], [0.44, 0.0], [0.44, 0.06], [0.33, 0.14], [0.27, 0.17], [0.0, 0.171]], 8, 0.0), Vector3(0, 0.46, 0), m, Vector3(PI / 2.0 - 0.15, 0, 0))
			g.basis = Basis(Vector3.RIGHT, PI / 2.0 - 0.15) * Basis.from_scale(Vector3(0.86, 1, 1.05)) * Basis(Vector3.UP, PI / 8.0)
		"ruby":
			B.mesh_inst(n, cut([[0.0, -0.40], [0.43, 0.0], [0.43, 0.04], [0.33, 0.14], [0.22, 0.20], [0.0, 0.201]], 10, 0.5), Vector3(0, 0.50, 0), m, Vector3(0.45, 0.2, 0))
		"star_sapphire":
			B.sphere(n, 0.42, Vector3(0, 0.42, -0.02), m, Vector3(1, 1, 0.62), 40)
			var g := Node3D.new()
			g.position = Vector3(0, 0.42, -0.02)
			n.add_child(g)
			var w := StandardMaterial3D.new()
			w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			w.albedo_color = Color("eaf2ff")
			for k in range(6):
				var a := k * TAU / 6.0 + 0.2
				var pts := []
				for j in range(7):
					var r := j * 0.050
					pts.append(Vector3(cos(a) * r, sin(a) * r, 0.62 * sqrt(0.42 * 0.42 - r * r) + 0.002))
				_tube(g, pts, 0.014, 0.002, w, 6)
