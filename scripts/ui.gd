class_name UI
extends RefCounted
## The look of every menu and on-screen card: cream paper, cocoa lettering, chunky
## rounded buttons and colourful little icons. Change a colour here and it changes everywhere.

const CREAM := Color("fbf1d9")      # cards and windows
const PAPER := Color("fffaf0")      # rows inside a window
const EDGE := Color("e4cb9b")       # borders and dividers
const TRACK := Color("ecdcb8")      # empty part of a bar
const INK := Color("55392a")        # main text
const SOFT := Color("7d6049")       # quieter text
const FADED := Color("a08c74")      # locked or unavailable
const CORAL := Color("e56b57")
const CORAL_DK := Color("b5452f")   # coral that reads well as text on cream
const SAGE := Color("7fb069")
const SAGE_DK := Color("4f7c3c")
const BUTTER := Color("ffd873")
const BUTTER_DK := Color("dca63f")
const SKY := Color("6fb0d2")

## Icons are white shapes; each gets its own colour on the cream.
const ICON_COL := {
	"wheat": "d99a2b", "potato": "a8734a", "carrot": "e8812f", "corn": "dfa521", "tomato": "d94f3d", "berry": "d8475c",
	"pumpkin": "df7c28", "flower": "e59f24", "lavender": "9276c2", "leaf": "6a9f52", "hand": "d8905f", "hoe": "8c6848",
	"can": "4f97bb", "sack": "a88655", "compost": "80603c", "flask": "4fa394", "egg": "dba45c", "bottle": "6fa6c4",
	"fish": "4f93b8", "drop": "4f9ccc", "sun": "eda323", "moon": "7a78b8", "cloud": "8fa5b5", "snow": "74aed0",
	"heart": "e2607a", "star": "eda323", "smile": "e8963a", "bolt": "e6a51f", "paw": "a87850", "pot": "c96a48",
	"coin": "dda028", "house": "c96a55", "gear": "84786c", "lock": "a08c74", "plow": "8c6848", "seeder": "d99a2b",
	"harvester": "df7c28", "sprayer": "4f97bb",
}

## Which icon suits a menu row, by a word in its title.
const WORD_ICON := {
	"sardine": "fish", "mackerel": "fish", "sea bass": "fish", "red mullet": "fish", "sea bream": "fish", "cod": "fish", "wrasse": "fish", "pufferfish": "fish", "tuna": "fish", "moonfish": "fish",
	"ore": "star", "lemon": "sun", "lemons": "sun", "fig": "leaf", "figs": "leaf", "banana": "moon", "bananas": "moon", "pineapple": "flower", "pineapples": "flower", "dragon": "berry", "vanilla": "flower",
	"misting": "drop", "potbelly": "sun", "hanging": "heart", "butterfly": "flower",
	"wheat": "wheat", "potato": "potato", "potatoes": "potato", "carrot": "carrot", "carrots": "carrot", "corn": "corn",
	"tomato": "tomato", "tomatoes": "tomato", "strawberry": "berry", "strawberries": "berry", "blackberry": "berry", "blackberries": "berry",
	"holly": "berry", "pumpkin": "pumpkin", "pumpkins": "pumpkin", "sunflower": "flower", "sunflowers": "flower", "honey": "flower",
	"lavender": "lavender", "egg": "egg", "eggs": "egg", "milk": "bottle", "perch": "fish", "trout": "fish", "catfish": "fish",
	"sunfish": "fish", "pike": "fish", "carp": "fish", "minnow": "fish", "stickleback": "fish", "rudd": "fish", "bream": "fish", "goldfish": "fish", "eel": "fish", "char": "fish", "salmon": "fish", "koi": "fish", "sturgeon": "fish", "fertilizer": "sack", "feed": "sack", "compost": "compost",
	"quickgrow": "flask", "hen": "egg", "cow": "bottle", "pig": "paw", "sheep": "paw", "wool": "paw",
	"plow": "plow", "seeder": "seeder", "harvester": "harvester", "sprayer": "sprayer", "hopper": "gear",
	"firewood": "leaf", "everything": "coin", "sleep": "moon", "nap": "moon", "soup": "pot", "pie": "pot", "stew": "pot",
	"mushroom": "leaf", "mushrooms": "leaf", "truffle": "leaf", "truffles": "leaf",
}

static func icon_col(name: String) -> Color:
	return Color(ICON_COL.get(name, "55392a"))

static func icon_for(title: String) -> String:
	for w in title.to_lower().replace(",", " ").split(" ", false):
		if WORD_ICON.has(w):
			return WORD_ICON[w]
	return ""

## Rounded lettering for headings and buttons.
static func round_font(weight: int = 600) -> FontVariation:
	return B.font("Fredoka", weight)

static func box(bg: Color, radius: int, pad_x: int = 0, pad_y: int = 0, border: Color = Color.TRANSPARENT, bw: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.corner_detail = 10
	s.border_color = border
	s.set_border_width_all(bw)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s

## A cream card with a tan rim and a soft, warm shadow.
static func card(radius: int = 20, pad_x: int = 14, pad_y: int = 10, alpha: float = 0.96) -> StyleBoxFlat:
	var s := box(Color(CREAM, alpha), radius, pad_x, pad_y, EDGE, 2)
	s.shadow_color = Color(0.25, 0.15, 0.08, 0.2)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 3)
	return s

## Chunky button with a darker lip along the bottom that squashes when pressed.
## kind: "butter" (ordinary), "sage" (the main choice, or the one switched on).
static func button(state: String, kind: String = "butter", radius: int = 16, pad_x: int = 18) -> StyleBoxFlat:
	var bg := BUTTER if kind == "butter" else Color("568b41")
	var lip := BUTTER_DK if kind == "butter" else Color("3f6a2e")
	match state:
		"hover":
			bg = bg.lightened(0.3 if kind == "butter" else 0.1)
		"disabled":
			bg = Color("efe3c8")
			lip = Color("dfcfab")
		"focus":
			# drawn on top of the button: just a bright ring
			var f := box(Color.TRANSPARENT, radius + 3, 0, 0, CORAL, 3)
			f.draw_center = false
			f.set_expand_margin_all(4)
			return f
	var s := box(bg, radius, pad_x, 7, lip, 0)
	s.border_width_bottom = 4
	s.content_margin_bottom = 9
	if state == "pressed":
		s.border_width_bottom = 1
		s.content_margin_top = 9
		s.content_margin_bottom = 7
		s.expand_margin_top = -2
	return s

static func style_button(b: Button, kind: String = "butter", radius: int = 16) -> void:
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(st, button(st, kind, radius))
	var col := INK if kind == "butter" else Color.WHITE
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(c, col)

## Tab pill: coral when open, plain paper otherwise.
static func style_tab(b: Button, on: bool, pad_x: int = 16) -> void:
	for st in ["normal", "hover", "pressed"]:
		var s := box(Color("c4533f") if on else (Color("fff3cf") if st == "hover" else PAPER), 15, pad_x, 5, Color("a23f2d") if on else EDGE, 2)
		b.add_theme_stylebox_override(st, s)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Color.WHITE if on else INK)

## Little keyboard key or controller button.
static func keycap() -> StyleBoxFlat:
	var s := box(Color.WHITE, 7, 8, 1, Color("cdb283"), 1)
	s.border_width_bottom = 3
	return s

static func bar(col: Color, h: int = 8) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.custom_minimum_size = Vector2(0, h)
	pb.show_percentage = false
	pb.add_theme_stylebox_override("background", box(TRACK, h / 2))
	pb.add_theme_stylebox_override("fill", box(col, h / 2))
	return pb

static func icon(name: String, size: float, col: Color = Color.TRANSPARENT) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://icons/%s.png" % name)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size, size)
	t.size = Vector2(size, size)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.modulate = col if col.a > 0.0 else icon_col(name)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t

## A row of stitches, used as a divider.
static func stitch(w: float = 0.0, col: Color = EDGE) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, 4)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var x := 2.0
		while x < c.size.x - 8.0:
			c.draw_line(Vector2(x, 2), Vector2(x + 7, 2), col, 2.5, true)
			x += 13.0)
	return c

## Round slider handle.
static func knob(col: Color = CORAL) -> ImageTexture:
	var im := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	for y in range(26):
		for x in range(26):
			var d := Vector2(x + 0.5 - 13, y + 0.5 - 13).length()
			var c := Color.WHITE.lerp(col, clampf(9.5 - d, 0, 1))
			c.a = clampf(12.5 - d, 0, 1)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)
