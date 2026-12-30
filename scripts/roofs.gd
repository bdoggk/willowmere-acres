class_name Roofs
extends RefCounted
## Storybook roofs: thick boards with a gentle upward sweep at the eaves, covered in
## rows of rounded, overlapping tiles.

static var _cache := {}
static var _tile_mat: StandardMaterial3D

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var idx := PackedInt32Array()

static func _material() -> StandardMaterial3D:
	if _tile_mat == null:
		_tile_mat = StandardMaterial3D.new()
		_tile_mat.vertex_color_use_as_albedo = true
		_tile_mat.vertex_color_is_srgb = true
		_tile_mat.roughness = 0.62
		_tile_mat.metallic_specular = 0.35
	return _tile_mat

## Gable roof: a wall-coloured triangular prism under two slopes. Ridge runs along Z.
static func gable(parent: Node3D, w: float, d: float, h: float, y: float, wall_m: Material, hex: String, over: float = 0.6, tile: float = 0.62) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(w, h, d)
	B.mesh_inst(parent, pm, Vector3(0, y + h / 2.0, 0), wall_m)
	var ang := atan2(h, w / 2.0)
	var ln := sqrt(pow(w / 2.0, 2) + h * h) + over
	var wid := d + over * 2.0
	for turn in [0.0, PI]:
		var b := Basis(Vector3.UP, turn) * Basis(Vector3(0, 0, 1), -ang)
		slope(parent, Transform3D(b, Vector3(0, y + h, 0) + b.y * 0.12), ln, wid, hex, tile, true)
	# rounded caps along the ridge
	var caps := []
	var cap := CapsuleMesh.new()
	cap.radius = tile * 0.24
	cap.height = tile * 1.15
	cap.radial_segments = 12
	cap.rings = 4
	var k := int(wid / (tile * 0.8))
	for i in range(k):
		var z := -wid / 2.0 + wid * (i + 0.5) / k
		caps.append([cap, B.xf(Vector3(0, y + h + tile * 0.24, z), Vector3(PI / 2.0 + 0.06, 0, 0), Vector3(1.15, 1, 0.8)), Color(hex).lightened(0.05 * (i % 3))])
	B.mesh_inst(parent, B.merge(caps), Vector3.ZERO, _material())

## One slope. In the space of t, x runs down the roof from 0 to ln, y points out of it and z
## runs along it. trim adds white boards up the gable ends.
static func slope(parent: Node3D, t: Transform3D, ln: float, wid: float, hex: String, tile: float = 0.62, trim: bool = false) -> void:
	var tiles := B.mesh_inst(parent, _build("tiles", ln, wid, hex, tile), Vector3.ZERO, _material())
	tiles.transform = t
	var parts := [["boards", B.mat("b98d62", 0.85)], ["snow", B.mat("f4f8fb", 0.8)]]
	if trim:
		parts.append(["trim", B.mat("fbf6ea", 0.7)])
	for p in parts:
		var mi := B.mesh_inst(parent, _build(p[0], ln, wid, "", tile), Vector3.ZERO, p[1])
		mi.transform = t
		if p[0] == "snow":
			# shown only in winter (main toggles the "snowcap" group)
			mi.visible = false
			mi.add_to_group("snowcap")

static func _build(what: String, ln: float, wid: float, hex: String, tile: float) -> ArrayMesh:
	var key := "%s|%.2f|%.2f|%s|%.2f" % [what, ln, wid, hex, tile]
	if _cache.has(key):
		return _cache[key]
	var r := Roofs.new()
	var th := clampf(tile * 0.26, 0.05, 0.16)
	match what:
		"tiles":
			r._tiles(ln, wid, Color(hex), tile)
		"boards":
			r._strip(ln, 0.0, ln, -wid / 2.0, wid / 2.0, -th, 0.0)
		"snow":
			r._strip(ln, 0.0, ln + tile * 0.1, -wid / 2.0 + 0.04, wid / 2.0 - 0.04, tile * 0.08, tile * 0.32)
		"trim":
			for s in [-1.0, 1.0]:
				r._strip(ln, 0.0, ln + 0.03, s * wid / 2.0 - 0.07, s * wid / 2.0 + 0.07, -th * 1.9, tile * 0.12)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = r.v
	arr[Mesh.ARRAY_NORMAL] = r.n
	arr[Mesh.ARRAY_COLOR] = r.c
	arr[Mesh.ARRAY_INDEX] = r.idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cache[key] = m
	return m

## Height of the roof surface: straight, then sweeping up towards the eave.
static func _y(x: float, ln: float) -> float:
	var t := clampf((x / ln - 0.5) / 0.5, 0.0, 1.1)
	return 0.055 * ln * t * t

func _tri(a: int, b: int, d: int) -> void:
	var f := (v[b] - v[a]).cross(v[d] - v[a])
	if f.length_squared() < 1e-12:
		return
	if f.dot(n[a] + n[b] + n[d]) > 0.0:
		idx.append_array([a, d, b])
	else:
		idx.append_array([a, b, d])

func _quad(p: Array, nn: Vector3) -> void:
	var a := v.size()
	for q in p:
		v.append(q)
		n.append(nn)
		c.append(Color.WHITE)
	_tri(a, a + 1, a + 2)
	_tri(a, a + 2, a + 3)

## A thick strip following the roof's curve.
func _strip(ln: float, x0: float, x1: float, z0: float, z1: float, lo: float, hi: float) -> void:
	var k := 10
	for i in range(k):
		var xa := lerpf(x0, x1, float(i) / k)
		var xb := lerpf(x0, x1, float(i + 1) / k)
		var ya := _y(xa, ln)
		var yb := _y(xb, ln)
		var up := Vector3(ya - yb, xb - xa, 0).normalized()
		_quad([Vector3(xa, ya + hi, z0), Vector3(xb, yb + hi, z0), Vector3(xb, yb + hi, z1), Vector3(xa, ya + hi, z1)], up)
		_quad([Vector3(xa, ya + lo, z0), Vector3(xb, yb + lo, z0), Vector3(xb, yb + lo, z1), Vector3(xa, ya + lo, z1)], -up)
		for s in [[z0, Vector3(0, 0, -1)], [z1, Vector3(0, 0, 1)]]:
			_quad([Vector3(xa, ya + lo, s[0]), Vector3(xb, yb + lo, s[0]), Vector3(xb, yb + hi, s[0]), Vector3(xa, ya + hi, s[0])], s[1])
	var ye := _y(x1, ln)
	_quad([Vector3(x1, ye + lo, z0), Vector3(x1, ye + lo, z1), Vector3(x1, ye + hi, z1), Vector3(x1, ye + hi, z0)], Vector3.RIGHT)

func _tiles(ln: float, wid: float, col: Color, tile: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var rows := int(round(ln / (tile * 0.8)))
	var step := ln / rows
	var cols := int(round(wid / tile))
	var tw := wid / cols
	var hz := wid / 2.0
	var thick := tile * 0.13
	for r in range(rows):
		var xe := ln + tile * 0.12 - r * step
		var odd := r % 2
		for k in range(cols + odd):
			var zc := -hz + (k + (0.0 if odd else 0.5)) * tw
			var tone := rng.randf()
			var cc := col.lightened(0.1 * tone) if tone > 0.45 else col.darkened(0.14 * (0.45 - tone) / 0.45)
			cc.h = fposmod(cc.h + rng.randf_range(-0.012, 0.012), 1.0)
			var base := v.size()
			# four rows of points: tucked under the row above, middle, rounded rim, and lip
			for j in range(4):
				for i in range(5):
					var s := (i - 2) / 2.0
					var bow := (1.0 - sqrt(maxf(0.0, 1.0 - s * s * 0.92))) * tw * 0.52
					var f: float = [0.0, 0.6, 1.0, 1.0][j]
					var x := maxf(xe - step * 1.5 * (1.0 - f) - bow * f, 0.0)
					var y := _y(x, ln) + thick * (0.25 + 1.0 * f) + tile * 0.05 * (1.0 - s * s)
					if j == 3:
						y -= thick * 1.25
						x -= tile * 0.02
					v.append(Vector3(x, y, clampf(zc + s * tw * 0.495, -hz, hz)))
					n.append([Vector3(-0.08, 1, s * 0.28), Vector3(-0.05, 1, s * 0.28), Vector3(0.55, 1, s * 0.6), Vector3(1, 0.05, s * 0.8)][j].normalized())
					c.append(cc.darkened([0.42, 0.06, 0.0, 0.3][j]))
			for j in range(3):
				for i in range(4):
					var a := base + j * 5 + i
					_tri(a, a + 1, a + 6)
					_tri(a, a + 6, a + 5)
