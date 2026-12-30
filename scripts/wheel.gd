extends Control
## Radial item wheel: hold Tab (or LT), point the mouse (or a stick) at a slice, release to put it in your hand.
## Entries: {"id", "icon", "name", "sub", "ok" (selectable), "count" (or -1)}.

const R_IN := 96.0
const R_OUT := 250.0

var entries: Array = []
var hover := -1
var icons := {}
var serif: FontVariation
var sans: Font
var title := "In hand"
var _moved := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	serif = UI.round_font()
	sans = B.font("Nunito", 700)
	visible = false

func _icon(name: String) -> Texture2D:
	if not icons.has(name):
		icons[name] = load("res://icons/%s.png" % name)
	return icons[name]

func open_wheel(list: Array, current: int, heading: String) -> void:
	entries = list
	hover = current
	title = heading
	_moved = false
	visible = true
	# Centre the mouse for mouse aiming. Not with a controller: the jump would
	# register as mouse movement and switch the game back to mouse mode.
	if is_inside_tree() and not G.pad:
		get_viewport().warp_mouse(get_viewport_rect().size / 2.0)
	queue_redraw()

## Closes and returns the chosen entry (empty if nothing selectable was picked).
func close_wheel() -> Dictionary:
	visible = false
	if hover >= 0 and hover < entries.size() and entries[hover]["ok"]:
		return entries[hover]
	return {}

func step(d: int) -> void:
	if entries.is_empty():
		return
	hover = (hover + d + entries.size()) % entries.size()
	queue_redraw()

func _slice_angle(i: int) -> float:
	var n := entries.size()
	return -PI / 2.0 + TAU * i / n

## Points at the slice in direction v (a controller stick, y down).
func aim(v: Vector2) -> void:
	if entries.is_empty() or v.length() < 0.5:
		return
	var a := atan2(v.y, v.x) + PI / 2.0
	var n := entries.size()
	var i := int(round(fposmod(a, TAU) / (TAU / n))) % n
	if i != hover:
		hover = i
		queue_redraw()

func _process(_dt: float) -> void:
	if not visible or entries.is_empty() or G.pad:
		return
	var c := size / 2.0
	var m := get_local_mouse_position() - c
	if m.length() > 40.0:
		var a := atan2(m.y, m.x) + PI / 2.0
		var n := entries.size()
		var i := int(round(fposmod(a, TAU) / (TAU / n))) % n
		if i != hover:
			hover = i
			queue_redraw()

func _arc_pts(c: Vector2, r: float, a0: float, a1: float, steps: int) -> PackedVector2Array:
	var p := PackedVector2Array()
	for k in range(steps + 1):
		var a := lerpf(a0, a1, float(k) / steps)
		p.append(c + Vector2(cos(a), sin(a)) * r)
	return p

func _draw() -> void:
	if entries.is_empty():
		return
	var c := size / 2.0
	# a big paper plate with a tan rim and a soft shadow
	for k in range(6):
		draw_circle(c + Vector2(0, 5), R_OUT + 20 + k * 3, Color(0.25, 0.15, 0.08, 0.05))
	draw_circle(c, R_OUT + 20, UI.CREAM)
	draw_arc(c, R_OUT + 20, 0, TAU, 96, UI.EDGE, 4.0, true)
	var n := entries.size()
	var half := TAU / n / 2.0
	var gap := 0.018
	for i in range(n):
		var e: Dictionary = entries[i]
		var mid := _slice_angle(i)
		var on := i == hover
		var r_out := R_OUT + (8.0 if on else 0.0)
		var outer := _arc_pts(c, r_out, mid - half + gap, mid + half - gap, 14)
		var inner := _arc_pts(c, R_IN + 6, mid + half - gap, mid - half + gap, 10)
		var poly := outer.duplicate()
		poly.append_array(inner)
		draw_colored_polygon(poly, UI.BUTTER if on else (UI.PAPER if e["ok"] else Color("f1e4c6")))
		var closed := poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, UI.CORAL if on else UI.EDGE, 4.0 if on else 2.0, true)
		# icon + count
		var rr := (R_IN + r_out) / 2.0
		var p := c + Vector2(cos(mid), sin(mid)) * rr
		var isz := clampf(rr * TAU / n * 0.48, 28.0, 54.0)
		var tex := _icon(e["icon"])
		if tex:
			var col: Color = e.get("tint", UI.icon_col(e["icon"]))
			if not e["ok"]:
				col = Color(UI.FADED, 0.5)
			draw_texture_rect(tex, Rect2(p - Vector2(isz, isz) / 2.0 - Vector2(0, 6), Vector2(isz, isz)), false, col)
		if int(e.get("count", -1)) >= 0:
			var t := str(int(e["count"]))
			var tw := sans.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(sans, p + Vector2(-tw / 2.0, isz / 2.0 + 10), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UI.INK if e["ok"] else UI.FADED)
	# centre: name of the hovered item
	draw_circle(c, R_IN - 4, Color.WHITE)
	draw_arc(c, R_IN - 4, 0, TAU, 64, UI.BUTTER_DK, 4.0, true)
	_center_text(c + Vector2(0, -44), title, 13, UI.CORAL_DK, serif)
	if hover >= 0 and hover < entries.size():
		var e: Dictionary = entries[hover]
		_center_text(c + Vector2(0, -6), String(e["name"]), 21, UI.INK, serif)
		_center_text(c + Vector2(0, 16), String(e["sub"]), 13, UI.SOFT, sans)
	_center_text(c + Vector2(0, 50), "Let go to pick", 12, UI.SOFT, serif)

## Centred text, shrunk to fit inside the middle circle.
func _center_text(p: Vector2, t: String, fs: int, col: Color, f: Font) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > (R_IN - 14) * 2.0 - 10:
		fs = int(fs * ((R_IN - 14) * 2.0 - 10) / w)
		w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, p - Vector2(w / 2.0, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
