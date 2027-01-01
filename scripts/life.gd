extends Node3D
## The living valley: villagers who walk in to Rosa's stand, ducks on the pond,
## butterflies, songbirds, rabbits and fireflies, and wild things to forage.

const POND := Vector3(70, 0, 57)
const POND_R := 15.0
const MARKET := Vector3(28, 0, -27)
const WALK := 1.08                       # villager walking speed, metres per game minute
const STAY := 50.0                       # game minutes spent at the stand
const ROAD_Z := -16.5
# where each visitor stands while at the stand (Rosa is behind the counter)
const STAND_SPOTS := [Vector3(24.3, 0, -22.6), Vector3(31.9, 0, -22.9), Vector3(25.2, 0, -20.6), Vector3(31.2, 0, -20.8), Vector3(33.6, 0, -24.2)]
const FORAGE_SLOTS := 9

var m: Node3D
var villagers: Array = []     # {id, node, parts, path, t0, label, entry, wave}
var forage_nodes: Array = []
var forage_entries: Array = []
var ducks: Array = []
var butterflies: Array = []
var birds: Array = []         # flocks: {spot, nodes, state, t, away}
var rabbits: Array = []
var fly_mm: MultiMesh
var fly_inst: MultiMeshInstance3D
var fly_seeds: Array = []
var rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Life"

func build() -> void:
	rng.seed = 2024
	_plan_forage_spots()
	if G.forage.is_empty():
		G.spawn_forage()
	_build_villagers()
	_build_ducks()
	_build_butterflies()
	_build_birds()
	_build_rabbits()
	_build_fireflies()
	for i in range(FORAGE_SLOTS):
		var n := Node3D.new()
		add_child(n)
		forage_nodes.append(n)
	refresh_forage()

## The interactables this adds to main's list (positions and labels follow the world).
func register(list: Array) -> void:
	for i in range(FORAGE_SLOTS):
		var idx := i
		var e := {"pos": Vector3(0, -50, 0), "r": 2.0, "label": "Forage", "act": func(): G.pick_forage(idx), "cond": func(): return idx < G.forage.size()}
		forage_entries.append(e)
		list.append(e)
	for vi in range(villagers.size()):
		var v: Dictionary = villagers[vi]
		var e := {"pos": Vector3(0, -50, 0), "r": 2.4, "label": "Talk to %s" % G.CUSTOMERS[v["id"]]["name"]}
		# look the villager up by index: a closure holding the dictionary would make a reference cycle
		e["act"] = func(): _talk(villagers[vi])
		e["cond"] = func(): return (villagers[vi]["node"] as Node3D).visible
		v["entry"] = e
		list.append(e)
	refresh_forage()

func _talk(v: Dictionary) -> void:
	m.hud.villager_id = String(v["id"])
	m.hud.open("villager")
	v["wave"] = 1.6
	v["parts"]["talk"] = 2.6
	m.sfx.speak(String(v["id"]), 1.5)
	v["parts"]["joy"] = 1.4
	G.treat(String(v["id"]))
	v["hello"] = G.day

## What they call out when they first see you each day.
func _greeting(k: int) -> String:
	if G.party_on():
		var id: String = villagers[posmod(k - G.day, villagers.size())]["id"]
		if id == G.birthday():
			return String(G.BDAYS["people"][id]["party"])
		return ["Happy birthday to you!", "It's your party!", "Many happy returns!"][k % 3] if G.birthday() == "you" else ["Isn't it a lovely party?", "Save me some cake!", "Have you brought a present?"][k % 3]
	if G.is_event_day():
		return String(G.event()["hello"][k % 3])
	if G.is_fest_day():
		return ["Off to the festival!", "See you in the square!", "Save me a dance!"][k % 3]
	if G.is_fair_day():
		return ["Happy fair day!", "Isn't this fun?", "Try the pie!"][k % 3]
	if G.weather == "rain":
		return ["Lovely weather for ducks!", "Mind the puddles!", "Good for the crops!"][k % 3]
	if G.weather == "snow" or G.season() == 3:
		return ["Brr! Hello there!", "Wrap up warm!", "Snowy old day!"][k % 3]
	if G.time < 720:
		return ["Good morning!", "Morning, farmer!", "Hello there!"][k % 3]
	return ["Good afternoon!", "Hello, farmer!", "Lovely day!"][k % 3] if G.time < 1080 else ["Good evening!", "Evening, farmer!", "What a sunset!"][k % 3]

## Is someone talking already? At a party they take turns.
func _chatter() -> bool:
	return m.party.singing() or villagers.any(func(v): return float(v["bub"]["t"]) > 1.2)

## Two friends waiting at the stand turn to each other and natter.
func _neighbour(v: Dictionary) -> Variant:
	for o in villagers:
		if o != v and (o["node"] as Node3D).visible and o.get("still", false):
			return o
	return null

# ------------------------------------------------------------------ foraging
func _plan_forage_spots() -> void:
	var spots := []
	var ww: Node3D = m.woodwork
	var tries := 0
	while spots.size() < 170 and tries < 6000:
		tries += 1
		var x: float
		var z: float
		var r := rng.randf()
		if r < 0.4:
			# under and around the woodlot trees
			var wl: Rect2 = ww.WOODLOT.grow(5.0)
			x = rng.randf_range(wl.position.x, wl.end.x)
			z = rng.randf_range(wl.position.y, wl.end.y)
		elif r < 0.6:
			# the banks of the pond
			var a := rng.randf() * TAU
			var d := rng.randf_range(POND_R + 4.5, POND_R + 11.0)
			x = POND.x + cos(a) * d
			z = POND.z + sin(a) * d
		else:
			x = rng.randf_range(-92, 92)
			z = rng.randf_range(-92, 92)
		if absf(x) > 93 or absf(z) > 93 or m._blocked(x, z, 1.5):
			continue
		var near_tree := false
		for tp in ww.pts:
			var p: Vector3 = tp[0]
			if Vector2(p.x - x, p.z - z).length() < 1.6:
				near_tree = true
				break
		if not near_tree:
			spots.append(Vector2(x, z))
	G.forage_spots = spots

func refresh_forage() -> void:
	for i in range(FORAGE_SLOTS):
		var n: Node3D = forage_nodes[i]
		for c in n.get_children():
			n.remove_child(c)   # at once, so the new glow keeps its name
			c.queue_free()
		if i < G.forage.size():
			var f: Dictionary = G.forage[i]
			n.visible = true
			n.position = Vector3(float(f["x"]), 0, float(f["z"]))
			n.rotation.y = float(f["x"]) * 1.7
			_build_find(n, String(f["k"]))
			_add_glint(n)
			if i < forage_entries.size():
				forage_entries[i]["pos"] = n.position
				forage_entries[i]["label"] = _find_label(String(f["k"]))
		else:
			n.visible = false

var glint_mat: StandardMaterial3D

## A soft twinkle floating over each find, so they can be spotted in the long grass.
func _add_glint(n: Node3D) -> void:
	if glint_mat == null:
		glint_mat = StandardMaterial3D.new()
		glint_mat.albedo_color = Color(1.0, 0.95, 0.7, 0.85)
		glint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glint_mat.emission_enabled = true
		glint_mat.emission = Color("fff0b0")
		glint_mat.emission_energy_multiplier = 2.0
		glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		# a soft round glow with a bright centre, not a flat square
		var tex := GradientTexture2D.new()
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(0.5, 0.0)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(1, 1, 1, 0))
		gr.add_point(0.25, Color(1, 0.95, 0.75, 0.55))
		tex.gradient = gr
		glint_mat.albedo_texture = tex
		glint_mat.emission_texture = tex
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.2, 0.2)
	g.mesh = q
	g.material_override = glint_mat
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.name = "Glint"
	g.position = Vector3(0, 0.75, 0)
	n.add_child(g)

func _update_glints() -> void:
	var t := G.ticks() / 1000.0
	for i in range(forage_nodes.size()):
		var n: Node3D = forage_nodes[i]
		if not n.visible:
			continue
		var g := n.get_node_or_null("Glint") as Node3D
		if g:
			var pulse := 0.6 + 0.4 * sin(t * 2.5 + i * 1.3)
			g.position.y = 0.75 + sin(t * 1.6 + i) * 0.06
			g.scale = Vector3.ONE * pulse

func _find_label(k: String) -> String:
	match k:
		"mushroom":
			return "Pick wild mushrooms"
		"blackberry":
			return "Pick blackberries"
		"holly":
			return "Cut holly sprigs"
	return "Pick up the fallen branch"

## The j-th of n spots spread over the outside of a wild bush.
func _on_bush(j: int, n: int) -> Vector3:
	var y := 0.92 - 1.1 * (j + 0.5) / n
	var a := j * 2.39996
	var q := sqrt(1.0 - y * y)
	return Vector3(cos(a) * q * 0.45, 0.29 + y * 0.33, sin(a) * q * 0.4)

func _build_find(n: Node3D, k: String) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = int(n.position.x * 31.0 + n.position.z * 17.0)
	match k:
		"mushroom":
			# a family of plump toadstools, spotted caps over round cream stalks
			var hexes := ["d9705a", "e8a35c", "c98f5c"]
			var cap := B.mat(hexes[r.randi() % 3], 0.6)
			var stem := B.mat("fdf3dc", 0.85)
			for j in range(5):
				var a := j * 2.4 + r.randf() * 0.5
				var q := 0.0 if j == 0 else r.randf_range(0.16, 0.26)
				var h := 0.24 if j == 0 else r.randf_range(0.09, 0.16)
				var cr := 0.15 if j == 0 else r.randf_range(0.07, 0.1)
				var t := Node3D.new()
				t.position = Vector3(cos(a) * q, 0, sin(a) * q)
				t.rotation = Vector3(sin(a) * q, 0, -cos(a) * q)
				n.add_child(t)
				B.mesh_inst(t, B.round_cyl(cr * 0.36, cr * 0.5, h + 0.03, 18), Vector3(0, h * 0.5, 0), stem)
				B.sphere(t, cr, Vector3(0, h, 0), cap, Vector3(1, 0.72, 1), 26)
				B.cyl(t, cr * 0.94, cr * 0.7, cr * 0.3, Vector3(0, h - cr * 0.16, 0), stem, Vector3.ZERO, 24)
				for d in range(6):
					var da := d * TAU / 5.0 + j
					var lift := 1.45 if d == 5 else 0.62
					var dir := Vector3(cos(da) * cos(lift), sin(lift), sin(da) * cos(lift))
					B.sphere(t, cr * 0.17, Vector3(0, h, 0) + dir * cr * Vector3(0.97, 0.7, 0.97), stem, Vector3(1, 0.6, 1), 10)
		"blackberry":
			# a leafy ball of a bush dotted with fat berries and a few white flowers
			var leaf := Nature.puff_mat("puffleaf_a", 0.0, 0.8)
			leaf.set_shader_parameter("tint", Color("5f9a48"))
			B.mesh_inst(n, Nature.shrub_mesh(), Vector3.ZERO, leaf, Vector3(0, r.randf() * TAU, 0)).scale = Vector3(0.78, 0.8, 0.78)
			var ripe := B.mat("4a2a5e", 0.3)
			var red := B.mat("d8506a", 0.35)
			for j in range(16):
				var bp := _on_bush(j, 16)
				if j % 5 == 4:
					Nature.roses(n, bp, 0.01, 1, 0.05, ["fff6f8"])
					continue
				for d in range(7):
					var da := d * 2.4
					B.sphere(n, 0.029, bp + Vector3(cos(da) * 0.027, 0.03 - d * 0.01, sin(da) * 0.027), red if j % 4 == 1 else ripe, Vector3.ONE, 9)
		"holly":
			var leafy := Nature.puff_mat("puffleaf_a", 0.0, 0.8)
			leafy.set_shader_parameter("tint", Color("3f8a58"))
			B.mesh_inst(n, Nature.shrub_mesh(), Vector3.ZERO, leafy, Vector3(0, r.randf() * TAU, 0)).scale = Vector3(0.7, 0.85, 0.7)
			for j in range(11):
				var bp := _on_bush(j, 11)
				for d in range(3):
					B.sphere(n, 0.038, bp + Vector3(cos(d * 2.1) * 0.032, 0.02 * (d % 2), sin(d * 2.1) * 0.032), B.mat("e8453c", 0.3), Vector3.ONE, 12)
		_:
			# a chunky fallen branch: pale cut end, two stubs and a sprig still in leaf
			var bark := B.mat("a8764e", 0.9)
			var pale := B.mat("f0d2a0", 0.85)
			var br := Node3D.new()
			br.position.y = 0.075
			n.add_child(br)
			B.mesh_inst(br, B.round_cyl(0.06, 0.085, 1.3, 18), Vector3.ZERO, bark, Vector3(0, 0, PI / 2.0))
			B.cyl(br, 0.068, 0.068, 0.02, Vector3(0.65, 0, 0), pale, Vector3(0, 0, PI / 2.0), 18)
			B.cyl(br, 0.042, 0.042, 0.022, Vector3(0.654, 0, 0), B.mat("d9a870", 0.85), Vector3(0, 0, PI / 2.0), 16)
			B.mesh_inst(br, B.round_cyl(0.028, 0.042, 0.42, 14), Vector3(0.2, 0.08, 0.16), bark, Vector3(1.1, 0, -0.5))
			B.mesh_inst(br, B.round_cyl(0.024, 0.036, 0.34, 14), Vector3(-0.3, 0.09, -0.1), bark, Vector3(-0.9, 0, 0.6))
			for j in range(6):
				B.sphere(br, 0.06, Vector3(0.12 - j * 0.02, 0.17 + 0.03 * (j % 3), 0.32 + 0.035 * (j - 3)), B.mat("8cc05c" if j % 2 else "6fa84a", 0.85), Vector3(1.0, 0.35, 0.6), 12).rotation = Vector3(j * 0.5, j * 1.1, 0.4)

# ------------------------------------------------------------------ villagers
func _build_villagers() -> void:
	var k := 0
	for id in G.CUSTOMERS:
		var c: Dictionary = G.CUSTOMERS[id]
		if not c.has("visit"):
			continue
		var holder := Node3D.new()
		add_child(holder)
		var parts: Dictionary = Folk.make(holder, id)
		Folk.give(parts)
		Folk.wrap_up(parts)
		var lbl := Label3D.new()
		lbl.font = B.font("Fredoka", 600)
		lbl.text = String(c["name"])
		lbl.font_size = 40
		lbl.pixel_size = 0.004
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.outline_size = 7
		lbl.outline_modulate = Color(0.12, 0.09, 0.06, 0.9)
		lbl.modulate = Color("f3ead6")
		# writes depth, so depth of field doesn't smear it into the distant sky behind
		lbl.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		lbl.position = Vector3(0, 2.18 if id == "chef" else 1.95, 0)
		lbl.visible = false
		holder.add_child(lbl)
		# some come along the road from the east, others from the west
		var from_x := 102.0 if k % 2 == 0 else -102.0
		var spot: Vector3 = STAND_SPOTS[k % STAND_SPOTS.size()]
		var path := [Vector3(from_x, 0, ROAD_Z), Vector3(spot.x + (4.0 if from_x > 0 else -4.0), 0, ROAD_Z), spot]
		holder.visible = false
		villagers.append({"id": id, "node": holder, "parts": parts, "path": path, "t0": float(c["visit"]) * 60.0, "label": lbl, "entry": {}, "wave": 0.0, "phase": 0.0, "hello": -1, "bub": Folk.bubble(holder, 2.52 if id == "chef" else 2.29)})
		k += 1

## Round by the east lane to the bank of the pond, a place each.
func _to_pond(k: int) -> Array:
	var a := 0.55 + k * 0.24
	return [Vector3(102.0, 0, ROAD_Z), Vector3(92.0, 0, 6.0), Vector3(88.0, 0, 34.0), POND + Vector3(sin(a), 0, -cos(a)) * (POND_R + 3.6 + 0.9 * (k % 2))]

func _path_len(path: Array) -> float:
	var l := 0.0
	for i in range(path.size() - 1):
		l += (path[i] as Vector3).distance_to(path[i + 1])
	return l

func _along(path: Array, d: float) -> Array:
	# position and heading at distance d along a polyline
	for i in range(path.size() - 1):
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var l := a.distance_to(b)
		if d <= l or i == path.size() - 2:
			var t := clampf(d / maxf(l, 0.001), 0.0, 1.0)
			return [a.lerp(b, t), b - a]
		d -= l
	return [path[-1], Vector3.FORWARD]

func _update_villagers(delta: float) -> void:
	var pp: Vector3 = m.player.global_position
	for v in villagers:
		var node: Node3D = v["node"]
		var parts: Dictionary = v["parts"]
		var path: Array = v["path"]
		var focus := MARKET
		if G.is_event_day() and G.event()["key"] == "fireworks":
			path = _to_pond(villagers.find(v))
			focus = POND
		var bash := G.birthday() != ""
		if bash:
			path = m.party.way(v["id"], path[0].x, ROAD_Z)
			focus = m.party.SPOT
		var L := _path_len(path)
		var walk_min := L / WALK
		# on fair days the whole valley comes early and stays through the afternoon
		var fair_day := G.is_fair_day()
		var stay := 420.0 if fair_day else STAY
		var t := G.time - (570.0 + villagers.find(v) * 9.0 if fair_day else float(v["t0"]))
		if G.is_event_day():
			# they set off so as to be there when it opens, and stay till the end
			var e := G.event()
			stay = (minf(float(e["close"]), 24.0) - float(e["open"])) * 60.0 - 20.0
			t = G.time - (float(e["open"]) * 60.0 - walk_min + villagers.find(v) * 9.0)
		elif bash:
			# round the table by the time the party starts, until it's over
			stay = (float(G.BDAYS["close"]) - float(G.BDAYS["open"])) * 60.0 - 8.0
			t = G.time - (float(G.BDAYS["open"]) * 60.0 - walk_min - 8.0 + villagers.find(v) * 3.0)
		Folk.party_hat(parts, G.party_on())
		var total := walk_min * 2.0 + stay
		if t < 0.0 or t > total or not m.started or G.fest_open() or G.visitor() == v["id"]:
			node.visible = false
			v["still"] = false
			continue
		if not node.visible:
			Folk.dress_for(parts, G.weather == "rain", G.season() == 3)
		node.visible = true
		var pos: Vector3
		var dir: Vector3
		var moving := true
		if t < walk_min:
			var r := _along(path, t * WALK)
			pos = r[0]
			dir = r[1]
		elif t < walk_min + stay:
			pos = path[-1]
			moving = false
			# face whoever is nearby, or the stand
			var pal: Variant = _neighbour(v)
			dir = (pp - pos) if pos.distance_to(pp) < 5.0 else (focus - pos)
			if pal != null and pos.distance_to(pp) >= 5.0:
				# half turned to the stand, half to each other; one speaks, then the other
				dir = (pal["node"].position - pos).normalized() + (focus - pos).normalized() * 0.6
				var turn := int(G.time / 4.0) % 2 == villagers.find(v) % 2
				if turn and float(parts["talk"]) <= 0.0:
					parts["talk"] = 1.2
				elif not turn and int(G.time) % 9 == villagers.find(v):
					parts["joy"] = 0.9
		else:
			var back := path.duplicate()
			back.reverse()
			var r2 := _along(back, (t - walk_min - stay) * WALK)
			pos = r2[0]
			dir = r2[1]
		node.position = pos
		dir.y = 0
		if dir.length() > 0.01:
			node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), clampf(delta * 6.0, 0.0, 1.0))
		var ph := float(v["phase"])
		if moving:
			ph += delta * 6.5
		else:
			ph = lerpf(ph, round(ph / PI) * PI, clampf(delta * 6.0, 0.0, 1.0))
		v["phase"] = ph
		v["still"] = not moving
		# the first time you come near each day they beam, wave and call out
		if m.started and int(v["hello"]) != G.day and pos.distance_to(pp) < 7.0 and not m.indoors and not (bash and _chatter()):
			v["hello"] = G.day
			v["wave"] = 2.2
			parts["joy"] = 1.6
			parts["talk"] = 1.6
			m.sfx.speak(String(v["id"]), 1.2, node.global_position + Vector3(0, 1.5, 0))
			Folk.say(v["bub"], _greeting(villagers.find(v) + G.day), 3.4)
		(v["bub"]["node"] as Node3D).position.y = (2.52 if v["id"] == "chef" else 2.29) + (0.42 if (parts["brolly"] as Node3D).visible else 0.0)
		Folk.update_bubble(v["bub"], delta)
		(parts["root"] as Node3D).rotation.z = lerpf((parts["root"] as Node3D).rotation.z, sin(G.ticks() / 1000.0 * 4.1) * 0.07 if m.party.singing() and not moving else 0.0, clampf(delta * 6.0, 0.0, 1.0))
		var wave := float(v["wave"])
		parts["busy_r"] = wave > 0.0
		Folk.animate(parts, delta, ph, moving)
		Folk.look_at(parts, m.face_pos() if m.started and not moving and pos.distance_to(pp) < 6.0 else null, delta)
		if wave > 0.0 and (parts["brolly"] as Node3D).visible:
			v["wave"] = wave - delta   # that hand is busy with the umbrella
		elif wave > 0.0:
			v["wave"] = wave - delta
			parts["arm_r"].rotation.x = lerp_angle(parts["arm_r"].rotation.x, -2.5, clampf(delta * 10.0, 0.0, 1.0))
			parts["arm_r"].rotation.z = 0.25 + sin(wave * 10.0) * 0.22
			Folk.set_bend(parts, "arm_r", -0.35)
		# above the paper hats, and only close to at a party, where it gets crowded
		(v["label"] as Label3D).position.y = (2.18 if v["id"] == "chef" else 1.95) + (0.34 if G.party_on() else 0.0)
		(v["label"] as Label3D).visible = pos.distance_to(pp) < (2.4 if G.party_on() else 7.0) and float(v["bub"]["t"]) <= 0.0
		var e: Dictionary = v["entry"]
		if not e.is_empty():
			e["pos"] = pos

# ------------------------------------------------------------------ ducks
func _build_ducks() -> void:
	for k in range(5):
		var d := Node3D.new()
		add_child(d)
		var drake := k == 0 or k == 3
		Folk.beast(d, "duck", 0 if drake else 1)
		d.scale = Vector3.ONE * (1.0 if drake else 0.9)
		ducks.append(d)

func _update_ducks() -> void:
	var on := G.season() != 3
	var t := G.ticks() / 1000.0
	# the little flock drifts around the pond on a slow figure-of-eight
	var lead := POND + Vector3(sin(t * 0.045) * 8.5, 0, sin(t * 0.09) * 5.5)
	for k in range(ducks.size()):
		var d: Node3D = ducks[k]
		d.visible = on
		if not on:
			continue
		var off := Vector3(sin(k * 2.3 + t * 0.07) * 1.4, 0, cos(k * 1.7 + t * 0.06) * 1.4) + Vector3(k * 0.4, 0, -k * 0.9)
		var p := lead + off
		var to := p - POND
		if to.length() > POND_R - 1.8:
			p = POND + to.normalized() * (POND_R - 1.8)
		# out of the way of the boat
		var by: Vector3 = p - m.pond.boat.position
		by.y = 0
		if m.pond.aboard and by.length() < 3.0:
			p += by.normalized() * (3.0 - by.length()) if by.length() > 0.05 else Vector3(3, 0, 0)
		var prev := d.position
		d.position = Vector3(p.x, 0.03 + sin(t * 2.0 + k) * 0.012, p.z)
		var v := d.position - prev
		v.y = 0
		if v.length() > 0.0005:
			d.rotation.y = lerp_angle(d.rotation.y, atan2(v.x, v.z), 0.05)

# ------------------------------------------------------------------ butterflies
func _build_butterflies() -> void:
	var homes := [Vector3(-3.6, 0, -26.5), Vector3(3.6, 0, -26.5), Vector3(-31, 0, 27), Vector3(-10, 0, 24), Vector3(14, 0, 22), Vector3(-45, 0, 30), Vector3(48, 0, 30), Vector3(60, 0, 36), Vector3(-70, 0, 40), Vector3(20, 0, 60)]
	var cols := ["f4f1ea", "f2d64b", "e8873a", "6fa8dc", "f4f1ea", "f2d64b", "d9708a"]
	for k in range(16):
		var b := Node3D.new()
		add_child(b)
		var col: String = cols[k % cols.size()]
		var wm := B.mat(col, 0.7).duplicate() as StandardMaterial3D
		wm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var spot := B.mat(["f3cf7c", "fdf6e6", "fff2c9", "fdf6e6", "ffc2cb", "f0953c", "ffe9ef"][k % 7], 0.7)
		var wings := []
		for side in [-1.0, 1.0]:
			var piv := Node3D.new()
			b.add_child(piv)
			# two round petals a side, each with a paler spot
			B.sphere(piv, 0.05, Vector3(side * 0.05, 0, 0.026), wm, Vector3(1.0, 0.07, 0.85), 18).rotation.y = side * 0.5
			B.sphere(piv, 0.036, Vector3(side * 0.04, 0, -0.032), wm, Vector3(1.0, 0.08, 0.95), 16).rotation.y = -side * 0.5
			B.sphere(piv, 0.02, Vector3(side * 0.062, 0.002, 0.03), spot, Vector3(1.0, 0.14, 1.0), 12)
			B.sphere(piv, 0.013, Vector3(side * 0.047, 0.002, -0.034), spot, Vector3(1.0, 0.18, 1.0), 10)
			wings.append([piv, side])
		var dark := B.mat("5a4038", 0.7)
		B.capsule(b, 0.009, 0.085, Vector3.ZERO, dark, Vector3(PI / 2.0, 0, 0))
		B.sphere(b, 0.013, Vector3(0, 0.002, 0.045), dark, Vector3.ONE, 12)
		for side in [-1.0, 1.0]:
			B.cyl(b, 0.0015, 0.0015, 0.04, Vector3(side * 0.012, 0.014, 0.062), dark, Vector3(0.9, 0, -side * 0.5), 5)
			B.sphere(b, 0.004, Vector3(side * 0.022, 0.028, 0.078), dark, Vector3.ONE, 8)
		b.scale = Vector3.ONE * 1.9
		var home: Vector3 = homes[k % homes.size()]
		butterflies.append({"node": b, "wings": wings, "home": home + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3)), "seed": rng.randf() * 100.0})

func _update_butterflies() -> void:
	var on := G.season() <= 1 and G.time > 480 and G.time < 1110 and G.weather != "rain"
	var t := G.ticks() / 1000.0
	for bf in butterflies:
		var b: Node3D = bf["node"]
		b.visible = on
		if not on:
			continue
		var s := float(bf["seed"])
		var home: Vector3 = bf["home"]
		var p := home + Vector3(sin(t * 0.37 + s) * 2.2 + sin(t * 1.3 + s * 2.0) * 0.5, 0.6 + absf(sin(t * 0.8 + s)) * 0.9, cos(t * 0.31 + s * 1.5) * 2.2 + cos(t * 1.1 + s) * 0.5)
		var v := p - b.position
		b.position = p
		if v.length() > 0.0001:
			b.rotation.y = atan2(v.x, v.z)
		var flap := sin(t * 22.0 + s) * 1.1
		for w in bf["wings"]:
			(w[0] as Node3D).rotation.z = flap * float(w[1])

# ------------------------------------------------------------------ songbirds
func _bird_model(parent: Node3D, kind: int) -> Node3D:
	var b := Node3D.new()
	parent.add_child(b)
	# robin, bluebird, goldfinch: round as a dumpling, with a bright bib
	var main: String = ["a8805c", "7fb0d8", "f3cf6a"][kind]
	var bib: String = ["ee8a5c", "fdf3e4", "fdf6e6"][kind]
	var body := B.mat(main, 0.85)
	B.sphere(b, 0.085, Vector3(0, 0.1, 0), body, Vector3(0.95, 0.95, 1.12), 22)
	B.sphere(b, 0.07, Vector3(0, 0.088, 0.034), B.mat(bib, 0.85), Vector3(0.95, 0.95, 0.95), 20)
	B.sphere(b, 0.062, Vector3(0, 0.185, 0.045), body, Vector3.ONE, 20)
	if kind == 2:
		B.sphere(b, 0.045, Vector3(0, 0.215, 0.045), B.mat("5a4a48", 0.8), Vector3(1.05, 0.7, 1.05), 16)
	for sd in [-1.0, 1.0]:
		B.sphere(b, 0.011, Vector3(sd * 0.036, 0.195, 0.09), B.mat("2b1a16", 0.15), Vector3.ONE, 10)
		B.sphere(b, 0.004, Vector3(sd * 0.034, 0.2, 0.1), B.mat("ffffff", 0.3), Vector3.ONE, 6)
		B.sphere(b, 0.012, Vector3(sd * 0.044, 0.177, 0.082), B.mat("f7b3aa", 0.9), Vector3(0.6, 0.7, 0.5), 8)
		B.cyl(b, 0.005, 0.005, 0.05, Vector3(sd * 0.026, 0.02, 0), B.mat("e0924a", 0.7), Vector3.ZERO, 6)
		B.sphere(b, 0.013, Vector3(sd * 0.026, 0.004, 0.008), B.mat("e0924a", 0.7), Vector3(1, 0.4, 1.5), 8)
	B.cyl(b, 0.0, 0.014, 0.036, Vector3(0, 0.183, 0.118), B.mat("f0953c", 0.6), Vector3(PI / 2.0, 0, 0), 10)
	B.sphere(b, 0.045, Vector3(0, 0.13, -0.11), body, Vector3(0.6, 0.25, 1.3), 14).rotation.x = 0.35
	# wings hinge at the shoulders: folded along the sides at rest, flapping in flight
	var wing_m := B.mat(["8a6446", "5f92c0", "6a5a54"][kind], 0.85)
	for sd in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(sd * 0.066, 0.135, 0.0)
		b.add_child(w)
		B.sphere(w, 0.062, Vector3(sd * 0.06, 0, -0.012), wing_m, Vector3(1.15, 0.18, 0.8), 16)
		B.sphere(w, 0.036, Vector3(sd * 0.125, 0, -0.03), wing_m, Vector3(1.15, 0.2, 0.8), 14)
		w.rotation.z = sd * -1.25
		b.set_meta("wl" if sd < 0.0 else "wr", w)
	return b

func _flap(b: Node3D, open: float, t: float) -> void:
	for sd in [-1, 1]:
		var w: Node3D = b.get_meta("wl" if sd < 0 else "wr")
		w.rotation.z = sd * lerpf(-1.25, 0.15 + 0.9 * sin(t * 28.0 + b.position.x * 7.0), open)

func _build_birds() -> void:
	var spots := [Vector3(7, 0, -14), Vector3(-30, 0, -15), Vector3(58, 0, 40), Vector3(-8, 0, 22), Vector3(20, 0, 14)]
	for k in range(spots.size()):
		var flock := Node3D.new()
		add_child(flock)
		var nodes := []
		for j in range(4):
			var b := _bird_model(flock, (k + j) % 3)
			b.scale = Vector3.ONE * 1.3
			b.position = Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
			b.rotation.y = rng.randf() * TAU
			nodes.append(b)
		flock.position = spots[k]
		birds.append({"node": flock, "home": spots[k], "nodes": nodes, "state": "ground", "t": 0.0, "away": Vector3.ZERO, "seed": rng.randf() * 10.0})

func _update_birds(delta: float) -> void:
	var day := G.time > 390 and G.time < 1170 and G.weather != "rain"
	var pp: Vector3 = m.player.global_position
	var t := G.ticks() / 1000.0
	for f in birds:
		var flock: Node3D = f["node"]
		if not day:
			flock.visible = false
			f["state"] = "ground"
			flock.position = f["home"]
			continue
		match String(f["state"]):
			"ground":
				flock.visible = true
				var nodes: Array = f["nodes"]
				for j in range(nodes.size()):
					var b: Node3D = nodes[j]
					var s := float(f["seed"]) + j * 1.9
					# hop now and then, and peck at the ground
					var hop := fmod(t * 0.6 + s, 3.0)
					b.position.y = 0.06 * sin(hop * PI / 0.3) if hop < 0.3 else 0.0
					if hop < 0.3:
						b.position += Vector3(sin(s), 0, cos(s)) * delta * 0.6
						b.position.x = clampf(b.position.x, -1.6, 1.6)
						b.position.z = clampf(b.position.z, -1.6, 1.6)
					b.rotation.x = 0.5 if fmod(t * 1.3 + s, 2.0) < 0.25 else 0.0
					_flap(b, 0.35 if hop < 0.3 else 0.0, t)
				var dist := Vector2(pp.x - flock.position.x, pp.z - flock.position.z).length()
				if dist < 5.5 and m.started:
					f["state"] = "fly"
					f["t"] = 0.0
					var away := flock.position - pp
					away.y = 0
					f["away"] = away.normalized() if away.length() > 0.01 else Vector3.FORWARD
			"fly":
				f["t"] = float(f["t"]) + delta
				var away: Vector3 = f["away"]
				flock.position += away * delta * 9.0 + Vector3(0, delta * 4.5, 0)
				for b in f["nodes"]:
					(b as Node3D).rotation.y = atan2(away.x, away.z)
					(b as Node3D).rotation.x = -0.4
					_flap(b, 1.0, t)
				if float(f["t"]) > 4.0:
					flock.visible = false
					f["state"] = "gone"
					f["t"] = 0.0
			"gone":
				f["t"] = float(f["t"]) + delta
				var home: Vector3 = f["home"]
				if float(f["t"]) > 45.0 and Vector2(pp.x - home.x, pp.z - home.z).length() > 14.0:
					flock.position = home
					for b in f["nodes"]:
						(b as Node3D).rotation.x = 0.0
						(b as Node3D).position.y = 0.0
					f["state"] = "ground"

# ------------------------------------------------------------------ rabbits
func _build_rabbits() -> void:
	var homes := [Vector3(-40, 0, 26), Vector3(30, 0, 30), Vector3(-80, 0, 20), Vector3(80, 0, 10), Vector3(-60, 0, 88)]
	for k in range(homes.size()):
		var r := Node3D.new()
		add_child(r)
		Folk.beast(r, "rabbit", k)
		r.position = homes[k]
		rabbits.append({"node": r, "home": homes[k], "target": homes[k], "hop": 0.0, "wait": rng.randf_range(1, 4), "flee": 0.0})

func _update_rabbits(delta: float) -> void:
	var on := G.season() != 3 and G.time > 360 and G.time < 1260
	var pp: Vector3 = m.player.global_position
	for rb in rabbits:
		var r: Node3D = rb["node"]
		r.visible = on
		if not on:
			continue
		var to_player := r.position - pp
		to_player.y = 0
		var home: Vector3 = rb["home"]
		if to_player.length() < 6.0 and float(rb["flee"]) <= 0.0 and m.started:
			rb["flee"] = 2.5
			var tgt := r.position + to_player.normalized() * 9.0
			if tgt.distance_to(home) > 16.0:
				tgt = home + (tgt - home).normalized() * 16.0
			rb["target"] = tgt
		rb["flee"] = float(rb["flee"]) - delta
		var tg: Vector3 = rb["target"]
		var d := tg - r.position
		d.y = 0
		if d.length() < 0.3:
			rb["wait"] = float(rb["wait"]) - delta
			r.position.y = 0.0
			if float(rb["wait"]) <= 0.0:
				rb["wait"] = rng.randf_range(2.0, 6.0)
				rb["target"] = home + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6))
			continue
		var spd := 7.0 if float(rb["flee"]) > 0.0 else 2.2
		rb["hop"] = float(rb["hop"]) + delta * (9.0 if spd > 3.0 else 5.0)
		r.position += d.normalized() * minf(d.length(), spd * delta)
		r.position.y = absf(sin(float(rb["hop"]))) * 0.18
		r.rotation.y = lerp_angle(r.rotation.y, atan2(d.x, d.z), clampf(delta * 10.0, 0.0, 1.0))
		if m._blocked(r.position.x, r.position.z, 0.0):
			rb["target"] = home

# ------------------------------------------------------------------ fireflies
func _build_fireflies() -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("e8ff8a")
	glow.emission_enabled = true
	glow.emission = Color("d8ff60")
	glow.emission_energy_multiplier = 6.0
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var sm := SphereMesh.new()
	sm.radius = 0.055
	sm.height = 0.11
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = glow
	fly_mm = MultiMesh.new()
	fly_mm.transform_format = MultiMesh.TRANSFORM_3D
	fly_mm.mesh = sm
	fly_mm.instance_count = 90
	var homes := [POND, Vector3(-71, 0, 64), Vector3(-31, 0, 27)]
	for i in range(fly_mm.instance_count):
		var h: Vector3 = homes[i % homes.size()]
		var a := rng.randf() * TAU
		var d := rng.randf_range(POND_R + 1.0, POND_R + 7.0) if i % homes.size() == 0 else rng.randf_range(0.0, 12.0)
		fly_seeds.append([h + Vector3(cos(a) * d, 0, sin(a) * d), rng.randf() * 50.0])
	fly_inst = MultiMeshInstance3D.new()
	fly_inst.multimesh = fly_mm
	fly_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fly_inst)

func _update_fireflies() -> void:
	var night := G.time > 1230 or G.time < 270
	var on := G.season() <= 1 and night and G.weather != "rain"
	fly_inst.visible = on
	if not on:
		return
	var t := G.ticks() / 1000.0
	for i in range(fly_mm.instance_count):
		var base: Vector3 = fly_seeds[i][0]
		var s := float(fly_seeds[i][1])
		var p := base + Vector3(sin(t * 0.4 + s) * 1.5, 0.5 + sin(t * 0.7 + s * 1.3) * 0.4 + 0.5, cos(t * 0.33 + s) * 1.5)
		# each one blinks on and off
		var blink := clampf(sin(t * 1.7 + s * 3.0) * 2.0 + 0.9, 0.0, 1.0)
		fly_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * maxf(blink, 0.001)), p))

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_update_villagers(delta)
	_update_ducks()
	_update_butterflies()
	_update_birds(delta)
	_update_rabbits(delta)
	_update_fireflies()
	_update_glints()
