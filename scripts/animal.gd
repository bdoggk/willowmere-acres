extends Node3D
## Wandering animal (chicken, cow, pig, sheep) or the farm dog that follows the player.

var kind := "chicken"
var parts := {}
var pen := Rect2()
var target := Vector3.ZERO
var wait := 0.0
var walk_t := 0.0
var follow: Node3D
var rng := RandomNumberGenerator.new()
var happy_t := 0.0

func setup(k: String, area: Rect2, seed_v: int) -> void:
	kind = k
	pen = area
	rng.seed = seed_v
	match k:
		"chicken":
			parts = B.chicken(self, rng)
		"cow":
			parts = B.cow(self, rng)
		"pig":
			parts = B.pig(self, rng)
		"sheep":
			parts = B.sheep(self, rng)
		"dog":
			parts = B.dog(self)
	position = _rand_point()
	target = _rand_point()
	rotation.y = rng.randf() * TAU

func _rand_point() -> Vector3:
	return Vector3(rng.randf_range(pen.position.x, pen.end.x), 0, rng.randf_range(pen.position.y, pen.end.y))

func _process(delta: float) -> void:
	var spd := {"chicken": 1.1, "cow": 0.7, "pig": 0.9, "sheep": 0.75, "dog": 4.6}[kind] as float
	var dest := target
	if kind == "dog" and follow:
		var fp := follow.global_position
		var d := fp.distance_to(position)
		if d > 3.2:
			dest = fp
			wait = 0
			spd = clampf(d * 1.4, 2.0, 8.0)
		else:
			spd = 1.4
			if target.distance_to(fp) > 2.9:
				target = fp + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0))
			dest = target
	if snug_t > 0.0 and kind == "dog" and follow:
		# trots round to stand in front of you and look up
		snug_t -= delta
		wait = 0.0
		spd = 4.5
		var f := follow.global_basis.z
		dest = follow.global_position + (f * 1.05 + follow.global_basis.x * -0.2)
		dest.y = 0.0
		target = dest
		if dest.distance_to(position) < 0.3:
			wait = 0.05
			rotation.y = lerp_angle(rotation.y, atan2(f.x, f.z) + PI - 0.6, clampf(delta * 8.0, 0, 1))
	var to := dest - position
	to.y = 0
	var moving := false
	if wait > 0 and not (kind == "dog" and follow and follow.global_position.distance_to(position) > 3.2):
		wait -= delta
	elif to.length() > 0.3:
		var step := to.normalized() * spd * delta
		position += step
		rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), clampf(delta * 6.0, 0, 1))
		moving = true
	else:
		if kind != "dog":
			wait = rng.randf_range(1.5, 6.0)
			target = _rand_point()
		else:
			wait = rng.randf_range(2.0, 5.0)
			if follow:
				target = follow.global_position + Vector3(rng.randf_range(-2.0, 2.0), 0, rng.randf_range(-2.0, 2.0))
	walk_t += delta * (spd * 3.0 if moving else 0.0)
	var t := Time.get_ticks_msec() / 1000.0
	match kind:
		"chicken":
			parts["root"].position.y = abs(sin(walk_t * 2.0)) * 0.06
			parts["head"].position.z = 0.22 + (sin(t * 7.0 + rng.seed) * 0.04 if not moving else sin(walk_t * 2.0) * 0.05)
			if not moving and fmod(t + float(rng.seed % 10), 5.0) < 0.6:
				parts["head"].rotation.x = 0.9
			else:
				parts["head"].rotation.x = 0.0
		"cow", "dog", "pig", "sheep":
			var a := sin(walk_t) * 0.5
			var legs: Array = parts["legs"]
			legs[0].rotation.x = a
			legs[3].rotation.x = a
			legs[1].rotation.x = -a
			legs[2].rotation.x = -a
			if kind == "cow" or kind == "sheep":
				parts["head"].rotation.x = 0.5 if (not moving and fmod(t * 0.3 + rng.seed, 3.0) < 1.5) else 0.0
			if kind == "sheep":
				var fs := 1.0 if G.wool_grow >= 1.0 or G.sheep_shorn_day != G.day else 0.84
				parts["fleece"].scale = parts["fleece"].scale.lerp(Vector3(1, fs, fs), 0.05)
			if kind == "pig":
				parts["head"].rotation.x = (0.35 + sin(t * 6.0 + rng.seed) * 0.08) if not moving and fmod(t * 0.4 + rng.seed, 4.0) < 2.0 else 0.0
				parts["tail"].rotation.z = sin(t * 9.0 + rng.seed) * 0.4
			elif kind == "dog":
				var wag := 10.0 if happy_t > 0 else 5.0
				parts["tail"].rotation.y = sin(t * wag) * 0.6
				happy_t = maxf(0, happy_t - delta)
				parts["head"].rotation.x = -0.42 if snug_t > 0 and not moving else -0.2 if happy_t > 0 else 0.0

## Comes in front of the player for a cuddle.
var snug_t := 0.0
func snuggle() -> void:
	snug_t = 2.8
	happy_t = 3.4

func cheer() -> void:
	happy_t = 3.0
