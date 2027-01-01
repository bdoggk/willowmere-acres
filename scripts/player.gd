extends CharacterBody3D
## The farmer you play as.

var parts := {}
var face := 0.0
var walk_t := 0.0
var swing := 0.0
var stroke := 0.0          # seconds left of petting someone small
var sitting := false
var bow := 0.0             # how far leant over (0..1)

## The shape you bump into things with (horse.gd makes it wider while you ride).
func capsule() -> CapsuleShape3D:
	return shape

var shape: CapsuleShape3D

func _ready() -> void:
	collision_layer = 1
	collision_mask = B.LAYER_SOLID | 4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.9
	cs.shape = cap
	shape = cap
	cs.position.y = 0.95
	add_child(cs)
	parts = Folk.make(self, "farmer")
	# tool in hand
	var tool := Node3D.new()
	tool.name = "Tool"
	parts["hand_r"].add_child(tool)
	tool.scale = Vector3.ONE * 0.74
	parts["tool"] = tool

## First person: the body only casts a shadow; a hand made for close-ups hangs in front of
## the camera holding the current tool (see hands.gd).
var hands: Hands
var vm_kind := -1
var rod_tip: Node3D       # end of the rod the body holds, for the fishing line
var first_person := false

func build_viewmodel(cam: Camera3D) -> void:
	hands = Hands.new()
	cam.add_child(hands)
	hands.hold(maxi(vm_kind, 0))

## Hide the body from the camera but keep its shadow on the ground.
func set_first_person(on: bool) -> void:
	first_person = on
	_shadows(parts["root"], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if hands:
		hands.visible = on

## New clothes, hair or skin: the body, and the hand you see in first person.
func redress() -> void:
	Wardrobe.wear(parts, Wardrobe.now)
	if first_person:
		_shadows(parts["root"], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)
	if hands:
		hands.redress()

func _shadows(n: Node, mode: int) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = mode
	for c in n.get_children():
		_shadows(c, mode)

func set_tool_look(kind: int) -> void:
	vm_kind = kind
	if hands and hands.kind != kind:
		hands.hold(kind)
	_build_tool(parts["tool"], kind)
	if first_person:
		_shadows(parts["tool"], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)

## A gentle stroke with an empty hand.
func pet() -> void:
	hands.petting = Hands.PET_TIME
	parts["joy"] = Hands.PET_TIME
	stroke = Hands.PET_TIME

func _build_tool(t: Node3D, kind: int) -> void:
	for c in t.get_children():
		c.queue_free()
	rod_tip = null
	match kind:
		1:
			# hoe: turned ash handle, steel ferrule and swan neck, a slightly tilted blade
			var ash := B.mat("d9a875", 0.65)
			var steel := B.mat("6c727a", 0.35, 0.75)
			B.cyl(t, 0.022, 0.026, 1.12, Vector3(0, 0, 0.35), ash, Vector3(PI / 2.0, 0, 0), 10)
			B.cyl(t, 0.03, 0.03, 0.09, Vector3(0, 0, 0.93), steel, Vector3(PI / 2.0, 0, 0), 10)
			B.cyl(t, 0.012, 0.014, 0.16, Vector3(0, -0.06, 0.99), steel, Vector3(0.55, 0, 0), 6)
			B.box(t, Vector3(0.24, 0.12, 0.012), Vector3(0, -0.16, 1.03), steel, Vector3(-0.3, 0, 0))
			B.box(t, Vector3(0.24, 0.018, 0.014), Vector3(0, -0.222, 1.012), B.mat("d9dde2", 0.2, 0.9), Vector3(-0.3, 0, 0))
		2:
			# a tied burlap seed sack with a printed label
			var burlap := B.tmat("fabric", "e8c994", 3.0, 0.95)
			B.sphere(t, 0.15, Vector3(0, -0.15, 0.05), burlap, Vector3(1.0, 1.15, 0.75), 14)
			B.cyl(t, 0.05, 0.08, 0.08, Vector3(0, 0.0, 0.05), burlap, Vector3.ZERO, 10)
			B.cyl(t, 0.055, 0.055, 0.02, Vector3(0, 0.0, 0.05), B.mat("8a6a3a", 0.9), Vector3.ZERO, 10)
			B.sphere(t, 0.06, Vector3(0, 0.07, 0.05), burlap, Vector3(1.0, 0.7, 0.8), 10)
			B.box(t, Vector3(0.14, 0.1, 0.01), Vector3(0, -0.15, 0.163), B.mat("eee2c4", 0.8))
			B.box(t, Vector3(0.06, 0.04, 0.012), Vector3(0, -0.14, 0.166), B.mat("5f8f3a", 0.8))
		3:
			# watering can: body with a rolled rim, long spout with a rose, carry handle
			var tin := B.mat("8fc4b4", 0.45)
			# it hangs from the top handle, so the body stays clear of the fingers
			B.mesh_inst(t, B.round_cyl(0.12, 0.145, 0.26, 26), Vector3(0, -0.25, 0.0), tin)
			B.mesh_inst(t, B.round_cyl(0.13, 0.13, 0.03, 26), Vector3(0, -0.125, 0.0), B.mat("fdf6e6", 0.55))
			B.cyl(t, 0.018, 0.028, 0.32, Vector3(0, -0.21, 0.23), tin, Vector3(0.95, 0, 0), 14)
			B.cyl(t, 0.055, 0.026, 0.05, Vector3(0, -0.11, 0.37), B.mat("fdf6e6", 0.55), Vector3(0.95, 0, 0), 18)
			var last := Vector3.ZERO
			for q in range(9):
				var a := q * PI / 8.0
				var pt := Vector3(0, -0.125 + sin(a) * 0.125, cos(a) * 0.115)
				if q > 0:
					var seg := B.cyl(t, 0.016, 0.016, last.distance_to(pt) + 0.012, (last + pt) * 0.5, B.mat("fdf6e6", 0.55), Vector3.ZERO, 12)
					seg.basis = Basis(Quaternion(Vector3.UP, (pt - last).normalized()))
				last = pt
		4:
			# a blue feed sack, folded over at the top
			var cloth := B.tmat("fabric", "9dbbe0", 3.0, 0.95)
			B.box(t, Vector3(0.24, 0.3, 0.13), Vector3(0, -0.13, 0.05), cloth)
			B.box(t, Vector3(0.25, 0.06, 0.14), Vector3(0, 0.03, 0.06), cloth, Vector3(0.25, 0, 0))
			B.box(t, Vector3(0.15, 0.1, 0.01), Vector3(0, -0.12, 0.118), B.mat("eee2c4", 0.8))
		6:
			B.cyl(t, 0.02, 0.022, 0.3, Vector3(0, 0, 0.0), B.mat("e0b684", 0.8), Vector3(PI / 2.0, 0, 0), 12)
			B.cyl(t, 0.006, 0.012, 1.7, Vector3(0, 0.0, 0.98), B.mat("c9785c", 0.5), Vector3(PI / 2.0, 0, 0), 10)
			B.cyl(t, 0.045, 0.045, 0.04, Vector3(0, -0.05, 0.12), B.mat("f3cf7c", 0.4), Vector3(0, 0, PI / 2.0), 18)
			rod_tip = Node3D.new()
			rod_tip.position = Vector3(0, 0, 1.83)
			t.add_child(rod_tip)
		8:
			# the net: a long light pole, a hoop and a soft gauze bag
			B.cyl(t, 0.018, 0.022, 1.3, Vector3(0, 0, 0.5), B.mat("e0b684", 0.7), Vector3(PI / 2.0, 0, 0), 12)
			Hands.net_bag(t, Vector3(0, 0, 1.36), 0.22, Vector3(0, -1, 0), B.mat("e0705e", 0.5))
		10:
			var pk := Node3D.new()
			pk.position = Vector3(0, 0, 0.38)
			pk.rotation.x = PI / 2.0
			t.add_child(pk)
			preload("res://scripts/mine.gd").pickaxe(pk, G.pickaxe()["col"])
		9:
			# a sketchbook
			B.mesh_inst(t, B.round_box(Vector3(0.24, 0.03, 0.32), 0.012), Vector3(0, 0.02, 0.1), B.mat("7f9fc4", 0.8))
			B.mesh_inst(t, B.round_box(Vector3(0.215, 0.022, 0.29), 0.008), Vector3(0, 0.038, 0.1), B.mat("fbf3df", 0.95))
		5:
			# axe: curved ash handle, steel head with a flared bit and a bright edge
			var ash := B.mat("d9a875", 0.65)
			B.cyl(t, 0.022, 0.028, 0.86, Vector3(0, 0, 0.3), ash, Vector3(PI / 2.0, 0, 0), 10)
			B.cyl(t, 0.032, 0.032, 0.04, Vector3(0, 0, -0.11), ash, Vector3(PI / 2.0, 0, 0), 10)
			var head := B.mat("5c6168", 0.35, 0.7)
			B.box(t, Vector3(0.06, 0.07, 0.11), Vector3(0, 0.0, 0.66), head)
			B.box(t, Vector3(0.045, 0.11, 0.1), Vector3(0, -0.08, 0.66), head)
			B.box(t, Vector3(0.03, 0.035, 0.15), Vector3(0, -0.145, 0.66), head)
			B.box(t, Vector3(0.032, 0.012, 0.16), Vector3(0, -0.165, 0.66), B.mat("d9dde2", 0.2, 0.9))

## Sitting in the boat: breathes and looks about, and leaves the moving to pond.gd.
func afloat(delta: float) -> void:
	walk_t = 0.0
	rotation.y = face
	parts["busy_r"] = true
	Folk.animate(parts, delta, 0.0, false)
	swing = maxf(0, swing - delta * 3.0)

func walk(dir: Vector3, run: bool, delta: float) -> void:
	var spd := (6.5 if run else 4.2) * (1.15 if G.has_perk("zip") else 1.0)
	if G.energy < 15:
		spd *= 0.7
	var around := _around_tractor(dir, delta)
	velocity = around * spd
	var from := position
	move_and_slide()
	position.y = 0
	# something else in the way on that side of the tractor? go round the other side
	if around != dir and side_hold <= 0.0 and from.distance_to(position) < around.length() * spd * delta * 0.25:
		side_t += delta
		if side_t > 0.15:
			side = -side
			side_hold = 1.5 / clampf(dir.length(), 0.15, 1.0)   # long enough to clear it at a stroll too
			side_t = 0.0
	var moving := dir.length() > 0.05
	if moving:
		face = lerp_angle(face, atan2(dir.x, dir.z), clampf(delta * 12.0, 0, 1))
		walk_t += delta * spd * 1.6
	else:
		walk_t = lerpf(walk_t, round(walk_t / PI) * PI, clampf(delta * 8.0, 0, 1))
	rotation.y = face
	parts["busy_r"] = swing > 0.0 or stroke > 0.0
	Folk.animate(parts, delta, walk_t, moving)
	# leaning down to stroke an animal, or standing up again
	stroke = maxf(0.0, stroke - delta) if not moving else 0.0
	bow = move_toward(bow, 1.0 if stroke > 0.35 else 0.0, delta * 3.0)
	if bow > 0.0:
		var b := smoothstep(0.0, 1.0, bow)
		parts["upper"].rotation.x += 0.42 * b
		parts["upper"].position.z = -0.10 * b
		parts["leg_l"].rotation.x -= 0.16 * b
		parts["leg_r"].rotation.x -= 0.16 * b
		if stroke > 0.0:
			parts["arm_r"].rotation = Vector3(-1.05 * b, 0.0, 0.05 + sin(walk_t + stroke * 7.0) * 0.16 * b)
			Folk.set_bend(parts, "arm_r", -0.3)
	else:
		parts["upper"].position.z = 0.0
	if swing > 0.0:
		swing = maxf(0, swing - delta * 3.0)
		parts["arm_r"].rotation.x = -sin(swing * PI) * 1.6
		Folk.set_bend(parts, "arm_r", -0.25 - sin(swing * PI) * 0.5)

var tractor: Node3D        # the parked tractor, so walking into it steers you round
var push_t := 0.0          # how long you've been pushing against it
var side := 0.0            # which way round you're going (-1 or 1)
var side_hold := 0.0       # keep to that side for a while after switching
var side_t := 0.0

## Walking into the parked tractor would stop you dead against its flat sides.
## After a moment of pushing, this turns the push into a sidestep towards the
## nearest corner, so you slip round it. Returns the direction to really walk.
func _around_tractor(dir: Vector3, delta: float) -> Vector3:
	side_hold = maxf(0.0, side_hold - delta)
	if tractor == null or dir.length() < 0.05:
		push_t = 0.0
		side_hold = 0.0
		return dir
	var basis_t := tractor.global_basis
	var p := basis_t.inverse() * (global_position - tractor.global_position)
	var d := basis_t.inverse() * dir
	var half: Vector2 = tractor.HALF + Vector2.ONE * 0.5   # its body plus the width of a farmer
	p.z -= tractor.MID_Z
	var over := Vector2(half.x - absf(p.x), half.y - absf(p.z))
	if over.x <= 0.0 or over.y <= 0.0:
		push_t = 0.0
		return dir
	var on_side := over.x < over.y   # against a long side, else the nose or the back
	var into := -d.x * signf(p.x) if on_side else -d.z * signf(p.z)
	var along := d.z if on_side else d.x
	if into <= 0.05:
		push_t = 0.0
		return dir
	push_t += delta
	if push_t < 0.2:
		return dir
	if side_hold <= 0.0:
		if absf(along) > dir.length() * 0.15:
			side = signf(along)
		elif push_t - delta < 0.2 or side == 0.0:
			side = 1.0 if (p.z if on_side else p.x) >= 0.0 else -1.0
	var out := Vector3(0, 0, side) if on_side else Vector3(side, 0, 0)
	return basis_t * out * dir.length() * 0.85

func do_swing() -> void:
	swing = 1.0

