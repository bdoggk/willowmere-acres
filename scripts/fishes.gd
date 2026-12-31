class_name Fishes
extends RefCounted
## The fish, painted from the "look" of each in data/fish.json: a plump little model to hold
## up when you catch one, and a drawing of it for the fish book.

## How deep the body is at t (0 nose, 1 where the tail starts), as a share of its full height.
static func shape(t: float) -> float:
	return maxf(pow(sin(PI * pow(clampf(t, 0.0, 1.0), 0.66)), 0.72), 0.2 * smoothstep(0.0, 1.0, (t - 0.7) / 0.3))

## The colour at t along the body and up (-1 belly to 1 back).
static func paint(l: Dictionary, t: float, up: float, turn: float) -> Color:
	var c := Color(l["belly"]).lerp(Color(l["side"]), smoothstep(-0.65, -0.15, up))
	c = c.lerp(Color(l["back"]), smoothstep(0.2, 0.7, up))
	var pc := Color(l["pat_col"])
	match String(l["pat"]):
		"stripes":
			if t > 0.24 and t < 0.92 and up > -0.45:
				c = c.lerp(pc, smoothstep(0.25, 0.6, sin(t * 44.0)) * 0.9)
		"band":
			c = c.lerp(pc, smoothstep(0.28, 0.12, absf(up - 0.12)) * smoothstep(0.12, 0.24, t) * 0.9)
		"spots":
			if t > 0.24 and up > -0.35:
				var g := Vector2(t * 13.0, up * 2.6 + (0.5 if int(floor(t * 13.0)) % 2 else 0.0))
				c = c.lerp(pc, smoothstep(0.34, 0.22, (g - g.floor() - Vector2(0.5, 0.5)).length()) * 0.9)
		"scales":
			if t > 0.26 and up > -0.6:
				c = c.lerp(pc, smoothstep(0.1, 0.8, sin(t * 60.0) * sin(up * 9.0 + (PI if int(t * 60.0 / PI) % 2 else 0.0))) * 0.7)
		"koi":
			var b := sin(t * 11.0 + 0.6) + 0.5 * sin(turn * 2.0 + t * 7.0)
			c = c.lerp(pc, smoothstep(0.25, 0.4, b) * smoothstep(-0.3, 0.0, up))
		"plates":
			c = c.lerp(pc, smoothstep(0.2, 0.08, absf(up - 0.45)) * smoothstep(0.2, 0.7, sin(t * 60.0)))
	return c

## The fish as a model about 1 m long, nose towards +x, its middle at the origin.
static func model(kind: String) -> Node3D:
	var l: Dictionary = G.FISHES[kind]["look"]
	var n := Node3D.new()
	var h := float(l["h"]) * 0.5
	var ln := 0.82 * float(l["long"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 90
	var na := 40
	for i in range(nx + 1):
		var t := i / float(nx)
		var r := shape(t) * h
		for k in range(na + 1):
			var a := k * TAU / na
			st.set_color(paint(l, t, cos(a), a))
			st.add_vertex(Vector3((0.5 - t) * ln + 0.08, cos(a) * r, sin(a) * r * lerpf(0.72, 0.34, t)))
	for i in range(nx):
		for k in range(na):
			var a := i * (na + 1) + k
			for q in [a, a + na + 1, a + 1, a + 1, a + na + 1, a + na + 2]:
				st.add_index(q)
	st.generate_normals()
	var skin := StandardMaterial3D.new()
	skin.vertex_color_use_as_albedo = true
	skin.vertex_color_is_srgb = true
	skin.roughness = 0.32
	skin.rim_enabled = true
	skin.rim = 0.3
	skin.cull_mode = BaseMaterial3D.CULL_DISABLED
	B.mesh_inst(n, st.commit(), Vector3.ZERO, skin)
	var fin := B.mat(l["fin"], 0.45)
	var back := -0.5 * ln + 0.08
	var th := maxf(h, 0.12)
	if l["tail"] == "fork":
		for s in [-1.0, 1.0]:
			B.sphere(n, 0.15, Vector3(back - 0.09, s * th * 0.42, 0), fin, Vector3(1.0, 0.42, 0.13), 20).rotation.z = -s * 0.75
	else:
		for s in [-1.0, 0.0, 1.0]:
			B.sphere(n, 0.13, Vector3(back - 0.08, s * th * 0.34, 0), fin, Vector3(1.05, 0.55, 0.13), 20).rotation.z = -s * 0.5
	B.sphere(n, 0.17, Vector3(0.0, h * 0.92, 0), fin, Vector3(1.15, 0.5, 0.12), 20).rotation.z = 0.16
	B.sphere(n, 0.08, Vector3(-0.16 * ln, -h * 0.86, 0), fin, Vector3(1.0, 0.7, 0.2), 16).rotation.z = 0.5
	if l["pat"] == "spines":
		for k in range(3):
			B.cyl(n, 0.002, 0.012, 0.13, Vector3(0.16 - k * 0.09, h + 0.03, 0), fin, Vector3(0, 0, 0.4), 8)
	var nose := 0.5 * ln + 0.08
	var ex := nose - 0.13
	var er := clampf(h * 0.30, 0.032, 0.06)
	var ez := shape(0.13 / ln) * h * 0.72 * 0.86
	for s in [-1.0, 1.0]:
		B.sphere(n, 0.085, Vector3(0.12 * ln, -h * 0.28, s * h * 0.70), fin, Vector3(1.1, 0.55, 0.22), 16).rotation = Vector3(0, s * 0.5, 0.45)
		B.sphere(n, er, Vector3(ex, h * 0.24, s * ez), B.mat("fffdf6", 0.25), Vector3(1, 1, 0.6), 18)
		B.sphere(n, er * 0.66, Vector3(ex + er * 0.12, h * 0.24, s * (ez + er * 0.32)), B.mat("33241f", 0.15), Vector3(1, 1, 0.55), 16)
		B.sphere(n, er * 0.22, Vector3(ex + er * 0.32, h * 0.24 + er * 0.28, s * (ez + er * 0.62)), B.mat("ffffff", 0.2), Vector3.ONE, 10)
		if l["pat"] == "whiskers":
			B.cyl(n, 0.003, 0.008, 0.17, Vector3(nose - 0.055, -h * 0.68, s * 0.07), fin, Vector3(PI, 0, 0.75), 8)
	B.no_gi(n)
	return n

## A picture of a fish for the fish book (made by tools/bake_fish.gd). Unknown ones are only an outline.
static var _dim: ShaderMaterial
static func pic(kind: String, known: bool, w: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://icons/fish/%s.png" % kind)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(w, w * 0.5)
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not known:
		if _dim == null:
			_dim = ShaderMaterial.new()
			_dim.shader = Shader.new()
			_dim.shader.code = "shader_type canvas_item;\nvoid fragment() { COLOR = vec4(0.85, 0.776, 0.643, texture(TEXTURE, UV).a); }"
		t.material = _dim
	return t
