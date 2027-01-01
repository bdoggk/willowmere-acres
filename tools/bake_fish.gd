extends SceneTree
## Photographs every fish model for the fish book: icons/fish/NAME.png
##   godot --path . -s tools/bake_fish.gd

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await process_frame
	var g: Node = root.get_node("G")
	var sv := SubViewport.new()
	sv.size = Vector2i(768, 384)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("fff3e2")
	env.ambient_light_energy = 0.62
	we.environment = env
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	sun.light_energy = 0.75
	sv.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 0.62
	cam.position = Vector3(-0.02, 0, 4)
	sv.add_child(cam)
	DirAccess.make_dir_recursive_absolute("res://icons/fish")
	for k in g.FISHES:
		if OS.get_environment("SEA") != "" and not g.FISHES[k].get("sea", false):
			continue
		var f: Node3D = load("res://scripts/fishes.gd").model(k)
		cam.size = maxf(maxf(0.62, 1.12 * float(g.FISHES[k]["look"]["h"]) + 0.13), 0.55 * float(g.FISHES[k]["look"]["long"]) + 0.02)
		f.rotation = Vector3(0.12, -0.12, 0)
		sv.add_child(f)
		for i in range(5):
			await process_frame
		var img := sv.get_texture().get_image()
		img.resize(384, 192, Image.INTERPOLATE_LANCZOS)
		img.save_png("res://icons/fish/%s.png" % k)
		f.queue_free()
		await process_frame
	quit()
