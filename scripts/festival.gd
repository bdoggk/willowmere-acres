extends Node3D
## The village festival: stalls, a stage with a band, dancing, and sky lanterns after dark, all
## in the square on one day of every season (data/festival.json; the rules are in g.gd).
## It is put up the first time it's needed and hidden the rest of the year. The games
## themselves are played in fest_games.gd.

const Games := preload("res://scripts/fest_games.gd")
const SQ := Vector3(0, 0, -4)
# each stall: where it stands and which way it faces
const STALLS := {
	"hoopla": [Vector3(-13.4, 0, -7.2), 1.33, 3.2],
	"ducks": [Vector3(13.6, 0, -6.2), -1.41, 3.4],
	"striker": [Vector3(-6.2, 0, -17.6), 0.43, 3.0],
	"food": [Vector3(-5.9, 0, 9.9), 2.75, 2.8],
	"prizes": [Vector3(6.9, 0, 9.4), -2.68, 2.8],
}
const STAGE := Vector3(5.3, 0, -17.4)
const STAGE_TURN := -0.37
const DANCE := Vector3(0.5, 0, -10.4)          # where you dance
const LANTERN := Vector3(0, 0, 3.4)
const POLES := [0.42, -0.42, 1.72, -1.72, 2.3, -2.3]
const BEAT := 0.5                              # seconds: the tune goes at 120
const LANTERNS := 56

var m: Node3D
var nb: Node3D
var town: Node3D
var games: Node3D
var root: Node3D                 # everything that comes down again afterwards
var folk: Array = []             # the stallholders, like a farm's host
var band: Array = []
var crowd: Array = []            # {node, parts, kind, at, turn, n}
var seasonal: Dictionary = {}    # material -> which of the season's colours it wears
var boards: Array = []
var banner: Label3D
var bulbs: StandardMaterial3D
var lights: Array = []
var sky: MultiMeshInstance3D
var yours := -1.0                # seconds since you let your own lantern go
var shown := ""

static var _paint: StandardMaterial3D

func _init() -> void:
	name = "Festival"

func on() -> bool:
	return root != null and root.visible

func playing() -> bool:
	return games != null and games.game != ""

## Keeps the grass off the pitches and lists what you can do there.
func register(f: Dictionary) -> void:
	for k in STALLS:
		var p: Vector3 = STALLS[k][0]
		f["clear"].append(Rect2(p.x - 2.1, p.z - 2.1, 4.2, 4.2))
		var front := Basis(Vector3.UP, STALLS[k][1])
		if G.FEST["games"].has(k):
			nb._spot(f, p + front * Vector3(0, 0, 1.3), 2.5, _label(k), start.bind(k), on)
		else:
			nb._spot(f, p + front * Vector3(0, 0, 0.9), 2.5, "Festival food" if k == "food" else "Prize stall", func(): m.hud.open("festival", "Food" if k == "food" else "Prizes"), on)
	f["clear"].append(Rect2(STAGE.x - 3.4, STAGE.z - 2.4, 6.8, 5.4))
	nb._spot(f, DANCE, 2.3, _label("dance"), start.bind("dance"), on)
	nb._spot(f, LANTERN, 2.2, "Send up a sky lantern", send, func(): return on() and G.time >= float(G.FEST["lanterns"]) * 60.0 and not G.fest_today()["lantern"])

func _label(k: String) -> String:
	var g: Dictionary = G.FEST["games"][k]
	return String(g["label"]) + ("  ·  $%d" % int(g["price"]) if int(g["price"]) > 0 else "")

func start(k: String) -> void:
	if not playing() and G.fest_pay(k):
		games.begin(k)

func send() -> void:
	if G.send_lantern():
		yours = 0.0
		m.sfx.play("hearts", -4.0)

## Puts it up or takes it down.
func refresh() -> void:
	var want: bool = m.started and (G.fest_open() or playing())     # a go you've begun is a go you finish
	# already built by the time the clock strikes, behind the curtain of the walk here
	if root == null and (want or m.started and G.is_fest_day() and nb.here == "town"):
		_build()
	if root == null:
		return
	if root.visible != want:
		root.visible = want
		if not want and playing():
			games.stop()
	for b in root.find_children("*", "StaticBody3D", true, false):
		b.collision_layer = B.LAYER_SOLID if want and nb.here == "town" else 0
	if want and shown != str(G.day):
		shown = str(G.day)
		_dress()

## This season's colours and name.
func _dress() -> void:
	var cols: Array = G.fest()["cols"]
	for mt in seasonal:
		(mt as StandardMaterial3D).albedo_color = Color(cols[seasonal[mt]])
	banner.text = String(G.fest()["name"]).to_upper()
	for h in folk + band:
		h["hello"] = 0
	for h in folk + band + crowd:
		Folk.dress_for(h["parts"], false, G.season() == 3)

# ------------------------------------------------------------------ putting it up
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		_paint.vertex_color_is_srgb = true
		_paint.roughness = 0.75
	return _paint

func _cloth(i: int) -> StandardMaterial3D:
	for mt in seasonal:
		if seasonal[mt] == i:
			return mt
	var mt := StandardMaterial3D.new()
	mt.roughness = 0.9
	seasonal[mt] = i
	return mt

## One mesh out of many small parts: [mesh, position, colour, rotation, scale].
func _melt(p: Node3D, parts: Array, mt: Material = null) -> MeshInstance3D:
	var out := []
	for q in parts:
		out.append([q[0], B.xf(q[1], q[3] if q.size() > 3 else Vector3.ZERO, q[4] if q.size() > 4 else Vector3.ONE), Color(q[2])])
	return B.mesh_inst(p, B.merge(out), Vector3.ZERO, mt if mt else paint())

func _build() -> void:
	root = Node3D.new()
	root.visible = false
	add_child(root)
	bulbs = StandardMaterial3D.new()
	bulbs.albedo_color = Color("fff0c8")
	bulbs.emission_enabled = true
	bulbs.emission = Color("ffc870")
	_garlands()
	for k in STALLS:
		_stall(k)
	_stage()
	_crowd()
	_sky()
	games = Games.new()
	games.fest = self
	games.m = m
	root.add_child(games)
	games.build()
	B.no_gi(root)

## Six tall poles with ribbons, and strings of bulbs meeting over the fountain.
func _garlands() -> void:
	var wood := []
	var rags := [[], [], [], []]
	var list := []
	var hub := SQ + Vector3(0, 5.5, 0)
	for k in range(POLES.size()):
		var a: float = POLES[k]
		var p := SQ + Vector3(sin(a), 0, cos(a)) * 9.1
		wood.append([B.round_cyl(0.055, 0.075, 4.8, 14), p + Vector3(0, 2.4, 0), "fdf6e6"])
		wood.append([B.round_cyl(0.16, 0.2, 0.3, 18), p + Vector3(0, 0.15, 0), "d9a875"])
		wood.append([B.sph_mesh(0.12, 0.24, 16), p + Vector3(0, 4.88, 0), "f3cf6a"])
		B.solid_cyl(root, 0.15, 3.0, p + Vector3(0, 1.5, 0))
		# ribbons round and round the pole, and streamers from the top
		for j in range(9):
			rags[j % 2 * 2].append([B.round_cyl(0.082, 0.082, 0.14, 12), p + Vector3(0, 0.6 + j * 0.46, 0), "ffffff"])
		for j in range(4):
			var b := j * PI / 2.0 + a
			rags[j].append([B.round_box(Vector3(0.07, 0.95, 0.015), 0.006), p + Vector3(sin(b) * 0.16, 4.3, cos(b) * 0.16), "ffffff", Vector3(-0.28, b, 0)])
		var q := POLES[[2, 3, 4, 5, 5, 4][k]] as float
		for to in [hub, SQ + Vector3(sin(q), 0, cos(q)) * 9.1 + Vector3(0, 4.7, 0)]:
			if k == 5 and to != hub:
				continue
			_string(list, wood, p + Vector3(0, 4.7, 0), to, 0.9)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.66
	ring.outer_radius = 0.74
	B.mesh_inst(root, ring, hub, B.mat("f3cf6a", 0.5))
	for j in range(14):
		var b := j * TAU / 14.0
		rags[j % 4].append([B.round_box(Vector3(0.09, 0.75 + 0.2 * (j % 2), 0.014), 0.006), hub + Vector3(sin(b) * 0.7, -0.42, cos(b) * 0.7), "ffffff", Vector3(0, b, 0)])
	for i in range(4):
		_melt(root, rags[i], _cloth(i))
	_melt(root, wood)
	var mi := Nature.scatter(root, B.sph_mesh(0.055, 0.13, 10), list, bulbs)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in [Vector3(0, 4.2, 4.0), Vector3(-7.5, 3.6, -8.0), Vector3(7.5, 3.6, -8.0)]:
		_light(root, p, 11.0, 1.5)

func _string(list: Array, wire: Array, a: Vector3, b: Vector3, sag: float) -> void:
	var cnt := int(a.distance_to(b) / 0.55)
	var last := a
	for k in range(1, cnt + 1):
		var t := k / float(cnt)
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * sag, 0)
		var d := p - last
		wire.append([B.box_mesh(Vector3(0.012, 0.012, d.length())), (last + p) * 0.5, "6a5a4c", Basis.looking_at(d).get_euler()])
		if k < cnt:
			list.append([Transform3D(Basis.IDENTITY, p - Vector3(0, 0.07, 0)), Color.WHITE])
		last = p

func _light(p: Node3D, at: Vector3, reach: float, e: float, hex: String = "ffc27a", day: float = 0.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(hex)
	l.omni_range = reach
	l.light_specular = 0.2
	l.position = at
	p.add_child(l)
	lights.append([l, e, day])

func _stall(k: String) -> void:
	var g := Node3D.new()
	g.position = STALLS[k][0]
	g.rotation.y = STALLS[k][1]
	g.name = k
	root.add_child(g)
	var w: float = STALLS[k][2]
	var who: String = {"food": "bakery", "prizes": "linden"}.get(k, "")
	if who == "":
		who = G.FEST["games"][k]["host"]
	if k != "striker":
		_booth(g, w, {"hoopla": "Ring toss", "ducks": "Hook-a-duck", "food": "Good things to eat", "prizes": "Prizes"}[k], k == "ducks")
	match k:
		"food":
			_food(g, w)
		"prizes":
			_prizes(g, w)
	var at: Vector3 = {"striker": Vector3(1.5, 0, 0.5), "ducks": Vector3(-1.15, 0, -1.05), "hoopla": Vector3(1.25, 0, 0.1)}.get(k, Vector3(0, 0, -0.45))
	var h: Dictionary = town.person(root, who, g.transform * at, STALLS[k][1])
	h["say"] = G.FEST["hello"][who]
	folk.append(h)

## Four posts, a striped roof with scallops, a counter and a painted sign.
func _booth(g: Node3D, w: float, title: String, low: bool) -> void:
	var d := 2.3
	var wood := []
	for sx in [-1.0, 1.0]:
		for z in [-d * 0.5, d * 0.5 - 0.1]:
			wood.append([B.round_cyl(0.055, 0.065, 2.5 if z > 0 else 2.75, 12), Vector3(sx * w * 0.5, 1.25, z), "fdf6e6"])
	if not low:
		wood.append([B.round_box(Vector3(w + 0.25, 0.09, 0.62), 0.035), Vector3(0, 0.98, d * 0.5 - 0.2), "d9a875"])
		B.solid(g, Vector3(w + 0.2, 1.4, 0.6), Vector3(0, 0.7, d * 0.5 - 0.2))
	wood.append([B.round_box(Vector3(minf(w * 0.86, 2.7), 0.52, 0.09), 0.05), Vector3(0, 2.86, d * 0.5 + 0.34), "d9a875"])
	wood.append([B.round_box(Vector3(minf(w * 0.86, 2.7) - 0.14, 0.38, 0.1), 0.04), Vector3(0, 2.86, d * 0.5 + 0.355), "fdf6e6"])
	_melt(g, wood)
	var n := int(w / 0.34)
	var sw := (w + 0.5) / n
	var by := [[], []]
	for i in range(n):
		var x := -(w + 0.5) * 0.5 + sw * (i + 0.5)
		var c: Array = by[i % 2]
		c.append([B.round_box(Vector3(sw + 0.004, 0.05, d + 0.75), 0.02), Vector3(x, 2.72, 0.08), "ffffff", Vector3(0.12, 0, 0)])
		_scallop(c, x, 2.56, d * 0.5 + 0.44, sw)
		if not low:
			c.append([B.round_box(Vector3(sw + 0.004, 0.9, 0.05), 0.015), Vector3(x * w / (w + 0.5), 0.48, d * 0.5 + 0.02), "ffffff", Vector3.ZERO, Vector3(w / (w + 0.5), 1, 1)])
		c.append([B.round_box(Vector3(sw + 0.004, 2.5, 0.03), 0.01), Vector3(x * w / (w + 0.5), 1.35, -d * 0.5), "ffffff", Vector3.ZERO, Vector3(w / (w + 0.5), 1, 1)])
	for i in range(2):
		_melt(g, by[i], _cloth(i))
	B.solid(g, Vector3(w, 2.0, 0.2), Vector3(0, 1.0, -d * 0.5))
	var l: Label3D = nb._lbl(g, title, Vector3(0, 2.87, d * 0.5 + 0.412), 0.0036, "b5553f", "fdf6e6")
	l.outline_size = 0
	if title in ["Good things to eat", "Prizes"]:
		# these two have their backs to the way in, and to the sun
		var back: Label3D = nb._lbl(g, title, Vector3(0, 2.87, d * 0.5 + 0.28), 0.0036, "fdf6e6", "fdf6e6")
		back.rotation.y = PI
		back.outline_size = 0
		_light(g, Vector3(0, 1.9, 3.0), 4.6, 0.0, "fff0d8", 1.5)
	var list := []
	for i in range(9):
		list.append([Transform3D(Basis.IDENTITY, Vector3(lerpf(-w * 0.5, w * 0.5, i / 8.0), 2.3, d * 0.5 + 0.1)), Color.WHITE])
	Nature.scatter(g, B.sph_mesh(0.045, 0.1, 10), list, bulbs).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light(g, Vector3(0, 2.1, 0.2), 4.5, 1.0, "ffd9a8", 1.1 if title in ["Good things to eat", "Prizes"] else 0.0)

## One tongue of the fringe along an awning.
func _scallop(into: Array, x: float, y: float, z: float, w: float) -> void:
	into.append([B.box_mesh(Vector3(w + 0.004, 0.14, 0.03)), Vector3(x, y - 0.07, z), "ffffff"])
	into.append([B.cyl_mesh(w * 0.5, w * 0.5, 0.03, 18), Vector3(x, y - 0.14, z), "ffffff", Vector3(PI / 2.0, 0, 0), Vector3(1, 1, 0.8)])

## Turns a model made of many pieces into one mesh for each material.
func _fuse(n: Node3D) -> void:
	var by := {}
	for q in n.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = q
		var tf := mi.transform
		var up := mi.get_parent() as Node3D
		while up != n:
			tf = up.transform * tf
			up = up.get_parent() as Node3D
		if mi.mesh:
			if not by.has(mi.material_override):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by[mi.material_override] = st
			(by[mi.material_override] as SurfaceTool).append_from(mi.mesh, 0, tf)
	for c in n.get_children():
		n.remove_child(c)
		c.free()
	for mt in by:
		B.mesh_inst(n, (by[mt] as SurfaceTool).commit(), Vector3.ZERO, mt)

func _food(g: Node3D, w: float) -> void:
	var y := 1.03
	var z := 0.95
	for i in range(3):
		Bakes.loaf(g, Vector3(-w * 0.5 + 0.35 + i * 0.28, y, z - 0.05 + 0.08 * (i % 2)), i, 0.5 + i)
	var bits := [[B.round_cyl(0.26, 0.2, 0.05, 28), Vector3(0.1, y + 0.03, z), "fdf6e6"], [B.round_cyl(0.05, 0.05, 0.2, 14), Vector3(0.1, y + 0.13, z), "fdf6e6"], [B.round_cyl(0.18, 0.15, 0.04, 26), Vector3(0.1, y + 0.24, z), "fdf6e6"]]
	for i in range(12):
		var up := i > 7
		var a := i * TAU / (4.0 if up else 8.0)
		var r := 0.09 if up else 0.18
		var p := Vector3(0.1 + cos(a) * r, y + (0.285 if up else 0.08), z + sin(a) * r)
		bits.append([B.round_cyl(0.048, 0.036, 0.055, 14), p, "e0a55a"])
		bits.append([B.sph_mesh(0.05, 0.07, 14), p + Vector3(0, 0.035, 0), ["ff9fb4", "fff6ee", "ffe07a"][i % 3]])
	# toffee apples in a rack, and a jug of something fizzy
	for i in range(5):
		var p := Vector3(0.62 + i * 0.12, y + 0.2, z - 0.05)
		bits.append([B.sph_mesh(0.055, 0.105, 16), p, "c9382f"])
		bits.append([B.cyl_mesh(0.008, 0.008, 0.18, 6), p + Vector3(0, -0.12, 0), "f3dcb0"])
	bits.append([B.round_box(Vector3(0.62, 0.06, 0.12), 0.02), Vector3(0.86, y + 0.04, z - 0.05), "b98458"])
	_melt(g, bits)

func _prizes(g: Node3D, w: float) -> void:
	var mk := Furnish.new(m.home)
	var bear := mk.make("bigbear", ["d9a064", "f6dcae"])
	bear.scale = Vector3.ONE * 0.72
	bear.position = Vector3(-w * 0.5 + 0.55, 0.98, 0.7)
	_fuse(bear)
	g.add_child(bear)
	var duck := mk.make("ducklamp", ["ffd95e", "f0953c"])
	for l in duck.find_children("*", "OmniLight3D", true, false):
		l.free()
	duck.scale = Vector3.ONE * 0.6
	duck.position = Vector3(0.35, 1.02, 0.92)
	_fuse(duck)
	g.add_child(duck)
	var gm := Ornaments.new()
	gm.lit = bulbs
	var car := gm.make("carousel", ["ee8a7a", "fdf6e6", "f3cf6a"])
	for l in car.find_children("*", "OmniLight3D", true, false):
		l.free()
	car.scale = Vector3.ONE * 0.24
	car.position = Vector3(w * 0.5 - 0.45, 1.02, 0.92)
	_fuse(car)
	g.add_child(car)
	# rows of little things pinned along the back
	var bits := []
	for i in range(7):
		var p := Vector3(-w * 0.5 + 0.35 + i * 0.35, 1.95 - 0.06 * (i % 2), -1.05)
		bits.append([B.sph_mesh(0.10, 0.2, 14), p, ["f59ab0", "f9cf62", "8fc4e8", "9ccf7c"][i % 4]])
		for s in [-1.0, 1.0]:
			bits.append([B.sph_mesh(0.045, 0.09, 10), p + Vector3(s * 0.075, 0.085, 0), ["f59ab0", "f9cf62", "8fc4e8", "9ccf7c"][i % 4]])
			bits.append([B.sph_mesh(0.014, 0.028, 8), p + Vector3(s * 0.035, 0.02, 0.092), "3a2a28"])
		bits.append([B.sph_mesh(0.038, 0.05, 10), p + Vector3(0, -0.025, 0.085), "fffaf0"])
	_melt(g, bits)

func _stage() -> void:
	var g := Node3D.new()
	g.position = STAGE
	g.rotation.y = STAGE_TURN
	g.name = "stage"
	root.add_child(g)
	var bits := [[B.round_box(Vector3(5.6, 0.5, 3.4), 0.05), Vector3(0, 0.27, 0), "c98f5c"]]
	for i in range(14):
		bits.append([B.round_box(Vector3(0.39, 0.06, 3.46), 0.02), Vector3(-2.6 + i * 0.4, 0.54, 0), "e3b884" if i % 2 else "d9a875"])
	for sx in [-1.0, 1.0]:
		bits.append([B.round_cyl(0.07, 0.085, 3.3, 14), Vector3(sx * 2.65, 2.1, -1.45), "fdf6e6"])
		bits.append([B.round_cyl(0.07, 0.085, 3.3, 14), Vector3(sx * 2.65, 2.1, 1.45), "fdf6e6"])
		for z in [-1.45, 1.45]:
			bits.append([B.sph_mesh(0.13, 0.26, 16), Vector3(sx * 2.65, 3.85, z), "f3cf6a"])
		# a step up at each side of the front
		bits.append([B.round_box(Vector3(0.9, 0.24, 0.42), 0.05), Vector3(sx * 1.9, 0.12, 1.9), "d9a875"])
	bits.append([B.round_box(Vector3(4.2, 0.8, 0.1), 0.06), Vector3(0, 3.42, 1.84), "d9a875"])
	bits.append([B.round_box(Vector3(4.04, 0.64, 0.11), 0.05), Vector3(0, 3.42, 1.85), "fdf6e6"])
	_melt(g, bits)
	banner = nb._lbl(g, "", Vector3(0, 3.43, 1.915), 0.0054, "b5553f", "fdf6e6")
	banner.outline_size = 0
	# curtains behind, swags along the front, and a canopy of stripes
	var rags := [[], []]
	for i in range(13):
		rags[i % 2].append([B.round_cyl(0.23, 0.23, 2.95, 14), Vector3(-2.6 + i * 0.433, 2.0, -1.5), "ffffff", Vector3.ZERO, Vector3(1, 1, 0.35)])
	var by := [[], []]
	for i in range(14):
		by[i % 2].append([B.round_box(Vector3(0.426, 0.05, 3.5), 0.02), Vector3(-2.73 + i * 0.42, 3.86, 0), "ffffff", Vector3(0.06, 0, 0)])
		_scallop(by[i % 2], -2.73 + i * 0.42, 3.79, 1.75, 0.42)
		_scallop(rags[i % 2], -2.6 + i * 0.4, 0.51, 1.75, 0.4)
	for i in range(2):
		_melt(g, by[i], _cloth(i))
		_melt(g, rags[i], _cloth(i * 2))
	B.solid(g, Vector3(5.7, 1.1, 3.5), Vector3(0, 0.55, 0))
	var list := []
	for i in range(15):
		list.append([Transform3D(Basis.IDENTITY, Vector3(-2.6 + i * 0.37, 0.66, 1.68)), Color.WHITE])
	Nature.scatter(g, B.sph_mesh(0.06, 0.12, 10), list, bulbs).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light(g, Vector3(0, 2.9, 0.9), 7.0, 1.9, "ffd09a")
	# the band: a fiddle, a tambourine and two drums
	for q in [["fiddler", -1.55, 0.1], ["inn", 0.0, 0.55], ["drummer", 1.5, -0.1]]:
		var h: Dictionary = town.person(g, q[0], Vector3(q[1], 0.56, q[2]), 0.0)
		band.append(h)
	var fid: Node3D = Node3D.new()
	(band[0]["parts"]["upper"] as Node3D).add_child(fid)
	fid.position = Vector3(0.14, 1.07, 0.26)
	fid.rotation = Vector3(0.25, 0.65, 0.25)
	_melt(fid, [[B.sph_mesh(0.085, 0.07, 18), Vector3(0, 0, 0), "b5652f"], [B.sph_mesh(0.07, 0.066, 18), Vector3(0, 0, 0.10), "b5652f"], [B.round_box(Vector3(0.026, 0.022, 0.24), 0.008), Vector3(0, 0.02, 0.23), "5a3a28"], [B.sph_mesh(0.022, 0.04, 10), Vector3(0, 0.02, 0.36), "5a3a28"], [B.box_mesh(Vector3(0.016, 0.006, 0.28)), Vector3(0, 0.043, 0.08), "f6e6c4"]])
	var bow := Node3D.new()
	(band[0]["parts"]["hand_r"] as Node3D).add_child(bow)
	bow.position = Vector3(0, -0.05, 0.05)
	_melt(bow, [[B.round_cyl(0.007, 0.007, 0.5, 8), Vector3(0, 0, 0.2), "7a4a30", Vector3(PI / 2.0, 0, 0)]])
	var tam := Node3D.new()
	(band[1]["parts"]["hand_r"] as Node3D).add_child(tam)
	tam.position = Vector3(0, -0.07, 0.08)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.10
	rim.outer_radius = 0.13
	B.mesh_inst(tam, rim, Vector3.ZERO, B.mat("e8705e", 0.6), Vector3(PI / 2.0, 0, 0))
	B.cyl(tam, 0.11, 0.11, 0.012, Vector3.ZERO, B.mat("fdf6e6", 0.8), Vector3(PI / 2.0, 0, 0), 24)
	var drum := []
	for q in [[1.25, 0.5, 0.17, 0.3], [1.78, 0.48, 0.21, 0.36]]:
		drum.append([B.round_cyl(q[2], float(q[2]) * 0.9, q[3], 26), Vector3(q[0], 0.95, q[1]), "d9584a"])
		drum.append([B.cyl_mesh(float(q[2]) * 0.95, float(q[2]) * 0.95, 0.015, 26), Vector3(q[0], 0.95 + float(q[3]) * 0.5 + 0.006, q[1]), "fdf3dc"])
		drum.append([B.round_cyl(float(q[2]) + 0.012, float(q[2]) + 0.012, 0.035, 26), Vector3(q[0], 0.95 + float(q[3]) * 0.42, q[1]), "f3cf6a"])
		for j in range(3):
			var a := j * TAU / 3.0
			drum.append([B.cyl_mesh(0.016, 0.016, 0.42, 8), Vector3(q[0] + cos(a) * 0.13, 0.7, q[1] + sin(a) * 0.13), "8a5a3c", Vector3(sin(a) * 0.2, 0, -cos(a) * 0.2)])
	_melt(g, drum)

## Dancers before the stage, and a few people having a go at the stalls.
func _crowd() -> void:
	var at := [["villager1", Vector3(-1.7, 0, -11.3), 2.6], ["villager2", Vector3(2.5, 0, -11.0), -2.7], ["villager3", Vector3(-0.6, 0, -13.4), 2.9], ["villager4", Vector3(-3.4, 0, -12.6), 2.5]]
	for q in at:
		crowd.append(_guest(q[0], q[1], q[2], "dance"))
	var b: Array = STALLS["food"]
	crowd.append(_guest("villager5", b[0] + Basis(Vector3.UP, b[1]) * Vector3(0.95, 0, 2.3), float(b[1]) + PI, "watch"))
	b = STALLS["ducks"]
	crowd.append(_guest("villager6", b[0] + Basis(Vector3.UP, b[1]) * Vector3(2.1, 0, 2.0), float(b[1]) + PI + 0.4, "watch"))

func _guest(id: String, at: Vector3, turn: float, kind: String) -> Dictionary:
	var h: Dictionary = town.person(root, id, at, turn)
	h["kind"] = kind
	h["at"] = at
	h["n"] = crowd.size()
	return h

func _sky() -> void:
	var paper := StandardMaterial3D.new()
	paper.vertex_color_use_as_albedo = true
	paper.emission_enabled = true
	paper.emission = Color("ff9a48")
	paper.emission_energy_multiplier = 1.5
	var list := []
	for i in range(LANTERNS):
		list.append([Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3.ZERO), Color(["ffe0a4", "ffcf9a", "ffe9c4"][i % 3])])
	sky = Nature.scatter(root, B.round_cyl(0.30, 0.20, 0.55, 14), list, paper)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sky.custom_aabb = AABB(Vector3(-45, 0, -50), Vector3(90, 60, 90))
	sky.set_meta("whole", true)

# ------------------------------------------------------------------ every frame in the square
func tick(delta: float) -> void:
	if on() != (m.started and (G.fest_open() or playing())):
		refresh()
	if not on():
		return
	var t := G.ticks() / 1000.0
	var dark: float = 1.0 - float(m.day_f)
	bulbs.emission_energy_multiplier = 0.35 + 2.6 * dark
	for l in lights:
		l[0].light_energy = lerpf(l[2], l[1], dark)
		l[0].visible = l[0].light_energy > 0.02
	for h in folk:
		nb.tick_person(h, delta, h["say"])
	var beat := t / BEAT
	if playing() and games.game == "dance":
		beat = games.clock / BEAT
	_play(delta, beat)
	for h in crowd:
		var p: Dictionary = h["parts"]
		if h["kind"] == "dance":
			jig(h["node"], p, delta, beat + int(h["n"]) * 0.5, h["at"], h["turn"])
		else:
			p["joy"] = 1.0 if fmod(t + int(h["n"]) * 3.0, 9.0) < 2.0 else 0.0
			Folk.animate(p, delta, 0.0, false)
			Folk.look_at(p, null, delta)
	_fly(t)
	if yours >= 0.0:
		yours += delta
	games.tick(delta)

## Hop, turn and swing your arms: one step to the beat.
func jig(n: Node3D, p: Dictionary, delta: float, beat: float, at: Vector3, turn: float) -> void:
	p["joy"] = 1.0
	p["busy_r"] = true
	Folk.animate(p, delta, beat * PI * 0.5, true)
	p["amt"] = 0.55
	n.position = at + Vector3(sin(beat * PI * 0.5) * 0.12, absf(sin(beat * PI)) * 0.07, 0)
	# a whole twirl every eighth beat
	var q := fmod(beat, 16.0)
	n.rotation.y = turn + sin(beat * PI * 0.25) * 0.35 + smoothstep(14.0, 16.0, q) * TAU
	var up := 0.5 + 0.5 * sin(beat * PI * 0.5)
	p["arm_l"].rotation = Vector3(-0.9 - 1.3 * up, 0, -0.25)
	p["arm_r"].rotation = Vector3(-0.9 - 1.3 * (1.0 - up), 0, 0.25)
	Folk.set_bend(p, "arm_l", -0.8)
	Folk.set_bend(p, "arm_r", -0.8)

func _play(delta: float, beat: float) -> void:
	for i in range(band.size()):
		var h: Dictionary = band[i]
		var p: Dictionary = h["parts"]
		p["busy_r"] = true
		Folk.animate(p, delta, 0.0, false)
		Folk.look_at(p, m.face_pos() if m.player.global_position.distance_to((h["node"] as Node3D).global_position) < 9.0 else null, delta)
		(h["node"] as Node3D).position.y = 0.56 + absf(sin(beat * PI * 0.5)) * 0.02
		match i:
			0:
				p["arm_l"].rotation = Vector3(-1.25, 0.25, 0.1)
				Folk.set_bend(p, "arm_l", -0.55)
				p["arm_r"].rotation = Vector3(-1.15 + 0.10 * sin(beat * PI), 0.0, -0.35 + 0.16 * sin(beat * PI))
				Folk.set_bend(p, "arm_r", -1.1 + 0.35 * sin(beat * PI))
			1:
				p["arm_l"].rotation = Vector3(-0.5, 0, -0.35 - 0.15 * sin(beat * PI * 0.5))
				Folk.set_bend(p, "arm_l", -0.9)
				p["arm_r"].rotation = Vector3(-1.75 + 0.18 * sin(beat * TAU), 0, 0.3)
				Folk.set_bend(p, "arm_r", -0.7)
				if float(p["talk"]) < 0.1 and fmod(beat, 32.0) < 20.0:
					p["talk"] = 1.0
			2:
				p["arm_l"].rotation = Vector3(-0.55 - 0.35 * maxf(0.0, sin(beat * PI)), 0.1, 0.05)
				p["arm_r"].rotation = Vector3(-0.55 - 0.35 * maxf(0.0, -sin(beat * PI)), -0.1, -0.05)
				Folk.set_bend(p, "arm_l", -0.95)
				Folk.set_bend(p, "arm_r", -0.95)
				p["joy"] = 1.0

## Lanterns drift up from behind the houses once it's dark, and yours from the fountain.
func _fly(t: float) -> void:
	var from := float(G.FEST["lanterns"]) * 60.0
	var many := clampf((G.time - from) / 45.0, 0.0, 1.0)
	sky.visible = many > 0.0
	if not sky.visible:
		return
	var mm := sky.multimesh
	for i in range(mm.instance_count):
		var p: Vector3
		var s := 1.0
		if i == 0:
			if yours < 0.0:
				s = 0.001
			p = LANTERN + Vector3(sin(yours * 0.5) * 0.4, 1.5 + yours * 0.55 + yours * yours * 0.012, -yours * 0.12)
			s *= 1.0 - smoothstep(45.0, 60.0, yours)
		else:
			var a := i * 2.39996
			var r := 13.0 + 24.0 * sqrt(i / float(LANTERNS))
			var life := 52.0 + (i % 7) * 4.0
			var q := fmod(t + i * 7.3, life) / life
			s = smoothstep(0.0, 0.05, q) * (1.0 - smoothstep(0.85, 1.0, q)) * (1.0 if i <= many * LANTERNS else 0.0)
			p = SQ + Vector3(sin(a) * r + sin(t * 0.21 + i) * 1.3, 3.0 + q * 34.0, cos(a) * r + cos(t * 0.17 + i) * 1.3)
		var b := Basis(Vector3(1, 0, 0), sin(t * 0.8 + i) * 0.08).scaled(Vector3.ONE * maxf(s, 0.001))
		mm.set_instance_transform(i, Transform3D(b, p))
