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

# ---------------- content (loaded from data/*.json) ----------------
## All crops, prices, animals, skills, recipes and decorations live in the data/ folder.
## Edit those files to change the game's content; no code changes needed.
const DATA_DIR := "res://data/"
const SEASON_KEYS := ["spring", "summer", "autumn", "winter"]
var CROPS := {}
var CROP_ORDER: Array = []
var FERTS := {}
var FERT_ORDER: Array = []
var ITEMS := {}
var ITEM_ORDER: Array = []
var FISH: Array = []
var FIELDS: Array = []
var IMPLEMENTS := {}
var IMP_ORDER: Array = []
var RECIPES: Array = []
var DECOR: Array = []
var PAINTS: Array = []
var ROSA_LINES: Array = []
var BRANCHES: Array = []
var SKILLS := {}
var ANIMALS := {}
var ECON := {}
var ORDERS_CFG := {}
var CUSTOMERS := {}
var BUILDS := {}            # woodcutting numbers ("chop") and the workbench projects
var LETTERS := {}           # the mailbox: welcome, season, thank-you and chatter letters
var FAIRS := {}             # the seasonal fair and its basket contest
var GOALS: Array = []       # long-term valley goals shown in the journal
const GOAL_KINDS := ["harvested", "orders", "fish", "wood", "built", "foraged", "friends", "gold_ribbons", "ribbons", "fields", "animals", "earned", "skills"]
var PROJECTS: Array = []
## Problems found while loading data files (shown on screen and printed).
var data_errors: Array = []
## True when a data file couldn't be read at all (the game can't start).
var data_fatal := false

func _init() -> void:
	load_data()

## Reads one JSON file. Whole numbers become ints, except keys listed in `floats`.
func _read(file: String, floats: Array = ["days", "grow", "price", "per_day"]) -> Variant:
	var path := DATA_DIR + file
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		data_errors.append("%s: file is missing" % file)
		data_fatal = true
		return {}
	var j := JSON.new()
	if j.parse(f.get_as_text()) != OK:
		data_errors.append("%s line %d: %s" % [file, j.get_error_line(), j.get_error_message()])
		data_fatal = true
		return {}
	return _fix(j.data, "", floats)

func _fix(v: Variant, key: String, floats: Array) -> Variant:
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _fix(v[k], k, floats)
		return out
	if v is Array:
		var a := []
		for x in v:
			a.append(_fix(x, key, floats))
		return a
	if v is float and not (key in floats) and v == floorf(v):
		return int(v)
	return v

## Checks every entry has the fields the game needs, so a typo shows up as a clear message.
func _need(file: String, table: Dictionary, keys: Array) -> void:
	for id in table:
		for k in keys:
			if not (table[id] is Dictionary) or not table[id].has(k):
				data_errors.append("%s: \"%s\" is missing \"%s\"" % [file, id, k])

func load_data() -> void:
	data_errors = []
	data_fatal = false
	CROPS = _read("crops.json")
	_need("crops.json", CROPS, ["name", "days", "seed", "yield", "seasons", "nx", "nz"])
	for k in CROPS:
		var se := []
		for s in CROPS[k].get("seasons", []):
			var i := SEASON_KEYS.find(String(s).to_lower())
			if i < 0:
				data_errors.append("crops.json: \"%s\" has an unknown season \"%s\"" % [k, s])
			else:
				se.append(i)
		CROPS[k]["seasons"] = se
		CROPS[k]["days"] = float(CROPS[k].get("days", 1.0))
	CROP_ORDER = CROPS.keys()
	ITEMS = _read("items.json")
	_need("items.json", ITEMS, ["name", "price"])
	ITEM_ORDER = ITEMS.keys()
	FISH = []
	for k in ITEMS:
		if ITEMS[k].get("fish", false):
			FISH.append(k)
	FERTS = _read("fertilizers.json")
	_need("fertilizers.json", FERTS, ["name", "price", "grow", "bonus", "skill", "desc"])
	FERT_ORDER = FERTS.keys()
	FIELDS = _read("fields.json", [])
	IMPLEMENTS = _read("implements.json", [])
	_need("implements.json", IMPLEMENTS, ["name", "price", "desc"])
	IMP_ORDER = IMPLEMENTS.keys()
	RECIPES = _read("recipes.json", [])
	var dec: Dictionary = _read("decor.json", [])
	DECOR = dec.get("decorations", [])
	PAINTS = dec.get("paints", [])
	ROSA_LINES = (_read("dialogue.json", []) as Dictionary).get("rosa_lines", [])
	var sk: Dictionary = _read("skills.json", [])
	BRANCHES = sk.get("branches", [])
	SKILLS = sk.get("skills", {})
	_need("skills.json", SKILLS, ["branch", "name", "lvl", "req", "icon", "pos", "desc"])
	for k in SKILLS:
		var p: Array = SKILLS[k].get("pos", [0, 0])
		SKILLS[k]["pos"] = Vector2(p[0], p[1])
	ANIMALS = _read("animals.json", ["per_day", "good_layers", "dairy_hand"])
	_need("animals.json", ANIMALS, ["name", "price", "max", "feed", "feed_alt", "product", "per_day"])
	ECON = _read("economy.json", ["spring", "summer", "autumn"])
	ORDERS_CFG = _read("orders.json", ["price_bonus_per_tier", "pay", "pay_per_tier"])
	CUSTOMERS = {}
	for c in ORDERS_CFG.get("customers", []):
		CUSTOMERS[c["id"]] = c
		for it in c.get("likes", []):
			if not ITEMS.has(it):
				data_errors.append("orders.json: \"%s\" likes \"%s\", which isn't in items.json" % [c["id"], it])
	BUILDS = _read("builds.json", [])
	PROJECTS = BUILDS.get("projects", [])
	for pr in PROJECTS:
		for key in ["id", "name", "wood", "price", "desc"]:
			if not pr.has(key):
				data_errors.append("builds.json: a project is missing \"%s\"" % key)
	for key in ["swings", "energy", "minutes", "wood_min", "wood_max", "regrow_days", "firewood_price"]:
		if not BUILDS.get("chop", {}).has(key):
			data_errors.append("builds.json: \"chop\" is missing \"%s\"" % key)
	LETTERS = _read("letters.json", ["thanks_chance"])
	FAIRS = _read("festivals.json", ["open", "close"])
	GOALS = _read("goals.json", []).get("goals", [])
	for gl in GOALS:
		for key in ["id", "title", "desc", "kind", "target", "reward"]:
			if not gl.has(key):
				data_errors.append("goals.json: a goal is missing \"%s\"" % key)
		if not (String(gl.get("kind", "")) in GOAL_KINDS):
			data_errors.append("goals.json: goal \"%s\" has an unknown kind \"%s\"" % [gl.get("id", "?"), gl.get("kind", "")])
	if FAIRS.get("fairs", []).size() != 4:
		data_errors.append("festivals.json: \"fairs\" needs one fair for each of the 4 seasons")
	for key in ["day_of_season", "open", "close", "tiers", "letter"]:
		if not FAIRS.has(key):
			data_errors.append("festivals.json: missing \"%s\"" % key)
	for l in _all_letters():
		for key in ["from", "title", "body"]:
			if not l.has(key):
				data_errors.append("letters.json: a letter is missing \"%s\"" % key)
	_load_extras()
	# cross-checks between files
	for k in CROPS:
		if not ITEMS.has(k):
			data_errors.append("crops.json: \"%s\" has no sell price in items.json" % k)
		var s: String = CROPS[k].get("skill", "")
		if s != "" and not SKILLS.has(s):
			data_errors.append("crops.json: \"%s\" needs skill \"%s\", which isn't in skills.json" % [k, s])
	for k in FERTS:
		var s: String = FERTS[k].get("skill", "")
		if s != "" and not SKILLS.has(s):
			data_errors.append("fertilizers.json: \"%s\" needs skill \"%s\", which isn't in skills.json" % [k, s])
	for k in ANIMALS:
		if not ITEMS.has(ANIMALS[k]["product"]):
			data_errors.append("animals.json: \"%s\" makes \"%s\", which isn't in items.json" % [k, ANIMALS[k]["product"]])
	for e in data_errors:
		push_error("DATA: " + e)

## Shortcut for animal numbers, e.g. animal("pig", "price").
func animal(kind: String, key: String) -> Variant:
	return ANIMALS[kind][key]

func econ(key: String) -> Variant:
	return ECON[key]

## Extra output from learned skills, e.g. Good Layers gives hens a chance of a second egg.
func skill_bonus(kind: String) -> float:
	var b := 0.0
	var sb: Dictionary = ANIMALS[kind].get("skill_bonus", {})
	for sk in sb:
		if has_skill(sk):
			b += float(sb[sk])
	return b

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
var orders: Array = []      # the order board: [{who, items: {item: qty}, due, reward, note}]
var reputation := 0        # reputation in the valley, from delivered orders
const WOODLOT_N := 16
var wood := 0              # lumber, from chopping trees in the woodlot
var trees: Array = []      # woodlot trees: growth 0..1 (1 = grown and ready to chop)
var built := {}            # workbench projects that have been built
var honey_wait := 0
var compost_wait := 0
var picnic_day := 0
# foraging: what grows wild each season (season numbers), and today's finds around the farm
const FORAGE := {"mushroom": [0, 2], "blackberry": [1, 2], "holly": [3], "branch": [0, 1, 2, 3]}
var forage: Array = []        # [{k: kind, x, z}]
var forage_spots: Array = []  # Vector2 places things can turn up (set by the world at startup)
var chatted := {}             # villager id -> day you last chatted
var mail: Array = []          # letters: {key, from, title, body, gift, day, read, taken}
var mail_posted := 0          # letters posted since the game started, to count today's
var mail_sent: Array = []     # keys of one-off letters already delivered
var thanks_due: Array = []    # customers whose orders you filled today
var next_chatter := 4         # the day the next chatty letter is due
var vfriend := {}             # villager id -> friendship points (0..100)
var fair_entered := 0         # the day you last entered a fair basket
var goals_done: Array = []    # ids of valley goals already rewarded
var gifted := {}              # villager id -> day you last gave them a gift
const FRIEND_CHAT := 3
const FRIEND_GIFT := 8
const FRIEND_NAMES := ["Stranger", "Acquaintance", "Friendly", "Good friend", "Close friend"]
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
## Minutes between autosaves (0 = off).
var third_person := false      # on foot: follow the farmer instead of looking through their eyes
var look_sens := 1.0          # mouse look speed multiplier
var autosave_min := 5

## True while the player is using a controller (switches back on any key, click or
## mouse movement). Text on screen names controller buttons instead of keys then.
var pad := false

## The controller button for a keyboard key, in Xbox-style names (A is the bottom
## face button). Returns the key itself when playing with keyboard and mouse.
const PAD_NAMES := {"E": "X", "Space": "A", "Q": "Y", "K": "Select", "Esc": "Start", "Tab": "LT", "Enter": "A", "H": "Start, How to play"}
func k(key: String) -> String:
	return PAD_NAMES.get(key, key) if pad else key
var xp := 0.0
var skills: Array = []

signal leveled(lv: int)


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

func fert_bonus(c: Dictionary) -> int:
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
		say("Level up! You are now level %d and have %d skill points. Press %s to unlock new seeds and skills." % [after, skill_points(), k("K")])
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
			say("Rosa now sells %s seeds. She slipped you 10 to start." % k)
	for k in FERT_ORDER:
		if FERTS[k]["skill"] == id:
			ferts[k] = int(ferts[k]) + 10
			sel_fert = k
			say("%s unlocked: 10 bags added. Press %s with the fertilizer tool to switch." % [FERTS[k]["name"], self.k("Q")])
	return true

func fuel_mult() -> float:
	return 0.65 if has_skill("frugal_engine") else 1.0

func yield_mult() -> float:
	return 1.25 if has_skill("bountiful") else 1.0

const SETTINGS_PATH := "user://settings.cfg"
const GFX_NAMES := ["Low", "Medium", "High", "Ultra"]

func load_settings() -> void:
	var cf := ConfigFile.new()
	# Phones start on Medium graphics, computers on Ultra; either can be changed in Settings.
	gfx = 1 if OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args() else 3
	if cf.load(SETTINGS_PATH) == OK:
		gfx = clampi(int(cf.get_value("graphics", "quality_v2", gfx)), 0, 3)
		fullscreen = bool(cf.get_value("graphics", "fullscreen", false))
		vsync = bool(cf.get_value("graphics", "vsync", true))
		third_person = bool(cf.get_value("game", "third_person", false))
		autosave_min = int(cf.get_value("game", "autosave_minutes", 5))
		vol_master = clampi(int(cf.get_value("audio", "master", 80)), 0, 100)
		vol_amb = clampi(int(cf.get_value("audio", "ambience", 70)), 0, 100)
		vol_sfx = clampi(int(cf.get_value("audio", "effects", 80)), 0, 100)

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("graphics", "quality_v2", gfx)
	cf.set_value("graphics", "fullscreen", fullscreen)
	cf.set_value("graphics", "vsync", vsync)
	cf.set_value("game", "third_person", third_person)
	cf.set_value("game", "autosave_minutes", autosave_min)
	cf.set_value("audio", "master", vol_master)
	cf.set_value("audio", "ambience", vol_amb)
	cf.set_value("audio", "effects", vol_sfx)
	cf.save(SETTINGS_PATH)

func _ready() -> void:
	# 3D signs and labels with no font of their own use the bundled font as a crisp
	# distance field instead of the engine's small default bitmap font
	ThemeDB.fallback_font = B.font("Fredoka", 600, 0, true)
	if data_fatal:
		OS.alert("A game data file couldn't be read:\n\n" + "\n".join(data_errors) + "\n\nFix the file in the data folder (or undo the last edit) and start the game again.", "Willowmere Acres")
		get_tree().quit()
		return
	load_settings()
	new_game()

func new_game() -> void:
	money = float(econ("start_money"))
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
	orders = []
	reputation = 0
	fill_orders(true)
	wood = 0
	trees = []
	for i in range(WOODLOT_N):
		trees.append(1.0)
	built = {}
	honey_wait = 0
	compost_wait = 0
	picnic_day = 0
	chatted = {}
	mail = []
	mail_sent = []
	thanks_due = []
	next_chatter = 4
	vfriend = {}
	gifted = {}
	fair_entered = 0
	goals_done = []
	forage = []
	spawn_forage()
	_reset_extras()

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

func clock_text(at: float = -1.0) -> String:
	var t := int(time if at < 0.0 else at) % 1440
	var h := t / 60
	var m := t % 60
	var ap := "am" if h < 12 else "pm"
	var h12 := h % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, m, ap]

func money_text(v: float = -1.0) -> String:
	if v < 0:
		v = floorf(money + 0.001)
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
	return decor.size() * (2 if has_skill("cozy_home") else 1) + (2 if built.get("stove", false) else 0)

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
	var b := 1.0 + friend / 1000.0 + rep_tier() * float(ORDERS_CFG.get("price_bonus_per_tier", 0.0))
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

## Days of growth a crop gains overnight (same formula the night cycle uses).
func growth_per_night(watered: bool, fert: String) -> float:
	var fg: float = float(FERTS[fert]["grow"]) if FERTS.has(fert) else 0.0
	var gr := (1.0 if watered else (0.75 if has_skill("deep_roots") else 0.5)) + fg * (2.0 if has_skill("rich_soil") else 1.0)
	return gr * (1.15 if has_skill("green_thumb") else 1.0)

## Frost kills crops on the last night of autumn. Returns a warning if a crop sown today
## can't be ripe by that morning, even watered every day ("" = it's fine).
func frost_warning(crop: String) -> String:
	if season() != 2:
		return ""
	var nights := 7 - day_in_season()
	var need := float(CROPS[crop]["days"])
	var nm: String = CROPS[crop]["name"]
	if nights <= 0:
		return "Frost comes tonight: %s sown today won't survive." % nm.to_lower()
	if growth_per_night(true, "") * nights >= need:
		return ""
	for f in unlocked_ferts():
		if growth_per_night(true, f) * nights >= need:
			return "%s won't ripen before the frost (%d night%s left) unless you fertilize and water them." % [nm, nights, "" if nights == 1 else "s"]
	return "%s won't ripen before the winter frost: only %d night%s of autumn left." % [nm, nights, "" if nights == 1 else "s"]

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

## How many of each item the open board orders ask for, so "Sell everything" can keep them.
func order_reserve() -> Dictionary:
	var r := {}
	for o in orders:
		for it in o["items"]:
			r[it] = int(r.get(it, 0)) + int(o["items"][it])
	return r

## What "Sell everything" would sell: everything except goods saved for board orders.
func sellable(k: String) -> int:
	return maxi(0, int(inv[k]) - int(order_reserve().get(k, 0)))

func sell_everything() -> void:
	var total := 0.0
	var res := order_reserve()
	for k in ITEM_ORDER:
		var n := maxi(0, int(inv[k]) - int(res.get(k, 0)))
		if n > 0:
			total += price(k) * n
			inv[k] = int(inv[k]) - n
	if total > 0:
		money += total
		stats["earned"] = float(stats["earned"]) + total
		gain_xp(total / 25.0)
		say("Sold everything for %s" % money_text(total))

func seed_price(crop: String) -> float:
	return float(CROPS[crop]["seed"]) * (1.0 - friend / 400.0)

func buy_seeds(crop: String, n: int) -> void:
	if not crop_unlocked(crop):
		return
	if spend(seed_price(crop) * n):
		seeds[crop] = int(seeds[crop]) + n
		say("Bought %d %s seeds" % [n, crop])

func buy_fert(n: int, k: String = "basic") -> void:
	if not fert_unlocked(k):
		return
	if spend(float(FERTS[k]["price"]) * n):
		ferts[k] = int(ferts[k]) + n
		say("Bought %d bags of %s" % [n, FERTS[k]["name"].to_lower()])

func buy_feed(n: int) -> void:
	if spend(float(econ("feed_price")) * n):
		feed += n
		say("Bought %d scoops of animal feed" % n)

func buy_chicken() -> void:
	if chickens >= int(animal("hen", "max")):
		say("The coop is full.")
		return
	if spend(float(animal("hen", "price"))):
		chickens += 1
		say("A new hen joins the flock!")
		world_changed.emit()

func buy_cow() -> void:
	if cows >= int(animal("cow", "max")):
		say("The barn is full.")
		return
	if spend(float(animal("cow", "price"))):
		cows += 1
		say("A new cow moves into the barn!")
		world_changed.emit()

func buy_pig() -> void:
	if pigs >= int(animal("pig", "max")):
		say("The pig sty is full.")
		return
	if spend(float(animal("pig", "price"))):
		pigs += 1
		say("A new pig trots into the sty, snuffling happily!")
		world_changed.emit()

func buy_sheep() -> void:
	if sheep >= int(animal("sheep", "max")):
		say("The sheep meadow is full.")
		return
	if spend(float(animal("sheep", "price"))):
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
	if not use_energy(4):
		return
	wool_grow -= n
	inv["wool"] += n
	sheep_shorn_day = day
	pass_time(30)
	gain_xp(n * 4.0)
	say("Sheared %d bags of wool" % n)

func scratch_pigs() -> void:
	if pigs_day == day:
		say("The pigs already had their back scratches today.")
		return
	pigs_day = day
	var fv := 20 if has_skill("gentle_hands") else 10
	pass_time(15)
	fun = minf(100, fun + fv)
	gain_xp(3)
	say("The pigs flop over for belly rubs. Fun +%d" % fv)

func pet_sheep() -> void:
	if sheep_day == day:
		say("The flock already had a visit today.")
		return
	sheep_day = day
	var fv := 16 if has_skill("gentle_hands") else 8
	pass_time(15)
	fun = minf(100, fun + fv)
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
	var hu: Dictionary = econ("hopper_upgrade")
	if hop_cap >= int(hu["max"]):
		return
	if spend(float(hu["price"])):
		hop_cap += int(hu["adds"])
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
	if spend(float(econ("paint_price"))):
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
	var hg := float(r["hunger"]) * (1.3 if has_skill("hearty_cook") and not r.has("cost") else 1.0)
	pass_time(30)
	hunger = minf(100, hunger + hg)
	fun = minf(100, fun + float(r["fun"]))
	gain_xp(6)
	say("Mmm, %s. Hunger +%d" % [r["name"].to_lower(), int(hg)])

func pantry_snack() -> void:
	if pantry_day == day:
		say("The pantry is bare until tomorrow.")
		return
	pantry_day = day
	pass_time(10)
	hunger = minf(100, hunger + 22)
	say("Bread and jam from the pantry. Hunger +22")

func nap() -> void:
	if time + 120.0 >= PASS_OUT:
		say("It's too late for a nap. Time for a proper night's sleep.")
		return
	pass_time(120)
	energy = minf(100, energy + 28)
	say("A cozy nap. Energy +28")

func read_book() -> void:
	if time + 60.0 >= PASS_OUT:
		say("It's too late to read. Time for bed.")
		return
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
	pass_time(15)
	fun = minf(100, fun + fv)
	gain_xp(3)
	say("The hens cluck happily. Fun +%d" % fv)

func brush_cows() -> void:
	if cows_day == day:
		say("The cows are already brushed and shiny.")
		return
	cows_day = day
	var fv := 20 if has_skill("gentle_hands") else 10
	pass_time(20)
	fun = minf(100, fun + fv)
	gain_xp(3)
	say("The cows lean into the brush. Fun +%d" % fv)

# ---------------- Rosa ----------------
func talk_rosa() -> String:
	if talked_day == day:
		return "We already caught up today. Come by tomorrow!"
	talked_day = day
	friend = mini(100, friend + (9 if has_skill("rosas_favourite") else 6))
	gain_xp(3)
	pass_time(15)
	fun = minf(100, fun + 6)
	var cake := _rosa_birthday()
	var line: String = ROSA_LINES[(day + friend) % ROSA_LINES.size()]
	for th in [30, 60, 90]:
		if friend >= th and not (th in gifts_given):
			gifts_given.append(th)
			if th == 30:
				var gift := "sunflower" if crop_unlocked("sunflower") else "wheat"
				seeds[gift] = int(seeds[gift]) + 20
				line += "\n\nShe hands you a pouch: 20 %s seeds. \"For a friend.\"" % gift
			elif th == 60:
				ferts["basic"] = int(ferts["basic"]) + 40
				line += "\n\nShe gives you 40 bags of fertilizer from her shed."
			else:
				money += 500
				line += "\n\nShe presses $500 into your hand. \"For the farm. Don't argue.\""
	return line + cake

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

# ---------------- the order board ----------------
## Reputation tier: 0 = Newcomer ... (see data/orders.json)
func rep_tier() -> int:
	var t := 0
	var tiers: Array = ORDERS_CFG.get("tiers", [])
	for i in range(tiers.size()):
		if reputation >= int(tiers[i]["rep"]):
			t = i
	return t

func rep_name() -> String:
	var tiers: Array = ORDERS_CFG.get("tiers", [])
	return String(tiers[rep_tier()]["name"]) if not tiers.is_empty() else ""

## Reputation needed for the next tier (or -1 at the top).
func rep_next() -> int:
	var tiers: Array = ORDERS_CFG.get("tiers", [])
	return int(tiers[rep_tier() + 1]["rep"]) if rep_tier() + 1 < tiers.size() else -1

func order_slots() -> int:
	return 3 + (1 if rep_tier() >= 2 else 0)

## Things you could produce right now: crops in season you've unlocked, animal
## products from animals you own, and fish (the pond is always there; catfish
## once you've some fishing behind you).
func order_pool() -> Array:
	var pool := []
	var se := season()
	for k in CROP_ORDER:
		if se == 2 and not built.get("greenhouse", false) and 7 - day_in_season() < int(CROPS[k]["days"]):
			continue   # the frost would kill it before it's ripe
		if se in CROPS[k]["seasons"] and crop_unlocked(k):
			pool.append(k)
	if chickens > 0:
		pool.append("egg")
	if cows > 0:
		pool.append("milk")
	if sheep > 0:
		pool.append("wool")
	if pigs > 0:
		pool.append("truffle")
	if built.get("beehives", false) and season() != 3:
		pool.append("honey")
	for k in FORAGE:
		if k != "branch" and season() in FORAGE[k] and int(stats.get("foraged", 0)) >= 3:
			pool.append(k)
	pool.append_array(_extras_order_pool())
	pool.append_array(["perch", "trout"])
	if int(stats.get("fish", 0)) >= 5:
		pool.append("catfish")
		pool.append("sunfish" if season() <= 1 else "pike")
	return pool

## What bites: a rare golden carp, catfish (more at dusk), the season's fish
## (sunfish in spring and summer, pike in autumn and winter), trout or perch.
func roll_fish() -> String:
	var angler := 1.6 if has_skill("angler") else 1.0
	var dusk := time > 1080 or time < 420
	var r := randf()
	var gold := 0.015 * angler
	if r < gold:
		return "golden_carp"
	var cat := (0.2 if dusk else 0.08) * angler
	if r < gold + cat:
		return "catfish"
	if r < gold + cat + 0.24:
		return "sunfish" if season() <= 1 else "pike"
	return "trout" if r < gold + cat + 0.24 + 0.28 else "perch"

func _order_qty(it: String) -> int:
	var xq := _extras_order_qty(it)
	if xq > 0:
		return xq
	match it:
		"egg":
			return 6 + randi() % 7
		"milk", "wool":
			return 3 + randi() % 4
		"truffle":
			return 1 + randi() % 3
		"honey":
			return 2 + randi() % 4
		"mushroom", "blackberry", "holly":
			return 3 + randi() % 4
		"pumpkin":
			return 4 + randi() % 6
		"perch", "trout":
			return 2 + randi() % 3
		"catfish", "pike":
			return 1 + randi() % 2
		"sunfish":
			return 2 + randi() % 3
		"sunflower", "strawberry", "lavender":
			return 12 + randi() % 20
	return 25 + randi() % 50

## A new order from a customer who wants something you can make ({} if nobody can).
## exclude: customers who already have an order on the board.
func make_order(exclude: Array = []) -> Dictionary:
	var pool := order_pool()
	var who := []
	for id in CUSTOMERS:
		if id in exclude:
			continue
		var want: Array = (CUSTOMERS[id]["likes"] as Array).filter(func(it): return it in pool)
		if not want.is_empty():
			who.append([id, want])
	if who.is_empty():
		return {}
	var pick: Array = who[randi() % who.size()]
	var want: Array = (pick[1] as Array).duplicate()
	want.shuffle()
	var n := 2 if want.size() >= 2 and randf() < 0.4 else 1
	var items := {}
	var worth := 0.0
	for it in want.slice(0, n):
		var q := _order_qty(it)
		if n == 2:
			q = maxi(1, int(round(q * 0.6)))
		items[it] = q
		worth += float(ITEMS[it]["price"]) * q
	var pay := float(ORDERS_CFG.get("pay", 1.5)) + rep_tier() * float(ORDERS_CFG.get("pay_per_tier", 0.0))
	if pick[0] == "rosa" and has_skill("rosas_favourite"):
		pay *= 1.25
	var notes: Array = CUSTOMERS[pick[0]].get("notes", [""])
	# Always leave time to grow the slowest crop from seed, plus a day to gather it.
	var lead := 3
	for it in items:
		if CROPS.has(it):
			lead = maxi(lead, int(CROPS[it]["days"]) + 1)
	return {"who": pick[0], "items": items, "due": day + lead + randi() % 3,
		"reward": int(round(worth * pay)), "note": notes[randi() % notes.size()]}

## Tops the board up. Each morning an empty slot fills with a fair chance, and
## the board is never left empty. all = fill every slot (new game).
func fill_orders(all: bool = false) -> Array:
	var added := []
	while orders.size() < order_slots():
		if not all and not orders.is_empty() and randf() > 0.55:
			break
		var o := make_order(orders.map(func(x): return x["who"]))
		if o.is_empty():
			break
		orders.append(o)
		added.append(o)
	return added

func can_deliver(o: Dictionary) -> bool:
	for it in o["items"]:
		if int(inv.get(it, 0)) < int(o["items"][it]):
			return false
	return true

func order_text(o: Dictionary) -> String:
	var parts := []
	for it in o["items"]:
		parts.append("%d %s" % [int(o["items"][it]), String(ITEMS[it]["name"]).to_lower()])
	return " and ".join(parts)

func deliver_order(i: int) -> void:
	if i < 0 or i >= orders.size():
		return
	var o: Dictionary = orders[i]
	if not can_deliver(o):
		say("Not enough yet for %s's order." % CUSTOMERS[o["who"]]["name"])
		return
	for it in o["items"]:
		inv[it] = int(inv[it]) - int(o["items"][it])
	var reward := float(o["reward"])
	money += reward
	stats["earned"] = float(stats["earned"]) + reward
	stats["orders"] = int(stats.get("orders", 0)) + 1
	var tier0 := rep_tier()
	reputation += o["items"].size() + (1 if o["items"].size() > 1 else 0)
	if o["who"] == "rosa":
		friend = mini(100, friend + (15 if has_skill("rosas_favourite") else 10))
	gain_xp(30)
	orders.remove_at(i)
	if not (o["who"] in thanks_due):
		thanks_due.append(o["who"])
	say("Delivered to %s! +%s" % [CUSTOMERS[o["who"]]["name"], money_text(reward)])
	if rep_tier() > tier0:
		var pct := int(round(rep_tier() * float(ORDERS_CFG.get("price_bonus_per_tier", 0.0)) * 100))
		say("Word gets around: you're now a %s! Sale prices +%d%%%s" % [rep_name(), pct, ", and a fourth order slot opens." if rep_tier() == 2 else "."])
	world_changed.emit()

# ---------------- day cycle ----------------
func new_day(passed_out: bool) -> Array:
	var rep := []
	var old_season := season()
	var winter_coming := season(day + 1) == 3 and old_season != 3
	var grown := 0
	for f in FIELDS:
		var glass: bool = f.get("greenhouse", false)
		for c in cells[f["id"]]:
			if int(c["s"]) == 2 and not c["d"]:
				var was_ripe := is_ripe(c)
				c["g"] = float(c["g"]) + growth_per_night(bool(c["w"]), fert_of(c))
				if not was_ripe:
					grown += 1
				if winter_coming and not glass:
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
			rep.append("Frost has withered the remaining crops. Plow the fields again in spring." + (" The greenhouse kept its beds safe." if built.get("greenhouse", false) else ""))
	var r := randf()
	if se == 3:
		weather = "snow" if r < 0.45 else ("cloud" if r < 0.7 else "sun")
	else:
		var rain_p: float = float(econ("rain_chance")[SEASON_KEYS[se]])
		weather = "rain" if r < rain_p else ("cloud" if r < rain_p + 0.25 else "sun")
	if weather == "rain":
		for f in FIELDS:
			if f.get("greenhouse", false):
				continue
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
			var hf := int(animal("hen", "feed"))
			if feed >= hf:
				if not (thrift and randf() < 0.3):
					feed -= hf
				ok = true
			else:
				for alt in animal("hen", "feed_alt"):
					if int(inv[alt]) >= hf:
						if not (thrift and randf() < 0.3):
							inv[alt] -= hf
						ok = true
						break
			if ok:
				fed += 1
				if randf() < skill_bonus("hen"):
					extra += 1
		eggs_wait += fed + extra
		if fed < chickens:
			rep.append("%d hens went hungry. Buy feed or keep wheat in storage." % (chickens - fed))
		else:
			rep.append("Your hens laid %d eggs." % (fed + extra))
	if cows > 0:
		var fedc := 0
		var thriftc := has_skill("thrifty_feed")
		var extra_m := 0
		for i in range(cows):
			var okc := false
			var cf := int(animal("cow", "feed"))
			if feed >= cf:
				feed -= cf - 1 if (thriftc and randf() < 0.6) else cf
				okc = true
			else:
				for alt in animal("cow", "feed_alt"):
					if int(inv[alt]) >= cf:
						inv[alt] -= cf - 1 if (thriftc and randf() < 0.6) else cf
						okc = true
						break
			if okc:
				fedc += 1
				if randf() < skill_bonus("cow"):
					extra_m += 1
		milk_wait += fedc + extra_m
		if fedc < cows:
			rep.append("%d cows went hungry. They eat 2 feed or 2 corn each." % (cows - fedc))
		else:
			rep.append("Your cows gave %d bottles of milk." % (fedc + extra_m))
	if pigs > 0:
		var fedp := 0
		var thriftp := has_skill("thrifty_feed")
		var found := 0
		for i in range(pigs):
			var okp := false
			var pf := int(animal("pig", "feed"))
			if feed >= pf:
				feed -= pf - 1 if (thriftp and randf() < 0.6) else pf
				okp = true
			else:
				for scrap in animal("pig", "feed_alt"):
					if int(inv[scrap]) >= pf:
						inv[scrap] -= pf - 1 if (thriftp and randf() < 0.6) else pf
						okp = true
						break
			if okp:
				fedp += 1
				if randf() < float(animal("pig", "per_day")) + skill_bonus("pig"):
					found += 1
		truffle_wait += found
		if fedp < pigs:
			rep.append("%d pigs went hungry. They eat 2 feed, or 2 potatoes, carrots or pumpkins." % (pigs - fedp))
		elif found > 0:
			rep.append("Your pigs sniffed out %d truffles overnight!" % found)
	if sheep > 0:
		var feds := 0
		if ANIMALS["sheep"].get("grazes", false) and old_season != 3 and se != 3:
			feds = sheep
		else:
			for i in range(sheep):
				if feed > 0:
					if not (has_skill("thrifty_feed") and randf() < 0.3):
						feed -= 1
					feds += 1
				else:
					for alt in animal("sheep", "feed_alt"):
						if int(inv[alt]) > 0:
							inv[alt] -= 1
							feds += 1
							break
		var before := wool_ready()
		wool_grow += feds * (float(animal("sheep", "per_day")) + skill_bonus("sheep"))
		if feds < sheep:
			rep.append("%d sheep went hungry. In winter they need 1 feed or 1 wheat each." % (sheep - feds))
		if wool_ready() > before:
			rep.append("The sheep's fleeces are thick: %d bags of wool ready to shear." % wool_ready())
	_new_day_woodwork(rep, se, passed_out)
	_new_day_extras(rep, se, old_season)
	_new_day_mail(rep, se, old_season)
	_new_day_goals(rep)
	spawn_forage()
	roll_prices()
	for o in orders.duplicate():
		if day > int(o["due"]):
			rep.append("%s found another supplier for their order. No hard feelings." % CUSTOMERS[o["who"]]["name"])
			orders.erase(o)
	var added := fill_orders()
	if added.size() == 1:
		rep.append("New on the order board: %s wants %s." % [CUSTOMERS[added[0]["who"]]["name"], order_text(added[0])])
	elif added.size() > 1:
		rep.append("%d new orders on the board by Rosa's stand." % added.size())
	save_game()
	return rep

# ---------------- woodcutting & building ----------------
func chop_cfg(key: String) -> float:
	return float(BUILDS["chop"][key])

func project(id: String) -> Dictionary:
	for pr in PROJECTS:
		if pr["id"] == id:
			return pr
	return {}

func can_build(id: String) -> bool:
	var pr := project(id)
	return not pr.is_empty() and not built.get(id, false) and wood >= int(pr["wood"]) and money >= float(pr["price"])

func build(id: String) -> void:
	if not can_build(id):
		return
	var pr := project(id)
	wood -= int(pr["wood"])
	money -= float(pr["price"])
	built[id] = true
	stats["built"] = int(stats.get("built", 0)) + 1
	gain_xp(25)
	if id == "greenhouse":
		owned["G"] = true
		# the beds come dug and ready to sow
		for c in cells["G"]:
			if int(c["s"]) == 0:
				c["s"] = 1
	say("You built the %s!" % String(pr["name"]).to_lower())
	world_changed.emit()

## A tree in the woodlot comes down: returns the lumber it gave.
func fell_tree(i: int) -> int:
	if i < 0 or i >= trees.size() or float(trees[i]) < 1.0:
		return 0
	trees[i] = 0.0
	var n := randi_range(int(chop_cfg("wood_min")), int(chop_cfg("wood_max")))
	wood += n
	stats["wood"] = int(stats.get("wood", 0)) + n
	gain_xp(6)
	return n

func sell_wood(n: int) -> void:
	n = mini(n, wood)
	if n <= 0:
		return
	var v := chop_cfg("firewood_price") * n
	wood -= n
	money += v
	stats["earned"] = float(stats["earned"]) + v
	say("Sold %d firewood for %s" % [n, money_text(v)])
	world_changed.emit()

func collect_honey() -> void:
	if honey_wait <= 0:
		say("The bees are still busy. Come back tomorrow.")
		return
	inv["honey"] = int(inv["honey"]) + honey_wait
	say("You collected %d jars of honey." % honey_wait)
	gain_xp(honey_wait * 1.5)
	honey_wait = 0
	world_changed.emit()

func collect_compost() -> void:
	if compost_wait <= 0:
		say("The compost needs another night.")
		return
	ferts["basic"] = int(ferts.get("basic", 0)) + compost_wait
	say("You shovelled out %d bags of compost (basic fertilizer)." % compost_wait)
	compost_wait = 0
	world_changed.emit()

func picnic() -> void:
	if picnic_day == day:
		say("You've had your picnic today. Come back tomorrow.")
		return
	picnic_day = day
	pass_time(40)
	fun = minf(100, fun + 20)
	hunger = minf(100, hunger + 10)
	say("Bread, cheese and a view of the pond. Fun +20, Hunger +10")

func _new_day_woodwork(rep: Array, se: int, passed_out: bool) -> void:
	var regrow := 1.0 / chop_cfg("regrow_days")
	for i in range(trees.size()):
		if float(trees[i]) < 1.0:
			trees[i] = minf(1.0, float(trees[i]) + regrow * (0.5 if se == 3 else 1.0))
			if float(trees[i]) > 0.999:
				trees[i] = 1.0
	if built.get("beehives", false) and se != 3:
		var made := 0
		for h in range(3):
			if randf() < 0.7:
				made += 1
		honey_wait = mini(12, honey_wait + made)
		if made > 0 and honey_wait >= 3:
			rep.append("The beehives are heavy with honey (%d jars)." % honey_wait)
	if built.get("compost", false):
		compost_wait = mini(6, compost_wait + 1)
	if built.get("stove", false) and se == 3 and not passed_out:
		energy = maxf(energy, 100.0)

# ---------------- foraging & villagers ----------------
## Scatters today's wild finds over the forage spots: 9 a day, in season.
func spawn_forage() -> void:
	forage = []
	if forage_spots.is_empty():
		return
	var kinds := []
	for k in FORAGE:
		if season() in FORAGE[k] and k != "branch":
			kinds.append(k)
	var spots := forage_spots.duplicate()
	spots.shuffle()
	for i in range(mini(9, spots.size())):
		var k: String = "branch" if kinds.is_empty() or randf() < 0.3 else kinds[randi() % kinds.size()]
		var p: Vector2 = spots[i]
		forage.append({"k": k, "x": p.x, "z": p.y})

func forage_name(k: String) -> String:
	return "a fallen branch" if k == "branch" else String(ITEMS[k]["name"]).to_lower()

func pick_forage(i: int) -> void:
	if i < 0 or i >= forage.size():
		return
	var f: Dictionary = forage[i]
	forage.remove_at(i)
	var k: String = f["k"]
	stats["foraged"] = int(stats.get("foraged", 0)) + 1
	gain_xp(3)
	fun = minf(100, fun + 2)
	if k == "branch":
		wood += 2
		say("You picked up a fallen branch: +2 lumber.")
	else:
		var n := 2 + randi() % 3 + (1 if has_skill("green_thumb") else 0)
		inv[k] = int(inv[k]) + n
		say("You foraged %d %s." % [n, String(ITEMS[k]["name"]).to_lower()])
	world_changed.emit()

## A friendly word with a villager visiting the market: once a day each, Fun +5.
func chat_villager(id: String) -> void:
	var c: Dictionary = CUSTOMERS[id]
	var lines: Array = c.get("chat", ["Lovely day for it."])
	var line: String = lines[(day + id.length()) % lines.size()]
	if int(chatted.get(id, 0)) != day:
		chatted[id] = day
		pass_time(10)
		fun = minf(100, fun + 5)
		befriend(id, FRIEND_CHAT)
		say("%s: “%s”  Fun +5" % [c["name"], line])
	else:
		say("%s: “%s”" % [c["name"], line])

# ---------------- save / load ----------------
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_PATH + ".bak")

## Real-world time of the last successful save (for the menu).
var last_saved := ""

func save_game() -> bool:
	var d := {
		"money": money, "day": day, "time": time, "energy": energy, "hunger": hunger, "fun": fun,
		"inv": inv, "seeds": seeds, "ferts": ferts, "sel_fert": sel_fert, "feed": feed, "fuel": fuel, "hopper": hopper,
		"hop_cap": hop_cap, "imps": imps, "chickens": chickens, "cows": cows, "pigs": pigs, "sheep": sheep, "truffle_wait": truffle_wait, "wool_grow": wool_grow, "pigs_day": pigs_day, "sheep_day": sheep_day, "eggs_wait": eggs_wait,
		"milk_wait": milk_wait, "decor": decor, "paint": paint, "friend": friend, "talked_day": talked_day,
		"pantry_day": pantry_day, "hens_day": hens_day, "cows_day": cows_day, "orders": orders, "reputation": reputation,
		"wood": wood, "trees": trees, "built": built, "honey_wait": honey_wait, "compost_wait": compost_wait, "picnic_day": picnic_day, "forage": forage, "chatted": chatted,
		"mail": mail, "mail_sent": mail_sent, "thanks_due": thanks_due, "next_chatter": next_chatter,
		"vfriend": vfriend, "gifted": gifted, "fair_entered": fair_entered, "goals_done": goals_done,
		"weather": weather, "mult": mult, "owned": owned, "cells": cells, "stats": stats,
		"sel_seed": sel_seed, "gifts_given": gifts_given, "xp": xp, "skills": skills,
		"player_pos": [player_pos.x, player_pos.z], "tractor_pos": [tractor_pos.x, tractor_pos.z],
		"tractor_heading": tractor_heading, "sheep_shorn_day": sheep_shorn_day,
	}
	d["extras"] = _save_extras()
	# Write to a temporary file first and check it, so a crash or power cut mid-save
	# can never leave a half-written save. The previous save is kept as a .bak copy.
	var text := JSON.stringify(d)
	var tmp := SAVE_PATH + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("Could not write save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.close()
	var check := FileAccess.get_file_as_string(tmp)
	if check != text:
		push_error("Save file check failed; keeping the previous save.")
		return false
	var bak := SAVE_PATH + ".bak"
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		DirAccess.rename_absolute(SAVE_PATH, bak)
	if DirAccess.rename_absolute(tmp, SAVE_PATH) != OK:
		push_error("Could not finish saving.")
		return false
	last_saved = Time.get_time_string_from_system().substr(0, 5)
	return true

## Reads a save file; returns {} if it's missing or damaged.
func _read_save(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	return d if typeof(d) == TYPE_DICTIONARY else {}

func load_game() -> bool:
	var d := _read_save(SAVE_PATH)
	if d.is_empty():
		# main save missing or damaged: fall back to the unfinished new save, then the backup
		d = _read_save(SAVE_PATH + ".tmp")
	if d.is_empty():
		d = _read_save(SAVE_PATH + ".bak")
		if not d.is_empty():
			say("Your last save was damaged, so the backup was loaded.")
	if d.is_empty():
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
	orders = d.get("orders", [])
	reputation = int(d.get("reputation", 0))
	wood = int(d.get("wood", 0))
	var st: Array = d.get("trees", [])
	for i in range(mini(st.size(), WOODLOT_N)):
		trees[i] = clampf(float(st[i]), 0.0, 1.0)
	built = {}
	var bd: Dictionary = d.get("built", {})
	for k in bd:
		if bool(bd[k]) and PROJECTS.any(func(pr): return pr["id"] == k):
			built[k] = true
	honey_wait = int(d.get("honey_wait", 0))
	compost_wait = int(d.get("compost_wait", 0))
	picnic_day = int(d.get("picnic_day", 0))
	chatted = d.get("chatted", {})
	mail = []
	for l in d.get("mail", []):
		if l is Dictionary and l.has("title") and l.has("body"):
			var lg: Variant = l.get("gift", {})
			mail.append({"key": str(l.get("key", "")), "from": str(l.get("from", "")), "title": str(l["title"]), "body": str(l["body"]),
				"gift": lg if lg is Dictionary else {}, "day": int(l.get("day", 1)), "read": bool(l.get("read", true)), "taken": bool(l.get("taken", true))})
	mail_sent = d.get("mail_sent", ["welcome"] if day > 2 else [])
	thanks_due = d.get("thanks_due", [])
	next_chatter = int(d.get("next_chatter", day + 3))
	vfriend = {}
	var vf: Dictionary = d.get("vfriend", {})
	for id in vf:
		if CUSTOMERS.has(id):
			vfriend[id] = clampi(int(vf[id]), 0, 100)
	gifted = d.get("gifted", {})
	fair_entered = int(d.get("fair_entered", 0))
	goals_done = d.get("goals_done", [])
	if d.has("forage"):
		forage = []
		for f in d["forage"]:
			if FORAGE.has(str(f.get("k", ""))):
				forage.append({"k": str(f["k"]), "x": float(f["x"]), "z": float(f["z"])})
	# saves from before the order board had a single order from Rosa
	var old: Dictionary = d.get("order", {})
	if orders.is_empty() and not old.is_empty() and old.has("item"):
		orders = [{"who": "rosa", "items": {old["item"]: int(old["qty"])}, "due": int(old["due"]), "reward": int(old["reward"]), "note": ""}]
	for o in orders:
		var fixed := {}
		for it in o["items"]:
			fixed[it] = int(o["items"][it])
		o["items"] = fixed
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
	sheep_shorn_day = int(d.get("sheep_shorn_day", -1))
	_load_extras_save(d.get("extras", {}))
	return true

# ---------------- villager friendships ----------------
func befriend(id: String, pts: int) -> void:
	vfriend[id] = mini(100, int(vfriend.get(id, 0)) + pts)

func friend_level(id: String) -> int:
	var p := int(vfriend.get(id, 0))
	return 0 if p < 5 else (1 if p < 30 else (2 if p < 50 else (3 if p < 70 else 4)))

func friend_name(id: String) -> String:
	return FRIEND_NAMES[friend_level(id)]

## Things in your storage this villager would love: the goods they order.
func gift_options(id: String) -> Array:
	var out := []
	for it in CUSTOMERS.get(id, {}).get("likes", []):
		if int(inv.get(it, 0)) > 0:
			out.append(it)
	return out

func can_gift(id: String) -> bool:
	return int(gifted.get(id, 0)) != day

func give_gift(id: String, item: String) -> void:
	if not can_gift(id):
		say("You've already given %s a gift today." % CUSTOMERS[id]["name"])
		return
	if not (item in gift_options(id)):
		return
	inv[item] = int(inv[item]) - 1
	gifted[id] = day
	var pts := FRIEND_GIFT * birthday_mult(id)
	befriend(id, pts)
	fun = minf(100, fun + 3)
	var lines := ["Oh, %s! You remembered.", "For me? I do love %s.", "You shouldn't have. I adore %s!"]
	var nm := String(ITEMS[item]["name"]).to_lower()
	var line: String = lines[(day + id.length()) % lines.size()] % nm
	var bl: Array = BDAY.get("lines", [])
	if is_birthday(id) and not bl.is_empty():
		line = bl[(day + id.length()) % bl.size()]
	say("%s: “%s”  Friendship +%d" % [CUSTOMERS[id]["name"], line, pts])
	stats["gifts"] = int(stats.get("gifts", 0)) + 1

# ---------------- valley goals ----------------
func goal_value(kind: String) -> float:
	match kind:
		"harvested", "orders", "fish", "wood", "foraged":
			return float(stats.get(kind, 0))
		"earned":
			return float(stats.get("earned", 0.0))
		"built":
			return float(built.size())
		"friends":
			return float(CUSTOMERS.keys().filter(func(id): return id != "rosa" and friend_level(id) >= 3).size())
		"ribbons":
			return float(stats.get("ribbons", []).size())
		"gold_ribbons":
			return float(stats.get("ribbons", []).filter(func(r): return String(r).begins_with("Gold") or String(r).begins_with("Grand")).size())
		"fields":
			return float(FIELDS.filter(func(f): return not f.get("greenhouse", false) and owned.get(f["id"], false)).size())
		"animals":
			return float(chickens + cows + pigs + sheep)
		"skills":
			return float(skills.size())
	return 0.0

func goal_reached(gl: Dictionary) -> bool:
	return goal_value(String(gl["kind"])) >= float(gl["target"])

## Each morning, goals you've reached pay out once.
func _new_day_goals(rep: Array) -> void:
	for gl in GOALS:
		if not (gl["id"] in goals_done) and goal_reached(gl):
			goals_done.append(gl["id"])
			money += float(gl["reward"])
			gain_xp(25)
			rep.append("Valley goal reached: %s! +%s" % [gl["title"], money_text(float(gl["reward"]))])

# ---------------- seasonal fair ----------------
func is_fair_day(d: int = -1) -> bool:
	if d < 0:
		d = day
	return not FAIRS.is_empty() and (d - 1) % 7 + 1 == int(FAIRS["day_of_season"])

func fair_open() -> bool:
	return is_fair_day() and time >= float(FAIRS["open"]) * 60.0 and time < float(FAIRS["close"]) * 60.0

func fair(d: int = -1) -> Dictionary:
	return FAIRS["fairs"][season(d)]

## Every kind of good in storage goes into the basket, one of each.
func fair_basket() -> Array:
	var out := []
	for k in ITEMS:
		if int(inv.get(k, 0)) > 0:
			out.append(k)
	return out

## The best ribbon a basket with n kinds of goods wins ({} for none).
func fair_tier(n: int) -> Dictionary:
	var best := {}
	for t in FAIRS.get("tiers", []):
		if n >= int(t["kinds"]):
			best = t
	return best

func enter_fair() -> void:
	if not fair_open():
		say("The fair isn't on right now.")
		return
	if fair_entered == day:
		say("You've already entered a basket today.")
		return
	var basket := fair_basket()
	var tier := fair_tier(basket.size())
	if tier.is_empty():
		say("The judges need at least %d kinds of goods in a basket." % int(FAIRS["tiers"][0]["kinds"]))
		return
	for k in basket:
		inv[k] = int(inv[k]) - 1
	fair_entered = day
	var prize := float(tier["prize"])
	money += prize
	stats["earned"] = float(stats["earned"]) + prize
	fun = minf(100, fun + float(FAIRS.get("fun", 10)))
	var rib: Array = stats.get("ribbons", [])
	rib.append("%s ribbon, %s, year %d" % [tier["name"], fair()["name"], year()])
	stats["ribbons"] = rib
	gain_xp(20 + basket.size() * 3)
	say("The judges award your basket of %d goods a %s ribbon! +%s" % [basket.size(), String(tier["name"]).to_lower(), money_text(prize)])

# ---------------- mailbox ----------------
func _all_letters() -> Array:
	var out := []
	if LETTERS.has("welcome"):
		out.append(LETTERS["welcome"])
	out.append_array(LETTERS.get("season", []))
	out.append_array(LETTERS.get("thanks", {}).values())
	out.append_array(LETTERS.get("chatter", []))
	for id in LETTERS.get("friends", {}):
		out.append_array(LETTERS["friends"][id])
	return out

## Puts a letter in the mailbox. One-off letters (welcome, first thank-yous) are
## remembered in mail_sent so they never come twice.
func post_letter(key: String, l: Dictionary) -> void:
	var gift: Dictionary = l.get("gift", {})
	mail.append({"key": key, "from": str(l["from"]), "title": str(l["title"]), "body": str(l["body"]),
		"gift": gift.duplicate(), "day": day, "read": false, "taken": gift.is_empty()})
	mail_posted += 1
	# drop the oldest letters, but never one whose gift hasn't been opened
	while mail.size() > 24:
		var at := -1
		for i in range(mail.size() - 1):
			if mail[i]["taken"]:
				at = i
				break
		if at < 0:
			break
		mail.remove_at(at)

func unread_mail() -> int:
	return mail.filter(func(l): return not l["read"]).size()

func letter_from(l: Dictionary) -> String:
	var c: Dictionary = CUSTOMERS.get(l["from"], {})
	return str(c.get("name", l["from"]))

func gift_text(g: Dictionary) -> String:
	if g.has("money"):
		return money_text(float(g["money"]))
	if g.has("seeds"):
		var k := _gift_crop(str(g["seeds"]))
		return "%d %s seeds" % [int(g.get("n", 1)), k]
	if g.has("item") and ITEMS.has(str(g["item"])):
		return "%d %s" % [int(g.get("n", 1)), String(ITEMS[str(g["item"])]["name"]).to_lower()]
	return ""

func _gift_crop(k: String) -> String:
	return k if CROPS.has(k) and crop_unlocked(k) else "wheat"

## Opens a letter: marks it read and hands over anything tucked inside.
func read_letter(i: int) -> void:
	if i < 0 or i >= mail.size():
		return
	var l: Dictionary = mail[i]
	l["read"] = true
	if l["taken"]:
		return
	l["taken"] = true
	var g: Dictionary = l["gift"]
	var gt := gift_text(g)
	if g.has("money"):
		money += float(g["money"])
	elif g.has("seeds"):
		var k := _gift_crop(str(g["seeds"]))
		seeds[k] = int(seeds.get(k, 0)) + int(g.get("n", 1))
	elif g.has("item") and ITEMS.has(str(g["item"])):
		inv[str(g["item"])] = int(inv.get(str(g["item"]), 0)) + int(g.get("n", 1))
	if gt != "":
		say("Tucked inside the letter: %s." % gt)

func _new_day_mail(rep: Array, se: int, old_season: int) -> void:
	var before := mail_posted
	if day >= 2 and not ("welcome" in mail_sent) and LETTERS.has("welcome"):
		mail_sent.append("welcome")
		post_letter("welcome", LETTERS["welcome"])
	var sl: Array = LETTERS.get("season", [])
	if se != old_season and se < sl.size():
		post_letter("season%d" % se, sl[se])
	var th: Dictionary = LETTERS.get("thanks", {})
	for who in thanks_due:
		if not th.has(who):
			continue
		var first: bool = not (("thanks_" + who) in mail_sent)
		if first:
			mail_sent.append("thanks_" + who)
		if first or randf() < float(LETTERS.get("thanks_chance", 0.4)):
			post_letter("thanks_" + who, th[who])
	thanks_due = []
	if is_fair_day(day + 2) and FAIRS.has("letter"):
		var fl: Dictionary = FAIRS["letter"].duplicate()
		var fname := String(fair(day + 2)["name"])
		fl["title"] = String(fl["title"]).replace("{fair}", fname)
		fl["body"] = String(fl["body"]).replace("{fair}", fname)
		post_letter("fair%d" % (day + 2), fl)
	if is_fair_day():
		rep.append("Today is the %s! Bring a harvest basket to the market between %s and %s." % [fair()["name"], clock_text(float(FAIRS["open"]) * 60.0), clock_text(float(FAIRS["close"]) * 60.0)])
	var fr: Dictionary = LETTERS.get("friends", {})
	for id in fr:
		for l in fr[id]:
			var key := "friend_%s_%d" % [id, int(l.get("at", 0))]
			if int(vfriend.get(id, 0)) >= int(l.get("at", 0)) and not (key in mail_sent):
				mail_sent.append(key)
				post_letter(key, l)
	var ch: Array = LETTERS.get("chatter", [])
	if day >= next_chatter and not ch.is_empty():
		if mail_posted == before:
			var k := randi() % ch.size()
			post_letter("chatter%d" % k, ch[k])
		var every: Array = LETTERS.get("chatter_every", [3, 5])
		next_chatter = day + randi_range(int(every[0]), int(every[1]))
	var n := mail_posted - before
	if n == 1:
		rep.append("A letter from %s is waiting in the mailbox." % letter_from(mail[mail.size() - 1]))
	elif n > 1:
		rep.append("%d letters are waiting in the mailbox." % n)

# =====================================================================
# Farm extras: the preserves shed, the orchard, sprinklers and villager
# birthdays. Their numbers live in data/preserves.json, orchard.json,
# sprinklers.json and birthdays.json; the world side is scripts/extras.gd.
# =====================================================================
var PRESERVES: Array = []     # preserves shed machines
var ORCHARD := {}             # orchard settings and tree kinds
var SPRINKLERS := {}          # sprinkler cost and spray hours
var BDAY := {}                # birthday settings
var BIRTHDAYS := {}           # villager id -> [season, day of season]
const ORCH_PER_ROW := 3       # orchard plots per row (one row per tree kind)
var preserves := {}           # machine id -> {"in": batches working overnight, "out": goods ready}
var orchard: Array = []       # one per orchard plot: {} empty, or {"g": days grown, "fruit": fruit ready}
var sprinkled := {}           # field id -> true once sprinklers are in

func _load_extras() -> void:
	PRESERVES = (_read("preserves.json", []) as Dictionary).get("machines", [])
	for mc in PRESERVES:
		for key in ["id", "name", "inputs", "output", "cap"]:
			if not mc.has(key):
				data_errors.append("preserves.json: a machine is missing \"%s\"" % key)
		if not ITEMS.has(String(mc.get("output", ""))):
			data_errors.append("preserves.json: \"%s\" makes \"%s\", which isn't in items.json" % [mc.get("id", "?"), mc.get("output", "")])
		for rec in mc.get("inputs", []):
			for it in rec:
				if not ITEMS.has(it):
					data_errors.append("preserves.json: \"%s\" uses \"%s\", which isn't in items.json" % [mc.get("id", "?"), it])
	ORCHARD = _read("orchard.json", [])
	for t in ORCHARD.get("trees", []):
		for key in ["id", "name", "fruit", "price", "seasons", "per_day", "cap"]:
			if not t.has(key):
				data_errors.append("orchard.json: a tree is missing \"%s\"" % key)
		if not ITEMS.has(String(t.get("fruit", ""))):
			data_errors.append("orchard.json: \"%s\" bears \"%s\", which isn't in items.json" % [t.get("id", "?"), t.get("fruit", "")])
		var se := []
		for s in t.get("seasons", []):
			var i := SEASON_KEYS.find(String(s).to_lower())
			if i < 0:
				data_errors.append("orchard.json: \"%s\" has an unknown season \"%s\"" % [t.get("id", "?"), s])
			else:
				se.append(i)
		t["seasons"] = se
	if not ORCHARD.has("grow_days"):
		data_errors.append("orchard.json: missing \"grow_days\"")
	SPRINKLERS = _read("sprinklers.json", [])
	for key in ["wood", "price", "spray_from", "spray_to"]:
		if not SPRINKLERS.has(key):
			data_errors.append("sprinklers.json: missing \"%s\"" % key)
	BDAY = _read("birthdays.json", [])
	BIRTHDAYS = {}
	var bd: Dictionary = BDAY.get("birthdays", {})
	for id in bd:
		var si := SEASON_KEYS.find(String(bd[id].get("season", "")).to_lower())
		var dd := int(bd[id].get("day", 0))
		if not CUSTOMERS.has(id):
			data_errors.append("birthdays.json: \"%s\" isn't a villager in orders.json" % id)
		elif si < 0 or dd < 1 or dd > 7:
			data_errors.append("birthdays.json: \"%s\" needs a season and a day from 1 to 7" % id)
		else:
			BIRTHDAYS[id] = [si, dd]

func _reset_extras() -> void:
	preserves = {}
	orchard = []
	for i in range(orchard_plots()):
		orchard.append({})
	sprinkled = {}

func _save_extras() -> Dictionary:
	return {"preserves": preserves, "orchard": orchard, "sprinkled": sprinkled}

func _load_extras_save(x: Dictionary) -> void:
	var pv: Dictionary = x.get("preserves", {})
	for mc in PRESERVES:
		var id: String = mc["id"]
		if pv.has(id) and pv[id] is Dictionary:
			preserves[id] = {"in": int(pv[id].get("in", 0)), "out": int(pv[id].get("out", 0))}
	var oc: Array = x.get("orchard", [])
	for i in range(mini(oc.size(), orchard.size())):
		if oc[i] is Dictionary and oc[i].has("g"):
			orchard[i] = {"g": int(oc[i]["g"]), "fruit": int(oc[i].get("fruit", 0))}
	var sp: Dictionary = x.get("sprinkled", {})
	for fid in sp:
		if cells.has(fid) and bool(sp[fid]):
			sprinkled[fid] = true

func _new_day_extras(rep: Array, se: int, old_season: int) -> void:
	# preserves: last night's batches are ready
	var made := []
	for mc in PRESERVES:
		var st := machine_state(mc["id"])
		if int(st["in"]) > 0:
			st["out"] = int(st["out"]) + int(st["in"])
			made.append("%d %s" % [int(st["in"]), String(ITEMS[mc["output"]]["name"]).to_lower()])
			st["in"] = 0
			preserves[mc["id"]] = st
	if not made.is_empty():
		rep.append("The preserves shed has %s ready." % ", ".join(made))
	# orchard: young trees grow, grown trees bear fruit in their seasons
	var ripe := 0
	var grew := []
	for i in range(orchard.size()):
		var t: Dictionary = orchard[i]
		if t.is_empty():
			continue
		var kind := orchard_kind(i)
		var was := tree_grown(i)
		if se != 3:
			t["g"] = int(t["g"]) + 1
		if tree_grown(i) and not was:
			grew.append("Your young %s has grown up. It bears fruit in %s." % [String(kind["name"]).to_lower(), tree_seasons_text(kind)])
		if se == 3:
			t["fruit"] = 0
		elif tree_grown(i) and se in kind["seasons"]:
			var before := int(t["fruit"])
			t["fruit"] = mini(int(kind["cap"]), before + int(kind["per_day"]) + (1 if has_skill("green_thumb") else 0))
			ripe += int(t["fruit"]) - before
	rep.append_array(grew)
	if ripe > 0:
		rep.append("There's fresh fruit to pick in the orchard.")
	if se == 3 and old_season != 3 and orchard.any(func(t): return not t.is_empty()):
		rep.append("The orchard trees have dropped their leaves for winter. They rest until spring.")
	# sprinklers water every planted plot in their field (the pipes are drained in winter)
	if se != 3 and not sprinkled.is_empty():
		var wet := 0
		for fid in sprinkled:
			if not owned.get(fid, false):
				continue
			for c in cells[fid]:
				if int(c["s"]) == 2 and not c["d"] and not c["w"]:
					c["w"] = true
					wet += 1
		if wet > 0 and weather != "rain":
			rep.append("The sprinklers watered %d plots at dawn." % wet)
	# birthdays
	for id in birthdays_on(day):
		if id == "rosa":
			rep.append("It's Rosa's birthday today! Stop by her stand for a chat.")
		else:
			rep.append("It's %s's birthday today! A gift from their list counts %d times over." % [CUSTOMERS[id]["name"], birthday_mult(id)])
	for id in birthdays_on(day + 1):
		rep.append("Tomorrow is %s's birthday." % CUSTOMERS[id]["name"])

# ---------------- preserves shed ----------------
func machine(id: String) -> Dictionary:
	for mc in PRESERVES:
		if mc["id"] == id:
			return mc
	return {}

func machine_state(id: String) -> Dictionary:
	return preserves.get(id, {"in": 0, "out": 0}).duplicate()

## The first recipe you have the goods for (goods kept for board orders don't count), or {}.
func machine_recipe(mc: Dictionary) -> Dictionary:
	for rec in mc["inputs"]:
		var ok := true
		for it in rec:
			if sellable(it) < int(rec[it]):
				ok = false
				break
		if ok:
			return rec
	return {}

## What a machine takes, e.g. "4 strawberries, 5 blackberries or 3 apples".
func machine_inputs_text(mc: Dictionary) -> String:
	var parts := []
	for rec in mc["inputs"]:
		var bits := []
		for it in rec:
			bits.append("%d %s" % [int(rec[it]), String(ITEMS[it]["name"]).to_lower()])
		parts.append(" and ".join(bits))
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " or " + parts[parts.size() - 1]

## Collect what's ready, or load the machine to work overnight.
func use_machine(id: String) -> void:
	var mc := machine(id)
	if mc.is_empty() or not built.get("preserves", false):
		return
	var st := machine_state(id)
	var out_name := String(ITEMS[mc["output"]]["name"]).to_lower()
	if int(st["out"]) > 0:
		var n := int(st["out"])
		inv[mc["output"]] = int(inv[mc["output"]]) + n
		st["out"] = 0
		preserves[id] = st
		gain_xp(n * 2.0)
		say("You took %d %s from the %s." % [n, out_name, String(mc["name"]).to_lower()])
		world_changed.emit()
		return
	if int(st["in"]) > 0:
		say("The %s is working on %d batches. They'll be ready in the morning." % [String(mc["name"]).to_lower(), int(st["in"])])
		return
	var rec := machine_recipe(mc)
	if rec.is_empty():
		say("The %s takes %s for each batch. Goods saved for board orders stay in storage." % [String(mc["name"]).to_lower(), machine_inputs_text(mc)])
		return
	var n := int(mc["cap"])
	for it in rec:
		n = mini(n, sellable(it) / int(rec[it]))
	var used := []
	for it in rec:
		inv[it] = int(inv[it]) - int(rec[it]) * n
		used.append("%d %s" % [int(rec[it]) * n, String(ITEMS[it]["name"]).to_lower()])
	st["in"] = n
	preserves[id] = st
	pass_time(10)
	say("You loaded the %s with %s. %d %s will be ready in the morning." % [String(mc["name"]).to_lower(), " and ".join(used), n, out_name])
	world_changed.emit()

# ---------------- orchard ----------------
func orchard_plots() -> int:
	return ORCHARD.get("trees", []).size() * ORCH_PER_ROW

## The kind of tree that grows in a plot: each row of the orchard is one kind.
func orchard_kind(i: int) -> Dictionary:
	return ORCHARD["trees"][i / ORCH_PER_ROW]

func tree_grown(i: int) -> bool:
	var t: Dictionary = orchard[i]
	return not t.is_empty() and int(t["g"]) >= int(ORCHARD.get("grow_days", 12))

func tree_seasons_text(kind: Dictionary) -> String:
	var names := []
	for s in kind["seasons"]:
		names.append(String(SEASONS[s]).to_lower())
	return " and ".join(names)

func plant_tree(i: int) -> void:
	if i < 0 or i >= orchard.size() or not orchard[i].is_empty():
		return
	var kind := orchard_kind(i)
	if season() == 3:
		say("The ground is frozen. Saplings go in from spring to autumn.")
		return
	if not spend(float(kind["price"])):
		return
	orchard[i] = {"g": 0, "fruit": 0}
	pass_time(20)
	use_energy(5)
	gain_xp(10)
	stats["trees_planted"] = int(stats.get("trees_planted", 0)) + 1
	say("You planted a young %s. It grows up in about %d days (not in winter)." % [String(kind["name"]).to_lower(), int(ORCHARD["grow_days"])])
	world_changed.emit()

func pick_fruit(i: int) -> void:
	if i < 0 or i >= orchard.size() or orchard[i].is_empty():
		return
	var kind := orchard_kind(i)
	var t: Dictionary = orchard[i]
	var n := int(t["fruit"])
	if n <= 0:
		if not tree_grown(i):
			say("This young %s needs about %d more days to grow up." % [String(kind["name"]).to_lower(), int(ORCHARD["grow_days"]) - int(t["g"])])
		elif season() in kind["seasons"]:
			say("You picked this tree clean. More fruit will be ripe tomorrow.")
		else:
			say("The %s bears fruit in %s." % [String(kind["name"]).to_lower(), tree_seasons_text(kind)])
		return
	var fruit: String = kind["fruit"]
	inv[fruit] = int(inv[fruit]) + n
	t["fruit"] = 0
	stats["harvested"] = int(stats.get("harvested", 0)) + n
	pass_time(5)
	fun = minf(100, fun + 2)
	gain_xp(n * 1.5)
	say("You picked %d %s." % [n, String(ITEMS[fruit]["name"]).to_lower()])
	world_changed.emit()

# ---------------- sprinklers ----------------
func can_sprinkle(fid: String) -> bool:
	return cells.has(fid) and not sprinkled.get(fid, false) and not field_def(fid).get("greenhouse", false)

func sprinkler_cost_text() -> String:
	return "%d lumber + %s" % [int(SPRINKLERS["wood"]), money_text(float(SPRINKLERS["price"]))]

func install_sprinklers(fid: String) -> void:
	if not can_sprinkle(fid):
		return
	if not owned.get(fid, false):
		say("Buy the %s from Rosa first." % String(field_def(fid)["name"]).to_lower())
		return
	if wood < int(SPRINKLERS["wood"]) or money < float(SPRINKLERS["price"]):
		say("Sprinklers for this field take %s. You have %d lumber and %s." % [sprinkler_cost_text(), wood, money_text()])
		return
	wood -= int(SPRINKLERS["wood"])
	money -= float(SPRINKLERS["price"])
	sprinkled[fid] = true
	pass_time(30)
	gain_xp(20)
	# they give the field its first soak straight away
	for c in cells[fid]:
		if int(c["s"]) == 2 and not c["d"]:
			c["w"] = true
	say("Sprinklers are in! They water every planted plot in the %s at dawn, spring to autumn." % String(field_def(fid)["name"]).to_lower())
	world_changed.emit()

## True while the sprinklers are spraying (a little while after dawn, not in rain or winter).
func sprinklers_on() -> bool:
	return season() != 3 and weather != "rain" and time >= float(SPRINKLERS.get("spray_from", 360)) and time < float(SPRINKLERS.get("spray_to", 450))

# ---------------- birthdays ----------------
func is_birthday(id: String, d: int = -1) -> bool:
	if d < 0:
		d = day
	var b: Array = BIRTHDAYS.get(id, [])
	return not b.is_empty() and season(d) == int(b[0]) and (d - 1) % 7 + 1 == int(b[1])

func birthdays_on(d: int) -> Array:
	var out := []
	for id in BIRTHDAYS:
		if is_birthday(id, d):
			out.append(id)
	return out

func birthday_mult(id: String) -> int:
	return int(BDAY.get("gift_mult", 3)) if is_birthday(id) else 1

## Rosa's birthday: the first chat of the day gets a slice of cake (called from talk_rosa).
func _rosa_birthday() -> String:
	if not is_birthday("rosa"):
		return ""
	friend = mini(100, friend + 12)
	fun = minf(100, fun + 10)
	hunger = minf(100, hunger + 15)
	return "\n\nIt's her birthday! She cuts you a slice of cake. Friendship +12, Fun +10, Hunger +15."

## This season on the calendar: one line per day with the birthdays and the fair.
func calendar_lines() -> Array:
	var start := day - day_in_season() + 1
	var out := []
	for i in range(7):
		var d := start + i
		var bits := []
		for id in birthdays_on(d):
			bits.append("%s's birthday" % CUSTOMERS[id]["name"])
		if is_fair_day(d) and not FAIRS.is_empty():
			bits.append(String(fair(d)["name"]))
		out.append({"day": i + 1, "text": ", ".join(bits), "today": d == day})
	return out

## The next few things on the calendar, e.g. "Tomorrow: Mabel Hollis's birthday".
func upcoming(n: int = 3) -> Array:
	var out := []
	for k in range(15):
		var d := day + k
		var when := "Today" if k == 0 else ("Tomorrow" if k == 1 else "In %d days" % k)
		for id in birthdays_on(d):
			out.append("%s: %s's birthday" % [when, CUSTOMERS[id]["name"]])
		if is_fair_day(d) and not FAIRS.is_empty():
			out.append("%s: the %s" % [when, fair(d)["name"]])
		if out.size() >= n:
			break
	return out.slice(0, n)

# ---------------- orders ----------------
func _extras_order_pool() -> Array:
	var pool := []
	if built.get("preserves", false):
		if cows > 0:
			pool.append("cheese")
		if sheep > 0:
			pool.append("yarn")
		if built.get("beehives", false):
			pool.append("mead")
		pool.append("jam")
	for i in range(orchard.size()):
		var kind := orchard_kind(i)
		if tree_grown(i) and season() in kind["seasons"] and not (kind["fruit"] in pool):
			pool.append(kind["fruit"])
	return pool

func _extras_order_qty(it: String) -> int:
	match it:
		"cheese", "yarn", "jam":
			return 2 + randi() % 3
		"mead":
			return 1 + randi() % 3
		"apple", "pear", "cherry":
			return 4 + randi() % 6
	return 0
