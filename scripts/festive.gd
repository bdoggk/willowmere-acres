extends Node3D
## Each season's own celebration, on its fourth day: painted eggs hidden round the farm,
## fireworks over the pond, pumpkins to carve, and snowmen with a tree on the green.
## G keeps the score (event_state); the words are in data/festivals.json. The bunting and
## lights on the green belong to fair.gd.

const GREEN := Vector3(18.4, 0, -27.6)
const POND := Vector3(70, 0, 52)
const BANK := Vector3(70, 0, 38.6)              # where the rockets stand
const RUG := Vector3(62.6, 0, 38.2)
const TREE := Vector3(18.4, 0, -34.4)
const KEYS := ["eggs", "fireworks", "pumpkins", "snow"]
# the hiding places go with the hints in festivals.json, in the same order
const EGGS := [Vector3(5.7, 0, -19.4), Vector3(-6.4, 0, -9.6), Vector3(-25.9, 0, 20.4), Vector3(-19.9, 0, -37.2), Vector3(-37.7, 0, -42.5), Vector3(45.0, 0, -37.6),
	Vector3(31.8, 0, -28.6), Vector3(59.0, 0, 44.6), Vector3(5.2, 0, -38.0), Vector3(37.4, 0, -31.2), Vector3(-14.5, 0, -60.4), Vector3(18.4, 0, -56.4)]
const PUMPKINS := [Vector3(-2.7, 0, -25.4), Vector3(3.2, 0, -19.7), Vector3(-4.0, 0, -11.6), Vector3(-21.8, 0, -35.4), Vector3(-41.2, 0, -30.8), Vector3(23.5, 0, -25.6)]
const SNOWMEN := [Vector3(16.9, 0, -22.4), Vector3(-9.4, 0, -22.4), Vector3(-39.6, 0, -29.6)]
const PAINTS := [["f59ab0", "fff4d6"], ["8fd0c4", "fdf6e6"], ["f7d267", "ee7f6a"], ["a99be0", "fdf6e6"], ["8dc3ee", "f7d267"], ["f4a261", "fdf6e6"], ["9ccf7c", "f59ab0"], ["ef7f7f", "8fd0c4"], ["fdf6e6", "a99be0"], ["f7b6d0", "8dc3ee"]]

const EGG_CODE := """shader_type spatial;
uniform vec3 a : source_color;
uniform vec3 b : source_color;
uniform float kind = 0.0;
varying vec3 at;
void vertex() { at = NORMAL; at.y = VERTEX.y; }
void fragment() {
	float ang = atan(at.x, at.z);
	float y = at.y * 5.2;
	float p;
	float w = fwidth(y) + 0.02;
	if (kind < 0.5) p = smoothstep(-w, w, abs(fract(y + 0.12 * asin(sin(ang * 6.0))) - 0.5) - 0.27);           // zigzags
	else if (kind < 1.5) { vec2 q = vec2(fract(ang * 1.273 + 0.5 * floor(mod(y * 1.3, 2.0))) - 0.5, fract(y * 1.3) - 0.5); p = 1.0 - smoothstep(0.24, 0.30, length(q)); }   // spots
	else p = 1.0 - smoothstep(-w, w, abs(fract(y) - 0.5) - (0.16 + 0.05 * sin(ang * 8.0)));                     // waves
	ALBEDO = mix(a, b, p);
	ROUGHNESS = 0.38;
	SPECULAR = 0.5;
}"""

const PUMPKIN_CODE := """shader_type spatial;
// a ribbed pumpkin whose face is cut out of its skin and lit from inside
uniform int face = 0;
uniform float glow = 0.0;
varying vec3 at;
void vertex() { at = VERTEX; }
float ball(vec2 p, vec2 c, vec2 r) { vec2 q = (p - c) / r; return (length(q) - 1.0) * min(r.x, r.y); }
float tri(vec2 p, vec2 c, float s, float up) { vec2 q = (p - c) / s; q.y *= up; q.x = abs(q.x); return max(q.x * 0.87 + q.y * 0.5 - 0.5, -q.y - 0.6) * s; }
float bar(vec2 p, vec2 a, vec2 b, float r) { vec2 pa = p - a, ba = b - a; return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0)) - r; }
float heart(vec2 p, vec2 c, float s) { vec2 q = (p - c) / s; q.x = abs(q.x); q.y -= 0.15; float l = length(q - vec2(0.36, 0.2)) - 0.44; float v = max(q.x * 0.72 + -q.y * 0.70 - 0.60, q.y - 0.22); return min(l, v) * s; }
float grin(vec2 p, float y, float w, float h) { float c = y + p.x * p.x * 1.5; return max(max(abs(p.x) - w, c - p.y), p.y - c - h * (1.0 - pow(abs(p.x) / w, 2.0))); }
float carved(vec2 p) {
	vec2 m = vec2(abs(p.x), p.y);
	if (face == 1) {      // cheerful: big eyes, a grin with two teeth
		float d = min(ball(m, vec2(0.125, 0.085), vec2(0.058, 0.074)), tri(p, vec2(0.0, 0.0), 0.055, 1.0));
		float g = grin(p, -0.15, 0.22, 0.11);
		g = max(g, -max(abs(p.x - 0.07) - 0.028, -(p.y + 0.095)));
		g = max(g, -max(abs(p.x + 0.055) - 0.028, p.y + 0.105));
		return min(d, g);
	}
	if (face == 2) {      // a cat
		float d = min(ball(m, vec2(0.125, 0.055), vec2(0.066, 0.052)), tri(p, vec2(0.0, -0.030), 0.050, -1.0));
		d = max(d, -bar(m, vec2(0.125, 0.025), vec2(0.125, 0.085), 0.014));
		d = min(d, bar(m, vec2(0.0, -0.075), vec2(0.055, -0.115), 0.013));
		d = min(d, bar(m, vec2(0.15, -0.060), vec2(0.27, -0.035), 0.010));
		d = min(d, bar(m, vec2(0.15, -0.105), vec2(0.27, -0.120), 0.010));
		return min(d, tri(m, vec2(0.155, 0.168), 0.070, 1.0));
	}
	if (face == 3) {      // sleepy
		float e = abs(ball(m, vec2(0.12, 0.085), vec2(0.066, 0.060))) - 0.014;
		e = max(e, m.y - 0.075);
		return min(e, ball(p, vec2(0.02, -0.085), vec2(0.052, 0.040)));
	}
	if (face == 4) {      // surprised
		float d = min(ball(m, vec2(0.12, 0.080), vec2(0.066, 0.072)), ball(p, vec2(0.0, -0.10), vec2(0.066, 0.085)));
		d = max(d, -ball(m, vec2(0.115, 0.075), vec2(0.024, 0.028)));
		return min(d, bar(m, vec2(0.08, 0.195), vec2(0.17, 0.180), 0.013));
	}
	return min(heart(m, vec2(0.125, 0.075), 0.105), grin(p, -0.125, 0.16, 0.065));   // lovestruck
}
void fragment() {
	float r = length(at.xz);
	vec3 skin = mix(vec3(0.60, 0.13, 0.012), vec3(0.88, 0.25, 0.03), smoothstep(0.31, 0.41, r));
	skin = mix(skin, vec3(0.42, 0.22, 0.05), 1.0 - smoothstep(0.02, 0.13, r));
	ALBEDO = skin;
	ROUGHNESS = 0.55;
	if (face > 0 && at.z > 0.0) {
		vec2 p = vec2(atan(at.x, at.z) * 0.36, at.y - 0.02);
		float d = carved(p);
		float w = fwidth(d) + 0.001;
		float rim = 1.0 - smoothstep(0.012 - w, 0.012 + w, d);
		float cut = 1.0 - smoothstep(-w, w, d);
		ALBEDO = mix(ALBEDO, vec3(0.92, 0.52, 0.14), rim);
		ALBEDO = mix(ALBEDO, vec3(0.24, 0.10, 0.03), cut);
		EMISSION = cut * mix(vec3(1.0, 0.42, 0.08), vec3(1.0, 0.78, 0.30), smoothstep(0.16, -0.12, at.y)) * glow * 1.35 + (rim - cut) * vec3(1.0, 0.45, 0.10) * glow * 0.5;
	}
	EMISSION += skin * vec3(1.0, 0.55, 0.2) * glow * 0.10;
}"""

# one instance per spark: thrown out along its colour channel, dragged by the air, falling, fading
const SPARK_CODE := """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform float age = 0.0;
uniform float life = 2.6;
uniform float size = 0.50;
uniform float fall = 1.6;
uniform vec3 col_a : source_color;
uniform vec3 col_b : source_color;
varying float fade;
varying float reach;
varying vec3 tint;
vec3 fly(vec3 v, float t) { return v * (1.0 - exp(-1.9 * t)) / 1.9 + vec3(0.0, -fall * t * t * 0.5, 0.0); }
void vertex() {
	vec3 v = INSTANCE_CUSTOM.xyz;
	float t = max(age, 0.0);
	vec3 p = fly(v, t);
	vec3 back = fly(v, max(t - 0.16 - 0.05 * t, 0.0));
	vec3 wp = (MODEL_MATRIX * vec4(p, 1.0)).xyz;
	vec3 wb = (MODEL_MATRIX * vec4(back, 1.0)).xyz;
	vec3 eye = normalize(INV_VIEW_MATRIX[3].xyz - wp);
	vec3 along = wp - wb;
	float len = length(along);
	vec3 dir = len > 0.001 ? along / len : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(dir, eye) + vec3(0.0001));
	float k = clamp(t / life, 0.0, 1.0);
	float s = size * (1.0 - 0.55 * k) * (0.8 + 0.4 * fract(INSTANCE_CUSTOM.w * 7.3));
	// the head is round, the tail tapers back the way it came
	vec3 q = wp + side * VERTEX.x * s + dir * (UV.y < 0.5 ? s : -len - s);
	VERTEX = (VIEW_MATRIX * vec4(q, 1.0)).xyz;
	NORMAL = vec3(0.0, 0.0, 1.0);
	reach = len / s + 2.0;
	float tw = k > 0.5 ? 0.55 + 0.45 * sin(age * 38.0 + INSTANCE_CUSTOM.w * 40.0) : 1.0;
	fade = (1.0 - k * k) * tw * step(0.0, age) * step(age, life);
	tint = mix(col_a, col_b, step(0.6, INSTANCE_CUSTOM.w));
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}
void fragment() {
	// a round bright head and a soft tail behind it
	float x = abs(UV.x - 0.5) * 2.0;
	float y = UV.y * reach - 1.0;
	float back = clamp(y / max(reach - 1.0, 0.01), 0.0, 1.0);
	float r = y < 0.0 ? length(vec2(x, y)) : x / mix(1.0, 0.35, back);
	float body = pow(max(1.0 - r, 0.0), 1.6) * (1.0 - back) * (1.0 - back * 0.5);
	float core = pow(max(1.0 - length(vec2(x, y)) * 1.5, 0.0), 1.5);
	ALBEDO = (tint * body * 2.6 + mix(tint, vec3(1.0), 0.75) * core * 3.0) * fade;
	ALPHA = 1.0;
}"""

var m: Node3D
var sets := {}              # key -> everything that belongs to that celebration
var egg_nodes: Array = []
var egg_glints: Array = []
var rockets: Array = []
var gourds: Array = []      # {mat, light, node}
var men: Array = []         # [snowball, tummy, head] for each snowman
var solids := {}            # key -> bodies
var boats: Array = []
var boat_glow: Array = []
var parcel: Node3D
var lit_mat: StandardMaterial3D
var carving := -1
var shown := ""
var shown_state := ""
var bursts: Array = []      # fireworks in the sky: {node, mat, t, light}
var climbers: Array = []    # rockets on their way up
var shapes := {}
var show_t := 4.0
var finale := 0
var flash: OmniLight3D
var rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Festive"

## The middle of today's celebration.
func heart() -> Vector3:
	return POND + Vector3(0, 0, -12) if shown == "fireworks" else GREEN

func build() -> void:
	rng.seed = 77
	lit_mat = StandardMaterial3D.new()
	lit_mat.albedo_color = Color("ffe2a0")
	lit_mat.emission_enabled = true
	lit_mat.emission = Color("ffb85a")
	for k in KEYS:
		var n := Node3D.new()
		n.name = String(k).capitalize()
		n.visible = false
		add_child(n)
		sets[k] = n
		solids[k] = []
	_build_eggs()
	_build_pond()
	_build_pumpkins()
	_build_snow()
	for k in KEYS:
		_board(sets[k], k, Vector3(15.2, 0, -21.6) if k != "fireworks" else Vector3(65.4, 0, 36.6))

func _solid(key: String, p: Vector3, r: float, h: float = 1.6) -> StaticBody3D:
	var b := B.solid_cyl(self, r, h, p + Vector3(0, h * 0.5, 0))
	b.collision_layer = 0
	solids[key].append(b)
	return b

## A little easel with the name of the day painted on it.
func _board(n: Node3D, key: String, p: Vector3) -> void:
	var e := Node3D.new()
	e.position = p
	e.rotation.y = 0.35 if key != "fireworks" else PI + 0.3   # facing whoever is coming
	n.add_child(e)
	var wood := B.mat("d9a875", 0.75)
	for sx in [-1.0, 1.0]:
		B.mesh_inst(e, B.round_cyl(0.035, 0.045, 1.75, 12), Vector3(sx * 0.42, 0.85, 0.0), wood, Vector3(-0.12, 0, sx * -0.09))
	B.mesh_inst(e, B.round_cyl(0.03, 0.04, 1.6, 12), Vector3(0, 0.76, -0.28), wood, Vector3(0.3, 0, 0))
	var col: String = {"eggs": "8fc4b8", "fireworks": "54639c", "pumpkins": "7a5a86", "snow": "7fb0d6"}[key]
	B.mesh_inst(e, B.round_box(Vector3(1.24, 0.92, 0.06), 0.03), Vector3(0, 1.18, 0.04), wood, Vector3(-0.12, 0, 0))
	B.mesh_inst(e, B.round_box(Vector3(1.1, 0.78, 0.06), 0.03), Vector3(0, 1.18, 0.056), B.mat(col, 0.9), Vector3(-0.12, 0, 0))
	var l := Label3D.new()
	l.font = B.font("Fredoka", 600)
	l.text = {"eggs": "PAINTED\nEGG HUNT", "fireworks": "FIREWORKS\nNIGHT", "pumpkins": "PUMPKIN\nNIGHT", "snow": "SNOW\nDAY"}[key]
	l.font_size = 60
	l.pixel_size = 0.0036
	l.modulate = Color("fffaf0")
	l.outline_modulate = Color(col).darkened(0.45)
	l.outline_size = 10
	l.position = Vector3(0, 1.18, 0.098)
	l.rotation.x = -0.12
	l.double_sided = false
	e.add_child(l)
	_solid(key, p, 0.45)

# ---------------------------------------------------------------- spring: painted eggs
func _egg(parent: Node3D, k: int, p: Vector3, r: float) -> MeshInstance3D:
	var mt := ShaderMaterial.new()
	mt.shader = Folk._shader(EGG_CODE)
	mt.set_shader_parameter("a", Color(PAINTS[k % PAINTS.size()][0]))
	mt.set_shader_parameter("b", Color(PAINTS[k % PAINTS.size()][1]))
	mt.set_shader_parameter("kind", float(k % 3))
	return B.mesh_inst(parent, _egg_mesh(), p, mt) if r == 1.0 else _scaled(B.mesh_inst(parent, _egg_mesh(), p, mt), r)

func _scaled(n: Node3D, s: float) -> Node3D:
	n.scale = Vector3.ONE * s
	return n

var _egg_shape: ArrayMesh
## Half a metre tall, fat end down.
func _egg_mesh() -> ArrayMesh:
	if _egg_shape == null:
		_egg_shape = _turned(func(v: float) -> Vector2:
			var y := -cos(v * PI)
			return Vector2(sin(v * PI) * 0.19 * (1.0 - 0.17 * y), y * 0.25), 28, 20)
	return _egg_shape

## A shape turned on a lathe. line(0..1) gives (how far out, how high); rib(angle) swells it.
func _turned(line: Callable, seg: int, rows: int, rib: Callable = Callable()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(rows + 1):
		var p: Vector2 = line.call(j / float(rows))
		for i in range(seg + 1):
			var a := i * TAU / seg
			var r: float = p.x * (rib.call(a) if rib.is_valid() else 1.0)
			st.set_uv(Vector2(i / float(seg), j / float(rows)))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(sin(a) * r, p.y, cos(a) * r))
	for j in range(rows):
		for i in range(seg):
			var q := j * (seg + 1) + i
			for x in [q, q + seg + 1, q + 1, q + 1, q + seg + 1, q + seg + 2]:
				st.add_index(x)
	st.generate_normals()
	return st.commit()

func _nest(n: Node3D, r: float) -> void:
	var hay := B.tmat("straw", "ecc97e", 1.4, 0.95)
	for k in range(3):
		var t := TorusMesh.new()
		t.inner_radius = r * (0.62 - 0.02 * k)
		t.outer_radius = r * (1.0 - 0.05 * k)
		B.mesh_inst(n, t, Vector3(0, 0.05 + k * 0.045, 0), hay, Vector3(0.06 * (k - 1), 0, 0.05 * (1 - k)))
	B.sphere(n, r * 0.7, Vector3(0, 0.03, 0), hay, Vector3(1, 0.2, 1), 16)

func _build_eggs() -> void:
	var n: Node3D = sets["eggs"]
	for k in range(10):
		var e := Node3D.new()
		n.add_child(e)
		_nest(e, 0.30)
		var egg := _egg(e, k, Vector3(0, 0.30, 0), 0.92)
		egg.rotation = Vector3(0.18, k * 1.3, 0.12 - 0.05 * (k % 4))
		m.life._add_glint(e)
		var gl: Node3D = e.get_node("Glint")
		gl.position.y = 1.0
		egg_glints.append(gl)
		egg_nodes.append(e)
	# a great big basket of them on the green
	var c := Node3D.new()
	c.position = GREEN
	n.add_child(c)
	var wick := B.tmat("straw", "d8a566", 1.6, 0.9)
	B.mesh_inst(c, B.round_cyl(1.12, 0.86, 0.72, 34), Vector3(0, 0.36, 0), wick)
	for k in range(4):
		var t := TorusMesh.new()
		t.inner_radius = 0.80 + k * 0.075
		t.outer_radius = 0.95 + k * 0.075
		B.mesh_inst(c, t, Vector3(0, 0.10 + k * 0.20, 0), B.mat("c98f5c" if k % 2 else "e0b27a", 0.9))
	var hoop := TorusMesh.new()
	hoop.inner_radius = 1.05
	hoop.outer_radius = 1.17
	B.mesh_inst(c, hoop, Vector3(0, 0.72, 0), B.mat("c98f5c", 0.9), Vector3(PI / 2.0, 0, 0)).scale = Vector3(1, 1, 1.1)
	for sx in [-1.0, 1.0]:
		B.sphere(c, 0.24, Vector3(sx * 0.25, 1.9, 0.0), B.mat("ee8a7a", 0.8), Vector3(1, 0.62, 0.45), 18).rotation.z = sx * 0.35
	B.sphere(c, 0.12, Vector3(0, 1.88, 0), B.mat("f9cf62", 0.8), Vector3.ONE, 16)
	for k in range(17):
		var a := k * 2.4
		var r := 0.21 * sqrt(float(k))
		var egg := _egg(c, k, Vector3(cos(a) * r, 0.98 - r * 0.28, sin(a) * r), 0.95 + 0.25 * (k % 3) * 0.5)
		egg.rotation = Vector3(sin(a) * 0.5, a, -cos(a) * 0.5)
	_solid("eggs", GREEN, 1.15)

# ---------------------------------------------------------------- summer: fireworks
func _build_pond() -> void:
	var n: Node3D = sets["fireworks"]
	var cols := ["e0705e", "f3cf7c", "8fbfb0", "9a7fc0", "6f9fd8", "ee8fa4"]
	var stick := B.mat("d9a875", 0.8)
	for k in range(6):
		var r := Node3D.new()
		r.position = BANK + Vector3((k - 2.5) * 1.15, 0, 0.35 * absf(k - 2.5) - 0.4)
		n.add_child(r)
		B.mesh_inst(r, B.round_cyl(0.19, 0.15, 0.26, 20), Vector3(0, 0.13, 0), B.mat("8a9aa6", 0.5))
		B.sphere(r, 0.17, Vector3(0, 0.25, 0), B.mat("e6cf9a", 0.95), Vector3(1, 0.25, 1), 16)
		var bird := Node3D.new()
		r.add_child(bird)
		_rocket(bird, cols[k], stick, k)
		rockets.append(bird)
	# paper lanterns on the water
	for k in range(9):
		var b := Node3D.new()
		n.add_child(b)
		B.mesh_inst(b, B.round_box(Vector3(0.42, 0.06, 0.42), 0.028), Vector3(0, 0.05, 0), stick)
		var paper := StandardMaterial3D.new()
		paper.albedo_color = Color(["ffd9a0", "ffc0b0", "ffe9b8"][k % 3])
		paper.emission_enabled = true
		paper.emission = Color(["ffa748", "ff8468", "ffc562"][k % 3])
		boat_glow.append(paper)
		B.mesh_inst(b, B.round_box(Vector3(0.30, 0.36, 0.30), 0.05), Vector3(0, 0.27, 0), paper, Vector3.ZERO, false)
		boats.append(b)
	for k in range(2):
		var l := OmniLight3D.new()
		l.light_color = Color("ffb266")
		l.omni_range = 9.0
		l.light_energy = 1.3
		l.light_specular = 0.2
		l.position = POND + Vector3(-3.5 + 7.0 * k, 1.4, -3.0)
		n.add_child(l)
	# a string of lights along the bank, and a rug with cushions
	var posts := [Vector3(61.0, 0, 41.0), Vector3(65.5, 0, 35.2), Vector3(74.5, 0, 35.2), Vector3(80.0, 0, 39.5)]
	for p in posts:
		B.mesh_inst(n, B.round_cyl(0.06, 0.08, 3.3, 14), p + Vector3(0, 1.65, 0), stick)
		B.sphere(n, 0.12, p + Vector3(0, 3.35, 0), B.mat("f3cf6a", 0.4, 0.2), Vector3.ONE, 14)
		_solid("fireworks", p, 0.2, 3.0)
	for j in range(posts.size() - 1):
		var a: Vector3 = posts[j] + Vector3(0, 3.2, 0)
		var b: Vector3 = posts[j + 1] + Vector3(0, 3.2, 0)
		var cnt := int(a.distance_to(b) / 0.75)
		var last := a
		for i in range(1, cnt + 1):
			var t := i / float(cnt)
			var p := a.lerp(b, t) - Vector3(0, sin(t * PI) * 0.6, 0)
			var seg := B.box(n, Vector3(0.012, 0.012, last.distance_to(p)), (last + p) * 0.5, B.mat("3a3632", 0.8))
			seg.look_at_from_position((last + p) * 0.5, p, Vector3.UP)
			if i < cnt:
				B.sphere(n, 0.075, p - Vector3(0, 0.07, 0), lit_mat, Vector3.ONE, 10).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			last = p
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffc979")
	glow.omni_range = 9.0
	glow.light_energy = 1.1
	glow.position = Vector3(70, 2.9, 36.2)
	n.add_child(glow)
	var rug := Node3D.new()
	rug.position = RUG
	rug.rotation.y = -0.5
	n.add_child(rug)
	for i in range(6):
		for j in range(4):
			B.box(rug, Vector3(0.4, 0.02, 0.4), Vector3((i - 2.5) * 0.4, 0.05, (j - 1.5) * 0.4), B.mat(["ee8a7a", "fdf6e6", "f6c3b6"][0 if (i + j) % 2 == 0 and i % 2 == 0 else (1 if (i + j) % 2 == 0 else 2)], 0.95))
	for s in [[-0.6, "8fbfb0"], [0.55, "f3cf7c"]]:
		B.mesh_inst(rug, B.round_box(Vector3(0.5, 0.2, 0.42), 0.095), Vector3(s[0], 0.15, 0.55), B.mat(s[1], 0.95), Vector3(0.15, 0.2, 0))
	flash = OmniLight3D.new()
	flash.omni_range = 75.0
	flash.omni_attenuation = 0.7
	flash.light_energy = 0.0
	flash.light_specular = 0.3
	flash.visible = false
	flash.position = POND + Vector3(0, 24, 0)
	add_child(flash)

func _rocket(r: Node3D, col: String, stick: Material, k: int) -> void:
	B.mesh_inst(r, B.round_cyl(0.016, 0.016, 1.0, 8), Vector3(0, 0.62, -0.08), stick)
	B.mesh_inst(r, B.round_cyl(0.088, 0.088, 0.46, 20), Vector3(0, 0.88, 0), B.mat(col, 0.6))
	for y in [0.74, 0.88, 1.02]:
		B.cyl(r, 0.091, 0.091, 0.045, Vector3(0, y, 0), B.mat("fdf6e6", 0.7), Vector3.ZERO, 20)
	B.cyl(r, 0.0, 0.125, 0.2, Vector3(0, 1.2, 0), B.mat("fdf6e6" if k % 2 else "f3cf7c", 0.6), Vector3.ZERO, 20)
	B.sphere(r, 0.03, Vector3(0, 1.31, 0), B.mat(col, 0.5), Vector3.ONE, 10)
	B.mesh_inst(r, B.round_cyl(0.008, 0.008, 0.16, 6), Vector3(0.03, 0.60, 0.02), B.mat("f0e6d0", 0.9), Vector3(0.3, 0, 0.4))

## The directions the sparks of one firework fly in.
func _shape(kind: String) -> MultiMesh:
	if shapes.has(kind):
		return shapes[kind]
	var v := []
	match kind:
		"ring":
			for i in range(70):
				var a := i * TAU / 70.0
				v.append(Vector3(cos(a), sin(a) * 0.35, sin(a)) * 15.0)
			for i in range(50):
				v.append(_ball(i, 50) * 6.5)
		"heart":
			for i in range(96):
				var a := i * TAU / 96.0
				v.append(Vector3(16.0 * pow(sin(a), 3.0), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a) + 2.0, 0.6 * sin(a * 7.0)) * 0.80)
		"star":
			for i in range(100):
				var f := i / 100.0 * 10.0
				var c := int(f)
				var pt := func(j: int) -> Vector3: return Vector3(sin(j * PI / 5.0), cos(j * PI / 5.0), 0) * (14.0 if j % 2 == 0 else 5.8)
				v.append((pt.call(c) as Vector3).lerp(pt.call(c + 1), f - c))
		"willow":
			for i in range(110):
				var d := _ball(i, 110) * rng.randf_range(8.0, 11.0)
				v.append(d + Vector3(0, 3.0, 0))
		"double":
			for i in range(110):
				v.append(_ball(i, 110) * 15.0)
			for i in range(50):
				v.append(_ball(i, 50) * 7.0)
		_:
			for i in range(150):
				v.append(_ball(i, 150) * rng.randf_range(12.5, 14.5))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(2, 2)
	mm.mesh = q
	mm.instance_count = v.size()
	for i in range(v.size()):
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(v[i].x, v[i].y, v[i].z, (i * 0.61803) - floorf(i * 0.61803) if kind != "double" else (0.3 if i < 110 else 0.8)))
	mm.custom_aabb = AABB(Vector3(-20, -30, -20), Vector3(40, 50, 40))
	shapes[kind] = mm
	return mm

func _ball(i: int, n: int) -> Vector3:
	var y := 1.0 - 2.0 * (i + 0.5) / n
	var a := i * 2.39996
	return Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))

const KINDS := ["ball", "heart", "ring", "star", "willow", "double"]
const HUES := [["ff6a5a", "ffd27a"], ["ff7fb0", "ffc4dc"], ["7fd8ff", "ffffff"], ["ffd34f", "fff2b0"], ["ffb347", "ffe2a0"], ["b48cff", "8ff0d0"]]

## Sends one up from a place on the ground.
func launch(from: Vector3, k: int, loud: float = 0.0) -> void:
	var p := Node3D.new()
	p.position = from
	add_child(p)
	var fire := B.sphere(p, 0.12, Vector3.ZERO, lit_mat, Vector3(1, 2.2, 1), 10)
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tail := CPUParticles3D.new()
	tail.amount = 40
	tail.lifetime = 0.7
	tail.local_coords = false
	tail.direction = Vector3.DOWN
	tail.spread = 14.0
	tail.initial_velocity_min = 1.0
	tail.initial_velocity_max = 3.0
	tail.gravity = Vector3(0, -2, 0)
	tail.scale_amount_min = 0.4
	tail.mesh = B.sph_mesh(0.06, 0.12, 8)
	tail.material_override = lit_mat
	tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(tail)
	var top := Vector3(POND.x + rng.randf_range(-11, 11), rng.randf_range(21.0, 29.0), POND.z + rng.randf_range(2, 14))
	climbers.append({"node": p, "from": from, "to": top, "t": 0.0, "k": k, "loud": loud})
	m.sfx.at("rocket", from + Vector3(0, 3, 0), loud)

func _burst(p: Vector3, k: int, loud: float) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _shape(KINDS[k % KINDS.size()])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	var mt := ShaderMaterial.new()
	mt.shader = Folk._shader(SPARK_CODE)
	var hue: Array = HUES[(k + rng.randi() % 2 * 3) % HUES.size()] if loud < 0.0 else HUES[k % HUES.size()]
	mt.set_shader_parameter("col_a", Color(hue[0]))
	mt.set_shader_parameter("col_b", Color(hue[1]))
	mt.set_shader_parameter("life", 3.4 if KINDS[k % 6] == "willow" else 2.5)
	mt.set_shader_parameter("fall", 3.2 if KINDS[k % 6] == "willow" else 1.5)
	mi.material_override = mt
	add_child(mi)
	mi.global_position = p
	mi.scale = Vector3.ONE * 1.35
	# hearts and stars face whoever is watching
	var to: Vector3 = m.player.global_position - p
	mi.rotation.y = atan2(to.x, to.z) + (rng.randf_range(-0.2, 0.2))
	bursts.append({"node": mi, "mat": mt, "t": 0.0, "life": 3.5})
	flash.light_color = Color(hue[0]).lerp(Color.WHITE, 0.35)
	flash.light_energy = 5.0
	flash.position = p
	flash.visible = true
	# light first, then the bang
	get_tree().create_timer(clampf(p.distance_to(m.player.global_position) / 170.0, 0.05, 0.6)).timeout.connect(func():
		m.sfx.play("boom", -3.0 + loud, 0.08)
		if k % 6 in [0, 4, 5]:
			m.sfx.play("crackle", -2.0 + loud, 0.1))

func _light_rocket(i: int) -> void:
	if not G.event_do(i):
		return
	(rockets[i] as Node3D).visible = false
	m.player.do_swing()
	launch((rockets[i] as Node3D).global_position + Vector3(0, 0.6, 0), i, 2.0)
	m.pitch = -0.42
	if G.event_state()["won"]:
		finale = 9
		show_t = 3.0

func _lie_back() -> void:
	if not G.event_gift():
		return
	m.player.global_position = RUG + Vector3(-0.2, 0, 0)
	var to := POND - RUG
	m.player.face = atan2(to.x, to.z)
	m.yaw = m.player.face + PI
	m.pitch = -0.5
	finale = maxi(finale, 8)
	show_t = 0.4

func _update_sky(delta: float) -> void:
	for c in climbers.duplicate():
		c["t"] += delta
		var k := minf(c["t"] / 1.25, 1.0)
		var e := 1.0 - (1.0 - k) * (1.0 - k)
		(c["node"] as Node3D).position = (c["from"] as Vector3).lerp(c["to"], e) + Vector3(sin(c["t"] * 9.0) * 0.12, 0, 0)
		if k >= 1.0:
			climbers.erase(c)
			c["node"].queue_free()
			_burst(c["to"], c["k"], c["loud"])
	for b in bursts.duplicate():
		b["t"] += delta
		b["mat"].set_shader_parameter("age", b["t"])
		if b["t"] > b["life"]:
			bursts.erase(b)
			b["node"].queue_free()
	if flash.visible:
		flash.light_energy = maxf(0.0, flash.light_energy - delta * (2.0 + flash.light_energy * 1.6))
		flash.visible = flash.light_energy > 0.01
	# Arlo has a few of his own from nine o'clock, and saves the best for when you've lit yours
	if not G.event_on("fireworks") or m.indoors or (G.time < 21 * 60 and finale == 0):
		return
	show_t -= delta
	if show_t <= 0.0:
		show_t = rng.randf_range(0.5, 1.1) if finale > 0 else rng.randf_range(5.0, 11.0)
		finale = maxi(0, finale - 1)
		var a := rng.randf_range(-1.2, 1.2)
		launch(POND + Vector3(sin(a) * 13.0, 0.5, cos(a) * 13.0), rng.randi() % 6, -6.0 if finale == 0 else -3.0)

# ---------------------------------------------------------------- autumn: pumpkins
var _gourd_mesh: ArrayMesh

func _pumpkin(parent: Node3D, p: Vector3, s: float, turn: float) -> Dictionary:
	if _gourd_mesh == null:
		_gourd_mesh = _turned(func(v: float) -> Vector2:
			var a := v * PI
			# dimpled at the top and underneath
			return Vector2(pow(sin(a), 0.82) * 0.42, -cos(a) * 0.31 * (1.0 - 0.38 * pow(absf(cos(a)), 7.0))), 90, 26, func(a: float) -> float: return 0.93 + 0.085 * pow(absf(cos(a * 5.0)), 0.7))
	var n := Node3D.new()
	n.position = p
	n.rotation.y = turn
	n.scale = Vector3.ONE * s
	parent.add_child(n)
	var mt := ShaderMaterial.new()
	mt.shader = Folk._shader(PUMPKIN_CODE)
	B.mesh_inst(n, _gourd_mesh, Vector3(0, 0.29, 0), mt)
	var green := B.mat("7d9a4e", 0.85)
	B.mesh_inst(n, B.round_cyl(0.035, 0.06, 0.16, 12), Vector3(0.01, 0.56, 0), green, Vector3(0.1, 0, -0.18))
	B.mesh_inst(n, B.round_cyl(0.028, 0.038, 0.11, 12), Vector3(0.045, 0.655, 0.0), green, Vector3(0, 0, -0.75))
	for j in range(2):
		B.sphere(n, 0.09, Vector3(-0.09 + j * 0.05, 0.50, 0.09 - 0.17 * j), B.mat("8fae58", 0.85), Vector3(1.2, 0.16, 0.8), 14).rotation = Vector3(0.1, j * 1.4 + 0.5, 0.2)
	return {"node": n, "mat": mt}

func _build_pumpkins() -> void:
	var n: Node3D = sets["pumpkins"]
	for k in range(PUMPKINS.size()):
		var p: Vector3 = PUMPKINS[k]
		# turned to face the way people come
		var g := _pumpkin(n, p, 1.35, [0.25, 0.1, 0.0, 0.5, 0.5, -0.3][k])
		var l := OmniLight3D.new()
		l.light_color = Color("ff9a3c")
		l.omni_range = 5.5
		l.light_energy = 0.0
		l.light_specular = 0.1
		l.position = Vector3(0, 0.45, 0.75)
		g["node"].add_child(l)
		g["light"] = l
		gourds.append(g)
		_solid("pumpkins", p, 0.5, 1.0)
	# a heap of them on the green, already lit
	var i := 0
	for s in [[Vector3(-0.75, 0, 0.1), 1.7, 1, 0.2], [Vector3(0.75, 0, 0.3), 1.4, 5, -0.25], [Vector3(0.05, 0, -0.75), 2.3, 3, 0.0], [Vector3(-1.5, 0, 0.75), 0.9, 4, 0.5], [Vector3(1.6, 0, -0.35), 1.0, 2, -0.5], [Vector3(0.1, 0, 1.0), 0.8, 2, 0.1]]:
		var g := _pumpkin(n, GREEN + s[0], s[1], s[3])
		g["mat"].set_shader_parameter("face", s[2])
		g["heap"] = true
		if i < 2:
			var l := OmniLight3D.new()
			l.light_color = Color("ff9a3c")
			l.omni_range = 6.0
			l.light_energy = 0.0
			l.position = GREEN + s[0] + Vector3(0, 0.8, 1.2)
			n.add_child(l)
			g["light"] = l
		gourds.append(g)
		i += 1
	_solid("pumpkins", GREEN, 1.5)
	# little felt bats on the bunting
	var bat := B.mat("5a4668", 0.9)
	for k in range(7):
		var b := Node3D.new()
		b.position = GREEN + Vector3(-1.9 + k * 0.65, 3.0 - 0.25 * (k % 2), -0.6 + 0.9 * (k % 3))
		b.rotation = Vector3(0, 0.5 * (k % 3 - 1), 0.15 * (k % 3 - 1))
		n.add_child(b)
		B.mesh_inst(b, B.round_cyl(0.005, 0.005, 0.5, 6), Vector3(0, 0.3, 0), B.mat("fdf6e6", 0.9))
		B.sphere(b, 0.085, Vector3.ZERO, bat, Vector3(1, 1.1, 0.7), 16)
		for sx in [-1.0, 1.0]:
			B.cyl(b, 0.0, 0.03, 0.07, Vector3(sx * 0.045, 0.11, 0), bat, Vector3.ZERO, 10)
			B.sphere(b, 0.014, Vector3(sx * 0.03, 0.02, 0.058), B.mat("ffe9a8", 0.4), Vector3.ONE, 8)
			for j in range(3):
				B.sphere(b, 0.075, Vector3(sx * (0.11 + 0.075 * j), 0.03 - 0.018 * j * j, 0), bat, Vector3(0.85, 1.0 - 0.2 * j, 0.22), 12)

func carve(v: int) -> void:
	if carving < 0:
		return
	if G.event_do(carving, v):
		m.player.do_swing()
		m.sparks.burst("chip", (gourds[carving]["node"] as Node3D).global_position + Vector3(0, 0.3, 0))
	carving = -1

# ---------------------------------------------------------------- winter: snow
func _build_snow() -> void:
	var n: Node3D = sets["snow"]
	var sn := B.mat("f7faff", 0.9)
	var coal := B.mat("5a4a48", 0.7)
	for k in range(3):
		var g := Node3D.new()
		g.position = SNOWMEN[k]
		g.rotation.y = [0.0, 0.2, 0.4][k]
		n.add_child(g)
		B.sphere(g, 1.0, Vector3(0, -0.02, 0), sn, Vector3(1.05, 0.13, 0.95), 28)
		var parts := []
		for j in range(3):
			var q := Node3D.new()
			g.add_child(q)
			parts.append(q)
		B.sphere(parts[0], 0.60, Vector3(0, 0.45, 0), sn, Vector3(1.05, 0.9, 1), 32)
		B.sphere(parts[1], 0.45, Vector3(0, 1.15, 0), sn, Vector3(1, 0.93, 1), 32)
		for j in range(3):
			B.sphere(parts[1], 0.045, Vector3(0, 1.33 - j * 0.17, 0.41 + 0.03 * (1 - absi(j - 1))), B.mat(["8fbfb0", "f3cf7c", "9a7fc0"][k], 0.6), Vector3(1, 1, 0.6), 14)
		for sx in [-1.0, 1.0]:
			var arm := Node3D.new()
			arm.position = Vector3(sx * 0.38, 1.24, 0)
			arm.rotation.z = -sx * [0.6, 1.15, 0.85][k]
			parts[1].add_child(arm)
			B.cyl(arm, 0.02, 0.032, 0.7, Vector3(0, 0.35, 0), B.mat("8a6a4a", 0.9), Vector3.ZERO, 10)
			for tw in [-0.6, 0.5]:
				B.cyl(arm, 0.012, 0.018, 0.2, Vector3(tw * 0.12, 0.68, 0), B.mat("8a6a4a", 0.9), Vector3(0, 0, -tw), 8)
		var hd: Node3D = parts[2]
		B.sphere(hd, 0.35, Vector3(0, 1.75, 0), sn, Vector3(1.05, 0.97, 1), 32)
		for ex in [-0.13, 0.13]:
			B.sphere(hd, 0.045, Vector3(ex, 1.82, 0.32), coal, Vector3(1, 1.2, 0.6), 14)
			B.sphere(hd, 0.055, Vector3(ex * 1.65, 1.71, 0.28), B.mat("f7b3aa", 0.9), Vector3(1, 0.7, 0.4), 14)
		for j in range(6):
			var a := lerpf(-0.8, 0.8, j / 5.0)
			B.sphere(hd, 0.02, Vector3(sin(a) * 0.15, 1.69 - cos(a) * 0.08, 0.335), coal, Vector3.ONE, 10)
		B.cyl(hd, 0.0, 0.055, 0.32, Vector3(0, 1.74, 0.47), B.mat("f0953c", 0.75), Vector3(PI / 2.0 - 0.1, 0, 0), 16)
		var scarf := B.mat(["e0705e", "6f9fd8", "f3cf7c"][k], 0.95)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.21
		ring.outer_radius = 0.39
		B.mesh_inst(hd, ring, Vector3(0, 1.46, 0), scarf)
		B.mesh_inst(hd, B.round_box(Vector3(0.17, 0.48, 0.07), 0.03), Vector3(-0.2, 1.21, 0.37), scarf, Vector3(-0.1, 0, -0.12))
		match k:
			0:   # a top hat with a ribbon
				var felt := B.mat("5b5470", 0.85)
				B.mesh_inst(hd, B.round_cyl(0.40, 0.41, 0.05, 30), Vector3(0, 2.02, -0.02), felt, Vector3(-0.1, 0, 0.12))
				B.mesh_inst(hd, B.round_cyl(0.25, 0.235, 0.38, 28), Vector3(-0.025, 2.21, -0.04), felt, Vector3(-0.1, 0, 0.12))
				B.cyl(hd, 0.247, 0.25, 0.08, Vector3(-0.005, 2.08, -0.03), scarf, Vector3(-0.1, 0, 0.12), 28)
			1:   # a bobble hat
				var wool := B.mat("ee8a7a", 0.95)
				B.sphere(hd, 0.33, Vector3(0, 1.92, -0.03), wool, Vector3(1.05, 0.85, 1.05), 26)
				var cuff := TorusMesh.new()
				cuff.inner_radius = 0.26
				cuff.outer_radius = 0.38
				B.mesh_inst(hd, cuff, Vector3(0, 1.93, -0.02), B.mat("fdf6e6", 0.95), Vector3(-0.12, 0, 0))
				B.sphere(hd, 0.11, Vector3(0, 2.24, -0.05), B.mat("fdf6e6", 0.98), Vector3.ONE, 18)
			_:   # somebody's milking pail
				var pail := B.mat("9fb4c4", 0.35, 0.4)
				B.mesh_inst(hd, B.round_cyl(0.20, 0.29, 0.34, 28), Vector3(0.02, 2.14, -0.03), pail, Vector3(-0.08, 0, -0.2))
				B.cyl(hd, 0.30, 0.30, 0.03, Vector3(-0.012, 1.98, -0.02), B.mat("c4d2dc", 0.3, 0.4), Vector3(-0.08, 0, -0.2), 28)
		men.append(parts)
		_solid("snow", SNOWMEN[k], 0.62, 2.0)
	# the tree, with a star on top and a heap of presents
	var t := Node3D.new()
	t.position = TREE
	n.add_child(t)
	var fir := Nature.puff_mat("puffneedle_a", 0.0, 9.0)
	fir.set_shader_parameter("tint", Color("5a9e68"))
	var s := 0.62
	B.mesh_inst(t, B.round_cyl(0.16, 0.22, 1.2, 16), Vector3(0, 0.5, 0), B.mat("a8764e", 0.9))
	B.mesh_inst(t, Nature.pine(), Vector3(0, -0.15, 0), fir).scale = Vector3.ONE * s
	var balls := ["e0705e", "f3cf7c", "8fbfe8", "fdf6e6", "c78fd0"]
	for k in range(74):
		var h := 0.04 + 0.90 * (k / 74.0)
		var a := k * 2.39996
		var y := 0.95 + h * 4.4
		var r := 1.52 * (1.0 - h) + 0.10
		if k % 2 == 0:
			B.sphere(t, 0.115 - 0.04 * h, Vector3(cos(a) * r, y, sin(a) * r), B.mat(balls[(k / 2) % 5], 0.25, 0.15), Vector3.ONE, 14)
		else:
			B.sphere(t, 0.065, Vector3(cos(a) * r, y, sin(a) * r), lit_mat, Vector3.ONE, 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for j in range(5):
		var a := j * TAU / 5.0
		B.mesh_inst(t, B.round_cyl(0.015, 0.10, 0.34, 12), Vector3(sin(a) * 0.15, 5.55 + cos(a) * 0.15, 0), lit_mat, Vector3(0, 0, -a), false)
	B.sphere(t, 0.13, Vector3(0, 5.55, 0), lit_mat, Vector3(1, 1, 0.7), 14)
	var l := OmniLight3D.new()
	l.light_color = Color("ffd08a")
	l.omni_range = 9.0
	l.light_energy = 1.2
	l.position = Vector3(0, 2.6, 2.6)
	t.add_child(l)
	for k in range(9):
		var a := -1.35 + k * 0.33
		var w := 0.36 + 0.10 * (k % 3)
		var h := 0.28 + 0.12 * ((k * 2) % 3)
		_present(t, Vector3(sin(a) * (1.55 + 0.3 * (k % 2)), h * 0.5, cos(a) * (1.55 + 0.3 * (k % 2))), Vector3(w, h, w * 0.9), [["e0705e", "fdf6e6"], ["8fbfb0", "f3cf7c"], ["f3cf7c", "e0705e"], ["9fb8e6", "fdf6e6"], ["c79ad6", "f3cf7c"]][k % 5], a)
	parcel = _present(t, Vector3(0.05, 0.26, 2.25), Vector3(0.62, 0.52, 0.56), ["6fa86a", "e0705e"], 0.2)
	_solid("snow", TREE, 1.7, 3.0)

func _present(t: Node3D, p: Vector3, size: Vector3, cols: Array, turn: float) -> Node3D:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = turn
	t.add_child(g)
	var rib := B.mat(cols[1], 0.6)
	B.mesh_inst(g, B.round_box(size, 0.035), Vector3.ZERO, B.mat(cols[0], 0.75))
	B.mesh_inst(g, B.round_box(Vector3(size.x * 0.17, size.y + 0.014, size.z + 0.014), 0.02), Vector3.ZERO, rib)
	B.mesh_inst(g, B.round_box(Vector3(size.x + 0.014, size.y + 0.014, size.z * 0.17), 0.02), Vector3.ZERO, rib)
	for sx in [-1.0, 1.0]:
		B.sphere(g, size.x * 0.20, Vector3(sx * size.x * 0.17, size.y * 0.5 + size.x * 0.08, 0), rib, Vector3(1, 0.6, 0.55), 14).rotation.z = sx * 0.5
	B.sphere(g, size.x * 0.10, Vector3(0, size.y * 0.5 + size.x * 0.07, 0), rib, Vector3.ONE, 12)
	return g

# ---------------------------------------------------------------- playing
func _left(i: int) -> bool:
	return int(G.event_state()["done"][i]) < G.event_steps()

func register(list: Array) -> void:
	for k in KEYS:
		var key: String = k
		var at := Vector3(15.2, 0, -21.6) if key != "fireworks" else Vector3(65.4, 0, 36.6)
		list.append({"pos": at + (Vector3(0.2, 0, 0.5) if key != "fireworks" else Vector3(-0.15, 0, -0.5)), "r": 2.3, "label": {"eggs": "Egg hunt board", "fireworks": "Fireworks board", "pumpkins": "Pumpkin Night board", "snow": "Snow Day board"}[key], "act": func(): m.hud.open("event"),
			"cond": func(): return shown == key})
	for i in range(10):
		var e := {"pos": Vector3(0, -50, 0), "r": 2.2, "label": "Pick up the painted egg"}
		e["act"] = func(): _find_egg(i)
		e["cond"] = func(): return G.event_on("eggs") and _left(i)
		egg_nodes[i].set_meta("entry", e)
		list.append(e)
	for i in range(6):
		list.append({"pos": (rockets[i] as Node3D).global_position, "r": 1.9, "label": "Light the rocket", "act": func(): _light_rocket(i), "cond": func(): return G.event_on("fireworks") and _left(i)})
	list.append({"pos": RUG, "r": 2.2, "label": "Lie back and watch", "act": _lie_back, "cond": func(): return G.event_on("fireworks") and G.time >= 21 * 60 and not G.event_state()["gift"]})
	for i in range(6):
		list.append({"pos": PUMPKINS[i], "r": 2.2, "label": "Carve the pumpkin", "act": func():
			carving = i
			m.hud.open("carve"), "cond": func(): return G.event_on("pumpkins") and _left(i)})
	for i in range(3):
		list.append({"pos": SNOWMEN[i], "r": 2.4, "label": "Build the snowman", "act": func():
			if G.event_do(i):
				m.player.do_swing()
				m.sparks.burst("snow", SNOWMEN[i] + Vector3(0, 0.6 * int(G.event_state()["done"][i]), 0)), "cond": func(): return G.event_on("snow") and _left(i)})
	list.append({"pos": TREE + Vector3(0, 0, 2.2), "r": 2.3, "label": "Open your present", "act": func():
		if G.event_gift():
			m.sparks.burst("gold", TREE + Vector3(0, 0.4, 2.2)), "cond": func(): return G.event_on("snow") and not G.event_state()["gift"]})

func _find_egg(i: int) -> void:
	var p: Vector3 = egg_nodes[i].position
	if G.event_do(i):
		m.sparks.burst("gold", p)

## Puts everything where today's celebration needs it.
func _arrange(key: String) -> void:
	m.cam_attr.dof_blur_far_enabled = G.gfx >= 2 and key != "fireworks"   # the sky has to be crisp for this
	for k in KEYS:
		sets[k].visible = k == key
		for b in solids[k]:
			# not where the tractor happens to be parked, or it would be stuck fast
			var tl: Vector3 = m.tractor.global_transform.affine_inverse() * b.global_position
			var under: bool = absf(tl.x) < m.tractor.HALF.x + 1.2 and absf(tl.z - m.tractor.MID_Z) < m.tractor.HALF.y + 1.2
			b.collision_layer = B.LAYER_SOLID if k == key and not under else 0
	if key == "eggs":
		var at := G.egg_places()
		for i in range(10):
			egg_nodes[i].position = EGGS[at[i]]
			egg_nodes[i].get_meta("entry")["pos"] = EGGS[at[i]]

func _refresh(key: String) -> void:
	var done: Array = G.event_state()["done"]
	match key:
		"eggs":
			for i in range(10):
				egg_nodes[i].visible = int(done[i]) == 0 and G.time < float(G.event()["close"]) * 60.0
		"fireworks":
			for i in range(6):
				rockets[i].visible = int(done[i]) == 0
		"pumpkins":
			for i in range(6):
				gourds[i]["mat"].set_shader_parameter("face", int(done[i]))
		"snow":
			for i in range(3):
				for j in range(3):
					var was: bool = men[i][j].visible
					men[i][j].visible = int(done[i]) > j
					if men[i][j].visible and not was and shown_state != "":
						# it lands with a little squash
						men[i][j].scale = Vector3(1.12, 0.8, 1.12)
						create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(men[i][j], "scale", Vector3.ONE, 0.45)
			parcel.visible = not G.event_state()["gift"]

func _process(delta: float) -> void:
	var key: String = G.event()["key"] if m.started and G.is_event_day() else ""
	if key == "fireworks" and G.time >= 25 * 60:
		key = ""
	if key != shown or (key != "" and shown_state.get_slice("|", 0) != str(G.day)):
		shown = key
		shown_state = ""
		_arrange(key)
	_update_sky(delta)
	if key == "":
		return
	var st := "%d|%s|%s|%s" % [G.day, G.event_state()["done"], G.event_state()["gift"], G.event_open()]
	if st != shown_state:
		_refresh(key)
		shown_state = st
	var t := Time.get_ticks_msec() / 1000.0
	var dark: float = 1.0 - float(m.day_f)
	lit_mat.emission_energy_multiplier = 0.8 + 2.6 * dark
	match key:
		"eggs":
			for i in range(10):
				egg_glints[i].scale = Vector3.ONE * (1.1 + 0.5 * sin(t * 2.5 + i * 1.3))
		"fireworks":
			for i in range(boats.size()):
				var a := i * 2.4 + t * 0.012
				var r := 2.0 + 0.72 * i
				boats[i].position = POND + Vector3(cos(a) * r, 0.05 + sin(t * 1.3 + i) * 0.025, sin(a) * r)
				boats[i].rotation = Vector3(sin(t * 1.1 + i) * 0.05, a, cos(t * 0.9 + i) * 0.05)
				boat_glow[i].emission_energy_multiplier = (0.5 + 1.5 * dark) * (0.92 + 0.08 * sin(t * 7.0 + i * 2.0))
		"pumpkins":
			for i in range(gourds.size()):
				var lit: bool = gourds[i].get("heap", false) or not _left(i)
				var f := (0.88 + 0.12 * sin(t * 6.0 + i * 1.7) * sin(t * 9.1 + i)) if lit else 0.0
				gourds[i]["mat"].set_shader_parameter("glow", f * (0.35 + 0.9 * dark))
				if gourds[i].has("light"):
					var l: OmniLight3D = gourds[i]["light"]
					l.light_energy = f * dark * 1.7
					l.visible = l.light_energy > 0.02
