extends SceneTree
## A quick photo studio for models, much faster than the whole game.
##   godot --path . -s tools/studio.gd --resolution 1200x700 -- OUT.png who[,who...] [dist] [yaw] [look_y] [pose] [spacing]
## who: a name from data/folk.json, or an animal. pose: idle, walk, talk, blink.

func _initialize() -> void:
	_run()

func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var who: PackedStringArray = a[1].split(",")
	var dist := float(a[2]) if a.size() > 2 else 5.0
	var yaw := float(a[3]) if a.size() > 3 else 0.0
	var ly := float(a[4]) if a.size() > 4 else 0.95
	var pose: String = a[5] if a.size() > 5 else "idle"
	var gap := float(a[6]) if a.size() > 6 else 1.0
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("5fa3dd")
	sm.sky_horizon_color = Color("d8e8ef")
	sm.ground_horizon_color = Color("b7cf9a")
	sm.ground_bottom_color = Color("7fa05a")
	env.sky = Sky.new()
	env.sky.sky_material = sm
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	Look.grade(env)
	env.ssao_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, 0.6, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.shadow_blur = 1.6
	sun.directional_shadow_max_distance = 14.0
	root.add_child(sun)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	fl.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("9cc46a")
	gm.roughness = 1.0
	fl.material_override = gm
	root.add_child(fl)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(who.size()):
		var h := Node3D.new()
		root.add_child(h)
		h.position.x = (i - (who.size() - 1) * 0.5) * gap
		h.rotation.y = yaw
		if Folk.looks().has(who[i]):
			var p := Folk.make(h, who[i])
			for k in range(20):
				Folk.animate(p, 0.05, 0.9 + i * 0.8, pose == "walk")
			var f: ShaderMaterial = p["face"]
			f.set_shader_parameter("blink", 1.0 if pose == "blink" else 0.0)
			f.set_shader_parameter("talk", 0.8 if pose == "talk" else 0.0)
			f.set_shader_parameter("gaze", Vector2.ZERO)
		else:
			match who[i]:
				"dog": B.dog(h)
				"chicken": B.chicken(h, rng)
				"cow": B.cow(h, rng)
				"pig": B.pig(h, rng)
				"sheep": B.sheep(h, rng)
				"tractor":
					var tr := CharacterBody3D.new()
					tr.set_script(load("res://scripts/tractor.gd"))
					h.add_child(tr)
					if pose != "idle":
						tr.set_imp(pose)
				"duck", "rabbit": Folk.beast(h, who[i], i)
				_:
					# a crop, in its ripe colours
					var cm := MultiMesh.new()
					cm.transform_format = MultiMesh.TRANSFORM_3D
					cm.use_colors = true
					cm.mesh = Crops.mesh(who[i])
					cm.instance_count = 1
					cm.set_instance_transform(0, Transform3D.IDENTITY)
					cm.set_instance_color(0, load("res://scripts/field.gd").tint(who[i], 1.0, true, false))
					var ci := MultiMeshInstance3D.new()
					ci.multimesh = cm
					ci.material_override = B.plant_mat(0.02)
					h.add_child(ci)
					print("res: %s %d triangles" % [who[i], cm.mesh.surface_get_array_index_len(0) / 3])
	var cam := Camera3D.new()
	cam.fov = 30.0
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0, ly + dist * 0.10, dist), Vector3(0, ly, 0))
	for i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(a[0])
	quit()
