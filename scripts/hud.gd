extends CanvasLayer
## On-screen interface: status cards, needs, hotbar, prompts, toasts, menus and the title screen.

const INK := Color(0.93, 0.91, 0.88)
const SOFT := Color(0.93, 0.91, 0.88, 0.62)
const ACCENT_HI := Color("ff6a5a")
const FAINT := Color(1, 1, 1, 0.14)
const PANEL_BG := Color(0.02, 0.02, 0.025, 0.66)
const LEAF := Color("b8382f")
const SUN := Color("f5a33a")
const ACCENT := Color("c8423a")
const MINT := Color("efe1c4")
const JournalScript := preload("res://scripts/journal.gd")
const WheelScript := preload("res://scripts/wheel.gd")
const CROP_ICON := {"wheat": "wheat", "potato": "potato", "carrot": "carrot", "corn": "corn", "tomato": "tomato",
	"strawberry": "berry", "pumpkin": "pumpkin", "sunflower": "flower", "lavender": "lavender"}
const FERT_ICON := {"basic": ["sack", Color(0.93, 0.91, 0.88)], "compost": ["compost", Color("c9a27a")],
	"quickgrow": ["flask", Color("7fd1c0")], "golden": ["flask", Color("f2c94c")]}
const SEED_NAME := {"wheat": "Wheat", "potato": "Potato", "carrot": "Carrot", "corn": "Corn", "tomato": "Tomato",
	"strawberry": "Strawberry", "pumpkin": "Pumpkin", "sunflower": "Sunflower", "lavender": "Lavender"}
const TOOL_NAMES := ["Hands", "Hoe", "Seeds", "Watering can", "Fertilizer"]
const TOOL_ICONS := ["hand", "hoe", "wheat", "can", "sack"]
const GLASS := Color(0.06, 0.07, 0.09, 0.5)
const RED := Color("b5452f")

var main: Node
var font: Font
var bold: Font
var theme_res: Theme
var root: Control
var day_lbl: Label
var clock_lbl: Label
var weather_lbl: Label
var money_lbl: Label
var mood_lbl: Label
var bars := {}
var bar_vals := {}
var hot: HBoxContainer
var slots := []
var prompt_panel: PanelContainer
var prompt_lbl: Label
var toasts: VBoxContainer
var trac_panel: PanelContainer
var trac_lbl: Label
var fuel_bar: ProgressBar
var hop_bar: ProgressBar
var modal: Control
var modal_title: Label
var tabs_box: HBoxContainer
var content: VBoxContainer
var scroll: ScrollContainer
var title_scr: Control
var continue_btn: Button
var cur_kind := ""
var cur_tab := ""
var cur_tabs: Array = []
var title_keys: HBoxContainer
var close_btn: Button
var report_lines: Array = []
var rosa_line := ""
var journal: Control
var status_tag: Label
var serif: FontVariation
var serif_wide: FontVariation
var hud_lv: Label
var hud_xp: ProgressBar
var wheel: Control
var hand_icon: TextureRect
var hand_name: Label
var hand_sub: Label

func _ready() -> void:
	layer = 10
	font = B.font("Nunito", 600)
	bold = B.font("Nunito", 800)
	serif = B.font("Cinzel", 600, 1)
	serif_wide = B.font("Cinzel", 600, 4)
	_build_theme()
	root = Control.new()
	root.theme = theme_res
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	_build_layout()
	_build_status()
	_build_needs()
	_build_hotbar()
	_build_prompt()
	_build_tractor()
	_build_toasts()
	_build_modal()
	wheel = WheelScript.new()
	root.add_child(wheel)
	journal = JournalScript.new()
	root.add_child(journal)
	_build_title()
	_ignore_mouse(lay)
	_ignore_mouse(toasts)
	G.toast.connect(show_toast)

# ---------------- theme ----------------
func _sb(col: Color, radius: int = 14, pad: int = 12, shadow: bool = true) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.75
	s.content_margin_bottom = pad * 0.75
	if shadow:
		s.shadow_color = Color(0, 0, 0, 0.18)
		s.shadow_size = 10
		s.shadow_offset = Vector2(0, 3)
	return s

## Thin-outlined dark frame, same language as the farmer menu.
func _frame(bg: Color = PANEL_BG, border: Color = FAINT, bw: int = 1, radius: int = 3, pad: int = 14) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	return s

func _pill(st: String, radius: int = 20) -> StyleBoxFlat:
	var bg := Color(0, 0, 0, 0.35)
	var bc := Color(1, 1, 1, 0.55)
	match st:
		"hover":
			bg = Color(ACCENT, 0.35)
			bc = ACCENT_HI
		"pressed":
			bg = Color(ACCENT, 0.55)
			bc = ACCENT_HI
		"disabled":
			bg = Color(0, 0, 0, 0.2)
			bc = Color(1, 1, 1, 0.15)
		"focus":
			bg = Color(ACCENT, 0.3)
			bc = Color.WHITE
	var s := _frame(bg, bc, 2 if st == "focus" else 1, radius, 18)
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s

func _build_theme() -> void:
	theme_res = Theme.new()
	theme_res.default_font = font
	theme_res.default_font_size = 17
	theme_res.set_stylebox("panel", "PanelContainer", _frame())
	theme_res.set_color("font_color", "Label", INK)
	# a soft dark halo under every label keeps thin text legible over bright sky
	theme_res.set_color("font_shadow_color", "Label", Color(0.02, 0.03, 0.02, 0.38))
	theme_res.set_constant("shadow_offset_x", "Label", 0)
	theme_res.set_constant("shadow_offset_y", "Label", 0)
	theme_res.set_constant("shadow_outline_size", "Label", 4)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme_res.set_stylebox(st, "Button", _pill(st))
	theme_res.set_color("font_color", "Button", INK)
	theme_res.set_color("font_hover_color", "Button", Color.WHITE)
	theme_res.set_color("font_pressed_color", "Button", Color.WHITE)
	theme_res.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.3))
	theme_res.set_font("font", "Button", serif_wide)
	theme_res.set_font_size("font_size", "Button", 13)
	theme_res.set_stylebox("background", "ProgressBar", _frame(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 0, 2, 0))
	theme_res.set_stylebox("fill", "ProgressBar", _frame(ACCENT, Color(0, 0, 0, 0), 0, 2, 0))
	theme_res.set_font_size("font_size", "ProgressBar", 1)
	theme_res.set_color("font_color", "ProgressBar", Color(0, 0, 0, 0))
	var grab := _frame(Color(1, 1, 1, 0.3), Color(0, 0, 0, 0), 0, 2, 0)
	var track := _frame(Color(1, 1, 1, 0.06), Color(0, 0, 0, 0), 0, 2, 0)
	track.content_margin_left = 3
	track.content_margin_right = 3
	theme_res.set_stylebox("scroll", "VScrollBar", track)
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme_res.set_stylebox(st, "VScrollBar", grab if st == "grabber" else _frame(Color(ACCENT_HI, 0.7), Color(0, 0, 0, 0), 0, 2, 0))

## Spaced serif capitals (menu headings).
func _caps(text: String, size: int = 13, col: Color = SOFT, wide: bool = true) -> Label:
	var l := _label(text, size, col)
	l.uppercase = true
	l.add_theme_font_override("font", serif_wide if wide else serif)
	return l

func _thin_bar(col: Color, h: int = 4) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, h)
	pb.show_percentage = false
	pb.add_theme_stylebox_override("fill", _frame(col, Color(0, 0, 0, 0), 0, 2, 0))
	return pb

func _hline(col: Color = FAINT) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.custom_minimum_size = Vector2(0, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _keybox(k: String, what: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	var p := PanelContainer.new()
	var st := _frame(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.35), 1, 4, 6)
	st.content_margin_top = 0
	st.content_margin_bottom = 0
	p.add_theme_stylebox_override("panel", st)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_label(k, 12, INK))
	h.add_child(p)
	var wl := _label(what, 13, SOFT)
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(wl)
	return h

func _vignette(strength: float = 0.9) -> TextureRect:
	var vig := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.02, 0.02, 0.025, 0.35))
	gr.set_color(1, Color(0.02, 0.02, 0.025, strength))
	gr.set_offset(0, 0.2)
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.5)
	gt.fill_to = Vector2(1.0, 1.05)
	vig.texture = gt
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return vig

func _label(text: String, size: int = 17, col: Color = INK, b: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if b:
		l.add_theme_font_override("font", bold)
	return l

## Small accent pill with caps text, used as section tags.
func _tag(text: String, col: Color = ACCENT_HI) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxEmpty.new()
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := _caps(text, 11, col)
	p.add_child(l)
	return p

func _place(c: Control, preset: int, off: Vector2) -> void:
	c.set_anchors_preset(preset)
	match preset:
		Control.PRESET_TOP_LEFT:
			c.position = off
		Control.PRESET_TOP_RIGHT:
			c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			c.offset_right = -off.x
			c.offset_top = off.y
		Control.PRESET_CENTER_BOTTOM:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
			c.offset_bottom = -off.y
		Control.PRESET_BOTTOM_LEFT:
			c.grow_vertical = Control.GROW_DIRECTION_BEGIN
			c.offset_left = off.x
			c.offset_bottom = -off.y
		Control.PRESET_CENTER_TOP:
			c.grow_horizontal = Control.GROW_DIRECTION_BOTH
			c.offset_top = off.y

# ---------------- HUD pieces ----------------
var lay: MarginContainer
var top_bar: HBoxContainer
var bottom_left: VBoxContainer
var bottom_center: VBoxContainer

var crosshair: Control

## First-person aiming dot: a soft dark ring with a light centre, readable on sky and soil.
func _build_crosshair() -> void:
	crosshair = Control.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.draw.connect(func():
		crosshair.draw_circle(Vector2.ZERO, 4.0, Color(0, 0, 0, 0.45))
		crosshair.draw_circle(Vector2.ZERO, 2.4, Color(1, 1, 1, 0.92)))
	root.add_child(crosshair)

func _build_layout() -> void:
	_build_crosshair()
	lay = MarginContainer.new()
	lay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		lay.add_theme_constant_override("margin_" + side, 14)
	root.add_child(lay)
	var col := VBoxContainer.new()
	lay.add_child(col)
	top_bar = HBoxContainer.new()
	col.add_child(top_bar)
	var mid := Control.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(mid)
	var bottom := HBoxContainer.new()
	col.add_child(bottom)
	bottom_left = VBoxContainer.new()
	bottom_left.custom_minimum_size = Vector2(290, 0)
	bottom_left.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_child(bottom_left)
	bottom_center = VBoxContainer.new()
	bottom_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom_center.alignment = BoxContainer.ALIGNMENT_END
	bottom_center.add_theme_constant_override("separation", 12)
	bottom.add_child(bottom_center)
	var right := Control.new()
	right.custom_minimum_size = Vector2(290, 0)
	bottom.add_child(right)

func _ignore_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in n.get_children():
		_ignore_mouse(c)
func _build_status() -> void:
	# minimalist: no panel, just softly shadowed text in the corner
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 9)
	v.add_child(top)
	var em := PanelContainer.new()
	em.custom_minimum_size = Vector2(26, 26)
	em.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	em.add_theme_stylebox_override("panel", _frame(Color(0, 0, 0, 0.35), ACCENT, 2, 13, 0))
	hud_lv = _label("1", 13, INK)
	hud_lv.add_theme_font_override("font", serif)
	hud_lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	em.add_child(hud_lv)
	top.add_child(em)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	top.add_child(tv)
	day_lbl = _caps("", 14, INK)
	tv.add_child(day_lbl)
	clock_lbl = _label("", 13, SOFT)
	tv.add_child(clock_lbl)
	weather_lbl = clock_lbl
	hud_xp = _thin_bar(ACCENT, 2)
	hud_xp.custom_minimum_size = Vector2(150, 2)
	hud_xp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(hud_xp)
	money_lbl = _label("", 22, MINT)
	money_lbl.add_theme_font_override("font", serif)
	v.add_child(money_lbl)
	status_tag = _caps("", 10, ACCENT_HI)
	v.add_child(status_tag)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp)

func _build_needs() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	v.custom_minimum_size = Vector2(130, 0)
	top_bar.add_child(v)
	mood_lbl = _caps("", 12, INK)
	mood_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(mood_lbl)
	for n in [["energy", "Energy", Color("e0a82e")], ["hunger", "Hunger", Color("c8643a")], ["fun", "Fun", Color("5a8fc4")]]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		var nl := _caps(n[1], 9, SOFT)
		nl.custom_minimum_size = Vector2(48, 0)
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		hb.add_child(nl)
		var pb := _thin_bar(n[2], 3)
		pb.max_value = 100
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(pb)
		v.add_child(hb)
		bars[n[0]] = pb
		bar_vals[n[0]] = nl

## Compact "in hand" readout (the item wheel replaces the old hotbar).
func _build_hotbar() -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ps := _frame(Color(0.02, 0.02, 0.025, 0.35), Color(0, 0, 0, 0), 0, 26, 6)
	ps.content_margin_left = 6
	ps.content_margin_right = 16
	p.add_theme_stylebox_override("panel", ps)
	bottom_center.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var ring := PanelContainer.new()
	ring.custom_minimum_size = Vector2(38, 38)
	ring.add_theme_stylebox_override("panel", _frame(Color(0, 0, 0, 0.4), ACCENT, 2, 19, 0))
	h.add_child(ring)
	hand_icon = TextureRect.new()
	hand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand_icon.custom_minimum_size = Vector2(22, 22)
	hand_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hand_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ring.add_child(hand_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	hand_name = _caps("", 13, INK, false)
	v.add_child(hand_name)
	hand_sub = _label("", 11, SOFT)
	v.add_child(hand_sub)
	hot = h

## Wheel slots: every tool, every unlocked seed and fertilizer (or the tractor implements).
func wheel_entries(driving: bool, tool: int, tractor: Node) -> Array:
	var list := []
	var cur := 0
	if driving:
		for k in G.IMP_ORDER:
			var own: bool = G.imps.get(k, false)
			if tractor.imp == k:
				cur = list.size()
			list.append({"id": "imp:" + k, "icon": k, "name": G.IMPLEMENTS[k]["name"], "sub": "Ready" if own else "Not owned yet", "ok": own, "count": -1})
		return [list, cur]
	list.append({"id": "tool:0", "icon": "hand", "name": "Hands", "sub": "Harvest · pet animals", "ok": true, "count": -1})
	list.append({"id": "tool:1", "icon": "hoe", "name": "Hoe", "sub": "Till the soil", "ok": true, "count": -1})
	for k in G.unlocked_crops():
		var sub := ("In season" if G.in_season(k) else "Out of season") + " · %d days" % int(G.CROPS[k]["days"])
		if tool == 2 and G.sel_seed == k:
			cur = list.size()
		list.append({"id": "seed:" + k, "icon": CROP_ICON.get(k, "leaf"), "name": "%s seeds" % SEED_NAME.get(k, G.CROPS[k]["name"]), "sub": sub, "ok": true, "count": int(G.seeds[k])})
	if tool == 3:
		cur = list.size()
	list.append({"id": "tool:3", "icon": "can", "name": "Watering can", "sub": "Water your crops", "ok": true, "count": -1})
	for k in G.unlocked_ferts():
		if tool == 4 and G.sel_fert == k:
			cur = list.size()
		var fi: Array = FERT_ICON[k]
		list.append({"id": "fert:" + k, "icon": fi[0], "tint": fi[1], "name": G.FERTS[k]["name"], "sub": "+%.1f growth · +%d crop" % [float(G.FERTS[k]["grow"]), int(G.FERTS[k]["bonus"])], "ok": true, "count": int(G.ferts[k])})
	if tool == 1:
		cur = 1
	return [list, cur]

func _hand_icon(name: String, tint: Color = INK) -> void:
	hand_icon.texture = load("res://icons/%s.png" % name)
	hand_icon.modulate = tint

func _build_prompt() -> void:
	prompt_panel = PanelContainer.new()
	prompt_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom_center.add_child(prompt_panel)
	bottom_center.move_child(prompt_panel, 0)
	var pst := _frame(Color(0.02, 0.02, 0.025, 0.78), FAINT, 1, 3, 16)
	pst.border_color = Color(1, 1, 1, 0.2)
	pst.border_width_left = 3
	pst.border_color = ACCENT
	pst.border_width_top = 0
	pst.border_width_right = 0
	pst.border_width_bottom = 0
	prompt_panel.add_theme_stylebox_override("panel", pst)
	prompt_lbl = _label("", 17, INK)
	prompt_panel.add_child(prompt_lbl)
	prompt_panel.visible = false

func _build_tractor() -> void:
	trac_panel = PanelContainer.new()
	bottom_left.add_child(trac_panel)
	var v := VBoxContainer.new()
	trac_panel.add_child(v)
	trac_panel.add_theme_stylebox_override("panel", _frame(Color(0.02, 0.02, 0.025, 0.35), Color(0, 0, 0, 0), 0, 6, 10))
	trac_panel.custom_minimum_size = Vector2(200, 0)
	trac_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	trac_lbl = _label("", 13, SOFT)
	v.add_child(trac_lbl)
	v.add_child(_caps("Fuel", 11, SOFT))
	fuel_bar = _thin_bar(Color("c8643a"), 4)
	v.add_child(fuel_bar)
	v.add_child(_caps("Hopper", 11, SOFT))
	hop_bar = _thin_bar(SUN, 4)
	v.add_child(hop_bar)
	trac_panel.visible = false

var saved_badge: Label

## Small "Saved" badge in the bottom-right corner that fades out.
func show_saved() -> void:
	if saved_badge == null:
		saved_badge = _caps("\u2713  Saved", 11, SOFT)
		saved_badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		saved_badge.offset_left = -120
		saved_badge.offset_top = -40
		saved_badge.offset_right = -20
		saved_badge.offset_bottom = -18
		saved_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		saved_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(saved_badge)
	saved_badge.modulate.a = 1.0
	var tw := saved_badge.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(saved_badge, "modulate:a", 0.0, 0.8)

func _build_toasts() -> void:
	toasts = VBoxContainer.new()
	toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	toasts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	toasts.offset_top = 16
	root.add_child(toasts)

func show_toast(msg: String) -> void:
	var p := PanelContainer.new()
	var ts := _frame(Color(0.02, 0.02, 0.025, 0.82), FAINT, 1, 3, 16)
	ts.border_color = ACCENT
	ts.border_width_left = 3
	ts.border_width_top = 0
	ts.border_width_right = 0
	ts.border_width_bottom = 0
	p.add_theme_stylebox_override("panel", ts)
	var l := _label(msg, 16, INK)
	p.add_child(l)
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toasts.add_child(p)
	while toasts.get_child_count() > 4:
		var old := toasts.get_child(0)
		toasts.remove_child(old)
		old.queue_free()
	var tw := p.create_tween()
	p.modulate.a = 0
	tw.tween_property(p, "modulate:a", 1.0, 0.2)
	tw.tween_interval(3.2)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

## Removes showing toasts whose text starts with prefix (a message that's no longer true).
func drop_toast(prefix: String) -> void:
	for p in toasts.get_children():
		var l := p.get_child(0) as Label
		if l and l.text.begins_with(prefix):
			toasts.remove_child(p)
			p.queue_free()

# ---------------- per-frame refresh ----------------
func update_hud(driving: bool, tool: int, tractor: Node) -> void:
	lay.visible = not title_scr.visible and not journal.visible
	crosshair.visible = lay.visible and not modal.visible and not wheel.visible and not driving
	var lv := G.level()
	hud_lv.text = str(lv)
	hud_xp.max_value = G.xp_for(lv + 1) - G.xp_for(lv)
	hud_xp.value = G.xp - G.xp_for(lv)
	status_tag.text = ("\u25c6 %d skill point%s  ·  %s" % [G.skill_points(), "" if G.skill_points() == 1 else "s", G.k("K")]) if G.skill_points() > 0 else ""
	status_tag.visible = G.skill_points() > 0
	day_lbl.text = "%s %d" % [G.season_name(), G.day_in_season()]
	var wn := {"sun": "Sunny", "cloud": "Overcast", "rain": "Rain", "snow": "Snow"}
	clock_lbl.text = "%s  ·  %s" % [G.clock_text(), wn.get(G.weather, "")]
	money_lbl.text = G.money_text()
	mood_lbl.text = G.mood_label()
	for k in ["energy", "hunger", "fun"]:
		var v: float = G.get(k)
		bars[k].value = v
	trac_panel.visible = driving
	if driving:
		var lw := "lowered" if tractor.lowered else "raised"
		trac_lbl.text = "Seed: %s (%d)" % [G.CROPS[G.sel_seed]["name"], int(G.seeds[G.sel_seed])]
		fuel_bar.value = G.fuel
		hop_bar.max_value = G.hop_cap
		hop_bar.value = G.hopper_total()
		_hand_icon(tractor.imp)
		hand_name.text = G.IMPLEMENTS[tractor.imp]["name"]
		hand_sub.text = "Implement · %s" % lw
	else:
		match tool:
			2:
				_hand_icon(CROP_ICON.get(G.sel_seed, "leaf"))
				hand_name.text = "%s seeds" % SEED_NAME.get(G.sel_seed, G.CROPS[G.sel_seed]["name"])
				hand_sub.text = "%d left%s" % [int(G.seeds[G.sel_seed]), "" if G.in_season(G.sel_seed) else " · out of season"]
			4:
				var fi: Array = FERT_ICON[G.sel_fert]
				_hand_icon(fi[0], fi[1])
				hand_name.text = G.fert_name()
				hand_sub.text = "%d bags" % int(G.ferts[G.sel_fert])
			_:
				_hand_icon(TOOL_ICONS[tool])
				hand_name.text = TOOL_NAMES[tool]
				hand_sub.text = ["Harvest · pet animals", "Till the soil", "", "Water your crops", ""][tool]
	hot.get_parent().visible = not wheel.visible

func set_prompt(text: String) -> void:
	prompt_panel.visible = text != "" and not modal.visible and not title_scr.visible and not wheel.visible
	prompt_lbl.text = text

# ---------------- modal ----------------
func _build_modal() -> void:
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(modal)
	modal.add_child(_vignette(0.92))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var p := PanelContainer.new()
	var ms := _frame(Color(0.025, 0.025, 0.03, 0.9), Color(1, 1, 1, 0.18), 1, 4, 28)
	ms.shadow_color = Color(0, 0, 0, 0.5)
	ms.shadow_size = 30
	p.add_theme_stylebox_override("panel", ms)
	p.custom_minimum_size = Vector2(760, 560)
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	modal_title = _caps("", 24, INK)
	modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(modal_title)
	var x := Button.new()
	close_btn = x
	x.text = "CLOSE   ESC"
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(close_modal)
	head.add_child(x)
	v.add_child(_hline(Color(1, 1, 1, 0.18)))
	tabs_box = HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", 10)
	v.add_child(tabs_box)
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	v.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	modal.visible = false

func is_open() -> bool:
	return modal.visible or title_scr.visible or journal.visible or wheel.visible

func open(kind: String, tab: String = "") -> void:
	cur_kind = kind
	cur_tab = tab
	_last_page = ""
	if kind == "mail":
		mail_open = -1
	modal.visible = true
	root.move_child(modal, -1)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()

func close_modal() -> void:
	modal.visible = false
	if title_scr.visible:
		apply_focus()
	if cur_kind == "report":
		report_lines = []
	cur_kind = ""

## Controller LB/RB: previous or next tab of the open menu.
func cycle_tab(d: int) -> void:
	if cur_tabs.size() < 2:
		return
	cur_tab = cur_tabs[(cur_tabs.find(cur_tab) + d + cur_tabs.size()) % cur_tabs.size()]
	refresh()

func _focusables(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c.is_queued_for_deletion() or (c is CanvasItem and not c.visible):
			continue
		if c is BaseButton or c is Slider:
			out.append(c)
		_focusables(c, out)

## Menus with a controller: buttons can take focus (the d-pad moves it, A presses),
## and something is always selected. With a mouse, buttons never hold focus.
## keep: index of the control to select (to stay on the same button after a rebuild).
func apply_focus(keep: int = -1) -> void:
	var where: Control = modal if modal.visible else (title_scr if title_scr.visible else null)
	if where == null:
		return
	var list := []
	_focusables(where, list)
	for c in list:
		# sliders too: with a controller, left/right on a focused slider changes it
		c.focus_mode = Control.FOCUS_ALL if G.pad else Control.FOCUS_NONE
	if not G.pad:
		var f := get_viewport().gui_get_focus_owner()
		if f:
			f.release_focus()
		return
	if list.is_empty():
		return
	var pick: Control = null
	if keep >= 0:
		pick = list[mini(keep, list.size() - 1)]
	else:
		# first usable button in the page itself, rather than Close or the tabs
		for c in list:
			if content.is_ancestor_of(c) or where == title_scr:
				if not (c is BaseButton and c.disabled):
					pick = c
					break
		if pick == null:
			pick = list[0]
	_grab.call_deferred(pick)
	_wire_neighbors(list)

## Deferred focus grab that tolerates the page having changed in the meantime
## (rebuilt, hidden, or switched back to mouse mode).
func _grab(c: Control) -> void:
	if is_instance_valid(c) and c.is_visible_in_tree() and c.focus_mode != Control.FOCUS_NONE:
		c.grab_focus()

## Explicit d-pad routes, because Godot's own guess skips right-aligned buttons
## (down from the autosave choices jumped past Save to Save & Quit). Controls on
## the same line are a row: left/right move along it, up/down go to the nearest
## control in the row above or below. Waits a frame so the layout is final.
func _wire_neighbors(list: Array) -> void:
	# wait for the page's layout to settle: buttons get their final places over a
	# frame or two, and rows worked out from half-placed buttons are wrong
	var items := []
	var last := []
	for tries in range(8):
		await get_tree().process_frame
		items = []
		for c in list:
			if is_instance_valid(c) and c.is_visible_in_tree():
				items.append(c)
		var now := items.map(func(c): return c.get_global_rect())
		if now == last and not now.any(func(r): return r.size == Vector2.ZERO):
			break
		last = now
	items.sort_custom(func(a, b): return a.get_global_rect().get_center().y < b.get_global_rect().get_center().y)
	var rows := []
	for c in items:
		var cy: float = c.get_global_rect().get_center().y
		if rows.is_empty() or absf(rows[-1][0].get_global_rect().get_center().y - cy) > 14.0:
			rows.append([c])
		else:
			rows[-1].append(c)
	for r in rows:
		r.sort_custom(func(a, b): return a.get_global_rect().position.x < b.get_global_rect().position.x)
	for ri in range(rows.size()):
		var row: Array = rows[ri]
		for ci in range(row.size()):
			var c: Control = row[ci]
			var cx := c.get_global_rect().get_center().x
			c.focus_neighbor_top = c.get_path_to(_nearest_x(rows[ri - 1], cx)) if ri > 0 else NodePath(".")
			c.focus_neighbor_bottom = c.get_path_to(_nearest_x(rows[ri + 1], cx)) if ri < rows.size() - 1 else NodePath(".")
			if not (c is Slider):
				c.focus_neighbor_left = c.get_path_to(row[ci - 1]) if ci > 0 else NodePath(".")
				c.focus_neighbor_right = c.get_path_to(row[ci + 1]) if ci < row.size() - 1 else NodePath(".")

func _nearest_x(row: Array, x: float) -> Control:
	var best: Control = row[0]
	var bd := INF
	for c in row:
		var r: Rect2 = c.get_global_rect()
		# 0 when x lies over the control, else the gap to its nearer edge
		var d := maxf(0.0, maxf(r.position.x - x, x - r.end.x))
		if d < bd:
			bd = d
			best = c
	return best

func _focus_index() -> int:
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not modal.visible:
		return -1
	var list := []
	_focusables(modal, list)
	return list.find(f)

func _tabs(list: Array) -> void:
	cur_tabs = list
	for c in tabs_box.get_children():
		c.queue_free()
	if cur_tab == "" and list.size() > 0:
		cur_tab = list[0]
	for t in list:
		var b := Button.new()
		b.text = String(t).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		var on: bool = t == cur_tab
		var s := _frame(Color(1, 1, 1, 0.07) if on else Color(0, 0, 0, 0), Color(1, 1, 1, 0.35) if on else Color(0, 0, 0, 0), 1, 15, 16)
		s.content_margin_top = 5
		s.content_margin_bottom = 5
		for st in ["normal", "pressed"]:
			b.add_theme_stylebox_override(st, s)
		var hs := s.duplicate()
		hs.border_color = Color(1, 1, 1, 0.25) if not on else Color(1, 1, 1, 0.35)
		b.add_theme_stylebox_override("hover", hs)
		b.add_theme_color_override("font_color", INK if on else SOFT)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		var tt: String = t
		b.pressed.connect(func():
			cur_tab = tt
			refresh())
		tabs_box.add_child(b)
	tabs_box.visible = list.size() > 0

func refresh() -> void:
	var keep := _focus_index()
	for c in content.get_children():
		c.queue_free()
	match cur_kind:
		"market":
			_market()
		"home":
			_home()
		"sty":
			_sty()
		"fold":
			_fold()
		"coop":
			_coop()
		"barn":
			_barn()
		"silo":
			_silo()
		"orders":
			_orders()
		"build":
			_workbench()
		"mail":
			_mail()
		"villager":
			_villager()
		"fair":
			_fair()
		"report":
			_report()
		"help":
			_help()
		"menu":
			_menu()
	if not modal.visible:
		return
	# Same page: stay on the same button. New page or tab: start at the top.
	var page := cur_kind + "/" + cur_tab
	if page != _last_page:
		keep = -1
	_last_page = page
	apply_focus(keep)

var _last_page := ""

func _text(t: String, size: int = 16, col: Color = SOFT) -> Label:
	var l := _label(t, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(640, 0)
	content.add_child(l)
	return l

func _heading(t: String) -> void:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	content.add_child(gap)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := _caps(t, 14, ACCENT_HI)
	h.add_child(l)
	var ln := _hline(Color(1, 1, 1, 0.12))
	ln.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ln)
	content.add_child(h)

func _row(title: String, sub: String, buttons: Array, right: String = "") -> void:
	var pc := PanelContainer.new()
	var rs := _frame(Color(1, 1, 1, 0.025), Color(1, 1, 1, 0.08), 0, 3, 14)
	rs.border_width_bottom = 1
	pc.add_theme_stylebox_override("panel", rs)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	pc.add_child(hb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var tl := _label(title, 17, INK)
	tl.add_theme_font_override("font", serif)
	vb.add_child(tl)
	if sub != "":
		var s := _label(sub, 14, SOFT)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(s)
	if right != "":
		var r := _label(right, 17, MINT)
		r.add_theme_font_override("font", serif)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(r)
	for b in buttons:
		var bt := Button.new()
		bt.text = String(b[0]).to_upper()
		bt.disabled = not b[2]
		bt.focus_mode = Control.FOCUS_NONE
		bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if b.size() > 3 and b[3]:
			# the current choice in a settings row: shown lit up, not greyed out
			bt.disabled = false
			var on := _frame(Color(ACCENT, 0.45), ACCENT_HI, 1, 20, 18)
			on.content_margin_top = 7
			on.content_margin_bottom = 7
			for st in ["normal", "hover", "pressed"]:
				bt.add_theme_stylebox_override(st, on)
		var cb: Callable = b[1]
		bt.pressed.connect(func():
			cb.call()
			refresh())
		hb.add_child(bt)
	content.add_child(pc)

# ---------------- menus ----------------
func _market() -> void:
	modal_title.text = "Rosa's Market Stand"
	_tabs(["Sell", "Buy", "Machines & land", "Rosa"])
	match cur_tab:
		"Sell":
			_text("Prices change every morning. Arrows show today's change. Happy farmers (Joyful mood) and good friends of Rosa get better prices.")
			var any := false
			for k in G.ITEM_ORDER:
				var n := int(G.inv[k])
				var tr := G.trend(k)
				var arrow := "  ▲" if tr > 0 else ("  ▼" if tr < 0 else "")
				var kk: String = k
				_row(G.ITEMS[k]["name"], "You have %d  ·  %s each%s" % [n, G.money_text(G.price(k)) if G.price(k) >= 10 else "$%.2f" % G.price(k), arrow],
					[["Sell 10", func(): G.sell(kk, 10), n > 0], ["Sell all", func(): G.sell(kk, 99999), n > 0]])
				if G.sellable(k) > 0:
					any = true
			var keep := G.order_reserve()
			var kept := []
			for k in G.ITEM_ORDER:
				var kn := mini(int(G.inv[k]), int(keep.get(k, 0)))
				if kn > 0:
					kept.append("%d %s" % [kn, String(G.ITEMS[k]["name"]).to_lower()])
			var sub := "Sell all produce in storage at today's prices."
			if not kept.is_empty():
				sub = "Sells everything except what your board orders need (keeps %s)." % ", ".join(kept)
			_row("Sell everything", sub, [["Sell everything", func(): G.sell_everything(), any]])
			if G.wood > 0:
				_row("Firewood", "You have %d lumber  ·  %s a bundle. Keep what you need for building!" % [G.wood, G.money_text(G.chop_cfg("firewood_price"))],
					[["Sell 10", func(): G.sell_wood(10), true], ["Sell all", func(): G.sell_wood(99999), true]])
		"Buy":
			_heading("Seeds")
			for k in G.CROP_ORDER:
				var kk: String = k
				var cd: Dictionary = G.CROPS[k]
				if not G.crop_unlocked(k):
					_row("%s seeds  ·  locked" % cd["name"], "Learn “%s” in the Seeds & Soil skill tree (press %s) to unlock." % [G.SKILLS[cd["skill"]]["name"], G.k("K")], [["Locked", func(): pass, false]])
					continue
				var ss := []
				for s in cd["seasons"]:
					ss.append(G.SEASONS[s])
				var note := "Grows in %d days (twice as long if not watered)  ·  %s  ·  You have %d" % [int(cd["days"]), " / ".join(ss), int(G.seeds[k])]
				if not G.in_season(k):
					note += "  ·  out of season"
				_row("%s seeds  ·  $%.2f each" % [cd["name"], G.seed_price(k)], note,
					[["+10", func(): G.buy_seeds(kk, 10), true], ["+50", func(): G.buy_seeds(kk, 50), true]])
			_heading("Supplies")
			for fk in G.FERT_ORDER:
				var fkk: String = fk
				var fd: Dictionary = G.FERTS[fk]
				if not G.fert_unlocked(fk):
					_row("%s  ·  locked" % fd["name"], "Learn “%s” in the Seeds & Soil skill tree (press %s) to unlock." % [G.SKILLS[fd["skill"]]["name"], G.k("K")], [["Locked", func(): pass, false]])
					continue
				_row("%s  ·  $%d a bag" % [fd["name"], int(fd["price"])], "%s You have %d. Use with tool 5; %s switches type." % [fd["desc"], int(G.ferts[fk]), G.k("Q")],
					[["+10", func(): G.buy_fert(10, fkk), true], ["+50", func(): G.buy_fert(50, fkk), true]])
			_row("Animal feed  ·  $%d a scoop" % int(G.econ("feed_price")), "Hens eat 1 a day, cows eat 2. Without feed they eat stored wheat or corn. You have %d." % G.feed,
				[["+10", func(): G.buy_feed(10), true], ["+50", func(): G.buy_feed(50), true]])
			_heading("Animals")
			var am := G.ANIMALS
			_row("Hen  ·  $%d" % am["hen"]["price"], "Lays an egg every morning when fed. You have %d of %d." % [G.chickens, am["hen"]["max"]], [["Buy hen", func(): G.buy_chicken(), G.chickens < int(am["hen"]["max"])]])
			_row("Dairy cow  ·  $%d" % am["cow"]["price"], "Gives a bottle of milk every morning when fed. You have %d of %d." % [G.cows, am["cow"]["max"]], [["Buy cow", func(): G.buy_cow(), G.cows < int(am["cow"]["max"])]])
			_row("Pig  ·  $%d" % am["pig"]["price"], "Roots around for truffles overnight when fed (feed, potatoes, carrots or pumpkins). You have %d of %d." % [G.pigs, am["pig"]["max"]], [["Buy pig", func(): G.buy_pig(), G.pigs < int(am["pig"]["max"])]])
			_row("Sheep  ·  $%d" % am["sheep"]["price"], "Grazes for free outside winter and grows a fleece about every three days. You have %d of %d." % [G.sheep, am["sheep"]["max"]], [["Buy sheep", func(): G.buy_sheep(), G.sheep < int(am["sheep"]["max"])]])
		"Machines & land":
			_heading("Implements")
			for k in G.IMP_ORDER:
				var kk: String = k
				var d: Dictionary = G.IMPLEMENTS[k]
				var own: bool = G.imps.get(k, false)
				_row(d["name"], d["desc"], [["Owned" if own else "Buy  " + G.money_text(float(d["price"])), func(): G.buy_imp(kk), not own]])
			var hu: Dictionary = G.econ("hopper_upgrade")
			_row("Bigger hopper  ·  %s" % G.money_text(float(hu["price"])), "Adds %d capacity to the tractor hopper. Now %d." % [hu["adds"], G.hop_cap], [["Upgrade", func(): G.buy_hopper(), G.hop_cap < int(hu["max"])]])
			_heading("Land")
			for f in G.FIELDS:
				if int(f["price"]) == 0:
					continue
				var id: String = f["id"]
				var own: bool = G.owned.get(id, false)
				_row("%s  ·  %d plots" % [f["name"], int(f["cw"]) * int(f["ch"])], "Owned" if own else "Look for the For Sale sign on the farm.",
					[["Owned" if own else "Buy  " + G.money_text(float(f["price"])), func(): G.buy_field(id), not own]])
		"Rosa":
			_heading("Rosa  ·  %s  (%d / 100)" % [G.friend_label(), G.friend])
			_text("Rosa runs the stand and knows everyone in the valley. Chat once a day to become friends. Friends get cheaper seeds, better prices and the odd gift.")
			if rosa_line != "":
				_text("“%s”" % rosa_line, 18, INK)
			_row("Have a chat", "Takes 15 minutes. Fun +6.", [["Chat", func(): rosa_line = G.talk_rosa(), true]])
			_heading("Orders")
			_text("Rosa pins orders from around the valley on the board beside the stand: %d up right now. Your reputation: %s." % [G.orders.size(), G.rep_name()])

## The workbench in the woodshed: build things for the farm with lumber from the woodlot.
func _workbench() -> void:
	modal_title.text = "Workbench"
	_tabs([])
	_heading("Lumber  ·  %d" % G.wood)
	var grown := G.trees.filter(func(t): return float(t) >= 1.0).size()
	_text("Chop trees in the woodlot, southwest past the fields: %d swings each with your axe. Stumps sprout again and grow back in about %d days. %d of %d trees are grown right now." % [int(G.chop_cfg("swings")), int(G.chop_cfg("regrow_days")), grown, G.trees.size()])
	_heading("Build")
	for pr in G.PROJECTS:
		var id: String = pr["id"]
		var done: bool = G.built.get(id, false)
		var cost := "%d lumber" % int(pr["wood"])
		if float(pr["price"]) > 0:
			cost += " + " + G.money_text(float(pr["price"]))
		_row(pr["name"], pr["desc"], [["Built" if done else "Build", func(): G.build(id), G.can_build(id)]], "Done" if done else cost)

## The order board beside Rosa's stand: requests from around the valley.
func _orders() -> void:
	modal_title.text = "Order Board"
	_tabs([])
	var nxt := G.rep_next()
	_heading("Your reputation  ·  %s" % G.rep_name())
	if nxt > 0:
		_text("%d / %d to the next standing. Each delivery helps; orders with two goods count extra. Every standing raises your sale prices%s." % [G.reputation, nxt, ", and the third one opens a fourth order slot" if G.rep_tier() < 2 else ""])
	else:
		_text("Everyone in the valley knows your name. (%d)" % G.reputation)
	if G.orders.is_empty():
		_heading("No orders right now")
		_text("New orders go up in the morning. Grow, fish and raise animals, and the valley will come asking.")
		return
	for i in range(G.orders.size()):
		var o: Dictionary = G.orders[i]
		var c: Dictionary = G.CUSTOMERS.get(o["who"], {"name": o["who"], "from": ""})
		var days := int(o["due"]) - G.day
		_heading("%s  ·  %s" % [c["name"], c["from"]])
		if String(o.get("note", "")) != "":
			_text("“%s”" % o["note"], 16, INK)
		var have := []
		for it in o["items"]:
			have.append("%d of %d %s" % [mini(int(G.inv.get(it, 0)), int(o["items"][it])), int(o["items"][it]), String(G.ITEMS[it]["name"]).to_lower()])
		var due := "Due today" if days <= 0 else ("Due tomorrow" if days == 1 else "Due in %d days" % days)
		var idx := i
		_row(G.order_text(o), "%s  ·  You have %s" % [due, ", ".join(have)],
			[["Deliver", func(): G.deliver_order(idx), G.can_deliver(o)]], G.money_text(float(o["reward"])))

var mail_open := -1
var villager_id := ""

## The seasonal fair's judging table: what your basket would win, and the ribbons so far.
func _fair() -> void:
	var f := G.fair()
	modal_title.text = String(f["name"])
	_tabs([])
	_text(String(f["desc"]), 16, INK)
	var basket := G.fair_basket()
	var tier := G.fair_tier(basket.size())
	var names := basket.map(func(k): return String(G.ITEMS[k]["name"]).to_lower())
	_heading("Your basket  ·  %d kinds" % basket.size())
	_text(("One of each: " + ", ".join(names) + ".") if not basket.is_empty() else "Your storage is empty. Grow, fish, forage and raise animals, then bring one of everything.")
	for t in G.FAIRS["tiers"]:
		var won: bool = not tier.is_empty() and t["name"] == tier["name"]
		_row("%s ribbon" % t["name"], "%d or more kinds of goods%s" % [int(t["kinds"]), "  ·  your basket wins this" if won else ""], [], G.money_text(float(t["prize"])))
	var why := ""
	if not G.fair_open():
		why = "The judges are at their table from %s to %s." % [G.clock_text(float(G.FAIRS["open"]) * 60.0), G.clock_text(float(G.FAIRS["close"]) * 60.0)]
	elif G.fair_entered == G.day:
		why = "Your basket has been judged. Enjoy the fair!"
	elif tier.is_empty():
		why = "Bring at least %d different goods." % int(G.FAIRS["tiers"][0]["kinds"])
	else:
		why = "Hands over one of each good. Fun +%d." % int(G.FAIRS.get("fun", 10))
	_row("Enter your basket", why, [["Enter", func(): G.enter_fair(), G.fair_open() and G.fair_entered != G.day and not tier.is_empty()]])
	var rib: Array = G.stats.get("ribbons", [])
	if not rib.is_empty():
		_heading("Your ribbons")
		for r in rib:
			_text(String(r))

## Talking to a villager: a chat once a day, and a gift of something they love.
func _villager() -> void:
	var c: Dictionary = G.CUSTOMERS.get(villager_id, {})
	if c.is_empty():
		return
	modal_title.text = String(c["name"])
	_tabs([])
	var pts := int(G.vfriend.get(villager_id, 0))
	_heading("%s  ·  %s" % [c.get("from", ""), G.friend_name(villager_id)])
	_text("Friendship %d / 100. A chat each day and a gift they love bring you closer, and good friends write to you." % pts)
	var chatted_today := int(G.chatted.get(villager_id, 0)) == G.day
	_row("Have a chat", "Takes 10 minutes. Fun +5, friendship +%d." % G.FRIEND_CHAT if not chatted_today else "You've already caught up today.",
		[["Chat", func(): G.chat_villager(villager_id), not chatted_today]])
	_heading("Give a gift")
	var likes: Array = c.get("likes", [])
	var names := likes.map(func(it): return String(G.ITEMS[it]["name"]).to_lower())
	var opts := G.gift_options(villager_id)
	if not G.can_gift(villager_id):
		_text("You've given %s a gift today. Come back tomorrow." % c["name"])
		return
	if opts.is_empty():
		_text("%s loves %s. Bring one along next time." % [c["name"], ", ".join(names)])
		return
	for it in opts:
		var item: String = it
		_row("Give %s" % String(G.ITEMS[item]["name"]).to_lower(), "You have %d. Friendship +%d, Fun +3." % [int(G.inv[item]), G.FRIEND_GIFT],
			[["Give", func(): G.give_gift(villager_id, item), true]])

## The farmhouse mailbox: the open letter on top, then every letter, newest first.
func _mail() -> void:
	modal_title.text = "Mailbox"
	_tabs([])
	if G.mail.is_empty():
		_heading("No letters yet")
		_text("Neighbours write now and then: when a season turns, after you fill their orders, or just to say hello. Check back in the morning.")
		return
	if mail_open < 0 or mail_open >= G.mail.size():
		mail_open = G.mail.size() - 1
		for i in range(G.mail.size() - 1, -1, -1):
			if not G.mail[i]["read"]:
				mail_open = i
				break
	if not G.mail[mail_open]["read"]:
		G.read_letter(mail_open)
	var l: Dictionary = G.mail[mail_open]
	_heading("%s  ·  from %s" % [l["title"], G.letter_from(l)])
	_text(l["body"], 16, INK)
	var gt := G.gift_text(l["gift"])
	if gt != "":
		_text("Enclosed: %s" % gt, 14, ACCENT_HI)
	_heading("Letters  ·  %d" % G.mail.size())
	for i in range(G.mail.size() - 1, -1, -1):
		var li: Dictionary = G.mail[i]
		var idx := i
		var tag := "New  ·  " if not li["read"] else ""
		_row(li["title"], "%sFrom %s  ·  day %d" % [tag, G.letter_from(li), int(li["day"])],
			[["Open" if i != mail_open else "Reading", func(): mail_open = idx; G.read_letter(idx), i != mail_open]])

func _home() -> void:
	modal_title.text = "Home Sweet Home"
	_tabs(["Rest", "Kitchen", "Decorate", "Journal"])
	match cur_tab:
		"Rest":
			var can_sleep := G.time >= 18 * 60 or G.energy < 30
			_row("Sleep until morning", "Restores Energy. Crops grow and animals produce overnight. The game saves." if can_sleep else "It's too early to sleep. Try a nap, or come back after 6pm.",
				[["Sleep", func(): main.sleep(), can_sleep]])
			_row("Take a nap", "2 hours. Energy +28.", [["Nap", func(): G.nap(), true]])
			_row("Read a book by the window", "1 hour. Fun +25.", [["Read", func(): G.read_book(), true]])
			_row("Save the game", "The game also saves every morning, when you quit, and every few minutes (%s, Game)." % G.k("Esc"), [["Save", func(): main.save_now(), true]])
		"Kitchen":
			_text("Home cooking from your own produce restores the most Hunger.")
			_row("Pantry snack", "Bread and jam. Free once a day. Hunger +22.", [["Eat", func(): G.pantry_snack(), G.pantry_day != G.day]])
			for r in G.RECIPES:
				var rr: Dictionary = r
				var need := ""
				if r.has("cost"):
					need = "Costs $%d" % int(r["cost"])
				else:
					var bits := []
					for k in r["need"]:
						bits.append("%d %s" % [int(r["need"][k]), "fish" if k == "fish" else G.ITEMS[k]["name"].to_lower()])
					need = "Needs " + ", ".join(bits)
				_row(r["name"], "%s  ·  Hunger +%d, Fun +%d" % [need, int(r["hunger"]), int(r["fun"])], [["Cook" if not r.has("cost") else "Order", func(): G.cook(rr), G.can_cook(rr)]])
		"Decorate":
			_text("Each decoration makes home cozier: Fun drains slower and you wake up happier. Comfort level: %d." % G.comfort())
			for d in G.DECOR:
				var id: String = d["id"]
				var pr := int(d["price"])
				var own: bool = G.decor.get(id, false)
				_row(d["name"], d["desc"], [["Placed" if own else "Buy  $%d" % pr, func(): G.buy_decor(id, pr), not own]])
			_heading("Paint the house  ·  $%d" % int(G.econ("paint_price")))
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 8)
			for p in G.PAINTS:
				var b := Button.new()
				b.text = p[0]
				b.focus_mode = Control.FOCUS_NONE
				var col := Color(p[1])
				var s := _frame(col, Color.WHITE if G.paint == p[1] else Color(1, 1, 1, 0.3), 3 if G.paint == p[1] else 1, 20, 16)
				b.add_theme_stylebox_override("normal", s)
				b.add_theme_stylebox_override("hover", _frame(col.lightened(0.1), ACCENT_HI, 2, 20, 16))
				b.add_theme_stylebox_override("pressed", s)
				var txt := Color.WHITE if col.get_luminance() < 0.5 else Color("1a1714")
				b.add_theme_color_override("font_color", txt)
				b.add_theme_color_override("font_hover_color", txt)
				var hex: String = p[1]
				b.pressed.connect(func():
					G.set_paint(hex)
					refresh())
				hb.add_child(b)
			content.add_child(hb)
		"Journal":
			_heading("Year %d  ·  %s, day %d" % [G.year(), G.season_name(), G.day_in_season()])
			_text("Total earned: %s\nCrops harvested: %d\nFish caught: %d\nHens: %d  ·  Cows: %d\nFriendship with Rosa: %s\nHome comfort: %d" % [G.money_text(float(G.stats["earned"])), int(G.stats["harvested"]), int(G.stats["fish"]), G.chickens, G.cows, G.friend_label(), G.comfort()], 17, INK)
			_heading("Storage")
			var bits := []
			for k in G.ITEM_ORDER:
				if int(G.inv[k]) > 0:
					bits.append("%s %d" % [G.ITEMS[k]["name"], int(G.inv[k])])
			_text(", ".join(bits) if bits.size() > 0 else "Empty")
			_heading("Seeds")
			var sb := []
			for k in G.unlocked_crops():
				sb.append("%s %d" % [G.CROPS[k]["name"], int(G.seeds[k])])
			var fb := []
			for k in G.unlocked_ferts():
				fb.append("%s %d" % [G.FERTS[k]["name"], int(G.ferts[k])])
			_text(", ".join(sb) + "\n" + ", ".join(fb) + "  ·  Feed %d" % G.feed)

func _coop() -> void:
	modal_title.text = "Chicken Coop"
	_tabs([])
	_text("%d hens live here. Each lays an egg every morning if fed (1 feed or 1 wheat each)." % G.chickens)
	_row("Collect eggs", "%d eggs waiting in the nests." % G.eggs_wait, [["Collect", func(): G.collect_eggs(), G.eggs_wait > 0]])
	_row("Spend time with the hens", "Once a day. Fun +8.", [["Cuddle", func(): G.pet_hens(), G.chickens > 0 and G.hens_day != G.day]])
	_row("Feed bin", "%d scoops of feed  ·  %d wheat in storage" % [G.feed, int(G.inv["wheat"])], [])

func _barn() -> void:
	modal_title.text = "Dairy Barn"
	_tabs([])
	if G.cows == 0:
		_text("The barn is empty. Buy dairy cows at Rosa's stand. Each gives a bottle of milk every morning when fed.")
	else:
		_text("%d cows live here. Each eats 2 feed or 2 corn a day and gives a bottle of milk." % G.cows)
	_row("Collect milk", "%d bottles waiting." % G.milk_wait, [["Collect", func(): G.collect_milk(), G.milk_wait > 0]])
	_row("Brush the cows", "Once a day. Fun +10.", [["Brush", func(): G.brush_cows(), G.cows > 0 and G.cows_day != G.day]])
	_row("Feed bin", "%d scoops of feed  ·  %d corn in storage" % [G.feed, int(G.inv["corn"])], [])

func _sty() -> void:
	modal_title.text = "Pig Sty"
	_tabs([])
	if G.pigs == 0:
		_text("The sty is empty. Buy pigs at Rosa's stand. Fed pigs sniff out valuable truffles overnight.")
	else:
		_text("%d pigs live here. Each eats 2 feed a day, or 2 potatoes, carrots or pumpkins from storage, and may dig up a truffle." % G.pigs)
	_row("Collect truffles", "%d truffles waiting  ·  $%.0f each today" % [G.truffle_wait, G.price("truffle")], [["Collect", func(): G.collect_truffles(), G.truffle_wait > 0]])
	_row("Scratch the pigs", "Once a day. Fun +10.", [["Scratch", func(): G.scratch_pigs(), G.pigs > 0 and G.pigs_day != G.day]])
	_row("Feed bin", "%d scoops of feed  ·  %d potatoes  ·  %d carrots  ·  %d pumpkins" % [G.feed, int(G.inv["potato"]), int(G.inv["carrot"]), int(G.inv["pumpkin"])], [])

func _fold() -> void:
	modal_title.text = "Sheep Meadow"
	_tabs([])
	if G.sheep == 0:
		_text("The meadow is empty. Buy sheep at Rosa's stand. They graze for free and grow wool you can shear and sell.")
	else:
		_text("%d sheep graze here for free from spring to autumn. In winter each needs 1 feed or 1 wheat a day." % G.sheep)
	var n := G.wool_ready()
	var pct := int(fmod(G.wool_grow, 1.0) * 100)
	_row("Shear the sheep", ("%d bags of wool ready" % n) if n > 0 else ("Next fleece %d%% grown" % pct), [["Shear", func(): G.shear_sheep(), n > 0]])
	_row("Visit the flock", "Once a day. Fun +8.", [["Pet", func(): G.pet_sheep(), G.sheep > 0 and G.sheep_day != G.day]])

func _silo() -> void:
	modal_title.text = "Grain Silo & Storage"
	_tabs([])
	_text("Drive the tractor next to the silo to unload the hopper automatically. Everything you harvest by hand goes straight to storage.")
	for k in G.ITEM_ORDER:
		_row(G.ITEMS[k]["name"], "", [], str(int(G.inv[k])))

func _report() -> void:
	modal_title.text = "Good morning!"
	_tabs([])
	_heading("%s, day %d  ·  Year %d" % [G.season_name(), G.day_in_season(), G.year()])
	for l in report_lines:
		_text("•  " + l, 17, INK)
	_row("Start the day", "", [["Let's go", func(): close_modal(), true]])

func _help() -> void:
	modal_title.text = "How to play"
	_tabs([])
	_help_body()

const PAD_HELP := "Left stick: walk or drive  ·  Click the left stick: jog  ·  Right stick: look around (click it to see your farmer)\nX: interact, get in or out of the tractor\nA: use tool on the plot you look at  ·  In the tractor: raise or lower the implement\nHold LT: item wheel. Point with a stick and let go (in the tractor: implements)\nLB / RB: previous or next tool  ·  Y: next seed or fertilizer  ·  Select: skills  ·  Start: settings, save and this help"

func _help_body() -> void:
	_text("Grow crops, raise animals and look after yourself and your home. Keep Energy, Hunger and Fun up and you'll be Joyful, which gets you better prices.", 17, INK)
	_heading("Controls")
	_text(PAD_HELP if G.pad else "WASD or arrow keys: walk or drive  ·  Mouse: look around  ·  V: first or third person\nE or right click: interact, get in or out of the tractor\nSpace or left click: use tool on the plot you look at  ·  Mouse wheel: previous or next tool  ·  In the tractor: raise or lower the implement\nHold Tab: item wheel. Point at a tool, seed or fertilizer and let go (in the tractor: implements)\n1 to 5: quick-pick a tool  ·  Q: next seed or fertilizer  ·  K: skills  ·  Shift: jog  ·  H: this help  ·  F5: save  ·  Esc: settings or close menus", 16, INK)
	_heading("Farming")
	_text("1. Plow or hoe the meadow into soil.\n2. Sow seeds that are in season.\n3. Water (or let it rain). Watered crops grow twice as fast.\n4. Harvest when golden: by hand, or with the harvester header. Unload the hopper next to the silo.\n5. Sell at Rosa's stand. Refuel at the red pump by the silo.\nWinter frost kills crops outdoors (not in a greenhouse). Use winter to chop wood, build, fish and care for your animals.", 16, INK)
	_heading("Life")
	_text("Your house: sleep, nap, cook, read, decorate and paint. The coop and barn: collect eggs and milk. The pig sty: truffles. The sheep meadow: shear wool. The pond: fish. Biscuit the dog loves a pet. If you stay up past 2am, you'll pass out.", 16, INK)
	_heading("Woodcutting and building")
	_text("Fell grown trees in the woodlot southwest of the fields: look at one and press %s a few times. Bring the lumber to the workbench in the woodshed east of the house to build a picnic table, compost bin, beehives, a wood stove and a greenhouse that grows any crop all year." % G.k("E"), 16, INK)

# ---------------- settings menu (Esc) ----------------
func _menu() -> void:
	modal_title.text = "Settings"
	_tabs(["Controls", "Graphics", "Audio", "Game", "How to play"])
	match cur_tab:
		"How to play":
			_help_body()
		"Game":
			_menu_game()
		"Controls":
			_menu_controls()
		"Graphics":
			_menu_graphics()
		"Audio":
			_menu_audio()
	if main.started and not title_scr.visible:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 10)
		content.add_child(gap)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 10)
		var sv := Button.new()
		sv.text = "SAVE"
		sv.focus_mode = Control.FOCUS_NONE
		sv.pressed.connect(func():
			main.save_now()
			refresh())
		if cur_tab != "Game":
			hb.add_child(sv)
		var res := Button.new()
		res.text = "RESUME"
		res.focus_mode = Control.FOCUS_NONE
		res.pressed.connect(close_modal)
		hb.add_child(res)
		var sq := Button.new()
		sq.text = "SAVE & QUIT"
		sq.focus_mode = Control.FOCUS_NONE
		sq.pressed.connect(func():
			if main.save_now("auto"):
				get_tree().quit())
		hb.add_child(sq)
		content.add_child(hb)

const PAD_CONTROLS := [
	["On foot", [["Left stick", "Walk  (click it to jog)"], ["Right stick", "Look around  (click it to switch first / third person)"],
		["X", "Interact, talk, get in the tractor"], ["A", "Use what's in your hand on the plot you look at"],
		["Hold LT", "Item wheel: point with a stick, let go"], ["LB / RB", "Previous / next tool"], ["Y", "Next seed or fertilizer"]]],
	["Tractor", [["Left stick", "Drive"], ["A", "Raise or lower the implement"], ["Hold LT", "Pick an implement"], ["LB / RB", "Previous / next implement"], ["Y", "Next seed"], ["X", "Get out"]]],
	["Menus", [["Select", "Skills journal"], ["Start", "This menu"], ["D-pad / left stick", "Move between buttons"], ["A", "Press"], ["B", "Back / close"], ["LB / RB", "Switch tab"]]],
]

func _menu_controls() -> void:
	if G.pad:
		_controls_grid(PAD_CONTROLS)
		_text("Using a keyboard and mouse? Press any key to see the keyboard controls.", 14, SOFT)
		return
	_text("Using a controller? Press any button to see the controller layout.", 14, SOFT)
	var groups := [
		["On foot", [["W A S D", "Walk"], ["Shift", "Jog"], ["Mouse", "Look around"], ["V", "First / third person view"], ["Mouse wheel", "Previous / next tool"],
			["E / right click", "Interact, talk, get in the tractor"], ["Space / left click", "Use what's in your hand"],
			["Hold Tab", "Item wheel: point and let go"], ["1 - 5", "Quick-pick a tool"], ["Q", "Next seed or fertilizer"]]],
		["Tractor", [["W A S D", "Drive"], ["Space", "Raise or lower the implement"], ["Hold Tab", "Pick an implement"], ["Q", "Next seed"], ["E", "Get out"]]],
		["Menus", [["K", "Skills journal"], ["H", "How to play"], ["F5", "Save now"], ["Esc", "This menu / close menus"]]],
	]
	_controls_grid(groups)

func _controls_grid(groups: Array) -> void:
	for g in groups:
		_heading(g[0])
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 22)
		grid.add_theme_constant_override("v_separation", 7)
		for kv in g[1]:
			var p := PanelContainer.new()
			var st := _frame(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.3), 1, 4, 8)
			st.content_margin_top = 1
			st.content_margin_bottom = 1
			p.add_theme_stylebox_override("panel", st)
			p.size_flags_horizontal = Control.SIZE_SHRINK_END
			p.add_child(_label(kv[0], 13, INK))
			grid.add_child(p)
			grid.add_child(_label(kv[1], 15, SOFT))
		content.add_child(grid)

func _set_gfx(i: int) -> void:
	G.gfx = i
	G.save_settings()
	main.apply_gfx()

func _set_display(fs: int, vs: int) -> void:
	if fs >= 0:
		G.fullscreen = fs == 1
	if vs >= 0:
		G.vsync = vs == 1
	G.save_settings()
	main.apply_display()

func _menu_graphics() -> void:
	var desc := ["Fastest. Fewer grass tufts, basic shadows.", "Balanced for older PCs.", "Soft shadows, reflections, light shafts, depth of field.", "Everything on: densest grass, sharpest long shadows."]
	var qb := []
	for i in range(4):
		qb.append([G.GFX_NAMES[i], _set_gfx.bind(i), true, G.gfx == i])
	_row("Quality", desc[G.gfx], qb)
	_row("Display", "Fullscreen fills your monitor.", [["Windowed", _set_display.bind(0, -1), true, not G.fullscreen], ["Fullscreen", _set_display.bind(1, -1), true, G.fullscreen]])
	_row("V-Sync", "Stops screen tearing. Turn off for the highest frame rate.", [["On", _set_display.bind(-1, 1), true, G.vsync], ["Off", _set_display.bind(-1, 0), true, not G.vsync]])

func _set_view(third: bool) -> void:
	main.set_third_person(third)

func _set_autosave(m: int) -> void:
	G.autosave_min = m
	G.save_settings()

func _menu_game() -> void:
	_row("View on foot", "See through your farmer's eyes, or follow along behind them. Switch any time with %s." % ("a click of the right stick" if G.pad else "V"), [["First person", _set_view.bind(false), true, not G.third_person], ["Third person", _set_view.bind(true), true, G.third_person]])
	var opts := []
	for m in [0, 2, 5, 10]:
		opts.append(["Off" if m == 0 else "%d min" % m, _set_autosave.bind(m), true, G.autosave_min == m])
	_row("Autosave", "Saves quietly in the background while you play. The game also saves every morning and when you quit.", opts)
	var when := ("Last saved at %s." % G.last_saved) if G.last_saved != "" else "Not saved yet this session."
	_row("Save now", when + "  Shortcut: F5.", [["Save", func(): main.save_now(), main.started and not title_scr.visible]])

func _menu_audio() -> void:
	for a in [["Master", "vol_master", "Everything"], ["Ambience", "vol_amb", "Wind, rain, birds and crickets"], ["Effects", "vol_sfx", "Tractor engine, menus and pickups"]]:
		var pc := PanelContainer.new()
		var rs := _frame(Color(1, 1, 1, 0.025), Color(1, 1, 1, 0.08), 0, 3, 14)
		rs.border_width_bottom = 1
		pc.add_theme_stylebox_override("panel", rs)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 16)
		pc.add_child(hb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", -2)
		vb.custom_minimum_size = Vector2(260, 0)
		hb.add_child(vb)
		var tl := _label(a[0], 17, INK)
		tl.add_theme_font_override("font", serif)
		vb.add_child(tl)
		vb.add_child(_label(a[2], 14, SOFT))
		var sl := HSlider.new()
		sl.min_value = 0
		sl.max_value = 100
		sl.step = 5
		sl.value = G.get(a[1])
		sl.focus_mode = Control.FOCUS_NONE
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var track := _frame(Color(1, 1, 1, 0.14), Color(0, 0, 0, 0), 0, 3, 0)
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		sl.add_theme_stylebox_override("slider", track)
		var fill := _frame(ACCENT, Color(0, 0, 0, 0), 0, 3, 0)
		fill.content_margin_top = 3
		fill.content_margin_bottom = 3
		sl.add_theme_stylebox_override("grabber_area", fill)
		sl.add_theme_stylebox_override("grabber_area_highlight", fill)
		hb.add_child(sl)
		var val := _label("%d%%" % int(sl.value), 15, MINT)
		val.custom_minimum_size = Vector2(52, 0)
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(val)
		var key: String = a[1]
		sl.value_changed.connect(func(v: float):
			G.set(key, int(v))
			val.text = "%d%%" % int(v)
			main.sfx.apply_volumes()
			G.save_settings())
		content.add_child(pc)

# ---------------- title ----------------
func _build_title() -> void:
	title_scr = Control.new()
	title_scr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(title_scr)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.04, 0.05, 0.07, 0.8))
	gr.set_color(1, Color(0.04, 0.05, 0.07, 0.0))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(1, 0)
	grad.texture = gt
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_scr.add_child(grad)
	title_scr.add_child(_vignette(0.75))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.offset_left = 80
	title_scr.add_child(v)
	v.add_child(_tag("Cozy farming sim"))
	var t := _caps("Willowmere Acres", 62, INK)
	t.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	t.add_theme_constant_override("shadow_offset_y", 3)
	v.add_child(t)
	var tl := _hline(Color(1, 1, 1, 0.25))
	tl.custom_minimum_size = Vector2(520, 1)
	tl.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(tl)
	var s := _label("A cozy farming life in a quiet green valley.", 20, INK)
	s.add_theme_font_override("font", serif)
	v.add_child(s)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 18)
	v.add_child(gap)
	var bnew := Button.new()
	bnew.text = "START A NEW FARM"
	bnew.custom_minimum_size = Vector2(340, 52)
	bnew.add_theme_font_size_override("font_size", 16)
	var bn := _frame(Color(ACCENT, 0.3), ACCENT_HI, 1, 26, 18)
	bnew.add_theme_stylebox_override("normal", bn)
	bnew.add_theme_stylebox_override("hover", _pill("pressed", 26))
	bnew.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bnew.pressed.connect(func(): main.start_game(false))
	v.add_child(bnew)
	continue_btn = Button.new()
	continue_btn.custom_minimum_size = Vector2(340, 52)
	continue_btn.add_theme_font_size_override("font_size", 16)
	for st in ["normal", "hover", "pressed"]:
		continue_btn.add_theme_stylebox_override(st, _pill(st, 26))
	continue_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	continue_btn.pressed.connect(func(): main.start_game(true))
	v.add_child(continue_btn)
	var gb := Button.new()
	gb.custom_minimum_size = Vector2(340, 46)
	for st in ["normal", "hover", "pressed"]:
		gb.add_theme_stylebox_override(st, _pill(st, 24))
	gb.text = "SETTINGS"
	gb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	gb.pressed.connect(func(): open("menu", "Controls"))
	v.add_child(gb)
	var q := Button.new()
	q.text = "QUIT"
	q.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	q.custom_minimum_size = Vector2(340, 46)
	for st in ["normal", "hover", "pressed"]:
		q.add_theme_stylebox_override(st, _pill(st, 24))
	q.pressed.connect(func(): get_tree().quit())
	v.add_child(q)
	title_keys = HBoxContainer.new()
	title_keys.add_theme_constant_override("separation", 18)
	v.add_child(title_keys)
	_title_hints()

func _title_hints() -> void:
	for c in title_keys.get_children():
		c.queue_free()
	var list := [["A", "Choose"], ["START", "Settings & controls"]] if G.pad else [["ESC", "Settings & controls"]]
	for kv in list:
		title_keys.add_child(_keybox(kv[0], kv[1]))

## Called when the player switches between controller and keyboard/mouse.
func pad_changed() -> void:
	_title_hints()
	close_btn.text = "CLOSE   B" if G.pad else "CLOSE   ESC"
	journal.update_hints()
	if modal.visible:
		refresh()
	else:
		apply_focus()

func show_title() -> void:
	title_scr.visible = true
	apply_focus.call_deferred()
	if not G.data_errors.is_empty() and title_scr.get_node_or_null("DataErrors") == null:
		# a typo in data/*.json: say exactly where, instead of failing mysteriously
		var el := _label("Problem in the data files:\n" + "\n".join(G.data_errors.slice(0, 8)), 15, ACCENT_HI)
		el.name = "DataErrors"
		el.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		el.offset_left = 80
		el.offset_top = -40 - 22 * mini(G.data_errors.size() + 1, 9)
		title_scr.add_child(el)
	continue_btn.visible = G.has_save()
	if G.has_save():
		var d := G._read_save(G.SAVE_PATH)
		if d.is_empty():
			d = G._read_save(G.SAVE_PATH + ".bak")
		var dn := int(d.get("day", 1))
		continue_btn.text = "CONTINUE   ·   DAY %d" % dn

func hide_title() -> void:
	title_scr.visible = false
