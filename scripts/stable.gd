extends Room
## Inside the dairy barn: four stalls with name boards, a milking corner and a hay loft.
## Milk waiting to be collected stands in bottles on the shelf.

const NAMES := ["Clover", "Maple", "Daisy", "Biscuit Jr."]
const AnimalScript := preload("res://scripts/animal.gd")

var herd: Array = []
var bottles: Array = []
var plates: Array = []

func build() -> void:
	name = "Stable"
	half = Vector2(6.4, 5.0)
	tall = 5.0
	begin(m.BARN)
	outside = m.BARN + Vector3(0, 0, 9.0)
	dog_spot = Vector3(3.3, 0, 4.1)
	dog_lift = 0.06
	var honey := B.mat("d9a875", 0.75)
	var beam := B.mat("b98352", 0.75)
	var white := B.mat("fdf8ec", 0.65)
	B.mesh_inst(self, B.box_mesh(Vector3(13.4, 0.2, 10.6)), Vector3(0, -0.1, 0), B.tmat("planks", "d3a477", 0.7, 0.95))
	B.mesh_inst(self, B.box_mesh(Vector3(13.4, 0.2, 10.6)), Vector3(0, tall + 0.1, 0), B.tmat("planks", "e6c396", 0.6, 0.95))
	walls(B.mat("cf7a62", 0.9))
	# rounded wall boards with a cream rail, so the red doesn't feel flat
	for sd in [[Vector3(0, 0, -half.y), half.x * 2.0, 0.0], [Vector3(0, 0, half.y), half.x * 2.0, PI], [Vector3(-half.x, 0, 0), half.y * 2.0, PI / 2.0], [Vector3(half.x, 0, 0), half.y * 2.0, -PI / 2.0]]:
		var g := _group(sd[0], sd[2])
		var ln: float = sd[1]
		var n := int(ln / 0.42)
		for k in range(n):
			_soft(g, Vector3(ln / n - 0.015, tall, 0.06), Vector3(-ln * 0.5 + (k + 0.5) * ln / n, tall * 0.5, 0.02), B.mat("d98570" if k % 2 else "d27c67", 0.9), 0.025)
		_soft(g, Vector3(ln, 0.16, 0.12), Vector3(0, 1.3, 0.05), white, 0.04)
		_soft(g, Vector3(ln, 0.2, 0.12), Vector3(0, 0.1, 0.05), white, 0.04)
	# posts, braces and beams
	for x in [-6.2, 6.2]:
		for z in [-1.9, 2.2]:
			_soft(self, Vector3(0.3, tall, 0.3), Vector3(x, tall * 0.5, z), beam, 0.07)
			_soft(self, Vector3(0.2, 1.5, 0.2), Vector3(x - signf(x) * 0.5, tall - 0.75, z), beam, 0.05, Vector3(0, 0, -signf(x) * 0.78))
	for z in [-1.9, 2.2]:
		_soft(self, Vector3(12.8, 0.32, 0.32), Vector3(0, tall - 0.2, z), beam, 0.08)
	_stalls(honey, white)
	_loft(honey, beam)
	_dairy(honey, white)
	_window(Vector3(-half.x + 0.09, 2.35, 1.0), PI / 2.0, 1.5, 1.2, "f7e3b0")
	_window(Vector3(half.x - 0.09, 2.5, 3.5), -PI / 2.0, 1.3, 1.1, "f7e3b0")
	door(2.6, 3.0, "8fb8b4", "a5cfc0")
	bulbs(Vector3(-6.1, tall - 0.45, 2.2), Vector3(6.1, tall - 0.45, 2.2), 4, 20)
	lantern(Vector3(-2.2, 3.1, 1.0), 9.0, 1.7, 2.5, true)
	lantern(Vector3(2.6, 3.1, 0.2), 9.0, 1.7, 2.3)
	# feed bin, bales and pegs along the left
	feed_bin(Vector3(-half.x + 0.55, 0, -0.75), PI / 2.0, "8fb8b4")
	_spot(Vector3(-half.x + 0.55, 0, -0.75), 2.3, "Check the feed bin", func(): m.hud.open("barn"))
	hay_bale(Vector3(-5.5, 0, 3.6), 0.2, 1.15)
	hay_bale(Vector3(-4.2, 0, 4.2), 1.4, 1.15)
	hay_bale(Vector3(-5.3, 0.62, 3.75), 0.5, 1.1)
	B.solid(self, Vector3(2.3, 1.3, 1.4), Vector3(-5.1, 0.6, 3.95))
	var pg := _group(Vector3(-2.9, 0, half.y), PI)
	_soft(pg, Vector3(1.9, 0.14, 0.06), Vector3(0, 2.0, 0.08), honey, 0.025)
	for k in range(4):
		B.cyl(pg, 0.022, 0.03, 0.14, Vector3(-0.72 + k * 0.48, 2.0, 0.16), honey, Vector3(PI / 2.0 - 0.2, 0, 0), 10)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.17
	ring.outer_radius = 0.21
	for k in range(3):
		B.mesh_inst(pg, ring, Vector3(-0.72, 1.8 - k * 0.012, 0.17 + k * 0.03), B.mat("e8cf9f", 0.95), Vector3(PI / 2.0, 0, 0))
	_soft(pg, Vector3(0.17, 0.1, 0.3), Vector3(-0.24, 1.84, 0.17), B.mat("e79a8f", 0.7), 0.045, Vector3(PI / 2.0, 0, 0))
	_soft(pg, Vector3(0.14, 0.26, 0.05), Vector3(-0.24, 1.84, 0.23), B.mat("fbeed2", 0.95), 0.02)
	_soft(pg, Vector3(0.36, 0.62, 0.09), Vector3(0.24, 1.66, 0.16), _gingham("8fa7cf", 0.14), 0.04)
	B.cyl(pg, 0.15, 0.11, 0.24, Vector3(0.72, 1.78, 0.22), B.mat("dfe5e6", 0.3, 0.5), Vector3.ZERO, 18)
	# Biscuit's horse blanket
	_soft(self, Vector3(1.25, 0.09, 1.0), Vector3(3.3, 0.045, 4.05), _gingham("e0705e", 0.3), 0.04)
	_lamp(Vector3(0, 2.6, -3.0), "ffd9a8", 7.0, 1.1, 1.0)   # so the cows aren't in the dark under the loft
	finish()

func _stalls(honey: Material, white: Material) -> void:
	var z0 := -half.y
	var front := -2.05
	for k in range(5):
		var x := -5.0 + k * 2.5
		_soft(self, Vector3(0.24, 1.75, 0.24), Vector3(x, 0.87, front), honey, 0.06)
		B.sphere(self, 0.15, Vector3(x, 1.82, front), white, Vector3.ONE, 18)
		for y in [0.45, 0.85, 1.25]:
			_soft(self, Vector3(0.09, 0.24, half.y + front - 0.1), Vector3(x, y, (z0 + front) * 0.5), honey, 0.035)
	for k in range(4):
		var c := -3.75 + k * 2.5
		# a low half-gate, so the cows can say hello over the top
		for y in [0.32, 0.72]:
			_soft(self, Vector3(2.2, 0.22, 0.09), Vector3(c, y, front), white, 0.035)
		for sg in [-1.0, 1.0]:
			_soft(self, Vector3(1.05, 0.14, 0.06), Vector3(c + sg * 0.53, 0.52, front + 0.05), white, 0.025, Vector3(0, 0, sg * 0.36))
		# deep straw and a trough of hay
		B.sphere(self, 1.1, Vector3(c, 0.0, -3.5), B.tmat("straw", "ecc97e", 1.0, 0.95), Vector3(1.0, 0.14, 1.2), 24)
		_soft(self, Vector3(1.5, 0.34, 0.4), Vector3(c, 1.0, z0 + 0.3), honey, 0.05)
		B.sphere(self, 0.6, Vector3(c, 1.17, z0 + 0.3), B.tmat("straw", "b9c46a", 2.0, 0.95), Vector3(1.1, 0.3, 0.3), 18)
		# the name board
		_soft(self, Vector3(1.35, 0.36, 0.08), Vector3(c, 0.52, front + 0.12), B.mat(["f3cf7c", "a9c08a", "e8b9ae", "9fb8dc"][k], 0.75), 0.03)
		var l := Label3D.new()
		l.font = B.font("Fredoka", 600)
		l.font_size = 60
		l.pixel_size = 0.0036
		l.outline_size = 0
		l.modulate = Color("6b4429")
		l.position = Vector3(c, 0.52, front + 0.17)
		add_child(l)
		plates.append(l)
	B.solid(self, Vector3(10.2, 2.4, 0.3), Vector3(0, 1.2, front))
	B.solid(self, Vector3(1.4, 2.4, 0.3), Vector3(-5.7, 1.2, front))
	B.solid(self, Vector3(1.4, 2.4, 0.3), Vector3(5.7, 1.2, front))
	_spot(Vector3(-2.5, 0, front), 2.2, "Brush the cows", _brush)

func _brush() -> void:
	if G.cows == 0:
		m.hud.open("barn")
		return
	G.brush_cows()
	m.player.pet()
	for c in herd:
		c.set_meta("glad", 2.5)
		m.hearts(c.global_position + Vector3(0, 1.7, 0.9), 3)

func _loft(honey: Material, beam: Material) -> void:
	# a shelf of hay over the stalls, reached by a ladder
	_soft(self, Vector3(12.7, 0.16, 2.5), Vector3(0, 3.0, -3.7), honey, 0.05)
	_soft(self, Vector3(12.7, 0.3, 0.2), Vector3(0, 2.95, -2.45), beam, 0.07)
	for k in range(7):
		hay_bale(Vector3(-4.8 + k * 1.55, 3.08, -3.6 - (k % 2) * 0.25), 0.1 * ((k * 7) % 5 - 2), 1.15)
	for k in range(3):
		hay_bale(Vector3(-3.8 + k * 3.1, 3.7, -3.9), 0.15 * (k - 1), 1.1)
	for sx in [-0.26, 0.26]:
		B.cyl(self, 0.045, 0.045, 3.5, Vector3(5.75 + sx, 1.68, -1.85), honey, Vector3(-0.13, 0, 0), 12)
	for k in range(8):
		B.cyl(self, 0.032, 0.032, 0.55, Vector3(5.75, 0.3 + k * 0.38, -1.67 - (0.3 + k * 0.38) * 0.13 + 0.04), honey, Vector3(0, 0, PI / 2.0), 10)

func _dairy(honey: Material, white: Material) -> void:
	# milking corner on the right: a counter, churns and a shelf of bottles
	var g := _group(Vector3(half.x - 0.45, 0, 1.3), -PI / 2.0)
	_soft(g, Vector3(2.3, 0.85, 0.7), Vector3(0, 0.43, 0), B.mat("fbeed2", 0.7), 0.05)
	_soft(g, Vector3(2.45, 0.09, 0.8), Vector3(0, 0.9, 0.02), honey, 0.035)
	for k in range(3):
		_soft(g, Vector3(0.62, 0.6, 0.05), Vector3(-0.72 + k * 0.72, 0.42, 0.35), B.mat("8fb8b4", 0.7), 0.02)
		B.sphere(g, 0.03, Vector3(-0.72 + k * 0.72 + 0.2, 0.6, 0.39), B.mat("e0b65a", 0.35, 0.6), Vector3.ONE, 10)
	# butter on a dish and a round cheese
	B.cyl(g, 0.2, 0.17, 0.02, Vector3(0.75, 0.955, 0.05), B.mat("9fb8dc", 0.3), Vector3.ZERO, 22)
	_soft(g, Vector3(0.24, 0.1, 0.14), Vector3(0.75, 1.01, 0.05), B.mat("ffe08a", 0.5), 0.02)
	B.cyl(g, 0.19, 0.19, 0.14, Vector3(0.25, 1.015, 0.05), B.mat("f6bf52", 0.55), Vector3.ZERO, 26)
	_soft(g, Vector3(2.3, 0.07, 0.34), Vector3(0, 1.62, -0.2), honey, 0.025)
	for sx in [-0.9, 0.9]:
		_soft(g, Vector3(0.06, 0.28, 0.26), Vector3(sx, 1.47, -0.24), honey, 0.02)
	# one bottle for each waiting to be collected (up to 12)
	var milk := B.mat("fffaf0", 0.18)
	for k in range(12):
		var b := _group(Vector3(-1.02 + (k % 6) * 0.17, 0.945, -0.17 + (k / 6) * 0.18), 0.0, g)
		B.cyl(b, 0.055, 0.06, 0.2, Vector3(0, 0.1, 0), milk, Vector3.ZERO, 16)
		B.cyl(b, 0.028, 0.052, 0.08, Vector3(0, 0.235, 0), milk, Vector3.ZERO, 16)
		B.cyl(b, 0.034, 0.034, 0.035, Vector3(0, 0.285, 0), B.mat(["e0705e", "8fb8b4"][k % 2], 0.6), Vector3.ZERO, 14)
		bottles.append(b)
	for k in range(5):
		var c: String = ["e79a8f", "f3cf7c", "fdf8ec", "8fb8b4", "9fb8dc"][k]
		B.sphere(g, 0.12, Vector3(-0.88 + k * 0.44, 1.75, -0.2), B.mat(c, 0.35), Vector3(1, 0.95, 1), 18)
		B.cyl(g, 0.05, 0.07, 0.1, Vector3(-0.88 + k * 0.44, 1.87, -0.2), B.mat(c, 0.35), Vector3.ZERO, 16)
	B.solid(self, Vector3(0.9, 1.4, 2.4), g.position + Vector3(0, 0.7, 0))
	_spot(g.position, 2.4, "Collect the milk", func():
		G.collect_milk()
		arrive())
	var tin := B.mat("cfd9dc", 0.3, 0.55)
	for p in [Vector3(5.75, 0, 3.0), Vector3(5.2, 0, 3.55), Vector3(5.8, 0, 3.75)]:
		B.cyl(self, 0.24, 0.26, 0.62, p + Vector3(0, 0.31, 0), tin, Vector3.ZERO, 24)
		B.cyl(self, 0.14, 0.24, 0.16, p + Vector3(0, 0.69, 0), tin, Vector3.ZERO, 24)
		B.cyl(self, 0.17, 0.15, 0.12, p + Vector3(0, 0.82, 0), tin, Vector3.ZERO, 24)
		B.cyl(self, 0.265, 0.265, 0.05, p + Vector3(0, 0.45, 0), B.mat("8fb8b4", 0.5), Vector3.ZERO, 24)
	B.solid(self, Vector3(1.2, 1.0, 1.3), Vector3(5.65, 0.5, 3.4))
	# a three-legged stool and a pail
	B.cyl(self, 0.24, 0.24, 0.07, Vector3(4.3, 0.42, 2.0), honey, Vector3.ZERO, 22)
	for k in range(3):
		var a := k * TAU / 3.0
		B.cyl(self, 0.03, 0.026, 0.42, Vector3(4.3 + cos(a) * 0.15, 0.2, 2.0 + sin(a) * 0.15), honey, Vector3(sin(a) * 0.15, 0, -cos(a) * 0.15), 10)

## Cows come in to their stalls; the shelf shows the milk that's waiting.
func arrive() -> void:
	while herd.size() < mini(G.cows, 4):
		var k := herd.size()
		var rng := RandomNumberGenerator.new()
		rng.seed = k * 31 + 9          # the same coats as in the pasture
		var c := _group(Vector3(-3.75 + k * 2.5, 0.05, -3.35))
		c.set_meta("p", B.cow(c, rng))
		herd.append(c)
	while herd.size() > G.cows:
		herd.pop_back().queue_free()
	for k in range(plates.size()):
		plates[k].text = NAMES[k] if k < G.cows else "to let"
	for k in range(bottles.size()):
		bottles[k].visible = k < G.milk_wait

func light(delta: float, day_f: float, sun_col: Color, top: Color, hor: Color) -> void:
	super(delta, day_f, sun_col, top, hor)
	var t := Time.get_ticks_msec() / 1000.0
	for k in range(herd.size()):
		var p: Dictionary = herd[k].get_meta("p")
		var glad: float = maxf(0.0, float(herd[k].get_meta("glad", 0.0)) - delta)
		herd[k].set_meta("glad", glad)
		var head: Node3D = p["head"]
		# chewing and looking about; a happy nod after a brush
		head.rotation.x = sin(t * 9.0) * 0.12 if glad > 0.0 else sin(t * 0.7 + k * 2.0) * 0.12
		head.rotation.y = sin(t * 0.43 + k * 1.7) * 0.3
