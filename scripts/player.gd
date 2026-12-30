extends CharacterBody3D
## The farmer you play as.

var parts := {}
var face := 0.0
var walk_t := 0.0
var swing := 0.0
var sitting := false

func _ready() -> void:
	collision_layer = 1
	collision_mask = B.LAYER_SOLID | 4
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.9
	cs.shape = cap
	cs.position.y = 0.95
	add_child(cs)
	parts = Folk.make(self, "farmer")
	# tool in hand
	var tool := Node3D.new()
	tool.name = "Tool"
	parts["hand_r"].add_child(tool)
	tool.scale = Vector3.ONE * 0.74
	parts["tool"] = tool

## First person: the body only casts a shadow; a second right arm hangs in front
## of the camera holding the current tool (the "hands" you see).
var vm: Dictionary = {}
var vm_kind := -1
var first_person := false
const VM_Y := -0.24   # the shoulder sits below the eye
const VM_X := 0.40    # and to the right
const VM_ARM := 1.6   # the sculpted arm is short; up close it reads better larger

func build_viewmodel(cam: Camera3D) -> void:
	var holder := Node3D.new()
	holder.name = "Hands"
	cam.add_child(holder)
	# just the arm of the farmer, turned to face away from the camera; the model's left
	# arm then shows on screen-right
	var body := Folk.make(holder, "farmer")
	var root := Node3D.new()
	holder.add_child(root)
	root.rotation.y = PI
	root.position = Vector3(VM_X, VM_Y, -0.02)
	var arm: Node3D = body["arm_l"]
	arm.reparent(root, false)
	arm.position = Vector3.ZERO
	arm.scale = Vector3.ONE * VM_ARM
	Folk.set_bend(body, "arm_l", -0.12)
	body["root"].queue_free()
	holder.scale = Vector3.ONE * 0.85
	var tool := Node3D.new()
	body["hand_l"].add_child(tool)
	tool.scale = Vector3.ONE / VM_ARM
	tool.rotation.x = 1.15   # lean the tool forward, away from the middle of the view
	_shadows(holder, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	vm = {"holder": holder, "root": root, "arm": arm, "tool": tool}
	if vm_kind >= 0:
		_build_tool(tool, vm_kind)

## Hide the body from the camera but keep its shadow on the ground.
func set_first_person(on: bool) -> void:
	first_person = on
	_shadows(parts["root"], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON)
	if not vm.is_empty():
		vm["holder"].visible = on

func _shadows(n: Node, mode: int) -> void:
	if n is GeometryInstance3D:
		n.cast_shadow = mode
	for c in n.get_children():
		_shadows(c, mode)

## Hands sway with walking and swing down when a tool is used.
func update_viewmodel(moving: bool, look_pitch: float) -> void:
	if vm.is_empty():
		return
	var bob := sin(walk_t) * 0.018 if moving else 0.0
	var root: Node3D = vm["root"]
	root.position.x = VM_X + bob * 0.6
	root.position.y = VM_Y + absf(bob)
	# arm held forward and up; a swing chops it down and back
	var arm: Node3D = vm["arm"]
	arm.rotation.x = -1.3 + sin(swing * PI) * 0.7 - clampf(look_pitch, -0.4, 0.6) * 0.1
	arm.rotation.z = 0.08

func set_tool_look(kind: int) -> void:
	vm_kind = kind
	if not vm.is_empty():
		_build_tool(vm["tool"], kind)
		_shadows(vm["tool"], GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
	_build_tool(parts["tool"], kind)
	if first_person:
		_shadows(parts["tool"], GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)

func _build_tool(t: Node3D, kind: int) -> void:
	for c in t.get_children():
		c.queue_free()
	match kind:
		1:
			# hoe: turned ash handle, steel ferrule and swan neck, a slightly tilted blade
			var ash := B.mat("b08a5a", 0.6)
			var steel := B.mat("6c727a", 0.35, 0.75)
			B.cyl(t, 0.022, 0.026, 1.12, Vector3(0, 0, 0.35), ash, Vector3(PI / 2.0, 0, 0), 10)
			B.cyl(t, 0.03, 0.03, 0.09, Vector3(0, 0, 0.93), steel, Vector3(PI / 2.0, 0, 0), 10)
			B.cyl(t, 0.012, 0.014, 0.16, Vector3(0, -0.06, 0.99), steel, Vector3(0.55, 0, 0), 6)
			B.box(t, Vector3(0.24, 0.12, 0.012), Vector3(0, -0.16, 1.03), steel, Vector3(-0.3, 0, 0))
			B.box(t, Vector3(0.24, 0.018, 0.014), Vector3(0, -0.222, 1.012), B.mat("d9dde2", 0.2, 0.9), Vector3(-0.3, 0, 0))
		2:
			# a tied burlap seed sack with a printed label
			var burlap := B.tmat("fabric", "a08660", 3.0, 0.95)
			B.sphere(t, 0.15, Vector3(0, -0.15, 0.05), burlap, Vector3(1.0, 1.15, 0.75), 14)
			B.cyl(t, 0.05, 0.08, 0.08, Vector3(0, 0.0, 0.05), burlap, Vector3.ZERO, 10)
			B.cyl(t, 0.055, 0.055, 0.02, Vector3(0, 0.0, 0.05), B.mat("8a6a3a", 0.9), Vector3.ZERO, 10)
			B.sphere(t, 0.06, Vector3(0, 0.07, 0.05), burlap, Vector3(1.0, 0.7, 0.8), 10)
			B.box(t, Vector3(0.14, 0.1, 0.01), Vector3(0, -0.15, 0.163), B.mat("eee2c4", 0.8))
			B.box(t, Vector3(0.06, 0.04, 0.012), Vector3(0, -0.14, 0.166), B.mat("5f8f3a", 0.8))
		3:
			# watering can: body with a rolled rim, long spout with a rose, carry handle
			var tin := B.mat("5f8f70", 0.4, 0.5)
			B.cyl(t, 0.12, 0.14, 0.26, Vector3(0, -0.12, 0.08), tin, Vector3.ZERO, 18)
			B.cyl(t, 0.125, 0.125, 0.025, Vector3(0, 0.01, 0.08), B.mat("4f7a5f", 0.4, 0.5), Vector3.ZERO, 18)
			B.cyl(t, 0.014, 0.022, 0.34, Vector3(0, -0.1, 0.32), tin, Vector3(1.0, 0, 0), 8)
			B.cyl(t, 0.045, 0.02, 0.05, Vector3(0, 0.005, 0.48), B.mat("b8bcc0", 0.35, 0.7), Vector3(1.0, 0, 0), 10)
			var arc := TorusMesh.new()
			arc.inner_radius = 0.1
			arc.outer_radius = 0.12
			arc.rings = 16
			arc.ring_segments = 6
			var hm := B.mesh_inst(t, arc, Vector3(0, 0.02, 0.06), tin, Vector3(0, 0, PI / 2.0))
			hm.scale = Vector3(1, 1, 0.9)
		4:
			# a blue feed sack, folded over at the top
			var cloth := B.tmat("fabric", "4f6f9a", 3.0, 0.95)
			B.box(t, Vector3(0.24, 0.3, 0.13), Vector3(0, -0.13, 0.05), cloth)
			B.box(t, Vector3(0.25, 0.06, 0.14), Vector3(0, 0.03, 0.06), cloth, Vector3(0.25, 0, 0))
			B.box(t, Vector3(0.15, 0.1, 0.01), Vector3(0, -0.12, 0.118), B.mat("eee2c4", 0.8))
		5:
			# axe: curved ash handle, steel head with a flared bit and a bright edge
			var ash := B.mat("b08a5a", 0.6)
			B.cyl(t, 0.022, 0.028, 0.86, Vector3(0, 0, 0.3), ash, Vector3(PI / 2.0, 0, 0), 10)
			B.cyl(t, 0.032, 0.032, 0.04, Vector3(0, 0, -0.11), ash, Vector3(PI / 2.0, 0, 0), 10)
			var head := B.mat("5c6168", 0.35, 0.7)
			B.box(t, Vector3(0.06, 0.07, 0.11), Vector3(0, 0.0, 0.66), head)
			B.box(t, Vector3(0.045, 0.11, 0.1), Vector3(0, -0.08, 0.66), head)
			B.box(t, Vector3(0.03, 0.035, 0.15), Vector3(0, -0.145, 0.66), head)
			B.box(t, Vector3(0.032, 0.012, 0.16), Vector3(0, -0.165, 0.66), B.mat("d9dde2", 0.2, 0.9))

func walk(dir: Vector3, run: bool, delta: float) -> void:
	var spd := 6.5 if run else 4.2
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
	parts["busy_r"] = swing > 0.0
	Folk.animate(parts, delta, walk_t, moving)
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

