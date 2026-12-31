class_name Room
extends Node3D
## A room you can step into: the shell, windows with a view, lamps and soft furnishings.
## Rooms sit far below the farm, out of sight; main.gd moves the farmer in and out.
## home.gd is the farmhouse, stable.gd the barn, henhouse.gd the coop.

const FLOOR := -60.0                      # how far below the farm the rooms lie

var m: Node3D
var half := Vector2(5, 4)                 # half the room's width and depth
var tall := 3.7
var outside := Vector3.ZERO               # where you stand after stepping out
var dog_spot := Vector3.ZERO              # where Biscuit settles
var dog_lift := 0.0
var spots: Array = []                     # like main.interactables
var glass: Array = []                     # window view materials
var beams: Array = []                     # daylight through the windows (SpotLight3D)
var lamps: Array = []                     # [light, energy by day, energy by night]
var shades: StandardMaterial3D            # glowing lamp shades and bulbs
var fade: ColorRect
var out_yaw := PI                         # which way you look as you step out
var fire: OmniLight3D
var flames: Array = []
var hearth := Vector3.INF                 # where the fire crackles, if there is one

const VIEW_CODE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// a little painted countryside, far behind the glass whichever way you look at it
uniform vec3 top_col : source_color = vec3(0.3, 0.55, 0.85);
uniform vec3 hor_col : source_color = vec3(0.8, 0.9, 0.95);
uniform vec3 hill_col : source_color = vec3(0.35, 0.62, 0.3);
uniform float bright = 1.0;
uniform float night = 0.0;
uniform float wet = 0.0;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
float hill(float a, float s) { return sin(a * 3.0 + s) * 0.045 + sin(a * 7.3 + s * 2.0) * 0.02; }
float hash(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5); }
void fragment() {
	vec3 d = normalize(wp - CAMERA_POSITION_WORLD);
	float a = atan(d.x, d.z);
	float e = d.y / max(0.05, length(d.xz));
	vec3 c = mix(hor_col, top_col, smoothstep(0.0, 0.7, e));
	// round puffy clouds
	vec2 q = vec2(a * 4.0 + TIME * 0.004, e * 7.0);
	float cl = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 o = vec2(float(i) * 1.9 - 12.0 + floor((a + 3.2) * 0.42) * 9.5, 1.9 + sin(float(i) * 2.4) * 0.6);
		cl = max(cl, 1.0 - smoothstep(0.42, 0.5, length((q - o) * vec2(0.7, 1.2))));
	}
	c = mix(c, mix(hor_col, vec3(1.0), 0.6 * (1.0 - night)), cl * 0.75);
	vec2 st = floor(vec2(a, e) * 60.0);
	c += vec3(0.9, 0.9, 0.7) * step(0.985, hash(st)) * night * (1.0 - wet) * (1.0 - smoothstep(0.1, 0.4, length(fract(vec2(a, e) * 60.0) - 0.5)));
	c = mix(c, mix(hill_col, hor_col, 0.45), smoothstep(0.0, 0.006, 0.07 + hill(a, 1.0) - e));
	c = mix(c, hill_col, smoothstep(0.0, 0.006, -0.05 + hill(a, 4.0) - e));
	c = mix(c, hill_col * 0.8, smoothstep(0.0, 0.006, -0.2 + hill(a, 7.0) * 0.6 - e));
	// drops running down the glass
	vec2 g = vec2((wp.x + wp.z) * 16.0, wp.y * 3.0 + TIME * 0.9 + hash(vec2(floor((wp.x + wp.z) * 16.0), 1.0)) * 9.0);
	float drop = step(0.72, hash(floor(g))) * (1.0 - smoothstep(0.08, 0.2, abs(fract(g.x) - 0.5))) * smoothstep(0.0, 0.8, fract(g.y));
	c += drop * wet * 0.14;
	ALBEDO = c * bright;
}
"""

# ------------------------------------------------------------------ small helpers
## A soft rounded block.
func _soft(p: Node3D, size: Vector3, pos: Vector3, mt: Material, r: float = 0.08, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return B.mesh_inst(p, B.round_box(size, r), pos, mt, rot)

func _group(pos: Vector3, rot_y: float = 0.0, parent: Node3D = null) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation.y = rot_y
	(parent if parent else self).add_child(n)
	return n

func _cloth(hex: String, scale: float = 2.0) -> Material:
	return B.tmat("fabric", hex, scale, 0.95)

## A tiling picture drawn in code, laid over anything at a fixed size in metres.
func _drawn(size_m: float, px: int, paint: Callable) -> StandardMaterial3D:
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	for y in range(px):
		for x in range(px):
			img.set_pixel(x, y, paint.call((x + 0.5) / px, (y + 0.5) / px))
	img.generate_mipmaps()
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = ImageTexture.create_from_image(img)
	mt.uv1_triplanar = true
	mt.uv1_world_triplanar = true
	mt.uv1_scale = Vector3.ONE / size_m
	mt.roughness = 0.95
	return mt

func _gingham(hex: String, size_m: float = 0.16) -> StandardMaterial3D:
	var c := Color(hex)
	return _drawn(size_m, 32, func(u: float, v: float) -> Color:
		var k := (0.5 if u < 0.5 else 0.0) + (0.5 if v < 0.5 else 0.0)
		return Color("fdf7ea").lerp(c, k))

## A braided oval rug: rings of colour, each a touch lower than the one inside it.
func _rug(pos: Vector3, r: float, squash: float, cols: Array, on: Node3D = null) -> void:
	for k in range(cols.size()):
		var rr := r * (1.0 - float(k) / cols.size())
		var d := B.cyl(on if on else self, rr, rr + 0.015, 0.03, pos + Vector3(0, 0.012 + k * 0.004, 0), _cloth(cols[k], 3.0), Vector3.ZERO, 40)
		d.scale.z = squash
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _lamp(pos: Vector3, col: String, reach: float, day_e: float, night_e: float, shadow: bool = false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(col)
	l.omni_range = reach
	l.omni_attenuation = 1.2
	l.shadow_enabled = shadow
	l.shadow_blur = 1.5
	l.position = pos
	add_child(l)
	lamps.append([l, day_e, night_e])
	return l

func _spot(pos: Vector3, r: float, label: String, act: Callable) -> void:
	spots.append({"pos": position + pos, "r": r, "label": label, "act": act})

func _pot_plant(pos: Vector3, s: float, pot: String, leaf: String) -> void:
	var g := _group(pos)
	g.scale = Vector3.ONE * s
	B.cyl(g, 0.2, 0.14, 0.3, Vector3(0, 0.15, 0), B.mat(pot, 0.8), Vector3.ZERO, 18)
	B.cyl(g, 0.22, 0.22, 0.07, Vector3(0, 0.29, 0), B.mat(pot, 0.8), Vector3.ZERO, 18)
	var lm := Nature.puff_mat("puffleaf_a", 0.0, 0.7)
	lm.set_shader_parameter("tint", Color(leaf))
	B.mesh_inst(g, Nature.shrub_mesh(), Vector3(0, 0.24, 0), lm).scale = Vector3(0.75, 0.95, 0.75)

func _picture(pos: Vector3, rot_y: float, w: float, h: float, bg: String, kind: int, on: Node3D = null) -> void:
	var g := _group(pos, rot_y, on)
	_soft(g, Vector3(w + 0.12, h + 0.12, 0.05), Vector3.ZERO, B.mat("b98955", 0.6), 0.025)
	_soft(g, Vector3(w, h, 0.02), Vector3(0, 0, 0.022), B.mat(bg, 0.9), 0.006)
	match kind:
		0:  # hills and a sun
			B.sphere(g, h * 0.13, Vector3(w * 0.2, h * 0.2, 0.034), B.mat("f7cf6a", 0.9), Vector3(1, 1, 0.08), 18)
			B.sphere(g, h * 0.42, Vector3(-w * 0.12, -h * 0.3, 0.034), B.mat("8fb56b", 0.9), Vector3(0.8, 0.45, 0.03), 24)
			B.sphere(g, h * 0.36, Vector3(w * 0.18, -h * 0.34, 0.038), B.mat("6f9d55", 0.9), Vector3(0.75, 0.36, 0.03), 24)
		1:  # a flower
			B.box(g, Vector3(0.015, h * 0.5, 0.006), Vector3(0, -h * 0.16, 0.035), B.mat("6f9d55", 0.9))
			for k in range(6):
				var a := k * TAU / 6.0
				B.sphere(g, h * 0.1, Vector3(cos(a) * h * 0.13, h * 0.14 + sin(a) * h * 0.13, 0.034), B.mat("e88a80", 0.9), Vector3(1, 1, 0.1), 14)
			B.sphere(g, h * 0.08, Vector3(0, h * 0.14, 0.038), B.mat("f7cf6a", 0.9), Vector3(1, 1, 0.12), 14)
		2:  # a hen
			B.sphere(g, h * 0.22, Vector3(-0.02, -h * 0.06, 0.034), B.mat("fbf3e2", 0.9), Vector3(1.15, 0.9, 0.06), 20)
			B.sphere(g, h * 0.12, Vector3(w * 0.2, h * 0.14, 0.036), B.mat("fbf3e2", 0.9), Vector3(1, 1, 0.1), 16)
			B.sphere(g, h * 0.05, Vector3(w * 0.2, h * 0.27, 0.036), B.mat("d9534a", 0.9), Vector3(1.2, 1, 0.2), 10)
			B.sphere(g, h * 0.04, Vector3(w * 0.33, h * 0.13, 0.036), B.mat("f0a83c", 0.9), Vector3(1.4, 0.7, 0.2), 10)
			B.sphere(g, h * 0.018, Vector3(w * 0.22, h * 0.17, 0.048), B.mat("2b1a16", 0.4), Vector3(1, 1, 0.3), 8)

## A window in a wall: the view, white casing, glazing bars, a deep sill, gathered
## curtains on a pole, and a shaft of daylight falling into the room.
func _window(pos: Vector3, rot_y: float, w: float, h: float, curtain: String) -> void:
	var g := _group(pos, rot_y)          # local +z points into the room
	var white := B.mat("fdf8ec", 0.6)
	var vm := ShaderMaterial.new()
	vm.shader = glass[0].shader if glass.size() > 0 else Shader.new()
	if glass.is_empty():
		vm.shader.code = VIEW_CODE
	glass.append(vm)
	var pane := QuadMesh.new()
	pane.size = Vector2(w, h)
	B.mesh_inst(g, pane, Vector3(0, 0, 0.015), vm, Vector3.ZERO, false)
	for sx in [-1.0, 1.0]:
		_soft(g, Vector3(0.13, h + 0.24, 0.12), Vector3(sx * (w * 0.5 + 0.05), 0, 0.05), white, 0.03)
	_soft(g, Vector3(w + 0.3, 0.15, 0.13), Vector3(0, h * 0.5 + 0.06, 0.05), white, 0.03)
	_soft(g, Vector3(w + 0.44, 0.09, 0.34), Vector3(0, -h * 0.5 - 0.04, 0.15), white, 0.03)
	_soft(g, Vector3(0.05, h, 0.05), Vector3(0, 0, 0.03), white, 0.015)
	_soft(g, Vector3(w, 0.05, 0.05), Vector3(0, h * 0.12, 0.03), white, 0.015)
	# curtains: rows of soft folds, tied back at the sides
	B.cyl(g, 0.025, 0.025, w + 0.9, Vector3(0, h * 0.5 + 0.26, 0.2), B.mat("b98955", 0.5), Vector3(0, 0, PI / 2.0), 12)
	var cm := _cloth(curtain, 2.5)
	for sx in [-1.0, 1.0]:
		B.sphere(g, 0.05, Vector3(sx * (w * 0.5 + 0.46), h * 0.5 + 0.26, 0.2), B.mat("b98955", 0.5))
		for k in range(5):
			var x: float = sx * (w * 0.5 + 0.34 - k * 0.095)
			B.capsule(g, 0.062, h * (1.12 - k * 0.035), Vector3(x, h * 0.5 + 0.24 - h * (0.56 - k * 0.0175), 0.19 + (k % 2) * 0.025), cm)
		_soft(g, Vector3(0.52, 0.07, 0.17), Vector3(sx * (w * 0.5 + 0.15), -h * 0.2, 0.2), B.mat("f3cf7c", 0.8), 0.03)
	# a scalloped valance
	for k in range(int((w + 0.6) / 0.2)):
		B.sphere(g, 0.13, Vector3(-(w + 0.6) * 0.5 + 0.1 + k * 0.2, h * 0.5 + 0.18, 0.24), cm, Vector3(1, 1.1, 0.4), 12)
	var s := SpotLight3D.new()
	s.spot_range = 8.0
	s.light_specular = 0.05
	s.spot_angle = 40.0
	s.spot_attenuation = 0.7
	s.position = Vector3(0, 0.35, 0.3)
	s.rotation = Vector3(-0.62, PI, 0)      # spots shine along -z: turn to face the room
	s.light_projector = _pane_light()
	s.shadow_enabled = true                # a projected picture needs shadows on
	s.shadow_blur = 1.2
	g.add_child(s)
	beams.append(s)

static var _gobo: ImageTexture
## Four soft panes of light, as the sun throws them on the floor.
func _pane_light() -> ImageTexture:
	if _gobo == null:
		var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
		for y in range(128):
			for x in range(128):
				var p := Vector2(x + 0.5, y + 0.5) / 128.0 - Vector2(0.5, 0.5)
				var e := maxf(absf(p.x), absf(p.y))
				var v := (1.0 - smoothstep(0.27, 0.32, e)) * smoothstep(0.012, 0.035, minf(absf(p.x), absf(p.y)))
				# a faint glow beyond the bright panes
				v = maxf(v, 0.22 * (1.0 - smoothstep(0.2, 0.5, p.length())))
				img.set_pixel(x, y, Color(v, v, v))
		img.generate_mipmaps()
		_gobo = ImageTexture.create_from_image(img)
	return _gobo

func _books(parent: Node3D, from: Vector3, w: float, seed_v: int, h: float = 0.32) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var cols := ["d9705a", "7fa8a0", "f0c56a", "8fa7cf", "a9c08a", "e8a59a", "b98955", "f6e7c4"]
	var x := 0.0
	while x < w - 0.06:
		var t := rng.randf_range(0.045, 0.08)
		var bh := h * rng.randf_range(0.72, 1.0)
		var lean := 0.16 if rng.randf() < 0.12 else 0.0
		_soft(parent, Vector3(t, bh, 0.22), from + Vector3(x + t * 0.5, bh * 0.5, 0), B.mat(cols[rng.randi() % cols.size()], 0.8), 0.012, Vector3(0, 0, lean))
		x += t + 0.006 + lean * 0.3

# ------------------------------------------------------------------ the room

func _armchair(pos: Vector3, rot_y: float, hex: String, cushion: String) -> void:
	var g := _group(pos, rot_y)
	var c := _cloth(hex, 1.6)
	_soft(g, Vector3(1.0, 0.36, 0.9), Vector3(0, 0.34, 0), c, 0.14)
	_soft(g, Vector3(0.68, 0.2, 0.72), Vector3(0, 0.56, 0.08), c, 0.095)
	_soft(g, Vector3(0.95, 0.95, 0.3), Vector3(0, 0.82, -0.36), c, 0.145, Vector3(-0.12, 0, 0))
	for sx in [-1.0, 1.0]:
		_soft(g, Vector3(0.26, 0.5, 0.86), Vector3(sx * 0.46, 0.55, 0.03), c, 0.125)
		for sz in [-0.3, 0.3]:
			B.cyl(g, 0.045, 0.03, 0.18, Vector3(sx * 0.36, 0.09, sz), B.mat("a8744a", 0.6), Vector3.ZERO, 10)
	_soft(g, Vector3(0.44, 0.42, 0.16), Vector3(0.05, 0.84, -0.08), _cloth(cushion, 2.0), 0.078, Vector3(-0.3, 0, 0.15))
	B.solid(self, Vector3(1.0, 1.2, 0.95), pos + Vector3(0, 0.6, 0), rot_y)

func _chair(pos: Vector3, rot_y: float) -> void:
	var g := _group(pos, rot_y)      # the seat faces local +z
	var wood := B.mat("e0b684", 0.7)
	_soft(g, Vector3(0.52, 0.07, 0.5), Vector3(0, 0.55, 0), wood, 0.03)
	_soft(g, Vector3(0.46, 0.09, 0.44), Vector3(0, 0.61, 0), _cloth("8fb8b4", 2.0), 0.042)
	for sx in [-0.2, 0.2]:
		for sz in [-0.19, 0.19]:
			B.cyl(g, 0.03, 0.024, 0.54, Vector3(sx, 0.27, sz), wood, Vector3.ZERO, 10)
		B.cyl(g, 0.026, 0.03, 0.62, Vector3(sx, 0.87, -0.23), wood, Vector3(-0.1, 0, 0), 10)
	for y in [0.86, 1.08]:
		_soft(g, Vector3(0.5, 0.12, 0.045), Vector3(0, y, -0.24 - (y - 0.86) * 0.1), wood, 0.02, Vector3(-0.1, 0, 0))
	B.solid(self, Vector3(0.5, 1.0, 0.5), pos + Vector3(0, 0.5, 0))

## A stone hearth in the middle of the back wall, with a crackling fire.
func fireplace() -> Node3D:
	var g := _group(Vector3(0, 0, -half.y))
	var stone := B.tmat("stone", "e2d5c0", 0.55, 0.9)
	var brick := B.mat("a8604a", 0.95)
	_soft(g, Vector3(2.5, 0.16, 1.35), Vector3(0, 0.08, 0.6), stone, 0.06)
	for sx in [-1.0, 1.0]:
		_soft(g, Vector3(0.55, 1.5, 0.8), Vector3(sx * 0.87, 0.85, 0.4), stone, 0.08)
	_soft(g, Vector3(2.3, 0.5, 0.8), Vector3(0, 1.55, 0.4), stone, 0.08)
	_soft(g, Vector3(1.75, tall - 1.8, 0.62), Vector3(0, 1.8 + (tall - 1.8) * 0.5, 0.31), stone, 0.08)
	_soft(g, Vector3(1.3, 1.25, 0.08), Vector3(0, 0.75, 0.1), B.mat("4a2c22", 1.0), 0.02)
	# an arch of little bricks round the opening
	for k in range(9):
		var a := PI * (k + 0.5) / 9.0
		_soft(g, Vector3(0.15, 0.2, 0.14), Vector3(-cos(a) * 0.6, 1.0 + sin(a) * 0.36, 0.78), brick, 0.035, Vector3(0, 0, atan2(cos(a), sin(a))))
	_soft(g, Vector3(2.75, 0.15, 1.05), Vector3(0, 1.88, 0.47), B.mat("b98352", 0.7), 0.05)
	# logs, embers and round, friendly flames
	for l in [[Vector3(-0.12, 0.25, 0.45), 0.25], [Vector3(0.14, 0.25, 0.55), -0.2], [Vector3(0, 0.4, 0.48), 0.05]]:
		B.cyl(g, 0.085, 0.09, 0.75, l[0], B.tmat("bark", "8a5f42", 1.0, 0.95), Vector3(0, l[1], PI / 2.0), 12)
	for f in [[0.0, 0.26, 0.7, "e8642a"], [-0.24, 0.17, 0.45, "ec7430"], [0.24, 0.18, 0.5, "ea6c2c"], [0.0, 0.17, 0.44, "f7a83a"], [0.0, 0.09, 0.24, "ffe08a"]]:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(f[3])
		# a teardrop: a ball below, drawn up to a soft point
		var fl := _group(Vector3(f[0], 0.34 + float(f[1]) * 0.8, 0.5 + 0.1 * flames.size() * 0.5), 0.0, g)
		B.sphere(fl, f[1], Vector3.ZERO, fm, Vector3(1, 1, 0.5), 20).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		B.mesh_inst(fl, B.round_cyl(0.012, float(f[1]) * 0.95, float(f[2]) - float(f[1]), 20), Vector3(0, (float(f[2]) - float(f[1])) * 0.5 + 0.03, 0), fm, Vector3.ZERO, false).scale.z = 0.5
		flames.append(fl)
	fire = OmniLight3D.new()
	fire.light_color = Color("ff9c50")
	fire.omni_range = 6.5
	fire.position = Vector3(0, 0.85, 1.15)
	g.add_child(fire)
	hearth = Vector3(0, 0.5, 0.6 - half.y)
	return g

# ------------------------------------------------------------------ building
func begin(at: Vector3) -> void:
	position = at + Vector3(0, FLOOR, 0)
	shades = StandardMaterial3D.new()
	shades.albedo_color = Color("ffeccb")
	shades.emission_enabled = true
	shades.emission = Color("ffca80")

func finish() -> void:
	visible = false
	var cl := CanvasLayer.new()
	cl.layer = 50
	add_child(cl)
	fade = ColorRect.new()
	fade.color = Color("2a1c14")
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.modulate.a = 0.0
	fade.visible = false
	cl.add_child(fade)

## Four walls of one material, solid, with a solid ceiling above.
func walls(mt: Material) -> void:
	var hx := half.x
	var hz := half.y
	for w in [[Vector3(0, 0, -hz - 0.15), Vector3(hx * 2.0 + 0.6, tall, 0.3)], [Vector3(0, 0, hz + 0.15), Vector3(hx * 2.0 + 0.6, tall, 0.3)],
			[Vector3(-hx - 0.15, 0, 0), Vector3(0.3, tall, hz * 2.0)], [Vector3(hx + 0.15, 0, 0), Vector3(0.3, tall, hz * 2.0)]]:
		B.mesh_inst(self, B.box_mesh(w[1]), w[0] + Vector3(0, tall * 0.5, 0), mt)
		B.solid(self, (w[1] as Vector3) + Vector3(0, 1, 0), w[0] + Vector3(0, tall * 0.5, 0))
	B.solid(self, Vector3(hx * 2.0 + 1.0, 0.4, hz * 2.0 + 1.0), Vector3(0, tall + 0.2, 0))

## A swag of glowing bulbs between two points.
func bulbs(a: Vector3, b: Vector3, dips: int, n: int) -> void:
	for k in range(n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3(0, sin(fmod(t * dips, 1.0) * PI) * 0.25, 0)
		B.sphere(self, 0.035, p, shades, Vector3(1, 1.25, 1), 8).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A lantern on a hook: honey frame, glowing glass.
func lantern(p: Vector3, reach: float, day_e: float, night_e: float, shadow: bool = false) -> void:
	var frame := B.mat("5f7f86", 0.5, 0.3)
	B.cyl(self, 0.012, 0.012, 0.4, p + Vector3(0, 0.42, 0), frame, Vector3.ZERO, 6)
	B.cyl(self, 0.05, 0.15, 0.12, p + Vector3(0, 0.2, 0), frame, Vector3.ZERO, 18)
	B.cyl(self, 0.105, 0.105, 0.24, p, shades, Vector3.ZERO, 18).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	B.cyl(self, 0.13, 0.14, 0.06, p - Vector3(0, 0.14, 0), frame, Vector3.ZERO, 18)
	_lamp(p - Vector3(0, 0.3, 0), "ffcf92", reach, day_e, night_e, shadow)

## Scoops of golden feed in a painted bin with its lid leaning beside it.
func feed_bin(pos: Vector3, rot_y: float, hex: String) -> void:
	var g := _group(pos, rot_y)
	_soft(g, Vector3(1.1, 0.75, 0.7), Vector3(0, 0.39, 0), B.mat(hex, 0.7), 0.07)
	_soft(g, Vector3(1.0, 0.05, 0.6), Vector3(0, 0.755, 0), B.mat("8a6242", 0.9), 0.02)
	B.sphere(g, 0.42, Vector3(0, 0.72, 0), B.tmat("straw", "ecc264", 3.0, 0.95), Vector3(1.08, 0.36, 0.62), 22)
	_soft(g, Vector3(1.16, 0.07, 0.76), Vector3(0, 1.06, -0.4), B.mat(hex, 0.7), 0.03, Vector3(1.25, 0, 0))
	B.cyl(g, 0.09, 0.07, 0.17, Vector3(0.22, 0.93, 0.02), B.mat("dfe5e6", 0.3, 0.5), Vector3(0.9, 0, 0.3), 16)
	var l := Label3D.new()
	l.font = B.font("Fredoka", 600)
	l.text = "FEED"
	l.font_size = 56
	l.pixel_size = 0.004
	l.outline_size = 0
	l.modulate = Color("fdf6e6")
	l.position = Vector3(0, 0.4, 0.36)
	g.add_child(l)
	B.solid(self, Vector3(1.1, 1.0, 0.8), pos + Vector3(0, 0.5, 0), rot_y)

func hay_bale(pos: Vector3, rot_y: float = 0.0, s: float = 1.0) -> void:
	var g := _group(pos, rot_y)
	g.scale = Vector3.ONE * s
	_soft(g, Vector3(1.05, 0.55, 0.6), Vector3(0, 0.28, 0), B.tmat("straw", "ecc97e", 1.2, 0.95), 0.12)
	for sx in [-0.27, 0.27]:
		_soft(g, Vector3(0.05, 0.565, 0.615), Vector3(sx, 0.28, 0), B.mat("e0705e", 0.8), 0.022)

## A wide door in the front wall that takes you back out.
func door(w: float, h: float, hex: String, hex2: String) -> void:
	var d := _group(Vector3(0, 0, half.y), PI)
	var white := B.mat("fdf8ec", 0.6)
	for lx in [-1.0, 1.0]:
		_soft(d, Vector3(w * 0.5 - 0.03, h, 0.09), Vector3(lx * w * 0.25, h * 0.5, 0.03), B.mat(hex, 0.65), 0.03)
		for y in [0.27, 0.73]:
			_soft(d, Vector3(w * 0.5 - 0.35, h * 0.38, 0.04), Vector3(lx * w * 0.25, h * y, 0.085), B.mat(hex2, 0.65), 0.018)
		B.sphere(d, 0.055, Vector3(lx * 0.12, h * 0.48, 0.13), B.mat("e0b65a", 0.3, 0.7), Vector3.ONE, 14)
		_soft(d, Vector3(0.18, h + 0.1, 0.13), Vector3(lx * (w * 0.5 + 0.08), h * 0.5, 0.05), white, 0.035)
	_soft(d, Vector3(w + 0.45, 0.2, 0.15), Vector3(0, h + 0.1, 0.05), white, 0.05)
	_spot(Vector3(0, 0, half.y - 0.1), 2.1, "Go outside", m.leave_room)

## Something to freshen up each time you come in (override).
func arrive() -> void:
	pass

func depart() -> void:
	pass

# ------------------------------------------------------------------ living in it
func door_pos() -> Vector3:
	return position + Vector3(0, 0, half.y - 1.3)

func keep_in(p: Vector3) -> Vector3:
	return Vector3(clampf(p.x, position.x - half.x + 0.4, position.x + half.x - 0.4), position.y, clampf(p.z, position.z - half.y + 0.4, position.z + half.y - 0.4))

## A quick dip to dark while the farmer steps through the door.
func blink() -> void:
	fade.visible = true
	fade.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(0.08)
	tw.tween_property(fade, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func(): fade.visible = false)

## Biscuit trots in with you and curls up on the cushion.
func settle_dog(dog: Node3D) -> void:
	dog.set_process(false)
	dog.position = position + dog_spot
	dog.rotation.y = -0.5
	(dog.parts["root"] as Node3D).position.y = dog_lift
	var legs: Array = dog.parts["legs"]
	for i in range(legs.size()):
		legs[i].rotation.x = -1.35 if i < 2 else 1.35

func wake_dog(dog: Node3D, at: Vector3) -> void:
	(dog.parts["root"] as Node3D).position.y = 0.0
	dog.position = at
	dog.target = at
	dog.set_process(true)

## Called every frame while you're indoors, after the sky has been worked out.
func light(delta: float, day_f: float, sun_col: Color, top: Color, hor: Color) -> void:
	var t := G.ticks() / 1000.0
	var dim := {"rain": 0.45, "snow": 0.6, "cloud": 0.65}.get(G.weather, 1.0) as float
	var dark := clampf(1.0 - day_f * 1.3, 0.0, 1.0)
	for l in lamps:
		(l[0] as Light3D).light_energy = lerpf(l[1], l[2], maxf(dark, (1.0 - dim) * 0.5))
	if fire:
		fire.light_energy = 1.7 + sin(t * 9.0) * 0.12 + sin(t * 23.0 + 1.0) * 0.1
	for i in range(flames.size()):
		var f: Node3D = flames[i]
		f.scale = Vector3(1.0 + sin(t * 7.0 + i) * 0.06, 1.0 + sin(t * 8.0 + i * 2.1) * 0.14, 1.0)
		f.rotation.z = sin(t * 5.0 + i * 1.7) * 0.1
	for b in beams:
		b.light_energy = 3.8 * day_f * dim
		b.light_color = sun_col
		b.visible = day_f > 0.05
	shades.emission_energy_multiplier = lerpf(0.35, 1.5, dark)
	var hills: Color = [Color("7cb85a"), Color("6aa84c"), Color("c99a4a"), Color("e6edf2")][G.season()]
	for v in glass:
		v.set_shader_parameter("top_col", top)
		v.set_shader_parameter("hor_col", hor)
		v.set_shader_parameter("hill_col", hills.lerp(Color("182238"), dark * 0.85))
		v.set_shader_parameter("night", dark)
		v.set_shader_parameter("bright", lerpf(0.8, 1.15, day_f))
		v.set_shader_parameter("wet", 1.0 if G.weather == "rain" else 0.0)
	# Biscuit breathes slowly, and wags when you pet him
	var dog: Node3D = m.dog
	dog.happy_t = maxf(0.0, dog.happy_t - delta)
	var glad: bool = dog.happy_t > 0.0
	(dog.parts["root"] as Node3D).position.y = dog_lift + sin(t * 1.6) * 0.006
	dog.parts["tail"].rotation.y = sin(t * (11.0 if glad else 1.5)) * (0.6 if glad else 0.15)
	dog.parts["head"].rotation.x = lerpf(dog.parts["head"].rotation.x, -0.15 if glad else 0.22, clampf(delta * 5.0, 0.0, 1.0))
