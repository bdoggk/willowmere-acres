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
