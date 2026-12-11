extends Node3D
## The seasonal fair, on the last day of each season beside Rosa's market: a judging
## table for the harvest basket contest, bunting, a banner, hay bales and seasonal
## touches, with string lights after dusk. Everything is hidden on other days.

const SPOT := Vector3(18.4, 0, -27.6)        # centre of the fair green, west of the market
const POLES := [Vector3(15.9, 0, -23.6), Vector3(21.0, 0, -23.6), Vector3(21.0, 0, -31.4), Vector3(15.9, 0, -31.4)]

var m: Node3D
var root: Node3D
var banner: Label3D
var lights: Array = []           # bulbs: MeshInstance3D with their own emissive material
var bulb_mat: StandardMaterial3D
var by_season: Array = [[], [], [], []]   # seasonal decorations, shown in their season only
var shown_day := -1

func _init() -> void:
	name = "Fair"

func build() -> void:
	root = Node3D.new()
	add_child(root)
	var post := B.wmat("boards", "7a5a40", 1.0, 0.8, 1.0, 0.4)
	var white := B.mat("f2eee4", 0.7)
	# poles, and bunting strung between them and across the middle
	for p in POLES:
		B.cyl(root, 0.06, 0.08, 3.6, p + Vector3(0, 1.8, 0), post, Vector3.ZERO, 8)
		B.sphere(root, 0.09, p + Vector3(0, 3.65, 0), B.mat("d9b24a", 0.4, 0.5), Vector3.ONE, 8)
	bulb_mat = StandardMaterial3D.new()
	bulb_mat.albedo_color = Color("fff1c8")
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("ffcf7a")
	bulb_mat.emission_energy_multiplier = 0.0
	var flag_cols := ["d9534a", "f2c14e", "5b9bd5", "7cb66a", "f2eee4", "c27bd1"]
	# no string along the front: the banner hangs there
	var spans := [[1, 2], [2, 3], [3, 0], [0, 2], [1, 3]]
	var k := 0
	for sp in spans:
		var a: Vector3 = POLES[sp[0]] + Vector3(0, 3.4, 0)
		var b: Vector3 = POLES[sp[1]] + Vector3(0, 3.4, 0)
		var n := int(a.distance_to(b) / 0.42)
		var dir := (b - a).normalized()
		var yaw := atan2(dir.x, dir.z)
		for i in range(n + 1):
			var t := float(i) / float(n)
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.55, 0)
			if i < n:
				var fl := B.box(root, Vector3(0.012, 0.26, 0.24), p + Vector3(0, -0.13, 0), B.mat(flag_cols[k % flag_cols.size()], 0.8), Vector3(0, yaw, 0))
				_pennant(fl)
				k += 1
			if i % 2 == 0:
				var bulb := B.sphere(root, 0.045, p + Vector3(0, -0.04, 0), bulb_mat, Vector3.ONE, 6)
				bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				lights.append(bulb)
		# the string itself, as short straight pieces along the sag
		for i in range(n):
			var t0 := float(i) / float(n)
			var t1 := float(i + 1) / float(n)
			var p0 := a.lerp(b, t0) - Vector3(0, sin(t0 * PI) * 0.55, 0)
			var p1 := a.lerp(b, t1) - Vector3(0, sin(t1 * PI) * 0.55, 0)
			var seg := B.box(root, Vector3(0.01, 0.01, p0.distance_to(p1)), (p0 + p1) * 0.5, B.mat("3a3632", 0.8))
			seg.look_at_from_position((p0 + p1) * 0.5, p1, Vector3.UP)
	# a few warm lamps so the green glows in the evening
	for p in [SPOT + Vector3(-1.6, 2.6, 2.4), SPOT + Vector3(1.8, 2.6, -2.0)]:
		var l := OmniLight3D.new()
		l.light_color = Color("ffc979")
		l.omni_range = 7.0
		l.light_energy = 0.0
		l.position = p
		root.add_child(l)
		lights.append(l)
	# banner across the front poles
	var cloth := B.tmat("fabric", "b8473c", 2.0, 0.95)
	B.box(root, Vector3(4.6, 0.62, 0.03), Vector3(18.45, 2.75, -23.6), cloth)
	B.box(root, Vector3(4.7, 0.06, 0.05), Vector3(18.45, 3.08, -23.6), B.mat("d9b24a", 0.4, 0.5))
	banner = Label3D.new()
	banner.font_size = 72
	banner.pixel_size = 0.0055
	banner.modulate = Color("fbf3df")
	banner.outline_modulate = Color("5a1e18")
	banner.outline_size = 8
	banner.position = Vector3(18.45, 2.75, -23.57)
	root.add_child(banner)
	var back := banner.duplicate() as Label3D
	back.rotation.y = PI
	back.position = Vector3(18.45, 2.75, -23.63)
	root.add_child(back)
	banner.set_meta("back", back)
	# the judging table: trestles, a checked cloth, a ribbon board and the judges' chairs
	var tbl := Node3D.new()
	tbl.position = SPOT
	root.add_child(tbl)
	var top := B.tmat("planks", "b89464", 0.6, 0.8)
	B.box(tbl, Vector3(2.6, 0.07, 0.95), Vector3(0, 0.8, 0), top)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			B.box(tbl, Vector3(0.07, 0.8, 0.07), Vector3(sx * 1.15, 0.4, sz * 0.36), post, Vector3(sz * 0.12, 0, 0))
	B.box(tbl, Vector3(2.7, 0.012, 1.05), Vector3(0, 0.84, 0), B.tmat("fabric", "e8dcc8", 1.2, 0.95))
	B.box(tbl, Vector3(2.7, 0.5, 0.012), Vector3(0, 0.6, 0.53), B.tmat("fabric", "c95a4c", 1.6, 0.95))
	# entries on the table: a basket, jars, a pie and a prize marrow
	var wicker := B.tmat("planks", "c49a5c", 0.3, 0.9)
	B.cyl(tbl, 0.24, 0.18, 0.2, Vector3(-0.8, 0.95, 0.05), wicker, Vector3.ZERO, 12)
	for j in range(4):
		B.sphere(tbl, 0.07, Vector3(-0.85 + (j % 2) * 0.1, 1.07, -0.02 + (j / 2) * 0.1), B.mat(["d9534a", "f2c14e", "e07b2a", "7cb66a"][j], 0.6), Vector3.ONE, 8)
	for j in range(3):
		var jar := B.cyl(tbl, 0.06, 0.06, 0.16, Vector3(-0.2 + j * 0.16, 0.93, -0.15), B.mat(["e0a23a", "8a2f3c", "c8743a"][j], 0.25), Vector3.ZERO, 10)
		jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.cyl(tbl, 0.062, 0.062, 0.03, Vector3(-0.2 + j * 0.16, 1.02, -0.15), B.tmat("fabric", "e8dcc8", 3.0, 0.95), Vector3.ZERO, 10)
	B.cyl(tbl, 0.17, 0.15, 0.05, Vector3(0.45, 0.88, 0.1), B.mat("c98a4a", 0.7), Vector3.ZERO, 14)
	B.cyl(tbl, 0.18, 0.18, 0.012, Vector3(0.45, 0.85, 0.1), white, Vector3.ZERO, 14)
	B.capsule(tbl, 0.11, 0.5, Vector3(0.95, 0.95, -0.1), B.mat("4f7a34", 0.6), Vector3(0, 0, PI / 2.0))
	# the ribbon board behind the table
	B.box(tbl, Vector3(1.4, 1.0, 0.05), Vector3(0, 1.55, -0.75), B.tmat("planks", "8f6a48", 0.5, 0.85))
	for p in [Vector3(-0.6, 0.55, -0.75), Vector3(0.6, 0.55, -0.75)]:
		B.box(tbl, Vector3(0.06, 1.1, 0.06), Vector3(p.x, p.y, p.z), post)
	var rib_cols := ["2f5fb3", "c8342b", "e0b33a", "7cb66a"]
	for j in range(4):
		var rx := -0.45 + j * 0.3
		B.cyl(tbl, 0.1, 0.1, 0.02, Vector3(rx, 1.72, -0.715), B.mat(rib_cols[j], 0.6), Vector3(PI / 2.0, 0, 0), 14)
		B.cyl(tbl, 0.05, 0.05, 0.025, Vector3(rx, 1.72, -0.705), B.mat("f2eee4", 0.6), Vector3(PI / 2.0, 0, 0), 10)
		for sd in [-1.0, 1.0]:
			B.box(tbl, Vector3(0.05, 0.2, 0.01), Vector3(rx + sd * 0.03, 1.55, -0.718), B.mat(rib_cols[j], 0.6), Vector3(0, 0, sd * 0.2))
	var board_lbl := Label3D.new()
	board_lbl.text = "BASKET\nJUDGING"
	board_lbl.font_size = 40
	board_lbl.pixel_size = 0.005
	board_lbl.modulate = Color("fbf3df")
	board_lbl.outline_modulate = Color("3a2a1e")
	board_lbl.outline_size = 6
	board_lbl.position = Vector3(0, 1.32, -0.72)
	tbl.add_child(board_lbl)
	for sx in [-0.6, 0.6]:
		_chair(tbl, Vector3(sx, 0, -0.55), post)
	# hay bales to sit on
	var hay := B.tmat("straw", "d8b866", 0.5, 0.95) if ResourceLoader.exists("res://textures/straw_a.png") else B.mat("d8b866", 0.95)
	for p in [Vector3(15.9, 0.3, -27.2), Vector3(16.1, 0.3, -28.6), Vector3(20.9, 0.3, -29.8)]:
		B.box(root, Vector3(1.0, 0.6, 0.55), p, hay, Vector3(0, 1.5 + p.x * 0.1, 0))
	# seasonal touches
	for p in [Vector3(16.6, 0, -24.4), Vector3(20.3, 0, -24.4)]:
		# spring: pots of tulips
		var pot := Node3D.new()
		pot.position = p
		root.add_child(pot)
		B.cyl(pot, 0.22, 0.17, 0.32, Vector3(0, 0.16, 0), B.mat("b8643a", 0.8), Vector3.ZERO, 12)
		for j in range(6):
			var an := j * TAU / 6.0
			B.cyl(pot, 0.008, 0.008, 0.34, Vector3(cos(an) * 0.08, 0.48, sin(an) * 0.08), B.mat("4f7a34", 0.7), Vector3.ZERO, 4)
			B.sphere(pot, 0.045, Vector3(cos(an) * 0.08, 0.67, sin(an) * 0.08), B.mat(["d9534a", "f2c14e", "e88ab0"][j % 3], 0.6), Vector3(1, 1.4, 1), 8)
		by_season[0].append(pot)
		# summer: a tub of sunflowers
		var sun := Node3D.new()
		sun.position = p
		root.add_child(sun)
		B.cyl(sun, 0.25, 0.22, 0.35, Vector3(0, 0.17, 0), B.wmat("boards", "8a6a48", 0.4, 0.85), Vector3.ZERO, 12)
		for j in range(3):
			var off := Vector3((j - 1) * 0.12, 0, (j % 2) * 0.08)
			B.cyl(sun, 0.015, 0.02, 1.3, off + Vector3(0, 0.95, 0), B.mat("5a8a34", 0.7), Vector3.ZERO, 5)
			B.cyl(sun, 0.14, 0.14, 0.03, off + Vector3(0, 1.62, 0.03), B.mat("f2c14e", 0.6), Vector3(PI / 2.0 - 0.3, 0, 0), 12)
			B.cyl(sun, 0.07, 0.07, 0.04, off + Vector3(0, 1.62, 0.05), B.mat("5a3a1e", 0.8), Vector3(PI / 2.0 - 0.3, 0, 0), 10)
		by_season[1].append(sun)
		# autumn: pumpkins and a corn sheaf
		var aut := Node3D.new()
		aut.position = p
		root.add_child(aut)
		for j in range(3):
			var pr := 0.2 - j * 0.04
			B.sphere(aut, pr, Vector3(-0.25 + j * 0.25, pr * 0.8, j * 0.1), B.mat("e07b2a", 0.6), Vector3(1.0, 0.8, 1.0), 12)
			B.cyl(aut, 0.015, 0.02, 0.08, Vector3(-0.25 + j * 0.25, pr * 1.6 + 0.02, j * 0.1), B.mat("5a4030"), Vector3.ZERO, 5)
		for j in range(8):
			var an := j * TAU / 8.0
			B.cyl(aut, 0.012, 0.02, 1.3, Vector3(0.2 + cos(an) * 0.06, 0.65, -0.25 + sin(an) * 0.06), B.mat("c9a860", 0.85), Vector3(sin(an) * 0.08, 0, cos(an) * 0.08), 4)
		by_season[2].append(aut)
		# winter: a lantern on a stand and a little fir
		var win := Node3D.new()
		win.position = p
		root.add_child(win)
		B.cyl(win, 0.04, 0.05, 1.1, Vector3(0, 0.55, 0), B.mat("2e2a26", 0.5, 0.6), Vector3.ZERO, 6)
		var lamp := B.box(win, Vector3(0.18, 0.24, 0.18), Vector3(0, 1.22, 0), bulb_mat)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.box(win, Vector3(0.22, 0.04, 0.22), Vector3(0, 1.36, 0), B.mat("2e2a26", 0.5, 0.6))
		B.cyl(win, 0.0, 0.32, 0.9, Vector3(0.45, 0.55, 0.1), B.mat("2f5a3a", 0.8), Vector3.ZERO, 8)
		B.cyl(win, 0.0, 0.24, 0.6, Vector3(0.45, 1.0, 0.1), B.mat("356a42", 0.8), Vector3.ZERO, 8)
		by_season[3].append(win)
	root.visible = false

## A bunting pennant: the box is turned into a downward-pointing triangle.
func _pennant(mi: MeshInstance3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(0, 0.13, -0.12), Vector3(0, 0.13, 0.12), Vector3(0, -0.13, 0)]
	for side in [1.0, -1.0]:
		st.set_normal(Vector3(side, 0, 0))
		var order := [0, 1, 2] if side > 0.0 else [0, 2, 1]
		for i in order:
			st.add_vertex(pts[i])
	var mat := mi.get_active_material(0)
	mi.mesh = st.commit()
	mi.material_override = mat

func _chair(parent: Node3D, pos: Vector3, mat: Material) -> void:
	var c := Node3D.new()
	c.position = pos
	parent.add_child(c)
	B.box(c, Vector3(0.42, 0.05, 0.4), Vector3(0, 0.45, 0), mat)
	for sx in [-0.18, 0.18]:
		for sz in [-0.17, 0.17]:
			B.box(c, Vector3(0.04, 0.45, 0.04), Vector3(sx, 0.225, sz), mat)
	B.box(c, Vector3(0.42, 0.45, 0.04), Vector3(0, 0.7, -0.19), mat)

func register(list: Array) -> void:
	list.append({"pos": SPOT + Vector3(0, 0, 1.3), "r": 2.4, "label": "Fair judging table", "act": func(): m.hud.open("fair"), "cond": func(): return G.fair_open()})

func _process(_delta: float) -> void:
	var on: bool = m.started and G.fair_open()
	root.visible = on
	if not on:
		return
	if shown_day != G.day:
		shown_day = G.day
		var se := G.season()
		for s in range(4):
			for n in by_season[s]:
				(n as Node3D).visible = s == se
		banner.text = String(G.fair()["name"]).to_upper()
		(banner.get_meta("back") as Label3D).text = banner.text
	var dk: float = 1.0 - float(m.day_f)
	bulb_mat.emission_energy_multiplier = 0.4 + 3.0 * dk
	for l in lights:
		if l is OmniLight3D:
			(l as OmniLight3D).light_energy = 1.6 * dk
			(l as OmniLight3D).visible = dk > 0.02
