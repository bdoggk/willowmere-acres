extends Node3D
## The old mine: a wooden doorway in the foot of the mountain, Gus Hatherley's hut, rails and a
## winding tower. The tunnels themselves are in cave.gd, one Room for each level. What the
## rocks hold today and how far down you've got is in G.mining; the facts are in data/places.json.

const CaveScript := preload("res://scripts/cave.gd")
const DOOR := Vector3(0, 0, -17.2)
const HUT := Vector3(-14.0, 0, -3.5)

var m: Node3D
var nb: Node3D
var n: Node3D
var host := {}
var caves := {}              # level -> Room
var hill_mat: ShaderMaterial
var wheel: Node3D
var smoke: Array = []
var fire: OmniLight3D
var flames: Array = []
var rng := RandomNumberGenerator.new()

func _init() -> void:
	name = "Mine"

func about() -> Dictionary:
	return G.PLACES["mine"]

func open_now() -> bool:
	return G.time >= float(about()["from"]) * 60.0 and G.time < float(about()["to"]) * 60.0

func arrive() -> void:
	host["hello"] = 0
	Folk.dress_for(host["parts"], G.weather == "rain", G.season() == 3)
	tick(0.0)

# ------------------------------------------------------------------ going in and down
func cave(level: int) -> Room:
	if not caves.has(level):
		var c := CaveScript.new()
		c.m = m
		c.mine = self
		c.level = level
		add_child(c)
		c.build_at(n.position + Vector3((level - 1) * 90.0, 0, 0), n.position + DOOR + Vector3(0, 0, 3.0))
		caves[level] = c
	return caves[level]

func enter() -> void:
	if m.horse.ridden:
		return
	G.mine_today()
	m.enter_room(cave(0))

## From one level to another. Going up, you come out at the top of the ladder.
func climb(level: int) -> void:
	var up: bool = level < int(m.room.level)
	m.room.visible = false
	m.room.depart()
	m.room = null
	G.pass_time(3)
	m.enter_room(cave(level))
	if up:
		var c: Room = caves[level]
		m.player.global_position = c.position + c.ladder + Vector3(0, 0, 1.5)
		m.yaw = PI
		m.player.face = 0.0
		m.rig.global_position = m.player.global_position + Vector3(0, m.EYE, 0)

# ------------------------------------------------------------------ out of doors
## The mountain's height here: a steep face with a bite out of it for the doorway.
func _rise(x: float, z: float) -> float:
	var foot := -18.0 - 1.6 * sin(x * 0.17 + 0.5) - 0.9 * sin(x * 0.43) + pow(absf(x) / 24.0, 2.0) * 2.0
	var up := foot - z   # the slopes above don't know about the doorway
	if absf(x) < 3.4:
		foot = lerpf(-19.6, foot, smoothstep(2.2, 3.4, absf(x)))
	var d := foot - z
	var side := smoothstep(47.0, 26.0, absf(x))
	var h := 5.4 * smoothstep(0.0, 2.6, d) + 7.5 * smoothstep(4.0, 9.5, up + sin(x * 0.3) * 1.5) + 12.0 * smoothstep(10.0, 27.0, up + sin(x * 0.19 + 2.0) * 3.0)
	return h * side + (sin(x * 0.9 + z * 0.6) + sin(z * 1.1 - x * 0.5)) * 0.22 * smoothstep(0.0, 1.5, d) - 0.3

const HILL_CODE := """
shader_type spatial;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec4 grass : source_color = vec4(0.42, 0.62, 0.26, 1.0);
uniform float snow = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	vec3 w = pow(abs(normalize(wn)), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 s = texture(stone, wp.zy * 0.17).rgb * w.x + texture(stone, wp.xz * 0.17).rgb * w.y + texture(stone, wp.xy * 0.17).rgb * w.z;
	float n = texture(noise_tex, wp.xz * 0.03 + wp.y * 0.05).r;
	// soft bands of warm and cool rock
	float band = sin(wp.y * 1.15 + n * 7.0) * 0.5 + 0.5;
	vec3 c = mix(vec3(0.74, 0.55, 0.40), vec3(0.56, 0.47, 0.44), band) * (0.42 + 0.50 * s);
	float up = smoothstep(0.50, 0.80, normalize(wn).y + (n - 0.5) * 0.9);
	c = mix(c, mix(grass.rgb * (0.8 + 0.4 * n), vec3(0.93, 0.95, 0.98), snow), up);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	SPECULAR = 0.15;
}
"""

func build(f: Dictionary, at: Node3D) -> void:
	n = at
	rng.seed = 12
	f["clear"] = [Rect2(-46, -62, 92, 46.5), Rect2(-3.0, -18, 6, 12), Rect2(-20, -9, 11, 11), Rect2(9.0, -14, 9, 9), Rect2(-8.4, 2.0, 6.2, 6.2)]
	f["dry"] = func(x: float, z: float) -> bool: return z > -13.0 or absf(x) > 46.0 or z < -60.0
	_mountain()
	_doorway(f)
	_rails()
	_tower()
	_hut(f)
	_camp()
	nb._paths(f, n, [Rect2(-1.6, -17.0, 3.2, 51.0), Rect2(-13.0, 0.4, 12.0, 2.4)])

func _mountain() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 190
	var nz := 132
	for j in range(nz + 1):
		for i in range(nx + 1):
			var x := -47.5 + i * 0.5
			var z := -6.0 - 0.45 * j
			st.add_vertex(Vector3(x, _rise(x, z), z))
	for j in range(nz):
		for i in range(nx):
			var a := j * (nx + 1) + i
			for q in [a, a + nx + 1, a + 1, a + 1, a + nx + 1, a + nx + 2]:
				st.add_index(q)
	st.generate_normals()
	hill_mat = ShaderMaterial.new()
	hill_mat.shader = Shader.new()
	hill_mat.shader.code = HILL_CODE
	hill_mat.set_shader_parameter("stone", load("res://textures/stone_a.png"))
	hill_mat.set_shader_parameter("noise_tex", m.path_noise)
	B.mesh_inst(n, st.commit(), Vector3.ZERO, hill_mat)
	# you can't walk into it
	for k in range(23):
		var x := -44.0 + k * 4.0
		var foot := -18.0 - 1.6 * sin(x * 0.17 + 0.5) - 0.9 * sin(x * 0.43) + pow(absf(x) / 24.0, 2.0) * 2.0
		B.solid(n, Vector3(4.1, 9, 9), Vector3(x, 4, foot - 5.2 + (0.0 if absf(x) > 2.0 else -0.6)))
	# boulders and small crystals along its foot
	for k in range(26):
		var x := rng.randf_range(-36.0, 36.0)
		if absf(x) < 4.2:
			continue
		var foot := -18.0 - 1.6 * sin(x * 0.17 + 0.5) - 0.9 * sin(x * 0.43) + pow(absf(x) / 24.0, 2.0) * 2.0
		var s := rng.randf_range(0.5, 1.5)
		B.mesh_inst(n, Nature.pebble(k % 5), Vector3(x, 0.0, foot + rng.randf_range(0.1, 1.6)), B.tmat("stone", ["cdb49a", "b8aba2", "d8c4a8"][k % 3], 0.5, 0.95), Vector3(0, k * 1.3, 0)).scale = Vector3(1.3, 1.0, 1.15) * s * 0.95
	for q in [[Vector3(5.3, 0.1, -16.6), "amethyst"], [Vector3(-6.4, 0.1, -16.2), "turquoise"], [Vector3(12.5, 0.1, -19.3), "rose_quartz"], [Vector3(-21.5, 0.1, -18.3), "citrine"]]:
		_cluster(n, q[0], String(Critters.GEM_COL[q[1]]), 0.9, 5)

## A spray of crystals growing out of the ground.
static func _cluster(p: Node3D, at: Vector3, hex: String, size: float, cnt: int, glow: float = 0.35) -> void:
	var mt := Critters.gem_mat(hex, glow)
	var m2 := Critters.gem_mat(Color(hex).lightened(0.2).to_html(false), glow)
	for k in range(cnt):
		var a := k * 2.39996 + at.x
		var r := 0.17 * sqrt(float(k)) * size
		Critters.crystal(p, at + Vector3(cos(a) * r, -0.06, sin(a) * r), 0.13 * size * (1.0 - 0.05 * k), size * (1.0 - 0.10 * k), Vector3(cos(a), 0, sin(a)) * 0.55 * sqrt(float(k)) * 0.5, mt if k % 2 == 0 else m2)

func _doorway(f: Dictionary) -> void:
	var wood := B.tmat("bark", "b98458", 0.7, 0.9)
	var g := Node3D.new()
	g.position = DOOR
	n.add_child(g)
	# the dark beyond
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("2b1c16")
	B.mesh_inst(g, B.round_box(Vector3(3.5, 3.9, 0.3), 0.1), Vector3(0, 1.9, -2.2), dark)
	for z in [0.0, -1.1]:
		for sx in [-1.0, 1.0]:
			B.mesh_inst(g, B.round_cyl(0.20, 0.25, 3.7, 18), Vector3(sx * 1.72, 1.8, z), wood, Vector3(0, 0, sx * 0.05))
		B.mesh_inst(g, B.round_cyl(0.23, 0.23, 4.3, 18), Vector3(0, 3.62, z), wood, Vector3(0, 0, PI / 2.0))
	for k in range(7):
		B.mesh_inst(g, B.round_box(Vector3(0.56, 0.14, 1.6), 0.05), Vector3(-1.75 + k * 0.58, 3.92, -0.5), B.mat(["c99a68", "b98955", "d3a674"][k % 3], 0.85), Vector3(0, sin(k * 3.0) * 0.03, 0))
	for sx in [-1.0, 1.0]:
		for k in range(8):
			B.mesh_inst(g, B.round_box(Vector3(0.1, 0.42, 1.7), 0.04), Vector3(sx * 1.84, 0.25 + k * 0.45, -1.0), B.mat(["c99a68", "b98955", "d3a674"][(k + 1) % 3], 0.85))
		# a lantern either side
		var l := Vector3(sx * 1.35, 2.85, 0.35)
		B.cyl(g, 0.02, 0.02, 0.5, l + Vector3(0, 0.45, 0), B.mat("5b6a72", 0.5, 0.3), Vector3.ZERO, 8)
		B.cyl(g, 0.05, 0.17, 0.13, l + Vector3(0, 0.21, 0), B.mat("5f7f86", 0.5, 0.3), Vector3.ZERO, 18)
		var gl := StandardMaterial3D.new()
		gl.albedo_color = Color("ffe9bd")
		gl.emission_enabled = true
		gl.emission = Color("ffc468")
		gl.emission_energy_multiplier = 1.4
		B.cyl(g, 0.12, 0.12, 0.26, l, gl, Vector3.ZERO, 18)
		B.cyl(g, 0.15, 0.16, 0.06, l - Vector3(0, 0.15, 0), B.mat("5f7f86", 0.5, 0.3), Vector3.ZERO, 18)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ffc070")
	lamp.omni_range = 6.5
	lamp.light_energy = 1.6
	lamp.position = Vector3(0, 2.4, 0.2)
	g.add_child(lamp)
	# the sign, with two little picks crossed over it
	B.mesh_inst(g, B.round_box(Vector3(2.9, 0.62, 0.12), 0.05), Vector3(0, 4.45, 0.16), B.mat("d9a875", 0.8))
	nb._lbl(g, "The Old Mine", Vector3(0, 4.45, 0.235), 0.0046, "6a3f26", "fbe9cc")
	for sx in [-1.0, 1.0]:
		var pk := Node3D.new()
		pk.position = Vector3(0, 5.12, 0.16 + sx * 0.03)
		pk.rotation.z = sx * 0.75
		g.add_child(pk)
		pickaxe(pk, "c9dbe6")
	nb._spot(f, DOOR + Vector3(0, 0, 0.4), 2.9, "Go into the mine", enter)

## A pickaxe standing on its handle, 1.1 m tall.
static func pickaxe(p: Node3D, hex: String) -> void:
	B.mesh_inst(p, B.round_cyl(0.030, 0.038, 1.1, 14), Vector3(0, 0, 0), B.mat("d9a875", 0.65))
	var st := B.mat(hex, 0.3, 0.3)
	for sx in [-1.0, 1.0]:
		Critters._tube(p, [Vector3(0, 0.50, 0), Vector3(sx * 0.16, 0.50, 0), Vector3(sx * 0.31, 0.44, 0), Vector3(sx * 0.42, 0.33, 0)], 0.052, 0.010, st, 12)
	B.mesh_inst(p, B.round_box(Vector3(0.13, 0.15, 0.11), 0.03), Vector3(0, 0.50, 0), st)

## Rails on sleepers between two points.
static func track(p: Node3D, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var turn := atan2(d.x, d.z)
	var cnt := int(d.length() / 0.62)
	var parts := []
	for k in range(cnt + 1):
		parts.append([B.round_box(Vector3(1.35, 0.09, 0.22), 0.035), Transform3D(Basis(Vector3.UP, turn + sin(k * 2.3) * 0.03), a.lerp(b, float(k) / cnt) + Vector3(0, 0.03, 0)), Color.WHITE])
	B.mesh_inst(p, B.merge(parts), Vector3.ZERO, B.mat("a87c54", 0.9))
	for sx in [-0.42, 0.42]:
		var off := Vector3(cos(turn), 0, -sin(turn)) * float(sx)
		B.mesh_inst(p, B.round_box(Vector3(0.07, 0.09, d.length()), 0.025), (a + b) * 0.5 + off + Vector3(0, 0.11, 0), B.mat("8d9aa2", 0.4, 0.4), Vector3(0, turn, 0))

## A mine cart, heaped with something.
static func cart(p: Node3D, at: Vector3, turn: float, load_: Array) -> Node3D:
	var g := Node3D.new()
	g.position = at
	g.rotation.y = turn
	p.add_child(g)
	var body := B.mat("5f8fa0", 0.55, 0.1)
	var rim := B.mat("f3cf7c", 0.5)
	for q in [[Vector3(0, 0.72, 0.62), Vector3(1.02, 0.66, 0.09), Vector3(-0.16, 0, 0)], [Vector3(0, 0.72, -0.62), Vector3(1.02, 0.66, 0.09), Vector3(0.16, 0, 0)], [Vector3(0.50, 0.72, 0), Vector3(0.09, 0.66, 1.22), Vector3(0, 0, 0.16)], [Vector3(-0.50, 0.72, 0), Vector3(0.09, 0.66, 1.22), Vector3(0, 0, -0.16)]]:
		B.mesh_inst(g, B.round_box(q[1], 0.04), q[0], body, q[2])
	B.mesh_inst(g, B.round_box(Vector3(0.95, 0.12, 1.2), 0.04), Vector3(0, 0.40, 0), body)
	for q in [[Vector3(0, 1.04, 0.68), Vector3(1.24, 0.09, 0.12)], [Vector3(0, 1.04, -0.68), Vector3(1.24, 0.09, 0.12)], [Vector3(0.56, 1.04, 0), Vector3(0.12, 0.09, 1.42)], [Vector3(-0.56, 1.04, 0), Vector3(0.12, 0.09, 1.42)]]:
		B.mesh_inst(g, B.round_box(q[1], 0.035), q[0], rim)
	for sx in [-0.42, 0.42]:
		for sz in [-0.4, 0.4]:
			B.cyl(g, 0.20, 0.20, 0.09, Vector3(sx, 0.34, sz), B.mat("4a5660", 0.5, 0.3), Vector3(0, 0, PI / 2.0), 22)
			B.sphere(g, 0.055, Vector3(sx * 1.14, 0.34, sz), rim, Vector3.ONE, 12)
	for k in range(17):
		var a := k * 2.4
		var r := 0.105 * sqrt(float(k))
		var s := 0.15 + 0.05 * (k % 3)
		B.mesh_inst(g, Nature.pebble(k % 5), Vector3(cos(a) * r, 1.06 - r * 0.28, sin(a) * r * 1.2), B.mat(load_[k % load_.size()], 0.6, 0.1), Vector3(k, k * 2.0, 0)).scale = Vector3.ONE * s * 0.8
	B.solid(p, Vector3(1.2, 1.5, 1.5), at + Vector3(0, 0.7, 0), turn)
	return g

func _rails() -> void:
	track(n, Vector3(0, 0, -19.5), Vector3(0, 0, -8.5))
	track(n, Vector3(0.1, 0, -8.6), Vector3(5.2, 0, -3.6))
	track(n, Vector3(5.2, 0, -3.5), Vector3(13.5, 0, -2.6))
	cart(n, Vector3(6.9, 0.02, -3.33), PI / 2.0 - 0.10, ["d98a52", "b9a79a", "cbb09a"])
	cart(n, Vector3(10.4, 0.02, -2.95), PI / 2.0 - 0.10, ["a9a09a", "dfe6ea", "c9bfb4"])
	# the buffers at the end, and a heap of stone
	for sz in [-0.45, 0.45]:
		B.mesh_inst(n, B.round_cyl(0.11, 0.13, 1.0, 14), Vector3(13.9, 0.45, -2.6 + sz), B.mat("c98f5c", 0.85))
	B.mesh_inst(n, B.round_box(Vector3(0.2, 0.26, 1.5), 0.06), Vector3(13.8, 0.75, -2.6), B.mat("e8604c", 0.7))
	for k in range(24):
		var a := k * 2.4
		var r := 0.42 * sqrt(float(k))
		B.mesh_inst(n, Nature.pebble(k % 5), Vector3(17.0 + cos(a) * r, 0.75 - r * 0.33, -1.6 + sin(a) * r), B.tmat("stone", ["cdb49a", "b8aba2", "d8c4a8"][k % 3], 0.6, 0.95), Vector3(0, a, 0)).scale = Vector3(1.2, 0.9, 1.1) * (0.46 + 0.12 * (k % 3))
	B.solid_cyl(n, 2.2, 1.5, Vector3(17.0, 0.6, -1.6))

func _tower() -> void:
	var g := Node3D.new()
	g.position = Vector3(13.2, 0, -9.6)
	g.rotation.y = -0.35
	n.add_child(g)
	var wood := B.mat("c98f5c", 0.85)
	var w2 := B.mat("dcb083", 0.85)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_beam(g, Vector3(sx * 1.9, 0, sz * 1.9), Vector3(sx * 0.75, 7.2, sz * 0.75), 0.19, wood)
	for y in [2.3, 4.6]:
		var r := lerpf(1.9, 0.75, y / 7.2)
		for s in [[Vector3(-r, y, -r), Vector3(r, y, -r)], [Vector3(-r, y, r), Vector3(r, y, r)], [Vector3(-r, y, -r), Vector3(-r, y, r)], [Vector3(r, y, -r), Vector3(r, y, r)]]:
			_beam(g, s[0], s[1], 0.12, w2)
	for s in [-1.0, 1.0]:
		_beam(g, Vector3(-1.52, 2.3, s * 1.52), Vector3(1.15, 4.6, s * 1.15), 0.09, w2)
		_beam(g, Vector3(1.52, 2.3, s * 1.52), Vector3(-1.15, 4.6, s * 1.15), 0.09, w2)
	B.mesh_inst(g, B.round_box(Vector3(2.5, 0.2, 2.5), 0.07), Vector3(0, 7.2, 0), w2)
	wheel = Node3D.new()
	wheel.position = Vector3(0, 8.5, 0)
	g.add_child(wheel)
	var red := B.mat("e8604c", 0.6)
	var t := TorusMesh.new()
	t.inner_radius = 1.0
	t.outer_radius = 1.2
	t.rings = 40
	B.mesh_inst(wheel, t, Vector3.ZERO, red, Vector3(0, 0, PI / 2.0))
	for k in range(4):
		B.cyl(wheel, 0.05, 0.05, 2.1, Vector3.ZERO, B.mat("fdf6e6", 0.7), Vector3(k * PI / 4.0, 0, 0), 10)
	B.cyl(wheel, 0.18, 0.18, 0.4, Vector3.ZERO, B.mat("f3cf7c", 0.5), Vector3(0, 0, PI / 2.0), 20)
	for sx in [-0.45, 0.45]:
		_beam(g, Vector3(sx, 7.2, -0.7), Vector3(sx, 8.5, 0), 0.10, wood)
		_beam(g, Vector3(sx, 7.2, 0.7), Vector3(sx, 8.5, 0), 0.10, wood)
	B.cyl(g, 0.03, 0.03, 7.6, Vector3(0, 4.6, 1.1), B.mat("7a6a5a", 0.9), Vector3.ZERO, 8)
	# a round stone well-head below it
	B.cyl(g, 1.05, 1.15, 0.7, Vector3(0, 0.35, 0.6), B.tmat("stone", "d8c9b4", 0.6, 0.95), Vector3.ZERO, 30)
	B.cyl(g, 0.82, 0.82, 0.04, Vector3(0, 0.70, 0.6), B.mat("3a2a22", 1.0), Vector3.ZERO, 30)
	B.solid(n, Vector3(3.9, 6, 3.9), Vector3(13.2, 3, -9.6), -0.35)

static func _beam(p: Node3D, a: Vector3, b: Vector3, r: float, mt: Material) -> void:
	var c := B.mesh_inst(p, B.round_cyl(r, r, a.distance_to(b) + r, 14), (a + b) * 0.5, mt)
	c.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))

func _hut(f: Dictionary) -> void:
	var h := Node3D.new()
	h.position = HUT
	h.rotation.y = 0.5
	n.add_child(h)
	# logs, one on another, with a mossy roof
	var logs := [B.tmat("bark", "c99a6c", 1.0, 0.9), B.tmat("bark", "b98a5e", 1.0, 0.9)]
	for k in range(8):
		var y := 0.38 + k * 0.37
		for z in [-2.1, 2.1]:
			if z > 0.0 and k < 6:
				for sx in [-1.0, 1.0]:
					B.mesh_inst(h, B.round_cyl(0.2, 0.2, 2.35, 16), Vector3(sx * 1.95, y, z), logs[k % 2], Vector3(0, 0, PI / 2.0))
			else:
				B.mesh_inst(h, B.round_cyl(0.2, 0.2, 6.3, 16), Vector3(0, y, z), logs[k % 2], Vector3(0, 0, PI / 2.0))
		for x in [-2.75, 2.75]:
			B.mesh_inst(h, B.round_cyl(0.2, 0.2, 4.9, 16), Vector3(x, y + 0.18, 0), logs[(k + 1) % 2], Vector3(PI / 2.0, 0, 0))
	B.box(h, Vector3(5.4, 3.0, 4.0), Vector3(0, 1.6, 0), B.mat("a87c54", 0.95))
	Roofs.gable(h, 5.9, 4.4, 2.0, 3.2, B.tmat("boards", "c99a6c", 0.6, 0.9), "7f9a5a", 0.6)
	var fz := 2.1
	B.mesh_inst(h, B.round_box(Vector3(1.5, 2.35, 0.16), 0.05), Vector3(0, 1.4, fz), B.mat("fdf6e6", 0.8))
	B.mesh_inst(h, B.round_box(Vector3(1.24, 2.15, 0.16), 0.05), Vector3(0, 1.32, fz + 0.05), B.paint_mat("e0a24a"))
	B.cyl(h, 0.2, 0.2, 0.05, Vector3(0, 1.95, fz + 0.14), m.window_mat, Vector3(PI / 2.0, 0, 0), 22)
	B.sphere(h, 0.06, Vector3(0.42, 1.25, fz + 0.17), B.mat("5b6a72", 0.4, 0.4), Vector3.ONE, 12)
	for sx in [-1.0, 1.0]:
		B.mesh_inst(h, B.round_box(Vector3(1.05, 0.95, 0.12), 0.04), Vector3(sx * 1.95, 1.85, fz + 0.18), B.mat("fdf6e6", 0.8))
		B.mesh_inst(h, B.round_box(Vector3(0.85, 0.75, 0.12), 0.03), Vector3(sx * 1.95, 1.85, fz + 0.21), m.window_mat)
		B.box(h, Vector3(0.85, 0.05, 0.05), Vector3(sx * 1.95, 1.85, fz + 0.28), B.mat("fdf6e6", 0.8))
		B.box(h, Vector3(0.05, 0.75, 0.05), Vector3(sx * 1.95, 1.85, fz + 0.28), B.mat("fdf6e6", 0.8))
	# a stone chimney
	for k in range(9):
		B.mesh_inst(h, B.round_box(Vector3(0.95 - 0.03 * (k % 2), 0.62, 0.95 - 0.03 * ((k + 1) % 2)), 0.14), Vector3(2.95, 0.3 + k * 0.6, -0.7), B.tmat("stone", ["d0b8a0", "bfb0a4"][k % 2], 0.6, 0.95))
	B.cyl(h, 0.24, 0.28, 0.4, Vector3(2.95, 5.75, -0.7), B.mat("c76a4c", 0.8), Vector3.ZERO, 16)
	B.solid(h, Vector3(6.2, 5, 4.7), Vector3(0, 2.5, 0))
	nb._lbl(h, "GUS", Vector3(0, 2.95, fz + 0.24), 0.0042, "fff6e4", "7a5236")
	nb._lamp(h, Vector3(0, 2.6, fz + 1.2), 7.0, 1.4)
	# a table of finds and tools by the door
	var t := Node3D.new()
	t.position = HUT + Vector3(5.3, 0, 2.3)
	t.rotation.y = 0.5
	n.add_child(t)
	B.mesh_inst(t, B.round_box(Vector3(2.3, 0.1, 0.95), 0.04), Vector3(0, 0.92, 0), B.mat("c98f5c", 0.7))
	B.mesh_inst(t, B.round_box(Vector3(2.0, 0.03, 0.8), 0.012), Vector3(0, 0.98, 0), B.tmat("fabric", "4f8f86", 2.0, 0.95))
	for sx in [-1.0, 1.0]:
		for sz in [-0.35, 0.35]:
			B.cyl(t, 0.055, 0.045, 0.9, Vector3(sx, 0.45, sz), B.mat("c98f5c", 0.7), Vector3.ZERO, 12)
	var ids := ["quartz", "amethyst", "turquoise", "citrine"]
	for k in range(4):
		var c := Critters.model(ids[k])
		c.position = Vector3(-0.72 + k * 0.48, 0.99, 0.05)
		c.scale = Vector3.ONE * 0.38
		c.rotation.y = 0.4 * k
		t.add_child(c)
	B.solid(n, Vector3(2.3, 1.3, 0.95), t.position + Vector3(0, 0.65, 0), 0.5)
	for q in [[Vector3(-3.5, 0.62, 2.2), 0.2, "c9dbe6"], [Vector3(-3.9, 0.62, 2.1), -0.25, "a9a4a0"]]:
		var pk := Node3D.new()
		pk.position = q[0]
		pk.rotation = Vector3(-0.22, 0.3, q[1])
		pk.scale = Vector3.ONE * 1.2
		h.add_child(pk)
		pickaxe(pk, q[2])
	nb._barrel(n, HUT + Vector3(-1.0, 0, 4.1))
	nb._crate(n, HUT + Vector3(-3.0, 0, 3.6), 0.7)
	host = nb.town.person(n, "gus", HUT + Vector3(4.7, 0, 1.1), 0.5)
	# a round helmet with a lamp on it, in place of the cook's cap it borrows its looks from
	var head: Node3D = host["parts"]["head"]
	(head.get_node("cap") as Node3D).visible = false
	var hat := Node3D.new()
	hat.position = Vector3(0, 0.37, -0.02)
	hat.rotation.x = -0.10
	head.add_child(hat)
	var yel := B.mat("f6bf3c", 0.4)
	B.sphere(hat, 0.315, Vector3.ZERO, yel, Vector3(1.0, 0.86, 1.02), 32)
	B.cyl(hat, 0.365, 0.38, 0.035, Vector3(0, 0.0, 0.03), yel, Vector3.ZERO, 36)
	B.mesh_inst(hat, B.round_box(Vector3(0.07, 0.06, 0.56), 0.03), Vector3(0, 0.255, -0.02), yel)
	B.cyl(hat, 0.07, 0.08, 0.07, Vector3(0, 0.13, 0.30), B.mat("5b6a72", 0.4, 0.3), Vector3(PI / 2.0 - 0.25, 0, 0), 22)
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color("fff6da")
	lit.emission_enabled = true
	lit.emission = Color("ffe2a0")
	B.sphere(hat, 0.058, Vector3(0, 0.137, 0.325), lit, Vector3(1, 1, 0.5), 18)
	B.no_gi(hat)
	B.solid_cyl(n, 0.42, 1.7, HUT + Vector3(4.7, 0.85, 1.1))
	nb._spot(f, HUT + Vector3(5.6, 0, 2.8), 2.9, "Gus's table", _serve, func(): return host["node"].visible)
	f["host"] = host

func _serve() -> void:
	host["parts"]["talk"] = 2.0
	host["parts"]["joy"] = 1.4
	m.sfx.speak("gus", 1.3)
	m.hud.open("place")

func _camp() -> void:
	var at := Vector3(-5.3, 0, 5.1)
	for k in range(10):
		var a := k * TAU / 10.0
		B.mesh_inst(n, Nature.pebble(k % 5), at + Vector3(cos(a) * 0.72, 0.05, sin(a) * 0.72), B.tmat("stone", ["cdb49a", "b8aba2"][k % 2], 0.8, 0.95), Vector3(0, a, 0)).scale = Vector3.ONE * 0.22
	for k in range(3):
		B.cyl(n, 0.08, 0.09, 0.95, at + Vector3(0, 0.16, 0), B.tmat("bark", "8a5f42", 1.0, 0.95), Vector3(PI / 2.0 - 0.15, k * TAU / 3.0, 0), 12)
	for q in [[0.22, 0.75, "e8642a"], [0.15, 0.50, "f7a83a"], [0.08, 0.28, "ffe08a"]]:
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = Color(q[2])
		var fl := Node3D.new()
		fl.position = at + Vector3(0, 0.28, 0.05 * flames.size())
		n.add_child(fl)
		B.sphere(fl, q[0], Vector3.ZERO, mt, Vector3.ONE, 18)
		B.mesh_inst(fl, B.round_cyl(0.012, float(q[0]) * 0.95, float(q[1]) - float(q[0]), 18), Vector3(0, (float(q[1]) - float(q[0])) * 0.5 + 0.03, 0), mt, Vector3.ZERO, false)
		flames.append(fl)
	fire = OmniLight3D.new()
	fire.light_color = Color("ff9c50")
	fire.omni_range = 7.0
	fire.position = at + Vector3(0, 0.9, 0)
	n.add_child(fire)
	# a kettle on a tripod, and logs to sit on
	for k in range(3):
		var a := k * TAU / 3.0 + 0.5
		_beam(n, at + Vector3(cos(a) * 0.95, 0, sin(a) * 0.95), at + Vector3(0, 1.75, 0), 0.035, B.mat("7a5236", 0.9))
	B.cyl(n, 0.012, 0.012, 0.5, at + Vector3(0, 1.5, 0), B.mat("4a4a50", 0.5, 0.3), Vector3.ZERO, 8)
	B.sphere(n, 0.2, at + Vector3(0, 1.1, 0), B.mat("4f8fa0", 0.35, 0.1), Vector3(1.1, 0.85, 1.1), 24)
	B.cyl(n, 0.025, 0.045, 0.22, at + Vector3(0.24, 1.14, 0), B.mat("4f8fa0", 0.35, 0.1), Vector3(0, 0, -0.9), 12)
	B.sphere(n, 0.04, at + Vector3(0, 1.28, 0), B.mat("f3cf7c", 0.5), Vector3.ONE, 12)
	for q in [[Vector3(-1.9, 0.24, 0.4), 0.2], [Vector3(0.9, 0.24, 1.8), 1.35]]:
		B.mesh_inst(n, B.round_cyl(0.26, 0.28, 1.7, 20), at + q[0], B.tmat("bark", "b98a5e", 1.0, 0.9), Vector3(PI / 2.0, q[1], 0))
		B.solid(n, Vector3(0.6, 0.9, 1.7), at + q[0], q[1])
	B.solid_cyl(n, 0.8, 1.0, at + Vector3(0, 0.5, 0))

func tick(delta: float) -> void:
	var t := G.ticks() / 1000.0
	if m.indoors:
		return
	host["node"].visible = open_now()
	if host["node"].visible:
		var hello: Array = about()["hello"]
		nb.tick_person(host, delta, hello[G.day % hello.size()])
	hill_mat.set_shader_parameter("snow", 1.0 if G.season() == 3 else 0.0)
	hill_mat.set_shader_parameter("grass", [Color("6aa53c"), Color("639a38"), Color("a3a24a"), Color("a39a4a")][G.season()])
	wheel.rotation.x = t * 0.35
	fire.light_energy = 1.3 + sin(t * 9.0) * 0.15 + sin(t * 23.0) * 0.1
	for i in range(flames.size()):
		flames[i].scale = Vector3(1.0 + sin(t * 7.0 + i) * 0.07, 1.0 + sin(t * 8.0 + i * 2.1) * 0.16, 1.0)
