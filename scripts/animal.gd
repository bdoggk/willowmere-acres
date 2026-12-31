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
var rng_seed := 0
var baby := false
var mum: Node3D            # who a little one trots after
var watch: Node3D          # the farmer, to look round at
var nap := 0.0
var snore_t := 0.0
var indoor := false
var dash := 8.0             # how fast the dog can run: quicker when you're riding
var eager := false          # runs flat out to keep up with whoever it follows

## How far each sinks down when it settles for the night.
const LIE := {"cow": 0.33, "pig": 0.12, "sheep": 0.245, "chicken": 0.13}
const BABY_SIZE := {"cow": 0.52, "pig": 0.46, "sheep": 0.52, "chicken": 0.44}

func setup(k: String, area: Rect2, seed_v: int, young: bool = false) -> void:
	kind = k
	rng_seed = seed_v
	baby = young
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
	if baby:
		Folk.make_baby(parts, kind)
		scale = Vector3.ONE * float(BABY_SIZE[kind]) * rng.randf_range(0.94, 1.06)
	Folk.pretty(parts, kind, seed_v, baby)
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
			spd = clampf(d * 1.4, 2.0, dash)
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
	var asleep := kind != "dog" and not indoor and (G.time >= 20.5 * 60.0 or G.time < 5.5 * 60.0)
	if baby and is_instance_valid(mum) and not asleep:
		# keep close: run to catch up, then potter round mum's feet
		var gap := mum.position.distance_to(position)
		if gap > 2.6:
			target = mum.position + Vector3(rng.randf_range(-1.3, 1.3), 0, rng.randf_range(-1.3, 1.3))
			target.x = clampf(target.x, pen.position.x, pen.end.x)
			target.z = clampf(target.z, pen.position.y, pen.end.y)
			wait = 0.0
			spd = clampf(gap * 1.3, 1.6, 8.0) if eager else spd * clampf(gap * 0.6, 1.2, 2.6)
		dest = target
	if happy_t > 0.0 and kind != "dog" or asleep:
		dest = position
		wait = maxf(wait, 0.3)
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
	walk_t += delta * (spd * (3.0 if not baby else 4.6) if moving else 0.0)
	_pose(delta, moving, asleep)

## Legs, head, tail, eyes, hops and naps.
func _pose(delta: float, moving: bool, asleep: bool) -> void:
	var t := G.ticks() / 1000.0
	var own := float(rng_seed % 97)
	var root: Node3D = parts["root"]
	var head: Node3D = parts["head"]
	happy_t = maxf(0, happy_t - delta)
	nap = move_toward(nap, 1.0 if asleep else 0.0, delta * 0.7)
	var ease_k := clampf(delta * 5.0, 0.0, 1.0)
	var lie := smoothstep(0.0, 1.0, nap)
	var y := 0.0
	var nod := 0.0
	var turn := 0.0
	# they look round at you when you come close
	var near := false
	if watch and not moving and nap < 0.1:
		var q := to_local(watch.global_position)
		var a := atan2(q.x, q.z)
		if q.length() < 3.6 / scale.x and absf(a) < 1.7:
			near = true
			turn = clampf(a, -0.75, 0.75)
			nod = {"chicken": -0.45, "cow": -0.05, "pig": -0.32, "sheep": -0.22}.get(kind, 0.0)
	if kind == "chicken":
		y = absf(sin(walk_t * 2.0)) * 0.06
		head.position.z = 0.22 + (sin(t * 7.0 + own) * 0.02 if not moving else sin(walk_t * 2.0) * 0.05)
		if not moving and not near and fmod(t + own, 5.0) < 0.9:
			nod = 0.55 + 0.4 * sin(t * 16.0)   # peck, peck
	else:
		var a := sin(walk_t) * 0.5
		var legs: Array = parts["legs"]
		for k in range(4):
			var swing := a if k == 0 or k == 3 else -a
			legs[k].rotation.x = lerpf(swing, -1.35 if k < 2 else 1.35, lie)
		if not moving and not near:
			match kind:
				"cow", "sheep":
					if fmod(t * 0.3 + own, 3.0) < 1.5:
						nod = 0.5 + sin(t * 5.0 + own) * 0.05   # grazing
				"pig":
					if fmod(t * 0.4 + own, 4.0) < 2.0:
						nod = 0.35 + sin(t * 6.0 + own) * 0.08   # snuffling
		if kind == "sheep":
			var fs := 1.0 if baby or G.wool_grow >= 1.0 or G.sheep_shorn_day != G.day else 0.84
			parts["fleece"].scale = parts["fleece"].scale.lerp(Vector3(1, fs, fs), 0.05)
		if kind == "pig":
			parts["tail"].rotation.z = sin(t * (9.0 if happy_t <= 0.0 else 18.0) + own) * 0.4 * (1.0 - lie)
		elif kind == "dog":
			parts["tail"].rotation.y = sin(t * (10.0 if happy_t > 0 else 5.0)) * 0.6
			nod = -0.42 if snug_t > 0 and not moving else -0.2 if happy_t > 0 else 0.0
	if baby and moving:
		y += absf(sin(walk_t * 0.9)) * (0.16 if kind != "chicken" else 0.05)   # little ones bound along
	if happy_t > 0.0 and kind != "dog":
		y += absf(sin(t * 8.0 + own)) * (0.05 if kind == "cow" else 0.11)
	root.position.y = lerpf(y, -float(LIE.get(kind, 0.0)), lie)
	root.rotation.z = sin(t * 8.0 + own) * 0.05 if happy_t > 0.0 and kind != "dog" else 0.0
	root.scale.y = 1.0 + sin(t * lerpf(2.2, 1.3, lie) + own) * lerpf(0.008, 0.02, lie)   # breathing
	head.rotation.x = lerpf(head.rotation.x, lerpf(nod, 0.32, lie), ease_k if kind != "chicken" else 1.0)
	head.rotation.y = lerpf(head.rotation.y, lerpf(turn, 0.35, lie), ease_k)
	# blinking, closed in sleep, squeezed shut with joy
	var open := 1.0 if fmod(t + own * 1.7, 4.3 + fmod(own, 2.0)) > 0.14 else 0.0
	if happy_t > 0.0 or nap > 0.5:
		open = 0.0
	Folk.beast_eyes(parts, open)
	if nap > 0.95 and watch and watch.global_position.distance_to(global_position) < 16.0:
		snore_t -= delta
		if snore_t <= 0.0:
			snore_t = 1.7
			_snore()

## A sleepy "z" that floats up and fades.
func _snore() -> void:
	var l := Label3D.new()
	l.font = B.font("Fredoka", 600)
	l.text = "z"
	l.font_size = 64
	l.pixel_size = 0.0022
	l.outline_size = 14
	l.modulate = Color("fdf6e6")
	l.outline_modulate = Color("7f8fc0")
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	get_parent().add_child(l)
	l.global_position = (parts["head"] as Node3D).global_position + Vector3(0, 0.3 * scale.x, 0)
	var tw := l.create_tween()
	tw.tween_property(l, "global_position", l.global_position + Vector3(0.22, 0.75, 0), 2.2)
	tw.parallel().tween_property(l, "pixel_size", 0.0038, 2.2)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.8).set_delay(1.4)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.8).set_delay(1.4)
	tw.tween_callback(l.queue_free)

## Comes in front of the player for a cuddle.
var snug_t := 0.0
func snuggle() -> void:
	snug_t = 2.8
	happy_t = 3.4

func cheer() -> void:
	happy_t = 3.0
