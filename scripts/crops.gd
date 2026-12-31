class_name Crops
extends RefCounted
## Plump, rounded crop models, built once from smooth curved surfaces.
## Each crop is one mesh with its colours in the vertices, so a whole field draws at once.

var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()
var rng := RandomNumberGenerator.new()

const LEAF := Color(0.13, 0.41, 0.1)
const LEAF_LT := Color(0.3, 0.6, 0.15)
const STEM := Color(0.26, 0.5, 0.14)

var stage := 2

## stage: 0 a sprout, 1 half grown (buds and green fruit), 2 ready to pick.
static func mesh(kind: String, at_stage: int = 2) -> ArrayMesh:
	var c := Crops.new()
	c.stage = at_stage
	c.rng.seed = hash(kind)
	if at_stage == 0:
		c._sprout(kind)
	else:
		c.call("_" + kind)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = c._v
	arr[Mesh.ARRAY_NORMAL] = c._n
	arr[Mesh.ARRAY_COLOR] = c._c
	arr[Mesh.ARRAY_INDEX] = c._i
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

# ------------------------------------------------------------------ surfaces
## A smooth sheet: pos(u, v) and col(u, v) sampled on an nu x nv grid, placed by t.
## Normals face away from `inside` (a point in the sheet's own space), or up for leaves.
func _sheet(t: Transform3D, nu: int, nv: int, pos: Callable, col: Callable, inside = null) -> void:
	var base := _v.size()
	var e := 0.004
	for j in range(nv + 1):
		for i in range(nu + 1):
			var u := float(i) / nu
			var v := float(j) / nv
			var p: Vector3 = pos.call(u, v)
			var vv := clampf(v, 0.02, 0.98)   # the poles of round shapes have no slope of their own
			var du: Vector3 = pos.call(u + e, vv) - pos.call(u - e, vv)
			var dv: Vector3 = pos.call(u, vv + e) - pos.call(u, vv - e)
			var n := du.cross(dv).normalized()
			var out: Vector3 = Vector3.UP if inside == null else pos.call(u, vv) - (inside as Vector3)
			if n.dot(out) < 0.0:
				n = -n
			_v.append(t * p)
			_n.append((t.basis * n).normalized())
			_c.append(col.call(u, v))
	for j in range(nv):
		for i in range(nu):
			var a := base + j * (nu + 1) + i
			_tri(a, a + 1, a + nu + 2)
			_tri(a, a + nu + 2, a + nu + 1)

func _tri(a: int, b: int, c: int) -> void:
	var f := (_v[b] - _v[a]).cross(_v[c] - _v[a])
	if f.length_squared() < 1e-14:
		return
	if f.dot(_n[a] + _n[b] + _n[c]) > 0.0:
		_i.append_array([a, c, b])
	else:
		_i.append_array([a, b, c])

## A rounded body of revolution along +y from the origin. ribs/depth press grooves into it.
func _pod(t: Transform3D, r: float, h: float, col: Color, seg: int = 10, rings: int = 6, ribs: int = 0, depth: float = 0.0, taper: float = 0.0, tip: Color = Color(-1, 0, 0)) -> void:
	var c2 := col if tip.r < 0.0 else tip
	var pos := func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var k := sin(PI * v)
		var rr := r * pow(maxf(k, 0.0), 0.8) * (1.0 - taper * v)
		if ribs > 0:
			rr *= 1.0 - depth * pow(absf(cos(a * ribs * 0.5)), 6.0)
		return Vector3(cos(a) * rr, h * (0.5 - 0.5 * cos(PI * v)), sin(a) * rr)
	var cf := func(u: float, v: float) -> Color:
		var c := col.lerp(c2, v)
		if ribs > 0:
			c = c.darkened(0.3 * pow(absf(cos(u * TAU * ribs * 0.5)), 6.0))
		return c
	_sheet(t, seg, rings, pos, cf, Vector3(0, h * 0.5, 0))

## A bumpy ear: rows of kernels round a tapering core.
func _ear(t: Transform3D, r: float, h: float, rows: int, seg: int, col: Color, col2: Color) -> void:
	var pos := func(u: float, v: float) -> Vector3:
		var rr := r * pow(maxf(sin(PI * clampf(v * 0.94 + 0.04, 0.0, 1.0)), 0.0), 0.55) * (1.05 - 0.35 * v) * (0.78 + 0.22 * absf(sin(v * PI * rows)))
		return Vector3(cos(u * TAU) * rr, h * v, sin(u * TAU) * rr)
	_sheet(t, seg, rows * 2, pos, func(_u: float, v: float) -> Color: return col2.lerp(col, absf(sin(v * PI * rows))), Vector3(0, h * 0.5, 0))

## A soft leaf lying along +z: rounded, cupped, with a pale midrib and a drooping tip.
func _leaf(t: Transform3D, l: float, w: float, droop: float = 0.25, cup: float = 0.25, col: Color = LEAF, lt: Color = LEAF_LT, full: float = 0.62, nv: int = 5, nu: int = 4) -> void:
	# rows gather towards both ends, so the tips come out round
	var pos := func(u: float, v0: float) -> Vector3:
		var v := lerpf(v0, 0.5 - 0.5 * cos(PI * v0), 0.85)
		var s := (u - 0.5) * 2.0
		var hw := w * 0.5 * pow(maxf(sin(PI * pow(clampf(v * 0.97 + 0.03, 0.0, 1.0), full)), 0.0), 0.46)
		return Vector3(s * hw, -droop * l * v * v + absf(s) * s * s * signf(s) * hw * cup + 0.06 * l * sin(PI * v), l * v)
	_sheet(t, nu, nv, pos, func(u: float, v: float) -> Color: return lt.lerp(col, clampf(absf(u - 0.5) * 3.2, 0.0, 1.0) * (1.0 - 0.35 * v)))

## A smooth stalk through points.
func _stalk(pts: Array, r0: float, r1: float, col: Color, seg: int = 5, n: int = 4) -> void:
	var cv := Curve3D.new()
	for k in range(pts.size()):
		var a: Vector3 = pts[maxi(k - 1, 0)]
		var b: Vector3 = pts[mini(k + 1, pts.size() - 1)]
		cv.add_point(pts[k], -(b - a) / 6.0, (b - a) / 6.0)
	var ln := cv.get_baked_length()
	var base := _v.size()
	for j in range(n + 1):
		var d := ln * j / n
		var p := cv.sample_baked(d, true)
		var tn := (cv.sample_baked(minf(d + 0.01, ln), true) - cv.sample_baked(maxf(d - 0.01, 0.0), true)).normalized()
		var s := tn.cross(Vector3(0.31, 0.12, 0.94)).normalized()
		var o := tn.cross(s)
		for i in range(seg + 1):
			var a := TAU * i / seg
			var nn := s * cos(a) + o * sin(a)
			_v.append(p + nn * lerpf(r0, r1, float(j) / n))
			_n.append(nn)
			_c.append(col)
	for j in range(n):
		for i in range(seg):
			var a := base + j * (seg + 1) + i
			_tri(a, a + 1, a + seg + 2)
			_tri(a, a + seg + 2, a + seg + 1)

func _at(p: Vector3, yaw: float = 0.0, pitch: float = 0.0, s: float = 1.0) -> Transform3D:
	return Transform3D((Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)).scaled(Vector3.ONE * s), p)

func _flower(p: Vector3, b: Basis, r: float, petals: int, col: Color, eye: Color) -> void:
	for k in range(petals):
		_leaf(Transform3D(b * Basis(Vector3.UP, k * TAU / petals) * Basis(Vector3.RIGHT, -0.25), p), r, r * 0.85, 0.1, 0.1, col, col, 0.8, 3, 2)
	_pod(Transform3D(b, p), r * 0.3, r * 0.3, eye, 6, 3)

# ------------------------------------------------------------------ crops
## A seedling just out of the soil: grassy blades for grain, else two plump seed leaves
## with the first true leaf between them.
func _sprout(kind: String) -> void:
	if kind in ["wheat", "corn"]:
		var g := Color(0.5, 0.78, 0.22) if kind == "corn" else Color(0.9, 1.0, 0.7)
		for i in range(3):
			_leaf(_at(Vector3(0, 0, 0), i * 2.2, 1.25 - 0.12 * i), 0.36 - 0.05 * i, 0.1 if kind == "corn" else 0.06, 0.5, 0.5, g.darkened(0.25), g, 0.5, 4, 2)
		return
	var dark := Color(0.2, 0.52, 0.12)
	var lt := Color(0.48, 0.76, 0.24)
	if kind == "lavender":
		dark = Color(0.3, 0.5, 0.3)
		lt = Color(0.56, 0.72, 0.46)
	_stalk([Vector3.ZERO, Vector3(0.01, 0.12, 0)], 0.022, 0.016, lt, 6, 1)
	for k in range(2):
		_leaf(_at(Vector3(0.01, 0.115, 0), k * PI + 0.4, 0.45), 0.17, 0.13, 0.35, 0.25, dark, lt, 0.85, 5, 4)
	for k in range(2):
		_leaf(_at(Vector3(0.01, 0.12, 0), k * PI + 1.9, 1.0), 0.12, 0.075, 0.3, 0.35, dark, lt, 0.8, 4, 4)

func _wheat() -> void:
	for i in range(4):
		var a := i * 2.4
		var o := Vector3(cos(a), 0, sin(a)) * (0.05 + 0.035 * i)
		var h := 0.72 + 0.07 * ((i * 3) % 4)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.08, 0.18)
		var top := o + lean + Vector3(0, h, 0)
		_stalk([o, o + lean * 0.35 + Vector3(0, h * 0.55, 0), top], 0.024, 0.016, Color(0.86, 0.95, 0.66), 5, 3)
		var b := Basis(Vector3.UP, -a) * Basis(Vector3(0, 0, 1), -rng.randf_range(0.2, 0.5))
		_ear(Transform3D(b, top - b.y * 0.03), 0.088, 0.36, 5, 8, Color(1, 1, 0.92), Color(0.86, 0.74, 0.55))
		_leaf(_at(o + lean * 0.2 + Vector3(0, 0.14 + 0.08 * i, 0), a + 1.2, 1.0), 0.42, 0.1, 0.7, 0.35, Color(0.8, 0.92, 0.62), Color(0.92, 1, 0.75), 0.5, 5, 2)

func _corn() -> void:
	_stalk([Vector3.ZERO, Vector3(0.02, 0.9, 0), Vector3(0, 1.8, 0.02)], 0.085, 0.045, STEM, 8, 3)
	for i in range(8):
		_leaf(_at(Vector3(0, 0.22 + i * 0.205, 0), i * 2.5, 1.0), 0.88 - i * 0.04, 0.25, 0.85, 0.5, LEAF, LEAF_LT, 0.55, 6, 2)
	if stage == 2:
		for s in [[0.86, 0.0, 1.0], [0.6, 2.6, 0.88]]:
			var b := Basis(Vector3.UP, s[1]) * Basis(Vector3(0, 0, 1), -0.45)
			var p: Vector3 = Vector3(0, s[0], 0) + b.x * 0.06
			_ear(Transform3D(b.scaled(Vector3.ONE * float(s[2])), p), 0.142, 0.52, 7, 10, Color(1.0, 0.68, 0.1), Color(0.82, 0.44, 0.04))
			for k in range(3):
				var lb := b * Basis(Vector3.UP, k * TAU / 3.0) * Basis(Vector3.RIGHT, -1.25)
				_leaf(Transform3D(lb.scaled(Vector3.ONE * float(s[2])), p - b.y * 0.05), 0.4, 0.28, -0.3, 0.9, Color(0.28, 0.56, 0.14), Color(0.5, 0.74, 0.26), 0.55, 4, 4)
	for k in range(5):
		var a := k * TAU / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		_stalk([Vector3(0, 1.76, 0), Vector3(0, 1.95, 0) + d * 0.07, Vector3(0, 2.02, 0) + d * 0.19], 0.026, 0.026, Color(0.95, 0.8, 0.44), 5, 2)

func _potato() -> void:
	for i in range(15):
		var ring := i % 3
		_leaf(_at(Vector3(0, 0.05 + ring * 0.12, 0), i * 2.4, 0.3 + ring * 0.38), 0.37 - ring * 0.045, 0.28 - ring * 0.02, 0.35, 0.3, LEAF.lerp(LEAF_LT, ring * 0.18), LEAF_LT, 0.75)
	if stage < 2:
		return
	for i in range(3):
		var a := i * 2.1 + 0.4
		var p := Vector3(cos(a) * 0.14, 0.48 + 0.03 * i, sin(a) * 0.14)
		_stalk([Vector3(0, 0.2, 0), p], 0.014, 0.012, STEM, 4, 2)
		_flower(p, Basis(Vector3(sin(a), 0, -cos(a)), -0.35), 0.095, 5, Color(0.93, 0.86, 1.0), Color(1.0, 0.76, 0.2))
		# plump potatoes shouldering out of the soil
		var q := a + 1.0
		_pod(Transform3D(Basis(Vector3.UP, q) * Basis(Vector3(0, 0, 1), PI / 2.0 - 0.25), Vector3(cos(q) * 0.3 + 0.12, 0.05, sin(q) * 0.3)), 0.1, 0.24, Color(0.78, 0.5, 0.24), 10, 6)

func _sunflower() -> void:
	_stalk([Vector3.ZERO, Vector3(0.03, 0.8, -0.03), Vector3(0, 1.5, -0.05), Vector3(0, 1.68, 0.0)], 0.07, 0.048, STEM, 8, 5)
	for i in range(5):
		_leaf(_at(Vector3(0, 0.26 + i * 0.24, 0), i * 2.5, 0.5), 0.52 - i * 0.03, 0.46 - i * 0.03, 0.55, 0.25, LEAF, LEAF_LT, 0.85, 6, 4)
	var f := Basis(Vector3.RIGHT, PI / 2.0 - 0.28)
	var c := Vector3(0, 1.72, 0.06)
	if stage < 2:
		# a fat green bud with a peek of yellow
		_pod(Transform3D(Basis(Vector3.RIGHT, 0.5), c - Vector3(0, 0.1, 0.02)), 0.15, 0.3, Color(0.36, 0.64, 0.2), 10, 6, 0, 0.0, 0.0, Color(1.0, 0.76, 0.12))
		for k in range(6):
			_leaf(Transform3D(Basis(Vector3.UP, k * TAU / 6.0) * Basis(Vector3.RIGHT, -0.9), c - Vector3(0, 0.08, 0)), 0.22, 0.14, -0.2, 0.6, LEAF, LEAF_LT, 0.6, 4, 2)
		return
	_pod(Transform3D(f, c - f.y * 0.1), 0.2, 0.14, Color(0.36, 0.6, 0.24), 12, 4)
	for k in range(22):
		var outer := k % 2
		var b := f * Basis(Vector3.UP, k * TAU / 22.0) * Basis(Vector3.RIGHT, -0.14 - 0.24 * (1 - outer))
		_leaf(Transform3D(b, c + b.z * 0.15), 0.29, 0.165, 0.1, 0.25, Color(1.0, 0.58, 0.02) if outer else Color(1.0, 0.72, 0.05), Color(1.0, 0.46, 0.01), 0.85, 4, 2)
	_pod(Transform3D(f, c - f.y * 0.03), 0.215, 0.14, Color(0.3, 0.14, 0.05), 18, 6)
	_pod(Transform3D(f, c + f.y * 0.055), 0.11, 0.075, Color(0.48, 0.26, 0.09), 14, 4)

func _carrot() -> void:
	if stage == 2:
		_pod(Transform3D(Basis.IDENTITY, Vector3(0, -0.09, 0)), 0.115, 0.22, Color(1.0, 0.34, 0.04), 12, 6)
	var b0 := 0.1 if stage == 2 else 0.0
	for i in range(5):
		var a := i * TAU / 5.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var h := 0.36 + 0.05 * (i % 3)
		var p1 := Vector3(0, b0, 0) + d * 0.06 + Vector3(0, h * 0.55, 0)
		var p2 := Vector3(0, b0, 0) + d * 0.2 + Vector3(0, h, 0)
		_stalk([Vector3(0, b0, 0) + d * 0.015, p1, p2], 0.018, 0.011, LEAF_LT, 5, 3)
		for j in range(5):
			var t := 0.45 + j * 0.13
			var p := p1.lerp(p2, clampf((t - 0.45) * 2.0, 0.0, 1.0))
			_leaf(_at(p, -a + PI / 2.0 + [0.95, -0.95, 0.8, -0.8, 0.0][j], 0.5), 0.16 - 0.008 * j, 0.115, 0.3, 0.2, LEAF, LEAF_LT, 0.9, 4, 2)

func _tomato() -> void:
	_stalk([Vector3(0.07, 0, 0), Vector3(0.07, 1.3, 0)], 0.03, 0.028, Color(0.82, 0.62, 0.42), 8, 1)
	_pod(Transform3D(Basis.IDENTITY, Vector3(0.07, 1.27, 0)), 0.045, 0.08, Color(0.98, 0.93, 0.84), 8, 4)
	_stalk([Vector3.ZERO, Vector3(-0.03, 0.4, 0.03), Vector3(0.03, 0.8, -0.03), Vector3(0.02, 1.1, 0)], 0.034, 0.02, STEM, 6, 5)
	for i in range(15):
		_leaf(_at(Vector3(0.01, 0.12 + i * 0.068, 0), i * 2.4, 0.45 + 0.03 * i), 0.4 - i * 0.012, 0.3 - i * 0.009, 0.6, 0.25, LEAF, LEAF_LT, 0.8)
	for i in range(5 if stage == 2 else 4):
		var a := i * 2.4 + 0.7
		var r := (0.12 - 0.006 * (i % 3)) * (1.0 if stage == 2 else 0.6)
		var p := Vector3(cos(a) * 0.21, 0.18 + i * 0.16, sin(a) * 0.21)
		_pod(Transform3D(Basis.IDENTITY, p), r, r * 1.7, Color(0.93, 0.1, 0.05) if stage == 2 else Color(0.5, 0.74, 0.2), 12, 7)
		for k in range(5):
			_leaf(_at(p + Vector3(0, r * 1.66, 0), k * TAU / 5.0 + a, 0.1), 0.085, 0.045, 0.35, 0.1, STEM, STEM, 0.7, 2, 2)
	if stage < 2:
		for i in range(3):
			var a := i * 2.1
			_flower(Vector3(cos(a) * 0.17, 0.62 + i * 0.14, sin(a) * 0.17), Basis(Vector3(sin(a), 0, -cos(a)), -0.9), 0.07, 5, Color(1.0, 0.84, 0.2), Color(1.0, 0.62, 0.1))

func _strawberry() -> void:
	for i in range(6):
		var a := i * TAU / 6.0 + 0.2
		var e := Vector3(sin(a) * 0.13, 0.17 + 0.03 * (i % 2), cos(a) * 0.13)
		_stalk([Vector3.ZERO, e * Vector3(0.45, 0.75, 0.45), e], 0.014, 0.011, LEAF_LT, 5, 2)
		for j in range(3):
			_leaf(_at(e, a + (j - 1) * 0.95, 0.35), 0.17, 0.16, 0.45, 0.25, LEAF, LEAF_LT, 0.95, 4, 4)
	for i in range(5 if stage == 2 else 3):
		var a := i * TAU / 5.0 + 0.55
		var p := Vector3(sin(a) * 0.29, 0.155, cos(a) * 0.29)
		var k0 := 1.0 if stage == 2 else 0.6
		# the berry hangs point-down and leans outward
		var b := Basis(Vector3(cos(a), 0, -sin(a)), PI - 0.45)
		_pod(Transform3D(b.scaled(Vector3.ONE * k0), p), 0.09, 0.165, Color(0.98, 0.1, 0.1) if stage == 2 else Color(0.78, 0.86, 0.46), 11, 6, 0, 0.0, 0.35, Color(0.85, 0.04, 0.07) if stage == 2 else Color(0.9, 0.9, 0.66))
		for k in range(5):
			_leaf(Transform3D(Basis(Vector3.UP, k * TAU / 5.0) * Basis(Vector3.RIGHT, 0.2), p + Vector3(0, 0.006, 0)), 0.08 * k0, 0.045 * k0, 0.3, 0.1, LEAF_LT, LEAF_LT, 0.7, 3, 2)
	for i in range(2 if stage == 2 else 4):
		var a := i * 1.7
		_flower(Vector3(cos(a) * 0.1, 0.27, sin(a) * 0.1), Basis(Vector3.RIGHT, 0.2), 0.075, 5, Color(1, 1, 0.97), Color(1.0, 0.8, 0.2))

func _pumpkin() -> void:
	# one plump fruit with deep, soft ribs, a dimpled crown and a curly stalk
	var k0 := 1.0 if stage == 2 else 0.5
	var hi := Color(1.0, 0.38, 0.05) if stage == 2 else Color(0.5, 0.72, 0.2)
	var lo := Color(0.74, 0.17, 0.02) if stage == 2 else Color(0.2, 0.44, 0.1)
	var pos := func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var g := pow(absf(cos(a * 4.5)), 4.0)
		var rr := 0.46 * pow(maxf(sin(PI * v), 0.0), 0.55) * (1.0 - 0.14 * g)
		var y := 0.32 - 0.32 * cos(PI * v)
		return Vector3(cos(a) * rr, y - 0.15 * smoothstep(0.7, 1.0, v), sin(a) * rr)
	_sheet(Transform3D(Basis.from_scale(Vector3.ONE * k0), Vector3.ZERO), 54, 16, pos, func(u: float, v: float) -> Color: return hi.lerp(lo, pow(absf(cos(u * TAU * 4.5)), 5.0)).darkened(0.25 * (1.0 - smoothstep(0.0, 0.4, v))), Vector3(0, 0.3, 0))
	_stalk([Vector3(0, 0.44, 0) * k0, Vector3(0.01, 0.6, 0) * k0, Vector3(0.07, 0.7, 0.02) * k0, Vector3(0.15, 0.72, 0.03) * k0], 0.075 * k0, 0.045 * k0, Color(0.5, 0.64, 0.26), 9, 6)
	for i in range(6):
		var a := i * TAU / 6.0 + 0.5
		var d := Vector3(sin(a), 0, cos(a))
		_stalk([d * 0.22 + Vector3(0, 0.04, 0), d * 0.42 + Vector3(0, 0.16, 0), d * 0.52 + Vector3(0, 0.2, 0)], 0.022, 0.016, STEM, 5, 2)
		_leaf(_at(d * 0.45 + Vector3(0, 0.19, 0), a + 0.25 * (i % 3 - 1), 0.12), 0.46, 0.54, 0.35, 0.22, LEAF, LEAF_LT, 0.95, 7, 6)
	if stage < 2:
		for k in range(2):
			_flower(Vector3(0.3 - 0.62 * k, 0.26, 0.24 - 0.4 * k), Basis(Vector3.RIGHT, 0.25), 0.16, 5, Color(1.0, 0.72, 0.1), Color(1.0, 0.5, 0.06))
	var curl := []
	for k in range(9):
		curl.append(Vector3(0.38 + 0.05 * cos(k * 1.5), 0.06 + k * 0.022, 0.34 + 0.05 * sin(k * 1.5)))
	_stalk(curl, 0.012, 0.008, LEAF_LT, 5, 14)

func _lavender() -> void:
	var c1 := Color(0.56, 0.32, 0.95) if stage == 2 else Color(0.5, 0.62, 0.5)
	var c2 := Color(0.34, 0.17, 0.68) if stage == 2 else Color(0.34, 0.48, 0.34)
	for i in range(10):
		var a := i * 2.4
		var k := sqrt((i + 0.5) / 10.0)
		var d := Vector3(cos(a), 0, sin(a))
		var top := d * 0.27 * k + Vector3(0, 0.56 - 0.13 * k + 0.04 * (i % 3), 0)
		_stalk([d * 0.05 * k, d * 0.12 * k + Vector3(0, 0.3, 0), top], 0.014, 0.012, Color(0.5, 0.68, 0.42), 4, 2)
		var b := Basis(Vector3(d.z, 0, -d.x), 0.4 * k)
		_ear(Transform3D(b, top - b.y * 0.03), 0.064 if stage == 2 else 0.036, 0.27 if stage == 2 else 0.17, 4, 7, c1, c2)
	for i in range(12):
		_leaf(_at(Vector3(0, 0.02, 0), i * 2.4, 0.4 + (i % 3) * 0.3), 0.28, 0.085, 0.4, 0.3, Color(0.24, 0.42, 0.22), Color(0.44, 0.62, 0.38), 0.65, 4, 2)
