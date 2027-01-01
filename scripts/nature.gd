class_name Nature
extends RefCounted
## Storybook plants: puffy trees and bushes, tiered pines, round-petalled flowers.
## Shapes are solid and soft (no leaf cut-outs), so they're cheap to draw as well.

static var _puff: Shader

## Foliage: a soft solid body dressed in clusters of plump leaves. Colour comes from
## the instance (ordinary screen colours); UV2 holds the shade and a per-cluster number.
static func puff_mat(tex: String, sway: float, h_ref: float) -> ShaderMaterial:
	if _puff == null:
		_puff = Shader.new()
		_puff.code = """
shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float sway = 0.01;
uniform float h_ref = 6.0;
uniform float blossom = 0.0;    // share of clusters that are in flower
uniform vec4 blossom_col : source_color = vec4(1.0, 0.58, 0.72, 1.0);
varying vec3 inst;
varying float vh;
varying vec3 nrm;
vec3 to_lin(vec3 c) { return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)); }
void vertex() {
	vec3 org = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	inst = to_lin(COLOR.rgb);
	vh = clamp(VERTEX.y / h_ref, 0.0, 1.0);
	float w = sin(TIME * 1.2 + org.x * 0.31 + org.z * 0.23) + 0.4 * sin(TIME * 2.7 + org.x * 0.9 + VERTEX.y);
	// leaf clusters bob a little on their own
	float bob = UV2.y > 0.0 ? sin(TIME * 2.3 + UV2.y * 40.0 + org.x) * 0.012 * min(h_ref, 3.0) : 0.0;
	VERTEX.x += w * sway * VERTEX.y + bob;
	VERTEX.z += w * sway * 0.6 * VERTEX.y;
	VERTEX.y += bob * 0.6;
	nrm = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	bool leaf = UV2.y > 0.0;
	// always sample: a lookup that only some pixels make can crash phone drivers
	vec4 t = mix(vec4(0.5, 0.5, 0.46, 1.0), texture(tex, UV), step(0.001, UV2.y));
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.25, smoothstep(15.0, 90.0, length(VERTEX)));
	vec3 col = inst * tint.rgb;
	// cooler and deeper below, sunny and a little yellower on top
	col *= mix(vec3(0.78, 0.9, 0.98), vec3(1.2, 1.14, 0.88), smoothstep(0.15, 1.0, vh));
	if (leaf && fract(UV2.y * 7.31) < blossom) {
		col = blossom_col.rgb;
	}
	ALBEDO = col * t.rgb * 1.75 * UV2.x;
	// both sides of a leaf are lit like the soft body underneath
	NORMAL = nrm;
	ROUGHNESS = 1.0;
	BACKLIGHT = ALBEDO * 0.3;
}
"""
	var m := ShaderMaterial.new()
	m.shader = _puff
	m.set_shader_parameter("tex", load("res://textures/%s.png" % tex))
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("h_ref", h_ref)
	return m

## Dresses a body with leaf clusters: count cards of about the given size laid over
## its surface.
static func leafy(body: ArrayMesh, count: int, size: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var arr := body.surface_get_arrays(0)
	arr[Mesh.ARRAY_TANGENT] = null
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var cum := PackedFloat32Array()
	var tot := 0.0
	for i in range(0, idx.size(), 3):
		var a := (pts[idx[i + 1]] - pts[idx[i]]).cross(pts[idx[i + 2]] - pts[idx[i]]).length()
		# nobody sees much of the underside
		if nrm[idx[i]].y < -0.5:
			a *= 0.3
		tot += a
		cum.append(tot)
	for k in range(count):
		# evenly spread along the surface, with a little jitter
		var tri := cum.bsearch((k + rng.randf()) / count * tot) * 3
		tri = mini(tri, idx.size() - 3)
		var u := sqrt(rng.randf())
		var v := rng.randf()
		var w := Vector3(1.0 - u, u * (1.0 - v), u * v)
		var i0 := idx[tri]
		var i1 := idx[tri + 1]
		var i2 := idx[tri + 2]
		var n := (nrm[i0] * w.x + nrm[i1] * w.y + nrm[i2] * w.z).normalized()
		var p := pts[i0] * w.x + pts[i1] * w.y + pts[i2] * w.z
		var sh := uv2[i0].x * w.x + uv2[i1].x * w.y + uv2[i2].x * w.z
		var ax := n.cross(Vector3.UP if absf(n.y) < 0.95 else Vector3.RIGHT).normalized()
		var ay := ax.cross(n).normalized()
		var r := rng.randf() * TAU
		var bx := ax * cos(r) + ay * sin(r)
		ay = ay * cos(r) - ax * sin(r)
		ax = bx
		# lift one edge so the leaves stand proud of the body
		var tilt := rng.randf_range(0.15, 0.6)
		ay = (ay * cos(tilt) + n * sin(tilt)).normalized()
		var s := size * rng.randf_range(0.8, 1.2) * 0.5
		var c := p + n * s * 0.22
		var first := pts.size()
		var tone := rng.randf_range(0.9, 1.1)
		for q in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			pts.append(c + ax * s * q.x + ay * s * q.y)
			nrm.append(n)
			col.append(Color.WHITE)
			uv.append(Vector2(q.x * 0.5 + 0.5, 0.5 - q.y * 0.5))
			uv2.append(Vector2(sh * tone, 0.05 + 0.9 * float(k) / count))
		for q in [0, 1, 2, 0, 2, 3]:
			idx.append(first + q)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

## One smooth cloud-like skin wrapped round a few balls ([centre, radius] each).
static func puff_mesh(lumps: Array, seg: int, rings: int, bump: float, seed_v: int, blend: float = 0.25) -> ArrayMesh:
	var mid := Vector3.ZERO
	var tot := 0.0
	for l in lumps:
		mid += l[0] * l[1]
		tot += l[1]
	mid /= tot
	var far := 0.0
	var low := 1e9
	var top := -1e9
	for l in lumps:
		far = maxf(far, (l[0] - mid).length() + l[1])
		low = minf(low, l[0].y - l[1])
		top = maxf(top, l[0].y + l[1])
	var nz := FastNoiseLite.new()
	nz.seed = seed_v
	nz.noise_type = FastNoiseLite.TYPE_CELLULAR
	nz.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	nz.frequency = 1.3 / far
	nz.fractal_type = FastNoiseLite.FRACTAL_NONE
	var sdf := func(p: Vector3) -> float:
		var d := 1e9
		for l in lumps:
			d = _smin(d, p.distance_to(l[0]) - l[1], blend * far * 0.4) if d < 1e8 else p.distance_to(l[0]) - l[1]
		return d
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for y in range(rings + 1):
		var th := PI * y / rings
		for x in range(seg + 1):
			var ph := TAU * (x % seg) / seg + (0.5 * TAU / seg if y % 2 else 0.0)
			var dir := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var t := far * 1.1
			for i in range(14):
				var d: float = sdf.call(mid + dir * t)
				t -= d * 0.9
				if absf(d) < 0.01:
					break
			var p := mid + dir * (t + (0.5 - (nz.get_noise_3dv(dir * far) + 1.0)) * bump)
			pts.append(p)
			# crevices between the balls are shaded; so is the underside
			var hollow := clampf(t / far, 0.0, 1.0)
			var up := clampf((p.y - low) / (top - low), 0.0, 1.0)
			uv.append(Vector2(lerpf(0.55, 1.05, smoothstep(0.45, 0.95, hollow)) * lerpf(0.62, 1.05, smoothstep(0.0, 0.6, up)), 0.0))
	for y in range(rings):
		for x in range(seg):
			var a := y * (seg + 1) + x
			var b := a + seg + 1
			for i in ([a, b + 1, a + 1, a, b, b + 1] if y % 2 else [a, b, a + 1, a + 1, b, b + 1]):
				idx.append(i)
	return _finish(pts, uv, idx)

## Smooth normals across the seams (points that coincide share one).
static func _finish(pts: PackedVector3Array, uv: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var acc := {}
	var key := func(p: Vector3) -> Vector3i: return Vector3i((p * 500.0).round())
	for i in range(0, idx.size(), 3):
		var n := (pts[idx[i + 2]] - pts[idx[i]]).cross(pts[idx[i + 1]] - pts[idx[i]])
		for j in range(3):
			var k: Vector3i = key.call(pts[idx[i + j]])
			acc[k] = acc.get(k, Vector3.ZERO) + n
	var nrm := PackedVector3Array()
	var col := PackedColorArray()
	for p in pts:
		var n: Vector3 = acc.get(key.call(p), Vector3.UP)
		nrm.append(n.normalized() if n.length() > 1e-9 else Vector3.UP)
		col.append(Color.WHITE)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static var _pebbles := {}

## A smooth river pebble about 1 m across, sitting on the ground (scale it to size).
static func pebble(seed_v: int) -> ArrayMesh:
	var k := seed_v % 6
	if not _pebbles.has(k):
		var rng := RandomNumberGenerator.new()
		rng.seed = k + 40
		var balls := [[Vector3(0, 0.3, 0), 0.75]]
		for i in range(2):
			var a := rng.randf() * TAU
			balls.append([Vector3(cos(a) * 0.42, rng.randf_range(0.12, 0.4), sin(a) * 0.42), rng.randf_range(0.45, 0.62)])
		_pebbles[k] = puff_mesh(balls, 22, 14, 0.0, k, 0.9)
	return _pebbles[k]

## A plump pine: soft scalloped skirts stacked up to a rounded tip.
static func pine_mesh(tiers: int, base_y: float, top_y: float, base_r: float) -> ArrayMesh:
	var pts := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var seg := 20
	# across one skirt: [distance out, height, shade] from its top, over the brim and back under
	var prof := [[0.0, 1.0, 1.0], [0.34, 0.84, 1.06], [0.66, 0.5, 1.06], [0.92, 0.16, 1.02], [1.0, 0.03, 0.9], [0.9, -0.02, 0.62], [0.3, 0.12, 0.45]]
	var step := (top_y - base_y) / (tiers + 0.35)
	for k in range(tiers):
		var f := float(k) / (tiers - 1)
		var r := lerpf(base_r, base_r * 0.36, f)
		var y0 := base_y + step * k
		var h := step * 1.75 if k < tiers - 1 else top_y - y0
		var lobes := 9 - k
		var first := pts.size()
		for q in range(prof.size()):
			for s in range(seg + 1):
				var a := TAU * (s % seg) / seg
				var wav := absf(sin(a * lobes * 0.5 + k * 1.3))
				var out: float = prof[q][0]
				var rr := r * out * (1.0 - 0.13 * (1.0 - wav) * out)
				var yy: float = y0 + h * prof[q][1] - 0.12 * r * wav * out * out
				pts.append(Vector3(cos(a) * rr, yy, sin(a) * rr))
				uv.append(Vector2(float(prof[q][2]) * lerpf(0.78, 1.05, f) * lerpf(1.0, 0.82 + 0.18 * wav, out), 0.0))
		for q in range(prof.size() - 1):
			for s in range(seg):
				var a := first + q * (seg + 1) + s
				var b := a + seg + 1
				for i in [a, b, a + 1, a + 1, b, b + 1]:
					idx.append(i)
	return _finish(pts, uv, idx)

## A soft, cupped petal lying along +x: rounded tip, narrow base. Both sides are drawn.
static func petal(l: float, w: float, cup: float = 0.25) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := [Vector2(0, 0.12), Vector2(0.3, 0.36), Vector2(0.65, 0.5), Vector2(0.9, 0.34), Vector2(1.0, 0.0)]
	var p := []
	for r in rim:
		p.append([Vector3(r.x * l, cup * l * r.x * r.x, 0), Vector3(r.x * l, cup * l * (r.x * r.x + r.y * 0.6), r.y * w), Vector3(r.x * l, cup * l * (r.x * r.x + r.y * 0.6), -r.y * w)])
	for k in range(4):
		for sd in [1, 2]:
			for i in [[k, 0], [k + 1, 0], [k + 1, sd], [k, 0], [k + 1, sd], [k, sd]]:
				st.set_normal(Vector3(-0.25, 1, 0).normalized())
				st.add_vertex(p[i[0]][i[1]])
	return st.commit()

## A flower [stem height h, head radius r]. White parts take the instance colour.
static func flower(kind: String, h: float, r: float) -> ArrayMesh:
	var green := Color(0.2, 0.42, 0.1)
	var parts := [[B.cyl_mesh(r * 0.09, r * 0.13, h, 5), B.xf(Vector3(0, h / 2.0, 0)), green]]
	var leaf := petal(h * 0.42, h * 0.16, 0.35)
	for lf in [[0.05, 0.4], [0.16, 3.5]]:
		parts.append([leaf, B.xf(Vector3(0, h * lf[0], 0), Vector3(0, lf[1], 0.75)), green * 1.15])
	match kind:
		"tulip":
			for ring in [[3, 0.0, 1.18, 0.86], [3, PI / 3.0, 1.28, 1.0]]:
				var pt := petal(r * 1.5, r * 1.25, -0.32)
				for k in range(ring[0]):
					parts.append([pt, B.xf(Vector3(0, h, 0), Vector3(0, ring[1] + k * TAU / 3.0, ring[2])), Color.WHITE * float(ring[3])])
		"daisy":
			var pt := petal(r, r * 0.44, 0.12)
			for k in range(8):
				parts.append([pt, B.xf(Vector3(0, h, 0), Vector3(0, k * TAU / 8.0, 0.12)), Color.WHITE * (1.0 if k % 2 else 0.93)])
			parts.append([B.sph_mesh(r * 0.3, r * 0.36, 8), B.xf(Vector3(0, h + r * 0.07, 0)), Color(0.95, 0.56, 0.08)])
		_:
			var pt := petal(r, r * 0.84, 0.2)
			for k in range(5):
				parts.append([pt, B.xf(Vector3(0, h, 0), Vector3(0, k * TAU / 5.0, 0.2)), Color.WHITE * (1.0 - 0.04 * (k % 2))])
			parts.append([B.sph_mesh(r * 0.24, r * 0.3, 7), B.xf(Vector3(0, h + r * 0.09, 0)), Color(0.98, 0.7, 0.16)])
	return B.merge(parts)

## Scatter of one mesh with a colour each: list of [Transform3D, Color].
static func scatter(parent: Node3D, mesh: Mesh, list: Array, mat: Material, shadow: bool = false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in range(list.size()):
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_color(i, list[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.set_meta("patchy", true)
	mi.material_override = mat
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# The finished plants, shared by the farm and the model studio.
static func tree_mesh() -> ArrayMesh:
	return leafy(puff_mesh([[Vector3(0, 4.7, 0), 2.1], [Vector3(1.7, 4.1, 0.6), 1.3], [Vector3(-1.65, 4.3, -0.7), 1.35], [Vector3(0.55, 6.1, 0.3), 1.35], [Vector3(-0.85, 5.8, 0.1), 1.25], [Vector3(-0.8, 4.0, 1.65), 1.2], [Vector3(1.0, 4.9, -1.65), 1.2]], 22, 13, 0.2, 7, 0.07), 250, 1.35, 21)

static func pine() -> ArrayMesh:
	var tiers := 5
	var base_y := 1.3
	var top_y := 9.0
	var base_r := 2.3
	var body := pine_mesh(tiers, base_y, top_y, base_r * 0.86)
	var arr := body.surface_get_arrays(0)
	arr[Mesh.ARRAY_TANGENT] = null
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var uv2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var rng := RandomNumberGenerator.new()
	rng.seed = 22
	var step := (top_y - base_y) / (tiers + 0.35)
	# drooping boughs laid round each skirt, wide at the brim and gathered at the top
	for k in range(tiers):
		var f := float(k) / (tiers - 1)
		var r := lerpf(base_r, base_r * 0.4, f)
		var y0 := base_y + step * k
		var h := step * 1.6 if k < tiers - 1 else top_y + 0.25 - y0
		var n := 11 - k
		for i in range(n):
			var a := (i + 0.5 * (k % 2) + rng.randf_range(-0.12, 0.12)) * TAU / n
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var w := PI * r / n * 1.5
			var rr := r * rng.randf_range(0.95, 1.08)
			var top := Vector3(0, y0 + h, 0) + out * 0.05
			var mid := Vector3(0, y0 + h * 0.42, 0) + out * rr * 0.66
			var low := Vector3(0, y0 - 0.2 + rng.randf_range(-0.1, 0.1), 0) + out * rr * 1.06
			var nn := (out + Vector3.UP * 0.55).normalized()
			var first := pts.size()
			for q in [[top, 0.3, 0.0, 0.95], [mid, 0.85, 0.5, 1.0], [low, 1.1, 1.0, 1.08]]:
				for sd in [-1.0, 1.0]:
					pts.append(q[0] + side * w * float(q[1]) * sd)
					nrm.append((nn + side * sd * 0.35).normalized())
					col.append(Color.WHITE)
					uv.append(Vector2(sd * 0.5 + 0.5, q[2]))
					uv2.append(Vector2(float(q[3]) * lerpf(0.85, 1.08, f) * rng.randf_range(0.96, 1.04), 0.05 + 0.9 * i / n))
			for q in [0, 2, 1, 1, 2, 3, 2, 4, 3, 3, 4, 5]:
				idx.append(first + q)
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = col
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func bush_mesh() -> ArrayMesh:
	return leafy(puff_mesh([[Vector3(0, 0.5, 0), 0.68], [Vector3(0.62, 0.38, 0.2), 0.46], [Vector3(-0.58, 0.4, -0.15), 0.48], [Vector3(0.1, 0.85, -0.15), 0.42], [Vector3(0.05, 0.35, 0.55), 0.4]], 16, 9, 0.05, 11, 0.14), 120, 0.52, 23)

static func shrub_mesh() -> ArrayMesh:
	return leafy(puff_mesh([[Vector3(0, 0.34, 0), 0.36], [Vector3(0.25, 0.28, 0.1), 0.25], [Vector3(-0.24, 0.3, -0.08), 0.25]], 14, 8, 0.03, 5, 0.2), 80, 0.3, 24)

## A posy of flowers planted round pos, spreading r, in mixed colours. Tilted outwards at the edge.
static func posy(parent: Node3D, pos: Vector3, r: float, n: int, h: float, kind: String = "round", cols: Array = ["ff9fc4", "ffd84f", "fff6e8", "c9a4e8"]) -> MultiMeshInstance3D:
	var list := []
	for k in range(n):
		var a := k * 2.4
		var q := sqrt((k + 0.4) / n)
		var b := Basis.from_euler(Vector3(sin(a) * q * 0.45, 0, -cos(a) * q * 0.45)) * Basis(Vector3.UP, a)
		list.append([Transform3D(b.scaled(Vector3.ONE * (1.0 - 0.12 * (k % 3))), pos + Vector3(cos(a) * r * q, 0, sin(a) * r * q)), Color(cols[k % cols.size()]).srgb_to_linear()])
	return scatter(parent, flower(kind, h, h * 0.2), list, B.plant_mat(0.02), true)

## Plump roses dotted over a leafy ball of radius r (each bloom about s across its middle).
static var _rose: ArrayMesh
static func roses(parent: Node3D, pos: Vector3, r: float, n: int, s: float, cols: Array) -> void:
	if _rose == null:
		var parts := [[B.sph_mesh(0.62, 1.1, 14), B.xf(Vector3(0, 0.3, 0)), Color(0.86, 0.86, 0.86)]]
		for k in range(5):
			var a := k * TAU / 5.0
			parts.append([B.sph_mesh(0.52, 0.8, 12), B.xf(Vector3(cos(a) * 0.55, 0.05, sin(a) * 0.55)), Color.WHITE])
		_rose = B.merge(parts)
	var list := []
	for k in range(n):
		# evenly over the sphere, leaving out the underside
		var y := 1.0 - 1.45 * (k + 0.5) / n
		var a := k * 2.39996
		var q := sqrt(maxf(1.0 - y * y, 0.0))
		var d := Vector3(cos(a) * q, y, sin(a) * q)
		var b := Basis(Quaternion(Vector3.UP, d)) if d.y > -0.99 else Basis.IDENTITY
		list.append([Transform3D(b.scaled(Vector3.ONE * s * (1.0 - 0.12 * (k % 3))), pos + d * r), Color(cols[k % cols.size()]).srgb_to_linear()])
	var mi := scatter(parent, _rose, list, B.plant_mat(0.0, 0.0), true)
	mi.add_to_group("bloom")
	mi.visible = not _winter()

static func _winter() -> bool:
	# looked up by hand so the model studio, which runs without the game, can use this file
	var g := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("G")
	return g != null and int(g.call("season")) == 3

## A posy growing outdoors: gone in winter (main toggles the "bloom" group).
static func wild(parent: Node3D, pos: Vector3, r: float, n: int, h: float, kind: String = "round", cols: Array = ["ff9fc4", "ffd84f", "fff6e8", "c9a4e8"]) -> void:
	var mi := posy(parent, pos, r, n, h, kind, cols)
	mi.add_to_group("bloom")
	mi.visible = not _winter()
