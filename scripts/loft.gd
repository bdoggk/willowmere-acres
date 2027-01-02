extends "res://scripts/home.gd"
## The room upstairs, under the farmhouse roof. At first it's a dusty loft; once you've done it up
## it has furniture of its own (G.upstairs) and a telescope for finding star pictures. The words,
## the price and the stars are in data/upstairs.json.

const KNEE := 1.8                          # how high the low walls are, front and back
const BOARD := "f2e2c6"
const SCOPE := Vector3(-2.75, 0, -2.3)
const STAIRS := Vector3(4.05, 0, 1.6)      # the hole in the floor

var dressed := -1                          # 0 dusty, 1 done up
var dress: Node3D
var slope_mat: StandardMaterial3D
var wall_mats: Array = []

class Under extends Arrange:
	const BUILT := [[Vector2(4.05, 1.62), Vector2(0.62, 1.5), ""], [Vector2(3.95, -0.5), Vector2(0.65, 0.6), "stairs"],
		[Vector2(-2.75, -2.3), Vector2(0.5, 0.5), "telescope"], [Vector2(-2.1, 3.42), Vector2(1.55, 0.2), "shelf"]]
	const UP := [[2, Vector2(0, 2.05), Vector2(1.5, 1.05)], [1, Vector2(-2.1, 1.4), Vector2(1.6, 0.5)], [3, Vector2(1.6, 1.5), Vector2(1.5, 0.6)]]
	func _init(room: Node3D) -> void:
		super(room)
	func out() -> Array:
		return G.upstairs
	func most() -> int:
		return int(G.LOFT["full"])
	func fixed() -> Array:
		return BUILT
	func hung() -> Array:
		return UP
	func need() -> Array:
		return ["telescope", "stairs"]
	func entry() -> Vector2:
		return Vector2(3.9, -0.6)
	func low(far: Vector2, up: float) -> bool:
		return up > home.roof(far.y) - 0.04

func _init() -> void:
	name = "Loft"

func list() -> Array:
	return G.upstairs if G.loft_done else []

## How high the roof is this far from the ridge.
func roof(z: float) -> float:
	return tall - (tall - KNEE) * clampf(absf(z) / half.y, 0.0, 1.0)

func build() -> void:
	half = Vector2(4.6, 3.6)
	tall = 3.9
	begin(m.HOUSE)
	position.y -= 16.0                     # in truth it's below the living room: the farther from the farm, the less of that is drawn
	outside = m.HOUSE + Vector3(0, 0, 9.5)
	paper_mat = StandardMaterial3D.new()
	quilt_mat = m.home.quilt_mat
	slope_mat = StandardMaterial3D.new()
	slope_mat.roughness = 0.9
	_shell()
	_well()
	_lamp(Vector3(-1.7, 2.75, 0.2), "ffdcae", 6.5, 0.4, 1.35, true)
	_lamp(Vector3(1.7, 2.75, -0.2), "ffdcae", 6.0, 0.35, 1.15)
	fixed_lamps = lamps.duplicate()
	maker = Furnish.new(self)
	arrange = Under.new(self)
	add_child(arrange)
	restyle()
	furnish()
	finish()

func _shell() -> void:
	var hx := half.x
	var hz := half.y
	# the floor, in pieces round the stairwell
	var fl := B.tmat("planks", "e2bd92", 0.85, 0.95)
	var x0 := STAIRS.x - 0.55
	var z0 := 0.2
	var z1 := 3.0
	for q in [[Rect2(-hx - 0.3, -hz - 0.3, x0 + hx + 0.3, hz * 2.0 + 0.6)], [Rect2(x0, -hz - 0.3, hx + 0.3 - x0, z0 + hz + 0.3)], [Rect2(x0, z1, hx + 0.3 - x0, hz + 0.3 - z1)]]:
		var r: Rect2 = q[0]
		B.mesh_inst(self, B.box_mesh(Vector3(r.size.x, 0.2, r.size.y)), Vector3(r.get_center().x, -0.1, r.get_center().y), fl)
	walls(paper_mat)
	# the two slopes of the roof, with rafters and a ridge beam
	var rise := tall - KNEE
	var ln := Vector2(rise, hz).length()
	var ang := atan2(rise, hz)
	var beam := B.mat("b98352", 0.8)
	for s in [-1.0, 1.0]:
		var at := Vector3(0, KNEE + rise * 0.5, s * hz * 0.5)
		var up := Vector3(0, cos(ang), s * sin(ang))
		B.mesh_inst(self, B.box_mesh(Vector3(hx * 2.0 + 0.2, 0.12, ln + 0.3)), at + up * 0.06, slope_mat, Vector3(s * ang, 0, 0))
		B.solid(self, Vector3(hx * 2.0 + 0.4, 0.3, ln + 0.3), at + up * 0.15).rotation.x = s * ang
		for x in [-hx + 0.1, -1.2, 1.9, hx - 0.1]:       # clear of the skylights
			_soft(self, Vector3(0.16, 0.14, ln), at + Vector3(x, 0, 0) - up * 0.05, beam, 0.04, Vector3(s * ang, 0, 0))
	_soft(self, Vector3(hx * 2.0, 0.22, 0.24), Vector3(0, tall - 0.12, 0), beam, 0.06)
	_window(Vector3(-hx, 2.0, 0), PI / 2.0, 1.9, 1.5, "b9a7d9")
	_skylight(-2.75, -1.0)
	_skylight(0.35, -1.0)
	_skylight(0.35, 1.0)

## A window in the slope of the roof: clouds by day, stars by night.
func _skylight(x: float, s: float) -> void:
	var ang := atan2(tall - KNEE, half.y)
	var z := half.y * 0.5
	var g := _group(Vector3(x, roof(z), s * z))
	var along := Vector3(0, sin(ang), -s * cos(ang))
	var right := Vector3(-s, 0, 0)
	g.basis = Basis(right, along, right.cross(along))
	var white := B.mat("fdf8ec", 0.6)
	var vm := ShaderMaterial.new()
	vm.shader = glass[0].shader
	glass.append(vm)
	var pane := QuadMesh.new()
	pane.size = Vector2(1.15, 1.35)
	B.mesh_inst(g, pane, Vector3(0, 0, 0.02), vm, Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		_soft(g, Vector3(0.12, 1.55, 0.14), Vector3(sx * 0.61, 0, 0.05), white, 0.03)
		_soft(g, Vector3(1.34, 0.12, 0.14), Vector3(0, sx * 0.71, 0.05), white, 0.03)
	_soft(g, Vector3(1.15, 0.045, 0.05), Vector3(0, 0, 0.04), white, 0.015)
	_soft(g, Vector3(0.24, 0.04, 0.05), Vector3(0, -0.6, 0.13), B.mat("e0b65a", 0.3, 0.7), 0.015)

## The stairwell: steps going down into lamplight, with a railing round it.
func _well() -> void:
	var white := B.mat("fdf8ec", 0.65)
	var wood := B.mat("c98f5c", 0.6)
	var g := _group(Vector3(STAIRS.x, 0, 0))
	for k in range(8):
		_soft(g, Vector3(1.06, 0.07, 0.36), Vector3(0, -0.26 * (k + 1), 0.36 + k * 0.33), wood, 0.02)
		_soft(g, Vector3(1.06, 0.24, 0.03), Vector3(0, -0.26 * k - 0.15, 0.2 + k * 0.33), white, 0.01)
		_soft(g, Vector3(0.5, 0.02, 0.36), Vector3(0, -0.26 * (k + 1) + 0.045, 0.37 + k * 0.33), _cloth("e79a8f" if k % 2 else "f0b9a8", 2.5), 0.008)
	var side := B.mat("f3e6cb", 0.95)
	for q in [[Vector3(0.06, 2.4, 2.9), Vector3(-0.56, -1.21, 1.6)], [Vector3(0.06, 2.4, 2.9), Vector3(0.57, -1.21, 1.6)], [Vector3(1.15, 2.4, 0.06), Vector3(0, -1.21, 3.02)]]:
		B.mesh_inst(g, B.box_mesh(q[0]), q[1], side)
	_soft(g, Vector3(1.1, 0.03, 2.9), Vector3(0, -2.35, 1.6), shades, 0.01)
	# the railing: along the room side, and across the far end
	for k in range(10):
		B.cyl(g, 0.02, 0.024, 0.86, Vector3(-0.56, 0.45, 0.34 + k * 0.29), white, Vector3.ZERO, 10)
	for k in range(3):
		B.cyl(g, 0.02, 0.024, 0.86, Vector3(-0.28 + k * 0.28, 0.45, 3.04), white, Vector3.ZERO, 10)
	_soft(g, Vector3(0.09, 0.07, 2.9), Vector3(-0.56, 0.92, 1.62), wood, 0.03)
	_soft(g, Vector3(1.1, 0.07, 0.09), Vector3(0, 0.92, 3.04), wood, 0.03)
	for z in [0.2, 3.04]:
		_soft(g, Vector3(0.13, 1.08, 0.13), Vector3(-0.56, 0.54, z), white, 0.04)
		B.sphere(g, 0.085, Vector3(-0.56, 1.13, z), wood, Vector3.ONE, 16)
	B.solid(self, Vector3(1.24, 2.0, 2.95), Vector3(STAIRS.x, 1.0, 1.62))

# ------------------------------------------------------------------ dusty, then done up
func restyle() -> void:
	var now := 1 if G.loft_done else 0
	if now != dressed:
		dressed = now
		shown = ""
		if dress:
			dress.queue_free()
		dress = _group(Vector3.ZERO)
		spots = []
		if now == 1:
			_done_up()
		else:
			_dusty()
		_spot(Vector3(STAIRS.x - 0.1, 0, 0.1), 1.7, "Go downstairs", func(): m.change_room(m.home))
		fixed_spots = spots.duplicate()
		if maker:
			furnish()
			if m.get("room") == self:
				player_out_of_the_way()
				blink()
	var p: Dictionary = G.loft_style()
	var key := String(p["id"]) if now == 1 else "bare"
	if key == shown:
		return
	shown = key
	slope_mat.albedo_color = Color("fbf3e2" if now == 1 else "cbb698")
	var fresh := _wallpaper(String(p["kind"]), p["cols"]) if now == 1 else B.mat("d6c3a3", 0.95) as StandardMaterial3D
	for prop in ["albedo_texture", "albedo_color", "uv1_triplanar", "uv1_world_triplanar", "uv1_scale", "roughness", "normal_enabled", "normal_texture"]:
		paper_mat.set(prop, fresh.get(prop))

## New furniture has just appeared: stand clear of it.
func player_out_of_the_way() -> void:
	m.player.global_position = stair_pos()
	m.yaw = stair_yaw()
	m.player.face = m.yaw + PI

func _dusty() -> void:
	var card := B.mat("c99f6b", 0.95)
	var tape := B.mat("e6d3ac", 0.9)
	# boxes nobody has opened for years
	for q in [[Vector3(-3.7, 0, 1.9), 0.75, 0.2], [Vector3(-3.6, 0.75, 1.95), 0.5, 0.7], [Vector3(-2.7, 0, 2.5), 0.6, -0.3], [Vector3(1.5, 0, -2.7), 0.8, 0.1], [Vector3(2.4, 0, -2.6), 0.6, 0.5], [Vector3(1.5, 0.8, -2.65), 0.45, 0.6]]:
		var b := _group(q[0], q[2], dress)
		var w: float = q[1]
		_soft(b, Vector3(w, w, w), Vector3(0, w * 0.5, 0), card, 0.03)
		_soft(b, Vector3(0.1, w + 0.01, w + 0.012), Vector3(0, w * 0.5, 0), tape, 0.01)
		if (q[0] as Vector3).y == 0.0:
			B.solid(dress, Vector3(w, w * 1.6, w), (q[0] as Vector3) + Vector3(0, w * 0.8, 0), q[2])
	# something tall under a dust sheet: the telescope
	var sheet := _cloth("e9e4d8", 1.4)
	var t := _group(SCOPE, 0.4, dress)
	B.mesh_inst(t, B.round_cyl(0.14, 0.55, 1.5, 26), Vector3(0, 0.75, 0), sheet)
	B.sphere(t, 0.24, Vector3(0.05, 1.45, 0), sheet, Vector3(1.5, 0.8, 0.9), 20)
	for k in range(7):
		var a := k * TAU / 7.0
		B.capsule(t, 0.09, 1.25, Vector3(cos(a) * 0.42, 0.6, sin(a) * 0.42), sheet, Vector3(sin(a) * 0.3, 0, -cos(a) * -0.3))
	B.solid(dress, Vector3(1.0, 1.8, 1.0), SCOPE + Vector3(0, 0.9, 0))
	# an old armchair under another, and a broom against the wall
	var c := _group(Vector3(-0.6, 0, -2.3), 0.3, dress)
	_soft(c, Vector3(1.1, 0.62, 1.0), Vector3(0, 0.31, 0), sheet, 0.16)
	_soft(c, Vector3(1.05, 1.1, 0.4), Vector3(0, 0.6, -0.35), sheet, 0.18)
	B.solid(dress, Vector3(1.1, 1.3, 1.0), Vector3(-0.6, 0.65, -2.3), 0.3)
	var br := _group(Vector3(1.3, 0, 3.25), 0.0, dress)
	B.cyl(br, 0.02, 0.02, 1.35, Vector3(0, 0.95, 0.1), B.mat("b98955", 0.7), Vector3(0.14, 0, 0.1), 10)
	B.cyl(br, 0.06, 0.2, 0.34, Vector3(0.07, 0.17, 0), B.tmat("straw", "ecc97e", 1.5, 0.95), Vector3.ZERO, 16)
	# cobwebs in the corners under the ridge
	var web := B.mat("fdfdfb", 0.9)
	for s in [-1.0, 1.0]:
		var w := _group(Vector3(s * (half.x - 0.05), tall - 0.35, 0.2), -s * PI / 2.0, dress)
		for k in range(5):
			B.cyl(w, 0.005, 0.005, 0.8, Vector3(0, -0.1, 0.02), web, Vector3(0, 0, -0.9 + k * 0.45), 5)
		for r in [0.14, 0.25, 0.36]:
			for k in range(8):
				var a := k * TAU / 8.0
				B.cyl(w, 0.004, 0.004, r * 0.77, Vector3(cos(a) * r, -0.1 + sin(a) * r, 0.02), web, Vector3(0, 0, a), 5)
	_spot(Vector3(0, 0, 0), 2.9, "Do up this room", func(): m.hud.open("loft"))

func _done_up() -> void:
	var white := B.mat("fdf8ec", 0.65)
	# lilac boards and a rail along the gables and the low walls
	var board := B.mat("c3b6dd", 0.7)
	for sd in [[Vector3(0, 0, -half.y), half.x * 2.0, 0.0], [Vector3(0, 0, half.y), half.x * 2.0, PI], [Vector3(-half.x, 0, 0), half.y * 2.0, PI / 2.0], [Vector3(half.x, 0, 0), half.y * 2.0, -PI / 2.0]]:
		var g := _group(sd[0], sd[2], dress)
		var ln: float = sd[1]
		var n := int(ln / 0.3)
		for k in range(n):
			_soft(g, Vector3(ln / n - 0.012, 0.85, 0.05), Vector3(-ln * 0.5 + (k + 0.5) * ln / n, 0.47, 0.02), board, 0.02)
		_soft(g, Vector3(ln, 0.08, 0.1), Vector3(0, 0.92, 0.04), white, 0.03)
		_soft(g, Vector3(ln, 0.15, 0.09), Vector3(0, 0.075, 0.035), white, 0.03)
	# fairy lights along the ridge, and two paper lanterns
	for k in range(25):
		var t := k / 24.0
		B.sphere(dress, 0.035, Vector3(lerpf(-half.x + 0.2, half.x - 0.2, t), tall - 0.3 - sin(fmod(t * 4.0, 1.0) * PI) * 0.24, 0.0), shades, Vector3(1, 1.25, 1), 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for q in [[-1.7, 0.2, 0.27], [1.7, -0.2, 0.22]]:
		B.cyl(dress, 0.008, 0.008, 0.8, Vector3(q[0], tall - 0.55, q[1]), B.mat("4a2e1c"), Vector3.ZERO, 6)
		var ln := B.sphere(dress, q[2], Vector3(q[0], 2.85, q[1]), shades, Vector3(1, 0.88, 1), 26)
		ln.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# a low bookshelf under the eaves, with treasures on top
	var s := _group(Vector3(-2.1, 0, half.y - 0.2), PI, dress)
	var wood := B.mat("d9a875", 0.7)
	_soft(s, Vector3(3.0, 0.05, 0.36), Vector3(0, 0.78, 0), wood, 0.02)
	_soft(s, Vector3(3.0, 0.05, 0.36), Vector3(0, 0.42, 0), wood, 0.02)
	_soft(s, Vector3(3.0, 0.05, 0.36), Vector3(0, 0.06, 0), wood, 0.02)
	for k in range(4):
		_soft(s, Vector3(0.05, 0.8, 0.36), Vector3(-1.47 + k * 0.98, 0.4, 0), wood, 0.02)
	_books(s, Vector3(-1.4, 0.45, 0), 0.9, 3, 0.28)
	_books(s, Vector3(-0.42, 0.09, 0), 0.8, 9, 0.28)
	_books(s, Vector3(0.58, 0.45, 0), 0.7, 21, 0.28)
	for k in range(3):
		var bx: float = [-0.92, 0.0, 0.98][k]
		_soft(s, Vector3(0.62, 0.26, 0.28), Vector3(bx, 0.22 if k != 1 else 0.58, 0.01), _cloth("ecd0a0", 3.0), 0.05)
	# a globe of the night sky, a little plant and a framed moon
	B.cyl(s, 0.09, 0.11, 0.05, Vector3(1.1, 0.83, 0), wood, Vector3.ZERO, 18)
	B.sphere(s, 0.15, Vector3(1.1, 1.0, 0), B.mat("5f79a8", 0.4), Vector3.ONE, 24)
	for k in range(9):
		var d := Vector3(sin(k * 2.4), cos(k * 1.7), absf(cos(k * 2.4)) + 0.2).normalized()
		B.sphere(s, 0.013, Vector3(1.1, 1.0, 0) + d * 0.149, B.mat("f7dc8c", 0.5), Vector3.ONE, 8)
	var ps := _group(Vector3(-1.1, 0.8, 0), 0.0, s)
	B.cyl(ps, 0.1, 0.07, 0.15, Vector3(0, 0.08, 0), B.mat("e8a59a", 0.7), Vector3.ZERO, 16)
	for k in range(7):
		var a := k * TAU / 7.0
		B.capsule(ps, 0.03, 0.22, Vector3(cos(a) * 0.06, 0.22, sin(a) * 0.06), B.mat("7fa863", 0.85), Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5))
	B.solid(dress, Vector3(3.05, 1.0, 0.4), Vector3(-2.1, 0.5, half.y - 0.2))
	_telescope()

## Brass and blue, on three legs, looking up through the skylight.
func _telescope() -> void:
	var g := _group(SCOPE, 0.0, dress)
	var brass := B.mat("e3b85c", 0.3, 0.6)
	var wood := B.mat("b98352", 0.65)
	for k in range(3):
		var a := k * TAU / 3.0 + 0.5
		B.cyl(g, 0.028, 0.022, 1.05, Vector3(cos(a) * 0.2, 0.5, sin(a) * 0.2), wood, Vector3(-sin(a) * 0.4, 0, cos(a) * 0.4), 10)
	B.sphere(g, 0.085, Vector3(0, 1.0, 0), brass, Vector3.ONE, 18)
	var t := _group(Vector3(0, 1.14, 0), 0.0, g)
	t.rotation.x = 0.62                    # the tube points along -z and up
	var blue := B.mat("5f79a8", 0.35)
	B.cyl(t, 0.11, 0.095, 0.85, Vector3(0, 0, -0.2), blue, Vector3(-PI / 2.0, 0, 0), 26)
	B.cyl(t, 0.128, 0.128, 0.1, Vector3(0, 0, -0.6), brass, Vector3(PI / 2.0, 0, 0), 26)
	B.cyl(t, 0.11, 0.11, 0.05, Vector3(0, 0, 0.2), brass, Vector3(PI / 2.0, 0, 0), 26)
	B.cyl(t, 0.065, 0.065, 0.3, Vector3(0, 0, 0.34), brass, Vector3(PI / 2.0, 0, 0), 20)
	B.cyl(t, 0.08, 0.05, 0.06, Vector3(0, 0, 0.5), B.mat("4a322c", 0.5), Vector3(PI / 2.0, 0, 0), 20)
	B.cyl(t, 0.03, 0.03, 0.4, Vector3(0.1, 0.1, -0.05), brass, Vector3(PI / 2.0, 0, 0), 12)
	for k in range(5):
		var a := k * TAU / 5.0
		B.sphere(t, 0.016, Vector3(cos(a) * 0.107, sin(a) * 0.107, -0.3 + k * 0.1), B.mat("f7dc8c", 0.5), Vector3.ONE, 8)
	B.solid(dress, Vector3(0.8, 1.6, 0.8), SCOPE + Vector3(0, 0.8, 0))
	_spot(SCOPE, 2.0, "Look at the stars", func(): m.hud.open("stars"))

# ------------------------------------------------------------------ living in it
func stair_pos() -> Vector3:
	return position + Vector3(3.75, 0, -0.65)

func door_pos() -> Vector3:
	return stair_pos()

func bed_pos() -> Vector3:
	return position + arrange.next_to("canopybed")
