class_name Lean
extends Node
## Keeps the drawing light on phones and handhelds, without changing how things look up close:
##  - the big scatterings (trees, grass, flowers) are split into patches, so what's behind you isn't drawn
##  - far-off things use simpler shapes, and specks too small to see aren't drawn at all
##  - tiny things cast no shadow
##  - if the frame rate dips, the 3D picture gets a touch softer until it's steady again
## None of this runs on a computer (start with --phone to try it there).

const PATCH := [30.0, 48.0]   # metres across: crowded scatterings, sparse ones
const BUDGET := 2500          # microseconds a frame spent on tidying new things while you play
const TITLE_BUDGET := 12000   # and behind the title screen
const SHARP := [0.7, 0.85, 1.0, 1.0]   # how finely the 3D picture is drawn at each quality

static var patches := {}      # a scattering -> {"chunk": which patch each one is in, "slot": where in it, "mms": the patches}
static var simple := {}       # mesh -> the same mesh with simpler shapes for further away

var queue: Array = []
var sharp := 1.0              # now
var top := 1.0                # as good as this quality gets
var t_sum := 0.0
var t_n := 0
var slow := 0
var steady := 0
var before := 0.0             # frame time before the last step down
var rest := 0.0

static func wanted() -> bool:
	return OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args()

func start() -> void:
	name = "Lean"
	get_tree().node_added.connect(_added)
	# the big scatterings first, straight away; then the rest, biggest first, a few each frame
	var rest_ := []
	for g in get_parent().find_children("*", "GeometryInstance3D", true, false):
		if g is MultiMeshInstance3D:
			_tidy(g)
		elif g is MeshInstance3D and (g as MeshInstance3D).mesh is ArrayMesh:
			var am := (g as MeshInstance3D).mesh as ArrayMesh
			rest_.append([am.surface_get_array_len(0) if am.get_surface_count() > 0 else 0, g])
		else:
			rest_.append([0, g])
	rest_.sort_custom(func(a, b): return a[0] < b[0])
	for q in rest_:
		queue.append(q[1])

func _added(n: Node) -> void:
	if n is GeometryInstance3D:
		queue.append(n)

func _process(delta: float) -> void:
	var t0 := Time.get_ticks_usec()
	var spend := TITLE_BUDGET if not get_parent().started else BUDGET
	while not queue.is_empty() and Time.get_ticks_usec() - t0 < spend:
		var g: Variant = queue.pop_back()
		if is_instance_valid(g) and (g as Node).is_inside_tree():
			_tidy(g)
	_pace(delta)

# ------------------------------------------------------------------ one thing at a time
func _tidy(g: GeometryInstance3D) -> void:
	if g.has_meta("lean"):
		return
	g.set_meta("lean", true)
	if g is MultiMeshInstance3D:
		var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
		if mm != null and mm.mesh != null:
			mm.mesh = simpler(mm.mesh)
			if mm.instance_count >= 40 and not patches.has(mm) and g.has_meta("patchy"):
				_split(g as MultiMeshInstance3D)
		return
	if not (g is MeshInstance3D) or (g as MeshInstance3D).mesh == null:
		return
	var mi := g as MeshInstance3D
	var s := mi.global_basis.get_scale().abs()
	var r := (mi.mesh.get_aabb().size * s).length() * 0.5
	mi.mesh = simpler(mi.mesh)
	if mi.visibility_range_end == 0.0 and r < 0.6:
		mi.visibility_range_end = clampf(r * 260.0, 16.0, 160.0)
	if r < 0.22 and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The same mesh, with simpler versions inside for the engine to pick from as it gets smaller on screen.
static func simpler(mesh: Mesh) -> Mesh:
	if not (mesh is ArrayMesh):
		return mesh
	if simple.has(mesh):
		return simple[mesh]
	var am := mesh as ArrayMesh
	var tris := 0
	for s in range(am.get_surface_count()):
		if am.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			tris = -999999
			break
		tris += (am.surface_get_array_index_len(s) if am.surface_get_array_index_len(s) > 0 else am.surface_get_array_len(s)) / 3
	if tris < 250 or am.get_blend_shape_count() > 0:
		simple[mesh] = mesh
		return mesh
	var im := ImporterMesh.new()
	for s in range(am.get_surface_count()):
		var arr := am.surface_get_arrays(s)
		if arr[Mesh.ARRAY_INDEX] == null:
			# shared corners first: it's less to draw even close up
			var st := SurfaceTool.new()
			st.create_from(am, s)
			st.index()
			arr = st.commit_to_arrays()
		var keep: int = am.surface_get_format(s) & ~((1 << Mesh.ARRAY_MAX) - 1) & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, am.surface_get_material(s), am.surface_get_name(s), keep)
	im.generate_lods(60.0, 25.0, [])
	var out := im.get_mesh()
	out.custom_aabb = am.custom_aabb
	simple[mesh] = out
	simple[out] = out
	return out

# ------------------------------------------------------------------ patches
func _split(mi: MultiMeshInstance3D) -> void:
	var mm := mi.multimesh
	var size: float = PATCH[0 if mm.instance_count > 1500 else 1]
	var r := mm.mesh.get_aabb().size.length() * 0.5
	var by := {}
	for i in range(mm.instance_count):
		var o := mm.get_instance_transform(i).origin
		var k := Vector2i(floori(o.x / size), floori(o.z / size))
		if not by.has(k):
			by[k] = PackedInt32Array()
		by[k].append(i)
	if by.size() < 2:
		return
	var chunk := PackedInt32Array()
	var slot := PackedInt32Array()
	chunk.resize(mm.instance_count)
	slot.resize(mm.instance_count)
	var mms := []
	for k in by:
		var ids: PackedInt32Array = by[k]
		var part := MultiMesh.new()
		part.transform_format = MultiMesh.TRANSFORM_3D
		part.use_colors = mm.use_colors
		part.use_custom_data = mm.use_custom_data
		part.mesh = mm.mesh
		part.instance_count = ids.size()
		for j in range(ids.size()):
			chunk[ids[j]] = mms.size()
			slot[ids[j]] = j
			part.set_instance_transform(j, mm.get_instance_transform(ids[j]))
			if mm.use_colors:
				part.set_instance_color(j, mm.get_instance_color(ids[j]))
			if mm.use_custom_data:
				part.set_instance_custom_data(j, mm.get_instance_custom_data(ids[j]))
		var p := MultiMeshInstance3D.new()
		p.set_meta("lean", true)
		p.multimesh = part
		p.material_override = mi.material_override
		p.cast_shadow = mi.cast_shadow
		p.gi_mode = mi.gi_mode
		if mi.has_meta("fades"):
			p.visibility_range_end = float(mi.get_meta("fades")) + size * 0.75
		elif r < 1.6:
			p.visibility_range_end = clampf(r * 260.0, 50.0, 260.0) + size * 0.75
		mi.add_child(p)
		mms.append(part)
	patches[mm] = {"chunk": chunk, "slot": slot, "mms": mms}
	mi.layers = 0        # the patches are drawn in its place; hiding it still hides them
	if mm.visible_instance_count >= 0:
		show_share(mm, mm.visible_instance_count)

## Use these to change a plant that may have been split into patches.
static func move(mm: MultiMesh, i: int, t: Transform3D) -> void:
	mm.set_instance_transform(i, t)
	if patches.has(mm):
		var p: Dictionary = patches[mm]
		(p["mms"][p["chunk"][i]] as MultiMesh).set_instance_transform(p["slot"][i], t)

static func paint(mm: MultiMesh, i: int, c: Color) -> void:
	mm.set_instance_color(i, c)
	if patches.has(mm):
		var p: Dictionary = patches[mm]
		(p["mms"][p["chunk"][i]] as MultiMesh).set_instance_color(p["slot"][i], c)

## Draws only some of them (thinner grass), evenly all over.
static func show_share(mm: MultiMesh, n: int) -> void:
	mm.visible_instance_count = n
	if patches.has(mm):
		var k := 1.0 if n < 0 else float(n) / maxf(1.0, mm.instance_count)
		for p in patches[mm]["mms"]:
			p.visible_instance_count = ceili(p.instance_count * k)

# ------------------------------------------------------------------ a steady pace
func quality(q: int) -> void:
	top = SHARP[q]
	sharp = top
	slow = 0
	steady = 0
	rest = 4.0
	get_viewport().scaling_3d_scale = sharp
	get_viewport().mesh_lod_threshold = [3.0, 2.0, 1.5, 1.0][q]

## Every couple of seconds: too slow twice running, and it draws a little softer; quick for a good
## while, and it tries a little sharper. If softer didn't help, the picture wasn't what was slow.
func _pace(delta: float) -> void:
	if not G.steady or delta > 0.25:
		return
	rest = maxf(0.0, rest - delta)
	t_sum += delta
	t_n += 1
	if t_sum < 2.0:
		return
	var avg := t_sum / t_n
	t_sum = 0.0
	t_n = 0
	if rest > 0.0:
		return
	var goal := 1.0 / float(G.fps if G.fps > 0 else 60)
	if avg > goal * 1.12:
		steady = 0
		slow += 1
		if slow >= 2 and sharp > 0.56:
			if before > 0.0 and avg > before * 0.96:
				before = 0.0
				rest = 60.0
				_set_sharp(minf(top, sharp + 0.1))
			else:
				before = avg
				_set_sharp(maxf(0.55, sharp - 0.1))
			slow = 0
	else:
		slow = 0
		before = 0.0
		steady += 1
		if steady >= 20 and sharp < top:
			steady = 0
			_set_sharp(minf(top, sharp + 0.05))

func _set_sharp(k: float) -> void:
	sharp = k
	get_viewport().scaling_3d_scale = k
