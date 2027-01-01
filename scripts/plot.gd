class_name Plot
extends Arrange
## Moving the garden about: the same as arranging the house (see arrange.gd), but out on the farm,
## where there are fields, paths, ponds and people's front doors to keep clear of.

const FARTHEST := 97.0
## Kept clear: what it is, and where.
var keep: Array = []
var trees: Array = []            # [where, how wide] of the trees and bushes in the meadows

func _init(yard: Node3D) -> void:
	super(yard)

func out() -> Array:
	return G.garden

func away() -> Array:
	return G.shed

func most() -> int:
	return int(G.GARDEN["full"])

func store() -> String:
	return "shed"

func reach() -> float:
	return 7.5

func survey() -> void:
	keep = [["That's for crops", Rect2(-62, -12, 36, 30)], ["That's for crops", Rect2(26, -12, 36, 30)], ["That's for crops", Rect2(-18, 30, 36, 24)],
		["That's kept for the greenhouse", m.woodwork.GH.grow(0.8)], ["The animals live there", m.COW_PEN.grow(0.4)], ["The animals live there", m.HEN_YARD.grow(0.4)],
		["The animals live there", m.PIG_PEN.grow(0.4)], ["The animals live there", m.SHEEP_PEN.grow(0.4)], ["That's the horse's paddock", m.HorseScript.PADDOCK.grow(0.4)],
		["That's the jumping course", m.HorseScript.MEADOW], ["Trees are growing there", m.woodwork.WOODLOT]]
	for r in m.path_rects:
		if (r as Rect2).get_center().length() < 120.0:
			keep.append(["That would block the path", r])
	trees = []
	for q in [[m.canopy_mm, 0.5], [m.pine_mm, 0.5], [m.bush_mm, 0.85]]:
		var mm: MultiMesh = q[0]
		for i in range(mm.instance_count):
			var t := mm.get_instance_transform(i)
			if maxf(absf(t.origin.x), absf(t.origin.z)) < FARTHEST + 4.0:
				trees.append([Vector2(t.origin.x, t.origin.z), float(q[1]) * t.basis.x.length()])

## The corners and middles of a turned box, to try against rectangles.
func _rect_hit(c: Vector2, h: Vector2, t: int, r: Rect2) -> bool:
	return hits(c, h, t, r.get_center(), r.size * 0.5, 0)

func _ring_hit(c: Vector2, h: Vector2, t: int, p: Vector2, rad: float) -> bool:
	var a := axes(t)
	var d := p - c
	return Vector2(maxf(0.0, absf(d.dot(a[0])) - h.x), maxf(0.0, absf(d.dot(a[1])) - h.y)).length() < rad

func trouble(it: Dictionary, others: Array) -> String:
	if keep.is_empty():
		survey()
	var c := Vector2(it["x"], it["z"])
	var h := half(it)
	var t := int(it["t"])
	var s := span(it)
	if absf(c.x) + s.x > FARTHEST or absf(c.y) + s.y > FARTHEST or m._height(c.x, c.y) > 0.15:
		return "That's too far out"
	for r in keep:
		if _rect_hit(c, h, t, r[1]):
			return r[0]
	if _ring_hit(c, h, t, Vector2(m.POND.x, m.POND.z), m.POND_R + 1.8):
		return "That's too close to the water"
	if _ring_hit(c, h, t, Vector2(m.FAIR_AT.x, m.FAIR_AT.z), 6.5):
		return "That's the green, kept clear for fairs"
	if _ring_hit(c, h, t, Vector2(m.VisitsScript.TEA.x, m.VisitsScript.TEA.z), 2.4):
		return "There's something there already"
	if m.life and _ring_hit(c, h, t, Vector2(m.festive.TREE.x, m.festive.TREE.z), 3.0):
		return "That's where the midwinter tree goes"
	if kind(it) == "rug":
		return ""
	for i in m.interactables:
		var p: Vector3 = i["pos"]
		if p.y > -5.0 and _ring_hit(c, h, t, Vector2(p.x, p.z), 1.1):
			return "The snowman goes there in winter" if String(i["label"]).contains("snowman") else "Leave room to get by"
	for q in trees:
		if _ring_hit(c, h, t, q[0], q[1]):
			return "There's a tree or bush in the way"
	for o in others:
		if kind(o) == "floor" and hits(c, h, t, Vector2(o["x"], o["z"]), half(o), int(o["t"])):
			return "There's something there already"
	return ""

## Things that were there before you: walls, posts, the well-worn picnic table.
func _solid_there(it: Dictionary) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var b := BoxShape3D.new()
	var h := half(it)
	b.size = Vector3(maxf(0.1, h.x * 2.0 - 0.06), 1.4, maxf(0.1, h.y * 2.0 - 0.06))
	q.shape = b
	q.collision_mask = B.LAYER_SOLID | 4
	q.transform = Transform3D(Basis(Vector3.UP, int(it["t"]) * PI / 4.0), Vector3(it["x"], 0.85, it["z"]))
	for r in m.get_world_3d().direct_space_state.intersect_shape(q, 8):
		if not (r["collider"] as Node).has_meta("garden") and r["collider"] != m.player:
			return true
	return false

func start() -> void:
	if keep.is_empty():
		survey()
	super()

func _lift() -> void:
	_draw()
	m.sfx.play("pickup")
	_keys()

func _aim() -> void:
	var r := _ray()
	var o: Vector3 = r[0]
	var d: Vector3 = r[1]
	var you: Vector3 = m.player.global_position
	var fwd := Vector2(-sin(m.yaw), -cos(m.yaw))
	var from := Vector2(you.x, you.z)
	var far := reach()
	if d.y < -0.02:
		var p := o - d * (o.y / d.y)
		far = (Vector2(p.x, p.z) - from).dot(fwd)
	var s := span(held)
	var near := 0.4 if kind(held) == "rug" else 0.6 + absf(fwd.x) * s.x + absf(fwd.y) * s.y
	var c := from + fwd * clampf(far, near, maxf(near, reach()))
	held["x"] = snappedf(c.x, STEP)
	held["z"] = snappedf(c.y, STEP)
	_line_up()

## Fences and hedges click onto the end of the piece they're next to.
func _line_up() -> void:
	if not held["id"] in ["picket", "hedge", "longbed", "paving", "decking", "stones"]:
		return
	var h := half(held)
	var ax := axes(int(held["t"]))
	for o in out():
		if o["id"] != held["id"]:
			continue
		var d := Vector2(held["x"], held["z"]) - Vector2(o["x"], o["z"])
		if d.length() > maxf(h.x, h.y) * 2.0 + 0.6:
			continue
		var best := Vector2.INF
		var bd := 0.5
		for q in [ax[0] * h.x * 2.0, ax[1] * h.y * 2.0]:
			for sg in [-1.0, 1.0]:
				if posmod(int(held["t"]) - int(o["t"]), 2) == 0 and (posmod(int(held["t"]) - int(o["t"]), 4) == 0 or is_equal_approx(h.x, h.y)):
					if (d - q * sg).length() < bd:
						bd = (d - q * sg).length()
						best = q * sg
		if posmod(int(held["t"]) - int(o["t"]), 4) == 2 and held["id"] in ["picket", "hedge"]:
			# round a corner: end to end at a right angle
			var ob := axes(int(o["t"]))
			for s1 in [-1.0, 1.0]:
				for s2 in [-1.0, 1.0]:
					var q: Vector2 = ob[0] * s1 * (h.x + h.y) + ax[0] * s2 * (h.x - h.y)
					if (d - q).length() < bd:
						bd = (d - q).length()
						best = q
		if best != Vector2.INF:
			held["x"] = float(o["x"]) + best.x
			held["z"] = float(o["z"]) + best.y
			return

func _check() -> void:
	why = trouble(held, out())
	if why == "" and kind(held) == "floor":
		var you: Vector3 = m.player.global_position
		if _ring_hit(Vector2(held["x"], held["z"]), half(held), int(held["t"]), Vector2(you.x, you.z), 0.35):
			why = "You're standing there"
		elif _solid_there(held):
			why = "There's something there already"
	ok = why == ""
