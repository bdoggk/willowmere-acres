extends CharacterBody3D
## A drivable tractor with swappable implements.

const HALF := Vector2(1.25, 2.2)   # half the width and length of the solid body
const MID_Z := 0.1                 # its middle sits a touch forward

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
	bs.size = Vector3(HALF.x * 2.0, 2.6, HALF.y * 2.0)
	cs.shape = bs
	cs.position = Vector3(0, 1.3, MID_Z)
	add_child(cs)
	_build()
	set_imp(imp)

func _build() -> void:
	# the sculpted body and wheels; shading is baked into the vertex colours
	var model: Node3D = (load("res://models/tractor.scn") as PackedScene).instantiate()
	add_child(model)
	var lamp := _soft("fff3cc", 0.15)
	lamp.emission_enabled = true
	lamp.emission = Color("ffe9a8")
	lamp.emission_energy_multiplier = 0.2
	lights.append(lamp)
	var mats := {"paint": _soft("f08a3c", 0.32), "accent": _soft("d96a2c", 0.36), "cream": _soft("fbf0d8", 0.4), "dark": _soft("4a4650", 0.55),
		"tyre": _soft("45424a", 0.85), "hub": _soft("fbf0d8", 0.4), "seat": _soft("8a5a44", 0.7), "chrome": _soft("d5d9de", 0.25, 0.7), "lamp": lamp}
	for n in model.get_children():
		for mi in n.get_children():
			mi.material_override = mats[String(mi.name)]
	for s in ["l", "r"]:
		rear_wheels.append(model.get_node("rear_" + s))
		var fw: Node3D = model.get_node("front_" + s)
		var piv := Node3D.new()
		piv.position = fw.position
		add_child(piv)
		fw.owner = null
		fw.reparent(piv, false)
		fw.position = Vector3.ZERO
		front_pivots.append(piv)
		front_wheels.append(fw)
	seat = Node3D.new()
	seat.position = Vector3(0, 1.55, -1.0)
	add_child(seat)
	# a windscreen, open at the sides so you can see who is driving
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.75, 0.9, 0.97, 0.22)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	B.box(self, Vector3(1.2, 1.3, 0.03), Vector3(0, 2.5, -0.1), glass, Vector3(-0.08, 0, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dark := B.mat("4a4650", 0.55)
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
	# implements: chunky, soft-edged and brightly painted
	var steel := B.mat("b9c0c8", 0.35, 0.7)
	var orange := B.paint_mat("f08a3c")
	var cream := B.paint_mat("fbf0d8")
	var rear := Node3D.new()
	rear.position = Vector3(0, 0, -2.6)
	add_child(rear)
	var plow := Node3D.new()
	rear.add_child(plow)
	_slab(plow, Vector3(5.7, 0.28, 0.34), Vector3(0, 0.95, 0), orange, 0.13)
	for ex in [-2.85, 2.85]:
		B.sphere(plow, 0.19, Vector3(ex, 0.95, 0), cream)
	for k in range(6):
		var x := -2.5 + k * 1.0
		_slab(plow, Vector3(0.16, 0.95, 0.2), Vector3(x, 0.52, -0.1), orange, 0.07, Vector3(-0.35, 0, 0))
		_slab(plow, Vector3(0.42, 0.12, 0.62), Vector3(x + 0.1, 0.12, -0.2), steel, 0.055, Vector3(0, 0.5, 0.4))
	imp_nodes["plow"] = plow
	var seeder := Node3D.new()
	rear.add_child(seeder)
	# five round-bellied seed hoppers in a row, each with a lid and knob
	for k in range(5):
		var x := -2.28 + k * 1.14
		_slab(seeder, Vector3(1.08, 0.86, 1.05), Vector3(x, 1.4, -0.4), B.paint_mat("f2c14e"), 0.24)
		_slab(seeder, Vector3(1.0, 0.16, 0.98), Vector3(x, 1.85, -0.4), cream, 0.075)
		B.sphere(seeder, 0.08, Vector3(x, 1.97, -0.4), orange)
	_slab(seeder, Vector3(5.7, 0.2, 0.26), Vector3(0, 0.86, -0.4), dark, 0.09)
	for k in range(10):
		var x := -2.5 + k * 0.555
		B.cyl(seeder, 0.27, 0.27, 0.08, Vector3(x, 0.3, -0.4), steel, Vector3(0, 0, PI / 2.0), 14)
		B.cyl(seeder, 0.07, 0.07, 0.11, Vector3(x, 0.3, -0.4), orange, Vector3(0, 0, PI / 2.0), 10)
		_slab(seeder, Vector3(0.09, 0.6, 0.09), Vector3(x, 0.6, -0.4), dark, 0.04)
	imp_nodes["seeder"] = seeder
	var sprayer := Node3D.new()
	rear.add_child(sprayer)
	B.capsule(sprayer, 0.66, 2.0, Vector3(0, 1.6, -0.5), B.mat("eaf4f4", 0.3), Vector3(PI / 2.0, 0, 0))
	for z in [-0.95, -0.05]:
		B.cyl(sprayer, 0.68, 0.68, 0.12, Vector3(0, 1.6, z), orange, Vector3(PI / 2.0, 0, 0), 24)
	B.cyl(sprayer, 0.18, 0.2, 0.14, Vector3(0, 2.28, -0.5), B.paint_mat("5fa8c8"), Vector3.ZERO, 14)
	_slab(sprayer, Vector3(6.2, 0.14, 0.14), Vector3(0, 0.9, -1.2), dark, 0.065)
	for k in range(12):
		B.cyl(sprayer, 0.035, 0.06, 0.2, Vector3(-2.9 + k * 0.53, 0.78, -1.2), B.paint_mat("5fa8c8"), Vector3.ZERO, 8)
	imp_nodes["sprayer"] = sprayer
	var front := Node3D.new()
	front.position = Vector3(0, 0, 2.9)
	add_child(front)
	var header := Node3D.new()
	front.add_child(header)
	_slab(header, Vector3(6.2, 0.24, 1.3), Vector3(0, 0.25, 0.2), orange, 0.1)
	_slab(header, Vector3(6.2, 0.95, 0.26), Vector3(0, 0.72, -0.4), orange, 0.12)
	for sx in [-3.05, 3.05]:
		_slab(header, Vector3(0.24, 1.05, 1.5), Vector3(sx, 0.62, 0.2), cream, 0.11)
	reel = Node3D.new()
	reel.position = Vector3(0, 1.0, 0.3)
	header.add_child(reel)
	B.cyl(reel, 0.08, 0.08, 5.9, Vector3.ZERO, dark, Vector3(0, 0, PI / 2.0), 8)
	for k in range(5):
		var a := k * TAU / 5.0
		_slab(reel, Vector3(5.8, 0.1, 0.1), Vector3(0, 0.42 * cos(a), 0.42 * sin(a)), B.mat("f2dfae"), 0.045)
	for k in range(14):
		B.cyl(header, 0.02, 0.055, 0.6, Vector3(-2.9 + k * 0.446, 0.25, 0.98), steel, Vector3(PI / 2.0, 0, 0), 8)
	imp_nodes["harvester"] = header
	B.no_gi(self)

static func _soft(hex: String, rough: float, metal: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.vertex_color_use_as_albedo = true
	m.roughness = rough
	m.metallic = metal
	if rough < 0.5 and metal == 0.0:
		m.clearcoat_enabled = true
		m.clearcoat = 0.5
		m.clearcoat_roughness = 0.2
	return m

## A box with generously rounded edges.
func _slab(p: Node3D, size: Vector3, pos: Vector3, m: Material, r: float, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return B.mesh_inst(p, B.round_box(size, r), pos, m, rot)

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
