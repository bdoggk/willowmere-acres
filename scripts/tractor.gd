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
var trim: Node3D
var flag: Node3D
var teddy: Node3D
var smoke: CPUParticles3D
var mist: CPUParticles3D
var dusts: Array = []
var spin: Array = []          # seeder discs
var running := false          # someone is at the wheel
var _bob := 0.0
const ROOF := Rect2(-0.95, -1.95, 1.9, 2.0)   # the canopy from above: x, z
const ROOF_Y := 3.2
const NOSE_Z := 1.95
const PIPE := Vector3(0.5, 3.0, 0.8)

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
	_trim(model, dark)
	_implements(dark)
	B.no_gi(self)

## The homely touches: a scalloped awning, bunting colours, a teddy riding along,
## mirrors, tail lamps, a milk churn and a flower on the bonnet.
func _trim(model: Node3D, dark: Material) -> void:
	trim = Node3D.new()
	add_child(trim)
	var cream := B.paint_mat("fbf0d8")
	var coral := B.paint_mat("e0705e")
	var honey := B.mat("d9a875", 0.8)
	var brass := B.mat("e8bd55", 0.3, 0.6)
	# scallops all round the roof (its edge sits at y 3.2)
	var half := Vector2(ROOF.size.x * 0.5, ROOF.size.y * 0.5)
	var mid := ROOF.get_center()
	for side in range(4):
		var along := half.x if side < 2 else half.y
		var n := int(round(along * 2.0 / 0.3))
		for k in range(n):
			var q := -along + (k + 0.5) * along * 2.0 / n
			var at := Vector3(mid.x + q, ROOF_Y, mid.y + (half.y + 0.09 if side == 0 else -half.y)) if side < 2 else Vector3(mid.x + (half.x if side == 2 else -half.x), ROOF_Y, mid.y + q)
			B.cyl(trim, along / n * 1.02, along / n * 1.02, 0.035, at, cream if k % 2 else coral, Vector3(PI / 2.0, 0, 0) if side < 2 else Vector3(0, 0, PI / 2.0), 22)
	# round mirrors out on stalks
	for sx in [-1.0, 1.0]:
		B.cyl(trim, 0.018, 0.018, 0.36, Vector3(sx * 0.78, 2.42, 0.0), dark, Vector3(0, 0, PI / 2.0), 8)
		B.cyl(trim, 0.13, 0.13, 0.05, Vector3(sx * 1.0, 2.46, 0.0), coral, Vector3(PI / 2.0, 0, 0), 24)
		B.cyl(trim, 0.105, 0.105, 0.012, Vector3(sx * 1.0, 2.46, -0.03), B.mat("cfe6ee", 0.08, 0.4), Vector3(PI / 2.0, 0, 0), 24)
	# tail lamps on the mudguards
	var red := _soft("e8503f", 0.2)
	red.emission_enabled = true
	red.emission = Color("ff5a40")
	red.emission_energy_multiplier = 0.2
	lights.append(red)
	for sx in [-1.0, 1.0]:
		B.sphere(trim, 0.085, Vector3(sx * 0.98, 1.42, -1.93), red, Vector3(1, 1, 0.55), 20)
	# number plate
	_slab(trim, Vector3(0.62, 0.22, 0.03), Vector3(0, 1.5, -1.8), cream, 0.014)
	var l := Label3D.new()
	l.font = B.font("Fredoka", 600)
	l.text = "ACRE 1"
	l.font_size = 40
	l.pixel_size = 0.0035
	l.modulate = Color("6a4a35")
	l.outline_size = 0
	l.position = Vector3(0, 1.5, -1.82)
	l.rotation.y = PI
	trim.add_child(l)
	# a whip aerial with a pennant that streams behind
	B.cyl(trim, 0.008, 0.014, 1.0, Vector3(-mid.x - half.x + 0.12, ROOF_Y + 0.5, mid.y - half.y + 0.12), dark, Vector3.ZERO, 8)
	flag = Node3D.new()
	flag.position = Vector3(-mid.x - half.x + 0.12, ROOF_Y + 0.88, mid.y - half.y + 0.12)
	trim.add_child(flag)
	for k in range(4):
		_slab(flag, Vector3(0.02, 0.21 - k * 0.05, 0.12), Vector3(0, 0, -0.07 - k * 0.1), coral if k % 2 == 0 else cream, 0.009)
	# a teddy strapped beside the seat
	teddy = Node3D.new()
	teddy.position = Vector3(0.0, 1.98, 0.42)
	trim.add_child(teddy)
	var fur := B.mat("c98f5c", 0.95)
	var pale := B.mat("f0d2a8", 0.95)
	B.sphere(teddy, 0.1, Vector3(0, 0.08, 0), fur, Vector3(1, 1.05, 0.9), 20)
	B.sphere(teddy, 0.066, Vector3(0, 0.08, 0.045), pale, Vector3(1, 1, 0.7), 16)
	B.sphere(teddy, 0.092, Vector3(0, 0.235, 0.01), fur, Vector3(1.08, 0.95, 0.95), 20)
	B.sphere(teddy, 0.042, Vector3(0, 0.215, 0.085), pale, Vector3(1.1, 0.85, 0.8), 14)
	B.sphere(teddy, 0.014, Vector3(0, 0.23, 0.12), dark, Vector3(1.2, 0.8, 0.8), 10)
	for sx in [-1.0, 1.0]:
		B.sphere(teddy, 0.036, Vector3(sx * 0.075, 0.31, 0), fur, Vector3(1, 1, 0.6), 14)
		B.sphere(teddy, 0.012, Vector3(sx * 0.037, 0.255, 0.088), dark, Vector3.ONE, 10)
		B.sphere(teddy, 0.04, Vector3(sx * 0.1, 0.12, 0.05), fur, Vector3(0.8, 0.8, 1.3), 14)
		B.sphere(teddy, 0.045, Vector3(sx * 0.065, 0.02, 0.1), fur, Vector3(0.9, 0.9, 1.2), 14)
		B.sphere(teddy, 0.032, Vector3(sx * 0.035, 0.16, 0.085), coral, Vector3(1.1, 0.7, 0.5), 12)
	# a milk churn and a crate of apples riding on the footplates
	B.mesh_inst(trim, B.round_cyl(0.11, 0.13, 0.34, 22), Vector3(-0.72, 1.02, 0.15), B.mat("dfe6ea", 0.3, 0.4))
	B.mesh_inst(trim, B.round_cyl(0.075, 0.075, 0.12, 20), Vector3(-0.72, 1.24, 0.15), B.mat("dfe6ea", 0.3, 0.4))
	B.cyl(trim, 0.118, 0.118, 0.04, Vector3(-0.72, 1.06, 0.15), coral, Vector3.ZERO, 22)
	_slab(trim, Vector3(0.3, 0.18, 0.4), Vector3(0.74, 0.95, 0.15), honey, 0.03)
	for k in range(5):
		B.sphere(trim, 0.065, Vector3(0.68 + 0.12 * (k % 2), 1.06 + 0.01 * k, 0.02 + 0.065 * k), B.mat("e2564a" if k % 3 else "9ccc5a", 0.35), Vector3.ONE, 14)
	# a daisy badge on the nose
	for k in range(8):
		var a := k * TAU / 8.0
		B.sphere(trim, 0.045, Vector3(cos(a) * 0.072, 1.9 + sin(a) * 0.072, NOSE_Z), cream, Vector3(1, 1, 0.35), 12)
	B.sphere(trim, 0.045, Vector3(0, 1.9, NOSE_Z + 0.01), brass, Vector3(1, 1, 0.6), 14)
	smoke = _puffs(Color("fdf6ec"), 7, 1.5, 0.1, Vector3(0, 1, 0), 0.7, 0.35)
	smoke.position = PIPE
	trim.add_child(smoke)
	for sx in [-1.0, 1.0]:
		var d := _puffs(Color("d9b98a"), 14, 0.9, 0.16, Vector3(0, 0.6, -1), 1.3, -0.4)
		d.position = Vector3(sx * 0.95, 0.12, -1.5)
		add_child(d)
		dusts.append(d)

## Soft round puffs for the chimney and the wheels.
func _puffs(col: Color, n: int, life: float, size: float, dir: Vector3, vel: float, lift: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	p.direction = dir
	p.spread = 18.0
	p.initial_velocity_min = vel * 0.6
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, lift, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var c := Curve.new()
	c.add_point(Vector2(0.0, 0.35))
	c.add_point(Vector2(0.45, 1.0))
	c.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = c
	p.mesh = B.sph_mesh(size, size * 2.0, 14)
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 1.0
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 0.18
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

## The four machines: chunky, soft-edged and brightly painted, each on its own arms.
func _implements(dark: Material) -> void:
	var steel := B.mat("c6ced6", 0.3, 0.5)
	var orange := B.paint_mat("f08a3c")
	var cream := B.paint_mat("fbf0d8")
	var teal := B.paint_mat("8fbfb0")
	var butter := B.paint_mat("f3cf7c")
	var coral := B.paint_mat("e0705e")
	var rear := Node3D.new()
	rear.position = Vector3(0, 0, -2.6)
	add_child(rear)
	# ---- plough: a teal beam with curved shares that roll the soil over
	var plow := Node3D.new()
	rear.add_child(plow)
	_arms(plow, 0.95, dark)
	B.mesh_inst(plow, B.round_cyl(0.15, 0.15, 5.7, 26), Vector3(0, 0.95, 0), teal, Vector3(0, 0, PI / 2.0))
	for ex in [-2.88, 2.88]:
		B.sphere(plow, 0.2, Vector3(ex, 0.95, 0), butter, Vector3.ONE, 22)
	var share := _share()
	var blade := StandardMaterial3D.new()
	blade.albedo_color = Color("d3dae0")
	blade.roughness = 0.3
	blade.metallic = 0.35
	blade.cull_mode = BaseMaterial3D.CULL_DISABLED
	for k in range(6):
		var x := -2.5 + k * 1.0
		B.cyl(plow, 0.185, 0.185, 0.2, Vector3(x, 0.95, 0), cream, Vector3(0, 0, PI / 2.0), 24)
		_slab(plow, Vector3(0.15, 0.78, 0.17), Vector3(x, 0.6, -0.12), orange, 0.07, Vector3(-0.3, 0, 0))
		B.mesh_inst(plow, share, Vector3(x + 0.1, 0.0, -0.16), blade, Vector3(0, 0.45, 0))
	imp_nodes["plow"] = plow
	# ---- seeder: five round tubs with glass bellies full of seed, over spinning discs
	var seeder := Node3D.new()
	rear.add_child(seeder)
	_arms(seeder, 0.9, dark)
	_slab(seeder, Vector3(5.7, 0.2, 0.3), Vector3(0, 0.9, -0.4), teal, 0.09)
	var seed_m := B.mat("e8b45c", 0.8)
	for k in range(5):
		var x := -2.28 + k * 1.14
		var tub := [butter, coral, butter, coral, butter][k] as Material
		B.mesh_inst(seeder, B.round_cyl(0.5, 0.36, 0.74, 34), Vector3(x, 1.36, -0.4), tub)
		B.cyl(seeder, 0.515, 0.515, 0.07, Vector3(x, 1.7, -0.4), cream, Vector3.ZERO, 34)
		B.sphere(seeder, 0.47, Vector3(x, 1.73, -0.4), tub, Vector3(1, 0.42, 1), 30)
		B.sphere(seeder, 0.075, Vector3(x, 1.95, -0.4), cream, Vector3.ONE, 16)
		# little round window with the seed showing
		B.cyl(seeder, 0.19, 0.19, 0.05, Vector3(x, 1.4, -0.835), cream, Vector3(PI / 2.0 - 0.17, 0, 0), 26)
		B.cyl(seeder, 0.148, 0.148, 0.055, Vector3(x, 1.4, -0.84), B.mat("7a5a3c", 0.4), Vector3(PI / 2.0 - 0.17, 0, 0), 26)
		for j in range(9):
			var q := j * 2.4
			var rr := 0.035 * sqrt(j * 2.0)
			B.sphere(seeder, 0.03, Vector3(x + cos(q) * rr, 1.36 + sin(q) * rr * 0.75, -0.862), seed_m, Vector3(1, 1.2, 0.5), 8)
	for k in range(10):
		var x := -2.5 + k * 0.555
		_slab(seeder, Vector3(0.09, 0.62, 0.09), Vector3(x, 0.62, -0.4), dark, 0.04)
		var disc := Node3D.new()
		disc.position = Vector3(x, 0.29, -0.4)
		seeder.add_child(disc)
		B.mesh_inst(disc, B.round_cyl(0.28, 0.28, 0.09, 26), Vector3.ZERO, steel, Vector3(0, 0, PI / 2.0))
		B.mesh_inst(disc, B.round_cyl(0.1, 0.1, 0.13, 18), Vector3.ZERO, coral, Vector3(0, 0, PI / 2.0))
		for j in range(4):
			B.sphere(disc, 0.03, Vector3(0.05, 0.18 * cos(j * TAU / 4.0), 0.18 * sin(j * TAU / 4.0)), cream, Vector3(0.5, 1, 1), 8)
		spin.append(disc)
	imp_nodes["seeder"] = seeder
	# ---- sprayer: a big round water tank with a raindrop on it and a boom of nozzles
	var sprayer := Node3D.new()
	rear.add_child(sprayer)
	_arms(sprayer, 0.9, dark)
	var blue := B.paint_mat("8fcbe0")
	B.capsule(sprayer, 0.68, 2.1, Vector3(0, 1.62, -0.5), blue, Vector3(0, 0, PI / 2.0))
	for x in [-0.45, 0.45]:
		B.cyl(sprayer, 0.7, 0.7, 0.1, Vector3(x, 1.62, -0.5), cream, Vector3(0, 0, PI / 2.0), 36)
		_slab(sprayer, Vector3(0.14, 0.5, 0.9), Vector3(x, 0.98, -0.5), dark, 0.05)
	B.mesh_inst(sprayer, B.round_cyl(0.2, 0.22, 0.14, 24), Vector3(0, 2.33, -0.5), coral)
	B.sphere(sprayer, 0.06, Vector3(0, 2.43, -0.5), cream, Vector3.ONE, 14)
	for sz in [-1.0, 1.0]:
		B.sphere(sprayer, 0.17, Vector3(0, 1.56, -0.5 + sz * 0.67), cream, Vector3(1, 1, 0.25), 24)
		B.cyl(sprayer, 0.0, 0.142, 0.27, Vector3(0, 1.75, -0.5 + sz * 0.66), cream, Vector3(-sz * 0.12, 0, 0), 22).scale.z = 0.25
	_slab(sprayer, Vector3(6.2, 0.15, 0.15), Vector3(0, 0.95, -1.35), teal, 0.07)
	for ex in [-3.12, 3.12]:
		B.sphere(sprayer, 0.14, Vector3(ex, 0.95, -1.35), butter, Vector3.ONE, 18)
	for sx in [-1.0, 1.0]:
		_slab(sprayer, Vector3(2.1, 0.06, 0.06), Vector3(sx * 1.35, 1.3, -1.3), cream, 0.028, Vector3(0, 0, -sx * 0.32))
	for k in range(12):
		var x := -2.9 + k * 0.53
		B.mesh_inst(sprayer, B.round_cyl(0.045, 0.045, 0.12, 14), Vector3(x, 0.86, -1.35), dark)
		B.cyl(sprayer, 0.035, 0.085, 0.13, Vector3(x, 0.75, -1.35), coral if k % 2 else butter, Vector3.ZERO, 16)
	mist = _mist()
	mist.position = Vector3(0, 0.7, -1.35)
	sprayer.add_child(mist)
	imp_nodes["sprayer"] = sprayer
	# ---- harvester: a rounded header with a paddle reel and pointed dividers at the ends
	var front := Node3D.new()
	front.position = Vector3(0, 0, 2.9)
	add_child(front)
	var header := Node3D.new()
	front.add_child(header)
	_slab(header, Vector3(6.1, 0.22, 1.3), Vector3(0, 0.25, 0.2), teal, 0.1)
	B.mesh_inst(header, B.round_cyl(0.3, 0.3, 6.0, 30), Vector3(0, 0.62, -0.42), coral, Vector3(0, 0, PI / 2.0))
	_slab(header, Vector3(1.1, 0.5, 0.7), Vector3(0, 0.72, -0.8), coral, 0.16)
	for k in range(7):
		B.cyl(header, 0.312, 0.312, 0.1, Vector3(-2.55 + k * 0.85, 0.62, -0.42), cream, Vector3(0, 0, PI / 2.0), 30)
	for sx in [-3.06, 3.06]:
		B.mesh_inst(header, B.round_cyl(0.62, 0.62, 0.16, 36), Vector3(sx, 0.7, 0.18), cream, Vector3(0, 0, PI / 2.0))
		B.mesh_inst(header, B.round_cyl(0.2, 0.2, 0.22, 24), Vector3(sx, 0.95, 0.3), butter, Vector3(0, 0, PI / 2.0))
		B.cyl(header, 0.0, 0.16, 0.8, Vector3(sx, 0.26, 1.15), butter, Vector3(PI / 2.0, 0, 0), 20)
	reel = Node3D.new()
	reel.position = Vector3(0, 0.95, 0.3)
	header.add_child(reel)
	B.mesh_inst(reel, B.round_cyl(0.075, 0.075, 5.9, 18), Vector3.ZERO, dark, Vector3(0, 0, PI / 2.0))
	for k in range(5):
		var a := k * TAU / 5.0
		_slab(reel, Vector3(5.75, 0.2, 0.06), Vector3(0, 0.43 * cos(a), 0.43 * sin(a)), butter if k % 2 else cream, 0.027, Vector3(a, 0, 0))
		for x in [-2.7, -0.9, 0.9, 2.7]:
			_slab(reel, Vector3(0.05, 0.42, 0.05), Vector3(x, 0.21 * cos(a), 0.21 * sin(a)), dark, 0.022, Vector3(a, 0, 0))
	for k in range(14):
		B.cyl(header, 0.015, 0.055, 0.55, Vector3(-2.75 + k * 0.423, 0.22, 1.0), steel, Vector3(PI / 2.0, 0, 0), 12)
	imp_nodes["harvester"] = header

## One plough share: a smooth plate that curls up from the ground and over to the side.
func _share() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := 14
	var cols := 8
	for i in range(rows + 1):
		var v := i / float(rows)
		var a := -0.35 + v * 2.1
		for j in range(cols + 1):
			var u := j / float(cols) - 0.5
			# rounded top corners, and a point where it bites the soil
			var w := 0.62 * (1.0 - 0.45 * pow(maxf(0.0, v - 0.6) / 0.4, 2.0)) * (0.75 + 0.25 * minf(1.0, v * 4.0))
			st.add_vertex(Vector3(u * w + v * 0.14, 0.24 + 0.3 * sin(a) + 0.03 * v, 0.28 - 0.3 * cos(a) - 0.1 * v + 0.18 * u * u))
	for i in range(rows):
		for j in range(cols):
			var q := i * (cols + 1) + j
			for t in [q, q + 1, q + cols + 1, q + 1, q + cols + 2, q + cols + 1]:
				st.add_index(t)
	st.generate_normals()
	return st.commit()

## The lifting arms that join a machine to the back of the tractor.
func _arms(p: Node3D, y: float, dark: Material) -> void:
	for sx in [-0.42, 0.42]:
		B.mesh_inst(p, B.round_cyl(0.055, 0.055, 1.15, 14), Vector3(sx, y - 0.02, 0.5), dark, Vector3(PI / 2.0, 0, 0))
	B.mesh_inst(p, B.round_cyl(0.045, 0.045, 0.95, 14), Vector3(0, y + 0.2, 0.62), dark, Vector3(PI / 2.0 - 0.18, 0, 0))

## A curtain of fine drops from the sprayer's boom.
func _mist() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 150
	p.lifetime = 0.55
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.0, 0.02, 0.05)
	p.direction = Vector3(0, -1, -0.35)
	p.spread = 26.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 1.8
	p.gravity = Vector3(0, -3.0, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.mesh = B.sph_mesh(0.026, 0.06, 8)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("bfe8f6")
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = Color("8fd0ea")
	m.emission_energy_multiplier = 0.35
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p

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
	var maxs := (5.0 if lowered else 11.0) * (1.25 if G.has_skill("tuned_engine") else 1.0)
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
	if imp == "seeder" and lowered:
		for d in spin:
			d.rotation.x += speed * delta / 0.28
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

func _process(delta: float) -> void:
	# chugging: the trim shivers with the engine, the teddy nods and the pennant streams
	var go := clampf(absf(speed) / 8.0, 0.0, 1.0)
	_bob += delta * (9.0 + go * 14.0) * (1.0 if running else 0.0)
	trim.position.y = sin(_bob * 2.0) * (0.004 + 0.008 * go) if running else 0.0
	teddy.rotation.x = sin(_bob) * (0.03 + 0.1 * go) - go * 0.08
	teddy.rotation.z = -steer * 0.35
	flag.rotation.y = sin(G.ticks() * 0.004) * lerpf(0.7, 0.2, go) - steer * go
	flag.rotation.x = lerpf(-0.6, 0.0, clampf(go * 2.0, 0.0, 1.0))
	smoke.emitting = running
	smoke.speed_scale = 0.6 + go
	for d in dusts:
		d.emitting = running and absf(speed) > 2.0 and G.weather != "rain" and G.weather != "snow"
	mist.emitting = running and imp == "sprayer" and lowered and absf(speed) > 0.3
