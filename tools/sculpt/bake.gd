extends SceneTree
## Turns sculpted .bin files into compressed scenes the game loads.
##   godot --headless --path . -s tools/sculpt/bake.gd -- BIN_DIR [name ...]
## Each mesh also gets lighter versions for when it is far away.

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dir: String = args[0]
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".bin") and (args.size() < 2 or f.get_basename() in args):
			_bake(dir.path_join(f), f.get_basename())
	quit()

func _bake(path: String, name: String) -> void:
	var fa := FileAccess.open(path, FileAccess.READ)
	var hn := fa.get_32()
	var parts: Array = JSON.parse_string(fa.get_buffer(hn).get_string_from_utf8())
	var base := fa.get_position()
	# pieces of the same node and material become one mesh
	var groups := {}
	for p in parts:
		var nv := int(p["nv"])
		var nt := int(p["nt"])
		fa.seek(base + int(p["at"]))
		var v := fa.get_buffer(nv * 12).to_float32_array()
		var n := fa.get_buffer(nv * 12).to_float32_array()
		var c := fa.get_buffer(nv * 16).to_float32_array()
		var t := fa.get_buffer(nt * 12).to_int32_array()
		var key := "%s|%s" % [p["node"], p["slot"]]
		if not groups.has(key):
			groups[key] = {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "t": PackedInt32Array(), "piv": Vector3(p["piv"][0], p["piv"][1], p["piv"][2])}
		var g: Dictionary = groups[key]
		var vs := PackedVector3Array()
		var ns := PackedVector3Array()
		var cs := PackedColorArray()
		for i in range(nv):
			vs.append(Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2]))
			ns.append(Vector3(n[i * 3], n[i * 3 + 1], n[i * 3 + 2]))
			cs.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], 1.0))
		var off: int = g["v"].size()
		g["v"].append_array(vs)
		g["n"].append_array(ns)
		g["c"].append_array(cs)
		for i in t:
			g["t"].append(i + off)
	var root := Node3D.new()
	root.name = name
	var total := 0
	for key in groups:
		var g: Dictionary = groups[key]
		var node_name: String = key.split("|")[0]
		var node := root.get_node_or_null(node_name)
		if node == null:
			node = Node3D.new()
			node.name = node_name
			node.position = g["piv"]
			root.add_child(node)
			node.owner = root
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = g["v"]
		arr[Mesh.ARRAY_NORMAL] = g["n"]
		arr[Mesh.ARRAY_COLOR] = g["c"]
		arr[Mesh.ARRAY_INDEX] = g["t"]
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(45.0, 60.0, [])
		var mi := MeshInstance3D.new()
		mi.name = key.split("|")[1]
		mi.mesh = im.get_mesh()
		node.add_child(mi)
		mi.owner = root
		total += (g["t"] as PackedInt32Array).size() / 3
	var ps := PackedScene.new()
	ps.pack(root)
	var out := "res://models/%s.scn" % name
	ResourceSaver.save(ps, out, ResourceSaver.FLAG_COMPRESS)
	print("%-10s %6d triangles, %d meshes, %d KB" % [name, total, groups.size(), FileAccess.get_file_as_bytes(out).size() / 1024])
	root.free()
