extends CanvasLayer
## On-screen interface: status cards, hotbar, prompts, toasts, menus and the title screen.

const INK := UI.INK
const SOFT := UI.SOFT
const ACCENT_HI := UI.CORAL_DK
const FAINT := UI.EDGE
const PANEL_BG := UI.PAPER
const SUN := UI.BUTTER_DK
const ACCENT := UI.CORAL
const MINT := UI.SAGE_DK
const JournalScript := preload("res://scripts/journal.gd")
const WheelScript := preload("res://scripts/wheel.gd")
const CROP_ICON := {"wheat": "wheat", "potato": "potato", "carrot": "carrot", "corn": "corn", "tomato": "tomato",
	"strawberry": "berry", "pumpkin": "pumpkin", "sunflower": "flower", "lavender": "lavender"}
const FERT_ICON := {"basic": ["sack", Color("a88655")], "compost": ["compost", Color("80603c")],
	"quickgrow": ["flask", Color("4fa394")], "golden": ["flask", Color("dda028")]}
const SEED_NAME := {"wheat": "Wheat", "potato": "Potato", "carrot": "Carrot", "corn": "Corn", "tomato": "Tomato",
	"strawberry": "Strawberry", "pumpkin": "Pumpkin", "sunflower": "Sunflower", "lavender": "Lavender"}
const TOOL_NAMES := ["Hands", "Hoe", "Seeds", "Watering can", "Fertilizer"]
const TOOL_ICONS := ["hand", "hoe", "wheat", "can", "sack"]

var main: Node
var font: Font
var bold: Font
var theme_res: Theme
var root: Control
var day_lbl: Label
var event_tag: PanelContainer
var event_lbl: Label
var clock_lbl: Label
var weather_icon: TextureRect
var money_lbl: Label
var mood_lbl: Label
var bars := {}
var hot: HBoxContainer
var slots := []
var prompt_panel: PanelContainer
var prompt_lbl: Label
var prompt_key: PanelContainer
var keys_panel: PanelContainer
var toasts: VBoxContainer
var trac_panel: PanelContainer
var trac_lbl: Label
var fuel_bar: ProgressBar
var hop_bar: ProgressBar
var modal: Control
var modal_title: Label
var modal_panel: PanelContainer
var modal_icon: TextureRect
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
var status_tag: PanelContainer
var status_lbl: Label
var meal_tag: PanelContainer
var meal_lbl: Label
var serif: FontVariation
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
	serif = UI.round_font()
	_build_theme()
	root = Control.new()
	root.theme = theme_res
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS   # small icons stay smooth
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
	journal.main = main
	root.add_child(journal)
	if Lean.wanted():
		journal.visibility_changed.connect(_text_size)
		_text_size()
	_build_title()
	_ignore_mouse(lay)
	_ignore_mouse(toasts)
	G.toast.connect(show_toast)

# ---------------- theme ----------------
## Rounded paper frame.
func _frame(bg: Color = PANEL_BG, border: Color = FAINT, bw: int = 2, radius: int = 14, pad: int = 14) -> StyleBoxFlat:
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

func _build_theme() -> void:
	theme_res = Theme.new()
	theme_res.default_font = font
	theme_res.default_font_size = 17
	theme_res.set_stylebox("panel", "PanelContainer", UI.card())
	theme_res.set_color("font_color", "Label", INK)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		theme_res.set_stylebox(st, "Button", UI.button(st))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		theme_res.set_color(c, "Button", INK)
	theme_res.set_color("font_disabled_color", "Button", UI.FADED)
	theme_res.set_font("font", "Button", serif)
	theme_res.set_font_size("font_size", "Button", 15)
	theme_res.set_stylebox("background", "ProgressBar", UI.box(UI.TRACK, 4))
	theme_res.set_stylebox("fill", "ProgressBar", UI.box(ACCENT, 4))
	theme_res.set_font_size("font_size", "ProgressBar", 1)
	theme_res.set_color("font_color", "ProgressBar", Color.TRANSPARENT)
	theme_res.set_stylebox("scroll", "VScrollBar", UI.box(UI.TRACK, 5, 5))
	for st in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme_res.set_stylebox(st, "VScrollBar", UI.box(UI.BUTTER_DK if st == "grabber" else ACCENT, 5))
	for st in ["grabber", "grabber_highlight", "grabber_disabled"]:
		theme_res.set_icon(st, "HSlider", UI.knob())
	theme_res.set_stylebox("panel", "TooltipPanel", UI.card(10, 10, 5, 1.0))
	theme_res.set_color("font_color", "TooltipLabel", INK)

## Rounded heading lettering.
func _head(text: String, size: int = 15, col: Color = SOFT) -> Label:
	var l := _label(text, size, col)
	l.add_theme_font_override("font", serif)
	return l

func _keybox(k: String, what: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 7)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.keycap())
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_label(k, 12, INK))
	h.add_child(p)
	var wl := _label(what, 13, SOFT)
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(wl)
	return h

## A warm, see-through wash behind windows, so the farm still shows.
func _wash() -> ColorRect:
	var c := ColorRect.new()
	c.color = Color(0.36, 0.23, 0.13, 0.42)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return c

func _label(text: String, size: int = 17, col: Color = INK, b: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if b:
		l.add_theme_font_override("font", bold)
	return l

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

func _hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h

func _build_status() -> void:
	# a small paper card: level, date, weather and money; a yellow tag when skill points wait
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	v.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_bar.add_child(v)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.card(20, 12, 9, 0.94))
	card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	card.add_child(cv)
	var top := _hbox(10)
	cv.add_child(top)
	var em := PanelContainer.new()
	em.custom_minimum_size = Vector2(36, 36)
	em.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	em.add_theme_stylebox_override("panel", UI.box(Color("c4533f"), 18, 0, 0, Color.WHITE, 2))
	hud_lv = _head("1", 17, Color.WHITE)
	hud_lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_lv.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	em.add_child(hud_lv)
	top.add_child(em)
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", -1)
	top.add_child(tv)
	day_lbl = _head("", 17, INK)
	tv.add_child(day_lbl)
	var wh := _hbox(5)
	tv.add_child(wh)
	weather_icon = UI.icon("sun", 17)
	wh.add_child(weather_icon)
	clock_lbl = _label("", 14, SOFT)
	wh.add_child(clock_lbl)
	hud_xp = UI.bar(ACCENT, 6)
	hud_xp.custom_minimum_size = Vector2(172, 6)
	cv.add_child(hud_xp)
	var mh := _hbox(6)
	cv.add_child(mh)
	mh.add_child(UI.icon("coin", 21))
	money_lbl = _head("", 20, INK)
	mh.add_child(money_lbl)
	status_tag = PanelContainer.new()
	status_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	status_tag.add_theme_stylebox_override("panel", UI.box(UI.BUTTER, 14, 11, 3, UI.BUTTER_DK, 2))
	v.add_child(status_tag)
	var sh := _hbox(5)
	status_tag.add_child(sh)
	sh.add_child(UI.icon("star", 16, ACCENT_HI))
	status_lbl = _head("", 14, INK)
	sh.add_child(status_lbl)
	# what your last good meal is doing for you, and what's in the lunchbox
	meal_tag = PanelContainer.new()
	meal_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	meal_tag.add_theme_stylebox_override("panel", UI.box(UI.CREAM, 14, 11, 3, UI.SAGE, 2))
	v.add_child(meal_tag)
	var fh := _hbox(5)
	meal_tag.add_child(fh)
	fh.add_child(UI.icon("pot", 16))
	meal_lbl = _head("", 14, INK)
	fh.add_child(meal_lbl)
	# on a celebration day: how you're getting on
	event_tag = PanelContainer.new()
	event_tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	event_tag.add_theme_stylebox_override("panel", UI.box(UI.CREAM, 14, 11, 3, UI.CORAL, 2))
	event_tag.visible = false
	v.add_child(event_tag)
	event_lbl = _head("", 14, INK)
	event_tag.add_child(event_lbl)
	_build_tour_card(v)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(sp)

func _build_needs() -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", UI.card(20, 13, 9, 0.94))
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.custom_minimum_size = Vector2(186, 0)
	top_bar.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	card.add_child(v)
	var mh := _hbox(6)
	v.add_child(mh)
	mh.add_child(UI.icon("smile", 20))
	mood_lbl = _head("", 16, INK)
	mh.add_child(mood_lbl)
	for n in [["fun", "Fun", "heart", UI.SKY]]:
		var hb := _hbox(6)
		hb.add_child(UI.icon(n[2], 15, n[3]))
		var nl := _label(n[1], 13, SOFT)
		nl.custom_minimum_size = Vector2(48, 0)
		hb.add_child(nl)
		var pb := UI.bar(n[3], 9)
		pb.max_value = 100
		pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(pb)
		v.add_child(hb)
		bars[n[0]] = pb

## Compact "in hand" readout (the item wheel replaces the old hotbar).
func _build_hotbar() -> void:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ps := UI.card(28, 7, 6, 0.95)
	ps.content_margin_right = 20
	p.add_theme_stylebox_override("panel", ps)
	bottom_center.add_child(p)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	var ring := PanelContainer.new()
	ring.custom_minimum_size = Vector2(42, 42)
	ring.add_theme_stylebox_override("panel", UI.box(Color.WHITE, 21, 0, 0, UI.BUTTER_DK, 3))
	h.add_child(ring)
	hand_icon = TextureRect.new()
	hand_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hand_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	hand_icon.custom_minimum_size = Vector2(26, 26)
	hand_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hand_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ring.add_child(hand_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	hand_name = _head("", 17, INK)
	v.add_child(hand_name)
	hand_sub = _label("", 13, SOFT)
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

func _hand_icon(name: String, tint: Color = Color.TRANSPARENT) -> void:
	hand_icon.texture = load("res://icons/%s.png" % name)
	hand_icon.modulate = tint if tint.a > 0.0 else UI.icon_col(name)

func _build_prompt() -> void:
	prompt_panel = PanelContainer.new()
	prompt_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	bottom_center.add_child(prompt_panel)
	bottom_center.move_child(prompt_panel, 0)
	prompt_panel.add_theme_stylebox_override("panel", UI.card(18, 14, 7))
	var h := _hbox(10)
	prompt_panel.add_child(h)
	prompt_key = PanelContainer.new()
	prompt_key.add_theme_stylebox_override("panel", UI.keycap())
	prompt_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prompt_key.add_child(_head("", 15, INK))
	h.add_child(prompt_key)
	prompt_lbl = _head("", 18, INK)
	h.add_child(prompt_lbl)
	prompt_panel.visible = false

func _build_tractor() -> void:
	trac_panel = PanelContainer.new()
	bottom_left.add_child(trac_panel)
	var v := VBoxContainer.new()
	trac_panel.add_child(v)
	trac_panel.add_theme_stylebox_override("panel", UI.card(18, 13, 9, 0.94))
	trac_panel.custom_minimum_size = Vector2(200, 0)
	trac_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	trac_lbl = _head("", 15, INK)
	v.add_child(trac_lbl)
	v.add_child(_label("Fuel", 13, SOFT))
	fuel_bar = UI.bar(ACCENT, 8)
	v.add_child(fuel_bar)
	v.add_child(_label("Hopper", 13, SOFT))
	hop_bar = UI.bar(SUN, 8)
	v.add_child(hop_bar)
	trac_panel.visible = false

var saved_badge: PanelContainer

## Small "Saved" badge in the bottom-right corner that fades out.
func show_saved() -> void:
	if saved_badge == null:
		saved_badge = PanelContainer.new()
		saved_badge.add_theme_stylebox_override("panel", UI.card(14, 12, 4))
		saved_badge.add_child(_head("Saved", 14, UI.SAGE_DK))
		saved_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		saved_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		saved_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
		saved_badge.offset_right = -18
		saved_badge.offset_bottom = -18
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
	toasts.z_index = 1   # above windows and the journal, which are added later
	root.add_child(toasts)

func show_toast(msg: String) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.card(18, 18, 7))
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
var weather_now := ""

func update_hud(driving: bool, tool: int, tractor: Node) -> void:
	lay.visible = not title_scr.visible and not journal.visible
	# in a window, messages sit at the bottom, clear of its title and tabs
	var win: bool = modal.visible or journal.visible
	toasts.alignment = BoxContainer.ALIGNMENT_END if win else BoxContainer.ALIGNMENT_BEGIN
	toasts.offset_bottom = -52.0 if journal.visible else -14.0
	crosshair.visible = lay.visible and not modal.visible and not wheel.visible and not driving
	var lv := G.level()
	hud_lv.text = str(lv)
	hud_xp.max_value = G.xp_for(lv + 1) - G.xp_for(lv)
	hud_xp.value = G.xp - G.xp_for(lv)
	status_lbl.text = ("%d skill point%s  ·  %s" % [G.skill_points(), "" if G.skill_points() == 1 else "s", G.k("K")]) if G.skill_points() > 0 else ""
	status_tag.visible = G.skill_points() > 0
	var eats: Array[String] = []
	if not G.meal.is_empty():
		eats.append("%s %dh" % [G.COOKBOOK["perks"][G.meal["perk"]]["name"], ceili(float(G.meal["left"]) / 60.0)])
	if not G.lunch.is_empty():
		eats.append("Lunchbox %d  ·  %s" % [G.lunch.size(), G.k("F")])
	meal_tag.visible = not eats.is_empty()
	meal_lbl.text = "   ".join(eats)
	_update_tour_card()
	day_lbl.text = "%s %d" % [G.season_name(), G.day_in_season()]
	var ev := G.is_event_day() and G.time < float(G.event()["close"]) * 60.0
	var at: String = main.neighbours.here
	var call: String = main.visits.tag()
	var bash := G.birthday() != "" and G.time < float(G.BDAYS["close"]) * 60.0
	var race: String = main.horse.tag()
	var fest := G.is_fest_day() and G.time < float(G.FEST["close"]) * 60.0
	event_tag.visible = race != "" or ev or fest or at != "" or call != "" or bash
	if race != "":
		event_lbl.text = race
	elif at == "town" and G.fest_open():
		event_lbl.text = "%s  ·  %d ticket%s" % [G.fest()["name"], G.tickets, "" if G.tickets == 1 else "s"]
	elif at == "town":
		event_lbl.text = "In the village"
	elif at == "cove":
		event_lbl.text = "Shells today: %d" % G.cove.get("left", []).size()
	elif at == "mine":
		event_lbl.text = "Rocks here: %d" % G.rocks_left(int(main.room.level)) if main.indoors else "At the old mine"
	elif at != "":
		event_lbl.text = "%s  %d/%d" % [G.help_job(at)["short"], G.help_count(at), int(G.neighbour(at)["count"])] if not G.help_state(at)["won"] else "All done here"
	elif ev:
		var e := G.event()
		event_lbl.text = "%s  %d/%d" % [e["short"], G.event_count(), int(e["count"])] if G.event_open() else "%s from %s" % [e["short"], G.clock_text(float(e["open"]) * 60.0)]
	elif fest and not bash:
		event_lbl.text = "%s: in the village" % G.fest()["name"] if G.fest_open() else "%s from %s" % [G.fest()["name"], G.clock_text(float(G.FEST["open"]) * 60.0)]
	elif call != "":
		event_lbl.text = call
	elif bash:
		event_lbl.text = "%s party until %s" % [G.party_whose(), G.clock_text(float(G.BDAYS["close"]) * 60.0)] if G.party_on() else "%s party from %s" % [G.party_whose(), G.clock_text(float(G.BDAYS["open"]) * 60.0)]
	var wn := {"sun": "Sunny", "cloud": "Overcast", "rain": "Rain", "snow": "Snow"}
	clock_lbl.text = "%s  ·  %s" % [G.clock_text(), wn.get(G.weather, "")]
	var wi: String = {"sun": "sun", "cloud": "cloud", "rain": "drop", "snow": "snow"}.get(G.weather, "sun")
	if wi == "sun" and (G.time < 5.5 * 60 or G.time > 20.0 * 60):
		wi = "moon"
	if wi != weather_now:
		weather_now = wi
		weather_icon.texture = load("res://icons/%s.png" % wi)
		weather_icon.modulate = UI.icon_col(wi)
	money_lbl.text = G.money_text()
	mood_lbl.text = G.mood_label()
	bars["fun"].value = G.fun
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
	hot.get_parent().visible = not wheel.visible and not (keys_panel and keys_panel.visible) and not main.horse.ridden

## A strip of keys and what they do, while you're moving furniture. An empty list puts it away.
func set_keys(list: Array) -> void:
	if keys_panel == null:
		keys_panel = PanelContainer.new()
		keys_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		keys_panel.add_theme_stylebox_override("panel", UI.card(18, 14, 7))
		bottom_center.add_child(keys_panel)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		keys_panel.add_child(h)
	var hb: HBoxContainer = keys_panel.get_child(0)
	for c in hb.get_children():
		c.queue_free()
	for q in list:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UI.keycap())
		pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pc.add_child(_head(G.k(q[0]), 15, INK))
		hb.add_child(pc)
		var l := _head(q[1], 16, INK)
		l.custom_minimum_size.x = l.get_minimum_size().x + 10
		hb.add_child(l)
	keys_panel.visible = not list.is_empty()
	hot.get_parent().visible = list.is_empty()

func set_prompt(text: String) -> void:
	prompt_panel.visible = text != "" and not modal.visible and not title_scr.visible and not wheel.visible
	# "E   Sleep": the key goes on a little keycap
	var parts := text.split("   ", false, 1)
	prompt_key.visible = parts.size() == 2
	if parts.size() == 2:
		(prompt_key.get_child(0) as Label).text = parts[0]
	prompt_lbl.text = parts[-1] if parts.size() > 0 else ""

# ---------------- modal ----------------
func _build_modal() -> void:
	modal = Control.new()
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(modal)
	modal.add_child(_wash())
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.add_child(center)
	var p := PanelContainer.new()
	var ms := UI.card(30, 28, 20, 1.0)
	ms.set_border_width_all(4)
	ms.shadow_size = 18
	ms.shadow_offset = Vector2(0, 8)
	p.add_theme_stylebox_override("panel", ms)
	p.custom_minimum_size = Vector2(760, 560)
	modal_panel = p
	center.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_theme_constant_override("separation", 10)
	modal_icon = UI.icon("leaf", 34)
	head.add_child(modal_icon)
	modal_title = _head("", 29, INK)
	modal_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modal_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(modal_title)
	var x := Button.new()
	close_btn = x
	x.text = "Close   B" if G.pad else "Close   Esc"   # may already be in controller mode
	x.focus_mode = Control.FOCUS_NONE
	x.pressed.connect(close_modal)
	head.add_child(x)
	v.add_child(UI.stitch())
	tabs_box = HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", 10)
	v.add_child(tabs_box)
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.add_theme_constant_override("separation", 18)
	v.add_child(mid)
	look_side = VBoxContainer.new()
	look_side.add_theme_constant_override("separation", 8)
	look_side.visible = false
	mid.add_child(look_side)
	scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	mid.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	# breathing room between the rows and the scrollbar
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_right", 12)
	scroll.add_child(pad)
	pad.add_child(content)
	modal.visible = false

func is_open() -> bool:
	return modal.visible or title_scr.visible or journal.visible or wheel.visible

func open(kind: String, tab: String = "") -> void:
	cur_kind = kind
	cur_tab = tab
	_last_page = ""
	villager_line = ""
	rosa_line = ""
	if kind == "mail":
		mail_open = -1
	if main.sfx and not modal.visible:
		main.sfx.play("open", 0.0, 0.02)
	modal.visible = true
	root.move_child(modal, -1)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()

func close_modal() -> void:
	_stop_video()
	if main.sfx and modal.visible:
		main.sfx.play("close", 0.0, 0.02)
	modal.visible = false
	if booth:
		booth.rest()
	if mirror:
		mirror.rest()
	if title_scr.visible:
		apply_focus()
	if cur_kind == "report":
		report_lines = []
	if cur_kind == "look" and first_look:
		first_look = false
		open("tour")
		return
	if cur_kind == "tour":
		# closed without choosing: the videos are there when they're wanted
		G.tour = {"on": false, "step": 0, "got": 0, "seen": []}
		G.say("Have fun! Press %s any time to watch how things are done." % G.k("H"))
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
		b.text = t
		b.focus_mode = Control.FOCUS_NONE
		UI.style_tab(b, t == cur_tab)
		var tt: String = t
		b.pressed.connect(func():
			cur_tab = tt
			refresh())
		tabs_box.add_child(b)
	tabs_box.visible = list.size() > 0

## The little picture beside each window's title.
const PAGE_ICON := {"loft": "house", "stars": "star", "glass": "leaf", "festival": "star", "garden": "flower", "market": "tomato", "home": "house", "sty": "paw", "fold": "paw", "coop": "egg", "barn": "bottle", "silo": "wheat",
	"orders": "star", "build": "hoe", "mail": "heart", "villager": "smile", "fair": "pumpkin", "report": "sun", "help": "leaf", "menu": "gear", "look": "smile", "event": "flower", "carve": "pumpkin", "lane": "leaf", "place": "heart", "shop": "heart", "quiz": "star", "horse": "heart", "tour": "sun", "toured": "star", "lesson": "leaf"}

func refresh() -> void:
	var keep := _focus_index()
	if booth:
		booth.rest()
	look_side.visible = cur_kind == "look"
	if mirror and cur_kind != "look":
		mirror.rest()
	_stop_video()
	modal_panel.custom_minimum_size.y = 640 if cur_kind == "lesson" else (440 if cur_kind == "tour" else 560)
	modal_panel.reset_size()
	for c in content.get_children():
		c.queue_free()
	var ic: String = PAGE_ICON.get(cur_kind, "leaf")
	modal_icon.texture = load("res://icons/%s.png" % ic)
	modal_icon.modulate = UI.icon_col(ic)
	match cur_kind:
		"market":
			_market()
		"garden":
			_garden()
		"glass":
			_glass()
		"festival":
			_festival()
		"home":
			_home()
		"loft":
			_loft()
		"stars":
			_stars()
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
		"lane":
			_lane()
		"shop":
			if main.neighbours.town.shop == "museum":
				_museum()
			else:
				_shop()
		"place":
			_outpost()
		"quiz":
			_quiz()
		"horse":
			_horse()
		"event":
			_event()
		"carve":
			_carve()
		"report":
			_report()
		"help":
			_help()
		"tour":
			_tour_welcome()
		"toured":
			_tour_done()
		"lesson":
			_lesson()
		"menu":
			_menu()
		"look":
			_look()
	if not modal.visible:
		return
	# Same page: stay on the same button. New page or tab: start at the top.
	var page := cur_kind + "/" + cur_tab
	var at := scroll.scroll_vertical
	var fresh := page != _last_page
	if fresh:
		keep = -1
		at = 0
		scroll.scroll_vertical = 0
	_last_page = page
	apply_focus(keep)
	if G.pad:
		_settle_scroll(at, fresh)

var _last_page := ""
var _settle := 0

## Controller: the new page's rows take a few frames to find their places. Hold the
## scroll still until then, or following the selected button jumps to a wrong spot.
func _settle_scroll(at: int, fresh: bool) -> void:
	_settle += 1
	var id := _settle
	scroll.follow_focus = false
	for i in range(5):
		await get_tree().process_frame
	if id != _settle:
		return
	scroll.follow_focus = true
	var f := get_viewport().gui_get_focus_owner()
	if f and content.is_ancestor_of(f):
		var top := int(f.global_position.y - content.global_position.y)
		var end := top + int(f.size.y) + 8
		if fresh and end > scroll.size.y:
			close_btn.grab_focus()   # a page that starts with a long text: read it first
		elif top < at:
			at = top
		elif end > at + scroll.size.y:
			at = end - int(scroll.size.y)
	scroll.scroll_vertical = at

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
	var l := _head(t, 18, ACCENT_HI)
	h.add_child(l)
	var ln := UI.stitch()
	ln.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ln.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ln)
	content.add_child(h)

func _row(title: String, sub: String, buttons: Array, right: String = "") -> void:
	var pc := PanelContainer.new()
	var rs := _frame(UI.PAPER, UI.EDGE, 2, 16, 14)
	pc.add_theme_stylebox_override("panel", rs)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	pc.add_child(hb)
	var ic := UI.icon_for(title) if cur_kind in ["market", "home", "silo", "coop", "barn", "orders"] else ""
	if ic != "":
		hb.add_child(UI.icon(ic, 30))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", -2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(vb)
	var tl := _label(title, 18, INK)
	tl.add_theme_font_override("font", serif)
	vb.add_child(tl)
	if sub != "":
		var s := _label(sub, 14, SOFT)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(s)
	if right != "":
		var r := _label(right, 18, MINT)
		r.add_theme_font_override("font", serif)
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		hb.add_child(r)
	for b in buttons:
		var bt := Button.new()
		bt.text = String(b[0])
		bt.disabled = not b[2]
		bt.focus_mode = Control.FOCUS_NONE
		bt.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if b.size() > 3 and b[3]:
			# the current choice in a settings row: shown lit up, not greyed out
			bt.disabled = false
			UI.style_button(bt, "sage")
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
			_text("Prices change every morning. Happy farmers (Joyful mood) and good friends of Rosa get better prices.")
			var any := false
			var listed := false
			var with_: Array = G.ITEM_ORDER.filter(func(k): return int(G.inv[k]) > 0)
			for k in with_ + G.ITEM_ORDER.filter(func(k): return int(G.inv[k]) == 0 and not G.FISHES.has(k) and not G.ITEMS[k].has("ore")):
				if k == (with_[0] if not with_.is_empty() else "") or int(G.inv[k]) == 0 and not listed:
					_heading("In your storage" if int(G.inv[k]) > 0 else "Today's prices")
					listed = int(G.inv[k]) == 0
				var n := int(G.inv[k])
				var tr := G.trend(k)
				var arrow := "  ·  up today" if tr > 0 else ("  ·  down today" if tr < 0 else "")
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
					_row("%s seeds  ·  locked" % SEED_NAME.get(k, cd["name"]), "Learn “%s” in the Seeds & Soil skill tree (press %s) to unlock." % [G.SKILLS[cd["skill"]]["name"], G.k("K")], [["Locked", func(): pass, false]])
					continue
				var ss := []
				for s in cd["seasons"]:
					ss.append(G.SEASONS[s])
				var note := "Grows in %d days (twice as long if not watered)  ·  %s  ·  You have %d" % [int(cd["days"]), " / ".join(ss), int(G.seeds[k])]
				if not G.in_season(k):
					note += "  ·  out of season"
				_row("%s seeds  ·  $%.2f each" % [SEED_NAME.get(k, cd["name"]), G.seed_price(k)], note,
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
			_row("Hen  ·  $%d" % int(G.animal_price("hen")), "Lays an egg every morning when fed. You have %d of %d." % [G.chickens, am["hen"]["max"]], [["Buy hen", func(): G.buy_chicken(), G.chickens < int(am["hen"]["max"])]])
			_row("Dairy cow  ·  $%d" % int(G.animal_price("cow")), "Gives a bottle of milk every morning when fed. You have %d of %d." % [G.cows, am["cow"]["max"]], [["Buy cow", func(): G.buy_cow(), G.cows < int(am["cow"]["max"])]])
			_row("Pig  ·  $%d" % int(G.animal_price("pig")), "Roots around for truffles overnight when fed (feed, potatoes, carrots or pumpkins). You have %d of %d." % [G.pigs, am["pig"]["max"]], [["Buy pig", func(): G.buy_pig(), G.pigs < int(am["pig"]["max"])]])
			_row("Sheep  ·  $%d" % int(G.animal_price("sheep")), "Grazes for free outside winter and grows a fleece about every three days. You have %d of %d." % [G.sheep, am["sheep"]["max"]], [["Buy sheep", func(): G.buy_sheep(), G.sheep < int(am["sheep"]["max"])]])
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
			_person("rosa", "Rosa  ·  %s" % G.friend_label(), G.friend,
				"Rosa runs the stand and knows everyone in the valley. Chat once a day to become friends. Friends get cheaper seeds, better prices and the odd gift.", rosa_line)
			_row("Have a chat", "Takes 15 minutes. Fun +6.", [["Chat", func(): rosa_line = G.talk_rosa(); booth.beam(), true]])
			_gifts("rosa")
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
		_asker(String(o["who"]), "%s  ·  %s" % [c["name"], c["from"]], String(o.get("note", "")))
		var have := []
		for it in o["items"]:
			have.append("%d of %d %s" % [mini(int(G.inv.get(it, 0)), int(o["items"][it])), int(o["items"][it]), String(G.ITEMS[it]["name"]).to_lower()])
		var due := "Due today" if days <= 0 else ("Due tomorrow" if days == 1 else "Due in %d days" % days)
		var idx := i
		_row(G.order_text(o), "%s  ·  You have %s" % [due, ", ".join(have)],
			[["Deliver", func(): G.deliver_order(idx), G.can_deliver(o)]], G.money_text(float(o["reward"])))

## A small portrait beside a name and a few words: who sent an order or a letter.
func _asker(id: String, title: String, note: String) -> void:
	if not Folk.looks().has(id):
		_heading(title)
		if note != "":
			_text("“%s”" % note, 16, INK)
		return
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 4)
	content.add_child(gap)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	hb.add_child(Portrait.snap(self, id, 72))
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(vb)
	vb.add_child(_head(title, 18, ACCENT_HI))
	if note != "":
		var l := _label("“%s”" % note, 16, INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vb.add_child(l)
	content.add_child(hb)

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

## The board at a seasonal celebration: what's on, how you're doing, and hints.
func _event() -> void:
	if not G.is_event_day():
		close_modal.call_deferred()
		return
	var e := G.event()
	modal_title.text = String(e["name"])
	modal_icon.texture = load("res://icons/%s.png" % {"eggs": "egg", "fireworks": "star", "pumpkins": "pumpkin", "snow": "snow"}[e["key"]])
	modal_icon.modulate = UI.icon_col({"eggs": "egg", "fireworks": "star", "pumpkins": "pumpkin", "snow": "snow"}[e["key"]])
	_tabs([])
	_text(String(e["desc"]), 16, INK)
	var st := G.event_state()
	var hrs := "%s to %s" % [G.clock_text(float(e["open"]) * 60.0), G.clock_text(float(e["close"]) * 60.0)]
	_heading("%d of %d %s  ·  %s" % [G.event_count(), int(e["count"]), e["unit"], hrs])
	_text(String(e["do"]).replace("{close}", G.clock_text(float(e["close"]) * 60.0)))
	_row("For doing them all", "A keepsake to wear: %s%s" % [String(e["keepsake"]).to_lower(), "  ·  already yours" if e["hat"] in G.keepsakes else ""], [], "Won" if st["won"] else G.money_text(float(e["prize"])))
	if not st["won"]:
		var places: Array = G.egg_places() if e["key"] == "eggs" else range(int(e["count"]))
		_heading("Still to do" if e["key"] != "eggs" else "Mabel's hints")
		for i in range(places.size()):
			if int(st["done"][i]) < G.event_steps():
				_text("·  " + String(e["hints"][places[i]]))

## The signpost at the end of the road: which neighbour to call on.
func _lane() -> void:
	modal_title.text = "Where to?"
	_tabs([])
	_heading(String(G.TOWN["name"]))
	_text(String(G.TOWN["desc"]))
	var shut: String = main.neighbours.away("town")
	var asks := []
	for k in G.TOWN["shops"]:
		if G.shop_left(k) > 0:
			asks.append("%s: %d %s" % [String(G.TOWN["shops"][k]["name"]).trim_prefix("The "), G.shop_left(k), String(G.ITEMS[G.shop_want(k)["item"]]["name"]).to_lower()])
	_row("Walk to the village", shut if shut != "" else ("Wanted today:  " + "  ·  ".join(asks) if not asks.is_empty() else "They've everything they asked for today. Thank you!"), [["Set off", func(): main.neighbours.go("town"), shut == ""]], "")
	_heading("A bit of adventure")
	for k in ["cove", "mine"]:
		var pl: Dictionary = G.PLACES[k]
		var no: String = main.neighbours.away(k)
		var news := ""
		if k == "cove":
			news = "%d shells on the sand" % G.shells_today(main.neighbours.cove.PLACES).size()
		else:
			var lv := range(3).filter(func(l): return G.mine_open(l))
			news = "%d rocks today" % lv.reduce(func(a, l): return a + G.rocks_left(l), 0)
		_row("%s  ·  %s" % [pl["name"], pl["who"]], String(pl["desc"]) + ("\n" + no if no != "" else ""), [["Set off", func(): main.neighbours.go(k), no == ""]], news)
	_heading("The neighbours' farms")
	_text("It's a %d minute walk to any of them. Each has something to help with once a day, and they always say thank you properly." % int(G.NEIGHBOURS["walk"]), 16, INK)
	for f in G.NEIGHBOURS["farms"]:
		var key: String = f["key"]
		var why: String = main.neighbours.away(key)
		var st := G.help_state(key)
		_row("%s  ·  %s" % [f["name"], G.CUSTOMERS[f["host"]]["name"]], String(f["desc"]) + "\n" + (why if why != "" else ("You've helped here today. Call round anyway?" if st["won"] else String(G.help_job(key)["ask"]))),
			[["Set off", func(): main.neighbours.go(key), why == ""]], "Helped today" if st["won"] else ("%d of %d" % [G.help_count(key), int(f["count"])] if G.help_count(key) > 0 else ""))

## What Nell pays for shells, and Gus for crystals, against the museum's price.
const KEEN := 1.25

## Nell's crab shack at the cove and Gus's table at the mine.
func _outpost() -> void:
	var key: String = main.neighbours.here
	if not G.PLACES.has(key):
		_text("There's nobody here just now.")
		return
	var pl: Dictionary = G.PLACES[key]
	var id: String = pl["host"]
	var group := "shells" if key == "cove" else "gems"
	modal_title.text = String(pl["shop"])
	_tabs([])
	var first := String(pl["who"]).get_slice(" ", 0)
	_asker(id, String(pl["who"]), String(pl["lines"][(G.day + int(G.satchel.size())) % pl["lines"].size()]))
	if key == "mine":
		_heading("Pickaxes")
		for i in range(pl["picks"].size()):
			var pk: Dictionary = pl["picks"][i]
			var mine: bool = i <= int(G.mining["pick"])
			if i < int(G.mining["pick"]):
				continue
			_row(pk["name"], "%s  %s to break a rock." % [pk["desc"], ["One swing", "Two swings", "Three swings"][int(pk["hits"]) - 1]],
				[["In your bag" if mine else "Buy  " + G.money_text(float(pk["price"])), func(): G.buy_pick(); booth_beam(), i == int(G.mining["pick"]) + 1 and G.money >= float(pk["price"])]])
		_text("You've broken %d rocks so far. %s" % [int(G.mining["total"]), _deeper()], 15, SOFT)
	_heading("To eat and drink")
	for t in pl["treats"]:
		_treat(t)
	_heading("%s buys %s" % [first, "shells" if key == "cove" else "crystals"])
	var list := G.wing_ids(group).filter(func(k): return G.spares(k) > 0)
	if list.is_empty():
		_text("Nothing to spare just now. The first of each is always kept back for the village museum; the rest fetch a better price here than anywhere.")
	else:
		_text("A better price than the museum gives. The first of each is always kept back for its shelves.")
		_wild_grid(list.map(func(k): return [k, true, "%d for %s" % [G.spares(k), G.money_text(roundf(G.spares(k) * float(G.CREATURES[k]["price"]) * KEEN))], func(): G.sell_spares(k, KEEN); booth_beam()]), 5, 104)

func _deeper() -> String:
	for l in range(1, 3):
		if not G.mine_open(l):
			return "%d more and the way to %s opens." % [int(G.PLACES["mine"]["levels"][l]["needs"]) - int(G.mining["total"]), String(G.PLACES["mine"]["levels"][l]["name"]).replace("The ", "the ")]
	return "The whole mine is open to you."

var shop_line := ""

## Over the counter in the village: what they'd like, what they sell, and a chat.
func _shop() -> void:
	var key: String = main.neighbours.town.shop
	if key == "soup":
		modal_title.text = "Arlo's soup cart"
		_tabs([])
		_keeper("chef", "“Every pot starts in the garden. Sit, eat, tell me it needs nothing.”")
		_treat(G.soup())
		_row("Chat with Arlo", "Catch up, or give a present.", [["Chat", func(): _chat_with("chef"), true]])
		return
	var s: Dictionary = G.TOWN["shops"][key]
	var id: String = s["host"]
	modal_title.text = String(s["name"])
	var w := G.shop_want(key)
	var item: String = w["item"]
	var nm := String(G.ITEMS[item]["name"]).to_lower()
	var left := G.shop_left(key)
	if key == "loom":
		_tabs(["Counter", "Wallpaper", "Rugs", "Quilts"])
		if cur_tab != "Counter":
			_styles({"Wallpaper": "paper", "Rugs": "rug", "Quilts": "quilt"}[cur_tab])
			return
	else:
		_tabs([])
	_keeper(id, "“%s”" % (String(s["ask"]) % ("%d %s" % [left, nm]) if left > 0 else "That's just what I needed. You're a treasure."))
	_heading("Wanted from the farm today")
	if left > 0:
		var have := mini(left, int(G.inv[item]))
		_row("%d %s" % [left, nm], "%s each, half as much again as the market. You have %d." % [G.money_text(float(w["pay"])), int(G.inv[item])],
			[["Sell %d" % have if have > 0 else "Sell", func(): G.shop_sell(key); booth_beam(), have > 0]])
	else:
		_text("Nothing more today. They'll want something new tomorrow.")
	if not s["treats"].is_empty():
		_heading("To eat and drink")
		for t in s["treats"]:
			_treat(t)
	if key == "loom":
		_heading("For the home")
		_row("Paper, rugs and quilts", "New colours for your farmhouse. Buy them once and swap whenever you like.", [["Have a look", func(): cur_tab = "Wallpaper", true]])
	_heading("Have a chat")
	_row("Chat with %s" % G.first_name(id), "Catch up, or give a present.", [["Chat", func(): _chat_with(id), true]])

## Linden's desk: give what the museum hasn't got, see how the wings are filling, sell spares.
func _museum() -> void:
	var mu: Dictionary = G.TOWN["museum"]
	modal_title.text = String(mu["name"])
	_tabs(["Give", "On show", "Sell spares"])
	var wants := G.museum_wants()
	var words: String = mu["lines"][(G.day + G.museum.size()) % mu["lines"].size()]
	if G.museum.size() == G.exhibits():
		words = mu["full"]
	elif G.museum.is_empty() and wants.is_empty():
		words = "An empty museum is a sad thing. Fish, bugs, sketches, old bits and bobs out of the ground: shells, crystals: bring me one of each!"
	elif cur_tab == "Give" and not wants.is_empty():
		words = "Oh! Is that what I think it is? We haven't got one!"
	_asker("linden", String(mu["who"]), words)
	match cur_tab:
		"On show":
			for w in G.WILD["wings"]:
				var wing: Dictionary = G.WILD["wings"][w]
				var ids := G.wing_ids(w)
				var here := ids.filter(func(k): return k in G.museum)
				_heading("%s  ·  %d of %d" % [wing["name"], here.size(), ids.size()])
				if w in G.wings_done:
					_text("Complete! You gave every one.")
				else:
					_text("%s Fill it, and Linden sends you %s and %s for the garden." % [String(wing["empty"]) + "" if here.is_empty() else "", G.money_text(float(G.WILD["wing_pay"])), G.an(String(G.furniture(wing["piece"])["name"]))])
				_wild_grid(ids.map(func(k): return [k, k in G.museum, "", Callable()]), 6, 100)
		"Sell spares":
			var list := G.CREATURES.keys().filter(func(k): return G.spares(k) > 0)
			if list.is_empty():
				_text("No spares on you just now. Linden buys extra bugs, sketches, shells, crystals and finds for the other museums. The first of each is always kept back for the shelves here.")
			else:
				_text("Linden passes these on to the other museums. The first of each is always kept back for the shelves here.")
				_wild_grid(list.map(func(k): return [k, true, "%d for %s" % [G.spares(k), G.money_text(G.spares(k) * float(G.CREATURES[k]["price"]))], func(): G.sell_spares(k)]), 5, 104)
		_:
			var next := ""
			for q in G.WILD["rewards"]:
				if G.museum.size() < int(q[0]):
					next = "%s from the village at %d." % [G.money_text(float(q[1])), int(q[0])]
					break
			_heading("New for the museum")
			if G.museum.size() == G.exhibits():
				_text("There's nothing left to find. The whole valley is in here, thanks to you.")
			elif wants.is_empty():
				_text("Nothing new on you just now. Look for bugs in the flowers and on tree trunks, sketch the wild animals, dig where the ground twinkles, comb the beach at Shell Cove, break rocks in the old mine, and keep one of each fish you catch. Your nature book in the journal says where and when.")
			else:
				_wild_grid(wants.map(func(k): return [k, true, "Give", func(): G.donate(k); booth_beam()]), 5, 104)
				if wants.size() > 1:
					_row("Give them all", "%d new things for the shelves." % wants.size(), [["Give all", func(): _give_all(), true]])
			_text("%d of %d on show. %s" % [G.museum.size(), G.exhibits(), next], 15, SOFT)

func _give_all() -> void:
	for k in G.museum_wants():
		G.donate(k)
	booth_beam()

## Little pictures in rows: [id, seen, words under it, what a press does].
func _wild_grid(list: Array, cols: int, px: float) -> void:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for c in list:
		var act: Callable = c[3]
		var b := _card_button(Vector2(px + 20, px + (46 if c[2] != "" else 20)), true)
		var id: String = c[0]
		b.tooltip_text = G.wild_name(id) if c[1] else "Not here yet"
		var v := _card_column(b)
		var mid := CenterContainer.new()
		mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid.add_child(Fishes.pic(id, c[1], px * 0.92) if G.FISHES.has(id) else Critters.pic(id, c[1], px * 0.72))
		v.add_child(mid)
		var nm := _label(G.wild_name(id) if c[1] else "? ? ?", 14 if px > 100 else 12, INK if c[1] else SOFT)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nm.clip_text = true
		v.add_child(nm)
		if c[2] != "":
			var l := _label(c[2], 14, MINT)
			l.add_theme_font_override("font", serif)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		if act.is_valid():
			b.pressed.connect(func(): act.call())
		else:
			b.focus_mode = Control.FOCUS_NONE
			b.disabled = false
		g.add_child(b)
	content.add_child(g)

func booth_beam() -> void:
	if booth:
		booth.beam()

func _chat_with(id: String) -> void:
	villager_id = id
	villager_line = ""
	cur_tab = ""
	cur_kind = "villager"

func _keeper(id: String, words: String) -> void:
	_asker(id, String(G.CUSTOMERS[id]["name"]), words.trim_prefix("“").trim_suffix("”"))

func _treat(t: Dictionary) -> void:
	var had := G.had_treat(t)
	var cost := G.treat_price(t)
	_row(t["name"], "%s  %s." % [t["desc"], G.treat_text(t)], [["Enjoyed" if had else ("On the house" if cost <= 0.0 else "Buy  $%d" % int(cost)), func(): G.buy_treat(t), not had and G.money >= cost]])

## Wallpapers, rugs or quilts, each with a strip of its colours.
func _styles(kind: String) -> void:
	_text({"paper": "Paper for the farmhouse walls.", "rug": "The big round rug by your fire.", "quilt": "A new cover for your bed."}[kind] + " Buy it once and it's yours: swap back whenever you like.")
	var now: String = G.style_now(kind)["id"]
	for s in G.TOWN["styles"][kind]:
		var id: String = s["id"]
		var mine := G.owns_style(kind, id)
		_row(s["name"], s["desc"], [["At home now" if id == now else ("Put up" if mine and kind == "paper" else ("Put down" if mine and kind == "rug" else ("Put on" if mine else "Buy  $%d" % int(s["price"])))), func(): G.use_style(kind, id), id != now and (mine or G.money >= float(s["price"]))]])
		var strip := HBoxContainer.new()
		strip.add_theme_constant_override("separation", 0)
		strip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for c in s["cols"].slice(0, 5):
			var p := Panel.new()
			p.custom_minimum_size = Vector2(18, 44)
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(c)
			p.add_theme_stylebox_override("panel", sb)
			strip.add_child(p)
		var hb: Node = content.get_child(-1).get_child(0)
		hb.add_child(strip)
		hb.move_child(strip, 0)

var horse_coat := 0
var horse_name := 0

## A row of picks shown as round colour buttons.
func _dots(sets: Array, now: int, pick: Callable) -> void:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 9)
	for i in range(sets.size()):
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = sets[i]["name"]
		var cols: Array = sets[i].get("cols", [])
		var bg := Color(cols[0]) if cols.size() > 0 else UI.PAPER
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, _frame(bg, ACCENT if st in ["hover", "focus"] else (INK if i == now else UI.EDGE), 4 if i == now or st != "normal" else 2, 18, 16))
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, Color.WHITE if bg.get_luminance() < 0.42 else INK)
		b.pressed.connect(func():
			pick.call(i)
			refresh())
		f.add_child(b)
	content.add_child(f)

## The stable: choosing a horse, looking after it, its colours and the jumps.
func _horse() -> void:
	var names: Array = G.HORSE["names"]
	if G.horse.is_empty():
		modal_title.text = "The empty stable"
		_tabs([])
		_text("Rosa's cousin has gentle cobs looking for a home. Pick the one that smiles at you. Your horse trots twice as fast as you walk, comes when you whistle, and halves the way to the village.", 16, INK)
		_heading("Which one?")
		var g := GridContainer.new()
		g.columns = 3
		g.add_theme_constant_override("h_separation", 10)
		g.add_theme_constant_override("v_separation", 10)
		for i in range(G.HORSE["coats"].size()):
			var c: Dictionary = G.HORSE["coats"][i]
			var b := Button.new()
			b.focus_mode = Control.FOCUS_NONE
			b.icon = load("res://icons/horse/%d.png" % i)
			b.expand_icon = true
			b.text = c["name"]
			b.custom_minimum_size = Vector2(222, 104)
			b.tooltip_text = c["desc"]
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, _frame(UI.PAPER if i != horse_coat else Color("fdf0cf"), ACCENT if st in ["hover", "focus"] or i == horse_coat else UI.EDGE, 4 if i == horse_coat else 2, 18, 10))
			for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(st, INK)
			b.pressed.connect(func():
				horse_coat = i
				refresh())
			g.add_child(b)
		content.add_child(g)
		var coat: Dictionary = G.HORSE["coats"][horse_coat]
		_row("Call your horse %s" % names[horse_name], "You can change it later.", [["Another name", func(): horse_name = (horse_name + 1) % names.size(), true]])
		var pr := float(G.HORSE["price"])
		_row("Bring home the %s cob" % String(coat["name"]).to_lower(), "%s  Grazes in the paddock, so there's no feed to buy." % coat["desc"], [["Bring home  %s" % G.money_text(pr), func(): G.buy_horse(horse_coat, names[horse_name]), G.money >= pr]])
		return
	var h: Dictionary = G.horse
	modal_title.text = "%s's stable" % h["name"]
	_tabs(["Care", "Colours", "The jumps"])
	match cur_tab:
		"Care":
			var hearts := G.horse_hearts()
			_row(String(G.HORSE["ranks"][hearts]), "Brush, treat, pet and ride %s every day. Each heart makes your horse a little quicker." % h["name"], [], "%d of 5 hearts" % hearts)
			_row("A good brush", "10 minutes. Fun +10.", [["Brushed today" if int(h["brushed"]) == G.day else "Brush", func():
				G.brush_horse()
				main.horse.happy = 3.0, int(h["brushed"]) != G.day]])
			_heading("A treat a day" if int(h["fed"]) != G.day else "That was today's treat")
			for it in G.HORSE["treats"]:
				var item: String = it
				_row(String(G.ITEMS[item]["name"]), "You have %d." % int(G.inv[item]), [["Give one", func():
					G.treat_horse(item)
					main.horse.happy = 3.0, int(h["fed"]) != G.day and int(G.inv[item]) > 0]])
			_text("%s: whistle, and %s comes to you. In the saddle: %s to gallop, %s to jump, %s to hop down." % [G.k("R"), h["name"], G.k("Shift"), G.k("Space"), G.k("E")])
		"Colours":
			_heading("Saddle cloth")
			_dots(G.HORSE["cloths"], int(h["cloth"]), func(i): h["cloth"] = i; G.world_changed.emit())
			_heading("Flowers in the mane")
			_dots(G.HORSE["manes"], int(h["mane"]), func(i): h["mane"] = i; G.world_changed.emit())
			_heading("Name")
			_row(String(h["name"]), "They'll answer to anything, really.", [["Another name", func():
				h["name"] = names[(names.find(h["name"]) + 1) % names.size()]
				G.world_changed.emit(), true]])
		"The jumps":
			var c: Dictionary = G.HORSE["course"]
			var best := float(h["best"])
			_text("Ride through the red arch in the west meadow to start, go twice round over all seven jumps, and finish through the arch. Every pole you knock down adds %d seconds. Gallop at them: a slow horse can't clear a pole." % int(c["fault"]), 16, INK)
			_row("Your best round", "Gold rosette: %d seconds or quicker. Silver: %d." % [int(c["gold"]), int(c["silver"])], [], ("%.1f s  ·  %s" % [best, G.horse_rosette(best)]) if best > 0.0 else "Not ridden yet")
			_row("Clear rounds", "The first clear round each day wins %s." % G.money_text(float(c["pay"])), [], str(int(G.stats.get("clear_rounds", 0))))

## Mr. Penhallow's question of the day.
func _quiz() -> void:
	modal_title.text = "Question of the day"
	_tabs([])
	var q := G.quiz()
	var done: bool = G.town_today()["quiz"]
	_keeper("school", String(q["ask"]) if not done else String(q["say"]))
	if done:
		_text("There'll be a new question on the slate tomorrow.")
		return
	_text("A right answer wins %s." % G.money_text(float(G.TOWN["quiz_pay"])))
	for a in q["answers"]:
		var ans: String = a
		_row(ans, "", [["That one", func(): G.answer_quiz(ans), true]])

## Pumpkin Night: choose a face.
func _carve() -> void:
	modal_title.text = "Carve a pumpkin"
	_tabs([])
	_text("The lid's off and the seeds are out. What sort of face shall it have?", 16, INK)
	for f in [["Cheerful", "Two big eyes and a gappy grin."], ["Cat", "Pointy ears, whiskers and a tiny nose."], ["Sleepy", "Up past its bedtime."], ["Surprised", "It has just seen a ghost."], ["Lovestruck", "Hearts for eyes. For someone sweet."]]:
		var n: int = ["Cheerful", "Cat", "Sleepy", "Surprised", "Lovestruck"].find(f[0]) + 1
		_row(f[0], f[1], [["Carve", func():
			main.festive.carve(n)
			close_modal(), true]])

## Talking to a villager: a chat once a day, and a gift of something they love.
var villager_line := ""

func _cap(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)

var booth: Portrait

## Someone's living portrait beside their friendship hearts and what they just said.
func _person(id: String, line1: String, pts: int, about: String, line: String) -> void:
	if booth == null:
		booth = Portrait.new()
		add_child(booth)
		booth.spoke.connect(func(id: String): main.sfx.speak(id, 1.5))
	booth.show_person(id)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 18)
	hb.add_child(booth.framed(148))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(vb)
	vb.add_child(_head(line1, 18, ACCENT_HI))
	var hearts := HBoxContainer.new()
	hearts.add_theme_constant_override("separation", 4)
	for i in range(10):
		# ten hearts for a hundred points; the one being earned is half coloured
		var got := clampf((pts - i * 10) / 10.0, 0.0, 1.0)
		hearts.add_child(UI.icon("heart", 22, UI.TRACK.lerp(UI.icon_col("heart"), 1.0 if got >= 1.0 else (0.45 if got > 0.0 else 0.0))))
	var num := _label("  %d / 100" % pts, 14, SOFT)
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hearts.add_child(num)
	vb.add_child(hearts)
	var said := line != ""
	var l := _label(("“%s”" % line) if said else about, 17 if said else 15, INK if said else SOFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if said:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", _frame(UI.PAPER, UI.EDGE, 2, 16, 14))
		pc.add_child(l)
		vb.add_child(pc)
	else:
		vb.add_child(l)
	content.add_child(hb)

func _villager() -> void:
	var c: Dictionary = G.CUSTOMERS.get(villager_id, {})
	if c.is_empty():
		return
	modal_title.text = String(c["name"])
	_tabs([])
	var pts := int(G.vfriend.get(villager_id, 0))
	_person(villager_id, "%s  ·  %s" % [_cap(String(c.get("from", ""))), G.friend_name(villager_id)], pts,
		"A chat each day and a gift they love bring you closer, and good friends write to you.", villager_line)
	if main.visits.calling(villager_id):
		_calling()
	var chatted_today := int(G.chatted.get(villager_id, 0)) == G.day
	_row("Have a chat", "Takes 10 minutes. Fun +5, friendship +%d." % G.FRIEND_CHAT if not chatted_today else "You've already caught up today.",
		[["Chat", func(): villager_line = G.chat_villager(villager_id); booth.beam(), not chatted_today]])
	if G.invited == villager_id:
		_row("Coming round tomorrow", "%s is looking forward to it." % G.first_name(villager_id), [])
	elif G.can_invite(villager_id) and not main.visits.calling(villager_id):
		_row("Ask them round", "Invite %s to your farm tomorrow." % G.first_name(villager_id), [["Invite", func(): villager_line = G.invite(villager_id); booth.beam(), true]])
	_gifts(villager_id)

## Presents, for anyone in the valley.
func _gifts(id: String) -> void:
	var c: Dictionary = G.CUSTOMERS[id]
	var who := G.first_name(id)
	_heading("Give a birthday present" if G.birthday() == id else "Give a gift")
	var likes: Array = c.get("likes", [])
	var names := likes.map(func(it): return String(G.ITEMS[it]["name"]).to_lower())
	if id == "rosa":
		names = names.slice(0, 5)
	var opts := G.gift_options(id)
	if not G.can_gift(id):
		_text("You've given %s a gift today. Come back tomorrow." % c["name"])
		return
	if opts.is_empty():
		_text("%s loves %s. Bring one along next time." % [who, ", ".join(names)])
		_fav_hint(id)
		return
	if G.birthday() == id:
		_text("Presents count double on a birthday.")
	_fav_hint(id)
	for it in opts:
		var item: String = it
		var note := ""
		if item == G.fav_of(id):
			note = "Their favourite!  " if id in G.favs else "You have a feeling about this one.  "
		_row("Give %s" % String(G.ITEMS[item]["name"]).to_lower(), "%sYou have %d. Friendship +%s, Fun +3." % [note, int(G.inv[item]), "?" if item == G.fav_of(id) and not id in G.favs else str(G.gift_worth(id, item))],
			[["Give", func():
				var said := G.give_gift(id, item)
				if id == "rosa":
					rosa_line = said
				else:
					villager_line = said
				booth.beam(), true]])

func _fav_hint(id: String) -> void:
	if not id in G.favs:
		_text("There's one thing they love even more. %s" % G.BDAYS["people"][id]["hint"])

## They're at your farm: show them round, have tea, or say goodbye.
func _calling() -> void:
	var who := G.first_name(villager_id)
	var v: Node3D = main.visits
	_heading("Come to see you")
	if not G.visit["shown"]:
		var what := String(G.visit_place()["what"])
		if v.mode == "following":
			_row("Showing them %s" % what, "%s is right behind you. Follow the arrow." % who, [["Wait here", func(): v.wait(); close_modal(), true]])
		else:
			_row("Show them %s" % what, "“%s”" % G.VISITS["people"][villager_id]["asks"][G.visit["wish"]], [["Follow me", func(): v.follow(); close_modal(), true]])
	if not G.visit["tea"]:
		var t: Dictionary = G.VISITS["tea"]
		_row("Tea in the garden", "Takes %d minutes. Fun +%d. Then they'll head home." % [int(t["minutes"]), int(t["fun"])], [["Put the kettle on", func(): v.tea(), true]])
	_row("Say goodbye", "%s has a walk home before supper." % who, [["Goodbye", func(): v.goodbye(); close_modal(), true]])

# ---------------- the wardrobe ----------------
var look_side: VBoxContainer
var mirror: Portrait
var first_look := false      # choosing a look for a brand new farm: the welcome comes after

func _look() -> void:
	modal_title.text = "Who's moving in?" if first_look else "Change your look"
	if mirror == null:
		_build_mirror()
	(look_side.get_meta("done") as Button).text = "Start farming" if first_look else "All done"
	_tabs(["You", "Hair", "Hat", "Clothes"])
	mirror.full_length(cur_tab != "Clothes")
	Wardrobe.wear(mirror.parts, Wardrobe.now)
	match cur_tab:
		"You":
			_swatches("Skin", "skin")
			_swatches("Eyes", "eyes")
			_choices("Cheeks", "cheeks")
			_choices("Lashes", "lashes")
			_choices("Glasses", "glasses")
			_choices("Beard", "beard")
			_bday_row()
		"Hair":
			_choices("Style", "hair")
			_swatches("Colour", "hair_col")
		"Hat":
			_choices("Hat", "hat")
			_swatches("Ribbons and trimmings", "accent")
		"Clothes":
			_choices("Outfit", "outfit")
			var o: String = Wardrobe.now["outfit"]
			var words: Array = Wardrobe.PAINTS[o]
			for k in range(3):
				if words[k] != "":
					_swatches(words[k], ["main", "top", "accent"][k])

## Your birthday, on any day of the year with nothing else on.
func _bday_row() -> void:
	_heading("Birthday")
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	for k in [["Earlier", -1], ["", 0], ["Later", 1]]:
		if k[1] == 0:
			var l := _head(G.bday_text(G.my_bday) if G.my_bday > 0 else "Not chosen yet", 18, INK)
			l.custom_minimum_size = Vector2(150, 0)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			h.add_child(l)
			continue
		var b := Button.new()
		b.text = k[0]
		b.focus_mode = Control.FOCUS_NONE
		var step: int = k[1]
		b.pressed.connect(func(): G.turn_bday(step); refresh())
		h.add_child(b)
	content.add_child(h)
	_text("There's a party for you on the green every year.")

func _build_mirror() -> void:
	mirror = Portrait.new()
	mirror.size = Vector2i(480, 760)
	add_child(mirror)
	var t := TextureRect.new()
	t.texture = mirror.get_texture()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.custom_minimum_size = Vector2(220, 348)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """shader_type canvas_item;
void fragment() {
	vec2 half_s = vec2(110.0, 174.0);
	vec2 q = abs((UV - 0.5) * 2.0 * half_s) - half_s + 26.0;
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 26.0;
	float e = fwidth(d);
	vec4 c = texture(TEXTURE, UV);
	vec3 ring = mix(vec3(1.0, 0.98, 0.94), vec3(0.894, 0.796, 0.608), smoothstep(-2.5 - e, -2.5 + e, d));
	COLOR = vec4(mix(c.rgb, ring, smoothstep(-7.0 - e, -7.0 + e, d)), 1.0 - smoothstep(-e, 0.0, d));
}"""
	var mt := ShaderMaterial.new()
	mt.shader = sh
	t.material = mt
	look_side.add_child(t)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	look_side.add_child(hb)
	for s in [["Turn", func(): mirror.turn(PI / 4.0)], ["Surprise", func():
		Wardrobe.now = Wardrobe.surprise(G.keepsakes)
		G.look_changed.emit()
		mirror.beam(false)
		refresh()]]:
		var b := Button.new()
		b.text = s[0]
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(s[1])
		hb.add_child(b)
	var ok := Button.new()
	ok.focus_mode = Control.FOCUS_NONE
	UI.style_button(ok, "sage", 16)
	ok.pressed.connect(close_modal)
	look_side.add_child(ok)
	look_side.set_meta("done", ok)

func _pick(k: String, v: String) -> void:
	G.set_look(k, v)
	mirror.beam(false)
	refresh()

func _choices(title: String, k: String) -> void:
	_heading(title)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	for o in Wardrobe.LISTS[k]:
		var v: String = o[0]
		var b := Button.new()
		b.text = o[1]
		if Wardrobe.WON.has(v) and not v in G.keepsakes:
			b.text = "?  " + Wardrobe.WON[v]
			b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
		UI.style_tab(b, Wardrobe.now[k] == v)
		b.pressed.connect(func(): _pick(k, v))
		f.add_child(b)
	content.add_child(f)

func _swatches(title: String, k: String) -> void:
	_heading(title)
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 9)
	f.add_theme_constant_override("v_separation", 9)
	for c in Wardrobe.COLS[k]:
		var hex: String = c
		var on: bool = Wardrobe.now[k] == hex
		var b := Button.new()
		b.custom_minimum_size = Vector2(42, 42)
		b.focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "focus"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(hex)
			sb.set_corner_radius_all(21)
			sb.set_border_width_all(4 if on or st != "normal" else 2)
			sb.border_color = ACCENT if st in ["hover", "focus"] else (INK if on else UI.EDGE)
			if st == "focus":
				sb.draw_center = false
				sb.set_expand_margin_all(4)
				sb.set_corner_radius_all(25)
			b.add_theme_stylebox_override(st, sb)
		b.pressed.connect(func(): _pick(k, hex))
		f.add_child(b)
	content.add_child(f)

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
	_asker(String(l["from"]), "%s  ·  from %s" % [l["title"], G.letter_from(l)], "")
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
			[["Open" if i != mail_open else "Reading", func(): mail_open = idx; G.read_letter(idx); _last_page = "", i != mail_open]])

func _home() -> void:
	modal_title.text = "Home Sweet Home"
	_tabs(["Rest", "Kitchen", "Furniture", "Decorate", "Journal"])
	match cur_tab:
		"Rest":
			var can_sleep := G.time >= 18 * 60
			_row("Sleep until morning", "Crops grow and animals produce overnight. The game saves." if can_sleep else "It's too early to sleep. Try a nap, or come back after 6pm.",
				[["Sleep", func(): main.sleep(), can_sleep]])
			_row("Take a nap", "Two hours go by. Fun +%d." % G.nap_fun(), [["Nap", func(): G.nap(), true]])
			_row("Read a book by the window", "1 hour. Fun +25.", [["Read", func(): G.read_book(), true]])
			_row("Save the game", "The game also saves every morning, when you quit, and every few minutes (%s, Game)." % G.k("Esc"), [["Save", func(): main.save_now(), true]])
		"Kitchen":
			_kitchen()
		"Furniture":
			_furniture()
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
				var s := _frame(col, INK if G.paint == p[1] else UI.EDGE, 4 if G.paint == p[1] else 2, 16, 16)
				b.add_theme_stylebox_override("normal", s)
				b.add_theme_stylebox_override("hover", _frame(col.lightened(0.1), ACCENT, 3, 16, 16))
				b.add_theme_stylebox_override("pressed", s)
				var txt := Color.WHITE if col.get_luminance() < 0.3 else INK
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

var dish := ""                 # the recipe the cookbook is open at

## The cookbook: one recipe laid out at the top, and all the others below it.
func _kitchen() -> void:
	G.new_recipes()
	var list: Array = G.RECIPES.filter(func(r): return r.has("need"))
	var known: Array = list.filter(func(r): return G.knows(r))
	if G.recipe(dish).is_empty() or not G.knows(G.recipe(dish)):
		var ready := known.filter(func(r): return G.can_cook(r))
		dish = (ready if not ready.is_empty() else known)[0]["id"]
	_recipe_page(G.recipe(dish))
	_row("Pantry snack", "Bread and jam. Free once a day. Fun +6.", [["Eat", func(): G.pantry_snack(), G.pantry_day != G.day]])
	for r in G.RECIPES:
		if r.has("cost"):
			_row(r["name"], "%s  ·  Fun +%d" % [r["desc"], int(r["fun"])], [["Order  $%d" % int(r["cost"]), func(): G.cook(r), G.can_cook(r)]])
	_heading("Your cookbook  ·  %d of %d cooked" % [G.cooked.size(), list.size()])
	for q in G.COOKBOOK["rewards"]:
		if G.cooked.size() < int(q[0]):
			_text("The village cookery circle sends %s when you've made %d different dishes." % [G.money_text(float(q[1])), int(q[0])])
			break
	var g := GridContainer.new()
	g.columns = 4
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	for r in known + list.filter(func(r): return not G.knows(r)):
		var id: String = r["id"]
		var k: bool = G.knows(r)
		var small: String = str(r["hint"]) if not k else ("Ready to cook" if G.can_cook(r) else ("Cooked %d times" % int(G.cooked[id]) if int(G.cooked.get(id, 0)) > 1 else ("Cooked once" if G.cooked.has(id) else "Not made yet")))
		var b := _card_button(Vector2(165, 148), k, id == dish)
		b.pressed.connect(func():
			dish = id
			_last_page = ""
			refresh())
		var v := _card_column(b)
		var pic := Dishes.pic(id, 100, k)
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		v.add_child(pic)
		for t in [[r["name"] if k else "? ? ?", 15, INK if k else SOFT], [small, 13, MINT if k and G.can_cook(r) else SOFT]]:
			var l := _label(t[0], t[1], t[2])
			l.add_theme_font_override("font", serif)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(l)
		g.add_child(b)
	content.add_child(g)

## "eggs", or "egg" when there's only the one.
func _few(things: String, n: int) -> String:
	if n != 1 or not things.ends_with("s"):
		return things
	for q in [["toes", "to"], ["ies", "y"], ["s", ""]]:
		if things.ends_with(q[0]):
			return things.trim_suffix(q[0]) + q[1]
	return things

func _recipe_page(r: Dictionary) -> void:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", _frame(UI.PAPER, UI.BUTTER_DK, 3, 20, 14))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 16)
	pc.add_child(hb)
	var pic := Dishes.pic(r["id"], 190)
	pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(pic)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(v)
	v.add_child(_head(r["name"], 23, INK))
	v.add_child(_label(r["desc"], 14, SOFT))
	var need := HFlowContainer.new()
	need.add_theme_constant_override("h_separation", 7)
	need.add_theme_constant_override("v_separation", 5)
	v.add_child(need)
	for k in r["need"]:
		var n := int(r["need"][k])
		var have: int = G.fish_count() if k == "fish" else int(G.inv.get(k, 0))
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UI.box(Color("e3efd2") if have >= n else Color("f9dcd3"), 12, 9, 2))
		chip.add_child(_label("%d %s  (%d)" % [n, "any fish" if k == "fish" else _few(String(G.ITEMS[k]["name"]).to_lower(), n), have], 14, INK))
		need.add_child(chip)
	v.add_child(_label("Fun +%d" % G.meal_fun(r), 15, INK))
	if r.has("perk"):
		var p: Dictionary = G.COOKBOOK["perks"][r["perk"]]
		var pl := _label("%s for %d hours: %s" % [p["name"], G.meal_hours(r), String(p["desc"])], 14, ACCENT_HI)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(pl)
	var bs := HBoxContainer.new()
	bs.add_theme_constant_override("separation", 8)
	v.add_child(bs)
	var box := int(G.COOKBOOK["lunchbox"])
	for q in [["Cook", false, G.can_cook(r)], ["Pack for later  %d/%d" % [G.lunch.size(), box], true, G.can_cook(r) and G.lunch.size() < box]]:
		var b := Button.new()
		b.text = q[0]
		b.disabled = not q[2]
		b.focus_mode = Control.FOCUS_NONE
		var pack: bool = q[1]
		if pack:
			UI.style_button(b, "sage")
		b.pressed.connect(func():
			G.cook(r, pack)
			refresh())
		bs.add_child(b)
	content.add_child(pc)

func _card_button(size: Vector2, on: bool, lit: bool = false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = size
	b.disabled = not on
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(st, _frame(UI.PAPER if st != "hover" and not lit else Color("fdf0cf"), ACCENT if st in ["hover", "focus"] or lit else UI.EDGE, 2, 18, 10))
	return b

func _card_column(b: Button) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", -2)
	b.add_child(v)
	return v

## Rearranging the farmhouse, what's in the attic, and the catalogue.
func _furniture() -> void:
	var up: bool = main.room == main.loft
	var arr: Arrange = main.loft.arrange if up else main.home.arrange
	var here: bool = main.indoors and (main.room == main.home or up and G.loft_done)
	_row("Move things about", "Look at a piece and press %s to pick it up. Turn it with %s, and change its colour with %s." % [G.k("E"), G.k("R"), G.k("Q")], [["Start", func():
		close_modal()
		arr.start(), here]])
	if up and G.loft_done:
		_row("Wallpaper: %s" % G.loft_style()["name"], "Swap in any paper you've bought at the Weaving Shed in the village.", [["Change", func(): G.next_loft_paper(), true]])
	if not G.attic.is_empty():
		_heading("In the attic")
		_cards(range(G.attic.size()).map(func(k: int) -> Array:
			var d := G.furniture(G.attic[k]["id"])
			return [d, "Carry it down", here, func():
				close_modal()
				arr.fetch(k)]))
	var extra := G.home_extra()
	for g in [["floor", "The catalogue"], ["rug", "Rugs"], ["wall", "For the walls"]]:
		_heading(g[1])
		if g[0] == "floor":
			_text("Every %d extra pieces you put out add a little comfort. You have %d so far." % [int(G.FURNITURE["per_comfort"]), extra])
		var list := []
		for d in G.FURNITURE["pieces"]:
			var pr := int(d["price"])
			if d["kind"] == g[0] and pr > 0:
				var id: String = d["id"]
				list.append([d, G.money_text(pr), G.money >= pr, func():
					if G.buy_furniture(id):
						if here:
							close_modal()
							arr.fetch(G.attic.size() - 1)
						else:
							refresh()])
		_cards(list)

## The loft, before you've done it up.
func _loft() -> void:
	modal_title.text = "The Room Under the Roof"
	_tabs([])
	_text("Your grandmother kept her boxes up here, and something tall under a sheet. With a good sweep, a lick of paint and a few boards, it would make a lovely bedroom.", 17, INK)
	_text("You get a canopy bed, a rug, a beanbag and your grandmother's telescope, and room for %d pieces of your own." % int(G.LOFT["full"]))
	_row("Do up this room  ·  %s and %d lumber" % [G.money_text(float(G.LOFT["price"])), int(G.LOFT["wood"])], "You have %s and %d lumber. Home comfort +2." % [G.money_text(), G.wood],
		[["Do it up", func():
			if G.do_loft():
				close_modal(), G.can_do_loft()]])

## The telescope: what do tonight's stars make?
func _stars() -> void:
	modal_title.text = "Your Star Book"
	_tabs(["Tonight", "The book"])
	var all: Array = G.LOFT["stars"]
	if cur_tab == "The book":
		_text("You know %d of %d star pictures. Each season has three of its own." % [G.sky.size(), all.size()])
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		content.add_child(grid)
		for p in all:
			var got: bool = p["id"] in G.sky
			var v := VBoxContainer.new()
			v.add_child(StarPicture.make(p, Vector2(156, 128), got, got))
			var l := _head(p["name"] if got else String(["Spring", "Summer", "Autumn", "Winter"][int(p["season"])]), 14, INK if got else SOFT)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
			grid.add_child(v)
		return
	var why := G.sky_trouble()
	if why != "":
		_text(why, 17, INK)
		_text("You know %d of %d star pictures." % [G.sky.size(), all.size()])
		return
	var p := G.sky_tonight()
	if p.is_empty():
		var found: Array = all.filter(func(x): return x["id"] == (G.sky[-1] if not G.sky.is_empty() else ""))
		if G.sky_day == G.day and not found.is_empty():
			_star_frame(found[0], true)
			_text("%s. %s" % [found[0]["name"], found[0]["line"]], 17, INK)
			_text("That's tonight's. There may be another tomorrow.")
		else:
			_text("You know every picture in the %s sky." % G.season_name().to_lower(), 17, INK)
			_row("Look anyway", "They're still beautiful.", [["Look up", func():
				G.sky_gaze()
				close_modal(), true]])
		return
	_star_frame(p, false)
	_text("What do these stars make? A wrong guess doesn't matter: look again.", 16, INK)
	var words: Array = [p["name"]] + p["not"]
	words.sort()
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	for w in words:
		var b := Button.new()
		b.text = w
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			G.sky_guess(p, w)
			refresh())
		h.add_child(b)
	content.add_child(h)

func _star_frame(p: Dictionary, drawn: bool) -> void:
	var c := CenterContainer.new()
	c.add_child(StarPicture.make(p, Vector2(460, 290), true, drawn))
	content.add_child(c)

## A patch of night sky with a star picture in it, its lines drawn in once you know it.
class StarPicture extends Control:
	var pic := {}
	var stars := true
	var drawn := false
	static func make(p: Dictionary, size: Vector2, with_stars: bool, lines: bool) -> StarPicture:
		var s := StarPicture.new()
		s.pic = p
		s.stars = with_stars
		s.drawn = lines
		s.custom_minimum_size = size
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return s
	func _draw() -> void:
		var sb := UI.box(Color("33406e") if stars else Color("8d93b0"), 16)
		draw_style_box(sb, Rect2(Vector2.ZERO, size))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(pic["id"])
		if not stars:
			draw_string(UI.round_font(), Vector2(0, size.y * 0.62), "?", HORIZONTAL_ALIGNMENT_CENTER, size.x, int(size.y * 0.42), Color("c8cce0"))
			return
		var big := size.y > 200.0
		for i in range(60 if big else 18):
			draw_circle(Vector2(rng.randf_range(10, size.x - 10), rng.randf_range(10, size.y - 10)), rng.randf_range(0.6, 1.3) * (1.0 if big else 0.7), Color(1, 1, 1, rng.randf_range(0.25, 0.6)))
		var k := minf(size.x, size.y) * 0.98
		var o := (size - Vector2.ONE * k) * 0.5
		if drawn:
			for l in pic["lines"]:
				for i in range(l.size() - 1):
					draw_line(o + Vector2(l[i][0], l[i][1]) * k, o + Vector2(l[i + 1][0], l[i + 1][1]) * k, Color(0.97, 0.86, 0.55, 0.75), 3.0 if big else 1.6, true)
		for l in pic["lines"]:
			for q in l:
				var at := o + Vector2(q[0], q[1]) * k
				var r := rng.randf_range(3.4, 5.2) * (1.0 if big else 0.5)
				draw_circle(at, r * 2.0, Color(1.0, 0.93, 0.7, 0.18))
				draw_circle(at, r, Color("fff6d8"))

## The garden: move what's out, fetch things from the shed, and the catalogue.
func _garden() -> void:
	modal_title.text = "Your Garden"
	_tabs(["Flowers and green", "Sit and rest", "Paths and fences", "Water and light", "Fun things"])
	var plot: Plot = main.garden.plot
	_row("Move things about", "Look at a piece and press %s to pick it up. Turn it with %s, and change its colour with %s." % [G.k("E"), G.k("R"), G.k("Q")], [["Start", func():
		close_modal()
		plot.start(), not G.garden.is_empty()]])
	if not G.shed.is_empty():
		_heading("In the shed")
		_cards(range(G.shed.size()).map(func(k: int) -> Array:
			return [G.furniture(G.shed[k]["id"]), "Bring it out", true, func():
				close_modal()
				plot.fetch(k)]))
	_heading("The garden catalogue")
	_text("Put things anywhere on your own land. Every %d pieces make home a little more comfortable. You have %d out." % [int(G.GARDEN["per_comfort"]), G.garden.size()])
	var list := []
	for id in GARDEN_TABS[cur_tab]:
		var d := G.furniture(id)
		var pr := int(d["price"])
		list.append([d, G.money_text(pr), G.money >= pr, func():
			if G.buy_furniture(d["id"]):
				close_modal()
				plot.fetch(G.shed.size() - 1)])
	_cards(list)

## The food and prize stalls at the village festival.
func _festival() -> void:
	modal_title.text = String(G.fest()["name"])
	_tabs(["Food", "Prizes", "What's on"])
	match cur_tab:
		"Food":
			_keeper("bakery", "Something warm, something sweet, or something of each?")
			for t in G.fest()["foods"]:
				_treat(t)
		"Prizes":
			_text("You have %d ticket%s. Win more at the games and the dance. They keep till next time!" % [G.tickets, "" if G.tickets == 1 else "s"])
			for p in G.FEST["prizes"]:
				var n := int(p["tickets"])
				_row(G.prize_name(p), p["desc"], [["%d tickets" % n, func(): G.buy_prize(p), G.tickets >= n]])
		"What's on":
			_text(String(G.fest()["line"]) + " Open until %s." % G.clock_text(float(G.FEST["close"]) * 60.0))
			for k in G.FEST["games"]:
				var g: Dictionary = G.FEST["games"][k]
				var best := int(G.fest_best.get(k, 0))
				_row(g["name"], g["how"], [], ("Best: %d" % best) if best > 0 else ("$%d" % int(g["price"]) if int(g["price"]) > 0 else "Free"))
			_row("Sky lanterns", "From %s, by the fountain." % G.clock_text(float(G.FEST["lanterns"]) * 60.0), [], "Sent" if G.fest_today()["lantern"] else "")

var glass_pot := -1       # the empty pot you were standing at

## The potting bench: what's growing, new saplings, and comforts for the greenhouse.
func _glass() -> void:
	modal_title.text = "Your Greenhouse"
	_tabs(["Your pots", "Saplings", "Comforts"])
	var room := G.pots.filter(func(p): return p.is_empty()).size()
	match cur_tab:
		"Your pots":
			_text("The beds grow any crop in any season. The big pots round the edge grow fruit that ripens again and again, all year round, and looks after itself.")
			if room == G.pots.size():
				_row("Ten empty pots", "Lemons, figs, bananas and more.", [["Choose a sapling", func(): cur_tab = "Saplings", true]])
			for i in range(G.pots.size()):
				var p: Dictionary = G.pots[i]
				if p.is_empty():
					continue
				var d: Dictionary = G.GLASS["plants"][p["k"]]
				var n := G.pot_wait(i)
				_row(d["name"], "%d %s ready to pick!" % [G.pot_fruit(p["k"]), d["fruit"]] if n == 0 else "%d %s %s." % [G.pot_fruit(p["k"]), d["fruit"], "tomorrow" if n == 1 else "in %d nights" % n],
					[["Pick", func(): G.pick_pot(i), n == 0], ["Dig up", func(): G.dig_pot(i), true]])
			if room > 0 and room < G.pots.size():
				_row("%d empty pot%s" % [room, "" if room == 1 else "s"], "Room for something new.", [["Choose a sapling", func(): cur_tab = "Saplings", true]])
		"Saplings":
			_text("Empty pots: %d of %d. Each plant goes straight into a pot." % [room, G.pots.size()] if room > 0 else "All ten pots are full. Dig one up first, and get half its price back.")
			for k in G.GLASS["plants"]:
				var d: Dictionary = G.GLASS["plants"][k]
				_row("%s  ·  %s" % [d["name"], G.money_text(float(d["price"]))], "%s\n%d %s every %d nights, first after %d. They sell for %s each." % [d["desc"], G.pot_fruit(k), d["fruit"], int(d["every"]), int(d["first"]), G.money_text(G.price(k))],
					[["Plant", func():
						G.plant_pot(k, glass_pot)
						glass_pot = -1, room > 0 and G.money >= float(d["price"])]])
		"Comforts":
			for x in G.GLASS["extras"]:
				var own: bool = x["id"] in G.glass_extras
				_row(x["name"], x["desc"], [["Yours" if own else "Buy  " + G.money_text(float(x["price"])), func(): G.buy_glass_extra(x["id"]), not own and G.money >= float(x["price"])]])

const GARDEN_TABS := {
	"Flowers and green": ["roundbed", "longbed", "barrel", "barrow", "rosearch", "hedge", "topball", "topbunny", "toadstools", "pumpkins"],
	"Sit and rest": ["gbench", "deckchair", "hammock", "gswing", "gtable", "blanket", "gazebo"],
	"Paths and fences": ["picket", "stones", "paving", "decking"],
	"Water and light": ["lamp", "strings", "firepit", "fountain", "lilypool", "well", "crystals"],
	"Fun things": ["gnome", "flamingo", "pinwheel", "scare", "birdtable", "sbath", "sundial", "kennel", "henstatue", "windmill", "beachbrolly"]}

## Picture cards, three to a row: [piece, small text, can press, what it does].
func _cards(list: Array) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	for c in list:
		var b := _card_button(Vector2(222, 176), c[2])
		b.tooltip_text = c[0]["desc"]
		var v := _card_column(b)
		var pic := TextureRect.new()
		pic.texture = load("res://icons/furniture/%s.png" % c[0]["id"])
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(pic)
		for q in [[c[0]["name"], 17, INK], [c[1], 15, MINT if c[2] else SOFT]]:
			var l := _label(q[0], q[1], q[2])
			l.add_theme_font_override("font", serif)
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		if not c[2]:
			pic.modulate.a = 0.6
		var act: Callable = c[3]
		b.pressed.connect(func(): act.call())
		g.add_child(b)
	content.add_child(g)

func _coop() -> void:
	modal_title.text = "Chicken Coop"
	_tabs([])
	_text("%d hens live here. Each lays an egg every morning if fed (1 feed or 1 wheat each)." % G.chickens)
	_row("Collect eggs", "%d eggs waiting in the nests." % G.eggs_wait, [["Collect", func(): G.collect_eggs(), G.eggs_wait > 0]])
	_row("Spend time with the hens", "Once a day. Fun +%d." % (16 if G.has_skill("gentle_hands") else 8), [["Cuddle", func(): G.pet_hens(), G.chickens > 0 and G.hens_day != G.day]])
	_row("Feed bin", "%d scoops of feed  ·  %d wheat in storage" % [G.feed, int(G.inv["wheat"])], [])

func _barn() -> void:
	modal_title.text = "Dairy Barn"
	_tabs([])
	if G.cows == 0:
		_text("The barn is empty. Buy dairy cows at Rosa's stand. Each gives a bottle of milk every morning when fed.")
	else:
		_text("%d cows live here. Each eats 2 feed or 2 corn a day and gives a bottle of milk." % G.cows)
	_row("Collect milk", "%d bottles waiting." % G.milk_wait, [["Collect", func(): G.collect_milk(), G.milk_wait > 0]])
	_row("Brush the cows", "Once a day. Fun +%d." % (20 if G.has_skill("gentle_hands") else 10), [["Brush", func(): G.brush_cows(), G.cows > 0 and G.cows_day != G.day]])
	_row("Feed bin", "%d scoops of feed  ·  %d corn in storage" % [G.feed, int(G.inv["corn"])], [])

func _sty() -> void:
	modal_title.text = "Pig Sty"
	_tabs([])
	if G.pigs == 0:
		_text("The sty is empty. Buy pigs at Rosa's stand. Fed pigs sniff out valuable truffles overnight.")
	else:
		_text("%d pigs live here. Each eats 2 feed a day, or 2 potatoes, carrots or pumpkins from storage, and may dig up a truffle." % G.pigs)
	_row("Collect truffles", "%d truffles waiting  ·  $%.0f each today" % [G.truffle_wait, G.price("truffle")], [["Collect", func(): G.collect_truffles(), G.truffle_wait > 0]])
	_row("Scratch the pigs", "Once a day. Fun +%d." % (20 if G.has_skill("gentle_hands") else 10), [["Scratch", func(): G.scratch_pigs(), G.pigs > 0 and G.pigs_day != G.day]])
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
	_row("Visit the flock", "Once a day. Fun +%d." % (16 if G.has_skill("gentle_hands") else 8), [["Pet", func(): G.pet_sheep(), G.sheep > 0 and G.sheep_day != G.day]])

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

func open_help() -> void:
	# while a lesson is on, straight to its video
	if main.tour.on():
		show_lesson(main.tour.current())
	else:
		open("help")

func _help() -> void:
	modal_title.text = "How to play"
	_tabs(["Videos", "In words"])
	if cur_tab == "In words":
		_help_body()
	else:
		_library()

# ---------------- lessons ----------------
var lesson_id := ""
var from_library := false
var video: VideoStreamPlayer

func show_lesson(id: String) -> void:
	lesson_id = id
	from_library = false
	open("lesson")

func _stop_video() -> void:
	if is_instance_valid(video):
		video.stop()
		video.queue_free()
	video = null

func _tour_welcome() -> void:
	modal_title.text = "Welcome to Willowmere Acres!"
	_tabs([])
	_asker("rosa", "Rosa, from the market stand", "There you are! Your grandmother's farm is yours now, and I'm so glad. Shall I show you how everything works?" if G.day < 2 else "You've got on so well here! But I never did show you round properly. Shall I? It only takes a few minutes.")
	if G.day < 2:
		_text("You have %s, some wheat and potato seeds, two hens and a trusty tractor." % G.money_text(), 17, INK)
	_row("Yes, show me round", "Short videos, one thing at a time, and you try each one yourself. Rosa has a present for you at the end.", [["Let's go!", func(): main.tour.begin(), true, true]])
	_row("I'll find my own way", "You can watch the videos whenever you like: press %s." % G.k("H"), [["Start farming", func(): close_modal(), true]])

func _tour_done() -> void:
	modal_title.text = "You're a farmer now!"
	_tabs([])
	var g: Dictionary = G.TUTORIAL["gift"]
	_asker("rosa", "Rosa", "Look at you go! Your grandmother would be so proud. Here's a little something to get you started: %s and %d %s seeds." % [G.money_text(float(g["money"])), int(g["n"]), g["seeds"]])
	_text("There's plenty more to find in the valley. These have videos too:", 17, INK)
	_library(true)
	_row("Off you go", "", [["Back to the farm", func(): close_modal(), true, true]])

## All the videos, as a page of pictures to press. rest: only those the tour didn't show.
func _library(rest: bool = false) -> void:
	if not rest:
		var st := int(G.tour.get("step", 0))
		if main.started and not title_scr.visible and not main.tour.on():
			var again: bool = st >= main.tour.ids().size() or st == 0
			_row("Rosa's tour", "Learn one thing at a time and try it yourself.", [["Start the tour" if again else "Carry on", func():
				if again:
					main.tour.begin()
				else:
					G.tour["on"] = true
					show_lesson(main.tour.current()), true]])
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	content.add_child(grid)
	for id in G.TUTORIAL["lessons"]:
		if id == "sleep" or (rest and id in main.tour.ids()):
			continue
		var l: Dictionary = main.tour.lesson(id)
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(218, 158)
		b.pressed.connect(func():
			lesson_id = id
			from_library = true
			cur_kind = "lesson"
			cur_tab = ""
			refresh())
		grid.add_child(b)
		var v := VBoxContainer.new()
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		v.add_theme_constant_override("separation", 5)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		b.add_child(v)
		var frame := _rounded(Vector2(200, 112), 12)
		v.add_child(frame)
		frame.add_child(_poster(l["video"]))
		var t := _head(l["title"], 15, INK)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		_ignore_mouse(v)

func _rounded(size: Vector2, r: int) -> Panel:
	var f := Panel.new()
	f.custom_minimum_size = size
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	f.add_theme_stylebox_override("panel", UI.box(Color.WHITE, r))
	return f

func _poster(name: String) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://videos/%s.jpg" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return t

func _lesson() -> void:
	var l: Dictionary = main.tour.lesson(lesson_id)
	var ic: String = l.get("icon", "leaf")
	modal_icon.texture = load("res://icons/%s.png" % ic)
	modal_icon.modulate = UI.icon_col(ic)
	modal_title.text = String(l["title"])
	_tabs([])
	var frame := _rounded(Vector2(640, 360), 20)
	content.add_child(frame)
	frame.add_child(_poster(l["video"]))
	video = VideoStreamPlayer.new()
	video.stream = load("res://videos/%s.ogv" % l["video"])
	video.expand = true
	video.loop = true
	video.volume = 0.0
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.add_child(video)
	video.play()
	var say := _text(String(l["say"]), 16, INK)
	say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var ks := HFlowContainer.new()
	ks.alignment = FlowContainer.ALIGNMENT_CENTER
	ks.add_theme_constant_override("h_separation", 22)
	for kv in l["pad" if G.pad else "keys"]:
		ks.add_child(_keybox(String(kv[0]), String(kv[1])))
	content.add_child(ks)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	content.add_child(hb)
	if from_library:
		_plain_btn(hb, "Back to the videos", func():
			cur_kind = "help"
			cur_tab = "Videos"
			refresh(), true)
	else:
		_plain_btn(hb, "Let me try!", func(): close_modal(), true)
		_plain_btn(hb, "Skip this one", func(): main.tour.skip(), false)
		_plain_btn(hb, "Stop the tour", func():
			main.tour.stop()
			close_modal()
			G.say("You can carry on any time: press %s." % G.k("H")), false)

func _plain_btn(to: Control, text: String, act: Callable, main_one: bool) -> void:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	if main_one:
		UI.style_button(b, "sage", 18)
	b.pressed.connect(act)
	to.add_child(b)

# the card that says what to try, under the date and money
var tour_card: PanelContainer
var tour_title: Label
var tour_task: Label
var tour_bar: ProgressBar
var tour_way: Control
var tour_far: Label
var tour_keys: Label

class Compass extends Control:
	var turn := 0.0
	func _draw() -> void:
		draw_set_transform(size * 0.5, turn)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -10), Vector2(8, 8), Vector2(0, 4), Vector2(-8, 8)]), Color("e0705e"))

func _build_tour_card(into: VBoxContainer) -> void:
	tour_card = PanelContainer.new()
	tour_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tour_card.add_theme_stylebox_override("panel", UI.card(18, 13, 9, 0.95))
	into.add_child(tour_card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	tour_card.add_child(v)
	tour_title = _head("", 13, ACCENT_HI)
	v.add_child(tour_title)
	tour_task = _head("", 17, INK)
	tour_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tour_task.custom_minimum_size = Vector2(216, 0)
	v.add_child(tour_task)
	tour_bar = UI.bar(UI.SAGE, 8)
	tour_bar.custom_minimum_size = Vector2(216, 8)
	v.add_child(tour_bar)
	var h := _hbox(6)
	v.add_child(h)
	tour_way = Compass.new()
	tour_way.custom_minimum_size = Vector2(22, 22)
	h.add_child(tour_way)
	tour_far = _label("", 14, SOFT)
	h.add_child(tour_far)
	tour_keys = _label("", 13, SOFT)
	v.add_child(tour_keys)

func _update_tour_card() -> void:
	tour_card.visible = main.tour.on() and not modal.visible
	if not tour_card.visible:
		return
	var l: Dictionary = main.tour.lesson(main.tour.current())
	var task: Dictionary = l["task"]
	var done: int = main.tour.got()
	tour_title.text = "ROSA'S TOUR  ·  %d OF %d" % [int(G.tour["step"]) + 1, main.tour.ids().size()]
	tour_task.text = "Well done!" if done >= int(task["n"]) else String(task["text"])
	tour_bar.max_value = int(task["n"])
	tour_bar.value = done
	tour_bar.visible = int(task["n"]) > 1
	var way: Dictionary = main.tour.bearing()
	(tour_way.get_parent() as Control).visible = not way.is_empty()
	if not way.is_empty():
		tour_far.text = "%d steps that way" % way["far"]
		tour_way.turn = way["turn"]
		tour_way.queue_redraw()
	tour_keys.text = "%s: watch the video again" % G.k("H")

const PAD_HELP := "Left stick: walk or drive  ·  Click the left stick: jog  ·  Right stick: look around (click it to see your farmer)\nX: interact, get in or out of the tractor\nA: use tool on the plot you look at  ·  In the tractor: raise or lower the implement\nHold LT: item wheel. Point with a stick and let go (in the tractor: implements)\nLB / RB: previous or next tool  ·  Y: next seed or fertilizer  ·  Select: skills  ·  D-pad up: how-to videos  ·  D-pad down: whistle for your horse (in the saddle, A: jump)  ·  Start: settings, save and this help"

func _help_body() -> void:
	_text("Grow crops, raise animals and make the place your own. Keep your Fun up and you'll be Joyful, which gets you better prices.", 17, INK)
	_heading("Controls")
	_text(PAD_HELP if G.pad else "WASD or arrow keys: walk or drive  ·  Mouse: look around  ·  V: first or third person\nE or right click: interact, get in or out of the tractor\nSpace or left click: use tool on the plot you look at  ·  Mouse wheel: previous or next tool  ·  In the tractor: raise or lower the implement\nHold Tab: item wheel. Point at a tool, seed or fertilizer and let go (in the tractor: implements)\n1 to 5: quick-pick a tool  ·  Q: next seed or fertilizer  ·  K: skills  ·  Shift: jog  ·  R: whistle for your horse (in the saddle, Shift: gallop, Space: jump)  ·  H: this help  ·  F5: save  ·  Esc: settings or close menus", 16, INK)
	_heading("Farming")
	_text("1. Plow or hoe the meadow into soil.\n2. Sow seeds that are in season.\n3. Water (or let it rain). Watered crops grow twice as fast.\n4. Harvest when golden: by hand, or with the harvester header. Unload the hopper next to the silo.\n5. Sell at Rosa's stand. Refuel at the red pump by the silo.\nWinter frost kills crops outdoors (not in a greenhouse). Use winter to chop wood, build, fish and care for your animals.", 16, INK)
	_heading("Life")
	_text("Your house: sleep, nap, cook, read, decorate and paint. The coop and barn: collect eggs and milk. The pig sty: truffles. The sheep meadow: shear wool. The pond: fish. If you stay up past 2am, you'll doze off where you stand and wake up late.", 16, INK)
	_heading("Upstairs")
	_text("The stairs by the kitchen table lead to a dusty room under the roof. Do it up and you have a second room to furnish from the same catalogue. After 7pm, look through the telescope: on a clear night there's a new star picture to name, three in every season.", 16, INK)
	_heading("Birthdays")
	_text("Everyone in the valley has a birthday, with a party on the green by the market from 10am to 6pm. Sing, share the cake, and bring a present: it counts double that day. The Friends page in your journal has the dates, and hints about the one thing each neighbour loves best. Set your own birthday at the mirror at home.", 16, INK)
	_heading("The village")
	_text("Take the signpost at the end of the road to Willowmere, a quarter of an hour away. Each shop asks for one thing from the farm every day and pays half as much again as the market. Have a bun at the bakery or a bowl of Arlo's soup, choose new wallpaper, rugs and quilts at the Weaving Shed, answer Mr. Penhallow's question, and make a wish in the fountain. The museum shows off the bugs, sketches, fish and buried finds you bring. Shops are open from 9 to 5. After half past six everybody's at the inn, singing.", 16, INK)
	_heading("The village festival")
	_text("On day 3 of every season the whole village is out in the square, from 11am to 10pm. Win tickets at ring toss, hook-a-duck and the strength tester, or join the dance in front of the stage, and swap them at the prize stall. Tickets keep until next time. From 7pm, send up a sky lantern by the fountain.", 16, INK)
	_heading("Visitors")
	_text("Every few days a neighbour drops in. They wait by your porch with a present, love to be shown round, and stay for tea in the garden. Friends you know well can be asked round for tomorrow: talk to them at the market. If you're out, they leave a note in the mailbox.", 16, INK)
	_heading("Woodcutting and building")
	_text("Fell grown trees in the woodlot southwest of the fields: look at one and press %s a few times. Bring the lumber to the workbench in the woodshed east of the house to build a picnic table, compost bin, beehives, a wood stove and a greenhouse that grows any crop all year." % G.k("E"), 16, INK)
	_heading("The greenhouse")
	_text("Any crop grows in the beds in any season. Around the walls are ten big pots: buy a fruit tree at the potting bench, or by looking at an empty pot, and it fruits again and again, winter too. The bench also sells comforts: misters that water the beds, warm pipes, a peacock chair, and butterflies.", 16, INK)

# ---------------- settings menu (Esc) ----------------
func _menu() -> void:
	modal_title.text = "Settings"
	_tabs(["Controls", "Graphics", "Audio", "Game", "How to play"])
	match cur_tab:
		"How to play":
			_library()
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
		sv.text = "Save"
		sv.focus_mode = Control.FOCUS_NONE
		sv.pressed.connect(func():
			main.save_now()
			refresh())
		if cur_tab != "Game":
			hb.add_child(sv)
		var res := Button.new()
		res.text = "Resume"
		res.focus_mode = Control.FOCUS_NONE
		res.pressed.connect(close_modal)
		hb.add_child(res)
		var sq := Button.new()
		sq.text = "Save & quit"
		sq.focus_mode = Control.FOCUS_NONE
		sq.pressed.connect(func():
			if main.save_now("auto"):
				get_tree().quit())
		hb.add_child(sq)
		content.add_child(hb)

const PAD_CONTROLS := [
	["On foot", [["Left stick", "Walk  (click it to jog)"], ["Right stick", "Look around  (click it to switch first / third person)"],
		["X", "Interact, talk, get in the tractor"], ["A", "Use what's in your hand on the plot you look at"],
		["Hold LT", "Item wheel: point with a stick, let go"], ["LB / RB", "Previous / next tool"], ["Y", "Next seed or fertilizer"], ["D-pad left", "Eat your packed lunch"], ["D-pad right", "Decorate the garden"], ["D-pad down", "Whistle for your horse"], ["D-pad up", "How-to videos"]]],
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
			["Hold Tab", "Item wheel: point and let go"], ["1 - 5", "Quick-pick a tool"], ["Q", "Next seed or fertilizer"], ["F", "Eat your packed lunch"], ["R", "Whistle for your horse"], ["G", "Decorate the garden"]]],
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
			p.add_theme_stylebox_override("panel", UI.keycap())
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

## Everything a bit bigger on a handheld's little screen. The journal fills the page as it is.
func _text_size() -> void:
	get_window().content_scale_factor = 1.0 if journal.visible else 1.15

func _set_fps(n: int) -> void:
	G.fps = n
	Engine.max_fps = n
	G.save_settings()

func _set_steady(on: bool) -> void:
	G.steady = on
	G.save_settings()
	main.apply_gfx()

func _menu_graphics() -> void:
	var desc := ["Fastest, and longest on the battery.", "The best balance for handhelds.", "A sharper picture, and shadows further out.", "Everything on, for the fastest handhelds."] if Lean.wanted() else ["Fastest. Fewer grass tufts, basic shadows.", "Balanced for older PCs.", "Soft shadows, reflections, light shafts, depth of field.", "Everything on: densest grass, sharpest long shadows."]
	var qb := []
	for i in range(4):
		qb.append([G.GFX_NAMES[i], _set_gfx.bind(i), true, G.gfx == i])
	_row("Quality", desc[G.gfx], qb)
	if Lean.wanted():
		_row("Frame rate", "60 is smooth and easy on the battery. 120 is smoother still, and uses more of it.", [["30", _set_fps.bind(30), true, G.fps == 30], ["60", _set_fps.bind(60), true, G.fps == 60], ["120", _set_fps.bind(120), true, G.fps == 120]])
		_row("Keep it steady", "Softens the picture a touch whenever the game would slow down.", [["On", _set_steady.bind(true), true, G.steady], ["Off", _set_steady.bind(false), true, not G.steady]])
		return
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
	if main.started and not title_scr.visible:
		_row("Your farmer", "Skin, hair, hats and clothes. There's a mirror by the bed in the farmhouse too.", [["Change your look", func(): open("look"), true]])
	_row("Save now", when + ("" if G.pad else "  Shortcut: F5."), [["Save", func(): main.save_now(), main.started and not title_scr.visible]])

func _menu_audio() -> void:
	for a in [["Master", "vol_master", "Everything"], ["Music", "vol_music", "The band: a tune for every season"], ["Ambience", "vol_amb", "Wind, rain, birds, frogs and crickets"], ["Effects", "vol_sfx", "Footsteps, tools, animals, voices and menus"]]:
		var pc := PanelContainer.new()
		var rs := _frame(UI.PAPER, UI.EDGE, 2, 16, 14)
		pc.add_theme_stylebox_override("panel", rs)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 16)
		pc.add_child(hb)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", -2)
		vb.custom_minimum_size = Vector2(260, 0)
		hb.add_child(vb)
		var tl := _label(a[0], 18, INK)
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
		var track := UI.box(UI.TRACK, 5)
		track.content_margin_top = 5
		track.content_margin_bottom = 5
		sl.add_theme_stylebox_override("slider", track)
		var fill := UI.box(UI.SAGE, 5)
		fill.content_margin_top = 5
		fill.content_margin_bottom = 5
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
	# a sunny glow behind the words; the farm shows through everywhere else
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(1.0, 0.94, 0.78, 0.62))
	gr.set_color(1, Color(1.0, 0.94, 0.78, 0.0))
	gt.gradient = gr
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.62, 0)
	grad.texture = gt
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title_scr.add_child(grad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	v.grow_vertical = Control.GROW_DIRECTION_BOTH
	v.offset_left = 80
	title_scr.add_child(v)
	# plump cream letters with a cocoa outline
	var t := _head("Willowmere Acres", 82, Color("fff6dd"))
	t.add_theme_font_override("font", UI.round_font(700))
	t.add_theme_color_override("font_outline_color", Color("6a4630"))
	t.add_theme_constant_override("outline_size", 22)
	t.add_theme_color_override("font_shadow_color", Color(0.3, 0.17, 0.08, 0.35))
	t.add_theme_constant_override("shadow_offset_y", 6)
	t.add_theme_constant_override("shadow_outline_size", 22)
	v.add_child(t)
	var rib := PanelContainer.new()
	rib.add_theme_stylebox_override("panel", UI.box(Color("c4533f"), 18, 18, 5, Color("a23f2d"), 2))
	rib.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	rib.add_child(_head("A cozy farming life in a quiet green valley", 19, Color.WHITE))
	v.add_child(rib)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	v.add_child(gap)
	continue_btn = _title_btn(v, "Continue", "sage", func(): main.start_game(true))
	new_btn = _title_btn(v, "Start a new farm", "sage", _new_farm)
	_title_btn(v, "How to play", "butter", func(): open("help"))
	_title_btn(v, "Settings", "butter", func(): open("menu", "Controls"))
	_title_btn(v, "Quit", "butter", func(): get_tree().quit())
	var kp := PanelContainer.new()
	kp.add_theme_stylebox_override("panel", UI.card(14, 12, 5, 0.9))
	kp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	title_keys = HBoxContainer.new()
	title_keys.add_theme_constant_override("separation", 18)
	kp.add_child(title_keys)
	v.add_child(kp)
	_title_hints()

var new_btn: Button

func _title_btn(v: VBoxContainer, text: String, kind: String, act: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 54 if kind == "sage" else 48)
	b.add_theme_font_size_override("font_size", 21 if kind == "sage" else 18)
	UI.style_button(b, kind, 20)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	b.pressed.connect(act)
	v.add_child(b)
	return b

func _title_hints() -> void:
	for c in title_keys.get_children():
		c.queue_free()
	var list := [["A", "Choose"], ["Start", "Settings & controls"]] if G.pad else [["Esc", "Settings & controls"]]
	for kv in list:
		title_keys.add_child(_keybox(kv[0], kv[1]))

## Called when the player switches between controller and keyboard/mouse.
func pad_changed() -> void:
	_title_hints()
	close_btn.text = "Close   B" if G.pad else "Close   Esc"
	journal.update_hints()
	if modal.visible:
		refresh()
	else:
		apply_focus()

var new_sure := 0

## Starting over replaces the farm you have, so that takes a second press.
func _new_farm() -> void:
	if not G.has_save() or new_sure > 0:
		new_sure = 0
		main.start_game(false)
		first_look = true
		open("look")
		return
	new_sure = 1
	new_btn.text = "Replace your farm? Press again"
	await get_tree().create_timer(5.0).timeout
	new_sure = 0
	new_btn.text = "Start a new farm"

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
		Wardrobe.now = Wardrobe.tidy(d.get("look"))
		G.look_changed.emit()
		var dn := int(d.get("day", 1))
		continue_btn.text = "Continue  ·  day %d" % dn
	# the big green button is the one you most likely want
	UI.style_button(new_btn, "butter" if G.has_save() else "sage", 20)

func hide_title() -> void:
	title_scr.visible = false
