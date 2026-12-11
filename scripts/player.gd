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
	parts = B.person(self, "eadfc8", "3d5a80", "6b4a30")
	# tool in hand
	var tool := Node3D.new()
	tool.name = "Tool"
	parts["arm_r"].add_child(tool)
	tool.position = Vector3(0, -0.76, 0.05)
	parts["tool"] = tool

## First person: the body only casts a shadow; a second right arm hangs in front
## of the camera holding the current tool (the "hands" you see).
var vm: Dictionary = {}
var vm_kind := -1
var first_person := false
const VM_Y := -1.62   # the shoulder (1.36 m up the model) sits 0.26 m below the eye
const VM_X := 0.12    # and 0.43 m to the right

func build_viewmodel(cam: Camera3D) -> void:
	var holder := Node3D.new()
	holder.name = "Hands"
	cam.add_child(holder)
	var body := B.person(holder, "eadfc8", "3d5a80", "6b4a30")
	var root: Node3D = body["root"]
	# turned to face away from the camera, the model's left arm shows on screen-right
	var arm: Node3D = body["arm_l"]
	# keep only the arm: hide its siblings at every level up to the root
	var keep: Node = arm
	while keep != root:
		for c in keep.get_parent().get_children():
			if c != keep and c is Node3D:
				c.visible = false
		keep = keep.get_parent()
	# body faces +z, the camera looks down -z; shoulder low and to the right
	root.rotation.y = PI
	root.position = Vector3(VM_X, VM_Y, 0.06)
	holder.scale = Vector3.ONE * 0.85
	var tool := Node3D.new()
	arm.add_child(tool)
	tool.position = Vector3(0, -0.76, 0.05)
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
			B.box(t, Vector3(0.05, 0.05, 1.1), Vector3(0, 0, 0.35), B.mat("8a6a45"))
			B.box(t, Vector3(0.28, 0.04, 0.16), Vector3(0, -0.06, 0.9), B.mat("8a8f96", 0.4, 0.6))
		2:
			B.box(t, Vector3(0.26, 0.3, 0.16), Vector3(0, -0.12, 0.05), B.mat("d8c9a0"))
		3:
			B.cyl(t, 0.13, 0.15, 0.3, Vector3(0, -0.12, 0.08), B.mat("5f8f70", 0.4, 0.5))
			B.box(t, Vector3(0.04, 0.04, 0.3), Vector3(0, -0.05, 0.3), B.mat("5f8f70", 0.4, 0.5), Vector3(0.6, 0, 0))
		4:
			B.box(t, Vector3(0.24, 0.32, 0.14), Vector3(0, -0.12, 0.05), B.mat("4f6f9a"))
		5:
			# axe: ash handle, steel head with a bright edge
			B.box(t, Vector3(0.05, 0.05, 0.85), Vector3(0, 0, 0.3), B.mat("b08a5a", 0.7))
			B.box(t, Vector3(0.06, 0.13, 0.2), Vector3(0, -0.05, 0.66), B.mat("5c6168", 0.35, 0.7))
			B.box(t, Vector3(0.03, 0.02, 0.2), Vector3(0, -0.125, 0.66), B.mat("d9dde2", 0.2, 0.9))

func walk(dir: Vector3, run: bool, delta: float) -> void:
	var spd := 6.5 if run else 4.2
	if G.energy < 15:
		spd *= 0.7
	velocity = dir * spd
	move_and_slide()
	position.y = 0
	var moving := dir.length() > 0.05
	if moving:
		face = lerp_angle(face, atan2(dir.x, dir.z), clampf(delta * 12.0, 0, 1))
		walk_t += delta * spd * 1.6
	else:
		walk_t = lerpf(walk_t, round(walk_t / PI) * PI, clampf(delta * 8.0, 0, 1))
	rotation.y = face
	var a := sin(walk_t) * 0.6 if moving else sin(walk_t) * 0.6 * 0.0
	parts["leg_l"].rotation.x = a
	parts["leg_r"].rotation.x = -a
	parts["arm_l"].rotation.x = -a * 0.8
	if swing > 0:
		swing = maxf(0, swing - delta * 3.0)
		parts["arm_r"].rotation.x = -sin(swing * PI) * 1.4
	else:
		parts["arm_r"].rotation.x = a * 0.8
	parts["root"].position.y = abs(sin(walk_t)) * 0.05 if moving else 0.0

func do_swing() -> void:
	swing = 1.0

func front_point(dist: float = 1.8) -> Vector3:
	return global_position + Vector3(sin(face), 0, cos(face)) * dist
