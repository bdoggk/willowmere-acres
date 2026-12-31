extends Node3D
## Roadside dressing between the farm's main places: a signpost at the junction by the
## farmhouse, lamp posts along the road whose lanterns glow after dusk, scarecrows by
## the fields and a wheelbarrow by the barn. Nothing here blocks walking or driving,
## and every spot is checked against the farm's layout (main._blocked) before use.

const SIGN_AT := Vector3(-5.4, 0, -10.6)

var m: Node3D
var lamp_mat: StandardMaterial3D
var lamp_lights: Array = []

func _init() -> void:
	name = "Props"

func build() -> void:
	var post := B.mat("c98f5c", 0.8)
	var plank := B.mat("fdf3dc", 0.8)
	_signpost(post, plank)
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("fff1c8")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color("ffc56e")
	lamp_mat.emission_energy_multiplier = 0.0
	var iron := B.mat("5f8f8a", 0.55, 0.15)
	var x := -54.0
	while x <= 54.0:
		for z in [-23.0, -11.0]:
			if absf(x) < 8.0:
				continue
			if not m._blocked(x, z, 0.4):
				_lamp(Vector3(x, 0, z), iron, post, 1.0 if z < -15.0 else -1.0)
		x += 15.0
	for p in [Vector3(-24.6, 0, 19.6), Vector3(24.6, 0, 19.6)]:
		if not m._blocked(p.x, p.z, 0.2):
			_scarecrow(p, post)
	var wb: Vector3 = m.BARN + Vector3(9.5, 0, 7.5)
	if not m._blocked(wb.x, wb.z, 0.6):
		_wheelbarrow(wb, post)
	_power_line()
	_distant_farms()

## Neighbouring farmsteads and a chapel out on the hills beyond the farm's edge,
## so the valley reads as lived-in. Low detail: they're only seen from afar.
func _distant_farms() -> void:
	var sites := [
		[Vector2(150, -60), 0.5, "farm"], [Vector2(-160, 30), 2.2, "farm"], [Vector2(40, 175), 3.4, "farm"],
		[Vector2(-90, -165), 1.1, "farm"], [Vector2(175, 120), 4.0, "farm"], [Vector2(120, -170), 0.2, "chapel"],
	]
	var walls := [B.wmat("siding", "e8e0cc", 0.5, 0.85, 1.0, 0.6), B.wmat("siding", "d8c49a", 0.5, 0.85, 1.0, 0.6), B.wmat("siding", "c9d2d6", 0.5, 0.85, 1.0, 0.6)]
	var barn_m := B.wmat("boards", "cf5a45", 0.5, 0.85, 1.0, 0.8)
	var stone := B.wmat("stone", "aaa498", 0.7, 0.9, 1.4, 0.8)
	for i in range(sites.size()):
		var s: Array = sites[i]
		var at: Vector2 = s[0]
		var n := Node3D.new()
		n.position = Vector3(at.x, float(m._height(at.x, at.y)) - 0.4, at.y)
		n.rotation.y = float(s[1])
		add_child(n)
		if s[2] == "chapel":
			B.box(n, Vector3(7, 6, 12), Vector3(0, 1.5, 0), stone)
			Roofs.gable(n, 7, 12, 3.5, 4.5, stone, "7d6a72", 0.4, 1.3)
			B.box(n, Vector3(3, 9, 3), Vector3(0, 3.0, 7.2), stone)
			B.cyl(n, 0.0, 2.1, 6.0, Vector3(0, 10.5, 7.2), B.mat("7d6a72", 0.8), Vector3.ZERO, 4)
			B.box(n, Vector3(1.0, 1.6, 0.1), Vector3(0, 6.0, 8.75), B.mat("2a2624"))
			continue
		# a plinth sinks into sloping ground so nothing floats
		B.box(n, Vector3(9, 3, 7), Vector3(0, -0.6, 0), stone)
		B.box(n, Vector3(8, 4, 6), Vector3(0, 2.4, 0), walls[i % walls.size()])
		Roofs.gable(n, 8, 6, 2.6, 4.4, walls[i % walls.size()], ["d9705a", "5b93a0", "7d6a72"][i % 3], 0.4, 1.2)
		for wx in [-2.2, 2.2]:
			B.box(n, Vector3(1.2, 1.1, 0.1), Vector3(wx, 2.6, 3.02), m.window_mat)
		B.box(n, Vector3(10, 4, 9), Vector3(14, -0.2, 2), stone)
		B.box(n, Vector3(9, 6, 8), Vector3(14, 3.0, 2), barn_m)
		Roofs.gable(n, 9, 8, 3.6, 6.0, barn_m, "7d6a72", 0.4, 1.3)
		B.cyl(n, 2.0, 2.0, 11, Vector3(20.5, 5.0, -2), B.mat("dce8ec", 0.5), Vector3.ZERO, 16)
		B.sphere(n, 2.05, Vector3(20.5, 10.5, -2), B.mat("d9705a", 0.5), Vector3(1, 0.45, 1), 16)

## A country power line: wooden poles marching in from the northern hills, between the
## pig and sheep pens beside the sheep fence, ending in a service drop to the back of the farmhouse.
## The spots were checked by hand against the pens, sty, sheep shed and farmhouse.
func _power_line() -> void:
	var pole_m := B.mat("a9825f", 0.9)
	var arm_m := B.mat("96704f", 0.9)
	var glass := B.mat("7fa89a", 0.15, 0.1)
	var tops := []
	var zs := [-44.0, -59.0, -74.0, -89.0, -104.0, -119.0, -135.0, -152.0, -170.0]
	for i in range(zs.size()):
		var z: float = zs[i]
		# hugs the outside of the sheep pen fence, then drifts gently as it leaves the farm
		var x := -2.7 if z >= -89.0 else -2.7 - (z + 89.0) * 0.05
		var gy: float = m._height(x, z)
		var p := Node3D.new()
		p.position = Vector3(x, gy - 0.1, z)
		p.rotation.y = 0.06
		add_child(p)
		B.cyl(p, 0.11, 0.15, 8.2, Vector3(0, 4.1, 0), pole_m, Vector3.ZERO, 10)
		B.box(p, Vector3(2.1, 0.13, 0.13), Vector3(0, 7.5, 0.16), arm_m)
		for sx in [-0.8, 0.8]:
			B.box(p, Vector3(0.05, 0.05, 0.7), Vector3(sx * 0.6, 7.25, 0.16), B.mat("4a4440", 0.6, 0.4), Vector3(0, 0, sx * 1.1))
		var pts := []
		for ix in [-0.85, 0.0, 0.85]:
			var iy := 7.65 if ix != 0.0 else 8.35
			var iz := 0.16 if ix != 0.0 else 0.0
			B.cyl(p, 0.035, 0.06, 0.18, Vector3(ix, iy - 0.05, iz), glass, Vector3.ZERO, 8)
			pts.append(p.position + Basis(Vector3.UP, p.rotation.y) * Vector3(ix, iy + 0.04, iz))
		# a grey transformer can on the pole nearest the house
		if i == 0:
			B.cyl(p, 0.28, 0.28, 0.8, Vector3(0, 6.3, -0.32), B.mat("a5cfc0", 0.6), Vector3.ZERO, 22)
			B.cyl(p, 0.3, 0.3, 0.05, Vector3(0, 6.72, -0.32), B.mat("fdf6e6", 0.6), Vector3.ZERO, 22)
		tops.append(pts)
	var parts := []
	for i in range(tops.size() - 1):
		for w in range(3):
			_wire(parts, tops[i][w], tops[i + 1][w], 0.55)
	# service drop from the transformer to a bracket on the back of the farmhouse
	var bracket: Vector3 = m.HOUSE + Vector3(-5.4, 4.5, -4.62)
	B.box(self, Vector3(0.06, 0.4, 0.14), bracket + Vector3(0, -0.1, 0.06), B.mat("4a4440", 0.6, 0.4))
	_wire(parts, Vector3(-2.7, 6.55, -44.3), bracket, 0.35)
	var wire_m := B.mat("1e1c1a", 0.6, 0.2)
	var mi := MeshInstance3D.new()
	mi.mesh = B.merge(parts)
	mi.material_override = wire_m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

## A sagging wire between two points as a chain of thin cylinders.
func _wire(parts: Array, a: Vector3, e: Vector3, sag: float) -> void:
	var n := 10
	var seg := B.cyl_mesh(0.016, 0.016, 1.0, 4)
	var prev := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(e, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var d := p - prev
		var bas := Basis(Quaternion(Vector3.UP, d.normalized())) * Basis.from_scale(Vector3(1, d.length(), 1))
		parts.append([seg, Transform3D(bas, prev + d * 0.5), Color(0.12, 0.11, 0.1)])
		prev = p

func _signpost(post: Material, plank: Material) -> void:
	var s := Node3D.new()
	s.position = SIGN_AT
	add_child(s)
	B.mesh_inst(s, B.round_cyl(0.1, 0.12, 2.7, 18), Vector3(0, 1.35, 0), post)
	B.sphere(s, 0.17, Vector3(0, 2.78, 0), B.mat("e0705e", 0.6), Vector3.ONE, 22)
	for k in range(7):
		var a := k * TAU / 7.0
		B.mesh_inst(s, Nature.pebble(k), Vector3(cos(a) * 0.42, 0.04, sin(a) * 0.42), B.mat("d9cdb8", 0.9), Vector3(0, a, 0)).scale = Vector3(0.2, 0.13, 0.17)
	Nature.wild(s, Vector3.ZERO, 0.32, 10, 0.4)
	var dests := [["Market", Vector3(28, 0, -27)], ["Woodlot", Vector3(-71, 0, 64)], ["Pond", Vector3(70, 0, 52)], ["Farmhouse", Vector3(0, 0, -32)]]
	for k in range(dests.size()):
		var target: Vector3 = dests[k][1]
		var d := target - SIGN_AT
		var arm := Node3D.new()
		arm.position = Vector3(0, 2.45 - k * 0.35, 0)
		# the board points along its local +x toward the destination
		arm.rotation.y = atan2(-d.z, d.x)
		s.add_child(arm)
		var paint := B.mat(["f0b5a6", "a9d0b0", "a9cfe0", "f3cf7c"][k], 0.8)
		B.mesh_inst(arm, B.round_box(Vector3(1.15, 0.29, 0.07), 0.03), Vector3(0.52, 0, 0), paint)
		B.mesh_inst(arm, B.round_box(Vector3(0.205, 0.205, 0.066), 0.028), Vector3(1.09, 0, 0), paint, Vector3(0, 0, PI / 4.0))
		for side in [1.0, -1.0]:
			var l := Label3D.new()
			l.font = B.font("Fredoka", 600)
			l.text = String(dests[k][0]).to_upper()
			l.font_size = 30
			l.pixel_size = 0.0045
			l.modulate = Color("6b4429")
			l.outline_size = 0
			l.double_sided = false
			l.position = Vector3(0.56, 0, 0.038 * side)
			l.rotation.y = 0.0 if side > 0.0 else PI
			arm.add_child(l)

func _lamp(p: Vector3, iron: Material, post: Material, face: float) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	# a turned post with a curly arm and a round-bellied lantern
	B.mesh_inst(n, B.round_cyl(0.08, 0.1, 3.0, 16), Vector3(0, 1.5, 0), iron)
	B.mesh_inst(n, B.round_cyl(0.17, 0.2, 0.3, 18), Vector3(0, 0.14, 0), iron)
	B.sphere(n, 0.12, Vector3(0, 3.06, 0), iron, Vector3.ONE, 18)
	B.cyl(n, 0.13, 0.13, 0.05, Vector3(0, 2.2, 0), iron, Vector3.ZERO, 18)
	for k in range(6):
		var a0 := k * PI / 6.0
		var a1 := (k + 1) * PI / 6.0
		var p0 := Vector3(0, 2.75 + sin(a0) * 0.28, face * (0.3 - cos(a0) * 0.3))
		var p1 := Vector3(0, 2.75 + sin(a1) * 0.28, face * (0.3 - cos(a1) * 0.3))
		var seg := B.cyl(n, 0.032, 0.032, p0.distance_to(p1) + 0.02, (p0 + p1) * 0.5, iron, Vector3.ZERO, 10)
		seg.basis = Basis(Quaternion(Vector3.UP, (p1 - p0).normalized()))
	B.cyl(n, 0.05, 0.2, 0.13, Vector3(0, 2.7, face * 0.6), iron, Vector3.ZERO, 20)
	var glass := B.sphere(n, 0.16, Vector3(0, 2.53, face * 0.6), lamp_mat, Vector3(1, 1.05, 1), 20)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.cyl(n, 0.12, 0.08, 0.06, Vector3(0, 2.37, face * 0.6), iron, Vector3.ZERO, 18)
	var l := OmniLight3D.new()
	l.light_color = Color("ffc979")
	l.omni_range = 8.0
	l.omni_attenuation = 1.2
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 15.0
	l.position = Vector3(0, 2.25, face * 0.6)
	l.visible = false
	n.add_child(l)
	lamp_lights.append(l)

func _scarecrow(p: Vector3, post: Material) -> void:
	var s := Node3D.new()
	s.position = p
	s.rotation.y = 0.4 if p.x < 0.0 else -0.4
	add_child(s)
	# a friendly fellow: patched dungarees, straw hands, rosy cheeks and a floppy hat
	var straw := B.mat("f0d08c", 0.95)
	var sack := B.tmat("fabric", "f3dcae", 2.0, 0.95)
	var denim := B.tmat("fabric", "7f9fcf", 1.5, 0.95)
	var shirt := B.tmat("fabric", "e0705e", 1.5, 0.95)
	B.mesh_inst(s, B.round_cyl(0.06, 0.07, 2.0, 14), Vector3(0, 1.0, 0), post)
	B.mesh_inst(s, B.round_box(Vector3(0.62, 0.72, 0.42), 0.19), Vector3(0, 1.38, 0), shirt)
	B.mesh_inst(s, B.round_box(Vector3(0.66, 0.62, 0.46), 0.18), Vector3(0, 1.04, 0), denim)
	B.mesh_inst(s, B.round_box(Vector3(0.4, 0.34, 0.1), 0.05), Vector3(0, 1.42, 0.19), denim)
	B.mesh_inst(s, B.round_box(Vector3(0.2, 0.18, 0.05), 0.022), Vector3(0.14, 1.02, 0.235), B.mat("f3cf7c", 0.9), Vector3(0, 0, 0.15))
	for sx in [-1.0, 1.0]:
		B.mesh_inst(s, B.round_box(Vector3(0.09, 0.44, 0.07), 0.03), Vector3(sx * 0.17, 1.62, 0.17), denim, Vector3(-0.35, 0, 0))
		B.sphere(s, 0.035, Vector3(sx * 0.14, 1.53, 0.25), B.mat("f3cf7c", 0.5), Vector3(1, 1, 0.5), 12)
		B.mesh_inst(s, B.round_cyl(0.13, 0.16, 0.68, 16), Vector3(sx * 0.56, 1.56, 0), shirt, Vector3(0, 0, -sx * 1.45))
		B.mesh_inst(s, B.round_box(Vector3(0.24, 0.42, 0.3), 0.1), Vector3(sx * 0.17, 0.66, 0), denim)
		for j in range(7):
			var a := j * TAU / 7.0
			B.cyl(s, 0.035, 0.012, 0.26, Vector3(sx * 1.0, 1.61 + sin(a) * 0.06, cos(a) * 0.06), straw, Vector3(cos(a) * 0.35, 0, -sx * (PI / 2.0 - sin(a) * 0.35)), 7)
			B.cyl(s, 0.012, 0.035, 0.22, Vector3(sx * 0.17 + cos(a) * 0.06, 0.4, sin(a) * 0.06), straw, Vector3(sin(a) * -0.3, 0, cos(a) * 0.3), 7)
	for j in range(12):
		var a := j * TAU / 12.0
		B.cyl(s, 0.045, 0.012, 0.2, Vector3(cos(a) * 0.17, 1.73, sin(a) * 0.15), straw, Vector3(sin(a) * 1.2, 0, -cos(a) * 1.2), 7)
	B.sphere(s, 0.33, Vector3(0, 2.03, 0), sack, Vector3(1.05, 0.96, 0.98), 28)
	for ex in [-0.12, 0.12]:
		B.sphere(s, 0.042, Vector3(ex, 2.07, 0.31), B.mat("4a3230", 0.3), Vector3(1, 1.25, 0.5), 14)
		B.sphere(s, 0.055, Vector3(ex * 1.6, 1.96, 0.27), B.mat("f2a79e", 0.9), Vector3(1, 0.75, 0.4), 14)
	B.sphere(s, 0.045, Vector3(0, 1.99, 0.34), B.mat("f0a04c", 0.8), Vector3(1, 0.9, 1.3), 14)
	for j in range(7):
		var a := lerpf(-0.9, 0.9, j / 6.0)
		B.sphere(s, 0.014, Vector3(sin(a) * 0.13, 1.96 - cos(a) * 0.085, 0.305), B.mat("4a3230", 0.6), Vector3.ONE, 8)
	var hat := B.tmat("straw", "ecc264", 3.0, 0.95)
	B.mesh_inst(s, B.round_cyl(0.52, 0.56, 0.07, 30), Vector3(0, 2.22, -0.02), hat, Vector3(-0.1, 0, 0.08))
	B.mesh_inst(s, B.round_cyl(0.2, 0.31, 0.34, 26), Vector3(-0.02, 2.37, -0.04), hat, Vector3(-0.16, 0, 0.14))
	B.cyl(s, 0.305, 0.32, 0.09, Vector3(0, 2.28, -0.03), B.mat("8fbfb0", 0.85), Vector3(-0.1, 0, 0.08), 26)
	Nature.wild(s, Vector3(0.24, 2.26, 0.2), 0.05, 3, 0.16, "round", ["ff9fc4", "fff6e8", "ffd84f"])
	# a crow who isn't the least bit scared
	var crow := B.mat("5a5470", 0.8)
	B.sphere(s, 0.1, Vector3(-0.72, 1.79, 0), crow, Vector3(1.25, 0.95, 0.9), 16)
	B.sphere(s, 0.075, Vector3(-0.63, 1.9, 0), crow, Vector3.ONE, 16)
	B.cyl(s, 0.0, 0.028, 0.08, Vector3(-0.54, 1.895, 0), B.mat("f0a04c", 0.7), Vector3(0, 0, -PI / 2.0), 10)
	B.sphere(s, 0.013, Vector3(-0.6, 1.925, 0.06), B.mat("fffaf0", 0.3), Vector3.ONE, 8)
	B.mesh_inst(s, B.round_box(Vector3(0.16, 0.03, 0.08), 0.013), Vector3(-0.87, 1.8, 0), crow, Vector3(0, 0, -0.25))

func _wheelbarrow(p: Vector3, post: Material) -> void:
	var w := Node3D.new()
	w.position = p
	w.rotation.y = 2.1
	add_child(w)
	var tin := B.mat("8fbfb0", 0.55)
	B.box(w, Vector3(0.7, 0.04, 0.9), Vector3(0, 0.5, 0), tin)
	for sz in [-0.45, 0.45]:
		B.box(w, Vector3(0.7, 0.3, 0.04), Vector3(0, 0.64, sz), tin, Vector3(sz * 0.4, 0, 0))
	for sx in [-0.35, 0.35]:
		B.box(w, Vector3(0.04, 0.3, 0.9), Vector3(sx, 0.64, 0), tin, Vector3(0, 0, -sx * 0.6))
		B.box(w, Vector3(0.05, 0.05, 1.7), Vector3(sx * 0.8, 0.45, -0.2), post, Vector3(-0.15, 0, 0))
		B.box(w, Vector3(0.04, 0.4, 0.04), Vector3(sx * 0.8, 0.2, -0.45), post)
	B.cyl(w, 0.22, 0.22, 0.08, Vector3(0, 0.22, 0.65), B.mat("2a2624", 0.9), Vector3(0, 0, PI / 2.0), 14)
	B.box(w, Vector3(0.6, 0.18, 0.8), Vector3(0, 0.7, 0), B.tmat("straw", "ecc97e", 1.5, 0.95))

func _process(_delta: float) -> void:
	if lamp_mat:
		var dk: float = 1.0 - float(m.day_f)
		lamp_mat.emission_energy_multiplier = 3.2 * dk
		for l in lamp_lights:
			(l as OmniLight3D).light_energy = 2.2 * dk
			(l as OmniLight3D).visible = dk > 0.05
