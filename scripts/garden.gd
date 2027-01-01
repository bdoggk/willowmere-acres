class_name Garden
extends Node3D
## The garden: whatever you've put out on the farm (G.garden). plot.gd moves the pieces about,
## ornaments.gd draws them. Each piece is melted into a few meshes, so a full garden stays light.

const LIGHTS := 8                # lamps that shine at once, the nearest ones
const NEAR := 42.0               # pieces further off than this hold still

var m: Node
var plot: Plot
var maker := Ornaments.new()
var nodes: Array = []            # the pieces, in the order of G.garden
var made := {}
var melted := {}                 # "id|colour" -> [[mesh, material], …]
const BED := 1000000
var beds: Array = []             # the grass first, then each kind of wild flower
var mown := {}                   # tufts pressed flat: bed and number -> how they stood
var tufts := {}                  # 2 m squares -> which tufts grow there, and where
var mown_for := ""
var look_t := 0.0

func _init(main: Node) -> void:
	m = main
	plot = Plot.new(self)
	add_child(plot)

func stand(it: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, int(it["t"]) * PI / 4.0), Vector3(it["x"], 0, it["z"]))

## Builds one piece, with something solid to bump into unless it's only in your arms.
func piece(it: Dictionary, solid: bool = true) -> Node3D:
	var d := G.furniture(it["id"])
	var n := maker.make(it["id"], d["cols"][int(it["c"])]["cols"])
	n.set_meta("glows", maker.glows)
	n.set_meta("ticking", maker.ticking)
	_melt(n, "%s|%d" % [it["id"], int(it["c"])])
	var h := float(d["tall"])
	if solid and h > 0.0:
		var parts: Array = d.get("solids", [[0, 0, float(d["size"][0]) - 0.04, float(d["size"][1]) - 0.04]])
		for q in parts:
			B.solid(n, Vector3(q[2], h, q[3]), Vector3(q[0], h * 0.5, q[1])).set_meta("garden", true)
	return n

## Melts everything that holds still into one mesh for each material.
func _melt(n: Node3D, key: String) -> void:
	var still := []
	for c in n.get_children():
		if c is MeshInstance3D and not c.has_meta("live") and not c.is_in_group("bloom"):
			still.append(c)
		elif c is Node3D and not c.has_meta("live") and c.get_child_count() > 0:
			for q in c.get_children():
				if q is MeshInstance3D and not q.has_meta("live"):
					still.append(q)
	if not melted.has(key):
		var by := {}
		for c in still:
			var mi: MeshInstance3D = c
			var mt := mi.material_override
			var tag := [mt, mi.cast_shadow]
			if not by.has(tag):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				by[tag] = st
			var tf: Transform3D = mi.transform if mi.get_parent() == n else (mi.get_parent() as Node3D).transform * mi.transform
			(by[tag] as SurfaceTool).append_from(mi.mesh, 0, tf)
		var list := []
		for tag in by:
			list.append([(by[tag] as SurfaceTool).commit(), tag[0], tag[1]])
		melted[key] = list
	for c in still:
		(c as Node).get_parent().remove_child(c)
		(c as Node).free()
	for q in melted[key]:
		var mi := MeshInstance3D.new()
		mi.mesh = q[0]
		mi.material_override = q[1]
		mi.cast_shadow = q[2]
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		n.add_child(mi)

## Puts out whatever G.garden says, building only what has changed.
func furnish() -> void:
	var left := made
	made = {}
	nodes = []
	var flat := 0
	for it in G.garden:
		var key := "%s|%d" % [it["id"], int(it["c"])]
		while made.has(key):
			key += "+"
		var n: Node3D
		if left.has(key):
			n = left[key]
			left.erase(key)
		else:
			n = piece(it)
			add_child(n)
		made[key] = n
		nodes.append(n)
		n.transform = stand(it)
		if Arrange.kind(it) == "rug":
			n.position.y = 0.012 + 0.004 * (flat % 6)
			flat += 1
	for k in left:
		left[k].queue_free()
	_mow()
	look_t = 0.0

## Grass and wild flowers lie down under the pieces, and stand up again when they've gone.
func _mow() -> void:
	var now := str(G.garden.map(func(x): return [x["id"], x["x"], x["z"], x["t"]]))
	if now == mown_for or m.grass_inst == null:
		return
	mown_for = now
	if tufts.is_empty() and not G.garden.is_empty():
		beds = [m.grass_inst.multimesh]
		for f in m.flower_inst.get_children():
			beds.append(f.multimesh)
		var pts: Array = [m.grass_pts] + m.flower_pts
		for b in range(beds.size()):
			for i in range(pts[b].size()):
				var p: Vector3 = pts[b][i]
				var k := Vector2i(floori(p.x / 2.0), floori(p.z / 2.0))
				if not tufts.has(k):
					tufts[k] = []
				tufts[k].append([b * BED + i, Vector2(p.x, p.z)])
	var flat := {}
	for it in G.garden:
		var c := Vector2(it["x"], it["z"])
		var h := Arrange.half(it) + Vector2(0.12, 0.12)
		var a := Arrange.axes(int(it["t"]))
		var s := Arrange.span(it) + Vector2(0.2, 0.2)
		for i in range(floori((c.x - s.x) / 2.0), floori((c.x + s.x) / 2.0) + 1):
			for j in range(floori((c.y - s.y) / 2.0), floori((c.y + s.y) / 2.0) + 1):
				for q in tufts.get(Vector2i(i, j), []):
					var d: Vector2 = q[1] - c
					if absf(d.dot(a[0])) < h.x and absf(d.dot(a[1])) < h.y:
						flat[q[0]] = true
	for q in mown.keys():
		if not flat.has(q):
			Lean.move(beds[q / BED], q % BED, mown[q])
			mown.erase(q)
	for q in flat:
		if not mown.has(q):
			var t: Transform3D = beds[q / BED].get_instance_transform(q % BED)
			mown[q] = t
			Lean.move(beds[q / BED], q % BED, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), t.origin))

## What you can do with the pieces near you.
func offers(pp: Vector3) -> Array:
	var list := []
	for i in range(mini(nodes.size(), G.garden.size())):
		var it: Dictionary = G.garden[i]
		var n: Node3D = nodes[i]
		if absf(n.position.x - pp.x) > 4.0 or absf(n.position.z - pp.z) > 4.0:
			continue
		var d := G.furniture(it["id"])
		if d.has("use"):
			list.append([n.position, maxf(1.6, float(d["size"][0]) * 0.5 + 0.95), {"label": d["use"]["label"], "act": func(): enjoy(it["id"], n), "soft": true}])
	return list

func enjoy(id: String, n: Node3D) -> void:
	var u: Dictionary = G.furniture(id)["use"]
	n.set_meta("go", 6.0)
	if u.has("wish"):
		if G.money >= float(G.GARDEN["wish_price"]):
			m.sfx.play("splash_1")
		G.wish()
		return
	if u.has("clock"):
		var h := int(G.time / 60.0) % 24
		if m.day_f < 0.25 or G.weather in ["rain", "snow"]:
			G.say("No sun, no shadow. The sundial shrugs.")
		else:
			G.say("The shadow points to %s." % ("about %d in the %s" % [(h + 11) % 12 + 1, "morning" if h < 12 else ("afternoon" if h < 17 else "evening")] if h != 12 else "noon"))
		return
	if u.has("sound"):
		m.sfx.play(u["sound"])
	G.enjoy(id)

func _process(delta: float) -> void:
	if nodes.is_empty() or m.indoors or m.neighbours.here != "":
		return
	var t := G.ticks() / 1000.0
	var dark := 1.0 - float(m.day_f)
	maker.lit.emission_energy_multiplier = 0.25 + 3.0 * dark
	var eye: Vector3 = m.player.global_position if m.started else m.rig.global_position
	look_t -= delta
	if look_t <= 0.0:
		look_t = 0.5
		_nearest_lights(eye, dark)
	for n in nodes:
		if n.position.distance_squared_to(eye) > NEAR * NEAR:
			continue
		var go := float(n.get_meta("go", 0.0))
		if go > 0.0:
			go = maxf(0.0, go - delta)
			n.set_meta("go", go)
		for q in n.get_meta("ticking"):
			var p: Node3D = q[0]
			var k: float = q[2]
			match String(q[1]):
				"spin":
					p.rotation.z = -t * k * (1.6 if G.weather in ["rain", "snow"] else 1.0)
				"twirl":
					p.rotation.y = t * k * (1.0 + 1.5 * minf(1.0, go))
				"bob":
					p.position.y = 0.09 * sin(t * (1.8 + 1.4 * minf(1.0, go)) + k)
				"sway":
					p.rotation.x = sin(t * 1.7) * (0.03 + 0.22 * minf(1.0, go))
				"swing":
					p.rotation.x = sin(t * 2.5) * (0.04 + 0.5 * minf(1.0, go))
				"flame":
					p.scale = Vector3(1.0 + 0.07 * sin(t * 9.0), 1.0 + 0.14 * sin(t * 11.3) + 0.06 * sin(t * 17.0), 1.0 + 0.07 * cos(t * 8.0))
					p.visible = dark > 0.12 or go > 0.0
				"drop":
					# up from the top and down into the bowls
					var f := fposmod(t * 0.85 + k * 0.1618, 1.0)
					var a := k * 2.39996
					var top: bool = int(k) % 3 == 0
					var r0 := 0.08 if top else 0.56
					var r1 := 0.42 if top else 0.95
					var y0 := 1.42 if top else 1.0
					var y1 := 1.03 if top else 0.34
					var r := lerpf(r0, r1, f)
					p.position = Vector3(cos(a) * r, lerpf(y0, y1, f * f) + (0.5 if top else 0.18) * f * (1.0 - f) * 2.0, sin(a) * r)
				"bird":
					var w := fposmod(t * 0.35 + k, 3.0)
					p.rotation.x = 0.5 * maxf(0.0, sin(w * TAU * 2.0)) if w < 1.0 else 0.0
					p.visible = dark < 0.6 and G.weather != "rain"
				"frog":
					var w := fposmod(t * 0.28 + k, 1.0)
					p.scale = Vector3(1.0 + 0.03 * sin(t * 3.0), 1.0 + 0.05 * sin(t * 3.0), 1.0)
					p.position.y = 0.11 + (sin(w * 10.0 * PI) * 0.05 if w < 0.1 else 0.0)

func _nearest_lights(eye: Vector3, dark: float) -> void:
	var list := []
	for n in nodes:
		for l in n.get_meta("glows"):
			list.append([n.position.distance_squared_to(eye), l, n])
	list.sort_custom(func(x, y): return x[0] < y[0])
	for i in range(list.size()):
		var l: OmniLight3D = list[i][1][0]
		var on: bool = i < LIGHTS and dark > 0.12 and list[i][0] < 60.0 * 60.0
		l.visible = on
		l.light_energy = float(list[i][1][1]) * dark

func depart() -> void:
	plot.stop()
