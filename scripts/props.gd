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
	var post := B.wmat("boards", "6a4a35", 1.0, 0.8, 1.0, 0.4)
	var plank := B.tmat("planks", "c9a676", 0.6, 0.85)
	_signpost(post, plank)
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("fff1c8")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color("ffc56e")
	lamp_mat.emission_energy_multiplier = 0.0
	var iron := B.mat("2e2a26", 0.5, 0.6)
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
	var barn_m := B.wmat("boards", "a84a36", 0.5, 0.85, 1.0, 0.8)
	var roof_a := B.mat("5a4a44", 0.8)
	var roof_b := B.tmat("metal", "70767e", 0.12, 0.45, 0.3, 0.6)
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
			B.roof(n, 7, 12, 3.5, 4.5, stone, roof_a, 0.4)
			B.box(n, Vector3(3, 9, 3), Vector3(0, 3.0, 7.2), stone)
			B.cyl(n, 0.0, 2.1, 6.0, Vector3(0, 10.5, 7.2), roof_a, Vector3.ZERO, 4)
			B.box(n, Vector3(1.0, 1.6, 0.1), Vector3(0, 6.0, 8.75), B.mat("2a2624"))
			continue
		# a plinth sinks into sloping ground so nothing floats
		B.box(n, Vector3(9, 3, 7), Vector3(0, -0.6, 0), stone)
		B.box(n, Vector3(8, 4, 6), Vector3(0, 2.4, 0), walls[i % walls.size()])
		B.roof(n, 8, 6, 2.6, 4.4, walls[i % walls.size()], roof_a, 0.4)
		for wx in [-2.2, 2.2]:
			B.box(n, Vector3(1.2, 1.1, 0.1), Vector3(wx, 2.6, 3.02), m.window_mat)
		B.box(n, Vector3(10, 4, 9), Vector3(14, -0.2, 2), stone)
		B.box(n, Vector3(9, 6, 8), Vector3(14, 3.0, 2), barn_m)
		B.roof(n, 9, 8, 3.6, 6.0, barn_m, roof_b, 0.4)
		B.cyl(n, 2.0, 2.0, 11, Vector3(20.5, 5.0, -2), B.tmat("metal", "c8ccd0", 0.3, 0.35, 0.7), Vector3.ZERO, 16)
		B.sphere(n, 2.05, Vector3(20.5, 10.5, -2), B.tmat("metal", "c8ccd0", 0.3, 0.35, 0.7), Vector3(1, 0.45, 1), 16)

## A country power line: wooden poles marching in from the northern hills, between the
## pig and sheep pens beside the sheep fence, ending in a service drop to the back of the farmhouse.
## The spots were checked by hand against the pens, sty, sheep shed and farmhouse.
func _power_line() -> void:
	var pole_m := B.wmat("boards", "6b5640", 1.2, 0.9, 1.0, 0.6)
	var arm_m := B.tmat("planks", "5e4a36", 0.8, 0.9)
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
			B.cyl(p, 0.28, 0.28, 0.8, Vector3(0, 6.3, -0.32), B.mat("8a9096", 0.45, 0.5), Vector3.ZERO, 14)
			B.cyl(p, 0.3, 0.3, 0.05, Vector3(0, 6.72, -0.32), B.mat("7a8086", 0.45, 0.5), Vector3.ZERO, 14)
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
	B.cyl(s, 0.07, 0.09, 2.6, Vector3(0, 1.3, 0), post, Vector3.ZERO, 8)
	B.cyl(s, 0.11, 0.11, 0.06, Vector3(0, 2.62, 0), post, Vector3.ZERO, 8)
	var dests := [["Market", Vector3(28, 0, -27)], ["Woodlot", Vector3(-71, 0, 64)], ["Pond", Vector3(70, 0, 52)], ["Farmhouse", Vector3(0, 0, -32)]]
	for k in range(dests.size()):
		var target: Vector3 = dests[k][1]
		var d := target - SIGN_AT
		var arm := Node3D.new()
		arm.position = Vector3(0, 2.3 - k * 0.32, 0)
		# the board points along its local +x toward the destination
		arm.rotation.y = atan2(-d.z, d.x)
		s.add_child(arm)
		B.box(arm, Vector3(0.95, 0.22, 0.04), Vector3(0.52, 0, 0), plank)
		B.box(arm, Vector3(0.16, 0.16, 0.04), Vector3(1.0, 0, 0), plank, Vector3(0, 0, PI / 4.0))
		for side in [1.0, -1.0]:
			var l := Label3D.new()
			l.text = String(dests[k][0]).to_upper()
			l.font_size = 30
			l.pixel_size = 0.0045
			l.modulate = Color("3a2a1e")
			l.outline_size = 0
			l.double_sided = false
			l.position = Vector3(0.5, 0, 0.025 * side)
			l.rotation.y = 0.0 if side > 0.0 else PI
			arm.add_child(l)

func _lamp(p: Vector3, iron: Material, post: Material, face: float) -> void:
	var n := Node3D.new()
	n.position = p
	add_child(n)
	B.cyl(n, 0.07, 0.1, 3.0, Vector3(0, 1.5, 0), post, Vector3.ZERO, 8)
	B.box(n, Vector3(0.06, 0.06, 0.7), Vector3(0, 2.9, face * 0.3), iron)
	B.box(n, Vector3(0.04, 0.4, 0.04), Vector3(0, 2.75, face * 0.12), iron, Vector3(face * 0.8, 0, 0))
	B.cyl(n, 0.012, 0.012, 0.16, Vector3(0, 2.8, face * 0.6), iron, Vector3.ZERO, 4)
	B.box(n, Vector3(0.22, 0.04, 0.22), Vector3(0, 2.7, face * 0.6), iron)
	var glass := B.box(n, Vector3(0.16, 0.24, 0.16), Vector3(0, 2.56, face * 0.6), lamp_mat)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.box(n, Vector3(0.2, 0.03, 0.2), Vector3(0, 2.43, face * 0.6), iron)
	var l := OmniLight3D.new()
	l.light_color = Color("ffc979")
	l.omni_range = 8.0
	l.omni_attenuation = 1.2
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	l.distance_fade_length = 15.0
	l.position = Vector3(0, 2.35, face * 0.6)
	l.visible = false
	n.add_child(l)
	lamp_lights.append(l)

func _scarecrow(p: Vector3, post: Material) -> void:
	var s := Node3D.new()
	s.position = p
	s.rotation.y = 0.4 if p.x < 0.0 else -0.4
	add_child(s)
	B.cyl(s, 0.05, 0.06, 2.1, Vector3(0, 1.05, 0), post, Vector3.ZERO, 6)
	B.cyl(s, 0.04, 0.04, 1.6, Vector3(0, 1.55, 0), post, Vector3(0, 0, PI / 2.0), 6)
	var shirt := B.tmat("fabric", "8a4a3a", 1.5, 0.95)
	B.box(s, Vector3(0.5, 0.6, 0.26), Vector3(0, 1.4, 0), shirt)
	for sx in [-1.0, 1.0]:
		B.box(s, Vector3(0.5, 0.17, 0.2), Vector3(sx * 0.48, 1.55, 0), shirt)
		for j in range(4):
			B.cyl(s, 0.004, 0.006, 0.18, Vector3(sx * (0.76 + j * 0.01), 1.52 + j * 0.02, -0.04 + j * 0.03), B.mat("d8b866", 0.9), Vector3(0, 0, sx * (1.2 + j * 0.15)), 3)
	B.box(s, Vector3(0.44, 0.35, 0.24), Vector3(0, 0.95, 0), B.tmat("fabric", "4a5a7a", 1.5, 0.95))
	B.sphere(s, 0.19, Vector3(0, 1.95, 0), B.tmat("fabric", "d9c08a", 2.0, 0.95), Vector3(1, 1.05, 1), 12)
	for ex in [-0.07, 0.07]:
		B.sphere(s, 0.025, Vector3(ex, 1.99, 0.17), B.mat("2a2420"), Vector3.ONE, 6)
	B.cyl(s, 0.32, 0.32, 0.03, Vector3(0, 2.1, 0), B.mat("c9a35a", 0.9), Vector3(0.1, 0, 0), 14)
	B.cyl(s, 0.15, 0.17, 0.2, Vector3(0, 2.2, 0), B.mat("c9a35a", 0.9), Vector3(0.1, 0, 0), 12)

func _wheelbarrow(p: Vector3, post: Material) -> void:
	var w := Node3D.new()
	w.position = p
	w.rotation.y = 2.1
	add_child(w)
	var tin := B.mat("5f7a8a", 0.5, 0.5)
	B.box(w, Vector3(0.7, 0.04, 0.9), Vector3(0, 0.5, 0), tin)
	for sz in [-0.45, 0.45]:
		B.box(w, Vector3(0.7, 0.3, 0.04), Vector3(0, 0.64, sz), tin, Vector3(sz * 0.4, 0, 0))
	for sx in [-0.35, 0.35]:
		B.box(w, Vector3(0.04, 0.3, 0.9), Vector3(sx, 0.64, 0), tin, Vector3(0, 0, -sx * 0.6))
		B.box(w, Vector3(0.05, 0.05, 1.7), Vector3(sx * 0.8, 0.45, -0.2), post, Vector3(-0.15, 0, 0))
		B.box(w, Vector3(0.04, 0.4, 0.04), Vector3(sx * 0.8, 0.2, -0.45), post)
	B.cyl(w, 0.22, 0.22, 0.08, Vector3(0, 0.22, 0.65), B.mat("2a2624", 0.9), Vector3(0, 0, PI / 2.0), 14)
	B.box(w, Vector3(0.6, 0.18, 0.8), Vector3(0, 0.7, 0), B.mat("d8b866", 0.95))

func _process(_delta: float) -> void:
	if lamp_mat:
		var dk: float = 1.0 - float(m.day_f)
		lamp_mat.emission_energy_multiplier = 3.2 * dk
		for l in lamp_lights:
			(l as OmniLight3D).light_energy = 2.2 * dk
			(l as OmniLight3D).visible = dk > 0.05
