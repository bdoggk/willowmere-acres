extends Node
## Bot playtester. A bot plays the real game through controller input (sticks and
## buttons, exactly like a player on a handheld) while a checker watches for bugs.
##
##   godot --path . --fixed-fps 30 -- --bots=farmer --days=3 --out=DIR [--seed=7]
##
## Personas: farmer (tractor and crops), rancher (animals, hand tools), life (home,
## fishing, skills, menus), chaos (random buttons and sticks, never sleeps).
## Writes DIR/report.json and, when there is a display, screenshots. The game only
## renders when a picture is taken, so runs are nearly as fast as headless.
## tools/run_bots.sh runs several bots and builds a report.

var m: Node
var out := ""
var persona := "farmer"
var days := 3
var seed_n := 1
var rng := RandomNumberGenerator.new()
var render := false
var dt := 1.0 / 30.0

var issues: Array = []
var issue_idx := {}
var shots: Array = []
var timeline: Array = []
var daily: Array = []
var wall_start := 0
var walk_grid: AStarGrid2D
var drive_grid: AStarGrid2D
const GRID := 97
var in_shot := false
var from_day := 0           # start on this day instead of the first (--from=)
var last_frame_us := 0
var last_day := 0
var check_n := 0
var no_focus_t := 0.0
var cur_task := "starting"
var counters := {"walks": 0, "walks_failed": 0, "drives": 0, "drives_failed": 0, "menu_presses": 0, "dpad_presses": 0, "buttons": 0}

# ================================================================= setup
func _ready() -> void:
	m = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--bots="):
			persona = a.substr(7)
		elif a.begins_with("--days="):
			days = int(a.substr(7))
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--from="):
			from_day = int(a.substr(7))
		elif a.begins_with("--seed="):
			seed_n = int(a.substr(7))
	rng.seed = seed_n * 7919 + persona.hash()
	seed(seed_n)
	render = DisplayServer.get_name() != "headless"
	DirAccess.make_dir_recursive_absolute(out)
	wall_start = Time.get_ticks_msec()
	if render:
		RenderingServer.render_loop_enabled = false
	_run.call_deferred()

func _log(msg: String) -> void:
	var line := "[day %d %s] %s" % [G.day, _clock(), msg]
	timeline.append(line)
	print("BOT ", persona, " ", line)

func _clock() -> String:
	var t := int(G.time) % 1440
	return "%02d:%02d" % [t / 60, t % 60]

## severity: "bug" (the game did something wrong), "possible" (worth a look),
## "bot" (the bot couldn't do something; probably the bot's fault).
func _issue(kind: String, severity: String, msg: String) -> void:
	var key := kind + "|" + msg
	if issue_idx.has(key):
		issues[issue_idx[key]]["count"] += 1
		return
	var pp: Vector3 = m.tractor.global_position if m.driving else m.player.global_position
	var it := {"kind": kind, "severity": severity, "msg": msg, "count": 1, "day": G.day, "time": _clock(),
		"pos": [snappedf(pp.x, 0.1), snappedf(pp.z, 0.1)], "task": cur_task, "shot": ""}
	issue_idx[key] = issues.size()
	issues.append(it)
	print("BOT ", persona, " ISSUE [", severity, "] ", kind, ": ", msg)
	if render and severity != "bot":
		var idx: int = issues.size() - 1
		var file := "issue_%02d.png" % idx
		issues[idx]["shot"] = file
		await _capture(file)

func _capture(file: String) -> void:
	if not render or in_shot:
		return
	in_shot = true
	RenderingServer.render_loop_enabled = true
	for i in range(8):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(out.path_join(file))
	RenderingServer.render_loop_enabled = false
	in_shot = false
	last_frame_us = Time.get_ticks_usec()

func _shot(name: String, caption: String) -> void:
	if not render:
		return
	var file := "%02d_%s.png" % [shots.size(), name]
	await _capture(file)
	shots.append({"file": file, "caption": caption, "day": G.day, "time": _clock(), "season": G.season_name()})

# ================================================================= input (real controller events)
func _axis(a: int, v: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = a
	ev.axis_value = v
	Input.parse_input_event(ev)

func _lstick(v: Vector2) -> void:
	_axis(JOY_AXIS_LEFT_X, v.x)
	_axis(JOY_AXIS_LEFT_Y, v.y)

func _rstick(v: Vector2) -> void:
	_axis(JOY_AXIS_RIGHT_X, v.x)
	_axis(JOY_AXIS_RIGHT_Y, v.y)

func _btn_event(b: int, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = b
	ev.pressed = down
	Input.parse_input_event(ev)

func _press(b: int) -> void:
	counters["buttons"] += 1
	_btn_event(b, true)
	await _frames(2)
	_btn_event(b, false)
	await _frames(2)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _wait(s: float) -> void:
	await _frames(maxi(1, int(s / dt)))

## A world direction (xz) as a left-stick position, using the camera like a player would.
func _move(d: Vector3) -> void:
	if d.length() < 0.01:
		_lstick(Vector2.ZERO)
		return
	var yaw: float = m.yaw
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	var right := Vector3(cos(yaw), 0, -sin(yaw))
	var v := Vector2(d.dot(right), -d.dot(fwd))
	_lstick(v.limit_length(1.0))

## First person: turn the view (right stick, like a player) until it looks at p.
## With ground=true, also tilt down so the aiming dot lands on p.
func _face(p: Vector3, ground: bool = false) -> void:
	for k in range(120):
		var pp: Vector3 = m.player.global_position
		var to := Vector2(p.x - pp.x, p.z - pp.z)
		var err := wrapf(atan2(-to.x, -to.y) - float(m.yaw), -PI, PI)
		var perr := 0.0
		if ground:
			perr = atan2(m.EYE, maxf(0.5, to.length())) - float(m.pitch)
		if absf(err) < 0.05 and absf(perr) < 0.05:
			break
		var rx := clampf(-err * 3.0, -1.0, 1.0)
		var ry := clampf(perr * 3.0, -1.0, 1.0)
		# the stick has a dead zone: small corrections still need a firm nudge
		if absf(err) >= 0.05:
			rx = signf(rx) * maxf(absf(rx), 0.3)
		else:
			rx = 0.0
		if absf(perr) >= 0.05:
			ry = signf(ry) * maxf(absf(ry), 0.3)
		else:
			ry = 0.0
		_rstick(Vector2(rx, ry))
		await get_tree().process_frame
	_rstick(Vector2.ZERO)
	await _frames(2)

## While walking, turn the view towards where you're going (people look ahead).
func _look_along(d: Vector3) -> void:
	var err := wrapf(atan2(-d.x, -d.z) - float(m.yaw), -PI, PI)
	_rstick(Vector2(clampf(-err * 2.0, -1.0, 1.0) if absf(err) > 0.2 else 0.0, 0.0))

# ================================================================= navigation grids
func _build_grids() -> void:
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	walk_grid = _make_grid(space, 0.45)
	drive_grid = _make_grid(space, 2.1)

func _make_grid(space: PhysicsDirectSpaceState3D, radius: float) -> AStarGrid2D:
	var g := AStarGrid2D.new()
	g.region = Rect2i(-GRID, -GRID, GRID * 2 + 1, GRID * 2 + 1)
	g.cell_size = Vector2(1, 1)
	g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	g.update()
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	q.shape = sh
	q.collision_mask = B.LAYER_SOLID
	for x in range(-GRID, GRID + 1):
		for z in range(-GRID, GRID + 1):
			q.transform = Transform3D(Basis(), Vector3(x, 0.9, z))
			if not space.intersect_shape(q, 1).is_empty():
				g.set_point_solid(Vector2i(x, z), true)
	return g

func _cell(g: AStarGrid2D, p: Vector3) -> Vector2i:
	var c := Vector2i(clampi(roundi(p.x), -GRID, GRID), clampi(roundi(p.z), -GRID, GRID))
	if not g.is_point_solid(c):
		return c
	for r in range(1, 8):
		for dx in range(-r, r + 1):
			for dz in range(-r, r + 1):
				var n := c + Vector2i(dx, dz)
				if g.is_in_boundsv(n) and not g.is_point_solid(n):
					return n
	return c

func _path(g: AStarGrid2D, from: Vector3, to: Vector3) -> Array:
	var ids := g.get_id_path(_cell(g, from), _cell(g, to))
	if ids.is_empty():          # on the bank of the pond: start from the dry side
		for k in range(24):
			ids = g.get_id_path(_cell(g, from + Vector3(1.5 + k / 8, 0, 0).rotated(Vector3.UP, k * PI / 4.0)), _cell(g, to))
			if not ids.is_empty():
				break
	var pts := []
	for i in range(1, ids.size()):
		pts.append(Vector3(ids[i].x, 0, ids[i].y))
	pts.append(Vector3(to.x, 0, to.z))
	return pts

## A walking route that goes round the parked tractor, wherever it stands right now.
func _walk_path(target: Vector3) -> Array:
	if m.neighbours.here != "":
		return [_flat(m.player.global_position), _flat(target)]   # open ground: no map needed
	var inv: Transform3D = m.tractor.global_transform.affine_inverse()
	var c := _flat(m.tractor.global_position)
	var added := []
	for x in range(roundi(c.x) - 5, roundi(c.x) + 6):
		for z in range(roundi(c.z) - 5, roundi(c.z) + 6):
			var n := Vector2i(x, z)
			var l := inv * Vector3(x, 0, z)
			if absf(l.x) < m.tractor.HALF.x + 0.5 and absf(l.z - m.tractor.MID_Z) < m.tractor.HALF.y + 0.5 and walk_grid.is_in_boundsv(n) and not walk_grid.is_point_solid(n):
				walk_grid.set_point_solid(n, true)
				added.append(n)
	var p := _path(walk_grid, m.player.global_position, target)
	for n in added:
		walk_grid.set_point_solid(n, false)
	# hemmed in by it: take the plain route and rely on slipping past
	return p if p.size() > 1 else _path(walk_grid, m.player.global_position, target)

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)

# ================================================================= walking and driving
func _walk_to(target: Vector3, tol: float = 1.3, max_s: float = 120.0) -> bool:
	if m.driving:
		await _get_out()
	if m.indoors:
		await _go_out()
	counters["walks"] += 1
	var day0 := G.day
	var path := _walk_path(target)
	if path.size() <= 1 and _flat(m.player.global_position).distance_to(_flat(target)) > 3.0:
		_issue("no_path", "bot", "No walking route to (%d, %d) from %s, away at %s" % [int(target.x), int(target.z), m.player.global_position.round(), m.neighbours.here])
	var i := 0
	var t := 0.0
	var check_t := 0.0
	var last_p: Vector3 = m.player.global_position
	var stuck := 0
	var detour_t := 0.0
	var detour := 0.0
	var jog := false
	while t < max_s:
		if G.day != day0 or not m.started:
			break
		if m.hud.is_open():
			await _close_all()
		var p := _flat(m.player.global_position)
		var remaining := p.distance_to(_flat(target))
		if remaining < tol:
			break
		if remaining > 18.0 and not jog:
			await _press(JOY_BUTTON_LEFT_STICK)
			jog = true
		while i < path.size() - 1 and p.distance_to(path[i]) < 1.1:
			i += 1
		var d: Vector3 = (path[i] - p).normalized()
		if detour_t > 0.0:
			d = d.rotated(Vector3.UP, detour)
			detour_t -= dt
		_move(d)
		_look_along(d)
		await get_tree().process_frame
		t += dt
		check_t += dt
		if check_t >= 1.5:
			check_t = 0.0
			var moved := _flat(m.player.global_position).distance_to(_flat(last_p))
			last_p = m.player.global_position
			if moved < 0.4:
				stuck += 1
				detour = (1 if rng.randf() < 0.5 else -1) * rng.randf_range(1.2, 1.9)
				detour_t = 0.9
				if stuck == 4:
					if p.distance_to(_flat(m.tractor.global_position)) < 4.5:
						_issue("stuck_tractor", "bot", "Walked into the parked tractor near (%d, %d), tractor at %s heading %.2f, going to %s from %s, path %d" % [int(p.x), int(p.z), m.tractor.global_position, m.tractor.heading, target, p, path.size()])
					else:
						_issue("stuck", "possible", "Player got stuck walking near (%d, %d) on the way to (%d, %d)" % [int(p.x), int(p.z), int(target.x), int(target.z)])
				if stuck >= 7:
					break
			else:
				if stuck > 0 and detour_t <= 0.0:
					path = _walk_path(target)
					i = 0
				stuck = maxi(0, stuck - 1)
	_lstick(Vector2.ZERO)
	_rstick(Vector2.ZERO)
	await _frames(3)
	var ok := _flat(m.player.global_position).distance_to(_flat(target)) < tol + 0.6
	if not ok:
		counters["walks_failed"] += 1
		if G.day == day0:
			_log("couldn't reach (%d, %d)" % [int(target.x), int(target.z)])
	return ok

func _drive_to(target: Vector3, tol: float = 3.0, max_s: float = 120.0, direct: bool = false) -> bool:
	counters["drives"] += 1
	var tr: Node3D = m.tractor
	var path: Array = [_flat(target)] if direct else _path(drive_grid, tr.global_position, target)
	var i := 0
	var t := 0.0
	var check_t := 0.0
	var last_p: Vector3 = tr.global_position
	var stuck := 0
	var reverse_t := 0.0
	var day0 := G.day
	while t < max_s and m.driving and G.day == day0:
		if m.hud.is_open():
			await _close_all()
		var tp := _flat(tr.global_position)
		var dist := tp.distance_to(_flat(target))
		if dist < tol:
			break
		# aim well ahead: the tractor turns in a ~5 m circle, so a point closer than
		# that can't be reached by steering alone and the bot would circle it forever
		while i < path.size() - 1 and tp.distance_to(path[i]) < 9.0:
			i += 1
		var look: Vector3 = path[i]
		var want := atan2(look.x - tp.x, look.z - tp.z)
		var err := wrapf(want - float(tr.heading), -PI, PI)
		if reverse_t <= 0.0 and absf(err) > 1.9 and tp.distance_to(look) < 11.0:
			reverse_t = 1.6   # target behind and close: back up while turning (three-point turn)
		var steer := clampf(err * 2.2, -1.0, 1.0)
		var thr := 1.0 if dist > 10.0 else 0.6
		if absf(err) > 1.3:
			thr = 0.45
		if reverse_t > 0.0:
			reverse_t -= dt
			_lstick(Vector2(steer, 0.8))
		else:
			_lstick(Vector2(-steer, -thr))
		await get_tree().process_frame
		t += dt
		check_t += dt
		if check_t >= 2.0:
			check_t = 0.0
			var moved := _flat(tr.global_position).distance_to(_flat(last_p))
			last_p = tr.global_position
			if moved < 0.5 and G.fuel > 0.5:
				stuck += 1
				reverse_t = 1.4
				if stuck == 4:
					_issue("tractor_stuck", "possible", "Tractor got stuck near (%d, %d)" % [int(tp.x), int(tp.z)])
				if stuck >= 6:
					break
			elif moved > 1.0:
				stuck = maxi(0, stuck - 1)
	_lstick(Vector2.ZERO)
	var w := 0
	while absf(float(tr.speed)) > 0.4 and w < 120:
		await get_tree().process_frame
		w += 1
	var left := _flat(tr.global_position).distance_to(_flat(target))
	var ok := left < tol + 1.0
	if not ok:
		counters["drives_failed"] += 1
		var why := "out of the tractor" if not m.driving else ("new day" if G.day != day0 else ("stuck" if stuck >= 6 else "out of time"))
		_log("drive to (%d, %d) failed: %s, %.0f m short, path %d/%d" % [int(target.x), int(target.z), why, left, i, path.size()])
	return ok

func _get_in() -> bool:
	if m.driving:
		return true
	var tp: Vector3 = m.tractor.global_position
	var hd := float(m.tractor.heading)
	var side := Vector3(cos(hd), 0, -sin(hd))
	var fwd := Vector3(sin(hd), 0, cos(hd))
	for spot in [tp + side * 2.8, tp - side * 2.8, tp - fwd * 3.6, tp + fwd * 3.6]:
		await _walk_to(spot, 1.2, 45.0)
		await _face(m.tractor.global_position)
		await _frames(3)
		if not m.cur_inter.is_empty() and m.cur_inter["label"] == "Drive the tractor":
			break
	await _press(JOY_BUTTON_X)
	await _frames(3)
	if not m.driving:
		_issue("enter_tractor", "bot", "Pressed X next to the tractor but didn't get in (prompt: '%s')" % m.hud.prompt_lbl.text)
	return m.driving

func _get_out() -> void:
	if not m.driving:
		return
	_lstick(Vector2.ZERO)
	await _set_lowered(false)
	var w := 0
	while absf(float(m.tractor.speed)) > 1.0 and w < 150:
		await get_tree().process_frame
		w += 1
	await _press(JOY_BUTTON_X)
	await _frames(3)
	if m.driving:
		_issue("exit_tractor", "bug", "Pressed X with the tractor stopped (speed %.1f) but couldn't get out" % float(m.tractor.speed))

func _set_lowered(want: bool) -> void:
	if m.driving and m.tractor.lowered != want:
		await _press(JOY_BUTTON_A)
		if m.tractor.lowered != want:
			_issue("implement", "bug", "Pressing A didn't raise/lower the implement")

func _select_imp(name: String) -> bool:
	if not G.imps.get(name, false):
		return false
	for i in range(6):
		if m.tractor.imp == name:
			return true
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
	if m.tractor.imp != name:
		_issue("rb_implement", "bug", "RB never reached the %s" % name)
	return m.tractor.imp == name

## Hold LT, point the right stick at an entry, let go. Returns true if it took.
func _wheel_pick(id: String) -> bool:
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _frames(3)
	if not m.hud.wheel.visible:
		_issue("wheel_open", "bug", "Holding LT didn't open the item wheel")
		_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
		return false
	var ents: Array = m.hud.wheel.entries
	var idx := -1
	for k in range(ents.size()):
		if ents[k]["id"] == id:
			idx = k
	if idx < 0:
		_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
		await _frames(2)
		return false
	var a := -PI / 2.0 + TAU * idx / ents.size()
	_rstick(Vector2(cos(a), sin(a)))
	await _frames(4)
	var hov: int = m.hud.wheel.hover
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_rstick(Vector2.ZERO)
	await _frames(3)
	if hov != idx:
		_issue("wheel_aim", "bug", "Aiming the stick at '%s' selected slice %d instead of %d" % [id, hov, idx])
	return hov == idx

# ================================================================= menus (d-pad focus, A, B, LB/RB)
func _close_all() -> void:
	for i in range(5):
		if m.hud.wheel.visible or m.hud.journal.visible or m.hud.modal.visible:
			await _press(JOY_BUTTON_B)
		else:
			break
	if m.hud.modal.visible or m.hud.journal.visible:
		_issue("b_close", "bug", "Pressing B five times didn't close the %s" % ("journal" if m.hud.journal.visible else "'%s' menu" % m.hud.cur_kind))
		m.hud.close_modal()

func _interact_at(label: String) -> bool:
	var pos := Vector3.ZERO
	var r := 3.0
	for it in m.interactables:
		if it["label"] == label:
			pos = it["pos"]
			r = float(it["r"])
	if pos == Vector3.ZERO:
		return false
	await _walk_to(pos, maxf(1.0, r - 1.2), 120.0)
	await _face(pos)
	await _frames(3)
	if m.cur_inter.is_empty() or m.cur_inter["label"] != label:
		# step in a little closer
		await _walk_to(pos, 0.6, 15.0)
		await _face(pos)
		await _frames(3)
	if m.cur_inter.is_empty() or m.cur_inter["label"] != label:
		_issue("no_prompt", "possible", "Standing at '%s' but the prompt says '%s'" % [label, m.hud.prompt_lbl.text])
		return false
	var shown: String = (m.hud.prompt_key.get_child(0) as Label).text if m.hud.prompt_key.visible else m.hud.prompt_lbl.text
	if not shown.begins_with("X"):
		_issue("prompt_key", "bug", "Controller in use but the prompt reads '%s'" % shown)
	await _press(JOY_BUTTON_X)
	await _frames(3)
	return m.hud.modal.visible

## Goes indoors if need be, crosses the room to a spot and uses it. True if a menu opened.
func _room_spot(door: String, label: String) -> bool:
	var want: Room = {"Chicken coop": m.henhouse, "Dairy barn": m.stable}.get(door, m.home)
	if m.indoors and m.room != want:
		await _go_out()
	if not m.indoors:
		await _interact_at(door)
		if not m.indoors:
			_issue("home", "bug", "Pressed '%s' but stayed outside" % door)
			return false
	if not await _cross_room(label):
		return false
	await _press(JOY_BUTTON_X)
	await _frames(3)
	return m.hud.modal.visible

## Walks across the room (by way of the open middle) until the prompt offers the spot.
func _cross_room(label: String) -> bool:
	var at := Vector3.ZERO
	for it in m.room.spots:
		if it["label"] == label:
			at = it["pos"]
	var mid: Vector3 = m.room.position + Vector3(0.4, 0, 0.4)
	for goal in [mid, at]:
		var t := 0.0
		while t < 8.0:
			if m.hud.is_open():
				await _close_all()
			var p: Vector3 = m.player.global_position
			if goal == at and not m.cur_inter.is_empty() and m.cur_inter["label"] == label:
				break
			var d := Vector3(goal.x - p.x, 0, goal.z - p.z)
			if d.length() < 0.5:
				break
			_move(d.normalized())
			_look_along(d.normalized())
			await get_tree().process_frame
			t += dt
	_lstick(Vector2.ZERO)
	_rstick(Vector2.ZERO)
	await _frames(3)
	if m.cur_inter.is_empty() or m.cur_inter["label"] != label:
		_issue("home_spot", "bug", "Walked to '%s' indoors but the prompt says '%s'" % [label, m.hud.prompt_lbl.text])
		return false
	return true

func _go_out() -> void:
	if await _cross_room("Go outside"):
		await _press(JOY_BUTTON_X)
		await _frames(3)
	if m.indoors:
		_issue("home", "bug", "Couldn't get back outside")
		m.leave_room()

func _row_button(row_prefix: String, text: String) -> Button:
	var found: Button = null
	for row in m.hud.content.get_children():
		if row.is_queued_for_deletion() or not (row is PanelContainer):
			continue
		var labels: Array = row.find_children("*", "Label", true, false)
		if labels.is_empty() or not String(labels[0].text).begins_with(row_prefix):
			continue
		for b in row.find_children("*", "Button", true, false):
			if String(b.text).to_upper().begins_with(text.to_upper()):
				found = b
	return found

func _tab(name: String) -> bool:
	for i in range(8):
		if m.hud.cur_tab == name:
			return true
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
		await _frames(2)
	if m.hud.cur_tab != name:
		_issue("tab", "bug", "RB never reached the '%s' tab" % name)
	return m.hud.cur_tab == name

## Moves the menu selection to a button with the d-pad (like a player), then presses A.
func _menu_press(row_prefix: String, text: String) -> bool:
	await _frames(2)
	var b := _row_button(row_prefix, text)
	if b == null or b.disabled:
		return false
	var vp := get_viewport()
	if vp.gui_get_focus_owner() == null:
		_issue("no_focus", "bug", "'%s' menu is open with a controller but nothing is selected" % m.hud.cur_kind)
		b.grab_focus()
	var tries := 0
	while vp.gui_get_focus_owner() != b and tries < 40:
		var f: Control = vp.gui_get_focus_owner()
		var d := b.get_global_rect().get_center() - f.get_global_rect().get_center()
		var dir := JOY_BUTTON_DPAD_DOWN
		if absf(d.y) > 10.0:
			dir = JOY_BUTTON_DPAD_DOWN if d.y > 0 else JOY_BUTTON_DPAD_UP
		else:
			dir = JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT
		counters["dpad_presses"] += 1
		await _press(dir)
		if vp.gui_get_focus_owner() == f:
			# that direction didn't move: try the other axis
			var alt := JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT
			if dir == alt:
				alt = JOY_BUTTON_DPAD_DOWN if d.y >= 0 else JOY_BUTTON_DPAD_UP
			await _press(alt)
			if vp.gui_get_focus_owner() == f:
				break
		tries += 1
	if vp.gui_get_focus_owner() != b:
		_issue("dpad_reach", "bug", "Couldn't reach '%s / %s' in the %s menu with the d-pad" % [row_prefix, text, m.hud.cur_kind])
		b.grab_focus()
		await _frames(2)
	counters["menu_presses"] += 1
	await _press(JOY_BUTTON_A)
	await _frames(3)
	return true

# ================================================================= the checker
func _process(_d: float) -> void:
	var now := Time.get_ticks_usec()
	if last_frame_us > 0 and not in_shot and m.started:
		var ms := (now - last_frame_us) / 1000.0
		if ms > 400.0:
			_issue("hitch", "possible", "One frame took %d ms (task: %s)" % [int(ms), cur_task])
	last_frame_us = now
	if not m.started:
		return
	check_n += 1
	if G.pad and m.hud.modal.visible and get_viewport().gui_get_focus_owner() == null:
		no_focus_t += dt
		if no_focus_t > 1.0:
			_issue("no_focus", "bug", "'%s' menu open with a controller for over a second with nothing selected" % m.hud.cur_kind)
			no_focus_t = -999.0
	else:
		no_focus_t = maxf(no_focus_t, 0.0) if no_focus_t >= 0.0 else no_focus_t
	if check_n % 10 == 0:
		_check_state()
	if G.day != last_day:
		if last_day != 0:
			_on_new_day()
		last_day = G.day

func _bad(v: float) -> bool:
	return is_nan(v) or is_inf(v)

func _check_state() -> void:
	if not G.pad:
		# the bot only ever uses the controller, so this switch came from the game itself
		_issue("pad_lost", "bug", "Controller mode switched off by itself (task: %s)" % cur_task)
		_axis(JOY_AXIS_LEFT_X, 0.8)
		_axis(JOY_AXIS_LEFT_X, 0.0)
	for k in ["money", "fun", "fuel", "time", "xp"]:
		var v := float(G.get(k))
		if _bad(v):
			_issue("nan", "bug", "%s is %s" % [k, str(v)])
	if G.money < -0.01:
		_issue("money_negative", "bug", "Money went negative: %.2f" % G.money)
	for k in ["fun"]:
		var v := float(G.get(k))
		if v < -0.01 or v > 100.01:
			_issue("need_range", "bug", "%s out of range: %.2f" % [k, v])
	if G.fuel < -0.01 or G.fuel > 100.01:
		_issue("fuel_range", "bug", "Fuel out of range: %.2f" % G.fuel)
	for dn in ["inv", "seeds", "ferts", "hopper"]:
		var dct: Dictionary = G.get(dn)
		for k in dct:
			var v := float(dct[k])
			if v < 0 or v != floorf(v):
				_issue("count", "bug", "%s[%s] = %s (should be a whole number, 0 or more)" % [dn, k, str(dct[k])])
	if G.hopper_total() > G.hop_cap:
		_issue("hopper_over", "bug", "Hopper holds %d, more than its capacity %d" % [G.hopper_total(), G.hop_cap])
	for nd in [m.player, m.tractor]:
		var p: Vector3 = nd.global_position
		if _bad(p.x) or _bad(p.z):
			_issue("pos_nan", "bug", "%s position is not a number" % nd.name)
		elif nd == m.player and m.neighbours.here != "":
			if not m.indoors and _flat(m.neighbours.keep_in(p)).distance_to(_flat(p)) > 0.6:
				_issue("out_of_bounds", "bug", "Wandered off from %s at (%d, %d)" % [m.neighbours.here, int(p.x), int(p.z)])
		elif absf(p.x) > m.BOUND + 0.6 or absf(p.z) > m.BOUND + 0.6:
			_issue("out_of_bounds", "bug", "%s is outside the farm at (%d, %d)" % [nd.name, int(p.x), int(p.z)])
		var ground: float = m.room.position.y if m.indoors and nd == m.player else 0.0
		if not m.indoors and nd == m.player:
			ground = p.y if m.pond.aboard or m.neighbours.here == "cove" else m.pond.deck(p)
		if absf(p.y - ground) > 0.3:
			_issue("height", "bug", "%s is floating or sunk: y = %.2f" % [nd.name, p.y])
	if m.driving == m.player.visible:
		_issue("driver_vis", "bug", "Player visible=%s while driving=%s" % [m.player.visible, m.driving])
	if not m.hud.is_open():
		if m.hens.size() != G.chickens or m.cows.size() != G.cows or m.pigs.size() != G.pigs or m.flock.size() != G.sheep:
			_issue("animal_sync", "bug", "Animals on the farm (%d hens, %d cows, %d pigs, %d sheep) don't match owned (%d, %d, %d, %d)" % [m.hens.size(), m.cows.size(), m.pigs.size(), m.flock.size(), G.chickens, G.cows, G.pigs, G.sheep])
	if check_n % 300 == 0:
		for fid in G.cells:
			for c in G.cells[fid]:
				var s := int(c["s"])
				if s < 0 or s > 3:
					_issue("cell_state", "bug", "Field %s has a plot in unknown state %d" % [fid, s])
				elif s == 2 and not G.CROPS.has(String(c["c"])):
					_issue("cell_crop", "bug", "Field %s has a planted plot with unknown crop '%s'" % [fid, c["c"]])
				elif _bad(float(c["g"])) or float(c["g"]) < 0.0:
					_issue("cell_growth", "bug", "Field %s plot growth is %s" % [fid, str(c["g"])])
	if not m.driving and not m.hud.is_open() and not m.cur_inter.is_empty() and m.fishing.is_empty():
		if not m.hud.prompt_panel.visible:
			_issue("prompt_hidden", "bug", "Next to '%s' but no prompt is shown" % m.cur_inter["label"])

## Each morning: record the day, and check a save survives a load unchanged.
func _on_new_day() -> void:
	daily.append({"day": G.day, "money": snappedf(G.money, 0.01), "season": G.season_name(), "weather": G.weather, "xp": int(G.xp), "level": G.level()})
	_log("new day: money %s, %s, %s" % [G.money_text(G.money), G.season_name(), G.weather])
	_write_report()
	G.save_game()
	var a := FileAccess.get_file_as_string(G.SAVE_PATH)
	if not G.load_game():
		_issue("load", "bug", "The morning save wouldn't load")
		return
	G.save_game()
	var b := FileAccess.get_file_as_string(G.SAVE_PATH)
	var da = JSON.parse_string(a)
	var db = JSON.parse_string(b)
	if typeof(da) != TYPE_DICTIONARY or typeof(db) != TYPE_DICTIONARY:
		_issue("save_json", "bug", "The save file isn't valid JSON")
		return
	var diff := []
	for k in da:
		if not db.has(k):
			diff.append(k + " (lost)")
		elif JSON.stringify(da[k]) != JSON.stringify(db[k]):
			diff.append(k)
	for k in db:
		if not da.has(k):
			diff.append(k + " (new)")
	if not diff.is_empty():
		_issue("save_roundtrip", "bug", "Saving, loading and saving again changed: %s" % ", ".join(diff))

# ================================================================= common routines
func _field(fid: String) -> Node:
	for f in m.fields:
		if f.fid == fid:
			return f
	return null

func _count(fid: String) -> Dictionary:
	var r := {"meadow": 0, "plowed": 0, "planted": 0, "dry": 0, "ripe": 0, "stubble": 0, "dead": 0}
	for c in G.cells[fid]:
		match int(c["s"]):
			0:
				r["meadow"] += 1
			1:
				r["plowed"] += 1
			2:
				if c["d"]:
					r["dead"] += 1
				elif G.is_ripe(c):
					r["ripe"] += 1
				else:
					r["planted"] += 1
					if not c["w"]:
						r["dry"] += 1
			3:
				r["stubble"] += 1
	return r

## Once a day: in for a bite to eat, and a nap if the day's been dull.
func _eat() -> void:
	if G.pantry_day == G.day:
		return
	cur_task = "eating"
	if await _room_spot("Go inside your home", "Cook in the kitchen"):
		await _tab("Kitchen")
		if not await _menu_press("Pantry snack", "Eat"):
			_issue("snack", "bot", "No pantry snack at %s" % _clock())
		if G.fun < 45.0:
			if not await _cook_something() and G.money > 200:
				await _menu_press("Order a pizza", "Order")
			if G.time < 17 * 60:
				await _tab("Rest")
				await _menu_press("Take a nap", "Nap")
		await _close_all()

func _sleep() -> void:
	cur_task = "going to bed"
	await _shot("evening", "%s heads home for the night" % persona.capitalize())
	if await _room_spot("Go inside your home", "Go to bed"):
		await _tab("Rest")
		var d0 := G.day
		if not await _menu_press("Sleep until morning", "Sleep"):
			_issue("sleep", "bot", "Sleep button not available at %s" % _clock())
			await _close_all()
			return
		await _frames(10)
		if G.day == d0:
			_issue("sleep", "bug", "Pressed Sleep but the day didn't change")
		await _shot("morning_report", "Morning report on day %d" % G.day)
		await _close_all()

## Fills any order on the board the bot already has the goods for (before selling them off).
func _deliver_orders() -> void:
	var ready := G.orders.filter(func(o): return G.can_deliver(o))
	if ready.is_empty():
		return
	cur_task = "delivering orders"
	if not await _interact_at("Order board"):
		return
	for o in ready:
		var m0 := G.money
		var r0 := G.reputation
		var n0 := G.orders.size()
		if not await _menu_press(G.order_text(o), "Deliver"):
			_issue("deliver", "bug", "Had the goods for '%s' but the Deliver button wasn't usable" % G.order_text(o))
			continue
		await _frames(3)
		if G.orders.size() != n0 - 1 or G.money <= m0 or G.reputation <= r0:
			_issue("deliver", "bug", "Delivering '%s' didn't pay or count (money %s -> %s, rep %d -> %d)" % [G.order_text(o), G.money_text(m0), G.money_text(G.money), r0, G.reputation])
		else:
			counters["orders"] = int(counters.get("orders", 0)) + 1
			_log("delivered '%s' to %s: +%s, reputation %d" % [G.order_text(o), o["who"], G.money_text(G.money - m0), G.reputation])
	await _close_all()

func _sell_all() -> void:
	await _deliver_orders()
	cur_task = "selling at Rosa's"
	if await _interact_at("Rosa's market stand"):
		await _tab("Sell")
		var m0 := G.money
		if await _menu_press("Sell everything", "Sell everything"):
			_log("sold produce: %s -> %s" % [G.money_text(m0), G.money_text(G.money)])
			if G.money < m0:
				_issue("sell", "bug", "Selling everything lowered money")
		await _close_all()

func _wait_until(minute: float) -> void:
	while G.time < minute and m.started:
		_lstick(Vector2.ZERO)
		await _wait(1.0)

# ================================================================= personas
func _run() -> void:
	await _frames(20)
	_log("bot '%s' starting (seed %d, %d days)" % [persona, seed_n, days])
	var t0 := Time.get_ticks_msec()
	await _build_grids()
	var solid := 0
	for x in range(-GRID, GRID + 1):
		for z in range(-GRID, GRID + 1):
			if walk_grid.is_point_solid(Vector2i(x, z)):
				solid += 1
	_log("navigation map built in %.1f s: %d of %d cells blocked for walking" % [(Time.get_ticks_msec() - t0) / 1000.0, solid, (GRID * 2 + 1) * (GRID * 2 + 1)])
	if solid < 200:
		_issue("navmap", "bot", "Navigation map found almost no obstacles (%d cells); collision queries may have failed" % solid)
	# start from the title screen with the controller, like a player
	_axis(JOY_AXIS_LEFT_X, 0.8)
	await _frames(2)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	await _frames(4)
	t0 = Time.get_ticks_msec()
	await _shot("title", "Title screen in controller mode")
	_log("first picture took %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var f: Control = get_viewport().gui_get_focus_owner()
	if f == null:
		_issue("title_focus", "bug", "Title screen has nothing selected with a controller")
	elif not (f is Button and String(f.text).to_lower().begins_with("start")):
		_issue("title_focus", "possible", "Title screen starts on '%s', not Start a new farm" % (f.text if f is Button else f.get_class()))
	await _press(JOY_BUTTON_A)
	await _frames(10)
	if not m.started:
		_issue("start", "bug", "Pressing A on the title screen didn't start the game")
		m.start_game(false)
	await _close_all()
	if from_day > 0:
		G.day = from_day - 1
		G.time = 22 * 60
		G.new_day(false)
		m._apply_all()
		await _frames(5)
		await _close_all()
	last_day = G.day
	var end_day := G.day + days
	while G.day < end_day and m.started:
		var d0 := G.day
		cur_task = "morning"
		await _close_all()
		match persona:
			"farmer":
				await _day_farmer()
			"rancher":
				await _day_rancher()
			"life":
				await _day_life()
			"chaos":
				await _day_chaos()
		if G.day == d0 and persona != "chaos" and G.time < 18 * 60:
			cur_task = "waiting for evening"
			await _wait_until(18 * 60 + 5)
		if G.day == d0:
			await _sleep()
		if G.day == d0:
			# couldn't sleep: wait it out (the game makes you pass out at 2am)
			cur_task = "waiting for the night to end"
			await _wait_until(G.PASS_OUT + 10)
	_finish()

func _finish() -> void:
	_lstick(Vector2.ZERO)
	finished = true
	_write_report()
	print("BOT ", persona, " done: ", issues.size(), " issues, ", shots.size(), " pictures")
	get_tree().quit()

## Also called every morning, so a run cut short by a timeout still leaves a report.
var finished := false

func _write_report() -> void:
	var rep := {
		"finished": finished, "persona": persona, "seed": seed_n, "days_played": days, "final_day": G.day,
		"money": snappedf(G.money, 0.01), "level": G.level(), "skills": G.skills,
		"wall_seconds": (Time.get_ticks_msec() - wall_start) / 1000.0,
		"counters": counters, "issues": issues, "shots": shots, "daily": daily, "timeline": timeline,
		"animals": {"hens": G.chickens, "cows": G.cows, "pigs": G.pigs, "sheep": G.sheep},
		"inventory": G.inv,
	}
	var f := FileAccess.open(out.path_join("report.json"), FileAccess.WRITE)
	f.store_string(JSON.stringify(rep, "  "))
	f.close()

# ---------------------------------------------------------------- farmer
func _sweep(fid: String, imp: String) -> void:
	var f := _field(fid)
	if f == null or not await _select_imp(imp):
		return
	cur_task = "%s on field %s" % [imp, fid]
	_log(cur_task)
	var w: float = f.cw * G.CELL
	var h: float = f.ch * G.CELL
	var xs := []
	var x: float = f.x0 + 2.5
	while x < f.x0 + w:
		xs.append(x)
		x += 5.0
	# visit lanes 0,3,6.. then 1,4,7.. then 2,5,8.. so turns are wide enough for the tractor
	var order := []
	for start in range(3):
		var k := start
		while k < xs.size():
			order.append(xs[k])
			k += 3
	var shot_taken := false
	var flip := false
	var day0 := G.day
	for lx in order:
		if not m.driving or G.day != day0:
			return
		if G.time > 19 * 60:
			_log("getting late, leaving the rest of the field")
			break
		if G.fuel < 8.0:
			_log("low on fuel, stopping")
			break
		if imp == "seeder" and int(G.seeds[G.sel_seed]) <= 0:
			break
		if imp == "harvester" and G.hopper_total() >= G.hop_cap - 10:
			await _unload()
			if not m.driving:
				return
		var a := Vector3(lx, 0, f.z0 - 2.5)
		var b := Vector3(lx, 0, f.z0 + h + 2.5)
		if flip:
			var tmp := a
			a = b
			b = tmp
		flip = not flip
		await _set_lowered(false)
		await _drive_to(a, 2.5, 60.0, false)
		await _set_lowered(true)
		await _drive_to(b, 2.0, 60.0, true)
		if not shot_taken:
			shot_taken = true
			await _shot("tractor_" + imp, "Farmer working field %s with the %s" % [fid, imp])
	await _set_lowered(false)
	_log("after %s: %s" % [imp, str(_count(fid))])

func _unload() -> void:
	if not m.driving:
		return
	if G.hopper_total() <= 0:
		return
	cur_task = "unloading at the silo"
	var h0 := G.hopper_total()
	await _drive_to(m.SILO + Vector3(0, 0, 7), 3.0, 120.0)
	var w := 0
	while G.hopper_total() > 0 and w < 600:
		await get_tree().process_frame
		w += 1
	_log("unloaded %d into the silo" % h0)
	if G.hopper_total() > 0:
		_issue("unload", "possible", "Parked at the silo for 20 s but the hopper still has %d" % G.hopper_total())

func _refuel() -> void:
	if not m.driving:
		return
	if G.fuel > 45.0 or G.money < 40:
		return
	cur_task = "refuelling"
	var f0 := G.fuel
	await _drive_to(m.PUMP + Vector3(0, 0, 4), 2.5, 120.0)
	var w := 0
	while G.fuel < 99.0 and w < 600 and G.money > 2:
		await get_tree().process_frame
		w += 1
	_log("refuelled %d%% -> %d%%" % [int(f0), int(G.fuel)])
	if G.fuel <= f0 + 1.0:
		_issue("refuel", "possible", "Parked at the pump but fuel didn't go up (%d%%)" % int(G.fuel))

func _pick_seed() -> bool:
	var best := ""
	for k in G.unlocked_crops():
		if G.in_season(k) and int(G.seeds[k]) > 0 and (best == "" or int(G.seeds[k]) > int(G.seeds[best])):
			best = k
	if best == "":
		return false
	for i in range(8):
		if G.sel_seed == best:
			break
		await _press(JOY_BUTTON_Y)
	if G.sel_seed != best:
		_issue("y_seed", "bug", "Pressing Y never selected %s seeds" % best)
	return G.sel_seed == best

func _buy_seeds() -> void:
	var want := ""
	for k in G.unlocked_crops():
		if G.in_season(k) and int(G.seeds[k]) < 30:
			want = k
			break
	if want == "" or G.money < 120:
		return
	cur_task = "buying seeds"
	if await _interact_at("Rosa's market stand"):
		await _tab("Buy")
		var s0 := int(G.seeds[want])
		await _menu_press("%s seeds" % m.hud.SEED_NAME[want], "+50")
		_log("bought %s seeds: %d -> %d" % [want, s0, int(G.seeds[want])])
		if G.season() == 3:
			pass
		await _close_all()

func _day_farmer() -> void:
	await _eat()
	var fid := "A"
	var c := _count(fid)
	_log("field %s: %s" % [fid, str(c)])
	if G.season() == 3:
		# winter: nothing grows; sell, fish a little, sleep
		await _sell_all()
		await _fish(4)
		return
	if c["ripe"] >= 10 or c["meadow"] + c["stubble"] + c["dead"] > 20 or c["plowed"] >= 20:
		if not await _get_in():
			return
		await _shot("in_tractor", "Farmer climbs into the tractor")
		if c["ripe"] >= 10:
			await _sweep(fid, "harvester")
			await _unload()
			c = _count(fid)
		if c["meadow"] + c["stubble"] + c["dead"] > 20:
			await _sweep(fid, "plow")
			c = _count(fid)
		if c["plowed"] >= 20 and m.driving:
			if not await _pick_seed():
				await _get_out()
				await _buy_seeds()
				await _get_in()
				await _pick_seed()
			await _sweep(fid, "seeder")
		await _refuel()
		await _drive_to(m.HOUSE + Vector3(10, 0, 12), 4.0, 120.0)
		await _get_out()
	await _sell_all()
	await _buy_seeds()
	await _hand_water(fid, 12)
	await _eat()
	if G.money > 2600 and not G.imps.get("sprayer", false):
		cur_task = "buying the sprayer"
		if await _interact_at("Rosa's market stand"):
			await _tab("Machines & land")
			await _menu_press(G.IMPLEMENTS["sprayer"]["name"], "Buy")
			_log("sprayer owned: %s" % G.imps.get("sprayer", false))
			await _close_all()
	await _wait_until(18 * 60 + 30)
	await _evening_event()

## Hand tools: walk to plots and use the watering can on dry crops.
	await _visit_neighbour("orchard")

func _hand_water(fid: String, n: int) -> void:
	var f := _field(fid)
	var done := 0
	for i in range(G.cells[fid].size()):
		if done >= n:
			break
		var c: Dictionary = G.cells[fid][i]
		if int(c["s"]) != 2 or c["w"] or c["d"]:
			continue
		cur_task = "watering by hand"
		if m.tool != 3:
			for k in range(6):
				if m.tool == 3:
					break
				await _press(JOY_BUTTON_RIGHT_SHOULDER)
		if await _use_on_plot(f, i):
			done += 1
			if done == 1:
				await _shot("watering", "Watering crops by hand")

## Walks next to a plot, faces it and presses A. True if the plot changed.
func _use_on_plot(f: Node, i: int) -> bool:
	var cc: Vector3 = f.cell_center(i)
	var stand := cc + Vector3(0, 0, 1.6)
	if not await _walk_to(stand, 0.5, 40.0):
		return false
	# look down at the plot so the aiming dot is on it
	await _face(cc, true)
	var hit: Dictionary = m._cell_at(m.aim_point())
	if hit.is_empty() or hit["f"] != f or int(hit["i"]) != i:
		return false
	var before := JSON.stringify(G.cells[f.fid][i])
	await _press(JOY_BUTTON_A)
	await _wait(0.4)
	return JSON.stringify(G.cells[f.fid][i]) != before

# ---------------------------------------------------------------- rancher
func _day_rancher() -> void:
	await _eat()
	await _check_mail()
	await _visit_fair()
	await _visit_event()
	await _visit_neighbour("loom")
	# buy animals while there's money
	if G.money > 300:
		cur_task = "buying animals"
		if await _interact_at("Rosa's market stand"):
			await _tab("Buy")
			var am: Dictionary = G.ANIMALS
			for pair in [["Hen", "Buy hen", "hen"], ["Dairy cow", "Buy cow", "cow"], ["Pig", "Buy pig", "pig"], ["Sheep", "Buy sheep", "sheep"]]:
				if G.money > float(am[pair[2]]["price"]) + 250:
					var n0 := [G.chickens, G.cows, G.pigs, G.sheep]
					if await _menu_press(pair[0], pair[1]):
						_log("bought a %s (animals now %s)" % [pair[2], str([G.chickens, G.cows, G.pigs, G.sheep])])
						if [G.chickens, G.cows, G.pigs, G.sheep] == n0:
							_issue("buy_animal", "bug", "Pressed '%s' with enough money but nothing was bought" % pair[1])
			if G.feed < 15 and G.money > 100:
				await _menu_press("Animal feed", "+10")
			await _close_all()
			await _frames(5)
			await _shot("animals", "New animals on the farm")
	# look after them
	for stop in [["Chicken coop", "Collect eggs", "Collect", "Spend time", "Cuddle"], ["Dairy barn", "Collect milk", "Collect", "Brush", "Brush"],
			["Pig sty", "Collect truffles", "Collect", "Scratch", "Scratch"], ["Sheep meadow", "Shear", "Shear", "Visit", "Pet"]]:
		cur_task = "visiting the " + String(stop[0]).to_lower()
		var inv0 := JSON.stringify(G.inv)
		var inside: bool = stop[0] in ["Chicken coop", "Dairy barn"]
		if inside:
			# use the things in the room themselves; the feed bin's menu then has the rest
			var waiting: int = G.eggs_wait if stop[0] == "Chicken coop" else G.milk_wait
			await _room_spot(stop[0], "Collect the eggs" if stop[0] == "Chicken coop" else "Collect the milk")
			if waiting > 0 and JSON.stringify(G.inv) == inv0:
				_issue("collect", "bug", "%d waiting in the %s but collecting them did nothing" % [waiting, String(stop[0]).to_lower()])
			await _room_spot(stop[0], "Cuddle the hens" if stop[0] == "Chicken coop" else "Brush the cows")
			await _close_all()
		var opened: bool
		if inside:
			opened = await _room_spot(stop[0], "Check the feed bin")
		else:
			opened = await _interact_at(stop[0])
		if opened:
			await _menu_press(stop[1], stop[2])
			await _menu_press(stop[3], stop[4])
			if JSON.stringify(G.inv) != inv0:
				_log("collected at the %s" % String(stop[0]).to_lower())
			if stop[0] == "Chicken coop":
				await _shot("coop", "Rancher at the chicken coop")
			await _close_all()
	await _eat()
	# a few hand-planted potatoes by the field edge
	await _hand_plant("A", 6)
	await _sell_all()
	await _wait_until(18 * 60 + 10)
	await _evening_event()

func _hand_plant(fid: String, n: int) -> void:
	var f := _field(fid)
	var done := 0
	cur_task = "hand planting"
	for i in range(G.cells[fid].size()):
		if done >= n:
			break
		var c: Dictionary = G.cells[fid][i]
		var s := int(c["s"])
		if s == 0 or s == 3:
			if m.tool != 1:
				await _wheel_pick("tool:1")
			if await _use_on_plot(f, i):
				s = 1
		if s == 1 and G.in_season(G.sel_seed) and int(G.seeds[G.sel_seed]) > 0:
			if m.tool != 2:
				await _wheel_pick("seed:" + G.sel_seed)
			if await _use_on_plot(f, i):
				done += 1
	if done > 0:
		_log("planted %d plots by hand" % done)
		await _shot("hand_planting", "Planting by hand at the edge of the field")

# ---------------------------------------------------------------- life
func _fish(tries: int) -> void:
	cur_task = "fishing"
	var dir := (_flat(m.HOUSE) - _flat(m.POND)).normalized()
	var spot: Vector3 = m.POND + dir * (m.POND_R + 0.6)
	await _walk_to(spot, 1.0, 150.0)
	await _face(m.POND)
	for k in range(tries):
		if m.cur_inter.is_empty() or m.cur_inter["label"] != "Fish in the pond":
			_issue("fish_prompt", "possible", "At the pond edge but no fishing prompt")
			return
		var f0 := G.fish_count()
		await _press(JOY_BUTTON_X)
		var w := 0.0
		while not m.fishing.is_empty() and w < 40.0:
			if m.fishing["state"] != "wait":
				await _press(JOY_BUTTON_A)
				break
			await _wait(0.2)
			w += 0.2
		await _wait(0.6)
		if k == 0:
			await _shot("fishing", "Fishing at the pond")
		_log("fishing: %s" % ("caught one" if G.fish_count() > f0 else "nothing"))

## Out in the boat: up the dock, a row round, a cast or two, and back.
func _row_out() -> void:
	cur_task = "rowing"
	var dk: Transform3D = m.pond.dock.global_transform
	await _walk_to(m.pond.ashore(), 0.8, 150.0)
	await _face(dk * Vector3(1.0, 0, 1.2))
	_lstick(Vector2(0, -1))
	var t := 0.0
	while t < 6.0 and m.cur_inter.get("label", "") != "Row the boat":
		await _wait(0.1)
		t += 0.1
	_lstick(Vector2.ZERO)
	if m.cur_inter.get("label", "") != "Row the boat":
		_issue("boat_prompt", "possible", "Walked up the dock but no boat prompt")
		return
	await _press(JOY_BUTTON_X)
	await _frames(4)
	if not m.pond.aboard:
		_issue("boat", "bug", "Pressed X at the boat but didn't get in")
		return
	_lstick(Vector2(0.15, -1))
	await _wait(5.0)
	_lstick(Vector2.ZERO)
	await _shot("rowing", "Out on the pond")
	await _press(JOY_BUTTON_X)
	t = 0.0
	while not m.fishing.is_empty() and t < 20.0:
		if m.fishing["state"] != "wait":
			await _press(JOY_BUTTON_A)
			break
		await _wait(0.2)
		t += 0.2
	await _wait(0.5)
	# home again: point the bow at the dock and row
	t = 0.0
	while m.pond.aboard and t < 40.0:
		if m.pond.near_dock():
			_lstick(Vector2.ZERO)
			await _wait(0.4)
			await _press(JOY_BUTTON_X)
			await _frames(4)
			break
		await _face(m.pond._moor()[0])
		_lstick(Vector2(0, -1))
		await _wait(0.6)
		t += 0.8
	_lstick(Vector2.ZERO)
	if m.pond.aboard:
		_issue("boat_back", "possible", "Couldn't row back to the dock")
	else:
		_log("rowed out and back")

func _learn_skills() -> void:
	if G.skill_points() <= 0:
		return
	cur_task = "learning a skill"
	await _press(JOY_BUTTON_BACK)
	await _frames(4)
	var j: Control = m.hud.journal
	if not j.visible:
		_issue("journal", "bug", "Select didn't open the journal")
		return
	for i in range(5):
		if j.tab == "skills":
			break
		await _press(JOY_BUTTON_RIGHT_SHOULDER)
	for b in range(5):
		var target := ""
		for id in j.node_pos:
			if not G.has_skill(id) and G.skill_block(id) == "":
				target = id
				break
		if target != "":
			var n := 0
			while j.sel != target and n < 12:
				var d: Vector2 = j.node_pos[target] - j.node_pos[j.sel]
				var btn := JOY_BUTTON_DPAD_DOWN if d.y > 4 else (JOY_BUTTON_DPAD_UP if d.y < -4 else (JOY_BUTTON_DPAD_RIGHT if d.x > 0 else JOY_BUTTON_DPAD_LEFT))
				await _press(btn)
				n += 1
			if j.sel != target:
				_issue("journal_dpad", "bug", "Couldn't reach skill '%s' with the d-pad" % target)
				j.select_skill(target)
			await _press(JOY_BUTTON_A)
			if G.has_skill(target):
				_log("learned %s" % G.SKILLS[target]["name"])
				await _shot("skill", "Learned %s" % G.SKILLS[target]["name"])
			else:
				_issue("learn", "bug", "Pressed A on learnable skill '%s' but it wasn't learned" % target)
			break
		_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		await _frames(2)
		_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
		await _frames(2)
	await _press(JOY_BUTTON_B)

func _settings_tour() -> void:
	cur_task = "looking through settings"
	await _press(JOY_BUTTON_START)
	await _frames(4)
	if not m.hud.modal.visible:
		_issue("start_menu", "bug", "Start didn't open Settings")
		return
	for t in ["Controls", "Graphics", "Audio", "Game", "How to play"]:
		await _tab(t)
		if t == "Game":
			var s0 := G.last_saved
			if await _menu_press("Save now", "Save"):
				if G.last_saved == "" or (G.last_saved == s0 and s0 == ""):
					_issue("save_now", "bug", "Save now didn't record a save time")
		if t == "Controls" and G.day <= 2:
			await _shot("controls", "Controller layout in Settings")
	await _close_all()

func _day_life() -> void:
	await _eat()
	if G.day % 2 == 1:
		await _settings_tour()
	await _learn_skills()
	if G.season() != 3:
		await _hand_plant("A", 4)
	await _fish(3)
	if G.day % 2 == 1:
		await _row_out()
	await _woodcut(3)
	await _build_project()
	await _forage(3)
	if G.is_fest_day():
		await _visit_festival()
	elif G.day % 2 == 1:
		await _visit_town()
	elif G.day % 4 == 2:
		await _visit_cove()
	else:
		await _visit_mine()
	await _visit_fair()
	await _visit_event()
	if G.day % 2 == 0:
		await _visit_neighbour("kitchen")
	await _check_mail()
	await _chat_villagers()
	cur_task = "chatting with Rosa"
	if await _interact_at("Rosa's market stand"):
		await _tab("Rosa")
		var f0 := G.fun
		await _menu_press("Have a chat", "Chat")
		await _shot("rosa", "Chatting with Rosa at the market stand")
		if G.fun < f0:
			_issue("chat", "bug", "Chatting with Rosa lowered Fun")
		await _tab("Sell")
		await _menu_press("Sell everything", "Sell everything")
		await _close_all()
	cur_task = "at home"
	if await _room_spot("Go inside your home", "Go to bed"):
		await _tab("Rest")
		await _menu_press("Read a book", "Read")
		await _tab("Decorate")
		for d in G.DECOR:
			if G.money > float(d["price"]) + 500 and not G.decor.get(d["id"], false):
				if await _menu_press(String(d["name"]), "Buy"):
					_log("placed %s" % d["name"])
					break
		await _tab("Kitchen")
		await _cook_something(G.lunch.is_empty())
		await _close_all()
	await _furnish()
	await _gardening()
	await _ride()
	await _wait_until(19 * 60)
	await _evening_event()

## Opens the cookbook at the dish it has made least often, and cooks it.
func _cook_something(pack: bool = false) -> bool:
	var can: Array = G.RECIPES.filter(func(r): return r.has("need") and G.can_cook(r))
	if can.is_empty():
		return false
	can.sort_custom(func(a, b): return int(G.cooked.get(a["id"], 0)) < int(G.cooked.get(b["id"], 0)))
	var r: Dictionary = can[0]
	m.hud.dish = r["id"]
	m.hud.refresh()
	await _frames(3)
	var n := int(G.cooked.get(r["id"], 0))
	if not await _menu_press(String(r["name"]), "Pack" if pack else "Cook"):
		_issue("cook", "bug", "%s said it could be cooked, but the button wouldn't press" % r["name"])
		return false
	if int(G.cooked.get(r["id"], 0)) != n + 1:
		_issue("cook", "bug", "Cooked %s but the cookbook didn't notice" % r["name"])
	_log("cooked %s%s, %d dishes known by heart" % [r["name"], " to take along" if pack else "", G.cooked.size()])
	return true

## Plants something from the garden catalogue, then eats the packed lunch beside it.
func _gardening() -> void:
	cur_task = "decorating the garden"
	await _close_all()
	m.player.global_position = Vector3(5.0, 0, -8.0)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _frames(4)
	if m.hud.cur_kind != "garden" or not m.hud.modal.visible:
		_issue("garden", "bug", "D-pad right didn't open the garden catalogue")
		return
	await _shot("garden_page", "The garden catalogue")
	await _close_all()
	var p: Plot = m.garden.plot
	var had: int = G.garden.size() + G.shed.size()
	for d in G.GARDEN["pieces"]:
		if int(d["price"]) > 0 and G.money > float(d["price"]) + 400 and G.garden.size() < 20 and not G.garden.any(func(x): return x["id"] == d["id"]):
			if G.buy_furniture(d["id"]):
				had += 1
				p.fetch(G.shed.size() - 1)
				break
	if not p.held.is_empty():
		for i in range(30):
			if p.ok:
				await _press(JOY_BUTTON_A)
				break
			m.yaw += 0.6
			m.pitch = 0.2 + 0.1 * (i % 4)
			if i % 6 == 5:
				m.player.global_position += Vector3(1.5, 0, 1.0)
			await _frames(6)
		await _frames(6)
		await _shot("garden", "Planted something in the garden")
	if p.on and not p.held.is_empty():
		await _press(JOY_BUTTON_B)
	if p.on:
		await _press(JOY_BUTTON_B)
	await _frames(3)
	if p.on:
		_issue("garden", "bug", "Pressed B but still gardening")
		p.stop()
	if G.garden.size() + G.shed.size() != had:
		_issue("garden", "bug", "Had %d garden pieces, now %d" % [had, G.garden.size() + G.shed.size()])
	_log("garden: %d out, %d in the shed" % [G.garden.size(), G.shed.size()])
	if not G.lunch.is_empty() and G.meal.is_empty():
		var n: int = G.lunch.size()
		await _press(JOY_BUTTON_DPAD_LEFT)
		await _frames(3)
		if G.lunch.size() != n - 1:
			_issue("lunch", "bug", "D-pad left didn't eat the packed lunch")

## Orders something for the house, finds it a place, then picks up another piece and puts it back.
func _furnish() -> void:
	cur_task = "arranging the furniture"
	if not await _room_spot("Go inside your home", "Decorate your home"):
		return
	await _close_all()
	var a: Arrange = m.home.arrange
	for d in G.FURNITURE["pieces"]:
		if int(d["price"]) > 0 and G.money > float(d["price"]) + 400 and G.home_extra() < 12 and not G.home.any(func(x): return x["id"] == d["id"]):
			if G.buy_furniture(d["id"]):
				a.fetch(G.attic.size() - 1)
				break
	if a.held.is_empty():
		a.start()
	var had: int = G.home.size() + G.attic.size() + (0 if a.held.is_empty() else 1)
	for i in range(26):
		if not a.held.is_empty() and a.ok or a.held.is_empty() and a.hover >= 0 and i > 12:
			await _press(JOY_BUTTON_A)
			if i > 12 and a.held.is_empty():
				break
		elif i % 5 == 4:
			await _press(JOY_BUTTON_DPAD_DOWN)
		m.yaw += 0.55
		m.pitch = 0.3 if i % 2 else 0.55
		await _frames(6)
	await _shot("arranging", "Arranging the furniture")
	if not a.held.is_empty():
		await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_B)
	await _frames(3)
	if a.on:
		_issue("furniture", "bug", "Pressed B but still rearranging")
		a.stop()
	if G.home.size() + G.attic.size() != had:
		_issue("furniture", "bug", "Had %d pieces, now %d" % [had, G.home.size() + G.attic.size()])
	if not a.reachable(G.home, a.floor_plan(G.home)):
		_issue("furniture", "bug", "The room can't be walked through any more")
	_log("furniture: %d out, %d in the attic" % [G.home.size(), G.attic.size()])
	await _upstairs()
	await _go_out()

## Up the stairs: does the room up, tries its things and looks for a star picture.
func _upstairs() -> void:
	cur_task = "going upstairs"
	if m.room != m.home:
		return
	await _close_all()
	m.player.global_position = m.home.stair_pos()
	await _face(m.home.position + Vector3(5.1, 0, 2.6))
	await _wait(0.4)
	if String(m.cur_inter.get("label", "")) != "Go upstairs":
		_issue("upstairs", "bug", "At the foot of the stairs the prompt was '%s'" % m.cur_inter.get("label", ""))
		return
	await _press(JOY_BUTTON_X)
	await _wait(0.8)
	if m.room != m.loft:
		_issue("upstairs", "bug", "Took the stairs but didn't get upstairs")
		return
	if not G.loft_done:
		G.money += float(G.LOFT["price"])       # a present, so there's always a room to test
		G.wood += int(G.LOFT["wood"])
		m.hud.open("loft")
		await _shot("loft_menu", "The room under the roof")
		await _close_all()
		G.do_loft()
		await _wait(0.6)
	await _shot("upstairs", "The room upstairs")
	var a: Arrange = m.loft.arrange
	if not a.reachable(G.upstairs, a.floor_plan(G.upstairs)):
		_issue("upstairs", "bug", "The room upstairs can't be walked through")
	m.hud.open("stars")
	await _frames(3)
	await _shot("stars", "The star book")
	if G.sky_trouble() == "" and not G.sky_tonight().is_empty():
		G.sky_guess(G.sky_tonight(), G.sky_tonight()["name"])
	await _close_all()
	m.change_room(m.home)
	await _wait(0.4)

## Brings a horse home when there's money, whistles, rides a little way and hops down.
func _ride() -> void:
	cur_task = "riding"
	var h: Node3D = m.horse
	if G.horse.is_empty():
		G.money += float(G.HORSE["price"])      # a present, so there's always a ride to test
		if not G.buy_horse(G.day % 6, "Clover"):
			_issue("horse", "bug", "Couldn't bring a horse home")
			return
	if G.time > 17.5 * 60.0:
		return
	await _press(JOY_BUTTON_DPAD_DOWN)
	var t := 0.0
	while t < 25.0 and h.body.position.distance_to(m.player.global_position) > 3.4:
		await _wait(0.5)
		t += 0.5
	if t >= 25.0:
		_issue("horse", "possible", "Whistled, but the horse was still %d m away after 25 s" % int(h.body.position.distance_to(m.player.global_position)))
		return
	await _face(h.body.position)
	await _wait(0.4)
	h.mount()
	if not h.ridden:
		_issue("horse", "bug", "Couldn't get on the horse")
		return
	var p0: Vector3 = m.player.global_position
	await _walk_to(Vector3(-50, 0, -17), 3.0, 25.0)
	await _press(JOY_BUTTON_A)
	await _shot("riding", "Out for a ride")
	_lstick(Vector2.ZERO)
	await _wait(1.5)
	await _press(JOY_BUTTON_X)
	await _frames(5)
	if h.ridden:
		_issue("horse", "possible", "Pressed X but still in the saddle (prompt '%s')" % m.hud.prompt_lbl.text)
		h.dismount()
	_log("rode %d m" % int(p0.distance_to(m.player.global_position)))

## Walks to the woodlot and fells up to n grown trees, like a player with the axe.

func _woodcut(n: int) -> void:
	cur_task = "chopping wood"
	var ww: Node3D = m.woodwork
	var felled := 0
	for i in range(ww.pts.size()):
		if felled >= n:
			break
		if float(G.trees[i]) < 1.0:
			continue
		var p: Vector3 = ww.pts[i][0]
		p.y = 0
		await _walk_to(p, 1.6, 150.0)
		await _face(p)
		await _frames(3)
		if String(m.cur_inter.get("label", "")).begins_with("Catch the "):
			await _press(JOY_BUTTON_X)     # somebody's sitting on the bark
			await _wait(1.5)
		if m.cur_inter.get("label", "") != "Chop down the tree":
			_issue("no_prompt", "possible", "Standing at a grown tree but the prompt says '%s'" % m.hud.prompt_lbl.text)
			continue
		var w0 := G.wood
		for k in range(int(G.chop_cfg("swings"))):
			await _press(JOY_BUTTON_X)
			await _wait(0.6)
		if G.wood <= w0 or float(G.trees[i]) >= 1.0:
			_issue("chop", "bug", "Swung the axe %d times at a tree but it didn't come down (lumber %d -> %d)" % [int(G.chop_cfg("swings")), w0, G.wood])
		else:
			felled += 1
			counters["trees"] = int(counters.get("trees", 0)) + 1
			_log("felled a tree: lumber %d -> %d" % [w0, G.wood])
			if felled == 1:
				await _shot("timber", "Felling a tree in the woodlot")

## Picks up to n of today's wild finds, nearest first.
func _forage(n: int) -> void:
	cur_task = "foraging"
	for k in range(n):
		if G.forage.is_empty():
			return
		var pp: Vector3 = m.player.global_position
		var best := -1
		var bd := 1e9
		for i in range(G.forage.size()):
			var d := Vector2(float(G.forage[i]["x"]) - pp.x, float(G.forage[i]["z"]) - pp.z).length()
			if d < bd:
				bd = d
				best = i
		var f: Dictionary = G.forage[best]
		var p := Vector3(float(f["x"]), 0, float(f["z"]))
		await _walk_to(p, 1.0, 150.0)
		await _face(p, true)
		await _frames(3)
		var want: String = m.life._find_label(String(f["k"]))
		if m.cur_inter.get("label", "") != want:
			_issue("no_prompt", "possible", "Standing at %s but the prompt says '%s'" % [G.forage_name(String(f["k"])), m.hud.prompt_lbl.text])
			return
		var n0 := G.forage.size()
		await _press(JOY_BUTTON_X)
		await _frames(3)
		if G.forage.size() != n0 - 1:
			_issue("forage", "bug", "Pressed interact on %s but it wasn't picked" % G.forage_name(String(f["k"])))
			return
		counters["foraged"] = int(counters.get("foraged", 0)) + 1
		_log("foraged %s" % G.forage_name(String(f["k"])))

## Says hello to any villager visiting the market right now.
func _chat_villagers() -> void:
	for v in m.life.villagers:
		var node: Node3D = v["node"]
		if not node.visible:
			continue
		var label := "Talk to %s" % G.CUSTOMERS[v["id"]]["name"]
		cur_task = "chatting with a villager"
		await _walk_to(node.position, 1.5, 60.0)
		await _face(node.position)
		await _frames(3)
		if m.cur_inter.get("label", "") == label:
			var id: String = v["id"]
			var day0 := int(G.chatted.get(id, 0))
			var f0 := int(G.vfriend.get(id, 0))
			await _press(JOY_BUTTON_X)
			await _frames(3)
			if m.hud.cur_kind != "villager":
				_issue("chat", "bug", "Talking to %s didn't open their menu" % G.CUSTOMERS[id]["name"])
				continue
			if day0 != G.day:
				await _menu_press("Have a chat", "Chat")
			if int(G.chatted.get(id, 0)) != G.day:
				_issue("chat", "bug", "Chatted with %s but it didn't count" % G.CUSTOMERS[id]["name"])
			else:
				counters["chats"] = int(counters.get("chats", 0)) + 1
				_log("chatted with %s" % G.CUSTOMERS[id]["name"])
			var opts := G.gift_options(id)
			if G.can_gift(id) and not opts.is_empty():
				var it: String = opts[0]
				var n0 := int(G.inv[it])
				await _menu_press("Give %s" % String(G.ITEMS[it]["name"]).to_lower(), "Give")
				if int(G.inv[it]) != n0 - 1 or G.can_gift(id):
					_issue("gift", "bug", "Giving %s to %s didn't work" % [it, G.CUSTOMERS[id]["name"]])
				else:
					counters["gifts"] = int(counters.get("gifts", 0)) + 1
					_log("gave %s to %s (friendship %d -> %d, %s)" % [it, G.CUSTOMERS[id]["name"], f0, int(G.vfriend.get(id, 0)), G.friend_name(id)])
					await _shot("villager", "Giving a gift to %s" % G.CUSTOMERS[id]["name"])
			await _close_all()

## Walks out to one of the neighbours, helps with the day's job, and walks home.
func _visit_neighbour(key: String) -> void:
	var nb: Node3D = m.neighbours
	if nb.away(key) != "" or G.help_state(key)["won"]:
		return
	cur_task = "visiting %s" % G.neighbour(key)["name"]
	if not await _interact_at("Read the signpost"):
		return
	await _menu_press(G.neighbour(key)["name"], "Set off")
	await _frames(5)
	if nb.here != key:
		_issue("neighbours", "bug", "Set off for %s but never got there" % key)
		await _close_all()
		return
	var c: Vector3 = nb.centre(key)
	await _walk_to(c + Vector3(0, 0, 22.0), 1.2, 30.0)   # in through the gateway
	var tries := 0
	while not G.help_state(key)["won"] and nb.here == key and tries < 18:
		tries += 1
		var spot := Vector3.ZERO
		for s in nb.spots():
			var lb: String = s["label"]
			if lb in ["Walk home"] or lb.begins_with("Talk") or (s.has("cond") and not s["cond"].call()):
				continue
			if key == "kitchen":
				var ok := false
				for i in range(6):
					ok = ok or (int(G.help_state(key)["done"][i]) == 0 and lb == "Pick a %s" % nb.VEG_NAMES[nb.order()[i]][0])
				if not ok:
					continue
			if spot == Vector3.ZERO or s["pos"].distance_to(m.player.global_position) < spot.distance_to(m.player.global_position):
				spot = s["pos"]
		if spot == Vector3.ZERO:
			# every lamb is trotting along behind: to the gate, and in
			for wp in [Vector3(1.0, 0, -5.0), Vector3(6.0, 0, -6.5), Vector3(14.0, 0, -6.5)]:
				await _walk_to(c + wp, 1.0, 40.0)
			await _wait(12.0)
			break
		await _walk_to(spot, 3.3 if key == "kitchen" else 1.9, 60.0)
		await _face(spot)
		await _frames(3)
		await _press(JOY_BUTTON_X)
		await _frames(4)
	_log("%s: %d of %d" % [G.neighbour(key)["name"], G.help_count(key), int(G.neighbour(key)["count"])])
	if not G.help_state(key)["won"]:
		_issue("neighbours", "bug", "Couldn't finish the job at %s (%s)" % [key, G.help_state(key)["done"]])
	if key == "loom":
		await _walk_to(c + Vector3(6.0, 0, -6.5), 1.0, 40.0)
	await _walk_to(c + Vector3(0, 0, 20.0), 1.5, 60.0)
	await _walk_to(c + nb.GATE, 1.6, 60.0)
	await _face(c + nb.GATE)
	await _frames(3)
	await _press(JOY_BUTTON_X)
	await _frames(5)
	if nb.here != "":
		_issue("neighbours", "bug", "Couldn't walk home from %s" % key)
		nb.leave()

## A morning at Shell Cove: shells, a cast off the jetty, something from the shack, and home.
func _visit_cove() -> void:
	var nb: Node3D = m.neighbours
	if nb.away("cove") != "" or G.time > 17.0 * 60.0:
		return
	cur_task = "at Shell Cove"
	if not await _interact_at("Read the signpost"):
		return
	await _menu_press("Shell Cove", "Set off")
	await _frames(5)
	if nb.here != "cove":
		_issue("cove", "bug", "Set off for the cove but never got there")
		await _close_all()
		return
	var c: Vector3 = nb.centre("cove")
	var cv: Node3D = nb.cove
	await _walk_to(c + Vector3(0, 0, 6.0), 1.2, 30.0)
	await _shot("cove", "Shell Cove")
	var had: int = G.cove["left"].size()
	for i in range(7, 13):
		if cv.shells[i].visible:
			var s: Vector3 = cv.shells[i].global_position
			await _walk_to(s + Vector3(0, 0, 1.0), 0.6, 30.0)
			await _face(s)
			await _frames(3)
			await _press(JOY_BUTTON_X)
			await _wait(0.6)
	_log("cove: picked up %d of %d shells" % [had - G.cove["left"].size(), had])
	if had > 0 and G.cove["left"].size() == had:
		_issue("cove", "bug", "Couldn't pick up a single shell (prompt '%s')" % m.hud.prompt_lbl.text)
	await _walk_to(c + Vector3(12, 0, -3.2), 0.7, 30.0)
	await _walk_to(c + Vector3(12, 0, -34.0), 1.0, 30.0)
	if not cv.on_jetty:
		_issue("cove", "bug", "Couldn't walk out along the jetty (at %s)" % (m.player.global_position - c))
	else:
		await _face(c + Vector3(12, 0, -60))
		await _frames(3)
		await _press(JOY_BUTTON_X)
		await _frames(4)
		if m.fishing.is_empty():
			_issue("cove", "bug", "No cast from the end of the jetty (prompt '%s')" % m.hud.prompt_lbl.text)
		var t := 0.0
		var n0 := int(G.stats.get("fish", 0))
		while not m.fishing.is_empty() and t < 12.0:
			if m.fishing["state"] == "bite":
				await _press(JOY_BUTTON_X)
			await get_tree().process_frame
			t += dt
		_log("cove: caught %d" % (int(G.stats.get("fish", 0)) - n0))
	await _walk_to(c + Vector3(12, 0, -3.2), 0.7, 40.0)
	await _walk_to(c + Vector3(-5.0, 0, 5.5), 1.0, 40.0)
	await _outpost_stop("The Crab Shack", c + Vector3(-12.4, 0, 5.4))
	await _leave_for_home(c)

## Down the old mine: rocks on every level that's open.
func _visit_mine() -> void:
	var nb: Node3D = m.neighbours
	if nb.away("mine") != "" or G.time > 17.0 * 60.0:
		return
	cur_task = "down the old mine"
	if not await _interact_at("Read the signpost"):
		return
	await _menu_press("The Old Mine", "Set off")
	await _frames(5)
	if nb.here != "mine":
		_issue("mine", "bug", "Set off for the mine but never got there")
		await _close_all()
		return
	var c: Vector3 = nb.centre("mine")
	await _shot("mine", "The old mine")
	await _walk_to(c + Vector3(-1.5, 0, 9.0), 1.0, 40.0)
	await _walk_to(c + Vector3(-1.5, 0, 1.8), 1.0, 40.0)
	await _outpost_stop("Gus's table", c + Vector3(-7.6, 0, 1.6))
	await _walk_to(c + Vector3(-1.5, 0, 1.6), 1.0, 40.0)
	await _walk_to(c + nb.mine.DOOR + Vector3(0, 0, 2.4), 0.8, 40.0)
	await _face(c + nb.mine.DOOR)
	await _frames(3)
	await _press(JOY_BUTTON_X)
	await _frames(5)
	if not m.indoors:
		_issue("mine", "bug", "Couldn't go into the mine (prompt '%s')" % m.hud.prompt_lbl.text)
		await _leave_for_home(c)
		return
	var broke := int(G.mining["total"])
	for level in range(3):
		await _shot("cave%d" % level, String(G.PLACES["mine"]["levels"][level]["name"]))
		for i in range(m.room.rocks.size()):
			if not m.room.rocks[i]["node"].visible:
				continue
			var goal: Vector3 = m.room.position + m.room.rocks[i]["at"]
			if not await _cave_walk(goal, 1.45):
				_issue("mine", "bug", "Couldn't reach rock %d on level %d (at %s)" % [i, level, m.player.global_position - m.room.position])
				continue
			for k in range(4):
				if m.room.rocks[i]["node"].visible:
					await _press(JOY_BUTTON_X)
					await _wait(0.7)
			if m.room.rocks[i]["node"].visible:
				_issue("mine", "bug", "Rock %d on level %d won't break (prompt '%s')" % [i, level, m.hud.prompt_lbl.text])
		if level == 2 or not G.mine_open(level + 1):
			break
		await _cave_walk(m.room.position + m.room.ladder, 1.6)
		var was: Node3D = m.room
		await _press(JOY_BUTTON_X)
		await _frames(5)
		if m.room == was:
			_issue("mine", "bug", "Couldn't climb down from level %d (prompt '%s')" % [level, m.hud.prompt_lbl.text])
			break
	_log("mine: broke %d rocks, %d in all" % [int(G.mining["total"]) - broke, int(G.mining["total"])])
	while m.indoors:
		var was: Node3D = m.room
		await _cave_walk(was.position + Vector3(0, 0, 12.9), 1.5)
		await _press(JOY_BUTTON_X)
		await _frames(5)
		if m.room == was:
			_issue("mine", "bug", "Couldn't get out of level %d (at %s, prompt '%s')" % [was.level, m.player.global_position - was.position, m.hud.prompt_lbl.text])
			m.leave_room()
	await _leave_for_home(c)

## Feels its way round a cave to within reach of a place, and looks at it.
func _cave_walk(goal: Vector3, near: float) -> bool:
	var r: Node3D = m.room
	var start: Vector3 = m.player.global_position
	var from := {Vector2i.ZERO: Vector2i.ZERO}
	var todo := [Vector2i.ZERO]
	var end := Vector2i(999, 999)
	while not todo.is_empty():
		var q: Vector2i = todo.pop_front()
		var p := start + Vector3(q.x, 0, q.y) * 0.5
		if Vector2(p.x - goal.x, p.z - goal.z).length() < near:
			end = q
			break
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var to: Vector2i = q + d
			var at := start + Vector3(to.x, 0, to.y) * 0.5
			if not from.has(to) and _flat(r.keep_in(at)).distance_to(_flat(at)) < 0.05:
				from[to] = q
				todo.append(to)
	if end.x == 999:
		return false
	var path := []
	while end != Vector2i.ZERO:
		path.push_front(start + Vector3(end.x, 0, end.y) * 0.5)
		end = from[end]
	for p in path:
		var t := 0.0
		while _flat(m.player.global_position).distance_to(_flat(p)) > 0.35 and t < 1.5:
			var d := (_flat(p) - _flat(m.player.global_position)).normalized()
			_move(d)
			_look_along(d)
			await get_tree().process_frame
			t += dt
	_lstick(Vector2.ZERO)
	_rstick(Vector2.ZERO)
	await _face(goal)
	await _frames(3)
	return _flat(m.player.global_position).distance_to(_flat(goal)) < near + 0.9

## A treat, a better pickaxe if there's money for one, and the spares sold.
func _outpost_stop(label: String, stand: Vector3) -> void:
	var nb: Node3D = m.neighbours
	var pl: Dictionary = G.PLACES[nb.here]
	if G.time > float(pl["to"]) * 60.0:
		return
	await _walk_to(stand, 0.8, 40.0)
	for s in nb.spots():
		if s["label"] == label:
			await _face(s["pos"])
	await _frames(3)
	await _press(JOY_BUTTON_X)
	await _frames(4)
	if not m.hud.is_open() or m.hud.cur_kind != "place":
		_issue(nb.here, "bug", "%s didn't open (prompt '%s')" % [label, m.hud.prompt_lbl.text])
		await _close_all()
		return
	await _menu_press(pl["treats"][0]["name"], "Buy")
	if nb.here == "mine" and G.money > 2500.0:
		await _menu_press(pl["picks"][mini(int(G.mining["pick"]) + 1, 2)]["name"], "Buy")
	await _close_all()

func _leave_for_home(c: Vector3) -> void:
	var nb: Node3D = m.neighbours
	if nb.here == "":
		return
	var was: String = nb.here
	await _walk_to(c + Vector3(0, 0, 20.0), 1.5, 60.0)
	await _walk_to(c + nb.GATE, 1.6, 60.0)
	await _face(c + nb.GATE)
	await _frames(3)
	await _press(JOY_BUTTON_X)
	await _frames(5)
	if nb.here != "":
		_issue(was, "bug", "Couldn't walk home from %s (at %s)" % [was, m.player.global_position - c])
		nb.leave()

## The village festival: a go at every game, a dance, something to eat and a prize.
func _visit_festival() -> void:
	var nb: Node3D = m.neighbours
	if nb.away("town") != "" or G.time > 20.0 * 60.0:
		return
	if G.time < float(G.FEST["open"]) * 60.0:
		G.time = float(G.FEST["open"]) * 60.0
	cur_task = "visiting the festival"
	if not await _interact_at("Read the signpost"):
		return
	await _menu_press("Walk to the village", "Set off")
	await _frames(5)
	if nb.here != "town" or not nb.town.fest.on():
		_issue("festival", "bug", "Set off for the festival but it isn't there")
		await _close_all()
		return
	var c: Vector3 = nb.centre("town")
	await _shot("festival", "The %s" % G.fest()["name"])
	var ways := {"food": [Vector3(0, 0, 14)], "prizes": [Vector3(0, 0, 14)], "hoopla": [Vector3(0, 0, 0.6), Vector3(-3.9, 0, -4)], "ducks": [Vector3(0, 0, 0.6), Vector3(3.9, 0, -4)], "striker": [Vector3(0, 0, 0.6), Vector3(-3.9, 0, -4), Vector3(-2.6, 0, -10.5)], "dance": [Vector3(0, 0, 0.6), Vector3(-3.9, 0, -4)]}
	for key in ["hoopla", "ducks", "striker", "dance", "food", "prizes"]:
		var at: Vector3 = nb.town.fest.DANCE if key == "dance" else nb.town.fest.STALLS[key][0]
		for w in ways[key]:
			await _walk_to(c + w, 0.8, 40.0)
		var out: Vector3 = Vector3.ZERO if key == "dance" else Basis(Vector3.UP, nb.town.fest.STALLS[key][1]) * Vector3(0, 0, 2.7)
		await _walk_to(c + at + out, 1.0, 50.0)
		await _face(c + at)
		await _frames(3)
		await _press(JOY_BUTTON_X)
		await _frames(4)
		if key in ["food", "prizes"]:
			if m.hud.cur_kind != "festival" or not m.hud.is_open():
				_issue("festival", "bug", "Nothing opened at the %s stall (prompt '%s')" % [key, m.hud.prompt_lbl.text])
			elif key == "food":
				await _menu_press(G.fest()["foods"][0]["name"], "Buy")
			else:
				await _menu_press("Lucky seed bag", "6 tickets")
			await _close_all()
		elif not nb.town.fest.playing():
			if G.money >= 5.0:
				_issue("festival", "bug", "Pressed X but %s didn't start (prompt '%s')" % [key, m.hud.prompt_lbl.text])
		else:
			var had: int = G.tickets
			var from: float = G.ticks()
			while nb.town.fest.playing() and G.ticks() - from < 90000.0:
				await _press([JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN].pick_random() if key == "dance" else JOY_BUTTON_A)
				await _wait(0.3)
			if nb.town.fest.playing():
				_issue("festival", "bug", "%s never ended" % key)
				nb.town.fest.games.stop()
			_log("%s: %d tickets" % [key, G.tickets - had])
		for w in ways[key]:
			await _walk_to(c + w, 0.8, 40.0)
	await _walk_to(c + Vector3(0, 0, 14), 1.2, 60.0)
	nb.leave()
	await _frames(5)

## Strolls round the village: into every open shop, sells what's wanted, a treat, a wish and home.
func _visit_town() -> void:
	var nb: Node3D = m.neighbours
	if nb.away("town") != "" or G.time > 15.0 * 60.0:
		return
	cur_task = "visiting the village"
	if not await _interact_at("Read the signpost"):
		return
	await _menu_press("Walk to the village", "Set off")
	await _frames(5)
	if nb.here != "town":
		_issue("village", "bug", "Set off for the village but never got there")
		await _close_all()
		return
	var c: Vector3 = nb.centre("town")
	# round the fountain, between it and the benches
	var ways := {"bakery": [Vector3(0, 0, 0.6), Vector3(-3.9, 0, -4), Vector3(-8.0, 0, -7.6)], "inn": [Vector3(0, 0, 0.6), Vector3(3.9, 0, -4), Vector3(0, 0, -9.4)], "loom": [Vector3(0, 0, 0.6), Vector3(3.9, 0, -4), Vector3(8.0, 0, -7.6)], "museum": [Vector3(0, 0, 0.6), Vector3(-3.9, 0, -1.2), Vector3(-15.0, 0, 0.3)]}
	await _walk_to(c + Vector3(0, 0, 22.0), 1.2, 30.0)
	for key in ["bakery", "inn", "loom", "museum"]:
		if not nb.town.is_open(key) or nb.here == "":
			continue
		for w in ways[key]:
			await _walk_to(c + w, 0.7, 40.0)
		var door: Dictionary = {}
		for s in nb.spots():
			if String(s["label"]).begins_with("Go into") and String(nb.town.about(key)["name"]).trim_prefix("The ") in String(s["label"]):
				door = s
		await _walk_to(c + nb.town.doors[key][0], 1.0, 60.0)
		await _face(door["pos"])
		await _frames(3)
		await _press(JOY_BUTTON_X)
		await _frames(4)
		if not m.indoors:
			_issue("village", "bug", "Pressed '%s' but stayed outside (prompt '%s')" % [door["label"], m.hud.prompt_lbl.text])
			continue
		await _shot("shop_" + key, "Inside " + String(nb.town.about(key)["name"]))
		if await _cross_room({"bakery": "Mabel's counter", "inn": "Dottie's bar", "loom": "Odessa's counter", "museum": "Linden's desk"}[key]):
			await _press(JOY_BUTTON_X)
			await _frames(3)
			if m.hud.cur_kind != "shop" or not m.hud.is_open():
				_issue("village", "bug", "Nothing opened at the counter in %s" % key)
			if key == "museum":
				var given: int = G.museum.size()
				await _menu_press("Give", "Give all" if G.museum_wants().size() > 1 else "Give")
				_log("museum: gave %d, %d on show" % [G.museum.size() - given, G.museum.size()])
				await _close_all()
				await _go_out()
				for i in [2, 1, 0]:
					await _walk_to(c + ways[key][i], 0.7, 40.0)
				continue
			var had := G.shop_left(key)
			await _menu_press("%d " % had, "Sell")
			if not G.TOWN["shops"][key]["treats"].is_empty():
				await _menu_press(G.TOWN["shops"][key]["treats"][0]["name"], "Buy")
			_log("%s: sold %d" % [key, had - G.shop_left(key)])
		await _close_all()
		await _go_out()
		for i in [2, 1, 0]:
			await _walk_to(c + ways[key][i], 0.7, 40.0)
	await _walk_to(c + Vector3(0, 0, -0.7), 0.5, 20.0)
	for i in range(5):
		if not G.town_today()["wish"]:
			await _face(c + nb.town.SQ)
			await _wait(0.8)
			await _press(JOY_BUTTON_X)
			await _frames(3)
	if not G.town_today()["wish"]:
		_issue("village", "bug", "Couldn't make a wish (prompt '%s')" % m.hud.prompt_lbl.text)
	await _close_all()
	await _walk_to(c + Vector3(0, 0, 20.0), 1.5, 60.0)
	await _walk_to(c + nb.GATE, 1.6, 60.0)
	await _face(c + nb.GATE)
	await _frames(3)
	await _press(JOY_BUTTON_X)
	await _frames(5)
	if nb.here != "":
		_issue("village", "bug", "Couldn't walk home from the village")
		nb.leave()

## On a celebration day, joins in: finds the eggs, lights the rockets, carves or builds.
func _visit_event() -> void:
	if not G.is_event_day() or not G.event_open() or G.event_state()["won"]:
		return
	var e := G.event()
	cur_task = "joining in the %s" % e["name"]
	var label: String = {"eggs": "Pick up the painted egg", "fireworks": "Light the rocket", "pumpkins": "Carve the pumpkin", "snow": "Build the snowman"}[e["key"]]
	for go in range(int(e["count"]) * G.event_steps()):
		if not G.event_open():
			break
		var spot := Vector3.ZERO
		for it in m.interactables:
			if it["label"] == label and it["cond"].call() and (spot == Vector3.ZERO or it["pos"].distance_to(m.player.global_position) < spot.distance_to(m.player.global_position)):
				spot = it["pos"]
		if spot == Vector3.ZERO:
			break
		var before := str(G.event_state()["done"])
		await _walk_to(spot, 1.6, 120.0)
		await _face(spot)
		await _frames(3)
		if m.cur_inter.get("label", "") != label:
			await _walk_to(spot, 1.0, 15.0)
			await _face(spot)
			await _frames(3)
		await _press(JOY_BUTTON_X)
		await _frames(3)
		if m.hud.cur_kind == "carve" and m.hud.modal.visible:
			await _menu_press("Cheerful", "Carve")
			await _close_all()
		await _frames(3)
		if str(G.event_state()["done"]) == before:
			_issue("event", "bug", "Couldn't '%s' at %s (prompt: '%s')" % [label, spot.round(), m.cur_inter.get("label", "")])
			break
	_log("%s: %d of %d" % [e["name"], G.event_count(), int(e["count"])])

func _evening_event() -> void:
	if G.is_event_day() and G.event()["key"] == "fireworks":
		await _wait_until(20 * 60 + 5)
	await _visit_event()

## On fair days, takes a harvest basket to the judging table.
func _visit_fair() -> void:
	if not G.fair_open() or G.fair_entered == G.day:
		return
	cur_task = "entering the fair"
	var kinds := G.fair_basket().size()
	var cash0 := G.money
	if await _interact_at("Fair judging table"):
		await _frames(3)
		if m.hud.cur_kind != "fair":
			_issue("fair", "bug", "The judging table didn't open the fair menu")
			return
		await _shot("fair", "The %s" % G.fair()["name"])
		if G.fair_tier(kinds).is_empty():
			_log("too few kinds for a ribbon (%d)" % kinds)
		else:
			await _menu_press("Enter your basket", "Enter")
			if G.fair_entered != G.day or G.money <= cash0:
				_issue("fair", "bug", "Entering a basket of %d goods didn't win anything" % kinds)
			else:
				counters["ribbons"] = int(counters.get("ribbons", 0)) + 1
				_log("won a ribbon at the %s: %s" % [G.fair()["name"], G.stats["ribbons"][-1]])
		await _close_all()
	else:
		_issue("fair", "bug", "Couldn't reach the fair judging table on fair day")

## Reads the newest letter when the mailbox flag is up, and checks its gift arrived.
func _check_mail() -> void:
	if G.unread_mail() == 0:
		return
	cur_task = "checking the mailbox"
	var u0 := G.unread_mail()
	var cash0 := G.money
	if await _interact_at("Check the mailbox"):
		await _frames(3)
		if m.hud.cur_kind != "mail":
			_issue("mail", "bug", "The mailbox prompt didn't open the letters")
		elif G.unread_mail() != u0 - 1:
			_issue("mail", "bug", "Opening the mailbox didn't mark the newest letter read (%d -> %d unread)" % [u0, G.unread_mail()])
		else:
			counters["letters"] = int(counters.get("letters", 0)) + 1
			var l: Dictionary = G.mail[m.hud.mail_open]
			_log("read a letter from %s: %s%s" % [G.letter_from(l), l["title"], (" (with %s)" % G.gift_text(l["gift"])) if not l["gift"].is_empty() else ""])
			if l["gift"].has("money") and G.money < cash0 + float(l["gift"]["money"]) - 0.01:
				_issue("mail", "bug", "A letter's money gift didn't arrive")
			if u0 > 1:
				await _shot("mail", "Reading the mail")
		await _close_all()

## Builds the first workbench project the bot can afford.
func _build_project() -> void:
	var pick := {}
	for pr in G.PROJECTS:
		if G.can_build(pr["id"]) and G.money >= float(pr["price"]) + 300:
			pick = pr
			break
	if pick.is_empty():
		return
	cur_task = "building at the workbench"
	if await _interact_at("Workbench"):
		var n0 := G.built.size()
		if await _menu_press(String(pick["name"]), "Build"):
			if G.built.size() != n0 + 1 or not G.built.get(pick["id"], false):
				_issue("build", "bug", "Pressed Build on '%s' but it wasn't built" % pick["name"])
			else:
				counters["built"] = int(counters.get("built", 0)) + 1
				_log("built the %s (lumber left %d)" % [pick["name"], G.wood])
				await _shot("built_" + String(pick["id"]), "Building the %s at the workbench" % String(pick["name"]).to_lower())
		await _close_all()

# ---------------------------------------------------------------- chaos
const CHAOS_BUTTONS := [JOY_BUTTON_A, JOY_BUTTON_B, JOY_BUTTON_X, JOY_BUTTON_Y, JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER,
	JOY_BUTTON_START, JOY_BUTTON_BACK, JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_LEFT_STICK]

func _day_chaos() -> void:
	# random walks to random places, mashing buttons on the way; never sleeps on purpose
	var d0 := G.day
	var n := 0
	while G.day == d0 and m.started:
		cur_task = "chaos"
		var r := rng.randf()
		if r < 0.35:
			_lstick(Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)))
			_rstick(Vector2(rng.randf_range(-1, 1), rng.randf_range(-0.5, 0.5)) if rng.randf() < 0.4 else Vector2.ZERO)
			await _wait(rng.randf_range(0.3, 2.5))
		elif r < 0.75:
			await _press(CHAOS_BUTTONS[rng.randi() % CHAOS_BUTTONS.size()])
			await _wait(rng.randf_range(0.05, 0.6))
		elif r < 0.85:
			_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
			_rstick(Vector2.from_angle(rng.randf() * TAU))
			await _wait(rng.randf_range(0.1, 0.8))
			_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
			_rstick(Vector2.ZERO)
			await _frames(3)
		elif r < 0.93:
			_lstick(Vector2.ZERO)
			var p := Vector3(rng.randf_range(-80, 80), 0, rng.randf_range(-80, 80))
			await _walk_to(p, 2.0, 40.0)
		else:
			await _get_in()
			if m.driving:
				_lstick(Vector2(rng.randf_range(-1, 1), -1.0))
				await _wait(rng.randf_range(1.0, 5.0))
				await _get_out()
		n += 1
		if n % 150 == 0:
			_lstick(Vector2.ZERO)
			await _shot("chaos", "Chaos bot mid-mash (%s)" % _clock())
	_lstick(Vector2.ZERO)
	_rstick(Vector2.ZERO)
