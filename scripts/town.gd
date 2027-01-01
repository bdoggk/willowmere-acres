extends Node3D
## Willowmere village: a cobbled square with a fountain, the bakery, the inn, the Weaving Shed,
## the museum and the school, a quarter of an hour down the lane. It is built the first time you go
## (neighbours.gd keeps it in its valley and brings you there and back); the insides are in
## shop.gd. What you've done there today is G.town_today(), the words are in data/town.json.

const FestivalScript := preload("res://scripts/festival.gd")
const ShopScript := preload("res://scripts/shop.gd")
const SQ := Vector3(0, 0, -4)          # the middle of the square
const SQ_R := 11.0
# where each building stands, which way it faces, and how wide and deep it is
const INN := [Vector3(0, 0, -27.5), 0.0, 13.0, 8.0]
const BAKERY := [Vector3(-18.5, 0, -17.5), 0.85, 9.0, 7.0]
const LOOM := [Vector3(18.5, 0, -17.5), -0.85, 9.0, 7.0]
const SCHOOL := [Vector3(23.5, 0, 3.5), -PI / 2.0, 8.0, 10.0]
const MUSEUM := [Vector3(-27.6, 0, -1.2), PI / 2.0, 11.0, 8.4]
const CART := Vector3(-6.4, 0, 2.8)

var m: Node3D
var nb: Node3D
var fest: Node3D             # the festival in the square, see festival.gd
var n: Node3D                 # the village, in its valley
var folk: Array = []          # who's out of doors: {id, node, parts, ...}, like a farm's host
var rooms := {}               # bakery, inn, loom -> Room
var doors := {}
var shop := ""                # whose counter you're at
var leaves: Array = []        # the square's trees, for the seasons
var drops: MultiMeshInstance3D
var water: MeshInstance3D
var hands: Array = []         # the school clock's: [hour, minute]
var steam: Array = []
var slate: Label3D
var bell: Node3D
var ring := 0.0
var splash := 0.0
var bounce: Array = []      # sunshine off the cobbles: the shops face away from the sun

func _init() -> void:
	name = "Town"

# ------------------------------------------------------------------ coming and going
## Why there's nobody to visit, or "".
func away() -> String:
	if G.event_open():
		return "Nobody's home: the whole village has gone to %s." % G.event()["name"]
	if G.fair_open():
		return "Nobody's home: the whole village has gone to the fair."
	if G.party_on():
		return "Nobody's home: they're all at the birthday party on the green."
	if G.time < float(G.TOWN["open"]) * 60.0:
		return "The village is still waking up. Try again after %s." % G.clock_text(float(G.TOWN["open"]) * 60.0)
	if G.time >= float(G.TOWN["close"]) * 60.0:
		return "It's too late in the day for the walk. Try again in the morning."
	return ""

func arrive() -> void:
	for h in _everyone():
		h["hello"] = 0
		Folk.dress_for(h["parts"], G.weather == "rain" and not h.has("room"), G.season() == 3 and not h.has("room"))
	tick(0.0)
	fest.refresh()

func _everyone() -> Array:
	var all := folk.duplicate()
	for k in rooms:
		all.append_array(rooms[k].folk)
	return all

## Is this neighbour somewhere else altogether just now?
func gone(id: String) -> bool:
	return G.event_open() or G.fest_open() or G.fair_open() or G.party_on() or G.visitor() == id and not G.visit["gone"]

func is_open(key: String) -> bool:
	return shut(key) == ""

## A shop's page of data/town.json; the museum has one of its own.
func about(key: String) -> Dictionary:
	return G.TOWN["museum"] if key == "museum" else G.TOWN["shops"][key]

func shut(key: String) -> String:
	var s := about(key)
	if G.fest_open():
		return "%s is shut for the %s. Everybody's out in the square!" % [s["name"], G.fest()["name"]]
	if gone(s["host"]):
		return "%s is out. There's a note on the door: back tomorrow." % (String(s["who"]).get_slice(" ", 0) if s.has("who") else G.first_name(s["host"]))
	if G.time < float(s["open"]) * 60.0 or G.time >= float(s["close"]) * 60.0:
		return "%s is shut. It's open from %s to %s." % [s["name"], G.clock_text(float(s["open"]) * 60.0), G.clock_text(float(s["close"]) * 60.0)]
	return ""

func enter(key: String) -> void:
	var why := shut(key)
	if why != "":
		m.sfx.play("nope", -6.0)
		G.say(why)
		return
	shop = key
	var r := _room(key)
	r.dress()
	m.enter_room(r)

func counter() -> void:
	m.hud.open("shop")

# ------------------------------------------------------------------ building it
func build(f: Dictionary, at: Node3D) -> void:
	n = at
	for a in [[0.25, 0.5], [-PI / 2.0, 0.4]]:
		var l := DirectionalLight3D.new()
		l.light_color = Color("ffe6c4")
		l.light_specular = 0.0
		l.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		l.rotation = Vector3(-0.12, a[0], 0)
		n.add_child(l)
		bounce.append([l, a[1]])
	f["clear"] = []
	f["host"] = {}
	for z in range(-15, 8, 2):
		var half := sqrt(maxf(0.0, pow(SQ_R + 0.6, 2) - pow(z + 1.0 - SQ.z, 2)))
		if half > 0.5:
			f["clear"].append(Rect2(-half, z, half * 2.0, 2.0))
	_cobbles(f)
	_inn(f)
	_bakery(f)
	_weaving_shed(f)
	_school(f)
	_museum(f)
	# two cottages where the road comes in
	nb._cottage(n, Vector3(-20, 0, 14), PI / 2.0 + 0.35, "f6c9b4", "6f9fae", "e0a24a", 7.6, 6.0)
	nb._cottage(n, Vector3(21, 0, 21), -PI / 2.0 - 0.45, "cfdcc0", "c9705a", "8d62a8", 7.6, 6.0)
	for r in [Rect2(-25, 9, 10, 10), Rect2(16, 16, 10, 10), Rect2(-34, -8.5, 11, 14.5)]:
		f["clear"].append(r)
	for g in [[Vector3(-15.6, 0, 9.6), Vector3(-15.0, 0, 19.0)], [Vector3(16.6, 0, 14.9), Vector3(14.9, 0, 24.0)]]:
		nb._pickets(n, g[0], g[1], 0.5)
	_fountain(f)
	_cart(f)
	_green(f)
	fest = FestivalScript.new()
	fest.m = m
	fest.nb = nb
	fest.town = self
	n.add_child(fest)
	fest.register(f)
	for a in [0.55, 1.5, 2.6, -0.55, -1.5, -2.6]:
		_lamp_post(SQ + Vector3(sin(a), 0, cos(a)) * (SQ_R - 0.7))
	for z in [14.0, 22.0]:
		for sx in [-1.0, 1.0]:
			_lamp_post(Vector3(sx * 2.9, 0, z))

## Each shop is furnished the first time you go in.
func _room(key: String) -> Room:
	if not rooms.has(key):
		var rm: Room = (load("res://scripts/museum.gd") if key == "museum" else ShopScript).new()
		rm.kind = key
		rm.town = self
		rm.m = m
		m.add_child(rm)
		rm.build_at(n.position + Vector3([-30, 0, 30, 64][["bakery", "inn", "loom", "museum"].find(key)], 0, 0), n.position + doors[key][0], float(doors[key][1]))
		for h in rm.folk:
			Folk.dress_for(h["parts"], false, false)
		rooms[key] = rm
	return rooms[key]

## A round-cornered cobble, laid over and over: the square in rings, the streets in rows.
func _cobbles(f: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var cols := ["e6cfa6", "d6bd94", "dfb9a0", "c4ae8c", "eedcb8", "c9b2a4"]
	var list := []
	var lay := func(p: Vector3, turn: float, wide: float, hex: String) -> void:
		var b := Basis(Vector3.UP, turn + rng.randf_range(-0.05, 0.05)) * Basis.from_scale(Vector3(wide, 1.0, 1.0) * rng.randf_range(0.95, 1.04))
		list.append([Transform3D(b, Vector3(p.x, -0.045 + rng.randf_range(-0.008, 0.008), p.z)), Color(hex).darkened(rng.randf_range(0.0, 0.05)).srgb_to_linear()])
	var r := 2.75
	var k := 0
	while r < SQ_R:
		var cnt := int(TAU * r / 0.57)
		for i in range(cnt):
			var a := (i + 0.5 * (k % 2)) * TAU / cnt
			# a ring of rose-coloured stones round the fountain and another at the edge
			var hex: String = "cf8468" if k == 1 or r > SQ_R - 0.6 else cols[rng.randi() % 6]
			lay.call(SQ + Vector3(sin(a) * r, 0, cos(a) * r), a, 1.0, hex)
		r += 0.53
		k += 1
	var mortar := B.mat("9c8468", 0.95)
	var disc := B.cyl(n, SQ_R + 0.1, SQ_R + 0.1, 0.03, SQ + Vector3(0, 0.0, 0), mortar, Vector3.ZERO, 64)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the way in from the gate, and a street to every door
	for st in [[Vector3(0, 0, 38), 3.6, 0.0], [_front(INN, 0.6), 3.4, 0.0], [_front(BAKERY, 0.6), 2.8, 0.0], [_front(LOOM, 0.6), 2.8, 0.0], [_front(SCHOOL, 0.6), 2.8, 0.0], [_front(MUSEUM, 0.6), 2.8, 0.0], [Vector3(-16.6, 0, 12.8), 1.8, 0.0]]:
		var a: Vector3 = st[0]
		var w: float = st[1]
		var to: Vector3 = SQ + (a - SQ).normalized() * (SQ_R - 0.2)
		if a.z > 30.0:
			to = Vector3(0, 0, SQ.z + SQ_R - 0.6)
		var dir := (to - a).normalized()
		var ln := a.distance_to(to)
		var side := Vector3(dir.z, 0, -dir.x)
		var turn := atan2(dir.x, dir.z)
		var under := B.box(n, Vector3(w + 0.1, 0.03, ln), (a + to) * 0.5, mortar, Vector3(0, turn, 0))
		under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var across := int(w / 0.56)
		for i in range(int(ln / 0.53)):
			for j in range(across + (i % 2)):
				var x := (j + 0.5 - (across + (i % 2)) * 0.5) * w / across
				var end: bool = i % 2 == 1 and (j == 0 or j == across)
				if end:
					x -= signf(x) * 0.15      # half a stone, so the edge runs straight
				if absf(x) < w * 0.5 + 0.05:
					lay.call(a + dir * (0.27 + i * 0.53) + side * x, turn, 0.52 if end else 1.05, "cf8468" if (j == 0 or j == across - 1) and i % 2 == 0 else cols[rng.randi() % 6])
		# no grass through it, and the right sound underfoot
		var step := 0.0
		while step < ln:
			var p := a + dir * minf(step + 1.0, ln)
			var half := w * 0.5 + (0.0 if absf(dir.x) < 0.05 or absf(dir.z) < 0.05 else 0.35)
			f["clear"].append(Rect2(p.x - maxf(half * absf(dir.z), 1.0), p.z - maxf(half * absf(dir.x), 1.0), maxf(half * absf(dir.z), 1.0) * 2.0, maxf(half * absf(dir.x), 1.0) * 2.0))
			step += 2.0
	var mt := StandardMaterial3D.new()
	mt.vertex_color_use_as_albedo = true
	mt.roughness = 0.8
	mt.metallic_specular = 0.3
	Nature.scatter(n, B.round_box(Vector3(0.53, 0.14, 0.49), 0.065), list, mt).name = "Cobbles"
	for rc in f["clear"]:
		m.path_rects.append(Rect2(rc.position + Vector2(n.position.x, n.position.z), rc.size))

## A spot so far out from the middle of a building's front.
func _front(b: Array, out: float) -> Vector3:
	return (b[0] as Vector3) + Vector3(sin(b[1]), 0, cos(b[1])) * (float(b[3]) * 0.5 + out)

## The bones of a shop: stone foot, plastered walls, perhaps a timbered floor above, a gabled
## tiled roof with the ridge running back from the street, chimney, door and lantern.
func _house(b: Array, o: Dictionary) -> Node3D:
	var w: float = b[2]
	var d: float = b[3]
	var h := Node3D.new()
	h.position = b[0]
	h.rotation.y = b[1]
	n.add_child(h)
	var wm := B.wmat("plain", o["wall"], 0.5, 0.85, 0.8, 0.15)
	var white := B.mat("fbf6ea", 0.7)
	var stone := B.wmat("stone", "dccfb8", 0.6, 0.9, 1.1, 0.3, 0.0, 0.25)
	var beam := B.mat(o.get("beam", "b07d52"), 0.8)
	var two: bool = o.get("upper", false)
	var top := 6.5 if two else 3.7
	B.box(h, Vector3(w + 0.4, 0.55, d + 0.4), Vector3(0, 0.27, 0), stone)
	B.box(h, Vector3(w, 3.3, d), Vector3(0, 2.05, 0), wm)
	var fz := d * 0.5
	if two:
		# upstairs leans out over the street a little, with timbers showing
		var up := B.wmat("plain", o.get("wall2", "fdf3df"), 0.5, 0.85, 0.8, 0.12)
		B.box(h, Vector3(w + 0.5, 2.95, d + 0.5), Vector3(0, 5.05, 0), up)
		_timbers(h, w + 0.5, d + 0.5, 3.6, 6.5, beam)
	else:
		_timbers(h, w, d, 3.5, 3.75, beam)
	var ww := w + (0.5 if two else 0.0)
	var dd := d + (0.5 if two else 0.0)
	var rise: float = o.get("rise", 3.4)
	Roofs.gable(h, ww, dd, rise, top, B.wmat("plain", o.get("wall2", o["wall"]), 0.5, 0.85, 0.8, 0.12), o["roof"], 0.6)
	# a round attic window with a flower-shaped frame
	var gy: float = top + rise * 0.34
	for k in range(8):
		var a := k * TAU / 8.0
		B.sphere(h, 0.17, Vector3(cos(a) * 0.46, gy + sin(a) * 0.46, dd * 0.5 + 0.02), white, Vector3(1, 1, 0.5), 14)
	B.cyl(h, 0.42, 0.42, 0.12, Vector3(0, gy, dd * 0.5 + 0.04), m.window_mat, Vector3(PI / 2.0, 0, 0), 26)
	B.box(h, Vector3(0.8, 0.06, 0.05), Vector3(0, gy, dd * 0.5 + 0.11), white)
	B.box(h, Vector3(0.06, 0.8, 0.05), Vector3(0, gy, dd * 0.5 + 0.11), white)
	# chimney with two pots
	var cx: float = ww * 0.28
	var cy: float = top + rise * 0.62
	B.box(h, Vector3(1.3, 2.6, 0.95), Vector3(cx, cy, -dd * 0.18), B.wmat("stone", "cf8468", 1.0, 0.9, 1.2, 0.3))
	B.mesh_inst(h, B.round_box(Vector3(1.55, 0.24, 1.2), 0.1), Vector3(cx, cy + 1.35, -dd * 0.18), B.mat("e9dcc4", 0.85))
	for sx in [-0.32, 0.32]:
		B.cyl(h, 0.17, 0.21, 0.42, Vector3(cx + sx, cy + 1.62, -dd * 0.18), B.mat("c76a4c", 0.8), Vector3.ZERO, 14)
	# the door, on a stone step
	var dw: float = o.get("door_w", 1.3)
	B.mesh_inst(h, B.round_box(Vector3(dw + 0.3, 2.45, 0.16), 0.05), Vector3(0, 1.75, fz + 0.03), white)
	B.mesh_inst(h, B.round_box(Vector3(dw, 2.25, 0.16), 0.05), Vector3(0, 1.68, fz + 0.08), B.paint_mat(o["door"]))
	if dw > 2.0:
		B.box(h, Vector3(0.05, 2.2, 0.03), Vector3(0, 1.68, fz + 0.165), white)
	for sx in ([-dw * 0.25, dw * 0.25] if dw > 2.0 else [0.0]):
		B.mesh_inst(h, B.round_box(Vector3(minf(dw, 1.3) * 0.62, 0.9, 0.05), 0.02), Vector3(sx, 2.15, fz + 0.15), m.window_mat)
		B.box(h, Vector3(0.05, 0.9, 0.04), Vector3(sx, 2.15, fz + 0.18), white)
		B.box(h, Vector3(minf(dw, 1.3) * 0.62, 0.05, 0.04), Vector3(sx, 2.15, fz + 0.18), white)
		B.sphere(h, 0.06, Vector3(sx + (0.42 if dw <= 2.0 else -signf(sx) * 0.42), 1.5, fz + 0.2), B.mat("e2b855", 0.3, 0.7), Vector3.ONE, 12)
	B.mesh_inst(h, B.round_box(Vector3(dw + 0.9, 0.3, 1.1), 0.1), Vector3(0, 0.12, fz + 0.65), stone)
	B.solid(h, Vector3(w + 0.4, 7, d + 0.4), Vector3(0, 3.5, 0))
	# pots of flowers either side
	for sx in [-1.0, 1.0]:
		var px: float = sx * (dw * 0.5 + 0.75)
		B.cyl(h, 0.33, 0.24, 0.5, Vector3(px, 0.25, fz + 0.75), B.mat("d98a66", 0.8), Vector3.ZERO, 20)
		B.cyl(h, 0.36, 0.36, 0.1, Vector3(px, 0.48, fz + 0.75), B.mat("e6a07c", 0.8), Vector3.ZERO, 20)
		_shrub(h, Vector3(px, 0.42, fz + 0.75), 0.85)
		Nature.roses(h, Vector3(px, 0.72, fz + 0.75), 0.34, 12, 0.075, o.get("roses", ["ff9fc4", "fff6e8", "ffd84f"]))
		B.solid_cyl(h, 0.32, 1.0, Vector3(px, 0.5, fz + 0.75))
	var lm := Node3D.new()
	h.add_child(lm)
	nb._lamp(lm, Vector3(0, 3.1, fz + 1.6), 7.5, 1.3)
	return h

func _shrub(p: Node3D, at: Vector3, s: float) -> void:
	var leaf := Nature.puff_mat("puffleaf_a", 0.0, 0.8)
	leaf.set_shader_parameter("tint", Color("7fb356"))
	B.mesh_inst(p, Nature.shrub_mesh(), at, leaf).scale = Vector3(s, s * 0.9, s)

## Warm oak posts, rails and braces round a storey between y0 and y1.
func _timbers(h: Node3D, w: float, d: float, y0: float, y1: float, mt: Material) -> void:
	var parts := []
	var tall := y1 - y0
	for fc in [[w, d, 0.0], [w, d, PI], [d, w, PI / 2.0], [d, w, -PI / 2.0]]:
		var ln: float = fc[0]
		var b := Basis(Vector3.UP, fc[2])
		var out: float = float(fc[1]) * 0.5 + 0.02
		for y in [y0, y1]:
			parts.append([B.round_box(Vector3(ln + 0.14, 0.2, 0.14), 0.04), Transform3D(b, b * Vector3(0, y, out)), Color.WHITE])
		if tall < 1.0:
			continue
		var bays := maxi(2, int(ln / 2.3))
		for k in range(bays + 1):
			var x := lerpf(-ln * 0.5 + 0.02, ln * 0.5 - 0.02, float(k) / bays)
			parts.append([B.round_box(Vector3(0.18, tall, 0.13), 0.04), Transform3D(b, b * Vector3(x, (y0 + y1) * 0.5, out)), Color.WHITE])
		for sx in [-1.0, 1.0]:
			# a brace in each outside bay
			var bw := ln / bays
			var lean := atan2(bw - 0.2, tall * 0.5)
			parts.append([B.round_box(Vector3(0.14, Vector2(bw, tall * 0.5).length() * 0.92, 0.11), 0.035), Transform3D(b * Basis(Vector3(0, 0, 1), sx * lean), b * Vector3(sx * (ln * 0.5 - bw * 0.5), y0 + tall * 0.26, out - 0.01)), Color.WHITE])
	B.mesh_inst(h, B.merge(parts), Vector3.ZERO, mt)

## A window with bars, a sill, and flowers or shutters if asked.
func _pane(h: Node3D, at: Vector3, turn: float, w: float, tall: float, box: bool, shutter: String = "") -> void:
	var g := Node3D.new()
	g.position = at
	g.rotation.y = turn
	h.add_child(g)
	var white := B.mat("fbf6ea", 0.7)
	B.box(g, Vector3(w + 0.26, tall + 0.26, 0.1), Vector3.ZERO, white)
	B.box(g, Vector3(w, tall, 0.1), Vector3(0, 0, 0.04), m.window_mat)
	B.box(g, Vector3(w, 0.06, 0.06), Vector3(0, tall * 0.12, 0.1), white)
	for k in range(maxi(1, roundi(w / 0.7) - 1)):
		var cnt := maxi(1, roundi(w / 0.7) - 1)
		B.box(g, Vector3(0.06, tall, 0.06), Vector3(w * (float(k + 1) / (cnt + 1) - 0.5), 0, 0.1), white)
	B.mesh_inst(g, B.round_box(Vector3(w + 0.4, 0.1, 0.3), 0.04), Vector3(0, -tall * 0.5 - 0.12, 0.12), white)
	if shutter != "":
		for q in [-1.0, 1.0]:
			B.mesh_inst(g, B.round_box(Vector3(0.36, tall + 0.2, 0.08), 0.03), Vector3(q * (w * 0.5 + 0.33), 0, 0.03), B.paint_mat(shutter))
	if box:
		B.mesh_inst(g, B.round_box(Vector3(w + 0.1, 0.26, 0.32), 0.06), Vector3(0, -tall * 0.5 - 0.2, 0.26), B.mat("c98f5c", 0.8))
		for k in range(3):
			_shrub(g, Vector3((k - 1) * w * 0.32, -tall * 0.5 - 0.22, 0.28), 0.5)
		Nature.roses(g, Vector3(-w * 0.2, -tall * 0.5, 0.3), 0.24, 9, 0.065, ["ff9fc4", "fff6e8", "ffb48f"])
		Nature.roses(g, Vector3(w * 0.22, -tall * 0.5, 0.3), 0.24, 9, 0.065, ["ffd84f", "fff6e8", "c9a4e8"])

## A shop's big window under a striped awning.
func _shop_window(h: Node3D, x: float, fz: float, w: float, c1: String, c2: String) -> void:
	_pane(h, Vector3(x, 1.85, fz + 0.03), 0.0, w, 1.6, false)
	var cnt := int(w / 0.36) + 1
	var sw := (w + 0.5) / cnt
	for k in range(cnt):
		var mt := B.mat(c1 if k % 2 == 0 else c2, 0.9)
		var sx := x - (w + 0.5) * 0.5 + sw * (k + 0.5)
		B.mesh_inst(h, B.round_box(Vector3(sw + 0.004, 0.05, 1.25), 0.02), Vector3(sx, 3.02, fz + 0.62), mt, Vector3(0.42, 0, 0))
		B.cyl(h, sw * 0.5, sw * 0.5, 0.035, Vector3(sx, 2.76, fz + 1.19), mt, Vector3(PI / 2.0, 0, 0), 18)
	for sx in [-1.0, 1.0]:
		B.cyl(h, 0.022, 0.022, 1.1, Vector3(x + sx * (w * 0.5 + 0.2), 2.72, fz + 0.6), B.mat("fdf6e6", 0.6), Vector3(PI / 2.0 - 0.1, 0, 0), 8)

func _name_board(h: Node3D, text: String, y: float, z: float, w: float, col: String) -> void:
	B.mesh_inst(h, B.round_box(Vector3(w, 0.72, 0.12), 0.06), Vector3(0, y, z), B.mat("d9a875", 0.75))
	B.mesh_inst(h, B.round_box(Vector3(w - 0.2, 0.54, 0.12), 0.05), Vector3(0, y, z + 0.025), B.mat(col, 0.8))
	nb._lbl(h, text, Vector3(0, y + 0.01, z + 0.092), 0.0046, "fffaf0", Color(col).darkened(0.45).to_html(false))

## A sign hanging out over the street, with something on it to say what's sold.
func _hanging_sign(h: Node3D, x: float, y: float, z: float, col: String) -> Node3D:
	var iron := B.mat("5b6a72", 0.5, 0.3)
	B.cyl(h, 0.03, 0.03, 1.3, Vector3(x, y + 0.62, z + 0.6), iron, Vector3(PI / 2.0, 0, 0), 10)
	B.sphere(h, 0.06, Vector3(x, y + 0.62, z + 1.27), iron, Vector3.ONE, 12)
	for s in [0.45, 0.95]:
		B.cyl(h, 0.012, 0.012, 0.16, Vector3(x, y + 0.52, z + s), iron, Vector3.ZERO, 6)
	var g := Node3D.new()
	g.position = Vector3(x, y, z + 0.7)
	g.rotation.y = PI / 2.0
	h.add_child(g)
	B.cyl(g, 0.48, 0.48, 0.09, Vector3.ZERO, B.mat("d9a875", 0.75), Vector3(PI / 2.0, 0, 0), 32)
	B.cyl(g, 0.40, 0.40, 0.11, Vector3.ZERO, B.mat(col, 0.8), Vector3(PI / 2.0, 0, 0), 32)
	return g

## A trestle under the window with the day's best on it.
func _trestle(h: Node3D, x: float, z: float, w: float) -> Node3D:
	var g := Node3D.new()
	g.position = Vector3(x, 0, z)
	h.add_child(g)
	var wood := B.mat("d9a875", 0.75)
	B.mesh_inst(g, B.round_box(Vector3(w, 0.08, 0.75), 0.03), Vector3(0, 0.78, 0), wood)
	for sx in [-1.0, 1.0]:
		for sz in [-0.26, 0.26]:
			B.cyl(g, 0.04, 0.035, 0.78, Vector3(sx * (w * 0.5 - 0.15), 0.39, sz), wood, Vector3.ZERO, 10)
	B.solid(g, Vector3(w, 1.1, 0.75), Vector3(0, 0.55, 0))
	return g

func _door_spot(f: Dictionary, b: Array, key: String) -> void:
	doors[key] = [_front(b, 2.6), PI + float(b[1])]
	nb._spot(f, _front(b, 0.9 if key != "museum" else 2.2), 2.9 if key != "museum" else 3.6, "Go into %s" % String(about(key)["name"]).replace("The ", "the "), func(): enter(key))
	f["clear"].append(Rect2((b[0] as Vector3).x - 6.0, (b[0] as Vector3).z - 5.0, 12, 10) if key != "inn" else Rect2(-7.5, -33, 15, 12))

func _inn(f: Dictionary) -> void:
	var h := _house(INN, {"wall": "f1d9b4", "wall2": "fdf3df", "roof": "7d6a9a", "door": "8d62a8", "door_w": 2.2, "upper": true, "rise": 4.4, "roses": ["c9a4e8", "fff6e8", "ff9fc4"]})
	var fz: float = float(INN[3]) * 0.5
	for x in [-4.9, -2.9, 2.9, 4.9]:
		_pane(h, Vector3(x, 2.0, fz + 0.03), 0.0, 1.25, 1.35, true)
	for x in [-4.6, -1.55, 1.55, 4.6]:
		_pane(h, Vector3(x, 5.05, fz + 0.29), 0.0, 1.0, 1.25, false, "8d62a8")
	for sx in [-1.0, 1.0]:
		for z in [-2.0, 1.4]:
			_pane(h, Vector3(sx * (float(INN[2]) * 0.5 + 0.03), 2.0, z), sx * PI / 2.0, 1.2, 1.3, true)
			_pane(h, Vector3(sx * (float(INN[2]) * 0.5 + 0.29), 5.05, z), sx * PI / 2.0, 1.0, 1.2, false, "8d62a8")
	_name_board(h, "The Brambly Inn", 3.62, fz + 0.32, 4.6, "8d62a8")
	# a bunch of brambles on the sign
	var s := _hanging_sign(h, 5.9, 4.2, fz + 0.3, "fdf3df")
	for sd in [-1.0, 1.0]:
		var berry := B.mat("5f3f86", 0.35)
		for k in range(9):
			var a := k * 2.4
			var q := sqrt((k + 0.3) / 9.0)
			B.sphere(s, 0.062, Vector3(cos(a) * q * 0.17, -0.05 + sin(a) * q * 0.19, sd * 0.075), berry, Vector3.ONE, 12)
		for sx in [-1.0, 1.0]:
			B.sphere(s, 0.1, Vector3(sx * 0.09, 0.2, sd * 0.07), B.mat("7fa86a", 0.8), Vector3(1.1, 0.55, 0.3), 14).rotation.z = sx * 0.5
	for sx in [-1.0, 1.0]:
		nb._barrel(h, Vector3(sx * 5.6, 0, fz + 1.0))
	_bench(h, Vector3(-3.9, 0, fz + 1.0), 0.0)
	_door_spot(f, INN, "inn")

## Cream stone, a porch on four round pillars, and a great ammonite over the door.
func _museum(f: Dictionary) -> void:
	var h := _house(MUSEUM, {"wall": "f6ead0", "roof": "6f9a84", "door": "5f8f6c", "door_w": 2.2, "rise": 3.0, "roses": ["ffb48f", "fff6e8", "ffd84f"]})
	var fz: float = float(MUSEUM[3]) * 0.5
	var stone := B.mat("fbf3e0", 0.8)
	for sx in [-1.0, 1.0]:
		_pane(h, Vector3(sx * 3.9, 2.1, fz + 0.03), 0.0, 1.5, 1.7, true)
		for z in [-2.0, 1.2]:
			_pane(h, Vector3(sx * (float(MUSEUM[2]) * 0.5 + 0.03), 2.1, z), sx * PI / 2.0, 1.3, 1.5, false)
		for x in [1.75, 2.75]:
			B.cyl(h, 0.19, 0.23, 3.0, Vector3(sx * x, 1.75, fz + 1.7), stone, Vector3.ZERO, 26)
			for y in [0.3, 3.25]:
				B.mesh_inst(h, B.round_cyl(0.31, 0.31, 0.2, 28), Vector3(sx * x, y, fz + 1.7), stone)
			B.solid_cyl(h, 0.25, 3.4, Vector3(sx * x, 1.7, fz + 1.7))
	B.mesh_inst(h, B.round_box(Vector3(6.6, 0.2, 2.5), 0.07), Vector3(0, 0.1, fz + 1.1), B.wmat("stone", "dccfb8", 0.6, 0.9, 1.1, 0.3))
	B.mesh_inst(h, B.round_box(Vector3(6.5, 0.5, 2.4), 0.08), Vector3(0, 3.58, fz + 1.0), stone)
	# the gable over the porch
	var tri := PrismMesh.new()
	tri.size = Vector3(6.3, 1.5, 2.2)
	B.mesh_inst(h, tri, Vector3(0, 4.55, fz + 1.0), B.mat("f6ead0", 0.85))
	for sx in [-1.0, 1.0]:
		B.mesh_inst(h, B.round_box(Vector3(3.75, 0.22, 2.6), 0.08), Vector3(sx * 1.63, 4.66, fz + 1.02), B.mat("6f9a84", 0.75), Vector3(0, 0, -sx * 0.444))
	nb._lbl(h, "Village Museum", Vector3(0, 3.58, fz + 2.215), 0.0058, "5f7a50", "fbf3e0")
	var am := Critters.model("ammonite")
	am.position = Vector3(0, 3.98, fz + 2.14)
	am.scale = Vector3.ONE * 0.88
	h.add_child(am)
	# a banner each side
	for sx in [-1.0, 1.0]:
		var x: float = sx * 5.15
		B.cyl(h, 0.03, 0.03, 0.9, Vector3(x, 3.35, fz + 0.2), B.mat("b98955", 0.6), Vector3(0, 0, PI / 2.0), 10)
		B.mesh_inst(h, B.round_box(Vector3(0.66, 1.9, 0.05), 0.02), Vector3(x, 2.38, fz + 0.2), B.mat("c9584a" if sx < 0 else "5f8fa8", 0.9))
		var what := Critters.model("swallowtail" if sx < 0 else "trilobite")
		what.position = Vector3(x, 2.35 if sx < 0 else 2.1, fz + 0.26)
		what.scale = Vector3.ONE * (0.62 if sx < 0 else 0.5)
		if sx < 0:
			what.rotation.x = PI / 2.0 - 0.15
		h.add_child(what)
	_door_spot(f, MUSEUM, "museum")
	doors["museum"][0] += Vector3(1.2, 0, 0)

func _bakery(f: Dictionary) -> void:
	var h := _house(BAKERY, {"wall": "ffd9b8", "roof": "d9705a", "door": "e0705e", "beam": "c98f5c"})
	var fz: float = float(BAKERY[3]) * 0.5
	for sx in [-1.0, 1.0]:
		_shop_window(h, sx * 2.85, fz, 2.2, "e88a7a", "fffaf0")
		_pane(h, Vector3(sx * (float(BAKERY[2]) * 0.5 + 0.03), 2.0, 0), sx * PI / 2.0, 1.3, 1.3, true)
	_name_board(h, "Hollis Bakery", 3.62, fz + 0.12, 3.5, "e0705e")
	var s := _hanging_sign(h, 4.35, 3.3, fz, "fdf3df")
	for sd in [-1.0, 1.0]:
		B.mesh_inst(s, B.round_box(Vector3(0.5, 0.24, 0.10), 0.05), Vector3(0, -0.02, sd * 0.07), B.mat("d9a05a", 0.8))
		for k in range(3):
			B.mesh_inst(s, B.round_box(Vector3(0.035, 0.17, 0.03), 0.012), Vector3((k - 1) * 0.12, 0.01, sd * 0.125), B.mat("fbe3b8", 0.8), Vector3(0, 0, -0.4))
	var t := _trestle(h, 2.85, fz + 1.05, 2.0)
	for k in range(8):
		Bakes.loaf(t, Vector3(-0.75 + (k % 4) * 0.5, 0.82, -0.18 + 0.36 * (k / 4)), k % 3, k * 0.4)
	_door_spot(f, BAKERY, "bakery")

func _weaving_shed(f: Dictionary) -> void:
	var h := _house(LOOM, {"wall": "c4ddc9", "roof": "5b93a0", "door": "7fa86a", "beam": "c98f5c", "roses": ["b59be6", "fff6e8", "e6a0d0"]})
	var fz: float = float(LOOM[3]) * 0.5
	for sx in [-1.0, 1.0]:
		_shop_window(h, sx * 2.85, fz, 2.2, "7fb3a6", "fffaf0")
		_pane(h, Vector3(sx * (float(LOOM[2]) * 0.5 + 0.03), 2.0, 0), sx * PI / 2.0, 1.3, 1.3, true)
	_name_board(h, "The Weaving Shed", 3.62, fz + 0.12, 3.9, "6f9a5c")
	var s := _hanging_sign(h, -4.35, 3.3, fz, "fdf3df")
	for sd in [-1.0, 1.0]:
		yarn(s, Vector3(0, 0, sd * 0.05), 0.25, "9a7fc0", 0.5)
	var t := _trestle(h, -2.85, fz + 1.05, 2.0)
	for k in range(5):
		roll(t, Vector3(-0.75 + k * 0.37, 0.92, 0.0), ["e88a7a", "f3cf7c", "8fbfe8", "c9a4e8", "8fc4a8"][k], 0.6)
	for k in range(3):
		yarn(t, Vector3(-0.55 + k * 0.5, 1.12, 0.05), 0.14, ["ee9fb0", "fdf6e6", "7fb3c8"][k])
	_door_spot(f, LOOM, "loom")

## A ball of wool with its strands showing.
static func yarn(p: Node3D, at: Vector3, r: float, hex: String, flat: float = 1.0) -> void:
	var g := Node3D.new()
	g.position = at
	g.scale = Vector3(1, 1, flat)
	p.add_child(g)
	B.sphere(g, r, Vector3.ZERO, B.tmat("fabric", hex, 5.0, 0.95), Vector3.ONE, 22)
	for k in range(4):
		var tm := TorusMesh.new()
		tm.inner_radius = r * 0.93
		tm.outer_radius = r * 1.05
		B.mesh_inst(g, tm, Vector3.ZERO, B.mat(Color(hex).lightened(0.16).to_html(false), 0.95), Vector3(0.5 + k * 0.7, k * 0.9, 0.3 * k))

## A roll of cloth lying on its side, end towards you.
static func roll(p: Node3D, at: Vector3, hex: String, ln: float) -> void:
	B.cyl(p, 0.13, 0.13, ln, at, B.tmat("fabric", hex, 2.0, 0.95), Vector3(PI / 2.0, 0, 0), 22)
	B.cyl(p, 0.09, 0.09, ln + 0.012, at, B.mat(Color(hex).lightened(0.35).to_html(false), 0.95), Vector3(PI / 2.0, 0, 0), 20)
	B.cyl(p, 0.035, 0.035, ln + 0.05, at, B.mat("c98f5c", 0.8), Vector3(PI / 2.0, 0, 0), 12)

func _school(f: Dictionary) -> void:
	var h := _house(SCHOOL, {"wall": "f0a48c", "wall2": "f0a48c", "roof": "6f8f9f", "door": "4f9a90", "door_w": 2.2, "roses": ["ffd84f", "fff6e8", "8fbfe8"]})
	var fz: float = float(SCHOOL[3]) * 0.5
	var white := B.mat("fbf6ea", 0.7)
	for sx in [-1.0, 1.0]:
		_pane(h, Vector3(sx * 2.75, 2.1, fz + 0.03), 0.0, 1.3, 1.6, true)
		for z in [-2.8, 0.0, 2.8]:
			_pane(h, Vector3(sx * (float(SCHOOL[2]) * 0.5 + 0.03), 2.1, z), sx * PI / 2.0, 1.3, 1.5, false)
	_name_board(h, "Village School", 3.62, fz + 0.12, 3.7, "4f9a90")
	# the clock tower, astride the ridge
	var t := Node3D.new()
	t.position = Vector3(0, 6.2, 2.6)
	h.add_child(t)
	var wm := B.wmat("plain", "fdf3df", 0.5, 0.85, 0.8, 0.12)
	B.box(t, Vector3(2.4, 3.4, 2.4), Vector3(0, 1.3, 0), wm)
	B.mesh_inst(t, B.round_box(Vector3(2.75, 0.24, 2.75), 0.08), Vector3(0, 3.05, 0), white)
	for a in range(4):
		var g := Node3D.new()
		g.rotation.y = a * PI / 2.0
		t.add_child(g)
		B.cyl(g, 0.84, 0.84, 0.12, Vector3(0, 1.75, 1.2), B.mat("d9a875", 0.7), Vector3(PI / 2.0, 0, 0), 36)
		B.cyl(g, 0.72, 0.72, 0.14, Vector3(0, 1.75, 1.2), B.mat("fffaf0", 0.6), Vector3(PI / 2.0, 0, 0), 36)
		for k in range(12):
			var q := k * TAU / 12.0
			B.sphere(g, 0.055 if k % 3 == 0 else 0.03, Vector3(sin(q) * 0.59, 1.75 + cos(q) * 0.59, 1.275), B.mat("4f9a90", 0.7), Vector3(1, 1, 0.4), 10)
		for hd in [[0.34, 0.09], [0.52, 0.06]]:
			var piv := Node3D.new()
			piv.position = Vector3(0, 1.75, 1.295)
			g.add_child(piv)
			B.mesh_inst(piv, B.round_box(Vector3(hd[1], hd[0], 0.025), 0.01), Vector3(0, float(hd[0]) * 0.5, 0), B.mat("5a4636", 0.7))
			hands.append(piv)
		B.sphere(g, 0.065, Vector3(0, 1.75, 1.31), B.mat("e2b855", 0.3, 0.7), Vector3(1, 1, 0.5), 14)
		# the open belfry above
		B.mesh_inst(t, B.round_box(Vector3(0.28, 1.5, 0.28), 0.08), Vector3(1.0, 3.85, 1.0).rotated(Vector3.UP, a * PI / 2.0), white)
	bell = Node3D.new()
	bell.position = Vector3(0, 4.6, 0)
	t.add_child(bell)
	var brass := B.mat("e2b855", 0.3, 0.7)
	B.sphere(bell, 0.3, Vector3(0, -0.32, 0), brass, Vector3(1, 1.05, 1), 24)
	B.cyl(bell, 0.29, 0.44, 0.42, Vector3(0, -0.52, 0), brass, Vector3.ZERO, 26)
	B.cyl(bell, 0.47, 0.47, 0.07, Vector3(0, -0.74, 0), brass, Vector3.ZERO, 26)
	B.sphere(bell, 0.09, Vector3(0, -0.8, 0), B.mat("5b6a72", 0.5), Vector3.ONE, 12)
	var roof := B.cyl(t, 0.08, 2.05, 1.7, Vector3(0, 5.4, 0), B.mat("6f8f9f", 0.8), Vector3(0, PI / 4.0, 0), 4)
	roof.name = "Spire"
	B.sphere(t, 0.17, Vector3(0, 6.35, 0), B.mat("f3cf6a", 0.5), Vector3.ONE, 18)
	# a slate on an easel, and a rope to ring the bell
	var at := _front(SCHOOL, 1.9) + Vector3(0, 0, 3.0)
	var e := Node3D.new()
	e.position = at
	e.rotation.y = -PI / 2.0 + 0.35
	n.add_child(e)
	var wood := B.mat("d9a875", 0.7)
	for sx in [-1.0, 1.0]:
		B.cyl(e, 0.035, 0.04, 2.0, Vector3(sx * 0.5, 0.98, 0), wood, Vector3(-0.1, 0, sx * -0.10), 10)
	B.cyl(e, 0.035, 0.04, 1.9, Vector3(0, 0.92, -0.42), wood, Vector3(0.24, 0, 0), 10)
	B.mesh_inst(e, B.round_box(Vector3(1.5, 1.1, 0.07), 0.03), Vector3(0, 1.32, 0.05), wood, Vector3(-0.1, 0, 0))
	B.mesh_inst(e, B.round_box(Vector3(1.34, 0.94, 0.07), 0.02), Vector3(0, 1.32, 0.062), B.mat("3f5f58", 0.9), Vector3(-0.1, 0, 0))
	slate = nb._lbl(e, "Question\nof the day", Vector3(0, 1.33, 0.107), 0.0026, "fdf6e6", "3f5f58")
	slate.rotation.x = -0.1
	slate.width = 460
	slate.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	B.solid(e, Vector3(1.4, 1.8, 0.6), Vector3(0, 0.9, 0))
	folk.append(person(n, "school", _front(SCHOOL, 2.0) + Vector3(-0.4, 0, 1.0), -PI / 2.0))
	nb._spot(f, at, 2.7, "Question of the day", func(): m.hud.open("quiz"), func(): return not gone("school"))
	nb._spot(f, folk[-1]["node"].position, 2.4, "Talk to Mr. Penhallow", func(): nb._talk(folk[0]), func(): return folk[0]["node"].visible)
	var post := _front(SCHOOL, 0.7) + Vector3(0, 0, -2.9)
	B.cyl(n, 0.02, 0.02, 2.6, post + Vector3(0, 2.0, 0), B.mat("e9d3a4", 0.95), Vector3.ZERO, 8)
	B.sphere(n, 0.09, post + Vector3(0, 0.75, 0), B.mat("d9584a", 0.8), Vector3(1, 1.5, 1), 14)
	nb._spot(f, post, 1.9, "Ring the school bell", _ring)
	f["clear"].append(Rect2(18, -2, 11.5, 11))

func _ring() -> void:
	if ring > 0.5:
		return
	ring = 3.0
	m.sfx.play("bells", 0.0, 0.0)

# ------------------------------------------------------------------ the square
func _fountain(f: Dictionary) -> void:
	var g := Node3D.new()
	g.position = SQ
	n.add_child(g)
	var stone := B.wmat("stone", "efe2cb", 0.7, 0.85, 0.8, 0.2)
	var pale := B.mat("f6ecd9", 0.75)
	var pool := StandardMaterial3D.new()
	pool.albedo_color = Color("7fcbd8")
	pool.roughness = 0.08
	pool.metallic_specular = 0.7
	B.mesh_inst(g, B.round_cyl(2.35, 2.45, 0.62, 48), Vector3(0, 0.3, 0), stone)
	for k in range(26):
		var a := k * TAU / 26.0
		B.mesh_inst(g, B.round_box(Vector3(0.60, 0.17, 0.42), 0.075), Vector3(sin(a) * 2.27, 0.66, cos(a) * 2.27), pale if k % 2 else B.mat("ecdcc4", 0.75), Vector3(0, a, 0))
	water = B.cyl(g, 2.08, 2.08, 0.05, Vector3(0, 0.62, 0), pool, Vector3.ZERO, 44)
	for k in range(9):
		var a := k * 2.4
		B.cyl(g, 0.05, 0.05, 0.012, Vector3(sin(a) * (0.9 + 0.12 * k), 0.648, cos(a) * (0.9 + 0.12 * k)), B.mat("f3cf5a", 0.3, 0.6), Vector3.ZERO, 14)
	B.mesh_inst(g, B.round_cyl(0.26, 0.44, 1.2, 24), Vector3(0, 1.1, 0), pale)
	B.mesh_inst(g, B.round_cyl(1.12, 0.35, 0.36, 36), Vector3(0, 1.78, 0), pale)
	B.cyl(g, 0.98, 0.98, 0.03, Vector3(0, 1.955, 0), pool, Vector3.ZERO, 34)
	B.mesh_inst(g, B.round_cyl(0.14, 0.22, 0.7, 20), Vector3(0, 2.2, 0), pale)
	B.mesh_inst(g, B.round_cyl(0.58, 0.18, 0.24, 28), Vector3(0, 2.6, 0), pale)
	B.cyl(g, 0.49, 0.49, 0.03, Vector3(0, 2.715, 0), pool, Vector3.ZERO, 26)
	# a stone duck has the best seat
	var duck := B.mat("f3cf7c", 0.5)
	B.sphere(g, 0.2, Vector3(0, 2.86, 0), duck, Vector3(0.85, 0.75, 1.2), 22)
	B.sphere(g, 0.125, Vector3(0, 3.07, 0.14), duck, Vector3.ONE, 18)
	B.sphere(g, 0.05, Vector3(0, 3.05, 0.28), B.mat("e8904a", 0.5), Vector3(1.1, 0.5, 1.2), 12)
	B.sphere(g, 0.09, Vector3(0, 2.96, -0.2), duck, Vector3(0.7, 0.8, 1.2), 12)
	var wet := StandardMaterial3D.new()
	wet.albedo_color = Color(0.86, 0.97, 1.0, 0.85)
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.roughness = 0.05
	wet.metallic_specular = 0.8
	var list := []
	for k in range(120):
		list.append([Transform3D(), Color.WHITE])
	drops = Nature.scatter(g, B.sph_mesh(0.045, 0.11, 8), list, wet)
	drops.custom_aabb = AABB(Vector3(-2.4, 0, -2.4), Vector3(4.8, 3.4, 4.8))
	nb._lamp(g, Vector3(0, 3.9, 0), 8.0, 0.9)
	B.solid_cyl(g, 2.5, 1.4, Vector3(0, 0.7, 0))
	nb._spot(f, SQ, 4.2, "Make a wish  ·  $1", _wish, func(): return not G.town_today()["wish"])
	for a in [0.8, 2.35, -0.8, -2.35]:
		_bench(n, SQ + Vector3(sin(a), 0, cos(a)) * 5.4, a + PI)

func _wish() -> void:
	if G.make_wish():
		m.sfx.play("splash", -7.0)
		splash = 1.2

func _bench(p: Node3D, at: Vector3, turn: float) -> void:
	var g := Node3D.new()
	g.position = at
	g.rotation.y = turn
	p.add_child(g)
	var wood := B.mat("d9a875", 0.75)
	var iron := B.mat("6f8a90", 0.6, 0.2)
	for k in range(3):
		B.mesh_inst(g, B.round_box(Vector3(1.7, 0.06, 0.15), 0.025), Vector3(0, 0.48, -0.17 + k * 0.17), wood)
	for y in [0.74, 0.94]:
		B.mesh_inst(g, B.round_box(Vector3(1.7, 0.14, 0.05), 0.022), Vector3(0, y, -0.27 - (y - 0.7) * 0.2), wood, Vector3(-0.18, 0, 0))
	for sx in [-0.7, 0.7]:
		B.mesh_inst(g, B.round_box(Vector3(0.07, 0.48, 0.09), 0.03), Vector3(sx, 0.24, 0.16), iron)
		B.mesh_inst(g, B.round_box(Vector3(0.07, 1.0, 0.08), 0.03), Vector3(sx, 0.5, -0.27), iron, Vector3(-0.13, 0, 0))
		B.mesh_inst(g, B.round_box(Vector3(0.08, 0.06, 0.5), 0.028), Vector3(sx, 0.72, -0.02), iron)
	B.solid(g, Vector3(1.7, 0.9, 0.6), Vector3(0, 0.45, 0))

func _lamp_post(at: Vector3) -> void:
	var g := Node3D.new()
	g.position = at
	n.add_child(g)
	var iron := B.mat("4f7f86", 0.55, 0.2)
	B.mesh_inst(g, B.round_cyl(0.2, 0.25, 0.4, 18), Vector3(0, 0.18, 0), iron)
	B.mesh_inst(g, B.round_cyl(0.06, 0.09, 2.8, 14), Vector3(0, 1.6, 0), iron)
	B.sphere(g, 0.11, Vector3(0, 1.0, 0), iron, Vector3(1, 0.6, 1), 16)
	B.mesh_inst(g, B.round_cyl(0.2, 0.1, 0.1, 18), Vector3(0, 3.02, 0), iron)
	B.mesh_inst(g, B.round_cyl(0.23, 0.16, 0.42, 18), Vector3(0, 3.28, 0), m.props.lamp_mat).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.mesh_inst(g, B.round_cyl(0.07, 0.31, 0.2, 18), Vector3(0, 3.57, 0), iron)
	B.sphere(g, 0.06, Vector3(0, 3.71, 0), B.mat("f3cf6a", 0.5), Vector3.ONE, 12)
	# a basket of flowers hanging from an arm
	B.cyl(g, 0.022, 0.022, 0.6, Vector3(0.28, 2.55, 0), iron, Vector3(0, 0, PI / 2.0), 8)
	B.cyl(g, 0.01, 0.01, 0.3, Vector3(0.55, 2.41, 0), iron, Vector3.ZERO, 6)
	B.sphere(g, 0.2, Vector3(0.55, 2.24, 0), B.mat("b98955", 0.9), Vector3(1, 0.7, 1), 16)
	Nature.roses(g, Vector3(0.55, 2.26, 0), 0.22, 14, 0.06, ["ff9fc4", "ffd84f", "fff6e8", "c9a4e8"])
	nb._lamp(g, Vector3(0, 3.0, 0), 9.0, 1.5)
	B.solid_cyl(g, 0.2, 3.0, Vector3(0, 1.5, 0))

## Arlo's soup cart, and somewhere to sit with a bowl.
func _cart(f: Dictionary) -> void:
	var g := Node3D.new()
	g.position = CART
	g.rotation.y = 2.35
	n.add_child(g)
	var wood := B.mat("d9a875", 0.75)
	var red := B.mat("e0705e", 0.75)
	B.mesh_inst(g, B.round_box(Vector3(2.3, 0.7, 1.05), 0.06), Vector3(0, 0.72, 0), red)
	B.mesh_inst(g, B.round_box(Vector3(2.5, 0.09, 1.25), 0.035), Vector3(0, 1.1, 0), wood)
	for k in range(4):
		B.mesh_inst(g, B.round_box(Vector3(0.46, 0.5, 0.04), 0.02), Vector3(-0.84 + k * 0.56, 0.72, 0.53), B.mat("f0957f", 0.75))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			B.cyl(g, 0.035, 0.035, 1.5, Vector3(sx * 1.12, 1.85, sz * 0.5), wood, Vector3.ZERO, 10)
		var w := Node3D.new()
		w.position = Vector3(sx * 1.24, 0.42, 0)
		g.add_child(w)
		var rim := TorusMesh.new()
		rim.inner_radius = 0.33
		rim.outer_radius = 0.42
		B.mesh_inst(w, rim, Vector3.ZERO, B.mat("f3cf7c", 0.7), Vector3(0, 0, PI / 2.0))
		for k in range(4):
			B.mesh_inst(w, B.round_box(Vector3(0.05, 0.72, 0.06), 0.02), Vector3.ZERO, B.mat("f3cf7c", 0.7), Vector3(k * PI / 4.0, 0, 0))
		B.sphere(w, 0.09, Vector3.ZERO, B.mat("fdf6e6", 0.6), Vector3.ONE, 14)
	for k in range(9):
		var mt := B.mat("e88a7a" if k % 2 == 0 else "fffaf0", 0.9)
		var x := -1.28 + k * 0.32
		for sz in [-1.0, 1.0]:
			B.mesh_inst(g, B.round_box(Vector3(0.324, 0.05, 0.86), 0.02), Vector3(x, 2.72, sz * 0.38), mt, Vector3(sz * 0.42, 0, 0))
			B.cyl(g, 0.16, 0.16, 0.035, Vector3(x, 2.53, sz * 0.77), mt, Vector3(PI / 2.0, 0, 0), 16)
	# the pot, bowls and a basket of rolls
	var pot := B.mat("5f7f9a", 0.35, 0.2)
	B.mesh_inst(g, B.round_cyl(0.33, 0.29, 0.42, 30), Vector3(-0.8, 1.34, 0.05), pot)
	B.cyl(g, 0.29, 0.29, 0.02, Vector3(-0.8, 1.545, 0.05), B.mat("e8a04a", 0.4), Vector3.ZERO, 26)
	B.cyl(g, 0.02, 0.02, 0.6, Vector3(-0.67, 1.72, 0.05), wood, Vector3(0, 0, -0.45), 8)
	for k in range(3):
		B.mesh_inst(g, B.round_cyl(0.15, 0.08, 0.09, 20), Vector3(-0.3, 1.2 + k * 0.055, 0.2), B.mat(["8fbfc8", "fdf6e6", "f3cf7c"][k], 0.3))
	for k in range(5):
		B.sphere(g, 0.10, Vector3(0.72 + 0.14 * (k % 3), 1.22 + 0.07 * (k / 3), -0.05 + 0.15 * (k % 2)), B.mat("dba05c", 0.8), Vector3(1, 0.75, 1), 14)
	var smoke := StandardMaterial3D.new()
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.albedo_color = Color(1, 1, 1, 0.22)
	for k in range(5):
		var s := B.sphere(g, 0.12, Vector3(-0.8, 1.7, 0.05), smoke, Vector3.ONE, 12)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		steam.append(s)
	B.solid(g, Vector3(2.6, 2.0, 1.25), Vector3(0, 1.0, 0))
	var back := Vector3(sin(2.35), 0, cos(2.35)) * -1.05 + Vector3(cos(2.35), 0, -sin(2.35)) * 0.2
	folk.append(person(n, "chef", CART + back, 2.35))
	var cook := folk.size() - 1
	nb._spot(f, CART, 2.9, "Arlo's soup cart", func(): shop = "soup"; m.hud.open("shop"), func(): return folk[cook]["node"].visible)
	for t in [Vector3(-9.0, 0, -1.6), Vector3(8.4, 0, 0.6), Vector3(7.6, 0, -8.2)]:
		_cafe_table(t)

func _cafe_table(at: Vector3) -> void:
	var g := Node3D.new()
	g.position = at
	n.add_child(g)
	var white := B.mat("fdf6e6", 0.7)
	B.mesh_inst(g, B.round_cyl(0.05, 0.05, 0.74, 14), Vector3(0, 0.37, 0), white)
	B.mesh_inst(g, B.round_cyl(0.15, 0.32, 0.08, 24), Vector3(0, 0.05, 0), white)
	B.mesh_inst(g, B.round_cyl(0.6, 0.6, 0.06, 34), Vector3(0, 0.76, 0), B.mat("8fc4b8", 0.7))
	B.cyl(g, 0.07, 0.055, 0.15, Vector3(0.05, 0.86, 0), B.mat("fbeed2", 0.35), Vector3.ZERO, 16)
	Nature.wild(g, Vector3(0.05, 0.9, 0), 0.06, 6, 0.24)
	for a in [0.6, 0.6 + PI]:
		var s := Vector3(sin(a), 0, cos(a)) * 0.98
		B.mesh_inst(g, B.round_cyl(0.25, 0.25, 0.09, 24), s + Vector3(0, 0.47, 0), B.mat("e88a7a", 0.9))
		for k in range(3):
			var q := k * TAU / 3.0
			B.cyl(g, 0.022, 0.028, 0.46, s + Vector3(sin(q) * 0.15, 0.22, cos(q) * 0.15), white, Vector3(cos(q) * -0.12, 0, sin(q) * 0.12), 8)
	B.solid_cyl(g, 0.65, 1.0, Vector3(0, 0.5, 0))

## Trees with seats round them, flower tubs, bunting across the street and a letterbox.
func _green(f: Dictionary) -> void:
	var kit: Dictionary = m.tree_kit
	var spots := []
	var wood := B.mat("d9a875", 0.75)
	for t in [[Vector3(-11.5, 0, 10.2), 0.62, 0.2], [Vector3(11.8, 0, 9.6), 0.66, 0.6], [Vector3(-9.6, 0, -19.5), 0.55, 0.45], [Vector3(9.8, 0, -19.8), 0.56, 0.8]]:
		var p: Vector3 = t[0]
		var s: float = t[1]
		spots.append([Transform3D(Basis(Vector3.UP, s * 9.0).scaled(Vector3.ONE * s), p), Color.WHITE])
		B.solid_cyl(n, 1.15, 2.4, p + Vector3(0, 1.2, 0))
		f["clear"].append(Rect2(p.x - 1.4, p.z - 1.4, 2.8, 2.8))
		for k in range(8):
			var a := k * TAU / 8.0
			B.mesh_inst(n, B.round_box(Vector3(0.84, 0.08, 0.42), 0.035), p + Vector3(sin(a) * 0.86, 0.48, cos(a) * 0.86), wood, Vector3(0, a, 0))
			B.cyl(n, 0.04, 0.05, 0.46, p + Vector3(sin(a + 0.39) * 0.95, 0.23, cos(a + 0.39) * 0.95), wood, Vector3.ZERO, 8)
	Nature.scatter(n, kit["trunk"], spots, kit["bark"], true)
	var crown := Nature.scatter(n, kit["canopy"], spots, kit["leaves"], true)
	leaves = [[crown.multimesh, [0.2, 0.6, 0.45, 0.8], "tree"]]
	for a in [0.28, -0.28, 1.0, -1.0, 1.82, -1.82]:
		var p := SQ + Vector3(sin(a), 0, cos(a)) * (SQ_R - 0.8)
		B.mesh_inst(n, B.round_cyl(0.5, 0.42, 0.5, 26), p + Vector3(0, 0.25, 0), B.mat("b98955", 0.8))
		for y in [0.12, 0.4]:
			B.cyl(n, 0.51, 0.49, 0.06, p + Vector3(0, y, 0), B.mat("7d8f98", 0.4, 0.4), Vector3.ZERO, 26)
		B.cyl(n, 0.44, 0.44, 0.02, p + Vector3(0, 0.495, 0), B.mat("7a5640", 0.95), Vector3.ZERO, 24)
		Nature.wild(n, p + Vector3(0, 0.48, 0), 0.4, 22, 0.42, "tulip" if absf(a) < 0.5 else "round")
		B.solid_cyl(n, 0.5, 1.0, p + Vector3(0, 0.5, 0))
	for z in [14.0, 22.0]:
		nb._bunting(n, Vector3(-2.9, 3.0, z), Vector3(2.9, 3.0, z), 0.5)
	for pair in [[0.55, 1.5], [-0.55, -1.5], [1.5, 2.6], [-1.5, -2.6]]:
		nb._bunting(n, SQ + Vector3(sin(pair[0]), 0, cos(pair[0])) * (SQ_R - 0.7) + Vector3(0, 3.0, 0), SQ + Vector3(sin(pair[1]), 0, cos(pair[1])) * (SQ_R - 0.7) + Vector3(0, 3.0, 0), 0.9)
	# the letterbox
	var lb := Vector3(3.6, 0, 9.0)
	var red := B.mat("d9584a", 0.45)
	B.mesh_inst(n, B.round_cyl(0.33, 0.33, 1.3, 26), lb + Vector3(0, 0.68, 0), red)
	B.mesh_inst(n, B.round_cyl(0.38, 0.38, 0.12, 26), lb + Vector3(0, 0.08, 0), B.mat("5a4a4a", 0.7))
	B.sphere(n, 0.35, lb + Vector3(0, 1.34, 0), red, Vector3(1.06, 0.5, 1.06), 26)
	B.mesh_inst(n, B.round_box(Vector3(0.34, 0.06, 0.05), 0.02), lb + Vector3(0, 1.12, 0.32), B.mat("3a2a2a", 0.9))
	B.mesh_inst(n, B.round_box(Vector3(0.28, 0.2, 0.03), 0.02), lb + Vector3(0, 0.88, 0.325), B.mat("fdf6e6", 0.8))
	B.solid_cyl(n, 0.36, 1.6, lb + Vector3(0, 0.8, 0))
	f["clear"].append(Rect2(lb.x - 0.7, lb.z - 0.7, 1.4, 1.4))

# ------------------------------------------------------------------ people
func person(parent: Node3D, id: String, at: Vector3, turn: float) -> Dictionary:
	var p := Node3D.new()
	p.position = at
	p.rotation.y = turn
	parent.add_child(p)
	var parts := Folk.make(p, id)
	Folk.wrap_up(parts)
	return {"id": id, "node": p, "parts": parts, "turn": turn, "hello": 0, "wave": 0.0, "bub": Folk.bubble(p, 2.52 if id == "chef" else 2.29)}

const HELLO := {"school": ["Ah! Just in time for a question.", "Good day to you!", "Mind the hopscotch!"], "chef": ["Soup! Hot soup!", "You look hungry. Sit!", "Taste this. No, taste it!"]}

## Every frame you're in the village, indoors or out.
func tick(delta: float) -> void:
	var t := G.ticks() / 1000.0
	for b in bounce:
		b[0].light_energy = b[1] * float(m.day_f) * {"sun": 1.0, "snow": 0.2}.get(G.weather, 0.5)
		b[0].visible = not m.indoors and b[0].light_energy > 0.02
	if m.indoors:
		if m.room is ShopScript:
			m.room.tick(delta)
		return
	fest.tick(delta)
	for h in folk:
		var hours := [8.0, 17.0] if h["id"] == "school" else [float(G.TOWN["soup"]["open"]), float(G.TOWN["soup"]["close"])]
		var on: bool = not gone(h["id"]) and G.time >= hours[0] * 60.0 and G.time < hours[1] * 60.0
		(h["node"] as Node3D).visible = on
		if on and delta > 0.0:
			var said: Array = HELLO[h["id"]]
			nb.tick_person(h, delta, said[G.day % said.size()])
	for i in range(hands.size()):
		(hands[i] as Node3D).rotation.z = -(fmod(G.time / 60.0, 12.0) / 12.0 if i % 2 == 0 else fmod(G.time, 60.0) / 60.0) * TAU
	ring = maxf(0.0, ring - delta)
	bell.rotation.x = sin(ring * 9.0) * 0.5 * minf(1.0, ring)
	var asked := "Question\nof the day" if not G.town_today()["quiz"] else "Well done,\neveryone!"
	if slate.text != asked:
		slate.text = asked
	var hot: bool = folk[1]["node"].visible
	for k in range(steam.size()):
		var q := fmod(t * 0.35 + k / 5.0, 1.0)
		var s: Node3D = steam[k]
		s.visible = hot
		s.position = Vector3(-0.8 + sin(t * 1.3 + k * 2.0) * 0.07 * q, 1.6 + q * 0.8, 0.05)
		s.scale = Vector3.ONE * sin(q * PI) * (0.6 + q)
	_play_fountain(t, delta)

func _play_fountain(t: float, delta: float) -> void:
	splash = maxf(0.0, splash - delta)
	var ice := G.season() == 3
	drops.visible = not ice
	(water.material_override as StandardMaterial3D).albedo_color = Color("dff0f6") if ice else Color("7fcbd8")
	if ice:
		return
	var mm := drops.multimesh
	for i in range(mm.instance_count):
		# half spill from the top bowl to the middle one, half from there to the pool
		var low := i % 2 == 0
		var a := (i / 2) * TAU / (mm.instance_count / 2.0) * (5.0 if low else 3.0)
		var q := fmod(t * (1.35 if low else 1.6) + i * 0.377, 1.0)
		var r := (1.10 + 0.42 * q) if low else (0.56 + 0.26 * q)
		var y := (1.98 - 1.32 * q * q) if low else (2.74 - 0.76 * q * q)
		var s := 1.0 + splash * 0.5
		mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s * (0.8 + q), s)), Vector3(sin(a) * r, y, cos(a) * r)))
