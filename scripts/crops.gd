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

static func mesh(kind: String) -> ArrayMesh:
	var c := Crops.new()
	c.rng.seed = hash(kind)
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
	var pos := func(u: float, v: float) -> Vector3:
		var s := (u - 0.5) * 2.0
		var hw := w * 0.5 * pow(maxf(sin(PI * pow(clampf(v * 0.97 + 0.03, 0.0, 1.0), full)), 0.0), 0.52)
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
func _wheat() -> void:
	for i in range(5):
		var a := i * 2.4
		var o := Vector3(cos(a), 0, sin(a)) * (0.05 + 0.035 * i)
		var h := 0.82 + 0.06 * ((i * 3) % 5)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.08, 0.2)
		var top := o + lean + Vector3(0, h, 0)
		_stalk([o, o + lean * 0.35 + Vector3(0, h * 0.55, 0), top], 0.017, 0.011, Color(0.86, 0.95, 0.66), 4, 3)
		var b := Basis(Vector3.UP, -a) * Basis(Vector3(0, 0, 1), -rng.randf_range(0.3, 0.65))
		_ear(Transform3D(b, top - b.y * 0.02), 0.058, 0.3, 5, 7, Color(1, 1, 0.92), Color(0.82, 0.72, 0.55))
		if i < 4:
			_leaf(_at(o + lean * 0.2 + Vector3(0, 0.2 + 0.08 * i, 0), a + 1.2, 1.0), 0.42, 0.07, 0.7, 0.3, Color(0.8, 0.92, 0.62), Color(0.92, 1, 0.75), 0.5, 5, 2)

func _corn() -> void:
	_stalk([Vector3.ZERO, Vector3(0.02, 1.1, 0), Vector3(0, 2.25, 0.02)], 0.062, 0.03, STEM, 7, 4)
	for i in range(8):
		_leaf(_at(Vector3(0, 0.3 + i * 0.235, 0), i * 2.5, 0.95), 0.95 - i * 0.045, 0.2, 0.85, 0.55, LEAF, LEAF_LT, 0.55, 7, 4)
	for s in [[1.0, 0.0, 1.0], [0.72, 2.6, 0.85]]:
		var b := Basis(Vector3.UP, s[1]) * Basis(Vector3(0, 0, 1), -0.42)
		var p: Vector3 = Vector3(0, s[0], 0) + b.x * 0.05
		_ear(Transform3D(b.scaled(Vector3.ONE * float(s[2])), p), 0.098, 0.48, 9, 10, Color(0.95, 0.62, 0.08), Color(0.7, 0.36, 0.03))
		for k in range(3):
			var lb := b * Basis(Vector3.UP, k * TAU / 3.0) * Basis(Vector3.RIGHT, -1.32)
			_leaf(Transform3D(lb.scaled(Vector3.ONE * float(s[2])), p - b.y * 0.03), 0.36, 0.2, -0.25, 0.9, Color(0.24, 0.52, 0.12), Color(0.45, 0.68, 0.22), 0.5, 4, 4)
	for k in range(6):
		var a := k * TAU / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		_stalk([Vector3(0, 2.2, 0), Vector3(0, 2.42, 0) + d * 0.07, Vector3(0, 2.52, 0) + d * 0.2], 0.018, 0.016, Color(0.93, 0.78, 0.42), 4, 3)

func _potato() -> void:
	for i in range(17):
		var ring := i % 3
		_leaf(_at(Vector3(0, 0.05 + ring * 0.11, 0), i * 2.4, 0.25 + ring * 0.38), 0.36 - ring * 0.045, 0.24 - ring * 0.02, 0.35, 0.3, LEAF.lerp(LEAF_LT, ring * 0.18), LEAF_LT)
	for i in range(3):
		var a := i * 2.1 + 0.4
		var p := Vector3(cos(a) * 0.12, 0.45 + 0.03 * i, sin(a) * 0.12)
		_stalk([Vector3(0, 0.2, 0), p], 0.012, 0.01, STEM, 4, 2)
		_flower(p, Basis(Vector3(sin(a), 0, -cos(a)), -0.35), 0.075, 5, Color(0.97, 0.93, 1.0), Color(1.0, 0.76, 0.2))

func _sunflower() -> void:
	_stalk([Vector3.ZERO, Vector3(0.03, 0.9, -0.03), Vector3(0, 1.72, -0.04), Vector3(0, 1.93, 0.02)], 0.05, 0.034, STEM, 7, 6)
	for i in range(6):
		_leaf(_at(Vector3(0, 0.3 + i * 0.23, 0), i * 2.5, 0.42), 0.5 - i * 0.03, 0.42 - i * 0.025, 0.55, 0.25, LEAF, LEAF_LT, 0.7)
	var f := Basis(Vector3.RIGHT, PI / 2.0 - 0.28)
	var c := Vector3(0, 1.95, 0.05)
	_pod(Transform3D(f, c - f.y * 0.09), 0.17, 0.13, Color(0.36, 0.6, 0.24), 10, 4)
	for k in range(26):
		var outer := k % 2
		var b := f * Basis(Vector3.UP, k * TAU / 26.0) * Basis(Vector3.RIGHT, -0.16 - 0.22 * (1 - outer))
		_leaf(Transform3D(b, c + b.z * 0.12), 0.25, 0.115, 0.1, 0.3, Color(1.0, 0.52, 0.02) if outer else Color(1.0, 0.66, 0.04), Color(1.0, 0.4, 0.01), 0.75, 3, 2)
	_pod(Transform3D(f, c - f.y * 0.035), 0.175, 0.11, Color(0.15, 0.065, 0.025), 14, 6)
	_pod(Transform3D(f, c + f.y * 0.035), 0.085, 0.055, Color(0.3, 0.15, 0.05), 10, 4)

func _carrot() -> void:
	_pod(Transform3D(Basis.IDENTITY, Vector3(0, -0.075, 0)), 0.082, 0.15, Color(1.0, 0.27, 0.03), 10, 6)
	for i in range(6):
		var a := i * TAU / 6.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var h := 0.36 + 0.05 * (i % 3)
		var p1 := Vector3(0, 0.05, 0) + d * 0.06 + Vector3(0, h * 0.55, 0)
		var p2 := Vector3(0, 0.05, 0) + d * 0.2 + Vector3(0, h, 0)
		_stalk([Vector3(0, 0.05, 0) + d * 0.015, p1, p2], 0.013, 0.007, LEAF_LT, 4, 3)
		for j in range(5):
			var t := 0.45 + j * 0.13
			var p := p1.lerp(p2, clampf((t - 0.45) * 2.0, 0.0, 1.0))
			_leaf(_at(p, -a + PI / 2.0 + [0.95, -0.95, 0.8, -0.8, 0.0][j], 0.5), 0.13 - 0.008 * j, 0.075, 0.3, 0.2, LEAF, LEAF_LT, 0.75, 3, 2)

func _tomato() -> void:
	_stalk([Vector3(0.07, 0, 0), Vector3(0.07, 1.32, 0)], 0.022, 0.02, Color(0.72, 0.54, 0.36), 6, 1)
	_stalk([Vector3.ZERO, Vector3(-0.03, 0.4, 0.03), Vector3(0.03, 0.8, -0.03), Vector3(0.02, 1.15, 0)], 0.026, 0.014, STEM, 5, 6)
	for i in range(18):
		_leaf(_at(Vector3(0.01, 0.14 + i * 0.06, 0), i * 2.4, 0.4 + 0.025 * i), 0.4 - i * 0.011, 0.26 - i * 0.007, 0.6, 0.25)
	for i in range(6):
		var a := i * 2.4 + 0.7
		var r := 0.083 - 0.004 * (i % 3)
		var p := Vector3(cos(a) * 0.17, 0.24 + i * 0.125, sin(a) * 0.17)
		_pod(Transform3D(Basis.IDENTITY, p), r, r * 1.7, Color(0.86, 0.07, 0.04), 10, 6)
		for k in range(4):
			_leaf(_at(p + Vector3(0, r * 1.66, 0), k * PI / 2.0 + a, 0.1), 0.065, 0.032, 0.35, 0.1, STEM, STEM, 0.6, 2, 2)

func _strawberry() -> void:
	for i in range(6):
		var a := i * TAU / 6.0 + 0.2
		var e := Vector3(sin(a) * 0.13, 0.15 + 0.03 * (i % 2), cos(a) * 0.13)
		_stalk([Vector3.ZERO, e * Vector3(0.45, 0.75, 0.45), e], 0.011, 0.009, LEAF_LT, 4, 2)
		for j in range(3):
			_leaf(_at(e, a + (j - 1) * 0.95, 0.3), 0.15, 0.125, 0.45, 0.25, LEAF, LEAF_LT, 0.85, 3, 4)
	for i in range(5):
		var a := i * TAU / 5.0 + 0.55
		var p := Vector3(sin(a) * 0.25, 0.115, cos(a) * 0.25)
		# the berry hangs point-down and leans outward
		var b := Basis(Vector3(cos(a), 0, -sin(a)), PI - 0.45)
		_pod(Transform3D(b, p), 0.062, 0.125, Color(0.95, 0.07, 0.08), 9, 6, 0, 0.0, 0.35, Color(0.8, 0.03, 0.05))
		for k in range(5):
			_leaf(Transform3D(Basis(Vector3.UP, k * TAU / 5.0) * Basis(Vector3.RIGHT, 0.2), p + Vector3(0, 0.005, 0)), 0.055, 0.03, 0.3, 0.1, LEAF_LT, LEAF_LT, 0.6, 2, 2)
	for i in range(2):
		_flower(Vector3(0.05 - 0.13 * i, 0.24, 0.05 - 0.08 * i), Basis(Vector3.RIGHT, 0.2), 0.055, 5, Color(1, 1, 0.97), Color(1.0, 0.8, 0.2))

func _pumpkin() -> void:
	# one plump fruit with deep, soft ribs, a dimpled crown and a curly stalk
	var pos := func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var g := pow(absf(cos(a * 4.5)), 5.0)
		var rr := 0.43 * pow(maxf(sin(PI * v), 0.0), 0.62) * (1.0 - 0.13 * g)
		var y := 0.31 - 0.31 * cos(PI * v)
		return Vector3(cos(a) * rr, y - 0.13 * smoothstep(0.72, 1.0, v), sin(a) * rr)
	_sheet(Transform3D.IDENTITY, 36, 11, pos, func(u: float, v: float) -> Color: return Color(1.0, 0.3, 0.03).lerp(Color(0.62, 0.12, 0.01), pow(absf(cos(u * TAU * 4.5)), 5.0)).darkened(0.25 * (1.0 - smoothstep(0.0, 0.4, v))), Vector3(0, 0.3, 0))
	_stalk([Vector3(0, 0.44, 0), Vector3(0.01, 0.6, 0), Vector3(0.07, 0.7, 0.02), Vector3(0.14, 0.71, 0.03)], 0.06, 0.035, Color(0.46, 0.58, 0.24), 7, 5)
	for i in range(6):
		var a := i * TAU / 6.0 + 0.5
		var d := Vector3(sin(a), 0, cos(a))
		_stalk([d * 0.25 + Vector3(0, 0.04, 0), d * 0.45 + Vector3(0, 0.16, 0), d * 0.55 + Vector3(0, 0.2, 0)], 0.018, 0.013, STEM, 4, 2)
		_leaf(_at(d * 0.47 + Vector3(0, 0.19, 0), a + 0.25 * (i % 3 - 1), 0.12), 0.46, 0.5, 0.35, 0.22, LEAF, LEAF_LT, 0.8, 5, 6)
	var curl := []
	for k in range(9):
		curl.append(Vector3(0.36 + 0.05 * cos(k * 1.5), 0.06 + k * 0.022, 0.32 + 0.05 * sin(k * 1.5)))
	_stalk(curl, 0.01, 0.006, LEAF_LT, 4, 14)

func _lavender() -> void:
	for i in range(12):
		var a := i * 2.4
		var k := sqrt((i + 0.5) / 12.0)
		var d := Vector3(cos(a), 0, sin(a))
		var top := d * 0.27 * k + Vector3(0, 0.62 - 0.14 * k + 0.04 * (i % 3), 0)
		_stalk([d * 0.05 * k, d * 0.12 * k + Vector3(0, 0.3, 0), top], 0.01, 0.009, Color(0.5, 0.68, 0.42), 3, 2)
		var b := Basis(Vector3(d.z, 0, -d.x), 0.4 * k)
		_ear(Transform3D(b, top - b.y * 0.03), 0.042, 0.23, 4, 6, Color(0.46, 0.25, 0.86), Color(0.24, 0.11, 0.55))
	for i in range(14):
		_leaf(_at(Vector3(0, 0.02, 0), i * 2.4, 0.4 + (i % 3) * 0.3), 0.27, 0.062, 0.4, 0.3, Color(0.24, 0.42, 0.22), Color(0.4, 0.58, 0.34), 0.6, 3, 2)
