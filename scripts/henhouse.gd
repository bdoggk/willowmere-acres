extends Room
## Inside the chicken coop: nest boxes, a roosting ladder and hens pottering in the straw.
## The eggs in the nests are the ones waiting to be collected.

const AnimalScript := preload("res://scripts/animal.gd")

var hens: Array = []
var eggs: Array = []
var sitters: Array = []

func build() -> void:
	name = "Henhouse"
	half = Vector2(4.0, 3.3)
	tall = 3.4
	begin(m.COOP)
	outside = m.COOP + Vector3(-1.4, 0, 4.8)
	dog_spot = Vector3(2.9, 0, 2.6)
	dog_lift = 0.03
	var honey := B.mat("d9a875", 0.75)
	var white := B.mat("fdf8ec", 0.65)
	var straw := B.tmat("straw", "f0d08c", 0.8, 0.95)
	B.mesh_inst(self, B.box_mesh(Vector3(8.6, 0.2, 7.2)), Vector3(0, -0.1, 0), straw)
	B.mesh_inst(self, B.box_mesh(Vector3(8.6, 0.2, 7.2)), Vector3(0, tall + 0.1, 0), B.mat("fbf3e2", 0.95))
	walls(B.mat("f3dc9e", 0.9))
	for sd in [[Vector3(0, 0, -half.y), half.x * 2.0, 0.0], [Vector3(0, 0, half.y), half.x * 2.0, PI], [Vector3(-half.x, 0, 0), half.y * 2.0, PI / 2.0], [Vector3(half.x, 0, 0), half.y * 2.0, -PI / 2.0]]:
		var g := _group(sd[0], sd[2])
		var ln: float = sd[1]
		var n := int(ln / 0.4)
		for k in range(n):
			_soft(g, Vector3(ln / n - 0.014, tall, 0.05), Vector3(-ln * 0.5 + (k + 0.5) * ln / n, tall * 0.5, 0.015), B.mat("f7e3ae" if k % 2 else "f3dca0", 0.9), 0.022)
		_soft(g, Vector3(ln, 0.2, 0.1), Vector3(0, 0.1, 0.05), white, 0.035)
		_soft(g, Vector3(ln, 0.18, 0.14), Vector3(0, tall - 0.08, 0.05), white, 0.05)
	for z in [-1.2, 1.4]:
		_soft(self, Vector3(8.0, 0.22, 0.22), Vector3(0, tall - 0.13, z), honey, 0.06)
	_nests(honey, white, straw)
	_perches(honey)
	_window(Vector3(half.x - 0.08, 1.95, -0.6), -PI / 2.0, 1.4, 1.1, "e8a59a")
	_window(Vector3(-half.x + 0.08, 2.05, 1.6), PI / 2.0, 1.1, 1.0, "e8a59a")
	door(1.7, 2.45, "d9705a", "e58670")
	bulbs(Vector3(-3.8, tall - 0.35, 1.4), Vector3(3.8, tall - 0.35, 1.4), 3, 15)
	lantern(Vector3(0.6, 2.35, 0.1), 7.0, 0.8, 2.1, true)
	feed_bin(Vector3(half.x - 0.5, 0, 0.75), -PI / 2.0, "8fb8b4")
	_spot(Vector3(half.x - 0.5, 0, 0.75), 2.0, "Check the feed bin", func(): m.hud.open("coop"))
	# a red-capped water fount and a dish of grain on the floor
	B.cyl(self, 0.3, 0.32, 0.09, Vector3(-1.6, 0.05, 1.1), B.mat("e0705e", 0.5), Vector3.ZERO, 26)
	B.cyl(self, 0.25, 0.25, 0.02, Vector3(-1.6, 0.095, 1.1), B.mat("a9d3de", 0.12), Vector3.ZERO, 26)
	B.cyl(self, 0.17, 0.2, 0.36, Vector3(-1.6, 0.27, 1.1), B.mat("e6f1f2", 0.2), Vector3.ZERO, 24)
	B.sphere(self, 0.17, Vector3(-1.6, 0.45, 1.1), B.mat("e0705e", 0.45), Vector3(1, 0.6, 1), 22)
	B.cyl(self, 0.32, 0.24, 0.1, Vector3(1.5, 0.05, 1.3), B.mat("9fb8dc", 0.45), Vector3.ZERO, 26)
	B.sphere(self, 0.27, Vector3(1.5, 0.07, 1.3), B.tmat("straw", "ecc264", 4.0, 0.95), Vector3(1, 0.24, 1), 20)
	# loose drifts of straw
	for k in range(9):
		var a := k * 2.4
		B.sphere(self, 0.55, Vector3(cos(a) * (1.2 + k * 0.26), 0.0, sin(a) * (0.8 + k * 0.2)), straw, Vector3(1.2, 0.1, 0.9), 16)
	_picture(Vector3(2.3, 1.9, half.y - 0.09), PI, 0.8, 0.6, "cfe6ee", 2)
	_picture(Vector3(-2.3, 1.9, half.y - 0.09), PI, 0.6, 0.6, "fbeed2", 1)
	hay_bale(Vector3(-3.2, 0, 2.7), 0.1, 1.0)
	B.solid(self, Vector3(1.1, 1.0, 0.7), Vector3(-3.2, 0.5, 2.7))
	finish()

func _nests(honey: Material, white: Material, straw: Material) -> void:
	var g := _group(Vector3(0.75, 0, -half.y + 0.38))
	var paint := ["e8b9ae", "a9c4b0", "9fb8dc", "f3cf7c"]
	_soft(g, Vector3(5.1, 0.5, 0.7), Vector3(0, 0.25, 0), white, 0.05)
	for r in range(2):
		for k in range(4):
			var c := Vector3(-1.86 + k * 1.24, 0.5 + r * 0.95, 0)
			_soft(g, Vector3(1.2, 0.9, 0.08), c + Vector3(0, 0.45, -0.3), B.mat("b98352", 0.9), 0.02)
			for sx in [-0.59, 0.59]:
				_soft(g, Vector3(0.08, 0.92, 0.72), c + Vector3(sx, 0.46, 0), honey, 0.025)
			_soft(g, Vector3(1.24, 0.08, 0.74), c + Vector3(0, 0.02, 0), honey, 0.025)
			_soft(g, Vector3(1.24, 0.24, 0.07), c + Vector3(0, 0.12, 0.35), B.mat(paint[(k + r) % 4], 0.75), 0.028)
			# a scalloped little pelmet
			for q in range(4):
				B.cyl(g, 0.145, 0.145, 0.04, c + Vector3(-0.43 + q * 0.288, 0.88, 0.35), B.mat(paint[(k + r) % 4], 0.75), Vector3(PI / 2.0, 0, 0), 16)
			B.sphere(g, 0.5, c + Vector3(0, 0.1, 0), straw, Vector3(1.05, 0.36, 0.6), 20)
			for q in range(2):
				var e := B.sphere(g, 0.085, c + Vector3(-0.12 + q * 0.22, 0.32, 0.12), B.mat(["fdf3e2", "e8b98f", "cfe0d4"][(k + q + r) % 3], 0.4), Vector3(1, 0.86, 0.86), 16)
				e.rotation = Vector3(0, q * 1.1 + k, 0.2)
				eggs.append(e)
	_soft(g, Vector3(5.15, 0.1, 0.85), Vector3(0, 2.42, 0.02), B.mat("e0705e", 0.75), 0.04)
	B.solid(self, Vector3(5.1, 2.4, 0.8), g.position + Vector3(0, 1.2, 0))
	_spot(g.position + Vector3(0.7, 0, 0.3), 2.0, "Collect the eggs", func():
		G.collect_eggs()
		arrive())
	# fill the boxes from the middle of the lower row outwards, so eggs are easy to spot
	var order := [2, 4, 3, 5, 0, 6, 1, 7, 10, 12, 11, 13, 8, 14, 9, 15]
	var sorted := []
	for i in order:
		sorted.append(eggs[i])
	eggs = sorted

func _perches(honey: Material) -> void:
	# a wide roosting ladder leaning in the left corner
	var g := _group(Vector3(-half.x + 0.75, 0, -1.4), PI / 2.0)
	for sx in [-1.0, 1.0]:
		_soft(g, Vector3(0.12, 2.1, 0.12), Vector3(sx, 0.95, -0.05), honey, 0.04, Vector3(-0.6, 0, 0))
	for k in range(4):
		B.cyl(g, 0.05, 0.05, 2.3, Vector3(0, 0.35 + k * 0.42, 0.36 - k * 0.285), B.mat("c98f5c", 0.8), Vector3(0, 0, PI / 2.0), 14)
	B.solid(self, Vector3(1.4, 2.0, 2.4), g.position + Vector3(-0.05, 1.0, 0))
	_spot(Vector3(-1.2, 0, -0.5), 1.7, "Cuddle the hens", _cuddle)

func _cuddle() -> void:
	if G.chickens == 0:
		m.hud.open("coop")
		return
	G.pet_hens()
	m.player.pet()
	for h in hens + sitters:
		h.set_meta("glad", 2.0)
		m.hearts(h.global_position + Vector3(0, 0.6, 0), 2)

## Up to five hens potter about; the rest sit on the perches.
func arrive() -> void:
	var walk := mini(G.chickens, 5)
	while hens.size() < walk:
		var h := Node3D.new()
		h.set_script(AnimalScript)
		add_child(h)
		h.indoor = true
		h.setup("chicken", Rect2(-1.9, -1.3, 3.9, 3.0), hens.size() * 17 + 5)
		hens.append(h)
	while hens.size() > walk:
		hens.pop_back().queue_free()
	while sitters.size() < G.chickens - walk:
		var k := sitters.size()
		var rng := RandomNumberGenerator.new()
		rng.seed = (k + 5) * 17 + 5
		var s := _group(Vector3(-half.x + 0.68 - (k % 2) * 0.15, 0.82 + (k % 2) * 0.42, -2.1 + k * 0.7), PI / 2.0)
		s.set_meta("p", B.chicken(s, rng))
		s.set_meta("y", s.position.y)
		sitters.append(s)
	while sitters.size() > maxi(0, G.chickens - walk):
		sitters.pop_back().queue_free()
	for h in hens:
		h.set_process(true)
	for k in range(eggs.size()):
		eggs[k].visible = k < G.eggs_wait

func depart() -> void:
	for h in hens:
		h.set_process(false)

func light(delta: float, day_f: float, sun_col: Color, top: Color, hor: Color) -> void:
	super(delta, day_f, sun_col, top, hor)
	var t := Time.get_ticks_msec() / 1000.0
	for h in hens + sitters:
		var glad: float = maxf(0.0, float(h.get_meta("glad", 0.0)) - delta)
		h.set_meta("glad", glad)
		h.position.y = float(h.get_meta("y", 0.0)) + (absf(sin(t * 11.0 + h.position.x * 3.0)) * 0.13 if glad > 0.0 else 0.0)
