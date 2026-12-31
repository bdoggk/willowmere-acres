extends Node3D
## Your riding horse: the paddock and little stable west of the barn, the horse itself, riding
## (trot, gallop and jump), whistling, and the jumping course in the west meadow. G.horse keeps
## what lasts (name, colours, bond, best time); names, prices and colours are in data/horse.json.
##
## While you ride, the player node is still what moves and bumps into things; the horse goes
## under it and the farmer is lifted into the saddle.

const PADDOCK := Rect2(-92, -48, 24, 20)
const GRAZE := Rect2(-89.5, -39.0, 19, 8.5)      # where it wanders: clear of the stable
const STABLE := Vector3(-80, 0, -44.6)
const BED := Vector3(-80, 0, -44.2)
const RING := Vector3(-81, 0, 8)                 # the middle of the jumping course
const RX := 10.5
const RZ := 20.5
const START := -0.62                             # where on the oval the arch stands (radians)
const JUMPS := [-0.12, 0.62, 1.42, 2.25, 3.02, 3.85, 4.72]
const MEADOW := Rect2(-94, -15, 27, 46)
const SEAT := Vector3(0, 1.42, -0.05)            # where the farmer sits, from the horse's feet
const HIP := 0.70                                # how high the farmer's own seat is
const TROT := 7.4
const GALLOP := 11.4
const LEAP := 4.9
const FALL := 11.0
const CLEAR := 0.40                              # hooves this high miss the pole

var m: Node3D
var body: Node3D                  # the horse
var parts := {}
var posy: Node3D                  # flowers in the mane
var state := "home"               # home, come, stay, back (on its way to the paddock)
var ridden := false
var abroad := false               # came with you to a neighbour or the village
var heading := 0.0
var speed := 0.0
var hop := 0.0                    # how far off the ground
var vy := 0.0
var gait := 0.0                   # leg cycle
var beat := 0
var target := Vector3.ZERO
var wait := 0.0
var happy := 0.0
var nap := 0.0
var shown := ""
var rng := RandomNumberGenerator.new()
var reins: Array = []
var hello := 0.0
var shape: CapsuleShape3D
var plate: Label3D
var stuck := 0.0
var gone := 0.0                   # metres ridden since you got on

# the course
var fences: Array = []            # {node, pole, z, down}
var arch: Node3D
var arch_z := 0.0
var arrow: Node3D
var round := {}                   # {t, next, lap, knocked} while you're riding one
var board: Label3D

func _init() -> void:
	name = "Horse"

func build() -> void:
	rng.seed = 404
	_build_paddock()
	_build_course()
	for k in range(2):
		var r := B.cyl(self, 0.011, 0.011, 1.0, Vector3.ZERO, B.mat("7d4a30", 0.6), Vector3.ZERO, 6)
		r.visible = false
		reins.append(r)
	refresh()

func has() -> bool:
	return not G.horse.is_empty()

func called() -> String:
	return String(G.horse.get("name", "the horse"))

# ---------------------------------------------------------------- the paddock
func _build_paddock() -> void:
	var rc := PADDOCK
	m._fence_line(Vector3(rc.position.x, 0, rc.position.y), Vector3(rc.end.x, 0, rc.position.y))
	m._fence_line(Vector3(rc.end.x, 0, rc.position.y), Vector3(rc.end.x, 0, rc.end.y))
	m._fence_line(Vector3(rc.end.x, 0, rc.end.y), Vector3(rc.position.x, 0, rc.end.y), 0.5)
	m._fence_line(Vector3(rc.position.x, 0, rc.end.y), Vector3(rc.position.x, 0, rc.position.y))
	var s := Node3D.new()
	s.position = STABLE
	add_child(s)
	var honey := B.mat("d9a875", 0.75)
	var cream := B.mat("fdf6e6", 0.7)
	var planks := B.tmat("boards", "b9d5ca", 0.5, 0.85)
	# three walls, open to the front, with a half door folded back on each side
	for w in [[Vector3(0, 1.35, -1.75), Vector3(5.2, 2.7, 0.16)], [Vector3(-2.55, 1.35, 0), Vector3(0.16, 2.7, 3.5)], [Vector3(2.55, 1.35, 0), Vector3(0.16, 2.7, 3.5)]]:
		B.mesh_inst(s, B.round_box(w[1], 0.05), w[0], planks)
		B.solid(s, w[1], w[0])
	for sx in [-1.0, 1.0]:
		B.mesh_inst(s, B.round_box(Vector3(0.24, 2.8, 0.24), 0.07), Vector3(sx * 2.55, 1.4, 1.72), cream)
		var d := Node3D.new()
		d.position = Vector3(sx * 2.68, 0, 1.74)
		d.rotation.y = sx * 0.35
		s.add_child(d)
		B.mesh_inst(d, B.round_box(Vector3(1.15, 1.15, 0.09), 0.04), Vector3(sx * 0.62, 0.72, 0), B.mat("d9705a", 0.7))
		for q in [[Vector3(sx * 0.62, 1.22, 0.05), Vector3(1.1, 0.12, 0.05), 0.0], [Vector3(sx * 0.62, 0.22, 0.05), Vector3(1.1, 0.12, 0.05), 0.0], [Vector3(sx * 0.62, 0.72, 0.05), Vector3(1.35, 0.1, 0.05), sx * 0.72]]:
			B.mesh_inst(d, B.round_box(q[1], 0.025), q[0], cream, Vector3(0, 0, q[2]))
	B.mesh_inst(s, B.round_box(Vector3(5.6, 0.26, 0.26), 0.08), Vector3(0, 2.76, 1.72), cream)
	Roofs.gable(s, 5.5, 3.7, 1.55, 2.78, planks, "d98a5f", 0.45)
	# a horseshoe over the opening, open end up so the luck stays in
	var iron := B.mat("8d8f99", 0.35, 0.7)
	for k in range(9):
		var a := -0.75 + k * (PI + 1.5) / 8.0
		B.sphere(s, 0.075, Vector3(cos(a + PI) * 0.27, 3.42 + sin(a + PI) * 0.29, 1.93), iron, Vector3(1, 1, 0.55), 10)
	# deep straw, a hay net and a manger
	var straw := B.tmat("straw", "ecc97e", 0.9, 0.95)
	B.mesh_inst(s, B.round_box(Vector3(4.9, 0.2, 3.3), 0.09), Vector3(0, 0.05, 0), straw)
	for q in [[-1.9, -1.1, 0.5], [1.8, -1.2, 0.6], [2.0, 0.6, 0.38]]:
		B.sphere(s, q[2], Vector3(q[0], 0.1, q[1]), straw, Vector3(1.2, 0.5, 1.0), 16)
	B.sphere(s, 0.34, Vector3(-2.2, 1.55, 0.3), straw, Vector3(0.7, 1.15, 1.0), 16)
	for k in range(4):
		B.mesh_inst(s, _hoop(0.34), Vector3(-2.2, 1.35 + k * 0.14, 0.3), B.mat("b98955", 0.9)).scale = Vector3(0.72, 1, 1.02) * (1.0 - absf(k - 1.4) * 0.09)
	B.cyl(s, 0.02, 0.02, 0.8, Vector3(-2.2, 2.25, 0.3), B.mat("b98955", 0.9), Vector3.ZERO, 8)
	# lanterns either side glow at dusk with the farm's other lamps
	for sx in [-1.0, 1.0]:
		B.mesh_inst(s, B.round_cyl(0.09, 0.11, 0.24, 14), Vector3(sx * 2.55, 2.2, 1.98), m.props.lamp_mat)
		B.cyl(s, 0.02, 0.14, 0.09, Vector3(sx * 2.55, 2.37, 1.98), B.mat("5f6f78", 0.4, 0.5), Vector3.ZERO, 14)
	# name board on the gable post
	B.mesh_inst(s, B.round_box(Vector3(1.9, 0.5, 0.09), 0.05), Vector3(0, 2.36, 1.8), honey)
	plate = Label3D.new()
	plate.font = B.font("Fredoka", 600)
	plate.font_size = 72
	plate.pixel_size = 0.0042
	plate.modulate = Color("5a4030")
	plate.outline_size = 0
	plate.position = Vector3(0, 2.36, 1.855)
	s.add_child(plate)
	# water, hay and brushes outside
	var t := Node3D.new()
	t.position = Vector3(-70.6, 0, -43.2)
	add_child(t)
	B.mesh_inst(t, B.round_box(Vector3(0.9, 0.62, 2.4), 0.14), Vector3(0, 0.32, 0), B.mat("8fb8b4", 0.55))
	B.mesh_inst(t, B.round_box(Vector3(0.7, 0.03, 2.2), 0.014), Vector3(0, 0.62, 0), B.mat("8fcbd8", 0.08))
	B.solid(t, Vector3(0.9, 1.0, 2.4), Vector3(0, 0.5, 0))
	for q in [[Vector3(-89.6, 0.55, -45.6), 0.3], [Vector3(-87.7, 0.55, -46.0), -0.2], [Vector3(-88.7, 1.6, -45.8), 0.1]]:
		var bale := B.mesh_inst(self, B.round_cyl(0.62, 0.62, 1.5, 26), q[0], straw, Vector3(0, q[1], PI / 2.0))
		for sx in [-0.4, 0.4]:
			B.cyl(bale, 0.63, 0.63, 0.05, Vector3(0, sx, 0), B.mat("d9705a", 0.8), Vector3.ZERO, 26)
	B.solid(self, Vector3(4.0, 2.4, 1.6), Vector3(-88.7, 1.2, -45.8))
	Nature.wild(self, Vector3(-76.4, 0, -42.2), 0.7, 9, 0.42, "round", ["ff9fc4", "fff6e8", "ffd84f"])
	Nature.wild(self, Vector3(-83.6, 0, -42.2), 0.7, 9, 0.42, "round", ["c9a4e8", "fff6e8", "ffd84f"])
	# short grazed grass
	var pts := []
	for k in range(620):
		var p := Vector3(rng.randf_range(rc.position.x + 0.6, rc.end.x - 0.6), 0, rng.randf_range(rc.position.y + 0.6, rc.end.y - 0.6))
		if not Rect2(-83.4, -47.4, 6.8, 6.2).has_point(Vector2(p.x, p.z)) and not Rect2(-81.6, -41, 3.2, 14).has_point(Vector2(p.x, p.z)):
			pts.append(p)
	m.graze(self, pts)

static func _hoop(r: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - 0.012
	t.outer_radius = r + 0.012
	t.rings = 24
	t.ring_segments = 6
	return t

# ---------------------------------------------------------------- the horse
## Fetches the horse, or puts on whatever colours you've picked.
func refresh() -> void:
	var now := "%s" % [[G.horse.get("coat", -1), G.horse.get("cloth", 0), G.horse.get("mane", 0), G.horse.get("name", "")]]
	if now == shown:
		return
	shown = now
	plate.text = called() if has() else "Room for one"
	plate.font_size = 72 if plate.text.length() < 11 else 54
	if not has():
		if body:
			body.queue_free()
			body = null
			parts = {}
		return
	if body == null:
		body = Node3D.new()
		add_child(body)
		go_home()
	var turn := body.rotation
	for c in body.get_children():
		c.queue_free()
	parts = Folk.beast(body, "horse", int(G.horse["coat"]))
	body.rotation = turn
	var cl: Array = G.HORSE["cloths"][int(G.horse["cloth"])]["cols"]
	for q in [["cloth", 0], ["hem", 1]]:
		(parts["body"].get_node(q[0]) as MeshInstance3D).material_override = Folk.soft_mat(cl[q[1]], "", "coat")
	for sx in [-1.0, 1.0]:
		B.sphere(parts["head"], 0.042, Vector3(sx * 0.165, 0.42, 0.62), B.mat("f58f8a", 0.9), Vector3(0.45, 0.75, 0.75), 14).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	posy = Node3D.new()
	parts["head"].add_child(posy)
	var cols: Array = G.HORSE["manes"][int(G.horse["mane"])]["cols"]
	for k in range(6 if cols.size() > 0 else 0):
		var t := k / 5.0
		var p := Vector3(0.13, 0.13, -0.10).lerp(Vector3(0.10, 0.80, 0.27), t)
		Nature.roses(posy, p, 0.01, 1, 0.075, [cols[k % cols.size()]])
	if cols.size() > 0:
		Nature.roses(posy, Vector3(0.14, 0.74, 0.44), 0.03, 3, 0.07, cols)
	_tack(ridden or state != "home")

## Saddled up, or just the halter while it's at home.
func _tack(on: bool) -> void:
	if parts.is_empty():
		return
	for n in ["cloth", "hem", "saddle", "strap", "brass"]:
		(parts["body"].get_node(n) as Node3D).visible = on

## In the paddock, unsaddled: each morning, and when a game is loaded.
func go_home() -> void:
	state = "home"
	abroad = false
	speed = 0.0
	hop = 0.0
	if body == null:
		return
	body.position = Vector3(rng.randf_range(GRAZE.position.x + 3, GRAZE.end.x - 3), 0, rng.randf_range(GRAZE.position.y + 1, GRAZE.end.y - 1))
	body.rotation = Vector3(0, rng.randf() * TAU, 0)
	heading = body.rotation.y
	target = body.position
	_tack(false)

func reset() -> void:
	if ridden:
		dismount(true)
	_end_round()
	go_home()

# ---------------------------------------------------------------- getting on and off
func register(list: Array) -> void:
	var spot := {"pos": STABLE + Vector3(0, 0, 3.0), "r": 3.0, "label": "The empty stable", "act": func(): m.hud.open("horse")}
	list.append(spot)
	list.append({"pos": arch.position + Vector3(0, 0, 0), "r": 2.6, "label": "About the jumps", "act": func(): m.hud.open("horse", "The jumps"), "cond": func(): return not ridden})
	stable_spot = spot

var stable_spot := {}

## Choices beside the horse, for main._find_interact: [where, how near, {label, act}].
func offers(pp: Vector3) -> Array:
	if body == null or (m.neighbours.here != "") != abroad:
		return []
	var out := []
	var near := body.position
	var l := body.to_local(pp)
	near = body.to_global(Vector3(0, 0, clampf(l.z, -0.7, 0.6)))
	out.append([near, 2.6, {"label": "Ride %s" % called(), "act": mount}])
	if int(G.horse["petted"]) != G.day:
		var face := body.to_global(Vector3(0, 0, 1.25))
		if m._look_angle(face) < m._look_angle(near):
			out.append([face, 2.2, {"label": "Pet %s" % called(), "act": pet}])
	return out

func pet() -> void:
	m.player.pet()
	happy = 3.0
	m.sfx.at("snort", body.position + Vector3(0, 1.6, 0))
	m.hearts(body.to_global(Vector3(0, 2.3, 0.9)))
	if G.horse_once("petted"):
		G.fun = minf(100, G.fun + 6)
		G.say("%s leans into your hand.  Fun +6" % called())

func mount() -> void:
	if ridden or body == null or m.driving or m.indoors or m.pond.aboard or m.visits.seated:
		return
	m._stop_fishing()
	ridden = true
	m.dog.dash = 13.0      # Biscuit keeps up
	state = "stay"
	nap = 0.0
	speed = 0.0
	hop = 0.0
	vy = 0.0
	gone = 0.0
	_tack(true)
	heading = body.rotation.y
	m.player.global_position = Vector3(body.position.x, 0, body.position.z)
	m.player.face = heading
	m.yaw = heading + PI
	m.pitch = 0.16
	shape = m.player.capsule()
	shape.radius = 0.62
	Wardrobe.sit(m.player.parts)
	m.player.set_tool_look(0)
	m.sfx.play("step_grass")
	m.sfx.at("snort", body.position + Vector3(0, 1.6, 0))
	G.horse_once("ridden")
	if int(G.stats.get("rides", 0)) < 3:
		G.say("%s: gallop  ·  %s: jump  ·  %s: hop down" % [G.k("Shift"), G.k("Space"), G.k("E")])
	G.stats["rides"] = int(G.stats.get("rides", 0)) + 1
	_place(0.0)

## Where there's room to get down: the left if possible, as riders do.
func _beside() -> Vector3:
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = 0.42
	q.shape = sh
	q.collision_mask = B.LAYER_SOLID | 4
	var at: Vector3 = m.player.global_position
	var bs := Basis(Vector3.UP, heading)
	for o in [Vector3(1.1, 0, 0.1), Vector3(-1.1, 0, 0.1), Vector3(1.1, 0, -0.9), Vector3(-1.1, 0, -0.9), Vector3(0, 0, -1.8), Vector3(0, 0, 2.0)]:
		var p: Vector3 = at + bs * o
		q.transform = Transform3D(Basis(), Vector3(p.x, 0.9, p.z))
		if space.intersect_shape(q, 1).is_empty() and space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.9, 0), Vector3(p.x, 0.9, p.z), B.LAYER_SOLID)).is_empty():
			return Vector3(p.x, 0, p.z)
	return Vector3(at.x, 0, at.z)

func dismount(quiet: bool = false) -> void:
	if not ridden:
		return
	if not quiet and speed > 4.0:
		G.say("Whoa! Slow down before you hop off.")
		return
	_end_round()
	var p := _beside()
	ridden = false
	m.dog.dash = 8.0
	speed = 0.0
	hop = 0.0
	vy = 0.0
	shape.radius = 0.38
	Wardrobe.stand(m.player.parts)
	var root: Node3D = m.player.parts["root"]
	root.position = Vector3.ZERO
	root.rotation = Vector3.ZERO
	for limb in ["leg_l", "leg_r", "arm_l", "arm_r"]:
		m.player.parts[limb].rotation = Vector3.ZERO
	for r in reins:
		r.visible = false
	body.position.y = 0.0
	body.rotation = Vector3(0, heading, 0)
	wait = 3.0
	target = body.position
	m.player.global_position = p
	state = "home" if PADDOCK.grow(-0.5).has_point(Vector2(body.position.x, body.position.z)) and not abroad else "stay"
	if quiet:
		return
	_tack(state != "home")
	m.sfx.step(p, true)

## R, or down on the D-pad: your horse comes galloping.
func whistle() -> void:
	if ridden or m.driving or m.indoors or m.pond.aboard:
		return
	if not has():
		G.say("You whistle a tune. A blackbird answers.")
		m.sfx.play("whistle", -4.0, 0.02)
		return
	m.sfx.play("whistle", -4.0, 0.02)
	if (m.neighbours.here != "") != abroad:
		G.say("%s is too far away to hear you." % called())
		return
	var pp: Vector3 = m.player.global_position
	if body.position.distance_to(pp) < 4.0:
		happy = 1.5
		return
	# from very far off it starts out nearer, so you're not left waiting
	var off := body.position - pp
	off.y = 0.0
	if off.length() > 48.0 and not abroad:
		body.position = pp + off.normalized() * 48.0
	state = "come"
	stuck = 0.0
	_tack(true)
	get_tree().create_timer(0.7).timeout.connect(func():
		if body:
			m.sfx.at("neigh", body.position + Vector3(0, 1.8, 0), 6.0))

# ---------------------------------------------------------------- riding
## What the interact button does in the saddle.
func choice() -> Dictionary:
	var pp: Vector3 = m.player.global_position
	if m.neighbours.here != "":
		if pp.distance_to(m.neighbours.gate()) < 4.0:
			return {"label": "Ride home", "act": m.neighbours.leave}
	elif Vector2(pp.x - m.neighbours.SIGN.x, pp.z - m.neighbours.SIGN.z).length() < 3.8:
		return {"label": "Read the signpost", "act": func(): m.hud.open("lane")}
	return {"label": "Hop down", "act": dismount}

func top() -> float:
	return 1.0 + 0.03 * G.horse_hearts()

func jump() -> void:
	if hop > 0.0 or vy != 0.0:
		return
	if speed < 2.5:
		happy = 0.8
		m.sfx.at("snort", body.position + Vector3(0, 1.6, 0))
		return
	vy = LEAP
	m.sfx.play("hoof", -2.0, 0.08)

## A frame in the saddle. dir: where the stick points in the world (length 0 to 1).
func ride(dir: Vector3, run: bool, back: bool, delta: float) -> void:
	var want := 0.0
	var turn := 0.0
	if back:
		want = -1.5
	elif dir.length() > 0.05:
		var off := wrapf(atan2(dir.x, dir.z) - heading, -PI, PI)
		turn = clampf(off * 5.0, -1.0, 1.0) * lerpf(3.4, 1.9, clampf(speed / GALLOP, 0.0, 1.0))
		if absf(off) < absf(turn * delta):
			turn = off / maxf(delta, 0.001)
		want = (GALLOP if run else TROT) * top() * dir.length() * lerpf(1.0, 0.35, clampf((absf(off) - 0.5) / 1.6, 0.0, 1.0))
		if G.energy < 15:
			want *= 0.75
	if hop > 0.0:
		want = maxf(want, speed * 0.98)
		turn *= 0.4
	speed = move_toward(speed, want, delta * (7.5 if absf(want) > absf(speed) else 12.0))
	heading = wrapf(heading + turn * delta, -PI, PI)
	var p: CharacterBody3D = m.player
	var from := p.position
	p.velocity = Vector3(sin(heading), 0, cos(heading)) * speed
	p.move_and_slide()
	p.position.y = 0.0
	var went := Vector2(p.position.x - from.x, p.position.z - from.z).length()
	gone += went
	# up against something: stop pushing rather than galloping on the spot
	if absf(speed) > 1.0 and went < absf(speed) * delta * 0.5:
		speed = move_toward(speed, signf(speed) * went / maxf(delta, 0.001), delta * 40.0)
	if vy != 0.0 or hop > 0.0:
		vy -= FALL * delta
		hop += vy * delta
		if hop <= 0.0:
			hop = 0.0
			vy = 0.0
			m.sfx.play("hoof", 0.0, 0.08)
			m.sfx.play("thud", -16.0)
	G.fun = minf(100, G.fun + delta * 0.12 * clampf(absf(speed) / TROT, 0.0, 1.5))
	p.walk_t = 0.0
	p.face = heading
	p.swing = 0.0

## Puts the horse under you and you in the saddle. Called after you've been kept inside the farm.
func _place(delta: float) -> void:
	var p: CharacterBody3D = m.player
	p.rotation.y = heading
	body.position = Vector3(p.global_position.x, p.global_position.y + hop, p.global_position.z)
	var tip := clampf(-vy * 0.085, -0.34, 0.30) if hop > 0.0 else 0.0
	body.rotation = Vector3(lerp_angle(body.rotation.x, tip, clampf(delta * 12.0, 0.0, 1.0)), heading, 0)
	_stride(delta, speed)
	var pp: Dictionary = p.parts
	pp["busy_r"] = true
	Folk.animate(pp, delta, 0.0, false)
	var root: Node3D = pp["root"]
	var horse: Node3D = parts["root"]
	# rise to the trot, lean into the gallop, fold over a jump
	var fast := clampf((absf(speed) - TROT) / (GALLOP - TROT), 0.0, 1.0)
	var post := maxf(0.0, sin(gait * 2.0)) * 0.05 * clampf(absf(speed) / 4.0, 0.0, 1.0) * (1.0 - fast)
	var lean := 0.05 + 0.20 * fast + (0.10 if hop > 0.0 else 0.0)
	root.position = Vector3(0, 0, 0)
	var at := p.global_transform.affine_inverse() * (horse.global_transform * SEAT)
	root.rotation.x = body.rotation.x * 0.6
	root.position = at + Vector3(0, post, 0) - Basis(Vector3.RIGHT, root.rotation.x) * Vector3(0, HIP, 0)
	pp["upper"].rotation.x = lean
	for sx in [-1.0, 1.0]:
		var leg: String = "leg_l" if sx < 0 else "leg_r"
		var side := signf((pp[leg] as Node3D).position.x)
		pp[leg].rotation = Vector3(-0.72 - lean * 0.5, 0.0, side * 0.62)
		Folk.set_bend(pp, leg, 0.95)
		var arm: String = "arm_l" if sx < 0 else "arm_r"
		pp[arm].rotation = Vector3(-0.62 - lean + 0.07 * sin(gait * 2.0) * clampf(absf(speed) / 5.0, 0.0, 1.0), 0.0, -signf((pp[arm] as Node3D).position.x) * 0.16)
		Folk.set_bend(pp, arm, -0.75)
	_reins()

func _reins() -> void:
	var on: bool = ridden and m.player.first_person == false
	for k in range(2):
		var r: MeshInstance3D = reins[k]
		r.visible = on
		if not on:
			continue
		var hand: Node3D = m.player.parts["hand_l" if k == 0 else "hand_r"]
		var side := signf(m.player.to_local(hand.global_position).x)
		var a := hand.global_position
		var e: Vector3 = parts["head"].global_transform * Vector3(side * 0.155, 0.512, 0.665)
		var d := e - a
		var ln := maxf(d.length(), 0.01)
		r.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, d / ln)) * Basis.from_scale(Vector3(1, ln, 1)), (a + e) * 0.5)

## Legs, head and tail for a given speed: walk, trot and gallop run into one another.
func _stride(delta: float, v: float) -> void:
	var av := absf(v)
	var moving := clampf(av / 1.5, 0.0, 1.0)
	var fast := clampf((av - TROT * 1.02) / (GALLOP - TROT), 0.0, 1.0)
	gait += delta * signf(v if v != 0.0 else 1.0) * (av * lerpf(1.55, 0.92, clampf(av / GALLOP, 0.0, 1.0)))
	var t := G.ticks() / 1000.0
	var legs: Array = parts["legs"]
	var amp := lerpf(0.36, 0.55, clampf(av / TROT, 0.0, 1.0))
	for k in range(4):
		var trot := sin(gait + (0.0 if k == 0 or k == 3 else PI)) * amp
		var run := sin(gait + [0.0, -0.75, 2.6, 2.0][k]) * 0.85
		var a := lerpf(trot, run, fast) * moving
		if hop > 0.0:
			a = -1.15 + k * 0.1 if k < 2 else 0.95
		legs[k].rotation.x = lerp_angle(legs[k].rotation.x, a, clampf(delta * 22.0, 0.0, 1.0)) if delta > 0.0 else a
	var root: Node3D = parts["root"]
	root.position.y = lerpf(absf(sin(gait)) * 0.055, 0.05 + sin(gait * 1.0 + 0.8) * 0.09, fast) * moving if hop <= 0.0 else 0.0
	root.rotation.x = sin(gait + 1.9) * 0.075 * fast if hop <= 0.0 else 0.0
	root.rotation.z = 0.0
	root.scale.y = 1.0
	var head: Node3D = parts["head"]
	head.rotation.x = lerpf(head.rotation.x, (0.10 - 0.05 * fast + sin(gait * (2.0 if fast < 0.5 else 1.0) + 1.0) * lerpf(0.035, 0.10, fast)) * moving + 0.02 * sin(t * 1.3), clampf(delta * 10.0, 0.0, 1.0))
	head.rotation.y = lerpf(head.rotation.y, 0.0, clampf(delta * 5.0, 0.0, 1.0))
	var tail: Node3D = parts["tail"]
	tail.rotation.x = lerpf(tail.rotation.x, 0.75 * clampf(av / GALLOP, 0.0, 1.0) + sin(gait * 2.0) * 0.06 * moving + (0.3 if hop > 0.0 else 0.0), clampf(delta * 6.0, 0.0, 1.0))
	tail.rotation.y = sin(t * 2.1) * 0.10 + sin(t * 5.0) * 0.12 * (1.0 - moving)
	# each hoof as it comes down
	var b := int(floorf(gait / PI * (1.0 if fast < 0.5 else 1.5)))
	if b != beat:
		beat = b
		if hop <= 0.0 and av > 0.6:
			var soft: float = -7.0 if m.sfx.ground(body.position) == "grass" else -2.0
			if ridden:
				m.sfx.play("hoof", soft + 2.0 * fast, 0.09)
			else:
				m.sfx.at("hoof", body.position, soft + 4.0)
	happy = maxf(0.0, happy - delta)
	var own := 31.0
	Folk.beast_eyes(parts, 0.0 if happy > 0.4 or nap > 0.5 or fmod(t + own, 4.7) < 0.14 else 1.0)

# ---------------------------------------------------------------- left to itself
func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	for f in fences:
		_tick_fence(f, delta)
	if body == null or not m.started:
		arrow.visible = false
		return
	stable_spot["label"] = "%s's stable" % called()
	if ridden:
		_course(delta)
		return
	arrow.visible = false
	if m.hud.is_open():
		return
	var late: bool = G.time >= 20.0 * 60.0 or G.time < 5.5 * 60.0
	if state == "stay" and late and not abroad:
		state = "back"
	var v := 0.0
	match state:
		"home":
			_wander(delta, late)
			return
		"come":
			var pp: Vector3 = m.player.global_position
			v = _run_to(pp, 2.6, delta)
			if v == 0.0:
				state = "stay"
				happy = 1.6
				m.sfx.at("snort", body.position + Vector3(0, 1.6, 0))
		"back":
			v = _run_to(Vector3(-80, 0, -35), 2.0, delta)
			if v == 0.0:
				state = "home"
				wait = 1.0
				_tack(false)
		"stay":
			_idle(delta, 0.0)
			return
	_stride(delta, v)

## Trots or gallops towards a place, round whatever's in the way and over the paddock fence.
func _run_to(to: Vector3, near: float, delta: float) -> float:
	var d := Vector3(to.x - body.position.x, 0, to.z - body.position.z)
	if d.length() < near:
		speed = 0.0
		hop = 0.0
		body.position.y = 0.0
		return 0.0
	var want := clampf(d.length() * 1.6, 3.0, GALLOP)
	speed = move_toward(speed, want, delta * 9.0)
	var dir := d.normalized()
	var space := get_world_3d().direct_space_state
	var eye := body.position * Vector3(1, 0, 1) + Vector3(0, 0.8, 0)
	for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2]:
		var q := dir.rotated(Vector3.UP, a)
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + q * minf(4.5, d.length()), B.LAYER_SOLID | 4)).is_empty():
			dir = q
			break
	body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), clampf(delta * 5.0, 0.0, 1.0))
	heading = body.rotation.y
	var was := Vector2(body.position.x, body.position.z)
	body.position += Vector3(sin(heading), 0, cos(heading)) * speed * delta
	# never mind the long way round if it's been going nowhere
	stuck += delta
	if stuck > 14.0:
		stuck = 0.0
		var side := Vector3(to.x, 0, to.z) - Vector3(-sin(m.yaw), 0, -cos(m.yaw)) * 2.4
		body.position = Vector3(side.x, 0, side.z)
	# a hop where it crosses the paddock rails (the gate is in the middle of the south side)
	var now := Vector2(body.position.x, body.position.z)
	var ahead := now + Vector2(sin(heading), cos(heading)) * 1.6
	if hop <= 0.0 and PADDOCK.has_point(ahead) != PADDOCK.has_point(now) and absf(ahead.x + 80.0) > 2.0:
		vy = LEAP
	if vy != 0.0 or hop > 0.0:
		vy -= FALL * delta
		hop = maxf(0.0, hop + vy * delta)
		if hop <= 0.0:
			vy = 0.0
	body.position.y = hop
	return speed

func _wander(delta: float, late: bool) -> void:
	if late:
		target = BED
	var d := Vector3(target.x - body.position.x, 0, target.z - body.position.z)
	var v := 0.0
	if happy > 0.0 or (wait > 0.0 and not (late and d.length() > 0.6)):
		wait -= delta
	elif d.length() > 0.4:
		# into the stable by the front
		if late and body.position.z > -41.0 and absf(body.position.x - BED.x) > 0.6:
			d = Vector3(BED.x - body.position.x, 0, -40.0 - body.position.z)
			if d.length() < 0.5:
				d = Vector3(BED.x - body.position.x, 0, -0.5)
		v = 1.25
		var dir := d.normalized()
		body.position += dir * v * delta
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), clampf(delta * 3.0, 0.0, 1.0))
	elif not late:
		if body.position.z < -41.0:
			target = Vector3(BED.x, 0, -38.5)
		else:
			wait = rng.randf_range(3.0, 10.0)
			target = Vector3(rng.randf_range(GRAZE.position.x, GRAZE.end.x), 0, rng.randf_range(GRAZE.position.y, GRAZE.end.y))
	if not late and body.position.z < -41.5 and target.z > -40.0:
		target = Vector3(BED.x, 0, -38.5)   # straight out of the door in the morning
	heading = body.rotation.y
	if v > 0.0:
		nap = 0.0
		_stride(delta, v)
	else:
		_idle(delta, 1.0 if late and d.length() < 0.7 else 0.0)

## Standing about: grazing, looking round at you, dozing on its feet at night.
func _idle(delta: float, sleepy: float) -> void:
	_stride(delta, 0.0)
	nap = move_toward(nap, sleepy, delta * 0.5)
	var t := G.ticks() / 1000.0
	var nod := 0.0
	var turn := 0.0
	var q := body.to_local(m.player.global_position)
	var a := atan2(q.x, q.z)
	if nap < 0.2 and q.length() < 5.0 and absf(a) < 2.0:
		turn = clampf(a, -0.7, 0.7)
		nod = -0.05
	elif nap < 0.2 and fmod(t * 0.22, 3.0) < 1.9:
		nod = 1.12 + sin(t * 4.2) * 0.05     # head right down in the grass
	if happy > 0.0:
		nod = -0.08 + sin(t * 9.0) * 0.12
	nod = lerpf(nod, 0.45, nap)
	var head: Node3D = parts["head"]
	var w := clampf(delta * 2.6, 0.0, 1.0)
	head.rotation.x = lerpf(head.rotation.x, nod, w)
	head.rotation.y = lerpf(head.rotation.y, turn * (1.0 - nap), w)
	parts["root"].scale.y = 1.0 + sin(t * lerpf(1.8, 1.0, nap)) * 0.007
	# one hind leg at rest
	parts["legs"][2].rotation.x = lerpf(parts["legs"][2].rotation.x, 0.14, w)

# ---------------------------------------------------------------- the jumps
static func _oval(a: float) -> Transform3D:
	var p := RING + Vector3(cos(a) * RX, 0, sin(a) * RZ)
	var way := Vector3(-sin(a) * RX, 0, cos(a) * RZ).normalized()
	return Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), p)

func _build_course() -> void:
	var cols := ["e79a8f", "8fb8b4", "f3cf7c", "a993cf", "9cc47f", "8fa7cf", "f0a86c"]
	var cream := B.mat("fdf6e6", 0.7)
	for i in range(JUMPS.size()):
		var n := Node3D.new()
		n.transform = _oval(JUMPS[i])
		add_child(n)
		var c := B.mat(cols[i], 0.7)
		for sx in [-1.0, 1.0]:
			# a little wing each side: two posts and slats, a ball on top, flowers at the foot
			B.mesh_inst(n, B.round_cyl(0.08, 0.09, 1.5, 14), Vector3(sx * 2.15, 0.75, 0), cream)
			B.mesh_inst(n, B.round_cyl(0.07, 0.08, 1.05, 14), Vector3(sx * 3.0, 0.52, 0), cream)
			B.sphere(n, 0.12, Vector3(sx * 2.15, 1.56, 0), c, Vector3.ONE, 16)
			for y in [0.35, 0.65, 0.95]:
				B.mesh_inst(n, B.round_box(Vector3(0.95, 0.13, 0.05), 0.024), Vector3(sx * 2.57, y, 0), c, Vector3(0, 0, sx * -0.12))
			Nature.posy(n, Vector3(sx * 2.6, 0, 0.35), 0.4, 6, 0.32, "round", [cols[i], "fff6e8"])
		var pole := Node3D.new()
		pole.position = Vector3(0, 0.66, 0)
		n.add_child(pole)
		for k in range(7):
			B.cyl(pole, 0.065, 0.065, 0.6, Vector3((k - 3) * 0.6, 0, 0), c if k % 2 == 0 else cream, Vector3(0, 0, PI / 2.0), 16)
		# a hedge box under the poles on every other one
		if i % 2 == 1:
			B.mesh_inst(n, B.round_box(Vector3(3.6, 0.34, 0.3), 0.06), Vector3(0, 0.17, 0), B.mat("d9b083", 0.8))
			for k in range(7):
				B.sphere(n, 0.24, Vector3((k - 3) * 0.54, 0.36, 0), B.mat("8dbb62" if k % 2 else "9ccb6e", 0.9), Vector3(1.2, 0.62, 0.75), 14)
		var num := Label3D.new()
		num.font = B.font("Fredoka", 600)
		num.text = str(i + 1)
		num.font_size = 72
		num.pixel_size = 0.0045
		num.modulate = Color("5a4030")
		num.outline_size = 0
		num.position = Vector3(2.57, 1.28, -0.05)
		num.rotation.y = PI
		B.mesh_inst(n, B.round_box(Vector3(0.42, 0.38, 0.05), 0.05), Vector3(2.57, 1.28, 0), cream)
		n.add_child(num)
		fences.append({"node": n, "pole": pole, "z": -99.0, "down": 0.0, "side": 1.0})
	# the arch you start and finish through
	arch = Node3D.new()
	arch.transform = _oval(START)
	add_child(arch)
	for sx in [-1.0, 1.0]:
		B.mesh_inst(arch, B.round_cyl(0.12, 0.14, 3.5, 16), Vector3(sx * 2.7, 1.75, 0), cream)
		B.sphere(arch, 0.2, Vector3(sx * 2.7, 3.6, 0), B.mat("d9705a", 0.6), Vector3.ONE, 18)
		B.solid(arch, Vector3(0.3, 3.0, 0.3), Vector3(sx * 2.7, 1.5, 0))
		Nature.posy(arch, Vector3(sx * 2.7, 0, 0), 0.55, 12, 0.4)
	B.mesh_inst(arch, B.round_box(Vector3(5.7, 0.74, 0.12), 0.09), Vector3(0, 3.25, 0), B.mat("d9705a", 0.7))
	for sz in [-1.0, 1.0]:
		var l := Label3D.new()
		l.font = B.font("Fredoka", 600)
		l.text = "West meadow jumps"
		l.font_size = 110
		l.pixel_size = 0.0045
		l.modulate = Color("fdf6e6")
		l.outline_size = 0
		l.position = Vector3(0, 3.25, sz * 0.07)
		l.rotation.y = 0.0 if sz > 0 else PI
		arch.add_child(l)
	for k in range(13):
		var x := -2.6 + k * 5.2 / 12.0
		var pm := PrismMesh.new()
		pm.size = Vector3(0.36, 0.42, 0.03)
		B.mesh_inst(arch, pm, Vector3(x, 2.66, 0), B.mat(cols[k % cols.size()], 0.8), Vector3(PI, 0, 0))
	arrow = Node3D.new()
	add_child(arrow)
	var gold := B.mat("f3c04e", 0.5)
	B.cyl(arrow, 0.0, 0.36, 0.55, Vector3(0, 0.0, 0), gold, Vector3(PI, 0, 0), 24)
	B.mesh_inst(arrow, B.round_cyl(0.13, 0.13, 0.5, 16), Vector3(0, 0.45, 0), gold)
	arrow.visible = false

func _tick_fence(f: Dictionary, delta: float) -> void:
	if f["down"] <= 0.0:
		return
	f["down"] = f["down"] - delta
	var pole: Node3D = f["pole"]
	var fallen: float = clampf((5.0 - f["down"]) * 3.0, 0.0, 1.0)
	if f["down"] < 0.5:
		fallen = clampf(f["down"] * 2.0, 0.0, 1.0)
	pole.position = Vector3(0, lerpf(0.66, 0.07, fallen * fallen), f["side"] * 0.75 * fallen)
	pole.rotation = Vector3(0, 0.22 * fallen, sin(fallen * PI) * 0.18)

func _start_round() -> void:
	round = {"t": 0.0, "next": 0, "lap": 1, "knocked": 0}
	m.sfx.play("bells", -4.0)
	G.say("And you're off! Twice round, over every jump.")

func _end_round() -> void:
	round = {}
	arrow.visible = false

## The line on the HUD while a round is on, or "".
func tag() -> String:
	if round.is_empty():
		return ""
	return "Round %d of %d  ·  %.1f s" % [round["lap"], int(G.HORSE["course"]["laps"]), round["t"] + round["knocked"] * float(G.HORSE["course"]["fault"])]

## Watches you cross the arch and the jumps.
func _course(delta: float) -> void:
	var pp: Vector3 = m.player.global_position
	if not m.hud.is_open() and not round.is_empty():
		round["t"] += delta
	if not MEADOW.grow(8.0).has_point(Vector2(pp.x, pp.z)) or m.neighbours.here != "":
		if not round.is_empty():
			_end_round()
			G.say("You've left the meadow, so that round won't count.")
		for f in fences:
			f["z"] = -99.0
		arch_z = -99.0
		return
	var l := arch.global_transform.affine_inverse() * pp
	if arch_z < 0.0 and arch_z > -3.0 and l.z >= 0.0 and absf(l.x) < 2.7:
		if round.is_empty():
			_start_round()
		elif round["next"] >= fences.size():
			round["next"] = 0
			round["lap"] += 1
			if round["lap"] > int(G.HORSE["course"]["laps"]):
				var words: String = G.horse_round(round["t"], round["knocked"])
				var clean: bool = round["knocked"] == 0
				_end_round()
				G.say(words)
				m.sfx.play("cheers", -4.0)
				if clean:
					happy = 1.0
					m.hearts(body.to_global(Vector3(0, 2.4, 0.9)))
			else:
				m.sfx.play("bells", -8.0)
	arch_z = l.z
	for i in range(fences.size()):
		var f: Dictionary = fences[i]
		var q: Vector3 = (f["node"] as Node3D).global_transform.affine_inverse() * pp
		var was: float = f["z"]
		f["z"] = q.z
		if absf(q.x) > 2.2 or absf(was) > 3.0 or signf(was) == signf(q.z) or was == 0.0:
			continue
		var clean: bool = hop >= CLEAR or f["down"] > 0.0
		if not clean:
			f["down"] = 5.0
			f["side"] = signf(q.z - was)
			m.sfx.at("chop", pp, 0.0, 1.5)
			speed *= 0.8
		if round.is_empty() or q.z < was:
			continue
		if i == int(round["next"]):
			round["next"] += 1
			if not clean:
				round["knocked"] += 1
				G.say("A pole down! %d seconds added." % int(G.HORSE["course"]["fault"]))
			else:
				m.sfx.play("tool", -3.0, 0.0, 1.0 + 0.06 * i)
		elif i > int(round["next"]):
			G.say("You missed number %d. Follow the arrow back." % (int(round["next"]) + 1))
	arrow.visible = not round.is_empty()
	if arrow.visible:
		var to: Transform3D = _oval(JUMPS[round["next"]]) if int(round["next"]) < fences.size() else arch.transform
		var t := G.ticks() / 1000.0
		var y := 2.4 if int(round["next"]) < fences.size() else 4.6
		arrow.position = arrow.position.lerp(to.origin + Vector3(0, y + sin(t * 4.0) * 0.18, 0), clampf(delta * 8.0, 0.0, 1.0))
		arrow.rotation.y = t * 1.6
