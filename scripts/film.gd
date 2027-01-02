extends Node
## Films the little how-to videos for the tutorial, by really playing the game (not exported).
##   tools/film.sh NAME[,NAME...]      writes videos/NAME.ogv and videos/NAME.png
## Run with --film=NAME --out=DIR and --fixed-fps 30; saves numbered pictures at 640 x 360.

const FPS := 15.0

var m: Node3D
var out := ""
var which := ""
var n := 0
var eye: Camera3D                  # the film camera; the game's own camera carries on underneath
var off := Vector3(3, 2.2, 3)      # where it stands, seen from the farmer
var at := Vector3(0, 1.0, 0)
var follow: Node3D
var own := true                    # false: film what the game's camera sees
var crop := Rect2(0, 0, 1280, 720)
var crop_to := Rect2(0, 0, 1280, 720)
var show_hud := false
var ptr: Control
var rolling := false

func _ready() -> void:
	m = get_parent()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--film="):
			which = a.substr(7)
		if a.begins_with("--out="):
			out = a.substr(6)
	G.film_ms = 60000.0
	_run.call_deferred()

func _process(delta: float) -> void:
	G.film_ms += delta * 1000.0

# ---------------------------------------------------------------- the camera crew
func _frames(k: int) -> void:
	for i in range(k):
		await get_tree().process_frame

func _shoot() -> void:
	m.hud.root.visible = show_hud
	m.hud.journal.modulate.a = 1.0 if show_hud else 0.0
	if own:
		var p := follow.global_position
		p.y = 0.0
		var want := p + off
		eye.global_position = eye.global_position.lerp(want, 0.21) if rolling else want
		eye.look_at(p + at)
	var playing: Node3D = m.fest_game()
	if playing:
		playing.cam.current = true       # the stalls have a camera of their own
	else:
		eye.current = own
		m.cam.current = not own
	crop = Rect2(crop.position.lerp(crop_to.position, 0.24), crop.size.lerp(crop_to.size, 0.24)) if rolling else crop_to
	await get_tree().process_frame
	if not rolling:
		return
	# the game runs at 30 a second, and every other one is drawn and kept
	RenderingServer.render_loop_enabled = false
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	if DisplayServer.get_name() == "headless":
		n += 1   # a quick rehearsal, without film in the camera
		return
	var img := get_viewport().get_texture().get_image()
	if crop.size.x < 1279.0:
		img = img.get_region(Rect2i(crop))
	img.convert(Image.FORMAT_RGB8)
	img.resize(640, 360, Image.INTERPOLATE_CUBIC if crop.size.x < 700.0 else Image.INTERPOLATE_BILINEAR)
	img.save_jpg("%s/%s_%04d.jpg" % [out, which, n], 0.96)
	n += 1

## Rolls for s seconds; each frame calls each.call(0..1) if given.
func _roll(s: float, each: Callable = Callable()) -> void:
	var k := int(s * FPS)
	for i in range(k):
		if each.is_valid():
			each.call(i / float(maxi(k - 1, 1)))
		await _shoot()

func _begin() -> void:
	# settle unseen, then a few drawn frames so the light has caught up
	RenderingServer.render_loop_enabled = false
	for i in range(14):
		await _shoot()
	RenderingServer.render_loop_enabled = true
	for i in range(8):
		await _shoot()
	rolling = true

func _key(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.pressed = down
	Input.parse_input_event(e)

func _tap(k: Key) -> void:
	_key(k, true)
	await _roll(0.1)
	_key(k, false)

func _yaw_to(p: Vector3) -> float:
	var d: Vector3 = p - m.player.global_position
	return atan2(-d.x, -d.z)

func _face(p: Vector3) -> void:
	m.yaw = _yaw_to(p)
	m.player.face = m.yaw + PI
	m.player.rotation.y = m.player.face

## Walks to p with the W key held, turning gently.
func _walk(p: Vector3, near: float = 0.25, most: float = 9.0, jog: bool = false) -> void:
	_key(KEY_W, true)
	if jog:
		_key(KEY_SHIFT, true)
	var t := 0.0
	while t < most:
		var d: Vector3 = p - m.player.global_position
		d.y = 0
		if d.length() < near:
			break
		m.yaw = lerp_angle(m.yaw, _yaw_to(p), 0.3 if d.length() > 1.2 else 0.8)
		await _shoot()
		t += 1.0 / FPS
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)

# ---------------------------------------------------------------- pressing buttons on screen
class Pointer extends Control:
	var press := 0.0
	func _draw() -> void:
		if press > 0.0:
			draw_arc(Vector2.ZERO, 10.0 + 26.0 * press, 0, TAU, 40, Color(0.88, 0.44, 0.37, 1.0 - press), 5.0, true)
		var a := PackedVector2Array([Vector2(0, 0), Vector2(0, 34), Vector2(8, 27), Vector2(14, 40), Vector2(20, 37), Vector2(14.5, 24.5), Vector2(25, 24)])
		draw_colored_polygon(a, Color("fffdf6"))
		a.append(a[0])
		draw_polyline(a, Color("55392a"), 3.0, true)

func _find(node: Node, text: String) -> BaseButton:
	for c in node.get_children():
		if c is Button and c.is_visible_in_tree() and String(c.text).begins_with(text) and not c.disabled:
			return c
		var r := _find(c, text)
		if r:
			return r
	return null

## Frames an open window: the middle of the screen, a bit bigger than life.
func _window(x: float = 260.0, y: float = 80.0, w: float = 760.0) -> void:
	crop_to = Rect2(x, y, w, w * 9.0 / 16.0)

func _click(text: String, wait: float = 0.7) -> void:
	var b := _find(m.hud.root, text)
	if b == null:
		b = _find(m.hud.journal, text)
	if b == null:
		print("FILM no button ", text)
		return
	await _press_at(b.get_global_rect().get_center(), func(): b.pressed.emit(), wait)

func _press_at(p: Vector2, act: Callable, wait: float) -> void:
	ptr.visible = true
	var from := ptr.position
	await _roll(0.6, func(t: float): ptr.position = from.lerp(p, smoothstep(0.0, 1.0, t)))
	await _roll(0.12)
	act.call()
	await _roll(0.3, func(t: float):
		ptr.press = maxf(0.01, t)
		ptr.queue_redraw())
	ptr.press = 0.0
	ptr.queue_redraw()
	await _roll(wait)

# ---------------------------------------------------------------- the set
func _run() -> void:
	RenderingServer.render_loop_enabled = false
	seed(5)
	await _frames(12)
	m.start_game(false)
	m.hud.close_modal()
	G.gfx = 1
	G.third_person = true
	m.apply_gfx()
	m.env.ssil_enabled = false
	m.sun.directional_shadow_max_distance = 48.0
	m.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	m.env.ssao_enabled = false
	m.grass_inst.multimesh.visible_instance_count = m.grass_inst.multimesh.instance_count / 4
	get_viewport().scaling_3d_scale = 0.5
	get_viewport().msaa_3d = Viewport.MSAA_2X
	m.cam_attr.dof_blur_far_enabled = false
	G.time = 10 * 60
	G.weather = "sun"
	eye = Camera3D.new()
	eye.fov = 42.0
	eye.far = 420.0
	eye.attributes = m.cam_attr
	eye.cull_mask = m.cam.cull_mask
	add_child(eye)
	follow = m.player
	ptr = Pointer.new()
	ptr.position = Vector2(860, 560)
	ptr.visible = false
	ptr.z_index = 100
	var cl := CanvasLayer.new()
	cl.layer = 100
	add_child(cl)
	cl.add_child(ptr)
	var t0 := Time.get_ticks_msec()
	await call("_" + which)
	print("FILMED %s %d frames in %d s" % [which, n, (Time.get_ticks_msec() - t0) / 1000])
	get_tree().quit()

func _cell(i: int, j: int) -> Vector3:
	return m.fields[0].cell_center(j * m.fields[0].cw + i)

func _set_cells(i0: int, i1: int, j0: int, j1: int, d: Dictionary) -> void:
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			G.cells["A"][j * m.fields[0].cw + i].merge(d, true)
			m.fields[0].mark(j * m.fields[0].cw + i)

## Works along a row of plots with one tool, standing just beside each.
func _work_row(tool: int, j: int, i0: int, k: int) -> void:
	m.tool = tool
	for i in range(k):
		var c := _cell(i0 + i, j)
		await _walk(c + Vector3(0, 0, 1.9), 0.3, 2.5)
		_face(c)
		m.pitch = 0.75
		await _roll(0.25)
		await _tap(KEY_SPACE)
		await _roll(0.45)

func _start_at(p: Vector3, look: Vector3) -> void:
	m.player.global_position = p
	_face(look)

# ---------------------------------------------------------------- the films
func _walk_about() -> void:
	_start_at(Vector3(0.5, 0, -24.5), Vector3(0, 0, -10))
	own = false
	m.pitch = 0.25
	await _begin()
	await _roll(0.4)
	await _walk(Vector3(-1.5, 0, -18.0), 0.5, 3.0)
	var y0: float = m.yaw
	await _roll(1.6, func(t: float): m.yaw = y0 + sin(t * TAU) * 0.55)
	await _walk(Vector3(6.5, 0, -14.0), 0.5, 3.5, true)
	await _tap(KEY_V)
	await _roll(0.5)
	y0 = m.yaw
	await _roll(1.4, func(t: float): m.yaw = y0 - smoothstep(0.0, 1.0, t) * 0.9)
	await _tap(KEY_V)
	await _roll(0.6)

func _hoe() -> void:
	_start_at(_cell(6, 4) + Vector3(-0.6, 0, 2.6), _cell(6, 4))
	off = Vector3(3.6, 2.7, 4.2)
	at = Vector3(0.2, 0.6, -1.0)
	await _begin()
	await _roll(0.3)
	await _work_row(1, 4, 6, 4)
	await _roll(0.6)

func _sow() -> void:
	_set_cells(4, 10, 3, 5, {"s": 1})
	_start_at(_cell(6, 4) + Vector3(-0.6, 0, 2.6), _cell(6, 4))
	off = Vector3(-3.6, 2.7, 4.2)
	at = Vector3(0.0, 0.6, -1.0)
	await _begin()
	await _roll(0.3)
	await _work_row(2, 4, 6, 4)
	await _roll(0.6)

func _water() -> void:
	_set_cells(3, 11, 2, 5, {"s": 2, "c": "wheat", "g": 1.2, "w": false})
	_start_at(_cell(6, 5) + Vector3(-0.6, 0, 2.6), _cell(6, 5))
	off = Vector3(3.8, 2.6, 3.9)
	at = Vector3(0.2, 0.6, -1.0)
	await _begin()
	await _roll(0.3)
	await _work_row(3, 5, 6, 4)
	await _roll(0.6)

func _harvest() -> void:
	_set_cells(3, 11, 2, 5, {"s": 2, "c": "pumpkin", "g": 30.0, "w": true})
	_start_at(_cell(6, 5) + Vector3(-0.6, 0, 2.6), _cell(6, 5))
	off = Vector3(3.8, 2.6, 3.9)
	at = Vector3(0.2, 0.6, -1.0)
	await _begin()
	await _roll(0.3)
	await _work_row(0, 5, 6, 4)
	await _roll(0.6)

func _tractor() -> void:
	m.tractor.global_position = Vector3(-56.0, 0, 9.0)
	m.tractor.heading = PI / 2.0
	m.tractor.rotation.y = PI / 2.0
	_start_at(Vector3(-55.0, 0, 13.0), Vector3(-56, 0, 9))
	off = Vector3(5.0, 3.2, 7.0)
	at = Vector3(0, 1.0, -2.0)
	await _begin()
	await _walk(Vector3(-55.6, 0, 11.4), 0.4, 2.0)
	_face(m.tractor.global_position)
	await _roll(0.3)
	await _tap(KEY_E)
	follow = m.tractor
	off = Vector3(3.0, 4.0, 9.5)
	at = Vector3(0.5, 0.8, 0)
	await _roll(0.7)
	await _tap(KEY_SPACE)
	await _roll(0.5)
	_key(KEY_W, true)
	await _roll(4.6)
	_key(KEY_W, false)
	await _roll(0.5)

func _reaper() -> void:
	_set_cells(0, 11, 0, 9, {"s": 2, "c": "wheat", "g": 30.0, "w": true})
	G.imps["harvester"] = true
	m.tractor.global_position = Vector3(-60.0, 0, 6.0)
	m.tractor.heading = PI / 2.0
	m.tractor.rotation.y = PI / 2.0
	m._enter_tractor()
	m.tractor.set_imp("harvester")
	follow = m.tractor
	off = Vector3(6.0, 4.2, 8.5)
	at = Vector3(0.5, 0.8, 0)
	await _begin()
	await _roll(0.4)
	await _tap(KEY_SPACE)
	await _roll(0.4)
	_key(KEY_W, true)
	await _roll(4.2)
	_key(KEY_W, false)
	# then to the silo
	m.tractor.global_position = m.SILO + Vector3(-9.0, 0, 8.5)
	m.tractor.lowered = false
	m.tractor.speed = 3.0
	rolling = false
	off = Vector3(4.0, 5.0, 14.0)
	at = Vector3(3.0, 2.0, -3.0)
	await _shoot()
	rolling = true
	_key(KEY_W, true)
	await _roll(1.3)
	_key(KEY_W, false)
	await _roll(1.4)

func _sell() -> void:
	G.inv["wheat"] = 48
	G.inv["egg"] = 6
	G.inv["pumpkin"] = 9
	_start_at(m.MARKET + Vector3(0.6, 0, 7.4), m.MARKET)
	off = Vector3(3.4, 2.6, 4.8)
	at = Vector3(-0.4, 1.3, -2.4)
	await _begin()
	await _walk(m.MARKET + Vector3(0.0, 0, 3.4), 0.4, 3.0)
	await _roll(0.4)
	await _tap(KEY_E)
	show_hud = true
	_window()
	await _roll(0.9)
	await _click("Sell all")
	await _click("Buy", 1.2)
	await _click("+10", 0.9)

func _home() -> void:
	G.inv["egg"] = 4
	G.inv["milk"] = 2
	G.inv["wheat"] = 9
	G.time = 19.5 * 60
	_start_at(m.HOUSE + Vector3(1.0, 0, 10.4), m.HOUSE)
	off = Vector3(4.2, 2.8, 6.0)
	at = Vector3(-0.6, 1.4, -2.5)
	await _begin()
	await _walk(m.HOUSE + Vector3(0, 0, 7.4), 0.4, 3.0)
	await _tap(KEY_E)
	own = false
	G.third_person = false
	m.pitch = 0.16
	await _roll(1.8, func(t: float): m.yaw = sin(t * TAU) * 0.4)
	m.hud.open("home", "Kitchen")
	show_hud = true
	_window()
	await _roll(1.0)
	await _click("Cook", 0.8)
	await _click("Rest", 0.6)
	await _press_at(_find(m.hud.root, "Sleep").get_global_rect().get_center(), func(): pass, 0.9)

func _hens() -> void:
	G.chickens = 4
	G.eggs_wait = 4
	G.world_changed.emit()
	await _frames(4)
	_start_at(m.COOP + Vector3(-1.4, 0, 6.6), m.COOP + Vector3(-1.4, 0, 0))
	off = Vector3(3.6, 2.6, 4.6)
	at = Vector3(-0.5, 1.2, -2.0)
	await _begin()
	await _walk(m.COOP + Vector3(-1.4, 0, 4.6), 0.4, 2.0)
	await _tap(KEY_E)
	own = false
	G.third_person = false
	m.pitch = 0.3
	await _roll(1.8, func(t: float): m.yaw = sin(t * TAU) * 0.4)
	m.hud.open("coop")
	show_hud = true
	_window()
	await _roll(1.0)
	await _click("Collect", 0.8)
	await _click("Cuddle", 0.9)

func _fishing() -> void:
	G.time = 9 * 60
	var p: Vector3 = m.POND + Vector3(-cos(0.5), 0, -sin(0.5)) * (m.POND_R - 0.1)
	_start_at(p, m.POND)
	var d: Vector3 = (m.POND - p).normalized()
	var side := d.rotated(Vector3.UP, PI / 2.0)
	off = side * 6.2 + d * 2.6 + Vector3(0, 2.0, 0)
	at = d * 2.1 + Vector3(0, 0.95, 0)
	await _begin()
	await _roll(0.4)
	await _tap(KEY_E)
	m.fishing["t"] = 2.0
	await _roll(2.7)
	seed(11)
	await _tap(KEY_E)
	off = side * 3.2 + d * 4.4 + Vector3(0, 1.9, 0)
	at = Vector3(0, 1.75, 0)
	if is_instance_valid(m.pond.catch_node):
		m.pond.catch_node.rotation.y = 0.6
	await _roll(2.4)

func _boat() -> void:
	var d: Transform3D = m.pond.dock.global_transform
	_start_at(d * Vector3(-3.2, 0, 1.0), d * Vector3(1.0, 0, 1.2))
	off = Vector3(-4.0, 4.0, 6.4)
	at = Vector3(1.0, 0.6, 0)
	await _begin()
	await _walk(d * Vector3(0.6, 0, 1.0), 0.4, 3.0)
	_face(d * Vector3(1.3, 0, 1.75))
	await _roll(0.3)
	await _tap(KEY_E)
	off = Vector3(-3.0, 3.6, 7.6)
	await _roll(0.4)
	_key(KEY_W, true)
	await _roll(2.4)
	_key(KEY_D, true)
	await _roll(1.2)
	_key(KEY_D, false)
	await _roll(1.6)
	_key(KEY_W, false)
	await _roll(0.6)

func _ride() -> void:
	G.money = 5000.0
	G.buy_horse(0, "Clover")
	var h: Node3D = m.horse
	h.body.position = Vector3(-88.5, 0, 26.0)
	h.state = "stay"
	_start_at(Vector3(-79.0, 0, 33.5), h.body.position)
	off = Vector3(3.6, 2.4, 3.6)
	at = Vector3(-1.0, 1.0, 0)
	await _begin()
	await _roll(0.4)
	await _tap(KEY_R)
	await _roll(2.4)
	h.mount()
	off = Vector3(5.6, 2.8, 4.0)
	at = Vector3(0, 1.3, 0)
	await _roll(0.7)
	# round the course: over the first few jumps
	_key(KEY_W, true)
	_key(KEY_SHIFT, true)
	var a: float = h.START + 0.35
	var t := 0.0
	while t < 5.2:
		var p: Vector3 = m.player.global_position
		var here := atan2((p.z - 8.0) / 20.5, (p.x + 81.0) / 10.5)
		var to: Transform3D = h._oval(here + 0.3)
		m.yaw = lerp_angle(m.yaw, _yaw_to(to.origin), 0.35)
		off = off.lerp(Vector3(8.0, 3.0, 2.0), 0.06)
		for j in h.JUMPS:
			var q: Vector3 = h._oval(j).origin
			if h.hop <= 0.0 and Vector2(p.x - q.x, p.z - q.z).length() < 3.1 and (q - p).dot(Vector3(-sin(m.yaw), 0, -cos(m.yaw))) > 1.0:
				h.jump()
		await _shoot()
		t += 1.0 / FPS
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	await _roll(1.0)
	h.dismount()
	await _roll(0.9)

func _furnish() -> void:
	G.money = 5000.0
	m.enter_room(m.home)
	var h: Node3D = m.home
	var o: Vector3 = h.position
	_start_at(o + Vector3(1.0, 0, 1.6), o + Vector3(-4.2, 0, 3.7))
	own = false
	G.third_person = false
	m.set_third_person(false)
	m.pitch = 0.2
	await _begin()
	show_hud = true
	await _roll(0.6)
	m.hud.open("home", "Furniture")
	_window()
	await _roll(0.8)
	m.hud.scroll.scroll_vertical = 0
	await _press_at(Vector2(430, 400), func():
		G.buy_furniture("armchair")
		m.hud.close_modal()
		h.arrange.fetch(G.attic.size() - 1), 0.1)
	ptr.visible = false
	crop_to = Rect2(0, 0, 1280, 720)
	var y0: float = m.yaw
	var y1 := _yaw_to(o + Vector3(-1.3, 0, 0.7))
	await _roll(1.6, func(t: float):
		m.yaw = lerp_angle(y0, y1, smoothstep(0.0, 1.0, t))
		m.pitch = lerpf(0.2, 0.5, t))
	await _roll(0.4)
	for i in range(2):
		await _tap(KEY_R)
		await _roll(0.4)
	for i in range(2):
		await _tap(KEY_Q)
		await _roll(0.5)
	await _tap(KEY_E)
	await _roll(1.0)
	h.arrange.stop()
	await _roll(0.8)

func _cook() -> void:
	G.inv["egg"] = 3
	G.inv["milk"] = 2
	G.inv["wheat"] = 9
	G.inv["potato"] = 6
	G.xp = G.xp_for(4) + 5.0
	G.new_recipes()
	m.enter_room(m.home)
	var o: Vector3 = m.home.position
	_start_at(o + Vector3(2.2, 0, -1.7), o + Vector3(4.6, 0, -2.5))
	own = false
	G.third_person = false
	m.set_third_person(false)
	m.pitch = 0.2
	await _begin()
	show_hud = true
	await _roll(0.9)
	m.hud.dish = "potato_soup"
	m.hud.open("home", "Kitchen")
	_window()
	await _roll(0.8)
	m.hud.dish = "pancakes"
	m.hud.refresh()
	await _roll(0.9)
	await _click("Pack for later", 1.0)
	await _click("Cook", 1.0)
	m.hud.close_modal()
	ptr.visible = false
	crop_to = Rect2(0, 0, 1280, 720)
	var y0 := _yaw_to(o + Vector3(4.6, 0, -2.5))
	var y1 := _yaw_to(o + Vector3(3.5, 0, 1.0))
	await _roll(1.6, func(t: float):
		m.yaw = lerp_angle(y0, y1, smoothstep(0.0, 1.0, t))
		m.pitch = lerpf(0.2, 0.36, t))
	var p0: Vector3 = m.player.global_position
	await _roll(1.0, func(t: float):
		m.player.global_position = p0.lerp(o + Vector3(3.0, 0, -0.5), smoothstep(0.0, 1.0, t))
		_face(o + Vector3(3.5, 0, 1.0))
		m.pitch = lerpf(0.36, 0.52, t))
	await _roll(1.0)

func _garden() -> void:
	G.money = 5000.0
	G.garden = [{"id": "picket", "c": 0, "x": 5.0, "z": -10.6, "t": 0, "w": 0}, {"id": "picket", "c": 0, "x": 7.0, "z": -10.6, "t": 0, "w": 0}, {"id": "roundbed", "c": 1, "x": 10.6, "z": -9.0, "t": 0, "w": 0}]
	m.garden.furnish()
	_start_at(Vector3(4.6, 0, -5.4), Vector3(9.4, 0, -8.6))
	own = false
	G.third_person = false
	m.set_third_person(false)
	m.pitch = 0.3
	await _begin()
	show_hud = true
	await _roll(0.5)
	await _tap(KEY_G)
	m.hud.open("garden", "Water and light")
	_window()
	await _roll(0.9)
	await _press_at(Vector2(620, 560), func():
		G.buy_furniture("lilypool")
		m.hud.close_modal()
		m.garden.plot.fetch(G.shed.size() - 1), 0.1)
	ptr.visible = false
	crop_to = Rect2(0, 0, 1280, 720)
	var y0: float = m.yaw
	var y1 := _yaw_to(Vector3(8.0, 0, -7.9))
	await _roll(1.5, func(t: float):
		m.yaw = lerp_angle(y0, y1, smoothstep(0.0, 1.0, t))
		m.pitch = lerpf(0.3, 0.42, t))
	await _roll(0.3)
	for i in range(2):
		await _tap(KEY_R)
		await _roll(0.4)
	await _tap(KEY_Q)
	await _roll(0.5)
	await _tap(KEY_E)
	await _roll(0.9)
	m.garden.plot.stop()
	await _roll(1.2)

func _wild() -> void:
	var w: Node3D = m.wild
	G.day = 3
	G.time = 11.0 * 60.0
	G.nature = {"old_coin": 1, "fox": 1, "peacock_butterfly": 1}
	w.clear()
	w.look_in = 9999.0
	var b := Vector3(20, 0, 18)
	var bug: Dictionary = w.spawn("peacock_butterfly", {"at": b})
	bug["seed"] = 4.0 - G.ticks() / 1000.0 * 0.55
	bug["grow"] = 1.0
	own = false
	G.third_person = false
	m.set_third_person(false)
	_start_at(b + Vector3(1.0, 0, 5.6), b)
	m.pitch = 0.28
	await _begin()
	show_hud = true
	var t := 0.0
	_key(KEY_W, true)
	while t < 3.0 and m.player.global_position.distance_to(Vector3(bug["node"].position.x, 0, bug["node"].position.z)) > 2.0:
		m.yaw = lerp_angle(m.yaw, _yaw_to(bug["node"].position), 0.3)
		await _shoot()
		t += 1.0 / FPS
	_key(KEY_W, false)
	_face(bug["node"].position)
	await _roll(0.3)
	w.net(bug)
	await _roll(2.4)
	# a fox in the long grass
	rolling = false
	var f := b + Vector3(-3.5, 0, -2.5)
	_start_at(f + Vector3(1.5, 0, 4.6), f)
	w.was = Vector3.INF
	for i in range(3):
		await _shoot()
	w.pace = 0.0
	var fox: Dictionary = w.spawn("fox", {"at": f})
	fox["node"].rotation.y = 0.5
	fox["grow"] = 1.0
	fox["t"] = 99.0
	m.pitch = 0.24
	for i in range(30):
		await _shoot()
	rolling = true
	await _roll(0.5)
	w.sketch(fox)
	await _roll(4.2)
	# and something in the ground
	rolling = false
	w.clear()
	G.dig_day = G.day
	G.digs = [[b.x - 1.5, b.z + 2.0]]
	w.refresh()
	var d := b + Vector3(-1.5, 0, 2)
	_start_at(d + Vector3(0.6, 0, 1.55), d)
	m.pitch = 0.72
	for i in range(30):
		await _shoot()
	rolling = true
	await _roll(0.6)
	w._dig(0)
	await _roll(2.6)

func _museum() -> void:
	G.day = 3
	G.time = 11.0 * 60.0
	m.neighbours.go("town")
	var tn: Node3D = m.neighbours.town
	G.museum = G.CREATURES.keys().filter(func(k): return not k in ["swallowtail", "ammonite", "owl"]) + G.FISHES.keys().filter(func(k): return k != "koi")
	G.satchel = {"swallowtail": 1, "ammonite": 1, "owl": 1}
	G.inv["koi"] = 1
	tn.enter("museum")
	own = false
	G.third_person = false
	m.set_third_person(false)
	var r: Vector3 = m.room.position
	_start_at(r + Vector3(4.6, 0, 6.15), r + Vector3(4.9, 0, 3.95))
	m.pitch = 0.1
	await _begin()
	show_hud = true
	await _roll(0.6)
	tn.counter()
	_window()
	await _roll(0.9)
	await _click("Give all", 1.3)
	m.hud.close_modal()
	ptr.visible = false
	crop_to = Rect2(0, 0, 1280, 720)
	rolling = false
	_start_at(r + Vector3(1.6, 0, 1.6), r + Vector3(6, 0, -2))
	m.pitch = 0.2
	for i in range(20):
		await _shoot()
	rolling = true
	var y0: float = m.yaw
	await _roll(4.6, func(t: float): m.yaw = y0 + smoothstep(0.0, 1.0, t) * 1.75)
	_key(KEY_W, true)
	await _roll(0.8, func(_t): m.yaw = lerp_angle(m.yaw, 0.0, 0.2))
	_key(KEY_W, false)
	await _roll(2.0)

func _cove() -> void:
	G.day = 3
	G.time = 9.0 * 60.0
	m.neighbours.go("cove")
	var cv: Node3D = m.neighbours.cove
	var c: Vector3 = m.neighbours.centre("cove")
	G.cove = {"day": 3, "left": [[9, "scallop"], [12, "cockle"], [6, "conch"], [4, "sea_glass"], [15, "periwinkle"]]}
	cv.refresh()
	var s: Vector3 = cv.shells[9].global_position
	_start_at(s + Vector3(3.6, 0, 4.2), s)
	off = Vector3(4.6, 2.5, 4.6)
	at = Vector3(-1.0, 0.8, -2.2)
	await _begin()
	await _walk(s + Vector3(0.5, 0, 0.8), 0.3)
	await _roll(0.2)
	_face(s)
	await _tap(KEY_E)
	off = Vector3(3.2, 1.9, -3.0)
	at = Vector3(0, 1.95, 0)
	await _roll(2.2)
	rolling = false
	_start_at(c + Vector3(12, 0.78, -33.6), c + Vector3(12, 0, -60))
	cv.on_jetty = true
	off = Vector3(-5.4, 2.4, 1.6)
	at = Vector3(1.0, 1.0, -2.6)
	for i in range(14):
		await _shoot()
	rolling = true
	await _walk(c + Vector3(12, 0.78, -35.4), 0.3, 3.0)
	m.yaw = 0.0
	await _roll(0.2)
	seed(8)
	await _tap(KEY_E)
	m.fishing["t"] = 1.6
	await _roll(2.3)
	await _tap(KEY_E)
	off = Vector3(-3.1, 2.0, -4.3)
	at = Vector3(0, 2.2, 0)
	await _roll(2.6)

func _mine() -> void:
	G.day = 3
	G.time = 10.0 * 60.0
	G.mining = {"day": 3, "salt": 11, "broken": [[], [], []], "total": 12, "pick": 1}
	m.neighbours.go("mine")
	var mn: Node3D = m.neighbours.mine
	var c: Vector3 = m.neighbours.centre("mine")
	_start_at(c + Vector3(0.6, 0, -6.5), c + mn.DOOR)
	off = Vector3(3.6, 2.2, 7.0)
	at = Vector3(-0.4, 1.9, -3.5)
	await _begin()
	await _walk(c + mn.DOOR + Vector3(0, 0, 2.6), 0.4)
	await _tap(KEY_E)
	rolling = false
	mn.climb(1)
	var r: Node3D = m.room
	own = false
	m.set_third_person(false)
	G.third_person = false
	var which_rock := 0
	for i in range(r.rocks.size()):
		if G.rock(1, i).has("gem"):
			which_rock = i
	var p: Vector3 = r.position + r.rocks[which_rock]["at"]
	_start_at(r.position + Vector3(0.4, 0, 6.5), r.position + Vector3(-1, 0, -4))
	m.pitch = 0.05
	for i in range(18):
		await _shoot()
	rolling = true
	var y0: float = m.yaw
	await _roll(2.4, func(t: float): m.yaw = y0 + sin(t * PI) * 0.5)
	rolling = false
	_start_at(r.keep_in(p + (r.position - p).normalized() * 1.9), p)
	m.pitch = 0.42
	for i in range(18):
		await _shoot()
	rolling = true
	await _roll(0.5)
	for k in range(2):
		await _tap(KEY_E)
		await _roll(0.75)
	await _roll(2.6)

func _chop() -> void:
	var best := 0
	var bd := INF
	for i in range(m.woodwork.pts.size()):
		var q: Vector3 = m.woodwork.pts[i][0]
		var dd := q.distance_to(Vector3(-64, 0, 44))
		if dd < bd:
			bd = dd
			best = i
	var tr: Vector3 = m.woodwork.pts[best][0]
	tr.y = 0
	_start_at(tr + Vector3(0.6, 0, -4.0), tr)
	off = Vector3(5.0, 1.9, -5.4)
	at = Vector3(-0.4, 1.9, 1.2)
	await _begin()
	await _walk(tr + Vector3(0.2, 0, -1.5), 0.35, 2.5)
	_face(tr)
	await _roll(0.2)
	for i in range(3):
		await _tap(KEY_E)
		await _roll(0.7)
	await _roll(1.6)
	G.wood = 60
	m.hud.open("build")
	show_hud = true
	_window()
	await _roll(1.0)
	await _click("Build", 1.2)

func _orders() -> void:
	for o in G.orders:
		for it in o["items"]:
			G.inv[it] = int(o["items"][it]) + 2
	var b: Vector3 = m.MARKET + m.BOARD_LOCAL
	_start_at(b + Vector3(2.4, 0, 5.2), b)
	off = Vector3(3.6, 2.4, 4.0)
	at = Vector3(-0.8, 1.2, -1.6)
	await _begin()
	await _walk(b + Vector3(0.6, 0, 2.2), 0.4, 3.0)
	_face(b)
	await _roll(0.3)
	await _tap(KEY_E)
	show_hud = true
	_window()
	await _roll(1.4)
	await _click("Deliver", 1.6)

func _skills() -> void:
	G.xp = 160.0
	_start_at(Vector3(3, 0, -21), Vector3(3, 0, 0))
	await _begin()
	await _roll(0.5)
	m.toggle_journal("skills")
	show_hud = true
	crop_to = Rect2(0, 0, 1280, 720)
	await _roll(1.2)
	for id in ["seed_carrot", "seed_corn"]:
		if id in m.hud.journal.node_pos:
			var j: Control = m.hud.journal
			await _press_at(j.tree.global_position + j.node_pos[id], func(): j.select_skill(id), 0.4)
			await _click("Learn skill", 0.7)
	await _roll(0.4)

func _friends() -> void:
	G.time = 11.7 * 60
	await _frames(20)
	var v := {}
	for q in m.life.villagers:
		if (q["node"] as Node3D).visible:
			v = q
	if v.is_empty():
		print("FILM nobody about")
		return
	G.inv[G.CUSTOMERS[v["id"]]["likes"][0]] = 4
	var h: Node3D = v["node"]
	_start_at(h.global_position + Vector3(1.0, 0, 5.0), h.global_position)
	off = Vector3(3.2, 2.2, 3.0)
	at = Vector3(-0.4, 1.3, -1.4)
	await _begin()
	await _walk(h.global_position + Vector3(0.2, 0, 1.7), 0.4, 3.0)
	_face(h.global_position)
	await _roll(1.0)
	m.life._talk(v)
	await _roll(0.2)
	show_hud = true
	_window()
	await _roll(1.6)
	await _click("Give", 1.8)

func _festival() -> void:
	G.day = 10
	G.weather = "sun"
	G.time = 15 * 60
	G.money = 300.0
	m._apply_all()
	m.neighbours.go("town")
	await _frames(20)
	m.hud.close_modal()
	var f: Node3D = m.neighbours.town.fest
	f.refresh()
	var o: Vector3 = f.global_position
	_start_at(o + Vector3(0, 0, 13.0), o)
	off = Vector3(3.0, 2.6, 5.4)
	at = Vector3(-0.4, 1.5, -4.0)
	await _begin()
	await _walk(o + Vector3(0, 0, 8.5), 0.4, 2.2)
	# three rings, each let go over a bottle
	f.start("hoopla")
	var gm: Node3D = f.games
	gm.left = 3
	while f.playing() and gm.left > 0 and n < 210:
		var p: Vector3 = gm._over()
		if gm.act_t < 0.0 and gm.clock > 0.9 and gm._under(Vector2(p.x - gm.HX, p.z)) >= 0:
			gm.press()
		await _shoot()
	await _roll(1.0)
	gm.stop()
	# a few steps of the dance
	f.start("dance")
	gm.clock = 2.4
	while gm.clock < 9.6:
		for q in gm.notes:
			if int(q["got"]) == 0 and gm.clock > float(q["t"]) - 0.06:
				gm.step(gm.DIRS[q["d"]])
				break
		await _shoot()
	gm.stop()
	# prizes, and lanterns after dark
	show_hud = true
	G.tickets = 40
	m.hud.open("festival", "Prizes")
	_window()
	await _roll(0.7)
	await _click("20 tickets", 0.9)
	m.hud.close_modal()
	ptr.visible = false
	show_hud = false
	crop_to = Rect2(0, 0, 1280, 720)
	G.time = 19.6 * 60
	m._update_sky()
	_start_at(o + Vector3(0.6, 0, 5.4), o + f.LANTERN)
	off = Vector3(2.6, 1.0, 5.6)
	at = Vector3(-0.6, 3.4, -3.0)
	rolling = false
	await _begin()
	f.send()
	await _roll(3.2)

func _greenhouse() -> void:
	G.built["greenhouse"] = true
	G.money = 3000.0
	G.glass_extras = ["chair"]
	G.pots[1] = {"k": "lemon", "g": 9, "ready": true}
	G.pots[2] = {"k": "banana", "g": 9, "ready": true}
	G.pots[0] = {"k": "pineapple", "g": 9, "ready": true}
	G.pots[4] = {"k": "dragonfruit", "g": 9, "ready": true}
	m._apply_all()
	var g: Node3D = m.woodwork.inside
	_start_at(Vector3(-12.6, 0, 1.0), g.at(3))
	own = false
	G.third_person = false
	m.set_third_person(false)
	m.pitch = 0.14
	await _begin()
	show_hud = true
	var y0: float = m.yaw
	await _roll(1.5, func(t: float): m.yaw = y0 + sin(t * TAU) * 0.5)
	# an empty pot: choose a tree for it
	var p: Vector3 = g.at(3)
	await _walk(p + (Vector3(-14.5, 0, 1.5) - p).normalized() * 1.5, 0.3, 3.0)
	_face(p)
	m.pitch = 0.45
	await _roll(0.7)
	g.use_pot(3)
	_window()
	await _roll(0.8)
	await _click("Plant", 0.5)
	m.hud.close_modal()
	ptr.visible = false
	crop_to = Rect2(0, 0, 1280, 720)
	await _roll(1.0)
	# a few nights later
	G.pots[3] = {"k": "lemon", "g": 9, "ready": true}
	g.refresh()
	await _roll(1.0)
	m.pitch = 0.2
	await _roll(0.5)
	g.use_pot(3)
	await _roll(1.6)

func _upstairs() -> void:
	G.money = 3000.0
	G.wood = 30
	G.time = 15 * 60
	m.enter_room(m.home)
	var h: Node3D = m.home
	var l: Node3D = m.loft
	_start_at(h.position + Vector3(1.9, 0, 3.3), h.position + Vector3(5.0, 0, 1.6))
	own = false
	G.third_person = false
	m.set_third_person(false)
	m.pitch = 0.02
	await _begin()
	show_hud = true
	await _roll(0.9)
	await _walk(h.position + Vector3(4.2, 0, 3.6), 0.3, 2.5)
	await _roll(0.3)
	m.change_room(l)
	m.pitch = 0.1
	_face(l.position + Vector3(-3.0, 0, 0.4))
	await _roll(1.5)
	m.hud.open("loft")
	_window()
	await _roll(0.8)
	await _click("Do it up", 0.1)
	ptr.visible = false
	crop_to = Rect2(0, 0, 1280, 720)
	_start_at(l.position + Vector3(2.4, 0, 0.7), l.position + Vector3(-3.0, 0, 0.2))
	m.pitch = 0.1
	var y0: float = m.yaw
	await _roll(2.2, func(t: float): m.yaw = y0 - smoothstep(0.0, 1.0, t) * 1.25)
	# after dark: the telescope
	G.time = 20.5 * 60
	G.weather = "sun"
	_start_at(l.position + Vector3(-1.1, 0, -0.5), l.position + l.SCOPE)
	m.pitch = 0.0
	await _roll(1.0)
	m.hud.open("stars", "Tonight")
	_window(170, 66, 940)
	await _roll(1.2)
	await _click("The Hen", 2.0)
