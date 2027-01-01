extends Node3D
## The wild things round about the farm. Bugs and animals turn up near you where they belong
## (flowers, long grass, tree trunks, the pond), each in its season, weather and hour. Jog and
## they're off; walk and you can come close. Bugs go in the net, animals in the sketchbook.
## Also the twinkling spots where something is buried. The facts are in data/creatures.json,
## what you've found is G.nature and G.satchel, the small models are in critters.gd.

const BUGS := 5
const BEASTS := 2
const NEAR := 7.0
const FAR := 27.0
const SEE := 9.5            # how far off you can sketch from
const SKETCH := 1.7         # seconds of standing still

var m: Node3D
var live: Array = []        # {id, kind, node, model, move, home, state, t, seed, ...}
var flowers: Array = []
var rng := RandomNumberGenerator.new()
var look_in := 0.0
var pace := 0.0             # how fast you're going, whatever you're on
var was := Vector3.INF
var busy_t := 0.0           # while the net or the spade is out
var held := 0               # what's in your hand for it (see hands.gd)
var drawing := {}           # the animal on the page: {a, t, at}
var dig_nodes: Array = []

func _init() -> void:
	name = "Wild"

func build() -> void:
	rng.randomize()
	for list in m.flower_pts:
		flowers.append_array(list)
	refresh()

# ------------------------------------------------------------------ buried things
func refresh() -> void:
	if G.dig_day != G.day and not G.forage_spots.is_empty():
		G.spawn_digs()
	while dig_nodes.size() < G.digs.size():
		dig_nodes.append(_dig_spot())
	for i in range(dig_nodes.size()):
		var n: Node3D = dig_nodes[i]
		n.visible = i < G.digs.size()
		if n.visible:
			n.position = Vector3(G.digs[i][0], 0, G.digs[i][1])
			n.rotation.y = float(G.digs[i][0])

## A patch of cracked, crumbly earth with something glinting in it.
func _dig_spot() -> Node3D:
	var n := Node3D.new()
	add_child(n)
	B.sphere(n, 0.5, Vector3(0, -0.02, 0), B.tmat("soil", "a87850", 1.5, 1.0), Vector3(1.05, 0.16, 0.95), 28)
	var dark := B.mat("5f3f2c", 1.0)
	for k in range(5):
		var a := k * TAU / 5.0 + 0.3
		var d := Vector3(sin(a), 0, cos(a))
		var c := B.sphere(n, 0.1, d * 0.17 + Vector3(0, 0.062, 0), dark, Vector3(0.28, 0.12, 1.9), 14)
		c.rotation.y = a
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in range(7):
		var a := k * 2.4
		B.sphere(n, 0.045 + 0.02 * (k % 3), Vector3(cos(a) * 0.5, 0.03, sin(a) * 0.46), B.tmat("soil", "b98a5e", 2.0, 1.0), Vector3(1, 0.8, 1), 12)
	m.life._add_glint(n)
	(n.get_node("Glint") as Node3D).position.y = 0.32
	return n

func _dig(i: int) -> void:
	if busy_t > 0.0:
		return
	if G.energy < float(G.WILD["dig_energy"]):
		G.use_energy(float(G.WILD["dig_energy"]))      # says you're too tired
		return
	var at: Vector3 = dig_nodes[i].position
	_reach(1, at)
	get_tree().create_timer(0.3).timeout.connect(func():
		var k := G.dig_up(i)
		if k == "":
			return
		m.sfx.play("hoe")
		m.sparks.burst("soil", at)
		m.sparks.burst("gold", at)
		_show(k)
		refresh()
		G.pass_time(8))

## Turns to face it with the right thing in hand, and swings.
func _reach(what: int, at: Vector3) -> void:
	busy_t = 0.95
	held = what
	m.player.set_tool_look(what)
	if G.third_person:
		m.player.face = atan2(at.x - m.player.global_position.x, at.z - m.player.global_position.z)
	m.player.do_swing()

## Holds a find, a bug or a page of the sketchbook up to have a look at.
func _show(k: String) -> void:
	m.sfx.play("catch")
	var n := Node3D.new()
	var c: Dictionary = G.CREATURES[k]
	if c["group"] == "animals":
		page(n, k)
		m.pond.hold_up(n, 0.5)
		return
	var f := Critters.model(k)
	n.add_child(f)
	if c["group"] in ["finds", "shells", "gems"]:
		f.position.y = -0.45
	else:
		var wide: bool = c["look"]["kind"] in ["butterfly", "dragon"]
		f.rotation = Vector3(1.0 if wide else 0.35, PI * 0.15, 0)
		f.position.y = -0.1
		Critters.flap(f, 0.0, 0.0, 0.0)
	m.pond.hold_up(n, 0.34)

## A page from the sketchbook: the animal in soft pencil and paint.
static var _paper: Shader
static func page(parent: Node3D, k: String, w: float = 1.0) -> void:
	if _paper == null:
		_paper = Shader.new()
		_paper.code = """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled;
uniform sampler2D pic : source_color, filter_linear_mipmap, repeat_disable;
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void fragment() {
	vec3 paper = vec3(0.94, 0.87, 0.73) * (0.97 + 0.03 * hash(floor(UV * 240.0)));
	vec2 u = (UV - 0.5) * 1.22 + 0.5;
	vec4 c = texture(pic, u);
	// the wash spreads a little past the lines, and the lines are soft pencil
	float a = c.a;
	float e = 0.0;
	for (int i = 0; i < 8; i++) {
		float q = float(i) * 0.785;
		e += abs(texture(pic, u + vec2(cos(q), sin(q)) * 0.011).a - a);
	}
	float lum = dot(c.rgb, vec3(0.3, 0.6, 0.1));
	float hatch = smoothstep(0.35, 0.0, lum) * (0.55 + 0.45 * sin((UV.x + UV.y) * 260.0));
	vec3 col = mix(paper, mix(c.rgb, paper, 0.20), a * step(0.0, u.x) * step(u.x, 1.0) * step(0.0, u.y) * step(u.y, 1.0));
	col = mix(col, vec3(0.28, 0.21, 0.18), clamp(e * 0.22, 0.0, 0.75) + hatch * a * 0.18);
	ALBEDO = col;
	ROUGHNESS = 0.95;
}
"""
	var mt := ShaderMaterial.new()
	mt.shader = _paper
	mt.set_shader_parameter("pic", load("res://icons/nature/%s.png" % k))
	B.mesh_inst(parent, B.round_box(Vector3(w * 1.02, w * 1.12, 0.03), 0.012), Vector3(0, 0, -0.018), B.mat("f4e7cb", 0.95))
	var q := QuadMesh.new()
	q.size = Vector2(w * 0.96, w * 0.96)
	B.mesh_inst(parent, q, Vector3(0, 0.02, 0.0), mt, Vector3.ZERO, false)

# ------------------------------------------------------------------ what you can do
func out_here() -> bool:
	return m.started and not m.indoors and m.neighbours.here == ""

func offers(pp: Vector3) -> Array:
	var out := []
	if not out_here() or busy_t > 0.0 or not drawing.is_empty():
		return out
	for i in range(mini(G.digs.size(), dig_nodes.size())):
		var idx := i
		if dig_nodes[i].position.distance_to(pp) < 2.1:
			out.append([dig_nodes[i].position, 2.1, {"label": "Dig here", "act": func(): _dig(idx)}])
	for a in live:
		if a["state"] in ["flee", "gone"]:
			continue
		var p: Vector3 = a["node"].position
		var d := Vector2(p.x - pp.x, p.z - pp.z).length()
		var nm := String(G.CREATURES[a["id"]]["name"]).to_lower()
		if a["kind"] == "bugs" and d < 2.6:
			out.append([p, 2.6, {"label": "Catch the %s" % nm, "act": func(): net(a), "keen": true}])
		elif a["kind"] == "animals" and d < SEE and not a.get("drawn", false):
			out.append([p, SEE, {"label": "Sketch the %s" % nm, "act": func(): sketch(a), "aim": true}])
	return out

func net(a: Dictionary) -> void:
	if busy_t > 0.0 or not a in live:
		return
	var at: Vector3 = a["node"].position
	_reach(8, at)
	m.sfx.play("cast", -3.0, 0.1, 1.25)
	a["state"] = "gone"
	get_tree().create_timer(0.3).timeout.connect(func():
		_drop(a)
		m.sparks.burst("gold", at)
		G.keep_wild(a["id"])
		_show(a["id"]))

func sketch(a: Dictionary) -> void:
	if busy_t > 0.0 or not a in live:
		return
	drawing = {"a": a, "t": SKETCH, "at": m.player.global_position}
	held = 9
	m.player.set_tool_look(9)
	a["state"] = "pose"
	m.sfx.play("paper", -2.0)

func stop() -> void:
	if not drawing.is_empty():
		drawing["a"]["state"] = "idle"
		drawing["a"]["t"] = 1.0
		drawing = {}
	_put_away()

func _put_away() -> void:
	held = 0
	busy_t = 0.0

func _sketching(delta: float) -> void:
	var a: Dictionary = drawing["a"]
	if not a in live or m.hud.is_open() or not out_here():
		stop()
		return
	if (drawing["at"] as Vector3).distance_to(m.player.global_position) > 0.3:
		stop()
		G.say("You lost your place. Stand still while you draw.")
		return
	drawing["t"] = float(drawing["t"]) - delta
	if drawing["t"] > 0.0:
		return
	drawing = {}
	_put_away()
	a["drawn"] = true
	a["state"] = "leave"
	a["t"] = 2.5
	G.keep_wild(a["id"])
	G.pass_time(5)
	_show(a["id"])

# ------------------------------------------------------------------ coming and going
func _drop(a: Dictionary) -> void:
	live.erase(a)
	if is_instance_valid(a["node"]):
		a["node"].queue_free()

func clear() -> void:
	for a in live.duplicate():
		_drop(a)
	drawing = {}

func count(kind: String) -> int:
	return live.filter(func(a): return a["kind"] == kind).size()

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	var t := G.ticks() / 1000.0
	visible = not m.indoors
	for i in range(dig_nodes.size()):
		if dig_nodes[i].visible:
			(dig_nodes[i].get_node("Glint") as Node3D).scale = Vector3.ONE * (0.9 + 0.6 * sin(t * 2.4 + i * 1.7))
	if not out_here():
		if not live.is_empty():
			clear()
		was = Vector3.INF
		return
	var pp: Vector3 = m.tractor.global_position if m.driving else m.player.global_position
	if was != Vector3.INF and delta > 0.0:
		pace = lerpf(pace, minf(20.0, pp.distance_to(was) / delta), clampf(delta * 8.0, 0.0, 1.0))
	was = pp
	if busy_t > 0.0:
		busy_t -= delta
		if busy_t <= 0.0:
			_put_away()
	if not drawing.is_empty():
		_sketching(delta)
	look_in -= delta
	if look_in <= 0.0 and not m.hud.is_open():
		look_in = 0.7
		for a in live.duplicate():
			if Vector2(a["node"].position.x - pp.x, a["node"].position.z - pp.z).length() > (52.0 if a["kind"] == "animals" else 36.0) or not G.wild_about(a["id"]) and a["state"] == "idle":
				_drop(a)
		for q in [["bugs", BUGS], ["animals", BEASTS]]:
			if count(q[0]) < int(q[1]) and rng.randf() < 0.6:
				var k := G.pick_wild(G.wild_chances(q[0]))
				if k != "":
					spawn(k, _place(k, pp))
	for a in live.duplicate():
		if a["kind"] == "bugs":
			_bug(a, pp, delta, t)
		else:
			_beast(a, pp, delta, t)

func _free(x: float, z: float, pad: float = 0.6) -> bool:
	return absf(x) < 92.0 and absf(z) < 92.0 and not m._blocked(x, z, pad)

## Somewhere it belongs, not too near and not too far. {} if there's nowhere just here.
func _place(k: String, pp: Vector3) -> Dictionary:
	var where: String = G.CREATURES[k]["where"]
	var ww: Node3D = m.woodwork
	for i in range(26):
		var p := Vector3.INF
		var extra := {}
		match where:
			"flowers":
				if not flowers.is_empty():
					p = flowers[rng.randi() % flowers.size()]
			"trees":
				var j: int = rng.randi() % ww.pts.size()
				if j < G.trees.size() and float(G.trees[j]) >= 1.0:
					var tr: Vector3 = ww.pts[j][0]
					var to := (pp - tr)
					var ang := atan2(to.x, to.z) + rng.randf_range(-0.7, 0.7)
					extra["out"] = Vector3(sin(ang), 0, cos(ang))
					p = Vector3(tr.x, 0, tr.z) + extra["out"] * trunk(j) + Vector3(0, rng.randf_range(1.0, 1.45), 0)
			"woods":
				var tr: Vector3 = ww.pts[rng.randi() % ww.pts.size()][0]
				var ang := rng.randf() * TAU
				p = Vector3(tr.x + sin(ang) * 3.2, 0, tr.z + cos(ang) * 3.2)
				if not _free(p.x, p.z):
					continue
			"pond", "bank":
				var ang := rng.randf() * TAU
				var r: float = m.POND_R + (rng.randf_range(-2.6, 0.4) if k != "otter" else -5.0)
				if where == "bank":
					r = m.POND_R - 0.9
				extra["ang"] = ang
				p = m.POND + Vector3(sin(ang) * r, 0, cos(ang) * r)
			_:
				var ang := rng.randf() * TAU
				var d := rng.randf_range(NEAR, FAR)
				p = pp + Vector3(sin(ang) * d, 0, cos(ang) * d)
				p.y = 0.0
				if not _free(p.x, p.z):
					continue
		if p == Vector3.INF:
			continue
		var d := Vector2(p.x - pp.x, p.z - pp.z).length()
		var beast: bool = G.CREATURES[k]["group"] == "animals"
		if d < (13.0 if beast else NEAR) or d > (36.0 if beast else FAR) or live.any(func(a): return Vector2(a["node"].position.x - p.x, a["node"].position.z - p.z).length() < (9.0 if beast and a["kind"] == "animals" else 2.5)):
			continue
		extra["at"] = p
		return extra
	return {}

## How far a tree's bark is from its middle at about chest height.
func trunk(i: int) -> float:
	return 0.27 * float(m.woodwork.pts[i][1])

func spawn(k: String, at: Dictionary) -> Dictionary:
	if at.is_empty():
		return {}
	var c: Dictionary = G.CREATURES[k]
	var n := Node3D.new()
	add_child(n)
	n.position = at["at"]
	var md := Critters.model(k)
	n.add_child(md)
	var a := {"id": k, "kind": c["group"], "node": n, "model": md, "home": at["at"], "state": "idle", "t": rng.randf_range(0.5, 3.0), "seed": rng.randf() * 50.0, "to": at["at"], "move": c.get("move", ""), "where": c["where"], "step": 0.0, "grow": 0.0, "size": 1.0}
	n.rotation.y = rng.randf() * TAU
	if c["group"] == "bugs":
		a["size"] = float(c["size"]) * 1.25
		if at.has("out"):
			# on the bark: its back to you, its head up the tree
			var back: Vector3 = at["out"]
			n.basis = Basis(back.cross(Vector3.UP), back, Vector3.UP)
			a["out"] = back
		elif c["where"] == "flowers" and a["move"] == "crawl":
			_daisy(n)
			md.position.y = 0.50
		if a["move"] in ["crawl", "hop"] or at.has("out"):
			m.life._add_glint(n)
			(n.get_node("Glint") as Node3D).position = Vector3(0, 0.3, -0.2) if at.has("out") else Vector3(0, md.position.y + 0.42, 0)
		if a["move"] == "glow":
			var l := OmniLight3D.new()
			l.light_color = Color("dcff70")
			l.omni_range = 1.8
			l.light_energy = 0.8
			l.position = Vector3(0, 0.25, 0)
			n.add_child(l)
			a["lamp"] = l
	else:
		a["size"] = float(c["scale"])
		a["parts"] = md.get_meta("parts")
		match String(c["where"]):
			"perch":
				_stump(n)
				md.position.y = 0.72
			"hill":
				_hill(n)
			"bank":
				md.position.y = -0.16
				n.rotation.y = float(at["ang"]) + PI
	md.scale = Vector3.ONE * 0.01
	B.no_gi(n)
	live.append(a)
	return a

## An ox-eye daisy big enough to sit on.
func _daisy(n: Node3D) -> void:
	B.cyl(n, 0.016, 0.022, 0.48, Vector3(0, 0.23, 0), B.mat("7fa84e", 0.85), Vector3.ZERO, 8)
	for k in range(12):
		var a := k * TAU / 12.0
		var pt := B.sphere(n, 0.10, Vector3(sin(a) * 0.16, 0.465, cos(a) * 0.16), B.mat("fffaf0", 0.8), Vector3(0.5, 0.16, 1.05), 14)
		pt.rotation.y = a
	B.sphere(n, 0.10, Vector3(0, 0.47, 0), B.mat("f6c443", 0.85), Vector3(1, 0.38, 1), 18)
	for sx in [-1.0, 1.0]:
		var lf := B.sphere(n, 0.11, Vector3(sx * 0.09, 0.13, 0), B.mat("8fbf5a", 0.85), Vector3(1.2, 0.14, 0.5), 14)
		lf.rotation.z = sx * 0.5

func _stump(n: Node3D) -> void:
	B.cyl(n, 0.27, 0.36, 0.72, Vector3(0, 0.35, 0), B.tmat("bark", "9a7152", 1.0, 0.95), Vector3.ZERO, 20)
	B.cyl(n, 0.25, 0.25, 0.02, Vector3(0, 0.715, 0), B.mat("e8cfa0", 0.9), Vector3.ZERO, 22)
	B.cyl(n, 0.15, 0.15, 0.022, Vector3(0, 0.716, 0), B.mat("d9b884", 0.9), Vector3.ZERO, 20)
	for k in range(5):
		var a := k * TAU / 5.0
		B.sphere(n, 0.16, Vector3(sin(a) * 0.32, 0.05, cos(a) * 0.32), B.tmat("bark", "9a7152", 1.0, 0.95), Vector3(0.8, 0.7, 1.4), 12).rotation.y = a

func _hill(n: Node3D) -> void:
	B.sphere(n, 0.42, Vector3(0, 0.0, 0), B.tmat("soil", "8a5f42", 1.5, 1.0), Vector3(1.15, 0.55, 1.1), 26)
	for k in range(14):
		var a := k * 2.4
		B.sphere(n, 0.05 + 0.02 * (k % 3), Vector3(cos(a) * 0.44, 0.04 + 0.03 * (k % 2), sin(a) * 0.42), B.tmat("soil", "a87850", 2.0, 1.0), Vector3(1, 0.8, 1), 10)

# ------------------------------------------------------------------ bugs
func _turn(n: Node3D, to: Vector3, delta: float, quick: float = 6.0) -> void:
	if Vector2(to.x, to.z).length() > 0.001:
		n.rotation.y = lerp_angle(n.rotation.y, atan2(to.x, to.z), clampf(delta * quick, 0.0, 1.0))

func _bug(a: Dictionary, pp: Vector3, delta: float, t: float) -> void:
	var n: Node3D = a["node"]
	var md: Node3D = a["model"]
	var s: float = a["seed"]
	a["grow"] = minf(1.0, float(a["grow"]) + delta * 2.0)
	md.scale = Vector3.ONE * maxf(0.01, float(a["size"]) * smoothstep(0.0, 1.0, a["grow"]))
	var d := Vector2(n.position.x - pp.x, n.position.z - pp.z).length()
	var move: String = a["move"]
	var flies := move in ["flutter", "hover", "dart", "still"]
	if a["state"] == "gone":
		md.scale = Vector3.ONE * 0.01
		return
	if a["state"] == "idle" and pace > 5.2 and d < (7.5 if G.CREATURES[a["id"]].get("rare", false) else 4.6):
		a["state"] = "flee"
		a["t"] = 0.0
		var off := n.position - pp
		off.y = 0
		a["away"] = off.normalized() if off.length() > 0.1 else Vector3.FORWARD
		if not flies:
			m.sparks.burst("leaf", n.position - Vector3(0, 0.2, 0), 0.3)
	if a["state"] == "flee":
		a["t"] = float(a["t"]) + delta
		if flies:
			n.position += (a["away"] as Vector3) * delta * 5.0 + Vector3(0, delta * 3.2, 0)
			if a.has("out"):
				n.basis = Basis()
			_turn(n, a["away"], delta, 20.0)
			Critters.flap(md, t, 30.0, 0.8)
			if a["t"] > 3.0:
				_drop(a)
		elif move == "hop":
			var q := fmod(float(a["t"]), 0.45) / 0.45
			n.position += (a["away"] as Vector3) * delta * 5.5
			n.position.y = sin(q * PI) * 0.5
			_turn(n, a["away"], delta, 20.0)
			if a["t"] > 1.34:
				n.position.y = 0.0
				if _free(n.position.x, n.position.z, 0.0):
					a["state"] = "idle"
					a["home"] = n.position
				else:
					_drop(a)
		else:
			md.scale *= maxf(0.01, 1.0 - float(a["t"]) * 3.0)
			if a["t"] > 0.33:
				_drop(a)
		return
	var home: Vector3 = a["home"]
	a["t"] = float(a["t"]) - delta
	match move:
		"flutter":
			# a dance in the air, then a rest on a flower with wings opening and closing
			var up := smoothstep(0.0, 1.0, clampf(sin(t * 0.55 + s) * 2.2 + 0.7, 0.0, 1.0))
			var p := home + Vector3((sin(t * 0.6 + s) * 1.3 + sin(t * 1.7 + s * 2.0) * 0.35) * up, 0.42 + up * (0.55 + 0.25 * sin(t * 2.1 + s)), (cos(t * 0.5 + s * 1.5) * 1.3 + cos(t * 1.4 + s) * 0.35) * up)
			_turn(n, p - n.position, delta, 5.0 * up)
			n.position = p
			Critters.flap(md, t, lerpf(1.8, 21.0, up), lerpf(0.45, 1.0, up), lerpf(0.65, 0.15, up))
		"still":
			Critters.flap(md, t, 1.1, 0.16, 0.10)
		"hover":
			if a["t"] <= 0.0:
				a["t"] = rng.randf_range(1.6, 3.4)
				var near := flowers.filter(func(f): return absf(f.x - home.x) < 2.6 and absf(f.z - home.z) < 2.6)
				a["to"] = near[rng.randi() % near.size()] if not near.is_empty() else home
			var to: Vector3 = (a["to"] as Vector3) + Vector3(sin(t * 2.3 + s) * 0.12, 0.62 + sin(t * 3.1 + s) * 0.07, cos(t * 2.0 + s) * 0.12)
			_turn(n, to - n.position, delta)
			n.position = n.position.lerp(to, clampf(delta * 1.8, 0.0, 1.0))
			Critters.flap(md, t, 46.0, 0.5, 0.4)
		"dart":
			if a["t"] <= 0.0:
				a["t"] = rng.randf_range(1.0, 2.8)
				var ang := atan2(home.x - m.POND.x, home.z - m.POND.z) + rng.randf_range(-0.22, 0.22)
				var r: float = m.POND_R + rng.randf_range(-2.4, 0.9)
				a["to"] = m.POND + Vector3(sin(ang) * r, rng.randf_range(0.7, 1.15), cos(ang) * r)
				if a["step"] == 0.0:
					n.position.y = 0.9
					a["step"] = 1.0
			var to: Vector3 = (a["to"] as Vector3) + Vector3(0, sin(t * 4.0 + s) * 0.03, 0)
			if n.position.distance_to(to) > 0.25:
				_turn(n, to - n.position, delta, 12.0)
			n.position = n.position.lerp(to, clampf(delta * 4.5, 0.0, 1.0))
			Critters.flap(md, t, 50.0, 0.22, 0.08)
		"hop":
			if a["t"] <= 0.0:
				a["t"] = rng.randf_range(2.2, 5.0)
				var q := home + Vector3(rng.randf_range(-1.2, 1.2), 0, rng.randf_range(-1.2, 1.2))
				a["from"] = n.position
				a["to"] = q if _free(q.x, q.z, 0.0) else home
				a["step"] = 0.35
			if a["step"] > 0.0 and a.has("from"):
				a["step"] = maxf(0.0, float(a["step"]) - delta)
				var q := 1.0 - float(a["step"]) / 0.35
				n.position = (a["from"] as Vector3).lerp(a["to"], q) + Vector3(0, sin(q * PI) * 0.35, 0)
				_turn(n, (a["to"] as Vector3) - (a["from"] as Vector3), delta, 20.0)
		"crawl", "glow":
			if a.has("out"):
				# up the trunk a little way, and down again
				n.position.y = home.y + sin(t * 0.25 + s) * 0.14
			elif md.position.y > 0.3:
				md.rotation.y = sin(t * 0.4 + s) * 1.4
			else:
				var p := home + Vector3(sin(t * 0.09 + s) * 0.7, 0, cos(t * 0.11 + s * 1.3) * 0.7)
				_turn(n, p - n.position, delta, 1.5)
				n.position = p
			if a.has("lamp"):
				(a["lamp"] as Light3D).light_energy = 0.55 + 0.35 * sin(t * 1.6 + s)
	if n.has_node("Glint"):
		(n.get_node("Glint") as Node3D).scale = Vector3.ONE * (0.55 + 0.3 * sin(t * 2.6 + s))

# ------------------------------------------------------------------ animals
func _gait(a: Dictionary, spd: float, delta: float) -> void:
	var legs: Array = a["parts"]["legs"]
	a["step"] = float(a["step"]) + delta * spd * 5.0
	var md: Node3D = a["model"]
	var on := clampf(spd, 0.0, 1.0)
	if a["id"] in ["hare", "squirrel"]:
		md.position.y = absf(sin(float(a["step"]) * 0.55)) * 0.16 * on
		md.rotation.x = -cos(float(a["step"]) * 1.1) * 0.14 * on
		for i in range(legs.size()):
			(legs[i] as Node3D).rotation.x = sin(float(a["step"]) * 0.55 * 2.0 + (0.0 if i < 2 else 2.2)) * 0.7 * on
		return
	for i in range(legs.size()):
		(legs[i] as Node3D).rotation.x = sin(float(a["step"]) + (0.0 if i in [0, 3] else PI)) * (0.55 if spd > 3.0 else 0.38) * on
	md.position.y = absf(sin(float(a["step"]))) * 0.025 * on

func _beast(a: Dictionary, pp: Vector3, delta: float, t: float) -> void:
	var n: Node3D = a["node"]
	var md: Node3D = a["model"]
	var p: Dictionary = a["parts"]
	var s: float = a["seed"]
	var where: String = a["where"]
	a["grow"] = minf(1.0, float(a["grow"]) + delta * 1.6)
	md.scale = Vector3.ONE * maxf(0.01, float(a["size"]) * smoothstep(0.0, 1.0, a["grow"]))
	var to := pp - n.position
	to.y = 0
	var d := to.length()
	var head: Node3D = p.get("head")
	if a["state"] in ["idle", "walk"] and (pace > 5.2 and d < 10.0 or pace > 0.8 and d < 3.3 or m.driving and d < 15.0):
		_bolt(a, -to)
	if p.has("tail"):
		p["tail"].rotation.y = sin(t * 1.7 + s) * 0.18
	match String(a["state"]):
		"idle", "pose", "walk":
			var watch: bool = d < 12.5 or a["state"] == "pose"
			if where == "pond":
				_swim(a, delta, t, a["state"] != "pose")
			elif where == "hill":
				# up for a look, down for a bit
				var up := 1.0 if a["state"] == "pose" else smoothstep(-0.5, 0.1, sin(t * 0.5 + s) + (0.6 if d < 12.5 else 0.0))
				md.position.y = lerpf(-0.42, 0.12, up)
				for k in ["hand_l", "hand_r"]:
					p[k].rotation.x = sin(t * 5.0 + s) * 0.12
				_turn(n, to, delta, 2.0)
			elif where in ["perch", "bank"]:
				if where == "perch":
					md.rotation.y = lerp_angle(md.rotation.y, wrapf(atan2(to.x, to.z) - n.rotation.y, -PI, PI) if watch else sin(t * 0.2 + s), clampf(delta * 1.5, 0.0, 1.0))
			elif a["state"] == "walk":
				var go: Vector3 = (a["to"] as Vector3) - n.position
				go.y = 0
				if go.length() < 0.25 or a["state"] == "walk" and d < 9.0:
					a["state"] = "idle"
					a["t"] = rng.randf_range(2.0, 6.0)
				else:
					var spd := 1.1 if not a["id"] in ["hare", "squirrel"] else 1.7
					n.position += go.normalized() * delta * spd
					_turn(n, go, delta, 4.0)
					_gait(a, spd, delta)
			else:
				_gait(a, 0.0, delta)
				a["t"] = float(a["t"]) - delta
				if a["t"] <= 0.0 and a["state"] == "idle" and not watch:
					var q := (a["home"] as Vector3) + Vector3(rng.randf_range(-4, 4), 0, rng.randf_range(-4, 4))
					if _free(q.x, q.z):
						a["to"] = q
						a["state"] = "walk"
					a["t"] = 1.0
				elif watch and d < 7.0:
					_turn(n, to, delta, 1.2)
			if head:
				var yaw := 0.0
				var nod := 0.0
				if watch:
					yaw = clampf(wrapf(atan2(to.x, to.z) - n.rotation.y - md.rotation.y, -PI, PI), -1.1, 1.1)
				elif where == "grass" or where == "woods":
					nod = 0.35 * smoothstep(0.2, 0.6, sin(t * 0.8 + s))      # a sniff at the grass
				else:
					yaw = sin(t * 0.4 + s) * 0.6
				head.rotation.y = lerp_angle(head.rotation.y, yaw, clampf(delta * 5.0, 0.0, 1.0))
				head.rotation.x = lerpf(head.rotation.x, nod, clampf(delta * 4.0, 0.0, 1.0))
		"leave":
			a["t"] = float(a["t"]) - delta
			if a["t"] <= 0.0:
				_bolt(a, -to)
		"flee":
			a["t"] = float(a["t"]) + delta
			var away: Vector3 = a["away"]
			if head:
				head.rotation = head.rotation.lerp(Vector3.ZERO, clampf(delta * 6.0, 0.0, 1.0))
			if where == "pond":
				md.rotation.x = lerpf(md.rotation.x, 0.9, clampf(delta * 5.0, 0.0, 1.0))
				md.position.y -= delta * 0.9
				n.position += Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * delta * 1.5
			elif where == "hill":
				md.position.y -= delta * 1.6
			elif where in ["perch", "bank"]:
				# up and away on wide wings; the stump stays where it is for a moment
				if not a.has("air"):
					a["air"] = _wings(a)
				md.rotation.y = lerp_angle(md.rotation.y, atan2(away.x, away.z) - n.rotation.y, clampf(delta * 6.0, 0.0, 1.0))
				md.global_position += away * delta * 5.5 + Vector3(0, delta * 2.6, 0)
				md.rotation.x = 0.35 if where == "bank" else 0.6
				for w in a["air"]:
					(w[0] as Node3D).rotation.z = float(w[1]) * (0.25 + 0.75 * sin(t * (9.0 if where == "bank" else 11.0)))
				for l in p["legs"]:
					(l as Node3D).rotation.x = 1.0
			else:
				var ahead := n.position + away * 2.5
				if not _free(ahead.x, ahead.z, -0.2):
					away = away.rotated(Vector3.UP, 0.5 if int(s) % 2 == 0 else -0.5)
					a["away"] = away
				n.position += away * delta * 7.5
				_turn(n, away, delta, 9.0)
				_gait(a, 7.5, delta)
			var last := 0.9 if where in ["pond", "hill"] else (4.0 if where in ["perch", "bank"] else 3.2)
			md.scale *= 1.0 - smoothstep(last - 0.5, last, float(a["t"])) * 0.99
			if a["t"] > last:
				_drop(a)

func _bolt(a: Dictionary, off: Vector3) -> void:
	if not drawing.is_empty() and drawing["a"] == a:
		drawing = {}
		_put_away()
	a["state"] = "flee"
	a["t"] = 0.0
	off.y = 0
	var n: Node3D = a["node"]
	var base := off.normalized() if off.length() > 0.1 else Vector3.FORWARD
	a["away"] = base
	for k in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
		var v := base.rotated(Vector3.UP, k)
		if _free(n.position.x + v.x * 5.0, n.position.z + v.z * 5.0, 0.0) and _free(n.position.x + v.x * 12.0, n.position.z + v.z * 12.0, 0.0):
			a["away"] = v
			break
	if a["where"] == "pond":
		m.sparks.burst("water", n.position - Vector3(0, 0.6, 0))
		m.sfx.play("splash", -8.0)
	elif a["where"] == "hill":
		m.sparks.burst("soil", n.position)
	elif a["kind"] == "animals" and a["where"] in ["grass", "woods"]:
		m.sparks.burst("leaf", n.position)

## On its back, or chin up, round and round the pond.
func _swim(a: Dictionary, delta: float, t: float, going: bool) -> void:
	var n: Node3D = a["node"]
	var md: Node3D = a["model"]
	var off: Vector3 = n.position - m.POND
	var ang := atan2(off.x, off.z) + (delta * 0.9 / maxf(1.0, off.length()) if going else 0.0)
	var r := 10.3 + sin(t * 0.3 + float(a["seed"])) * 1.2 if going else off.length()
	var to: Vector3 = m.POND + Vector3(sin(ang) * r, 0, cos(ang) * r)
	if going:
		_turn(n, to - n.position, delta, 3.0)
		n.position = to
	md.position.y = -0.06 + sin(t * 2.0 + float(a["seed"])) * 0.02
	md.rotation.x = -0.12
	for i in range(a["parts"]["legs"].size()):
		(a["parts"]["legs"][i] as Node3D).rotation.x = sin(t * 6.0 + i * 1.7) * 0.5 + 0.4

## Two broad wings for the birds to leave on.
func _wings(a: Dictionary) -> Array:
	var out := []
	var owl: bool = a["id"] == "owl"
	var p: Dictionary = a["parts"]
	if owl:
		for k in ["wing_l", "wing_r"]:
			(p[k] as Node3D).visible = false
	var at := Vector3(0.09, 0.27 if owl else 0.68, -0.02)
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(at.x * sx, at.y, at.z)
		a["model"].add_child(piv)
		var c := B.mat("c48f54" if owl else "93a9bb", 0.85)
		B.sphere(piv, 0.5, Vector3(sx * 0.26, 0, -0.02), c, Vector3(0.62, 0.05, 0.34), 22)
		B.sphere(piv, 0.5, Vector3(sx * 0.52, 0, -0.06), B.mat("dcae72" if owl else "5c7086", 0.85), Vector3(0.5, 0.045, 0.26), 20)
		out.append([piv, sx])
	return out
