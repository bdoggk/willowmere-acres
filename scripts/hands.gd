class_name Hands
extends Node3D
## What you see of yourself in first person: a sculpted hand with a rolled-up sleeve, and
## whatever it is holding. Everything is laid out in camera space (-z is forward).
##
## The grip: a handle runs through the hand's origin along its own z axis, thumb end first
## (-z). The palm sits at +x, the wrist at +y, and the fingers wrap underneath and up again.
## Turned a quarter about x, that is a fist round an upright handle with the arm behind it.

const SKIN := "ffc79c"
const REST := Vector3(0.36, -0.33, -0.60)     # where the hand is held
const ELBOW := Vector3(0.52, -0.50, 0.10)     # the sleeve leads back to here

const PET_TIME := 2.4

var pivot: Node3D
var kind := -1
var tip: Node3D                                # end of the fishing rod, where the line starts
var petting := 0.0                             # seconds left of a gentle stroke
var bite := 0.0                                # how hard the rod is twitching (0..1)
var drop := 0.0                                # how far lowered while changing tools
var skin: StandardMaterial3D

func _init() -> void:
	name = "Hands"
	skin = _skin(SKIN)
	_tone()
	pivot = Node3D.new()
	add_child(pivot)

## The same skin as the rest of you, a touch lighter because it is seen so close.
func _tone() -> void:
	var c := Color(String(Wardrobe.now["skin"]))
	skin.albedo_color = Color(minf(c.r * 1.07, 1.0), minf(c.g * 1.03, 1.0), c.b)

func redress() -> void:
	_tone()
	hold(maxi(kind, 0))

func _skin(hex: String) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = Color(hex)
	s.roughness = 0.75
	s.metallic_specular = 0.25
	s.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	s.rim_enabled = true
	s.rim = 0.12
	s.emission_enabled = true          # keeps it warm when the sun is behind you
	s.emission = Color("c86a45")
	s.emission_energy_multiplier = 0.07
	s.disable_receive_shadows = true
	return s

## A soft tapering tube through the points (one radius each), closed with round ends.
func _tube(parent: Node3D, pts: Array, radii: Array, mt: Material, seg: int = 18) -> MeshInstance3D:
	# smooth the bends: points on a Catmull-Rom curve
	var c: Array[Vector3] = []
	var rs: Array[float] = []
	var n := pts.size()
	for i in range(n - 1):
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var d: Vector3 = pts[mini(i + 2, n - 1)]
		for k in range(6):
			var t := k / 6.0
			c.append((pts[i] as Vector3).cubic_interpolate(pts[i + 1], a, d, t))
			rs.append(lerpf(radii[i], radii[i + 1], t))
	c.append(pts[n - 1])
	rs.append(radii[n - 1])
	# round caps: a few shrinking rings beyond each end
	var d0 := (c[0] - c[1]).normalized()
	var d1 := (c[-1] - c[-2]).normalized()
	var r0 := rs[0]
	var r1 := rs[-1]
	var e0 := c[0]
	var e1 := c[-1]
	for k in range(1, 6):
		var a := k / 5.0 * PI / 2.0
		c.insert(0, e0 + d0 * r0 * sin(a))
		rs.insert(0, r0 * maxf(cos(a), 0.001))
		c.append(e1 + d1 * r1 * sin(a))
		rs.append(r1 * maxf(cos(a), 0.001))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := (c[1] - c[0]).cross(Vector3(0.31, 0.77, 0.55)).normalized()
	for i in range(c.size()):
		var tan := (c[mini(i + 1, c.size() - 1)] - c[maxi(i - 1, 0)]).normalized()
		u = (u - tan * u.dot(tan)).normalized()
		var v := tan.cross(u)
		for k in range(seg):
			var a := k * TAU / seg
			var o := u * cos(a) + v * sin(a)
			var slope := 0.0
			if i > 0 and i < c.size() - 1:
				slope = (rs[i - 1] - rs[i + 1]) / maxf(c[i - 1].distance_to(c[i + 1]), 0.0001)
			elif i == 0:
				slope = -50.0
			else:
				slope = 50.0
			st.set_normal((o + tan * slope).normalized())
			st.add_vertex(c[i] + o * rs[i])
	for i in range(c.size() - 1):
		for k in range(seg):
			var a := i * seg + k
			var b := i * seg + (k + 1) % seg
			for q in [a, a + seg, b, b, a + seg, b + seg]:
				st.add_index(q)
	return B.mesh_inst(parent, st.commit(), Vector3.ZERO, mt, Vector3.ZERO, false)

## The hand closed round a handle of radius rb; `at` turns and places it.
func _fist(at: Transform3D, rb: float) -> void:
	var h := Node3D.new()
	h.transform = at
	pivot.add_child(h)
	var r := rb + 0.0145
	for i in range(4):
		var z := -0.036 + i * 0.0255
		var fr: float = [0.0148, 0.0155, 0.015, 0.0132][i]
		var pts := [Vector3(rb + 0.026, 0.028, z * 0.9), Vector3(rb + 0.022, 0.0, z)]
		for a in [-0.75, -1.5, -2.3, -3.05]:
			pts.append(Vector3(cos(a) * r, sin(a) * r, z))
		_tube(h, pts, [fr * 0.95, fr * 1.12, fr * 1.05, fr, fr * 0.96, fr * 0.88], skin)
	# palm and the back of the hand
	var palm := B.sphere(h, 1.0, Vector3(rb + 0.024, 0.036, 0.0), skin, Vector3(0.026, 0.052, 0.054), 30)
	palm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the thumb comes over the top and rests along the handle
	_tube(h, [Vector3(rb + 0.018, 0.052, -0.026), Vector3(rb * 0.8, rb + 0.027, -0.05), Vector3(-rb * 0.55, rb + 0.014, -0.066), Vector3(-rb - 0.01, rb * 0.35, -0.07)], [0.021, 0.0185, 0.0165, 0.0145], skin)
	_forearm(at * Vector3(rb + 0.022, 0.078, 0.004))

## An open, relaxed hand seen from behind: fingers a little curled, thumb to the left.
func _open_hand(at: Transform3D, curl: float = 1.0) -> void:
	var h := Node3D.new()
	h.transform = at
	pivot.add_child(h)
	for i in range(4):
		var x := -0.036 + i * 0.0245
		var ln: float = [0.92, 1.0, 0.95, 0.76][i]
		var sp := (i - 1.5) * 0.012
		_tube(h, [Vector3(x * 0.9, 0.002, 0.03), Vector3(x, 0.006, -0.018), Vector3(x + sp * 0.6, -0.002 * curl, -0.018 - 0.036 * ln), Vector3(x + sp, -0.024 * curl, -0.018 - lerpf(0.074, 0.062, curl) * ln), Vector3(x + sp * 1.1, -0.047 * curl, -0.018 - lerpf(0.105, 0.07, curl) * ln)],
			[0.014, 0.0165, 0.0152, 0.0145, 0.013], skin)
	B.sphere(h, 1.0, Vector3(0, -0.004, 0.018), skin, Vector3(0.052, 0.025, 0.053), 30).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_tube(h, [Vector3(-0.028, -0.006, 0.038), Vector3(-0.055, -0.01, 0.012), Vector3(-0.068, -0.016, -0.018), Vector3(-0.066, -0.025, -0.043)], [0.021, 0.0185, 0.0165, 0.0145], skin)
	_forearm(at * Vector3(0, -0.002, 0.066))

## An ordinary soft material with a touch of its own light, so what you hold doesn't go
## grey when the sun is behind you.
static var _lits := {}
func _lit(hex: String, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [hex, rough, metal]
	if not _lits.has(key):
		var mt := B.mat(hex, rough, metal).duplicate() as StandardMaterial3D
		mt.disable_receive_shadows = true   # or your own shadow turns the hand grey
		mt.emission_enabled = true
		mt.emission = Color(hex)
		mt.emission_energy_multiplier = 0.13
		_lits[key] = mt
	return _lits[key]

## Wrist, then a cream sleeve rolled up into a plump cuff.
func _forearm(wrist: Vector3) -> void:
	var dir := (ELBOW - wrist).normalized()
	_tube(pivot, [wrist - dir * 0.03, wrist + dir * 0.03, wrist + dir * 0.12, wrist + dir * 0.2], [0.032, 0.0315, 0.036, 0.042], skin, 24)
	var d := Wardrobe.now
	var cloth: String = d["main"] if d["outfit"] in Wardrobe.LONG else ("fdf6e6" if d["outfit"] == "whites" else (d["accent"] if d["outfit"] == "cardigan" else d["top"]))
	var shirt := _lit(cloth, 0.95)
	var cuff := _lit(String(d["accent"]) if d["outfit"] == "jumper" else Color(cloth).lightened(0.3).to_html(false), 0.95)
	_tube(pivot, [wrist + dir * 0.17, wrist + dir * 0.3, wrist + dir * 0.75], [0.052, 0.062, 0.085], shirt, 26)
	for k in range(2):
		var ring := TorusMesh.new()
		ring.inner_radius = 0.03
		ring.outer_radius = 0.064 + k * 0.004
		ring.rings = 30
		ring.ring_segments = 16
		var mi := B.mesh_inst(pivot, ring, wrist + dir * (0.155 + k * 0.026), cuff, Vector3.ZERO, false)
		mi.basis = Basis(Quaternion(Vector3.UP, dir))

## Upright handle, leaning `lean` forward, with the arm coming in from behind.
func _upright(pos: Vector3, lean: float, turn: float = 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, PI / 2.0 - lean), pos)

func hold(k: int) -> void:
	kind = k
	drop = 1.0
	tip = null
	for c in pivot.get_children():
		c.queue_free()
	var honey := _lit("d9a875", 0.65)
	var steel := _lit("b9c8cd", 0.35, 0.4)
	var t := Node3D.new()                 # the thing held; y runs up its handle, -z forward
	pivot.add_child(t)
	match k:
		1, 5:
			var lean := 0.5
			var at := _upright(REST + Vector3(0.0, 0.03, 0.0), lean, 0.22)
			t.transform = Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, -lean), at.origin)
			if k == 1:
				# hoe: a long honey handle, coral band and a broad rounded blade
				_tube(t, [Vector3(0, -0.45, 0), Vector3(0, 0.1, 0), Vector3(0, 0.62, 0)], [0.019, 0.018, 0.017], honey)
				B.cyl(t, 0.024, 0.024, 0.07, Vector3(0, 0.6, 0), _lit("e0705e", 0.6), Vector3.ZERO, 18)
				_tube(t, [Vector3(0, 0.62, 0), Vector3(0, 0.675, -0.012), Vector3(0, 0.68, -0.06), Vector3(0, 0.65, -0.1)], [0.012, 0.012, 0.011, 0.01], steel, 12)
				B.mesh_inst(t, B.round_box(Vector3(0.19, 0.13, 0.018), 0.008), Vector3(0, 0.6, -0.115), steel, Vector3(0.25, 0, 0), false)
			else:
				_tube(t, [Vector3(0, -0.2, 0.012), Vector3(0, -0.12, 0), Vector3(0, 0.1, 0.004), Vector3(0, 0.42, 0)], [0.024, 0.019, 0.018, 0.018], honey)
				B.mesh_inst(t, B.round_box(Vector3(0.05, 0.1, 0.1), 0.018), Vector3(0, 0.37, -0.005), _lit("e0705e", 0.55), Vector3.ZERO, false)
				B.mesh_inst(t, B.round_box(Vector3(0.036, 0.13, 0.08), 0.016), Vector3(0, 0.37, -0.075), _lit("e0705e", 0.55), Vector3.ZERO, false)
				B.mesh_inst(t, B.round_box(Vector3(0.024, 0.18, 0.045), 0.011), Vector3(0, 0.365, -0.125), steel, Vector3.ZERO, false)
			_fist(at, 0.018)
		3:
			# watering can: held by the loop at its back, the body well clear of the knuckles
			var tin := _lit("9ad2c0", 0.5)
			var cream := _lit("fdf6e6", 0.55)
			var at := REST + Vector3(0.05, 0.03, 0.0)
			t.transform = Transform3D(Basis(Vector3.UP, 0.34) * Basis(Vector3.RIGHT, -0.06), at)
			var body := Vector3(0, -0.05, -0.23)
			B.mesh_inst(t, B.round_cyl(0.105, 0.128, 0.24, 36), body, tin, Vector3.ZERO, false)
			B.mesh_inst(t, B.round_cyl(0.13, 0.133, 0.035, 36), body + Vector3(0, -0.105, 0), cream, Vector3.ZERO, false)
			B.mesh_inst(t, B.round_cyl(0.113, 0.113, 0.03, 36), body + Vector3(0, 0.112, 0), cream, Vector3.ZERO, false)
			B.cyl(t, 0.092, 0.092, 0.006, body + Vector3(0, 0.127, 0), _lit("7fc6d8", 0.08), Vector3.ZERO, 30)
			# the loop: out from the rim, down past the hand, back in near the foot
			_tube(t, [body + Vector3(0, 0.085, 0.09), Vector3(0, 0.085, -0.045), Vector3(0, 0.07, -0.005), Vector3(0, 0.0, 0.0), Vector3(0, -0.07, -0.004), Vector3(0, -0.105, -0.05), body + Vector3(0, -0.07, 0.115)],
				[0.015, 0.015, 0.0155, 0.0155, 0.0155, 0.015, 0.015], cream, 16)
			# spout and rose
			_tube(t, [body + Vector3(0, -0.06, -0.1), body + Vector3(0, -0.03, -0.18), body + Vector3(0, 0.08, -0.26), body + Vector3(0, 0.14, -0.3)], [0.034, 0.026, 0.02, 0.019], tin, 18)
			var rose := body + Vector3(0, 0.155, -0.312)
			B.mesh_inst(t, B.round_cyl(0.052, 0.024, 0.05, 26), rose, cream, Vector3(-0.62, 0, 0), false)
			# a daisy painted on the side you see
			for q in range(6):
				var a := q * TAU / 6.0
				B.sphere(t, 0.018, body + Vector3(-0.1 , 0.0, 0.058) + Vector3(0.5, 0, 0.87) * sin(a) * 0.026 + Vector3(0, cos(a) * 0.026, 0), cream, Vector3(0.7, 1, 0.7), 12)
			B.sphere(t, 0.015, body + Vector3(-0.107, 0.0, 0.063), _lit("f6c453", 0.6), Vector3.ONE, 12)
			_fist(t.transform * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), 0.0155)
		2, 4:
			# a sack held by its gathered neck
			var seed_sack := k == 2
			var cloth := _lit("f2c983" if seed_sack else "a9c4e8", 0.95)
			var band := _lit("e0705e" if seed_sack else "f3cf7c", 0.8)
			var at := REST + Vector3(0.03, 0.12, -0.02)
			t.transform = Transform3D(Basis(Vector3.UP, 0.28) * Basis(Vector3.RIGHT, -0.12), at)
			_tube(t, [Vector3(0, -0.225, -0.05), Vector3(0, -0.19, -0.05), Vector3(0, -0.13, -0.045), Vector3(0, -0.078, -0.025), Vector3(0, -0.046, -0.006), Vector3(0, 0.0, 0), Vector3(0, 0.05, 0)],
				[0.075, 0.108, 0.112, 0.076, 0.036, 0.021, 0.024], cloth, 30)
			B.mesh_inst(t, B.round_cyl(0.043, 0.047, 0.022, 22), Vector3(0, -0.052, -0.008), band, Vector3(-0.2, 0, 0), false)
			# the ruffled top above the thumb
			for q in range(9):
				var a := q * TAU / 9.0
				B.sphere(t, 0.026, Vector3(cos(a) * 0.034, 0.088 + 0.006 * (q % 2), sin(a) * 0.034), cloth, Vector3(0.8, 1.2, 0.8), 14)
			# a label with a sprout or a sun on it, facing you
			var tag := Node3D.new()
			tag.position = Vector3(-0.04, -0.15, 0.055)
			tag.rotation = Vector3(-0.18, -0.38, 0)
			t.add_child(tag)
			B.mesh_inst(tag, B.round_box(Vector3(0.105, 0.095, 0.022), 0.01), Vector3.ZERO, _lit("fdf6e6", 0.85), Vector3.ZERO, false)
			if seed_sack:
				B.cyl(tag, 0.004, 0.004, 0.04, Vector3(0, -0.015, 0.012), _lit("7fa84e", 0.8), Vector3.ZERO, 8)
				for sx in [-1.0, 1.0]:
					B.sphere(tag, 0.017, Vector3(sx * 0.015, 0.012, 0.011), _lit("8fbf5a", 0.8), Vector3(1.1, 0.65, 0.3), 14).rotation.z = sx * 0.5
			else:
				B.sphere(tag, 0.02, Vector3(0, 0, 0.011), _lit("f6c453", 0.7), Vector3(1, 1, 0.35), 16)
				for q in range(8):
					var a := q * TAU / 8.0
					B.sphere(tag, 0.006, Vector3(cos(a) * 0.031, sin(a) * 0.031, 0.011), _lit("f6c453", 0.7), Vector3(1, 1, 0.4), 8)
			_fist(t.transform * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO), 0.021)
		6:
			# fishing rod: cork grip, a little brass reel and a long springy tip
			var lean := 0.72
			var at := _upright(REST + Vector3(-0.02, 0.03, 0.0), lean, 0.3)
			t.transform = Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, -lean), at.origin)
			_tube(t, [Vector3(0, -0.16, 0), Vector3(0, 0.0, 0), Vector3(0, 0.14, 0)], [0.022, 0.018, 0.017], _lit("e0b684"))
			_tube(t, [Vector3(0, 0.13, 0), Vector3(0, 0.6, 0.0), Vector3(0, 1.05, -0.035), Vector3(0, 1.4, -0.11)], [0.011, 0.008, 0.006, 0.004], _lit("c9785c", 0.5), 12)
			for y in [0.15, 0.55, 0.95]:
				B.cyl(t, 0.014, 0.014, 0.022, Vector3(0, y, -0.005 if y < 0.9 else -0.025), _lit("fdf6e6"), Vector3.ZERO, 14)
			B.mesh_inst(t, B.round_cyl(0.042, 0.042, 0.04, 26), Vector3(-0.012, 0.115, 0.055), _lit("f3cf7c", 0.4, 0.2), Vector3(0, 0, PI / 2.0), false)
			B.cyl(t, 0.006, 0.006, 0.05, Vector3(-0.045, 0.135, 0.055), steel, Vector3(0, 0, PI / 2.0), 10)
			B.sphere(t, 0.013, Vector3(-0.07, 0.135, 0.055), _lit("e0705e", 0.5), Vector3.ONE, 14)
			tip = Node3D.new()
			tip.position = Vector3(0, 1.4, -0.11)
			t.add_child(tip)
			_fist(at, 0.018)
		8:
			# the bug net: a light pole, a coral hoop and a long soft bag
			var lean := 0.62
			var at := _upright(REST + Vector3(0.0, 0.03, 0.0), lean, 0.26)
			t.transform = Transform3D(Basis(Vector3.UP, 0.26) * Basis(Vector3.RIGHT, -lean), at.origin)
			_tube(t, [Vector3(0, -0.3, 0), Vector3(0, 0.2, 0), Vector3(0, 0.72, 0)], [0.018, 0.015, 0.013], honey)
			net_bag(t, Vector3(0, 0.89, 0), 0.17, Vector3(0, 0, -1), _lit("e0705e", 0.5))
			_fist(at, 0.018)
		10:
			# the pickaxe: a stout handle and a curved head, as good as Gus will sell you
			var lean := 0.5
			var at := _upright(REST + Vector3(0.0, 0.03, 0.0), lean, 0.22)
			t.transform = Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, -lean), at.origin)
			var iron := _lit(G.pickaxe()["col"], 0.3, 0.35)
			_tube(t, [Vector3(0, -0.3, 0), Vector3(0, 0.1, 0), Vector3(0, 0.48, 0)], [0.022, 0.019, 0.018], honey)
			_tube(t, [Vector3(0, 0.34, 0.24), Vector3(0, 0.42, 0.14), Vector3(0, 0.45, 0), Vector3(0, 0.42, -0.14), Vector3(0, 0.34, -0.24)], [0.006, 0.022, 0.030, 0.022, 0.006], iron, 14)
			B.mesh_inst(t, B.round_box(Vector3(0.062, 0.085, 0.07), 0.016), Vector3(0, 0.45, 0), _lit("e0705e", 0.55), Vector3.ZERO, false)
			_fist(at, 0.018)
		9:
			# the sketchbook, tipped up so you can see the page, with a pencil across it
			t.transform = Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, 0.55), REST + Vector3(-0.07, 0.10, -0.08))
			B.mesh_inst(t, B.round_box(Vector3(0.25, 0.02, 0.32), 0.008), Vector3.ZERO, _lit("7f9fc4", 0.8), Vector3.ZERO, false)
			B.mesh_inst(t, B.round_box(Vector3(0.232, 0.014, 0.30), 0.005), Vector3(0, 0.014, 0), _lit("fbf3df", 0.95), Vector3.ZERO, false)
			for q in range(5):
				B.sphere(t, 0.011, Vector3(-0.09 + q * 0.045, 0.022, -0.152), steel, Vector3(0.7, 1, 1), 10)
			# a few first lines
			for q in range(9):
				var a := q * 0.62
				B.sphere(t, 0.012, Vector3(-0.03 + cos(a) * 0.045, 0.021, -0.03 + sin(a) * 0.038), _lit("8f7a70", 0.9), Vector3(1.3, 0.08, 0.4), 8).rotation.y = -a + PI / 2.0
			_tube(t, [Vector3(0.05, 0.03, 0.03), Vector3(0.11, 0.07, 0.08)], [0.007, 0.007], _lit("f3cf7c", 0.6), 8)
			_open_hand(Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.35), REST + Vector3(0.0, 0.02, 0.06)), 0.5)
		7:
			_open_hand(Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, 0.35), REST + Vector3(0.02, -0.05, 0.04)), 0.25)
		_:
			_open_hand(Transform3D(Basis(Vector3.UP, 0.3) * Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, 0.35), REST + Vector3(0.02, -0.05, 0.04)))

## A hoop with a soft see-through bag hanging from it towards `hang`.
static func net_bag(t: Node3D, at: Vector3, r: float, hang: Vector3, hoop: Material) -> void:
	var g := Node3D.new()
	g.position = at
	g.basis = Basis(Quaternion(Vector3.DOWN, hang))
	t.add_child(g)
	var tm := TorusMesh.new()
	tm.inner_radius = r - 0.012
	tm.outer_radius = r + 0.012
	tm.rings = 36
	B.mesh_inst(g, tm, Vector3.ZERO, hoop, Vector3.ZERO, false)
	var gauze := StandardMaterial3D.new()
	gauze.albedo_color = Color(0.97, 0.98, 0.94, 0.42)
	gauze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gauze.cull_mode = BaseMaterial3D.CULL_DISABLED
	gauze.roughness = 0.9
	for q in range(5):
		var a := r * cos(q / 5.0 * PI * 0.46)
		var b := r * cos((q + 1) / 5.0 * PI * 0.46)
		var c := CylinderMesh.new()
		c.top_radius = a
		c.bottom_radius = b
		c.height = r * 0.5
		c.radial_segments = 26
		c.cap_top = false
		c.cap_bottom = q == 4
		B.mesh_inst(g, c, Vector3(0, -r * (0.25 + q * 0.5), 0), gauze, Vector3.ZERO, false)

## Sways with your steps, dips when you change tools, and tips forward when you use one.
func pose(delta: float, walk_t: float, moving: bool, swing: float, look_pitch: float) -> void:
	drop = move_toward(drop, 0.0, delta * 4.5)
	var t := G.ticks() / 1000.0
	var bob := sin(walk_t) * 0.012 if moving else 0.0
	var ease_d := drop * drop
	pivot.position = Vector3(bob * 0.7, absf(bob) * 0.8 + sin(t * 1.4) * 0.0025 - ease_d * 0.28, 0)
	# turn about the elbow, so the whole arm moves with the tool
	var s := sin(swing * PI)
	var tip := {1: 0.75, 5: 0.8, 8: 1.0, 6: 0.7, 3: 0.3, 2: 0.3, 4: 0.3}.get(kind, 0.35) as float
	var b := Basis(Vector3.RIGHT, -s * tip * 0.6 + clampf(look_pitch, -0.4, 0.6) * -0.04) * Basis(Vector3.BACK, 0.02 * sin(walk_t * 0.5) if moving else 0.0)
	pivot.basis = b
	# an empty hand reaches out to pick; a tool only leans in
	pivot.position += ELBOW - b * ELBOW + (Vector3(-0.13, 0.17, -0.17) if kind == 0 else Vector3(-0.05, 0.03, -0.12)) * s
	if petting > 0.0:
		petting = maxf(0.0, petting - delta)
		var into := smoothstep(0.0, 0.25, petting) * smoothstep(PET_TIME, PET_TIME - 0.3, petting)
		pivot.position += Vector3(-0.235 + sin(t * 7.0) * 0.05, 0.2 + cos(t * 14.0) * 0.008, -0.17 + sin(t * 7.0) * 0.03) * into
	if bite > 0.0 and kind == 6:
		pivot.position += Vector3(sin(t * 31.0) * 0.004, sin(t * 47.0) * 0.007 - 0.012, 0.0) * bite
