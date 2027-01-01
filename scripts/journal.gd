extends Control
## Full-screen farmer journal: character sheet, skill tree and lifetime stats.

const ACCENT := UI.CORAL
const ACCENT_HI := UI.CORAL_DK
const TEXT := UI.INK
const DIM := UI.SOFT
const FAINT := UI.EDGE
const TABS := [["character", "Character"], ["skills", "Skills"], ["friends", "Friends"], ["fish", "Fish book"], ["nature", "Nature book"], ["calendar", "Calendar"], ["stats", "Stats"]]
const COL_W := 118.0
const ROW_H := 112.0
const NODE := 74.0

var main: Node
var serif: FontVariation
var sans: Font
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
	serif = UI.round_font()
	sans = B.font("Nunito", 600)
	_build_frame()
	visible = false

# ---------------------------------------------------------------- helpers
func _lbl(t: String, size: int, col: Color = TEXT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", font if font else sans)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _sb(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.anti_aliasing = true
	s.anti_aliasing_size = 1.2
	return s

func _key(k: String, what: String) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UI.keycap())
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(_lbl(k, 12, TEXT))
	h.add_child(p)
	if what != "":
		var wl := _lbl(what, 13, DIM)
		wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(wl)
	return h

# ---------------------------------------------------------------- frame
func _build_frame() -> void:
	# the farm and your farmer stay in full view between the paper cards
	var top := Panel.new()
	var ts := UI.box(UI.CREAM, 0, 0, 0, UI.EDGE, 0)
	ts.border_width_bottom = 3
	ts.shadow_color = Color(0.25, 0.15, 0.08, 0.22)
	ts.shadow_size = 8
	top.add_theme_stylebox_override("panel", ts)
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 60
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top)
	# level emblem + xp
	var lvbox := HBoxContainer.new()
	lvbox.position = Vector2(26, 9)
	lvbox.add_theme_constant_override("separation", 12)
	add_child(lvbox)
	var em := PanelContainer.new()
	em.custom_minimum_size = Vector2(40, 40)
	em.add_theme_stylebox_override("panel", UI.box(Color("c4533f"), 20, 0, 0, Color.WHITE, 2))
	lv_lbl = _lbl("1", 19, Color.WHITE, serif)
	lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lv_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	em.add_child(lv_lbl)
	lvbox.add_child(em)
	var xv := VBoxContainer.new()
	xv.add_theme_constant_override("separation", 3)
	xv.alignment = BoxContainer.ALIGNMENT_CENTER
	lvbox.add_child(xv)
	xp_lbl = _lbl("", 14, DIM, serif)
	xv.add_child(xp_lbl)
	xp_bar = UI.bar(ACCENT, 8)
	xp_bar.custom_minimum_size = Vector2(140, 8)
	xv.add_child(xp_bar)
	# tabs
	var tabs := HBoxContainer.new()
	tabs.set_anchors_preset(Control.PRESET_CENTER_TOP)
	tabs.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tabs.offset_top = 10
	tabs.add_theme_constant_override("separation", 12)
	add_child(tabs)
	tab_keys.append(_key("Q", ""))
	tabs.add_child(tab_keys[0])
	for t in TABS:
		var b := Button.new()
		b.text = t[1]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", serif)
		b.add_theme_font_size_override("font_size", 17)
		b.custom_minimum_size = Vector2(84, 38)
		var id: String = t[0]
		b.pressed.connect(func(): set_tab(id))
		tabs.add_child(b)
		tab_btns[id] = b
	tab_keys.append(_key("E", ""))
	tabs.add_child(tab_keys[1])
	# bottom hints
	var hp := PanelContainer.new()
	hp.add_theme_stylebox_override("panel", UI.card(16, 14, 5))
	hp.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hp.offset_left = 32
	hp.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hp.offset_bottom = -12
	hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hp)
	hints = HBoxContainer.new()
	hints.add_theme_constant_override("separation", 22)
	hp.add_child(hints)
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
	var list := [["B", "Back"], ["LB / RB", "Switch tab"], ["D-pad", "Select skill"], ["LT / RT", "Skill branch"], ["A", "Learn"]] if G.pad \
		else [["Esc", "Back"], ["Q / E", "Switch tab"], ["Click", "Select skill"], ["Enter", "Learn"]]
	if tab != "skills":
		list = list.filter(func(kv): return kv[1] in ["Back", "Switch tab"])
		if tab == "character":
			list.append(["A" if G.pad else "Enter", "Change your look"])
		elif tab == "nature":
			list.append(["LT / RT" if G.pad else "Click", "Turn the page"])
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
	if tab == "fish":
		fish_page = "sea" if fish_page == "pond" else "pond"
		refresh()
		return
	if tab == "nature":
		var pages := NATURE.map(func(p): return p[0])
		nature_page = pages[(pages.find(nature_page) + d + pages.size()) % pages.size()]
		refresh()
		return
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

func _to_wardrobe() -> void:
	main.toggle_journal()
	main.hud.open("look")

func learn_selected() -> void:
	if tab == "character":
		_to_wardrobe()
		return
	if tab == "skills" and G.unlock_skill(sel):
		refresh()

func refresh() -> void:
	var lv := G.level()
	lv_lbl.text = str(lv)
	var a := G.xp_for(lv)
	var b := G.xp_for(lv + 1)
	xp_bar.max_value = b - a
	xp_bar.value = G.xp - a
	xp_lbl.text = "Farmer  ·  %d / %d XP" % [int(G.xp - a), int(b - a)]
	for id in tab_btns:
		var btn: Button = tab_btns[id]
		var on: bool = id == tab
		UI.style_tab(btn, on, 13)
	for c in body.get_children():
		body.remove_child(c)
		c.queue_free()
	update_hints()
	match tab:
		"skills":
			_build_skills()
		"character":
			_build_character()
		"friends":
			_build_friends()
		"fish":
			_build_fish()
		"nature":
			_build_nature()
		"calendar":
			_build_calendar()
		"stats":
			_build_stats()

# ---------------------------------------------------------------- skills
## A paper card at the left; returns the column to fill.
func _left_panel() -> VBoxContainer:
	var pc := _card(Vector2(32, 56))
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(400, 0)
	v.add_theme_constant_override("separation", 9)
	pc.add_child(v)
	return v

func _card(at: Vector2, right := false) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.card(26, 22, 18, 0.97))
	if right:
		pc.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		pc.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		pc.offset_right = -at.x
		pc.offset_top = at.y
	else:
		pc.position = at
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(pc)
	return pc

func _build_skills() -> void:
	if G.SKILLS[sel]["branch"] != branch:
		branch = G.SKILLS[sel]["branch"]
	# branch sub-tabs + points
	var sub := HBoxContainer.new()
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.grow_horizontal = Control.GROW_DIRECTION_BOTH
	sub.offset_top = 10
	sub.add_theme_constant_override("separation", 10)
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
		b.text = "%s  %d/%d" % [br[1], n, tot]
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", serif)
		b.add_theme_font_size_override("font_size", 15)
		var on := id == branch
		UI.style_tab(b, on)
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
	fr.add_theme_stylebox_override("panel", UI.box(UI.SAGE if learned else Color.WHITE, 42, 0, 0, Color.WHITE if learned else UI.BUTTER_DK, 4))
	var ic := UI.icon(sk["icon"], 50, Color.WHITE if learned else Color.TRANSPARENT)
	var cc := CenterContainer.new()
	cc.add_child(ic)
	fr.add_child(cc)
	head.add_child(fr)
	var hv := VBoxContainer.new()
	hv.alignment = BoxContainer.ALIGNMENT_CENTER
	hv.add_theme_constant_override("separation", 2)
	head.add_child(hv)
	var pts := G.skill_points()
	hv.add_child(_lbl("Skill points", 14, DIM, serif))
	hv.add_child(_lbl("%d to spend" % pts, 20, ACCENT_HI if pts > 0 else DIM, serif))
	var nm := _lbl(sk["name"], 32, TEXT, serif)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	var branch_name := ""
	for br in G.BRANCHES:
		if br[0] == sk["branch"]:
			branch_name = br[1]
	v.add_child(_lbl("Level %d  ·  1 point  ·  %s" % [int(sk["lvl"]), branch_name], 15, DIM, serif))
	v.add_child(UI.stitch(400))
	var d := _lbl(sk["desc"], 17, TEXT)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(400, 0)
	v.add_child(d)
	var fl := _lbl("“%s”" % sk["flavor"], 15, DIM)
	fl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fl.custom_minimum_size = Vector2(400, 0)
	v.add_child(fl)
	var block := G.skill_block(sel)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	v.add_child(gap)
	if learned:
		v.add_child(_lbl("Learned!", 18, UI.SAGE_DK, serif))
	else:
		var st := _lbl(block if block != "" else "Ready to learn", 16, DIM if block != "" else TEXT, serif)
		v.add_child(st)
		var btn := Button.new()
		btn.text = "Learn skill"
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(220, 48)
		btn.add_theme_font_size_override("font_size", 18)
		UI.style_button(btn, "sage", 18)
		btn.disabled = block != ""
		btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		btn.pressed.connect(learn_selected)
		v.add_child(btn)
	# ---- right: the tree
	tree = Control.new()
	tree.custom_minimum_size = Vector2(COL_W * 2 + NODE + 40, ROW_H * 3 + NODE + 74)
	tree.size = tree.custom_minimum_size
	tree.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card(Vector2(32, 56), true).add_child(tree)
	var title := _lbl(branch_name, 22, ACCENT_HI, serif)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.size = Vector2(tree.size.x, 28)
	tree.add_child(title)
	node_pos = {}
	for k in G.SKILLS:
		var s2: Dictionary = G.SKILLS[k]
		if s2["branch"] != branch:
			continue
		var gp: Vector2 = s2["pos"]
		var c := Vector2(20 + NODE / 2 + gp.x * COL_W, 42 + NODE / 2 + gp.y * ROW_H)
		node_pos[k] = c
		tree.add_child(_skill_node(k, c))
	tree.draw.connect(_draw_links)
	tree.queue_redraw()

# ---------------------------------------------------------------- the fish book
const SEASON_COL := ["8fc46a", "f3b94a", "dd7f45", "86b6d6"]

## Everyone in the valley: how well you know them, their birthday, and what they like.
func _build_friends() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(holder)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.card(26, 22, 14, 0.97))
	holder.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	head.add_child(_lbl("Friends in the valley", 26, TEXT, serif))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_lbl("%d of %d favourite presents found" % [G.favs.size(), G.BDAYS["people"].size()], 16, ACCENT_HI, serif))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for id in G.BDAYS["people"]:
		var c: Dictionary = G.CUSTOMERS[id]
		var known: bool = id in G.favs
		var today: bool = G.birthday() == id
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(366, 206)
		cell.add_theme_stylebox_override("panel", UI.box(Color.WHITE, 18, 14, 11, UI.CORAL if today else UI.EDGE, 3 if today else 2))
		grid.add_child(cell)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 6)
		cell.add_child(cv)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		cv.add_child(top)
		top.add_child(Portrait.snap(main.hud, id, 84))
		var t := VBoxContainer.new()
		t.add_theme_constant_override("separation", 0)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(t)
		t.add_child(_lbl(String(c["name"]), 19, TEXT, serif))
		t.add_child(_lbl(G.friend_label() if id == "rosa" else G.friend_name(id), 13, DIM))
		var hearts := HBoxContainer.new()
		hearts.add_theme_constant_override("separation", 1)
		for i in range(10):
			var got := clampf((G.friendship(id) - i * 10) / 10.0, 0.0, 1.0)
			hearts.add_child(UI.icon("heart", 18, UI.TRACK.lerp(UI.icon_col("heart"), 1.0 if got >= 1.0 else (0.45 if got > 0.0 else 0.0))))
		t.add_child(hearts)
		for r in [["Birthday", "Today!" if today else G.bday_text(G.bday_at(id)), today], ["Favourite", String(G.ITEMS[G.fav_of(id)]["name"]) if known else "? ? ?   " + String(G.BDAYS["people"][id]["hint"]), known],
				["Also likes", ", ".join(c["likes"].filter(func(i): return i != G.fav_of(id) or not known).slice(0, 4).map(func(i): return String(G.ITEMS[i]["name"]).to_lower())), false]]:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 8)
			var k := _lbl(r[0], 13, ACCENT_HI, serif)
			k.custom_minimum_size = Vector2(72, 0)
			k.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			h.add_child(k)
			var l := _lbl(r[1], 13, TEXT if r[2] else DIM)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(250, 0)
			h.add_child(l)
			cv.add_child(h)

func _build_fish() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(holder)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.card(26, 22, 12, 0.97))
	holder.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	pc.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	v.add_child(head)
	for pg in [["pond", "Pond fish"], ["sea", "Sea fish"]]:
		var of_it: Array = G.FISHES.keys().filter(func(k): return G.FISHES[k].has("sea") == (pg[0] == "sea"))
		var btn := Button.new()
		btn.text = "%s  %d/%d" % [pg[1], of_it.filter(func(k): return G.fish_log.has(k)).size(), of_it.size()]
		UI.style_tab(btn, pg[0] == fish_page, 18)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func(): fish_page = pg[0]; refresh())
		head.add_child(btn)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var got := G.fish_log.size()
	var next := ""
	for r in G.FISH_REWARDS:
		if got < int(r[0]):
			next = "   ·   %s when you've caught %d" % [G.money_text(float(r[1])), int(r[0])]
			break
	head.add_child(_lbl("%d of %d kinds%s" % [got, G.FISHES.size(), next], 16, ACCENT_HI, serif))
	var grid := GridContainer.new()
	grid.columns = 6 if fish_page == "pond" else 5
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	var now := G.fish_chances(true, false, fish_page == "sea")
	for k in G.FISHES:
		if G.FISHES[k].has("sea") != (fish_page == "sea"):
			continue
		var f: Dictionary = G.FISHES[k]
		var known := G.fish_log.has(k)
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(180, 0)
		cell.add_theme_stylebox_override("panel", UI.box(Color.WHITE if known else UI.CREAM, 16, 8, 6, UI.SAGE if now.has(k) else UI.EDGE, 2))
		grid.add_child(cell)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 0)
		cell.add_child(cv)
		var mid := CenterContainer.new()
		cv.add_child(mid)
		mid.add_child(Fishes.pic(k, known, 124))
		var nm := _lbl(G.ITEMS[k]["name"] if known else "? ? ?", 16, TEXT if known else DIM, serif)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nm)
		var line: String = "Best %d cm  ·  caught %d" % [int(G.fish_log[k]["best"]), int(G.fish_log[k]["n"])] if known else String(f["hint"])
		var hl := _lbl(line, 12, DIM)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.custom_minimum_size = Vector2(160, 34)
		hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cv.add_child(hl)
		var dots := HBoxContainer.new()
		dots.alignment = BoxContainer.ALIGNMENT_CENTER
		dots.add_theme_constant_override("separation", 5)
		cv.add_child(dots)
		for s in range(4):
			var dot := Panel.new()
			dot.custom_minimum_size = Vector2(10, 10)
			dot.add_theme_stylebox_override("panel", UI.box(Color(SEASON_COL[s]) if s in f["seasons"] else Color("efe4cd"), 5))
			dots.add_child(dot)
	var foot := _lbl(("Green frames can bite right now. " if fish_page == "pond" else "Cast from the beach or the jetty at Shell Cove. Green frames can bite right now. ") + "The dots are spring, summer, autumn and winter.", 13, DIM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)

var nature_page := "bugs"
const NATURE := [["bugs", "Bugs"], ["animals", "Animals"], ["finds", "Buried finds"], ["shells", "Shells"], ["gems", "Crystals"]]
var fish_page := "pond"

## Everything wild: what you've met, and where and when to look for the rest.
func _build_nature() -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(holder)
	var pc := PanelContainer.new()
	pc.add_theme_stylebox_override("panel", UI.card(26, 22, 12, 0.97))
	holder.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	v.add_child(head)
	for pg in NATURE:
		var ids := G.wing_ids(pg[0])
		var btn := Button.new()
		btn.text = "%s  %d/%d" % [pg[1], ids.filter(func(k): return G.nature.has(k)).size(), ids.size()]
		UI.style_tab(btn, pg[0] == nature_page, 18)
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func(): nature_page = pg[0]; refresh())
		head.add_child(btn)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.custom_minimum_size = Vector2(30, 0)
	head.add_child(sp)
	head.add_child(_lbl("%d of %d in the village museum" % [G.museum.size(), G.exhibits()], 16, ACCENT_HI, serif))
	var grid := GridContainer.new()
	grid.columns = {"bugs": 6, "animals": 5, "finds": 6}.get(nature_page, 4)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for k in G.wing_ids(nature_page):
		var c: Dictionary = G.CREATURES[k]
		var known: bool = G.nature.has(k)
		var now: bool = c.has("seasons") and G.wild_about(k)
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(180 if nature_page != "animals" else 214, 0)
		cell.add_theme_stylebox_override("panel", UI.box(Color.WHITE if known else UI.CREAM, 16, 8, 6, UI.SAGE if now else UI.EDGE, 2))
		grid.add_child(cell)
		var cv := VBoxContainer.new()
		cv.add_theme_constant_override("separation", 0)
		cell.add_child(cv)
		var mid := CenterContainer.new()
		cv.add_child(mid)
		mid.add_child(Critters.pic(k, known, {"bugs": 72, "animals": 108, "finds": 108, "shells": 108, "gems": 108}[nature_page]))
		var nm := _lbl(c["name"] if known else "? ? ?", 16, TEXT if known else DIM, serif)
		nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(nm)
		var verb: String = {"bugs": "Caught", "animals": "Sketched", "finds": "Dug up", "shells": "Picked up", "gems": "Chipped out"}[nature_page]
		var line := String(c["hint"])
		if known:
			line = "%s %d  ·  %s" % [verb, int(G.nature[k]), "in the museum" if k in G.museum else ("for the museum!" if int(G.satchel.get(k, 0)) > 0 else "museum needs one")]
		var hl := _lbl(line, 12, DIM)
		hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hl.custom_minimum_size = Vector2(162 if nature_page != "animals" else 196, 34)
		hl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cv.add_child(hl)
		if c.has("seasons"):
			var dots := HBoxContainer.new()
			dots.alignment = BoxContainer.ALIGNMENT_CENTER
			dots.add_theme_constant_override("separation", 5)
			cv.add_child(dots)
			for s in range(4):
				var dot := Panel.new()
				dot.custom_minimum_size = Vector2(10, 10)
				dot.add_theme_stylebox_override("panel", UI.box(Color(SEASON_COL[s]) if s in c["seasons"] else Color("efe4cd"), 5))
				dots.add_child(dot)
	var foot := _lbl({"bugs": "Green frames are about right now. Walk, don't jog: they hear you coming. The dots are spring, summer, autumn and winter.", "animals": "Green frames are about right now. Stand still and sketch from a little way off. The dots are spring, summer, autumn and winter.", "finds": "Look for cracked earth with a twinkle in it. There are three fresh spots on the farm every day.", "shells": "The tide leaves fresh shells at Shell Cove every morning, and more of the good ones after rain. Take the signpost at the end of your road.", "gems": "Crystals glow among the rocks in the old mine, and there are fresh ones every morning. The best are at the bottom."}[nature_page], 13, DIM)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(foot)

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
		var col := UI.SAGE if on else (UI.BUTTER_DK if G.has_skill(req) else UI.EDGE)
		# a trail of dots, like stepping stones
		var steps := maxi(2, int(p0.distance_to(p1) / 10.0))
		for i in range(steps + 1):
			tree.draw_circle(p0.lerp(p1, float(i) / steps), 3.0, col)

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
	var ring := Color.WHITE if learned else (UI.BUTTER_DK if block == "" else UI.EDGE)
	var bg := UI.SAGE if learned else (Color.WHITE if block == "" else (UI.PAPER if req_ok else Color("f3e6c9")))
	var normal := _sb(bg, ring, 4, int(NODE / 2))
	normal.shadow_color = Color(0.25, 0.15, 0.08, 0.18)
	normal.shadow_size = 4
	normal.shadow_offset = Vector2(0, 2)
	if id == sel:
		normal.border_color = ACCENT
		normal.set_border_width_all(5)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.15)
	if id != sel:
		hover.border_color = UI.BUTTER
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", hover)
	b.pressed.connect(func(): select_skill(id))
	if not lvl_ok and not learned:
		var l := _lbl(str(int(sk["lvl"])), 24, UI.FADED, serif)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		b.add_child(l)
	else:
		var ic := UI.icon(sk["icon"], 40, Color.WHITE if learned else (Color.TRANSPARENT if block == "" else Color(UI.FADED, 0.8)))
		ic.position = Vector2(NODE - 40, NODE - 40) / 2
		b.add_child(ic)
	if block == "" and not learned:
		# small pip: can learn now
		var pip := Panel.new()
		pip.add_theme_stylebox_override("panel", _sb(ACCENT, Color.WHITE, 2, 8))
		pip.size = Vector2(16, 16)
		pip.position = Vector2(NODE - 16, 2)
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(pip)
	var nl := _lbl(sk["name"], 13, TEXT if (learned or block == "") else DIM, serif)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.add_theme_constant_override("line_spacing", -3)
	nl.position = Vector2((NODE - (COL_W - 10)) / 2, NODE + 4)
	nl.custom_minimum_size = Vector2(COL_W - 10, 0)
	nl.size = Vector2(COL_W - 10, 28)
	b.add_child(nl)
	return b

# ---------------------------------------------------------------- character
func _bar(v: VBoxContainer, name: String, val: float, col: Color) -> void:
	var h := HBoxContainer.new()
	h.add_child(_lbl(name, 15, DIM, serif))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(sp)
	h.add_child(_lbl(str(int(val)), 16, TEXT, serif))
	v.add_child(h)
	var pb := UI.bar(col, 11)
	pb.max_value = 100
	pb.value = val
	v.add_child(pb)

func _build_character() -> void:
	var v := _left_panel()
	v.add_child(_lbl("The farmer", 36, TEXT, serif))
	v.add_child(_lbl("Level %d  ·  %s" % [G.level(), G.mood_label()], 18, ACCENT_HI, serif))
	v.add_child(UI.stitch(400))
	var sub := _lbl("%s, day %d of year %d.  %s in the bank." % [G.season_name(), G.day_in_season(), G.year(), G.money_text()], 16, TEXT)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(400, 0)
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 8)
	v.add_child(gap)
	_bar(v, "Fun", G.fun, UI.SKY)
	_bar(v, "Friendship with Rosa", float(G.friend), ACCENT)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 4)
	v.add_child(gap2)
	var lk := Button.new()
	lk.text = "Change your look"
	lk.focus_mode = Control.FOCUS_NONE
	UI.style_button(lk, "sage", 18)
	lk.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lk.pressed.connect(_to_wardrobe)
	v.add_child(lk)
	# right: learned skills
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 12)
	r.custom_minimum_size = Vector2(360, 0)
	_card(Vector2(32, 56), true).add_child(r)
	r.add_child(_lbl("Learned skills", 22, ACCENT_HI, serif))
	r.add_child(UI.stitch(360))
	if G.skills.is_empty():
		var e := _lbl("None yet. Earn XP by harvesting, selling, caring for animals, fishing and cooking, then spend skill points in the Skills tab.", 15, DIM)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size = Vector2(360, 0)
		r.add_child(e)
	if G.skills.size() > 6:
		# a long list: just icons and names, side by side
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 5)
		r.add_child(grid)
		for k in G.skills:
			var g := HBoxContainer.new()
			g.custom_minimum_size = Vector2(173, 28)
			g.add_theme_constant_override("separation", 7)
			g.add_child(UI.icon(G.SKILLS[k]["icon"], 24))
			g.add_child(_lbl(G.SKILLS[k]["name"], 14, TEXT, serif))
			grid.add_child(g)
		return
	for k in G.skills:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 12)
		h.custom_minimum_size = Vector2(360, 60)
		var fr := PanelContainer.new()
		fr.custom_minimum_size = Vector2(40, 40)
		fr.add_theme_stylebox_override("panel", _sb(Color.WHITE, UI.BUTTER_DK, 2, 20))
		fr.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var cc := CenterContainer.new()
		cc.add_child(UI.icon(G.SKILLS[k]["icon"], 24))
		fr.add_child(cc)
		h.add_child(fr)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 2)
		tv.add_child(_lbl(G.SKILLS[k]["name"], 16, TEXT, serif))
		var dl := _lbl(G.SKILLS[k]["desc"], 13, DIM)
		dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dl.custom_minimum_size = Vector2(300, 38)
		tv.add_child(dl)
		h.add_child(tv)
		r.add_child(h)

# ---------------------------------------------------------------- stats
const DAY_ICON := {"eggs": "egg", "fireworks": "star", "pumpkins": "pumpkin", "snow": "snow", "fair": "flower", "fest": "heart"}

## The year at a glance: four weeks, one for each season, with every celebration marked.
func _build_calendar() -> void:
	var v := _left_panel()
	v.add_child(_lbl("What's on", 34, TEXT, serif))
	v.add_child(_lbl("Year %d in the valley" % G.year(), 17, ACCENT_HI, serif))
	v.add_child(UI.stitch(400))
	var start := (G.year() - 1) * 28
	for se in range(4):
		for which in ["event", "fair"]:
			var d: int = start + se * 7 + int(G.FAIRS["event_day" if which == "event" else "day_of_season"])
			var e: Dictionary = G.event(d) if which == "event" else G.fair(d)
			var past := d < G.day
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", 10)
			h.custom_minimum_size = Vector2(400, 44)
			h.modulate.a = 0.55 if past else 1.0
			var ic := UI.icon(DAY_ICON[e.get("key", "fair")], 26, Color("ee8fa4") if e.get("key") == "eggs" else Color.TRANSPARENT)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(ic)
			var t := VBoxContainer.new()
			t.add_theme_constant_override("separation", -2)
			t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			t.add_child(_lbl(String(e["name"]), 16, TEXT, serif))
			var sub := "Basket contest and prizes"
			if which == "event":
				sub = "Keepsake: %s%s" % [String(e["keepsake"]).to_lower(), "  ·  yours" if e["hat"] in G.keepsakes else ""]
			t.add_child(_lbl(sub, 12, UI.SAGE_DK if which == "event" and e["hat"] in G.keepsakes else DIM))
			h.add_child(t)
			var when := "Today" if d == G.day else ("%s %d" % [G.SEASONS[se], (d - 1) % 7 + 1])
			var w := _lbl(when, 14, ACCENT_HI if d == G.day else DIM, serif)
			w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(w)
			v.add_child(h)
	v.add_child(UI.stitch(400))
	v.add_child(_lbl("Faces are birthdays. " + ("The heart is yours: %s." % G.bday_text(G.my_bday) if G.my_bday > 0 else "Choose yours at the mirror at home."), 13, DIM))
	v.add_theme_constant_override("separation", 2)
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	_card(Vector2(32, 56), true).add_child(r)
	var tints := ["d5ebc6", "fbe7a8", "f7cfa6", "d3e4f5"]
	for se in range(4):
		r.add_child(_lbl(G.SEASONS[se], 17, ACCENT_HI if se == G.season() else TEXT, serif))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 7)
		r.add_child(row)
		for k in range(1, 8):
			var d: int = start + se * 7 + k
			var now := d == G.day
			var cell := PanelContainer.new()
			cell.custom_minimum_size = Vector2(62, 62)
			cell.add_theme_stylebox_override("panel", UI.box(Color(tints[se]) if d >= G.day else Color(tints[se]).lerp(UI.CREAM, 0.6), 14, 6, 3, UI.CORAL if now else UI.EDGE, 4 if now else 2))
			var c := VBoxContainer.new()
			c.alignment = BoxContainer.ALIGNMENT_CENTER
			c.add_theme_constant_override("separation", -1)
			cell.add_child(c)
			var n := _lbl(str(k), 15, TEXT if d >= G.day else DIM, serif)
			n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			c.add_child(n)
			var key := ""
			if G.is_event_day(d):
				key = G.event(d)["key"]
			elif G.is_fest_day(d):
				key = "fest"
			elif G.is_fair_day(d):
				key = "fair"
			var who := ""
			for id in G.BDAYS["people"]:
				if G.bday_at(id) == se * 7 + k:
					who = id
			if G.my_bday == se * 7 + k:
				who = "farmer"
			if who != "":
				var pic := CenterContainer.new()
				pic.add_child(Portrait.snap(main.hud, who, 34) if who != "farmer" else UI.icon("heart", 28))
				pic.modulate.a = 1.0 if d >= G.day else 0.6
				c.add_child(pic)
			if key != "":
				var ic := UI.icon(DAY_ICON[key], 25, Color("ee8fa4") if key == "eggs" else Color.TRANSPARENT)
				ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				ic.modulate.a = 1.0 if d >= G.day else 0.6
				c.add_child(ic)
			row.add_child(cell)

func _build_stats() -> void:
	var v := _left_panel()
	v.add_child(_lbl("Farm records", 34, TEXT, serif))
	v.add_child(_lbl("A life in the valley", 17, ACCENT_HI, serif))
	v.add_child(UI.stitch(400))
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
		["Fish caught  ·  Kinds", "%d  ·  %d of %d" % [int(G.stats.get("fish", 0)), G.fish_log.size(), G.FISHES.size()]],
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
		h.custom_minimum_size = Vector2(400, 30)
		h.add_child(_lbl(row[0], 15, DIM))
		var sp := Control.new()
		sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(sp)
		h.add_child(_lbl(row[1], 17, TEXT, serif))
		v.add_child(h)
	_build_goals()

## Right side of the Stats page: the valley goals, with progress toward each.
func _build_goals() -> void:
	if G.GOALS.is_empty():
		return
	var pc := _card(Vector2(32, 16), true)
	var r := VBoxContainer.new()
	r.add_theme_constant_override("separation", 3)
	r.custom_minimum_size = Vector2(700, 0)
	pc.add_child(r)
	var done := G.GOALS.filter(func(gl): return gl["id"] in G.goals_done).size()
	r.add_child(_lbl("Valley goals  ·  %d of %d" % [done, G.GOALS.size()], 21, ACCENT_HI, serif))
	r.add_child(UI.stitch(700))
	# two columns, read down one and then the other
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	r.add_child(cols)
	var per := ceili(G.GOALS.size() / 2.0)
	var col: VBoxContainer
	for i in range(G.GOALS.size()):
		if i % per == 0:
			col = VBoxContainer.new()
			col.custom_minimum_size = Vector2(338, 0)
			col.add_theme_constant_override("separation", 0)
			cols.add_child(col)
		var gl: Dictionary = G.GOALS[i]
		var is_done: bool = gl["id"] in G.goals_done
		var val := minf(G.goal_value(String(gl["kind"])), float(gl["target"]))
		var h := HBoxContainer.new()
		var tl := _lbl(String(gl["title"]), 14, TEXT if not is_done else UI.SAGE_DK, serif)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tl)
		var right := "Done" if is_done else ("%s / %s" % [_short(val), _short(float(gl["target"]))])
		h.add_child(_lbl(right + "   " + G.money_text(float(gl["reward"])), 12, UI.SAGE_DK if is_done else TEXT, serif))
		col.add_child(h)
		col.add_child(_lbl(String(gl["desc"]), 11, DIM))
		var pb := UI.bar(UI.SAGE if is_done else ACCENT, 5)
		pb.max_value = float(gl["target"])
		pb.value = val
		col.add_child(pb)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 5)
		col.add_child(gap)

func _short(v: float) -> String:
	return ("%.1fk" % (v / 1000.0)).replace(".0k", "k") if v >= 1000.0 else str(int(v))
