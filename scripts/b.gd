class_name B
extends RefCounted
## Mesh and material helpers used to build the world procedurally.

const LAYER_SOLID := 2

## Moving things stay out of the baked global illumination so they leave no light ghosts.
static func no_gi(n: Node) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	for c in n.get_children():
		no_gi(c)

static var _mats := {}
static var _plant_mats := {}

static var _tmats := {}
static var _shader: Shader

## Plain colour material with a subtle surface texture.
static func mat(hex: String, rough: float = 0.85, metal: float = 0.0) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f" % [hex, rough, metal]
	if _mats.has(key):
		return _mats[key]
	var m := tmat("plain", hex, 1.0, rough, metal, 0.5)
	_mats[key] = m
	return m

## Clean stylised material: smooth satin paint/plastic with a soft clearcoat sheen.
## kind adds a gentle surface pattern (panel lines, boards, shingles); plain stays smooth.
## scale = pattern repeats per metre. metal > 0.5 gives brushed chrome.
static func tmat(kind: String, hex: String, scale: float = 0.5, rough: float = 0.85, metal: float = 0.0, nscale: float = 1.0) -> StandardMaterial3D:
	var key := "%s|%s|%.3f|%.2f|%.2f|%.2f" % [kind, hex, scale, rough, metal, nscale]
	if _tmats.has(key):
		return _tmats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	if metal > 0.5:
		m.metallic = 0.85
		m.roughness = 0.28
		m.metallic_specular = 0.6
	else:
		m.metallic = 0.0
		m.roughness = lerpf(0.3, 0.62, rough)
		m.metallic_specular = 0.45
		if not (kind in ["fabric", "bark", "barkv", "stone", "straw"]):
			m.clearcoat_enabled = true
			m.clearcoat = 0.35
			m.clearcoat_roughness = 0.35
	if kind == "fabric":
		m.metallic_specular = 0.25
		m.roughness = maxf(m.roughness, 0.72)
		# soft velvety edge light: reads as fuzz on fur, felt and cloth
		m.rim_enabled = true
		m.rim = 0.35
		m.rim_tint = 0.55
	if kind != "plain":
		m.albedo_texture = load("res://textures/%s_a.png" % kind)
		m.normal_enabled = true
		m.normal_texture = load("res://textures/%s_n.png" % kind)
		m.normal_scale = nscale * (0.35 if kind == "fabric" else 0.7)
		m.uv1_triplanar = true
		m.uv1_triplanar_sharpness = 6.0
		m.uv1_scale = Vector3.ONE * scale
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tmats[key] = m
	return m

static var _font_files := {}
static var _fonts := {}

## The game's bundled fonts (fonts/*.ttf, SIL Open Font License), so text looks the
## same on every machine. msdf=true gives a distance-field copy that stays crisp on
## 3D signs at any distance or angle.
static func _font_file(fname: String, msdf: bool) -> FontFile:
	var key := "%s|%s" % [fname, msdf]
	if _font_files.has(key):
		return _font_files[key]
	var ff: FontFile = load("res://fonts/%s.ttf" % fname)
	if msdf:
		ff = ff.duplicate()
		ff.multichannel_signed_distance_field = true
		ff.msdf_pixel_range = 32
		ff.msdf_size = 64
		ff.generate_mipmaps = true
	else:
		ff.hinting = TextServer.HINTING_LIGHT
		ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	# anything the font lacks (symbols, accents) falls back to a system font
	var sys := SystemFont.new()
	sys.font_names = PackedStringArray(["Segoe UI Symbol", "Segoe UI", "Noto Sans", "Noto Sans Symbols 2", "DejaVu Sans", "Sans-Serif"])
	ff.fallbacks = [sys]
	_font_files[key] = ff
	return ff

static func font(fname: String, weight: int = 500, spacing: int = 0, msdf: bool = false) -> FontVariation:
	var key := "%s|%d|%d|%s" % [fname, weight, spacing, msdf]
	if _fonts.has(key):
		return _fonts[key]
	var fv := FontVariation.new()
	fv.base_font = _font_file(fname, msdf)
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	fv.spacing_glyph = spacing
	_fonts[key] = fv
	return fv

static var _wshader: Shader
static var _wnoise: NoiseTexture2D
static var _wmats := {}

## Weathered building surface: faded paint, peeling patches, rain streaks, dirt splash and moss.
static func wmat(kind: String, hex: String, scale: float = 0.5, rough: float = 0.85, nscale: float = 1.0, grime: float = 1.0, peel: float = 0.0, moss: float = 0.0, under: String = "6e5a44") -> ShaderMaterial:
	var key := "%s|%s|%.3f|%.2f|%.2f|%.2f|%.2f|%.2f|%s" % [kind, hex, scale, rough, nscale, grime, peel, moss, under]
	if _wmats.has(key):
		return _wmats[key]
	if _wshader == null:
		_wshader = Shader.new()
		_wshader.code = """
shader_type spatial;
uniform vec4 col : source_color = vec4(1.0);
uniform vec4 under : source_color = vec4(0.43, 0.35, 0.27, 1.0);
uniform sampler2D tex_a : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D tex_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float tscale = 0.5;
uniform float rough = 0.6;
uniform float nstr = 0.7;
uniform float grime = 1.0;
uniform float peel = 0.0;
uniform float moss = 0.0;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
vec3 tri_a(vec3 p, vec3 b) {
	return (texture(tex_a, p.zy) * b.x + texture(tex_a, p.xz) * b.y + texture(tex_a, p.xy) * b.z).rgb;
}
vec3 tri_n(vec3 p, vec3 b) {
	return (texture(tex_n, p.zy) * b.x + texture(tex_n, p.xz) * b.y + texture(tex_n, p.xy) * b.z).rgb;
}
float tri_s(vec3 p, vec3 b) {
	return texture(noise_tex, p.zy).r * b.x + texture(noise_tex, p.xz).r * b.y + texture(noise_tex, p.xy).r * b.z;
}
void fragment() {
	vec3 b = pow(abs(wn), vec3(6.0));
	b /= (b.x + b.y + b.z);
	vec3 p = wp * tscale;
	vec3 a = tri_a(p, b);
	float n1 = tri_s(wp * 0.07, b);
	float n2 = tri_s(wp * 0.55, b);
	float n3 = tri_s(vec3(wp.x * 1.3, wp.y * 0.05, wp.z * 1.3), b);
	vec3 c = a * col.rgb;
	c *= 0.9 + 0.2 * n1;
	float side = 1.0 - b.y;
	// paint flaking off to show grey weathered boards underneath
	float pl = smoothstep(0.71, 0.74, n2 * 0.65 + n1 * 0.35) * peel * side;
	c = mix(c, under.rgb * (0.6 + 0.8 * a), pl);
	// rain streaks running down from the eaves
	float st = smoothstep(0.55, 0.85, n3) * side * grime;
	c *= 1.0 - st * 0.2;
	// mud splash-back along the base of the walls
	float g = (1.0 - smoothstep(0.0, 0.9 + n1 * 0.9, wp.y)) * grime * side;
	c = mix(c, c * vec3(0.58, 0.5, 0.42), g * 0.7);
	// moss on sheltered, upward-facing stone and roof
	float ms = smoothstep(0.58, 0.72, n2 * 0.5 + n1 * 0.5) * moss * clamp(wn.y + 0.35, 0.0, 1.0);
	c = mix(c, vec3(0.32, 0.4, 0.2) * (0.7 + 0.6 * n2), ms * 0.75);
	ALBEDO = c;
	NORMAL_MAP = tri_n(p, b);
	NORMAL_MAP_DEPTH = nstr;
	ROUGHNESS = clamp(rough + pl * 0.2 + g * 0.1 + ms * 0.2, 0.0, 1.0);
	SPECULAR = 0.4;
}
"""
		_wnoise = NoiseTexture2D.new()
		_wnoise.width = 256
		_wnoise.height = 256
		_wnoise.seamless = true
		var fn := FastNoiseLite.new()
		fn.frequency = 0.03
		fn.fractal_octaves = 4
		_wnoise.noise = fn
	var m := ShaderMaterial.new()
	m.shader = _wshader
	m.set_shader_parameter("col", Color(hex))
	m.set_shader_parameter("under", Color(under))
	m.set_shader_parameter("tex_a", load("res://textures/%s_a.png" % kind))
	m.set_shader_parameter("tex_n", load("res://textures/%s_n.png" % kind))
	m.set_shader_parameter("noise_tex", _wnoise)
	m.set_shader_parameter("tscale", scale)
	m.set_shader_parameter("rough", lerpf(0.45, 0.85, rough))
	m.set_shader_parameter("nstr", nscale * 0.8)
	m.set_shader_parameter("grime", grime)
	m.set_shader_parameter("peel", peel)
	m.set_shader_parameter("moss", moss)
	_wmats[key] = m
	return m

## Glossy vehicle/prop paint.
static func paint_mat(hex: String) -> StandardMaterial3D:
	var m := tmat("plain", hex, 1.0, 0.2, 0.0, 0.3).duplicate()
	m.roughness = 0.32
	m.clearcoat_enabled = true
	m.clearcoat = 0.9
	m.clearcoat_roughness = 0.12
	return m

static func _plant_shader() -> Shader:
	if _shader:
		return _shader
	_shader = Shader.new()
	_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform float sway = 0.06;
uniform vec4 tint : source_color = vec4(1.0);
uniform float base_dark = 0.0;
uniform float h_ref = 1.0;
varying float vh;
varying vec3 wpos;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wpos = wp;
	vh = VERTEX.y / h_ref;
	float h = max(VERTEX.y, 0.0);
	float w = sin(TIME * 1.6 + wp.x * 0.31 + wp.z * 0.23) + 0.45 * sin(TIME * 3.3 + wp.x * 0.9 + wp.z * 0.4);
	VERTEX.x += w * sway * h * h;
	VERTEX.z += w * sway * 0.55 * h * h;
}
void fragment() {
	float ao = mix(1.0 - base_dark, 1.0, clamp(vh, 0.0, 1.0));
	float patchy = 0.93 + 0.07 * sin(wpos.x * 0.11) * sin(wpos.z * 0.087);
	ALBEDO = COLOR.rgb * tint.rgb * ao * patchy;
	ROUGHNESS = 0.8;
	SPECULAR = 0.3;
	BACKLIGHT = vec3(0.25, 0.3, 0.12);
}
"""
	return _shader

static func plant_mat(sway: float, base_dark: float = 0.4, h_ref: float = 1.2) -> ShaderMaterial:
	var key := "%.3f|%.2f|%.2f" % [sway, base_dark, h_ref]
	if _plant_mats.has(key):
		return _plant_mats[key]
	var m := new_plant_mat(sway, base_dark, h_ref)
	_plant_mats[key] = m
	return m

static func new_plant_mat(sway: float, base_dark: float = 0.4, h_ref: float = 1.2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _plant_shader()
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("base_dark", base_dark)
	m.set_shader_parameter("h_ref", h_ref)
	return m

static func capsule(parent: Node3D, r: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 28
	c.rings = 10
	var mi := mesh_inst(parent, c, pos, m, rot)
	mi.scale = scl
	return mi

static func mesh_inst(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return mesh_inst(parent, round_box(size), pos, m, rot)

static var _rbox_cache := {}

static func _axis_pts(e: float, rr: float) -> PackedFloat32Array:
	return PackedFloat32Array([-e, -e + rr * 0.3, -e + rr, e - rr, e - rr * 0.3, e])

## Box with softly rounded edges (radius scales with the smallest side).
static func round_box(size: Vector3, radius: float = -1.0) -> ArrayMesh:
	var r := radius
	if r < 0.0:
		r = clampf(minf(size.x, minf(size.y, size.z)) * 0.22, 0.004, 0.14)
	var key := "%.3f|%.3f|%.3f|%.3f" % [size.x, size.y, size.z, r]
	if _rbox_cache.has(key):
		return _rbox_cache[key]
	var h := size / 2.0
	r = minf(r, minf(h.x, minf(h.y, h.z)) * 0.98)
	var inner := h - Vector3.ONE * r
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := [
		[Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)],
		[Vector3(0, 1, 0), Vector3(0, 0, 1), Vector3(1, 0, 0)],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)],
		[Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)],
	]
	var base := 0
	for f in faces:
		var n: Vector3 = f[0]
		var ua: Vector3 = f[1]
		var va: Vector3 = f[2]
		var us := _axis_pts(absf(h.dot(ua)), r)
		var vs := _axis_pts(absf(h.dot(va)), r)
		var en := absf(h.dot(n))
		for j in range(6):
			for i in range(6):
				var p: Vector3 = n * en + ua * us[i] + va * vs[j]
				var q := p.clamp(-inner, inner)
				var d := p - q
				var dn := d.normalized() if d.length() > 0.00001 else n
				st.set_normal(dn)
				st.set_uv(Vector2(float(i) / 5.0, float(j) / 5.0))
				st.add_vertex(q + dn * r)
		for j in range(5):
			for i in range(5):
				var a := base + j * 6 + i
				st.add_index(a)
				st.add_index(a + 6)
				st.add_index(a + 1)
				st.add_index(a + 1)
				st.add_index(a + 6)
				st.add_index(a + 7)
		base += 36
	var mesh := st.commit()
	_rbox_cache[key] = mesh
	return mesh


static func cyl(parent: Node3D, r_top: float, r_bot: float, h: float, pos: Vector3, m: Material, rot: Vector3 = Vector3.ZERO, seg: int = 16) -> MeshInstance3D:
	return mesh_inst(parent, round_cyl(r_top, r_bot, h, seg), pos, m, rot)

static var _rcyl_cache := {}

## Lathed cylinder/cone with softly rounded rims.
static func round_cyl(rt: float, rb: float, h: float, seg: int = 16) -> ArrayMesh:
	var key := "%.3f|%.3f|%.3f|%d" % [rt, rb, h, seg]
	if _rcyl_cache.has(key):
		return _rcyl_cache[key]
	seg = clampi(seg * 2, 16, 72)
	var bev := clampf(minf(maxf(rt, rb), h) * 0.22, 0.004, 0.18)
	var side_n := Vector2(h, rb - rt).normalized()
	var side_a := atan2(side_n.y, side_n.x)
	var prof: Array = []
	prof.append([0.0, -h / 2.0, Vector2(0, -1)])
	if rb > bev * 1.5:
		var c := Vector2(rb - bev, -h / 2.0 + bev)
		for k in range(5):
			var a := lerpf(-PI / 2.0, side_a, float(k) / 4.0)
			var nv := Vector2(cos(a), sin(a))
			prof.append([c.x + nv.x * bev, c.y + nv.y * bev, nv])
	else:
		prof.append([rb, -h / 2.0, Vector2(0, -1)])
		prof.append([rb, -h / 2.0, side_n])
	if rt > bev * 1.5:
		var c := Vector2(rt - bev, h / 2.0 - bev)
		for k in range(5):
			var a := lerpf(side_a, PI / 2.0, float(k) / 4.0)
			var nv := Vector2(cos(a), sin(a))
			prof.append([c.x + nv.x * bev, c.y + nv.y * bev, nv])
	else:
		prof.append([rt, h / 2.0, side_n])
		if rt > 0.0:
			prof.append([rt, h / 2.0, Vector2(0, 1)])
	if rt > 0.0:
		prof.append([0.0, h / 2.0, Vector2(0, 1)])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := prof.size()
	for i in range(seg + 1):
		var t := float(i) / seg * TAU
		var cs := cos(t)
		var sn := sin(t)
		for pr in prof:
			var nv: Vector2 = pr[2]
			st.set_normal(Vector3(nv.x * sn, nv.y, nv.x * cs).normalized())
			st.set_uv(Vector2(float(i) / seg, 0.0))
			st.add_vertex(Vector3(pr[0] * sn, pr[1], pr[0] * cs))
	for i in range(seg):
		for k in range(rows - 1):
			var a := i * rows + k
			var b2 := (i + 1) * rows + k
			st.add_index(a)
			st.add_index(a + 1)
			st.add_index(b2)
			st.add_index(a + 1)
			st.add_index(b2 + 1)
			st.add_index(b2)
	var mesh := st.commit()
	_rcyl_cache[key] = mesh
	return mesh


static func sphere(parent: Node3D, r: float, pos: Vector3, m: Material, scl: Vector3 = Vector3.ONE, seg: int = 16) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	sm.radial_segments = clampi(seg * 2, 24, 64)
	sm.rings = sm.radial_segments / 2
	var mi := mesh_inst(parent, sm, pos, m)
	mi.scale = scl
	return mi

static func solid(parent: Node3D, size: Vector3, pos: Vector3, rot_y: float = 0.0) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = LAYER_SOLID
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	sb.position = pos
	sb.rotation.y = rot_y
	parent.add_child(sb)
	return sb

static func solid_cyl(parent: Node3D, r: float, h: float, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = LAYER_SOLID
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := CylinderShape3D.new()
	s.radius = r
	s.height = h
	cs.shape = s
	sb.add_child(cs)
	sb.position = pos
	parent.add_child(sb)
	return sb

## Gable roof: a wall-coloured triangular prism plus two shingle slabs. Ridge runs along Z.
static func roof(parent: Node3D, w: float, d: float, h: float, y: float, wall_m: Material, roof_m: Material, over: float = 0.6) -> void:
	var pm := PrismMesh.new()
	pm.size = Vector3(w, h, d)
	mesh_inst(parent, pm, Vector3(0, y + h / 2.0, 0), wall_m)
	var ang := atan2(h, w / 2.0)
	var slab_w := sqrt(pow(w / 2.0, 2) + h * h) + over
	for sgn in [-1.0, 1.0]:
		var nrm := Vector3(sgn * sin(ang), cos(ang), 0) * 0.14
		var p := Vector3(sgn * w / 4.0, y + h / 2.0, 0) + nrm + Vector3(sgn * over * 0.5 * cos(ang), -over * 0.5 * sin(ang), 0)
		box(parent, Vector3(slab_w, 0.22, d + 1.2), p, roof_m, Vector3(0, 0, -sgn * ang))
		# a blanket of snow on top, shown only in winter (main toggles the "snowcap" group)
		var sn := box(parent, Vector3(slab_w - 0.1, 0.1, d + 1.1), p + nrm / 0.14 * 0.16, mat("eef2f6", 0.75), Vector3(0, 0, -sgn * ang))
		sn.visible = false
		sn.add_to_group("snowcap")

## Merge primitive meshes into one ArrayMesh with per-part vertex colours.
static func merge(parts: Array, lump: float = 0.0, lump_freq: float = 1.0, shade_y: Vector2 = Vector2.ZERO) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.frequency = lump_freq
	nz.seed = 11
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		var mesh: Mesh = p[0]
		var xf: Transform3D = p[1]
		var col: Color = p[2]
		var arr: Array = mesh.get_mesh_arrays() if mesh is PrimitiveMesh else mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var idx = arr[Mesh.ARRAY_INDEX]
		var order := PackedInt32Array()
		if idx is PackedInt32Array and idx.size() > 0:
			order = idx
		else:
			for i in range(verts.size()):
				order.append(i)
		for i in order:
			var nrm := (xf.basis * norms[i]).normalized()
			var pv: Vector3 = xf * verts[i]
			if lump > 0.0:
				pv += nrm * nz.get_noise_3dv(pv) * lump
			var c := col
			if shade_y != Vector2.ZERO:
				var k := clampf((pv.y - shade_y.x) / (shade_y.y - shade_y.x), 0.0, 1.0)
				c = Color(col.r * lerpf(0.55, 1.12, k), col.g * lerpf(0.55, 1.12, k), col.b * lerpf(0.6, 1.05, k))
			st.set_color(c)
			st.set_normal(nrm)
			st.add_vertex(pv)
	return st.commit()

static func xf(pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot) * Basis.from_scale(scl)
	return Transform3D(b, pos)

static func cyl_mesh(rt: float, rb: float, h: float, seg: int = 5) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = rt
	c.bottom_radius = rb
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	c.cap_top = rt > 0.0
	c.cap_bottom = false
	return c

static func sph_mesh(r: float, hgt: float, seg: int = 8) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = hgt
	s.radial_segments = seg
	s.rings = maxi(3, seg / 2)
	return s

static func box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

# ---------------- crops ----------------
## A soft, pointed leaf lying along +z with a raised midrib: base at the origin.
static var _leaf_cache := {}
static func leaf_mesh(l: float, w: float, fold: float = 0.25) -> ArrayMesh:
	var key := "%.3f|%.3f|%.2f" % [l, w, fold]
	if _leaf_cache.has(key):
		return _leaf_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 6
	var mid := []
	var left := []
	var right := []
	for i in range(n + 1):
		var t := float(i) / n
		var hw := w * 0.5 * pow(sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)), 0.75)
		var z := t * l
		var droop := -0.18 * l * t * t
		mid.append(Vector3(0, droop, z))
		left.append(Vector3(-hw, droop - hw * fold, z))
		right.append(Vector3(hw, droop - hw * fold, z))
	for i in range(n):
		for side in [left, right]:
			var q0: Vector3 = mid[i]
			var q1: Vector3 = side[i]
			var q3: Vector3 = mid[i + 1]
			var q := [q0, q1, side[i + 1], q3]
			var nrm: Vector3 = (q1 - q0).cross(q3 - q0).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(nrm)
				st.add_vertex(q[k])
	var m := st.commit()
	_leaf_cache[key] = m
	return m

## A clump of fern fronds: each frond an arching stalk lined with paired, tapering leaflets.
static func fern_mesh(fronds: int, length: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in range(fronds):
		var ang := f * TAU / fronds + rng.randf_range(-0.25, 0.25)
		var fl := length * rng.randf_range(0.75, 1.1)
		var lift := rng.randf_range(0.9, 1.25)
		var dir := Vector3(sin(ang), 0, cos(ang))
		var side := Vector3(cos(ang), 0, -sin(ang))
		var steps := 12
		var prev := Vector3.ZERO
		for i in range(1, steps + 1):
			var t := float(i) / steps
			# rises steeply, then arches over and droops toward the tip
			var p := dir * fl * t * 0.85 + Vector3.UP * fl * lift * (0.95 * t - 0.75 * t * t)
			var tan := (p - prev).normalized()
			var nrm := tan.cross(side).normalized()
			if nrm.y < 0.0:
				nrm = -nrm
			var green := Color("4f7a2c").lerp(Color("86a84a"), t * 0.8 + rng.randf() * 0.15)
			# the stalk
			var sw := side * 0.012
			for v in [prev - sw, prev + sw, p + sw, prev - sw, p + sw, p - sw]:
				st.set_color(Color("5a6a30"))
				st.set_normal(nrm)
				st.add_vertex(v)
			# a pair of leaflets, longest a third of the way up, angled forward
			if i >= 2:
				var pl := fl * 0.2 * sin(PI * clampf(t * 0.95, 0.05, 1.0)) * (1.15 - t * 0.4)
				var pw := pl * 0.28
				for sg in [-1.0, 1.0]:
					var out: Vector3 = (side * sg + tan * 0.45).normalized()
					var tip: Vector3 = p + out * pl - Vector3.UP * pl * 0.22
					var a := p - tan * pw * 0.5
					var b := p + tan * pw * 0.5
					var m1: Vector3 = p + out * pl * 0.5 - tan * pw * 0.45 - Vector3.UP * pl * 0.06
					var m2: Vector3 = p + out * pl * 0.5 + tan * pw * 0.45 - Vector3.UP * pl * 0.06
					var gc := green * (0.92 + 0.12 * rng.randf())
					for v in [a, m1, b, b, m1, m2, m1, tip, m2]:
						st.set_color(gc)
						st.set_normal(nrm)
						st.add_vertex(v)
			prev = p
	return st.commit()

static func crop_mesh(kind: String) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var parts := []
	var white := Color(1, 1, 1)
	var green := Color(0.36, 0.6, 0.24)
	match kind:
		"wheat":
			# slim stems, a few arching leaves, and nodding spindle heads with whiskers
			var head_lo := cyl_mesh(0.03, 0.014, 0.07, 5)
			var head_hi := cyl_mesh(0.01, 0.03, 0.13, 5)
			var awn := cyl_mesh(0.0, 0.003, 0.13, 3)
			for i in range(10):
				var o := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
				var tilt := Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
				var hgt := rng.randf_range(0.85, 1.15)
				var b := Basis.from_euler(tilt)
				parts.append([cyl_mesh(0.006, 0.016, hgt, 3), Transform3D(b, o + b * Vector3(0, hgt / 2.0, 0)), white])
				if i < 4:
					var lb := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(0.5, 0.9))
					parts.append([box_mesh(Vector3(0.028, 0.004, 0.38)), Transform3D(lb, o + Vector3(0, 0.2, 0) + lb * Vector3(0, 0, 0.17)), Color(0.88, 0.95, 0.75)])
				if i < 8:
					var top := o + b * Vector3(0, hgt, 0)
					var hb := b * Basis(Vector3.RIGHT, rng.randf_range(0.15, 0.45)) * Basis(Vector3.UP, rng.randf() * TAU)
					parts.append([head_lo, Transform3D(hb, top + hb * Vector3(0, 0.035, 0)), Color(1.05, 1.0, 0.85)])
					parts.append([head_hi, Transform3D(hb, top + hb * Vector3(0, 0.135, 0)), Color(1.05, 1.0, 0.85)])
					for k in range(3):
						var ab := hb * Basis(Vector3.UP, k * TAU / 3.0) * Basis(Vector3.RIGHT, 0.25)
						parts.append([awn, Transform3D(ab, top + hb * Vector3(0, 0.16, 0) + ab * Vector3(0, 0.065, 0)), Color(1.1, 1.05, 0.9)])
		"corn":
			parts.append([cyl_mesh(0.035, 0.06, 2.3, 5), xf(Vector3(0, 1.15, 0)), green])
			# long ribbon leaves that rise from the stalk and arch over
			var cleaf := leaf_mesh(1.0, 0.13, 0.35)
			for i in range(7):
				var a := i * 2.4
				var y := 0.35 + i * 0.26
				var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -0.8 + i * 0.03)
				parts.append([cleaf, Transform3D(b, Vector3(0, y, 0)), Color(0.32, 0.58, 0.22).lerp(Color(0.4, 0.64, 0.26), rng.randf())])
			parts.append([cyl_mesh(0.07, 0.08, 0.38, 6), xf(Vector3(0.1, 1.3, 0.02), Vector3(0, 0, -0.35)), Color(0.96, 0.82, 0.35)])
			parts.append([cyl_mesh(0.0, 0.05, 0.4, 4), xf(Vector3(0, 2.5, 0)), Color(0.85, 0.75, 0.45)])
		"potato":
			# a leafy mound: layered leaves fanning out from the centre
			var pl := leaf_mesh(0.3, 0.17, 0.3)
			for i in range(16):
				var yaw := i * 2.39996
				var y := 0.04 + (i % 4) * 0.08
				var lb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.75 + (i % 4) * 0.22)
				parts.append([pl, Transform3D(lb, Vector3(0, y, 0)), Color(0.3, 0.55, 0.22).lerp(Color(0.42, 0.62, 0.26), rng.randf())])
			parts.append([sph_mesh(0.12, 0.14, 8), xf(Vector3(0, 0.3, 0)), Color(0.32, 0.56, 0.23)])
			for i in range(3):
				var o := Vector3(rng.randf_range(-0.2, 0.2), 0.48, rng.randf_range(-0.2, 0.2))
				parts.append([sph_mesh(0.06, 0.1, 6), xf(o), Color(0.95, 0.92, 1.0)])
		"sunflower":
			parts.append([cyl_mesh(0.025, 0.045, 1.9, 8), xf(Vector3(0, 0.95, 0)), green])
			# broad heart-shaped leaves on short stalks, alternating up the stem
			var sl := leaf_mesh(0.42, 0.34, 0.22)
			for i in range(6):
				var lb := Basis(Vector3.UP, i * 2.4) * Basis(Vector3.RIGHT, -0.35 + i * 0.04)
				var ly := 0.35 + i * 0.24
				parts.append([cyl_mesh(0.008, 0.01, 0.12, 3), Transform3D(lb * Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, ly, 0) + lb * Vector3(0, 0, 0.05)), green])
				parts.append([sl, Transform3D(lb, Vector3(0, ly, 0) + lb * Vector3(0, 0, 0.1)), Color(0.3, 0.55, 0.2).lerp(Color(0.38, 0.6, 0.24), rng.randf())])
			# the flower head: green calyx behind, two rings of petals, a domed seed disc
			var face := Basis.from_euler(Vector3(PI / 2.0 - 0.3, 0, 0))
			var hc := Vector3(0, 1.95, 0.05)
			parts.append([cyl_mesh(0.2, 0.12, 0.08, 14), Transform3D(face, hc - face * Vector3(0, 0.05, 0)), Color(0.3, 0.5, 0.2)])
			var petal := leaf_mesh(0.2, 0.085, 0.1)
			for k in range(22):
				var pa := k * TAU / 22.0 + (0.14 if k % 2 == 1 else 0.0)
				var pb := face * Basis(Vector3.UP, pa) * Basis(Vector3.RIGHT, -0.12 if k % 2 == 0 else -0.25)
				parts.append([petal, Transform3D(pb, hc + face * Vector3(0, -0.01 if k % 2 == 0 else -0.02, 0) + pb * Vector3(0, 0, 0.15)), Color(1.0, 0.78, 0.1).lerp(Color(1.0, 0.68, 0.06), float(k % 3) / 2.0)])
			parts.append([sph_mesh(0.17, 0.34, 14), Transform3D(face * Basis.from_scale(Vector3(1, 0.22, 1)), hc + face * Vector3(0, 0.01, 0)), Color(0.3, 0.19, 0.09)])
			parts.append([sph_mesh(0.09, 0.18, 10), Transform3D(face * Basis.from_scale(Vector3(1, 0.3, 1)), hc + face * Vector3(0, 0.035, 0)), Color(0.4, 0.28, 0.12)])
		"carrot":
			for i in range(7):
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), i * 0.9, rng.randf_range(-0.5, 0.5)))
				var hgt := rng.randf_range(0.32, 0.45)
				parts.append([cyl_mesh(0.006, 0.012, hgt, 3), Transform3D(b, b * Vector3(0, hgt / 2.0, 0)), green])
				# feathery fronds: small leaflets up each stalk
				for j in range(3):
					var fb := b * Basis(Vector3.UP, j * 2.1) * Basis(Vector3.RIGHT, -0.2)
					parts.append([leaf_mesh(0.09, 0.05, 0.2), Transform3D(fb, b * Vector3(0, hgt * (0.55 + j * 0.15), 0)), Color(0.34, 0.62, 0.24)])
			parts.append([cyl_mesh(0.045, 0.03, 0.06, 8), xf(Vector3(0, 0.02, 0)), Color(0.95, 0.5, 0.14)])
		"tomato":
			parts.append([cyl_mesh(0.015, 0.018, 1.25, 4), xf(Vector3(0.06, 0.62, 0)), Color(0.55, 0.42, 0.28)])
			# leaves climbing the stake, a soft clump of foliage at the top
			var tl := leaf_mesh(0.26, 0.15, 0.3)
			for i in range(12):
				var yaw := i * 2.39996
				var y := 0.15 + i * 0.085
				var lb := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.35)
				parts.append([tl, Transform3D(lb, Vector3(0.03, y, 0)), Color(0.3, 0.55, 0.22).lerp(Color(0.4, 0.62, 0.26), rng.randf())])
			for i in range(3):
				var o := Vector3(rng.randf_range(-0.08, 0.08), 0.95 + i * 0.08, rng.randf_range(-0.08, 0.08))
				parts.append([sph_mesh(0.1, 0.14, 7), xf(o), Color(0.32, 0.57, 0.23)])
			for i in range(6):
				var o := Vector3(rng.randf_range(-0.18, 0.18), rng.randf_range(0.3, 0.95), rng.randf_range(-0.18, 0.18))
				o += o.normalized() * 0.05
				parts.append([sph_mesh(0.055, 0.1, 8), xf(o), Color(0.9, 0.18, 0.12)])
		"strawberry":
			# trifoliate leaves on short stalks, arching out from the crown
			var sleaf := leaf_mesh(0.13, 0.1, 0.2)
			for i in range(6):
				var yaw := i * TAU / 6.0 + rng.randf_range(-0.2, 0.2)
				var stalk_end := Basis(Vector3.UP, yaw) * Vector3(0, 0.12, 0.12)
				parts.append([cyl_mesh(0.006, 0.008, 0.17, 3), Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, 0.78), Basis(Vector3.UP, yaw) * Vector3(0, 0.06, 0.06)), Color(0.32, 0.5, 0.22)])
				for j in range(3):
					var lb := Basis(Vector3.UP, yaw + (j - 1) * 0.75) * Basis(Vector3.RIGHT, -0.25)
					parts.append([sleaf, Transform3D(lb, stalk_end), Color(0.28, 0.55, 0.22).lerp(Color(0.34, 0.6, 0.26), rng.randf())])
			for i in range(6):
				var a := i * TAU / 6 + 0.4
				var rr := 0.2 + (i % 2) * 0.07
				parts.append([sph_mesh(0.05, 0.085, 8), xf(Vector3(cos(a) * rr, 0.08, sin(a) * rr)), Color(0.95, 0.12, 0.16)])
			for i in range(3):
				parts.append([sph_mesh(0.03, 0.02, 6), xf(Vector3(rng.randf_range(-0.12, 0.12), 0.22, rng.randf_range(-0.12, 0.12))), Color(1, 1, 0.95)])
		"pumpkin":
			# broad leaves sprawling on stems around the fruit
			var pleaf := leaf_mesh(0.5, 0.48, 0.18)
			for i in range(6):
				var yb := Basis(Vector3.UP, i * 1.05 + 0.5)
				parts.append([cyl_mesh(0.012, 0.016, 0.45, 4), Transform3D(yb * Basis(Vector3.RIGHT, 1.35), yb * Vector3(0, 0.07, 0.3)), Color(0.38, 0.55, 0.24)])
				parts.append([pleaf, Transform3D(yb * Basis(Vector3.RIGHT, -0.12), yb * Vector3(0, 0.12, 0.42)), Color(0.3, 0.55, 0.22).lerp(Color(0.36, 0.6, 0.26), rng.randf())])
			for i in range(8):
				var a := i * TAU / 8
				parts.append([sph_mesh(0.27, 0.56, 10), xf(Vector3(cos(a) * 0.23, 0.27, sin(a) * 0.23), Vector3(0, -a, 0), Vector3(0.7, 1, 1)), Color(0.85, 0.24, 0.02)])
			parts.append([cyl_mesh(0.03, 0.05, 0.18, 5), xf(Vector3(0, 0.6, 0), Vector3(0.25, 0, 0)), Color(0.4, 0.5, 0.22)])
		"lavender":
			for i in range(16):
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)))
				var hgt := rng.randf_range(0.5, 0.72)
				var o := Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))
				parts.append([cyl_mesh(0.006, 0.01, hgt, 3), Transform3D(b, o + b * Vector3(0, hgt / 2.0, 0)), Color(0.45, 0.6, 0.4)])
				parts.append([cyl_mesh(0.012, 0.025, 0.16, 5), Transform3D(b, o + b * Vector3(0, hgt + 0.05, 0)), Color(0.6, 0.45, 0.85)])
			# a low cushion of narrow silvery leaves
			var lv := leaf_mesh(0.2, 0.045, 0.2)
			for i in range(14):
				var lb := Basis(Vector3.UP, i * 2.39996) * Basis(Vector3.RIGHT, -0.5 - (i % 3) * 0.2)
				parts.append([lv, Transform3D(lb, Vector3(0, 0.02 + (i % 3) * 0.03, 0)), Color(0.45, 0.58, 0.42)])
	return merge(parts)

# ---------------- animals (sculpted models, see folk.gd) ----------------
static func dog(parent: Node3D) -> Dictionary:
	return Folk.beast(parent, "dog")

static func chicken(parent: Node3D, rng: RandomNumberGenerator) -> Dictionary:
	return Folk.beast(parent, "chicken", rng.randi() % 4)

static func cow(parent: Node3D, rng: RandomNumberGenerator) -> Dictionary:
	return Folk.beast(parent, "cow", rng.randi() % 4)

static func pig(parent: Node3D, rng: RandomNumberGenerator) -> Dictionary:
	return Folk.beast(parent, "pig", rng.randi() % 3)

static func sheep(parent: Node3D, rng: RandomNumberGenerator) -> Dictionary:
	var r := rng.randf()
	return Folk.beast(parent, "sheep", 0 if r < 0.7 else (1 if r < 0.92 else 2))

# ---------------- detailed foliage ----------------
static var _fol_shader: Shader

static func _foliage_shader() -> Shader:
	if _fol_shader:
		return _fol_shader
	_fol_shader = Shader.new()
	_fol_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float sway = 0.02;
uniform float flutter = 0.03;
uniform float h_ref = 1.0;
uniform float base_dark = 0.3;
uniform vec4 tint : source_color = vec4(1.0);
uniform float translucency = 0.35;
uniform float fade_far = 0.0;
varying float vh;
varying float gust;
void vertex() {
	vec3 org = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	if (fade_far > 0.0) {
		float cd = length(org - INV_VIEW_MATRIX[3].xyz);
		VERTEX *= 1.0 - smoothstep(fade_far * 0.55, fade_far, cd);
	}
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vh = clamp(VERTEX.y / h_ref, 0.0, 1.0);
	float h = max(VERTEX.y, 0.0);
	// rolling gusts: broad waves of wind sweep across the whole meadow together
	float wave = sin(dot(org.xz, vec2(0.11, 0.07)) - TIME * 1.3) * 0.5 + 0.5;
	gust = smoothstep(0.45, 1.0, wave * (0.75 + 0.25 * sin(org.x * 0.05 + TIME * 0.2)));
	float w = (sin(TIME * 1.6 + org.x * 0.31 + org.z * 0.23) + 0.45 * sin(TIME * 3.3 + org.x * 0.9 + org.z * 0.4)) * 0.6 + gust * 1.6;
	float f = sin(TIME * 5.0 + wp.x * 2.1 + wp.z * 1.7 + wp.y * 1.3) * flutter * clamp(h, 0.0, 1.0);
	VERTEX.x += w * sway * h * h + f;
	VERTEX.z += w * sway * 0.55 * h * h + f * 0.6;
	VERTEX.y += f * 0.4;
}
void fragment() {
	vec4 t = texture(tex, UV);
	float dist = length(VERTEX);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = mix(0.5, 0.22, smoothstep(12.0, 90.0, dist));
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(tex, 0));
	float ao = mix(1.0 - base_dark, 1.0, vh);
	// sunlit, slightly yellower tips; bent blades flash lighter as a gust passes
	vec3 tip = mix(vec3(1.0), vec3(1.12, 1.08, 0.88), vh * vh);
	ALBEDO = t.rgb * COLOR.rgb * tint.rgb * ao * tip * (1.0 + gust * 0.14 * vh);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.72;
	SPECULAR = 0.3;
	BACKLIGHT = COLOR.rgb * tint.rgb * translucency;
}
"""
	return _fol_shader

static func foliage_mat(tex_name: String, sway: float, flutter: float, h_ref: float, base_dark: float, translucency: float = 0.35) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _foliage_shader()
	m.set_shader_parameter("tex", load("res://textures/%s.png" % tex_name))
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("flutter", flutter)
	m.set_shader_parameter("h_ref", h_ref)
	m.set_shader_parameter("base_dark", base_dark)
	m.set_shader_parameter("translucency", translucency)
	return m

## Adds one textured quad. c = centre, ax/ay = half-extent vectors, n = lighting normal.
static func _card(st: SurfaceTool, c: Vector3, ax: Vector3, ay: Vector3, n: Vector3, col: Color, uv0: Vector2 = Vector2(0, 0), uv1: Vector2 = Vector2(1, 1)) -> void:
	var pts := [c - ax + ay, c + ax + ay, c + ax - ay, c - ax - ay]
	var uvs := [Vector2(uv0.x, uv0.y), Vector2(uv1.x, uv0.y), Vector2(uv1.x, uv1.y), Vector2(uv0.x, uv1.y)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(col)
		st.set_normal(n)
		st.set_uv(uvs[k])
		st.add_vertex(pts[k])

## Leafy broadleaf canopy made of many leaf-cluster cards around a few lumps.
static func leaf_canopy(lumps: Array, per_lump: int, card: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var centre := Vector3.ZERO
	for l in lumps:
		centre += l[0]
	centre /= lumps.size()
	for l in lumps:
		var c: Vector3 = l[0]
		var r: float = l[1]
		for i in range(per_lump):
			var d := Vector3(rng.randfn(), rng.randfn() * 0.8 + 0.25, rng.randfn()).normalized()
			var depth := pow(rng.randf(), 0.45)
			var pos := c + d * r * lerpf(0.35, 1.0, depth)
			var basis := Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU))
			var s := card * rng.randf_range(0.8, 1.25) * 0.5
			var n := (d * 0.6 + (pos - centre).normalized() * 0.4 + Vector3.UP * 0.25).normalized()
			var shade := lerpf(0.62, 1.0, depth) * lerpf(0.82, 1.06, clampf((pos.y - centre.y) / (r * 2.0) + 0.5, 0.0, 1.0))
			_card(st, pos, basis.x * s, basis.y * s, n, Color(shade, shade, shade))
	return st.commit()

## Pine built from drooping layers of needle-branch cards.
static func pine_canopy(levels: int, base_y: float, top_y: float, base_r: float, seed_v: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(levels):
		var t := float(k) / (levels - 1)
		var y := lerpf(base_y, top_y, t)
		var r := lerpf(base_r, 0.35, pow(t, 0.9))
		var nb := int(lerpf(9, 5, t))
		var off := rng.randf() * TAU
		for b in range(nb):
			var a := off + b * TAU / nb + rng.randf_range(-0.2, 0.2)
			var outv := Vector3(cos(a), 0, sin(a))
			var dir := (outv - Vector3.UP * rng.randf_range(0.2, 0.45)).normalized()
			var side := outv.cross(Vector3.UP).normalized()
			var ln := r * rng.randf_range(0.9, 1.1)
			var c := Vector3(0, y, 0) + dir * ln * 0.5
			var n := (outv * 0.7 + Vector3.UP * 0.7).normalized()
			var shade := lerpf(0.72, 1.0, t) * rng.randf_range(0.88, 1.0)
			var col := Color(shade, shade, shade)
			var w := ln * 0.42
			_card(st, c, dir * ln * 0.5, side * w, n, col)
			var tilt := (side * 0.35 + Vector3.UP).normalized()
			_card(st, c + Vector3.UP * 0.05, dir * ln * 0.5, tilt * w * 0.8, n, col * 0.94)
	# leader at the top
	for a in [0.0, PI / 2.0]:
		var side := Vector3(cos(a), 0, sin(a))
		_card(st, Vector3(0, top_y + 0.5, 0), Vector3.UP * 0.7, side * 0.3, Vector3.UP, Color(1, 1, 1), Vector2(0, 1), Vector2(1, 0))
	return st.commit()

## Grass tuft: three crossed textured quads.
static func grass_tuft(w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(3):
		var a := k * PI / 3.0
		var ax := Vector3(cos(a), 0, sin(a)) * w * 0.5
		_card(st, Vector3(0, h * 0.5, 0), ax, Vector3.UP * h * 0.5, Vector3.UP, Color(1, 1, 1))
	return st.commit()

static var _rock_cache := {}

## Smooth, lumpy boulder with recomputed normals.
static func rock_mesh(r: float, seed_v: int) -> ArrayMesh:
	var key := "%d" % (seed_v % 8)
	if _rock_cache.has(key):
		return _rock_cache[key]
	var nz := FastNoiseLite.new()
	nz.seed = seed_v % 8
	nz.frequency = 1.3
	nz.fractal_octaves = 4
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.25
	sm.radial_segments = 40
	sm.rings = 20
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(verts.size()):
		var v := verts[i]
		var d := v.normalized()
		verts[i] = v * (1.0 + nz.get_noise_3dv(d * 1.5) * 0.35)
		if verts[i].y < -0.15:
			verts[i].y = -0.15 + (verts[i].y + 0.15) * 0.3
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var tmp := ArrayMesh.new()
	tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(tmp, 0)
	st.generate_normals()
	var mesh := st.commit()
	_rock_cache[key] = mesh
	return mesh
