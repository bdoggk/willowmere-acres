class_name Arrange
extends Node3D
## Moving the furniture about in the farmhouse. Look at a piece and pick it up; it floats where
## you're looking until you put it down. Green means it fits. home.gd owns the room and draws
## the pieces; what stands where is G.home, and whatever isn't out is in the attic, away().

const STEP := 0.1                  # pieces settle on a 10 cm grid
const CELL := 0.2                  # how finely the way through the room is checked
const YOU := 0.36                  # how much room you need to get past
const REACH := 4.6

## Things built into the room that nothing may stand on: middle, half size.
const FIXED := [
	[Vector2(0, -3.5), Vector2(1.25, 0.6), "hearth"], [Vector2(-1.75, -3.7), Vector2(0.33, 0.33), ""],
	[Vector2(3.55, -3.82), Vector2(2.05, 0.38), "counter"], [Vector2(5.18, -2.45), Vector2(0.45, 0.68), "stove"],
	[Vector2(5.18, -1.2), Vector2(0.45, 0.48), "fridge"], [Vector2(-5.18, 1.3), Vector2(0.45, 1.15), "window seat"],
	[Vector2(0, 3.45), Vector2(1.0, 0.75), "door"], [Vector2(1.95, 3.95), Vector2(0.72, 0.25), ""],
	[Vector2(5.1, 1.35), Vector2(0.5, 1.95), ""], [Vector2(5.0, 3.72), Vector2(0.6, 0.42), "stairs"]]
## And on the walls: which wall, along, up, half size.
const HUNG := [
	[0, Vector2(-3.95, 2.1), Vector2(1.25, 0.9)], [0, Vector2(0, 1.9), Vector2(1.4, 2.0)], [0, Vector2(3.6, 1.85), Vector2(2.0, 1.85)],
	[1, Vector2(0, 1.6), Vector2(1.15, 1.85)], [1, Vector2(1.95, 1.5), Vector2(0.78, 0.66)],
	[2, Vector2(1.3, 2.05), Vector2(1.42, 1.02)], [3, Vector2(-2.45, 2.9), Vector2(0.9, 0.85)], [3, Vector2(-1.2, 1.0), Vector2(0.5, 1.05)],
	[3, Vector2(1.35, 1.9), Vector2(2.0, 2.0)]]
const NEED := ["stove", "window seat", "hearth", "stairs"]     # you must always be able to walk up to these

var home: Node3D
var m: Node
var on := false
var held := {}                     # the piece in your arms
var was := {}                      # where it stood when you picked it up (empty: it came from the attic)
var ghost: Node3D
var hover := -1                    # the piece you're looking at
var ok := false
var why := ""
var turn := 0
var good := StandardMaterial3D.new()
var bad := StandardMaterial3D.new()
var glow := StandardMaterial3D.new()
var grid := PackedByteArray()      # where the other pieces stand, while you carry one
var last_at := ""

func _init(room: Node3D) -> void:
	home = room
	m = room.m
	for q in [[good, "8fd17a", 0.38], [bad, "e8604e", 0.5], [glow, "ffe08a", 0.34]]:
		var mt: StandardMaterial3D = q[0]
		var c := Color(q[1])
		c.a = q[2]
		mt.albedo_color = c
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

## What's out, and what's put away. The garden has its own (see plot.gd).
func out() -> Array:
	return G.home

func away() -> Array:
	return G.attic

func most() -> int:
	return int(G.FURNITURE["full"])

func store() -> String:
	return "attic"

## What's built in, and where you come in: the room upstairs has its own (see loft.gd).
func fixed() -> Array:
	return FIXED

func hung() -> Array:
	return HUNG

func need() -> Array:
	return NEED

func entry() -> Vector2:
	return Vector2(0, home.half.y - 1.3)

## Is the roof too low for something this tall, reaching this far from the middle?
func low(_far: Vector2, _up: float) -> bool:
	return false

# ------------------------------------------------------------------ where things fit
static func half(it: Dictionary) -> Vector2:
	var s: Array = G.furniture(it["id"])["size"]
	return Vector2(s[0], s[1]) * 0.5

static func kind(it: Dictionary) -> String:
	return G.furniture(it["id"])["kind"]

static func axes(t: int) -> Array:
	var a := t * PI / 4.0
	return [Vector2(cos(a), -sin(a)), Vector2(sin(a), cos(a))]     # the piece's own x and z, seen from above

## Do two turned boxes overlap? Each is middle, half size, eighths of a turn.
static func hits(c1: Vector2, h1: Vector2, t1: int, c2: Vector2, h2: Vector2, t2: int) -> bool:
	var a := axes(t1)
	var b := axes(t2)
	var d := c2 - c1
	for ax in a + b:
		var v: Vector2 = ax
		var r1 := h1.x * absf(v.dot(a[0])) + h1.y * absf(v.dot(a[1]))
		var r2 := h2.x * absf(v.dot(b[0])) + h2.y * absf(v.dot(b[1]))
		if absf(d.dot(v)) >= r1 + r2 - 0.012:
			return false
	return true

## How far a turned piece reaches along the room's width and depth.
static func span(it: Dictionary) -> Vector2:
	var h := half(it)
	var a := axes(int(it["t"]))
	return Vector2(h.x * absf(a[0].x) + h.y * absf(a[1].x), h.x * absf(a[0].y) + h.y * absf(a[1].y))

## Why a piece can't go where it is ("" when it can).
func trouble(it: Dictionary, others: Array) -> String:
	var k := kind(it)
	var h := half(it)
	if k == "wall":
		var p := Vector2(it["x"], it["z"])
		var w := int(it["w"])
		if absf(p.x) + h.x > _wall_len(w) or p.y - h.y < 1.12 or p.y + h.y > home.tall - 0.14:
			return "It won't fit there"
		if low(Vector2(absf(p.x) + h.x, home.half.y) if w < 2 else Vector2(0, absf(p.x) + h.x), p.y + h.y):
			return "The roof's too low there"
		for f in hung():
			if f[0] == w and _flat(p, h, f[1], f[2]):
				return "There's something there already"
		for o in others:
			if kind(o) == "wall" and int(o["w"]) == w and _flat(p, h, Vector2(o["x"], o["z"]), half(o)):
				return "There's something there already"
		return ""
	var c := Vector2(it["x"], it["z"])
	var s := span(it)
	if absf(c.x) + s.x > home.half.x + 0.03 or absf(c.y) + s.y > home.half.y + 0.03:
		return "It won't fit there"
	if k == "rug":
		return ""
	if low(c.abs() + s, float(G.furniture(it["id"]).get("high", G.furniture(it["id"])["tall"]))):
		return "The roof's too low there"
	for f in fixed():
		if hits(c, h, int(it["t"]), f[0], f[1], 0):
			return "That would block the %s" % f[2] if f[2] in ["door", "stairs"] else "There's something there already"
	for o in others:
		if kind(o) == "floor" and hits(c, h, int(it["t"]), Vector2(o["x"], o["z"]), half(o), int(o["t"])):
			return "There's something there already"
	return ""

func _wall_len(w: int) -> float:
	return (home.half.x if w < 2 else home.half.y) - 0.05

static func _flat(p: Vector2, h: Vector2, q: Vector2, g: Vector2) -> bool:
	return absf(p.x - q.x) < h.x + g.x - 0.01 and absf(p.y - q.y) < h.y + g.y - 0.01

func _size() -> Vector2i:
	return Vector2i(int(ceil(home.half.x * 2.0 / CELL)), int(ceil(home.half.y * 2.0 / CELL)))

func _cell(i: int, j: int) -> Vector2:
	return Vector2((i + 0.5) * CELL, (j + 0.5) * CELL) - home.half

func _stamp(g: PackedByteArray, c: Vector2, h: Vector2, t: int) -> void:
	var n := _size()
	var a := axes(t)
	var grown := h + Vector2.ONE * YOU
	var far := grown.length()
	for j in range(maxi(0, int((c.y - far + home.half.y) / CELL)), mini(n.y, int((c.y + far + home.half.y) / CELL) + 1)):
		for i in range(maxi(0, int((c.x - far + home.half.x) / CELL)), mini(n.x, int((c.x + far + home.half.x) / CELL) + 1)):
			var d := _cell(i, j) - c
			# round the corners: you're round too
			var q := Vector2(maxf(0.0, absf(d.dot(a[0])) - h.x), maxf(0.0, absf(d.dot(a[1])) - h.y))
			if q.length() < YOU:
				g[j * n.x + i] = 1

## The floor with everything in the way marked on it.
func floor_plan(others: Array) -> PackedByteArray:
	var n := _size()
	var g := PackedByteArray()
	g.resize(n.x * n.y)
	for f in fixed():
		if not f[2] in ["door", "stairs"]:
			_stamp(g, f[0], f[1], 0)
	for o in others:
		if kind(o) == "floor" and float(G.furniture(o["id"])["tall"]) > 0.0:
			_stamp(g, Vector2(o["x"], o["z"]), half(o), int(o["t"]))
	return g

## Everywhere you can walk to from where you come in.
func walkable(plan: PackedByteArray) -> PackedByteArray:
	var n := _size()
	var seen := PackedByteArray()
	seen.resize(plan.size())
	var at := Vector2i((entry() + home.half) / CELL)
	var todo := [at]
	if plan[at.y * n.x + at.x]:
		return seen
	seen[at.y * n.x + at.x] = 1
	while not todo.is_empty():
		var p: Vector2i = todo.pop_back()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.x < 1 or q.y < 1 or q.x >= n.x - 1 or q.y >= n.y - 1:
				continue
			var k := q.y * n.x + q.x
			if not seen[k] and not plan[k]:
				seen[k] = 1
				todo.append(q)
	return seen

func _beside(seen: PackedByteArray, c: Vector2, h: Vector2, t: int) -> Vector2:
	var n := _size()
	var a := axes(t)
	var best := Vector2.INF
	var bd := 0.85
	for j in range(n.y):
		for i in range(n.x):
			if seen[j * n.x + i]:
				var d := _cell(i, j) - c
				var q := Vector2(maxf(0.0, absf(d.dot(a[0])) - h.x), maxf(0.0, absf(d.dot(a[1])) - h.y)).length()
				if q < bd:
					bd = q
					best = _cell(i, j)
	return best

## Can you still get to everything you need with the room like this?
func reachable(list: Array, plan: PackedByteArray) -> bool:
	var seen := walkable(plan)
	for f in fixed():
		if f[2] in need() and _beside(seen, f[0], f[1], 0) == Vector2.INF:
			return false
	for o in list:
		var d := G.furniture(o["id"])
		if d["kind"] == "floor" and (d.get("keep", false) or d.has("use")) and _beside(seen, Vector2(o["x"], o["z"]), half(o), int(o["t"])) == Vector2.INF:
			return false
	return true

## A free spot on the floor next to a piece (or by the door, if there isn't one).
func next_to(id: String) -> Vector3:
	for o in out():
		if o["id"] == id:
			var p := _beside(walkable(floor_plan(out())), Vector2(o["x"], o["z"]), half(o), int(o["t"]))
			if p != Vector2.INF:
				return Vector3(p.x, 0, p.y)
	return Vector3(entry().x, 0, entry().y)

## A house from before the stairs went in may have furniture standing where they are: it moves to
## the nearest spot that's free, or up to the attic. Returns the names of what was moved.
func make_way() -> Array[String]:
	var list := out()
	var moved: Array[String] = []
	var loose := []
	for i in range(list.size() - 1, -1, -1):
		if trouble(list[i], []) != "":
			loose.append(list.pop_at(i))
			moved.append(String(G.furniture(loose[-1]["id"])["name"]))
	while not reachable(list, floor_plan(list)) and _spare(list, moved, Vector2(5.0, 3.4)):
		pass
	for it in loose:
		var keep: bool = G.furniture(it["id"]).get("keep", false)
		var put := {} if kind(it) == "wall" else _nearest(it, list)
		while keep and put.is_empty() and _spare(list, moved, Vector2(it["x"], it["z"])):
			put = _nearest(it, list)
		if not put.is_empty() or keep:
			list.append(put if not put.is_empty() else it)
		else:
			away().append({"id": it["id"], "c": it["c"]})
	return moved

## Puts a piece you could do without in the attic: the closest one that clears the way, or else
## just the closest. False when there is none.
func _spare(list: Array, moved: Array[String], to: Vector2) -> bool:
	var could := []
	for it in list:
		var d := G.furniture(it["id"])
		if d["kind"] == "floor" and float(d["tall"]) > 0.0 and not d.get("keep", false):
			could.append([to.distance_to(Vector2(it["x"], it["z"])), it])
	if could.is_empty():
		return false
	could.sort_custom(func(a, b): return a[0] < b[0])
	var go: Dictionary = could[0][1]
	if not reachable(list, floor_plan(list)):
		for q in could:
			var rest := list.filter(func(x): return not is_same(x, q[1]))
			if reachable(rest, floor_plan(rest)):
				go = q[1]
				break
	moved.append(String(G.furniture(go["id"])["name"]))
	away().append({"id": go["id"], "c": go["c"]})
	for i in range(list.size()):
		if is_same(list[i], go):
			list.remove_at(i)
			break
	return true

func _nearest(it: Dictionary, list: Array) -> Dictionary:
	var plan := floor_plan(list)
	var tries := []
	for t in [int(it["t"]), posmod(int(it["t"]) + 1, 8), posmod(int(it["t"]) + 2, 8), posmod(int(it["t"]) + 4, 8)]:
		for j in range(-20, 21):
			for i in range(-28, 29):
				var p := Vector2(i, j) * 0.2
				tries.append([p.distance_squared_to(Vector2(it["x"], it["z"])) + (0.0 if t == int(it["t"]) else 0.3), p, t])
	tries.sort_custom(func(a, b): return a[0] < b[0])
	var looks := 0
	for q in tries:
		var now := it.duplicate()
		now["x"] = q[1].x
		now["z"] = q[1].y
		now["t"] = q[2]
		if trouble(now, list) != "":
			continue
		var g := plan.duplicate()
		if float(G.furniture(it["id"])["tall"]) > 0.0:
			_stamp(g, q[1], half(now), q[2])
		if reachable(list + [now], g):
			return now
		looks += 1
		if looks > 40:
			break                      # too crowded: don't keep anybody waiting
	return {}

# ------------------------------------------------------------------ doing it
func start() -> void:
	on = true
	held = {}
	hover = -1
	m.sfx.play("open")
	_keys()

func stop() -> void:
	if not on:
		return
	if not held.is_empty():
		cancel()
	on = false
	_light(-1)
	m.hud.set_keys([])
	m.sfx.play("close")

func _keys() -> void:
	if held.is_empty():
		m.hud.set_keys([["E", "Pick up"], ["Esc", "Done"]])
		return
	var d := G.furniture(held["id"])
	var list := [["E", "Put down"]]
	if d["kind"] != "wall":
		list.append(["R", "Turn"])
	if d["cols"].size() > 1:
		list.append(["Q", String(d["cols"][int(held["c"])]["name"])])
	if not d.get("keep", false):
		list.append(["X", "To the %s" % store()])
	list.append(["Esc", "Never mind"])
	m.hud.set_keys(list)

## Takes a piece out of the attic and into your arms.
func fetch(k: int) -> void:
	if k < 0 or k >= away().size():
		return
	if out().size() >= most():
		G.say("There's no room for another thing. Put something in the %s first." % store())
		return
	if not on:
		start()
	if not held.is_empty():
		cancel()
	_light(-1)
	held = away()[k].duplicate()
	away().remove_at(k)
	held.merge({"x": 0.0, "z": 0.0, "t": posmod(int(round(m.yaw / (PI / 4.0))), 8), "w": 0}, true)
	was = {}
	_lift()

func _lift() -> void:
	grid = floor_plan(out())
	_draw()
	m.sfx.play("pickup")
	_keys()

func _draw() -> void:
	if ghost:
		ghost.queue_free()
	ghost = home.piece(held, false)
	add_child(ghost)
	last_at = ""

func _wash(n: Node, mt: Material) -> void:
	for c in n.find_children("*", "MeshInstance3D", true, false):
		(c as MeshInstance3D).material_overlay = mt

func _light(k: int) -> void:
	for i in [hover, k]:
		if i >= 0 and i < out().size() and home.nodes.size() > i:
			_wash(home.nodes[i], glow if i == k else null)
	hover = k

## E: pick up what you're looking at, or put down what you're holding.
func use() -> void:
	if held.is_empty():
		if hover < 0:
			return
		var k := hover
		_light(-1)
		was = out()[k].duplicate()
		held = was.duplicate()
		out().remove_at(k)
		home.furnish()
		_lift()
		return
	if not ok:
		G.say(why + ".")
		G.sound.emit("nope")
		return
	out().append(held)
	_done("tap")

func _done(noise: String) -> void:
	held = {}
	was = {}
	ghost.queue_free()
	ghost = null
	home.furnish()
	m.sfx.play(noise)
	_keys()

func cancel() -> void:
	if held.is_empty():
		return
	if was.is_empty():
		away().append({"id": held["id"], "c": held["c"]})
		G.say("%s is waiting in the %s." % [G.furniture(held["id"])["name"], store()])
	else:
		out().append(was)
	_done("tool")

## X: up to the attic with it.
func stow() -> void:
	if held.is_empty():
		return
	var d := G.furniture(held["id"])
	if d.get("keep", false):
		G.say("You'd miss that one. Find it another spot instead.")
		G.sound.emit("nope")
		return
	away().append({"id": held["id"], "c": held["c"]})
	G.say("%s: %s." % [d["name"], "up to the attic" if store() == "attic" else "off to the shed"])
	_done("tool")

func spin(by: int = 1) -> void:
	if held.is_empty() or kind(held) == "wall":
		return
	held["t"] = posmod(int(held["t"]) + by, 8)
	last_at = ""
	m.sfx.play_pop()

func recolour() -> void:
	if held.is_empty():
		return
	var n: int = G.furniture(held["id"])["cols"].size()
	if n < 2:
		return
	held["c"] = (int(held["c"]) + 1) % n
	_draw()
	m.sfx.play_pop()
	_keys()

func _ray() -> Array:
	var cam: Camera3D = m.cam
	return [home.to_local(cam.global_position), -cam.global_basis.z.normalized()]

func reach() -> float:
	return REACH

func _seen() -> int:
	var r := _ray()
	var you := home.to_local(m.player.global_position)
	var best := -1
	var bd := 99.0
	for i in range(out().size()):
		var it: Dictionary = out()[i]
		var d := G.furniture(it["id"])
		var h := half(it)
		var box: AABB
		var tf: Transform3D = home.stand(it)
		if d["kind"] == "wall":
			box = AABB(Vector3(-h.x, -h.y, -0.05), Vector3(h.x * 2.0, h.y * 2.0, 0.3))
		else:
			var up := maxf(0.05 if d["kind"] == "rug" else 0.25, float(d["tall"]))
			box = AABB(Vector3(-h.x, 0, -h.y), Vector3(h.x * 2.0, up, h.y * 2.0))
		var inv: Transform3D = tf.affine_inverse()
		var hit: Variant = box.intersects_ray(inv * (r[0] as Vector3), inv.basis * (r[1] as Vector3))
		if hit == null or box.has_point(inv * (r[0] as Vector3)):
			continue
		var at: Vector3 = tf * (hit as Vector3)
		var dist := at.distance_to(r[0])
		if d["kind"] == "rug":
			dist += 0.02 * (out().size() - i)      # the top rug of a pile
		if dist < bd and Vector2(at.x - you.x, at.z - you.z).length() < reach():
			bd = dist
			best = i
	return best

## Puts the piece in your arms where you're looking.
func _aim() -> void:
	var r := _ray()
	var o: Vector3 = r[0]
	var d: Vector3 = r[1]
	if kind(held) == "wall":
		var best := 1e9
		for w in range(4):
			var along := 2 if w < 2 else 0
			var lim: float = (home.half.y if w < 2 else home.half.x) * (-1.0 if w in [0, 2] else 1.0)
			if absf(d[along]) < 0.001:
				continue
			var t: float = (lim - o[along]) / d[along]
			if t > 0.0 and t < best:
				best = t
				var p := o + d * t
				held["w"] = w
				held["x"] = p.x if w < 2 else p.z
				held["z"] = p.y
		var h := half(held)
		var wl: float = _wall_len(int(held["w"])) - h.x
		held["x"] = snappedf(clampf(held["x"], -wl, wl), STEP * 0.5)
		held["z"] = snappedf(clampf(held["z"], 1.15 + h.y, home.tall - 0.16 - h.y), STEP * 0.5)
		return
	var you := home.to_local(m.player.global_position)
	var fwd := Vector2(-sin(m.yaw), -cos(m.yaw))
	var from := Vector2(you.x, you.z)
	var far := REACH
	if d.y < -0.02:
		var p := o - d * (o.y / d.y)
		far = (Vector2(p.x, p.z) - from).dot(fwd)
	var s := span(held)
	var near := 0.4 if kind(held) == "rug" else 0.5 + absf(fwd.x) * s.x + absf(fwd.y) * s.y
	var c := from + fwd * clampf(far, near, maxf(near, REACH))
	var lim: Vector2 = home.half - s
	held["x"] = clampf(snappedf(clampf(c.x, -lim.x, lim.x), STEP), -lim.x, lim.x)
	held["z"] = clampf(snappedf(clampf(c.y, -lim.y, lim.y), STEP), -lim.y, lim.y)

func _check() -> void:
	why = trouble(held, out())
	var d := G.furniture(held["id"])
	if why == "" and d["kind"] == "floor" and float(d["tall"]) > 0.0:
		var you := home.to_local(m.player.global_position)
		if hits(Vector2(you.x, you.z), Vector2(0.3, 0.3), 0, Vector2(held["x"], held["z"]), half(held), int(held["t"])):
			why = "You're standing there"
		else:
			var plan := grid.duplicate()
			_stamp(plan, Vector2(held["x"], held["z"]), half(held), int(held["t"]))
			if not reachable(out() + [held], plan):
				why = "You'd never squeeze past"
	ok = why == ""

## Every frame while you're rearranging.
func step() -> void:
	if held.is_empty():
		var k := _seen()
		if k != hover:
			_light(k)
		m.hud.set_prompt(G.furniture(out()[k]["id"])["name"] if k >= 0 else "Look at something to move it")
		return
	_aim()
	var you := home.to_local(m.player.global_position)
	var now := "%.2f|%.2f|%d|%d|%d|%d" % [held["x"], held["z"], held["t"], held["w"], int(you.x * 5.0), int(you.z * 5.0)]
	if now != last_at:
		var first := last_at == ""
		last_at = now
		var before := ok
		_check()
		if first or ok != before:
			_wash(ghost, good if ok else bad)
	var tf: Transform3D = home.stand(held)
	var bob := 0.0 if kind(held) == "wall" else 0.05 + sin(G.ticks() / 260.0) * 0.015
	tf.origin += tf.basis.z * 0.04 if kind(held) == "wall" else Vector3(0, bob, 0)
	ghost.transform = ghost.transform.interpolate_with(tf, 0.35) if ghost.has_meta("up") else tf
	ghost.set_meta("up", true)
	m.hud.set_prompt(G.furniture(held["id"])["name"] if ok else why)
