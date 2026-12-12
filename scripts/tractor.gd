extends CharacterBody3D
## A drivable tractor with swappable implements.

var speed := 0.0
var steer := 0.0
var heading := 0.0
var lowered := false
var imp := "plow"
var rear_wheels := []
var front_wheels := []
var front_pivots := []
var imp_nodes := {}
var imp_y := 0.6
var reel: Node3D
var exhaust_t := 0.0
var lights: Array = []
var beam: SpotLight3D
var seat: Node3D

func _ready() -> void:
	collision_layer = 4
	collision_mask = B.LAYER_SOLID
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.5, 2.6, 4.4)
	cs.shape = bs
	cs.position = Vector3(0, 1.3, 0.1)
	add_child(cs)
	_build()
	set_imp(imp)

func _build() -> void:
	var paint := B.paint_mat("f1efea")
	var accent := B.paint_mat("ee8a2a")
	var dark := B.mat("2c2f35", 0.5)
	var cream := B.paint_mat("efe9dc")
	var tire := B.tmat("fabric", "2b2d31", 2.0, 0.95, 0.0, 0.6)
	var hub := B.paint_mat("ee8a2a")
	B.box(self, Vector3(1.2, 0.65, 3.2), Vector3(0, 1.05, 0.15), dark)
	B.box(self, Vector3(1.15, 0.9, 1.9), Vector3(0, 1.55, 0.95), paint)
	B.box(self, Vector3(0.86, 0.6, 0.1), Vector3(0, 1.48, 1.88), B.mat("1e2024", 0.5))
	for k in range(4):
		B.box(self, Vector3(0.8, 0.05, 0.06), Vector3(0, 1.28 + k * 0.13, 1.94), B.mat("c9ccd2", 0.3, 0.9))
	for sx in [-0.42, 0.42]:
		var l := B.box(self, Vector3(0.24, 0.16, 0.1), Vector3(sx, 1.82, 1.94), B.mat("fff6d8"))
		var lm := StandardMaterial3D.new()
		lm.albedo_color = Color("fff6d8")
		lm.emission_enabled = true
		lm.emission = Color("ffe9a8")
		lm.emission_energy_multiplier = 0.2
		l.material_override = lm
		lights.append(lm)
	# one spotlight between the lamps throws a beam over the ground ahead after dark
	beam = SpotLight3D.new()
	beam.light_color = Color("ffeec8")
	beam.spot_range = 22.0
	beam.spot_angle = 34.0
	beam.spot_attenuation = 0.7
	beam.shadow_enabled = false
	beam.position = Vector3(0, 1.82, 2.0)
	beam.rotation = Vector3(-0.22, PI, 0)
	beam.visible = false
	add_child(beam)
	for sx in [-1.0, 1.0]:
		B.box(self, Vector3(0.04, 0.14, 1.5), Vector3(sx * 0.58, 1.72, 1.0), accent)
	B.box(self, Vector3(1.0, 0.1, 0.4), Vector3(0, 2.02, 1.55), accent)
	B.box(self, Vector3(1.3, 0.25, 1.6), Vector3(0, 1.35, -0.8), paint)
	for p in [Vector3(-0.68, 2.4, -0.05), Vector3(0.68, 2.4, -0.05), Vector3(-0.68, 2.4, -1.5), Vector3(0.68, 2.4, -1.5)]:
		B.box(self, Vector3(0.08, 1.9, 0.08), p, dark)
	B.box(self, Vector3(1.6, 0.12, 1.75), Vector3(0, 3.38, -0.78), cream)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.7, 0.85, 0.95, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic = 0.3
	B.box(self, Vector3(1.32, 1.7, 1.4), Vector3(0, 2.45, -0.78), glass)
	seat = Node3D.new()
	seat.position = Vector3(0, 1.55, -1.0)
	add_child(seat)
	B.box(self, Vector3(0.55, 0.12, 0.5), Vector3(0, 1.55, -1.0), B.mat("3a3a3a"))
	B.box(self, Vector3(0.55, 0.6, 0.1), Vector3(0, 1.85, -1.27), B.mat("3a3a3a"))
	B.cyl(self, 0.18, 0.18, 0.04, Vector3(0, 2.15, -0.4), dark, Vector3(-0.9, 0, 0))
	B.cyl(self, 0.06, 0.07, 1.4, Vector3(0.4, 2.55, 1.45), dark, Vector3.ZERO, 8)
	for sx in [-1.0, 1.0]:
		B.box(self, Vector3(0.62, 0.1, 1.7), Vector3(sx * 0.98, 2.05, -0.8), accent)
		var w := Node3D.new()
		w.position = Vector3(sx * 1.0, 0.95, -0.8)
		add_child(w)
		B.cyl(w, 0.95, 0.95, 0.55, Vector3.ZERO, tire, Vector3(0, 0, PI / 2.0), 24)
		B.cyl(w, 0.55, 0.55, 0.57, Vector3.ZERO, hub, Vector3(0, 0, PI / 2.0), 16)
		# chevron tread: two angled lugs per step round the tyre
		for k in range(16):
			var ta := k * TAU / 16.0
			for side in [-1.0, 1.0]:
				var lug := B.box(w, Vector3(0.3, 0.13, 0.1), Vector3(side * 0.13, 0.93 * cos(ta), 0.93 * sin(ta)), tire)
				lug.basis = Basis(Vector3.RIGHT, ta) * Basis(Vector3.UP, side * 0.5)
		B.cyl(w, 0.2, 0.2, 0.6, Vector3.ZERO, B.mat("3a3d42", 0.5, 0.5), Vector3(0, 0, PI / 2.0), 10)
		rear_wheels.append(w)
		var piv := Node3D.new()
		piv.position = Vector3(sx * 0.85, 0.55, 1.5)
		add_child(piv)
		var fw := Node3D.new()
		piv.add_child(fw)
		B.cyl(fw, 0.55, 0.55, 0.36, Vector3.ZERO, tire, Vector3(0, 0, PI / 2.0), 20)
		B.cyl(fw, 0.32, 0.32, 0.38, Vector3.ZERO, hub, Vector3(0, 0, PI / 2.0), 12)
		for k in range(12):
			var fa := k * TAU / 12.0
			var rib := B.box(fw, Vector3(0.3, 0.07, 0.09), Vector3(0, 0.56 * cos(fa), 0.56 * sin(fa)), tire)
			rib.basis = Basis(Vector3.RIGHT, fa)
		front_pivots.append(piv)
		front_wheels.append(fw)
	# implements
	var rear := Node3D.new()
	rear.position = Vector3(0, 0, -2.6)
	add_child(rear)
	B.box(self, Vector3(0.2, 0.2, 1.0), Vector3(0, 0.9, -2.0), dark)
	var plow := Node3D.new()
	rear.add_child(plow)
	var red := B.paint_mat("e9782a")
	B.box(plow, Vector3(5.6, 0.22, 0.3), Vector3(0, 0.95, 0), red)
	for k in range(6):
		var x := -2.5 + k * 1.0
		B.box(plow, Vector3(0.1, 0.9, 0.12), Vector3(x, 0.5, -0.1), red, Vector3(-0.35, 0, 0))
		B.box(plow, Vector3(0.35, 0.08, 0.55), Vector3(x + 0.1, 0.1, -0.2), B.mat("9aa0a6", 0.35, 0.7), Vector3(0, 0.5, 0.4))
	imp_nodes["plow"] = plow
	var seeder := Node3D.new()
	rear.add_child(seeder)
	B.box(seeder, Vector3(5.6, 0.9, 1.1), Vector3(0, 1.4, -0.4), B.paint_mat("d9b23a"))
	B.box(seeder, Vector3(5.7, 0.12, 1.2), Vector3(0, 1.9, -0.4), B.mat("3a3a3a"))
	B.box(seeder, Vector3(5.6, 0.15, 0.2), Vector3(0, 0.8, -0.4), dark)
	for k in range(10):
		B.cyl(seeder, 0.25, 0.25, 0.05, Vector3(-2.5 + k * 0.55, 0.3, -0.4), B.mat("9aa0a6", 0.35, 0.7), Vector3(0, 0, PI / 2.0), 14)
		B.box(seeder, Vector3(0.05, 0.6, 0.05), Vector3(-2.5 + k * 0.55, 0.6, -0.4), dark)
	imp_nodes["seeder"] = seeder
	var sprayer := Node3D.new()
	rear.add_child(sprayer)
	B.cyl(sprayer, 0.65, 0.65, 1.6, Vector3(0, 1.6, -0.5), B.mat("f2f0ea", 0.3), Vector3(PI / 2.0, 0, 0), 20)
	B.box(sprayer, Vector3(6.2, 0.08, 0.08), Vector3(0, 0.9, -1.2), dark)
	for k in range(12):
		B.box(sprayer, Vector3(0.04, 0.2, 0.04), Vector3(-2.9 + k * 0.53, 0.78, -1.2), B.mat("3f7db8"))
	imp_nodes["sprayer"] = sprayer
	var front := Node3D.new()
	front.position = Vector3(0, 0, 2.9)
	add_child(front)
	var header := Node3D.new()
	front.add_child(header)
	var orange := B.paint_mat("e9782a")
	B.box(header, Vector3(6.2, 0.18, 1.3), Vector3(0, 0.25, 0.2), orange)
	B.box(header, Vector3(6.2, 0.9, 0.15), Vector3(0, 0.7, -0.4), orange)
	for sx in [-3.05, 3.05]:
		B.box(header, Vector3(0.12, 1.0, 1.4), Vector3(sx, 0.6, 0.2), orange)
	reel = Node3D.new()
	reel.position = Vector3(0, 1.0, 0.3)
	header.add_child(reel)
	B.cyl(reel, 0.06, 0.06, 6.0, Vector3.ZERO, dark, Vector3(0, 0, PI / 2.0), 8)
	for k in range(5):
		var a := k * TAU / 5.0
		B.box(reel, Vector3(5.8, 0.05, 0.05), Vector3(0, 0.42 * cos(a), 0.42 * sin(a)), B.mat("e8d9a0"))
	for k in range(14):
		B.box(header, Vector3(0.05, 0.05, 0.6), Vector3(-2.9 + k * 0.45, 0.25, 0.95), B.mat("9aa0a6", 0.35, 0.7))
	imp_nodes["harvester"] = header
	B.box(self, Vector3(0.3, 0.3, 0.8), Vector3(0, 0.9, 2.3), dark)
	B.no_gi(self)

func set_imp(k: String) -> void:
	imp = k
	for n in imp_nodes:
		imp_nodes[n].visible = n == k

func drive(throttle: float, steer_in: float, delta: float) -> void:
	var maxs := 5.0 if lowered else 11.0
	if G.fuel <= 0.0:
		throttle = 0.0
	var target := throttle * (maxs if throttle > 0 else maxs * 0.45)
	var acc := 6.0 if absf(target) > absf(speed) else 9.0
	speed = move_toward(speed, target, acc * delta)
	steer = move_toward(steer, steer_in * 0.6, 2.2 * delta)
	heading += steer * speed * delta * 0.32
	rotation.y = heading
	velocity = Vector3(sin(heading), 0, cos(heading)) * speed
	move_and_slide()
	position.y = 0
	if get_slide_collision_count() > 0:
		speed *= 0.6
	for w in rear_wheels:
		w.rotation.x += speed * delta / 0.95
	for w in front_wheels:
		w.rotation.x += speed * delta / 0.55
	for p in front_pivots:
		p.rotation.y = steer
	var ty := 0.0 if lowered else 0.55
	imp_y = move_toward(imp_y, ty, delta * 1.5)
	for n in imp_nodes:
		imp_nodes[n].position.y = imp_y
	if imp == "harvester" and lowered:
		reel.rotation.x -= delta * 4.0
	if absf(speed) > 0.1:
		G.fuel = maxf(0.0, G.fuel - delta * (0.03 + (0.03 if lowered else 0.0)) * G.fuel_mult() * absf(speed) / 6.0)

func idle(delta: float) -> void:
	speed = move_toward(speed, 0.0, 8.0 * delta)
	steer = move_toward(steer, 0.0, delta)

func work_points() -> Array:
	var lz := 2.9 if imp == "harvester" else -2.9
	var out := []
	for lx in [-2.6, -1.3, 0.0, 1.3, 2.6]:
		out.append(global_transform * Vector3(lx, 0, lz))
	return out

func set_headlights(on: float) -> void:
	for m in lights:
		m.emission_energy_multiplier = 0.2 + on * 3.0
	if beam:
		beam.visible = on > 0.15
		beam.light_energy = on * 4.0
