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
var table: Node3D                # the judges' table: only at the fair itself

func _init() -> void:
	name = "Fair"

func build() -> void:
	root = Node3D.new()
	add_child(root)
	var post := B.mat("d9a875", 0.75)
	var white := B.mat("fdf8ec", 0.6)
	# maypole-striped poles, and bunting strung between them and across the middle
	for p in POLES:
		for j in range(12):
			B.cyl(root, 0.085, 0.085, 0.3, p + Vector3(0, 0.15 + j * 0.3, 0), B.mat("e0705e" if j % 2 == 0 else "fdf6e6", 0.7), Vector3.ZERO, 16)
		B.sphere(root, 0.14, p + Vector3(0, 3.7, 0), B.mat("f3cf6a", 0.4, 0.2), Vector3.ONE, 18)
		B.cyl(root, 0.2, 0.26, 0.16, p + Vector3(0, 0.08, 0), post, Vector3.ZERO, 18)
	bulb_mat = StandardMaterial3D.new()
	bulb_mat.albedo_color = Color("fff1c8")
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("ffcf7a")
	bulb_mat.emission_energy_multiplier = 0.0
	var flag_cols := ["ee7a6a", "f9cf62", "7fbfe0", "97cc7e", "fdf6e6", "d7a0e0"]
	# no string along the front: the banner hangs there
	var spans := [[1, 2], [2, 3], [3, 0], [0, 2], [1, 3]]
	var k := 0
	for sp in spans:
		var a: Vector3 = POLES[sp[0]] + Vector3(0, 3.4, 0)
		var b: Vector3 = POLES[sp[1]] + Vector3(0, 3.4, 0)
		var n := int(a.distance_to(b) / 0.4)
		var dir := (b - a).normalized()
		var yaw := atan2(dir.x, dir.z)
		for i in range(n + 1):
			var t := float(i) / float(n)
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.55, 0)
			if i < n:
				var fl := B.box(root, Vector3(0.012, 0.3, 0.28), p + Vector3(0, -0.13, 0), B.mat(flag_cols[k % flag_cols.size()], 0.8), Vector3(0, yaw, 0))
				_pennant(fl)
				k += 1
			if i % 2 == 0:
				var bulb := B.sphere(root, 0.06, p + Vector3(0, -0.04, 0), bulb_mat, Vector3.ONE, 6)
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
	# a swagged banner across the front poles, with a scalloped golden hem
	B.mesh_inst(root, B.round_box(Vector3(4.6, 0.62, 0.06), 0.028), Vector3(18.45, 2.75, -23.6), B.mat("e0705e", 0.9))
	B.mesh_inst(root, B.round_box(Vector3(4.75, 0.1, 0.1), 0.045), Vector3(18.45, 3.09, -23.6), post)
	for j in range(12):
		B.cyl(root, 0.19, 0.19, 0.045, Vector3(18.45 - 2.1 + j * 0.382, 2.46, -23.6), B.mat("f9cf62" if j % 2 == 0 else "fdf6e6", 0.9), Vector3(PI / 2.0, 0, 0), 18)
	for sx in [-1.0, 1.0]:
		var ro := Vector3(18.45 + sx * 2.3, 3.0, -23.55)
		for q in range(6):
			var qa := q * TAU / 6.0
			B.sphere(root, 0.1, ro + Vector3(cos(qa) * 0.12, sin(qa) * 0.12, 0), B.mat("f9cf62", 0.8), Vector3(1, 1, 0.4), 12)
		B.sphere(root, 0.08, ro + Vector3(0, 0, 0.03), B.mat("fdf6e6", 0.8), Vector3(1, 1, 0.6), 12)
	banner = Label3D.new()
	banner.font = B.font("Fredoka", 600)
	banner.font_size = 72
	banner.pixel_size = 0.0055
	banner.modulate = Color("fbf3df")
	banner.outline_modulate = Color("9c3f33")
	banner.outline_size = 8
	banner.position = Vector3(18.45, 2.78, -23.55)
	root.add_child(banner)
	var back := banner.duplicate() as Label3D
	back.rotation.y = PI
	back.position = Vector3(18.45, 2.78, -23.65)
	root.add_child(back)
	banner.set_meta("back", back)
	# the judging table: trestles, a checked cloth, a ribbon board and the judges' chairs
	var tbl := Node3D.new()
	tbl.position = SPOT
	root.add_child(tbl)
	table = tbl
	# a striped canopy on turned posts shades the whole table
	for sx in [-1.65, 1.65]:
		for sz in [-1.0, 0.95]:
			B.cyl(tbl, 0.055, 0.065, 2.75, Vector3(sx, 1.37, sz), white, Vector3.ZERO, 14)
	for j in range(8):
		var sc := B.mat("8fc4b8" if j % 2 == 0 else "fdf6e6", 0.92)
		var ax := -1.61 + j * 0.46
		for sd in [-1.0, 1.0]:
			B.mesh_inst(tbl, B.round_box(Vector3(0.47, 0.13, 1.35), 0.062), Vector3(ax, 3.06, sd * 0.6), sc, Vector3(sd * 0.42, 0, 0))
			B.cyl(tbl, 0.23, 0.23, 0.05, Vector3(ax, 2.76, sd * 1.21), sc, Vector3(PI / 2.0, 0, 0), 18)
	for sx in [-1.75, 1.75]:
		B.sphere(tbl, 0.1, Vector3(sx, 3.38, 0), B.mat("f3cf6a", 0.4, 0.2), Vector3.ONE, 14)
	B.mesh_inst(tbl, B.round_box(Vector3(2.6, 0.08, 0.95), 0.035), Vector3(0, 0.8, 0), post)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			B.cyl(tbl, 0.05, 0.04, 0.8, Vector3(sx * 1.15, 0.4, sz * 0.36), post, Vector3.ZERO, 12)
	# a cream cloth with a scalloped coral edge
	B.mesh_inst(tbl, B.round_box(Vector3(2.75, 0.04, 1.08), 0.018), Vector3(0, 0.85, 0), B.mat("fdf6e6", 0.95))
	B.mesh_inst(tbl, B.round_box(Vector3(2.72, 0.42, 0.03), 0.014), Vector3(0, 0.66, 0.53), B.mat("ee8a7a", 0.95))
	for j in range(11):
		B.cyl(tbl, 0.124, 0.124, 0.028, Vector3(-1.236 + j * 0.2472, 0.45, 0.53), B.mat("ee8a7a", 0.95), Vector3(PI / 2.0, 0, 0), 18)
		B.sphere(tbl, 0.03, Vector3(-1.236 + j * 0.2472, 0.45, 0.55), white, Vector3(1, 1, 0.4), 8)
	# entries: a heaped basket, jams, a lattice pie, a tiered cake and a prize pumpkin
	B.cyl(tbl, 0.27, 0.19, 0.2, Vector3(-0.95, 0.97, 0.05), B.mat("cf9f62", 0.9), Vector3.ZERO, 22)
	B.cyl(tbl, 0.285, 0.285, 0.045, Vector3(-0.95, 1.07, 0.05), B.mat("e0b684", 0.9), Vector3.ZERO, 22)
	for j in range(10):
		var qa := j * 2.4
		var qr := 0.075 * sqrt(float(j))
		B.sphere(tbl, 0.08, Vector3(-0.95 + cos(qa) * qr, 1.16 - qr * 0.3, 0.05 + sin(qa) * qr), B.mat(["e0503e", "ffd24a", "f0923e", "97c45a"][j % 4], 0.4), Vector3.ONE, 14)
	for j in range(3):
		var jar := B.cyl(tbl, 0.065, 0.065, 0.16, Vector3(-0.48 + j * 0.16, 0.95, -0.2), B.mat(["f0b04a", "c8465a", "ee8f4a"][j], 0.2), Vector3.ZERO, 16)
		jar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.cyl(tbl, 0.07, 0.078, 0.04, Vector3(-0.48 + j * 0.16, 1.04, -0.2), B.mat(["ee8a7a", "fdf6e6", "8fc4b8"][j], 0.95), Vector3.ZERO, 16)
	B.cyl(tbl, 0.2, 0.16, 0.07, Vector3(-0.32, 0.905, 0.2), B.mat("8fa7cf", 0.3), Vector3.ZERO, 22)
	B.cyl(tbl, 0.175, 0.175, 0.03, Vector3(-0.32, 0.945, 0.2), B.mat("a3344a", 0.35), Vector3.ZERO, 22)
	for j in range(4):
		for r in [0.0, PI / 2.0]:
			var off := (j - 1.5) * 0.085
			B.mesh_inst(tbl, B.round_box(Vector3(sqrt(0.18 * 0.18 - off * off) * 2.0, 0.02, 0.036), 0.008), Vector3(-0.32, 0.965, 0.2) + Vector3(0, 0, off).rotated(Vector3.UP, r), B.mat("e6b36a", 0.8), Vector3(0, r, 0))
	B.cyl(tbl, 0.05, 0.1, 0.12, Vector3(0.25, 0.93, 0.02), white, Vector3.ZERO, 18)
	B.cyl(tbl, 0.26, 0.26, 0.025, Vector3(0.25, 1.0, 0.02), white, Vector3.ZERO, 26)
	for j in range(3):
		var cr := 0.21 - j * 0.055
		B.cyl(tbl, cr, cr, 0.13, Vector3(0.25, 1.08 + j * 0.125, 0.02), B.mat(["fdeedb", "f9b9c2", "fdeedb"][j], 0.7), Vector3.ZERO, 24)
		for q in range(10):
			B.sphere(tbl, 0.028, Vector3(0.25 + cos(q * TAU / 10.0) * cr * 0.96, 1.145 + j * 0.125, 0.02 + sin(q * TAU / 10.0) * cr * 0.96), B.mat(["f9b9c2", "fdf6e6", "f9b9c2"][j], 0.7), Vector3.ONE, 8)
	B.sphere(tbl, 0.045, Vector3(0.25, 1.43, 0.02), B.mat("d9344a", 0.25), Vector3.ONE, 14)
	B.mesh_inst(tbl, Crops.mesh("pumpkin"), Vector3(0.92, 0.86, 0.0), B.plant_mat(0.0), Vector3(0, 0.5, 0)).scale = Vector3.ONE * 0.62
	# the ribbon board behind the table: proper rosettes with tails
	B.mesh_inst(tbl, B.round_box(Vector3(1.5, 1.05, 0.08), 0.035), Vector3(0, 1.9, -0.78), post)
	B.mesh_inst(tbl, B.round_box(Vector3(1.36, 0.92, 0.08), 0.035), Vector3(0, 1.9, -0.768), B.mat("fdf3dc", 0.9))
	for p in [Vector3(-0.62, 0.95, -0.8), Vector3(0.62, 0.95, -0.8)]:
		B.cyl(tbl, 0.04, 0.045, 1.9, p, post, Vector3.ZERO, 12)
	var rib_cols := ["5f8fd9", "e0604e", "f3c04a", "8cc474"]
	for j in range(4):
		var rx := -0.45 + j * 0.3
		for sd in [-1.0, 1.0]:
			B.mesh_inst(tbl, B.round_box(Vector3(0.055, 0.2, 0.012), 0.005), Vector3(rx + sd * 0.03, 1.98, -0.722), B.mat(rib_cols[j], 0.7), Vector3(0, 0, sd * 0.22))
		for q in range(9):
			var qa := q * TAU / 9.0
			B.sphere(tbl, 0.036, Vector3(rx + cos(qa) * 0.075, 2.12 + sin(qa) * 0.075, -0.715), B.mat(rib_cols[j], 0.7), Vector3(1, 1, 0.5), 10)
		B.cyl(tbl, 0.062, 0.062, 0.03, Vector3(rx, 2.12, -0.705), B.mat("fdf8ec", 0.6), Vector3(PI / 2.0, 0, 0), 18)
	var board_lbl := Label3D.new()
	board_lbl.font = B.font("Fredoka", 600)
	board_lbl.text = "BASKET\nJUDGING"
	board_lbl.font_size = 40
	board_lbl.pixel_size = 0.0038
	board_lbl.modulate = Color("6b4429")
	board_lbl.outline_size = 0
	board_lbl.position = Vector3(0, 1.7, -0.715)
	tbl.add_child(board_lbl)
	for sx in [-0.6, 0.6]:
		_chair(tbl, Vector3(sx, 0, -0.55), post)
	var glow := OmniLight3D.new()      # soft light under the canopy
	glow.light_color = Color("ffe9c8")
	glow.light_energy = 0.9
	glow.light_specular = 0.0
	glow.omni_range = 3.6
	glow.position = Vector3(0, 2.3, 0.7)
	tbl.add_child(glow)
	# hay bales to sit on, tied with ribbon
	var hay := B.tmat("straw", "ecc97e", 1.2, 0.95)
	for p in [Vector3(15.9, 0.3, -27.2), Vector3(16.1, 0.3, -28.6), Vector3(20.9, 0.3, -29.8)]:
		var ry: float = 1.5 + p.x * 0.1
		B.mesh_inst(root, B.round_box(Vector3(1.05, 0.6, 0.6), 0.12), p, hay, Vector3(0, ry, 0))
		for sx in [-0.28, 0.28]:
			B.mesh_inst(root, B.round_box(Vector3(0.06, 0.615, 0.615), 0.028), p + Vector3(sx, 0, 0).rotated(Vector3.UP, ry), B.mat("ee8a7a", 0.8), Vector3(0, ry, 0))
	# a bunch of balloons tied to a pole at the back
	for j in range(7):
		var ba := j * 2.4
		var bp := Vector3(15.9, 4.5 + (j % 3) * 0.3, -31.4) + Vector3(cos(ba) * 0.42, 0, sin(ba) * 0.42)
		B.sphere(root, 0.24, bp, B.mat(["ee7a6a", "f9cf62", "7fbfe0", "97cc7e", "d7a0e0"][j % 5], 0.22), Vector3(1, 1.18, 1), 20)
		var knot := Vector3(15.9, 3.6, -31.4)
		var tail := bp - Vector3(0, 0.28, 0)
		var str_ := B.box(root, Vector3(0.012, 0.012, knot.distance_to(tail)), (knot + tail) * 0.5, white)
		str_.look_at_from_position((knot + tail) * 0.5, tail, Vector3.RIGHT)
	# seasonal touches
	for p in [Vector3(16.6, 0, -24.4), Vector3(20.3, 0, -24.4)]:
		# spring: pots of tulips
		var pot := Node3D.new()
		pot.position = p
		root.add_child(pot)
		B.cyl(pot, 0.22, 0.17, 0.32, Vector3(0, 0.16, 0), B.mat("b8643a", 0.8), Vector3.ZERO, 12)
		var tulips := []
		for j in range(7):
			var an := j * 2.4
			var rr := 0.0 if j == 0 else 0.1
			tulips.append([Transform3D(Basis.from_euler(Vector3(sin(an) * 0.25, an, -cos(an) * 0.25)).scaled(Vector3.ONE * (1.0 - 0.04 * j)), Vector3(cos(an) * rr, 0.3, sin(an) * rr)), Color(["ff6f7d", "ffd84f", "ff9fc4"][j % 3]).srgb_to_linear()])
		Nature.scatter(pot, Nature.flower("tulip", 0.5, 0.1), tulips, B.plant_mat(0.02), true)
		by_season[0].append(pot)
		# summer: a tub of sunflowers
		var sun := Node3D.new()
		sun.position = p
		root.add_child(sun)
		B.cyl(sun, 0.25, 0.22, 0.35, Vector3(0, 0.17, 0), B.wmat("boards", "8a6a48", 0.4, 0.85), Vector3.ZERO, 12)
		for j in range(3):
			var off := Vector3((j - 1) * 0.12, 0, (j % 2) * 0.08)
			var sf := B.mesh_inst(sun, Crops.mesh("sunflower"), off + Vector3(0, 0.3, 0), B.plant_mat(0.02), Vector3(0, PI + (j - 1) * 0.5, 0))
			sf.scale = Vector3.ONE * (0.8 + 0.08 * (j % 2))
		by_season[1].append(sun)
		# autumn: pumpkins and a corn sheaf
		var aut := Node3D.new()
		aut.position = p
		root.add_child(aut)
		for j in range(3):
			var pk := B.mesh_inst(aut, Crops.mesh("pumpkin"), Vector3(-0.35 + j * 0.34, 0, 0.1 + (j % 2) * 0.28), B.plant_mat(0.0), Vector3(0, j * 2.1, 0))
			pk.scale = Vector3.ONE * (0.8 - j * 0.14)
		for j in range(4):
			var an := j * TAU / 4.0
			B.mesh_inst(aut, Crops.mesh("corn"), Vector3(0.1 + cos(an) * 0.1, 0, -0.35 + sin(an) * 0.1), B.plant_mat(0.02), Vector3(sin(an) * 0.08, an, -cos(an) * 0.08)).scale = Vector3.ONE * 0.6
		by_season[2].append(aut)
		# winter: a lantern on a stand and a little fir
		var win := Node3D.new()
		win.position = p
		root.add_child(win)
		B.cyl(win, 0.04, 0.05, 1.1, Vector3(0, 0.55, 0), B.mat("2e2a26", 0.5, 0.6), Vector3.ZERO, 6)
		var lamp := B.box(win, Vector3(0.18, 0.24, 0.18), Vector3(0, 1.22, 0), bulb_mat)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.box(win, Vector3(0.22, 0.04, 0.22), Vector3(0, 1.36, 0), B.mat("2e2a26", 0.5, 0.6))
		var fir_m := Nature.puff_mat("puffneedle_a", 0.0, 9.0)
		fir_m.set_shader_parameter("tint", Color("5a9e68"))
		B.mesh_inst(win, Nature.pine(), Vector3(0.55, -0.1, 0.1), fir_m).scale = Vector3.ONE * 0.17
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
	# the green is dressed up for the seasonal celebrations too, all but the one at the pond
	var ev: bool = G.is_event_day() and G.event()["key"] != "fireworks" and G.time < float(G.event()["close"]) * 60.0
	var on: bool = m.started and (G.fair_open() or ev or G.party_on())
	root.visible = on
	if not on:
		return
	if shown_day != G.day:
		shown_day = G.day
		var se := G.season()
		for s in range(4):
			for n in by_season[s]:
				(n as Node3D).visible = s == se
		table.visible = G.is_fair_day()
		banner.text = String("Happy birthday!" if G.birthday() != "" else (G.event()["name"] if ev else G.fair()["name"])).to_upper()
		(banner.get_meta("back") as Label3D).text = banner.text
	var dk: float = 1.0 - float(m.day_f)
	bulb_mat.emission_energy_multiplier = 0.4 + 3.0 * dk
	for l in lights:
		if l is OmniLight3D:
			(l as OmniLight3D).light_energy = 1.6 * dk
			(l as OmniLight3D).visible = dk > 0.02
