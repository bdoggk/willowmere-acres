extends Node3D
## The neighbours' farms: Mabel's orchard, Odessa's lavender and lambs, and Arlo's kitchen
## garden. They lie in their own little valleys in the hills (see main.VALLEYS), and are built
## the first time you walk there from the signpost at the end of the road. Each has its owner
## at home and something to help with once a day: G keeps count, data/neighbours.json has the words.

const AnimalScript := preload("res://scripts/animal.gd")
const CoveScript := preload("res://scripts/cove.gd")
const MineScript := preload("res://scripts/mine.gd")
const TownScript := preload("res://scripts/town.gd")
const SIGN := Vector3(60.5, 0, -20.4)
const REACH := 39.0                         # how far you can wander from the middle
const ARRIVE := Vector3(0, 0, 33.0)
const GATE := Vector3(0, 0, 36.0)
const VEG := ["tomato", "carrot", "pumpkin", "strawberry", "potato", "corn"]
const VEG_NAMES := [["tomato", "tomatoes"], ["carrot", "carrots"], ["pumpkin", "pumpkins"], ["strawberry", "strawberries"], ["potato", "potatoes"], ["corn cob", "corn cobs"]]

var m: Node3D
var here := ""                # the farm you're visiting, or "" at home
var farms := {}               # key -> {node, spots, tick, set, host}
var fade: ColorRect
var rng := RandomNumberGenerator.new()
var town: Node3D             # Willowmere village (town.gd), the fourth way the signpost points
var cove: Node3D             # Shell Cove (cove.gd)
var mine: Node3D             # the old mine (mine.gd)
var shown_state := ""
var trees: Array = []         # apple trees: {ribbon, wet, apples, wrap}
var lambs: Array = []         # {node, at, state}: 0 lost, 1 following, 2 home
var heel: Node3D              # the lambs trot after this
var ewes: Array = []
var slate: Label3D
var beds: Array = []          # what grows in each bed: MultiMeshInstance3D
var glow: Array = []          # lamps that come on at dusk
var oven_light: OmniLight3D
const PEN := Rect2(9, -14, 17, 15)
const LAMB_AT := [Vector3(-27, 0, -14), Vector3(-9, 0, 22), Vector3(25, 0, 20), Vector3(1.0, 0, -32)]

func _init() -> void:
	name = "Neighbours"

func centre(key: String) -> Vector3:
	var v: Vector2 = m.VALLEYS[["orchard", "loom", "kitchen", "town", "cove", "mine"].find(key)]
	return Vector3(v.x, 0, v.y)

# ---------------------------------------------------------------- the signpost
func build() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 50
	add_child(cl)
	town = TownScript.new()
	town.m = m
	town.nb = self
	add_child(town)
	cove = CoveScript.new()
	mine = MineScript.new()
	for q in [cove, mine]:
		q.m = m
		q.nb = self
		add_child(q)
	fade = ColorRect.new()
	fade.color = Color("2a1c14")
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.visible = false
	cl.add_child(fade)
	var n := Node3D.new()
	n.position = SIGN
	add_child(n)
	var post := B.mat("c98f5c", 0.8)
	B.mesh_inst(n, B.round_cyl(0.10, 0.13, 3.5, 16), Vector3(0, 1.7, 0), post)
	B.sphere(n, 0.16, Vector3(0, 3.52, 0), B.mat("f3cf6a", 0.5), Vector3.ONE, 18)
	var k := 0
	for f in [{"name": "Willowmere"}] + (G.NEIGHBOURS["farms"] as Array) + [G.PLACES["cove"], G.PLACES["mine"]]:
		var arm := Node3D.new()
		arm.position = Vector3(0, 3.14 - 0.42 * k, 0.10)
		arm.rotation = Vector3(0, [0.12, -0.30, 0.22, -0.10, 0.28, -0.20][k], [-0.02, 0.03, -0.03, 0.02, -0.02, 0.03][k])
		n.add_child(arm)
		var col: String = ["4f93b8", "e0705e", "9a7fc0", "7fae6a", "3f9fb0", "b0805a"][k]
		B.mesh_inst(arm, B.round_box(Vector3(1.75, 0.36, 0.08), 0.035), Vector3(0.42, 0, 0), B.mat(col, 0.8))
		B.mesh_inst(arm, B.round_box(Vector3(0.265, 0.265, 0.078), 0.03), Vector3(1.29, 0, 0), B.mat(col, 0.8), Vector3(0, 0, PI / 4.0))
		var l := Label3D.new()
		l.font = B.font("Fredoka", 600)
		l.text = String(f["name"])
		l.font_size = 48
		l.pixel_size = 0.0030 if String(f["name"]).length() < 20 else 0.0025
		l.modulate = Color("fffaf0")
		l.outline_modulate = Color(col).darkened(0.45)
		l.outline_size = 9
		l.position = Vector3(0.42, 0, 0.045)
		l.double_sided = false
		arm.add_child(l)
		k += 1
	Nature.wild(n, Vector3(0, 0, 0.1), 0.7, 22, 0.34, "daisy")
	B.solid_cyl(n, 0.22, 3.0, Vector3(0, 1.5, 0))

func register(list: Array) -> void:
	list.append({"pos": SIGN + Vector3(0, 0, 0.5), "r": 2.8, "label": "Read the signpost", "act": func(): m.hud.open("lane")})

## The two places that are nobody's farm.
const WILDS := ["cove", "mine"]

func info(key: String) -> Dictionary:
	return G.TOWN if key == "town" else (G.PLACES[key] if key in WILDS else G.neighbour(key))

## Why you can't call round just now, or "".
func away(key: String) -> String:
	if key == "town":
		return town.away()
	if key in WILDS:
		var p: Dictionary = G.PLACES[key]
		if G.time < float(p["open"]) * 60.0:
			return "It's still dark out. Set off after %s." % G.clock_text(float(p["open"]) * 60.0)
		return "" if G.time < float(p["close"]) * 60.0 else "It's too late in the day for the walk. Try again in the morning."
	var who: String = String(G.CUSTOMERS[info(key)["host"]]["name"]).trim_prefix("Chef ").get_slice(" ", 0)
	if G.event_open():
		return "%s has gone to %s." % [who, G.event()["name"]]
	if G.fest_open():
		return "%s has gone to the %s in the village." % [who, G.fest()["name"]]
	if G.fair_open():
		return "%s has gone to the fair." % who
	if G.party_on():
		return "%s has gone to the birthday party on the green." % who
	if G.visitor() == info(key)["host"] and not G.visit["gone"]:
		return "%s is calling on you today! Try again tomorrow." % who
	if G.time < float(G.NEIGHBOURS["open"]) * 60.0 or G.time >= float(G.NEIGHBOURS["close"]) * 60.0:
		return "It's late, and they'll be tucked up in bed. Try again in the morning."
	return ""

func go(key: String) -> void:
	if away(key) != "" or m.driving or m.indoors or m.pond.aboard or here != "":
		return
	m.hud.close_modal()
	m._stop_fishing()
	if not farms.has(key):
		_build_farm(key)
	G.pass_time(_walk(key))
	here = key
	m.horse.abroad = m.horse.ridden
	shown_state = ""
	var f: Dictionary = farms[key]
	f["node"].visible = true
	_solid(f, true)
	if key == "town":
		town.arrive()
	elif key in WILDS:
		get(key).arrive()
	else:
		f["host"]["hello"] = 0
		Folk.dress_for(f["host"]["parts"], G.weather == "rain", G.season() == 3)
		_begin_day(key)
	_place_you(centre(key) + ARRIVE, 0.0)
	m.sfx.play("step_dirt")
	_blink()
	G.say("Welcome to %s!" % info(key)["name"])
	if key == "town" or key in WILDS:
		return
	G.say("%s" % ["You've already helped today, but it's always nice to call round." if G.help_state(key)["won"] else String(G.help_job(key)["ask"])])

## Back to the signpost. quiet: whisked home by bedtime rather than walking.
func leave(quiet: bool = false) -> void:
	if here == "town" and town.fest.playing():
		town.fest.games.stop()
	if here == "":
		return
	var f: Dictionary = farms[here]
	var walk := _walk(here)
	here = ""
	f["node"].visible = false
	_solid(f, false)
	if quiet:
		return
	G.pass_time(walk)
	var along: bool = m.horse.abroad
	m.horse.abroad = false
	_place_you(m._doorstep(SIGN + Vector3(-0.8, 0, 2.2)), PI * 0.5)
	if along and not m.horse.ridden:
		m.horse.body.position = SIGN + Vector3(-3.4, 0, 3.2)   # it walks home beside you
	_blink()

## Minutes on the road: half as long on horseback.
func _walk(key: String) -> float:
	return (0.5 if m.horse.ridden else 1.0) * float(info(key)["walk"] if key == "town" or key in WILDS else G.NEIGHBOURS["walk"])

func _solid(f: Dictionary, on: bool) -> void:
	for b in (f["node"] as Node3D).find_children("*", "StaticBody3D", true, false):
		b.collision_layer = B.LAYER_SOLID if on else 0

func _place_you(p: Vector3, yaw: float) -> void:
	m.player.global_position = p
	m.yaw = yaw
	m.pitch = 0.10
	m.player.face = yaw + PI
	m.horse.heading = wrapf(yaw + PI, -PI, PI)
	m.horse.speed = 0.0
	m.rig.global_position = p + Vector3(0, m.EYE, 0)

func _blink() -> void:
	fade.visible = true
	fade.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.25)
	tw.tween_property(fade, "modulate:a", 0.0, 0.7)
	tw.tween_callback(func(): fade.visible = false)

func gate() -> Vector3:
	return centre(here) + GATE

func keep_in(p: Vector3) -> Vector3:
	if here == "cove":
		return cove.keep_in(p)
	var c := centre(here)
	var d := Vector3(p.x - c.x, 0, p.z - c.z)
	return c + d.limit_length(REACH)

func spots() -> Array:
	return farms[here]["spots"]

# ---------------------------------------------------------------- building blocks
func _build_farm(key: String) -> void:
	rng.seed = hash(key)
	var n := Node3D.new()
	n.position = centre(key)
	add_child(n)
	var f := {"node": n, "spots": []}
	farms[key] = f
	_spot(f, GATE, 3.0, "Walk home", func(): leave())
	match key:
		"orchard":
			_orchard(f, n)
		"loom":
			_loom(f, n)
		"kitchen":
			_kitchen(f, n)
		"town":
			town.build(f, n)
		"cove", "mine":
			get(key).build(f, n)
	_gateway(n, String(info(key)["name"]), {"town": "4f93b8", "orchard": "e0705e", "loom": "9a7fc0", "kitchen": "7fae6a", "cove": "3f9fb0", "mine": "b0805a"}[key])
	_countryside(f, n)
	if key == "town":
		f["leaves"].append_array(town.leaves)
	m._apply_season()

func _spot(f: Dictionary, p: Vector3, r: float, label: String, act: Callable, cond: Callable = Callable()) -> Dictionary:
	var s := {"pos": (f["node"] as Node3D).position + p, "r": r, "label": label, "act": act}
	if cond.is_valid():
		s["cond"] = cond
	f["spots"].append(s)
	return s

func _lamp(n: Node3D, p: Vector3, reach: float = 8.0, e: float = 1.4) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color("ffc979")
	l.omni_range = reach
	l.light_energy = 0.0
	l.light_specular = 0.2
	l.position = p
	n.add_child(l)
	glow.append([l, e])
	return l

func _lbl(n: Node3D, t: String, p: Vector3, size: float, col: String, edge: String) -> Label3D:
	var l := Label3D.new()
	l.font = B.font("Fredoka", 600)
	l.text = t
	l.font_size = 72
	l.pixel_size = size
	l.modulate = Color(col)
	l.outline_modulate = Color(edge)
	l.outline_size = 12
	l.position = p
	l.double_sided = false
	n.add_child(l)
	return l

## Two posts and a painted board over the way in, facing you as you arrive.
func _gateway(n: Node3D, title: String, col: String) -> void:
	var g := Node3D.new()
	g.position = Vector3(0, 0, 27.0)
	n.add_child(g)
	var wood := B.mat("d9a875", 0.75)
	for sx in [-1.0, 1.0]:
		B.mesh_inst(g, B.round_cyl(0.13, 0.17, 3.7, 16), Vector3(sx * 2.7, 1.85, 0), wood)
		B.sphere(g, 0.22, Vector3(sx * 2.7, 3.78, 0), B.mat("f3cf6a", 0.5), Vector3.ONE, 18)
		B.solid_cyl(g, 0.25, 3.0, Vector3(sx * 2.7, 1.5, 0))
		Nature.wild(g, Vector3(sx * 2.7, 0, 0.1), 0.8, 26, 0.36, "round")
		_pickets(g, Vector3(sx * 3.1, 0, 0), Vector3(sx * 13.5, 0, 0))
	B.mesh_inst(g, B.round_box(Vector3(5.7, 0.82, 0.14), 0.06), Vector3(0, 3.25, 0), wood)
	B.mesh_inst(g, B.round_box(Vector3(5.45, 0.62, 0.14), 0.05), Vector3(0, 3.25, 0.02), B.mat(col, 0.8))
	for k in range(15):
		B.cyl(g, 0.19, 0.19, 0.05, Vector3(-2.66 + k * 0.38, 2.84, 0.05), B.mat("fdf6e6" if k % 2 == 0 else "f3cf7c", 0.8), Vector3(PI / 2.0, 0, 0), 18)
	_lbl(g, title, Vector3(0, 3.26, 0.097), 0.0050 if title.length() < 20 else 0.0043, "fffaf0", Color(col).darkened(0.45).to_html(false))

## A low white picket fence, all in one piece.
func _pickets(n: Node3D, a: Vector3, e: Vector3, gap: float = -1.0, col: String = "fdf6e6") -> void:
	var parts := []
	var cnt := int(a.distance_to(e) / 0.30)
	var turn := atan2(e.x - a.x, e.z - a.z)
	var pale := B.round_box(Vector3(0.05, 0.86, 0.17), 0.024)
	for k in range(cnt + 1):
		var t := float(k) / cnt
		if gap >= 0.0 and absf(t - gap) * a.distance_to(e) < 1.7:
			continue
		parts.append([pale, Transform3D(Basis(Vector3.UP, turn), a.lerp(e, t) + Vector3(0, 0.45, 0)), Color.WHITE])
	var runs := [[0.0, 1.0]] if gap < 0.0 else [[0.0, gap - 1.7 / a.distance_to(e)], [gap + 1.7 / a.distance_to(e), 1.0]]
	for r in runs:
		var p0 := a.lerp(e, r[0])
		var p1 := a.lerp(e, r[1])
		for y in [0.28, 0.64]:
			parts.append([B.round_box(Vector3(0.06, 0.09, p0.distance_to(p1)), 0.028), Transform3D(Basis(Vector3.UP, turn), (p0 + p1) * 0.5 + Vector3(0, y, 0)), Color.WHITE])
		B.solid(n, Vector3(0.2, 1.4, p0.distance_to(p1)), (p0 + p1) * 0.5 + Vector3(0, 0.7, 0), turn)
	B.mesh_inst(n, B.merge(parts), Vector3.ZERO, B.mat(col, 0.8))

## A storybook cottage: door in the middle of its +z side, a window each side of it.
func _cottage(n: Node3D, p: Vector3, turn: float, wall: String, roof: String, door: String, w: float = 8.4, d: float = 6.4) -> Node3D:
	var h := Node3D.new()
	h.position = p
	h.rotation.y = turn
	n.add_child(h)
	var wm := B.wmat("siding", wall, 0.5, 0.8, 0.8, 0.15)
	var white := B.mat("fbf6ea", 0.7)
	var stone := B.wmat("stone", "dccfb8", 0.6, 0.9, 1.1, 0.3, 0.0, 0.25)
	B.box(h, Vector3(w + 0.4, 0.6, d + 0.4), Vector3(0, 0.3, 0), stone)
	B.box(h, Vector3(w, 3.1, d), Vector3(0, 2.0, 0), wm)
	Roofs.gable(h, w, d, 3.4, 3.5, wm, roof, 0.55)
	B.box(h, Vector3(0.95, 2.9, 0.95), Vector3(w * 0.27, 5.9, -0.8), B.wmat("stone", "cf8468", 1.0, 0.9, 1.2, 0.3))
	B.mesh_inst(h, B.round_box(Vector3(1.2, 0.25, 1.2), 0.1), Vector3(w * 0.27, 7.4, -0.8), B.mat("e9dcc4", 0.85))
	B.cyl(h, 0.2, 0.25, 0.45, Vector3(w * 0.27, 7.7, -0.8), B.mat("c76a4c", 0.8), Vector3.ZERO, 14)
	var fz := d * 0.5
	# a round-topped door with a little window, on a stone step
	B.mesh_inst(h, B.round_box(Vector3(1.36, 2.3, 0.14), 0.05), Vector3(0, 1.72, fz + 0.03), white)
	B.cyl(h, 0.68, 0.68, 0.14, Vector3(0, 2.84, fz + 0.03), white, Vector3(PI / 2.0, 0, 0), 28)
	B.mesh_inst(h, B.round_box(Vector3(1.12, 2.2, 0.14), 0.05), Vector3(0, 1.72, fz + 0.07), B.paint_mat(door))
	B.cyl(h, 0.56, 0.56, 0.14, Vector3(0, 2.80, fz + 0.07), B.paint_mat(door), Vector3(PI / 2.0, 0, 0), 28)
	B.cyl(h, 0.24, 0.24, 0.04, Vector3(0, 2.62, fz + 0.14), m.window_mat, Vector3(PI / 2.0, 0, 0), 24)
	B.sphere(h, 0.06, Vector3(0.40, 1.65, fz + 0.18), B.mat("e2b855", 0.3, 0.7), Vector3.ONE, 12)
	B.mesh_inst(h, B.round_box(Vector3(2.0, 0.3, 1.1), 0.1), Vector3(0, 0.14, fz + 0.65), stone)
	# a scalloped hood over it
	Roofs.slope(h, Transform3D(Basis(Vector3.UP, -PI / 2.0) * Basis(Vector3(0, 0, 1), -0.42), Vector3(0, 3.95, fz - 0.05)), 1.35, 2.5, roof, 0.45, true)
	var leaf := Nature.puff_mat("puffleaf_a", 0.0, 0.8)
	leaf.set_shader_parameter("tint", Color("7fb356"))
	for sx in [-1.0, 1.0]:
		var x: float = sx * w * 0.31
		B.box(h, Vector3(1.62, 1.42, 0.1), Vector3(x, 2.15, fz + 0.02), white)
		B.box(h, Vector3(1.36, 1.16, 0.1), Vector3(x, 2.15, fz + 0.06), m.window_mat)
		B.box(h, Vector3(1.36, 0.07, 0.06), Vector3(x, 2.15, fz + 0.12), white)
		B.box(h, Vector3(0.07, 1.16, 0.06), Vector3(x, 2.15, fz + 0.12), white)
		for q in [-1.0, 1.0]:
			B.mesh_inst(h, B.round_box(Vector3(0.36, 1.42, 0.08), 0.03), Vector3(x + q * 1.02, 2.15, fz + 0.05), B.paint_mat(door))
		B.mesh_inst(h, B.round_box(Vector3(1.7, 0.28, 0.36), 0.06), Vector3(x, 1.30, fz + 0.2), B.mat("c98f5c", 0.8))
		for k in range(3):
			B.mesh_inst(h, Nature.shrub_mesh(), Vector3(x + (k - 1) * 0.5, 1.30, fz + 0.22), leaf, Vector3(0, k * 2.0, 0)).scale = Vector3(0.6, 0.5, 0.45)
		Nature.roses(h, Vector3(x, 1.5, fz + 0.24), 0.26, 9, 0.07, ["ff9fc4", "fff6e8", "ffb48f"])
		Nature.roses(h, Vector3(x + 0.5 * sx, 1.5, fz + 0.24), 0.24, 9, 0.07, ["ffd84f", "fff6e8", "ff9fc4"])
	for sx in [-1.0, 1.0]:
		B.box(h, Vector3(0.1, 1.42, 1.62), Vector3(sx * (w * 0.5 + 0.02), 2.15, 0), white)
		B.box(h, Vector3(0.1, 1.16, 1.36), Vector3(sx * (w * 0.5 + 0.06), 2.15, 0), m.window_mat)
		B.box(h, Vector3(0.06, 0.07, 1.36), Vector3(sx * (w * 0.5 + 0.12), 2.15, 0), white)
	B.cyl(h, 0.44, 0.44, 0.12, Vector3(0, 4.9, fz + 0.03), white, Vector3(PI / 2.0, 0, 0), 26)
	B.cyl(h, 0.34, 0.34, 0.14, Vector3(0, 4.9, fz + 0.05), m.window_mat, Vector3(PI / 2.0, 0, 0), 26)
	var lm := Node3D.new()
	h.add_child(lm)
	_lamp(lm, Vector3(1.1, 2.7, fz + 1.0), 7.0, 1.2)
	B.solid(h, Vector3(w + 0.3, 6, d + 0.3), Vector3(0, 3, 0))
	# snow on the roof when it's cold
	var sn := B.mat("f7faff", 0.9)
	var ang := atan2(3.4, w * 0.5)
	var cap := Node3D.new()
	cap.add_to_group("snowcap")
	h.add_child(cap)
	for sx in [-1.0, 1.0]:
		var ln := Vector2(w * 0.5, 3.4).length() + 0.45
		B.mesh_inst(cap, B.round_box(Vector3(ln, 0.24, d + 1.1), 0.11), Vector3(sx * (w * 0.25 + 0.17), 3.5 + 1.7 + 0.10, 0), sn, Vector3(0, 0, -sx * ang))
	return h

## Grass, wildflowers, a hedge all round, and woods up the sides of the valley.
func _countryside(f: Dictionary, n: Node3D) -> void:
	var c := n.position
	var free := func(x: float, z: float, pad: float) -> bool:
		for r in f["clear"]:
			if (r as Rect2).grow(pad).has_point(Vector2(x, z)):
				return false
		return true
	var dry: Callable = f.get("dry", func(_x: float, _z: float) -> bool: return true)
	var tufts := []
	for k in range(26000):
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 48.0
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if not free.call(p.x, p.z, 0.3):
			continue
		var s := rng.randf_range(0.7, 1.45)
		tufts.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.8, 1.3), s)), p), m.GRASS_LO.lerp(m.GRASS_HI, rng.randf())])
	var gi := Nature.scatter(n, B.grass_tuft(0.66, 0.4), tufts, m.grass_mat)
	gi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	gi.add_to_group("bloom")
	var cols := ["ffd84f", "fffaf0", "ff8fa8", "b08cf0", "ff9d4a", "7fb2ff"]
	for kind in ["daisy", "round", "tulip"]:
		var list := []
		for k in range(34):
			var cx := rng.randf_range(-34, 34)
			var cz := rng.randf_range(-34, 34)
			var col := Color(cols[rng.randi() % cols.size()]).srgb_to_linear()
			for j in range(9):
				var x := cx + rng.randf_range(-2, 2)
				var z := cz + rng.randf_range(-2, 2)
				if free.call(x, z, 0.4):
					list.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, 0)).scaled(Vector3.ONE * rng.randf_range(0.8, 1.25)), Vector3(x, 0, z)), col])
		Nature.scatter(n, Nature.flower(kind, 0.4, 0.08), list, B.new_plant_mat(0.25, 0.3, 0.4)).add_to_group("bloom")
	# the hedge, with a gap where the lane comes in
	var hedge := []
	for k in range(118):
		var a := k * TAU / 118.0 + rng.randf_range(-0.01, 0.01)
		if absf(wrapf(a, -PI, PI)) < 0.085:
			continue
		var r := 41.3 + rng.randf_range(-0.4, 0.8)
		var s := rng.randf_range(1.15, 1.7)
		if not dry.call(sin(a) * r, cos(a) * r):
			continue
		hedge.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.95, s)), Vector3(sin(a) * r, -0.05, cos(a) * r)), rng.randf()])
	var round_t := []
	var pine_t := []
	for k in range(420):
		var a := rng.randf() * TAU
		var r := 45.5 + pow(rng.randf(), 1.3) * 62.0
		if absf(wrapf(a, -PI, PI)) < 0.13:
			continue
		var x := sin(a) * r
		var z := cos(a) * r
		if not dry.call(x, z):
			continue
		if maxf(absf(x + c.x), absf(z + c.z)) < 112.0 or round_t.size() + pine_t.size() > 210:
			continue
		var s := rng.randf_range(0.8, 1.3)
		(pine_t if rng.randf() < 0.36 else round_t).append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(x, float(m._height(x + c.x, z + c.z)) - 0.15, z)), rng.randf()])
	var kit: Dictionary = m.tree_kit
	f["leaves"] = []
	for set_ in [[round_t, kit["trunk"], kit["bark"], kit["canopy"], kit["leaves"], "tree"], [pine_t, kit["pine_trunk"], kit["bark"], kit["pine"], kit["needles"], "pine"], [hedge, null, null, kit["bush"], m.bush_mat, "bush"]]:
		var list: Array = set_[0]
		var plain: Array = list.map(func(t): return [t[0], Color.WHITE])
		if set_[1]:
			Nature.scatter(n, set_[1], plain, set_[2], true)
		var mi := Nature.scatter(n, set_[3], plain, set_[4], true)
		f["leaves"].append([mi.multimesh, list.map(func(t): return t[1]), set_[5]])

## Leaves turn with the seasons here too.
func season() -> void:
	for k in farms:
		for l in farms[k].get("leaves", []):
			for i in range(l[1].size()):
				Lean.paint(l[0], i, m.leaf_colour(l[2], G.season(), l[1][i]))

## Whoever lives here, at home and pleased to see you.
func _host(f: Dictionary, id: String, p: Vector3, turn: float) -> void:
	var n := Node3D.new()
	n.position = p
	n.rotation.y = turn
	f["node"].add_child(n)
	var parts := Folk.make(n, id)
	Folk.wrap_up(parts)
	f["host"] = {"id": id, "node": n, "parts": parts, "turn": turn, "hello": 0, "wave": 0.0, "bub": Folk.bubble(n, 2.52 if id == "chef" else 2.29)}
	B.solid_cyl(n, 0.42, 1.7, Vector3(0, 0.85, 0))
	_spot(f, p, 2.5, "Talk to %s" % G.CUSTOMERS[id]["name"], func(): _talk(f["host"]))

func _talk(h: Dictionary) -> void:
	m.hud.villager_id = String(h["id"])
	m.hud.open("villager")
	h["wave"] = 1.6
	h["parts"]["talk"] = 2.6
	h["parts"]["joy"] = 1.4
	h["hello"] = G.day
	m.sfx.speak(String(h["id"]), 1.5)

func _bunting(n: Node3D, a: Vector3, b: Vector3, sag: float) -> void:
	var cols := ["e0705e", "f3cf7c", "8fbfb0", "fdf6e6", "ee9fb0"]
	var cnt := int(a.distance_to(b) / 0.42)
	var last := a
	var turn := atan2(b.x - a.x, b.z - a.z) + PI / 2.0
	for k in range(1, cnt + 1):
		var t := k / float(cnt)
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0)
		var s := B.box(n, Vector3(0.014, 0.014, last.distance_to(p)), Vector3.ZERO, B.mat("fdf6e6", 0.9))
		s.transform = Transform3D(Basis.looking_at(p - last), (last + p) * 0.5)
		if k < cnt:
			var pm := PrismMesh.new()
			pm.size = Vector3(0.26, 0.30, 0.015)
			B.mesh_inst(n, pm, p - Vector3(0, 0.15, 0), B.mat(cols[k % 5], 0.9), Vector3(PI, turn, 0))
		last = p

func _barrel(n: Node3D, p: Vector3, lie: bool = false) -> void:
	var g := Node3D.new()
	g.position = p + (Vector3(0, 0.36, 0) if lie else Vector3.ZERO)
	if lie:
		g.rotation = Vector3(PI / 2.0, 0.2, 0)
	n.add_child(g)
	var w := B.mat("b98955", 0.8)
	var y0 := -0.45 if lie else 0.45
	B.cyl(g, 0.36, 0.30, 0.45, Vector3(0, (0.0 if lie else 0.225) - (0.225 if lie else 0.0), 0), w, Vector3.ZERO, 22)
	B.cyl(g, 0.30, 0.36, 0.45, Vector3(0, (0.225 if lie else 0.675), 0), w, Vector3.ZERO, 22)
	for y in [0.12, 0.45, 0.78]:
		B.cyl(g, 0.372 if y == 0.45 else 0.345, 0.372 if y == 0.45 else 0.345, 0.06, Vector3(0, y - (0.45 if lie else 0.0), 0), B.mat("7d8f98", 0.4, 0.4), Vector3.ZERO, 22)
	B.solid_cyl(n, 0.45, 1.0, p + Vector3(0, 0.5, 0))

func _crate(n: Node3D, p: Vector3, turn: float, full: String = "") -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = turn
	n.add_child(g)
	var w := B.mat("dcb083", 0.8)
	for y in [0.09, 0.25, 0.41]:
		for s in [-1.0, 1.0]:
			B.mesh_inst(g, B.round_box(Vector3(0.9, 0.13, 0.04), 0.015), Vector3(0, y, s * 0.29), w)
			B.mesh_inst(g, B.round_box(Vector3(0.04, 0.13, 0.58), 0.015), Vector3(s * 0.43, y, 0), w)
	B.box(g, Vector3(0.84, 0.05, 0.54), Vector3(0, 0.04, 0), w)
	if full != "":
		for k in range(15):
			_apple(g, Vector3(-0.32 + 0.16 * (k % 5), 0.42 + 0.04 * ((k * 7) % 3), -0.17 + 0.17 * (k / 5)), 0.085, "c9d15a" if full == "green" and k % 3 else "dc4b40")

func _apple(n: Node3D, p: Vector3, r: float, col: String = "dc4b40") -> void:
	B.sphere(n, r, p, B.mat(col, 0.4), Vector3(1, 0.92, 1), 14)
	B.cyl(n, r * 0.09, r * 0.09, r * 0.6, p + Vector3(0, r * 1.05, 0), B.mat("7a5a3a", 0.9), Vector3(0.2, 0, 0.1), 6)

func _paths(f: Dictionary, n: Node3D, rects: Array) -> void:
	for r in rects:
		m._path(Rect2(r.position + Vector2(n.position.x, n.position.z), r.size))
		f["clear"].append(r)

# ---------------------------------------------------------------- Applecross Orchard
func _orchard(f: Dictionary, n: Node3D) -> void:
	f["clear"] = [Rect2(-5, -25, 10, 9), Rect2(6, -20, 9, 6), Rect2(-15, -18, 8, 6)]
	_paths(f, n, [Rect2(-1.6, -15.5, 3.2, 56), Rect2(-12, -15, 25, 3)])
	_cottage(n, Vector3(0, 0, -20), 0.0, "ffdf9e", "d9705a", "6f9fae")
	_host(f, "bakery", Vector3(3.4, 0, -12.2), 0.0)
	var kit: Dictionary = m.tree_kit
	for k in range(6):
		var p := Vector3(-9.5 if k % 2 == 0 else 9.5, 0, -4.0 + 9.2 * (k / 2))
		f["clear"].append(Rect2(p.x - 1.0, p.z - 1.0, 2, 2))
		var t := Node3D.new()
		t.position = p
		t.rotation.y = k * 1.7
		n.add_child(t)
		var s := 0.62 + 0.04 * (k % 3)
		B.mesh_inst(t, kit["trunk"], Vector3.ZERO, kit["bark"]).scale = Vector3.ONE * s
		var leaf := Nature.puff_mat("puffleaf_a", 0.005, 7.4)
		var canopy := B.mesh_inst(t, kit["canopy"], Vector3.ZERO, leaf)
		canopy.scale = Vector3.ONE * s
		B.solid_cyl(t, 0.42, 2.4, Vector3(0, 1.2, 0))
		var set_ := {"leaf": leaf, "seed": 0.2 + 0.12 * k}
		# apples all over the outside of the crown
		var ap := Node3D.new()
		t.add_child(ap)
		for j in range(34):
			var a := j * 2.39996
			var y := 0.55 - 1.35 * (j / 34.0)
			var q := sqrt(maxf(0.0, 1.0 - y * y))
			_apple(ap, Vector3(cos(a) * q * 2.95, 4.75 + y * 2.0, sin(a) * q * 2.95) * s, 0.125, "dc4b40" if j % 4 else "e88a4a")
		set_["apples"] = ap
		var bow := Node3D.new()
		bow.position = Vector3(0, 1.15, 0)
		bow.rotation.y = -t.rotation.y + (PI / 2.0 if p.x < 0 else -PI / 2.0)
		t.add_child(bow)
		var silk := B.mat(["e0705e", "f3cf7c", "8fbfe8", "ee9fb0", "9a7fc0", "8fbfb0"][k], 0.6)
		B.cyl(bow, 0.29, 0.30, 0.16, Vector3.ZERO, silk, Vector3.ZERO, 26)
		for sx in [-1.0, 1.0]:
			B.sphere(bow, 0.17, Vector3(sx * 0.17, 0.05, 0.30), silk, Vector3(1, 0.62, 0.42), 18).rotation.z = sx * 0.35
			B.mesh_inst(bow, B.round_box(Vector3(0.10, 0.42, 0.03), 0.012), Vector3(sx * 0.09, -0.24, 0.31), silk, Vector3(0, 0, sx * 0.25))
		B.sphere(bow, 0.075, Vector3(0, 0.03, 0.34), silk, Vector3.ONE, 14)
		set_["ribbon"] = bow
		var wrap := Node3D.new()
		t.add_child(wrap)
		var wool := B.mat(["d9584a", "6f9fd8", "e8b45a", "8fbfb0", "b48ac9", "e88a70"][k], 0.95)
		for j in range(4):
			B.mesh_inst(wrap, B.round_cyl(0.33 - 0.012 * j, 0.35 - 0.012 * j, 0.33, 24), Vector3(0, 0.52 + j * 0.30, 0), wool if j % 2 == 0 else B.mat("fdf6e6", 0.95))
		set_["wrap"] = wrap
		var wet := B.cyl(t, 1.15, 1.15, 0.02, Vector3(0, 0.02, 0), B.mat("6b4c34", 0.35), Vector3.ZERO, 30)
		wet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		set_["wet"] = wet
		trees.append(set_)
		var i := k
		var e := _spot(f, p, 3.0, "", func(): _tree_job(i), func(): return not _done("orchard", i))
		set_["entry"] = e
	# the pie table
	var tb := Node3D.new()
	tb.position = Vector3(5.4, 0, -13.4)
	n.add_child(tb)
	var wood := B.mat("d9a875", 0.75)
	B.mesh_inst(tb, B.round_box(Vector3(2.5, 0.09, 1.05), 0.04), Vector3(0, 0.86, 0), wood)
	for sx in [-1.0, 1.0]:
		for sz in [-0.38, 0.38]:
			B.mesh_inst(tb, B.round_cyl(0.05, 0.06, 0.84, 12), Vector3(sx * 1.1, 0.42, sz), wood)
	B.mesh_inst(tb, B.round_box(Vector3(1.5, 0.02, 1.09), 0.008), Vector3(0, 0.91, 0), B.mat("e88a80", 0.95))
	for q in [[-0.75, 0.05], [0.05, -0.12], [0.78, 0.08]]:
		B.cyl(tb, 0.29, 0.22, 0.10, Vector3(q[0], 0.97, q[1]), B.mat("9fc2cf", 0.4), Vector3.ZERO, 26)
		B.sphere(tb, 0.275, Vector3(q[0], 1.01, q[1]), B.mat("e2a85c", 0.8), Vector3(1, 0.36, 1), 26)
		for j in range(12):
			B.sphere(tb, 0.05, Vector3(q[0] + cos(j * TAU / 12) * 0.27, 1.03, q[1] + sin(j * TAU / 12) * 0.27), B.mat("d8954a", 0.8), Vector3(1, 0.7, 1), 10)
		for j in range(3):
			B.box(tb, Vector3(0.035, 0.012, 0.16), Vector3(q[0] + (j - 1) * 0.09, 1.105 - 0.008 * absf(j - 1), q[1]), B.mat("a85a38", 0.8), Vector3(0, 0.3, 0))
	B.solid(tb, Vector3(2.5, 1, 1.05), Vector3(0, 0.5, 0))
	# press, barrels and crates by the shed end
	var pr := Node3D.new()
	pr.position = Vector3(-10.6, 0, -15.6)
	pr.rotation.y = 0.4
	n.add_child(pr)
	for sx in [-0.62, 0.62]:
		B.mesh_inst(pr, B.round_box(Vector3(0.16, 2.0, 0.2), 0.05), Vector3(sx, 1.0, 0), wood)
	B.mesh_inst(pr, B.round_box(Vector3(1.6, 0.22, 0.28), 0.07), Vector3(0, 1.95, 0), wood)
	B.mesh_inst(pr, B.round_box(Vector3(1.4, 0.14, 1.1), 0.05), Vector3(0, 0.5, 0.05), wood)
	for j in range(16):
		var a := j * TAU / 16
		B.mesh_inst(pr, B.round_box(Vector3(0.11, 0.62, 0.04), 0.015), Vector3(sin(a) * 0.36, 0.90, cos(a) * 0.36), B.mat("c98f5c", 0.8), Vector3(0, a, 0))
	B.cyl(pr, 0.33, 0.33, 0.05, Vector3(0, 1.22, 0), wood, Vector3.ZERO, 24)
	B.cyl(pr, 0.05, 0.05, 1.0, Vector3(0, 1.75, 0), B.mat("7d8f98", 0.4, 0.4), Vector3.ZERO, 12)
	B.cyl(pr, 0.03, 0.03, 1.1, Vector3(0, 2.28, 0), wood, Vector3(0, 0, PI / 2.0), 10)
	B.solid_cyl(pr, 0.8, 2.0, Vector3(0, 1, 0))
	_barrel(n, Vector3(-12.6, 0, -14.6))
	_barrel(n, Vector3(-13.5, 0, -15.2))
	_barrel(n, Vector3(-13.0, 0, -13.4), true)
	_crate(n, Vector3(-8.2, 0, -14.8), 0.2, "red")
	_crate(n, Vector3(-7.9, 0, -13.7), -0.3, "green")
	B.solid(n, Vector3(1.4, 0.9, 2.0), Vector3(-8.05, 0.45, -14.25))
	# straw beehives on a bench at the bottom of the orchard
	for k in range(3):
		var hv := Node3D.new()
		hv.position = Vector3(17.5 + 1.25 * k, 0.55, 4.0 + 0.3 * k)
		n.add_child(hv)
		var straw := B.tmat("straw", "e6bd6b", 1.6, 0.95)
		for j in range(6):
			var tr := TorusMesh.new()
			var rr := 0.44 * sqrt(1.0 - pow(j / 6.3, 2.0))
			tr.outer_radius = rr
			tr.inner_radius = maxf(rr - 0.17, 0.01)
			B.mesh_inst(hv, tr, Vector3(0, 0.09 + j * 0.115, 0), straw)
		B.sphere(hv, 0.40, Vector3(0, 0.04, 0), straw, Vector3(1, 1.6, 1), 22)
		B.sphere(hv, 0.08, Vector3(0, 0.14, 0.42), B.mat("4a3426", 0.95), Vector3(1, 0.8, 0.5), 12)
	B.mesh_inst(n, B.round_box(Vector3(4.2, 0.10, 1.1), 0.04), Vector3(18.75, 0.50, 4.3), wood, Vector3(0, -0.23, 0))
	for x in [17.3, 20.2]:
		B.mesh_inst(n, B.round_box(Vector3(0.14, 0.46, 0.8), 0.04), Vector3(x, 0.23, 4.0 + (x - 17.3) * 0.24), wood)
	B.solid(n, Vector3(4.2, 1.4, 1.1), Vector3(18.75, 0.7, 4.3), -0.23)
	# Monday's washing
	var line := Node3D.new()
	line.position = Vector3(-18.5, 0, -7.0)
	line.rotation.y = 0.5
	n.add_child(line)
	for sx in [-3.0, 3.0]:
		B.mesh_inst(line, B.round_cyl(0.06, 0.08, 2.3, 12), Vector3(sx, 1.15, 0), wood)
		B.solid_cyl(line, 0.15, 2.0, Vector3(sx, 1, 0))
	B.cyl(line, 0.012, 0.012, 6.0, Vector3(0, 2.16, 0), B.mat("fdf6e6", 0.9), Vector3(0, 0, PI / 2.0), 6)
	for q in [[-2.0, 1.2, 1.15, "fdf6e6"], [-0.6, 0.8, 0.8, "e88a80"], [0.5, 0.8, 1.0, "9fc2cf"], [1.9, 1.3, 1.2, "f3cf7c"]]:
		B.mesh_inst(line, B.round_box(Vector3(q[1], q[2], 0.04), 0.018), Vector3(q[0], 2.12 - q[2] * 0.5, 0), B.mat(q[3], 0.95), Vector3(0.05, 0, 0.01))
		for sx in [-0.4, 0.4]:
			B.box(line, Vector3(0.03, 0.12, 0.05), Vector3(q[0] + sx * q[1], 2.17, 0), wood)
	_bunting(n, Vector3(4.2, 3.2, -16.6), Vector3(9.5, 2.9, -10.5), 0.5)
	B.mesh_inst(n, B.round_cyl(0.06, 0.09, 3.0, 12), Vector3(9.5, 1.5, -10.5), wood)
	B.solid_cyl(n, 0.16, 2.0, Vector3(9.5, 1, -10.5))
	var hr := Rect2(11.5, -21, 9, 8)
	_flock(n, "chicken", 4, hr)
	_pickets(n, Vector3(11, 0, -21.5), Vector3(21, 0, -21.5))
	_pickets(n, Vector3(21, 0, -21.5), Vector3(21, 0, -12.5))
	_pickets(n, Vector3(21, 0, -12.5), Vector3(11, 0, -12.5))
	_pickets(n, Vector3(11, 0, -12.5), Vector3(11, 0, -21.5))

func _flock(n: Node3D, kind: String, cnt: int, area: Rect2, young: bool = false) -> Array:
	var out := []
	for k in range(cnt):
		var a := Node3D.new()
		a.set_script(AnimalScript)
		n.add_child(a)
		a.setup(kind, area, 900 + k * 37 + int(area.position.x), young)
		a.watch = m.player
		out.append(a)
	return out

func _done(key: String, i: int) -> bool:
	return bool(G.help_state(key)["done"][i]) or G.help_state(key)["won"]

func _tree_job(i: int) -> void:
	if G.help_do("orchard", i):
		m.player.do_swing()
		m.sfx.play(["pickup", "water", "harvest", "pickup"][G.season()])
		m.sparks.burst("gold", centre("orchard") + Vector3(-9.5 if i % 2 == 0 else 9.5, 1.4, -4.0 + 9.2 * (i / 2)))
		_thanks("orchard")

# ---------------------------------------------------------------- Loomfield
func _loom(f: Dictionary, n: Node3D) -> void:
	f["clear"] = [Rect2(-16, -26, 11, 10), PEN, Rect2(-4.5, -19, 10, 6), Rect2(-25.5, -7.5, 17, 21)]
	_paths(f, n, [Rect2(-1.6, -13, 3.2, 53), Rect2(-12, -15, 21, 3)])
	_cottage(n, Vector3(-10.5, 0, -20.5), 0.12, "e6dcf2", "7f6fa8", "e0a34f")
	var wood := B.mat("d9a875", 0.75)
	# lavender in long soft rows
	var list := []
	for row in range(8):
		for k in range(26):
			var s := rng.randf_range(0.85, 1.2)
			list.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), Vector3(-24.5 + row * 2.1 + rng.randf_range(-0.12, 0.12), 0.06, -6.5 + k * 0.74)), Color.WHITE])
		B.mesh_inst(n, B.round_box(Vector3(0.95, 0.16, 19.6), 0.07), Vector3(-24.5 + row * 2.1, 0.03, 2.7), B.tmat("soil", "a07850", 0.5, 1.0))
	Nature.scatter(n, Crops.mesh("lavender"), list, B.plant_mat(0.05), true)
	# the sheep pen
	var r := PEN
	_pickets(n, Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), -1.0, "e8cfa8")
	_pickets(n, Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), -1.0, "e8cfa8")
	_pickets(n, Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y), -1.0, "e8cfa8")
	_pickets(n, Vector3(r.position.x, 0, r.end.y), Vector3(r.position.x, 0, r.position.y), 0.5, "e8cfa8")
	ewes = _flock(n, "sheep", 4, r.grow(-2.0))
	heel = Node3D.new()
	n.add_child(heel)
	for k in range(4):
		var l: Node3D = _flock(n, "sheep", 1, Rect2(-38, -38, 76, 76), true)[0]
		l.rng_seed = 31 + k * 7
		var bell := B.sphere(l, 0.09, Vector3(0, 0.62, 0.60), B.mat("e2b855", 0.3, 0.7), Vector3.ONE, 12)
		bell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var i := k
		var e := _spot(f, LAMB_AT[k], 2.6, "Call the lamb", func(): _call_lamb(i), func(): return not _done("loom", i) and int(lambs[i]["state"]) == 0)
		lambs.append({"node": l, "state": 0, "entry": e})
	# hay and a trough
	B.mesh_inst(n, B.round_box(Vector3(2.0, 1.0, 1.3), 0.25), Vector3(23.6, 0.5, -11.6), B.tmat("straw", "ecc97e", 0.8, 0.95))
	B.solid(n, Vector3(2.0, 1.0, 1.3), Vector3(23.6, 0.5, -11.6))
	# the loom, under a little roof
	var lt := Node3D.new()
	lt.position = Vector3(0.6, 0, -17.0)
	n.add_child(lt)
	for sx in [-2.3, 2.3]:
		for sz in [-1.4, 1.4]:
			B.mesh_inst(lt, B.round_cyl(0.09, 0.11, 2.9, 14), Vector3(sx, 1.45, sz), wood)
			B.solid_cyl(lt, 0.18, 2.6, Vector3(sx, 1.3, sz))
	Roofs.gable(lt, 5.0, 3.2, 1.2, 2.9, wood, "7f6fa8", 0.4, 0.5)
	for k in range(14):
		B.cyl(lt, 0.17, 0.17, 0.05, Vector3(-2.35 + k * 0.36, 2.78, 1.98), B.mat("fdf6e6" if k % 2 else "c9b4e4", 0.8), Vector3(PI / 2.0, 0, 0), 16)
	var fr := B.mat("b98955", 0.75)
	for sx in [-0.85, 0.85]:
		B.mesh_inst(lt, B.round_box(Vector3(0.12, 2.0, 0.14), 0.04), Vector3(sx, 1.0, -0.3), fr)
		B.mesh_inst(lt, B.round_box(Vector3(0.12, 0.12, 1.1), 0.04), Vector3(sx, 0.62, 0.05), fr)
	for y in [0.62, 1.94]:
		B.cyl(lt, 0.07, 0.07, 1.8, Vector3(0, y, -0.3), fr, Vector3(0, 0, PI / 2.0), 16)
	var weave := ["d9584a", "f3cf7c", "fdf6e6", "8fbfb0", "d9584a", "9a7fc0", "fdf6e6", "f3cf7c"]
	for k in range(8):
		B.box(lt, Vector3(1.36, 0.098, 0.035), Vector3(0, 0.74 + k * 0.095, -0.24), B.mat(weave[k], 0.95))
	for k in range(23):
		B.box(lt, Vector3(0.010, 0.52, 0.010), Vector3(-0.66 + k * 0.06, 1.70, -0.24), B.mat("fdf6e6", 0.9))
	B.mesh_inst(lt, B.round_box(Vector3(1.1, 0.08, 0.36), 0.03), Vector3(0, 0.52, 0.85), wood)
	for sx in [-0.45, 0.45]:
		B.mesh_inst(lt, B.round_box(Vector3(0.08, 0.5, 0.3), 0.03), Vector3(sx, 0.25, 0.85), wood)
	B.solid(lt, Vector3(1.9, 2.0, 1.4), Vector3(0, 1, 0.2))
	# baskets of yarn
	for q in [[-1.7, 0.7, ["e0705e", "f3cf7c", "8fbfb0", "9a7fc0"]], [1.7, 0.6, ["6f9fd8", "ee9fb0", "fdf6e6", "7fae6a"]]]:
		B.cyl(lt, 0.42, 0.32, 0.42, Vector3(q[0], 0.21, q[1]), B.tmat("straw", "d8a566", 1.6, 0.9), Vector3.ZERO, 22)
		for j in range(4):
			B.sphere(lt, 0.18, Vector3(q[0] + cos(j * 1.57) * 0.19, 0.48 + 0.05 * (j % 2), q[1] + sin(j * 1.57) * 0.19), B.mat(q[2][j], 0.95), Vector3.ONE, 16)
	_host(f, "weaver", Vector3(3.9, 0, -13.7), 0.1)
	# dyed wool drying in the breeze
	for ln in [[Vector3(-3.6, 0, -2.5), Vector3(-3.6, 0, 8.5)], [Vector3(4.0, 0, 6.0), Vector3(4.0, 0, 17.0)]]:
		for p in ln:
			B.mesh_inst(n, B.round_cyl(0.07, 0.09, 2.5, 12), p + Vector3(0, 1.25, 0), wood)
			B.sphere(n, 0.12, p + Vector3(0, 2.52, 0), B.mat("f3cf6a", 0.5), Vector3.ONE, 12)
			B.solid_cyl(n, 0.16, 2.2, p + Vector3(0, 1.1, 0))
		B.cyl(n, 0.014, 0.014, 11.0, (ln[0] + ln[1]) * 0.5 + Vector3(0, 2.36, 0), B.mat("fdf6e6", 0.9), Vector3(PI / 2.0, 0, 0), 6)
		for k in range(12):
			var col: String = ["e0705e", "f0a34f", "f3cf7c", "9fc06a", "8fbfb0", "6f9fd8", "9a7fc0", "ee9fb0"][(k + int(ln[0].x)) % 8]
			var z: float = ln[0].z + 0.9 + k * 0.84
			var skein := TorusMesh.new()
			skein.inner_radius = 0.10
			skein.outer_radius = 0.25
			B.mesh_inst(n, skein, Vector3(ln[0].x, 1.92, z), B.mat(col, 0.95), Vector3(0, 0, PI / 2.0)).scale = Vector3(1.75, 1.0, 1.0)
	_lamp(n, Vector3(0.6, 2.4, -15.0), 8.0, 1.5)

func _call_lamb(i: int) -> void:
	var l: Dictionary = lambs[i]
	l["state"] = 1
	var a: Node3D = l["node"]
	a.pen = Rect2(-38, -38, 76, 76)
	a.mum = heel
	a.eager = true
	a.cheer()
	m.player.pet()
	m.sfx.cry("sheep", a.global_position, true)
	m.hearts(a.global_position + Vector3(0, 0.8, 0), 3)
	G.say("Baaa! The lamb trots after you. Lead it to the pen.")

func _tick_lambs() -> void:
	var pp: Vector3 = m.player.global_position - centre("loom")
	# they come in by the gate, not over the fence
	var gate := Vector3(PEN.position.x, 0, PEN.get_center().y)
	heel.position = gate if PEN.grow(0.6).has_point(Vector2(pp.x, pp.z)) else pp
	for i in range(4):
		var l: Dictionary = lambs[i]
		var a: Node3D = l["node"]
		l["entry"]["pos"] = a.global_position
		if int(l["state"]) == 1:
			if a.position.distance_to(gate) < 2.8:
				l["state"] = 2
				a.eager = false
				a.mum = ewes[i]
				a.pen = PEN.grow(-1.5)
				a.target = gate + Vector3(2.5, 0, 0)
				a.wait = 0.0
				m.sfx.cry("sheep", a.global_position, false)
				m.hearts(a.global_position + Vector3(0, 0.8, 0), 4)
				if G.help_do("loom", i):
					_thanks("loom")

# ---------------------------------------------------------------- Quint's Kitchen Garden
func _kitchen(f: Dictionary, n: Node3D) -> void:
	f["clear"] = [Rect2(5, -26, 11, 10), Rect2(-13.5, -8.5, 27, 22), Rect2(-17, -22, 19, 10)]
	_paths(f, n, [Rect2(-1.6, -15, 3.2, 55), Rect2(-15, -15, 27, 3.4)])
	_cottage(n, Vector3(10.5, 0, -20.5), -0.12, "d8ead6", "5b93a0", "e0705e")
	var wood := B.mat("d9a875", 0.75)
	var edge := B.wmat("planks", "dcb083", 0.5, 0.85, 0.8, 0.2)
	for k in range(6):
		var p := Vector3(-7.6 if k % 2 == 0 else 7.6, 0, -5.0 + 7.4 * (k / 2))
		var g := Node3D.new()
		g.position = p
		n.add_child(g)
		for s in [-1.0, 1.0]:
			B.mesh_inst(g, B.round_box(Vector3(6.4, 0.46, 0.16), 0.05), Vector3(0, 0.23, s * 1.45), edge)
			B.mesh_inst(g, B.round_box(Vector3(0.16, 0.46, 3.0), 0.05), Vector3(s * 3.15, 0.23, 0), edge)
			for q in [-1.0, 1.0]:
				B.mesh_inst(g, B.round_box(Vector3(0.24, 0.62, 0.24), 0.07), Vector3(s * 3.15, 0.31, q * 1.45), wood)
		B.box(g, Vector3(6.3, 0.34, 2.9), Vector3(0, 0.19, 0), B.tmat("soil", "9a7048", 0.5, 1.0))
		B.solid(g, Vector3(6.5, 0.9, 3.1), Vector3(0, 0.45, 0))
		var kind: String = VEG[k]
		var list := []
		var cols := 3 if kind == "pumpkin" else 6
		for x in range(cols):
			for z in range(2 if kind in ["pumpkin", "corn", "tomato"] else 3):
				var zz := (z - 0.5) * 1.3 if kind in ["pumpkin", "corn", "tomato"] else (z - 1.0) * 0.86
				list.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.9, 1.1) * (0.8 if kind == "corn" else 0.95)), Vector3((x - (cols - 1) * 0.5) * (5.4 / cols), 0.35, zz)), Color.WHITE])
		beds.append(Nature.scatter(g, Crops.mesh(kind), list, B.plant_mat(0.03), true))
		# a painted stick to say what's what
		var side := 1.0 if k % 2 == 0 else -1.0
		var tag := Node3D.new()
		tag.position = Vector3(side * 2.75, 0.3, 1.25)
		g.add_child(tag)
		B.mesh_inst(tag, B.round_box(Vector3(0.05, 0.7, 0.04), 0.015), Vector3(0, 0.3, 0), wood)
		B.mesh_inst(tag, B.round_box(Vector3(0.95, 0.27, 0.05), 0.02), Vector3(0, 0.66, 0.02), B.mat("fdf6e6", 0.85))
		_lbl(tag, String(VEG_NAMES[k][1]).capitalize() if k < 5 else "Corn", Vector3(0, 0.66, 0.048), 0.0021, "6b4a34", "fdf6e6")
		# glass bells keep the frost off in winter
		var bells := Node3D.new()
		bells.add_to_group("snowcap")
		g.add_child(bells)
		var gm := StandardMaterial3D.new()
		gm.albedo_color = Color(0.85, 0.95, 1.0, 0.22)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.roughness = 0.05
		gm.rim_enabled = true
		gm.rim = 0.8
		if kind != "corn":
			for x in range(3):
				var bl := B.sphere(bells, 0.95, Vector3((x - 1) * 2.0, 0.4, 0), gm, Vector3(1, 1.2 if kind == "tomato" else 0.95, 1.35), 24)
				bl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				B.sphere(bells, 0.09, Vector3((x - 1) * 2.0, 0.4 + 0.95 * (1.2 if kind == "tomato" else 0.95), 0), B.mat("dcecf2", 0.2), Vector3.ONE, 12)
		var i := k
		_spot(f, p + Vector3(0, 0, 0.0), 4.4, "Pick a %s" % VEG_NAMES[k][0], func(): _pick_veg(i), func(): return not G.help_state("kitchen")["won"] and G.help_state("kitchen")["done"].has(0))
	# the slate with today's list
	var sl := Node3D.new()
	sl.position = Vector3(-4.3, 0, -10.6)
	sl.rotation.y = 0.35
	n.add_child(sl)
	for sx in [-0.55, 0.55]:
		B.mesh_inst(sl, B.round_cyl(0.04, 0.05, 2.1, 12), Vector3(sx, 1.02, -0.03), wood, Vector3(-0.10, 0, sx * -0.08))
	B.mesh_inst(sl, B.round_box(Vector3(1.5, 1.35, 0.07), 0.035), Vector3(0, 1.32, 0.03), wood, Vector3(-0.10, 0, 0))
	B.mesh_inst(sl, B.round_box(Vector3(1.34, 1.19, 0.07), 0.03), Vector3(0, 1.32, 0.045), B.mat("3f4a4c", 0.9), Vector3(-0.10, 0, 0))
	slate = _lbl(sl, "", Vector3(0, 1.32, 0.088), 0.0025, "fdf6e6", "3f4a4c")
	slate.rotation.x = -0.10
	slate.outline_size = 0
	B.solid_cyl(sl, 0.55, 1.8, Vector3(0, 0.9, 0))
	_host(f, "chef", Vector3(-6.7, 0, -11.6), 0.2)
	# the brick oven, always lit
	var ov := Node3D.new()
	ov.position = Vector3(-9.8, 0, -15.6)
	ov.rotation.y = 0.35
	n.add_child(ov)
	var brick := B.wmat("stone", "d98a68", 1.0, 0.9, 1.2, 0.3)
	B.box(ov, Vector3(2.6, 1.0, 2.2), Vector3(0, 0.5, 0), B.wmat("stone", "dccfb8", 0.8, 0.9, 1.1, 0.3))
	B.mesh_inst(ov, B.round_box(Vector3(2.8, 0.14, 2.4), 0.06), Vector3(0, 1.04, 0), B.mat("e9dcc4", 0.85))
	B.sphere(ov, 1.12, Vector3(0, 1.08, -0.1), brick, Vector3(1.0, 0.92, 0.92), 34)
	B.cyl(ov, 0.55, 0.55, 0.5, Vector3(0, 1.28, 0.78), B.mat("e9dcc4", 0.85), Vector3(PI / 2.0, 0, 0), 28)
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color("3a1a10")
	ember.emission_enabled = true
	ember.emission = Color("ff7a2c")
	ember.emission_energy_multiplier = 1.6
	B.cyl(ov, 0.43, 0.43, 0.5, Vector3(0, 1.28, 0.80), ember, Vector3(PI / 2.0, 0, 0), 28)
	B.box(ov, Vector3(1.3, 0.5, 0.8), Vector3(0, 0.86, 0.79), B.mat("e9dcc4", 0.85))
	B.cyl(ov, 0.2, 0.24, 1.5, Vector3(0, 2.5, -0.35), brick, Vector3.ZERO, 18)
	B.mesh_inst(ov, B.round_cyl(0.30, 0.30, 0.14, 18), Vector3(0, 3.25, -0.35), B.mat("e9dcc4", 0.85))
	B.solid(ov, Vector3(2.7, 2.2, 2.3), Vector3(0, 1.1, 0))
	oven_light = OmniLight3D.new()
	oven_light.light_color = Color("ff8a3c")
	oven_light.omni_range = 5.0
	oven_light.position = Vector3(0, 1.35, 1.6)
	ov.add_child(oven_light)
	var smoke := CPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 4.0
	smoke.position = Vector3(0, 3.4, -0.35)
	smoke.direction = Vector3.UP
	smoke.spread = 9.0
	smoke.gravity = Vector3(0.12, 0.05, 0)
	smoke.initial_velocity_min = 0.5
	smoke.initial_velocity_max = 0.8
	smoke.mesh = B.sph_mesh(0.17, 0.34, 10)
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.35))
	cv.add_point(Vector2(0.5, 1.2))
	cv.add_point(Vector2(1, 0.0))
	smoke.scale_amount_curve = cv
	smoke.material_override = B.mat("f4efe8", 1.0)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ov.add_child(smoke)
	# logs beside it
	for k in range(7):
		B.cyl(n, 0.13, 0.13, 0.9, Vector3(-12.6 + 0.29 * (k % 4) + (0.14 if k > 3 else 0.0), 0.14 + (0.24 if k > 3 else 0.0), -14.4), B.mat("b8855a" if k % 2 else "a5744c", 0.9), Vector3(PI / 2.0, 0, 0), 14)
	# the long table, laid for everyone
	var tb := Node3D.new()
	tb.position = Vector3(0, 0, -19.0)
	n.add_child(tb)
	B.mesh_inst(tb, B.round_box(Vector3(5.2, 0.10, 1.3), 0.045), Vector3(0, 0.84, 0), wood)
	B.mesh_inst(tb, B.round_box(Vector3(5.24, 0.02, 0.5), 0.008), Vector3(0, 0.895, 0), B.mat("8fbfb0", 0.95))
	for sx in [-2.2, 2.2]:
		B.mesh_inst(tb, B.round_box(Vector3(0.16, 0.8, 0.9), 0.05), Vector3(sx, 0.4, 0), wood)
	for sz in [-1.15, 1.15]:
		B.mesh_inst(tb, B.round_box(Vector3(4.6, 0.09, 0.38), 0.04), Vector3(0, 0.48, sz), wood)
		for sx in [-1.8, 1.8]:
			B.mesh_inst(tb, B.round_box(Vector3(0.1, 0.46, 0.3), 0.03), Vector3(sx, 0.23, sz), wood)
	for k in range(8):
		var q := Vector3(-1.8 + 1.2 * (k % 4), 0.91, -0.42 if k < 4 else 0.42)
		B.cyl(tb, 0.19, 0.14, 0.03, q, B.mat("fdf6e6", 0.4), Vector3.ZERO, 24)
		B.cyl(tb, 0.05, 0.045, 0.13, q + Vector3(0.27, 0.05, 0), B.mat(["e0705e", "f3cf7c", "8fbfb0", "9fb8e6"][k % 4], 0.4), Vector3.ZERO, 14)
	for x in [-1.2, 1.2]:
		B.cyl(tb, 0.09, 0.07, 0.2, Vector3(x, 0.98, 0), B.mat("9fc2cf", 0.4), Vector3.ZERO, 16)
		Nature.posy(tb, Vector3(x, 1.02, 0), 0.10, 9, 0.24, "round")
	B.cyl(tb, 0.30, 0.30, 0.03, Vector3(0, 0.92, 0), wood, Vector3.ZERO, 26)
	B.cyl(tb, 0.27, 0.27, 0.03, Vector3(0, 0.945, 0), B.mat("e8b870", 0.8), Vector3.ZERO, 26)
	B.cyl(tb, 0.235, 0.235, 0.03, Vector3(0, 0.955, 0), B.mat("e8604a", 0.6), Vector3.ZERO, 26)
	for k in range(7):
		B.sphere(tb, 0.04, Vector3(cos(k * 2.4) * 0.07 * sqrt(k), 0.972, sin(k * 2.4) * 0.07 * sqrt(k)), B.mat("fff3d8" if k % 3 else "6fa04c", 0.6), Vector3(1.2, 0.35, 1), 12)
	B.solid(tb, Vector3(5.2, 1.0, 2.7), Vector3(0, 0.5, 0))
	var posts := [Vector3(-3.6, 0, -21.5), Vector3(3.6, 0, -21.5), Vector3(3.6, 0, -16.2), Vector3(-3.6, 0, -16.2)]
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color("ffe2a0")
	bulb.emission_enabled = true
	bulb.emission = Color("ffb85a")
	bulb.emission_energy_multiplier = 1.6
	for k in range(4):
		var p: Vector3 = posts[k]
		B.mesh_inst(n, B.round_cyl(0.06, 0.08, 3.0, 12), p + Vector3(0, 1.5, 0), wood)
		B.solid_cyl(n, 0.16, 2.6, p + Vector3(0, 1.3, 0))
		var q: Vector3 = posts[(k + 1) % 4]
		_bunting(n, p + Vector3(0, 2.95, 0), q + Vector3(0, 2.95, 0), 0.4)
		for j in range(1, 6):
			var t := j / 6.0
			B.sphere(n, 0.07, p.lerp(q, t) + Vector3(0, 2.86 - sin(t * PI) * 0.4, 0), bulb, Vector3.ONE, 10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp(n, Vector3(0, 2.6, -18.8), 8.0, 1.6)
	_flock(n, "chicken", 3, Rect2(14, -8, 10, 14))
	_barrel(n, Vector3(5.0, 0, -15.6))

## What Arlo wants today: a bed number for each of the six things.
func order() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = G.day * 613 + 5
	var kinds := range(6)
	for k in range(3):
		kinds.remove_at(r.randi() % kinds.size())
	var out := [kinds[0], kinds[1], kinds[2]]
	for k in range(3):
		out.append(kinds[r.randi() % 3])
	out.sort()
	return out

func _list_text() -> String:
	var want := order()
	var done: Array = G.help_state("kitchen")["done"]
	var lines := []
	for v in range(6):
		var all := want.count(v)
		if all == 0:
			continue
		var got := 0
		for i in range(6):
			if want[i] == v and int(done[i]) > 0:
				got += 1
		lines.append("%d %s%s" % [all, VEG_NAMES[v][0 if all == 1 else 1], "  - done!" if got >= all else ("  (%d to go)" % (all - got) if got > 0 else "")])
	return "\n".join(lines)

func _pick_veg(v: int) -> void:
	var want := order()
	var done: Array = G.help_state("kitchen")["done"]
	for i in range(6):
		if want[i] == v and int(done[i]) == 0:
			m.player.do_swing()
			m.sfx.play("harvest")
			if G.help_do("kitchen", i):
				_thanks("kitchen")
			return
	m.sfx.play("nope")
	G.say("That's not on Arlo's list. He wants %s." % _list_text().replace("  - done!", " (done)").replace("  (", " (").replace("\n", ", "))

# ---------------------------------------------------------------- the day's work
## The last one of the day done: a proper thank you.
func _thanks(key: String) -> void:
	if not G.help_state(key)["won"]:
		return
	var h: Dictionary = farms[key]["host"]
	h["wave"] = 3.0
	h["parts"]["joy"] = 3.0
	h["parts"]["talk"] = 2.0
	Folk.say(h["bub"], ["Thank you, dear!", "You're a marvel!", "Magnifique!"][["orchard", "loom", "kitchen"].find(key)], 4.5)
	m.sfx.speak(String(h["id"]), 1.6, h["node"].global_position + Vector3(0, 1.5, 0))

## Lambs go astray again, and so on.
func _begin_day(key: String) -> void:
	if key != "loom":
		return
	for i in range(4):
		var l: Dictionary = lambs[i]
		var a: Node3D = l["node"]
		a.eager = false
		if _done("loom", i):
			l["state"] = 2
			a.mum = ewes[i]
			a.pen = PEN.grow(-1.5)
			a.position = Vector3(PEN.get_center().x + i * 1.2 - 2.0, 0, PEN.get_center().y)
			a.target = a.position
		else:
			l["state"] = 0
			a.mum = null
			var at: Vector3 = LAMB_AT[i]
			a.pen = Rect2(at.x - 2.0, at.z - 2.0, 4, 4)
			a.position = at
			a.target = at

func _refresh() -> void:
	var se := G.season()
	match here:
		"orchard":
			var job := G.help_job("orchard")
			for i in range(6):
				var d := _done("orchard", i)
				var t: Dictionary = trees[i]
				t["ribbon"].visible = se == 0 and d
				t["wet"].visible = se == 1 and d
				t["apples"].visible = se == 2 and not d
				t["wrap"].visible = se == 3 and d
				t["entry"]["label"] = job["label"]
				t["leaf"].set_shader_parameter("tint", [Color("f8c3d2").lerp(Color("fde6ea"), t["seed"]), Color("5fa844"), Color("93a944").lerp(Color("c79a3c"), t["seed"]), Color("eef3f7")][se])
		"kitchen":
			slate.text = "TODAY\n" + (_list_text() if not G.help_state("kitchen")["won"] else "All done.\nThank you!")

func _process(delta: float) -> void:
	if here == "":
		return
	var f: Dictionary = farms[here]
	if here == "town":
		_dusk()
		town.tick(delta)
		return
	if here in WILDS:
		_dusk()
		get(here).tick(delta)
		return
	var st := "%d|%s|%s" % [G.day, here, G.help_state(here)]
	if st != shown_state:
		_refresh()
		shown_state = st
	_dusk()
	if here == "loom":
		_tick_lambs()
	if here == "kitchen":
		var t := G.ticks() / 1000.0
		oven_light.light_energy = 1.1 + 0.25 * sin(t * 9.0) * sin(t * 5.3)
	tick_person(f["host"], delta, ["You came! Welcome!", "Hello, stranger!", "Aha! Come in, come in!"][["orchard", "loom", "kitchen"].find(here)])

func _dusk() -> void:
	var dark: float = 1.0 - float(m.day_f)
	for g in glow:
		g[0].light_energy = g[1] * dark
		g[0].visible = dark > 0.02

## Somebody at home: they turn to you, wave the first time you come near each day, and watch you.
func tick_person(h: Dictionary, delta: float, hello: String) -> void:
	var n: Node3D = h["node"]
	var parts: Dictionary = h["parts"]
	var pp: Vector3 = m.player.global_position
	var d := pp.distance_to(n.global_position)
	var to := pp - n.global_position
	n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z) if d < 7.0 and not h.get("seat", false) else float(h["turn"]), clampf(delta * 4.0, 0.0, 1.0))
	if d < 9.0 and int(h["hello"]) != G.day:
		h["hello"] = G.day
		h["wave"] = 2.4
		parts["joy"] = 1.8
		parts["talk"] = 1.6
		m.sfx.speak(String(h["id"]), 1.2, n.global_position + Vector3(0, 1.5, 0))
		Folk.say(h["bub"], hello, 3.6)
	Folk.update_bubble(h["bub"], delta)
	(h["bub"]["node"] as Node3D).position.y = (2.52 if h["id"] == "chef" else 2.29) + (0.42 if (parts["brolly"] as Node3D).visible else 0.0)
	var wave := float(h["wave"])
	var wet: bool = (parts["brolly"] as Node3D).visible
	parts["busy_r"] = wave > 0.0
	Folk.animate(parts, delta, 0.0, false)
	Folk.look_at(parts, m.face_pos() if d < 7.0 else null, delta)
	if wave > 0.0:
		h["wave"] = wave - delta
		if not wet:
			parts["arm_r"].rotation = Vector3(lerp_angle(parts["arm_r"].rotation.x, -2.5, clampf(delta * 10.0, 0.0, 1.0)), 0.0, 0.25 + sin(wave * 10.0) * 0.22)
			Folk.set_bend(parts, "arm_r", -0.35)
