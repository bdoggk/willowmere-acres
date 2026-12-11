extends Control
## Radial item wheel: hold Tab (or LT), point the mouse (or a stick) at a slice, release to put it in your hand.
## Entries: {"id", "icon", "name", "sub", "ok" (selectable), "count" (or -1)}.

const ACCENT := Color("c8423a")
const ACCENT_HI := Color("ff6a5a")
const TEXT := Color(0.93, 0.91, 0.88)
const DIM := Color(0.93, 0.91, 0.88, 0.55)
const R_IN := 96.0
const R_OUT := 250.0

var entries: Array = []
var hover := -1
var icons := {}
var serif: FontVariation
var serif_wide: FontVariation
var sans: SystemFont
var title := "IN HAND"
var _moved := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Cormorant Garamond", "Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", "Noto Serif", "Serif"])
	sf.font_weight = 600
	serif = FontVariation.new()
	serif.base_font = sf
	serif.spacing_glyph = 1
	serif_wide = FontVariation.new()
	serif_wide.base_font = sf
	serif_wide.spacing_glyph = 4
	sans = SystemFont.new()
	sans.font_names = PackedStringArray(["Segoe UI", "Nunito", "Noto Sans", "Helvetica", "Arial", "Sans-Serif"])
	sans.font_weight = 500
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
	# soft dark disc behind the wheel
	draw_circle(c, R_OUT + 22, Color(0.01, 0.01, 0.015, 0.3))
	var n := entries.size()
	var half := TAU / n / 2.0
	var gap := 0.012
	for i in range(n):
		var e: Dictionary = entries[i]
		var mid := _slice_angle(i)
		var on := i == hover
		var r_out := R_OUT + (14.0 if on else 0.0)
		var outer := _arc_pts(c, r_out, mid - half + gap, mid + half - gap, 12)
		var inner := _arc_pts(c, R_IN, mid + half - gap, mid - half + gap, 8)
		var poly := outer.duplicate()
		poly.append_array(inner)
		var fill := Color(ACCENT, 0.42) if on else Color(0.02, 0.02, 0.025, 0.72 if e["ok"] else 0.45)
		draw_colored_polygon(poly, fill)
		var closed := poly.duplicate()
		closed.append(poly[0])
		draw_polyline(closed, ACCENT_HI if on else Color(1, 1, 1, 0.16), 2.0 if on else 1.0, true)
		# icon + count
		var rr := (R_IN + r_out) / 2.0
		var p := c + Vector2(cos(mid), sin(mid)) * rr
		var isz := clampf(rr * TAU / n * 0.42, 26.0, 44.0)
		var tex := _icon(e["icon"])
		if tex:
			var col: Color = Color.WHITE if on else (TEXT if e["ok"] else Color(1, 1, 1, 0.25))
			if e.has("tint"):
				col = e["tint"] if e["ok"] else Color(e["tint"], 0.3)
			draw_texture_rect(tex, Rect2(p - Vector2(isz, isz) / 2.0 - Vector2(0, 6), Vector2(isz, isz)), false, col)
		if int(e.get("count", -1)) >= 0:
			var t := str(int(e["count"]))
			var fs := 13
			var tw := sans.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_string(sans, p + Vector2(-tw / 2.0, isz / 2.0 + 10), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, TEXT if e["ok"] else DIM)
	# centre: name of the hovered item
	draw_circle(c, R_IN - 8, Color(0.02, 0.02, 0.025, 0.88))
	draw_arc(c, R_IN - 8, 0, TAU, 64, Color(1, 1, 1, 0.2), 1.0, true)
	draw_arc(c, R_IN - 14, 0, TAU, 64, Color(ACCENT, 0.6), 1.0, true)
	_center_text(c + Vector2(0, -46), title, 10, DIM, serif_wide)
	if hover >= 0 and hover < entries.size():
		var e: Dictionary = entries[hover]
		var nm := String(e["name"]).to_upper()
		var fs := 17 if nm.length() <= 12 else 13
		_center_text(c + Vector2(0, -8), nm, fs, Color.WHITE, serif)
		_center_text(c + Vector2(0, 16), String(e["sub"]), 12, DIM, sans)
	_center_text(c + Vector2(0, 48), "RELEASE TAB", 9, DIM, serif_wide)

func _center_text(p: Vector2, t: String, fs: int, col: Color, f: Font) -> void:
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > (R_IN - 14) * 2.0 - 10:
		fs = int(fs * ((R_IN - 14) * 2.0 - 10) / w)
		w = f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, p + Vector2(-w / 2.0 + 1, 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.6))
	draw_string(f, p - Vector2(w / 2.0, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
