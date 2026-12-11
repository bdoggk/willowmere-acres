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

func set_tool_look(kind: int) -> void:
	var t: Node3D = parts["tool"]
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
