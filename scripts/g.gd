extends Node
## Global game state, economy and rules for Willowmere Acres.

signal toast(msg: String)
signal world_changed

const SAVE_PATH := "user://willowmere_save.json"
const CELL := 3.0
const MIN_PER_SEC := 1.2          # in-game minutes per real second
const DAY_START := 360.0          # 6:00
const PASS_OUT := 1560.0          # 2:00 next morning

const SEASONS := ["Spring", "Summer", "Autumn", "Winter"]

const CROPS := {
	"wheat": {"name": "Wheat", "days": 3.0, "seed": 3, "yield": 4, "seasons": [0, 1, 2], "nx": 2, "nz": 3},
	"potato": {"name": "Potatoes", "days": 4.0, "seed": 5, "yield": 3, "seasons": [0, 2], "nx": 2, "nz": 2},
	"carrot": {"name": "Carrots", "days": 3.0, "seed": 4, "yield": 4, "seasons": [0, 2], "nx": 3, "nz": 3, "skill": "seed_carrot"},
	"corn": {"name": "Corn", "days": 5.0, "seed": 6, "yield": 3, "seasons": [1, 2], "nx": 2, "nz": 2, "skill": "seed_corn"},
	"tomato": {"name": "Tomatoes", "days": 5.0, "seed": 7, "yield": 4, "seasons": [1], "nx": 2, "nz": 2, "skill": "seed_tomato"},
	"strawberry": {"name": "Strawberries", "days": 4.0, "seed": 10, "yield": 3, "seasons": [0, 1], "nx": 3, "nz": 2, "skill": "seed_strawberry"},
	"pumpkin": {"name": "Pumpkins", "days": 7.0, "seed": 12, "yield": 2, "seasons": [2], "nx": 1, "nz": 1, "skill": "seed_pumpkin"},
	"sunflower": {"name": "Sunflowers", "days": 6.0, "seed": 9, "yield": 2, "seasons": [0, 1], "nx": 2, "nz": 2, "skill": "seed_sunflower"},
	"lavender": {"name": "Lavender", "days": 6.0, "seed": 14, "yield": 3, "seasons": [0, 1, 2], "nx": 2, "nz": 2, "skill": "seed_lavender"},
}
const CROP_ORDER := ["wheat", "potato", "carrot", "corn", "tomato", "strawberry", "pumpkin", "sunflower", "lavender"]

## Fertilizers: grow = extra growth per night, bonus = extra crops at harvest.
const FERTS := {
	"basic": {"name": "Fertilizer", "price": 4.0, "grow": 0.25, "bonus": 1, "skill": "", "desc": "Faster growth and +1 crop per plot."},
	"compost": {"name": "Rich Compost", "price": 3.0, "grow": 0.35, "bonus": 1, "skill": "compost", "desc": "Cheaper and stronger than basic fertilizer."},
	"quickgrow": {"name": "Quick-Grow Mix", "price": 9.0, "grow": 0.6, "bonus": 1, "skill": "quickgrow", "desc": "Crops race up: +0.6 days of growth every night."},
	"golden": {"name": "Golden Tonic", "price": 20.0, "grow": 0.8, "bonus": 2, "skill": "golden_tonic", "desc": "Top-shelf tonic: big growth and +2 crops per plot."},
}
const FERT_ORDER := ["basic", "compost", "quickgrow", "golden"]

const ITEMS := {
	"wheat": {"name": "Wheat", "price": 3.5},
	"potato": {"name": "Potatoes", "price": 6.5},
	"corn": {"name": "Corn", "price": 8.0},
	"carrot": {"name": "Carrots", "price": 5.5},
	"tomato": {"name": "Tomatoes", "price": 9.0},
	"strawberry": {"name": "Strawberries", "price": 14.0},
	"pumpkin": {"name": "Pumpkins", "price": 38.0},
	"sunflower": {"name": "Sunflowers", "price": 16.0},
	"lavender": {"name": "Lavender", "price": 22.0},
	"egg": {"name": "Eggs", "price": 12.0},
	"milk": {"name": "Milk", "price": 24.0},
	"wool": {"name": "Wool", "price": 34.0},
	"truffle": {"name": "Truffles", "price": 55.0},
	"perch": {"name": "Perch", "price": 18.0},
	"trout": {"name": "Trout", "price": 30.0},
	"catfish": {"name": "Catfish", "price": 48.0},
}
const ITEM_ORDER := ["wheat", "potato", "carrot", "corn", "tomato", "strawberry", "pumpkin", "sunflower", "lavender", "egg", "milk", "wool", "truffle", "perch", "trout", "catfish"]
const FISH := ["perch", "trout", "catfish"]

const FIELDS := [
	{"id": "A", "name": "Home field", "x0": -62.0, "z0": -12.0, "cw": 12, "ch": 10, "price": 0},
	{"id": "B", "name": "East field", "x0": 26.0, "z0": -12.0, "cw": 12, "ch": 10, "price": 3500},
	{"id": "C", "name": "South field", "x0": -18.0, "z0": 30.0, "cw": 12, "ch": 8, "price": 2500},
]

const IMPLEMENTS := {
	"plow": {"name": "Plow", "price": 0, "desc": "Turns meadow and stubble into tilled soil."},
	"seeder": {"name": "Seeder", "price": 0, "desc": "Sows your selected seed into tilled soil."},
	"harvester": {"name": "Harvester header", "price": 0, "desc": "Gathers ripe crops into the hopper."},
	"sprayer": {"name": "Water sprayer", "price": 1200, "desc": "Waters a wide strip of crops as you drive."},
}
const IMP_ORDER := ["plow", "seeder", "harvester", "sprayer"]

const RECIPES := [
	{"name": "Eggs on toast", "need": {"egg": 2, "wheat": 2}, "hunger": 55, "fun": 5},
	{"name": "Potato soup", "need": {"potato": 3}, "hunger": 45, "fun": 4},
	{"name": "Corn chowder", "need": {"corn": 2, "milk": 1}, "hunger": 70, "fun": 10},
	{"name": "Grilled fish", "need": {"fish": 1}, "hunger": 50, "fun": 8},
	{"name": "Order a pizza", "cost": 30, "hunger": 50, "fun": 8},
]

const DECOR := [
	{"id": "flowers", "name": "Window flower boxes", "price": 120, "desc": "Bright blooms under the front windows."},
	{"id": "lanterns", "name": "Porch lanterns", "price": 180, "desc": "Warm light on the porch after dark."},
	{"id": "bench", "name": "Garden bench", "price": 150, "desc": "Sit and watch the fields to restore Fun."},
	{"id": "birdbath", "name": "Stone birdbath", "price": 90, "desc": "Songbirds visit the front yard."},
	{"id": "fence", "name": "White picket fence", "price": 260, "desc": "A proper front yard."},
	{"id": "swing", "name": "Porch swing", "price": 220, "desc": "Swing on the porch to restore Fun."},
]
const PAINTS := [["Oat", "e9dcc0"], ["Sage", "b9c8a4"], ["Barn red", "b5523b"], ["Sky", "a9c6d9"], ["Butter", "efd98a"], ["Chalk", "f4f1ea"]]

const ROSA_LINES := [
	"Morning! The bakery in town can't get enough of good wheat.",
	"I always say: water in the morning, rest in the evening.",
	"Sunflowers sell best in summer. Folks love them for the porch.",
	"Have you tried fishing at the pond? Catfish bite near dusk.",
	"Your dog looks happy. That's how you know a farm is doing well.",
	"Winter's quiet. A good time to fix up the house, I reckon.",
	"Rain tomorrow, maybe. My knee says so, anyway.",
	"Corn chowder with fresh milk. Nothing better on a cold day.",
]

# ---------------- state ----------------
var money := 0.0
var day := 1
var time := DAY_START
var energy := 100.0
var hunger := 85.0
var fun := 75.0
var inv := {}
var seeds := {}
var feed := 0
var fuel := 100.0
var hopper := {}
var hop_cap := 400
var imps := {}
var chickens := 0
var cows := 0
var pigs := 0
var sheep := 0
var eggs_wait := 0
var milk_wait := 0
var truffle_wait := 0
var wool_grow := 0.0
var pigs_day := 0
var sheep_day := 0
var sheep_shorn_day := -1
var decor := {}
var paint := "e9dcc0"
var friend := 0
var talked_day := 0
var pantry_day := 0
var hens_day := 0
var cows_day := 0
var order := {}
var weather := "sun"
var mult := {}
var owned := {}
var cells := {}
var stats := {}
var sel_seed := "wheat"
var ferts := {}
var sel_fert := "basic"
var player_pos := Vector3(2, 0, -20)
var tractor_pos := Vector3(10, 0, -19)
var tractor_heading := 0.0
var gifts_given := []
var gfx := 3
var vol_master := 80
var vol_amb := 70
var vol_sfx := 80
var fullscreen := false
var vsync := true
var xp := 0.0
var skills: Array = []

signal leveled(lv: int)

const BRANCHES := [["seeds", "Seeds & Soil"], ["cultivation", "Cultivation"], ["husbandry", "Husbandry"], ["homestead", "Homestead"]]
## pos = column/row inside the branch tree. One skill point each.
const SKILLS := {
	"seed_carrot": {"branch": "seeds", "name": "Carrot Seeds", "lvl": 1, "req": "", "icon": "carrot", "pos": Vector2(1, 0),
		"desc": "Rosa stocks carrot seeds for you. Spring and autumn, ready in 3 days.", "flavor": "Sweet, crunchy, pulled straight from the dirt."},
	"seed_corn": {"branch": "seeds", "name": "Sweet Corn", "lvl": 2, "req": "seed_carrot", "icon": "corn", "pos": Vector2(0, 1),
		"desc": "Unlocks corn seeds. Summer and autumn, and your cows love it.", "flavor": "Knee-high by the fourth of the month."},
	"compost": {"branch": "seeds", "name": "Rich Compost", "lvl": 2, "req": "seed_carrot", "icon": "compost", "pos": Vector2(1, 1),
		"desc": "Unlocks Rich Compost: cheaper than fertilizer and makes crops grow faster.", "flavor": "Yesterday's peelings, tomorrow's harvest."},
	"seed_tomato": {"branch": "seeds", "name": "Vine Tomatoes", "lvl": 2, "req": "seed_carrot", "icon": "tomato", "pos": Vector2(2, 1),
		"desc": "Unlocks tomato seeds. Summer only, 4 tomatoes per plot.", "flavor": "Warm from the sun, best eaten in the row."},
	"seed_pumpkin": {"branch": "seeds", "name": "Giant Pumpkins", "lvl": 3, "req": "seed_corn", "icon": "pumpkin", "pos": Vector2(0, 2),
		"desc": "Unlocks pumpkin seeds. Autumn only, slow, but each one sells for a fortune.", "flavor": "Bigger every morning."},
	"quickgrow": {"branch": "seeds", "name": "Quick-Grow Mix", "lvl": 4, "req": "compost", "icon": "flask", "pos": Vector2(1, 2),
		"desc": "Unlocks Quick-Grow Mix: crops gain almost a whole extra day of growth each night.", "flavor": "Rosa won't say what's in it."},
	"seed_strawberry": {"branch": "seeds", "name": "Berry Patch", "lvl": 3, "req": "seed_tomato", "icon": "berry", "pos": Vector2(2, 2),
		"desc": "Unlocks strawberry seeds. Spring and summer, ready in 4 days.", "flavor": "Half of them never make it to the basket."},
	"seed_sunflower": {"branch": "seeds", "name": "Sunflowers", "lvl": 4, "req": "seed_pumpkin", "icon": "flower", "pos": Vector2(0, 3),
		"desc": "Unlocks sunflower seeds. Tall golden blooms that sell well.", "flavor": "They follow the sun all day."},
	"golden_tonic": {"branch": "seeds", "name": "Golden Tonic", "lvl": 6, "req": "quickgrow", "icon": "flask", "pos": Vector2(1, 3),
		"desc": "Unlocks Golden Tonic: the best fertilizer, with +2 crops per plot.", "flavor": "Liquid sunshine in a bottle."},
	"seed_lavender": {"branch": "seeds", "name": "Lavender", "lvl": 5, "req": "seed_strawberry", "icon": "lavender", "pos": Vector2(2, 3),
		"desc": "Unlocks lavender seeds. Grows spring to autumn and sells for a premium.", "flavor": "The whole valley smells of it in June."},
	"green_thumb": {"branch": "cultivation", "name": "Green Thumb", "lvl": 1, "req": "", "icon": "leaf", "pos": Vector2(1, 0),
		"desc": "Your crops grow 15% faster every night.", "flavor": "Seasoned hands know what the soil wants."},
	"deep_roots": {"branch": "cultivation", "name": "Deep Roots", "lvl": 2, "req": "green_thumb", "icon": "drop", "pos": Vector2(0, 1),
		"desc": "Crops you forgot to water still grow at 75% speed instead of 50%.", "flavor": "Roots that reach for the water table."},
	"rich_soil": {"branch": "cultivation", "name": "Rich Soil", "lvl": 3, "req": "green_thumb", "icon": "sack", "pos": Vector2(2, 1),
		"desc": "Fertilizer gives double the growth boost.", "flavor": "Dark, crumbly, alive."},
	"bountiful": {"branch": "cultivation", "name": "Bountiful Harvest", "lvl": 4, "req": "deep_roots", "icon": "wheat", "pos": Vector2(0, 2),
		"desc": "Every harvest yields 25% more crops.", "flavor": "Heavy heads, full rows."},
	"frugal_engine": {"branch": "cultivation", "name": "Frugal Engine", "lvl": 4, "req": "rich_soil", "icon": "gear", "pos": Vector2(2, 2),
		"desc": "Your tractor burns 35% less fuel.", "flavor": "A well-tuned engine hums, it doesn't roar."},
	"master_grower": {"branch": "cultivation", "name": "Master Grower", "lvl": 6, "req": "bountiful", "icon": "sun", "pos": Vector2(1, 3),
		"desc": "All crops sell for 15% more at Rosa's stand.", "flavor": "Word travels about the best produce in the valley."},
	"gentle_hands": {"branch": "husbandry", "name": "Gentle Hands", "lvl": 1, "req": "", "icon": "heart", "pos": Vector2(1, 0),
		"desc": "Petting hens and brushing cows gives twice the fun.", "flavor": "They come running when they see you."},
	"good_layers": {"branch": "husbandry", "name": "Good Layers", "lvl": 2, "req": "gentle_hands", "icon": "egg", "pos": Vector2(0, 1),
		"desc": "Each fed hen has a 40% chance to lay a second egg.", "flavor": "Happy hens, full baskets."},
	"dairy_hand": {"branch": "husbandry", "name": "Dairy Hand", "lvl": 3, "req": "gentle_hands", "icon": "bottle", "pos": Vector2(2, 1),
		"desc": "Each fed cow has a 50% chance to give an extra bottle of milk.", "flavor": "Slow, steady, patient work."},
	"thrifty_feed": {"branch": "husbandry", "name": "Thrifty Feeder", "lvl": 4, "req": "good_layers", "icon": "sack", "pos": Vector2(0, 2),
		"desc": "Animals eat 30% less feed.", "flavor": "Nothing spilled, nothing wasted."},
	"best_in_show": {"branch": "husbandry", "name": "Best in Show", "lvl": 5, "req": "dairy_hand", "icon": "star", "pos": Vector2(2, 2),
		"desc": "Eggs, milk, wool and truffles sell for 25% more.", "flavor": "A blue ribbon on the barn door."},
	"loyal_companion": {"branch": "husbandry", "name": "Loyal Companion", "lvl": 6, "req": "thrifty_feed", "icon": "paw", "pos": Vector2(1, 3),
		"desc": "Biscuit keeps you cheerful: fun drains 30% slower.", "flavor": "A wagging tail fixes most days."},
	"hearty_cook": {"branch": "homestead", "name": "Hearty Cook", "lvl": 1, "req": "", "icon": "pot", "pos": Vector2(1, 0),
		"desc": "Home-cooked meals restore 30% more hunger.", "flavor": "Butter, salt, and time."},
	"early_riser": {"branch": "homestead", "name": "Early Riser", "lvl": 2, "req": "hearty_cook", "icon": "moon", "pos": Vector2(0, 1),
		"desc": "Wake with full energy, and energy drains 15% slower.", "flavor": "Up before the rooster."},
	"silver_tongue": {"branch": "homestead", "name": "Silver Tongue", "lvl": 3, "req": "hearty_cook", "icon": "coin", "pos": Vector2(2, 1),
		"desc": "Every market price is 8% better.", "flavor": "A smile and a fair word."},
	"angler": {"branch": "homestead", "name": "Patient Angler", "lvl": 3, "req": "early_riser", "icon": "fish", "pos": Vector2(0, 2),
		"desc": "Fish bite twice as fast and catfish are more common.", "flavor": "The pond rewards stillness."},
	"rosas_favourite": {"branch": "homestead", "name": "Rosa's Favourite", "lvl": 4, "req": "silver_tongue", "icon": "flower", "pos": Vector2(2, 2),
		"desc": "Friendship with Rosa grows 50% faster and her orders pay 25% more.", "flavor": "She saves you the last peach."},
	"cozy_home": {"branch": "homestead", "name": "Cozy Home", "lvl": 6, "req": "angler", "icon": "house", "pos": Vector2(1, 3),
		"desc": "Every decoration counts double toward home comfort.", "flavor": "Lanterns lit, kettle on."},
}

func has_skill(id: String) -> bool:
	return id in skills

static func xp_for(lv: int) -> float:
	return 50.0 * (lv - 1) * lv / 2.0

func level() -> int:
	var lv := 1
	while xp >= xp_for(lv + 1):
		lv += 1
	return lv

## One point at level 1, then two more every level.
func skill_points() -> int:
	return 1 + 2 * (level() - 1) - skills.size()

func crop_unlocked(k: String) -> bool:
	var sk: String = CROPS[k].get("skill", "")
	return sk == "" or has_skill(sk)

func fert_unlocked(k: String) -> bool:
	var sk: String = FERTS[k]["skill"]
	return sk == "" or has_skill(sk)

func unlocked_crops() -> Array:
	return CROP_ORDER.filter(func(k): return crop_unlocked(k))

func unlocked_ferts() -> Array:
	return FERT_ORDER.filter(func(k): return fert_unlocked(k))

## Which fertilizer a cell got ("" = none). Old saves stored true/false.
static func fert_of(c: Dictionary) -> String:
	var f = c["f"]
	if typeof(f) == TYPE_BOOL:
		return "basic" if f else ""
	return str(f)

static func fert_bonus(c: Dictionary) -> int:
	var f := fert_of(c)
	return int(FERTS[f]["bonus"]) if FERTS.has(f) else 0

func fert_name(k: String = "") -> String:
	return FERTS[sel_fert if k == "" else k]["name"]

func gain_xp(v: float) -> void:
	if v <= 0.0:
		return
	var before := level()
	xp += v
	var after := level()
	if after > before:
		say("Level up! You are now level %d and have %d skill points. Press K to unlock new seeds and skills." % [after, skill_points()])
		leveled.emit(after)

## "" if the skill can be unlocked now, otherwise the reason it can't.
func skill_block(id: String) -> String:
	var sk: Dictionary = SKILLS[id]
	if has_skill(id):
		return "Unlocked"
	if sk["req"] != "" and not has_skill(sk["req"]):
		return "Requires %s" % SKILLS[sk["req"]]["name"]
	if level() < int(sk["lvl"]):
		return "Reach level %d" % int(sk["lvl"])
	if skill_points() <= 0:
		return "No skill points"
	return ""

func unlock_skill(id: String) -> bool:
	if skill_block(id) != "":
		return false
	skills.append(id)
	say("Skill learned: %s" % SKILLS[id]["name"])
	for k in CROP_ORDER:
		if CROPS[k].get("skill", "") == id:
			seeds[k] = int(seeds[k]) + 10
			say("Rosa now sells %s seeds. She slipped you 10 to start." % CROPS[k]["name"].to_lower())
	for k in FERT_ORDER:
		if FERTS[k]["skill"] == id:
			ferts[k] = int(ferts[k]) + 10
			sel_fert = k
			say("%s unlocked: 10 bags added. Press Q with the fertilizer tool to switch." % FERTS[k]["name"])
	return true

func fuel_mult() -> float:
	return 0.65 if has_skill("frugal_engine") else 1.0

func yield_mult() -> float:
	return 1.25 if has_skill("bountiful") else 1.0

const SETTINGS_PATH := "user://settings.cfg"
const GFX_NAMES := ["Low", "Medium", "High", "Ultra"]

func load_settings() -> void:
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		gfx = clampi(int(cf.get_value("graphics", "quality_v2", 3)), 0, 3)
		fullscreen = bool(cf.get_value("graphics", "fullscreen", false))
		vsync = bool(cf.get_value("graphics", "vsync", true))
		vol_master = clampi(int(cf.get_value("audio", "master", 80)), 0, 100)
		vol_amb = clampi(int(cf.get_value("audio", "ambience", 70)), 0, 100)
		vol_sfx = clampi(int(cf.get_value("audio", "effects", 80)), 0, 100)

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("graphics", "quality_v2", gfx)
	cf.set_value("graphics", "fullscreen", fullscreen)
	cf.set_value("graphics", "vsync", vsync)
	cf.set_value("audio", "master", vol_master)
	cf.set_value("audio", "ambience", vol_amb)
	cf.set_value("audio", "effects", vol_sfx)
	cf.save(SETTINGS_PATH)

func _ready() -> void:
	load_settings()
	new_game()

func new_game() -> void:
	money = 1500.0
	day = 1
	time = DAY_START
	energy = 100.0
	hunger = 85.0
	fun = 75.0
	inv = {}
	for k in ITEMS:
		inv[k] = 0
	seeds = {}
	for k in CROP_ORDER:
		seeds[k] = 0
	seeds["wheat"] = 60
	seeds["potato"] = 20
	ferts = {}
	for k in FERT_ORDER:
		ferts[k] = 0
	ferts["basic"] = 10
	sel_fert = "basic"
	feed = 20
	fuel = 100.0
	hopper = {}
	hop_cap = 400
	imps = {"plow": true, "seeder": true, "harvester": true, "sprayer": false}
	chickens = 2
	cows = 0
	pigs = 0
	sheep = 0
	eggs_wait = 0
	milk_wait = 0
	truffle_wait = 0
	wool_grow = 0.0
	pigs_day = 0
	sheep_day = 0
	sheep_shorn_day = -1
	decor = {}
	paint = "e9dcc0"
	friend = 0
	talked_day = 0
	pantry_day = 0
	hens_day = 0
	cows_day = 0
	weather = "sun"
	owned = {"A": true}
	stats = {"earned": 0.0, "harvested": 0, "fish": 0}
	sel_seed = "wheat"
	gifts_given = []
	xp = 0.0
	skills = []
	cells = {}
	for f in FIELDS:
		var arr := []
		for i in range(int(f["cw"]) * int(f["ch"])):
			arr.append(blank_cell())
		cells[f["id"]] = arr
	player_pos = Vector3(2, 0, -20)
	tractor_pos = Vector3(10, 0, -19)
	tractor_heading = 0.0
	roll_prices()
	order = make_order()

func blank_cell() -> Dictionary:
	return {"s": 0, "c": "", "g": 0.0, "w": false, "f": "", "d": false}

# ---------------- helpers ----------------
func season(d: int = -1) -> int:
	if d < 0:
		d = day
	return int((d - 1) / 7) % 4

func season_name() -> String:
	return SEASONS[season()]

func year() -> int:
	return int((day - 1) / 28) + 1

func day_in_season() -> int:
	return (day - 1) % 7 + 1

func clock_text() -> String:
	var t := int(time) % 1440
	var h := t / 60
	var m := t % 60
	var ap := "am" if h < 12 else "pm"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, ap]

func money_text(v: float = -1.0) -> String:
	if v < 0:
		v = money
	var s := str(int(round(v)))
	var out := ""
	var c := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		c += 1
		if c % 3 == 0 and i > 0:
			out = "," + out
	return "$" + out

func mood() -> float:
	return (energy + hunger + fun) / 3.0

func comfort() -> int:
	return decor.size() * (2 if has_skill("cozy_home") else 1)

func mood_label() -> String:
	var m := mood()
	if m > 78:
		return "Joyful"
	if m > 58:
		return "Content"
	var low := minf(energy, minf(hunger, fun))
	if m > 35:
		if low == energy:
			return "Tired"
		if low == hunger:
			return "Peckish"
		return "Bored"
	if low == energy:
		return "Exhausted"
	if low == hunger:
		return "Starving"
	return "Gloomy"

func price_bonus() -> float:
	var b := 1.0 + friend / 1000.0
	if mood() > 78:
		b *= 1.1
	if has_skill("silver_tongue"):
		b *= 1.08
	return b

func price(item: String) -> float:
	var p := float(ITEMS[item]["price"]) * float(mult.get(item, 1.0)) * price_bonus()
	if has_skill("master_grower") and CROPS.has(item):
		p *= 1.15
	if has_skill("best_in_show") and item in ["egg", "milk", "wool", "truffle"]:
		p *= 1.25
	return p

func roll_prices() -> void:
	for k in ITEMS:
		var prev: float = mult.get(k, 1.0)
		mult[k] = clampf(prev + randf_range(-0.14, 0.14), 0.8, 1.25)
		mult[k + "_prev"] = prev

func trend(item: String) -> int:
	var a: float = mult.get(item, 1.0)
	var b: float = mult.get(item + "_prev", 1.0)
	if a > b + 0.02:
		return 1
	if a < b - 0.02:
		return -1
	return 0

func field_def(id: String) -> Dictionary:
	for f in FIELDS:
		if f["id"] == id:
			return f
	return {}

func hopper_total() -> int:
	var t := 0
	for k in hopper:
		t += int(hopper[k])
	return t

func fish_count() -> int:
	var t := 0
	for k in FISH:
		t += int(inv[k])
	return t

func in_season(crop: String) -> bool:
	return season() in CROPS[crop]["seasons"]

func is_ripe(c: Dictionary) -> bool:
	return int(c["s"]) == 2 and not c["d"] and float(c["g"]) >= float(CROPS[c["c"]]["days"])

func say(msg: String) -> void:
	toast.emit(msg)

func spend(amount: float) -> bool:
	if money + 0.001 < amount:
		say("Not enough money. You need %s." % money_text(amount))
		return false
	money -= amount
	return true

# ---------------- needs ----------------
func tick_needs(minutes: float, working: bool) -> void:
	var fun_rate := 0.035 * maxf(0.25, 1.0 - 0.07 * comfort())
	if has_skill("loyal_companion"):
		fun_rate *= 0.7
	var e_rate := 0.035 + (0.03 if working else 0.0)
	if has_skill("early_riser"):
		e_rate *= 0.85
	if hunger < 15:
		e_rate *= 1.6
	energy = clampf(energy - e_rate * minutes, 0, 100)
	hunger = clampf(hunger - 0.05 * minutes, 0, 100)
	fun = clampf(fun - fun_rate * minutes, 0, 100)

func use_energy(v: float) -> bool:
	if energy < 3:
		say("You're too tired. Head home for a nap or some sleep.")
		return false
	energy = maxf(0, energy - v)
	return true

func pass_time(minutes: float) -> void:
	time += minutes
	tick_needs(minutes, false)

# ---------------- market ----------------
func sell(item: String, n: int) -> void:
	n = mini(n, int(inv[item]))
	if n <= 0:
		return
	var v := price(item) * n
	inv[item] -= n
	money += v
	stats["earned"] = float(stats["earned"]) + v
	gain_xp(v / 25.0)
	say("Sold %d %s for %s" % [n, ITEMS[item]["name"].to_lower(), money_text(v)])

func sell_everything() -> void:
	var total := 0.0
	for k in ITEM_ORDER:
		var n := int(inv[k])
		if n > 0:
			total += price(k) * n
			inv[k] = 0
	if total > 0:
		money += total
		stats["earned"] = float(stats["earned"]) + total
		say("Sold everything for %s" % money_text(total))

func seed_price(crop: String) -> float:
	return float(CROPS[crop]["seed"]) * (1.0 - friend / 400.0)

func buy_seeds(crop: String, n: int) -> void:
	if not crop_unlocked(crop):
		return
	if spend(seed_price(crop) * n):
		seeds[crop] = int(seeds[crop]) + n
		say("Bought %d %s seeds" % [n, CROPS[crop]["name"].to_lower()])

func buy_fert(n: int, k: String = "basic") -> void:
	if not fert_unlocked(k):
		return
	if spend(float(FERTS[k]["price"]) * n):
		ferts[k] = int(ferts[k]) + n
		say("Bought %d bags of %s" % [n, FERTS[k]["name"].to_lower()])

func buy_feed(n: int) -> void:
	if spend(3.0 * n):
		feed += n
		say("Bought %d scoops of animal feed" % n)

func buy_chicken() -> void:
	if chickens >= 8:
		say("The coop is full.")
		return
	if spend(200):
		chickens += 1
		say("A new hen joins the flock!")
		world_changed.emit()

func buy_cow() -> void:
	if cows >= 4:
		say("The barn is full.")
		return
	if spend(850):
		cows += 1
		say("A new cow moves into the barn!")
		world_changed.emit()

func buy_pig() -> void:
	if pigs >= 6:
		say("The pig sty is full.")
		return
	if spend(600):
		pigs += 1
		say("A new pig trots into the sty, snuffling happily!")
		world_changed.emit()

func buy_sheep() -> void:
	if sheep >= 8:
		say("The sheep meadow is full.")
		return
	if spend(450):
		sheep += 1
		say("A new sheep joins the flock!")
		world_changed.emit()

func collect_truffles() -> void:
	if truffle_wait <= 0:
		say("No truffles yet. Well-fed pigs sniff them out overnight.")
		return
	inv["truffle"] += truffle_wait
	gain_xp(truffle_wait * 6.0)
	say("Collected %d truffles. The pigs look very proud." % truffle_wait)
	truffle_wait = 0

func wool_ready() -> int:
	return int(floor(wool_grow))

func shear_sheep() -> void:
	var n := wool_ready()
	if n <= 0:
		say("The fleeces are still growing. Each sheep is ready about every three days.")
		return
	wool_grow -= n
	inv["wool"] += n
	sheep_shorn_day = day
	use_energy(4)
	pass_time(30)
	gain_xp(n * 4.0)
	say("Sheared %d bags of wool" % n)

func scratch_pigs() -> void:
	if pigs_day == day:
		say("The pigs already had their back scratches today.")
		return
	pigs_day = day
	var fv := 20 if has_skill("gentle_hands") else 10
	fun = minf(100, fun + fv)
	pass_time(15)
	gain_xp(3)
	say("The pigs flop over for belly rubs. Fun +%d" % fv)

func pet_sheep() -> void:
	if sheep_day == day:
		say("The flock already had a visit today.")
		return
	sheep_day = day
	var fv := 16 if has_skill("gentle_hands") else 8
	fun = minf(100, fun + fv)
	pass_time(15)
	gain_xp(3)
	say("The sheep crowd round, baaing softly. Fun +%d" % fv)

func buy_imp(k: String) -> void:
	if imps.get(k, false):
		return
	if spend(float(IMPLEMENTS[k]["price"])):
		imps[k] = true
		say("%s delivered to the farm!" % IMPLEMENTS[k]["name"])
		world_changed.emit()

func buy_hopper() -> void:
	if hop_cap >= 1000:
		return
	if spend(1500):
		hop_cap += 300
		say("Hopper enlarged to %d" % hop_cap)

func buy_field(id: String) -> void:
	if owned.get(id, false):
		return
	var f := field_def(id)
	if spend(float(f["price"])):
		owned[id] = true
		say("The %s is yours now!" % f["name"].to_lower())
		world_changed.emit()

func buy_decor(id: String, cost: int) -> void:
	if decor.get(id, false):
		return
	if spend(cost):
		decor[id] = true
		fun = minf(100, fun + 10)
		say("Placed it! Your home feels cozier.")
		world_changed.emit()

func set_paint(hex: String) -> void:
	if paint == hex:
		return
	if spend(60):
		paint = hex
		fun = minf(100, fun + 6)
		say("Fresh paint! Looks lovely.")
		world_changed.emit()

func refuel(amount: float) -> float:
	var need := minf(amount, 100.0 - fuel)
	var cost := need * 1.5
	if money < cost:
		need = money / 1.5
		cost = money
	fuel += need
	money -= cost
	return cost

# ---------------- home ----------------
func can_cook(r: Dictionary) -> bool:
	if r.has("cost"):
		return money >= float(r["cost"])
	var need: Dictionary = r["need"]
	for k in need:
		if k == "fish":
			if fish_count() < int(need[k]):
				return false
		elif int(inv[k]) < int(need[k]):
			return false
	return true

func cook(r: Dictionary) -> void:
	if not can_cook(r):
		say("You're missing ingredients.")
		return
	if r.has("cost"):
		money -= float(r["cost"])
	else:
		var need: Dictionary = r["need"]
		for k in need:
			if k == "fish":
				var left := int(need[k])
				for f in FISH:
					while left > 0 and int(inv[f]) > 0:
						inv[f] -= 1
						left -= 1
			else:
				inv[k] -= int(need[k])
	var hg := float(r["hunger"]) * (1.3 if has_skill("hearty_cook") else 1.0)
	hunger = minf(100, hunger + hg)
	fun = minf(100, fun + float(r["fun"]))
	pass_time(30)
	gain_xp(6)
	say("Mmm, %s. Hunger +%d" % [r["name"].to_lower(), int(hg)])

func pantry_snack() -> void:
	if pantry_day == day:
		say("The pantry is bare until tomorrow.")
		return
	pantry_day = day
	hunger = minf(100, hunger + 22)
	pass_time(10)
	say("Bread and jam from the pantry. Hunger +22")

func nap() -> void:
	pass_time(120)
	energy = minf(100, energy + 28)
	say("A cozy nap. Energy +28")

func read_book() -> void:
	pass_time(60)
	fun = minf(100, fun + 25)
	say("You read a few chapters by the window. Fun +25")

# ---------------- animals ----------------
func collect_eggs() -> void:
	if eggs_wait <= 0:
		say("No eggs yet. Hens lay overnight when they're fed.")
		return
	inv["egg"] += eggs_wait
	gain_xp(eggs_wait * 2.0)
	say("Collected %d eggs" % eggs_wait)
	eggs_wait = 0

func collect_milk() -> void:
	if milk_wait <= 0:
		say("No milk yet. Cows give milk each morning when fed.")
		return
	inv["milk"] += milk_wait
	gain_xp(milk_wait * 3.0)
	say("Collected %d bottles of milk" % milk_wait)
	milk_wait = 0

func pet_hens() -> void:
	if hens_day == day:
		say("The hens already had their cuddles today.")
		return
	hens_day = day
	var fv := 16 if has_skill("gentle_hands") else 8
	fun = minf(100, fun + fv)
	pass_time(15)
	gain_xp(3)
	say("The hens cluck happily. Fun +%d" % fv)

func brush_cows() -> void:
	if cows_day == day:
		say("The cows are already brushed and shiny.")
		return
	cows_day = day
	var fv := 20 if has_skill("gentle_hands") else 10
	fun = minf(100, fun + fv)
	pass_time(20)
	gain_xp(3)
	say("The cows lean into the brush. Fun +%d" % fv)

# ---------------- Rosa ----------------
func talk_rosa() -> String:
	if talked_day == day:
		return "We already caught up today. Come by tomorrow!"
	talked_day = day
	friend = mini(100, friend + (9 if has_skill("rosas_favourite") else 6))
	gain_xp(3)
	fun = minf(100, fun + 6)
	pass_time(15)
	var line: String = ROSA_LINES[(day + friend) % ROSA_LINES.size()]
	for th in [30, 60, 90]:
		if friend >= th and not (th in gifts_given):
			gifts_given.append(th)
			if th == 30:
				var gift := "sunflower" if crop_unlocked("sunflower") else "wheat"
				seeds[gift] = int(seeds[gift]) + 20
				line += "\n\nShe hands you a pouch: 20 %s seeds. \"For a friend.\"" % CROPS[gift]["name"].to_lower()
			elif th == 60:
				ferts["basic"] = int(ferts["basic"]) + 40
				line += "\n\nShe gives you 40 bags of fertilizer from her shed."
			else:
				money += 500
				line += "\n\nShe presses $500 into your hand. \"For the farm. Don't argue.\""
	return line

func friend_label() -> String:
	if friend >= 90:
		return "Best friends"
	if friend >= 60:
		return "Close friends"
	if friend >= 30:
		return "Friends"
	if friend >= 10:
		return "Friendly"
	return "Acquaintance"

func make_order() -> Dictionary:
	var pool := []
	var se := season()
	for k in CROP_ORDER:
		if se in CROPS[k]["seasons"] and crop_unlocked(k):
			pool.append(k)
	if chickens > 0:
		pool.append("egg")
	if cows > 0:
		pool.append("milk")
	if sheep > 0:
		pool.append("wool")
	if pool.is_empty():
		return {}
	var it: String = pool[randi() % pool.size()]
	var qty := 0
	match it:
		"egg":
			qty = 6 + randi() % 7
		"milk", "wool":
			qty = 3 + randi() % 4
		"pumpkin":
			qty = 4 + randi() % 6
		"sunflower", "strawberry", "lavender":
			qty = 12 + randi() % 20
		_:
			qty = 25 + randi() % 50
	var pay := 1.7 * (1.25 if has_skill("rosas_favourite") else 1.0)
	return {"item": it, "qty": qty, "due": day + 3 + randi() % 3, "reward": int(round(ITEMS[it]["price"] * qty * pay))}

func deliver_order() -> void:
	if order.is_empty():
		return
	var it: String = order["item"]
	var q := int(order["qty"])
	if int(inv[it]) < q:
		say("You need %d %s. You have %d." % [q, ITEMS[it]["name"].to_lower(), int(inv[it])])
		return
	inv[it] -= q
	money += float(order["reward"])
	stats["earned"] = float(stats["earned"]) + float(order["reward"])
	friend = mini(100, friend + (15 if has_skill("rosas_favourite") else 10))
	gain_xp(30)
	say("Order delivered! +%s and Rosa beams at you." % money_text(float(order["reward"])))
	order = {}

# ---------------- day cycle ----------------
func new_day(passed_out: bool) -> Array:
	var rep := []
	var old_season := season()
	var winter_coming := season(day + 1) == 3 and old_season != 3
	var grown := 0
	for f in FIELDS:
		for c in cells[f["id"]]:
			if int(c["s"]) == 2 and not c["d"]:
				var was_ripe := is_ripe(c)
				var fk := fert_of(c)
				var fg: float = float(FERTS[fk]["grow"]) if FERTS.has(fk) else 0.0
				var gr := (1.0 if c["w"] else (0.75 if has_skill("deep_roots") else 0.5)) + fg * (2.0 if has_skill("rich_soil") else 1.0)
				c["g"] = float(c["g"]) + gr * (1.15 if has_skill("green_thumb") else 1.0)
				if not was_ripe:
					grown += 1
				if winter_coming:
					c["d"] = true
			c["w"] = false
	day += 1
	if passed_out:
		time = 480.0
		energy = 55.0
		fun = maxf(0, fun - 10)
		rep.append("You dozed off outside and woke up stiff at 8am.")
	else:
		var late := maxf(0, time - 1380.0)
		time = DAY_START
		energy = 100.0 if has_skill("early_riser") else clampf(100.0 - late / 6.0, 70, 100)
		fun = minf(100, fun + 4 * comfort())
	hunger = maxf(0, hunger - 15)
	var se := season()
	if se != old_season:
		rep.append("%s has arrived!" % SEASONS[se])
		if se == 3:
			rep.append("Frost has withered the remaining crops. Plow the fields again in spring.")
	var r := randf()
	if se == 3:
		weather = "snow" if r < 0.45 else ("cloud" if r < 0.7 else "sun")
	else:
		var rain_p: float = [0.3, 0.18, 0.32][se]
		weather = "rain" if r < rain_p else ("cloud" if r < rain_p + 0.25 else "sun")
	if weather == "rain":
		for f in FIELDS:
			for c in cells[f["id"]]:
				if int(c["s"]) == 2:
					c["w"] = true
		rep.append("Rain is falling. Your crops are watered for today.")
	if grown > 0:
		rep.append("Your crops grew overnight.")
	# animals
	if chickens > 0:
		var fed := 0
		var thrift := has_skill("thrifty_feed")
		var extra := 0
		for i in range(chickens):
			var ok := false
			if feed > 0:
				if not (thrift and randf() < 0.3):
					feed -= 1
				ok = true
			elif int(inv["wheat"]) > 0:
				if not (thrift and randf() < 0.3):
					inv["wheat"] -= 1
				ok = true
			if ok:
				fed += 1
				if has_skill("good_layers") and randf() < 0.4:
					extra += 1
		eggs_wait += fed + extra
		if fed < chickens:
			rep.append("%d hens went hungry. Buy feed or keep wheat in storage." % (chickens - fed))
		else:
			rep.append("Your hens laid %d eggs." % fed)
	if cows > 0:
		var fedc := 0
		var thriftc := has_skill("thrifty_feed")
		var extra_m := 0
		for i in range(cows):
			var okc := false
			if feed >= 2:
				feed -= 1 if (thriftc and randf() < 0.6) else 2
				okc = true
			elif int(inv["corn"]) >= 2:
				inv["corn"] -= 1 if (thriftc and randf() < 0.6) else 2
				okc = true
			if okc:
				fedc += 1
				if has_skill("dairy_hand") and randf() < 0.5:
					extra_m += 1
		milk_wait += fedc + extra_m
		if fedc < cows:
			rep.append("%d cows went hungry. They eat 2 feed or 2 corn each." % (cows - fedc))
		else:
			rep.append("Your cows gave %d bottles of milk." % fedc)
	if pigs > 0:
		var fedp := 0
		var thriftp := has_skill("thrifty_feed")
		var found := 0
		for i in range(pigs):
			var okp := false
			if feed >= 2:
				feed -= 1 if (thriftp and randf() < 0.6) else 2
				okp = true
			else:
				for scrap in ["potato", "carrot", "pumpkin"]:
					if int(inv[scrap]) >= 2:
						inv[scrap] -= 1 if (thriftp and randf() < 0.6) else 2
						okp = true
						break
			if okp:
				fedp += 1
				if randf() < (0.45 if has_skill("good_layers") else 0.3):
					found += 1
		truffle_wait += found
		if fedp < pigs:
			rep.append("%d pigs went hungry. They eat 2 feed, or 2 potatoes, carrots or pumpkins." % (pigs - fedp))
		elif found > 0:
			rep.append("Your pigs sniffed out %d truffles overnight!" % found)
	if sheep > 0:
		var feds := 0
		if old_season != 3 and se != 3:
			feds = sheep
		else:
			for i in range(sheep):
				if feed > 0:
					if not (has_skill("thrifty_feed") and randf() < 0.3):
						feed -= 1
					feds += 1
				elif int(inv["wheat"]) > 0:
					inv["wheat"] -= 1
					feds += 1
		var before := wool_ready()
		wool_grow += feds * (0.45 if has_skill("dairy_hand") else 0.34)
		if feds < sheep:
			rep.append("%d sheep went hungry. In winter they need 1 feed or 1 wheat each." % (sheep - feds))
		if wool_ready() > before:
			rep.append("The sheep's fleeces are thick: %d bags of wool ready to shear." % wool_ready())
	roll_prices()
	if not order.is_empty() and day > int(order["due"]):
		rep.append("Rosa found someone else to fill her order. No hard feelings.")
		order = {}
	if order.is_empty() and day % 2 == 0:
		order = make_order()
		if not order.is_empty():
			rep.append("Rosa has a new order for you at the market stand.")
	save_game()
	return rep

# ---------------- save / load ----------------
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save_game() -> void:
	var d := {
		"money": money, "day": day, "time": time, "energy": energy, "hunger": hunger, "fun": fun,
		"inv": inv, "seeds": seeds, "ferts": ferts, "sel_fert": sel_fert, "feed": feed, "fuel": fuel, "hopper": hopper,
		"hop_cap": hop_cap, "imps": imps, "chickens": chickens, "cows": cows, "pigs": pigs, "sheep": sheep, "truffle_wait": truffle_wait, "wool_grow": wool_grow, "pigs_day": pigs_day, "sheep_day": sheep_day, "eggs_wait": eggs_wait,
		"milk_wait": milk_wait, "decor": decor, "paint": paint, "friend": friend, "talked_day": talked_day,
		"pantry_day": pantry_day, "hens_day": hens_day, "cows_day": cows_day, "order": order,
		"weather": weather, "mult": mult, "owned": owned, "cells": cells, "stats": stats,
		"sel_seed": sel_seed, "gifts_given": gifts_given, "xp": xp, "skills": skills,
		"player_pos": [player_pos.x, player_pos.z], "tractor_pos": [tractor_pos.x, tractor_pos.z],
		"tractor_heading": tractor_heading,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(d))
		f.close()

func load_game() -> bool:
	if not has_save():
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return false
	new_game()
	money = float(d.get("money", money))
	day = int(d.get("day", 1))
	time = float(d.get("time", DAY_START))
	energy = float(d.get("energy", 100))
	hunger = float(d.get("hunger", 80))
	fun = float(d.get("fun", 70))
	for k in d.get("inv", {}):
		inv[k] = int(d["inv"][k])
	for k in d.get("seeds", {}):
		if CROPS.has(k):
			seeds[k] = int(d["seeds"][k])
	if d.has("ferts"):
		for k in d["ferts"]:
			if FERTS.has(k):
				ferts[k] = int(d["ferts"][k])
	else:
		ferts["basic"] = int(d.get("fert", 0))
	sel_fert = str(d.get("sel_fert", "basic"))
	if not FERTS.has(sel_fert):
		sel_fert = "basic"
	feed = int(d.get("feed", 0))
	fuel = float(d.get("fuel", 100))
	hopper = {}
	for k in d.get("hopper", {}):
		hopper[k] = int(d["hopper"][k])
	hop_cap = int(d.get("hop_cap", 400))
	imps = d.get("imps", imps)
	chickens = int(d.get("chickens", 2))
	cows = int(d.get("cows", 0))
	pigs = int(d.get("pigs", 0))
	sheep = int(d.get("sheep", 0))
	truffle_wait = int(d.get("truffle_wait", 0))
	wool_grow = float(d.get("wool_grow", 0.0))
	pigs_day = int(d.get("pigs_day", 0))
	sheep_day = int(d.get("sheep_day", 0))
	eggs_wait = int(d.get("eggs_wait", 0))
	milk_wait = int(d.get("milk_wait", 0))
	decor = d.get("decor", {})
	paint = str(d.get("paint", paint))
	friend = int(d.get("friend", 0))
	talked_day = int(d.get("talked_day", 0))
	pantry_day = int(d.get("pantry_day", 0))
	hens_day = int(d.get("hens_day", 0))
	cows_day = int(d.get("cows_day", 0))
	order = d.get("order", {})
	weather = str(d.get("weather", "sun"))
	mult = d.get("mult", mult)
	owned = d.get("owned", owned)
	stats = d.get("stats", stats)
	sel_seed = str(d.get("sel_seed", "wheat"))
	if not CROPS.has(sel_seed):
		sel_seed = "wheat"
	xp = float(d.get("xp", 0.0))
	skills = []
	for sk in d.get("skills", []):
		if SKILLS.has(str(sk)):
			skills.append(str(sk))
	gifts_given = []
	for g in d.get("gifts_given", []):
		gifts_given.append(int(g))
	var dc: Dictionary = d.get("cells", {})
	for fid in dc:
		var arr := []
		for c in dc[fid]:
			arr.append({"s": int(c["s"]), "c": str(c["c"]), "g": float(c["g"]), "w": bool(c["w"]), "f": fert_of(c), "d": bool(c["d"])})
		cells[fid] = arr
	var pp: Array = d.get("player_pos", [2, -20])
	player_pos = Vector3(float(pp[0]), 0, float(pp[1]))
	var tp: Array = d.get("tractor_pos", [10, -19])
	tractor_pos = Vector3(float(tp[0]), 0, float(tp[1]))
	tractor_heading = float(d.get("tractor_heading", 0.0))
	return true
