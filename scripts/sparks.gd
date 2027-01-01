class_name Sparks
extends Node3D
## Little bursts that answer your work: hopping crumbs of soil, a sprinkle of drops,
## tumbling seeds, leaves and golden twinkles at harvest, chips from the axe.

const POOL := 3
# colours, how many, size, speed up, spread out, gravity, life, height it starts at
const LOOK := {
	"soil": [["8a5a3c", "a06d49", "6f4630"], 16, 0.05, 2.6, 34.0, 9.0, 0.6, 0.1],
	"seed": [["f3cf7c", "e8b45c", "fdf0d8"], 14, 0.024, -0.4, 60.0, 6.0, 0.5, 0.75],
	"water": [["9fdcf2", "c9eefa", "7fc6e8"], 34, 0.028, -1.2, 45.0, 7.0, 0.5, 0.95],
	"fert": [["fdf6e6", "c9a87c", "a5cfc0"], 16, 0.024, -0.4, 60.0, 6.0, 0.5, 0.75],
	"leaf": [["7fb356", "a4cc6a", "5f9a48"], 14, 0.05, 2.4, 50.0, 4.5, 0.8, 0.35],
	"gold": [["ffe48a", "fff6cf", "ffc94f"], 10, 0.032, 1.5, 60.0, -0.4, 0.9, 0.5],
	"snow": [["ffffff", "eef6ff", "dcebfa"], 22, 0.045, 2.0, 60.0, 5.0, 0.8, 0.4],
	"confetti": [["ee7a6a", "f9cf62", "7fbfe0", "97cc7e", "d7a0e0", "fff4e0"], 70, 0.05, 4.2, 50.0, 2.6, 2.2, 0.3],
	"stone": [["cfc4ba", "a9a0a0", "e8dcc8"], 18, 0.05, 2.8, 60.0, 9.0, 0.6, 0.0],
	"chip": [["e8c79a", "c98f5c", "f3dcb8"], 14, 0.045, 2.2, 55.0, 8.0, 0.6, 0.9],
}

var pools := {}
var next := {}
var last := {}

func _make(kind: String) -> CPUParticles3D:
	var l: Array = LOOK[kind]
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.55 if kind in ["water", "seed", "fert"] else 0.95
	p.amount = l[1]
	p.lifetime = l[6]
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.28 if kind != "chip" else 0.08
	p.direction = Vector3(0, signf(l[3]), 0)
	p.spread = l[4]
	p.initial_velocity_min = absf(l[3]) * 0.6
	p.initial_velocity_max = absf(l[3])
	p.gravity = Vector3(0, -l[5], 0)
	p.angular_velocity_min = -300.0
	p.angular_velocity_max = 300.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.2
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.6))
	shrink.add_point(Vector2(0.2, 1.0))
	shrink.add_point(Vector2(0.7, 0.9))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	var ramp := Gradient.new()
	var cs := PackedColorArray()
	var at := PackedFloat32Array()
	for k in range(l[0].size()):
		cs.append(Color(l[0][k]))
		at.append(k / float(l[0].size()))
	ramp.colors = cs
	ramp.offsets = at
	ramp.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	p.color_initial_ramp = ramp
	var s: float = l[2]
	var mesh: Mesh = B.sph_mesh(s, s * 2.0, 10)
	if kind == "leaf":
		mesh = B.sph_mesh(s, s * 0.5, 10)
	elif kind == "confetti":
		mesh = B.round_box(Vector3(s * 1.3, s * 0.12, s), 0.002)
	elif kind in ["chip", "stone"]:
		mesh = B.round_box(Vector3(s * 1.8, s * 0.5, s))
	p.mesh = mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.25 if kind == "water" else 0.8
	if kind in ["gold", "water"]:
		m.emission_enabled = true
		m.emission = Color("ffd873") if kind == "gold" else Color("6fb8dc")
		m.emission_energy_multiplier = 0.7 if kind == "gold" else 0.25
	p.material_override = m
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

## A burst at a spot on the ground. gap: shortest time between two of the same kind.
func burst(kind: String, at: Vector3, gap: float = 0.0) -> void:
	var now := G.ticks() / 1000.0
	if now - float(last.get(kind, -9.0)) < gap:
		return
	last[kind] = now
	if not pools.has(kind):
		pools[kind] = []
	var n: int = next.get(kind, 0)
	next[kind] = (n + 1) % POOL
	if pools[kind].size() <= n:
		pools[kind].append(_make(kind))
	var p: CPUParticles3D = pools[kind][n]
	p.global_position = at + Vector3(0, float(LOOK[kind][7]), 0)
	p.restart()
	p.emitting = true
