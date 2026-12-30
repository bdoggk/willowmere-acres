extends Node3D
## Farm extras out in the world: the preserves shed beside the farm path, the
## orchard east of the East field, sprinkler valves at the corner of each field,
## and the valley calendar by the mailbox. The rules live in g.gd
## ("Farm extras"); the numbers in data/preserves.json, orchard.json,
## sprinklers.json and birthdays.json. woodwork.gd creates this node.

const SHED := Vector3(14, 0, 0)               # preserves shed, open to the farm path on its west side
const STATION_Z := [-3.0, -1.0, 1.0, 3.0]     # where each machine stands along the shed's back wall
const ORCHARD := Rect2(70, -2, 20, 20)        # the orchard, east of the East field
const ORCH_X := [74.0, 80.0, 86.0]            # tree spots in each row
const ORCH_Z := [2.0, 8.0, 14.0]              # one row per tree kind (apple, pear, cherry)
const CAL := Vector3(-6.6, 0, -19.6)          # the valley calendar, outside the front fence west of the gate
const VALVE := Vector3(-1.3, 0, 1.5)          # a field's sprinkler valve, from its north-west corner
const CONFIRM_MS := 6000                      # how long a "press again to confirm" stays open

var m: Node3D
var shed: Node3D
var station_labels := {}     # machine id -> Label3D over it
var station_goods := {}      # machine id -> Array of display nodes for goods ready
var trees: Array = []        # orchard plot nodes: {root, tree, canopy, mat, fruit: Array}
var canopy_mesh: ArrayMesh
var sprinklers := {}         # field id -> {heads: Node3D, spray: CPUParticles3D}
var cal_label: Label3D
var cal_title: Label3D
var _confirm_key := ""
var _confirm_at := 0
var _season_shown := -1

func _init() -> void:
	name = "Extras"

## True where the extras stand, so trees, bushes, flowers and forage keep clear.
static func claims(x: float, z: float, pad: float) -> bool:
	var p := Vector2(x, z)
	if ORCHARD.grow(pad).has_point(p):
		return true
	if Rect2(SHED.x - 3.5, SHED.z - 5.0, 7.0, 10.0).grow(pad).has_point(p):
		return true
	if p.distance_to(Vector2(CAL.x, CAL.z)) < 1.2 + pad:
		return true
	for f in G.FIELDS:
		if f.get("greenhouse", false):
			continue
		if p.distance_to(Vector2(float(f["x0"]) + VALVE.x, float(f["z0"]) + VALVE.z)) < 0.8 + pad:
			return true
	return false

func build() -> void:
	_build_calendar()
	_build_orchard()
	_build_valves()

## The interactables this adds to main's list. "cond" hides one when it doesn't apply.
func register(list: Array) -> void:
	# preserves shed: one spot per machine, with a prompt that says what pressing does
	for k in range(G.PRESERVES.size()):
		var mc: Dictionary = G.PRESERVES[k]
		var id: String = mc["id"]
		var pos := SHED + Vector3(1.2, 0, float(STATION_Z[k % STATION_Z.size()]))
		var nm: String = mc["name"]
		var out_name := String(G.ITEMS[mc["output"]]["name"]).to_lower()
		var here := func(): return G.built.get("preserves", false)
		list.append({"pos": pos, "r": 2.0, "label": "%s: collect the %s" % [nm, out_name], "act": func(): G.use_machine(id),
			"cond": func(): return here.call() and int(G.machine_state(id)["out"]) > 0})
		list.append({"pos": pos, "r": 2.0, "label": "%s (working until morning)" % nm, "act": func(): G.use_machine(id),
			"cond": func(): return here.call() and int(G.machine_state(id)["out"]) == 0 and int(G.machine_state(id)["in"]) > 0})
		list.append({"pos": pos, "r": 2.0, "label": "%s: load it for the night" % nm, "act": func(): G.use_machine(id),
			"cond": func(): return here.call() and int(G.machine_state(id)["out"]) == 0 and int(G.machine_state(id)["in"]) == 0})
	# orchard plots
	for i in range(G.orchard_plots()):
		var idx := i
		var kind: Dictionary = G.orchard_kind(i)
		var pos := _plot_pos(i)
		var tname := String(kind["name"]).to_lower()
		var fruit := String(G.ITEMS[kind["fruit"]]["name"]).to_lower()
		list.append({"pos": pos, "r": 2.2, "label": "Plant a young %s (%s)" % [tname, G.money_text(float(kind["price"]))], "act": func(): _plant(idx),
			"cond": func(): return G.orchard[idx].is_empty()})
		list.append({"pos": pos, "r": 2.2, "label": "Pick the %s" % fruit, "act": func(): _pick(idx),
			"cond": func(): return not G.orchard[idx].is_empty() and int(G.orchard[idx]["fruit"]) > 0})
		list.append({"pos": pos, "r": 2.2, "label": "Young " + tname, "act": func(): G.pick_fruit(idx),
			"cond": func(): return not G.orchard[idx].is_empty() and int(G.orchard[idx]["fruit"]) == 0 and not G.tree_grown(idx)})
		list.append({"pos": pos, "r": 2.2, "label": String(kind["name"]), "act": func(): G.pick_fruit(idx),
			"cond": func(): return not G.orchard[idx].is_empty() and int(G.orchard[idx]["fruit"]) == 0 and G.tree_grown(idx)})
	# sprinkler valves, one at the corner of each field
	for f in G.FIELDS:
		if f.get("greenhouse", false):
			continue
		var fid: String = f["id"]
		var pos := Vector3(float(f["x0"]), 0, float(f["z0"])) + VALVE
		list.append({"pos": pos, "r": 2.0, "label": "Put in sprinklers (%s)" % G.sprinkler_cost_text(), "act": func(): _install(fid),
			"cond": func(): return G.owned.get(fid, false) and G.can_sprinkle(fid)})
		list.append({"pos": pos, "r": 2.0, "label": "Sprinkler valve", "act": func(): G.say("The sprinklers water every planted plot here at dawn, from spring to autumn. In winter the pipes are drained."),
			"cond": func(): return G.sprinkled.get(fid, false)})
	# the calendar
	list.append({"pos": CAL + Vector3(0, 0, 0.8), "r": 2.2, "label": "Valley calendar", "act": _read_calendar})

## Rebuilds whatever changed: called by woodwork on every world change and each morning.
func refresh() -> void:
	if G.built.get("preserves", false) and shed == null:
		_build_shed()
	elif not G.built.get("preserves", false) and shed != null:
		shed.queue_free()
		shed = null
		station_labels = {}
		station_goods = {}
	_refresh_shed()
	_refresh_orchard()
	_refresh_sprinklers()
	_refresh_calendar()

func _process(_delta: float) -> void:
	var on := G.sprinklers_on()
	for fid in sprinklers:
		var sp: CPUParticles3D = sprinklers[fid]["spray"]
		if sp.emitting != on:
			sp.emitting = on

## Spending money or lumber takes two presses, so a stray press never buys anything.
func _confirmed(key: String, msg: String) -> bool:
	var now := Time.get_ticks_msec()
	if _confirm_key == key and now - _confirm_at < CONFIRM_MS:
		_confirm_key = ""
		return true
	_confirm_key = key
	_confirm_at = now
	G.say("%s Press %s again to go ahead." % [msg, G.k("E")])
	return false

func _plant(i: int) -> void:
	var kind: Dictionary = G.orchard_kind(i)
	if G.season() == 3:
		G.plant_tree(i)   # explains that the ground is frozen
		return
	if _confirmed("plant%d" % i, "A young %s costs %s." % [String(kind["name"]).to_lower(), G.money_text(float(kind["price"]))]):
		G.plant_tree(i)

func _pick(i: int) -> void:
	G.pick_fruit(i)
	if i < trees.size():
		var tr: Node3D = trees[i]["tree"]
		var tw := create_tween()
		tw.tween_property(tr, "rotation:z", 0.06, 0.08)
		tw.tween_property(tr, "rotation:z", -0.05, 0.12)
		tw.tween_property(tr, "rotation:z", 0.0, 0.15)

func _install(fid: String) -> void:
	if _confirmed("sprinkle" + fid, "Sprinklers for the %s cost %s." % [String(G.field_def(fid)["name"]).to_lower(), G.sprinkler_cost_text()]):
		G.install_sprinklers(fid)

func _read_calendar() -> void:
	var up: Array = G.upcoming(3)
	if up.is_empty():
		G.say("Nothing on the calendar for the next two weeks.")
	else:
		G.say("Coming up: " + ".  ".join(up) + ".")

# ------------------------------------------------------------------ preserves shed
func _build_shed() -> void:
	shed = Node3D.new()
	shed.position = SHED
	add_child(shed)
	var post := B.wmat("boards", "96694a", 1.0, 0.8, 1.0, 0.4)
	var wall := B.wmat("planks", "c9a676", 0.6, 0.85, 1.0, 0.8, 0.0, 0.3)
	var roof := B.wmat("boards", "8c5a44", 0.8, 0.85, 1.0, 0.6, 0.0, 0.5)
	var floor_m := B.tmat("planks", "a8865e", 0.8, 0.9)
	# floor, back wall (east) and two side walls; the west side is open to the path
	B.box(shed, Vector3(5.0, 0.16, 8.4), Vector3(0, 0.08, 0), floor_m)
	B.box(shed, Vector3(0.16, 3.3, 8.4), Vector3(2.42, 1.65, 0), wall)
	for sz in [-4.12, 4.12]:
		B.box(shed, Vector3(5.0, 2.7, 0.16), Vector3(0, 1.35, sz), wall)
	for sz in [-4.12, 0.0, 4.12]:
		B.box(shed, Vector3(0.18, 2.6, 0.18), Vector3(-2.42, 1.3, sz), post)
	B.box(shed, Vector3(0.16, 0.22, 8.4), Vector3(-2.42, 2.55, 0), post)
	# a lean-to roof sloping down towards the path
	B.box(shed, Vector3(6.2, 0.14, 9.2), Vector3(-0.15, 2.95, 0), roof, Vector3(0, 0, 0.11))
	B.solid(shed, Vector3(0.3, 3.0, 8.4), Vector3(2.42, 1.5, 0))
	for sz in [-4.12, 4.12]:
		B.solid(shed, Vector3(5.0, 2.7, 0.3), Vector3(0, 1.35, sz))
	# a name board over the open side
	var sign_n := Label3D.new()
	sign_n.text = "PRESERVES"
	sign_n.font_size = 56
	sign_n.pixel_size = 0.005
	sign_n.modulate = Color("fbf3df")
	sign_n.outline_modulate = Color("3a2a1e")
	sign_n.outline_size = 8
	sign_n.position = Vector3(-2.54, 2.55, 0)
	sign_n.rotation.y = -PI / 2.0
	shed.add_child(sign_n)
	# a shelf along the back wall for finished goods
	B.box(shed, Vector3(0.45, 0.06, 8.0), Vector3(2.1, 1.75, 0), post)
	var makers := {"cheese": _cheese_press, "jam": _jam_kettle, "wheel": _spinning_wheel, "keg": _mead_keg}
	for k in range(G.PRESERVES.size()):
		var mc: Dictionary = G.PRESERVES[k]
		var id: String = mc["id"]
		var st := Node3D.new()
		st.position = Vector3(1.4, 0.16, float(STATION_Z[k % STATION_Z.size()]))
		shed.add_child(st)
		if makers.has(id):
			makers[id].call(st)
		else:
			B.box(st, Vector3(0.8, 0.9, 0.8), Vector3(0, 0.45, 0), post)
		B.solid(shed, Vector3(1.0, 1.2, 1.0), st.position + Vector3(0, 0.6, 0))
		var lbl := Label3D.new()
		lbl.font_size = 36
		lbl.pixel_size = 0.004
		lbl.modulate = Color("fbf3df")
		lbl.outline_modulate = Color("3a2a1e")
		lbl.outline_size = 6
		lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		lbl.position = Vector3(0.3, 2.2, 0)
		st.add_child(lbl)
		station_labels[id] = lbl
		station_goods[id] = _goods_display(String(mc["output"]), int(mc["cap"]), float(STATION_Z[k % STATION_Z.size()]))

func _cheese_press(n: Node3D) -> void:
	var wood := B.wmat("boards", "8a6a45", 1.0, 0.8, 1.0, 0.5)
	var iron := B.mat("3a3632", 0.5, 0.6)
	B.box(n, Vector3(0.9, 0.12, 0.7), Vector3(0, 0.5, 0), wood)
	for sz in [-0.3, 0.3]:
		B.box(n, Vector3(0.1, 0.5, 0.1), Vector3(-0.35, 0.25, sz), wood)
		B.box(n, Vector3(0.1, 0.5, 0.1), Vector3(0.35, 0.25, sz), wood)
		B.box(n, Vector3(0.1, 0.9, 0.1), Vector3(0, 1.0, sz), wood)
	B.box(n, Vector3(0.14, 0.12, 0.72), Vector3(0, 1.45, 0), wood)
	B.cyl(n, 0.035, 0.035, 0.6, Vector3(0, 1.15, 0), iron, Vector3.ZERO, 10)
	B.cyl(n, 0.22, 0.22, 0.04, Vector3(0, 1.55, 0), iron, Vector3.ZERO, 16)
	B.cyl(n, 0.2, 0.2, 0.18, Vector3(0, 0.65, 0), B.mat("e8dcc0", 0.7), Vector3.ZERO, 18)
	B.cyl(n, 0.23, 0.23, 0.05, Vector3(0, 0.82, 0), wood, Vector3.ZERO, 18)

func _jam_kettle(n: Node3D) -> void:
	var iron := B.mat("2e2a26", 0.5, 0.6)
	var copper := B.mat("b86b3c", 0.35, 0.8)
	for k in range(3):
		var a := k * TAU / 3.0
		B.box(n, Vector3(0.05, 0.6, 0.05), Vector3(cos(a) * 0.3, 0.3, sin(a) * 0.3), iron, Vector3(sin(a) * 0.15, 0, -cos(a) * 0.15))
	B.cyl(n, 0.32, 0.26, 0.38, Vector3(0, 0.78, 0), copper, Vector3.ZERO, 20)
	B.cyl(n, 0.3, 0.3, 0.02, Vector3(0, 0.96, 0), B.mat("7a2236", 0.4), Vector3.ZERO, 20)
	B.cyl(n, 0.015, 0.015, 0.7, Vector3(0.1, 1.15, 0.05), B.mat("c9a676", 0.7), Vector3(0.3, 0, 0.2), 6)
	B.cyl(n, 0.2, 0.22, 0.12, Vector3(0, 0.08, 0), B.mat("4a4440", 0.9), Vector3.ZERO, 12)

func _spinning_wheel(n: Node3D) -> void:
	var wood := B.wmat("boards", "a07a50", 1.0, 0.75, 1.0, 0.4)
	B.box(n, Vector3(0.9, 0.08, 0.22), Vector3(0, 0.45, 0), wood)
	for p in [Vector3(-0.38, 0.22, -0.08), Vector3(-0.38, 0.22, 0.08), Vector3(0.38, 0.22, 0)]:
		B.box(n, Vector3(0.05, 0.46, 0.05), p, wood)
	for sz in [-0.06, 0.06]:
		B.box(n, Vector3(0.05, 0.6, 0.05), Vector3(-0.15, 0.75, sz), wood)
	var wheel := Node3D.new()
	wheel.position = Vector3(-0.15, 1.0, 0)
	n.add_child(wheel)
	B.cyl(wheel, 0.4, 0.4, 0.04, Vector3.ZERO, wood, Vector3(PI / 2.0, 0, 0), 24)
	B.cyl(wheel, 0.06, 0.06, 0.08, Vector3.ZERO, B.mat("6a4a30"), Vector3(PI / 2.0, 0, 0), 10)
	B.box(n, Vector3(0.05, 0.4, 0.05), Vector3(0.3, 0.68, 0), wood, Vector3(0, 0, -0.3))
	B.cyl(n, 0.05, 0.05, 0.22, Vector3(0.36, 0.9, 0), B.mat("efe6d4", 0.95), Vector3(0, 0, PI / 2.0), 10)
	B.sphere(n, 0.16, Vector3(0.38, 0.12, 0.25), B.mat("efe6d4", 0.95), Vector3(1, 0.7, 1), 10)

func _mead_keg(n: Node3D) -> void:
	var stave := B.wmat("boards", "8a5a34", 0.8, 0.8, 1.0, 0.4)
	var iron := B.mat("3a3632", 0.5, 0.6)
	for sz in [-0.3, 0.3]:
		B.box(n, Vector3(0.7, 0.18, 0.1), Vector3(0, 0.09, sz), stave)
	B.cyl(n, 0.34, 0.34, 0.8, Vector3(0, 0.52, 0), stave, Vector3(0, 0, PI / 2.0), 20)
	B.cyl(n, 0.38, 0.38, 0.5, Vector3(0, 0.52, 0), stave, Vector3(0, 0, PI / 2.0), 20)
	for sx in [-0.32, 0.32]:
		B.cyl(n, 0.36, 0.36, 0.04, Vector3(sx, 0.52, 0), iron, Vector3(0, 0, PI / 2.0), 20)
	B.cyl(n, 0.025, 0.025, 0.16, Vector3(-0.46, 0.4, 0), B.mat("b8952f", 0.35, 0.8), Vector3(0, 0, PI / 2.0), 8)

## Jars, wheels, skeins or bottles on the shelf above a machine, one per good ready.
func _goods_display(output: String, cap: int, z: float) -> Array:
	var out := []
	for k in range(cap):
		var g := Node3D.new()
		g.position = Vector3(2.1, 1.78, z - 0.55 + (k % 4) * 0.36 + (0.18 if k >= 4 else 0.0))
		shed.add_child(g)
		match output:
			"cheese":
				B.cyl(g, 0.13, 0.13, 0.1, Vector3(0, 0.05 + (0.11 if k >= 4 else 0.0), 0), B.mat("e8c25a", 0.6), Vector3.ZERO, 16)
			"jam":
				B.cyl(g, 0.06, 0.06, 0.13, Vector3(0, 0.065 + (0.14 if k >= 4 else 0.0), 0), B.mat("8a1f2c", 0.25), Vector3.ZERO, 12)
				B.cyl(g, 0.062, 0.062, 0.03, Vector3(0, 0.14 + (0.14 if k >= 4 else 0.0), 0), B.mat("f0e6d2", 0.8), Vector3.ZERO, 12)
			"yarn":
				B.sphere(g, 0.09, Vector3(0, 0.09 + (0.15 if k >= 4 else 0.0), 0), B.mat(["e9e1cf", "c9b48a", "d9a0a8", "a8b8d0"][k % 4], 0.95), Vector3(1, 0.85, 1.2), 10)
			"mead":
				B.cyl(g, 0.05, 0.05, 0.2, Vector3(0, 0.1 + (0.22 if k >= 4 else 0.0), 0), B.mat("c98a1f", 0.2), Vector3.ZERO, 10)
				B.cyl(g, 0.018, 0.03, 0.06, Vector3(0, 0.23 + (0.22 if k >= 4 else 0.0), 0), B.mat("c98a1f", 0.2), Vector3.ZERO, 8)
			_:
				B.box(g, Vector3(0.15, 0.15, 0.15), Vector3(0, 0.08, 0), B.mat("c9a676"))
		g.visible = false
		out.append(g)
	return out

func _refresh_shed() -> void:
	if shed == null:
		return
	for mc in G.PRESERVES:
		var id: String = mc["id"]
		var st := G.machine_state(id)
		var out_name := String(G.ITEMS[mc["output"]]["name"])
		if station_labels.has(id):
			var lbl: Label3D = station_labels[id]
			if int(st["out"]) > 0:
				lbl.text = "%s\n%d %s ready" % [mc["name"], int(st["out"]), out_name.to_lower()]
			elif int(st["in"]) > 0:
				lbl.text = "%s\nready in the morning" % mc["name"]
			else:
				lbl.text = "%s\nempty" % mc["name"]
		if station_goods.has(id):
			var goods: Array = station_goods[id]
			for k in range(goods.size()):
				(goods[k] as Node3D).visible = k < int(st["out"])

# ------------------------------------------------------------------ orchard
func _plot_pos(i: int) -> Vector3:
	return Vector3(float(ORCH_X[i % G.ORCH_PER_ROW]), 0, float(ORCH_Z[mini(i / G.ORCH_PER_ROW, ORCH_Z.size() - 1)]))

func _build_orchard() -> void:
	var post := B.wmat("boards", "96694a", 1.0, 0.8, 1.0, 0.4)
	var soil := B.tmat("soil", "5e4a38", 0.6, 1.0)
	var bark := B.mat("6a5040", 0.9)
	canopy_mesh = B.leaf_canopy([[Vector3(0, 2.5, 0), 1.25], [Vector3(0.8, 2.2, 0.3), 0.95], [Vector3(-0.75, 2.3, -0.35), 0.95], [Vector3(0.1, 3.1, 0.15), 0.85]], 40, 1.0, 23)
	# a signboard at the west end of the rows
	var sg := Node3D.new()
	sg.position = Vector3(ORCHARD.position.x - 0.5, 0, float(ORCH_Z[0]) - 3.2)
	sg.rotation.y = -PI / 2.0
	add_child(sg)
	for sx in [-0.8, 0.8]:
		B.box(sg, Vector3(0.12, 1.4, 0.12), Vector3(sx, 0.7, 0), post)
	B.box(sg, Vector3(2.0, 0.6, 0.08), Vector3(0, 1.2, 0), B.tmat("planks", "c9a676", 0.6, 0.85))
	var lbl := Label3D.new()
	lbl.text = "ORCHARD"
	lbl.font_size = 64
	lbl.pixel_size = 0.004
	lbl.modulate = Color("5a3a24")
	lbl.outline_size = 0
	lbl.position = Vector3(0, 1.2, 0.05)
	sg.add_child(lbl)
	var back: Label3D = lbl.duplicate()
	back.position = Vector3(0, 1.2, -0.05)
	back.rotation.y = PI
	sg.add_child(back)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	trees = []
	for i in range(G.orchard_plots()):
		var root := Node3D.new()
		root.position = _plot_pos(i)
		add_child(root)
		B.cyl(root, 0.75, 0.85, 0.08, Vector3(0, 0.04, 0), soil, Vector3.ZERO, 16)
		var tr := Node3D.new()
		tr.rotation.y = rng.randf() * TAU
		root.add_child(tr)
		B.cyl(tr, 0.09, 0.15, 2.2, Vector3(0, 1.1, 0), bark, Vector3.ZERO, 10)
		for b in range(3):
			var a := b * TAU / 3.0 + 0.4
			B.cyl(tr, 0.035, 0.07, 1.2, Vector3(cos(a) * 0.3, 2.2, sin(a) * 0.3), bark, Vector3(sin(a) * 0.7, 0, -cos(a) * 0.7), 8)
		var mat := B.foliage_mat("leaves_a", 0.003, 0.03, 4.0, 0.0, 0.4)
		var canopy := B.mesh_inst(tr, canopy_mesh, Vector3.ZERO, mat)
		var fruit := []
		var kind: Dictionary = G.orchard_kind(i)
		var fcol: String = {"apple": "c8342b", "pear": "c9c24a", "cherry": "8a1424"}.get(String(kind["fruit"]), "c8342b")
		var fr := 0.12 if kind["fruit"] != "cherry" else 0.07
		var fm := B.mat(fcol, 0.45)
		for k in range(int(kind["cap"])):
			var d := Vector3(rng.randfn(), rng.randf_range(-0.6, 0.3), rng.randfn()).normalized()
			var p := Vector3(0, 2.45, 0) + d * rng.randf_range(1.05, 1.35)
			var s := B.sphere(tr, fr, p, fm, Vector3(1, 1.1 if kind["fruit"] == "pear" else 1.0, 1), 8)
			s.visible = false
			fruit.append(s)
		var body := B.solid_cyl(root, 0.2, 2.0, Vector3(0, 1.0, 0))
		trees.append({"root": root, "tree": tr, "canopy": canopy, "mat": mat, "fruit": fruit, "body": body})

func _refresh_orchard() -> void:
	var se := G.season()
	var grow_days := float(G.ORCHARD.get("grow_days", 12))
	for i in range(mini(trees.size(), G.orchard.size())):
		var t: Dictionary = trees[i]
		var st: Dictionary = G.orchard[i]
		var tr: Node3D = t["tree"]
		tr.visible = not st.is_empty()
		if st.is_empty():
			(t["body"] as StaticBody3D).collision_layer = 0
			continue
		(t["body"] as StaticBody3D).collision_layer = B.LAYER_SOLID
		var grown := G.tree_grown(i)
		tr.scale = Vector3.ONE * lerpf(0.35, 1.0, clampf(float(st["g"]) / grow_days, 0.0, 1.0))
		var canopy: MeshInstance3D = t["canopy"]
		canopy.visible = se != 3
		var kind: Dictionary = G.orchard_kind(i)
		var c: Color
		match se:
			0:
				# grown trees blossom in spring until their fruit sets
				if grown and int(st["fruit"]) == 0:
					c = {"apple": Color("f3d9dc"), "pear": Color("f4f1e8"), "cherry": Color("f2b8c6")}.get(String(kind["id"]), Color("f4f1e8"))
				else:
					c = Color("5d9a36")
			1:
				c = Color("3f7a2a")
			2:
				c = Color("c98a2e") if String(kind["id"]) == "cherry" else Color("6f8a34")
			_:
				c = Color("4f8f30")
		(t["mat"] as ShaderMaterial).set_shader_parameter("tint", c)
		var fruit: Array = t["fruit"]
		for k in range(fruit.size()):
			(fruit[k] as Node3D).visible = k < int(st["fruit"])

# ------------------------------------------------------------------ sprinklers
func _build_valves() -> void:
	var iron := B.mat("3a3632", 0.5, 0.6)
	var red := B.mat("b8342b", 0.5, 0.3)
	var pipe := B.mat("8a8f94", 0.4, 0.7)
	for f in G.FIELDS:
		if f.get("greenhouse", false):
			continue
		var v := Node3D.new()
		v.position = Vector3(float(f["x0"]), 0, float(f["z0"])) + VALVE
		add_child(v)
		B.cyl(v, 0.07, 0.07, 0.9, Vector3(0, 0.45, 0), pipe, Vector3.ZERO, 10)
		B.cyl(v, 0.11, 0.11, 0.16, Vector3(0, 0.8, 0), iron, Vector3.ZERO, 12)
		B.cyl(v, 0.2, 0.2, 0.03, Vector3(0, 0.95, 0), red, Vector3.ZERO, 16)
		B.cyl(v, 0.03, 0.03, 0.12, Vector3(0, 0.9, 0), iron, Vector3.ZERO, 8)
		B.cyl(v, 0.05, 0.05, 1.4, Vector3(0.7, 0.04, 0), pipe, Vector3(0, 0, PI / 2.0), 8)

func _refresh_sprinklers() -> void:
	# a new game or another save may have no sprinklers where the last one did
	for fid in sprinklers.keys():
		if not G.sprinkled.get(fid, false):
			(sprinklers[fid]["heads"] as Node3D).queue_free()
			sprinklers.erase(fid)
	for f in G.FIELDS:
		var fid: String = f["id"]
		if not G.sprinkled.get(fid, false) or sprinklers.has(fid):
			continue
		var root := Node3D.new()
		add_child(root)
		var brass := B.mat("b8952f", 0.35, 0.8)
		var pipe := B.mat("8a8f94", 0.4, 0.7)
		var x0 := float(f["x0"])
		var z0 := float(f["z0"])
		var w := int(f["cw"]) * G.CELL
		var h := int(f["ch"]) * G.CELL
		var heads := PackedVector3Array()
		var x := 6.0
		while x < w - 0.5:
			var z := 6.0
			while z < h - 0.5:
				var p := Vector3(x0 + x, 0, z0 + z)
				# risers lift the heads clear of a grown crop
				B.cyl(root, 0.025, 0.025, 1.3, p + Vector3(0, 0.65, 0), pipe, Vector3.ZERO, 6)
				B.cyl(root, 0.05, 0.04, 0.08, p + Vector3(0, 1.33, 0), brass, Vector3.ZERO, 8)
				B.box(root, Vector3(0.18, 0.025, 0.03), p + Vector3(0.05, 1.39, 0), brass)
				heads.append(p + Vector3(0, 1.4, 0))
				z += 6.0
			x += 6.0
		var spray := CPUParticles3D.new()
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
		spray.emission_points = heads
		spray.amount = 400 if G.gfx <= 1 else 900
		spray.lifetime = 1.1
		spray.direction = Vector3.UP
		spray.spread = 70.0
		spray.initial_velocity_min = 3.0
		spray.initial_velocity_max = 4.4
		spray.gravity = Vector3(0, -9.8, 0)
		spray.scale_amount_min = 0.6
		spray.scale_amount_max = 1.3
		var drop := SphereMesh.new()
		drop.radius = 0.045
		drop.height = 0.09
		drop.radial_segments = 6
		drop.rings = 3
		var dm := StandardMaterial3D.new()
		dm.albedo_color = Color(0.86, 0.94, 1.0, 0.75)
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		drop.material = dm
		spray.mesh = drop
		spray.emitting = false
		root.add_child(spray)
		sprinklers[fid] = {"heads": root, "spray": spray}

# ------------------------------------------------------------------ calendar
func _build_calendar() -> void:
	var n := Node3D.new()
	n.position = CAL
	add_child(n)
	var post := B.wmat("boards", "96694a", 1.0, 0.8, 1.0, 0.4)
	for sx in [-0.85, 0.85]:
		B.box(n, Vector3(0.12, 2.3, 0.12), Vector3(sx, 1.15, 0), post)
	B.box(n, Vector3(1.9, 1.5, 0.08), Vector3(0, 1.45, 0), B.tmat("planks", "c9a676", 0.6, 0.85))
	B.box(n, Vector3(1.7, 1.25, 0.02), Vector3(0, 1.4, 0.05), B.mat("f3ead6", 0.9))
	B.box(n, Vector3(2.1, 0.1, 0.3), Vector3(0, 2.25, 0.05), B.mat("8c5a44", 0.8))
	B.solid(n, Vector3(1.9, 2.3, 0.3), Vector3(0, 1.15, 0))
	cal_title = Label3D.new()
	cal_title.font_size = 44
	cal_title.pixel_size = 0.004
	cal_title.modulate = Color("8c3b2c")
	cal_title.outline_size = 0
	cal_title.position = Vector3(0, 1.9, 0.07)
	n.add_child(cal_title)
	cal_label = Label3D.new()
	cal_label.font_size = 30
	cal_label.pixel_size = 0.0026
	cal_label.modulate = Color("3a2a1e")
	cal_label.outline_size = 0
	cal_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	cal_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	cal_label.position = Vector3(-0.72, 1.3, 0.07)
	n.add_child(cal_label)

func _refresh_calendar() -> void:
	if cal_label == null:
		return
	cal_title.text = "%s  ·  Year %d" % [G.season_name(), G.year()]
	var lines := []
	for row in G.calendar_lines():
		var txt: String = row["text"]
		lines.append("%s %d   %s" % ["›" if row["today"] else "  ", int(row["day"]), txt if txt != "" else "·"])
	cal_label.text = "\n".join(lines)
