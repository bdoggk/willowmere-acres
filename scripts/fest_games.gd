extends Node3D
## The games at the village festival: ring toss, hook-a-duck, ring the bell and the dance.
## One button does it all (E, Space, a click or A); the dance takes the arrows, WASD, the
## d-pad or the left stick. festival.gd starts them; G.fest_won() pays out.

const DIRS := [Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(1, 0)]
const DIR_COL := ["f28a9c", "7fbfe0", "9ccf7c", "f9c050"]
const BEAT := 0.5
const LEAD := 2.4                  # seconds an arrow takes to cross to the ring
const HX := -0.3                   # middle of the bottles
const BOTTLES := [[-0.9, -0.2, 1], [-0.3, -0.2, 1], [0.3, -0.2, 1], [0.9, -0.2, 1], [-0.6, -0.62, 2], [0.0, -0.62, 3], [0.6, -0.62, 2]]
const POND := Vector3(0.25, 0.46, 0.25)
const LANE := 0.68
const TOP := 3.35                  # how far the puck climbs to the bell

var m: Node3D
var fest: Node3D
var game := ""
var clock := 0.0                   # seconds since this go began
var left := 0                      # throws, dips or swings to go
var won := 0
var act_t := -1.0                  # seconds into what you just did, below 0 when ready
var done_t := -1.0                 # the go is over: a moment to enjoy it
var cam: Camera3D
var panel: Control
var cheer := ""
var cheer_t := 0.0
var font: Font

var ring: Node3D                   # hoopla
var aim: MeshInstance3D
var landed: Array = []
var from := Vector3.ZERO
var hit := -1
var ducks: Array = []              # hook-a-duck: {"n", "a", "v" tickets, "up"}
var hook: Node3D
var drift := 0.0
var puck: MeshInstance3D           # ring the bell
var bell: Node3D
var mallet: Node3D
var power := 0.0
var notes: Array = []              # the dance: {"t", "d", "got"}: 0 waiting, 1 good, 2 perfect, -1 missed
var push := Vector2.ZERO           # the stick last frame

func _init() -> void:
	name = "Games"

func stall(k: String) -> Node3D:
	return fest.root.get_node(k)

# ------------------------------------------------------------------ what they're played with
func build() -> void:
	font = B.font("Fredoka", 600)
	cam = Camera3D.new()
	cam.fov = 52.0
	cam.far = 400.0
	add_child(cam)
	_build_hoopla(stall("hoopla"))
	_build_ducks(stall("ducks"))
	_build_striker(stall("striker"))
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.visible = false
	panel.draw.connect(_draw_panel)
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	layer.add_child(panel)

func _build_hoopla(g: Node3D) -> void:
	var bits := [[B.round_box(Vector3(2.35, 0.1, 1.0), 0.04), Vector3(HX, 0.70, -0.41), "8fc4b8"], [B.round_box(Vector3(2.2, 0.62, 0.86), 0.05), Vector3(HX, 0.35, -0.41), "fdf6e6"]]
	for b in BOTTLES:
		var p := Vector3(HX + float(b[0]), 0.75, b[1])
		var hex: String = {1: "7fb8d8", 2: "ee8a9c", 3: "f6c63e"}[b[2]]
		bits.append([B.round_cyl(0.07, 0.075, 0.24, 18), p + Vector3(0, 0.12, 0), hex])
		bits.append([B.cyl_mesh(0.03, 0.068, 0.08, 16), p + Vector3(0, 0.275, 0), hex])
		bits.append([B.round_cyl(0.03, 0.03, 0.12, 12), p + Vector3(0, 0.36, 0), hex])
		bits.append([B.round_cyl(0.077, 0.077, 0.08, 18), p + Vector3(0, 0.11, 0), "fffaf0"])
		bits.append([B.sph_mesh(0.036, 0.05, 10), p + Vector3(0, 0.43, 0), "c98f5c"])
	fest._melt(g, bits)
	ring = Node3D.new()
	g.add_child(ring)
	B.mesh_inst(ring, _hoop(), Vector3.ZERO, B.mat("e0503c", 0.45))
	var t := TorusMesh.new()
	t.inner_radius = 0.085
	t.outer_radius = 0.115
	var soft := StandardMaterial3D.new()
	soft.albedo_color = Color(0.25, 0.14, 0.10, 0.55)
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aim = B.mesh_inst(g, t, Vector3.ZERO, soft)
	aim.scale.y = 0.1
	aim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	aim.visible = false

func _hoop() -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = 0.088
	t.outer_radius = 0.122
	t.rings = 26
	t.ring_segments = 10
	return t

func _build_ducks(g: Node3D) -> void:
	B.mesh_inst(g, B.round_cyl(1.18, 1.1, 0.46, 44), Vector3(POND.x, 0.23, POND.z), fest._cloth(2))
	fest._melt(g, [[B.round_cyl(1.24, 1.24, 0.09, 44), Vector3(POND.x, 0.47, POND.z), "fdf6e6"]])
	B.cyl(g, 1.06, 1.06, 0.03, POND + Vector3(0, 0.05, 0), B.mat("86cfe4", 0.08), Vector3.ZERO, 44)
	B.sphere(g, 0.16, POND + Vector3(0, 0.1, 0), B.mat("7fae5a", 0.9), Vector3(1.6, 0.5, 1.6), 20)
	Nature.posy(g, POND + Vector3(0, 0.14, 0), 0.16, 9, 0.24, "round", ["ff9fc4", "fff6e8", "ffd84f"])
	B.solid_cyl(g, 1.25, 1.2, Vector3(POND.x, 0.6, POND.z))
	for i in range(7):
		var v: int = [1, 2, 1, 3, 1, 2, 1][i]
		var n := Node3D.new()
		g.add_child(n)
		var hex: String = {1: "ffdc55", 2: "ff9fb8", 3: "f0b020"}[v]
		var bits := [[B.sph_mesh(0.105, 0.17, 18), Vector3(0, 0.05, 0), hex, Vector3.ZERO, Vector3(1, 1, 1.25)], [B.sph_mesh(0.07, 0.14, 16), Vector3(0, 0.17, 0.085), hex],
			[B.sph_mesh(0.035, 0.03, 12), Vector3(0, 0.16, 0.16), "f0883c", Vector3.ZERO, Vector3(1, 1, 1.2)], [B.sph_mesh(0.045, 0.06, 10), Vector3(0, 0.09, -0.13), hex, Vector3(0.6, 0, 0)]]
		for s in [-1.0, 1.0]:
			bits.append([B.sph_mesh(0.013, 0.026, 8), Vector3(s * 0.04, 0.19, 0.14), "2f2224"])
			bits.append([B.sph_mesh(0.055, 0.07, 12), Vector3(s * 0.10, 0.06, -0.02), Color(hex).darkened(0.08).to_html(false), Vector3.ZERO, Vector3(0.5, 1, 1.4)])
		fest._melt(n, bits)
		B.mesh_inst(n, _eyelet(), Vector3(0, 0.27, 0.085), B.mat("c9ccd0", 0.3, 0.6), Vector3(PI / 2.0, 0, 0))
		if v == 3:
			n.scale = Vector3.ONE * 0.86
		ducks.append({"n": n, "a": i * TAU / 7.0, "v": v, "up": false})
	hook = Node3D.new()
	g.add_child(hook)
	B.cyl(hook, 0.006, 0.006, 1.2, Vector3(0, 0.66, 0), B.mat("fdf6e6", 0.8), Vector3.ZERO, 6)
	B.mesh_inst(hook, _eyelet(1.5), Vector3(0, 0.02, 0), B.mat("d9584a", 0.35), Vector3(PI / 2.0, 0, 0))
	B.sphere(hook, 0.03, Vector3(0, 0.09, 0), B.mat("fdf6e6", 0.5), Vector3.ONE, 12)
	hook.visible = false
	_swim(0.0)

func _eyelet(big: float = 1.0) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = 0.018 * big
	t.outer_radius = 0.03 * big
	t.rings = 14
	t.ring_segments = 8
	return t

func _build_striker(g: Node3D) -> void:
	var at := Vector3(0, 0, -0.5)
	var bits := [[B.round_box(Vector3(1.5, 0.2, 1.1), 0.06), Vector3(0, 0.1, -0.35), "d9a875"], [B.round_box(Vector3(0.62, 3.9, 0.16), 0.06), at + Vector3(0, 2.0, 0), "fdf6e6"]]
	for i in range(10):
		bits.append([B.round_box(Vector3(0.52, 0.27, 0.05), 0.02), at + Vector3(0, 0.58 + i * 0.335, 0.075), ["8fc4e8", "8fc4b8", "9ccf7c", "c4d86a", "f9cf62", "f9b84a", "f29a4a", "ee7f4a", "e8664a", "d94a44"][i]])
	bits.append([B.round_box(Vector3(0.07, 3.5, 0.05), 0.02), at + Vector3(0, 2.1, 0.10), "fffaf0"])
	bits.append([B.round_cyl(0.2, 0.24, 0.16, 22), Vector3(0, 0.27, 0.05), "d94a44"])
	for s in [-1.0, 1.0]:
		bits.append([B.round_cyl(0.045, 0.06, 3.0, 12), at + Vector3(s * 0.5, 1.5, -0.35), "d9a875", Vector3(0.16, 0, s * 0.10)])
		bits.append([B.sph_mesh(0.12, 0.24, 14), at + Vector3(s * 0.31, 3.95, 0), "f3cf6a"])
	fest._melt(g, bits)
	B.solid(g, Vector3(1.5, 3.0, 1.2), Vector3(0, 1.5, -0.4))
	puck = B.mesh_inst(g, B.round_box(Vector3(0.3, 0.13, 0.1), 0.045), Vector3.ZERO, B.mat("5b6a8a", 0.35, 0.4))
	puck.position = at + Vector3(0, 0.42, 0.14)
	bell = Node3D.new()
	bell.position = at + Vector3(0, 4.25, 0.1)
	g.add_child(bell)
	var brass := B.mat("e8b93c", 0.25, 0.7)
	B.sphere(bell, 0.2, Vector3.ZERO, brass, Vector3(1, 1, 1), 22)
	B.cyl(bell, 0.19, 0.3, 0.24, Vector3(0, -0.12, 0), brass, Vector3.ZERO, 26)
	B.cyl(bell, 0.32, 0.32, 0.05, Vector3(0, -0.25, 0), brass, Vector3.ZERO, 26)
	B.sphere(bell, 0.06, Vector3(0, -0.29, 0), B.mat("5b6a72", 0.5), Vector3.ONE, 12)
	mallet = Node3D.new()
	fest._melt(mallet, [[B.round_cyl(0.022, 0.026, 0.85, 10), Vector3(0, 0, 0.3), "b98458", Vector3(PI / 2.0, 0, 0)], [B.round_cyl(0.11, 0.11, 0.28, 20), Vector3(0, 0, 0.74), "d9a875"], [B.round_cyl(0.118, 0.118, 0.05, 20), Vector3(0, 0.1, 0.74), "d94a44"], [B.round_cyl(0.118, 0.118, 0.05, 20), Vector3(0, -0.1, 0.74), "d94a44"]])
	add_child(mallet)
	mallet.visible = false

# ------------------------------------------------------------------ a go
func begin(k: String) -> void:
	game = k
	clock = 0.0
	won = 0
	act_t = -1.0
	done_t = -1.0
	hit = -1
	cheer_t = 0.0
	left = int(G.FEST["games"][k]["goes"])
	panel.visible = true
	m.hud.root.visible = false     # only the game on the screen
	m.hud.set_prompt("")
	m._stop_fishing()
	var pl: Node3D = m.player
	if k == "dance":
		pl.global_position = fest.to_global(fest.DANCE)
		pl.face = 2.72
		cam.global_position = fest.to_global(Vector3(3.3, 2.2, -14.9))
		cam.look_at(fest.to_global(fest.DANCE + Vector3(-0.1, 1.15, 0)))
		_write_dance()
		# the tune starts again from the top, so the steps fall on its beat
		m.sfx.music.start("festival")
	else:
		var g := stall(k)
		var turn := g.global_rotation.y
		var at: Vector3 = {"hoopla": Vector3(HX, 0, 2.3), "ducks": Vector3(POND.x, 0, 2.2), "striker": Vector3(-0.78, 0, 0.42)}[k]
		pl.global_position = g.to_global(at)
		pl.face = turn + PI if k != "striker" else turn + 1.95
		var eye: Array = {"hoopla": [Vector3(HX, 1.78, 1.55), Vector3(HX, 0.72, -0.5)], "ducks": [Vector3(POND.x, 2.15, 1.95), Vector3(POND.x, 0.42, 0.28)], "striker": [Vector3(0.1, 1.9, 4.9), Vector3(0.05, 1.98, -0.4)]}[k]
		cam.global_position = g.to_global(eye[0])
		cam.look_at(g.to_global(eye[1]))
	cam.fov = {"hoopla": 58.0, "ducks": 52.0, "striker": 67.0, "dance": 46.0}[k]
	m.yaw = pl.face + PI
	m.pitch = 0.1
	cam.current = true
	ring.visible = k == "hoopla"
	aim.visible = k == "hoopla"
	for r in landed:
		r.queue_free()
	landed = []
	hook.visible = k == "ducks"
	puck.position.y = 0.42
	if k == "striker":
		mallet.reparent(pl.parts["hand_r"], false)
		mallet.transform = Transform3D(Basis.from_euler(Vector3(0, 0, 0)), Vector3(0, -0.06, 0.05))
	mallet.visible = k == "striker"
	m.sfx.play_pop()

## Ends it early or when it's over, and gives you back your legs.
func stop(paid: bool = false) -> void:
	if game == "":
		return
	var k := game
	game = ""
	panel.visible = false
	m.hud.root.visible = true
	ring.visible = false
	aim.visible = false
	hook.visible = false
	mallet.visible = false
	if mallet.get_parent() != self:
		mallet.reparent(self, false)
	for d in ducks:
		d["up"] = false
	m.cam.current = true
	(m.player.parts["upper"] as Node3D).rotation = Vector3.ZERO
	m.player.parts["busy_r"] = false
	if k != "dance":
		var g := stall(k)
		m.player.global_position = g.to_global({"hoopla": Vector3(HX, 0, 2.4), "ducks": Vector3(POND.x, 0, 2.3), "striker": Vector3(-0.3, 0, 2.4)}[k])
		m.player.face = g.global_rotation.y + PI
		m.yaw = g.global_rotation.y
	m.rig.global_position = m.player.global_position + Vector3(0, m.EYE, 0)
	if paid:
		G.fest_won(k, won)
		if won > 0:
			m.sparks.burst("confetti", m.player.global_position + Vector3(0, 2.0, 0))

func _say(words: String) -> void:
	cheer = words
	cheer_t = 1.3

func _win(n: int, words: String) -> void:
	won += n
	_say("%s  +%d" % [words, n] if n > 0 else words)
	m.sfx.play("coin" if n > 0 else "pickup", -4.0)

func press() -> void:
	if game == "" or game == "dance" or act_t >= 0.0 or done_t >= 0.0 or left <= 0 or clock < 0.35:
		return
	act_t = 0.0
	power = needle()
	left -= 1
	match game:
		"hoopla":
			from = ring.position
			hit = _under(Vector2(from.x - HX, from.z))
			m.sfx.play("cast", -8.0)
		"ducks":
			hit = -1
			m.sfx.play("cast", -10.0)
		"striker":
			m.sfx.play("tool", -4.0)

# ------------------------------------------------------------------ every frame
func tick(delta: float) -> void:
	_swim(delta)
	bell.rotation.x = lerpf(bell.rotation.x, 0.0, clampf(delta * 2.0, 0.0, 1.0)) if absf(bell.rotation.x) < 0.02 else bell.rotation.x * (1.0 - delta * 1.5)
	if game == "":
		return
	if m.hud.is_open():
		return
	clock += delta
	cheer_t = maxf(0.0, cheer_t - delta)
	if act_t >= 0.0:
		act_t += delta
	panel.queue_redraw()
	if done_t >= 0.0:
		done_t += delta
		if done_t > 1.5:
			stop(true)
		elif game == "dance":
			fest.jig(m.player, m.player.parts, delta, clock / BEAT, fest.to_global(fest.DANCE), m.player.face)
		return
	match game:
		"hoopla":
			_hoopla(delta)
		"ducks":
			_dip()
		"striker":
			_strike(delta)
		"dance":
			_dance(delta)
	if game != "dance" and left <= 0 and act_t < 0.0:
		done_t = 0.0

func _over() -> Vector3:
	var goes := 5 - left
	var a := clock * (1.05 + 0.13 * goes)
	return Vector3(HX + 0.98 * sin(a), 1.42, -0.41 + 0.25 * sin(a * 2.3 + 0.6))

## Which bottle a ring let go at p would land on, or -1.
func _under(p: Vector2) -> int:
	for i in range(BOTTLES.size()):
		if p.distance_to(Vector2(BOTTLES[i][0], BOTTLES[i][1])) < 0.135:
			return i
	return -1

func _hoopla(_delta: float) -> void:
	if act_t < 0.0:
		ring.position = _over()
		ring.rotation = Vector3(0.12 * sin(clock * 5.0), 0, 0.12 * cos(clock * 4.0))
		aim.visible = true
		aim.position = Vector3(ring.position.x, 0.765, ring.position.z)
		return
	aim.visible = false
	var to := Vector3(from.x, 0.77, from.z)
	if hit >= 0:
		to = Vector3(HX + float(BOTTLES[hit][0]), 0.79 + 0.045 * landed.filter(func(r): return r.get_meta("on") == hit).size(), BOTTLES[hit][1])
	var q := clampf(act_t / 0.5, 0.0, 1.0)
	ring.position = from.lerp(to, smoothstep(0.0, 0.5, q))
	ring.position.y = lerpf(from.y, to.y, q * q)
	ring.rotation = Vector3(0.3 * (1.0 - q), 0, 0) if hit >= 0 else Vector3(0.5 * sin(q * 9.0) * (1.0 - q), 0, 0)
	if act_t >= 0.5 and hit != -2:
		var r := B.mesh_inst(ring.get_parent(), _hoop(), to, B.mat(["e0503c", "4fa0c8", "7fae4a", "e8a030", "a070c0"][left % 5], 0.45))
		r.set_meta("on", hit)
		landed.append(r)
		ring.visible = false
		if hit >= 0:
			var v: int = BOTTLES[hit][2]
			_win(v, ["", "On it goes!", "Lovely throw!", "Gold!"][v])
			m.sparks.burst("gold", ring.get_parent().to_global(to + Vector3(0, 0.3, 0)))
		else:
			_win(0, "Just missed!")
		hit = -2
	if act_t > 0.85:
		act_t = -1.0
		hit = -1
		ring.visible = left > 0

func _swim(delta: float) -> void:
	var t := G.ticks() / 1000.0
	drift += delta * (0.62 + 0.30 * sin(t * 0.8) + (0.05 * (5 - left) if game == "ducks" else 0.0))
	for i in range(ducks.size()):
		var d: Dictionary = ducks[i]
		if d["up"]:
			continue
		var a: float = float(d["a"]) + drift + 0.10 * sin(t * 1.3 + i * 2.0)
		var n: Node3D = d["n"]
		n.position = POND + Vector3(sin(a) * LANE, 0.06 + 0.012 * sin(t * 3.0 + i), cos(a) * LANE)
		n.rotation = Vector3(0.05 * sin(t * 2.2 + i), a + PI / 2.0, 0.06 * sin(t * 2.7 + i * 1.7))

func _dip() -> void:
	# the hook hangs over the near side; each dip takes half a second
	var spot := POND + Vector3(0, 0, LANE)
	var high := 0.78 + 0.02 * sin(clock * 2.0)
	if act_t < 0.0:
		hook.position = spot + Vector3(0, high, 0)
		return
	if act_t < 0.28:
		hook.position = spot + Vector3(0, lerpf(high, 0.33, smoothstep(0.0, 0.28, act_t)), 0)
		return
	if hit == -1:
		hit = -2
		for i in range(ducks.size()):
			var n: Node3D = ducks[i]["n"]
			var off := Vector2(n.position.x - spot.x, n.position.z - spot.z).length()
			if off < (0.12 if int(ducks[i]["v"]) == 3 else 0.17):
				hit = i
				ducks[i]["up"] = true
				break
		if hit >= 0:
			var v := int(ducks[hit]["v"])
			_win(v, ["", "Got one!", "A pink one!", "The golden duck!"][v])
			m.sfx.play("quack")
		else:
			_win(0, "Splosh! Nothing there.")
			m.sfx.play("splash", -8.0)
	var q := clampf((act_t - 0.28) / 0.45, 0.0, 1.0)
	hook.position = spot + Vector3(0, lerpf(0.33, high, smoothstep(0.0, 1.0, q)), 0)
	if hit >= 0:
		var n: Node3D = ducks[hit]["n"]
		n.position = hook.position + Vector3(0, -0.27, 0)
		n.rotation = Vector3(0, lerp_angle(n.rotation.y, 0.0, 0.2), 0.25 * sin(act_t * 12.0) * (1.0 - q * 0.6))
	if act_t > 1.15:
		act_t = -1.0
		for d in ducks:
			d["up"] = false
		hit = -1

## Where the power needle is, 0 to 1.
func needle() -> float:
	return 0.5 - 0.5 * cos(clock * [6.0, 5.0, 4.0, 3.2][clampi(left, 0, 3)])

func _strike(delta: float) -> void:
	var p: Dictionary = m.player.parts
	p["busy_r"] = true
	var base := 0.42
	var back := 0.0
	if act_t < 0.0:
		back = 0.35 + 0.06 * sin(clock * 3.0)
	else:
		back = lerpf(0.35, 1.0, smoothstep(0.0, 0.18, act_t)) if act_t < 0.18 else lerpf(1.0, -0.35, smoothstep(0.18, 0.30, act_t))
	# both hands on the handle: up over the shoulder, then down on the button
	for arm in ["arm_l", "arm_r"]:
		p[arm].rotation = Vector3(-0.95 - 1.5 * back, 0.30 if arm == "arm_l" else -0.30, 0)
		Folk.set_bend(p, arm, -0.35)
	(p["upper"] as Node3D).rotation = Vector3(0.22 - 0.35 * back, 0, 0)
	if act_t < 0.0:
		puck.position.y = move_toward(puck.position.y, base, delta * 2.5)
		return
	if act_t < 0.28:
		return
	var high := TOP * (0.12 + 0.88 * power) if power < 0.93 else TOP
	var q := clampf((act_t - 0.28) / (0.25 + 0.4 * power), 0.0, 1.0)
	puck.position.y = base + high * (1.0 - (1.0 - q) * (1.0 - q))
	if hit == -1:
		hit = 0
		m.sfx.play("thud", 0.0)
	if q >= 1.0 and hit == 0:
		hit = 1
		if power >= 0.93:
			_win(5, "DING! What an arm!")
			m.sfx.play("bells")
			bell.rotation.x = 0.5
			m.sparks.burst("confetti", bell.global_position)
		elif power >= 0.8:
			_win(3, "So close!")
		elif power >= 0.55:
			_win(2, "Not bad at all.")
		else:
			_win(1, "A good start.")
	if act_t > 1.9:
		act_t = -1.0
		hit = -1

# ------------------------------------------------------------------ the dance
## The steps: one every other beat to begin with, then quicker, always on the beat.
func _write_dance() -> void:
	notes = []
	var r := RandomNumberGenerator.new()
	r.seed = G.day * 31 + int(G.fest_best.get("dance", 0)) * 7 + int(G.time)
	var last := -1
	var beats := range(8, 32, 2) + range(32, 64).filter(func(b): return b % 4 != 3)
	for b in beats:
		var d := r.randi() % 4
		if d == last and r.randf() < 0.6:
			d = (d + 1 + r.randi() % 3) % 4
		last = d
		notes.append({"t": b * BEAT, "d": d, "got": 0, "at": 0.0})

func step(v: Vector2) -> void:
	if game != "dance" or done_t >= 0.0:
		return
	var d := DIRS.find(v)
	for n in notes:
		if int(n["got"]) != 0:
			continue
		var off := clock - float(n["t"])
		if off < -0.24:
			return            # nothing due yet: no harm done
		var ok: bool = int(n["d"]) == d
		n["got"] = (2 if absf(off) < 0.11 else 1) if ok else -1
		n["at"] = clock
		if ok:
			_say("Perfect!" if int(n["got"]) == 2 else "Good!")
			m.sfx.play("tap", -9.0)
		else:
			_say("Oops!")
		return

func _dance(delta: float) -> void:
	var at: Vector3 = fest.to_global(fest.DANCE)
	fest.jig(m.player, m.player.parts, delta, clock / BEAT, at, 2.72)
	# lean into the last step you got right
	for n in notes:
		if int(n["got"]) > 0 and clock - float(n["at"]) < 0.3:
			var v: Vector2 = DIRS[n["d"]]
			m.player.global_position += Vector3(-v.x, 0.0, v.y) * 0.16 * sin((clock - float(n["at"])) / 0.3 * PI)
		if int(n["got"]) == 0 and clock - float(n["t"]) > 0.24:
			n["got"] = -1
			n["at"] = clock
			_say("Missed!")
	if clock > float(notes[-1]["t"]) + 0.9:
		won = roundi(score() * 10.0)
		_say("Bravo!" if won >= 7 else ("Lovely dancing!" if won >= 4 else "Two left feet, one big heart!"))
		m.sfx.play("hearts")
		m.sparks.burst("confetti", at + Vector3(0, 2.2, 0))
		done_t = 0.0

func score() -> float:
	var s := 0.0
	for n in notes:
		s += {1: 0.7, 2: 1.0}.get(int(n["got"]), 0.0)
	return s / notes.size()

# ------------------------------------------------------------------ buttons
## A key or button while playing. Everything is swallowed, so nothing else happens.
func key(k: int) -> void:
	match k:
		KEY_ESCAPE:
			stop()
		KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			press()
		KEY_LEFT, KEY_A:
			step(DIRS[0])
		KEY_DOWN, KEY_S:
			step(DIRS[1])
		KEY_UP, KEY_W:
			step(DIRS[2])
		KEY_RIGHT, KEY_D:
			step(DIRS[3])

func button(b: int) -> void:
	match b:
		JOY_BUTTON_B, JOY_BUTTON_START, JOY_BUTTON_BACK:
			stop()
		JOY_BUTTON_A, JOY_BUTTON_X:
			press()
		JOY_BUTTON_DPAD_LEFT:
			step(DIRS[0])
		JOY_BUTTON_DPAD_DOWN:
			step(DIRS[1])
		JOY_BUTTON_DPAD_UP:
			step(DIRS[2])
		JOY_BUTTON_DPAD_RIGHT:
			step(DIRS[3])

func stick(v: Vector2) -> void:
	var d := Vector2.ZERO
	if v.length() > 0.6:
		d = Vector2(signf(v.x), 0) if absf(v.x) > absf(v.y) else Vector2(0, signf(v.y))
	if d != push and d != Vector2.ZERO:
		step(d)
	push = d

# ------------------------------------------------------------------ what's on the screen
func _draw_panel() -> void:
	if game == "":
		return
	var w := panel.size.x
	var h := panel.size.y
	var gm: Dictionary = G.FEST["games"][game]
	# the name, how to play, and the tickets so far
	var wide := 560.0
	_card(Rect2((w - wide) * 0.5, 18, wide, 76))
	_text(Vector2(w * 0.5, 50), String(gm["name"]), 27, UI.INK)
	_text(Vector2(w * 0.5, 78), String(gm["how"]), 15, UI.SOFT)
	_card(Rect2((w + wide) * 0.5 + 12, 26, 132, 60))
	var so := won if game != "dance" else roundi(score() * 10.0)
	_text(Vector2((w + wide) * 0.5 + 78, 52), str(so), 25, UI.CORAL_DK)
	_text(Vector2((w + wide) * 0.5 + 78, 75), "ticket" if so == 1 else "tickets", 15, UI.SOFT)
	if cheer_t > 0.0:
		var k := minf(1.0, (1.3 - cheer_t) * 7.0)
		_text(Vector2(w * 0.5, h * 0.30 - 14.0 * (1.3 - cheer_t)), cheer, int(lerpf(20.0, 38.0, k)), Color(1, 0.98, 0.9, minf(1.0, cheer_t * 3.0)), 9)
	match game:
		"dance":
			_draw_dance(w, h)
		"striker":
			_draw_needle(w, h)
	# goes left, and the buttons
	var tip := "%s  ·  %s to stop" % ["Arrows or WASD" if not G.pad else "D-pad or left stick", "Esc" if not G.pad else "B"]
	if game != "dance":
		for i in range(int(gm["goes"])):
			var p := Vector2(w * 0.5 + (i - (int(gm["goes"]) - 1) * 0.5) * 34.0, h - 92.0)
			panel.draw_circle(p, 13.0, UI.EDGE)
			panel.draw_circle(p, 10.0, UI.CORAL if i < left else UI.CREAM)
		tip = "%s: %s  ·  %s to stop" % [G.k("E"), {"hoopla": "drop the ring", "ducks": "dip the hook", "striker": "swing!"}[game], "Esc" if not G.pad else "B"]
	var tw := font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
	_card(Rect2((w - tw) * 0.5 - 22, h - 62, tw + 44, 40))
	_text(Vector2(w * 0.5, h - 36), tip, 18, UI.INK)

func _card(r: Rect2) -> void:
	panel.draw_style_box(UI.box(Color(UI.CREAM, 0.96), 20, 0, 0, UI.EDGE, 3), r)

func _text(at: Vector2, s: String, size: int, col: Color, edge: int = 0) -> void:
	var tw := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	if edge > 0:
		panel.draw_string_outline(font, at - Vector2(tw * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, edge, Color(0.35, 0.2, 0.14, col.a))
	panel.draw_string(font, at - Vector2(tw * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)

func _draw_needle(w: float, h: float) -> void:
	var r := Rect2(w * 0.5 - 220, h - 158, 440, 34)
	_card(r.grow(9))
	for q in [[0.0, 0.55, "f3d9a8"], [0.55, 0.8, "f9cf62"], [0.8, 0.93, "b8d86a"], [0.93, 1.0, "5fae4a"]]:
		panel.draw_rect(Rect2(r.position.x + r.size.x * float(q[0]), r.position.y, r.size.x * (float(q[1]) - float(q[0])), r.size.y), Color(q[2]))
	var x := r.position.x + r.size.x * (needle() if act_t < 0.0 else power)
	panel.draw_rect(Rect2(x - 4, r.position.y - 8, 8, r.size.y + 16), UI.INK)
	panel.draw_circle(Vector2(x, r.position.y - 10), 8.0, UI.CORAL)

func _draw_dance(w: float, h: float) -> void:
	var lane := Rect2(w * 0.5 - 360, h - 172, 720, 88)
	_card(lane)
	var hx := lane.position.x + 92.0
	var y := lane.position.y + 44.0
	var beat := absf(cos(clock / BEAT * PI))
	panel.draw_arc(Vector2(hx, y), 35.0 + 3.0 * beat, 0, TAU, 48, UI.INK, 5.0, true)
	for n in notes:
		var off := float(n["t"]) - clock
		var got := int(n["got"])
		if off > LEAD or got > 0 and clock - float(n["at"]) > 0.22 or got < 0 and off < -0.34:
			continue
		var x := hx + off / LEAD * (lane.size.x - 130.0)
		var a := clampf((LEAD - off) * 4.0, 0.0, 1.0)
		var s := 1.0
		if got > 0:
			x = hx
			s = 1.0 + (clock - float(n["at"])) * 2.5
			a = 1.0 - (clock - float(n["at"])) / 0.22
		elif got < 0:
			a *= 0.3
		_arrow(Vector2(x, y), int(n["d"]), 27.0 * s, a)

func _arrow(at: Vector2, d: int, r: float, alpha: float) -> void:
	panel.draw_circle(at, r, Color(Color(DIR_COL[d]), alpha))
	var v: Vector2 = DIRS[d]
	var side := Vector2(-v.y, v.x)
	var c := Color(1, 1, 1, alpha)
	panel.draw_colored_polygon(PackedVector2Array([at + v * r * 0.66, at + side * r * 0.52 - v * r * 0.02, at - side * r * 0.52 - v * r * 0.02]), c)
	panel.draw_colored_polygon(PackedVector2Array([at + side * r * 0.2, at + side * r * 0.2 - v * r * 0.55, at - side * r * 0.2 - v * r * 0.55, at - side * r * 0.2]), c)
