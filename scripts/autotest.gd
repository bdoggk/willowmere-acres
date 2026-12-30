extends Node
## Automated smoke test. Run with: godot --path . -- --autotest

var m: Node

func _ready() -> void:
	m = get_parent()
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _drive_to(p: Vector3, max_t: float = 20.0) -> void:
	var t := 0.0
	var tr: CharacterBody3D = m.tractor
	while t < max_t:
		var to := p - tr.global_position
		to.y = 0
		if to.length() < 2.0:
			break
		var want := atan2(to.x, to.z)
		var diff := wrapf(want - tr.heading, -PI, PI)
		tr.heading = want if absf(diff) < 0.2 else tr.heading + signf(diff) * 0.15
		tr.drive(1.0, 0.0, 1.0 / 30.0)
		m._tractor_work()
		m._tractor_services(1.0 / 30.0)
		t += 1.0 / 30.0
		if int(t * 30) % 3 == 0:
			await get_tree().process_frame

func _sweep(imp: String) -> void:
	var tr: CharacterBody3D = m.tractor
	tr.set_imp(imp)
	tr.lowered = true
	var f: Dictionary = G.field_def("A")
	var x0: float = f["x0"]
	var z0: float = f["z0"]
	var w := float(f["cw"]) * G.CELL
	var h := float(f["ch"]) * G.CELL
	var lane := 0
	var x := x0 + 2.5
	while x < x0 + w:
		var a := Vector3(x, 0, z0 - 2.0)
		var b := Vector3(x, 0, z0 + h + 2.0)
		if lane % 2 == 1:
			var tmp := a
			a = b
			b = tmp
		tr.lowered = false
		await _drive_to(a)
		tr.lowered = true
		await _drive_to(b, 30.0)
		x += 5.0
		lane += 1
	tr.lowered = false

func _count(state: int) -> int:
	var n := 0
	for c in G.cells["A"]:
		if int(c["s"]) == state:
			n += 1
	return n

func _run() -> void:
	print("AUTOTEST start")
	m.start_game(false)
	await _wait(0.3)
	m.hud.close_modal()
	m._enter_tractor()
	print("driving=", m.driving)
	G.seeds["wheat"] = 500
	await _sweep("plow")
	print("plowed cells: ", _count(1), " / ", G.cells["A"].size())
	await _sweep("seeder")
	print("planted cells: ", _count(2), " seeds left: ", G.seeds["wheat"])
	G.imps["sprayer"] = true
	await _sweep("sprayer")
	var wet := 0
	for c in G.cells["A"]:
		if c["w"]:
			wet += 1
	print("watered cells: ", wet, " fuel: ", G.fuel)
	for d in range(4):
		for c in G.cells["A"]:
			if int(c["s"]) == 2:
				c["w"] = true
		G.time = 22 * 60
		m.sleep()
		m.hud.close_modal()
		await _wait(0.05)
	var ripe := 0
	for c in G.cells["A"]:
		if G.is_ripe(c):
			ripe += 1
	print("day ", G.day, " season ", G.season_name(), " ripe cells: ", ripe)
	await _sweep("harvester")
	print("hopper: ", G.hopper, " stubble: ", _count(3))
	await _drive_to(Vector3(-20, 0, -17), 30.0)
	await _drive_to(Vector3(44, 0, -17), 30.0)
	await _drive_to(m.SILO + Vector3(0, 0, 8), 30.0)
	print("tractor at ", m.tractor.global_position)
	for i in range(120):
		m._tractor_services(1.0 / 30.0)
	print("after unload hopper=", G.hopper_total(), " wheat in storage=", G.inv["wheat"], " fuel=", G.fuel)
	await _drive_to(m.PUMP + Vector3(0, 0, 4), 30.0)
	m.tractor.speed = 0.0
	for i in range(120):
		m._tractor_services(1.0 / 30.0)
	print("after refuel fuel=", G.fuel, " money=", G.money)
	m.tractor.speed = 0.0
	m._exit_tractor()
	var before := G.money
	G.sell("wheat", 99999)
	print("sold wheat: money ", before, " -> ", G.money)
	for kind in ["market", "home", "coop", "barn", "silo", "help", "report"]:
		m.hud.open(kind)
		await _wait(0.05)
		for t in ["Sell", "Buy", "Machines & land", "Rosa", "Rest", "Kitchen", "Decorate", "Journal"]:
			if m.hud.tabs_box.visible:
				m.hud.cur_tab = t
				m.hud.refresh()
				await _wait(0.02)
		m.hud.close_modal()
	G.money = 99999
	for d in G.DECOR:
		G.buy_decor(d["id"], int(d["price"]))
	G.set_paint("b9c8a4")
	G.buy_cow()
	G.buy_chicken()
	G.buy_field("B")
	await _wait(0.1)
	print("decor ", G.decor.size(), " cows ", m.cows.size(), " hens ", m.hens.size(), " field B owned ", G.owned.get("B", false))
	print("rosa: ", G.talk_rosa().substr(0, 40))
	# order board: fill, deliver, reputation, save/load round trip
	G.orders = []
	G.fill_orders(true)
	var whos := G.orders.map(func(o): return o["who"])
	var o0: Dictionary = G.orders[0]
	for it in o0["items"]:
		G.inv[it] = int(o0["items"][it]) + 1
	var m0 := G.money
	var r0 := G.reputation
	var n0 := G.orders.size()
	G.deliver_order(0)
	print("ORDERS board ", n0, " from ", whos, " (all different: ", whos.size() == whos.duplicate().reduce(func(acc, w): return acc if w in acc else acc + [w], []).size(), ") | delivered '", G.order_text(o0), "' +$", G.money - m0, " (reward ", o0["reward"], ") rep ", r0, " -> ", G.reputation, " left ", G.orders.size())
	var o1: Dictionary = G.orders[0]
	var it1: String = o1["items"].keys()[0]
	G.inv[it1] = int(o1["items"][it1]) + 5
	G.sell_everything()
	print("ORDERS sell everything keeps ", G.inv[it1], " ", it1, " for the order (needs ", G.order_reserve()[it1], ")")
	G.save_game()
	var saved_orders := JSON.stringify(G.orders)
	G.orders = []
	G.load_game()
	print("ORDERS survive save/load: ", JSON.stringify(G.orders) == saved_orders, " | board notes ", m.board_notes.get_child_count() > 0)
	m.hud.open("orders")
	await _wait(0.1)
	print("ORDERS menu rows: ", m.hud.content.get_child_count())
	m.hud.close_modal()
	# hand tools
	m.player.global_position = Vector3(-50, 0, -14)
	m.yaw = PI          # look along +z, into the field
	m.pitch = 0.75      # and down at the plot in front
	await _wait(0.1)
	var ap: Vector3 = m.aim_point()
	var aimed: Dictionary = m._cell_at(ap)
	print("FP aim point ", snappedf(Vector2(ap.x + 50, ap.z + 14).length(), 0.1), " m ahead, plot under the dot: ", not aimed.is_empty())
	var states := []
	for tl in [1, 2, 3, 4, 0]:
		m.tool = tl
		m.tool_cd = 0
		m._use_tool()
		var c: Dictionary = G.cells[aimed["f"].fid][aimed["i"]]
		states.append("%d%s%s" % [c["s"], "w" if c["w"] else "", "f" if c["f"] != "" else ""])
	print("hand tools on the aimed plot (state after hoe, seeds, can, fertilizer, hands): ", states)
	m._start_fishing()
	m.fishing = {"state": "bite", "t": 1.0}
	G.say("Something's biting! Press A!")
	m._reel()
	var stale := 0
	for p in m.hud.toasts.get_children():
		if not p.is_queued_for_deletion() and (p.get_child(0) as Label).text.begins_with("Something's biting"):
			stale += 1
	print("fish: ", G.fish_count(), " bite message left after the catch: ", stale)
	# season roll to winter
	G.day = 20
	for d in range(2):
		G.time = 1560
		m._process(0.016)
		m.hud.close_modal()
	print("passed out ok, day ", G.day, " season ", G.season_name(), " weather ", G.weather)
	# skills: XP, levels, unlock rules, effects
	print("xp so far ", int(G.xp), " level ", G.level(), " points ", G.skill_points())
	var p0 := G.price("wheat")
	G.xp = G.xp_for(6)
	print("blocked (needs req): ", G.skill_block("bountiful"))
	for sk in ["green_thumb", "deep_roots", "bountiful", "hearty_cook", "silver_tongue"]:
		print("learn ", sk, " -> ", G.unlock_skill(sk))
	print("no points left: ", G.skill_block("rich_soil"), " | price wheat ", snappedf(p0, 0.01), " -> ", snappedf(G.price("wheat"), 0.01), " | yield x", G.yield_mult())
	# seeds & soil: crops and fertilizers locked behind skills
	print("carrot unlocked before: ", G.crop_unlocked("carrot"), " | unlocked crops ", G.unlocked_crops())
	var mb := G.money
	G.buy_seeds("carrot", 10)
	print("buy locked seeds blocked: ", G.money == mb, " seeds ", G.seeds["carrot"])
	print("learn seed_carrot -> ", G.unlock_skill("seed_carrot"), " carrots now ", G.crop_unlocked("carrot"), " free seeds ", G.seeds["carrot"])
	print("learn compost -> ", G.unlock_skill("compost"), " ferts ", G.unlocked_ferts(), " sel ", G.sel_fert, " bags ", G.ferts["compost"])
	print("golden tonic blocked: ", G.skill_block("golden_tonic"))
	var fa: Node3D = m.fields[0]
	var d0 := G.day
	G.day = 1
	if fa:
		var ci := 5
		G.cells["A"][ci].merge(G.blank_cell(), true)
		G.cells["A"][ci]["s"] = 1
		G.sel_seed = "carrot"
		print("plant carrot: ", fa.act(ci, "seed"), " fert compost: ", fa.act(ci, "fert"), " cell f=", G.cells["A"][ci]["f"])
		G.cells["A"][ci]["g"] = 99.0
		print("carrot harvest ", fa.take_harvest(ci))
	G.day = d0
	# pigs and sheep
	G.money += 5000
	G.buy_pig()
	G.buy_pig()
	G.buy_sheep()
	G.buy_sheep()
	G.buy_sheep()
	m._apply_all()
	print("pigs ", G.pigs, " sheep ", G.sheep, " spawned ", m.pigs.size(), "/", m.flock.size())
	G.feed = 50
	for i in range(4):
		G.new_day(false)
	print("after 4 days: truffles waiting ", G.truffle_wait, " wool ready ", G.wool_ready(), " feed left ", G.feed)
	var wb := int(G.inv["wool"])
	G.shear_sheep()
	G.collect_truffles()
	G.scratch_pigs()
	print("sheared wool +", int(G.inv["wool"]) - wb, " truffles ", G.inv["truffle"], " wool price ", snappedf(G.price("wool"), 0.01))
	m.hud.open("sty")
	m.hud.open("fold")
	m.hud.close_modal()
	# item wheel: unlocked seeds/fertilizers show up as slots
	m.open_wheel()
	var we: Array = m.hud.wheel.entries
	var ids := []
	for e in we:
		ids.append(e["id"])
	print("wheel open ", m.hud.wheel.visible, " paused ", m.hud.is_open(), " slots ", ids)
	m.hud.wheel.hover = ids.find("fert:compost")
	m._apply_wheel(m.hud.wheel.close_wheel())
	print("wheel picked: tool ", m.tool, " fert ", G.sel_fert, " closed ", not m.hud.wheel.visible)
	m.open_wheel()
	m.hud.wheel.hover = ids.find("seed:carrot")
	m._apply_wheel(m.hud.wheel.close_wheel())
	print("wheel picked: tool ", m.tool, " seed ", G.sel_seed)
	m.toggle_journal("skills")
	m.hud.journal.select_skill("rich_soil")
	m.hud.journal.cycle_tab(1)
	m.hud.journal.cycle_tab(1)
	print("journal open ", m.hud.journal.visible, " tab ", m.hud.journal.tab, " paused ", m.hud.is_open())
	m.toggle_journal()
	print("journal closed ", not m.hud.journal.visible)
	await _pad_tests()
	m.store_positions()
	G.save_game()
	var ok := G.load_game()
	print("save/load ", ok, " day ", G.day, " money ", G.money, " skills ", G.skills, " xp ", int(G.xp))
	await _woodwork_tests()
	await _life_tests()
	await _mail_tests()
	await _fair_tests()
	_goal_tests()
	_fish_tests()
	await _extras_tests()
	print("AUTOTEST done")
	get_tree().quit()

# ---------------------------------------------------------------- controller
func _btn(b: int) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = down
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame

func _axis(a: int, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = a
	ev.axis_value = v
	Input.parse_input_event(ev)
	await get_tree().process_frame

func _focus_text() -> String:
	var f := m.get_viewport().gui_get_focus_owner()
	return "none" if f == null else (f.text if f is Button else f.get_class())

func _pad_tests() -> void:
	if m.driving:
		m._exit_tractor()
	m.hud.close_modal()
	await _wait(0.2)
	print("PAD mode at start (no controller): ", G.pad)
	# walk forward with the left stick
	var p0: Vector3 = m.player.global_position
	await _axis(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(0.6)
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	print("PAD walk: pad mode ", G.pad, " moved ", snappedf(p0.distance_to(m.player.global_position), 0.1), " m, prompt key ", G.k("E"))
	# gentle push walks slower
	p0 = m.player.global_position
	await _axis(JOY_AXIS_LEFT_Y, -0.45)
	await _wait(0.6)
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	print("PAD gentle walk moved ", snappedf(p0.distance_to(m.player.global_position), 0.1), " m")
	# look around with the right stick
	var y0: float = m.yaw
	await _axis(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.3)
	await _axis(JOY_AXIS_RIGHT_X, 0.0)
	print("PAD look: yaw changed ", snappedf(y0 - m.yaw, 0.01))
	# click the right stick: third person and back
	await _btn(JOY_BUTTON_RIGHT_STICK)
	await _wait(1.5)
	print("PAD third person: on ", G.third_person, " | camera behind farmer ", snappedf(m.cam.global_position.distance_to(m.player.global_position), 0.5), " m | body shown ", not m.player.first_person, " hands hidden ", not m.player.vm["holder"].visible)
	var aim: Vector3 = m.aim_point() - m.player.global_position
	print("PAD third person aim: ", snappedf(Vector2(aim.x, aim.z).length(), 0.1), " m, in front ", aim.normalized().dot(Vector3(-sin(m.yaw), 0, -cos(m.yaw))) > 0.95)
	await _btn(JOY_BUTTON_RIGHT_STICK)
	await _wait(0.2)
	print("PAD back to first person: ", not G.third_person and m.player.first_person and m.player.vm["holder"].visible)
	# look up and down: pitch is limited so you can't flip over
	await _axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _wait(2.0)
	await _axis(JOY_AXIS_RIGHT_Y, 0.0)
	var p_up: float = m.pitch
	await _axis(JOY_AXIS_RIGHT_Y, 1.0)
	await _wait(2.5)
	await _axis(JOY_AXIS_RIGHT_Y, 0.0)
	print("PAD look up/down: pitch ", snappedf(p_up, 0.01), " .. ", snappedf(m.pitch, 0.01), " | camera at eye height: ", snappedf(m.cam.global_position.y, 0.1), " hands shown: ", m.player.vm["holder"].visible)
	# LB / RB tools
	m._pick_slot(0)
	await _btn(JOY_BUTTON_RIGHT_SHOULDER)
	var t1: int = m.tool
	await _btn(JOY_BUTTON_LEFT_SHOULDER)
	await _btn(JOY_BUTTON_LEFT_SHOULDER)
	print("PAD tools: RB -> ", t1, ", LB LB -> ", m.tool)
	# Y next seed
	var s0: String = G.sel_seed
	m._pick_slot(2)
	await _btn(JOY_BUTTON_Y)
	print("PAD Y: seed ", s0, " -> ", G.sel_seed)
	# hold LT, aim up with the right stick, let go
	await _axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	var wopen: bool = m.hud.wheel.visible
	await _axis(JOY_AXIS_RIGHT_Y, -1.0)
	await _wait(0.1)
	var hov: int = m.hud.wheel.hover
	await _axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	print("PAD wheel: opened ", wopen, " aimed slice ", hov, " closed ", not m.hud.wheel.visible, " tool now ", m.tool)
	# Start: settings menu, a button is selected, d-pad moves, RB switches tab, B closes
	await _btn(JOY_BUTTON_START)
	await _wait(0.1)
	var f1 := _focus_text()
	await _btn(JOY_BUTTON_RIGHT_SHOULDER)
	await _wait(0.1)
	var tab1: String = m.hud.cur_tab
	var f2 := _focus_text()
	await _btn(JOY_BUTTON_DPAD_RIGHT)
	await _wait(0.1)
	var f3 := _focus_text()
	print("PAD menu: open ", m.hud.modal.visible, " focus '", f1, "' | RB -> tab ", tab1, " focus '", f2, "' | d-pad right -> '", f3, "'")
	# A presses the focused button: on Graphics the first row is quality, so pressing changes it
	var g0: int = G.gfx
	await _btn(JOY_BUTTON_A)
	await _wait(0.1)
	print("PAD A pressed: gfx ", g0, " -> ", G.gfx, " focus still '", _focus_text(), "'")
	G.gfx = g0
	G.save_settings()
	m.apply_gfx()
	await _btn(JOY_BUTTON_B)
	print("PAD B closed menu: ", not m.hud.modal.visible)
	# Android Back acts like B (and doesn't quit)
	await _wait(0.5)
	await _btn(JOY_BUTTON_START)
	m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _wait(0.6)
	print("PAD android back closed menu: ", not m.hud.modal.visible, " still running")
	# Select: journal; LT/RT branch, d-pad moves the selection, B closes
	await _btn(JOY_BUTTON_BACK)
	m.hud.journal.set_tab("skills")
	var br0: String = m.hud.journal.branch
	await _axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	var br1: String = m.hud.journal.branch
	var sel0: String = m.hud.journal.sel
	await _btn(JOY_BUTTON_DPAD_DOWN)
	var sel1: String = m.hud.journal.sel
	await _axis(JOY_AXIS_LEFT_X, 1.0)
	await _wait(0.05)
	await _axis(JOY_AXIS_LEFT_X, 0.0)
	print("PAD journal: open ", m.hud.journal.visible, " branch ", br0, " -> ", br1, " | sel ", sel0, " -> d-pad down ", sel1, " -> stick right ", m.hud.journal.sel)
	await _btn(JOY_BUTTON_B)
	print("PAD journal closed: ", not m.hud.journal.visible)
	# X gets into the tractor when standing next to it, A lowers the implement, X gets out
	m.player.global_position = m.tractor.global_position + Vector3(2.2, 0, 0)
	m.yaw = PI / 2   # looking at the tractor (it's to the -x side)
	await _wait(0.2)
	await _btn(JOY_BUTTON_X)
	var in_t: bool = m.driving
	var low0: bool = m.tractor.lowered
	await _btn(JOY_BUTTON_A)
	print("PAD tractor: got in ", in_t, " A toggled implement ", low0, " -> ", m.tractor.lowered)
	var tp0: Vector3 = m.tractor.global_position
	await _axis(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(0.8)
	await _axis(JOY_AXIS_LEFT_Y, 0.0)
	print("PAD drive moved ", snappedf(tp0.distance_to(m.tractor.global_position), 0.1), " m | third-person camera ", snappedf(m.cam.global_position.distance_to(m.tractor.global_position), 0.1), " m from the tractor, hands hidden: ", not m.player.vm["holder"].visible)
	await _wait(1.5)
	await _btn(JOY_BUTTON_X)
	print("PAD got out: ", not m.driving)
	await _tractor_walk_test()
	# any key switches back to keyboard text
	var kev := InputEventKey.new()
	kev.physical_keycode = KEY_F12
	kev.pressed = true
	Input.parse_input_event(kev)
	await get_tree().process_frame
	print("PAD key press -> pad mode ", G.pad, " prompt key ", G.k("E"))


## Walks straight at the parked tractor from every side, holding only "forward":
## the farmer should slip round it each time. Also hops out next to a wall.
func _tractor_walk_test() -> void:
	var was: Vector3 = m.tractor.global_position
	var was_h: float = m.tractor.rotation.y
	var was_p: Vector3 = m.player.global_position
	var spot := Vector3(-48, 0, -14)
	m.tractor.global_position = spot
	var ok := 0
	var tries := 0
	var worst := 0.0
	for turn in [0.0, 0.6]:
		m.tractor.rotation.y = turn
		for k in range(8):
			for off in [-0.9, 0.0, 0.9]:
				var d := Vector3(sin(k * PI / 4.0), 0, cos(k * PI / 4.0))
				m.player.global_position = spot - d * 5.0 + Vector3(d.z, 0, -d.x) * off
				await get_tree().physics_frame
				var t := 0.0
				while t < 4.0 and (m.player.global_position - spot).dot(d) < 3.6:
					m.player.walk(d, false, 1.0 / 60.0)
					t += 1.0 / 60.0
				tries += 1
				worst = maxf(worst, t)
				if t < 4.0:
					ok += 1
	print("TRACTOR walk round: ", ok, " of ", tries, " got past, slowest ", snappedf(worst, 0.1), " s | all ok ", ok == tries)
	# left side of the tractor hard against the farmhouse wall
	m.tractor.rotation.y = 0.0
	m.tractor.global_position = m.HOUSE + Vector3(6.0 + 1.5, 0, 0)
	await get_tree().physics_frame
	var out: Vector3 = m._beside_tractor()
	print("TRACTOR hop out by the wall lands on the free side: ", out.x > m.tractor.global_position.x)
	m.tractor.global_position = was
	m.tractor.rotation.y = was_h
	m.player.global_position = was_p
	await get_tree().process_frame
	G.save_game()
	var d0 := G.day
	G.day = 9
	m.hud._new_farm()
	print("TITLE new farm asks first when there is one to lose: ", G.day == 9 and m.hud.new_sure == 1)
	m.hud.new_sure = 0
	G.day = d0

## Woodcutting, the workbench projects and the greenhouse.
func _woodwork_tests() -> void:
	var ww: Node3D = m.woodwork
	m.hud.close_modal()
	G.energy = 100.0
	# walk up to a woodlot tree and look at it: the prompt should offer to chop it
	var tp: Vector3 = ww.pts[0][0]
	m.player.global_position = Vector3(tp.x, 0, tp.z + 1.7)
	m.yaw = 0.0
	m.pitch = 0.1
	await _wait(0.15)
	var lbl: String = m.cur_inter.get("label", "")
	var w0 := G.wood
	for k in range(3):
		ww.chop_cd = 0.0
		m.cur_inter["act"].call()
		await _wait(0.05)
	print("WOOD prompt '", lbl, "' | after 3 swings: tree growth ", G.trees[0], " lumber ", w0, " -> ", G.wood, " | axe in hand ", m.player.vm_kind == 5)
	await _wait(0.3)
	var lbl2: String = m.cur_inter.get("label", "")
	print("WOOD felled tree no longer offers a chop: ", lbl2 != "Chop down the tree", " ('", lbl2, "')")
	for k in range(int(G.chop_cfg("regrow_days"))):
		G._new_day_woodwork([], 0, false)
	print("WOOD regrown after ", int(G.chop_cfg("regrow_days")), " nights: ", G.trees[0])
	# workbench menu and building everything
	m.hud.open("build")
	await _wait(0.1)
	print("WOOD workbench rows: ", m.hud.content.get_child_count())
	m.hud.close_modal()
	G.wood = 200
	G.money = 20000.0
	var c0 := G.comfort()
	for pr in G.PROJECTS:
		G.build(pr["id"])
	await _wait(0.1)
	print("WOOD built ", G.built.keys(), " lumber left ", G.wood, " comfort ", c0, " -> ", G.comfort(), " | models ", ww.nodes.keys(), " | greenhouse beds shown ", m.fields[3].visible, " site hidden ", not ww.site.visible)
	# the greenhouse: sow out of season, and the frost can't reach it
	G.day = 21
	G.sel_seed = "wheat"
	G.seeds["wheat"] = 50
	var gh: Node3D = m.fields[3]
	var fa: Node3D = m.fields[0]
	G.cells["A"][0] = {"s": 1, "c": "", "g": 0.0, "w": false, "f": "", "d": false}
	var r_a: String = fa.act(0, "seed")
	var r_gh: String = gh.act(0, "seed")
	G.new_day(false)
	print("WOOD frost night: sowed field '", r_a, "' greenhouse '", r_gh, "' | now ", G.season_name(), ": field crop dead ", G.cells["A"][0]["d"], ", greenhouse crop dead ", G.cells["G"][0]["d"])
	G.cells["A"][1] = {"s": 1, "c": "", "g": 0.0, "w": false, "f": "", "d": false}
	G.sel_seed = "potato"
	G.seeds["potato"] = 5
	print("WOOD sowing potatoes in winter: field '", fa.act(1, "seed"), "' greenhouse '", gh.act(1, "seed"), "'")
	# honey, compost and the picnic
	G.honey_wait = 4
	var h0 := int(G.inv["honey"])
	G.collect_honey()
	G.compost_wait = 2
	var f0 := int(G.ferts["basic"])
	G.collect_compost()
	G.fun = 50.0
	G.picnic()
	print("WOOD honey +", int(G.inv["honey"]) - h0, " compost +", int(G.ferts["basic"]) - f0, " picnic fun ", G.fun)
	# save and load
	G.trees[2] = 0.5
	G.save_game()
	var keep := JSON.stringify([G.wood, G.trees, G.built])
	G.wood = 0
	G.built = {}
	G.load_game()
	m._apply_all()
	print("WOOD survives save/load: ", JSON.stringify([G.wood, G.trees, G.built]) == keep)

## Foraging, villagers and wildlife.
func _life_tests() -> void:
	var lf: Node3D = m.life
	G.day = 3
	G.weather = "sun"
	G.time = 10 * 60
	G.spawn_forage()
	m._apply_all()
	var kinds := G.forage.map(func(f): return f["k"])
	print("LIFE forage spots ", G.forage_spots.size(), " | today ", G.forage.size(), " finds: ", kinds)
	# walk up to a find, look down at it and pick it
	var f0: Dictionary = G.forage[0]
	var fp := Vector3(float(f0["x"]), 0, float(f0["z"]))
	m.player.global_position = fp + Vector3(0, 0, 1.3)
	m.yaw = 0.0
	m.pitch = 0.9
	await _wait(0.15)
	var lbl: String = m.cur_inter.get("label", "")
	var k0: String = f0["k"]
	var before: int = G.wood if k0 == "branch" else int(G.inv[k0])
	var n0 := G.forage.size()
	if not m.cur_inter.is_empty():
		m.cur_inter["act"].call()
	await _wait(0.1)
	var after: int = G.wood if k0 == "branch" else int(G.inv[k0])
	print("LIFE forage prompt '", lbl, "' picked ", k0, " ", before, " -> ", after, " | finds left ", n0, " -> ", G.forage.size(), " | model hidden ", not lf.forage_nodes[G.forage.size()].visible)
	# a villager at the stand mid-visit
	var v: Dictionary = lf.villagers[0]
	var path: Array = v["path"]
	G.time = float(v["t0"]) + lf._path_len(path) / lf.WALK + 10.0
	await _wait(0.1)
	var node: Node3D = v["node"]
	var at_stand: bool = node.visible and node.position.distance_to(path[-1]) < 0.1
	m.player.global_position = node.position + Vector3(0, 0, 1.5)
	m.yaw = 0.0
	m.pitch = 0.2
	await _wait(0.15)
	var vl: String = m.cur_inter.get("label", "")
	var fun0 := G.fun
	if not m.cur_inter.is_empty():
		m.cur_inter["act"].call()
	var menu: String = m.hud.cur_kind
	G.chat_villager(v["id"])
	print("LIFE villager ", v["id"], " at the stand ", at_stand, " | prompt '", vl, "' opens '", menu, "' | chat fun ", snappedf(fun0, 0.1), " -> ", snappedf(G.fun, 0.1), " friendship ", G.vfriend.get(v["id"], 0))
	# a gift they love
	var like: String = G.CUSTOMERS[v["id"]]["likes"][0]
	G.inv[like] = int(G.inv[like]) + 2
	m.hud.refresh()
	var rows: int = m.hud.content.get_child_count()
	G.give_gift(v["id"], like)
	var after_one := int(G.inv[like])
	G.give_gift(v["id"], like)
	print("LIFE gift ", like, " friendship ", G.vfriend.get(v["id"], 0), " (", G.friend_name(v["id"]), ") | second gift same day refused ", int(G.inv[like]) == after_one, " | menu rows ", rows)
	m.hud.close_modal()
	G.vfriend[v["id"]] = 30
	G.mail_sent = G.mail_sent.filter(func(k): return not String(k).begins_with("friend_"))
	var mn := G.mail.size()
	var keep_t := G.time
	G.new_day(false)
	G.time = keep_t
	G.weather = "sun"
	print("LIFE friend letter at 30: ", G.mail.slice(mn).map(func(l): return l["key"]).filter(func(k): return String(k).begins_with("friend_")))
	G.time = float(v["t0"]) - 30.0
	await _wait(0.1)
	print("LIFE villager hidden before the visit: ", not node.visible)
	# wildlife by day, fireflies at night
	G.time = 11 * 60
	await _wait(0.1)
	print("LIFE day: ducks ", lf.ducks[0].visible, " butterflies ", lf.butterflies[0]["node"].visible, " fireflies ", lf.fly_inst.visible)
	G.time = 22 * 60
	await _wait(0.1)
	print("LIFE night: butterflies ", lf.butterflies[0]["node"].visible, " fireflies ", lf.fly_inst.visible, " villagers out ", lf.villagers.filter(func(x): return x["node"].visible).size())
	G.save_game()
	var keep := JSON.stringify(G.forage)
	G.forage = []
	G.load_game()
	print("LIFE forage survives save/load: ", JSON.stringify(G.forage) == keep)

func _mail_tests() -> void:
	G.vfriend = {}
	G.mail = []
	G.mail_sent = []
	G.thanks_due = []
	G.next_chatter = 99
	G.day = 1
	G.time = 22 * 60
	var rep: Array = G.new_day(false)
	var wl: Array = rep.filter(func(r): return String(r).contains("mailbox"))
	print("MAIL day 2 letters ", G.mail.size(), " unread ", G.unread_mail(), " | report: ", wl)
	await _wait(0.6)
	print("MAIL flag raised ", m.mail_flag.rotation.x > 1.0)
	# walk up to the mailbox and open it
	m.player.global_position = m.MAILBOX + Vector3(0, 0, 1.4)
	m.yaw = 0.0
	m.pitch = 0.5
	await _wait(0.15)
	var lbl: String = m.cur_inter.get("label", "")
	var c0 := int(G.seeds.get("potato", 0))
	if not m.cur_inter.is_empty():
		m.cur_inter["act"].call()
	await _wait(0.1)
	print("MAIL prompt '", lbl, "' menu ", m.hud.cur_kind, " | read ", G.mail[0]["read"], " | potato seeds ", c0, " -> ", int(G.seeds.get("potato", 0)), " | rows ", m.hud.content.get_child_count())
	m.hud.close_modal()
	await _wait(0.6)
	print("MAIL flag lowered ", m.mail_flag.rotation.x < 0.1)
	# reopening never pays twice
	G.read_letter(0)
	print("MAIL gift once: ", int(G.seeds.get("potato", 0)) == c0 + 12)
	# a filled order brings a thank-you the next morning; a new season brings a season letter
	G.thanks_due = ["bakery"]
	G.day = 7
	var m0 := G.mail.size()
	G.new_day(false)
	var keys := G.mail.slice(m0).map(func(l): return l["key"])
	print("MAIL day 8 (summer) new letters ", keys)
	G.next_chatter = G.day
	m0 = G.mail.size()
	G.new_day(false)
	print("MAIL chatter ", G.mail.slice(m0).map(func(l): return l["key"]), " next due in ", G.next_chatter - G.day, " days")
	G.save_game()
	var keep := JSON.stringify(G.mail)
	G.mail = []
	G.load_game()
	print("MAIL survives save/load: ", JSON.stringify(G.mail) == keep, " (", G.mail.size(), " letters)")

func _fair_tests() -> void:
	var fr: Node3D = m.fair
	G.mail = []
	G.day = 4
	G.time = 22 * 60
	G.new_day(false)
	print("FAIR letter two days ahead: ", G.mail.map(func(l): return l["title"]))
	G.day = 7
	G.time = 10 * 60
	G.fair_entered = 0
	await _wait(0.2)
	print("FAIR day 7 is fair day ", G.is_fair_day(), " open ", G.fair_open(), " | day 6 ", G.is_fair_day(6), " day 14 ", G.is_fair_day(14), " | model shown ", fr.root.visible, " banner '", fr.banner.text, "'")
	var out := 0
	for v in m.life.villagers:
		if (v["node"] as Node3D).visible:
			out += 1
	print("FAIR villagers at the market at 10am: ", out, " of ", m.life.villagers.size())
	for k in G.ITEMS:
		G.inv[k] = 0
	G.inv["wheat"] = 5
	G.inv["egg"] = 2
	m.player.global_position = fr.SPOT + Vector3(0, 0, 2.2)
	m.yaw = 0.0
	m.pitch = 0.45
	await _wait(0.15)
	var lbl: String = m.cur_inter.get("label", "")
	G.enter_fair()
	print("FAIR prompt '", lbl, "' | 2 kinds refused: entered ", G.fair_entered == G.day)
	for k in ["potato", "honey", "mushroom", "trout"]:
		G.inv[k] = 1
	if not m.cur_inter.is_empty():
		m.cur_inter["act"].call()
	await _wait(0.1)
	var rows: int = m.hud.content.get_child_count()
	var cash := G.money
	G.enter_fair()
	print("FAIR menu '", m.hud.cur_kind, "' rows ", rows, " | 6 kinds won ", G.money - cash, " ribbons ", G.stats.get("ribbons", []), " | wheat left ", G.inv["wheat"], " honey left ", G.inv["honey"])
	m.hud.close_modal()
	cash = G.money
	G.enter_fair()
	print("FAIR second entry refused: ", G.money == cash)
	G.time = 21 * 60
	await _wait(0.2)
	print("FAIR closed at 9pm: model hidden ", not fr.root.visible, " prompt gone ", m.cur_inter.get("label", "") != "Fair judging table")
	G.day = 8
	G.time = 10 * 60
	await _wait(0.2)
	print("FAIR not on day 8: ", not fr.root.visible)
	G.save_game()
	G.fair_entered = 0
	G.load_game()
	print("FAIR survives save/load: ", G.fair_entered == 7, " ribbons ", G.stats.get("ribbons", []).size())

func _goal_tests() -> void:
	G.goals_done = []
	G.stats["harvested"] = 25
	G.stats["fish"] = 3
	var cash := G.money
	var rep: Array = G.new_day(false)
	var lines := rep.filter(func(r): return String(r).begins_with("Valley goal"))
	print("GOALS reached overnight: ", lines, " | paid ", G.money - cash >= 100.0, " | done ", G.goals_done)
	cash = G.money
	rep = G.new_day(false)
	print("GOALS pay once: ", rep.filter(func(r): return String(r).contains("First harvest")).is_empty())
	print("GOALS angler progress ", G.goal_value("fish"), " / 15 | gold ribbons ", G.goal_value("gold_ribbons"), " | fields ", G.goal_value("fields"))
	m.toggle_journal("stats")
	print("GOALS journal open on stats: ", m.hud.journal.visible)
	m.toggle_journal()
	G.save_game()
	var keep := G.goals_done.duplicate()
	G.goals_done = []
	G.load_game()
	print("GOALS survive save/load: ", G.goals_done == keep)

func _fish_tests() -> void:
	G.time = 12 * 60
	for d in [3, 17]:
		G.day = d
		var n := {}
		for i in range(4000):
			var k := G.roll_fish()
			n[k] = int(n.get(k, 0)) + 1
		print("FISH ", G.season_name(), " 4000 casts: ", n)
	G.day = 17
	G.stats["fish"] = 6
	print("FISH autumn order pool has pike: ", "pike" in G.order_pool(), " | golden carp sells for ", G.ITEMS["golden_carp"]["price"])

# ---------------------------------------------------------------- farm extras
## The preserves shed, the orchard, sprinklers and birthdays (scripts/extras.gd).
func _extras_tests() -> void:
	var ex: Node3D = m.woodwork.extras
	m.hud.close_modal()
	G.day = 1
	G.time = 600.0
	G.weather = "sun"
	G.wood = 100
	G.money = 20000.0
	# preserves shed: build it, load the cheese press, collect in the morning
	G.built.erase("preserves")
	G.build("preserves")
	await _wait(0.1)
	print("EXTRAS shed built ", G.built.get("preserves", false), " | model ", ex.shed != null, " | labels ", ex.station_labels.keys())
	G.orders = []
	G.inv["milk"] = 4
	G.inv["cheese"] = 0
	G.use_machine("cheese")
	print("EXTRAS cheese press loaded ", G.machine_state("cheese"), " | milk left ", G.inv["milk"])
	G.use_machine("cheese")
	print("EXTRAS second press while busy keeps milk: ", G.inv["milk"] == 0)
	G.new_day(false)
	print("EXTRAS morning: ready ", G.machine_state("cheese"))
	G.use_machine("cheese")
	print("EXTRAS collected cheese ", G.inv["cheese"], " (want 4) | press empty ", G.machine_state("cheese"))
	G.inv["blackberry"] = 11
	G.inv["strawberry"] = 0
	G.use_machine("jam")
	print("EXTRAS jam from blackberries: batches ", G.machine_state("jam")["in"], " (want 2) | berries left ", G.inv["blackberry"], " (want 1)")
	G.inv["honey"] = 2
	G.orders = [{"who": "inn", "items": {"honey": 2}, "due": G.day + 3, "reward": 100, "note": ""}]
	G.use_machine("keg")
	print("EXTRAS keg leaves honey kept for an order: ", G.inv["honey"] == 2 and int(G.machine_state("keg")["in"]) == 0)
	G.orders = []
	# the prompt in front of the cheese press
	m.player.global_position = ex.SHED + Vector3(-0.2, 0, float(ex.STATION_Z[0]))
	m.yaw = -PI / 2.0
	m.pitch = 0.2
	await _wait(0.15)
	print("EXTRAS shed prompt '", m.cur_inter.get("label", ""), "'")
	# orchard: plant (two presses), grow, pick in season
	G.day = 1   # spring
	var cash := G.money
	ex._plant(0)
	var after_one: bool = G.orchard[0].is_empty()
	ex._plant(0)
	print("EXTRAS first press only asks: ", after_one, " | planted ", not G.orchard[0].is_empty(), " | paid ", cash - G.money)
	for k in range(int(G.ORCHARD["grow_days"])):
		G.new_day(false)
	var grown_by := G.day
	G.day = 15  # autumn: apples
	G.new_day(false)
	ex.refresh()
	print("EXTRAS apple tree grown ", G.tree_grown(0), " by day ", grown_by, " | fruit ", G.orchard[0]["fruit"], " | shown ", (ex.trees[0]["tree"] as Node3D).visible, " | apples on the tree ", (ex.trees[0]["fruit"] as Array).filter(func(f): return (f as Node3D).visible).size())
	var apples := int(G.inv["apple"])
	G.pick_fruit(0)
	print("EXTRAS picked apples ", int(G.inv["apple"]) - apples, " | tree empty ", G.orchard[0]["fruit"] == 0, " | in order pool ", "apple" in G.order_pool())
	G.day = 21
	G.new_day(false)
	ex.refresh()
	print("EXTRAS winter: fruit dropped ", G.orchard[0]["fruit"] == 0, " | canopy hidden ", not (ex.trees[0]["canopy"] as Node3D).visible)
	G.day = 7
	G.new_day(false)
	# sprinklers on the Home field
	var c0: Dictionary = G.cells["A"][0]
	c0["s"] = 2
	c0["c"] = "wheat"
	c0["g"] = 0.0
	c0["d"] = false
	c0["w"] = false
	cash = G.money
	ex._install("A")
	ex._install("A")
	print("EXTRAS sprinklers in ", G.sprinkled.get("A", false), " | paid ", cash - G.money, " | watered now ", c0["w"], " | heads shown ", ex.sprinklers.has("A"))
	G.weather = "sun"
	G.day = 8
	G.new_day(false)
	c0 = G.cells["A"][0]
	print("EXTRAS watered next morning ", c0["w"], " | weather ", G.weather)
	G.time = 380.0
	print("EXTRAS spraying at 6:20 ", G.sprinklers_on() or G.weather == "rain")
	# birthdays: triple friendship on the day, the calendar shows it
	var bid := ""
	for id in G.BIRTHDAYS:
		if id != "rosa":
			bid = id
			break
	var b: Array = G.BIRTHDAYS[bid]
	G.day = int(b[0]) * 7 + int(b[1])
	G.gifted = {}
	G.vfriend[bid] = 0
	var like: String = G.CUSTOMERS[bid]["likes"][0]
	G.inv[like] = 1
	G.give_gift(bid, like)
	print("EXTRAS birthday gift for ", bid, ": friendship ", G.vfriend[bid], " (want ", G.FRIEND_GIFT * int(G.BDAY["gift_mult"]), ")")
	var cal := G.calendar_lines().filter(func(r): return String(r["text"]).contains("birthday"))
	print("EXTRAS calendar marks the birthday: ", cal.size() >= 1, " | coming up: ", G.upcoming(2))
	G.day = int(G.BIRTHDAYS["rosa"][0]) * 7 + int(G.BIRTHDAYS["rosa"][1])
	G.talked_day = 0
	var fr := G.friend
	var line := G.talk_rosa()
	print("EXTRAS Rosa's birthday cake: ", line.contains("birthday"), " | friendship +", G.friend - fr)
	ex.refresh()
	print("EXTRAS calendar board '", ex.cal_title.text, "'")
	# everything survives a save and load
	G.save_game()
	var keep_o: Array = G.orchard.duplicate(true)
	var keep_s: Dictionary = G.sprinkled.duplicate()
	G.load_game()
	print("EXTRAS save/load: orchard ", G.orchard == keep_o, " | sprinklers ", G.sprinkled == keep_s, " | data errors ", G.data_errors)
