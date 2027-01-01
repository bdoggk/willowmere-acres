extends Node3D
## Life on the water: the rowing boat you can take out (Biscuit rides in the bow), the shadows
## of fish under the surface, the ripples where shoals gather, and the fish you hold up.

const SIZE := 1.35                 # how much bigger the boat is than its model
const SEAT := Vector3(-0.42, 0, 0)
const MARGIN := 2.3                # how near the bank it goes

var m: Node3D
var dock: Node3D
var boat: Node3D
var oars: Array = []
var aboard := false
var speed := 0.0
var heading := 0.0
var stroke := 0.0
var wash: CPUParticles3D
var shoals: Array = []             # {node, fish, ring, at, a, t}
var strays: Array = []
var rng := RandomNumberGenerator.new()
var catch_node: Node3D
var cushion_y := 0.0

func _init() -> void:
	name = "Pond"

func build() -> void:
	rng.seed = 77
	var home := _moor()
	boat.get_parent().remove_child(boat)
	add_child(boat)
	boat.global_position = home[0]
	heading = home[1]
	boat.scale = Vector3.ONE * SIZE
	_build_oars()
	_bank()
	for k in range(3):
		_shoal(k)
	var dark := _shadow_mat(0.30)
	for k in range(6):
		var s := MeshInstance3D.new()
		s.mesh = _shadow_mesh()
		s.material_override = dark
		s.scale = Vector3.ONE * rng.randf_range(0.45, 0.95)
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(s)
		strays.append({"n": s, "r": rng.randf_range(m.POND_R - 6.0, m.POND_R - 2.4), "a": k * TAU / 6.0, "v": rng.randf_range(0.03, 0.07) * (1 if k % 2 else -1), "p": rng.randf() * TAU})
	wash = CPUParticles3D.new()
	wash.amount = 26
	wash.lifetime = 1.4
	wash.emitting = false
	wash.local_coords = false
	wash.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wash.emission_box_extents = Vector3(0.1, 0.0, 0.5)
	wash.gravity = Vector3.ZERO
	wash.initial_velocity_max = 0.25
	wash.spread = 180.0
	wash.flatness = 1.0
	wash.mesh = B.cyl_mesh(0.11, 0.11, 0.012, 12)
	var cv := Curve.new()
	cv.add_point(Vector2(0, 0.4))
	cv.add_point(Vector2(0.4, 1.0))
	cv.add_point(Vector2(1, 0.0))
	wash.scale_amount_curve = cv
	wash.material_override = B.mat("e4f5f4", 0.6)
	wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wash)

## Where the boat lies when nobody's in it: alongside the inner end of the dock.
func _moor() -> Array:
	var p: Vector3 = dock.global_transform * Vector3(0.9, 0, 3.05)
	return [Vector3(p.x, 0.02, p.z), dock.rotation.y + 0.08]

func _dock_local(p: Vector3) -> Vector3:
	return dock.global_transform.affine_inverse() * p

## How high the ground is under p: the dock's boards stand above the water.
func deck(p: Vector3) -> float:
	var l := _dock_local(p)
	if absf(l.z - 1.0) > 1.05:
		return 0.0
	return 0.44 * smoothstep(-2.55, -1.95, l.x) * (1.0 if l.x < 2.4 else 0.0)

## Keeps you and the tractor out of the water, with a way in along the dock.
func _bank() -> void:
	var r: float = m.POND_R - 0.9
	for k in range(90):
		var a := k * TAU / 90.0
		var p: Vector3 = m.POND + Vector3(cos(a) * r, 0, sin(a) * r)
		if absf(_dock_local(p).z - 1.0) < 1.6 and p.distance_to(dock.global_position) < 5.0:
			continue
		B.solid(self, Vector3(0.6, 3, r * TAU / 90.0 + 0.1), p + Vector3(0, 1.5, 0), -a)
	for q in [[Vector3(0.1, 1.5, -0.12), Vector3(4.3, 3, 0.16)], [Vector3(0.1, 1.5, 2.12), Vector3(4.3, 3, 0.16)], [Vector3(2.25, 1.5, 1.0), Vector3(0.16, 3, 2.4)]]:
		B.solid(dock, q[1], q[0])

func _build_oars() -> void:
	var honey := B.mat("d9a875", 0.75)
	var cream := B.mat("fdf6e6", 0.7)
	for s in [-1.0, 1.0]:
		var o := Node3D.new()
		o.position = Vector3(0.0, 0.50, s * 0.60)
		boat.add_child(o)
		B.cyl(o, 0.024, 0.024, 1.75, Vector3(0, 0, s * 0.35), honey, Vector3(PI / 2.0, 0, 0), 12)
		B.mesh_inst(o, B.round_box(Vector3(0.17, 0.03, 0.44), 0.013), Vector3(0, 0, s * 1.3), cream)
		B.sphere(o, 0.036, Vector3(0, 0, -s * 0.5), cream, Vector3(1, 1, 1.4), 12)
		B.cyl(boat, 0.03, 0.03, 0.09, o.position - Vector3(0, 0.03, 0), B.mat("e2b855", 0.3, 0.7), Vector3.ZERO, 12)
		oars.append([o, s])
	_pose_oars()

func _pose_oars() -> void:
	for q in oars:
		var o: Node3D = q[0]
		var s: float = q[1]
		if aboard:
			o.rotation = Vector3(s * (0.30 + 0.16 * cos(stroke)), s * -0.55 * sin(stroke), 0)
		else:
			o.rotation = Vector3(s * 0.05, s * 1.42, 0)   # shipped along the side

# ---------------------------------------------------------------- fish under the water
static var _smesh: ArrayMesh
func _shadow_mesh() -> ArrayMesh:
	if _smesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_normal(Vector3.UP)
		var rim := []
		for i in range(13):
			var t := i / 12.0
			rim.append(Vector2(0.45 - t * 0.8, Fishes.shape(t) * 0.16))
		for i in range(12):
			var a: Vector2 = rim[i]
			var b: Vector2 = rim[i + 1]
			for v in [Vector3(a.x, 0, -a.y), Vector3(b.x, 0, -b.y), Vector3(a.x, 0, a.y), Vector3(b.x, 0, -b.y), Vector3(b.x, 0, b.y), Vector3(a.x, 0, a.y)]:
				st.add_vertex(v)
		for v in [Vector3(-0.32, 0, 0), Vector3(-0.58, 0, -0.17), Vector3(-0.50, 0, 0), Vector3(-0.32, 0, 0), Vector3(-0.50, 0, 0), Vector3(-0.58, 0, 0.17)]:
			st.add_vertex(v)
		_smesh = st.commit()
	return _smesh

func _shadow_mat(alpha: float) -> StandardMaterial3D:
	var s := StandardMaterial3D.new()
	s.albedo_color = Color(0.03, 0.14, 0.20, alpha)
	s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	s.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	s.cull_mode = BaseMaterial3D.CULL_DISABLED
	return s

func _shoal(k: int) -> void:
	var n := Node3D.new()
	add_child(n)
	var fish := []
	for i in range(6):
		var f := MeshInstance3D.new()
		f.mesh = _shadow_mesh()
		f.material_override = _shadow_mat(0.42)
		f.scale = Vector3.ONE * (0.95 if i == 0 else rng.randf_range(0.5, 0.72))
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(f)
		fish.append(f)
	var rings := []
	for i in range(2):
		var t := TorusMesh.new()
		t.inner_radius = 0.965
		t.outer_radius = 1.0
		t.rings = 48
		t.ring_segments = 6
		var mt := StandardMaterial3D.new()
		mt.albedo_color = Color(0.92, 1.0, 1.0, 0.6)
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var r := B.mesh_inst(n, t, Vector3(0, 0.07, 0), mt, Vector3.ZERO, false)
		rings.append([r, mt])
	shoals.append({"node": n, "fish": fish, "rings": rings, "a": k * TAU / 3.0 + 0.4, "r": [9.6, 6.4, 3.4][k], "seen": 1.0, "gone": 0.0})

## True if a float at p has landed among a shoal.
func in_ripples(p: Vector3) -> bool:
	for s in shoals:
		if s["gone"] <= 0.0 and Vector2(p.x - s["node"].position.x, p.z - s["node"].position.z).length() < 2.3:
			return true
	return false

## Out in the middle, where the big ones are.
func is_deep(p: Vector3) -> bool:
	return Vector2(p.x - m.POND.x, p.z - m.POND.z).length() < m.POND_R - 5.5

## Something's been pulled out: that shoal scatters and gathers somewhere else.
func scatter(p: Vector3) -> void:
	for s in shoals:
		if Vector2(p.x - s["node"].position.x, p.z - s["node"].position.z).length() < 2.6:
			s["gone"] = 9.0

# ---------------------------------------------------------------- aboard
func register(list: Array) -> void:
	list.append({"pos": dock.global_transform * Vector3(1.3, 0, 1.75), "r": 2.1, "label": "Row the boat", "act": board, "cond": func(): return not aboard})

func board() -> void:
	if aboard or m.driving:
		return
	m._stop_fishing()
	aboard = true
	speed = 0.0
	m.player.collision_layer = 0
	m.sfx.play("step_wood")
	m.sfx.play("splash", -8.0)
	m.dog.set_process(false)
	Wardrobe.sit(m.player.parts)
	m.yaw = heading - PI / 2.0
	m.pitch = 0.14
	_ride(0.0)
	m.rig.global_position = m.player.global_position + Vector3(0, m.EYE, 0)
	G.say("Off you go! Rare fish gather where you see ripples.")

## Back on the boards. quiet: when the day ends or a game is loaded.
func leave(quiet: bool = false) -> void:
	if not aboard:
		return
	m._stop_fishing()
	aboard = false
	speed = 0.0
	wash.emitting = false
	var h := _moor()
	boat.global_position = h[0]
	heading = h[1]
	_pose_oars()
	Wardrobe.stand(m.player.parts)
	m.player.collision_layer = 1
	m.home.wake_dog(m.dog, m._doorstep(ashore()) if not quiet else m.dog.position)
	m.dog.position.y = 0.0
	m.dog.rotation.x = 0.0
	if quiet:
		return
	var p: Vector3 = dock.global_transform * Vector3(0.6, 0, 1.0)
	m.player.global_position = Vector3(p.x, 0.44, p.z)
	m.sfx.play("step_wood")

## On the bank at the foot of the dock (also where a game saved afloat starts again).
func ashore() -> Vector3:
	var p: Vector3 = dock.global_transform * Vector3(-3.4, 0, 1.0)
	return Vector3(p.x, 0, p.z)

func near_dock() -> bool:
	var h: Vector3 = _moor()[0]
	return Vector2(boat.position.x - h.x, boat.position.z - h.z).length() < 2.6

## What the interact button does out here.
func choice() -> Dictionary:
	if near_dock():
		return {"label": "Step ashore", "act": leave}
	return {"label": "Cast a line", "act": m._start_fishing}

## Forward and back row; left and right turn. Looking round and rowing swings the bow that way too.
func row(inp: Vector2, delta: float) -> void:
	var top := 3.4 * (1.4 if G.has_skill("strong_rower") else 1.0)
	var want := inp.y * (top if inp.y > 0.0 else top * 0.5)
	speed = move_toward(speed, want, delta * (2.6 if want != 0.0 else 1.2))
	var turn := -inp.x * 1.15 * delta
	if inp.y > 0.1:
		var off := wrapf(m.yaw + PI / 2.0 - heading, -PI, PI)
		turn += clampf(off, -1.0, 1.0) * delta * 1.5
	heading += turn
	m.yaw -= inp.x * 1.15 * delta
	var fwd := Vector3(cos(heading), 0, -sin(heading))
	var p := boat.position + fwd * speed * delta
	var c: Vector3 = m.POND
	var d := Vector3(p.x - c.x, 0, p.z - c.z)
	var lim: float = m.POND_R - MARGIN
	if d.length() > lim:
		d = d.limit_length(lim)
		speed = move_toward(speed, 0.0, delta * 3.0)
	# round the end of the dock, not through it
	var l := _dock_local(c + d)
	if l.x < 3.0 and l.z > -1.5 and l.z < 2.75:
		if l.z > 1.4:
			l.z = 2.75
		elif l.z < -0.4:
			l.z = -1.5
		else:
			l.x = 3.0
		var o: Vector3 = dock.global_transform * l
		d = Vector3(o.x - c.x, 0, o.z - c.z)
	boat.position = Vector3(c.x + d.x, boat.position.y, c.z + d.z)
	var before := stroke
	if absf(inp.y) > 0.1 or absf(inp.x) > 0.1:
		stroke += delta * 3.6 * (1.0 if inp.y >= -0.1 else -1.0)
	else:
		stroke = lerpf(stroke, roundf(stroke / PI) * PI, clampf(delta * 4.0, 0.0, 1.0))
	if int(floor(before / TAU)) != int(floor(stroke / TAU)):
		m.sfx.play("splash", -13.0, 0.12)
	_ride(delta)

func _ride(_delta: float) -> void:
	_pose_oars()
	wash.emitting = absf(speed) > 0.8
	wash.global_position = boat.global_transform * Vector3(-1.4 if speed > 0 else 1.3, 0, 0) * Vector3(1, 0, 1) + Vector3(0, 0.075, 0)
	wash.rotation.y = heading
	var t := G.ticks() / 1000.0
	boat.rotation = Vector3(sin(t * 0.9) * 0.022, heading, sin(t * 1.3) * 0.012 + 0.03 * clampf(speed / 3.4, -1.0, 1.0))
	boat.position.y = 0.02 + sin(t * 1.1) * 0.02
	var s: Vector3 = boat.global_transform * SEAT
	m.player.global_position = Vector3(s.x, boat.position.y - 0.14, s.z)
	m.player.face = heading + PI / 2.0
	var parts: Dictionary = m.player.parts
	for limb in ["leg_l", "leg_r"]:
		parts[limb].rotation.x = -1.45
		Folk.set_bend(parts, limb, 0.5)
	if m.fishing.is_empty():
		for limb in ["arm_l", "arm_r"]:
			parts[limb].rotation.x = -1.0 - 0.3 * sin(stroke)
			Folk.set_bend(parts, limb, -0.5 + 0.3 * sin(stroke))
	else:
		parts["arm_r"].rotation.x = -1.15
	# Biscuit, up in the bow
	var dog: Node3D = m.dog
	var q: Vector3 = boat.global_transform * Vector3(0.74, 0.18, 0)
	dog.position = q
	dog.rotation.y = heading + PI / 2.0
	var legs: Array = dog.parts["legs"]
	for i in range(legs.size()):
		legs[i].rotation.x = -0.15 if i < 2 else -1.2
	dog.happy_t = maxf(0.0, dog.happy_t - _delta)
	(dog.parts["root"] as Node3D).position.y = 0.0
	dog.parts["tail"].rotation.y = sin(t * 7.0) * 0.45
	dog.parts["head"].rotation.y = sin(t * 0.5) * 0.45

# ---------------------------------------------------------------- the catch
## Holds the fish up in front of you for a moment.
func show_catch(k: String, cm: float) -> void:
	var f := Fishes.model(k)
	hold_up(f, clampf(0.30 + cm / 190.0, 0.32, 0.78), Vector3(0.1, PI - 0.35, 0.1))

## Anything worth a proper look: it pops up, turns a little and wriggles, then it's put away.
func hold_up(f: Node3D, size: float, turn: Vector3 = Vector3(0, -0.35, 0)) -> void:
	if is_instance_valid(catch_node):
		catch_node.queue_free()
	var n := Node3D.new()
	catch_node = n
	n.add_child(f)
	var third: bool = G.third_person
	if third:
		m.player.add_child(n)
		n.position = Vector3(0, 2.5, 0)
		n.rotation.y = m.yaw - m.player.rotation.y
	else:
		m.cam.add_child(n)
		n.position = Vector3(0, -0.03, -1.0)
	var big := size * (1.5 if third else 1.0)
	f.rotation = turn
	n.scale = Vector3.ONE * 0.01
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE * big, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(f, "rotation:y", turn.y + 0.7, 2.4)
	for i in range(5):
		tw.parallel().tween_property(f, "rotation:z", turn.z * (1.6 if i % 2 else -1.0), 0.18).set_delay(0.35 + i * 0.18)
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.2)
	tw.tween_callback(n.queue_free)

func _process(delta: float) -> void:
	var t := G.ticks() / 1000.0
	if not aboard:
		boat.position.y = 0.02 + sin(t * 1.1) * 0.025
		boat.rotation = Vector3(sin(t * 0.9) * 0.03, heading, 0)
	if m.player.global_position.distance_squared_to(m.POND) > 4900.0:
		return
	for s in strays:
		s["a"] += s["v"] * delta
		var r: float = s["r"] + sin(t * 0.3 + s["p"]) * 0.8
		(s["n"] as Node3D).position = m.POND + Vector3(cos(s["a"]) * r, 0.066, sin(s["a"]) * r)
		(s["n"] as Node3D).rotation.y = -s["a"] + (-PI / 2.0 if s["v"] > 0 else PI / 2.0) + sin(t * 3.0 + s["p"]) * 0.12
	for s in shoals:
		s["gone"] = maxf(0.0, s["gone"] - delta)
		var was: float = s["seen"]
		s["seen"] = move_toward(was, 1.0 if s["gone"] <= 0.0 else 0.0, delta * 1.5)
		if s["seen"] <= 0.0 and was > 0.0:
			s["a"] += rng.randf_range(1.5, 4.5)
		if m.fishing.is_empty():
			s["a"] += delta * 0.035
		var n: Node3D = s["node"]
		n.position = m.POND + Vector3(cos(s["a"]) * s["r"], 0, sin(s["a"]) * s["r"])
		n.visible = s["seen"] > 0.01
		for i in range(s["fish"].size()):
			var f: Node3D = s["fish"][i]
			var a: float = t * (0.55 if i else 0.4) + i * TAU / 5.0
			var r: float = (0.95 + 0.25 * sin(t * 0.7 + i)) if i else 0.45
			f.position = Vector3(cos(a) * r, 0.068 + i * 0.0006, sin(a) * r)
			f.rotation.y = -a - PI / 2.0 + sin(t * 5.0 + i) * 0.14
			(f as MeshInstance3D).material_override.albedo_color.a = 0.42 * s["seen"]
		for i in range(2):
			var q := fposmod(t * 0.32 + i * 0.5, 1.0)
			s["rings"][i][0].scale = Vector3(0.5 + q * 1.8, 0.12, 0.5 + q * 1.8)
			s["rings"][i][1].albedo_color.a = 0.6 * sin(q * PI) * s["seen"]
