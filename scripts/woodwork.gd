extends Node3D
## Woodcutting and building: the woodlot southwest of the fields, the woodshed and
## workbench beside the farmhouse, and the projects you build there with lumber.

const WOODLOT := Rect2(-88, 46, 34, 36)
const SHOP := Vector3(12, 0, -35)          # woodshed + workbench, east of the farmhouse
const HIVES := Vector3(-31, 0, 27)         # between the home field and the south field
const COMPOST := Vector3(-66, 0, 3)        # west edge of the home field
const PICNIC := Vector3(54, 0, 36)         # in the shade by the pond
const GH := Rect2(-22.5, -4.5, 15, 12)     # greenhouse footprint (beds: x -21..-9, z -3..6)
const GH_H := 2.6                          # eave height
const GH_RIDGE := 4.3
const CHIMNEY := Vector3(3.0, 8.8, -33.5)  # top of the farmhouse chimney

var m: Node3D
var pts: Array = []        # woodlot trees: [position, scale, rotation, seed]
var first := 0             # index of the first woodlot tree in main's tree multimeshes
var trunk_mm: MultiMesh
var fell_mesh: Mesh
var canopy_mm: MultiMesh
var trunk_mat: Material
var canopy_mat: Material
var stumps: Array = []
var swings := {}
var chop_cd := 0.0         # a short pause between swings (game time)
var axe_t := 0.0
var nodes := {}
var site: Node3D
var woodpile: Node3D
var lamp: OmniLight3D
var pile_shown := -1
var smoke: GPUParticles3D
var bees: Array = []
var inside: Glasshouse           # the pots and comforts in the greenhouse

func _init() -> void:
	name = "Woodwork"

# ------------------------------------------------------------------ woodlot
## Where the woodlot trees stand (main adds them to its tree multimeshes).
func plan_trees() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	pts = []
	var tries := 0
	while pts.size() < G.WOODLOT_N and tries < 4000:
		tries += 1
		var p := Vector3(rng.randf_range(WOODLOT.position.x + 2.0, WOODLOT.end.x - 2.0), -0.1, rng.randf_range(WOODLOT.position.y + 2.0, WOODLOT.end.y - 2.0))
		var ok := true
		for q in pts:
			if p.distance_to(q[0]) < 5.2:
				ok = false
				break
		if ok:
			pts.append([p, rng.randf_range(0.85, 1.15), rng.randf() * TAU, rng.randf()])
	return pts

## True where the woodlot or a building plot is, so main keeps other trees away.
func reserved(x: float, z: float) -> bool:
	return WOODLOT.grow(3.0).has_point(Vector2(x, z)) or GH.grow(2.5).has_point(Vector2(x, z))

## Spots that bushes, rocks and flowers should keep clear of.
func blocked(x: float, z: float, pad: float) -> bool:
	if GH.grow(1.0 + pad).has_point(Vector2(x, z)):
		return true
	for c in [[SHOP, 4.5], [HIVES, 3.5], [COMPOST, 2.0], [PICNIC, 2.5]]:
		var p: Vector3 = c[0]
		if Vector2(x - p.x, z - p.z).length() < float(c[1]) + pad:
			return true
	return false

func attach(tmm: MultiMesh, cmm: MultiMesh, first_index: int, tmat: Material, cmat: Material, fmesh: Mesh = null) -> void:
	fell_mesh = fmesh
	trunk_mm = tmm
	canopy_mm = cmm
	first = first_index
	trunk_mat = tmat
	canopy_mat = cmat
	var bark := B.tmat("bark", "7a5c42", 1.2, 0.95)
	var grain := B.mat("d8b88a", 0.9)
	for i in range(pts.size()):
		var p: Vector3 = pts[i][0]
		var s := Node3D.new()
		s.position = Vector3(p.x, 0, p.z)
		s.rotation.y = pts[i][2]
		add_child(s)
		B.cyl(s, 0.33, 0.42, 0.5, Vector3(0, 0.25, 0), bark, Vector3.ZERO, 12)
		B.cyl(s, 0.31, 0.31, 0.03, Vector3(0, 0.505, 0), grain, Vector3.ZERO, 16)
		# growth rings: thin discs, each a hair above the last
		var rings := [[0.25, "c9a676"], [0.235, "d8b88a"], [0.17, "c9a676"], [0.155, "d8b88a"], [0.09, "c49c6a"], [0.03, "8a6a45"]]
		for k in range(rings.size()):
			B.cyl(s, rings[k][0], rings[k][0], 0.03, Vector3(0, 0.507 + k * 0.002, 0), B.mat(rings[k][1], 0.9), Vector3.ZERO, 16)
		# roots flaring out at the base, tapering into the ground
		for k in range(5):
			var a := k * TAU / 5.0 + 0.4
			var piv := Node3D.new()
			piv.rotation.y = -a
			s.add_child(piv)
			B.cyl(piv, 0.025, 0.13, 0.6, Vector3(0.36, 0.06, 0), bark, Vector3(0, 0, -1.72), 8)
		stumps.append(s)
		B.solid_cyl(self, 0.42, 2.0, Vector3(p.x, 1.0, p.z))
	refresh_trees()

func refresh_trees() -> void:
	if trunk_mm == null:
		return
	for i in range(pts.size()):
		_set_tree(i, Basis())

func _tree_xf(i: int, tilt: Basis) -> Transform3D:
	var g := float(G.trees[i]) if i < G.trees.size() else 1.0
	var p: Vector3 = pts[i][0]
	if g < 0.12:
		return Transform3D(Basis().scaled(Vector3.ONE * 0.001), p + Vector3(0, -2, 0))
	var s := lerpf(0.26, 1.0, clampf((g - 0.12) / 0.88, 0.0, 1.0)) * float(pts[i][1])
	return Transform3D(tilt * Basis(Vector3.UP, pts[i][2]).scaled(Vector3.ONE * s), p)

func _set_tree(i: int, tilt: Basis) -> void:
	var t := _tree_xf(i, tilt)
	Lean.move(trunk_mm, first + i, t)
	Lean.move(canopy_mm, first + i, t)
	stumps[i].visible = i < G.trees.size() and float(G.trees[i]) < 0.6

## Called from main when the player presses interact at a grown tree.
func chop(i: int) -> void:
	if chop_cd > 0.0 or float(G.trees[i]) < 1.0:
		return
	chop_cd = 0.45
	m.player.do_swing()
	_hold_axe()
	G.work(G.chop_cfg("minutes"))
	m.sfx.play_chop()
	var way: Vector3 = m.player.global_basis.z
	m.sparks.burst("chip", m.player.global_position + way * 1.1)
	swings[i] = int(swings.get(i, 0)) + 1
	var need := maxi(1, int(G.chop_cfg("swings")) - (1 if G.has_skill("sharp_axe") else 0))
	if int(swings[i]) >= need:
		swings.erase(i)
		_fell(i)
	else:
		_shake(i)
		var left := need - int(swings[i])
		G.say("Thwack! %d more swing%s to fell it." % [left, "" if left == 1 else "s"])

func _hold_axe() -> void:
	m.player.set_tool_look(5)
	axe_t = 2.5

func _shake(i: int) -> void:
	var away := _away(i)
	var axis := Vector3.UP.cross(away).normalized()
	var tw := create_tween()
	tw.tween_method(func(k: float): _set_tree(i, Basis(axis, sin(k * PI * 3.0) * 0.035 * (1.0 - k))), 0.0, 1.0, 0.45)

func _away(i: int) -> Vector3:
	var p: Vector3 = pts[i][0]
	var away: Vector3 = p - m.player.global_position
	away.y = 0
	if away.length() < 0.01:
		away = Vector3(0, 0, -1)
	return away.normalized()

func _fell(i: int) -> void:
	var col := canopy_mm.get_instance_color(first + i)
	var t := _tree_xf(i, Basis())
	var away := _away(i)
	var n := G.fell_tree(i)
	refresh_trees()
	m.sfx.play("tree_fall")
	# a copy of the tree topples away from you, then settles into the ground
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = t.origin
	var trunk := MeshInstance3D.new()
	trunk.mesh = fell_mesh if fell_mesh else trunk_mm.mesh
	trunk.material_override = trunk_mat
	trunk.transform = Transform3D(t.basis, Vector3.ZERO)
	pivot.add_child(trunk)
	var crown := MeshInstance3D.new()
	crown.mesh = canopy_mm.mesh
	var cm := (canopy_mat as ShaderMaterial).duplicate() as ShaderMaterial
	cm.set_shader_parameter("tint", col)
	crown.material_override = cm
	crown.transform = trunk.transform
	pivot.add_child(crown)
	var axis := Vector3.UP.cross(away).normalized()
	var tw := create_tween()
	tw.tween_method(func(a: float): pivot.basis = Basis(axis, a), 0.0, 1.42, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): m.sfx.play_thud())
	tw.tween_method(func(a: float): pivot.basis = Basis(axis, a), 1.42, 1.34, 0.12).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(a: float): pivot.basis = Basis(axis, a), 1.34, 1.42, 0.18).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(1.2)
	tw.tween_method(func(k: float): pivot.basis = Basis(axis, 1.42).scaled(Vector3.ONE * maxf(0.001, 1.0 - k)), 0.0, 1.0, 0.7)
	tw.tween_callback(pivot.queue_free)
	G.say("Timber! The tree gave %d lumber (%d in the woodshed)." % [n, G.wood])
	G.world_changed.emit()

# ------------------------------------------------------------------ buildings
func build_all() -> void:
	inside = Glasshouse.new()
	inside.m = m
	add_child(inside)
	_build_shop()
	_build_site()
	_build_smoke()
	refresh_builds()

## The interactables this adds to main's list. "cond" hides one when it doesn't apply.
func register(list: Array) -> void:
	inside.register(list)
	list.append({"pos": SHOP + Vector3(-0.6, 0, 1.2), "r": 3.0, "label": "Workbench", "act": func(): m.hud.open("build")})
	list.append({"pos": HIVES, "r": 3.6, "label": "Beehives", "act": G.collect_honey, "cond": func(): return G.built.get("beehives", false)})
	list.append({"pos": COMPOST, "r": 2.6, "label": "Compost bin", "act": G.collect_compost, "cond": func(): return G.built.get("compost", false)})
	list.append({"pos": PICNIC, "r": 2.8, "label": "Picnic table", "act": G.picnic, "cond": func(): return G.built.get("picnic", false)})
	for i in range(pts.size()):
		var idx := i
		var p: Vector3 = pts[i][0]
		list.append({"pos": Vector3(p.x, 0, p.z), "r": 2.4, "label": "Chop down the tree", "act": func(): chop(idx), "cond": func(): return float(G.trees[idx]) >= 1.0, "tree": idx})

func refresh_builds() -> void:
	for id in ["picnic", "compost", "beehives", "greenhouse"]:
		var want: bool = G.built.get(id, false)
		if want and not nodes.has(id):
			match id:
				"picnic":
					nodes[id] = _build_picnic()
				"compost":
					nodes[id] = _build_compost()
				"beehives":
					nodes[id] = _build_hives()
				"greenhouse":
					nodes[id] = _build_greenhouse()
					# a tractor parked on the plot would be shut in: the door is too narrow
					if m.tractor and GH.grow(1.3).has_point(Vector2(m.tractor.global_position.x, m.tractor.global_position.z)):
						m.tractor.global_position = Vector3(GH.end.x + 5.0, 0, GH.get_center().y)
		elif not want and nodes.has(id):
			nodes[id].queue_free()
			nodes.erase(id)
	inside.refresh()
	site.visible = not G.built.get("greenhouse", false)
	_update_pile()
	refresh_trees()

func _process(delta: float) -> void:
	chop_cd = maxf(0.0, chop_cd - delta)
	if axe_t > 0.0:
		axe_t -= delta
		if axe_t <= 0.0:
			m.player.set_tool_look(m.tool)
	if lamp:
		var dk: float = 1.0 - float(m.day_f)
		lamp.light_energy = 1.4 * dk
		lamp.visible = dk > 0.02
	if smoke:
		var hr := G.time / 60.0
		smoke.emitting = G.built.get("stove", false) and (G.season() == 3 or hr < 9.0 or hr > 18.0)
	if not bees.is_empty():
		var awake := G.season() != 3 and G.time > 420 and G.time < 1170 and G.weather != "rain"
		var t := G.ticks() / 1000.0
		for k in range(bees.size()):
			var b: Node3D = bees[k]
			b.visible = awake
			if awake:
				var ph := k * 1.7
				var c: Vector3 = b.get_meta("home")
				b.position = c + Vector3(sin(t * 1.3 + ph) * (0.5 + 0.3 * sin(t * 0.7 + ph)), 0.35 + sin(t * 2.1 + ph) * 0.25, cos(t * 1.1 + ph * 1.3) * 0.5)

func _update_pile() -> void:
	var want := mini(36, int(ceil(G.wood / 2.0)))
	if want == pile_shown:
		return
	pile_shown = want
	for c in woodpile.get_children():
		c.queue_free()
	var bark := B.tmat("bark", "7a5c42", 1.0, 0.95)
	var end_grain := B.mat("dcc092", 0.85)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for k in range(want):
		# rows of 6 logs, stacked 6 high, lying front-to-back
		var row := k / 6
		var col := k % 6
		var x := -0.75 + col * 0.3 + (0.15 if row % 2 == 1 else 0.0)
		var y := 0.14 + row * 0.26
		var r := rng.randf_range(0.12, 0.15)
		var ll := rng.randf_range(0.9, 1.05)
		B.cyl(woodpile, r, r, ll, Vector3(x, y, 0), bark, Vector3(PI / 2.0, 0, 0), 9)
		B.cyl(woodpile, r * 0.9, r * 0.9, 0.012, Vector3(x, y, ll / 2.0), end_grain, Vector3(PI / 2.0, 0, 0), 9)

func _build_shop() -> void:
	var s := Node3D.new()
	s.position = SHOP
	add_child(s)
	var post := B.mat("fdf6e6", 0.7)
	var plank := B.mat("e0b684", 0.8)
	# open-fronted lean-to: tall at the front, low at the back
	for p in [Vector3(-2.4, 1.45, 1.0), Vector3(2.4, 1.45, 1.0)]:
		B.box(s, Vector3(0.18, 2.9, 0.18), p, post)
	for p in [Vector3(-2.4, 1.15, -1.3), Vector3(2.4, 1.15, -1.3)]:
		B.box(s, Vector3(0.18, 2.3, 0.18), p, post)
	B.box(s, Vector3(4.9, 2.3, 0.1), Vector3(0, 1.15, -1.35), plank)
	# plump upright boards in two warm tones, inside and out
	for k in range(14):
		var bm := B.mat("e8c295" if k % 2 == 0 else "dcb083", 0.8)
		B.mesh_inst(s, B.round_box(Vector3(0.345, 2.3, 0.06), 0.028), Vector3(-2.28 + k * 0.351, 1.15, -1.28), bm)
	for sx in [-1.0, 1.0]:
		for k in range(7):
			var bm := B.mat("8fbfb0" if k % 2 == 0 else "a5cfc0", 0.8)
			for off in [0.06, -0.06]:
				B.mesh_inst(s, B.round_box(Vector3(0.06, 2.3, 0.32), 0.028), Vector3(sx * (2.45 + off), 1.15, -1.14 + k * 0.33), bm)
	for sx in [-2.45, 2.45]:
		B.box(s, Vector3(0.1, 2.3, 2.3), Vector3(sx, 1.15, -0.15), plank)
	Roofs.slope(s, Transform3D(Basis(Vector3.UP, PI / 2.0) * Basis(Vector3(0, 0, 1), -0.25), Vector3(0, 3.03, 1.38)), 3.2, 5.5, "e0705e", 0.45, true)
	B.box(s, Vector3(5.0, 0.06, 2.5), Vector3(0, 0.03, -0.15), B.tmat("planks", "dcb083", 0.8, 0.9))
	# workbench along the back wall, left side
	var top := B.mat("d9a875", 0.7)
	B.box(s, Vector3(2.2, 0.1, 0.8), Vector3(-1.1, 0.9, -0.8), top)
	for p in [Vector3(-2.1, 0.43, -1.1), Vector3(-0.1, 0.43, -1.1), Vector3(-2.1, 0.43, -0.5), Vector3(-0.1, 0.43, -0.5)]:
		B.box(s, Vector3(0.1, 0.86, 0.1), p, post)
	B.box(s, Vector3(2.0, 0.06, 0.6), Vector3(-1.1, 0.3, -0.8), plank)
	# vise, saw, mallet and a few boards on the bench; tools hung on the wall
	var steel := B.mat("93a4ab", 0.4, 0.4)
	B.box(s, Vector3(0.25, 0.16, 0.2), Vector3(-1.95, 1.03, -0.45), steel)
	B.box(s, Vector3(0.7, 0.012, 0.18), Vector3(-0.9, 0.96, -0.7), B.mat("c9ced4", 0.25, 0.85), Vector3(0, 0.3, 0))
	B.box(s, Vector3(0.14, 0.05, 0.05), Vector3(-0.5, 0.97, -0.57), B.mat("8a5a3a"), Vector3(0, 0.3, 0))
	B.box(s, Vector3(1.6, 0.04, 0.22), Vector3(-1.2, 0.98, -1.0), B.mat("f0cf9f", 0.8))
	B.box(s, Vector3(1.4, 0.04, 0.2), Vector3(-1.1, 1.02, -0.98), B.mat("e0b684", 0.8), Vector3(0, 0.05, 0))
	for k in range(3):
		var hx := -2.0 + k * 0.6
		B.box(s, Vector3(0.04, 0.7, 0.04), Vector3(hx, 1.75, -1.27), B.mat("b08a5a", 0.7))
	B.box(s, Vector3(0.05, 0.18, 0.22), Vector3(-2.0, 2.0, -1.24), steel)
	B.box(s, Vector3(0.3, 0.05, 0.05), Vector3(-1.4, 1.45, -1.25), steel)
	B.box(s, Vector3(0.05, 0.25, 0.12), Vector3(-0.8, 1.42, -1.25), steel)
	# woodpile on the right: grows with your lumber
	woodpile = Node3D.new()
	woodpile.position = Vector3(1.3, 0.06, -0.55)
	s.add_child(woodpile)
	# chopping block out front with an axe resting in it
	var bark := B.tmat("bark", "a07a56", 1.0, 0.95)
	B.cyl(s, 0.34, 0.38, 0.55, Vector3(1.6, 0.27, 1.9), bark, Vector3.ZERO, 12)
	B.cyl(s, 0.32, 0.32, 0.02, Vector3(1.6, 0.555, 1.9), B.mat("dcc092", 0.85), Vector3.ZERO, 12)
	var axe := Node3D.new()
	axe.position = Vector3(1.6, 0.6, 1.9)
	axe.rotation = Vector3(0.0, 0.6, -0.5)
	s.add_child(axe)
	B.box(axe, Vector3(0.05, 0.8, 0.05), Vector3(0, 0.38, 0), B.mat("b08a5a", 0.7))
	B.box(axe, Vector3(0.2, 0.13, 0.06), Vector3(0.05, 0.0, 0), steel)
	# fascia beam and knee braces along the open front
	B.box(s, Vector3(5.0, 0.22, 0.16), Vector3(0, 2.78, 1.0), post)
	for sx in [-1.0, 1.0]:
		B.box(s, Vector3(0.1, 0.75, 0.1), Vector3(sx * 2.1, 2.42, 1.0), post, Vector3(0, 0, sx * 0.78))
	# a lantern hanging from the beam, lit after dusk by the shed's own lamp
	B.box(s, Vector3(0.02, 0.3, 0.02), Vector3(-1.6, 2.52, 1.0), steel)
	B.box(s, Vector3(0.16, 0.04, 0.16), Vector3(-1.6, 2.36, 1.0), B.mat("5f7f86", 0.5, 0.3))
	B.box(s, Vector3(0.13, 0.2, 0.13), Vector3(-1.6, 2.24, 1.0), B.mat("ffd690", 0.3))
	B.box(s, Vector3(0.18, 0.03, 0.18), Vector3(-1.6, 2.13, 1.0), B.mat("5f7f86", 0.5, 0.3))
	lamp = OmniLight3D.new()
	lamp.light_color = Color("ffc979")
	lamp.omni_range = 5.5
	lamp.light_energy = 0.0
	lamp.position = Vector3(-1.6, 2.15, 1.15)
	s.add_child(lamp)
	var glow := OmniLight3D.new()   # a little warmth under the roof, day and night
	glow.light_color = Color("ffe0b0")
	glow.omni_range = 4.2
	glow.light_energy = 1.3
	glow.light_specular = 0.1
	glow.position = Vector3(0.2, 1.9, 0.5)
	s.add_child(glow)
	# sawhorse with a log across it, a bucket and a rain barrel at the side
	var horse := Node3D.new()
	horse.position = Vector3(-1.4, 0, 2.3)
	horse.rotation.y = 0.15
	s.add_child(horse)
	B.box(horse, Vector3(1.3, 0.1, 0.12), Vector3(0, 0.72, 0), plank)
	for lx in [-0.5, 0.5]:
		for lz in [-1.0, 1.0]:
			B.box(horse, Vector3(0.07, 0.8, 0.07), Vector3(lx, 0.36, lz * 0.16), post, Vector3(lz * 0.32, 0, 0))
	B.cyl(horse, 0.17, 0.17, 1.6, Vector3(0.1, 0.94, 0), bark, Vector3(0, 0, PI / 2), 10)
	B.cyl(horse, 0.155, 0.155, 0.02, Vector3(0.91, 0.94, 0), B.mat("dcc092", 0.85), Vector3(0, 0, PI / 2), 10)
	B.cyl(s, 0.16, 0.13, 0.3, Vector3(-0.45, 0.15, 1.6), B.mat("e0705e", 0.6), Vector3.ZERO, 10)
	B.cyl(s, 0.162, 0.162, 0.03, Vector3(-0.45, 0.27, 1.6), steel, Vector3.ZERO, 10)
	B.cyl(s, 0.4, 0.36, 0.95, Vector3(3.0, 0.475, -0.9), B.mat("c98f5c", 0.8), Vector3.ZERO, 14)
	for hy in [0.18, 0.78]:
		B.cyl(s, 0.405, 0.405, 0.05, Vector3(3.0, hy, -0.9), B.mat("8fb8b4", 0.5), Vector3.ZERO, 14)
	B.cyl(s, 0.37, 0.37, 0.02, Vector3(3.0, 0.9, -0.9), B.mat("8fc3cf", 0.08), Vector3.ZERO, 14)
	B.solid(horse, Vector3(1.4, 1.0, 0.5), Vector3(0, 0.5, 0))
	B.solid_cyl(s, 0.42, 1.0, Vector3(3.0, 0.5, -0.9))
	# sign over the front
	var lbl := Label3D.new()
	lbl.font = B.font("Fredoka", 600)
	lbl.text = "WOODSHED"
	lbl.font_size = 64
	lbl.pixel_size = 0.005
	lbl.modulate = Color("6b4429")
	lbl.outline_size = 0
	lbl.double_sided = false
	lbl.position = Vector3(0, 2.72, 1.75)
	B.mesh_inst(s, B.round_box(Vector3(2.5, 0.6, 0.1), 0.045), Vector3(0, 2.72, 1.66), B.mat("c98f5c", 0.7))
	B.mesh_inst(s, B.round_box(Vector3(2.34, 0.45, 0.1), 0.045), Vector3(0, 2.72, 1.68), B.mat("fdf3dc", 0.8))
	# scallops along the eave, a window box of flowers on the side and a heart over the bench
	for k in range(15):
		B.cyl(s, 0.18, 0.18, 0.05, Vector3(-2.52 + k * 0.36, 2.98, 1.6), B.mat("fdf6e6" if k % 2 else "f3cf7c", 0.8), Vector3(PI / 2.0, 0, 0), 18)
	for sx in [-0.075, 0.075]:
		B.sphere(s, 0.12, Vector3(0.45 + sx, 1.85, -1.22), B.mat("e0705e", 0.7), Vector3(1, 1, 0.3), 16)
	B.mesh_inst(s, B.round_box(Vector3(0.17, 0.17, 0.06), 0.02), Vector3(0.45, 1.78, -1.22), B.mat("e0705e", 0.7), Vector3(0, 0, PI / 4.0))
	B.mesh_inst(s, B.round_box(Vector3(0.36, 0.3, 1.5), 0.06), Vector3(-2.74, 1.0, -0.15), B.mat("c98f5c", 0.75))
	var blooms := []
	for k in range(9):
		blooms.append([Transform3D(Basis.from_euler(Vector3(0, k * 1.3, 0.12 * ((k * 5) % 5 - 2))), Vector3(-2.74 + 0.05 * ((k % 3) - 1), 1.1, -0.78 + k * 0.157)), Color(["ff9fc4", "ffd84f", "fff6e8"][k % 3]).srgb_to_linear()])
	Nature.scatter(s, Nature.flower("round", 0.42, 0.1), blooms, B.plant_mat(0.02), true)
	s.add_child(lbl)
	B.solid(s, Vector3(5.0, 2.4, 0.5), Vector3(0, 1.2, -1.15))
	B.solid(s, Vector3(2.3, 1.0, 0.9), Vector3(-1.1, 0.5, -0.8))
	B.solid(s, Vector3(2.0, 1.8, 1.2), Vector3(1.3, 0.9, -0.6))
	for sx in [-2.45, 2.45]:
		B.solid(s, Vector3(0.2, 2.4, 2.3), Vector3(sx, 1.2, -0.15))
	B.solid_cyl(s, 0.4, 1.0, Vector3(1.6, 0.5, 1.9))

## Before it's built, the greenhouse plot is staked out with string and a sign.
func _build_site() -> void:
	site = Node3D.new()
	add_child(site)
	var stake := B.mat("b08a5a", 0.8)
	var string := B.mat("f0e6cc", 0.9)
	var c := [Vector3(GH.position.x, 0, GH.position.y), Vector3(GH.end.x, 0, GH.position.y), Vector3(GH.end.x, 0, GH.end.y), Vector3(GH.position.x, 0, GH.end.y)]
	for k in range(4):
		var a: Vector3 = c[k]
		var e: Vector3 = c[(k + 1) % 4]
		B.box(site, Vector3(0.07, 0.7, 0.07), a + Vector3(0, 0.35, 0), stake)
		var mid := (a + e) / 2.0
		var ln := a.distance_to(e)
		var rot := atan2(e.x - a.x, e.z - a.z)
		B.box(site, Vector3(0.015, 0.015, ln), mid + Vector3(0, 0.55, 0), string, Vector3(0, rot, 0))
	var sg := Node3D.new()
	sg.position = Vector3(GH.end.x + 0.6, 0, GH.position.y + GH.size.y / 2.0)
	sg.rotation.y = PI / 2.0
	site.add_child(sg)
	B.box(sg, Vector3(0.1, 1.3, 0.1), Vector3(0, 0.65, 0), stake)
	B.box(sg, Vector3(1.75, 0.8, 0.06), Vector3(0, 1.2, 0.05), B.mat("fdf6e6"))
	var lbl := Label3D.new()
	lbl.font = B.font("Fredoka", 600)
	lbl.text = "GREENHOUSE\nSITE\nbuild at the woodshed"
	lbl.font_size = 48
	lbl.pixel_size = 0.0031
	lbl.modulate = Color("6a4a35")
	lbl.outline_size = 0
	lbl.position = Vector3(0, 1.2, 0.09)
	sg.add_child(lbl)

func _build_smoke() -> void:
	smoke = GPUParticles3D.new()
	smoke.amount = 26
	smoke.lifetime = 5.0
	smoke.emitting = false
	smoke.position = CHIMNEY
	smoke.visibility_aabb = AABB(Vector3(-6, -1, -6), Vector3(12, 14, 12))
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0.15, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.35, 0.25, 0.1)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.35))
	sc.add_point(Vector2(1, 1.6))
	var sct := CurveTexture.new()
	sct.curve = sc
	pm.scale_curve = sct
	var gr := Gradient.new()
	gr.set_color(0, Color(0.42, 0.4, 0.38, 0.0))
	gr.set_color(1, Color(0.62, 0.61, 0.6, 0.0))
	gr.add_point(0.1, Color(0.4, 0.38, 0.36, 0.7))
	gr.add_point(0.55, Color(0.55, 0.54, 0.53, 0.35))
	var grt := GradientTexture1D.new()
	grt.gradient = gr
	pm.color_ramp = grt
	smoke.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.1, 1.1)
	var qm := StandardMaterial3D.new()
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.vertex_color_use_as_albedo = true
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var puff := GradientTexture2D.new()
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var pg := Gradient.new()
	pg.set_color(0, Color(1, 1, 1, 1))
	pg.set_color(1, Color(1, 1, 1, 0))
	puff.gradient = pg
	qm.albedo_texture = puff
	q.material = qm
	smoke.draw_pass_1 = q
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(smoke)

func _build_picnic() -> Node3D:
	var n := Node3D.new()
	n.position = PICNIC
	n.rotation.y = 0.5
	add_child(n)
	var wood := B.mat("e0b684", 0.8)
	var leg := B.mat("c98f5c", 0.8)
	for k in range(4):
		B.mesh_inst(n, B.round_box(Vector3(2.2, 0.08, 0.235), 0.035), Vector3(0, 0.78, -0.36 + k * 0.24), wood)
	for sz in [-0.85, 0.85]:
		B.mesh_inst(n, B.round_box(Vector3(2.2, 0.08, 0.38), 0.035), Vector3(0, 0.45, sz), wood)
		B.mesh_inst(n, B.round_box(Vector3(2.0, 0.09, 0.34), 0.045), Vector3(0, 0.51, sz), B.mat("8fbfb0", 0.9))
	for sx in [-0.8, 0.8]:
		for a in [-0.55, 0.55]:
			B.mesh_inst(n, B.round_box(Vector3(0.12, 1.0, 0.12), 0.04), Vector3(sx, 0.4, a * 0.85), leg, Vector3(a * 0.9, 0, 0))
		B.mesh_inst(n, B.round_box(Vector3(0.12, 0.11, 2.0), 0.04), Vector3(sx, 0.38, 0), leg)
	# a checked cloth hanging over the edges
	var img := Image.create(64, 64, false, Image.FORMAT_RGB8)
	for y in range(64):
		for x in range(64):
			var q := int(x < 32) + int(y < 32)
			img.set_pixel(x, y, Color("fdf6e6").lerp(Color("e0705e"), q * 0.5))
	img.generate_mipmaps()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_texture = ImageTexture.create_from_image(img)
	cloth.uv1_triplanar = true
	cloth.uv1_scale = Vector3.ONE * 3.6
	cloth.roughness = 0.95
	B.mesh_inst(n, B.round_box(Vector3(1.7, 0.02, 1.06), 0.009), Vector3(0, 0.83, 0), cloth)
	for sz in [-0.53, 0.53]:
		B.mesh_inst(n, B.round_box(Vector3(1.7, 0.2, 0.02), 0.009), Vector3(0, 0.74, sz), cloth)
	# a hamper, a pie, lemonade with two glasses, and a slice of melon each
	var wick := B.tmat("straw", "d9a865", 2.0, 0.9)
	B.mesh_inst(n, B.round_box(Vector3(0.48, 0.26, 0.34), 0.07), Vector3(-0.55, 0.97, -0.12), wick)
	B.mesh_inst(n, B.round_box(Vector3(0.5, 0.05, 0.36), 0.022), Vector3(-0.55, 1.1, -0.12), B.mat("c98f5c", 0.8))
	var grip := TorusMesh.new()
	grip.inner_radius = 0.15
	grip.outer_radius = 0.185
	B.mesh_inst(n, grip, Vector3(-0.55, 1.1, -0.12), B.mat("c98f5c", 0.8), Vector3(PI / 2.0, 0, 0))
	B.cyl(n, 0.2, 0.15, 0.06, Vector3(0.0, 0.87, 0.15), B.mat("9fb8dc", 0.35), Vector3.ZERO, 26)
	B.sphere(n, 0.18, Vector3(0.0, 0.89, 0.15), B.mat("e8b066", 0.8), Vector3(1, 0.42, 1), 26)
	B.sphere(n, 0.05, Vector3(0.0, 0.97, 0.15), B.mat("d9483c", 0.35), Vector3.ONE, 14)
	B.cyl(n, 0.08, 0.1, 0.26, Vector3(0.5, 0.97, -0.18), B.mat("fbe48a", 0.1), Vector3.ZERO, 22)
	B.cyl(n, 0.082, 0.082, 0.03, Vector3(0.5, 1.1, -0.18), B.mat("fffdf4", 0.2), Vector3.ZERO, 22)
	for gx in [0.32, 0.72]:
		B.cyl(n, 0.045, 0.035, 0.12, Vector3(gx, 0.9, 0.12), B.mat("fbe48a", 0.1), Vector3.ZERO, 16)
	for q in [[0.55, 0.33, 0.4], [-0.45, 0.3, -0.3]]:
		var mel := B.cyl(n, 0.13, 0.13, 0.05, Vector3(q[0], 0.88, q[1]), B.mat("7fb86a", 0.6), Vector3(PI / 2.0 - 0.1, q[2], 0), 22)
		B.cyl(mel, 0.112, 0.112, 0.056, Vector3.ZERO, B.mat("f07f78", 0.5), Vector3.ZERO, 22)
	# a striped parasol to sit under
	B.mesh_inst(n, B.round_cyl(0.035, 0.035, 2.0, 12), Vector3(0, 1.75, 0), B.mat("fdf6e6", 0.7))
	var pr := 1.55
	for k in range(12):
		var a := k * TAU / 12.0
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := 6
		for r in range(rows):
			var r0 := float(r) / rows
			var r1 := float(r + 1) / rows
			var q := []
			for v in [[r0, a], [r0, a + TAU / 12.0], [r1, a + TAU / 12.0], [r1, a]]:
				q.append(Vector3(cos(v[1]) * v[0] * pr, 0.62 * (1.0 - v[0] * v[0]), sin(v[1]) * v[0] * pr))
			for t in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3(q[t].x * 0.7, 1.0, q[t].z * 0.7).normalized())
				st.add_vertex(q[t])
		var pm := B.mat("e0705e" if k % 2 == 0 else "fdf6e6", 0.9).duplicate() as StandardMaterial3D
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.uv1_triplanar = false
		B.mesh_inst(n, st.commit(), Vector3(0, 2.2, 0), pm)
		for h2 in [0.25, 0.75]:
			var sa: float = a + h2 * TAU / 12.0
			var sc := B.cyl(n, 0.2, 0.2, 0.03, Vector3(cos(sa) * pr * 0.985, 2.19, sin(sa) * pr * 0.985), pm, Vector3.ZERO, 18)
			sc.basis = Basis(Vector3.UP, PI / 2.0 - sa) * Basis(Vector3.RIGHT, PI / 2.0)
	B.sphere(n, 0.08, Vector3(0, 2.86, 0), B.mat("f3cf7c", 0.5), Vector3.ONE, 16)
	B.solid(n, Vector3(2.1, 0.9, 2.0), Vector3(0, 0.45, 0))
	return n

func _build_compost() -> Node3D:
	var n := Node3D.new()
	n.position = COMPOST
	n.rotation.y = PI / 2.0
	add_child(n)
	var slat := B.mat("d9a875", 0.8)
	for sx in [-0.8, 0.8]:
		for k in range(4):
			B.box(n, Vector3(0.06, 0.16, 1.3), Vector3(sx, 0.12 + k * 0.22, 0), slat)
	for k in range(4):
		B.box(n, Vector3(1.66, 0.16, 0.06), Vector3(0, 0.12 + k * 0.22, -0.65), slat)
	for k in range(2):
		B.box(n, Vector3(1.66, 0.16, 0.06), Vector3(0, 0.12 + k * 0.22, 0.65), slat)
	for p in [Vector3(-0.8, 0.5, -0.65), Vector3(0.8, 0.5, -0.65), Vector3(-0.8, 0.5, 0.65), Vector3(0.8, 0.5, 0.65)]:
		B.box(n, Vector3(0.1, 1.0, 0.1), p, B.mat("fdf6e6", 0.75))
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color("5e4532")
	soil.roughness = 1.0
	soil.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	B.box(n, Vector3(1.55, 0.5, 1.25), Vector3(0, 0.3, 0), soil)
	for k in range(7):
		B.sphere(n, rng.randf_range(0.25, 0.38), Vector3(rng.randf_range(-0.45, 0.45), 0.55, rng.randf_range(-0.35, 0.35)), soil, Vector3(1.2, 0.45, 1.0), 10)
	for k in range(5):
		B.box(n, Vector3(0.25, 0.02, 0.06), Vector3(-0.4 + k * 0.2, 0.71, -0.2 + (k % 2) * 0.3), B.mat(["c9a64a", "7a9a3a", "b5823c"][k % 3]), Vector3(0, k * 0.9, 0))
	# pitchfork leaning on the side
	var f := Node3D.new()
	f.position = Vector3(1.0, 0, 0.2)
	f.rotation.z = 0.25
	n.add_child(f)
	B.box(f, Vector3(0.04, 1.4, 0.04), Vector3(0, 0.75, 0), B.mat("b08a5a", 0.7))
	for k in range(3):
		B.box(f, Vector3(0.015, 0.3, 0.015), Vector3(0, 0.12, -0.08 + k * 0.08), B.mat("5c6168", 0.35, 0.7))
	B.solid(n, Vector3(1.7, 1.0, 1.4), Vector3(0, 0.5, 0))
	return n

func _build_hives() -> Node3D:
	var n := Node3D.new()
	n.position = HIVES
	add_child(n)
	var stand := B.mat("c98f5c", 0.8)
	bees = []
	var cols := ["f0b5a6", "f6d57e", "a5cfc0"]
	for k in range(3):
		var h := Node3D.new()
		h.position = Vector3(-1.8 + k * 1.8, 0, 0)
		h.rotation.y = (k - 1) * 0.12
		n.add_child(h)
		var paint := B.mat(cols[k], 0.75)
		B.box(h, Vector3(0.8, 0.08, 0.7), Vector3(0, 0.35, 0), stand)
		for sx in [-0.3, 0.3]:
			for sz in [-0.25, 0.25]:
				B.box(h, Vector3(0.08, 0.35, 0.08), Vector3(sx, 0.17, sz), stand)
		for s in range(3):
			B.mesh_inst(h, B.round_box(Vector3(0.68 - s * 0.04, 0.29, 0.56 - s * 0.03), 0.1), Vector3(0, 0.53 + s * 0.27, 0), paint)
		B.mesh_inst(h, B.round_box(Vector3(0.8, 0.12, 0.7), 0.05), Vector3(0, 1.24, 0), B.mat("fdf6e6", 0.7))
		B.sphere(h, 0.3, Vector3(0, 1.27, 0), B.mat("d9a875", 0.75), Vector3(1.1, 0.5, 0.95), 22)
		B.box(h, Vector3(0.3, 0.035, 0.02), Vector3(0, 0.43, 0.255), B.mat("2a2018"))
		B.box(h, Vector3(0.36, 0.03, 0.1), Vector3(0, 0.41, 0.3), stand)
		for b in range(4):
			var bee := Node3D.new()
			n.add_child(bee)
			bee.set_meta("home", h.position + Vector3(0, 0.5, 0.6))
			B.sphere(bee, 0.03, Vector3.ZERO, B.mat("e0b030", 0.6), Vector3(1, 0.9, 1.4), 6)
			B.sphere(bee, 0.022, Vector3(0, 0.025, 0), B.mat("f4f4ff", 0.3), Vector3(1.6, 0.3, 0.8), 6)
			bees.append(bee)
	# wildflowers around the hives
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for k in range(12):
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.5, 3.2)
		Nature.wild(n, Vector3(cos(a) * r, 0, sin(a) * r * 0.7 + 0.6), 0.32, 6, rng.randf_range(0.35, 0.55), ["round", "tulip", "bell"][k % 3])
	B.solid(n, Vector3(5.0, 1.4, 0.8), Vector3(0, 0.7, 0))
	return n

func _build_greenhouse() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	var c := Vector3(GH.get_center().x, 0, GH.get_center().y)
	var w := GH.size.x
	var d := GH.size.y
	var frame := B.mat("8fc4b4", 0.6)
	var cream := B.mat("fdf6e6", 0.7)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.82, 0.93, 0.96, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.04
	glass.metallic_specular = 1.0
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var brick := B.wmat("stone", "e8c8b0", 0.9, 0.9, 1.0, 0.3)
	var x0 := GH.position.x
	var x1 := GH.end.x
	var z0 := GH.position.y
	var z1 := GH.end.y
	var door_z := c.z
	# brick-paved floor and low brick walls
	B.box(n, Vector3(w, 0.04, d), c + Vector3(0, -0.006, 0), B.tmat("stone", "e3cfb4", 0.6, 0.95))
	var knee := 0.6
	B.box(n, Vector3(w, knee, 0.22), Vector3(c.x, knee / 2.0, z0), brick)
	B.box(n, Vector3(w, knee, 0.22), Vector3(c.x, knee / 2.0, z1), brick)
	B.box(n, Vector3(0.22, knee, d), Vector3(x0, knee / 2.0, c.z), brick)
	# east wall: a doorway facing the farm path
	var gap := 2.2
	var seg := (d - gap) / 2.0
	B.box(n, Vector3(0.22, knee, seg), Vector3(x1, knee / 2.0, z0 + seg / 2.0), brick)
	B.box(n, Vector3(0.22, knee, seg), Vector3(x1, knee / 2.0, z1 - seg / 2.0), brick)
	# glass walls above the bricks
	var gh := GH_H - knee
	B.box(n, Vector3(w, gh, 0.03), Vector3(c.x, knee + gh / 2.0, z0), glass)
	B.box(n, Vector3(w, gh, 0.03), Vector3(c.x, knee + gh / 2.0, z1), glass)
	B.box(n, Vector3(0.03, gh, d), Vector3(x0, knee + gh / 2.0, c.z), glass)
	B.box(n, Vector3(0.03, gh, seg), Vector3(x1, knee + gh / 2.0, z0 + seg / 2.0), glass)
	B.box(n, Vector3(0.03, gh, seg), Vector3(x1, knee + gh / 2.0, z1 - seg / 2.0), glass)
	B.box(n, Vector3(0.03, GH_H - 2.3, gap), Vector3(x1, 2.3 + (GH_H - 2.3) / 2.0, c.z), glass)
	# white frame: posts every 1.5 m, sills and eaves
	var nx := int(round(w / 1.5))
	for k in range(nx + 1):
		var x := x0 + w * k / nx
		for z in [z0, z1]:
			B.box(n, Vector3(0.08, GH_H, 0.08), Vector3(x, GH_H / 2.0, z), frame)
	var nz := int(round(d / 1.5))
	for k in range(nz + 1):
		var z := z0 + d * k / nz
		B.box(n, Vector3(0.08, GH_H, 0.08), Vector3(x0, GH_H / 2.0, z), frame)
		if absf(z - door_z) > gap / 2.0 - 0.05:
			B.box(n, Vector3(0.08, GH_H, 0.08), Vector3(x1, GH_H / 2.0, z), frame)
	for z in [door_z - gap / 2.0, door_z + gap / 2.0]:
		B.box(n, Vector3(0.1, GH_H, 0.1), Vector3(x1, GH_H / 2.0, z), frame)
	B.box(n, Vector3(0.1, 0.1, gap), Vector3(x1, 2.3, door_z), frame)
	for z in [z0, z1]:
		B.box(n, Vector3(w + 0.1, 0.08, 0.1), Vector3(c.x, knee, z), frame)
		B.box(n, Vector3(w + 0.1, 0.1, 0.12), Vector3(c.x, GH_H, z), frame)
	for x in [x0, x1]:
		B.box(n, Vector3(0.12, 0.1, d + 0.1), Vector3(x, GH_H, c.z), frame)
	# glass gable roof, ridge running east-west
	var rise := GH_RIDGE - GH_H
	var half := d / 2.0
	var slope := sqrt(rise * rise + half * half)
	var ang := atan2(rise, half)
	for side in [-1.0, 1.0]:
		var mid := Vector3(c.x, GH_H + rise / 2.0, c.z + side * half / 2.0)
		B.box(n, Vector3(w + 0.2, 0.03, slope + 0.15), mid, glass, Vector3(side * ang, 0, 0))
		for k in range(nx + 1):
			var x := x0 + w * k / nx
			B.box(n, Vector3(0.07, 0.07, slope + 0.1), Vector3(x, mid.y, mid.z), frame, Vector3(side * ang, 0, 0))
	B.box(n, Vector3(w + 0.3, 0.12, 0.14), Vector3(c.x, GH_RIDGE, c.z), frame)
	# gable ends: glass triangles framed in white
	for x in [x0, x1]:
		for side in [-1.0, 1.0]:
			B.box(n, Vector3(0.03, rise * 0.55, half * 0.9), Vector3(x, GH_H + rise * 0.3, c.z + side * half * 0.45), glass)
		B.box(n, Vector3(0.08, rise, 0.08), Vector3(x, GH_H + rise / 2.0, c.z), frame)
	# a cream cap on the low walls, scallops along the eaves and golden knobs on the ridge
	for z in [z0, z1]:
		B.mesh_inst(n, B.round_box(Vector3(w + 0.3, 0.12, 0.34), 0.05), Vector3(c.x, knee, z), cream)
	B.mesh_inst(n, B.round_box(Vector3(0.34, 0.12, d), 0.05), Vector3(x0, knee, c.z), cream)
	for z in [z0 + seg / 2.0, z1 - seg / 2.0]:
		B.mesh_inst(n, B.round_box(Vector3(0.34, 0.12, seg), 0.05), Vector3(x1, knee, z), cream)
	for x in [x0, x1]:
		var ns := int(d / 0.4)
		for k in range(ns):
			B.cyl(n, 0.2, 0.2, 0.05, Vector3(x, GH_H + 0.02, z0 + (k + 0.5) * d / ns), cream if k % 2 == 0 else frame, Vector3(0, 0, PI / 2.0), 18)
		B.sphere(n, 0.16, Vector3(x, GH_RIDGE + 0.22, c.z), B.mat("f3cf6a", 0.4, 0.2), Vector3.ONE, 18)
	# a sign over the door and a round flower tub each side of it
	B.mesh_inst(n, B.round_box(Vector3(0.12, 0.5, 2.3), 0.05), Vector3(x1 + 0.12, GH_H + 0.45, c.z), B.mat("c98f5c", 0.75))
	B.mesh_inst(n, B.round_box(Vector3(0.12, 0.36, 2.14), 0.05), Vector3(x1 + 0.145, GH_H + 0.45, c.z), B.mat("fdf3dc", 0.8))
	var gl := Label3D.new()
	gl.font = B.font("Fredoka", 600)
	gl.text = "Greenhouse"
	gl.font_size = 64
	gl.pixel_size = 0.0045
	gl.outline_size = 0
	gl.double_sided = false
	gl.modulate = Color("6b4429")
	gl.position = Vector3(x1 + 0.215, GH_H + 0.45, c.z)
	gl.rotation.y = PI / 2.0
	n.add_child(gl)
	for sg in [-1.0, 1.0]:
		var tz: float = c.z + sg * (gap / 2.0 + 0.55)
		B.cyl(n, 0.38, 0.29, 0.45, Vector3(x1 + 0.6, 0.23, tz), B.mat("e0906e", 0.8), Vector3.ZERO, 24)
		B.cyl(n, 0.41, 0.41, 0.09, Vector3(x1 + 0.6, 0.43, tz), B.mat("e8a184", 0.8), Vector3.ZERO, 24)
		Nature.wild(n, Vector3(x1 + 0.6, 0.45, tz), 0.3, 12, 0.45, "tulip" if sg < 0 else "round")
	# hanging baskets down the middle, with a swag of bulbs between
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color("ffeccb")
	bulb.emission_enabled = true
	bulb.emission = Color("ffca80")
	bulb.emission_energy_multiplier = 1.4
	var nb := 4
	for k in range(nb):
		var bx := x0 + w * (k + 0.5) / nb
		B.cyl(n, 0.012, 0.012, 1.3, Vector3(bx, GH_RIDGE - 0.65, c.z), cream, Vector3.ZERO, 6)
		B.sphere(n, 0.28, Vector3(bx, GH_RIDGE - 1.42, c.z), B.mat("c98f5c", 0.85), Vector3(1, 0.75, 1), 22)
		var fern := B.mesh_inst(n, B.fern_mesh(16, 0.62, k), Vector3(bx, GH_RIDGE - 1.3, c.z), B.plant_mat(0.03))
		fern.scale = Vector3(1, 1.2, 1)
		Nature.posy(n, Vector3(bx, GH_RIDGE - 1.32, c.z), 0.3, 14, 0.24, "round", ["ff9fc4", "fff6e8", "c9a4e8", "ffb48f"])
	for k in range(41):
		var t := k / 40.0
		B.sphere(n, 0.04, Vector3(lerpf(x0, x1, t), GH_RIDGE - 0.12 - absf(sin(t * PI * nb)) * 0.28, c.z + 0.05), bulb, Vector3(1, 1.25, 1), 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# potting bench and pots along the west wall
	var top := B.mat("d9a875", 0.75)
	B.mesh_inst(n, B.round_box(Vector3(0.75, 0.09, 4.1), 0.035), Vector3(x0 + 0.55, 0.85, c.z), top)
	for z in [c.z - 1.8, c.z + 1.8]:
		B.mesh_inst(n, B.round_box(Vector3(0.6, 0.85, 0.1), 0.03), Vector3(x0 + 0.55, 0.42, z), top)
	for k in range(6):
		var pz := c.z - 1.6 + k * 0.64
		B.cyl(n, 0.15, 0.11, 0.2, Vector3(x0 + 0.55, 0.99, pz), B.mat(["e0906e", "8fbfb0", "f3cf7c"][k % 3], 0.7), Vector3.ZERO, 20)
		Nature.posy(n, Vector3(x0 + 0.55, 1.07, pz), 0.08, 5, 0.3, ["round", "tulip", "bell"][k % 3])
	# watering can by the door
	B.cyl(n, 0.14, 0.15, 0.3, Vector3(x1 - 0.5, 0.17, z1 - 0.5), B.mat("8fbfb0", 0.5), Vector3.ZERO, 12)
	# walls you can't walk through (with the doorway open)
	B.solid(n, Vector3(w, 2.6, 0.2), Vector3(c.x, 1.3, z0))
	B.solid(n, Vector3(w, 2.6, 0.2), Vector3(c.x, 1.3, z1))
	B.solid(n, Vector3(0.2, 2.6, d), Vector3(x0, 1.3, c.z))
	B.solid(n, Vector3(0.2, 2.6, seg), Vector3(x1, 1.3, z0 + seg / 2.0))
	B.solid(n, Vector3(0.2, 2.6, seg), Vector3(x1, 1.3, z1 - seg / 2.0))
	return n
