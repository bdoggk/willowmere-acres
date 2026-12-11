extends Control
## Full-screen farmer journal: character sheet, skill tree and lifetime stats.

const ACCENT := Color("c8423a")
const ACCENT_HI := Color("ff6a5a")
const TEXT := Color(0.93, 0.91, 0.88)
const DIM := Color(0.93, 0.91, 0.88, 0.5)
const FAINT := Color(1, 1, 1, 0.14)
const TABS := [["character", "Character"], ["skills", "Skills"], ["stats", "Stats"]]
const COL_W := 118.0
const ROW_H := 112.0
const NODE := 74.0

var main: Node
var serif: FontVariation
var serif_wide: FontVariation
var serif_italic: SystemFont
var sans: SystemFont
var tab := "skills"
var branch := "seeds"
var sel := "seed_carrot"
var tab_btns := {}
var body: Control
var lv_lbl: Label
var xp_lbl: Label
var xp_bar: ProgressBar
var tree: Control
var node_pos := {}
var hints: HBoxContainer
var tab_keys: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Cinzel", "Trajan Pro", "Cormorant Garamond", "Palatino Linotype", "Book Antiqua", "Georgia", "Times New Roman", "Liberation Serif", "DejaVu Serif", "Noto Serif", "Serif"])
	sf.font_weight = 600
	serif = FontVariation.new()
	serif.base_font = sf
	serif.spacing_glyph = 1
	serif_wide = FontVariation.new()
	serif_wide.base_font = sf
	serif_wide.spacing_glyph = 4
	serif_italic = SystemFont.new()
	serif_italic.font_names = sf.font_names
	serif_italic.font_italic = true
	sans = SystemFont.new()
	sans.font_names = PackedStringArray(["Segoe UI", "Nunito", "Noto Sans", "Helvetica", "Arial", "Sans-Serif"])
	sans.font_weight = 500
	_build_frame()
	visible = false

# ---------------------------------------------------------------- helpers
func _lbl(t: String, size: int, col: Color = TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", font if font else sans)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _line(w: float, col: Color = FAINT) -> ColorRect:
	var r := ColorRect.new()
	r.color = col
	r.custom_minimum_size = Vector2(w, 1)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

func _sb(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.anti_aliasing_size = 1.2
	return s

func _pill_button(text: String) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(230, 46)
	b.add_theme_font_override("font", serif_wide)
	b.add_theme_font_size_override("font_size", 16)
	for st in ["normal", "hover", "pressed", "disabled"]:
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
				bc = Color(1, 1, 1, 0.15)
		var s := _sb(bg, bc, 1, 23)
		s.content_margin_left = 22
		s.content_margin_right = 22
		b.add_theme_stylebox_override(st, s)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))
	return b

func _key(k: String, what: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var p := PanelContainer.new()
	var s := _sb(Color(0, 0, 0, 0.4), Color(1, 1, 1, 0.35), 1, 4)
	s.content_margin_left = 7
	s.content_margin_right = 7
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_lbl(k, 12, TEXT))
	h.add_child(p)
	if what != "":
		var wl := _lbl(what, 13, DIM)
		wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(wl)
	return h

func _icon(name: String, size: float, col: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://icons/%s.png" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size = Vector2(size, size)
	t.modulate = col
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

# ---------------------------------------------------------------- frame
func _build_frame() -> void:
	# cinematic vignette: dark edges, the farmer stays visible in the middle
	var vig := TextureRect.new()
	var gt := GradientTexture2D.new()
	var gr := Gradient.new()
	gr.set_color(0, Color(0.02, 0.02, 0.025, 0.25))
	gr.set_color(1, Color(0.02, 0.02, 0.025, 0.93))
	gr.set_offset(0, 0.25)
	gt.gradient = gr
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.48)
	gt.fill_to = Vector2(1.0, 1.05)
	vig.texture = gt
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vig)
	for side in [0, 1]:
		var sd := TextureRect.new()
		var g2 := GradientTexture2D.new()
		var gg := Gradient.new()
		gg.set_color(0, Color(0.015, 0.015, 0.02, 0.85))
		gg.set_color(1, Color(0.015, 0.015, 0.02, 0.0))
		g2.gradient = gg
		g2.fill_from = Vector2(0.0 if side == 0 else 1.0, 0)
		g2.fill_to = Vector2(1.0 if side == 0 else 0.0, 0)
		sd.texture = g2
		sd.stretch_mode = TextureRect.STRETCH_SCALE
		sd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if side == 0:
			sd.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			sd.offset_right = 560
		else:
			sd.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
			sd.offset_left = -560
		add_child(sd)
	# top bar
	var top := ColorRect.new()
	top.color = Color(0.01, 0.01, 0.015, 0.72)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 58
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	var tl := _line(10)
	tl.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	tl.offset_top = 58
	tl.offset_bottom = 59
	add_child(tl)
	# level emblem + xp
	var lvbox := HBoxContainer.new()
	lvbox.position = Vector2(26, 9)
	lvbox.add_theme_constant_override("separation", 12)
	add_child(lvbox)
	var em := PanelContainer.new()
	em.custom_minimum_size = Vector2(40, 40)
	em.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0.5), ACCENT, 2, 20))
	lv_lbl = _lbl("1", 18, TEXT, serif)
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	em.add_child(lv_lbl)
	lvbox.add_child(em)
	var xv := VBoxContainer.new()
	xv.add_theme_constant_override("separation", 3)
	xv.alignment = BoxContainer.ALIGNMENT_CENTER
	lvbox.add_child(xv)
	xp_lbl = _lbl("", 12, DIM, serif)
	xv.add_child(xp_lbl)
	xp_bar = ProgressBar.new()
	xp_bar.custom_minimum_size = Vector2(190, 4)
	xp_bar.show_percentage = false
	xp_bar.add_theme_stylebox_override("background", _sb(Color(1, 1, 1, 0.12), Color(0, 0, 0, 0), 0, 2))
	xp_bar.add_theme_stylebox_override("fill", _sb(ACCENT, Color(0, 0, 0, 0), 0, 2))
	xv.add_child(xp_bar)
	# tabs
	var tabs := HBoxContainer.new()
	tabs.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tabs.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tabs.offset_top = 8
	tabs.add_theme_constant_override("separation", 34)
	add_child(tabs)
	tab_keys.append(_key("Q", ""))
	tabs.add_child(tab_keys[0])
	for t in TABS:
		var b := Button.new()
		b.text = String(t[1]).to_upper()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", serif_wide)
		b.add_theme_font_size_override("font_size", 17)
		b.custom_minimum_size = Vector2(0, 42)
		var id: String = t[0]
		b.pressed.connect(func(): set_tab(id))
		tabs.add_child(b)
		tab_btns[id] = b
	tab_keys.append(_key("E", ""))
	tabs.add_child(tab_keys[1])
	# bottom hints
	hints = HBoxContainer.new()
	hints.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hints.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hints.offset_left = 30
	hints.offset_bottom = -18
	hints.add_theme_constant_override("separation", 26)
	add_child(hints)
	update_hints()
	body = Control.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_top = 60
	body.offset_bottom = -54
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(body)

## Key hints along the bottom and beside the tabs: keyboard keys, or controller buttons.
func update_hints() -> void:
	for c in hints.get_children():
		c.queue_free()
	var list := [["B", "Back"], ["LB / RB", "Switch tab"], ["D-PAD", "Select skill"], ["LT / RT", "Skill branch"], ["A", "Learn"]] if G.pad \
		else [["ESC", "Back"], ["Q / E", "Switch tab"], ["CLICK", "Select skill"], ["ENTER", "Learn"]]
	for kv in list:
		hints.add_child(_key(kv[0], kv[1]))
	var names := ["LB", "RB"] if G.pad else ["Q", "E"]
	for i in range(tab_keys.size()):
		var lbl: Label = tab_keys[i].get_child(0).get_child(0)
		lbl.text = names[i]

## Controller: moves the selection to the nearest skill in direction dir (y down).
func move_sel(dir: Vector2) -> void:
	if tab != "skills" or not node_pos.has(sel):
		return
	var cur: Vector2 = node_pos[sel]
	var best := ""
	var best_score := INF
	for id in node_pos:
		if id == sel:
			continue
		var d: Vector2 = node_pos[id] - cur
		var along := d.dot(dir)
		if along <= 1.0:
			continue
		# prefer skills straight ahead over ones off to the side
		var score := along + absf(d.cross(dir)) * 2.0
		if score < best_score:
			best_score = score
			best = id
	if best != "":
		select_skill(best)

## Controller: previous or next skill branch (selects that branch's first skill).
func cycle_branch(d: int) -> void:
	if tab != "skills":
		return
	var ids := []
	for br in G.BRANCHES:
		ids.append(br[0])
	branch = ids[(ids.find(branch) + d + ids.size()) % ids.size()]
	for k in G.SKILLS:
		if G.SKILLS[k]["branch"] == branch and G.SKILLS[k]["req"] == "":
			sel = k
			break
	refresh()

# ---------------------------------------------------------------- state
func open_journal(start_tab: String = "") -> void:
	if start_tab != "":
		tab = start_tab
	visible = true
	refresh()

func close_journal() -> void:
	visible = false

func cycle_tab(d: int) -> void:
	var ids := []
	for t in TABS:
		ids.append(t[0])
	set_tab(ids[(ids.find(tab) + d + ids.size()) % ids.size()])

func set_tab(id: String) -> void:
	tab = id
	refresh()

func select_skill(id: String) -> void:
	sel = id
	refresh()

func learn_selected() -> void:
	if tab == "skills" and G.unlock_skill(sel):
		refresh()

func refresh() -> void:
	var lv := G.level()
	lv_lbl.text = str(lv)
	var a := G.xp_for(lv)
	var b := G.xp_for(lv + 1)
	xp_bar.max_value = b - a
	xp_bar.value = G.xp - a
	xp_lbl.text = "FARMER   ·   %d / %d XP" % [int(G.xp - a), int(b - a)]
	for id in tab_btns:
		var btn: Button = tab_btns[id]
		var on: bool = id == tab
		btn.add_theme_color_override("font_color", TEXT if on else DIM)
		btn.add_theme_color_override("font_hover_color", Color.WHITE)
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0, 0, 0, 0)
		s.border_color = ACCENT if on else Color(0, 0, 0, 0)
		s.border_width_bottom = 2
		for st in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(st, s)
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	match tab:
		"skills":
			_build_skills()
		"character":
			_build_character()
		"stats":
			_build_stats()

# ---------------------------------------------------------------- skills
func _left_panel() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.position = Vector2(54, 70)
	v.custom_minimum_size = Vector2(420, 0)
	v.size = Vector2(420, 0)
	v.add_theme_constant_override("separation", 10)
	body.add_child(v)
	return v

func _build_skills() -> void:
	if G.SKILLS[sel]["branch"] != branch:
		branch = G.SKILLS[sel]["branch"]
	# branch sub-tabs + points
	var sub := HBoxContainer.new()
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub.offset_top = 14
	sub.add_theme_constant_override("separation", 26)
	body.add_child(sub)
	for br in G.BRANCHES:
		var id: String = br[0]
		var n := 0
		var tot := 0
		for k in G.SKILLS:
			if G.SKILLS[k]["branch"] == id:
				tot += 1
				if G.has_skill(k):
					n += 1
		var b := Button.new()
		b.text = "%s  %d/%d" % [String(br[1]).to_upper(), n, tot]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", serif_wide)
		b.add_theme_font_size_override("font_size", 13)
		var on := id == branch
		var s := _sb(Color(1, 1, 1, 0.07) if on else Color(0, 0, 0, 0), Color(1, 1, 1, 0.35) if on else Color(0, 0, 0, 0), 1, 15)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, s)
		b.add_theme_color_override("font_color", TEXT if on else DIM)
		b.add_theme_color_override("font_hover_color", Color.WHITE)
		b.pressed.connect(func():
			branch = id
			for k in G.SKILLS:
				if G.SKILLS[k]["branch"] == id and G.SKILLS[k]["req"] == "":
					sel = k
			refresh())
		sub.add_child(b)
	# ---- left: selected skill details
	var sk: Dictionary = G.SKILLS[sel]
	var v := _left_panel()
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	v.add_child(head)
	var fr := PanelContainer.new()
	fr.custom_minimum_size = Vector2(84, 84)
	var learned := G.has_skill(sel)
	var fsb := _sb(Color(0, 0, 0, 0.55), ACCENT if learned else Color(1, 1, 1, 0.4), 2, 42)
	fsb.shadow_color = Color(ACCENT, 0.45 if learned else 0.0)
	fsb.shadow_size = 16
	fr.add_theme_stylebox_override("panel", fsb)
	var ic := _icon(sk["icon"], 46, ACCENT_HI if learned else TEXT)
	var cc := CenterContainer.new()
	cc.add_child(ic)
	fr.add_child(cc)
	head.add_child(fr)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	var pts := G.skill_points()
	hv.add_child(_lbl("SKILL POINTS", 11, DIM, serif_wide))
	hv.add_child(_lbl("%d available" % pts, 18, ACCENT_HI if pts > 0 else DIM, serif))
	var nm := _lbl(String(sk["name"]).to_upper(), 34, TEXT, serif)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	var branch_name := ""
	for br in G.BRANCHES:
		if br[0] == sk["branch"]:
			branch_name = br[1]
	v.add_child(_lbl("LV %d   ·   1 POINT   ·   %s" % [int(sk["lvl"]), branch_name.to_upper()], 13, DIM, serif_wide))
	v.add_child(_line(420, Color(1, 1, 1, 0.18)))
	var d := _lbl(sk["desc"], 17, TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(420, 0)
	v.add_child(d)
	var fl := _lbl("“%s”" % sk["flavor"], 15, DIM, serif_italic)
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fl.custom_minimum_size = Vector2(420, 0)
	v.add_child(fl)
	var block := G.skill_block(sel)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap)
	if learned:
		v.add_child(_lbl("◆  LEARNED", 14, ACCENT_HI, serif_wide))
	else:
		var st := _lbl(("◇  " + block.to_upper()) if block != "" else "◇  READY TO LEARN", 14, DIM if block != "" else TEXT, serif_wide)
		v.add_child(st)
		var btn := _pill_button("Learn skill")
		btn.disabled = block != ""
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.pressed.connect(learn_selected)
		v.add_child(btn)
	# ---- right: the tree
	tree = Control.new()
	tree.custom_minimum_size = Vector2(COL_W * 2 + NODE + 40, ROW_H * 3 + NODE + 70)
	tree.size = tree.custom_minimum_size
	tree.position = Vector2(get_viewport_rect().size.x - tree.size.x - 60, 70)
	tree.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(tree)
	var title := HBoxContainer.new()
	title.position = Vector2(0, 0)
	title.custom_minimum_size = Vector2(tree.size.x, 24)
	title.size = Vector2(tree.size.x, 24)
	title.alignment = BoxContainer.ALIGNMENT_CENTER
	title.add_theme_constant_override("separation", 14)
	var la := _line(60, Color(1, 1, 1, 0.25))
	la.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(la)
	title.add_child(_lbl(branch_name.to_upper(), 17, TEXT, serif_wide))
	var lb := _line(60, Color(1, 1, 1, 0.25))
	lb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.add_child(lb)
	tree.add_child(title)
	node_pos = {}
	for k in G.SKILLS:
		var s2: Dictionary = G.SKILLS[k]
		if s2["branch"] != branch:
			continue
		var gp: Vector2 = s2["pos"]
		var c := Vector2(20 + NODE / 2 + gp.x * COL_W, 60 + NODE / 2 + gp.y * ROW_H)
		node_pos[k] = c
		tree.add_child(_skill_node(k, c))
	tree.draw.connect(_draw_links)
	tree.queue_redraw()

func _draw_links() -> void:
	for k in node_pos:
		var req: String = G.SKILLS[k]["req"]
		if req == "" or not node_pos.has(req):
			continue
		var a: Vector2 = node_pos[req]
		var b: Vector2 = node_pos[k]
		var dir := (b - a).normalized()
		var p0 := a + dir * (NODE / 2 + (36 if absf(dir.x) < 0.3 else 24))
		var p1 := b - dir * (NODE / 2 + 4)
		var on := G.has_skill(k)
		var col := Color(ACCENT_HI, 0.85) if on else (Color(1, 1, 1, 0.45) if G.has_skill(req) else Color(1, 1, 1, 0.14))
		tree.draw_line(p0, p1, col, 2.0, true)
		var mid := (p0 + p1) / 2
		var dm := 5.0
		tree.draw_colored_polygon(PackedVector2Array([mid + Vector2(0, -dm), mid + Vector2(dm, 0), mid + Vector2(0, dm), mid + Vector2(-dm, 0)]), col)

func _skill_node(id: String, c: Vector2) -> Button:
	var sk: Dictionary = G.SKILLS[id]
	var learned := G.has_skill(id)
	var block := G.skill_block(id)
	var lvl_ok := G.level() >= int(sk["lvl"])
	var req_ok: bool = sk["req"] == "" or G.has_skill(sk["req"])
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(NODE, NODE)
	b.size = Vector2(NODE, NODE)
	b.position = c - Vector2(NODE, NODE) / 2
	b.tooltip_text = sk["name"]
	var ring := ACCENT if learned else (Color(1, 1, 1, 0.85) if block == "" else (Color(1, 1, 1, 0.4) if req_ok else Color(1, 1, 1, 0.16)))
	var bg := Color(0.09, 0.05, 0.05, 0.9) if learned else Color(0.04, 0.04, 0.05, 0.85)
	var normal := _sb(bg, ring, 2, int(NODE / 2))
	if id == sel:
		normal.border_color = ACCENT_HI if learned else Color.WHITE
		normal.set_border_width_all(3)
		normal.shadow_color = Color(ACCENT_HI if learned else Color.WHITE, 0.45)
		normal.shadow_size = 14
	elif learned:
		normal.shadow_color = Color(ACCENT, 0.35)
		normal.shadow_size = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.border_color = ACCENT_HI if learned else Color.WHITE
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.pressed.connect(func(): select_skill(id))
	if not lvl_ok and not learned:
		var l := _lbl(str(int(sk["lvl"])), 22, Color(1, 1, 1, 0.45), serif)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
	else:
		var icol := ACCENT_HI if learned else (TEXT if block == "" else Color(1, 1, 1, 0.35))
		var ic := _icon(sk["icon"], 34, icol)
		ic.position = Vector2(NODE - 34, NODE - 34) / 2
		b.add_child(ic)
	if block == "" and not learned:
		# small pip: can learn now
		var pip := Panel.new()
		pip.add_theme_stylebox_override("panel", _sb(ACCENT_HI, Color(0, 0, 0, 0.6), 2, 7))
		pip.size = Vector2(14, 14)
		pip.position = Vector2(NODE - 16, 2)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pip)
	var nl := _lbl(String(sk["name"]).to_upper(), 10, TEXT if (learned or block == "") else DIM, serif_wide)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.add_theme_constant_override("line_spacing", -2)
	nl.position = Vector2((NODE - (COL_W - 10)) / 2, NODE + 4)
	nl.custom_minimum_size = Vector2(COL_W - 10, 0)
	nl.size = Vector2(COL_W - 10, 28)
	b.add_child(nl)
	return b

# ---------------------------------------------------------------- character
func _bar(v: VBoxContainer, name: String, val: float, col: Color) -> void:
	var h := HBoxContainer.new()
	h.add_child(_lbl(name.to_upper(), 13, DIM, serif_wide))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	h.add_child(_lbl(str(int(val)), 14, TEXT, serif))
	v.add_child(h)
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(380, 5)
	pb.show_percentage = false
	pb.max_value = 100
	pb.value = val
	pb.add_theme_stylebox_override("background", _sb(Color(1, 1, 1, 0.1), Color(0, 0, 0, 0), 0, 2))
	pb.add_theme_stylebox_override("fill", _sb(col, Color(0, 0, 0, 0), 0, 2))
	v.add_child(pb)

func _build_character() -> void:
	var v := _left_panel()
	v.add_child(_lbl("THE FARMER", 38, TEXT, serif))
	v.add_child(_lbl("LEVEL %d   ·   %s" % [G.level(), G.mood_label().to_upper()], 14, ACCENT_HI, serif_wide))
	v.add_child(_line(420, Color(1, 1, 1, 0.18)))
	var sub := _lbl("%s, day %d of year %d.  %s in the bank." % [G.season_name(), G.day_in_season(), G.year(), G.money_text()], 16, TEXT)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(420, 0)
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)
	_bar(v, "Energy", G.energy, Color("d9a63a"))
	_bar(v, "Hunger", G.hunger, Color("c8643a"))
	_bar(v, "Fun", G.fun, Color("5a8fc4"))
	_bar(v, "Friendship with Rosa", float(G.friend), ACCENT)
	# right: learned skills
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	r.position = Vector2(get_viewport_rect().size.x - 420, 70)
	r.custom_minimum_size = Vector2(360, 0)
	body.add_child(r)
	r.add_child(_lbl("LEARNED SKILLS", 17, TEXT, serif_wide))
	r.add_child(_line(360, Color(1, 1, 1, 0.18)))
	if G.skills.is_empty():
		var e := _lbl("None yet. Earn XP by harvesting, selling, caring for animals, fishing and cooking, then spend skill points in the Skills tab.", 15, DIM)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(360, 0)
		r.add_child(e)
	for k in G.skills:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.custom_minimum_size = Vector2(360, 60)
		var fr := PanelContainer.new()
		fr.custom_minimum_size = Vector2(40, 40)
		fr.add_theme_stylebox_override("panel", _sb(Color(0, 0, 0, 0.5), ACCENT, 1, 20))
		fr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var cc := CenterContainer.new()
		cc.add_child(_icon(G.SKILLS[k]["icon"], 20, ACCENT_HI))
		fr.add_child(cc)
		h.add_child(fr)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 2)
		tv.add_child(_lbl(String(G.SKILLS[k]["name"]).to_upper(), 13, TEXT, serif_wide))
		var dl := _lbl(G.SKILLS[k]["desc"], 13, DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(300, 38)
		tv.add_child(dl)
		h.add_child(tv)
		r.add_child(h)

# ---------------------------------------------------------------- stats
func _build_stats() -> void:
	var v := _left_panel()
	v.add_child(_lbl("RECORDS", 38, TEXT, serif))
	v.add_child(_lbl("A LIFE IN THE VALLEY", 14, ACCENT_HI, serif_wide))
	v.add_child(_line(420, Color(1, 1, 1, 0.18)))
	var fields := 0
	var land := 0
	for f in G.FIELDS:
		if f.get("greenhouse", false):
			continue
		land += 1
		if G.owned.get(f["id"], false):
			fields += 1
	var rows := [
		["Days on the farm", str(G.day)],
		["Total earned", G.money_text(float(G.stats.get("earned", 0.0)))],
		["Crops harvested", str(int(G.stats.get("harvested", 0)))],
		["Fish caught", str(int(G.stats.get("fish", 0)))],
		["Fields owned", "%d of %d" % [fields, land]],
		["Lumber chopped  ·  Built", "%d  ·  %d of %d" % [int(G.stats.get("wood", 0)), G.built.size(), G.PROJECTS.size()]],
		["Hens  ·  Cows", "%d  ·  %d" % [G.chickens, G.cows]],
		["Home comfort", str(G.comfort())],
		["Rosa", G.friend_label()],
		["Good friends in the valley", "%d of %d" % [G.CUSTOMERS.keys().filter(func(id): return id != "rosa" and G.friend_level(id) >= 3).size(), G.CUSTOMERS.size() - 1]],
		["Skills learned", "%d of %d" % [G.skills.size(), G.SKILLS.size()]],
		["Experience", "%d XP" % int(G.xp)],
	]
	v.add_theme_constant_override("separation", 3)
	for row in rows:
		var h := HBoxContainer.new()
		h.custom_minimum_size = Vector2(420, 27)
		h.add_child(_lbl(String(row[0]).to_upper(), 13, DIM, serif_wide))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(sp)
		h.add_child(_lbl(row[1], 17, TEXT, serif))
		v.add_child(h)
		v.add_child(_line(420, Color(1, 1, 1, 0.07)))
	_build_goals()

## Right side of the Stats page: the valley goals, with progress toward each.
func _build_goals() -> void:
	if G.GOALS.is_empty():
		return
	var pc := PanelContainer.new()
	var bg := _sb(Color(0.03, 0.03, 0.04, 0.72), Color(1, 1, 1, 0.08), 1, 6)
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.content_margin_top = 16
	bg.content_margin_bottom = 14
	pc.add_theme_stylebox_override("panel", bg)
	pc.position = Vector2(get_viewport_rect().size.x - 600, 62)
	body.add_child(pc)
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 3)
	r.custom_minimum_size = Vector2(500, 0)
	pc.add_child(r)
	var done := G.GOALS.filter(func(gl): return gl["id"] in G.goals_done).size()
	r.add_child(_lbl("VALLEY GOALS  ·  %d OF %d" % [done, G.GOALS.size()], 17, TEXT, serif_wide))
	r.add_child(_line(500, Color(1, 1, 1, 0.18)))
	for gl in G.GOALS:
		var is_done: bool = gl["id"] in G.goals_done
		var val := minf(G.goal_value(String(gl["kind"])), float(gl["target"]))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		h.add_child(_lbl(String(gl["title"]), 15, TEXT if not is_done else ACCENT_HI, serif))
		var d := _lbl(String(gl["desc"]), 12, Color(0.93, 0.91, 0.88, 0.62))
		d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		d.clip_text = true
		h.add_child(d)
		var right := "DONE" if is_done else ("%s / %s" % [_short(val), _short(float(gl["target"]))])
		h.add_child(_lbl(right + "   " + G.money_text(float(gl["reward"])), 13, ACCENT_HI if is_done else TEXT, serif_wide))
		r.add_child(h)
		var pb := ProgressBar.new()
		pb.custom_minimum_size = Vector2(500, 4)
		pb.show_percentage = false
		pb.max_value = float(gl["target"])
		pb.value = val
		pb.add_theme_stylebox_override("background", _sb(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 2))
		pb.add_theme_stylebox_override("fill", _sb(ACCENT if not is_done else Color("7cb66a"), Color(0, 0, 0, 0), 0, 2))
		r.add_child(pb)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 5)
		r.add_child(gap)

func _short(v: float) -> String:
	return ("%.1fk" % (v / 1000.0)).replace(".0k", "k") if v >= 1000.0 else str(int(v))
