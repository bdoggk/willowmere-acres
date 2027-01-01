class_name Ornaments
extends RefCounted
## Draws the garden pieces. Each piece in data/garden.json has a function of the same name here,
## built round its own middle, standing on the ground and facing +z. garden.gd places them.

var g: Node3D                  # the piece being built
var a := ""                    # its colours
var b := ""
var cols: Array = []
var glows: Array = []          # [light, how bright after dark]
var ticking: Array = []        # moving parts: [node, what, number]
var lit: StandardMaterial3D    # bulbs and lamp glass; garden.gd turns it up at dusk
var leafy: ShaderMaterial
var tinted := {}

func _init() -> void:
	lit = StandardMaterial3D.new()
	lit.albedo_color = Color("fff1c8")
	lit.emission_enabled = true
	lit.emission = Color("ffc56e")
	lit.emission_energy_multiplier = 0.0

func make(id: String, c: Array) -> Node3D:
	g = Node3D.new()
	cols = c
	a = c[0] if c.size() > 0 else "fdf6e6"
	b = c[1] if c.size() > 1 else a
	glows = []
	ticking = []
	if has_method("_" + id):
		call("_" + id)
	return g

# ---------------------------------------------------------------- helpers
func _box(size: Vector3, pos: Vector3, hex: String, rot: Vector3 = Vector3.ZERO, rad: float = 0.03, rough: float = 0.75) -> MeshInstance3D:
	return B.mesh_inst(g, B.round_box(size, minf(rad, minf(size.x, minf(size.y, size.z)) * 0.48)), pos, B.mat(hex, rough), rot)

func _cyl(top: float, foot: float, h: float, pos: Vector3, hex: String, rot: Vector3 = Vector3.ZERO, seg: int = 18, rough: float = 0.75) -> MeshInstance3D:
	return B.mesh_inst(g, B.round_cyl(top, foot, h, seg), pos, B.mat(hex, rough), rot)

func _ball(r: float, pos: Vector3, hex: String, scl: Vector3 = Vector3.ONE, rough: float = 0.75, seg: int = 18) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = seg
	s.rings = maxi(6, seg / 2)
	var mi := B.mesh_inst(g, s, pos, B.mat(hex, rough))
	mi.scale = scl
	return mi

func _hoop(r: float, thick: float, pos: Vector3, hex: String, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = 28
	t.ring_segments = 10
	return B.mesh_inst(g, t, pos, B.mat(hex, 0.6), rot)

func _sub(pos: Vector3, what: String = "", n: float = 0.0, rot: Vector3 = Vector3.ZERO) -> Node3D:
	var s := Node3D.new()
	s.position = pos
	s.rotation = rot
	g.add_child(s)
	if what != "":
		ticking.append([s, what, n])
		s.set_meta("live", true)      # moves by itself, so it isn't melted into the rest
	return s

## Builds inside a child for a moment: do(node, func).
func _inside(n: Node3D, f: Callable) -> void:
	var was := g
	g = n
	f.call()
	g = was

func _posts(xs: Array, z: float, h: float, hex: String, r: float = 0.06) -> void:
	for x in xs:
		_cyl(r, r * 1.15, h, Vector3(x, h * 0.5, z), hex)
		_ball(r * 1.6, Vector3(x, h + r, z), hex)

## Trimmed green: a leafy shape, white on top in winter.
func _green(lumps: Array, hex: String, count: int = 60, size: float = 0.24) -> void:
	var key := str(lumps) + str(count)
	if not tinted.has(key):
		tinted[key] = Nature.leafy(Nature.puff_mesh(lumps, 16, 9, 0.02, 7, 0.12), count, size, 9)
	var mkey := "m" + hex
	if not tinted.has(mkey):
		var mt: ShaderMaterial = Nature.puff_mat("puffleaf_a", 0.002, 1.2)
		mt.set_shader_parameter("tint", Color(hex))
		tinted[mkey] = mt
	var mi := B.mesh_inst(g, tinted[key], Vector3.ZERO, tinted[mkey])
	mi.set_meta("live", true)
	for l in lumps:
		_snow(l[0] + Vector3(0, float(l[1]) * 0.78, 0), float(l[1]) * 0.8)

## A cap of snow, only there in winter.
func _snow(pos: Vector3, r: float, flat: float = 0.35) -> void:
	var s := _ball(r, pos, "f4f7fb", Vector3(1, flat, 1), 0.8, 14)
	s.add_to_group("snowcap")
	s.visible = Nature._winter()
	s.set_meta("live", true)

## Snow lying along a sloping roof.
func _drift(size: Vector3, pos: Vector3, lean: float, across: bool = false) -> void:
	var s := _box(size, pos, "f4f7fb", Vector3(0, 0, lean) if across else Vector3(lean, 0, 0), 0.05, 0.8)
	s.add_to_group("snowcap")
	s.visible = Nature._winter()
	s.set_meta("live", true)

func _flowers(pos: Vector3, r: float, n: int, h: float, kind: String = "round") -> void:
	Nature.wild(g, pos, r, n, h, kind, cols)
	_snow(pos + Vector3(0, 0.02, 0), r * 1.05, 0.3)

func _light(pos: Vector3, reach: float, bright: float, hex: String = "ffc983") -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(hex)
	l.omni_range = reach
	l.omni_attenuation = 1.3
	l.position = pos
	l.light_energy = 0.0
	l.visible = false
	g.add_child(l)
	glows.append([l, bright])

func _bulb(r: float, pos: Vector3, scl: Vector3 = Vector3.ONE) -> void:
	var m := _ball(r, pos, "fff1c8", scl)
	m.material_override = lit
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _dark(hex: String, by: float = 0.15) -> String:
	return Color(hex).darkened(by).to_html(false)

func _ring_stones(r: float, n: int, s: float, pos: Vector3 = Vector3.ZERO, squash: float = 1.0) -> void:
	for k in range(n):
		var t := k * TAU / n
		_ball(s * (1.0 + 0.12 * sin(k * 2.7)), pos + Vector3(cos(t) * r, s * 0.45, sin(t) * r * squash), "c9c2b4" if k % 3 else "b8ae9e", Vector3(1.15, 0.8, 1.0), 0.95, 12)

func _water(r: float, pos: Vector3, squash: float = 1.0) -> void:
	var w := B.cyl(g, r, r, 0.03, pos, B.mat("8fd0e4", 0.06), Vector3.ZERO, 34)
	w.scale.z = squash
	for q in [[0.72, "a9dff0"], [0.42, "c2ebf6"]]:
		var h := _hoop(r * float(q[0]), 0.012, pos + Vector3(0, 0.012, 0), q[1])
		h.scale = Vector3(1, 0.25, squash)

# ---------------------------------------------------------------- somewhere to sit
func _gbench() -> void:
	for k in range(4):
		_box(Vector3(1.95, 0.06, 0.12), Vector3(0, 0.5, -0.2 + k * 0.145), a)
	for k in range(3):
		_box(Vector3(1.95, 0.12, 0.05), Vector3(0, 0.66 + k * 0.16, -0.3 - k * 0.035), a, Vector3(-0.2, 0, 0))
	for sx in [-0.9, 0.9]:
		_box(Vector3(0.09, 0.5, 0.09), Vector3(sx, 0.25, 0.22), _dark(a))
		_box(Vector3(0.09, 1.02, 0.09), Vector3(sx, 0.51, -0.32), _dark(a), Vector3(-0.1, 0, 0))
		_box(Vector3(0.1, 0.06, 0.62), Vector3(sx, 0.74, -0.03), a)
	_box(Vector3(0.42, 0.36, 0.16), Vector3(-0.58, 0.74, -0.14), b, Vector3(-0.25, 0.15, 0.1), 0.075, 0.95)

func _deckchair() -> void:
	for sx in [-0.38, 0.38]:
		_box(Vector3(0.05, 1.35, 0.06), Vector3(sx, 0.48, -0.08), "d9a875", Vector3(-0.85, 0, 0))
		_box(Vector3(0.05, 1.0, 0.06), Vector3(sx * 0.9, 0.36, 0.02), "c4925e", Vector3(0.8, 0, 0))
	for k in range(9):      # a striped sling with a dip in it
		var t := k / 8.0
		var y := lerpf(0.36, 0.94, t) - sin(t * PI) * 0.17
		_box(Vector3(0.7, 0.022, 0.17), Vector3(0, y, lerpf(0.42, -0.5, t)), a if k % 2 == 0 else b, Vector3(lerpf(-0.25, 1.05, t), 0, 0), 0.01, 0.95)
	_box(Vector3(0.52, 0.2, 0.1), Vector3(0, 0.93, -0.42), b, Vector3(-0.6, 0, 0), 0.05, 0.95)

func _hammock() -> void:
	_posts([-1.5, 1.5], 0.0, 1.35, "c4925e", 0.075)
	var s := _sub(Vector3(0, 1.2, 0), "sway")
	_inside(s, func():
		for k in range(13):
			var t := (k - 6) / 6.0
			var x := t * 1.05
			var y := -0.68 + t * t * 0.42
			var w := 0.92 - t * t * 0.32
			_box(Vector3(0.2, 0.03, w), Vector3(x, y, 0), a if k % 2 == 0 else b, Vector3(0, 0, t * 0.68), 0.014, 0.95)
		_box(Vector3(0.34, 0.15, 0.55), Vector3(-0.72, -0.4, 0), "fdf6e6", Vector3(0, 0, -0.45), 0.07, 0.95)
		for sx in [-1.0, 1.0]:
			for z in [-0.26, -0.09, 0.09, 0.26]:
				var from := Vector3(sx * 1.12, -0.2, z)
				var to := Vector3(sx * 1.48, 0.0, 0)
				var v := to - from
				var r := _cyl(0.01, 0.01, v.length(), (from + to) * 0.5, "f0e2c4", Vector3.ZERO, 6)
				r.basis = Basis(Quaternion(Vector3.UP, v.normalized())))

func _gswing() -> void:
	for sx in [-1.15, 1.15]:
		for sz in [-1.0, 1.0]:
			_cyl(0.05, 0.065, 2.35, Vector3(sx, 1.13, sz * 0.3), a, Vector3(-sz * 0.26, 0, 0))
		_box(Vector3(0.07, 0.07, 0.75), Vector3(sx, 0.75, 0), a)
		_ball(0.1, Vector3(sx, 2.27, 0), a)
	_cyl(0.055, 0.055, 2.35, Vector3(0, 2.24, 0), a, Vector3(0, 0, PI / 2.0))
	var s := _sub(Vector3(0, 2.24, 0), "swing")
	_inside(s, func():
		for sx in [-0.33, 0.33]:
			_cyl(0.014, 0.014, 1.7, Vector3(sx, -0.85, 0), "f0e2c4", Vector3.ZERO, 8)
		_box(Vector3(0.86, 0.06, 0.34), Vector3(0, -1.7, 0), "d9a875"))
	for k in range(9):
		_ball(0.055, Vector3(-1.05 + k * 0.26, 2.3 + 0.02 * sin(k * 2.0), 0.02 * cos(k * 3.0)), ["ff9fb4", "fff6e8", "ffd84f"][k % 3], Vector3(1, 0.8, 1), 0.7, 12)
		_ball(0.05, Vector3(-0.92 + k * 0.26, 2.28, 0.03), "6fae52", Vector3(1.2, 0.6, 1), 0.8, 10)

func _parasol(at: Vector3, r: float, h: float) -> void:
	_cyl(0.035, 0.035, h, at + Vector3(0, h * 0.5, 0), "fdf6e6")
	for k in range(8):
		var t := (k + 0.5) * TAU / 8.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(4):
			for j in range(3):
				var q: Array[Vector3] = []
				for v in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
					var f: float = v[0] / 4.0
					var an: float = t + (v[1] / 3.0 - 0.5) * TAU / 8.0
					q.append(Vector3(cos(an) * f * r, 0.5 * (1.0 - f * f) + 0.02 * cos((v[1] / 3.0 - 0.5) * TAU) * f, sin(an) * f * r))
				for ix in [0, 1, 2, 0, 2, 3]:
					st.set_normal(Vector3(q[ix].x * 0.7, 1.0, q[ix].z * 0.7).normalized())
					st.add_vertex(q[ix])
		var mt := B.mat(a if k % 2 == 0 else b, 0.9).duplicate() as StandardMaterial3D
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		B.mesh_inst(g, st.commit(), at + Vector3(0, h - 0.48, 0), mt)
		_ball(0.05, at + Vector3(cos(t) * r * 0.99, h - 0.5, sin(t) * r * 0.99), b if k % 2 == 0 else a, Vector3.ONE, 0.9, 10)
	_ball(0.07, at + Vector3(0, h + 0.05, 0), "f3cf7c")

func _gtable() -> void:
	_cyl(0.09, 0.3, 0.1, Vector3(0, 0.05, 0), "fdf6e6")
	_cyl(0.62, 0.62, 0.06, Vector3(0, 0.76, 0), "fdf6e6", Vector3.ZERO, 32)
	_cyl(0.05, 0.05, 0.75, Vector3(0, 0.38, 0), "fdf6e6")
	_parasol(Vector3.ZERO, 1.25, 2.45)
	for s in [-1.0, 1.0]:
		_cyl(0.24, 0.24, 0.07, Vector3(s * 0.8, 0.47, 0.1), a, Vector3.ZERO, 24, 0.95)
		for k in range(3):
			var t := k * TAU / 3.0
			_cyl(0.024, 0.02, 0.46, Vector3(s * 0.8 + cos(t) * 0.15, 0.23, 0.1 + sin(t) * 0.15), "d9a875", Vector3(sin(t) * 0.14, 0, -cos(t) * 0.14), 8)
		_cyl(0.05, 0.04, 0.14, Vector3(s * 0.27, 0.86, 0.18), "ffd9a0" if s > 0 else "ffb4b0", Vector3.ZERO, 14, 0.15)
	_ball(0.11, Vector3(0.05, 0.86, -0.28), "ffe07a", Vector3(1, 0.85, 1), 0.4)

func _gazebo() -> void:
	_cyl(2.05, 2.1, 0.12, Vector3(0, 0.06, 0), "d9b489", Vector3.ZERO, 8).rotation.y = PI / 8.0
	for sx in [-1.75, 1.75]:
		for sz in [-1.75, 1.75]:
			_cyl(0.08, 0.1, 2.5, Vector3(sx, 1.3, sz), a)
			_ball(0.13, Vector3(sx, 0.16, sz), a, Vector3(1, 0.6, 1))
	for y in [2.5, 0.75]:
		for q in [[Vector3(0, y, -1.75), 0.0], [Vector3(-1.75, y, 0), PI / 2.0], [Vector3(1.75, y, 0), PI / 2.0], [Vector3(0, y, 1.75), 0.0]]:
			if y < 1.0 and (q[0].z > 1.0 or q[0].x > 1.0):
				continue
			_box(Vector3(3.5, 0.12, 0.1), q[0], a, Vector3(0, q[1], 0))
			if y < 1.0:
				_box(Vector3(3.5, 0.08, 0.08), q[0] - Vector3(0, 0.55, 0), a, Vector3(0, q[1], 0))
				for k in range(11):
					var along := Vector3(-1.5 + k * 0.3, -0.28, 0).rotated(Vector3.UP, q[1])
					_cyl(0.022, 0.022, 0.5, q[0] + along, a, Vector3.ZERO, 8)
	# a pointed roof in four soft slopes, with scallops along the eaves
	var roof := CylinderMesh.new()
	roof.top_radius = 0.05
	roof.bottom_radius = 3.0
	roof.height = 1.3
	roof.radial_segments = 4
	roof.rings = 1
	B.mesh_inst(g, roof, Vector3(0, 3.2, 0), B.mat(b if a == "fdf6e6" else _dark(a, 0.12), 0.8), Vector3(0, PI / 4.0, 0))
	for side in range(4):
		var t := side * PI / 2.0
		for k in range(12):
			_ball(0.17, Vector3(-1.93 + k * 0.351, 2.56, 2.08).rotated(Vector3.UP, t), a if k % 2 else (b if a == "fdf6e6" else _dark(a, 0.12)), Vector3(1, 0.75, 0.35 if side % 2 == 0 else 1.0) if side % 2 == 0 else Vector3(0.35, 0.75, 1), 0.8, 12)
	_ball(0.16, Vector3(0, 3.92, 0), "f3cf7c", Vector3.ONE, 0.4)
	# a bench along the back with cushions, and a lantern
	_box(Vector3(3.1, 0.08, 0.5), Vector3(0, 0.55, -1.42), "d9a875")
	for sx in [-1.3, 0.0, 1.3]:
		_box(Vector3(0.1, 0.45, 0.4), Vector3(sx, 0.3, -1.42), "c4925e")
	for k in range(3):
		_box(Vector3(0.9, 0.13, 0.46), Vector3(-0.98 + k * 0.98, 0.64, -1.4), ["e8968a", "fbeed2", "a9c9bd"][k], Vector3.ZERO, 0.06, 0.95)
	_cyl(0.012, 0.012, 0.5, Vector3(0, 2.75, 0), "7a6a5a", Vector3.ZERO, 6)
	_bulb(0.15, Vector3(0, 2.42, 0), Vector3(1, 1.15, 1))
	_hoop(0.14, 0.02, Vector3(0, 2.55, 0), "e2b855")
	_light(Vector3(0, 2.2, 0), 6.5, 1.8)

# ---------------------------------------------------------------- light
func _lamp() -> void:
	_cyl(0.13, 0.19, 0.12, Vector3(0, 0.06, 0), a)
	_cyl(0.045, 0.06, 1.75, Vector3(0, 0.95, 0), a)
	_ball(0.085, Vector3(0, 1.1, 0), a, Vector3(1, 0.7, 1))
	_cyl(0.13, 0.08, 0.06, Vector3(0, 1.83, 0), a)
	_bulb(0.145, Vector3(0, 1.99, 0), Vector3(1, 1.1, 1))
	_cyl(0.05, 0.2, 0.13, Vector3(0, 2.18, 0), a)
	_ball(0.045, Vector3(0, 2.28, 0), "e2b855")
	_snow(Vector3(0, 2.22, 0), 0.14, 0.5)
	_light(Vector3(0, 1.95, 0), 6.0, 1.9)

func _strings() -> void:
	_posts([-1.85, 1.85], 0.0, 2.3, a, 0.055)
	var last := Vector3(-1.85, 2.3, 0)
	for k in range(1, 15):
		var t := k / 14.0
		var p := Vector3(lerpf(-1.85, 1.85, t), 2.3 - sin(t * PI) * 0.42, 0)
		var v := p - last
		var w := _cyl(0.009, 0.009, v.length(), (p + last) * 0.5, "7a6a5a", Vector3.ZERO, 6)
		w.basis = Basis(Quaternion(Vector3.UP, v.normalized()))
		last = p
		if k < 14:
			_cyl(0.022, 0.022, 0.04, p - Vector3(0, 0.03, 0), "5a5048", Vector3.ZERO, 8)
			var m := _ball(0.055, p - Vector3(0, 0.095, 0), "ffffff", Vector3(1, 1.2, 1), 0.3, 12)
			m.material_override = _glass(["ff8f8a", "ffd36a", "8fd0a4", "8fb8f0"][k % 4] if b == "mix" else b)
	_light(Vector3(0, 1.9, 0), 5.0, 1.3)

## Coloured bulbs: they glow all the time, softly.
func _glass(hex: String) -> StandardMaterial3D:
	if not tinted.has("g" + hex):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(hex)
		m.emission_enabled = true
		m.emission = Color(hex)
		m.emission_energy_multiplier = 1.1
		tinted["g" + hex] = m
	return tinted["g" + hex]

func _firepit() -> void:
	_cyl(0.74, 0.78, 0.05, Vector3(0, 0.025, 0), "8a7a6a", Vector3.ZERO, 26, 0.95)
	for k in range(11):
		var t := k * TAU / 11.0
		_box(Vector3(0.34, 0.26, 0.22), Vector3(cos(t) * 0.6, 0.15, sin(t) * 0.6), a if k % 2 else b, Vector3(0, PI / 2.0 - t, 0.03 * sin(k)), 0.08, 0.95)
	for k in range(4):
		_cyl(0.055, 0.06, 0.62, Vector3(cos(k * 1.57) * 0.13, 0.25, sin(k * 1.57) * 0.13), "8a5a3c", Vector3(0.95 * sin(k * 1.57 + 0.2), 0, -0.95 * cos(k * 1.57 + 0.2)), 12)
	var f := _sub(Vector3(0, 0.22, 0), "flame")
	_inside(f, func():
		for q in [[0.22, 0.62, "ff8a3c"], [0.15, 0.46, "ffb84a"], [0.085, 0.3, "fff0a8"]]:
			var tip := B.mesh_inst(g, B.cyl_mesh(0.0, float(q[0]) * 0.93, float(q[1]) * 0.85, 18), Vector3(0, float(q[1]) * 0.78, 0), _glass(q[2]))
			tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var c := B.mesh_inst(g, B.sph_mesh(q[0], float(q[0]) * 2.0, 18), Vector3(0, float(q[1]) * 0.3, 0), _glass(q[2]))
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k in range(4):
			var c := B.mesh_inst(g, B.sph_mesh(0.09, 0.32, 14), Vector3(cos(k * 1.6) * 0.14, 0.13, sin(k * 1.6) * 0.14), _glass("ff9d42"))
			c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_light(Vector3(0, 0.8, 0), 6.5, 2.4, "ff9d52")

# ---------------------------------------------------------------- growing things
func _roundbed() -> void:
	_cyl(0.68, 0.72, 0.16, Vector3(0, 0.08, 0), "7a5a42", Vector3.ZERO, 28, 1.0)
	_ring_stones(0.7, 17, 0.11)
	Nature.wild(g, Vector3(0, 0.14, 0), 0.6, 26, 0.38, "round", cols)
	Nature.wild(g, Vector3(0, 0.14, 0), 0.26, 8, 0.6, "tulip", cols)
	_snow(Vector3(0, 0.13, 0), 0.68, 0.2)

func _longbed() -> void:
	_box(Vector3(2.3, 0.18, 0.68), Vector3(0, 0.07, 0), "7a5a42", Vector3.ZERO, 0.08, 1.0)
	for sz in [-0.35, 0.35]:
		_box(Vector3(2.4, 0.2, 0.07), Vector3(0, 0.1, sz), "d9b083")
	for sx in [-1.17, 1.17]:
		_box(Vector3(0.07, 0.2, 0.72), Vector3(sx, 0.1, 0), "d9b083")
	for k in range(4):
		Nature.wild(g, Vector3(-0.84 + k * 0.56, 0.16, -0.12), 0.24, 7, 0.52, "tulip", [cols[k % cols.size()], cols[(k + 1) % cols.size()]])
		Nature.wild(g, Vector3(-0.84 + k * 0.56, 0.16, 0.14), 0.26, 9, 0.3, "daisy" if k % 2 else "round", [cols[(k + 2) % cols.size()], cols[(k + 3) % cols.size()]])
		_snow(Vector3(-0.84 + k * 0.56, 0.16, 0), 0.32, 0.22)

func _barrel() -> void:
	_cyl(0.37, 0.42, 0.3, Vector3(0, 0.4, 0), "c4925e", Vector3.ZERO, 24)
	_cyl(0.42, 0.34, 0.32, Vector3(0, 0.16, 0), "c4925e", Vector3.ZERO, 24)
	for y in [0.14, 0.45]:
		_hoop(0.385 if y < 0.3 else 0.4, 0.018, Vector3(0, y, 0), "8a8f98")
	_cyl(0.35, 0.35, 0.03, Vector3(0, 0.545, 0), "6a4e3a", Vector3.ZERO, 22, 1.0)
	_flowers(Vector3(0, 0.54, 0), 0.32, 16, 0.34)
	for k in range(5):
		var t := k * TAU / 5.0
		_ball(0.09, Vector3(cos(t) * 0.36, 0.55, sin(t) * 0.36), "6fae52", Vector3(1.1, 0.7, 1.1), 0.8, 12)

func _barrow() -> void:
	_box(Vector3(0.72, 0.3, 0.95), Vector3(0, 0.5, 0.05), "7fb0a4", Vector3(0.06, 0, 0), 0.08)
	_box(Vector3(0.6, 0.05, 0.82), Vector3(0, 0.64, 0.05), "6a4e3a", Vector3(0.06, 0, 0), 0.02, 1.0)
	for sx in [-0.3, 0.3]:
		_cyl(0.03, 0.03, 1.65, Vector3(sx, 0.42, -0.05), "c4925e", Vector3(PI / 2.0 + 0.14, 0, 0), 10)
		_cyl(0.028, 0.028, 0.4, Vector3(sx, 0.2, -0.35), "c4925e", Vector3(0.1, 0, 0), 10)
		_ball(0.045, Vector3(sx, 0.54, -0.86), "e8705e", Vector3(1, 1, 1.8))
	_cyl(0.22, 0.22, 0.09, Vector3(0, 0.22, 0.68), "e8705e", Vector3(0, 0, PI / 2.0), 22)
	_cyl(0.07, 0.07, 0.12, Vector3(0, 0.22, 0.68), "fdf6e6", Vector3(0, 0, PI / 2.0), 14)
	_flowers(Vector3(0, 0.62, -0.15), 0.27, 10, 0.34)
	_flowers(Vector3(0, 0.62, 0.25), 0.27, 10, 0.28, "daisy")

func _hedge() -> void:
	var l := []
	for k in range(5):
		for y in [0.3, 0.72]:
			l.append([Vector3(-0.76 + k * 0.38, y, 0), 0.36])
	_green(l, a, 150, 0.22)

func _topball() -> void:
	_cyl(0.34, 0.24, 0.42, Vector3(0, 0.21, 0), a, Vector3.ZERO, 26)
	_cyl(0.38, 0.38, 0.09, Vector3(0, 0.42, 0), a, Vector3.ZERO, 26)
	_cyl(0.32, 0.32, 0.02, Vector3(0, 0.465, 0), "6a4e3a", Vector3.ZERO, 22, 1.0)
	_cyl(0.045, 0.055, 0.7, Vector3(0, 0.8, 0), "a8784e")
	_green([[Vector3(0, 1.38, 0), 0.42]], b, 60, 0.22)

func _topbunny() -> void:
	_cyl(0.5, 0.52, 0.1, Vector3(0, 0.05, 0), "7a5a42", Vector3.ZERO, 26, 1.0)
	_green([[Vector3(0, 0.45, -0.05), 0.42], [Vector3(0, 0.98, 0.08), 0.3], [Vector3(0, 0.55, 0.04), 0.27],
		[Vector3(-0.24, 0.16, 0.26), 0.15], [Vector3(0.24, 0.16, 0.26), 0.15], [Vector3(0, 0.4, -0.45), 0.14]], a, 110, 0.17)
	# long ears, one of them flopping over
	for q in [[Vector3(-0.15, 1.45, 0.05), 0.24, 2.9], [Vector3(0.14, 1.36, 0.05), -0.2, 2.0], [Vector3(0.29, 1.5, 0.07), -1.45, 1.7]]:
		_ball(0.11, q[0], a, Vector3(1, q[2], 0.6), 0.9).rotation.z = q[1]
		_ball(0.065, q[0] + Vector3(0, 0, 0.035), "ffb9c8", Vector3(1, float(q[2]) * 1.25, 0.6), 0.9).rotation.z = q[1]
	_ball(0.045, Vector3(0, 0.99, 0.41), "ff9fb4", Vector3.ONE, 0.5, 12)
	for sx in [-0.12, 0.12]:
		_ball(0.04, Vector3(sx, 1.08, 0.36), "4a3630", Vector3.ONE, 0.3, 12)
	_hoop(0.27, 0.05, Vector3(0, 0.77, 0.05), "e8705e", Vector3(0.12, 0, 0))
	_ball(0.085, Vector3(0, 0.74, 0.35), "e8705e", Vector3(1.7, 0.9, 0.6), 0.9, 12)

func _rosearch() -> void:
	for sz in [-0.28, 0.28]:
		for sx in [-1.0, 1.0]:
			_cyl(0.045, 0.05, 1.75, Vector3(sx, 0.87, sz), a, Vector3.ZERO, 12)
		var last := Vector3(-1.0, 1.72, sz)
		for k in range(1, 11):
			var t := k * PI / 10.0
			var p := Vector3(-cos(t), 1.72 + sin(t) * 0.82, sz)
			var c := _cyl(0.045, 0.045, (p - last).length() + 0.03, (p + last) * 0.5, a, Vector3.ZERO, 10)
			c.basis = Basis(Quaternion(Vector3.UP, (p - last).normalized()))
			last = p
	for k in range(5):
		for sx in [-1.0, 1.0]:
			_box(Vector3(0.05, 0.05, 0.6), Vector3(sx, 0.25 + k * 0.33, 0), a)
	for k in range(1, 8):
		var t := k * PI / 8.0
		_box(Vector3(0.05, 0.05, 0.6), Vector3(-cos(t), 1.72 + sin(t) * 0.82, 0), a)
	# leaves and roses climbing up and over
	var l := []
	for k in range(17):
		var t := (k - 4) / 8.0 * PI
		var p := Vector3(-1.0 if k < 4 else 1.0, 0.25 + (k if k < 4 else 16 - k) * 0.42, 0) if k < 4 or k > 12 else Vector3(-cos(t), 1.72 + sin(t) * 0.82, 0)
		p += Vector3(0.04 * sin(k * 2.0), 0.03 * cos(k * 3.0), 0.12 * sin(k * 1.7))
		l.append(p)
		_ball(0.17, p, "6fae52" if k % 2 else "5da23f", Vector3(1, 0.9, 1.4), 0.85, 12)
		_snow(p + Vector3(0, 0.12, 0), 0.15, 0.4)
		Nature.roses(g, p, 0.17, 6, 0.062, [b, cols[2 % cols.size()], b])

func _picket() -> void:
	for k in range(7):
		var x := -0.86 + k * 0.287
		_box(Vector3(0.15, 0.8, 0.05), Vector3(x, 0.42, 0.03), a, Vector3.ZERO, 0.024)
		_cyl(0.075, 0.075, 0.05, Vector3(x, 0.82, 0.03), a, Vector3(PI / 2.0, 0, 0), 14)
		_snow(Vector3(x, 0.89, 0.03), 0.075, 0.5)
	for y in [0.3, 0.64]:
		_box(Vector3(2.0, 0.08, 0.05), Vector3(0, y, -0.02), a)

# ---------------------------------------------------------------- underfoot
func _stones() -> void:
	for q in [[-0.12, -0.92, 0.27], [0.16, -0.3, 0.29], [-0.14, 0.32, 0.28], [0.12, 0.92, 0.27]]:
		var s := _cyl(float(q[2]) * 1.03, float(q[2]) * 1.1, 0.06, Vector3(q[0], 0.02, q[1]), a if q[0] > 0 else b, Vector3(0, q[1] * 3.0, 0), 11, 0.95)
		s.scale = Vector3(1.15, 1, 0.95)

func _paving() -> void:
	_box(Vector3(2.0, 0.04, 2.0), Vector3(0, 0.0, 0), _dark(b, 0.2), Vector3.ZERO, 0.015, 1.0)
	for q in [[-0.66, -0.66, 0.62, 0.62], [0.33, -0.66, 1.28, 0.62], [-0.33, 0.0, 1.28, 0.62], [0.66, 0.0, 0.62, 0.62], [-0.66, 0.66, 0.62, 0.62], [0.33, 0.66, 1.28, 0.62]]:
		_box(Vector3(q[2], 0.05, q[3]), Vector3(q[0], 0.02, q[1]), a if absf(q[0]) > 0.5 else Color(a).lerp(Color(b), 0.4).to_html(false), Vector3.ZERO, 0.02, 0.95)

func _decking() -> void:
	_box(Vector3(1.98, 0.03, 1.98), Vector3(0, 0.0, 0), _dark(a, 0.45), Vector3.ZERO, 0.01, 1.0)
	for k in range(8):
		_box(Vector3(0.232, 0.06, 2.0), Vector3(-0.875 + k * 0.25, 0.02, 0), a if k % 2 else _dark(a, 0.06), Vector3.ZERO, 0.018, 0.8)

func _blanket() -> void:
	for i in range(7):
		for j in range(6):
			_box(Vector3(0.3, 0.03, 0.3), Vector3(-0.9 + i * 0.3, 0.015, -0.75 + j * 0.3), a if (i + j) % 2 == 0 else b, Vector3.ZERO, 0.004, 0.95)
	var bk := _sub(Vector3(-0.5, 0.03, -0.35), "", 0.0, Vector3(0, 0.4, 0))
	_inside(bk, func():
		_box(Vector3(0.56, 0.26, 0.38), Vector3(0, 0.14, 0), "d9a45c", Vector3.ZERO, 0.06, 0.9)
		_box(Vector3(0.6, 0.07, 0.42), Vector3(0, 0.29, 0), "c4893f", Vector3.ZERO, 0.03, 0.9)
		_hoop(0.24, 0.018, Vector3(0, 0.33, 0), "c4893f", Vector3(PI / 2.0, 0, 0)))
	_cyl(0.17, 0.13, 0.025, Vector3(0.35, 0.045, 0.15), "fdf6e6", Vector3.ZERO, 22, 0.3)
	for k in range(3):
		_box(Vector3(0.15, 0.07, 0.11), Vector3(0.3 + k * 0.05, 0.09 + 0.03 * k, 0.13 + (k % 2) * 0.05), "f6dba6", Vector3(0, k * 0.7, 0), 0.02, 0.9)
	_cyl(0.045, 0.06, 0.2, Vector3(0.05, 0.12, 0.45), "e8968a", Vector3.ZERO, 16, 0.2)
	_ball(0.06, Vector3(0.65, 0.08, -0.35), "e2503c", Vector3.ONE, 0.35)
	_ball(0.06, Vector3(0.75, 0.08, -0.25), "8cc152", Vector3.ONE, 0.35)

# ---------------------------------------------------------------- water
func _fountain() -> void:
	_cyl(1.24, 1.28, 0.34, Vector3(0, 0.17, 0), a, Vector3.ZERO, 38, 0.9)
	_hoop(1.2, 0.09, Vector3(0, 0.36, 0), b)
	_water(1.12, Vector3(0, 0.345, 0))
	_cyl(0.13, 0.2, 0.75, Vector3(0, 0.6, 0), a, Vector3.ZERO, 20, 0.9)
	_cyl(0.6, 0.2, 0.16, Vector3(0, 0.96, 0), a, Vector3.ZERO, 30, 0.9)
	_hoop(0.57, 0.04, Vector3(0, 1.04, 0), b)
	_water(0.53, Vector3(0, 1.03, 0))
	_cyl(0.07, 0.1, 0.35, Vector3(0, 1.18, 0), a, Vector3.ZERO, 16, 0.9)
	_ball(0.12, Vector3(0, 1.4, 0), b, Vector3(1, 0.8, 1), 0.9)
	for k in range(24):
		var d := _sub(Vector3.ZERO, "drop", k)
		_inside(d, func(): _ball(0.034, Vector3.ZERO, "c8eef8", Vector3.ONE, 0.05, 8))

func _well() -> void:
	for y in range(3):
		for k in range(11):
			var t := (k + 0.5 * (y % 2)) * TAU / 11.0
			_box(Vector3(0.4, 0.24, 0.22), Vector3(cos(t) * 0.64, 0.13 + y * 0.235, sin(t) * 0.64), a if (k + y) % 3 else _dark(a, 0.1), Vector3(0, PI / 2.0 - t, 0), 0.07, 0.95)
	_cyl(0.55, 0.55, 0.02, Vector3(0, 0.52, 0), "5a8fa8", Vector3.ZERO, 26, 0.05)
	for sx in [-0.66, 0.66]:
		_cyl(0.055, 0.06, 1.3, Vector3(sx, 1.35, 0), "b98458")
	_cyl(0.06, 0.06, 1.35, Vector3(0, 1.55, 0), "b98458", Vector3(0, 0, PI / 2.0))
	_cyl(0.1, 0.1, 0.34, Vector3(0, 1.55, 0), "f0e2c4", Vector3(0, 0, PI / 2.0))
	_cyl(0.01, 0.01, 0.5, Vector3(0, 1.28, 0.08), "f0e2c4", Vector3.ZERO, 6)
	_cyl(0.14, 0.11, 0.2, Vector3(0, 0.98, 0.08), "c4925e", Vector3.ZERO, 18)
	_hoop(0.135, 0.014, Vector3(0, 1.05, 0.08), "8a8f98")
	for s in [-1.0, 1.0]:
		for k in range(4):
			for x in range(5):
				_cyl(0.17, 0.17, 0.05, Vector3(-0.66 + x * 0.33 + (0.08 if k % 2 else -0.08), 2.36 - k * 0.12, s * (0.1 + k * 0.17)), b if (k + x) % 3 else _dark(b, 0.08), Vector3(s * 0.62, 0, 0), 14)
		_box(Vector3(1.65, 0.05, 0.86), Vector3(0, 2.13, s * 0.36), "d9b489", Vector3(s * 0.62, 0, 0), 0.02)
		_drift(Vector3(1.6, 0.1, 0.8), Vector3(0, 2.13 + 0.1 * cos(0.62), s * (0.36 + 0.1 * sin(0.62))), s * 0.62)
	_cyl(0.05, 0.05, 1.7, Vector3(0, 2.42, 0), "fdf6e6", Vector3(0, 0, PI / 2.0), 12)

func _lilypool() -> void:
	_ring_stones(1.12, 22, 0.15, Vector3.ZERO, 0.75)
	_water(1.05, Vector3(0, 0.07, 0), 0.75)
	for q in [[-0.4, 0.25, 0.2], [-0.12, 0.42, 0.14], [0.42, -0.22, 0.22], [0.55, 0.18, 0.13], [-0.55, -0.2, 0.15]]:
		_cyl(q[2], q[2], 0.018, Vector3(q[0], 0.098, q[1]), "7fbf5a", Vector3.ZERO, 20, 0.6)
	for q in [Vector3(-0.42, 0.13, 0.27), Vector3(0.56, 0.12, 0.18)]:
		for k in range(7):
			var t := k * TAU / 7.0
			_ball(0.05, q + Vector3(cos(t) * 0.05, 0.015, sin(t) * 0.05), "ffc4d4", Vector3(1, 1.2, 0.6), 0.6, 10).rotation.y = -t
		_ball(0.032, q + Vector3(0, 0.03, 0), "ffd84f", Vector3.ONE, 0.6, 10)
	for k in range(5):
		_cyl(0.012, 0.014, 0.7 + 0.1 * (k % 3), Vector3(-0.85 + 0.07 * k, 0.38, -0.55 + 0.05 * (k % 2)), "6fae52", Vector3(0.05 * k, 0, 0.1 - k * 0.05), 6)
		if k % 2 == 0:
			_ball(0.035, Vector3(-0.85 + 0.07 * k, 0.74, -0.53), "8a5a3c", Vector3(1, 2.6, 1), 0.9, 10)
	var f := _sub(Vector3(0.42, 0.11, -0.22), "frog", 0.0, Vector3(0, 0.5, 0))
	_inside(f, func():
		_ball(0.085, Vector3(0, 0.06, 0), "8ccf5e", Vector3(1, 0.8, 1.1), 0.6)
		_ball(0.06, Vector3(0, 0.05, 0.045), "eaf6c4", Vector3(1, 0.7, 0.8), 0.6, 12)
		for sx in [-1.0, 1.0]:
			_ball(0.032, Vector3(sx * 0.042, 0.13, 0.035), "8ccf5e", Vector3.ONE, 0.6, 12)
			_ball(0.018, Vector3(sx * 0.044, 0.137, 0.058), "2b1a16", Vector3.ONE, 0.2, 10)
			_ball(0.045, Vector3(sx * 0.085, 0.035, -0.02), "7cbf50", Vector3(0.7, 0.7, 1.3), 0.6, 12))

func _bird(at: Vector3, hex: String, bib: String, turn: float, n: float) -> void:
	var s := _sub(at, "bird", n, Vector3(0, turn, 0))
	_inside(s, func():
		_ball(0.075, Vector3(0, 0.08, 0), hex, Vector3(0.95, 0.95, 1.15), 0.85, 14)
		_ball(0.06, Vector3(0, 0.07, 0.03), bib, Vector3(0.95, 0.95, 0.95), 0.85, 14)
		_ball(0.055, Vector3(0, 0.155, 0.04), hex, Vector3.ONE, 0.85, 14)
		_ball(0.038, Vector3(0, 0.1, -0.095), hex, Vector3(0.6, 0.3, 1.5), 0.85, 10)
		_cyl(0.0, 0.013, 0.035, Vector3(0, 0.152, 0.105), "f0953c", Vector3(PI / 2.0, 0, 0), 8)
		for sx in [-1.0, 1.0]:
			_ball(0.01, Vector3(sx * 0.032, 0.168, 0.08), "2b1a16", Vector3.ONE, 0.2, 8)
			_ball(0.045, Vector3(sx * 0.066, 0.085, -0.02), _dark(hex), Vector3(0.35, 0.7, 1.3), 0.85, 10))

func _sbath() -> void:
	_cyl(0.3, 0.36, 0.1, Vector3(0, 0.05, 0), b, Vector3.ZERO, 22, 0.95)
	_cyl(0.11, 0.17, 0.72, Vector3(0, 0.45, 0), a, Vector3.ZERO, 18, 0.95)
	_cyl(0.44, 0.17, 0.16, Vector3(0, 0.88, 0), a, Vector3.ZERO, 28, 0.95)
	_hoop(0.41, 0.045, Vector3(0, 0.96, 0), b)
	_water(0.38, Vector3(0, 0.955, 0))
	_bird(Vector3(0.4, 0.99, 0.02), "7fb0d8", "fdf3e4", -1.4, 0.0)
	_bird(Vector3(-0.3, 0.99, 0.28), "e89a70", "fdf3e4", 2.2, 1.7)

func _birdtable() -> void:
	_cyl(0.045, 0.06, 1.2, Vector3(0, 0.6, 0), a)
	for t in [0.0, PI / 2.0]:
		_box(Vector3(0.62, 0.07, 0.08), Vector3(0, 0.05, 0), a, Vector3(0, t, 0))
	_box(Vector3(0.68, 0.05, 0.56), Vector3(0, 1.22, 0), a)
	for sz in [-0.28, 0.28]:
		_box(Vector3(0.7, 0.09, 0.035), Vector3(0, 1.26, sz), a)
	for sx in [-0.28, 0.28]:
		_cyl(0.02, 0.02, 0.46, Vector3(sx, 1.47, 0), a, Vector3.ZERO, 8)
	for s in [-1.0, 1.0]:
		_box(Vector3(0.78, 0.045, 0.44), Vector3(0, 1.76, s * 0.17), b, Vector3(s * 0.65, 0, 0))
	_snow(Vector3(0, 1.86, 0), 0.3, 0.2)
	for k in range(12):
		_ball(0.014, Vector3(cos(k * 2.4) * 0.03 * sqrt(k), 1.255, sin(k * 2.4) * 0.03 * sqrt(k)), "f3cf7c" if k % 2 else "8a5a3c", Vector3.ONE, 0.8, 6)
	_bird(Vector3(0.17, 1.245, 0.1), "f3cf6a", "fdf6e6", -0.9, 0.6)
	_bird(Vector3(-0.2, 1.245, -0.05), "a8805c", "ee8a5c", 0.8, 2.4)

# ---------------------------------------------------------------- characters
func _kennel() -> void:
	_box(Vector3(1.2, 0.9, 1.35), Vector3(0, 0.5, 0), a, Vector3.ZERO, 0.04)
	for k in range(4):
		_box(Vector3(1.22, 0.02, 1.37), Vector3(0, 0.22 + k * 0.2, 0), _dark(a, 0.1), Vector3.ZERO, 0.008)
	_cyl(0.3, 0.3, 0.04, Vector3(0, 0.5, 0.675), "5a4038", Vector3(PI / 2.0, 0, 0), 26, 0.95)
	_box(Vector3(0.6, 0.45, 0.04), Vector3(0, 0.28, 0.675), "5a4038", Vector3.ZERO, 0.015, 0.95)
	_hoop(0.31, 0.035, Vector3(0, 0.5, 0.69), b, Vector3(PI / 2.0, 0, 0))
	_box(Vector3(0.68, 0.3, 0.06), Vector3(0, 0.2, 0.69), a, Vector3.ZERO, 0.02)
	# the gable, a soft roof either side, and a name over the door
	for k in range(5):
		_box(Vector3(1.15 - k * 0.23, 0.13, 1.32), Vector3(0, 0.98 + k * 0.1, 0), a, Vector3.ZERO, 0.03)
	for s in [-1.0, 1.0]:
		_box(Vector3(1.0, 0.09, 1.65), Vector3(s * 0.37, 1.23, 0), b, Vector3(0, 0, -s * 0.72), 0.04)
		_drift(Vector3(0.9, 0.1, 1.55), Vector3(s * (0.37 + 0.07 * sin(0.72)), 1.23 + 0.07 * cos(0.72), 0), -s * 0.72, true)
	_cyl(0.06, 0.06, 1.7, Vector3(0, 1.57, 0), _dark(b), Vector3(PI / 2.0, 0, 0), 14)
	_box(Vector3(0.52, 0.17, 0.05), Vector3(0, 0.98, 0.72), "fdf6e6", Vector3.ZERO, 0.02)
	var l := Label3D.new()
	l.text = "My den"
	l.font = B.font("Fredoka", 600)
	l.font_size = 60
	l.pixel_size = 0.0021
	l.modulate = Color("8a5636")
	l.outline_size = 0
	l.position = Vector3(0, 0.98, 0.752)
	g.add_child(l)
	_cyl(0.17, 0.2, 0.09, Vector3(0.45, 0.045, 0.95 - 0.2), "8fb8d8", Vector3.ZERO, 20, 0.4)
	_ball(0.07, Vector3(-0.42, 0.07, 0.76), "f3cf7c", Vector3.ONE, 0.8, 14)

func _gnome() -> void:
	_cyl(0.21, 0.23, 0.05, Vector3(0, 0.025, 0), "8cc152", Vector3.ZERO, 20, 1.0)
	for sx in [-0.08, 0.08]:
		_ball(0.075, Vector3(sx, 0.08, 0.05), "6a4632", Vector3(0.9, 0.7, 1.4), 0.6, 14)
	_ball(0.17, Vector3(0, 0.26, 0), b, Vector3(1, 1.15, 0.95))
	_hoop(0.155, 0.022, Vector3(0, 0.22, 0), "6a4632")
	_box(Vector3(0.06, 0.05, 0.03), Vector3(0, 0.22, 0.165), "f3cf7c", Vector3.ZERO, 0.01, 0.4)
	_ball(0.13, Vector3(0, 0.47, 0.01), "f6cda8")
	_ball(0.12, Vector3(0, 0.39, 0.075), "fffaf0", Vector3(1.05, 1.1, 0.7), 0.95)
	_ball(0.07, Vector3(0, 0.3, 0.12), "fffaf0", Vector3(1, 1.2, 0.7), 0.95, 14)
	_ball(0.034, Vector3(0, 0.48, 0.145), "f0a48a", Vector3.ONE, 0.7, 12)
	for sx in [-1.0, 1.0]:
		_ball(0.016, Vector3(sx * 0.05, 0.515, 0.122), "2b1a16", Vector3.ONE, 0.2, 10)
		_ball(0.022, Vector3(sx * 0.085, 0.475, 0.1), "f7b3aa", Vector3(1, 0.7, 0.5), 0.9, 10)
		_cyl(0.045, 0.05, 0.2, Vector3(sx * 0.18, 0.28, 0.05), b, Vector3(-0.5, 0, sx * 0.4), 12)
		_ball(0.045, Vector3(sx * 0.21, 0.2, 0.11), "f6cda8", Vector3.ONE, 0.75, 12)
	_cyl(0.02, 0.15, 0.34, Vector3(0, 0.7, -0.01), a, Vector3(-0.08, 0, 0.06), 22, 0.9)
	_hoop(0.135, 0.03, Vector3(0, 0.555, 0.0), a)
	_cyl(0.012, 0.012, 0.5, Vector3(0.23, 0.27, 0.14), "b98458", Vector3.ZERO, 8)
	_ball(0.05, Vector3(0.23, 0.53, 0.14), "ffd84f", Vector3.ONE, 0.5, 12)

func _flamingo() -> void:
	for sx in [-0.05, 0.05]:
		_cyl(0.012, 0.012, 0.55, Vector3(sx, 0.27, 0), "e0924a", Vector3.ZERO, 8)
	_ball(0.16, Vector3(0, 0.64, -0.02), a, Vector3(0.85, 0.85, 1.35))
	_ball(0.1, Vector3(0, 0.7, -0.23), b, Vector3(0.7, 0.7, 1.2), 0.8, 14)
	for sx in [-1.0, 1.0]:
		_ball(0.11, Vector3(sx * 0.115, 0.66, -0.05), b, Vector3(0.4, 0.75, 1.35), 0.8, 14)
	var pts := [Vector3(0, 0.7, 0.14), Vector3(0, 0.79, 0.24), Vector3(0, 0.89, 0.26), Vector3(0, 0.98, 0.21), Vector3(0, 1.05, 0.18)]
	for k in range(4):
		var v: Vector3 = pts[k + 1] - pts[k]
		var c := _cyl(0.04, 0.045, v.length() + 0.04, (pts[k] + pts[k + 1]) * 0.5, a, Vector3.ZERO, 12)
		c.basis = Basis(Quaternion(Vector3.UP, v.normalized()))
	_ball(0.072, Vector3(0, 1.08, 0.21), a, Vector3(0.9, 0.95, 1.1), 0.75, 14)
	_ball(0.035, Vector3(0, 1.06, 0.295), "fff6e8", Vector3(0.8, 0.8, 1.2), 0.6, 10)
	_ball(0.028, Vector3(0, 1.03, 0.33), "4a3630", Vector3(0.8, 1.1, 0.9), 0.5, 10)
	for sx in [-1.0, 1.0]:
		_ball(0.012, Vector3(sx * 0.055, 1.1, 0.24), "2b1a16", Vector3.ONE, 0.2, 8)

func _scare() -> void:
	_cyl(0.045, 0.05, 1.5, Vector3(0, 0.75, 0), "b98458")
	_cyl(0.035, 0.035, 1.0, Vector3(0, 1.12, 0), "b98458", Vector3(0, 0, PI / 2.0), 10)
	_ball(0.23, Vector3(0, 0.98, 0), a, Vector3(1, 1.2, 0.75), 0.95)
	for sx in [-1.0, 1.0]:
		_cyl(0.09, 0.075, 0.4, Vector3(sx * 0.28, 1.12, 0), a, Vector3(0, 0, PI / 2.0 - sx * 0.08), 14, 0.95)
		for k in range(4):
			_cyl(0.012, 0.004, 0.15, Vector3(sx * 0.53, 1.12 + 0.025 * (k - 1.5), 0.02 * (k % 2)), "f3cf7c", Vector3(0, 0, sx * -PI / 2.0 + 0.15 * (k - 1.5)), 6)
	_box(Vector3(0.42, 0.24, 0.32), Vector3(0, 0.66, 0), _dark(a, 0.3), Vector3.ZERO, 0.09, 0.95)
	_box(Vector3(0.12, 0.12, 0.02), Vector3(0.09, 0.98, 0.175), b, Vector3(-0.1, 0.35, 0.2), 0.008, 0.95)
	_hoop(0.13, 0.04, Vector3(0, 1.26, 0), b)
	_ball(0.19, Vector3(0, 1.45, 0), "f0d9a4", Vector3(1, 0.95, 0.95), 0.95)
	for sx in [-1.0, 1.0]:
		_ball(0.024, Vector3(sx * 0.07, 1.48, 0.172), "4a3630", Vector3.ONE, 0.3, 10)
		_ball(0.035, Vector3(sx * 0.115, 1.42, 0.15), "f0a48a", Vector3(1, 0.7, 0.4), 0.9, 10)
	_cyl(0.0, 0.03, 0.09, Vector3(0, 1.44, 0.21), "f0953c", Vector3(PI / 2.0, 0, 0), 10)
	for k in range(5):
		_ball(0.01, Vector3(-0.05 + k * 0.025, 1.375 - (0.012 if k in [1, 2, 3] else 0.0), 0.172), "4a3630", Vector3.ONE, 0.5, 6)
	_cyl(0.32, 0.33, 0.035, Vector3(0, 1.58, 0), "e8c272", Vector3(-0.08, 0, 0.06), 26, 0.95)
	_cyl(0.14, 0.19, 0.2, Vector3(0, 1.68, -0.01), "e8c272", Vector3(-0.08, 0, 0.06), 22, 0.95)
	_hoop(0.185, 0.022, Vector3(0, 1.61, 0), b)

# ---------------------------------------------------------------- things that turn
func _pinwheel() -> void:
	_cyl(0.02, 0.022, 1.15, Vector3(0, 0.57, 0), "fdf6e6", Vector3.ZERO, 10)
	var s := _sub(Vector3(0, 1.15, 0.05), "spin", 2.4)
	_inside(s, func():
		for k in range(6):
			var t := k * TAU / 6.0
			_ball(0.12, Vector3(cos(t) * 0.14, sin(t) * 0.14, 0), a if k % 2 else b, Vector3(1.0, 0.55, 0.16), 0.5, 14).rotation.z = t + 0.45
		_ball(0.035, Vector3(0, 0, 0.03), "e2b855", Vector3.ONE, 0.4, 10))

func _windmill() -> void:
	_cyl(0.6, 0.64, 0.14, Vector3(0, 0.07, 0), "c9c2b4", Vector3.ZERO, 26, 0.95)
	_cyl(0.32, 0.52, 1.5, Vector3(0, 0.86, 0), a, Vector3.ZERO, 26)
	for y in [0.5, 1.0]:
		_hoop(0.46 - y * 0.12 + 0.03, 0.025, Vector3(0, y, 0), b)
	var roof := "e8705e" if a == "fdf6e6" else b
	_cyl(0.03, 0.42, 0.42, Vector3(0, 1.8, 0), roof, Vector3.ZERO, 26)
	_ball(0.06, Vector3(0, 2.03, 0), "f3cf7c", Vector3.ONE, 0.4)
	_box(Vector3(0.28, 0.42, 0.06), Vector3(0, 0.36, 0.5), "8a5a3c", Vector3(-0.13, 0, 0))
	_cyl(0.1, 0.1, 0.05, Vector3(0, 1.0, 0.41), "a9dff0", Vector3(PI / 2.0 - 0.13, 0, 0), 18, 0.2)
	_cyl(0.04, 0.04, 0.24, Vector3(0, 1.52, 0.42), "8a5a3c", Vector3(PI / 2.0, 0, 0), 12)
	var s := _sub(Vector3(0, 1.52, 0.54), "spin", 0.8)
	_inside(s, func():
		_ball(0.075, Vector3.ZERO, "f3cf7c", Vector3(1, 1, 0.7), 0.5, 14)
		for k in range(4):
			var arm := Node3D.new()
			arm.rotation.z = k * PI / 2.0 + 0.4
			g.add_child(arm)
			_inside(arm, func():
				_box(Vector3(0.045, 0.85, 0.03), Vector3(0, 0.45, 0), "b98458", Vector3.ZERO, 0.012)
				_box(Vector3(0.22, 0.58, 0.02), Vector3(0.11, 0.55, 0.0), "fffaf0", Vector3(0, 0.15, 0), 0.009, 0.95)
				for q in range(3):
					_box(Vector3(0.22, 0.022, 0.03), Vector3(0.11, 0.34 + q * 0.2, 0.004), "d9a875", Vector3(0, 0.15, 0), 0.008)))

func _sundial() -> void:
	_cyl(0.34, 0.38, 0.1, Vector3(0, 0.05, 0), b, Vector3.ZERO, 24, 0.95)
	_cyl(0.13, 0.2, 0.72, Vector3(0, 0.44, 0), a, Vector3.ZERO, 18, 0.95)
	_cyl(0.36, 0.3, 0.09, Vector3(0, 0.85, 0), a, Vector3.ZERO, 28, 0.95)
	_cyl(0.3, 0.3, 0.02, Vector3(0, 0.9, 0), "e2b855", Vector3.ZERO, 28, 0.4)
	for k in range(12):
		var t := k * TAU / 12.0
		_box(Vector3(0.02 if k % 3 else 0.035, 0.012, 0.055), Vector3(sin(t) * 0.24, 0.912, cos(t) * 0.24), "7a5a3c", Vector3(0, t, 0), 0.005)
	_box(Vector3(0.02, 0.2, 0.03), Vector3(0, 0.98, -0.04), "c4893f", Vector3(0.75, 0, 0), 0.008, 0.4)

# ---------------------------------------------------------------- bits and pieces
func _toadstools() -> void:
	for q in [[Vector3(0, 0, -0.1), 1.0], [Vector3(0.45, 0, 0.25), 0.62], [Vector3(-0.42, 0, 0.28), 0.5], [Vector3(-0.38, 0, -0.32), 0.34]]:
		var p: Vector3 = q[0]
		var s: float = q[1]
		_cyl(0.13 * s, 0.17 * s, 0.42 * s, p + Vector3(0, 0.21 * s, 0), "fff6e0", Vector3.ZERO, 18)
		_ball(0.36 * s, p + Vector3(0, 0.4 * s, 0), a, Vector3(1, 0.68, 1), 0.45)
		_cyl(0.33 * s, 0.3 * s, 0.05 * s, p + Vector3(0, 0.385 * s, 0), "fbe6cf", Vector3.ZERO, 22)
		for k in range(8):
			var t := k * 2.4
			var e := 0.35 + 0.13 * (k % 4)
			var d := Vector3(cos(t) * sin(e * 1.4), cos(e * 1.4) * 0.68, sin(t) * sin(e * 1.4))
			_ball(0.05 * s * (1.0 - 0.2 * (k % 2)), p + Vector3(0, 0.4 * s, 0) + d * 0.35 * s, b, Vector3(1, 0.6, 1), 0.6, 10)
		_snow(p + Vector3(0, 0.6 * s, 0), 0.25 * s, 0.3)

func _pumpkins() -> void:
	for q in [[Vector3(-0.3, 0, 0), 0.34, 0], [Vector3(0.32, 0, 0.08), 0.29, 1], [Vector3(0.02, 0, 0.32), 0.18, 1], [Vector3(0.0, 0.4, -0.05), 0.23, 0]]:
		var p: Vector3 = q[0]
		var r: float = q[1]
		for k in range(8):
			var t := k * TAU / 8.0
			_ball(r * 0.55, p + Vector3(cos(t) * r * 0.5, r * 0.72, sin(t) * r * 0.5), [a, b][q[2]], Vector3(1, 1.3, 1), 0.55, 14)
		_cyl(r * 0.09, r * 0.14, r * 0.4, p + Vector3(0, r * 1.5, 0), "7a8f4a", Vector3(0.2, 0, 0.25), 8)
		_ball(r * 0.25, p + Vector3(r * 0.25, r * 1.4, 0), "6fae52", Vector3(1.4, 0.2, 0.9), 0.8, 10)
	_snow(Vector3(0.0, 0.72, -0.05), 0.2, 0.3)

func _henstatue() -> void:
	_box(Vector3(0.78, 0.14, 0.78), Vector3(0, 0.07, 0), b, Vector3.ZERO, 0.05, 0.95)
	_box(Vector3(0.6, 0.55, 0.6), Vector3(0, 0.4, 0), a, Vector3.ZERO, 0.05, 0.95)
	_box(Vector3(0.72, 0.1, 0.72), Vector3(0, 0.7, 0), b, Vector3.ZERO, 0.04, 0.95)
	_ball(0.075, Vector3(0, 0.42, 0.29), "f3cf7c", Vector3(1, 1, 0.35), 0.4, 16)
	_ball(0.27, Vector3(0, 1.0, -0.02), a, Vector3(0.9, 0.95, 1.15), 0.9)
	_ball(0.17, Vector3(0, 1.22, 0.17), a, Vector3(0.95, 1.1, 0.95), 0.9)
	for k in range(3):
		_ball(0.045, Vector3(0, 1.42 - k * 0.012, 0.23 - k * 0.07), b, Vector3(0.6, 1.1, 1), 0.9, 12)
		_ball(0.12, Vector3(0, 1.12 + k * 0.06, -0.27 - k * 0.03), b, Vector3(0.5, 1.2, 0.7), 0.9, 12)
	_cyl(0.0, 0.035, 0.08, Vector3(0, 1.24, 0.36), b, Vector3(PI / 2.0, 0, 0), 10)
	for sx in [-1.0, 1.0]:
		_ball(0.15, Vector3(sx * 0.21, 1.02, -0.05), b, Vector3(0.4, 0.85, 1.3), 0.9, 14)
		_ball(0.022, Vector3(sx * 0.12, 1.29, 0.27), "6a6258", Vector3.ONE, 0.5, 10)
	_snow(Vector3(0, 1.38, 0.14), 0.12, 0.4)

func _beachbrolly() -> void:
	# a patch of sand, a bucket and spade, and a big striped brolly
	_cyl(0.88, 0.92, 0.05, Vector3(0, 0.025, 0), "f0dcae", Vector3.ZERO, 34, 1.0)
	_parasol(Vector3.ZERO, 1.05, 2.2)
	_cyl(0.15, 0.11, 0.22, Vector3(0.48, 0.16, 0.34), "f6cf5a", Vector3.ZERO, 20)
	_hoop(0.13, 0.012, Vector3(0.48, 0.27, 0.34), "e0705e", Vector3(0.5, 0, 0))
	_cyl(0.014, 0.014, 0.42, Vector3(0.18, 0.2, 0.56), "fdf6e6", Vector3(0.35, 0, 0.2), 10)
	_box(Vector3(0.12, 0.16, 0.025), Vector3(0.215, 0.03, 0.49), a, Vector3(0.35, 0, 0.2), 0.012)
	_ball(0.10, Vector3(-0.5, 0.07, 0.42), "f0dcae", Vector3(1.2, 0.7, 1.2), 1.0)

func _crystals() -> void:
	for q in [[Vector3(-0.30, 0.08, 0.05), 0.30], [Vector3(0.32, 0.07, 0.10), 0.27], [Vector3(0.02, 0.10, -0.15), 0.36], [Vector3(0.05, 0.05, 0.32), 0.20]]:
		_ball(q[1], q[0], "a89c9a", Vector3(1.2, 0.6, 1.0), 0.95)
	var m := Critters.gem_mat(a, 0.22)
	var m2 := Critters.gem_mat(b, 0.15)
	for q in [[0.0, -0.08, 0.17, 1.35, 0.03, 0.0], [-0.28, 0.0, 0.13, 0.92, -0.35, 0.1], [0.28, 0.0, 0.14, 0.98, 0.32, 0.05], [0.10, 0.22, 0.10, 0.60, 0.15, 0.5], [-0.14, 0.24, 0.09, 0.50, -0.25, 0.5]]:
		Critters.crystal(g, Vector3(q[0], 0.12, q[1]), q[2], q[3], Vector3(q[4], 0, q[5]), m if int(float(q[3]) * 100.0) % 2 else m2)
	var l := OmniLight3D.new()
	l.light_color = Color(b)
	l.omni_range = 3.2
	l.light_energy = 0.0
	l.position = Vector3(0, 0.9, 0.5)
	g.add_child(l)
	glows.append([l, 1.4])

# ---------------------------------------------------------------- won at the village festival
func _partylanterns() -> void:
	_cyl(0.17, 0.2, 0.1, Vector3(0, 0.05, 0), _dark(a), Vector3.ZERO, 22)
	_cyl(0.035, 0.045, 2.5, Vector3(0, 1.3, 0), a, Vector3.ZERO, 14)
	_ball(0.075, Vector3(0, 2.6, 0), "f3cf6a", Vector3.ONE, 0.4)
	_cyl(0.022, 0.022, 1.25, Vector3(0, 2.3, 0), a, Vector3(0, 0, PI / 2.0), 10)
	for q in [[-0.58, 1.92, 0.19, 1], [0.0, 1.72, 0.22, 2], [0.58, 1.95, 0.19, 3]]:
		var s := _sub(Vector3(q[0], 2.3, 0.0 if q[0] != 0.0 else 0.14), "sway", 0.9 + float(q[0]) * 0.3)
		var hex: String = cols[int(q[3])] if cols.size() > int(q[3]) else b
		_inside(s, func():
			var y: float = float(q[1]) - 2.3
			_cyl(0.006, 0.006, -y, Vector3(0, y * 0.5, 0), "8a6a4a", Vector3.ZERO, 6)
			for k in range(5):
				# paper ribs: a stack of squashed rounds
				var h := (k - 2) * 0.062
				var r: float = float(q[2]) * sqrt(1.0 - pow(h / 0.19, 2.0))
				_ball(r, Vector3(0, y + h, 0), hex if k % 2 == 0 else Color(hex).lightened(0.12).to_html(false), Vector3(1, 0.22, 1), 0.8, 20)
			_bulb(float(q[2]) * 0.62, Vector3(0, y, 0), Vector3(1, 1.15, 1))
			for e in [-0.17, 0.17]:
				_cyl(0.07, 0.07, 0.025, Vector3(0, y + e, 0), "fdf6e6", Vector3.ZERO, 16)
			_cyl(0.012, 0.03, 0.14, Vector3(0, y - 0.25, 0), "f3cf6a", Vector3.ZERO, 10))
	_light(Vector3(0, 1.8, 0.35), 4.5, 1.3)

func _carousel() -> void:
	var gold: String = cols[2] if cols.size() > 2 else "f3cf6a"
	_cyl(1.4, 1.46, 0.2, Vector3(0, 0.1, 0), a, Vector3.ZERO, 44)
	_cyl(1.42, 1.42, 0.05, Vector3(0, 0.21, 0), b, Vector3.ZERO, 44)
	for k in range(20):
		_ball(0.045, Vector3(cos(k * TAU / 20.0) * 1.44, 0.11, sin(k * TAU / 20.0) * 1.44), gold, Vector3.ONE, 0.4, 10)
	var s := _sub(Vector3.ZERO, "twirl", 0.5)
	_inside(s, func():
		_cyl(0.2, 0.24, 1.95, Vector3(0, 1.2, 0), b, Vector3.ZERO, 26)
		for k in range(8):
			_box(Vector3(0.1, 1.5, 0.03), Vector3(cos(k * TAU / 8.0) * 0.222, 1.2, sin(k * TAU / 8.0) * 0.222), a if k % 2 else gold, Vector3(0, PI / 2.0 - k * TAU / 8.0, 0), 0.012)
		# a striped tent of a roof
		for k in range(16):
			var t := (k + 0.5) * TAU / 16.0
			var hex := a if k % 2 else b
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var t0 := k * TAU / 16.0
			var t1 := (k + 1) * TAU / 16.0
			var tip := Vector3(0, 2.72, 0)
			var l := Vector3(cos(t0) * 1.42, 2.18, sin(t0) * 1.42)
			var r := Vector3(cos(t1) * 1.42, 2.18, sin(t1) * 1.42)
			for tri in [[tip, l, r], [tip, r, l]]:
				var nn: Vector3 = Vector3(cos(t) * 0.4, 1.0 if tri[1] == l else -1.0, sin(t) * 0.4).normalized()
				for v in tri:
					st.set_normal(nn)
					st.add_vertex(v)
			st.index()
			B.mesh_inst(g, st.commit(), Vector3.ZERO, B.mat(hex, 0.85))
			_ball(0.27, Vector3(cos(t) * 1.37, 2.15, sin(t) * 1.37), hex, Vector3(1, 0.55, 0.16), 0.85, 14).rotation.y = PI / 2.0 - t
			_bulb(0.035, Vector3(cos(t0) * 1.43, 2.2, sin(t0) * 1.43))
		_ball(0.1, Vector3(0, 2.78, 0), gold, Vector3.ONE, 0.4)
		for k in range(4):
			var t := k * TAU / 4.0
			var p := Vector3(cos(t) * 0.92, 0, sin(t) * 0.92)
			_cyl(0.02, 0.02, 1.95, p + Vector3(0, 1.2, 0), gold, Vector3.ZERO, 10, 0.4)
			var h := _sub(p, "bob", k * PI / 2.0, Vector3(0, -t, 0))
			_inside(h, func(): _pony(["fffaf0", "f6c9d4", "c9e0f0", "f6e0b0"][k], a if k % 2 else gold)))
	_light(Vector3(0, 1.9, 0), 4.5, 1.2)

## A plump little roundabout horse, trotting along +z.
func _pony(coat: String, kit: String) -> void:
	_ball(0.17, Vector3(0, 0.85, 0), coat, Vector3(0.85, 0.9, 1.45), 0.6)
	_ball(0.10, Vector3(0, 1.04, 0.22), coat, Vector3(0.8, 1.5, 0.95), 0.6).rotation.x = 0.45
	_ball(0.095, Vector3(0, 1.19, 0.33), coat, Vector3(0.85, 0.85, 1.45), 0.6).rotation.x = 0.35
	for sx in [-1.0, 1.0]:
		_ball(0.03, Vector3(sx * 0.045, 1.30, 0.26), coat, Vector3(0.7, 1.5, 0.6), 0.6, 10)
		_ball(0.016, Vector3(sx * 0.075, 1.21, 0.36), "2f2224", Vector3.ONE, 0.2, 8)
		_cyl(0.045, 0.035, 0.32, Vector3(sx * 0.08, 0.63, 0.20), coat, Vector3(-0.55, 0, 0), 12)
		_cyl(0.045, 0.035, 0.32, Vector3(sx * 0.08, 0.63, -0.20), coat, Vector3(0.5, 0, 0), 12)
		_ball(0.042, Vector3(sx * 0.08, 0.48, 0.29), "8a6a5a", Vector3(1, 0.8, 1), 0.6, 10)
		_ball(0.042, Vector3(sx * 0.08, 0.48, -0.28), "8a6a5a", Vector3(1, 0.8, 1), 0.6, 10)
	for k in range(5):
		_ball(0.045, Vector3(0, 1.25 - k * 0.07, 0.20 - k * 0.035), "e8a85c", Vector3(0.8, 1.1, 1.0), 0.8, 10)
	_ball(0.06, Vector3(0, 0.86, -0.30), "e8a85c", Vector3(0.8, 2.0, 0.9), 0.8, 12).rotation.x = 0.35
	_ball(0.14, Vector3(0, 0.98, -0.02), kit, Vector3(1.0, 0.32, 1.1), 0.6)
	_hoop(0.15, 0.016, Vector3(0, 0.86, 0.02), kit, Vector3(PI / 2.0, 0, 0)).scale = Vector3(0.95, 1, 1.0)
