class_name Wardrobe
extends RefCounted
## How the farmer looks: skin, hair, face, hats and clothes, all free to change whenever you
## like. Every piece is its own little sculpted model (tools/sculpt/wardrobe.py) made round
## the same body, so anything goes with anything.

const HAIRS := [["tousled", "Tousled"], ["crop", "Short"], ["bob", "Bob"], ["waves", "Long waves"], ["ponytail", "Ponytail"], ["braids", "Plaits"], ["curls", "Curls"], ["buns", "Space buns"]]
const HATS := [["none", "No hat"], ["straw", "Straw hat"], ["western", "Cowboy hat"], ["cap", "Farm cap"], ["scarf", "Headscarf"], ["beanie", "Bobble hat"], ["flowers", "Flower crown"],
	["bunny", "Bunny ears"], ["stars", "Starry headband"], ["pumpkin", "Pumpkin hat"], ["muffs", "Fluffy earmuffs"], ["party", "Party hat"]]
## What the colours on the Clothes page paint, for each outfit: main, top and accent.
const PAINTS := {"overalls": ["Overalls", "Shirt", "Neckerchief"], "flannel": ["Jeans", "Shirt", ""], "jumper": ["Trousers", "Jumper", "Stripes"], "dress": ["Dress", "Blouse", "Bow"], "raincoat": ["Coat", "", "Wellies"],
	"tee": ["Shorts", "T-shirt", "Shoes"], "sundress": ["Dress", "", "Ribbons"], "cardigan": ["Skirt", "Blouse", "Cardigan"], "waistcoat": ["Waistcoat", "Shirt", "Bow tie"], "duffle": ["Coat", "", "Scarf"],
	"pyjamas": ["Pyjamas", "", "Slippers"], "smock": ["Smock", "", "Neckerchief"], "poncho": ["Poncho", "Shirt", "Pattern"], "whites": ["Apron", "Tea towel", "Neckerchief"]}
const LONG := ["raincoat", "duffle", "pyjamas", "smock"]        # sleeves in the main colour
## Keepsakes: these have to be won at the seasonal celebrations, or given by a neighbour.
const WON := {"bunny": "Painted Egg Hunt, spring 4", "stars": "Fireworks Night, summer 4", "pumpkin": "Pumpkin Night, autumn 4", "muffs": "Snow Day, winter 4", "party": "Share the cake at a birthday party",
	"smock": "A present from Applecross Orchard", "poncho": "A present from Loomfield", "whites": "A present from Quint's Kitchen Garden"}
const OUTFITS := [["overalls", "Overalls"], ["flannel", "Checked shirt"], ["jumper", "Cosy jumper"], ["dress", "Pinafore dress"], ["raincoat", "Raincoat"],
	["tee", "Tee and shorts"], ["sundress", "Sundress"], ["cardigan", "Cardigan"], ["waistcoat", "Waistcoat"], ["duffle", "Duffle coat"], ["pyjamas", "Pyjamas"],
	["smock", "Orchard smock"], ["poncho", "Woven poncho"], ["whites", "Cook's whites"]]
const GLASSES := [["none", "None"], ["glasses", "Round"], ["halfmoon", "Half-moon"]]
const BEARDS := [["none", "None"], ["moustache", "Moustache"], ["beard", "Beard"]]
const CHEEKS := [["freckles", "Freckles"], ["rosy", "Rosy"], ["plain", "Plain"]]
const LASHES := [["soft", "Soft"], ["long", "Long"]]

const SKINS := ["fbdcc4", "f0c19c", "e0a87e", "c98a62", "a96f4a", "8a5638", "6b4230", "50301f"]
const HAIR_COLS := ["2c211f", "4a2b22", "7d4b2a", "a8693a", "c9562e", "e0a94f", "f3dca0", "b9b2ae", "e58fa0", "6f8fc4"]
const EYES := ["7a4a26", "4a2e20", "5b7a3a", "3f7fa8", "7a8792", "8a63a8"]
const CLOTHS := ["5a83b4", "3d5578", "8fbfb0", "6f9a5a", "f3cf7c", "e8804a", "d9584a", "e59aa2", "9a7fc0", "a9713f", "f6ead2", "54484a"]

const START := {"hair": "tousled", "hat": "straw", "outfit": "overalls", "glasses": "none", "beard": "none", "cheeks": "freckles", "lashes": "soft",
	"skin": "f0c19c", "hair_col": "7d4b2a", "eyes": "7a4a26", "main": "5a83b4", "top": "f6ead2", "accent": "e8804a"}
const LISTS := {"hair": HAIRS, "hat": HATS, "outfit": OUTFITS, "glasses": GLASSES, "beard": BEARDS, "cheeks": CHEEKS, "lashes": LASHES}
const COLS := {"skin": SKINS, "hair_col": HAIR_COLS, "eyes": EYES, "main": CLOTHS, "top": CLOTHS, "accent": CLOTHS}

## How far each hat comes down (height above the middle of the head, tilt): hair above
## that line is tucked away underneath.
const TUCK := {"straw": [0.105, -0.10], "western": [0.105, -0.10], "cap": [0.108, -0.12], "scarf": [0.118, -0.42], "beanie": [0.092, -0.14], "pumpkin": [0.105, -0.13]}

static var now: Dictionary = START.duplicate()      # what the farmer is wearing

## Whatever a save file says, made sensible.
static func tidy(d: Variant) -> Dictionary:
	var out := START.duplicate()
	if d is Dictionary:
		for k in LISTS:
			for o in LISTS[k]:
				if str(d.get(k, "")) == o[0]:
					out[k] = o[0]
		for k in COLS:
			if str(d.get(k, "")) in COLS[k]:
				out[k] = str(d[k])
	return out

static func surprise(won: Array = []) -> Dictionary:
	var out := {}
	for k in LISTS:
		out[k] = LISTS[k].filter(func(o): return not WON.has(o[0]) or o[0] in won).pick_random()[0]
	for k in COLS:
		out[k] = COLS[k].pick_random()
	# most people haven't a beard or glasses
	if randf() < 0.65:
		out["beard"] = "none"
	if randf() < 0.65:
		out["glasses"] = "none"
	while out["top"] == out["main"]:
		out["top"] = CLOTHS.pick_random()
	return out

static func stride(d: Dictionary) -> float:
	return 0.72 if d["outfit"] in ["dress", "sundress", "cardigan"] else 1.0

static func _darker(hex: String, by: float) -> String:
	return Color(hex).darkened(by).to_html(false)

static func _lighter(hex: String, by: float) -> String:
	return Color(hex).lightened(by).to_html(false)

## Colour, second colour and pattern for each kind of piece.
static func _mats(d: Dictionary) -> Dictionary:
	var main: String = d["main"]
	var top: String = d["top"]
	var acc: String = d["accent"]
	var outfit: String = d["outfit"]
	var pale := Color(top).get_luminance() > 0.5
	var out := {
		"hair": [d["hair_col"], _darker(d["hair_col"], 0.4), ""],
		"main": [main, "c9a25e", "plain" if outfit == "raincoat" else "twill"],
		"skin": [d["skin"], "", "plain"], "apple": ["d9483f", "", "plain"],
		"skirt": [main, "fdf6e6", "dots"] if outfit == "sundress" else [main, _darker(main, 0.25), "gingham" if outfit == "cardigan" else "weave"],
		"legs": ["5a5f6b", "fdf6e6", "check"] if outfit == "whites" else ["4d5870", "", "twill"],
		"cuff": [_lighter(main, 0.32), "", "twill"],
		"top": [top, _darker(top, 0.42) if pale else _lighter(top, 0.4), "gingham" if outfit == "flannel" else ("stripes" if outfit == "tee" else ("twill" if outfit == "raincoat" else "weave"))],
		"knit": [top, acc, "knit"] if outfit == "jumper" else ([main, acc if acc != main else "fdf6e6", "poncho"] if outfit == "poncho" else [acc, _darker(acc, 0.18) if outfit != "duffle" else "fdf6e6", "knit"]),
		"band": [acc, "", "weave"],
		"hat": [main, "", "twill"],
		"hatdot": [acc, "fdf6e6" if Color(acc).get_luminance() < 0.75 else "c9584a", "dots"],
		"straw": ["edcb7c", "c99c4c", "straw"],
		"felt": ["b07a4a", "", "weave"],
		"trim": ["fdf6e6", "", "weave"], "sock": ["fdf3e2", "", "plain"],
		"petal": ["fffaf0", "", "plain"], "yolk": ["f0b440", "", "plain"], "leaf": ["7fa85a", "", "plain"],
		"bloom_a": ["ef9aa6", "", "plain"], "bloom_b": ["f3cf7c", "", "plain"], "bloom_c": ["a996d6", "", "plain"],
		"pumpkin": ["ee8f3f", "", "plain"],
		"brass": ["e2b855", "", "metal"], "button": ["f7e9cc", "", "plain"], "frame": ["5a4038", "", "leather"] if Color(d["skin"]).get_luminance() > 0.45 else ["e2b855", "", "metal"],
		"shoe": ["8a5636", "", "leather"], "sole": ["4b3428", "", "leather"], "welly": [acc, "", "leather"],
	}
	match outfit:
		"sundress":
			out["main"] = [main, "fdf6e6", "dots"]
		"pyjamas":
			out["main"] = [main, _lighter(main, 0.62) if Color(main).get_luminance() < 0.75 else _darker(main, 0.2), "dots"]
		"smock":
			out["main"] = [main, "fdf6e6" if Color(main).get_luminance() < 0.7 else "c98f5c", "coat"]
		"duffle":
			out["main"] = [main, _darker(main, 0.2), "weave"]
		"tee":
			out["top"] = [top, _darker(top, 0.35) if pale else "fdf6e6", "stripes"]
		"poncho":
			out["main"] = ["6b5a4c", "", "twill"]
			out["cuff"] = ["8a7664", "", "twill"]
	return out

static func face_of(d: Dictionary) -> Dictionary:
	var dark := 1.0 - Color(d["skin"]).get_luminance()
	return {"skin": d["skin"], "iris": d["eyes"], "brow": _darker(d["hair_col"], 0.3),
		"lash": 1.0 if d["lashes"] == "long" else 0.45, "blush": {"rosy": 1.15, "freckles": 0.75, "plain": 0.4}[d["cheeks"]] * (1.0 - dark * 0.35),
		"freckles": 0.8 if d["cheeks"] == "freckles" else 0.0, "smile": 1.0,
		"lip": "c4605a", "lip_amt": 0.3 if d["lashes"] == "long" else 0.0}

## Dresses someone made with Folk.make(…, "farmer").
static func wear(p: Dictionary, d: Dictionary) -> void:
	for n in p.get("worn", []):
		n.get_parent().remove_child(n)
		n.queue_free()
	var worn := []
	var mats := _mats(d)
	var hat: String = d["hat"]
	var pieces := ["hair_" + String(d["hair"]), "outfit_" + String(d["outfit"])]
	if hat != "none":
		pieces.append("hat_" + hat)
	for k in ["glasses", "beard"]:
		if d[k] != "none":
			pieces.append("extra_" + String(d[k]))
	for piece in pieces:
		var from: Node3D = (load("res://models/%s.scn" % piece) as PackedScene).instantiate()
		for part in from.get_children():
			var to: Node3D = p[String(part.name)]
			for mi in part.get_children():
				var slot := String(mi.name)
				part.remove_child(mi)
				mi.owner = null
				to.add_child(mi)
				worn.append(mi)
				mi.set_meta("slot", slot)
				var c: Array = mats[slot]
				mi.material_override = Folk.soft_mat(c[0], c[1], c[2], slot == "hair")
				if slot in ["frame", "brass"]:
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if slot == "hair" and piece.begins_with("hair_") and TUCK.has(hat):
					mi.set_instance_shader_parameter("tuck", Vector2(TUCK[hat][0], TUCK[hat][1]))
				var limb := String(to.name)
				if limb.begins_with("arm") or limb.begins_with("leg"):
					mi.set_instance_shader_parameter("joint", Folk.ELBOW if limb.begins_with("arm") else Folk.KNEE)
					mi.set_instance_shader_parameter("bend", float(p["bend"].get(limb, 0.0)))
		from.free()
	p["worn"] = worn
	p["stride"] = stride(d)
	var f := face_of(d)
	for m in [p["face"], p["skin"]]:
		for k in f:
			m.set_shader_parameter(k, Color(String(f[k])) if f[k] is String else float(f[k]))
	B.no_gi(p["root"])
	if p.get("seated", false):
		sit(p)

static func stand(p: Dictionary) -> void:
	p["seated"] = false
	for mi in p.get("worn", []):
		if mi.get_meta("slot") == "skirt":
			mi.transform = Transform3D.IDENTITY

## A skirt has to come along when its wearer sits down.
static func sit(p: Dictionary) -> void:
	p["seated"] = true
	for mi in p.get("worn", []):
		if mi.get_meta("slot") == "skirt":
			var turn := Basis(Vector3.RIGHT, -1.15)
			var waist := Vector3(0, 0.72, 0.0)
			mi.transform = Transform3D(turn, waist - turn * waist)
