extends Node3D
## One farm field: a grid of cells with a painted soil texture and instanced crops.

const PX := 64
const TILE_NAMES := ["plowed", "planted", "wet", "stubble", "meadow"]

static var crop_meshes := {}
static var tiles := {}
static var meadow_tiles: Array = []
static var meadow_for := Color(0, 0, 0, 0)

var fid := ""
var def := {}
var x0 := 0.0
var z0 := 0.0
var cw := 0
var ch := 0
var img: Image
var tex: ImageTexture
var nimg: Image
var ntex: ImageTexture
var mmi := {}
var crops_dirty := true
var tex_dirty := false
var sign_node: Node3D
var meadow := Color("6f8f45")
var grass_mmi: MultiMeshInstance3D
var fringe_mmi: MultiMeshInstance3D
var winter := false
const TUFTS := 6
static var tuft_mesh: ArrayMesh

func setup(d: Dictionary) -> void:
	def = d
	fid = d["id"]
	x0 = d["x0"]
	z0 = d["z0"]
	cw = d["cw"]
	ch = d["ch"]
	_load_tiles()
	img = Image.create(cw * PX, ch * PX, false, Image.FORMAT_RGB8)
	nimg = Image.create(cw * PX, ch * PX, false, Image.FORMAT_RGB8)
	nimg.fill(Color(0.5, 0.5, 1.0))
	tex = ImageTexture.create_from_image(_mipped(img))
	ntex = ImageTexture.create_from_image(_mipped(nimg))
	# soil quad with explicit UVs (u along +x, v along +z)
	var w := cw * G.CELL
	var h := ch * G.CELL
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := [Vector3(x0, 0.03, z0), Vector3(x0 + w, 0.03, z0), Vector3(x0 + w, 0.03, z0 + h), Vector3(x0, 0.03, z0 + h)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_normal(Vector3.UP)
		st.set_uv(uvs[i])
		# world-scale UV2 for the fine soil-crumb detail layer
		st.set_uv2(Vector2(pts[i].x, pts[i].z) * 0.45)
		st.add_vertex(pts[i])
	st.index()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.albedo_color = Color(1.32, 1.17, 1.1)   # warm, milk-chocolate soil
	m.normal_enabled = true
	m.normal_texture = ntex
	m.normal_scale = 1.2
	m.roughness = 0.95
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.detail_enabled = true
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_2
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = _crumb_tex(false)
	m.detail_normal = _crumb_tex(true)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for k in G.CROP_ORDER:
		if not crop_meshes.has(k):
			crop_meshes[k] = [Crops.mesh(k, 0), Crops.mesh(k, 1), Crops.mesh(k, 2)]
		mmi[k] = []
		for stg in range(3):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = crop_meshes[k][stg]
			mm.instance_count = cw * ch * int(G.CROPS[k]["nx"]) * int(G.CROPS[k]["nz"])
			mm.visible_instance_count = 0
			var inst := MultiMeshInstance3D.new()
			inst.multimesh = mm
			inst.material_override = B.plant_mat(0.02 if k in ["potato", "pumpkin", "strawberry"] else 0.05)
			inst.visible = false
			add_child(inst)
			mmi[k].append(inst)
	_build_twinkles()
	_build_sign()
	refresh_all()

var twinkles: MultiMeshInstance3D
static var _twinkle_mat: ShaderMaterial

## Little four-pointed glints that wink over plants ready to pick.
func _build_twinkles() -> void:
	if _twinkle_mat == null:
		_twinkle_mat = ShaderMaterial.new()
		_twinkle_mat.shader = Shader.new()
		_twinkle_mat.shader.code = """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
varying float on;
void vertex() {
	// each keeps its own time: dark for most of it, then a quick bright wink
	float ph = fract(TIME * 0.23 + COLOR.r * 7.31);
	on = smoothstep(0.0, 0.07, ph) * smoothstep(0.2, 0.09, ph);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= 0.4 + 0.6 * on;
}
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float star = max(0.0, 1.0 - 2.6 * sqrt(q.x * q.y) - max(q.x, q.y));
	float glow = max(0.0, 1.0 - length(q)) * 0.25;
	ALBEDO = mix(vec3(1.0, 0.86, 0.45), vec3(1.0, 0.99, 0.9), clamp(star * 2.0, 0.0, 1.0));
	ALPHA = clamp(star * 2.2 + glow, 0.0, 1.0) * on;
}
"""
	var q := QuadMesh.new()
	q.size = Vector2(0.36, 0.36)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = q
	mm.instance_count = cw * ch
	mm.visible_instance_count = 0
	twinkles = MultiMeshInstance3D.new()
	twinkles.multimesh = mm
	twinkles.material_override = _twinkle_mat
	twinkles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twinkles.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(twinkles)

# how high the best bit of each ripe plant is
const TOPS := {"wheat": 1.0, "corn": 1.35, "potato": 0.5, "sunflower": 1.8, "carrot": 0.4, "tomato": 0.95, "strawberry": 0.3, "pumpkin": 0.62, "lavender": 0.75}
# plants stay seedlings until this much of their growth is done
const SPROUT := 0.3

static var _crumbs := {}

## Seamless speckle of soil crumbs and pebbles, shared by every field.
static func _crumb_tex(normal: bool) -> Texture2D:
	if _crumbs.has(normal):
		return _crumbs[normal]
	var nt := NoiseTexture2D.new()
	nt.width = 256
	nt.height = 256
	nt.seamless = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_CELLULAR
	fn.frequency = 0.06
	fn.seed = 9
	nt.noise = fn
	if normal:
		nt.as_normal_map = true
		nt.bump_strength = 4.0
	else:
		var g := Gradient.new()
		g.set_color(0, Color(0.72, 0.68, 0.64))
		g.set_color(1, Color(1.0, 1.0, 1.0))
		g.add_point(0.35, Color(0.93, 0.92, 0.9))
		nt.color_ramp = g
	_crumbs[normal] = nt
	return nt

## Short meadow grass on the cells that aren't being worked; uses the farm's grass material
## so it sways and changes colour with the seasons like the rest of the lawn.
func attach_grass(mat: Material) -> void:
	if def.get("greenhouse", false):
		return
	if tuft_mesh == null:
		tuft_mesh = B.grass_tuft(0.5, 0.3)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft_mesh
	mm.instance_count = cw * ch * TUFTS
	mm.visible_instance_count = 0
	grass_mmi = MultiMeshInstance3D.new()
	grass_mmi.multimesh = mm
	grass_mmi.material_override = mat
	grass_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grass_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(grass_mmi)
	_build_fringe(mat)
	crops_dirty = true

## A ragged band of taller grass along the field's edge, so the worked soil doesn't
## meet the lawn in a ruler-straight line.
func _build_fringe(mat: Material) -> void:
	var w := cw * G.CELL
	var h := ch * G.CELL
	var pts: Array = []
	var step := 0.32
	var sides := [[Vector3(x0, 0, z0), Vector3(1, 0, 0), w, Vector3(0, 0, -1)], [Vector3(x0 + w, 0, z0), Vector3(0, 0, 1), h, Vector3(1, 0, 0)],
		[Vector3(x0 + w, 0, z0 + h), Vector3(-1, 0, 0), w, Vector3(0, 0, 1)], [Vector3(x0, 0, z0 + h), Vector3(0, 0, -1), h, Vector3(-1, 0, 0)]]
	var k := 0
	for sd in sides:
		var o: Vector3 = sd[0]
		var dir: Vector3 = sd[1]
		var ln: float = sd[2]
		var out: Vector3 = sd[3]
		var cnt := int(ln / step)
		for j in range(cnt + 1):
			k += 1
			# most tufts sit just outside the soil, a few creep in over the edge
			var off := -0.15 + _hash(k, 3) * 0.75
			pts.append(o + dir * (j * step + (_hash(k, 7) - 0.5) * 0.25) + out * off)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = tuft_mesh
	mm.instance_count = pts.size()
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var sc := 0.75 + _hash(i, 41) * 0.55
		var bas := Basis(Vector3.UP, _hash(i, 43) * TAU) * Basis.from_scale(Vector3(sc, sc * (0.9 + _hash(i, 47) * 0.6), sc))
		mm.set_instance_transform(i, Transform3D(bas, p + Vector3(0, 0.02, 0)))
		mm.set_instance_color(i, Color(0.17, 0.4, 0.08).lerp(Color(0.29, 0.54, 0.12), _hash(i, 53)))
	fringe_mmi = MultiMeshInstance3D.new()
	fringe_mmi.multimesh = mm
	fringe_mmi.material_override = mat
	fringe_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fringe_mmi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	add_child(fringe_mmi)

func set_grass_visible(on: bool) -> void:
	if grass_mmi:
		grass_mmi.visible = on
	if fringe_mmi:
		fringe_mmi.visible = on

func _rebuild_grass() -> void:
	if grass_mmi == null:
		return
	var mm := grass_mmi.multimesh
	var n := 0
	var arr := cells()
	for i in range(arr.size()):
		if int(arr[i]["s"]) != 0:
			continue
		var cc := cell_center(i)
		for t in range(TUFTS):
			var px := (_hash(i, t * 5 + 1) - 0.5) * G.CELL * 0.92
			var pz := (_hash(t * 7 + 2, i) - 0.5) * G.CELL * 0.92
			var sc := 0.7 + _hash(i + t, 13) * 0.45
			var bas := Basis(Vector3.UP, _hash(t, i + 5) * TAU) * Basis.from_scale(Vector3(sc, sc * (0.8 + _hash(i, t + 21) * 0.4), sc))
			mm.set_instance_transform(n, Transform3D(bas, cc + Vector3(px, 0.02, pz)))
			var hv := _hash(i * 3 + t, 29)
			mm.set_instance_color(n, Color(0.17, 0.4, 0.08).lerp(Color(0.29, 0.54, 0.12), hv))
			n += 1
	mm.visible_instance_count = n

func _build_sign() -> void:
	sign_node = Node3D.new()
	add_child(sign_node)
	sign_node.position = Vector3(x0 + cw * G.CELL / 2.0, 0, z0 - 1.2)
	# a hanging board on a chunky honey-wood frame, with a red rosette and flowers at its feet
	var wood := B.mat("c98f5c", 0.85)
	for sx in [-1.0, 1.0]:
		B.mesh_inst(sign_node, B.round_cyl(0.07, 0.085, 1.95, 20), Vector3(sx * 1.12, 0.95, 0), wood)
		B.sphere(sign_node, 0.115, Vector3(sx * 1.12, 1.98, 0), B.mat("e0705e", 0.6), Vector3.ONE, 20)
		Nature.wild(sign_node, Vector3(sx * 1.12, 0, 0.12), 0.24, 7, 0.26)
		for z in [-0.03, 0.03]:
			B.cyl(sign_node, 0.012, 0.012, 0.16, Vector3(sx * 0.78, 1.72, z), B.mat("f3cf7c", 0.5), Vector3.ZERO, 8)
	B.mesh_inst(sign_node, B.round_cyl(0.05, 0.05, 2.3, 18), Vector3(0, 1.8, 0), wood, Vector3(0, 0, PI / 2.0))
	B.mesh_inst(sign_node, B.round_box(Vector3(1.96, 0.92, 0.09), 0.044), Vector3(0, 1.2, 0), wood)
	B.mesh_inst(sign_node, B.round_box(Vector3(1.8, 0.76, 0.12), 0.05), Vector3(0, 1.2, 0), B.mat("fdf6e6", 0.85))
	for side in [1.0, -1.0]:
		for row in [["For sale", 1.34, 62, "b5452f"], [G.money_text(float(def["price"])), 1.06, 74, "6a4a35"]]:
			var lbl := Label3D.new()
			lbl.font = B.font("Fredoka", 600)
			lbl.text = row[0]
			lbl.font_size = row[2]
			lbl.pixel_size = 0.0042
			lbl.modulate = Color(String(row[3]))
			lbl.outline_size = 0
			lbl.position = Vector3(0, row[1], 0.066 * side)
			lbl.rotation.y = 0.0 if side > 0.0 else PI
			sign_node.add_child(lbl)
		# rosette on the top corner
		var at := Vector3(0.82 * side, 1.5, 0.08 * side)
		for k in range(9):
			var an := k * TAU / 9.0
			B.sphere(sign_node, 0.045, at + Vector3(cos(an) * 0.08, sin(an) * 0.08, 0), B.mat("e0705e", 0.7), Vector3(1, 1, 0.4), 12)
		B.sphere(sign_node, 0.065, at + Vector3(0, 0, 0.012 * side), B.mat("f3cf7c", 0.6), Vector3(1, 1, 0.45), 16)

func is_owned() -> bool:
	return G.owned.get(fid, false)

func cells() -> Array:
	return G.cells[fid]

func index_at(p: Vector3) -> int:
	var cx := int(floor((p.x - x0) / G.CELL))
	var cz := int(floor((p.z - z0) / G.CELL))
	if cx < 0 or cz < 0 or cx >= cw or cz >= ch:
		return -1
	return cz * cw + cx

func cell_center(i: int) -> Vector3:
	return Vector3(x0 + (i % cw + 0.5) * G.CELL, 0, z0 + (i / cw + 0.5) * G.CELL)

func contains(p: Vector3, pad: float = 0.0) -> bool:
	return p.x >= x0 - pad and p.x <= x0 + cw * G.CELL + pad and p.z >= z0 - pad and p.z <= z0 + ch * G.CELL + pad

func set_season_meadow(c: Color) -> void:
	meadow = c
	refresh_all()

static func _load_tiles() -> void:
	if not tiles.is_empty():
		return
	for n in TILE_NAMES:
		var a: Image = (load("res://textures/cell_%s_a.png" % n) as Texture2D).get_image()
		var nm: Image = (load("res://textures/cell_%s_n.png" % n) as Texture2D).get_image()
		for im in [a, nm]:
			if im.is_compressed():
				im.decompress()
			im.convert(Image.FORMAT_RGB8)
		var vars := []
		for f in range(4):
			var a2: Image = a.duplicate()
			var n2: Image = nm.duplicate()
			if f & 1:
				a2.flip_x()
				n2.flip_x()
				_invert(n2, 0)
			if f & 2:
				a2.flip_y()
				n2.flip_y()
				_invert(n2, 1)
			vars.append([a2, n2])
		tiles[n] = vars

static func _invert(im: Image, ch_i: int) -> void:
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var c := im.get_pixel(x, y)
			c[ch_i] = 1.0 - c[ch_i]
			im.set_pixel(x, y, c)

static var snow_tiles := {}

## Winter versions of the worked-soil tiles: snow lying in the furrows, the ridges
## still showing faintly through.
static func _snowy() -> void:
	if not snow_tiles.is_empty():
		return
	for n in ["plowed", "planted", "wet", "stubble"]:
		var vars := []
		for v in tiles[n]:
			var a: Image = v[0].duplicate()
			for y in range(a.get_height()):
				for x in range(a.get_width()):
					var px := a.get_pixel(x, y)
					var lum := px.get_luminance()
					var sc := Color(0.9, 0.92, 0.95) * (0.86 + 0.3 * lum)
					a.set_pixel(x, y, px.lerp(sc, 0.8))
			vars.append([a, v[1]])
		snow_tiles[n] = vars

func set_winter(on: bool) -> void:
	if def.get("greenhouse", false) or winter == on:
		return
	winter = on
	refresh_all()

static func _meadow(c: Color) -> void:
	if meadow_for == c and not meadow_tiles.is_empty():
		return
	meadow_for = c
	meadow_tiles = []
	for v in tiles["meadow"]:
		var a: Image = v[0].duplicate()
		for y in range(a.get_height()):
			for x in range(a.get_width()):
				var p := a.get_pixel(x, y)
				a.set_pixel(x, y, Color(p.r * c.r, p.g * c.g, p.b * c.b))
		meadow_tiles.append([a, v[1]])

func _mipped(im: Image) -> Image:
	var d: Image = im.duplicate()
	d.generate_mipmaps()
	return d

func _upload() -> void:
	tex.update(_mipped(img))
	ntex.update(_mipped(nimg))

func refresh_all() -> void:
	_meadow(meadow)
	for i in range(cw * ch):
		_draw_cell(i)
	_upload()
	crops_dirty = true
	var glass: bool = def.get("greenhouse", false)
	sign_node.visible = not is_owned() and not glass
	# the greenhouse beds only exist once it's been built
	visible = is_owned() or not glass

func mark(i: int) -> void:
	_draw_cell(i)
	tex_dirty = true
	crops_dirty = true

func _hash(a: int, b: int) -> float:
	var s := sin(a * 127.1 + b * 311.7) * 43758.5453
	return s - floor(s)

func _draw_cell(i: int) -> void:
	var c: Dictionary = cells()[i]
	var cx := (i % cw) * PX
	var cz := (i / cw) * PX
	var s := int(c["s"])
	var v := int(_hash(i, 3) * 4.0) % 4
	var pair: Array
	match s:
		0:
			pair = meadow_tiles[v]
		1:
			pair = tiles["plowed"][v]
		2:
			pair = tiles["wet"][v] if c["w"] else tiles["planted"][v]
		_:
			pair = tiles["stubble"][v]
	if winter and s != 0:
		_snowy()
		var nm := "plowed" if s == 1 else ("stubble" if s >= 3 else ("wet" if c["w"] else "planted"))
		pair = snow_tiles[nm][v]
	var r := Rect2i(0, 0, PX, PX)
	img.blit_rect(pair[0], r, Vector2i(cx, cz))
	nimg.blit_rect(pair[1], r, Vector2i(cx, cz))
	if G.fert_of(c) != "" and s == 2:
		for k in range(10):
			var px := cx + int(_hash(k + 3, i) * (PX - 2))
			var pz := cz + int(_hash(i, k + 9) * (PX - 2))
			img.fill_rect(Rect2i(px, pz, 2, 2), Color("d8d2c4"))

func _process(_dt: float) -> void:
	if tex_dirty:
		_upload()
		tex_dirty = false
	if crops_dirty:
		crops_dirty = false
		_rebuild_crops()

func _rebuild_crops() -> void:
	var counts := {}
	for k in G.CROP_ORDER:
		counts[k] = [0, 0, 0]
	var winks := 0
	var arr := cells()
	for i in range(arr.size()):
		var c: Dictionary = arr[i]
		if int(c["s"]) != 2:
			continue
		var k: String = c["c"]
		var cd: Dictionary = G.CROPS[k]
		var nx := int(cd["nx"])
		var nz := int(cd["nz"])
		var gr := clampf(float(c["g"]) / float(cd["days"]), 0.0, 1.0)
		var ripe := G.is_ripe(c)
		var stg := 0 if gr < SPROUT else (2 if ripe else 1)
		# seedlings swell a little, half-grown plants shoot up, ripe ones stand full size
		var s: float = [0.8 + 0.9 * gr / SPROUT, 0.45 + 0.5 * (gr - SPROUT) / (1.0 - SPROUT), 1.0][stg]
		var col := tint(k, gr, ripe, c["d"])
		if c["d"]:
			s *= 0.75
		var cc := cell_center(i)
		var mm: MultiMesh = mmi[k][stg].multimesh
		if ripe and not c["d"]:
			var wp := cc + Vector3((_hash(i, 71) - 0.5) * 1.8, float(TOPS.get(k, 0.8)) + _hash(73, i) * 0.25, (_hash(i, 79) - 0.5) * 1.8)
			twinkles.multimesh.set_instance_transform(winks, Transform3D(Basis.IDENTITY, wp))
			twinkles.multimesh.set_instance_color(winks, Color(_hash(i, 83), 0, 0))
			winks += 1
		for a in range(nx):
			for b in range(nz):
				var j := counts[k][stg] as int
				var jx := (_hash(i, a * 7 + b) - 0.5) * 0.35
				var jz := (_hash(a * 3 + b, i) - 0.5) * 0.35
				var pos := cc + Vector3((a + 0.5) / nx * G.CELL - G.CELL / 2.0 + jx, 0.03, (b + 0.5) / nz * G.CELL - G.CELL / 2.0 + jz)
				var rot := _hash(i + a, b + 11) * TAU
				if k == "sunflower":
					rot = (_hash(i + a, b + 11) - 0.5) * 0.6
				var sv := s * (0.9 + _hash(b, i + a) * 0.2)
				var bas := Basis(Vector3.UP, rot) * Basis.from_scale(Vector3(sv, sv, sv))
				if c["d"]:
					bas = bas * Basis(Vector3.RIGHT, 0.35)
				mm.set_instance_transform(j, Transform3D(bas, pos))
				mm.set_instance_color(j, col)
				counts[k][stg] = j + 1
	for k in G.CROP_ORDER:
		for stg in range(3):
			mmi[k][stg].multimesh.visible_instance_count = counts[k][stg]
			mmi[k][stg].visible = counts[k][stg] > 0
	twinkles.multimesh.visible_instance_count = winks
	twinkles.visible = winks > 0
	_rebuild_grass()

static func tint(k: String, gr: float, ripe: bool, dead: bool) -> Color:
	if dead:
		return Color(0.55, 0.42, 0.3)
	match k:
		"wheat":
			if ripe:
				return Color(1.2, 0.72, 0.26)
			return Color(0.26, 0.56, 0.14).lerp(Color(0.48, 0.66, 0.2), gr)
	return Color(1, 1, 1)

## Apply an action to a cell. Returns a status string ("" = nothing happened).
func act(i: int, action: String) -> String:
	if not is_owned():
		return "unowned"
	var c: Dictionary = cells()[i]
	var s := int(c["s"])
	match action:
		"plow":
			if s == 0 or s == 3 or (s == 2 and c["d"]):
				c.merge(G.blank_cell(), true)
				c["s"] = 1
				mark(i)
				return "ok"
		"seed":
			if s == 1:
				var k := G.sel_seed
				if not G.crop_unlocked(k):
					return "locked"
				if not G.in_season(k) and not def.get("greenhouse", false):
					return "season"
				if int(G.seeds[k]) <= 0:
					return "noseed"
				G.seeds[k] = int(G.seeds[k]) - 1
				c["s"] = 2
				c["c"] = k
				c["g"] = 0.0
				c["d"] = false
				c["f"] = ""
				c["w"] = G.weather == "rain" and not def.get("greenhouse", false)
				mark(i)
				return "ok"
		"water":
			if s == 2 and not c["w"] and not c["d"]:
				c["w"] = true
				mark(i)
				return "ok"
		"fert":
			if s == 2 and G.fert_of(c) == "" and not c["d"]:
				var fk := G.sel_fert
				if not G.fert_unlocked(fk) or int(G.ferts.get(fk, 0)) <= 0:
					return "nofert"
				G.ferts[fk] = int(G.ferts[fk]) - 1
				c["f"] = fk
				mark(i)
				return "ok"
		"harvest":
			if G.is_ripe(c):
				return "ripe"
	return ""

func take_harvest(i: int) -> Array:
	var c: Dictionary = cells()[i]
	var k: String = c["c"]
	var n := int(round((int(G.CROPS[k]["yield"]) + G.fert_bonus(c)) * G.yield_mult()))
	if G.has_skill("seed_saver") and randf() < 0.3:
		G.seeds[k] = int(G.seeds.get(k, 0)) + 1
	c.merge(G.blank_cell(), true)
	c["s"] = 3
	mark(i)
	return [k, n]
