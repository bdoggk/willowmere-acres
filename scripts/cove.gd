extends Node3D
## Shell Cove: a sandy bay over the hill, with a long jetty to fish from, Nell Tolliver's crab
## shack, a row of beach huts and a lighthouse on its rock. Every morning the tide leaves fresh
## shells (G.shells_today). neighbours.gd keeps it in its valley and brings you there and back;
## the facts are in data/places.json. Out here -z is out to sea.

const JETTY := Rect2(10.7, -35.0, 2.6, 30.0)     # the planks: x, z, width, length
const HEAD := Rect2(8.4, -36.0, 7.2, 5.0)        # the wide end of it
const DECK := 0.78
const SHACK := Vector3(-14.5, 0, 1.5)
const LEVEL := -0.13                             # where the sea lies, give or take a wave
const WADE := 2.6                                # how far in you can paddle
const PLACES := 20                               # where a shell might lie

var m: Node3D
var nb: Node3D
var n: Node3D
var host := {}
var shells: Array = []          # one Node3D for each place on the sand
var shown := ""
var gulls: Array = []           # {node, wings, a, r, y, v}
var crabs: Array = []
var beam: Node3D
var lamp_mat: StandardMaterial3D
var ripples: Node3D
var rings: Array = []
var gone := 0.0                 # seconds until the shoal is back
var on_jetty := false
var sand_mat: ShaderMaterial
var marram := []              # the dune grass, green and then dry
var rim_mat: ShaderMaterial   # the same sand, fading into the grass
var smoke: Array = []
var rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Cove"

# ------------------------------------------------------------------ the lie of the land
## The waterline: how far out (z) the sand goes at x. The bay curves out into two headlands.
static func shore(x: float) -> float:
	return maxf(-9.0 + sin(x * 0.11 + 0.6) * 1.1 + sin(x * 0.27) * 0.45 - pow(maxf(0.0, absf(x) - 30.0) / 30.0, 2.0) * 26.0, -88.0)

## The height of the sand and the sea bed.
static func sand(x: float, z: float) -> float:
	var d := shore(x) - z
	return maxf(0.03 - 0.036 * maxf(0.0, d + 5.0) - 0.004 * pow(maxf(0.0, d), 2.0), -5.0)

func local(p: Vector3) -> Vector3:
	return p - n.position

func _deck(x: float, z: float) -> bool:
	return JETTY.has_point(Vector2(x, z)) or HEAD.has_point(Vector2(x, z))

## Where you may walk: the beach, the shallows and the jetty. Also how high you stand.
func keep_in(p: Vector3) -> Vector3:
	var q := local(p)
	var j := JETTY.grow(-0.35)
	if on_jetty:
		if q.z > JETTY.end.y + 0.55:
			on_jetty = false
		else:
			if q.z < HEAD.end.y - 0.35:
				var h := HEAD.grow(-0.35)
				q.x = clampf(q.x, h.position.x, h.end.x)
				q.z = maxf(q.z, h.position.y)
			elif q.z < HEAD.end.y + 0.1 and (q.x < j.position.x or q.x > j.end.x):
				q.z = minf(q.z, HEAD.end.y - 0.36)
			else:
				q.x = clampf(q.x, j.position.x, j.end.x)
	elif q.x > JETTY.position.x and q.x < JETTY.end.x and q.z < JETTY.end.y + 0.55 and q.z > JETTY.end.y - 1.6 and not m.horse.ridden:
		on_jetty = true
	elif JETTY.grow(0.45).has_point(Vector2(q.x, q.z)):
		if q.z > JETTY.end.y - 0.4:
			q.z = JETTY.end.y + 0.45          # a horse stops at the planks
		else:
			q.x = JETTY.position.x - 0.46 if q.x < JETTY.get_center().x else JETTY.end.x + 0.46
	if on_jetty:
		q.y = lerpf(0.05, DECK, clampf((JETTY.end.y - q.z) / 2.4, 0.0, 1.0))
		return n.position + q
	var flat := Vector3(q.x, 0, q.z).limit_length(nb.REACH)
	flat.z = maxf(flat.z, shore(flat.x) - WADE)
	flat.y = sand(flat.x, flat.z)
	return n.position + flat

# ------------------------------------------------------------------ fishing
func sea_at(p: Vector3) -> bool:
	var q := local(p)
	return shore(q.x) - q.z > 1.2 and not _deck(q.x, q.z)

func is_deep(p: Vector3) -> bool:
	return local(p).z < -27.0

## Can you cast from here, looking that way?
func can_fish(pp: Vector3) -> bool:
	var q := local(pp)
	return (on_jetty and q.z < -12.0 or not on_jetty and q.z < shore(q.x) + 2.4) and not m.horse.ridden

## Where a cast from `from` lands, looking along `to`.
func cast(from: Vector3, to: Vector3) -> Vector3:
	var far := 6.4 if on_jetty else 5.6
	var side := 1.0 if local(from).x < JETTY.get_center().x else -1.0
	for way in [to, Vector3(to.x * 0.5, 0, -1).normalized(), Vector3(0, 0, -1), Vector3(-side, 0, -0.2).normalized()]:
		var at: Vector3 = from + (way as Vector3) * far
		if sea_at(at):
			return Vector3(at.x, LEVEL + 0.06, at.z)
	return Vector3(from.x, LEVEL + 0.06, from.z - far)

func in_ripples(p: Vector3) -> bool:
	return gone <= 0.0 and Vector2(p.x - ripples.global_position.x, p.z - ripples.global_position.z).length() < 2.7

func scatter(p: Vector3) -> void:
	if in_ripples(p):
		gone = 12.0
		_move_ripples()

func _move_ripples() -> void:
	var a := rng.randf_range(-1.25, 1.25)
	ripples.position = Vector3(HEAD.get_center().x + sin(a) * 8.6, LEVEL + 0.05, HEAD.position.y + 1.2 - cos(a) * 6.4)

# ------------------------------------------------------------------ coming and going
func arrive() -> void:
	on_jetty = false
	host["hello"] = 0
	Folk.dress_for(host["parts"], G.weather == "rain", G.season() == 3)
	refresh()
	tick(0.0)

func about() -> Dictionary:
	return G.PLACES["cove"]

func open_now() -> bool:
	return G.time >= float(about()["from"]) * 60.0 and G.time < float(about()["to"]) * 60.0

## Puts out whatever the tide has left.
func refresh() -> void:
	var left := G.shells_today(PLACES)
	shown = str(left) + str(G.day)
	for i in range(PLACES):
		var s: Node3D = shells[i]
		var id := ""
		for q in left:
			if int(q[0]) == i:
				id = q[1]
		s.visible = id != ""
		if s.get_meta("id", "") == id:
			continue
		s.set_meta("id", id)
		for c in s.get_children():
			if c.name != "Glint":
				c.queue_free()
		if id != "":
			var md := Critters.model(id)
			md.scale = Vector3.ONE * (0.40 if id in ["conch", "nautilus"] else 0.34)
			md.rotation = Vector3(-0.45 if id in ["cockle", "scallop", "sand_dollar"] else 0.0, i * 1.7, 0.12)
			s.add_child(md)

func _pick(i: int) -> void:
	var at := shells[i].global_position as Vector3
	var id := G.take_shell(i)
	if id == "":
		return
	m.sfx.play("pickup")
	m.sparks.burst("gold", at)
	m.player.do_swing()
	m.wild._show(id)
	refresh()

# ------------------------------------------------------------------ building it
func build(f: Dictionary, at: Node3D) -> void:
	n = at
	rng.seed = 31
	f["clear"] = [Rect2(-60, -60, 120, 67.5)]
	f["dry"] = func(x: float, z: float) -> bool: return z > maxf(shore(x) + 13.0, -30.0) and (z > 9.0 or absf(x) > 52.0)
	_beach()
	_sea()
	_jetty()
	_shack(f)
	_huts()
	_lighthouse()
	_bits()
	nb._paths(f, n, [Rect2(-1.3, 7.0, 2.6, 27.0)])
	for i in range(PLACES):
		var x := -31.0 + i * 3.25 + rng.randf_range(-0.9, 0.9)
		if absf(x - 12.0) < 2.4:
			x += 4.6
		var z := shore(x) + rng.randf_range(-0.6, 4.6)
		var s := Node3D.new()
		s.position = Vector3(x, sand(x, z) - 0.01, z)
		n.add_child(s)
		m.life._add_glint(s)
		(s.get_node("Glint") as Node3D).position.y = 0.42
		shells.append(s)
		var idx := i
		nb._spot(f, s.position, 2.1, "Pick up the shell", func(): _pick(idx), func(): return s.visible)["keen"] = true
	ripples = Node3D.new()
	n.add_child(ripples)
	for i in range(3):
		var t := TorusMesh.new()
		t.inner_radius = 0.965
		t.outer_radius = 1.0
		t.rings = 48
		t.ring_segments = 6
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.95, 1.0, 1.0, 0.6)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rings.append([B.mesh_inst(ripples, t, Vector3.ZERO, mt, Vector3.ZERO, false), mt])
	_move_ripples()

const SAND_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float frost = 0.0;
varying vec3 lp;
varying float cov;
void vertex() { lp = VERTEX; cov = COLOR.r; }
void fragment() {
	float n1 = texture(noise_tex, lp.xz * 0.02).r;
	float n2 = texture(noise_tex, lp.xz * 0.21).r;
	float n3 = texture(noise_tex, lp.xz * 1.9).r;
	float thick = cov + ((n2 - 0.5) * 0.9 + (n3 - 0.5) * 0.35) * (1.0 - smoothstep(0.80, 1.0, cov));
	//SOFT
	if (thick < (lp.z > -2.0 ? 0.78 : 0.5)) discard;
	float d = COLOR.g * 20.0 - 10.0;              // how far past the waterline
	vec3 c = mix(vec3(0.84, 0.67, 0.43), vec3(0.90, 0.76, 0.53), smoothstep(0.35, 0.65, n1));
	// soft ridges left by the wind
	float rid = sin(lp.z * 5.2 + sin(lp.x * 0.5) * 2.2 + n1 * 9.0) * 0.5 + 0.5;
	c *= 0.965 + 0.05 * rid;
	c *= 0.96 + 0.08 * n3;
	// the last wave leaves it dark and shiny
	float wet = smoothstep(-2.6 - n2 * 1.3, -0.9, d + 0.5 * sin(TIME * 0.55 + lp.x * 0.07));
	c = mix(c, c * vec3(0.72, 0.66, 0.60), wet * 0.75);
	// the tide line: a wandering ribbon of weed and crumbs
	float line = smoothstep(0.16, 0.0, abs(d + 4.1 + (n1 - 0.5) * 3.0 + sin(lp.x * 0.6) * 0.3) - 0.06) * step(0.5, n3);
	c = mix(c, vec3(0.50, 0.42, 0.28), line * 0.55);
	c = mix(c, vec3(0.93, 0.95, 0.98), frost * (1.0 - wet) * smoothstep(0.34, 0.6, n2));
	ALBEDO = c;
	NORMAL_MAP = texture(tex_n, lp.xz * 0.45).rgb;
	NORMAL_MAP_DEPTH = 0.35 * (1.0 - wet * 0.8);
	ROUGHNESS = mix(0.95, 0.30, wet);
	SPECULAR = mix(0.2, 0.5, wet);
}
"""

func _beach() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 1.0
	var x0 := -72.0
	var nx := 144
	var z0 := 13.0
	var nz := 100
	for j in range(nz + 1):
		for i in range(nx + 1):
			var x := x0 + i * step
			var z := z0 - j * step
			var edge := 8.0 + sin(x * 0.16) * 1.6 + sin(x * 0.4 + 1.0) * 0.7
			var cov := clampf((edge - z) * 0.28 + 0.5, 0.0, 1.0) * clampf((62.0 - absf(x)) * 0.14, 0.0, 1.0)
			st.set_color(Color(cov, clampf((shore(x) - z + 10.0) / 20.0, 0.0, 1.0), 0))
			st.add_vertex(Vector3(x, sand(x, z), z))
	for j in range(nz):
		for i in range(nx):
			var a := j * (nx + 1) + i
			for q in [a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2]:
				st.add_index(q)
	st.generate_normals()
	sand_mat = ShaderMaterial.new()
	sand_mat.shader = Shader.new()
	sand_mat.shader.code = SAND_CODE
	sand_mat.set_shader_parameter("tex_n", load("res://textures/ground_n.png"))
	sand_mat.set_shader_parameter("noise_tex", m.path_noise)
	var mesh := st.commit()
	B.mesh_inst(n, mesh, Vector3.ZERO, sand_mat, Vector3.ZERO, false)
	# where it thins out into the grass it's see-through, so it fades instead of ending in crumbs
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	var was := mesh.surface_get_arrays(0)
	var vs: PackedVector3Array = was[Mesh.ARRAY_VERTEX]
	var cs: PackedColorArray = was[Mesh.ARRAY_COLOR]
	var ids: PackedInt32Array = was[Mesh.ARRAY_INDEX]
	for t in range(0, ids.size(), 3):
		var low := minf(cs[ids[t]].r, minf(cs[ids[t + 1]].r, cs[ids[t + 2]].r))
		var high := maxf(cs[ids[t]].r, maxf(cs[ids[t + 1]].r, cs[ids[t + 2]].r))
		if low > 0.999 or high < 0.001 or vs[ids[t]].z < -2.0:
			continue
		for k in range(3):
			rim.set_color(cs[ids[t + k]])
			rim.add_vertex(vs[ids[t + k]] + Vector3(0, 0.004, 0))
	rim.generate_normals()
	rim_mat = sand_mat.duplicate()
	rim_mat.shader = Shader.new()
	rim_mat.shader.code = SAND_CODE.replace("	//SOFT\n", "	ALPHA = smoothstep(0.22, 0.80, thick);\n").replace("(lp.z > -2.0 ? 0.78 : 0.5)", "0.2")
	B.mesh_inst(n, rim.commit(), Vector3.ZERO, rim_mat, Vector3.ZERO, false)

const SEA_CODE := """
shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;
uniform sampler2D wave_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform vec3 at;
uniform float far = 0.0;
uniform float night = 0.0;
uniform float grey = 0.0;
varying vec3 lp;
varying float lift;
float shore(float x) {
	float q = max(0.0, abs(x) - 30.0) / 30.0;
	return max(-9.0 + sin(x * 0.11 + 0.6) * 1.1 + sin(x * 0.27) * 0.45 - q * q * 26.0, -88.0);
}
void vertex() {
	lp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - at;
	float d = shore(lp.x) - lp.z;
	float w = sin(lp.z * 0.55 + TIME * 1.1 + sin(lp.x * 0.12) * 1.5) * 0.6 + sin(lp.z * 0.23 + lp.x * 0.15 + TIME * 0.7) * 0.4;
	lift = w;
	VERTEX.y += (1.0 - far) * (0.045 * sin(TIME * 0.55 + lp.x * 0.07) + w * 0.10 * smoothstep(1.0, 16.0, d));
}
void fragment() {
	float d = shore(lp.x) - lp.z;
	vec2 uv1 = lp.xz * 0.045 + TIME * vec2(0.010, 0.013);
	vec2 uv2 = lp.xz * 0.11 - TIME * vec2(0.012, 0.009);
	vec3 nm = (texture(wave_n, uv1).rgb + texture(wave_n, uv2).rgb) * 0.5;
	NORMAL_MAP = nm;
	float away = smoothstep(30.0, 260.0, length(lp));
	NORMAL_MAP_DEPTH = mix(0.38, 0.10, away);
	vec3 c = mix(vec3(0.36, 0.80, 0.76), vec3(0.10, 0.55, 0.66), smoothstep(0.5, 11.0, d));
	c = mix(c, vec3(0.05, 0.34, 0.54), smoothstep(9.0, 46.0, d));
	c += 0.035 * lift;
	// patches of weed and sand showing through, further out
	float patch_ = smoothstep(0.50, 0.62, texture(wave_n, lp.xz * 0.006).r);
	c = mix(c, c * vec3(0.72, 0.86, 0.92), patch_ * smoothstep(8.0, 20.0, d) * (1.0 - away));
	// lines of foam that roll in, break up and fade on the sand
	float wob = (nm.r - 0.5) * 3.4 + sin(lp.x * 0.35 + TIME * 0.3) * 0.5;
	float foam = 0.0;
	for (int i = 0; i < 3; i++) {
		float ph = fract(TIME * 0.055 + float(i) / 3.0);
		float at_d = mix(13.0, 0.1, ph);
		float e = (d + wob) - at_d;
		float body = smoothstep(-0.10, 0.05, e) * smoothstep(1.6, 0.1, e);
		foam = max(foam, body * smoothstep(0.0, 0.35, ph) * (1.0 - 0.35 * smoothstep(0.9, 1.0, ph)));
	}
	float lace = smoothstep(0.42, 0.56, texture(wave_n, lp.xz * 0.35 + TIME * 0.02).g);
	foam *= 0.55 + 0.45 * lace;
	// the edge itself
	float bed = 0.03 - 0.036 * max(0.0, d + 5.0) - 0.004 * pow(max(0.0, d), 2.0);
	float deep = lp.y - bed;
	foam = max(foam, smoothstep(0.075, 0.02, deep + (nm.g - 0.5) * 0.06) * 0.9);
	foam *= 1.0 - far;
	// sunlight glittering far out
	float glit = smoothstep(0.69, 0.74, texture(wave_n, lp.xz * 0.07 + TIME * vec2(0.006, 0.004)).r);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	c = mix(c, vec3(dot(c, vec3(0.3, 0.5, 0.2))) * vec3(0.92, 1.0, 1.05), grey * 0.45);
	ALBEDO = mix(c * (1.0 - fres * 0.2), vec3(0.96, 0.985, 0.98), clamp(foam + glit * 0.25 * (1.0 - grey), 0.0, 1.0));
	ALPHA = max(far, clamp(max(mix(0.45, 0.97, smoothstep(0.05, 0.9, deep)), foam), 0.0, 1.0) * smoothstep(0.0, 0.03, deep));
	ROUGHNESS = mix(0.16, 0.85, foam);
	SPECULAR = mix(0.35, 0.6, fres);
}
"""
var sea_mats: Array = []

func _sea() -> void:
	var wn := NoiseTexture2D.new()
	wn.width = 512
	wn.height = 512
	wn.seamless = true
	wn.as_normal_map = true
	wn.bump_strength = 6.0
	wn.generate_mipmaps = true
	var wf := FastNoiseLite.new()
	wf.frequency = 0.03
	wf.fractal_octaves = 3
	wn.noise = wf
	var sh := Shader.new()
	sh.code = SEA_CODE
	for q in [[Vector2(180, 92), Vector2i(150, 110), Vector3(0, LEVEL, -50), 0.0], [Vector2(2000, 1100), Vector2i(4, 4), Vector3(0, LEVEL - 0.22, -555), 1.0]]:
		var pm := PlaneMesh.new()
		pm.size = q[0]
		pm.subdivide_width = q[1].x
		pm.subdivide_depth = q[1].y
		var mt := ShaderMaterial.new()
		mt.shader = sh
		mt.set_shader_parameter("wave_n", wn)
		mt.set_shader_parameter("at", n.position)
		mt.set_shader_parameter("far", q[3])
		var mi := B.mesh_inst(n, pm, q[2], mt, Vector3.ZERO, false)
		mi.custom_aabb = AABB(Vector3(-1000, -2, -600), Vector3(2000, 4, 1200))
		sea_mats.append(mt)
	# rocks along the foot of both headlands
	for k in range(46):
		var sx := -1.0 if k % 2 else 1.0
		var x: float = sx * rng.randf_range(40.0, 88.0)
		var s := rng.randf_range(0.7, 2.4)
		var r := B.mesh_inst(n, Nature.pebble(k % 5), Vector3(x, rng.randf_range(-0.5, 0.0), shore(x) + rng.randf_range(-4.0, 4.0)), B.tmat("stone", ["cbbfae", "b9b0a4", "d8cbb4"][k % 3], 0.4, 0.95), Vector3(0, rng.randf() * TAU, 0))
		r.scale = Vector3(s * 1.3, s, s * 1.2) * 1.7

func _plank(x: float, y: float, z: float, w: float, k: int) -> void:
	B.mesh_inst(n, B.round_box(Vector3(w, 0.09, 0.27), 0.03), Vector3(x, y, z), B.mat(["e0b684", "d9a875", "e6c090"][k * 5 % 3], 0.8), Vector3(0, sin(k * 2.7) * 0.012, 0))

func _jetty() -> void:
	var pile := B.mat("c98f5c", 0.85)
	var cap := B.mat("fdf6e6", 0.7)
	var cx := JETTY.get_center().x
	# the ramp up from the sand
	for k in range(8):
		var t := (k + 0.5) / 8.0
		_plank(cx, lerpf(0.02, DECK - 0.05, t), JETTY.end.y - t * 2.3, JETTY.size.x + 0.05 * (k % 2), k)
	var z := JETTY.end.y - 2.5
	var k := 0
	while z > HEAD.end.y:
		_plank(cx, DECK - 0.05, z, JETTY.size.x + 0.06 * (k % 2), k)
		z -= 0.285
		k += 1
	while z > HEAD.position.y:
		_plank(HEAD.get_center().x, DECK - 0.05, z, HEAD.size.x + 0.06 * (k % 2), k)
		z -= 0.285
		k += 1
	for sx in [-1.0, 1.0]:
		B.mesh_inst(n, B.round_box(Vector3(0.14, 0.16, 26.0), 0.05), Vector3(cx + sx * 1.05, DECK - 0.18, -20.6), pile)
	for j in range(8):
		for sx in [-1.0, 1.0]:
			var p := Vector3(cx + sx * 1.38, 0, -7.9 - j * 3.3)
			B.mesh_inst(n, B.round_cyl(0.12, 0.15, 3.4, 16), p + Vector3(0, -0.15, 0), pile)
			B.sphere(n, 0.145, p + Vector3(0, 1.56, 0), cap, Vector3(1, 0.6, 1), 18)
	for p in [Vector3(HEAD.position.x, 0, HEAD.position.y), Vector3(HEAD.end.x, 0, HEAD.position.y), Vector3(HEAD.position.x, 0, HEAD.end.y), Vector3(HEAD.end.x, 0, HEAD.end.y), Vector3(cx, 0, HEAD.position.y)]:
		B.mesh_inst(n, B.round_cyl(0.13, 0.16, 4.0, 16), p + Vector3(0, -0.3, 0), pile)
		B.sphere(n, 0.155, p + Vector3(0, 1.72, 0), cap, Vector3(1, 0.6, 1), 18)
	# rope slung from post to post
	var rope := B.mat("e8cf9f", 0.95)
	for sx in [-1.0, 1.0]:
		for j in range(6):
			_rope(Vector3(cx + sx * 1.38, 1.36, -7.9 - j * 3.3), Vector3(cx + sx * 1.38, 1.36, -11.2 - j * 3.3), rope)
	# a lantern on the last post, a bench, a crate and a bucket
	var g := Node3D.new()
	g.position = Vector3(HEAD.end.x, 0, HEAD.position.y)
	n.add_child(g)
	B.mesh_inst(g, B.round_cyl(0.06, 0.08, 2.0, 14), Vector3(0, 2.5, 0), B.mat("fdf6e6", 0.7))
	B.cyl(g, 0.17, 0.17, 0.34, Vector3(0, 3.55, 0), m.window_mat, Vector3.ZERO, 18)
	B.cyl(g, 0.04, 0.27, 0.2, Vector3(0, 3.82, 0), B.mat("4f93b8", 0.5), Vector3.ZERO, 20)
	B.cyl(g, 0.2, 0.2, 0.06, Vector3(0, 3.35, 0), B.mat("4f93b8", 0.5), Vector3.ZERO, 20)
	nb._lamp(g, Vector3(0, 3.2, 0.6), 11.0, 2.0)
	var bn := Node3D.new()
	bn.position = Vector3(9.3, DECK, -33.4)
	bn.rotation.y = -PI / 2.0
	n.add_child(bn)
	B.mesh_inst(bn, B.round_box(Vector3(1.7, 0.08, 0.46), 0.035), Vector3(0, 0.45, 0), B.mat("4f93b8", 0.75))
	for sx in [-0.65, 0.65]:
		B.mesh_inst(bn, B.round_box(Vector3(0.09, 0.44, 0.40), 0.03), Vector3(sx, 0.22, 0), B.mat("fdf6e6", 0.75))
	nb._crate(n, Vector3(14.7, DECK, -31.9), 0.3)
	B.cyl(n, 0.19, 0.15, 0.30, Vector3(13.9, DECK + 0.15, -31.6), B.mat("f3cf6a", 0.5), Vector3.ZERO, 22)
	B.cyl(n, 0.17, 0.17, 0.02, Vector3(13.9, DECK + 0.28, -31.6), B.mat("7fc6d8", 0.08), Vector3.ZERO, 22)

func _rope(a: Vector3, b: Vector3, mt: Material) -> void:
	var last := a
	for k in range(1, 9):
		var t := k / 8.0
		var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.26, 0)
		var s := B.cyl(n, 0.028, 0.028, last.distance_to(p) + 0.03, (last + p) * 0.5, mt, Vector3.ZERO, 8)
		s.basis = Basis(Quaternion(Vector3.UP, (p - last).normalized()))
		last = p

func _shack(f: Dictionary) -> void:
	var h := Node3D.new()
	h.position = SHACK
	h.rotation.y = 0.55
	n.add_child(h)
	var wall := B.mat("7fc4cf", 0.8)
	var wall2 := B.mat("8fd0d8", 0.8)
	var white := B.mat("fdf8ec", 0.7)
	var wood := B.mat("d9a875", 0.8)
	# a deck, then walls of painted boards with a wide hatch in the front
	for k in range(15):
		B.mesh_inst(h, B.round_box(Vector3(0.38, 0.12, 6.0), 0.03), Vector3(-2.8 + k * 0.4, 0.16, 0.6), B.mat(["e0b684", "d9a875", "e6c090"][k * 5 % 3], 0.85))
	for k in range(13):
		var x := -2.4 + k * 0.4
		var mt: Material = wall if k % 2 else wall2
		B.mesh_inst(h, B.round_box(Vector3(0.385, 3.1, 0.12), 0.03), Vector3(x, 1.7, -2.0), mt)
		if absf(x) > 1.7:
			B.mesh_inst(h, B.round_box(Vector3(0.385, 3.1, 0.12), 0.03), Vector3(x, 1.7, 1.2), mt)
		else:
			B.mesh_inst(h, B.round_box(Vector3(0.385, 1.05, 0.12), 0.03), Vector3(x, 0.72, 1.2), mt)
			B.mesh_inst(h, B.round_box(Vector3(0.385, 0.5, 0.12), 0.03), Vector3(x, 3.0, 1.2), mt)
	for k in range(8):
		for sx in [-2.55, 2.55]:
			B.mesh_inst(h, B.round_box(Vector3(0.12, 3.1, 0.385), 0.03), Vector3(sx, 1.7, -1.8 + k * 0.4), wall if k % 2 else wall2)
	B.box(h, Vector3(4.9, 0.05, 3.0), Vector3(0, 0.24, -0.4), wood)
	Roofs.gable(h, 5.3, 3.5, 1.5, 3.2, wall, "f0825e", 0.45)
	# the counter, and a striped awning over it
	B.mesh_inst(h, B.round_box(Vector3(3.7, 0.11, 0.85), 0.04), Vector3(0, 1.28, 1.35), B.mat("c98f5c", 0.6))
	for k in range(9):
		B.mesh_inst(h, B.round_box(Vector3(0.44, 0.06, 1.4), 0.025), Vector3(-1.76 + k * 0.44, 2.92, 1.85), B.mat("f0705e" if k % 2 == 0 else "fffaf0", 0.9), Vector3(0.38, 0, 0))
		B.cyl(h, 0.22, 0.22, 0.05, Vector3(-1.76 + k * 0.44, 2.64, 2.49), B.mat("f0705e" if k % 2 == 0 else "fffaf0", 0.9), Vector3(PI / 2.0, 0, 0), 20)
	for sx in [-1.95, 1.95]:
		B.mesh_inst(h, B.round_box(Vector3(0.16, 1.7, 0.18), 0.04), Vector3(sx, 2.0, 1.22), white)
	# the sign: a cheerful red crab
	var sg := Node3D.new()
	sg.position = Vector3(0, 3.92, 2.34)
	h.add_child(sg)
	B.mesh_inst(sg, B.round_box(Vector3(3.3, 0.72, 0.12), 0.06), Vector3.ZERO, white)
	B.mesh_inst(sg, B.round_box(Vector3(3.1, 0.54, 0.12), 0.05), Vector3(0, 0, 0.02), B.mat("3f8fa8", 0.8))
	nb._lbl(sg, "The Crab Shack", Vector3(0, 0, 0.09), 0.0050, "fffaf0", "1f5468")
	var cr := _crab()
	cr.position = Vector3(0, 0.36, 0.05)
	cr.scale = Vector3.ONE * 1.9
	sg.add_child(cr)
	# on the counter: lemonade, a jar of wafers, paper cones of chips
	B.cyl(h, 0.13, 0.11, 0.34, Vector3(-1.2, 1.51, 1.4), B.mat("ffe58a", 0.1), Vector3.ZERO, 20)
	B.sphere(h, 0.07, Vector3(-1.16, 1.70, 1.42), B.mat("f6cf3a", 0.5), Vector3(1.1, 0.8, 1), 14)
	for k in range(3):
		var c := Vector3(1.05 + k * 0.28, 1.50, 1.45)
		B.cyl(h, 0.11, 0.05, 0.26, c, B.mat(["f0705e", "fffaf0", "4f93b8"][k], 0.9), Vector3.ZERO, 16)
		for q in range(6):
			B.mesh_inst(h, B.round_box(Vector3(0.03, 0.20, 0.03), 0.01), c + Vector3(cos(q * 2.1) * 0.05, 0.15, sin(q * 2.1) * 0.05), B.mat("f6c453", 0.8), Vector3(sin(q) * 0.3, 0, cos(q) * 0.3))
	# shelves of jars behind, a life ring and nets on the side
	B.mesh_inst(h, B.round_box(Vector3(4.4, 0.07, 0.34), 0.03), Vector3(0, 2.15, -1.75), wood)
	for k in range(8):
		B.cyl(h, 0.10, 0.10, 0.28, Vector3(-1.85 + k * 0.53, 2.33, -1.75), B.mat(["ffd9a0", "ff9fb0", "a9dcc8", "ffe58a"][k % 4], 0.15), Vector3.ZERO, 16)
		B.cyl(h, 0.075, 0.075, 0.05, Vector3(-1.85 + k * 0.53, 2.49, -1.75), white, Vector3.ZERO, 16)
	for k in range(12):
		var a := k * TAU / 12.0
		B.sphere(h, 0.15, Vector3(2.70, 1.95 + cos(a) * 0.42, -0.5 + sin(a) * 0.42), B.mat("f0705e" if k % 3 == 0 else "fffaf0", 0.6), Vector3(0.75, 1, 1), 14)
	B.solid(h, Vector3(5.4, 4, 3.5), Vector3(0, 2, -0.4))
	nb._lamp(h, Vector3(0, 2.6, 2.3), 8.0, 1.8)
	nb._lamp(h, Vector3(0, 2.4, -0.3), 4.5, 1.5)
	# two stools made from barrels and a table under a brolly
	var mk := Ornaments.new()
	var t := mk.make("gtable", ["4f9fc4", "fffaf0"])
	t.position = Vector3(-8.6, 0.0, 1.4)
	t.rotation.y = 0.4
	n.add_child(t)
	B.solid_cyl(n, 1.0, 1.6, Vector3(-8.6, 0.8, 1.4))
	nb._barrel(n, Vector3(-17.3, 0, 5.1))
	nb._crate(n, Vector3(-16.2, 0, 5.8), 0.4)
	# Nell leans out beside the hatch
	host = nb.town.person(h, "nell", Vector3(0.0, 0.56, 0.62), 0.0)
	nb._spot(f, SHACK + Vector3(1.9, 0, 2.8).rotated(Vector3.UP, 0.0), 2.9, "The Crab Shack", func(): _serve(), func(): return host["node"].visible)
	f["host"] = host

func _serve() -> void:
	host["parts"]["talk"] = 2.0
	host["parts"]["joy"] = 1.4
	m.sfx.speak("nell", 1.3)
	m.hud.open("place")

func _huts() -> void:
	var cols := [["f0825e", "fffaf0"], ["f3cf6a", "fffaf0"], ["7fbf9a", "fffaf0"], ["6fa8d8", "fffaf0"], ["e88fb0", "fffaf0"]]
	for k in range(5):
		var h := Node3D.new()
		h.position = Vector3(18.2 + k * 3.55, 0, 3.4 - k * k * 0.20)
		h.rotation.y = PI + 0.30 + k * 0.05
		n.add_child(h)
		for q in range(7):
			B.mesh_inst(h, B.round_box(Vector3(0.345, 2.7, 0.12), 0.03), Vector3(-1.05 + q * 0.35, 1.65, 1.1), B.mat(cols[k][q % 2], 0.85))
			B.mesh_inst(h, B.round_box(Vector3(0.345, 2.7, 0.12), 0.03), Vector3(-1.05 + q * 0.35, 1.65, -1.1), B.mat(cols[k][q % 2], 0.85))
			for sx in [-1.2, 1.2]:
				B.mesh_inst(h, B.round_box(Vector3(0.12, 2.7, 0.345), 0.03), Vector3(sx, 1.65, -1.0 + q * 0.333), B.mat(cols[k][q % 2], 0.85))
		Roofs.gable(h, 2.5, 2.5, 1.15, 3.0, B.mat(cols[k][0], 0.85), ["6f9fae", "c9705a", "e0a24a", "8d62a8", "5f9f8a"][k], 0.35)
		B.mesh_inst(h, B.round_box(Vector3(1.0, 1.95, 0.1), 0.04), Vector3(0, 1.35, 1.19), B.mat("fdf8ec", 0.7))
		B.mesh_inst(h, B.round_box(Vector3(0.84, 1.8, 0.1), 0.04), Vector3(0, 1.32, 1.23), B.mat(cols[k][0], 0.7))
		B.cyl(h, 0.15, 0.15, 0.05, Vector3(0, 1.85, 1.28), m.window_mat, Vector3(PI / 2.0, 0, 0), 20)
		B.sphere(h, 0.05, Vector3(0.28, 1.25, 1.32), B.mat("e2b855", 0.3, 0.6), Vector3.ONE, 12)
		for q in range(3):
			B.mesh_inst(h, B.round_box(Vector3(1.5, 0.10, 0.34), 0.03), Vector3(0, 0.32 - q * 0.11, 1.45 + q * 0.33), B.mat("d9a875", 0.85))
		for sx in [-0.95, 0.95]:
			for sz in [-0.9, 0.9]:
				B.mesh_inst(h, B.round_cyl(0.11, 0.13, 0.5, 12), Vector3(sx, 0.15, sz), B.mat("c98f5c", 0.85))
		B.solid(h, Vector3(2.6, 4, 2.5), Vector3(0, 2, 0))
	nb._bunting(n, Vector3(18.6, 3.7, 1.9), Vector3(31.4, 3.7, -1.6), 0.7)

func _lighthouse() -> void:
	var g := Node3D.new()
	g.position = Vector3(-45, 0, -52)
	n.add_child(g)
	for k in range(22):
		var a := k * 2.4
		var r := 1.5 * sqrt(float(k)) * 0.9
		var s := rng.randf_range(1.5, 2.6) * (1.25 - r * 0.07)
		var p := B.mesh_inst(g, Nature.pebble(k % 5), Vector3(cos(a) * r, -0.4 - r * 0.06, sin(a) * r * 0.9), B.tmat("stone", ["cbbfae", "b9b0a4", "d8cbb4"][k % 3], 0.35, 0.95), Vector3(0, a, 0))
		p.scale = Vector3(s * 1.3, s * 1.1, s * 1.2) * 1.5
	var red := B.mat("e8604c", 0.6)
	var white := B.mat("fdf8ec", 0.65)
	var h := 1.2
	for k in range(6):
		var r0 := 2.35 - k * 0.19
		B.mesh_inst(g, B.round_cyl(r0 - 0.19, r0, 2.1, 40), Vector3(0, h + 1.05, 0), white if k % 2 == 0 else red)
		h += 2.0
	B.mesh_inst(g, B.round_cyl(1.9, 1.5, 0.35, 40), Vector3(0, h + 0.15, 0), B.mat("5b7a8a", 0.6))
	for k in range(16):
		var a := k * TAU / 16.0
		B.cyl(g, 0.035, 0.035, 0.75, Vector3(cos(a) * 1.72, h + 0.65, sin(a) * 1.72), white, Vector3.ZERO, 8)
	var hoop := TorusMesh.new()
	hoop.inner_radius = 1.68
	hoop.outer_radius = 1.77
	B.mesh_inst(g, hoop, Vector3(0, h + 1.02, 0), white)
	lamp_mat = StandardMaterial3D.new()
	lamp_mat.albedo_color = Color("fff2cf")
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color("ffdf9a")
	B.mesh_inst(g, B.round_cyl(0.95, 0.95, 1.5, 28), Vector3(0, h + 1.0, 0), lamp_mat)
	for k in range(8):
		var a := k * TAU / 8.0
		B.cyl(g, 0.045, 0.045, 1.5, Vector3(cos(a) * 0.98, h + 1.0, sin(a) * 0.98), B.mat("5b7a8a", 0.5), Vector3.ZERO, 8)
	B.mesh_inst(g, B.round_cyl(0.12, 1.32, 1.0, 36), Vector3(0, h + 2.2, 0), red)
	B.sphere(g, 0.2, Vector3(0, h + 2.8, 0), B.mat("f3cf6a", 0.4), Vector3.ONE, 18)
	B.mesh_inst(g, B.round_box(Vector3(1.0, 1.9, 0.3), 0.14), Vector3(1.15, 2.1, 1.92), B.mat("4f93b8", 0.7), Vector3(0, 0.55, 0))
	for k in range(3):
		B.cyl(g, 0.28, 0.28, 0.2, Vector3(1.1 - k * 0.1, 4.6 + k * 2.6, 1.78 - k * 0.2), m.window_mat, Vector3(PI / 2.0, 0.55, 0), 20)
	# its beam goes round after dark
	beam = Node3D.new()
	beam.position = Vector3(0, h + 1.0, 0)
	g.add_child(beam)
	var bm := ShaderMaterial.new()
	bm.shader = Shader.new()
	bm.shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
uniform float amt = 0.0;
void fragment() {
	float along = UV.y;
	ALBEDO = vec3(1.0, 0.86, 0.58);
	ALPHA = amt * 0.30 * pow(clamp(1.0 - along, 0.0, 1.0), 1.6) * smoothstep(0.0, 0.25, UV.x) * smoothstep(1.0, 0.75, UV.x);
}
"""
	for sd in [0.0, PI]:
		for tilt in [0.0, PI / 2.0]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v in [[-0.5, 1.0, 0, 0], [0.5, 1.0, 1, 0], [4.5, 70.0, 1, 1], [-0.5, 1.0, 0, 0], [4.5, 70.0, 1, 1], [-4.5, 70.0, 0, 1]]:
				st.set_uv(Vector2(v[2], v[3]))
				st.add_vertex(Vector3(v[0], 0, v[1]))
			var mi := B.mesh_inst(beam, st.commit(), Vector3.ZERO, bm, Vector3.ZERO, false)
			mi.basis = Basis(Vector3.UP, sd) * Basis(Vector3.BACK, tilt)
	beam.set_meta("mat", bm)

func _crab() -> Node3D:
	var c := Node3D.new()
	var red := B.mat("ee6a50", 0.45)
	B.sphere(c, 0.15, Vector3(0, 0.12, 0), red, Vector3(1.25, 0.72, 0.9), 24)
	for sx in [-1.0, 1.0]:
		for k in range(3):
			var l := B.capsule(c, 0.018, 0.16, Vector3(sx * (0.20 + 0.01 * k), 0.07, -0.07 + k * 0.07), red, Vector3(0, 0, sx * 0.9))
			l.name = "Leg"
		B.capsule(c, 0.026, 0.15, Vector3(sx * 0.19, 0.13, 0.12), red, Vector3(0.9, sx * 0.5, 0))
		B.sphere(c, 0.062, Vector3(sx * 0.22, 0.17, 0.20), red, Vector3(0.9, 1.1, 0.7), 16)
		B.sphere(c, 0.035, Vector3(sx * 0.255, 0.235, 0.21), red, Vector3(0.55, 1.2, 0.6), 12).rotation.z = sx * 0.4
		B.cyl(c, 0.012, 0.014, 0.09, Vector3(sx * 0.06, 0.24, 0.07), red, Vector3.ZERO, 8)
		B.sphere(c, 0.037, Vector3(sx * 0.06, 0.295, 0.075), B.mat("fffdf6", 0.25), Vector3.ONE, 14)
		B.sphere(c, 0.022, Vector3(sx * 0.06, 0.297, 0.102), B.mat("33241f", 0.15), Vector3.ONE, 12)
	B.no_gi(c)
	return c

func _gull(flying: bool) -> Dictionary:
	var g := Node3D.new()
	n.add_child(g)
	var white := B.mat("fffdf8", 0.7)
	var grey := B.mat("b9c6d0", 0.75)
	B.sphere(g, 0.17, Vector3(0, 0, 0), white, Vector3(0.85, 0.82, 1.5), 22)
	B.sphere(g, 0.115, Vector3(0, 0.13, 0.20), white, Vector3.ONE, 20)
	B.cyl(g, 0.008, 0.032, 0.13, Vector3(0, 0.12, 0.35), B.mat("f6b03c", 0.5), Vector3(PI / 2.0, 0, 0), 12)
	B.sphere(g, 0.10, Vector3(0, 0.02, -0.27), B.mat("5f6f7c", 0.8), Vector3(0.8, 0.28, 1.4), 14)
	for sx in [-1.0, 1.0]:
		B.sphere(g, 0.016, Vector3(sx * 0.085, 0.16, 0.265), B.mat("2b2420", 0.2), Vector3.ONE, 10)
	var wings := []
	for sx in [-1.0, 1.0]:
		var piv := Node3D.new()
		piv.position = Vector3(sx * 0.10, 0.06, 0.02)
		g.add_child(piv)
		if flying:
			B.sphere(piv, 0.20, Vector3(sx * 0.27, 0, 0), grey, Vector3(1.6, 0.13, 0.72), 18)
			B.sphere(piv, 0.14, Vector3(sx * 0.62, 0, -0.05), B.mat("5f6f7c", 0.8), Vector3(1.5, 0.12, 0.55), 16).rotation.y = sx * 0.35
		else:
			B.sphere(piv, 0.16, Vector3(sx * 0.035, -0.02, -0.06), grey, Vector3(0.28, 0.66, 1.45), 18)
			B.cyl(g, 0.011, 0.011, 0.17, Vector3(sx * 0.055, -0.19, 0.0), B.mat("f6b03c", 0.6), Vector3.ZERO, 8)
			B.sphere(g, 0.034, Vector3(sx * 0.055, -0.27, 0.025), B.mat("f6b03c", 0.6), Vector3(1, 0.3, 1.5), 10)
		wings.append([piv, sx])
	B.no_gi(g)
	return {"node": g, "wings": wings, "fly": flying, "a": rng.randf() * TAU, "r": rng.randf_range(9.0, 20.0), "y": rng.randf_range(7.0, 12.0), "v": rng.randf_range(0.16, 0.26)}

func _bits() -> void:
	for k in range(4):
		gulls.append(_gull(true))
	for q in [[Vector3(HEAD.position.x, 2.05, HEAD.position.y), 0.6], [Vector3(-9.0, 0.30, -7.2), 2.6], [Vector3(-10.3, 0.30, -6.6), 1.5], [Vector3(-13.9, 5.18, 0.9), 0.5]]:
		var g := _gull(false)
		(g["node"] as Node3D).position = q[0]
		(g["node"] as Node3D).rotation.y = q[1]
		g["home"] = q[1]
		gulls.append(g)
	for q in [Vector3(26, 0, -10), Vector3(-25, 0, -7.5), Vector3(4.5, 0, -6.5)]:
		var c := _crab()
		n.add_child(c)
		crabs.append({"node": c, "home": q, "x": 0.0, "dir": 1.0, "t": rng.randf_range(0.0, 3.0)})
	# rock pools on the right
	var at := Vector3(27.5, 0, -11.5)
	for k in range(15):
		var a := k * 2.4
		var r := 0.95 * sqrt(float(k))
		var s := rng.randf_range(0.5, 1.15)
		B.mesh_inst(n, Nature.pebble(k % 5), at + Vector3(cos(a) * r, -0.12, sin(a) * r * 0.8), B.tmat("stone", ["b9a994", "cbbfae", "a89c8e"][k % 3], 0.5, 0.95), Vector3(0, a, 0)).scale = Vector3(1.4, 0.75, 1.2) * s * 0.85
	B.solid_cyl(n, 2.4, 1.5, at + Vector3(0, 0.5, 0))
	for k in range(7):
		var a := k * 2.4 + 0.5
		var sp := at + Vector3(cos(a) * 3.3, 0.02, sin(a) * 2.5)
		sp.y = sand(sp.x, sp.z) + 0.03
		_star(sp, ["f0825e", "f3b84a", "e0708e"][k % 3], a)
	# a parasol or two, towels, a sandcastle and a boat hauled up out of the way
	var mk := Ornaments.new()
	for q in [[Vector3(-4.6, 0, -0.5), ["f0825e", "fffaf0"]], [Vector3(20.0, 0, -4.2), ["4f9fc4", "fffaf0"]]]:
		var p := mk.make("beachbrolly", q[1])
		p.position = q[0]
		p.rotation.y = 0.5
		p.scale = Vector3.ONE * 1.2
		n.add_child(p)
		B.solid_cyl(n, 0.12, 2.0, q[0] + Vector3(0, 1, 0))
		for k in range(2):
			var tw := Node3D.new()
			tw.position = q[0] + Vector3(1.4 + k * 1.15, 0.035, -0.5 - k * 0.15)
			tw.rotation.y = 0.12 - k * 0.2
			n.add_child(tw)
			for j in range(6):
				B.mesh_inst(tw, B.round_box(Vector3(0.9, 0.022, 0.30), 0.01), Vector3(0, 0, -0.75 + j * 0.30), B.mat((q[1] as Array)[j % 2] if k == 0 else ["f6cf5a", "fffaf0"][j % 2], 1.0))
	_castle(Vector3(1.5, 0, -3.4))
	m._rowboat(n, Vector3(-22.5, 0.06, -2.6), 0.9, "4f93b8").scale = Vector3.ONE * 1.35
	# driftwood
	for q in [[Vector3(7.2, 0.10, -2.0), 0.5, 2.4], [Vector3(-19.5, 0.10, -6.3), -0.4, 3.0]]:
		var w := B.mat("d9c6a8", 0.95)
		var d := Node3D.new()
		d.position = q[0]
		d.rotation.y = q[1]
		n.add_child(d)
		Critters._tube(d, [Vector3(-q[2] * 0.5, 0, 0), Vector3(-0.3, 0.06, 0.08), Vector3(q[2] * 0.3, 0.05, -0.04), Vector3(q[2] * 0.5, 0.14, 0.1)], 0.15, 0.08, w, 14)
		Critters._tube(d, [Vector3(0.2, 0.05, 0), Vector3(0.45, 0.28, -0.14), Vector3(0.55, 0.48, -0.12)], 0.06, 0.03, w, 10)
	# marram grass on the dunes
	var tufts := []
	for k in range(900):
		var x := rng.randf_range(-48, 48)
		var z := 8.4 + sin(x * 0.16) * 1.6 + sin(x * 0.4 + 1.0) * 0.7 + rng.randfn(0.0, 1.15)
		if absf(x) < 2.4 or Vector2(x + 14.5, z - 1.5).length() < 4.0:
			continue
		var s := rng.randf_range(0.9, 1.7)
		tufts.append([Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 1.5, s)), Vector3(x, 0, z)), Color("c9cf86").lerp(Color("a3bd72"), rng.randf()).srgb_to_linear()])
	var dry := []
	for q in tufts:   # it stands pale and dry through the winter
		dry.append([q[0], (q[1] as Color).lerp(Color("f2dfc4").srgb_to_linear() * 1.15, 0.85)])
	for q in [tufts, dry]:
		var gi := Nature.scatter(n, B.grass_tuft(0.5, 0.42), q, m.grass_mat)
		gi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		marram.append(gi)
	# pink thrift among it
	for k in range(9):
		var x := -32.0 + k * 8.0
		if absf(x) > 3.0 and absf(x + 16.0) > 3.0:
			Nature.wild(n, Vector3(x, 0, 9.0 + sin(x * 0.16) * 1.6), 1.0, 22, 0.34, "round", ["ff9fc4", "f7b4d4", "fff0f6"])

func _star(p: Vector3, hex: String, turn: float) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = turn
	n.add_child(g)
	for k in range(5):
		var a := k * TAU / 5.0
		B.sphere(g, 0.10, Vector3(sin(a) * 0.10, 0, cos(a) * 0.10), B.mat(hex, 0.8), Vector3(0.55, 0.32, 1.35), 14).rotation.y = a
	B.sphere(g, 0.07, Vector3(0, 0.01, 0), B.mat(hex, 0.8), Vector3(1, 0.5, 1), 14)

func _castle(p: Vector3) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = 0.35
	n.add_child(g)
	var s := B.mat("f0d6a2", 1.0)
	B.sphere(g, 0.95, Vector3(0, -0.05, 0), s, Vector3(1, 0.28, 1), 30)
	B.mesh_inst(g, B.round_box(Vector3(0.95, 0.42, 0.95), 0.06), Vector3(0, 0.34, 0), s)
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 0)]:
		var h := 0.62 if c != Vector2.ZERO else 0.95
		var q := Vector3(c.x * 0.44, 0.1, c.y * 0.44)
		B.mesh_inst(g, B.round_cyl(0.17, 0.22, h, 22), q + Vector3(0, h * 0.5, 0), s)
		B.mesh_inst(g, B.round_cyl(0.02, 0.21, 0.26, 22), q + Vector3(0, h + 0.10, 0), s)
	B.cyl(g, 0.010, 0.010, 0.4, Vector3(0, 1.38, 0), B.mat("fdf6e6", 0.8), Vector3.ZERO, 8)
	var fl := PrismMesh.new()
	fl.size = Vector3(0.20, 0.24, 0.015)
	B.mesh_inst(g, fl, Vector3(0.12, 1.49, 0), B.mat("f0705e", 0.9), Vector3(0, 0, -PI / 2.0))
	B.cyl(g, 0.10, 0.10, 0.10, Vector3(0, 0.26, 0.47), B.mat("8a6242", 1.0), Vector3(PI / 2.0, 0, 0), 16)
	B.solid_cyl(n, 0.85, 1.0, p + Vector3(0, 0.5, 0))

# ------------------------------------------------------------------ every frame
func tick(delta: float) -> void:
	var t := G.ticks() / 1000.0
	var dark: float = clampf(1.0 - float(m.day_f) * 1.4, 0.0, 1.0)
	if shown != str(G.cove.get("left", [])) + str(G.day):
		refresh()
	for i in range(PLACES):
		if shells[i].visible:
			(shells[i].get_node("Glint") as Node3D).scale = Vector3.ONE * (0.7 + 0.45 * sin(t * 2.2 + i * 1.7))
	host["node"].visible = open_now()
	if host["node"].visible:
		var hello: Array = about()["hello"]
		nb.tick_person(host, delta, hello[G.day % hello.size()])
	marram[0].visible = G.season() != 3
	marram[1].visible = G.season() == 3
	for mt in [sand_mat, rim_mat]:
		mt.set_shader_parameter("frost", 0.75 if G.season() == 3 else 0.0)
	for s in sea_mats:
		s.set_shader_parameter("grey", 1.0 if G.weather in ["rain", "snow"] else (0.45 if G.weather == "cloud" else 0.0))
	lamp_mat.emission_energy_multiplier = 0.2 + 3.0 * dark
	beam.rotation.y = t * 0.45
	beam.visible = dark > 0.05
	(beam.get_meta("mat") as ShaderMaterial).set_shader_parameter("amt", dark)
	if gone > 0.0:
		gone -= delta
	ripples.visible = gone <= 0.0
	for i in range(3):
		var q := fmod(t * 0.35 + i / 3.0, 1.0)
		(rings[i][0] as Node3D).scale = Vector3(0.3 + q * 2.0, 0.4, 0.3 + q * 2.0)
		(rings[i][1] as StandardMaterial3D).albedo_color.a = 0.65 * (1.0 - q)
	var pp := local(m.player.global_position)
	for g in gulls:
		var nd: Node3D = g["node"]
		if g["fly"]:
			g["a"] = float(g["a"]) + delta * float(g["v"])
			var a: float = g["a"]
			nd.position = Vector3(sin(a) * float(g["r"]) * 1.5, float(g["y"]) + sin(a * 2.3) * 1.3, -20.0 + cos(a) * float(g["r"]))
			nd.rotation = Vector3(0, a + PI / 2.0, 0.28)
			var glide := smoothstep(-0.1, 0.5, sin(t * 0.4 + float(g["r"])))
			for w in g["wings"]:
				(w[0] as Node3D).rotation.z = float(w[1]) * (0.12 + 0.42 * (1.0 - glide) * sin(t * 7.0 + float(g["r"])))
			nd.scale = Vector3.ONE * 1.5
		else:
			nd.rotation.y = lerp_angle(nd.rotation.y, float(g["home"]) + sin(t * 0.31 + float(g["a"])) * 0.9, delta * 1.5)
	for c in crabs:
		var nd: Node3D = c["node"]
		var at: Vector3 = c["home"]
		c["t"] = float(c["t"]) - delta
		var near := Vector2(pp.x - nd.position.x, pp.z - nd.position.z).length() < 2.6
		if near:
			c["dir"] = signf(nd.position.x - pp.x + 0.01)
			c["t"] = 0.5
		elif float(c["t"]) <= -1.6:
			c["t"] = rng.randf_range(0.5, 1.6)
			c["dir"] = -float(c["dir"])
		var going: bool = float(c["t"]) > 0.0
		if going:
			c["x"] = clampf(float(c["x"]) + delta * float(c["dir"]) * (2.2 if near else 0.7), -3.2, 3.2)
		var x := at.x + float(c["x"])
		nd.position = Vector3(x, sand(x, at.z) + (absf(sin(t * 22.0)) * 0.02 if going else 0.0), at.z)
