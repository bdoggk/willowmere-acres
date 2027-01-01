extends Node
## Renders preview screenshots. Run with: godot --path . -- --shots=<dir>

var m: Node
var out := ""

func _ready() -> void:
	m = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out = a.substr(8)
		if a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
		if a == "--draft":
			# quick pictures for checking menus: the 3D view is drawn small, the menus full size
			get_viewport().scaling_3d_scale = 0.3
		if a == "--pad":
			# controller mode, as on a handheld: button names and a selected menu button
			m._set_pad.call_deferred(true)
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

var only: Array = []

func _shot(name: String) -> void:
	if not only.is_empty() and not (name in only):
		return
	# let the world settle without drawing, then draw a few frames for the picture
	RenderingServer.render_loop_enabled = false
	await _frames(13)
	RenderingServer.render_loop_enabled = true
	await _frames(12)   # enough for the sky's light to catch up
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(name + ".png"))
	print("saved ", name)
	RenderingServer.render_loop_enabled = false

const MARKET_VIEW := Vector3(28, 0, -19)

## A first-person view from pos, looking along yaw/pitch, holding tool.
func _fp(name: String, pos: Vector3, yaw: float, pitch: float, tool: int) -> void:
	if not only.is_empty() and not (name in only):
		return
	m.player.global_position = pos
	m.yaw = yaw
	m.pitch = pitch
	m.tool = tool if tool < 5 else 0   # the axe is only ever borrowed while chopping
	m.player.set_tool_look(tool)
	await _shot(name)

func _grow_field(id: String, crop: String, g: float) -> void:
	G.owned[id] = true
	for c in G.cells[id]:
		c["s"] = 2
		c["c"] = crop
		c["g"] = g
		c["w"] = true

func _run() -> void:
	RenderingServer.render_loop_enabled = false
	await _frames(30)
	await _shot("title")
	if only.is_empty() or "title_settings" in only:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_ESCAPE
		ev.pressed = true
		Input.parse_input_event(ev)
		await _frames(5)
		m.hud.cur_tab = "Graphics"
		m.hud.refresh()
		await _shot("title_settings")
		m.hud.close_modal()
	m.start_game(false)
	m.hud.close_modal()
	_grow_field("A", "wheat", 3.0)
	_grow_field("B", "corn", 3.5)
	_grow_field("C", "sunflower", 6.0)
	for i in range(30):
		G.cells["B"][i]["c"] = "potato"
		G.cells["B"][i]["g"] = 4.0
	for i in range(60, 120):
		G.cells["A"][i]["s"] = 1
	G.decor = {"flowers": true, "lanterns": true, "bench": true, "birdbath": true, "fence": true, "swing": true}
	G.chickens = 4
	G.cows = 3
	G.world_changed.emit()
	m._apply_all()
	G.time = 9 * 60
	m.player.global_position = Vector3(3, 0, -21)
	m.player.face = 2.4
	m.yaw = 0.35
	m.pitch = 0.3
	m.dist = 13.0
	await _shot("farmhouse")
	# first person views
	await _fp("fp_field", Vector3(-22, 0, 2), PI / 2, 0.55, 1)
	await _fp("fp_yard", Vector3(10, 0, -12), 0.25, 0.05, 2)
	await _fp("fp_market", MARKET_VIEW, 0.0, 0.08, 0)
	await _fp("fp_pond", Vector3(70, 0, 40), PI, 0.3, 3)
	await _pond_shots()
	await _tour_shots()
	await _visit_shots()
	await _party_shots()
	await _fp("fp_board", Vector3(23.4, 0, -22.4), 0.26, 0.12, 0)
	if only.is_empty() or "orders_menu" in only:
		m.hud.open("orders")
		await _shot("orders_menu")
		m.hud.close_modal()
	if _want(["fp_mailbox", "mail_menu"]):
		G.day = 2
		G.mail = []
		G.post_letter("welcome", G.LETTERS["welcome"])
		G.post_letter("thanks_chef", G.LETTERS["thanks"]["chef"])
		G.time = 10 * 60
		await _fp_at("fp_mailbox", m.MAILBOX + Vector3(1.6, 0, 2.2), m.MAILBOX + Vector3(0, 1.2, 0))
		if only.is_empty() or "mail_menu" in only:
			m.hud.open("mail")
			await _shot("mail_menu")
			m.hud.close_modal()
	if _want(["fp_signpost", "fp_lamps_dusk", "fp_scarecrow", "fp_powerline", "fp_barn", "fp_valley", "fp_chapel", "fp_midnight"]):
		G.time = 10 * 60
		await _fp_at("fp_powerline", Vector3(3.0, 0, -45.0), Vector3(-6.0, 4.0, -80.0))
		await _fp_at("fp_barn", Vector3(-30.0, 0, -22.0), m.BARN + Vector3(0, 5.0, 0))
		await _fp_at("fp_valley", Vector3(92.0, 0, -45.0), Vector3(150.0, 8.0, -60.0))
		await _fp_at("fp_chapel", Vector3(75.0, 0, -95.0), Vector3(120.0, 12.0, -170.0))
		await _fp_at("fp_signpost", m.props.SIGN_AT + Vector3(2.6, 0, 3.2), m.props.SIGN_AT + Vector3(0, 2.0, 0))
		await _fp_at("fp_scarecrow", Vector3(-21.0, 0, 23.5), Vector3(-24.6, 1.5, 19.6))
		G.time = 19 * 60 + 50
		await _fp_at("fp_lamps_dusk", Vector3(-12, 0, -17), Vector3(-40, 2.0, -17))
		G.time = 23 * 60
		await _fp_at("fp_midnight", Vector3(3, 0, -8), Vector3(-6, 3.0, -36))
	if _want(["fp_fair", "fair_menu", "fp_fair_night"]):
		G.day = 21
		G.weather = "sun"
		G.time = 11 * 60
		for k in ["wheat", "potato", "corn", "pumpkin", "egg", "milk", "honey"]:
			G.inv[k] = maxi(int(G.inv.get(k, 0)), 2)
		m._apply_all()
		await _fp_at("fp_fair", m.fair.SPOT + Vector3(-2.5, 0, 6.5), m.fair.SPOT + Vector3(0.6, 1.2, 0))
		if only.is_empty() or "fair_menu" in only:
			m.hud.open("fair")
			await _shot("fair_menu")
			m.hud.close_modal()
		G.time = 19 * 60 + 40
		await _fp_at("fp_fair_night", m.fair.SPOT + Vector3(2.5, 0, 6.0), m.fair.SPOT + Vector3(0, 1.6, 0))
		G.day = 3
		m._apply_all()
	await _event_shots()
	await _farm_shots()
	await _furniture_shots()
	await _kitchen_shots()
	await _garden_shots()
	await _horse_shots()
	await _town_shots()
	await _far_shots()
	await _wild_shots()
	await _woodwork_shots()
	await _life_shots()
	for v in [["in_barn", "stable", Vector3(0.6, 0, 4.2), Vector3(0, 1.6, -4), 10], ["in_dairy", "stable", Vector3(-1.5, 0, 3.4), Vector3(6, 1.2, 0.6), 10], ["in_barn_night", "stable", Vector3(2.5, 0, 3.6), Vector3(-3.5, 1.3, -2.5), 21], ["in_coop", "henhouse", Vector3(0.3, 0, 2.9), Vector3(0.2, 1.0, -3.3), 10], ["in_perch", "henhouse", Vector3(1.8, 0, 1.6), Vector3(-3.6, 0.9, -1.2), 10]]:
		if _want([v[0]]):
			G.chickens = 8
			G.cows = 4
			G.eggs_wait = 9
			G.milk_wait = 7
			G.time = float(v[4]) * 60.0
			var rm: Room = m.get(v[1])
			m.enter_room(rm)
			await _frames(40)
			await _fp_at(v[0], rm.position + v[2], rm.position + v[3])
			m.leave_room()
	if _want(["fp_flock", "fp_pigs"]):
		G.pigs = 3
		G.sheep = 4
		m._sync_animals()
		G.time = 10 * 60
		await _frames(20)
		await _fp_at("fp_pigs", Vector3(m.PIG_PEN.position.x + 7.5, 0, m.PIG_PEN.position.y + 13.0), Vector3(m.PIG_PEN.position.x + 4.5, 1.2, m.PIG_PEN.position.y + 4.0))
		await _fp_at("fp_flock", Vector3(m.SHEEP_PEN.end.x - 8, 0, m.SHEEP_PEN.position.y + 17.0), Vector3(m.SHEEP_PEN.end.x - 6, 1.6, m.SHEEP_PEN.position.y + 4.5))
	for k in [0, 1, 2, 3, 4, 5]:
		if _want(["hand_%d" % k]):
			G.time = 10 * 60
			await _fp("hand_%d" % k, Vector3(0, 0, -8), PI, 0.05, k)
	if _want(["hand_third"]):
		G.third_person = true
		await _fp("hand_third", Vector3(0, 0, -8), PI * 0.5, 0.12, 3)
		G.third_person = false
	if _want(["fp_fishing"]):
		G.time = 10 * 60
		m.player.global_position = m.POND + Vector3(2, 0, m.POND_R + 0.6)
		m._start_fishing()
		await _frames(30)
		await _shot("fp_fishing")
		m.fishing = {}
		m.bobber.visible = false
	if _want(["fp_petting"]):
		G.time = 10 * 60
		m.player.global_position = Vector3(3, 0, -12)
		m.dog.global_position = Vector3(3.0, 0, -13.6)
		m.yaw = 0.0
		m.pitch = 0.2
		await _frames(20)
		m.dog.global_position = Vector3(2.9, 0, -13.5)
		m._pet_dog()
		await get_tree().create_timer(1.3).timeout
		await _shot("fp_petting")
	# the farmer's wardrobe
	var girl := {"hair": "braids", "hat": "flowers", "outfit": "dress", "main": "e59aa2", "hair_col": "c9562e", "lashes": "long"}
	var rider := {"hair": "waves", "hat": "western", "outfit": "flannel", "top": "d9584a", "skin": "8a5638", "hair_col": "2c211f"}
	var rainy := {"hair": "bob", "hat": "none", "outfit": "raincoat", "main": "f3cf7c", "accent": "d9584a", "glasses": "glasses"}
	var cosy := {"hair": "curls", "hat": "beanie", "outfit": "jumper", "top": "8fbfb0", "main": "3d5578", "beard": "beard"}
	for v in [["look_you", "You", {}], ["look_hair", "Hair", girl], ["look_hat", "Hat", rider], ["look_clothes", "Clothes", rainy]]:
		if _want([v[0]]):
			_wear(v[2])
			m.hud.open("look", v[1])
			await _frames(4)
			await get_tree().create_timer(0.6).timeout
			await _shot(v[0])
			m.hud.close_modal()
	if _want(["look_journal"]):
		_wear(rider)
		m.toggle_journal("character")
		await _frames(20)
		await _shot("look_journal")
		m.toggle_journal()
	for v in [["look_drive", girl], ["look_drive_b", rider]]:
		if _want([v[0]]):
			_wear(v[1])
			G.time = 10 * 60
			m.player.global_position = m.tractor.global_position + Vector3(2.5, 0, 0)
			m._enter_tractor()
			m.yaw = m.tractor.heading + PI + 0.7
			await _frames(20)
			var c := Camera3D.new()
			m.add_child(c)
			c.global_position = m.tractor.to_global(Vector3(3.4, 2.3, -1.2))
			c.look_at(m.tractor.to_global(Vector3(0, 1.75, -0.7)))
			c.current = true
			await _shot(v[0])
			c.queue_free()
			m.cam.current = true
			m._exit_tractor()
	for v in [["look_pet", girl], ["look_pet_b", cosy], ["look_walk", rainy], ["look_hand", rider], ["look_hand_b", cosy]]:
		if not _want([v[0]]):
			continue
		_wear(v[1])
		G.time = 10 * 60
		var hand: bool = String(v[0]).begins_with("look_hand")
		G.third_person = not hand
		m.player.set_first_person(hand)
		m.player.global_position = Vector3(3, 0, -12)
		m._pick_slot(3 if hand else 0)
		if String(v[0]).begins_with("look_pet"):
			m.dog.global_position = Vector3(3.0, 0, -13.1)
			await _frames(10)
			m.dog.global_position = Vector3(3.0, 0, -13.1)
			m._pet_dog()
			m.player.face = PI
			m.player.swing = 0.0
			var c := Camera3D.new()
			m.add_child(c)
			c.global_position = Vector3(5.6, 1.5, -13.4)
			c.look_at(Vector3(3.0, 0.75, -12.6))
			c.current = true
			await get_tree().create_timer(0.9).timeout
			await _shot(v[0])
			c.queue_free()
			m.cam.current = true
		else:
			m.yaw = 0.3
			m.pitch = 0.25
			await _frames(25)
			await _shot(v[0])
		G.third_person = false
		m.player.set_first_person(true)
	if _want(["look_mirror"]):
		m.enter_room(m.home)
		await _fp_at("look_mirror", m.home.position + Vector3(-3.3, 0, -0.1), m.home.position + Vector3(-5.6, 1.0, -0.35))
		m.leave_room()
	if _want(["fp_dock"]):
		G.time = 10 * 60
		await _fp_at("fp_dock", m.POND + Vector3(-m.POND_R - 2.5, 0, 3.5), m.POND + Vector3(-m.POND_R + 2.5, 0.3, -2.5))
	if _want(["fp_house"]):
		G.time = 10 * 60
		await _fp_at("fp_house", m.HOUSE + Vector3(4, 0, 15.5), m.HOUSE + Vector3(-0.5, 3.0, 4))
	for v in [["fp_autumn", 16, 15, "sun"], ["fp_winter", 23, 11, "snow"], ["fp_rain", 3, 14, "rain"], ["fp_sunset", 9, 18.4, "sun"]]:
		if _want([v[0]]):
			var day0: int = G.day
			G.day = v[1]
			G.weather = v[3]
			G.time = float(v[2]) * 60.0
			m._apply_all()
			await _frames(30)
			await _fp_at(v[0], Vector3(9, 0, -9), Vector3(-8, 2.4, -36))
			await _fp_at(v[0] + "_c", m.HOUSE + Vector3(-7.0, 0, 16.0), m.HOUSE + Vector3(-3.5, 1.9, 8.0))
			await _fp_at(v[0] + "_d", m.MARKET + Vector3(-9.5, 0, 8.5), m.MARKET + Vector3(-3.5, 1.2, 1.5))
			await _fp_at(v[0] + "_b", Vector3(20, 0, -14), Vector3(45, 4.0, -38))
			G.day = day0
			G.weather = "sun"
			m._apply_all()
	for k in ["soil", "seed", "water", "fert", "leaf", "chip"]:
		if _want(["burst_" + k]):
			G.time = 10 * 60
			m.player.global_position = Vector3(3, 0, -12)
			m.yaw = 0.0
			m.pitch = 0.5
			m.tool = ["leaf", "soil", "seed", "water", "fert", "chip"].find(k) % 5
			await _frames(14)
			m.sparks.burst(k, Vector3(2.6, 0, -14.4))
			if k == "leaf":
				m.sparks.burst("gold", Vector3(2.6, 0, -14.4))
			await get_tree().process_frame
			Engine.time_scale = 0.08   # slow motion, or slow machines miss it
			await get_tree().create_timer(0.12).timeout
			await _shot("burst_" + k)
			Engine.time_scale = 1.0
	if _want(["fp_crops", "fp_crops2", "fp_sprouts", "fp_young"]):
		G.time = 10 * 60
		for f in m.fields:
			f.visible = true
		for pass_n in [["fp_crops", 1.0], ["fp_young", 0.75], ["fp_sprouts", 0.12]]:
			for i in range(G.cells["A"].size()):
				var c: Dictionary = G.cells["A"][i]
				var k: String = G.CROP_ORDER[(i % 12) * 9 / 12] if i / 12 < 9 else "wheat"
				k = G.CROP_ORDER[int(i / 12) % 9]
				c["s"] = 2
				c["c"] = k
				c["d"] = false
				c["w"] = i % 12 > 5
				c["g"] = float(G.CROPS[k]["days"]) * float(pass_n[1])
			G.world_changed.emit()
			m._apply_all()
			await _frames(4)
			await _fp_at(pass_n[0], Vector3(-23.5, 0, 6), Vector3(-42, 0.0, 2))
			if pass_n[0] == "fp_crops":
				await _fp_at("fp_crops2", Vector3(-23.8, 0, 16), Vector3(-32, 0.4, 8))
	for v in [["npc_hello", 2, "sun", 0], ["npc_rain", 3, "rain", 1], ["npc_winter", 23, "snow", 4], ["npc_pair", 4, "sun", 2]]:
		if _want([v[0]]):
			G.day = v[1]
			G.weather = v[2]
			m._apply_all()
			var who: Dictionary = m.life.villagers[v[3]]
			G.time = float(who["t0"]) + m.life._path_len(who["path"]) / m.life.WALK + 8.0
			m.started = true
			m.player.global_position = Vector3(60, 0, 10)
			await _frames(4)
			G.time = float(who["t0"]) + m.life._path_len(who["path"]) / m.life.WALK + 8.0
			var at: Vector3 = who["path"][-1]
			m.player.global_position = at + Vector3(1.0, 0, 2.4)
			await _frames(3)
			Engine.time_scale = 0.35
			await _fp_at(v[0], at + Vector3(0.9, 0, 2.3), at + Vector3(0, 1.45, 0))
			Engine.time_scale = 1.0
	if _want(["wild_finds", "wild_birds", "wild_flutter"]):
		G.time = 10 * 60
		var o := Vector3(3, 0, -16)
		m.dog.set_process(false)
		m.dog.global_position = Vector3(40, 0, 40)
		var lf = m.life
		var made := []
		for k in ["mushroom", "blackberry", "holly", "branch"]:
			var h := Node3D.new()
			h.position = o + Vector3(-1.5 + made.size() * 1.0, 0, 0)
			m.add_child(h)
			lf._build_find(h, k)
			made.append(h)
		await _fp_at("wild_finds", o + Vector3(0, 0, 2.6), o + Vector3(0, 0.2, 0))
		for h in made:
			h.queue_free()
		for k in range(3):
			var b: Node3D = lf._bird_model(m, k)
			b.scale = Vector3.ONE * 1.3
			b.position = o + Vector3(-0.5 + k * 0.5, 0, 0.6)
			b.rotation.y = -0.5 + k * 0.5
		await _fp_at("wild_birds", o + Vector3(0, 0, 1.9), o + Vector3(0, 0.15, 0.6))
		lf.set_process(false)
		for k in range(7):
			var b: Node3D = lf.butterflies[k]["node"]
			b.visible = true
			b.position = o + Vector3(-0.75 + k * 0.25, 1.35 + 0.12 * (k % 2), 0.4)
			b.rotation = Vector3(0.9, 0.3 * (k % 3), 0)
			for w in lf.butterflies[k]["wings"]:
				(w[0] as Node3D).rotation.z = 0.35 * float(w[1])
		await _fp_at("wild_flutter", o + Vector3(0, 0, 1.6), o + Vector3(0, 1.4, 0.4))
		lf.set_process(true)
		m.dog.set_process(true)
	if _want(["fp_sale"]):
		for f in m.fields:
			if f.sign_node and float(f.def["price"]) > 0.0:
				f.sign_node.visible = true
				var o: Vector3 = f.sign_node.global_position
				await _fp_at("fp_sale", o + Vector3(0.6, 0, 3.6 if f.z0 > o.z + 9.0 else -3.4), o + Vector3(0, 1.1, 0))
				break
	if _want(["fp_rainbow", "fp_rainbow_b", "fp_stars"]):
		G.weather = "sun"
		G.rained = true
		G.time = 8 * 60 + 30
		m._apply_all()
		await _frames(4)
		var away: Vector3 = -m.sun.global_basis.z * Vector3(1, 0, 1)
		await _fp_at("fp_rainbow", Vector3(4, 0, -8), Vector3(4, 0, -8) + away.normalized() * 30.0 + Vector3(0, 9, 0))
		await _fp_at("fp_rainbow_b", m.POND + Vector3(-14, 0, 14), m.POND + Vector3(-14, 0, 14) + away.normalized() * 30.0 + Vector3(0, 8, 0))
		G.time = 23 * 60
		await _frames(4)
		var a0 := -0.9
		m._star_from = Vector3(sin(a0), 0.75, -cos(a0)).normalized()
		m._star_to = Vector3(sin(a0 + 0.45), 0.5, -cos(a0 + 0.45)).normalized()
		m._star_t = 100.0
		m._star_go = 0.72
		Engine.time_scale = 0.05
		await _fp_at("fp_stars", Vector3(3, 0, -8), Vector3(3 + sin(-0.6) * 20.0, 11.0, -8 - cos(-0.6) * 20.0))
		Engine.time_scale = 1.0
	if _want(["farm_cows", "farm_pigs", "farm_sheep", "farm_hens", "farm_nap", "farm_nap_b"]):
		G.day = 3
		G.weather = "sun"
		G.cows = 4
		G.pigs = 4
		G.sheep = 6
		G.chickens = 5
		G.time = 10 * 60
		m._apply_all()
		m._sync_animals()
		for g in [["farm_cows", m.cows, "cow", m.COW_PEN, 5.2], ["farm_pigs", m.pigs, "pig", m.PIG_PEN, 3.6], ["farm_sheep", m.flock, "sheep", m.SHEEP_PEN, 4.0], ["farm_hens", m.hens, "chicken", m.HEN_YARD, 2.7]]:
			var c2: Vector2 = g[3].get_center()
			var o := Vector3(c2.x, 0, c2.y + 2.0)
			for night in [false, true]:
				var nm: String = g[0] if not night else ("farm_nap" if g[2] == "sheep" else "farm_nap_b")
				if not _want([nm]) or night and not g[2] in ["sheep", "cow"]:
					continue
				G.time = 22 * 60 if night else 10 * 60
				var all: Array = g[1] + m.babies[g[2]]
				for k in range(all.size()):
					var sp: float = {"cow": 1.9, "pig": 1.2, "sheep": 1.35, "chicken": 0.7}[g[2]]
					all[k].position = o + Vector3((k % 4 - 1.5) * sp, 0, -(k / 4) * sp * 1.1 + (sp * 0.9 if k >= g[1].size() else 0.0))
					if k >= g[1].size():
						all[k].position = o + Vector3((k - g[1].size() - 0.6) * sp * 0.95, 0, sp * 0.95)
					all[k].wait = 60.0
					all[k].target = all[k].position
					all[k].rotation.y = 0.5 - 0.35 * (k % 4)
				if night:
					await _frames(60)
				await _fp_at(nm, o + Vector3(0.3, 0, float(g[4])), o + Vector3(0, 0.45, 0))
		G.time = 10 * 60
	for imp in ["plow", "seeder", "sprayer", "harvester"]:
		if _want(["work_" + imp]):
			G.time = 10 * 60
			G.weather = "sun"
			m.fields[0].sign_node.visible = false
			m.tractor.set_imp(imp)
			var o: Vector3 = m.fields[0].cell_center(m.fields[0].cw * 4 + 4)
			m.tractor.global_position = o + Vector3(-6, 0, 0)
			m.tractor.heading = PI / 2
			m.player.global_position = o
			m._enter_tractor()
			m.tractor.set_imp(imp)
			m.tractor.lowered = true
			G.third_person = true
			for k in range(50):
				m.tractor.drive(1.0, 0.0, 0.033)
				await _frames(1)
			m.set_process(false)
			var eye := Camera3D.new()
			eye.fov = 50.0
			m.add_child(eye)
			eye.make_current()
			for k in range(25):
				m.tractor.drive(1.0, 0.0, 0.033)
				m._tractor_work()
				eye.global_position = m.tractor.global_position + (Vector3(-7.5, 3.6, 5.5) if imp != "harvester" else Vector3(9.0, 3.6, 5.0))
				eye.look_at(m.tractor.global_position + Vector3(0, 1.1, 0))
				await _frames(1)
			await _shot("work_" + imp)
			m.tractor.speed = 0.0
			eye.queue_free()
			m.cam.make_current()
			m.set_process(true)
			G.third_person = false
			m._exit_tractor()
	if _want(["fp_silo"]):
		G.time = 10 * 60
		await _fp_at("fp_silo", m.SILO + Vector3(-3, 0, 17), m.SILO + Vector3(1.5, 5.5, 0))
	if _want(["fp_judging"]):
		G.day = 7
		G.time = 11 * 60
		m._on_world_changed()
		await _frames(20)
		await _fp_at("fp_judging", Vector3(18.6, 0, -24.4), Vector3(18.4, 1.6, -27.6))
	for v in [["in_room", Vector3(0.6, 0, 3.4), Vector3(-0.3, 1.35, -4), 10], ["in_bed", Vector3(-0.6, 0, 0.6), Vector3(-5.2, 1.1, -3.2), 10], ["in_kitchen", Vector3(0.9, 0, 0.6), Vector3(5.2, 1.2, -3.4), 10], ["in_nook", Vector3(-0.3, 0, -0.6), Vector3(-5.2, 1.2, 2.6), 10], ["in_door", Vector3(-0.4, 0, -2.0), Vector3(1.0, 1.2, 4), 10], ["in_night", Vector3(0.6, 0, 3.4), Vector3(-0.3, 1.35, -4), 21], ["in_third", Vector3(0.2, 0, 0.9), Vector3(-0.6, 1.0, -4), 10]]:
		if _want([v[0]]):
			G.time = float(v[3]) * 60.0
			m.enter_room(m.home)
			G.third_person = v[0] == "in_third"
			await _frames(40)
			await _fp_at(v[0], m.home.position + v[1], m.home.position + v[2])
			G.third_person = false
			m.leave_room()
	if only.is_empty() or "fp_tractor" in only:
		m.tractor.global_position = Vector3(-20, 0, 0)
		m.tractor.heading = -PI / 2
		m.tractor.rotation.y = m.tractor.heading
		m.player.global_position = Vector3(-18, 0, 2)
		m._enter_tractor()
		m.tractor.set_imp("plow")
		m.pitch = 0.15
		await _shot("fp_tractor")
		m.look_off = 2.4
		m.last_drag = Time.get_ticks_msec() / 1000.0 + 1000.0
		await _shot("fp_tractor_back")
		m.look_off = 0.0
		if only.is_empty() or "tractor_night" in only:
			var tsave: float = G.time
			G.time = 22 * 60
			await _frames(40)
			await _shot("tractor_night")
			G.time = tsave
		m.tractor.speed = 0
		m._exit_tractor()
	if only.is_empty() or "settings" in only or "settings_gfx" in only or "settings_audio" in only or "settings_game" in only:
		m.hud.open("menu", "Controls")
		await _shot("settings")
		m.hud.cur_tab = "Graphics"
		m.hud.refresh()
		await _shot("settings_gfx")
		m.hud.cur_tab = "Audio"
		m.hud.refresh()
		await _shot("settings_audio")
		m.save_now("auto")
		m.hud.cur_tab = "Game"
		m.hud.refresh()
		await _shot("settings_game")
		m.hud.close_modal()
	if only.is_empty() or "skills" in only or "character" in only or "seeds_tree" in only:
		G.xp = G.xp_for(5) + 40
		G.skills = ["green_thumb", "deep_roots", "rich_soil", "gentle_hands"]
		m.player.global_position = Vector3(6, 0, -18)
		m.player.face = 0.3
		m.toggle_journal("skills")
		m.hud.journal.select_skill("bountiful")
		await _shot("skills")
		G.skills.append_array(["seed_carrot", "seed_corn", "compost", "seed_tomato"])
		m.hud.journal.select_skill("seed_pumpkin")
		await _shot("seeds_tree")
		m.hud.journal.set_tab("skills")
		m.hud.journal.set_tab("character")
		await _shot("character")
		m.toggle_journal()
	if only.is_empty() or "journal_goals" in only:
		G.stats["harvested"] = 64
		G.stats["fish"] = 9
		G.stats["orders"] = 6
		G.stats["foraged"] = 11
		G.stats["wood"] = 24
		G.goals_done = ["first_harvest", "supplier"]
		m.toggle_journal("stats")
		await _shot("journal_goals")
		m.toggle_journal()
	if only.is_empty() or "wheel" in only:
		G.xp = G.xp_for(6)
		G.skills = ["seed_carrot", "seed_corn", "compost", "seed_tomato", "seed_pumpkin", "quickgrow", "seed_strawberry"]
		G.seeds["carrot"] = 24
		G.seeds["pumpkin"] = 8
		G.ferts["quickgrow"] = 12
		G.ferts["compost"] = 30
		m.player.global_position = Vector3(6, 0, -18)
		m.player.face = 0.3
		m.yaw = 0.35
		m.pitch = 0.3
		m.dist = 11.0
		m.open_wheel()
		m.hud.wheel.hover = 7
		m.hud.wheel.queue_redraw()
		await _shot("wheel")
		m._apply_wheel(m.hud.wheel.close_wheel())
		await _shot("in_hand")
	m.player.global_position = Vector3(-30, 0, -8)
	m.tractor.global_position = Vector3(-40, 0, 2)
	m.tractor.heading = 2.6
	m.tractor.rotation.y = 2.6
	m.tractor.set_imp("harvester")
	m._enter_tractor()
	m.tractor.lowered = true
	G.time = 16.5 * 60
	m.yaw = 0.9
	m.pitch = 0.28
	m.dist = 12.0
	m.last_drag = 1e9
	await _shot("tractor")
	m._exit_tractor()
	m.player.global_position = Vector3(28, 0, -22)
	m.player.face = PI
	m.yaw = 0.0
	m.pitch = 0.25
	m.dist = 9.0
	G.time = 11 * 60
	m.hud.open("market", "Sell")
	await _shot("market_menu")
	m.hud.open("market", "Buy")
	await _shot("market_buy")
	m.hud.close_modal()
	m.player.global_position = Vector3(-40, 0, -48)
	m.yaw = 0.9
	m.pitch = 0.35
	m.dist = 20.0
	G.time = 12 * 60
	await _shot("animals")
	if only.is_empty() or "tools" in only:
		# the farmer's hand holding each tool in turn
		G.time = 10 * 60
		m.yaw = 0.35
		m.pitch = 0.2
		for k in range(1, 6):
			m.player.set_tool_look(k)
			if not only.is_empty():
				only.append("hand_%d" % k)
			await _shot("hand_%d" % k)
	if only.is_empty() or "farmer_face" in only or "rosa_face" in only or "hens_close" in only:
		G.time = 10 * 60
		m.player.global_position = Vector3(4, 0, -16)
		m.player.face = 0.25
		m.yaw = 0.25
		m.pitch = 0.08
		m.dist = 2.6
		await _shot("farmer_face")
		m.player.global_position = Vector3(26.5, 0, -24.5)
		m.player.face = PI
		m.yaw = -0.15
		m.pitch = 0.1
		m.dist = 3.5
		await _shot("rosa_face")
		m.player.global_position = Vector3(-22, 0, -44.5)
		m.player.face = PI
		m.yaw = 0.3
		m.pitch = 0.35
		m.dist = 4.5
		await _shot("hens_close")
	if only.is_empty() or "pigs_sheep" in only or "pig_face" in only or "fp_sty" in only:
		G.pigs = 4
		G.sheep = 6
		G.world_changed.emit()
		m._apply_all()
		G.time = 10 * 60
		m.player.global_position = Vector3(-4, 0, -52)
		m.player.face = PI
		m.yaw = 0.12
		m.pitch = 0.42
		m.dist = 24.0
		await _frames(60)
		await _shot("pigs_sheep")
		m.player.global_position = Vector3(-14, 0, -58)
		m.yaw = -0.35
		m.pitch = 0.22
		m.dist = 8.0
		await _shot("pigs_close")
		if (only.is_empty() or "pig_face" in only) and not m.pigs.is_empty():
			var pg: Node3D = m.pigs[0]
			pg.set_process(false)
			var pp := Vector3(-14, 0, -58)
			var yw := -0.35
			m.player.global_position = pp
			m.yaw = yw
			m.pitch = 0.4
			pg.global_position = pp + Vector3(-sin(yw), 0, -cos(yw)) * 1.9 + Vector3(0.3, 0, 0)
			pg.rotation.y = yw + 0.5
			await _shot("pig_face")
			pg.set_process(true)
			if only.is_empty() or "dog_face" in only:
				m.dog.set_process(false)
				m.dog.global_position = pp + Vector3(-sin(yw), 0, -cos(yw)) * 1.6
				m.dog.rotation.y = yw + 0.6
				m.pitch = 0.45
				await _shot("dog_face")
				m.dog.set_process(true)
			if (only.is_empty() or "cow_face" in only) and not m.cows.is_empty():
				var cw: Node3D = m.cows[0]
				cw.set_process(false)
				cw.global_position = pp + Vector3(-sin(yw), 0, -cos(yw)) * 3.6 + Vector3(0.6, 0, 0)
				cw.rotation.y = yw + 0.7
				m.pitch = 0.12
				await _shot("cow_face")
				cw.set_process(true)
			await _fp("fp_sty", Vector3(-21, 0, -61), 0.3, 0.28, 0)
			m.player.global_position = pp
			m.yaw = yw
			if (only.is_empty() or "sheep_face" in only) and not m.flock.is_empty():
				var sh: Node3D = m.flock[0]
				sh.set_process(false)
				sh.global_position = pp + Vector3(-sin(yw), 0, -cos(yw)) * 2.2 + Vector3(0.3, 0, 0)
				sh.rotation.y = yw + 0.6
				m.pitch = 0.35
				await _shot("sheep_face")
				sh.set_process(true)
			m.player.global_position = Vector3(-14, 0, -58)
			m.yaw = -0.35
			m.pitch = 0.22
		m.player.global_position = Vector3(12, 0, -60)
		m.yaw = 0.25
		await _shot("sheep_close")
	if only.is_empty() or "fp_pump" in only:
		G.time = 10 * 60
		await _fp("fp_pump", Vector3(38.5, 0, -27.5), 0.15, 0.12, 0)
	if only.is_empty() or "fp_hayrack" in only:
		G.time = 10 * 60
		await _fp("fp_hayrack", Vector3(5.5, 0, -73.5), 0.3, 0.3, 0)
	if only.is_empty() or "fp_coop" in only:
		G.time = 10 * 60
		await _fp("fp_coop", Vector3(-19.5, 0, -32.5), 0.5, 0.12, 0)
		await _fp("fp_coop_back", Vector3(-17.5, 0, -48.5), 2.45, 0.15, 0)
	if only.is_empty() or "crops" in only:
		var bands := ["carrot", "tomato", "strawberry", "pumpkin", "lavender", "corn"]
		for i in range(G.cells["A"].size()):
			var c: Dictionary = G.cells["A"][i]
			var k: String = bands[(i % 12) / 2]
			c["s"] = 2
			c["c"] = k
			c["g"] = float(G.CROPS[k]["days"])
			c["w"] = true
			c["f"] = "golden" if i % 5 == 0 else ""
		G.world_changed.emit()
		m._apply_all()
		m.player.global_position = Vector3(-44, 0, 20)
		m.player.face = PI
		m.yaw = 0.0
		m.pitch = 0.38
		m.dist = 16.0
		await _shot("crops")
	if only.is_empty() or "tp_yard" in only or "tp_field" in only or "tp_market" in only or "tp_wall" in only:
		# third person on foot, set up the way a player would see it
		G.time = 10 * 60
		G.third_person = true
		for v in [["tp_yard", Vector3(6, 0, -4), 0.35, 0.24, 0, false], ["tp_field", Vector3(-44, 0, 19.5), 0.25, 0.42, 1, true],
				["tp_market", Vector3(27, 0, -18), 0.2, 0.2, 0, false], ["tp_wall", Vector3(-22, 0, -12), PI + 0.3, 0.2, 0, false]]:
			if not only.is_empty() and v[0] not in only:
				continue
			m._pick_slot(v[4])
			m.player.global_position = v[1]
			m.yaw = v[2]
			m.pitch = v[3]
			m.player.face = v[2] + PI + (0.9 if v[5] else 0.0)
			await _frames(25)
			if v[5]:
				await _frames(1)
			await _shot(v[0])
		G.third_person = false
	if only.is_empty() or "ground_close" in only or "trees" in only or "house_close" in only or "sunrise" in only or "sunset" in only or "sunrise_b" in only or "sunset_b" in only:
		G.time = 10 * 60
		m.player.global_position = Vector3(0, 0, -10)
		m.player.face = PI
		m.yaw = 0.15
		m.pitch = 0.12
		m.dist = 6.0
		await _shot("ground_close")
		m.player.global_position = Vector3(60, 0, 40)
		m.yaw = 0.8
		m.pitch = 0.18
		m.dist = 16.0
		await _frames(30)
		await _shot("trees")
		m.player.global_position = Vector3(6, 0, -12)
		m.yaw = 0.45
		m.pitch = 0.16
		m.dist = 9.0
		await _shot("house_close")
		m.player.global_position = Vector3(3, 0, -16)
		m.yaw = 0.35
		m.pitch = 0.2
		m.dist = 16.0
		G.time = 5.75 * 60
		await _frames(30)
		await _shot("sunrise")
		m.yaw = 0.35 + PI
		await _shot("sunrise_b")
		G.time = 18.2 * 60
		m.yaw = 0.35
		await _frames(30)
		await _shot("sunset")
		m.yaw = 0.35 + PI
		await _shot("sunset_b")
	G.time = 21.5 * 60
	m.player.global_position = Vector3(2, 0, -20)
	m.yaw = -0.3
	m.pitch = 0.25
	m.dist = 14.0
	await _shot("night")
	G.weather = "rain"
	G.time = 14 * 60
	m._apply_season()
	m.player.global_position = Vector3(10, 0, 20)
	m.yaw = 2.4
	await _shot("rain")
	G.day = 24
	G.weather = "snow"
	m._apply_all()
	G.time = 10 * 60
	m.player.global_position = Vector3(2, 0, -20)
	m.yaw = 0.4
	m.dist = 18.0
	await _shot("winter")
	get_tree().quit()

func _pond_shots() -> void:
	if _want(["pond_wide", "boat_third", "boat_first", "boat_fish", "catch_first", "catch_third"]):
		G.time = 10 * 60
		var third := G.third_person
		m.player.global_position = m.pond.ashore()
		m.pond.board()
		var c: Vector3 = m.POND
		m.pond.boat.position = c + Vector3(-2, 0.02, 1)
		m.pond.heading = 0.5
		m.pond.row(Vector2(0, 1), 0.4)
		G.third_person = true
		m.apply_gfx()
		m.yaw = 0.2
		m.pitch = 0.35
		m.dist = 7.0
		await _shot("boat_third")
		m.dist = 22.0
		m.pitch = 0.6
		await _shot("pond_wide")
		m.dist = 7.0
		G.third_person = false
		m.yaw = m.pond.heading - PI / 2
		m.pitch = 0.3
		await _shot("boat_first")
		m._start_fishing()
		await _frames(20)
		await _shot("boat_fish")
		m._stop_fishing()
		m.pond.show_catch("koi", 60.0)
		await _frames(40)
		await _shot("catch_first")
		G.third_person = true
		m.pond.leave()
		m.player.face = 0.4
		m.yaw = 0.4 + 0.3
		m.pitch = 0.12
		m.pond.show_catch("rainbow_trout", 50.0)
		await _frames(40)
		await _shot("catch_third")
		G.third_person = third
	if _want(["fish_book", "fish_book_full", "skills_wild"]):
		G.fish_log = {}
		for k in ["perch", "trout", "sunfish", "catfish", "rudd", "koi"]:
			G.fish_log[k] = {"n": 3, "best": 41.0}
		m.toggle_journal("fish")
		await _shot("fish_book")
		for k in G.FISHES:
			G.fish_log[k] = {"n": 3, "best": 41.0}
		m.hud.journal.refresh()
		await _shot("fish_book_full")
		m.hud.journal.sel = "steady_hands"
		m.hud.journal.set_tab("skills")
		await _shot("skills_wild")
		m.toggle_journal()

func _tour_shots() -> void:
	if not _want(["tour_welcome", "tour_lesson", "tour_card", "tour_done", "library"]):
		return
	m.hud.open("tour")
	await _shot("tour_welcome")
	m.tour.begin()
	m.tour._advance()
	m.hud.show_lesson("hoe")
	await _shot("tour_lesson")
	m.hud.close_modal()
	G.tour["got"] = 2
	m.player.global_position = Vector3(-16, 0, -14)
	m.player.face = -2.2
	m.yaw = 0.95
	m.pitch = 0.2
	var third := G.third_person
	G.third_person = true
	await _shot("tour_card")
	G.third_person = third
	m.hud.open("toured")
	await _shot("tour_done")
	m.tour.stop()
	m.hud.open("help")
	await _shot("library")
	m.hud.close_modal()

func _want(names: Array) -> bool:
	if only.is_empty():
		return true
	for n in names:
		if n in only:
			return true
	return false

## Looks from pos at a point (first person).
func _fp_at(name: String, pos: Vector3, at: Vector3, tool: int = 0) -> void:
	var d := at - pos
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(pos.y + m.EYE - at.y, Vector2(d.x, d.z).length())
	await _fp(name, pos, yaw, pitch, tool)

func _woodwork_shots() -> void:
	var names := ["fp_woodlot", "fp_chop", "fp_fall", "fp_woodshed", "build_menu", "fp_greenhouse", "fp_greenhouse_in", "fp_hives", "fp_picnic", "fp_compost", "fp_greenhouse_winter", "fp_smoke"]
	if not _want(names):
		return
	var ww: Node3D = m.woodwork
	G.time = 10 * 60
	var tp: Vector3 = ww.pts[0][0]
	await _fp_at("fp_woodlot", Vector3(ww.WOODLOT.end.x + 6, 0, ww.WOODLOT.get_center().y), Vector3(ww.WOODLOT.get_center().x, 3.0, ww.WOODLOT.get_center().y))
	var stand := tp + Vector3(1.2, 0, 1.6)
	stand.y = 0
	await _fp_at("fp_chop", stand, tp + Vector3(0, 1.3, 0))
	if _want(["fp_chop", "fp_fall"]):
		m.player.global_position = stand
		for k in range(3):
			ww.chop_cd = 0.0
			ww.chop(0)
			await _frames(4)
		await get_tree().create_timer(0.75).timeout
		if "fp_fall" in only or only.is_empty():
			var img := get_viewport().get_texture().get_image()
			img.save_png(out.path_join("fp_fall.png"))
			print("saved fp_fall")
	await _fp_at("fp_woodshed", ww.SHOP + Vector3(-1.5, 0, 6.0), ww.SHOP + Vector3(0, 1.2, 0))
	if _want(["build_menu"]):
		G.wood = 34
		m.hud.open("build")
		await _shot("build_menu")
		m.hud.close_modal()
	G.wood = 300
	G.money = 50000.0
	for pr in G.PROJECTS:
		G.build(pr["id"])
	G.cells["G"][0]["s"] = 1
	for i in range(12):
		G.cells["G"][i] = {"s": 2, "c": ["tomato", "strawberry", "carrot", "lavender"][i % 4], "g": 3.5 + (i % 3), "w": i % 2 == 0, "f": "", "d": false}
	G.honey_wait = 5
	G.world_changed.emit()
	await _frames(5)
	var ghc := Vector3(ww.GH.get_center().x, 1.5, ww.GH.get_center().y)
	await _fp_at("fp_greenhouse", Vector3(-1.0, 0, 9.0), ghc)
	await _fp_at("fp_greenhouse_in", Vector3(-8.6, 0, 1.5), ghc + Vector3(-3, -1.2, 0))
	await _fp_at("fp_hives", ww.HIVES + Vector3(0.8, 0, 4.2), ww.HIVES + Vector3(0, 0.6, 0))
	await _fp_at("fp_picnic", ww.PICNIC + Vector3(-3.5, 0, 2.5), ww.PICNIC + Vector3(0, 0.6, 0))
	await _fp_at("fp_compost", ww.COMPOST + Vector3(3.6, 0, 1.5), ww.COMPOST + Vector3(0, 0.5, 0))
	if _want(["fp_greenhouse_winter", "fp_smoke"]):
		G.day = 24
		G.weather = "snow"
		m._apply_all()
		G.time = 8.4 * 60
		await get_tree().create_timer(3.0).timeout
		await _fp_at("fp_smoke", Vector3(9, 0, -16), Vector3(2, 6.5, -33))
		await _fp_at("fp_greenhouse_winter", Vector3(-1.0, 0, 9.0), ghc)
		G.day = 3
		G.weather = "sun"
		m._apply_all()

func _life_shots() -> void:
	var names := ["fp_villagers", "villager_menu", "fp_forage", "fp_ducks", "fp_butterflies", "fp_birds", "fp_rabbit", "fp_fireflies"]
	if not _want(names):
		return
	var lf: Node3D = m.life
	G.day = 3
	G.weather = "sun"
	m._apply_all()
	G.time = 12 * 60 + 10
	await _fp_at("fp_villagers", Vector3(27, 0, -15.5), Vector3(28, 1.2, -24))
	if only.is_empty() or "villager_menu" in only:
		G.inv["honey"] = 3
		G.inv["egg"] = 6
		G.vfriend["bakery"] = 34
		m.hud.villager_id = "bakery"
		m.hud.open("villager")
		await _shot("villager_menu")
		m.hud.close_modal()
	for id in ["chef", "weaver", "school"]:
		if _want(["menu_" + id]):
			m.hud.villager_id = id
			G.vfriend[id] = 75
			m.hud.open("villager")
			m.hud.villager_line = G.chat_villager(id)
			m.hud.booth.beam()
			m.hud.refresh()
			await _shot("menu_" + id)
			m.hud.close_modal()
	if _want(["menu_rosa"]):
		m.hud.open("market", "Rosa")
		m.hud.rosa_line = G.talk_rosa()
		m.hud.refresh()
		await _shot("menu_rosa")
		m.hud.close_modal()
	G.time = 10 * 60
	G.forage = [{"k": "mushroom", "x": 8.6, "z": 5.8}, {"k": "blackberry", "x": 10.0, "z": 5.4}, {"k": "holly", "x": 11.6, "z": 5.9}, {"k": "branch", "x": 10.2, "z": 7.0}]
	m._apply_all()
	await _fp_at("fp_forage", Vector3(10.1, 0, 9.0), Vector3(10.1, 0.1, 6.0))
	await _fp_at("fp_ducks", Vector3(63, 0, 42), m.POND + Vector3(0, 0.3, 0))
	for bf in lf.butterflies:
		bf["home"] = Vector3(-3.6, 0, -21.5) if randf() < 0.5 else Vector3(3.6, 0, -22)
	await _fp_at("fp_butterflies", Vector3(-1.0, 0, -17.0), Vector3(0, 1.4, -24.0))
	var fl: Dictionary = lf.birds[0]
	await _fp_at("fp_birds", fl["home"] + Vector3(0, 0, 6.2), fl["home"])
	var rb: Dictionary = lf.rabbits[0]
	var rn: Node3D = rb["node"]
	rn.position = rb["home"]
	rb["target"] = rb["home"]
	rb["wait"] = 99.0
	await _fp_at("fp_rabbit", rn.position + Vector3(0.5, 0, 6.5), rn.position + Vector3(0, 0.2, 0))
	G.time = 22.5 * 60
	await _fp_at("fp_fireflies", Vector3(60, 0, 43), m.POND + Vector3(0, 0.8, 0))

func _wear(d: Dictionary) -> void:
	Wardrobe.now = Wardrobe.START.duplicate()
	Wardrobe.now.merge(d, true)
	G.look_changed.emit()

## The seasonal celebrations. ev_<name>
func _event_shots() -> void:
	var fe: Node3D = m.festive
	var names := ["ev_eggs", "ev_egg", "ev_egg_menu", "ev_fire", "ev_bank", "ev_heart", "ev_pump", "ev_pump_night", "ev_carved", "ev_carve_menu", "ev_snow", "ev_snowman", "ev_tree_night", "ev_calendar", "ev_hats"]
	if not _want(names):
		return
	m.sfx.music.p.stop()
	if _want(["ev_eggs", "ev_egg", "ev_egg_menu", "ev_calendar", "ev_hats"]):
		await _event_day(4, 10.0)
		await _fp_at("ev_eggs", fe.GREEN + Vector3(-2.2, 0, 8.4), fe.GREEN + Vector3(0.2, 1.3, 0))
		await _fp_at("ev_egg", fe.egg_nodes[0].position + Vector3(0.6, 0, 1.7), fe.egg_nodes[0].position + Vector3(0, 0.3, 0))
		G.event_do(0)
		G.event_do(1)
		m.hud.open("event")
		await _shot("ev_egg_menu")
		m.hud.close_modal()
		m.hud.journal.open_journal("calendar")
		await _shot("ev_calendar")
		m.hud.journal.close_journal()
		m.hud.open("look", "Hat")
		await _shot("ev_hats")
		m.hud.close_modal()
	if _want(["ev_fire", "ev_bank", "ev_heart"]):
		await _event_day(11, 22.0)
		await _fp_at("ev_bank", Vector3(64.0, 0, 32.4), Vector3(71.0, 1.0, 44.0))
		for kk in [[0, "ev_fire"], [1, "ev_heart"]]:
			if not kk[1] in only:
				continue
			fe.show_t = 99.0
			for j in range(3):
				fe._burst(Vector3(62.0 + 9.0 * j, 20.0 + 4.0 * (j % 2), 64.0), kk[0] + j * 2, -40.0)
			await _frames(1)
			fe.set_process(false)
			for b in fe.bursts:
				b["mat"].set_shader_parameter("age", 0.95)
			await _fp_at(kk[1], Vector3(68.0, 0, 32.4), Vector3(71.0, 11.0, 58.0))
			fe.set_process(true)
			await _frames(3)
	if _want(["ev_pump", "ev_pump_night", "ev_carved", "ev_carve_menu"]):
		await _event_day(18, 16.0)
		await _fp_at("ev_pump", fe.GREEN + Vector3(-2.2, 0, 8.4), fe.GREEN + Vector3(0.2, 1.3, 0))
		if "ev_carve_menu" in only:
			fe.carving = 0
			m.hud.open("carve")
			await _shot("ev_carve_menu")
			m.hud.close_modal()
		for j in range(6):
			G.event_do(j, j % 5 + 1)
		await _event_day(18, 19.6)
		await _fp_at("ev_pump_night", fe.GREEN + Vector3(-1.2, 0, 6.6), fe.GREEN + Vector3(0.2, 1.0, 0))
		for j in range(5):
			fe.gourds[j]["node"].position = fe.PUMPKINS[1] + Vector3((j - 2) * 1.0 + 0.5, 0.25, 1.2)
			fe.gourds[j]["node"].rotation.y = 0.0
		await _fp_at("ev_carved", fe.PUMPKINS[1] + Vector3(0.5, 0, 4.4), fe.PUMPKINS[1] + Vector3(0.5, 0.6, 1.2))
		for j in range(5):
			fe.gourds[j]["node"].position = fe.PUMPKINS[j]
	if _want(["ev_snow", "ev_snowman", "ev_tree_night"]):
		await _event_day(25, 11.0)
		for j in range(3):
			for q in range(3):
				G.event_do(j)
		await _fp_at("ev_snow", fe.GREEN + Vector3(-3.6, 0, 9.2), fe.GREEN + Vector3(0.2, 1.7, 0))
		await _fp_at("ev_snowman", Vector3(-8.4, 0, -18.4), fe.SNOWMEN[1] + Vector3(0, 1.3, 0))
		await _event_day(25, 19.0)
		await _fp_at("ev_tree_night", fe.TREE + Vector3(-1.4, 0, 7.0), fe.TREE + Vector3(0.1, 2.0, 0))

func _farm_shots() -> void:
	var names := []
	var views := {
		"orchard": [["", Vector3(0, 0, 32), Vector3(0, 2.0, 0)], ["_house", Vector3(3.5, 0, -5), Vector3(1.0, 2.0, -20)], ["_job", Vector3(3.5, 0, 9.5), Vector3(-9.5, 2.2, -1)], ["_far", Vector3(12, 0, 24), Vector3(-10, 3, -20)]],
		"loom": [["", Vector3(0, 0, 32), Vector3(0, 2.0, 0)], ["_house", Vector3(4.5, 0, -5), Vector3(-2, 1.8, -18)], ["_job", Vector3(4.0, 0, 2.5), Vector3(16, 0.6, -7)], ["_far", Vector3(-5.5, 0, 17), Vector3(-15, 1.0, 0)]],
		"kitchen": [["", Vector3(0, 0, 32), Vector3(0, 2.0, 0)], ["_house", Vector3(1.5, 0, -6), Vector3(-5.5, 1.5, -14)], ["_job", Vector3(-0.6, 0, 4.0), Vector3(-8, 0.4, -2)], ["_far", Vector3(2.5, 0, -10.5), Vector3(0, 1.0, -19)]]}
	for key in views:
		for v in views[key]:
			for t in ["", "_night", "_autumn", "_winter"]:
				names.append("nb_" + key + v[0] + t)
	names.append_array(["nb_sign", "nb_menu", "nb_clothes"])
	if not _want(names):
		return
	m.sfx.music.p.stop()
	G.weather = "sun"
	if _want(["nb_clothes"]):
		G.keepsakes = ["smock"]
		m.hud.open("look", "Clothes")
		await _shot("nb_clothes")
		m.hud.close_modal()
	if _want(["nb_sign", "nb_menu"]):
		await _event_day(2, 10.0)
		await _fp_at("nb_sign", m.neighbours.SIGN + Vector3(-1.2, 0, 5.0), m.neighbours.SIGN + Vector3(0.2, 1.9, 0))
		m.hud.open("lane")
		await _shot("nb_menu")
		m.hud.close_modal()
	for key in views:
		for t in [["", 2, 10.5], ["_night", 9, 19.95], ["_autumn", 16, 11.0], ["_winter", 23, 12.0]]:
			var mine: Array = views[key].filter(func(v): return _want(["nb_" + key + v[0] + t[0]]))
			if mine.is_empty():
				continue
			await _event_day(t[1], 10.0)
			G.time = float(t[2]) * 60.0 - 15.0
			m.neighbours.go(key)
			if key == "orchard" and t[0] != "_autumn":
				for i in range(0, 5):
					G.help_do(key, i)
			for v in mine:
				await _fp_at("nb_" + key + v[0] + t[0], m.neighbours.centre(key) + v[1], m.neighbours.centre(key) + v[2])
			m.neighbours.leave(true)

func _event_day(d: int, h: float) -> void:
	G.day = d
	G.time = h * 60.0
	G.weather = "snow" if G.season() == 3 else "sun"
	m._apply_all()
	await _frames(4)
	G.time = h * 60.0

## A neighbour calling: at the gate, being shown round, and tea in the garden.
func _visit_shots() -> void:
	var names := ["visit_table", "visit_gate", "visit_menu", "visit_hens", "visit_tea", "visit_tea_third"]
	if not _want(names) and not _want(["visit_tea_school", "visit_tea_inn", "visit_tea_weaver", "visit_tea_chef", "visit_tea_third_inn", "visit_tea_third_weaver", "visit_tea_third_chef"]):
		return
	var v: Node3D = m.visits
	m.hud.close_modal()
	for id in ["bakery", "school", "inn", "weaver", "chef"]:
		if id != "bakery" and not _want(["visit_tea_" + id, "visit_tea_third_" + id]):
			continue
		v.reset()
		await _event_day(2, 10.0)
		G.visit = {"day": 2, "id": id, "at": 600.0, "until": 900.0, "wish": "hens" if id != "weaver" else "field", "met": false, "shown": false, "tea": false, "gone": false}
		await _frames(4)
		if id == "bakery":
			await _fp_at("visit_table", v.TEA + Vector3(2.6, 0, 4.4), v.TEA + Vector3(0, 1.1, 0))
			await _fp_at("visit_gate", v.WAIT + Vector3(-0.9, 0, 2.6), v.WAIT + Vector3(0, 1.1, 0))
			v._talk()
			await _shot("visit_menu")
			m.hud.close_modal()
			v.follow()
			if _want(["visit_hens"]):
				m.player.global_position = Vector3(-17.4, 0, -46.5)
				(v.guest["node"] as Node3D).position = Vector3(-17.8, 0, -49.6)
				v.trail = [v._pos()]
				await _frames(3)
				v.look_t = 100.0
				await _fp_at("visit_hens", Vector3(-15.4, 0, -47.0), Vector3(-19.0, 1.0, -50.4))
			G.visit["met"] = true
			v.mode = "waiting"
		if not _want(["visit_tea" if id == "bakery" else "visit_tea_" + id, "visit_tea_third" if id == "bakery" else "visit_tea_third_" + id]):
			continue
		G.visit["met"] = true
		v.tea()
		await _frames(30)
		await _shot("visit_tea" if id == "bakery" else "visit_tea_" + id)
		if _want(["visit_tea_third" if id == "bakery" else "visit_tea_third_" + id]):
			G.third_person = true
			m.player.set_first_person(false)
			m.yaw = 0.35
			m.pitch = 0.16
			m.dist = 3.6
			await _frames(20)
			await _shot("visit_tea_third" if id == "bakery" else "visit_tea_third_" + id)
			G.third_person = false
			m.player.set_first_person(true)
		v.finish()

## Birthday parties on the green, hats and all, and the pages that go with them.
func _party_shots() -> void:
	var p: Node3D = m.party
	for q in [["bakery", 6], ["rosa", 9], ["inn", 12], ["school", 16], ["chef", 20], ["weaver", 23]]:
		var id: String = q[0]
		if not _want(["bday_" + id, "bday_close_" + id, "bday_sing_" + id, "bday_cake_" + id, "bday_gift_" + id]):
			continue
		m.hud.close_modal()
		await _event_day(int(q[1]), 11.0)
		await _frames(6)
		await _fp_at("bday_" + id, p.SPOT + Vector3(-1.1, 0, 6.4), p.SPOT + Vector3(0, 1.35, 0))
		await _fp_at("bday_close_" + id, p.SPOT + Vector3(0.2, 0, 2.7), p.SPOT + Vector3(0, 1.2, -0.8))
		if _want(["bday_gift_" + id]):
			G.inv[G.fav_of(id)] = 3
			m.hud.villager_id = id
			m.hud.open("market" if id == "rosa" else "villager", "Rosa" if id == "rosa" else "")
			await _shot("bday_gift_" + id)
			m.hud.close_modal()
		if _want(["bday_sing_" + id, "bday_cake_" + id]):
			p.sing()
			p.sing_t = p.SONG * 0.8
			await _frames(6)
			await _fp_at("bday_sing_" + id, p.SPOT + Vector3(0.5, 0, 3.6), p.SPOT + Vector3(0, 1.4, -0.6))
			p.sing_t = p.SONG
			await _frames(8)
			await _fp_at("bday_cake_" + id, p.SPOT + Vector3(0.5, 0, 3.2), p.SPOT + Vector3(0, 1.2, -0.4))
	if _want(["friends_page", "bday_calendar", "bday_look", "bday_hat"]):
		m.hud.close_modal()
		G.favs = ["bakery", "inn"]
		G.vfriend = {"bakery": 64, "inn": 35, "school": 12, "weaver": 8, "chef": 0}
		G.my_bday = 10
		await _event_day(9, 8.0)
		m.hud.journal.open_journal("friends")
		await _shot("friends_page")
		m.hud.journal.open_journal("calendar")
		await _shot("bday_calendar")
		m.hud.journal.close_journal()
		G.keepsakes = ["party"]
		G.set_look("hat", "party")
		m.hud.open("look", "You")
		await _frames(3)
		m.hud.scroll.scroll_vertical = 9999
		await _shot("bday_look")
		m.hud.close_modal()

## The wild things out of doors, the museum empty and full, and the pages about them.
func _wild_shots() -> void:
	var w: Node3D = m.wild
	var b: Vector3 = Vector3(20, 0, 20)
	for q in [["wild_beasts", ["hedgehog", "squirrel", "hare", "fox", "deer", "badger", "owl", "mole"], 1.9, 6.5], ["wild_bugs", ["ladybird", "rose_chafer", "grasshopper", "field_cricket", "firefly_lamp", "garden_snail", "woolly_caterpillar", "cabbage_white", "peacock_butterfly", "bumblebee"], 0.55, 2.3]]:
		if not _want([q[0]]):
			continue
		m.hud.close_modal()
		await _event_day(3, 10.0)
		w.clear()
		w.set_process(false)
		for i in range(q[1].size()):
			var p := b + Vector3((i - (q[1].size() - 1) * 0.5) * float(q[2]), 0, 0.4 * (i % 2))
			var a: Dictionary = w.spawn(q[1][i], {"at": p})
			(a["node"] as Node3D).rotation.y = 0.45
			a["grow"] = 1.0
			a["model"].scale = Vector3.ONE * float(a["size"])
			if q[1][i] in ["cabbage_white", "peacock_butterfly", "bumblebee"]:
				a["node"].position.y = 0.6
		await _fp_at(q[0], b + Vector3(0, 0, q[3]), b + Vector3(0, 0.5, 0))
		w.clear()
		w.set_process(true)
	for q in [["wild_trunk", "stag_beetle", 9, 21.0, 1.9], ["wild_heron", "heron", 3, 9.0, 6.0], ["wild_otter", "otter", 9, 11.0, 7.0], ["wild_net", "peacock_butterfly", 3, 11.0, 1.9], ["wild_sketch", "fox", 3, 17.5, 4.6], ["wild_dig", "", 3, 10.0, 1.5]]:
		if not _want([q[0], q[0] + "_got", q[0] + "_on", q[0] + "_swing"]):
			continue
		m.hud.close_modal()
		G.weather = "sun"
		await _event_day(q[2], q[3])
		w.clear()
		w.look_in = 9999.0
		if q[1] == "":
			w.refresh()
			var d: Vector3 = w.dig_nodes[0].position
			await _fp_at(q[0], d + Vector3(0.8, 0, q[4]), d + Vector3(0, 0.2, 0), 1)
			w._dig(0)
			await _frames(75)
			await _shot(q[0] + "_got")
			continue
		var near: Vector3 = m.POND + Vector3(-m.POND_R - 4.0, 0, 0) if q[1] in ["heron", "otter"] else (Vector3(m.woodwork.pts[3][0].x, 0, m.woodwork.pts[3][0].z) + Vector3(6, 0, 6) if q[1] == "stag_beetle" else b)
		var at: Dictionary = w._place(q[1], near) if q[1] != "fox" else {"at": Vector3(20, 0, 17)}
		if at.is_empty():
			at = {"at": b}
		var a: Dictionary = w.spawn(q[1], at)
		a["grow"] = 1.0
		var p: Vector3 = a["node"].position
		var from: Vector3 = at.get("out", (m.POND - p if q[1] == "heron" else p - m.POND) if q[1] in ["heron", "otter"] else Vector3(0.3, 0, 1))
		if q[1] == "heron":
			from = from.rotated(Vector3.UP, 2.2)
		from.y = 0
		await _fp_at(q[0], Vector3(p.x, 0, p.z) + from.normalized() * float(q[4]), p + Vector3(0, 0.3, 0))
		if q[0] == "wild_net":
			w.net(a)
			await _frames(6)
			await _shot("wild_net_swing")
			await _frames(70)
			await _shot("wild_net_got")
		elif q[0] == "wild_sketch":
			w.sketch(a)
			await _frames(25)
			await _shot("wild_sketch_on")
			while not w.drawing.is_empty():
				await _frames(4)
			await _frames(45)
			await _shot("wild_sketch_got")
		w.clear()
		w.look_in = 0.0
	if _want(["nature_bugs", "nature_animals", "nature_finds"]):
		m.hud.close_modal()
		var i := 0
		for k in G.CREATURES:
			i += 1
			if i % 3 != 0:
				G.nature[k] = i % 5 + 1
				G.satchel[k] = 1
		for p in ["bugs", "animals", "finds"]:
			m.hud.journal.nature_page = p
			m.toggle_journal("nature")
			await _shot("nature_" + p)
			m.toggle_journal()
	if _want(["museum_empty", "museum_hall", "museum_bugs", "museum_finds", "museum_tank", "museum_gallery", "museum_desk", "museum_page", "museum_show", "museum_spare", "museum_close", "museum_front"]):
		m.hud.close_modal()
		G.weather = "sun"
		G.visit = {}
		await _event_day(3, 10.0)
		G.time = 600.0
		m.neighbours.go("town")
		var t: Node3D = m.neighbours.town
		t.enter("museum")
		await _frames(8)
		for full in [false, true]:
			if full:
				G.museum = G.CREATURES.keys() + G.FISHES.keys()
				await _frames(40)
			for v in [["museum_hall", Vector3(0, 0, 5.4), Vector3(0, 1.7, -4)], ["museum_bugs", Vector3(1.9, 0, 2.7), Vector3(6.4, 1.1, -2.4)], ["museum_close", Vector3(5.0, 0, -0.1), Vector3(5.2, 1.0, -3.0)], ["museum_finds", Vector3(-1.6, 0, 1.6), Vector3(-6.4, 1.0, -1.6)], ["museum_tank", Vector3(0, 0, -2.6), Vector3(0, 1.9, -6)], ["museum_gallery", Vector3(-4.0, 0, 3.4), Vector3(-8.6, 2.1, -0.6)], ["museum_desk", Vector3(3.9, 0, 6.3), Vector3(5.0, 1.4, 3.9)], ["museum_front", Vector3(-0.5, 0, -1.0), Vector3(0.6, 1.6, 6.5)]]:
				if full or v[0] == "museum_hall":
					await _fp_at(v[0] if full else "museum_empty", m.room.position + v[1], m.room.position + v[2])
		G.museum = G.CREATURES.keys().slice(0, 21) + G.FISHES.keys().slice(0, 9)
		G.satchel = {"moon_moth": 2, "ladybird": 4, "fox": 1, "old_coin": 3, "geode": 1, "amber": 1}
		G.inv["koi"] = 1
		for v in [["museum_page", "Give"], ["museum_show", "On show"], ["museum_spare", "Sell spares"]]:
			t.shop = "museum"
			m.hud.open("shop", v[1])
			await _shot(v[0])
			m.hud.close_modal()
		m.leave_room()
		m.neighbours.leave(true)

## The village by day, by night and in the snow, its three insides and the pages that go with them.
## Shell Cove and the old mine.
func _far_shots() -> void:
	var views := {
		"cove_in": ["cove", Vector3(0, 0, 24), Vector3(0, 1.6, -10), 10.0, "sun"],
		"cove_sea": ["cove", Vector3(4, 0, 2), Vector3(8, 1.0, -30), 11.0, "sun"],
		"cove_shack": ["cove", Vector3(-9.5, 0, 8.5), Vector3(-14, 2.0, 1), 11.0, "sun"],
		"cove_huts": ["cove", Vector3(18, 0, -8), Vector3(24, 1.6, 3), 14.0, "sun"],
		"cove_light": ["cove", Vector3(-24, 0, -6), Vector3(-45, 7, -52), 17.5, "sun"],
		"cove_shells": ["cove", Vector3(-3, 0, -5.0), Vector3(-5.5, 0, -8.6), 9.0, "sun"],
		"cove_head": ["cove", Vector3(12, 0, -24), Vector3(12, 1.1, -40), 9.0, "sun"],
		"cove_back": ["cove", Vector3(12, 0, -32), Vector3(0, 2, 0), 15.0, "sun"],
		"cove_night": ["cove", Vector3(-5, 0, -4), Vector3(-30, 5, -40), 21.6, "sun"],
		"cove_snow": ["cove", Vector3(0, 0, 16), Vector3(-6, 1.4, -10), 10.0, "snow"],
		"mine_in": ["mine", Vector3(0, 0, 20), Vector3(0, 3.5, -20), 10.0, "sun"],
		"mine_door": ["mine", Vector3(1.5, 0, -8), Vector3(0, 2.6, -18), 10.0, "sun"],
		"mine_hut": ["mine", Vector3(-7.5, 0, 6.5), Vector3(-13, 1.8, -3), 11.0, "sun"],
		"mine_tower": ["mine", Vector3(3, 0, 5), Vector3(11, 3.2, -7), 15.0, "sun"],
		"mine_dusk": ["mine", Vector3(-1, 0, 11), Vector3(-7, 1.6, 0), 20.6, "sun"],
	}
	var sea := G.cove.duplicate(true)
	for v in views:
		if not _want([v]):
			continue
		G.day = 4 if views[v][4] == "sun" else 25
		G.weather = "sun"
		G.time = 9 * 60
		m._apply_all()
		m.neighbours.go(views[v][0])
		G.time = float(views[v][3]) * 60.0
		await _frames(6)
		var c: Vector3 = m.neighbours.centre(views[v][0])
		await _fp_at(v, c + views[v][1], c + views[v][2])
		m.neighbours.leave(true)
	G.cove = sea
	if _want(["page_shack", "page_gus", "nature_shells", "nature_gems", "fish_sea"]):
		G.money = 4200.0
		var n := 0
		for k in G.CREATURES:
			if G.CREATURES[k]["group"] in ["shells", "gems"]:
				n += 1
				if n % 4 != 0:
					G.nature[k] = n % 5 + 1
					G.satchel[k] = 3
		G.day = 4
		for v in [["page_shack", "cove"], ["page_gus", "mine"]]:
			G.time = 11 * 60
			m.neighbours.go(v[1])
			await _frames(4)
			m.hud.open("place")
			await _shot(v[0])
			m.hud.close_modal()
			m.neighbours.leave(true)
		for g in ["shells", "gems"]:
			m.hud.journal.nature_page = g
			m.toggle_journal("nature")
			await _shot("nature_" + g)
			m.toggle_journal()
		n = 0
		for k in G.FISHES:
			n += 1
			if n % 3 != 0:
				G.fish_log[k] = {"n": n, "best": 30.0}
		m.hud.journal.fish_page = "sea"
		m.toggle_journal("fish")
		await _shot("fish_sea")
		m.toggle_journal()
	for l in range(3):
		for q in [["a", Vector3(0, 0, 9.6), Vector3(0, 1.3, -4)], ["b", Vector3(-6.5, 0, 0.4), Vector3(4, 1.0, -7)], ["c", Vector3(3.6, 0, -4.4), Vector3(-6, 1.4, 3)], ["rock", Vector3.INF, Vector3.ZERO]]:
			var name_ := "cave%d%s" % [l, q[0]]
			if not _want([name_]):
				continue
			G.day = 4
			G.time = 10 * 60
			G.mining = {"day": 4, "salt": 11 + l, "broken": [[], [], []], "total": [3, 14, 50][l], "pick": l}
			m.neighbours.go("mine")
			m.neighbours.mine.enter()
			if l > 0:
				m.neighbours.mine.climb(l)
			var r: Node3D = m.room
			await _frames(4)
			var from: Vector3 = q[1]
			var to: Vector3 = q[2]
			if from == Vector3.INF:
				var k := 1
				to = (r.rocks[k]["at"] as Vector3)
				from = to - Vector3(to.x, 0, to.z - 1.0).normalized() * 2.0
				to.y = 0.6
				m.wild.held = 10
				m.player.set_tool_look(10)
			await _fp_at(name_, r.position + from, r.position + to)
			m.wild.held = 0
			m.leave_room()
			m.neighbours.leave(true)
	if _want(["signpost6"]):
		G.time = 11 * 60
		await _fp_at("signpost6", m.neighbours.SIGN + Vector3(1.2, 0, 5.2), m.neighbours.SIGN + Vector3(0, 1.9, 0))

func _town_shots() -> void:
	var t: Node3D = m.neighbours.town
	var views := {"": [Vector3(0, 0, 33), Vector3(0, 2.4, 0)], "_square": [Vector3(1.5, 0, 6.6), Vector3(-0.5, 2.4, -12)], "_inn": [Vector3(4.0, 0, -11.5), Vector3(0, 3.6, -26)], "_bakery": [Vector3(-9.0, 0, -7.5), Vector3(-18, 2.6, -17)], "_loom": [Vector3(8.6, 0, -8.4), Vector3(18, 2.6, -17)], "_school": [Vector3(8.5, 0, 4.4), Vector3(22, 3.8, 3.2)], "_museum": [Vector3(-10.5, 0, 1.6), Vector3(-26, 3.2, -1.6)], "_cart": [Vector3(-2.0, 0, 0.6), Vector3(-7, 1.4, 3)], "_back": [Vector3(0.5, 0, -19.5), Vector3(-1, 1.6, 8)]}
	var when := {"": [3, 11.0], "_night": [10, 19.6], "_autumn": [17, 11.0], "_winter": [24, 12.0]}
	for w in when:
		var mine := views.keys().filter(func(v): return _want(["town" + v + w]))
		if mine.is_empty():
			continue
		m.hud.close_modal()
		m.sfx.music.p.stop()
		G.weather = "sun"
		G.visit = {}
		await _event_day(when[w][0], 10.0)
		G.time = float(when[w][1]) * 60.0 - 15.0
		m.neighbours.go("town")
		for v in mine:
			await _fp_at("town" + v + w, m.neighbours.centre("town") + views[v][0], m.neighbours.centre("town") + views[v][1])
		m.neighbours.leave(true)
	var ins := {
		"bakery": [["", Vector3(-0.6, 0, 3.0), Vector3(0.6, 1.4, -3.6)], ["_counter", Vector3(1.2, 0, 0.5), Vector3(1.6, 1.35, -3)], ["_door", Vector3(0.6, 0, -0.4), Vector3(0.2, 1.3, 4)]],
		"inn": [["", Vector3(-0.8, 0, 4.0), Vector3(0.6, 1.6, -4.8)], ["_bar", Vector3(0.9, 0, 0.4), Vector3(5.2, 1.4, -2.4)], ["_song", Vector3(0.6, 0, 1.0), Vector3(-4.2, 1.2, -0.2)], ["_door", Vector3(-0.8, 0, -3.2), Vector3(1.4, 1.5, 5)]],
		"loom": [["", Vector3(0.6, 0, 3.0), Vector3(-0.4, 1.5, -3.6)], ["_counter", Vector3(1.0, 0, 0.6), Vector3(1.9, 1.3, -3)], ["_side", Vector3(-2.2, 0, -0.6), Vector3(4.5, 1.4, 1.4)], ["_door", Vector3(0.6, 0, -0.4), Vector3(-1.6, 1.2, 4)]]}
	for key in ins:
		var mine: Array = ins[key].filter(func(v): return _want(["shop_" + key + v[0]]))
		if mine.is_empty():
			continue
		m.hud.close_modal()
		G.weather = "sun"
		G.visit = {}
		await _event_day(3, 10.0)
		G.time = 10.0 * 60.0
		m.neighbours.go("town")
		for v in mine:
			G.time = (19.0 if v[0] == "_song" else 11.0) * 60.0
			if not m.indoors:
				t.enter(key)
			if v[0] == "_song":
				t.rooms[key]._sing()
			await _frames(8)
			await _fp_at("shop_" + key + v[0], m.room.position + v[1], m.room.position + v[2])
		m.leave_room()
		m.neighbours.leave(true)
	if _want(["home_styled"]):
		await _event_day(3, 10.0)
		G.styles = ["paper/" + String(G.TOWN["styles"]["paper"][3]["id"]), "rug/" + String(G.TOWN["styles"]["rug"][2]["id"]), "quilt/" + String(G.TOWN["styles"]["quilt"][2]["id"])]
		G.style = {}
		for s in G.styles:
			G.style[String(s).get_slice("/", 0)] = String(s).get_slice("/", 1)
		m.home.restyle()
		m.enter_room(m.home)
		await _frames(8)
		await _fp_at("home_styled", m.room.position + Vector3(1.6, 0, 2.6), m.room.position + Vector3(-3.0, 1.2, -3.6))
		m.leave_room()
	if _want(["page_lane", "page_bakery", "page_loom", "page_papers", "page_quiz", "page_soup"]):
		G.weather = "sun"
		G.visit = {}
		await _event_day(3, 10.0)
		m.hud.open("lane")
		await _shot("page_lane")
		m.hud.close_modal()
		m.neighbours.go("town")
		G.inv[G.shop_want("bakery")["item"]] = 30
		for p in [["bakery", ""], ["loom", ""], ["loom", "Wallpaper"], ["soup", ""]]:
			t.shop = p[0]
			m.hud.open("shop", p[1])
			await _shot("page_papers" if p[1] != "" else "page_" + p[0])
			m.hud.close_modal()
		m.hud.open("quiz")
		await _shot("page_quiz")
		m.hud.close_modal()
		m.neighbours.leave(true)

## The paddock, riding through both kinds of eyes, the jumps, and the stable's pages.
func _horse_shots() -> void:
	var names := ["horse_paddock", "horse_stable", "horse_near", "horse_ride", "horse_gallop", "horse_jump", "horse_first", "horse_course", "horse_arch", "horse_village", "page_horse_new", "page_horse_care", "page_horse_colours", "page_horse_jumps"]
	if not only.is_empty() and names.filter(func(n): return n in only).is_empty():
		return
	var h: Node3D = m.horse
	m.hud.close_modal()
	G.weather = "sun"
	G.visit = {}
	await _event_day(3, 10.0)
	G.time = 10.0 * 60.0
	G.money = 5000.0
	G.horse = {}
	h.refresh()
	if _want(["page_horse_new"]):
		m.hud.open("horse")
		await _shot("page_horse_new")
		m.hud.close_modal()
	G.buy_horse(0, "Clover")
	for i in ["carrot", "corn", "blackberry"]:
		G.inv[i] = 5
	G.horse["bond"] = 64
	G.horse["best"] = 24.6
	for tab in [["care", "Care"], ["colours", "Colours"], ["jumps", "The jumps"]]:
		if _want(["page_horse_" + tab[0]]):
			m.hud.open("horse", tab[1])
			await _shot("page_horse_" + tab[0])
			m.hud.close_modal()
	h.body.position = Vector3(-77, 0, -36.5)
	h.body.rotation.y = 0.9
	h.wait = 99.0
	h.nap = 0.0
	if _want(["horse_paddock"]):
		await _fp_at("horse_paddock", Vector3(-72, 0, -24.5), Vector3(-79, 1.6, -44))
	if _want(["horse_stable"]):
		await _fp_at("horse_stable", Vector3(-80, 0, -35.5), Vector3(-80, 1.8, -44))
	if _want(["horse_near"]):
		await _fp_at("horse_near", Vector3(-74.6, 0, -35.4), Vector3(-76.6, 1.4, -36.2))
	if _want(["horse_course"]):
		await _fp_at("horse_course", Vector3(-81, 0, 33), Vector3(-81, 0.6, 5))
	if _want(["horse_arch"]):
		var a: Transform3D = h._oval(h.START)
		await _fp_at("horse_arch", a.origin - a.basis.z * 7.0, a.origin + Vector3(0, 1.6, 0))
	G.horse["mane"] = 2
	G.world_changed.emit()
	m.dog.position = Vector3(-55, 0, -16)
	h.mount()
	for v in [["horse_ride", 6.5, 0.7, true, 0.0], ["horse_gallop", 11.4, 2.2, true, 0.0], ["horse_jump", 11.0, 1.35, true, 0.8], ["horse_first", 7.0, 0.0, false, 0.0]]:
		if not _want([v[0]]):
			continue
		m.set_third_person(v[3])
		var at: Transform3D = h._oval(h.JUMPS[1] if v[0] in ["horse_jump", "horse_first"] else -0.4)
		m.player.global_position = at.origin - at.basis.z * (5.0 if v[0] == "horse_first" else 0.3)
		h.heading = at.basis.get_euler().y
		m.set_process(false)
		h.set_process(false)
		m.yaw = h.heading + PI + v[2]
		m.pitch = 0.12
		h.speed = v[1]
		h.hop = v[4]
		h.vy = 0.5 if v[4] > 0.0 else 0.0
		h.gait = 0.8
		for i in range(30):
			h._place(0.03)
			h.gait = 0.8
			m._cam_apply(0.05)
		await get_tree().physics_frame
		await get_tree().physics_frame
		m._cam_apply(0.05)
		await _shot(v[0])
		m.set_process(true)
		h.set_process(true)
		h.hop = 0.0
		h.vy = 0.0
	m.set_third_person(true)
	if _want(["horse_village"]):
		h.speed = 0.0
		m.neighbours.go("town")
		await _frames(10)
		m.yaw = 0.5
		m.pitch = 0.1
		await _shot("horse_village")
		m.neighbours.leave(true)
	h.reset()
	m.set_third_person(false)

## The farmhouse as you move in, moving a chair, a room full of new things, and the catalogue.
## A garden laid out in front of the farmhouse and along the lane.
const GARDEN_DEMO := [["rosearch", 0, -3.9, -21.6, 2], ["fountain", 0, -6.4, -23.6, 0], ["roundbed", 1, -5.6, -21.5, 0], ["lamp", 0, -7.0, -21.2, 0],
	["gtable", 0, 6.4, -23.2, 0], ["topbunny", 0, 8.9, -22.2, 0], ["barrel", 2, 3.3, -22.6, 0], ["birdtable", 0, 10.6, -24.4, 0], ["gnome", 0, 4.3, -21.4, 0], ["longbed", 0, 7.0, -21.1, 0], ["pinwheel", 0, 8.6, -21.1, 0],
	["gazebo", 0, 12.4, 3.2, 0], ["lilypool", 0, 7.5, 1.5, 0], ["firepit", 0, 8.0, 6.5, 0], ["strings", 1, 8.0, 9.2, 0], ["deckchair", 3, 5.8, 7.6, 1], ["hammock", 3, 13.0, 9.0, 1], ["windmill", 0, 15.8, -1.6, 0], ["well", 0, 6.0, -3.4, 0],
	["kennel", 0, 10.8, -5.0, 0], ["flamingo", 0, 9.4, 1.4, 1], ["toadstools", 0, 5.2, 4.2, 0], ["scare", 0, 14.8, -6.4, 0], ["henstatue", 0, 4.6, 11.4, 0], ["topball", 0, 9.9, -2.6, 0], ["topball", 0, 14.2, -2.8, 0], ["sundial", 1, 17.0, 4.2, 0], ["barrow", 0, 4.4, -7.0, 1], ["sbath", 0, 15.6, 6.6, 0],
	["gbench", 0, 12.4, -0.6, 0], ["hedge", 0, 18.5, 8.0, 2], ["hedge", 0, 18.5, 10.0, 2], ["hedge", 0, 18.5, 6.0, 2], ["pumpkins", 1, 8.8, -7.6, 0], ["gswing", 0, 14.6, 13.0, 0], ["blanket", 1, 8.8, 13.0, 1], ["stones", 0, 4.8, 1.4, 2], ["paving", 0, 8.0, 4.4, 0], ["decking", 0, 11.5, 12.2, 0], ["picket", 0, 4.4, 14.6, 0], ["picket", 0, 6.4, 14.6, 0], ["picket", 0, 8.4, 14.6, 0]]

func _garden_shots() -> void:
	var names := ["garden_front", "garden_lane", "garden_lane2", "garden_night", "garden_winter", "garden_hold", "garden_bad", "page_garden", "garden_third", "garden_pool"]
	if not only.is_empty() and names.filter(func(n): return n in only).is_empty():
		return
	m.hud.close_modal()
	await _event_day(3, 10.5)
	G.money = 5000.0
	G.garden = GARDEN_DEMO.map(func(q): return {"id": q[0], "c": q[1], "x": float(q[2]), "z": float(q[3]), "t": q[4], "w": 0})
	for i in range(G.garden.size()):
		var rest: Array = G.garden.duplicate()
		var it: Dictionary = rest.pop_at(i)
		var tr: String = m.garden.plot.trouble(it, rest)
		if tr != "":
			print("GARDEN ", it["id"], " ", it["x"], ",", it["z"], ": ", tr)
	m.garden.furnish()
	await _frames(20)
	if _want(["garden_front"]):
		await _fp_at("garden_front", Vector3(-3.0, 0, -14.5), Vector3(-5.5, 1.0, -24))
	if _want(["garden_lane"]):
		await _fp_at("garden_lane", Vector3(2.8, 0, -4.5), Vector3(11, 0.6, 3.5))
	if _want(["garden_lane2"]):
		await _fp_at("garden_lane2", Vector3(3.0, 0, 9.5), Vector3(13, 0.5, 2.0))
	if _want(["garden_pool"]):
		await _fp_at("garden_pool", Vector3(5.2, 0, 3.6), Vector3(7.6, 0.1, 1.4))
	if _want(["garden_third"]):
		m.set_third_person(true)
		await _fp_at("garden_third", Vector3(5.5, 0, 5.6), Vector3(12, 1.0, 2.0))
		m.set_third_person(false)
	if _want(["garden_hold", "garden_bad"]):
		G.shed = [{"id": "henstatue", "c": 3}]
		m.garden.plot.fetch(0)
		for i in range(6):
			await _fp_at("" if i < 5 else "garden_hold", Vector3(3.0, 0, -9.0), Vector3(7.4, 0.0, -10.4))
		await _fp_at("garden_bad", Vector3(3.0, 0, -9.0), Vector3(6.2, 0.0, -4.0))
		m.garden.plot.cancel()
		m.garden.plot.stop()
	if _want(["page_garden"]):
		m.hud.open("garden")
		await _frames(12)
		await _shot("page_garden")
		m.hud.close_modal()
	if _want(["garden_night"]):
		await _event_day(3, 21.5)
		await _frames(40)
		await _fp_at("garden_night", Vector3(3.0, 0, 9.5), Vector3(13, 0.5, 2.0))
	if _want(["garden_winter"]):
		await _event_day(23, 11.0)
		await _frames(20)
		await _fp_at("garden_winter", Vector3(2.8, 0, -4.5), Vector3(11, 0.6, 3.5))
	G.garden = []
	G.shed = []
	m.garden.furnish()

func _kitchen_shots() -> void:
	var names := ["page_kitchen", "page_kitchen2", "supper", "supper_feast", "lunch_tag"]
	if not only.is_empty() and names.filter(func(n): return n in only).is_empty():
		return
	m.hud.close_modal()
	await _event_day(3, 18.0)
	var h: Node3D = m.home
	var o: Vector3 = h.position
	G._load_home({})
	h.furnish()
	m.enter_room(h)
	for k in ["egg", "milk", "wheat", "mushroom", "potato", "carrot"]:
		G.inv[k] = 6
	G.xp = G.xp_for(5) + 10.0
	G.fish_log = {"perch": {"n": 2, "best": 20.0}, "trout": {"n": 1, "best": 30.0}, "rudd": {"n": 1, "best": 12.0}, "bream": {"n": 1, "best": 22.0}}
	G.cook(G.recipe("omelette"))
	G.cook(G.recipe("pancakes"), true)
	G.cook(G.recipe("pancakes"))
	m.hud.dish = "pancakes"
	await _frames(20)
	if _want(["supper"]):
		await _fp_at("supper", o + Vector3(1.6, 0, 1.6), o + Vector3(3.6, 0.8, 0.9))
	if _want(["supper_feast"]):
		G.served = "feast"
		await _fp_at("supper_feast", o + Vector3(2.2, 0, 1.5), o + Vector3(3.6, 0.8, 0.9))
	m.hud.open("home", "Kitchen")
	await _frames(12)
	if _want(["page_kitchen"]):
		await _shot("page_kitchen")
	m.hud.scroll.scroll_vertical = 520
	await _frames(6)
	if _want(["page_kitchen2"]):
		await _shot("page_kitchen2")
	m.hud.close_modal()
	m.leave_room()
	if _want(["lunch_tag"]):
		await _fp_at("lunch_tag", Vector3(4, 0, -12), Vector3(0, 2, -30))
	G._load_cookbook({})

func _furniture_shots() -> void:
	var names := ["furn_start", "furn_hold", "furn_bad", "furn_wall", "furn_full", "furn_full2", "furn_full3", "furn_night", "furn_third", "page_furniture", "page_furniture_walls"]
	if not only.is_empty() and names.filter(func(n): return n in only).is_empty():
		return
	var h: Node3D = m.home
	var a: Arrange = h.arrange
	m.hud.close_modal()
	await _event_day(3, 11.0)
	G.money = 5000.0
	G._load_home({})
	h.furnish()
	m.enter_room(h)
	await _frames(20)
	var o: Vector3 = h.position
	if _want(["furn_start"]):
		await _fp_at("furn_start", o + Vector3(1.4, 0, 2.7), o + Vector3(-2.2, 0.9, -2.0))
	if _want(["furn_hold", "furn_bad", "furn_wall"]):
		G.attic = [{"id": "sofa", "c": 1}, {"id": "landscape", "c": 0}]
		a.fetch(0)
		for i in range(8):
			await _fp_at("" if i < 7 else "furn_hold", o + Vector3(1.2, 0, 2.4), o + Vector3(-1.0, 0.0, 0.4))
		await _fp_at("furn_bad", o + Vector3(1.2, 0, 2.4), o + Vector3(3.0, 0.0, 0.6))
		a.cancel()
		a.fetch(0)
		await _fp_at("furn_wall", o + Vector3(1.6, 0, 0.6), o + Vector3(5.6, 1.9, 1.2))
		a.stop()
	if _want(["furn_full", "furn_full2", "furn_full3", "furn_night", "furn_third"]):
		G._load_home({"home": [
			{"id": "bed", "x": -4.15, "z": -2.45, "t": 0, "c": 2}, {"id": "night", "x": -5.18, "z": -1.05, "t": 0, "c": 2}, {"id": "mirror", "x": -2.1, "z": 3.7, "t": 4, "c": 2},
			{"id": "dogbed", "x": 1.9, "z": -2.6, "t": 0, "c": 1}, {"id": "hearthrug", "x": 0, "z": -1.15}, {"id": "ovalrug", "x": -2.35, "z": -0.75, "t": 0, "c": 1}, {"id": "runner", "x": 0, "z": 1.7, "t": 2, "c": 1},
			{"id": "sofa", "x": -1.6, "z": -0.6, "t": 2, "c": 1}, {"id": "rocker", "x": 1.7, "z": -1.2, "t": 6, "c": 2}, {"id": "sidetable", "x": -2.0, "z": 0.9, "t": 0, "c": 2}, {"id": "floorlamp", "x": -2.3, "z": -3.6, "t": 0, "c": 1},
			{"id": "table", "x": 3.6, "z": 0.7, "t": 2, "c": 1}, {"id": "piano", "x": 5.2, "z": 2.9, "t": 6, "c": 2}, {"id": "gramophone", "x": 3.2, "z": 3.8, "t": 4, "c": 1}, {"id": "clock", "x": -5.33, "z": 2.9, "t": 2, "c": 2}, {"id": "tank", "x": -3.5, "z": 3.85, "t": 4, "c": 3},
			{"id": "tree", "x": -5.1, "z": 3.75, "t": 0, "c": 4}, {"id": "rockinghorse", "x": -3.2, "z": 1.9, "t": 1, "c": 0}, {"id": "easel", "x": 4.2, "z": 3.4, "t": 4, "c": 2}, {"id": "roundrug", "x": -3.4, "z": 1.7, "t": 0, "c": 1},
			{"id": "landscape", "w": 3, "x": 1.0, "z": 2.0, "c": 1}, {"id": "cuckoo", "w": 1, "x": -1.6, "z": 2.3, "c": 0}, {"id": "bunting", "w": 1, "x": -3.7, "z": 2.9, "c": 0}, {"id": "shelf", "w": 2, "x": 3.3, "z": 2.75, "c": 2}, {"id": "sconce", "w": 0, "x": -2.1, "z": 2.0, "c": 1}, {"id": "hen", "w": 2, "x": -2.45, "z": 2.5, "c": 2}]})
		h.furnish()
		await _frames(8)
		for v in [["furn_full", Vector3(1.6, 0, 2.6), Vector3(-2.2, 0.9, -1.8)], ["furn_full2", Vector3(0.6, 0, -0.9), Vector3(-3.6, 1.0, 3.6)], ["furn_full3", Vector3(-0.6, 0, -1.4), Vector3(4.4, 0.9, 2.4)]]:
			if _want([v[0]]):
				await _fp_at(v[0], o + v[1], o + v[2])
		if _want(["furn_night"]):
			G.time = 21.0 * 60.0
			await _fp_at("furn_night", o + Vector3(1.6, 0, 2.6), o + Vector3(-2.2, 0.9, -1.8))
			G.time = 11.0 * 60.0
		if _want(["furn_third"]):
			G.attic = [{"id": "armchair", "c": 3}]
			m.set_third_person(true)
			m.player.global_position = o + Vector3(1.0, 0, 2.2)
			m.yaw = 0.35
			m.pitch = 0.35
			a.fetch(0)
			await _frames(30)
			await _shot("furn_third")
			a.stop()
			m.set_third_person(false)
	for p in [["page_furniture", 0], ["page_furniture_walls", 100000]]:
		if _want([p[0]]):
			G.attic = [{"id": "sofa", "c": 1}, {"id": "tank", "c": 0}]
			m.hud.open("home", "Furniture")
			await _frames(4)
			m.hud.scroll.scroll_vertical = p[1]
			await _shot(p[0])
			m.hud.close_modal()
	G._load_home({})
	h.furnish()
	m.leave_room()
