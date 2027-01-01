extends Room
## One level of the old mine: a winding cave grown out of overlapping circles, with rocks to
## break round its edges and a ladder down to the next. What's in the rocks is up to
## G.rock(); mine.gd builds these as you first go down to them.

const LOOKS := [
	{"wall": ["f0c49a", "cda284"], "floor": "ecd2a8", "amb": "ffe8cc", "amb_e": 0.72, "lamp": "ffcf94", "fade": "3a2418"},
	{"wall": ["cdbcd8", "a79cc0"], "floor": "dccbdc", "amb": "f0e2ff", "amb_e": 0.58, "lamp": "e8a8ff", "fade": "2a1c3a"},
	{"wall": ["7f9cc4", "5c78ac"], "floor": "93aaca", "amb": "a4c8ff", "amb_e": 0.46, "lamp": "7fd8ff", "fade": "101c34"},
]
const SHAPES := [
	[[0.0, 12.2, 2.5], [0.0, 8.0, 2.9], [0.0, 1.0, 6.2], [-8.2, -1.8, 3.6], [7.6, -3.4, 4.0], [0.5, -8.2, 4.2]],
	[[0.0, 12.2, 2.5], [0.6, 7.6, 3.0], [0.0, -1.0, 7.8], [-9.2, 2.6, 3.4], [8.6, -6.6, 4.0]],
	[[0.0, 12.2, 2.5], [-1.0, 7.4, 3.0], [0.0, -2.4, 8.6], [-9.6, -5.0, 3.6], [9.6, 1.0, 3.6]],
]
const ROCKS := [
	[Vector2(-4.6, 4.0), Vector2(4.9, 3.6), Vector2(-9.9, -2.6), Vector2(-7.0, -4.2), Vector2(9.9, -4.4), Vector2(6.7, -6.0), Vector2(2.9, -10.4)],
	[Vector2(-5.2, 4.0), Vector2(5.8, 3.0), Vector2(-11.0, 2.0), Vector2(-9.0, 4.6), Vector2(6.9, -1.6), Vector2(2.6, -7.4), Vector2(10.9, -5.2), Vector2(-5.9, -5.6)],
	[Vector2(-5.6, 3.6), Vector2(4.6, 4.6), Vector2(11.5, 1.6), Vector2(9.6, 3.2), Vector2(7.5, -5.8), Vector2(-11.4, -5.6), Vector2(-9.0, -7.0), Vector2(-7.9, 0.0)],
]
const DOWN := [Vector3(-1.6, 0, -9.6), Vector3(7.8, 0, -8.4), Vector3.ZERO]
const ORE_COL := {"copper_ore": "e8804a", "iron_ore": "7f9ac0", "silver_ore": "e8f0f6", "gold_ore": "ffc93c"}

var mine: Node3D
var level := 0
var ladder := Vector3.ZERO
var look := {}
var shape: Array = []
var bumps := FastNoiseLite.new()
var rocks: Array = []           # {node, at, hits, shake}
var shown := ""
var resting := 0.0              # until the pickaxe is ready again
var boards: Node3D              # across the way down until you've earned it
var pool := Vector3.INF         # x, z, radius in y
var motes: CPUParticles3D
var rng := RandomNumberGenerator.new()

# ------------------------------------------------------------------ its shape
## How far outside the walls a point is (less than nothing is inside).
func edge(x: float, z: float) -> float:
	var d := 99.0
	for c in shape:
		var q: float = Vector2(x - float(c[0]), z - float(c[1])).length() - float(c[2])
		var h := maxf(1.6 - absf(d - q), 0.0) / 1.6
		d = minf(d, q) - h * h * 0.4
	return d + bumps.get_noise_2d(x * 9.0, z * 9.0) * 0.55

func _floor(x: float, z: float) -> float:
	var d := edge(x, z)
	var h := 2.6 * pow(smoothstep(-0.55, 1.5, d), 1.3) + bumps.get_noise_2d(x * 30.0, z * 30.0) * 0.05 * smoothstep(-0.2, -1.4, d)
	if pool != Vector3.INF:
		h -= 0.5 * smoothstep(pool.y + 0.15, pool.y - 0.5, Vector2(x - pool.x, z - pool.z).length())
	return h

func _roof(x: float, z: float) -> float:
	var d := edge(x, z)
	return tall - (tall - 0.9) * pow(smoothstep(-3.0, 1.1, d), 2.2) + bumps.get_noise_2d(x * 12.0 + 90.0, z * 12.0) * 0.8 * smoothstep(0.8, -1.0, d)

func keep_in(p: Vector3) -> Vector3:
	var q := p - position
	for r in rocks:
		if (r["node"] as Node3D).visible:
			q = _out_of(q, r["at"], 0.95)
	if ladder != Vector3.ZERO:
		q = _out_of(q, ladder, 1.0)
	if pool != Vector3.INF:
		q = _out_of(q, Vector3(pool.x, 0, pool.z), pool.y + 0.25)
	for k in range(6):
		var d := edge(q.x, q.z) + 0.75
		if d <= 0.0:
			break
		var g := Vector2(edge(q.x + 0.1, q.z) - edge(q.x - 0.1, q.z), edge(q.x, q.z + 0.1) - edge(q.x, q.z - 0.1))
		if g.length() < 0.0001:
			break
		g = g.normalized() * minf(d, 2.0)
		q.x -= g.x
		q.z -= g.y
	return position + Vector3(q.x, 0, q.z)

func _out_of(q: Vector3, c: Vector3, r: float) -> Vector3:
	var d := Vector2(q.x - c.x, q.z - c.z)
	if d.length() >= r:
		return q
	d = (d if d.length() > 0.001 else Vector2(0, 1)).normalized() * r
	return Vector3(c.x + d.x, q.y, c.z + d.y)

func door_pos() -> Vector3:
	return position + Vector3(0, 0, 11.7)

# ------------------------------------------------------------------ building it
func build_at(at: Vector3, out: Vector3) -> void:
	begin(at)
	outside = out
	out_yaw = PI
	look = LOOKS[level]
	shape = SHAPES[level]
	ladder = DOWN[level]
	half = Vector2(15, 15)
	tall = [4.6, 5.6, 6.6][level]
	dog_spot = Vector3(1.3, 0, 10.6)
	bumps.seed = 5 + level
	bumps.frequency = 0.03
	rng.seed = 40 + level
	if level == 1:
		pool = Vector3(-1.6, 2.1, -3.0)
	elif level == 2:
		pool = Vector3(0.4, 2.7, -4.0)
	_shell()
	_way_in()
	if level < 2:
		_way_down()
	match level:
		0: _gallery()
		1: _hollow()
		2: _deep()
	for i in range(ROCKS[level].size()):
		var n := _group(Vector3(ROCKS[level][i].x, 0, ROCKS[level][i].y), i * 1.3)
		rocks.append({"node": n, "at": n.position, "hits": 0, "shake": 0.0, "what": ""})
		var idx := i
		spots.append({"pos": position + n.position, "r": 2.5, "label": "Break the rock", "act": func(): strike(idx), "cond": func(): return n.visible})
	finish()
	fade.color = Color(look["fade"])

const CAVE_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 hi : source_color;
uniform vec3 lo : source_color;
uniform vec3 ground : source_color;
uniform float stars = 0.0;
varying vec3 lp;
varying vec3 ln;
varying vec2 info;
void vertex() { lp = VERTEX; ln = NORMAL; info = COLOR.rg; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void fragment() {
	vec3 w = pow(abs(normalize(ln)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 s = texture(stone, lp.zy * 0.2).rgb * w.x + texture(stone, lp.xz * 0.2).rgb * w.y + texture(stone, lp.xy * 0.2).rgb * w.z;
	float n = texture(noise_tex, lp.xz * 0.04 + lp.y * 0.06).r;
	float band = sin(lp.y * 2.4 + n * 8.0 + lp.x * 0.15) * 0.5 + 0.5;
	vec3 c = mix(lo, hi, band * 0.75 + 0.25 * n) * (0.45 + 0.75 * s);
	// trodden sand in the middle
	float path = smoothstep(0.35, 0.05, info.r) * info.g;
	c = mix(c, ground * (0.86 + 0.25 * n), path);
	// darker where floor and roof meet
	c *= mix(0.55, 1.0, smoothstep(1.0, 0.30, info.r));
	ALBEDO = c;
	ROUGHNESS = 0.92;
	SPECULAR = 0.2;
	if (stars > 0.5 && info.g < 0.5) {
		vec2 g = lp.xz * 2.1;
		vec2 id = floor(g);
		float h = hash(id);
		vec2 o = vec2(hash(id + 3.1), hash(id + 7.7)) * 0.6 + 0.2;
		float d = length(fract(g) - o);
		float on = step(0.45, h) * (0.55 + 0.45 * sin(TIME * (0.6 + h) + h * 40.0));
		float size = 0.05 + 0.07 * fract(h * 17.0);
		EMISSION = mix(vec3(0.35, 0.85, 1.0), vec3(0.7, 1.0, 0.85), fract(h * 9.0)) * on * (smoothstep(size, size * 0.4, d) * 2.4 + smoothstep(0.4, 0.0, d) * 0.16);
	}
}
"""

func _shell() -> void:
	var step := 0.4
	var nx := 78
	var nz := 78
	var mt := ShaderMaterial.new()
	mt.shader = Shader.new()
	mt.shader.code = CAVE_CODE
	mt.set_shader_parameter("stone", load("res://textures/stone_a.png"))
	mt.set_shader_parameter("noise_tex", m.path_noise)
	mt.set_shader_parameter("hi", Color(look["wall"][0]))
	mt.set_shader_parameter("lo", Color(look["wall"][1]))
	mt.set_shader_parameter("ground", Color(look["floor"]))
	mt.set_shader_parameter("stars", 1.0 if level == 2 else 0.0)
	for top in [false, true]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var far := PackedFloat32Array()
		for j in range(nz + 1):
			for i in range(nx + 1):
				var x := (i - nx * 0.5) * step
				var z := (j - nz * 0.5) * step
				var d := edge(x, z)
				far.append(d)
				st.set_color(Color(smoothstep(-2.6, 1.2, d), 0.0 if top else 1.0, 0))
				st.add_vertex(Vector3(x, _roof(x, z) if top else _floor(x, z), z))
		for j in range(nz):
			for i in range(nx):
				var a := j * (nx + 1) + i
				if minf(minf(far[a], far[a + 1]), minf(far[a + nx + 1], far[a + nx + 2])) > 1.5:
					continue
				for q in ([a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2] if top else [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]):
					st.add_index(q)
		st.generate_normals()
		var mesh := st.commit()
		var mi := B.mesh_inst(self, mesh, Vector3.ZERO, mt, Vector3.ZERO, false)
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		# so the camera stays on this side of the rock
		var body := StaticBody3D.new()
		body.collision_layer = B.LAYER_SOLID
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var tri := mesh.create_trimesh_shape()
		tri.backface_collision = true
		cs.shape = tri
		body.add_child(cs)
		add_child(body)
		if not top:
			body.collision_layer = 0          # you walk on the flat; keep_in minds the walls

## Two uprights and a beam, with a lantern if there's to be light.
func _prop(z: float, x: float, w: float, lit: bool, h: float = 3.0) -> void:
	var wood := B.tmat("bark", "c08f62", 0.8, 0.9)
	for sx in [-1.0, 1.0]:
		B.mesh_inst(self, B.round_cyl(0.15, 0.18, h, 16), Vector3(x + sx * w, h * 0.5, z), wood, Vector3(0, 0, sx * 0.04))
	B.mesh_inst(self, B.round_cyl(0.17, 0.17, w * 2.0 + 0.9, 16), Vector3(x, h + 0.04, z), wood, Vector3(0, 0, PI / 2.0))
	if lit:
		_light(Vector3(x, h - 0.62, z), 9.0, 2.0)

func _light(p: Vector3, reach: float, e: float, col: String = "") -> void:
	var l := _lamp(p - Vector3(0, 0.25, 0), look["lamp"] if col == "" else col, reach, e, e)
	l.name = "Light"
	if col == "":
		var frame := B.mat("5f7f86", 0.5, 0.3)
		B.cyl(self, 0.012, 0.012, 0.45, p + Vector3(0, 0.42, 0), frame, Vector3.ZERO, 6)
		B.cyl(self, 0.05, 0.16, 0.12, p + Vector3(0, 0.2, 0), frame, Vector3.ZERO, 18)
		B.cyl(self, 0.115, 0.115, 0.26, p, shades, Vector3.ZERO, 18).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.cyl(self, 0.14, 0.15, 0.06, p - Vector3(0, 0.15, 0), frame, Vector3.ZERO, 18)

func _rungs(at: Vector3, h: float, lean: float) -> void:
	var g := _group(at)
	g.rotation.x = lean
	var wood := B.mat("dcb083", 0.8)
	for sx in [-0.34, 0.34]:
		B.mesh_inst(g, B.round_cyl(0.055, 0.06, h, 12), Vector3(sx, h * 0.5, 0), wood)
	for k in range(int(h / 0.36)):
		B.mesh_inst(g, B.round_cyl(0.035, 0.035, 0.72, 10), Vector3(0, 0.3 + k * 0.36, 0), B.mat("c98f5c", 0.8), Vector3(0, 0, PI / 2.0))

func _way_in() -> void:
	if level == 0:
		_prop(13.4, 0.0, 1.45, false, 2.7)
		# daylight from outside
		var day := StandardMaterial3D.new()
		day.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		day.albedo_color = Color("fff3d6")
		B.mesh_inst(self, B.round_box(Vector3(2.7, 2.7, 0.2), 0.1), Vector3(0, 1.3, 14.0), day, Vector3.ZERO, false)
		_light(Vector3(0, 2.1, 12.4), 7.0, 1.6, "fff0cc")
		_spot(Vector3(0, 0, 13.2), 2.3, "Go outside", m.leave_room)
	else:
		_rungs(Vector3(0, 0, 12.9), 4.6, 0.13)
		_light(Vector3(0, 3.4, 12.2), 6.0, 1.3, "ffe6bc")
		_spot(Vector3(0, 0, 12.9), 2.1, "Climb up", func(): mine.climb(level - 1))

func _way_down() -> void:
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(LOOKS[level + 1]["fade"])
	B.cyl(self, 0.82, 0.82, 0.05, ladder + Vector3(0, 0.07, 0), dark, Vector3.ZERO, 32)
	for k in range(13):
		var a := k * TAU / 13.0
		B.mesh_inst(self, Nature.pebble(k % 5), ladder + Vector3(cos(a) * 0.92, 0.08, sin(a) * 0.92), B.tmat("stone", look["wall"][k % 2], 0.8, 0.95), Vector3(0, a, 0)).scale = Vector3.ONE * 0.30
	_rungs(ladder + Vector3(0, -0.5, -0.45), 2.1, 0.10)
	boards = _group(ladder + Vector3(0, 0.34, 0.1))
	for k in range(4):
		_soft(boards, Vector3(2.1, 0.09, 0.36), Vector3(0, 0.02 * (k % 2), -0.6 + k * 0.40), B.mat(["d9a875", "c98f5c"][k % 2], 0.85), 0.03, Vector3(0, [0.06, -0.10, 0.04, -0.05][k], 0))
	var sign_ := _group(ladder + Vector3(1.35, 0, 0.5), -0.3)
	B.mesh_inst(sign_, B.round_cyl(0.05, 0.06, 1.3, 12), Vector3(0, 0.65, 0), B.mat("c98f5c", 0.85))
	_soft(sign_, Vector3(0.72, 0.5, 0.08), Vector3(0, 1.25, 0.03), B.mat("fbe9cc", 0.8), 0.05)
	_soft(sign_, Vector3(0.12, 0.22, 0.03), Vector3(0, 1.32, 0.08), B.mat("e0705e", 0.8), 0.012)
	for sx in [-1.0, 1.0]:
		_soft(sign_, Vector3(0.22, 0.07, 0.03), Vector3(sx * 0.07, 1.18, 0.08), B.mat("e0705e", 0.8), 0.012, Vector3(0, 0, sx * 0.78))
	_light(ladder + Vector3(0, 1.7, 0.9), 4.5, 0.9, LOOKS[level + 1]["lamp"])
	_spot(ladder, 2.3, "Climb down", go_down)

func go_down() -> void:
	if G.mine_open(level + 1):
		mine.climb(level + 1)
		return
	var more := int(G.PLACES["mine"]["levels"][level + 1]["needs"]) - int(G.mining["total"])
	G.say("Gus has boarded this up for now. Break %d more %s and it's yours to explore." % [more, "rock" if more == 1 else "rocks"])

func _pebbles(cnt: int) -> void:
	for k in range(cnt):
		var c: Array = shape[1 + k % (shape.size() - 1)]
		var a := rng.randf() * TAU
		var p := Vector3(float(c[0]) + cos(a) * (float(c[2]) - 0.5), 0, float(c[1]) + sin(a) * (float(c[2]) - 0.5))
		if edge(p.x, p.z) < -1.2 or edge(p.x, p.z) > 0.0:
			continue
		var s := rng.randf_range(0.25, 0.7)
		p.y = _floor(p.x, p.z)
		B.mesh_inst(self, Nature.pebble(k % 5), p, B.tmat("stone", look["wall"][k % 2], 0.7, 0.95), Vector3(0, a, 0)).scale = Vector3(1.2, 0.8, 1.0) * s * 0.75

func _spikes(cnt: int) -> void:
	var mt := B.tmat("stone", look["wall"][0], 0.5, 0.95)
	for k in range(cnt):
		var c: Array = shape[2 + k % (shape.size() - 2)]
		var a := k * 2.4
		var r := float(c[2]) * rng.randf_range(0.55, 0.85)
		var p := Vector3(float(c[0]) + cos(a) * r, 0, float(c[1]) + sin(a) * r)
		if edge(p.x, p.z) > -0.8:
			continue
		var h := rng.randf_range(0.5, 1.3)
		B.mesh_inst(self, B.round_cyl(0.2, 0.03, h, 14), Vector3(p.x, _roof(p.x, p.z) - h * 0.36, p.z), mt)

func _shroom(p: Vector3, s: float, hex: String) -> void:
	var g := _group(p, p.x)
	g.scale = Vector3.ONE * s
	B.mesh_inst(g, B.round_cyl(0.05, 0.08, 0.5, 14), Vector3(0, 0.22, 0), B.mat("fff3e0", 0.7))
	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(hex)
	cap.emission_enabled = true
	cap.emission = Color(hex)
	cap.emission_energy_multiplier = 0.75
	B.sphere(g, 0.26, Vector3(0, 0.46, 0), cap, Vector3(1, 0.62, 1), 22)
	for k in range(5):
		var a := k * 2.4
		B.sphere(g, 0.045, Vector3(cos(a) * 0.15, 0.585 - 0.02 * (k % 2), sin(a) * 0.15), B.mat("fff8ea", 0.7), Vector3(1, 0.5, 1), 10)

func _water(hex: String, glow: float) -> void:
	var mt := StandardMaterial3D.new()
	mt.albedo_color = Color(hex, 0.86)
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.roughness = 0.06
	mt.emission_enabled = true
	mt.emission = Color(hex)
	mt.emission_energy_multiplier = glow
	B.cyl(self, pool.y + 0.1, pool.y + 0.1, 0.02, Vector3(pool.x, -0.05, pool.z), mt, Vector3.ZERO, 48).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for k in range(20):
		var a := k * TAU / 20.0
		B.mesh_inst(self, Nature.pebble(k % 5), Vector3(pool.x + cos(a) * (pool.y + 0.06), 0.0, pool.z + sin(a) * (pool.y + 0.06)), B.tmat("stone", look["wall"][k % 2], 0.7, 0.95), Vector3(0, a * 3.0, 0)).scale = Vector3(1.1, 0.7, 1.0) * (0.34 + 0.12 * sin(k * 2.7))

func _gallery() -> void:
	mine.track(self, Vector3(0, 0, 13.5), Vector3(0, 0, 3.6))
	mine.track(self, Vector3(0.05, 0, 3.5), Vector3(4.2, 0, -2.4))
	mine.cart(self, Vector3(3.2, 0.02, -1.0), -0.61 + PI, ["e8804a", "b9a79a", "9fb0bd"])
	_prop(8.6, 0.0, 2.35, true)
	_prop(4.6, 0.0, 3.5, false, 3.4)
	_prop(-4.9, 0.6, 2.7, true)
	_light(Vector3(-6.7, 2.5, -1.8), 8.5, 2.1)
	_light(Vector3(6.6, 2.6, -2.8), 8.5, 2.1)
	_light(Vector3(-0.6, 3.2, 1.4), 9.5, 2.0)
	for q in [[Vector3(-3.3, 0, 7.4), 0.0], [Vector3(-9.0, 0, 0.4), 1.0]]:
		mine.nb._barrel(self, q[0])
	mine.nb._crate(self, Vector3(3.0, 0, 7.0), 0.4)
	_pebbles(34)
	_spikes(10)
	mine._cluster(self, Vector3(-3.8, 0.1, -10.2), "ffb52a", 0.8, 5, 0.4)
	mine._cluster(self, Vector3(10.9, 0.2, -2.4), "a765e6", 0.9, 5, 0.4)

func _hollow() -> void:
	_water("8fb8ff", 0.25)
	for q in [[Vector3(-3.9, 0.1, -7.0), "a765e6", 1.9, 7], [Vector3(4.6, 0.1, -6.9), "ff8fb4", 1.4, 6], [Vector3(-7.6, 0.1, -1.5), "c88bff", 1.3, 6], [Vector3(8.2, 0.1, -2.9), "a765e6", 1.3, 6], [Vector3(-3.5, 0.1, 6.6), "ff8fb4", 0.9, 5], [Vector3(3.8, 0.1, 6.2), "c88bff", 1.0, 5], [Vector3(-12.0, 0.1, 4.0), "a765e6", 1.1, 5], [Vector3(11.9, 0.1, -7.8), "ff8fb4", 1.2, 5]]:
		mine._cluster(self, q[0], q[1], q[2], q[3], 0.5)
	# and some growing down from the roof
	for q in [Vector3(-2.0, 0, -1.0), Vector3(3.4, 0, -3.8), Vector3(1.0, 0, 2.6)]:
		var h := _group(Vector3(q.x, _roof(q.x, q.z) + 0.1, q.z))
		h.rotation.x = PI
		mine._cluster(h, Vector3.ZERO, "c88bff", 1.1, 6, 0.6)
	for q in [[Vector3(1.2, 0, -6.3), 1.1, "7fe0d0"], [Vector3(1.8, 0, -6.0), 0.7, "7fe0d0"], [Vector3(-5.6, 0, 2.5), 0.9, "8fd8ff"], [Vector3(6.4, 0, 1.2), 1.0, "7fe0d0"], [Vector3(6.8, 0, 0.7), 0.6, "8fd8ff"]]:
		_shroom(q[0], q[1], q[2])
	_light(Vector3(-3.0, 2.4, -4.6), 9.0, 1.7, "e6c2ff")
	_light(Vector3(4.2, 2.6, -2.0), 9.0, 1.6, "ffc4de")
	_light(Vector3(-8.6, 2.0, 2.4), 6.5, 1.4, "cdb8ff")
	_light(Vector3(0.8, 2.4, 6.6), 7.5, 1.3)
	_pebbles(26)
	_spikes(8)
	_motes("f0d0ff", 30)

func _deep() -> void:
	_water("3fa8e8", 0.45)
	for q in [[Vector3(-3.6, 0.1, -9.4), "4fd8ff", 2.3, 8], [Vector3(4.3, 0.1, -9.0), "3f7bea", 1.8, 7], [Vector3(-7.6, 0.1, 2.6), "4fd8ff", 1.1, 5], [Vector3(7.6, 0.1, 3.9), "7f8bff", 1.2, 6], [Vector3(-12.4, 0.1, -3.8), "3f7bea", 1.1, 5], [Vector3(12.4, 0.1, -0.4), "4fd8ff", 1.1, 5]]:
		mine._cluster(self, q[0], q[1], q[2], q[3], 0.7)
	for q in [[Vector3(-3.8, 0, 4.8), 1.1, "6fe8ff"], [Vector3(-4.3, 0, 4.3), 0.7, "8f9bff"], [Vector3(3.9, 0, -0.2), 0.8, "6fe8ff"], [Vector3(-3.3, 0, -1.2), 0.9, "6fe8ff"], [Vector3(8.1, 0, -3.2), 1.0, "8f9bff"], [Vector3(-6.3, 0, -7.2), 1.0, "6fe8ff"]]:
		_shroom(q[0], q[1], q[2])
	# threads of light, like a beaded curtain
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("bff4ff")
	glow.emission_enabled = true
	glow.emission = Color("6fe0ff")
	glow.emission_energy_multiplier = 1.6
	var parts := []
	for k in range(70):
		var a := k * 2.4
		var r := 0.95 * sqrt(float(k))
		var p := Vector3(cos(a) * r, 0, -2.6 + sin(a) * r)
		if edge(p.x, p.z) > -1.6:
			continue
		var n := 3 + k % 5
		for j in range(n):
			parts.append([B.sph_mesh(0.022, 0.05, 8), Transform3D(Basis(), Vector3(p.x, _roof(p.x, p.z) - 0.1 - j * 0.17, p.z)), Color.WHITE])
	B.mesh_inst(self, B.merge(parts), Vector3.ZERO, glow, Vector3.ZERO, false)
	_light(Vector3(-3.4, 2.6, -6.8), 10.0, 1.7, "5fd0ff")
	_light(Vector3(4.6, 2.8, -4.0), 10.0, 1.5, "7f9bff")
	_light(Vector3(-9.2, 2.0, -4.4), 6.5, 1.3, "5fd0ff")
	_light(Vector3(9.0, 2.2, 1.0), 7.0, 1.3, "8fb0ff")
	_light(Vector3(-0.8, 2.5, 6.6), 7.5, 1.2, "a8d8ff")
	_pebbles(28)
	_spikes(8)
	_motes("bff4ff", 46)

## Specks of light drifting about.
func _motes(hex: String, cnt: int) -> void:
	var p := CPUParticles3D.new()
	p.amount = cnt
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(8, 1.6, 8)
	p.position = Vector3(0, 2.0, -1.5)
	p.direction = Vector3(0.3, 1, 0.2)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.03
	p.initial_velocity_max = 0.16
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.albedo_color = Color(hex)
	p.mesh = B.sph_mesh(0.018, 0.036, 8)
	p.mesh.surface_set_material(0, mt)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	motes = p

# ------------------------------------------------------------------ rocks
func arrive() -> void:
	resting = 0.0
	refresh()

func depart() -> void:
	resting = 0.0
	if m.wild.held == 10:
		m.wild.held = 0

## Sets out today's rocks, and opens the way down once you've earned it.
func refresh() -> void:
	shown = str(G.mine_today()["broken"][level]) + str(G.mining["salt"])
	for i in range(rocks.size()):
		var r: Dictionary = rocks[i]
		var n: Node3D = r["node"]
		n.visible = i < int(G.PLACES["mine"]["levels"][level]["rocks"]) and not i in G.mining["broken"][level]
		var what := str(G.rock(level, i))
		spots_label(i, "Break the crystals" if G.rock(level, i).has("gem") else "Break the rock")
		if what == r["what"]:
			continue
		r["what"] = what
		r["hits"] = 0
		for c in n.get_children():
			c.queue_free()
		_boulder(n, G.rock(level, i), i)
	if boards:
		boards.visible = not G.mine_open(level + 1)

func spots_label(i: int, text: String) -> void:
	for s in spots:
		if (s["pos"] as Vector3).is_equal_approx(position + (rocks[i]["at"] as Vector3)):
			s["label"] = text

func _boulder(n: Node3D, got: Dictionary, i: int) -> void:
	var stone := B.tmat("stone", ["d6c8ba", "c4bcc8", "a9bcd0"][level], 0.7, 0.95)
	B.mesh_inst(n, Nature.pebble(i % 5), Vector3(0, 0.05, 0), stone).scale = Vector3(0.82, 0.78, 0.76)
	B.mesh_inst(n, Nature.pebble((i + 2) % 5), Vector3(0.48, 0.05, 0.22), stone, Vector3(0, 1, 0)).scale = Vector3(0.42, 0.36, 0.38)
	B.mesh_inst(n, Nature.pebble((i + 3) % 5), Vector3(-0.50, 0.04, -0.12), stone, Vector3(0, 2, 0)).scale = Vector3(0.38, 0.30, 0.38)
	if got.has("gem"):
		mine._cluster(n, Vector3(0, 0.62, 0), Critters.GEM_COL[got["gem"]], 0.66, 7, 0.45)
		mine._cluster(n, Vector3(0.52, 0.26, 0.40), Critters.GEM_COL[got["gem"]], 0.34, 4, 0.45)
		return
	# nuggets with flat faces that wink as you walk by
	var mt := Critters.gem_mat(ORE_COL[got["ore"]], 0.10)
	mt.metallic = 0.25
	var nug := Critters.cut([[0.0, -0.9], [0.8, -0.5], [1.0, 0.1], [0.6, 0.65], [0.0, 0.8]], 7, 0.3)
	for k in range(13):
		var a := k * 2.39996
		var y := 0.12 + 0.052 * k
		var r := 0.70 * sqrt(maxf(0.05, 1.0 - pow((y - 0.28) / 0.66, 2.0)))
		B.mesh_inst(n, nug, Vector3(cos(a) * r, y, sin(a) * r * 0.94), mt, Vector3(k, k * 2.0, 0), false).scale = Vector3.ONE * (0.11 + 0.035 * (k % 3))

## A swing of the pickaxe at rock i.
func strike(i: int) -> void:
	if resting > 0.0 or not rocks[i]["node"].visible:
		return
	var pick := G.pickaxe()
	if G.energy < float(pick["energy"]):
		G.use_energy(float(pick["energy"]))          # says you're too tired
		return
	var r: Dictionary = rocks[i]
	var n: Node3D = r["node"]
	resting = 0.55
	m.wild.held = 10
	m.player.set_tool_look(10)
	var to: Vector3 = n.global_position - m.player.global_position
	m.player.face = atan2(to.x, to.z)
	m.player.do_swing()
	r["hits"] = int(r["hits"]) + 1
	r["shake"] = 1.0
	var last: bool = int(r["hits"]) >= int(pick["hits"])
	get_tree().create_timer(0.16).timeout.connect(func(): _land(i, last))

func _land(i: int, last: bool) -> void:
	if m.room != self:
		return
	var n: Node3D = rocks[i]["node"]
	m.sparks.burst("stone", n.global_position + Vector3(0, 0.5, 0))
	m.sfx.play("rock_break" if last else "pick")
	if not last:
		return
	var got := G.break_rock(level, i)
	if got.is_empty():
		rocks[i]["hits"] = 0
		return
	n.visible = false
	var at := n.global_position
	if got["gem"]:
		m.sparks.burst("gold", at + Vector3(0, 0.4, 0))
		m.sfx.play("crystal")
		m.wild._show(got["k"])
	else:
		G.say("+%d %s" % [int(got["n"]), String(G.ITEMS[got["k"]]["name"]).to_lower()])
		m.sfx.play("pickup")
	var was := boards != null and boards.visible
	refresh()
	if was and not boards.visible:
		m.sfx.play("level", -4.0)
		G.say("You've earned Gus's trust: the way down to %s is open!" % String(G.PLACES["mine"]["levels"][level + 1]["name"]).replace("The ", "the "))

# ------------------------------------------------------------------ every frame
func light(delta: float, _day_f: float, _sun_col: Color, _top: Color, _hor: Color) -> void:
	var t := G.ticks() / 1000.0
	m.env.ambient_light_color = Color(look["amb"])
	m.env.ambient_light_energy = look["amb_e"]
	shades.emission_energy_multiplier = 1.5
	var k := 0
	for l in lamps:
		k += 1
		(l[0] as Light3D).light_energy = float(l[1]) * (1.0 + 0.05 * sin(t * 3.1 + k * 2.0) + 0.03 * sin(t * 11.0 + k))
	if resting > 0.0:
		resting -= delta
		if resting <= 0.0 and m.wild.held == 10:
			m.wild.held = 0
	if shown != str(G.mining["broken"][level]) + str(G.mining["salt"]):
		refresh()
	for r in rocks:
		if float(r["shake"]) > 0.0:
			r["shake"] = maxf(float(r["shake"]) - delta * 3.0, 0.0)
			var s: float = r["shake"]
			(r["node"] as Node3D).position = (r["at"] as Vector3) + Vector3(sin(t * 60.0) * 0.05 * s, 0, cos(t * 47.0) * 0.04 * s)
