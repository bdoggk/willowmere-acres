extends Node
## Global game state, economy and rules for Willowmere Acres.

signal toast(msg: String)
signal world_changed
signal look_changed
signal sound(name: String)     # something worth hearing happened (see sfx.gd)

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
var FISHES := {}            # when and where each fish bites, its size and its looks
var FISH_REWARDS: Array = []
var TUTORIAL := {}
var visit := {}             # today's visitor: {day, id, at, until, wish, met, shown, tea, gone}
var next_visit := 3
var invited := ""           # who you've asked round for tomorrow
var BDAYS := {}
var my_bday := 0            # your own birthday, 1..28 round the year (0: you haven't said)
var my_party := 0           # the last day the valley threw a party for you
var party := {}             # {day, sung, gifts}: today's party
var favs: Array = []        # whose favourite present you have found out
var tour := {}              # Rosa's tour: {on, step, got, seen, gift}
var fish_log := {}          # the fish book: kind -> {n, best (cm)}
var FIELDS: Array = []
var IMPLEMENTS := {}
var IMP_ORDER: Array = []
var RECIPES: Array = []
var COOKBOOK := {}          # perks, rewards and the lunchbox (recipes.json)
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
var VISITS := {}            # who drops in at the farm, what they bring and what they'd like to see
var NEIGHBOURS := {}        # the neighbours' farms and what there is to help with
var TOWN := {}              # Willowmere village: its shops, treats, questions and home styles
var FAIRS := {}             # the seasonal fair and its basket contest
var GOALS: Array = []       # long-term valley goals shown in the journal
const GOAL_KINDS := ["harvested", "orders", "fish", "wood", "built", "foraged", "friends", "gold_ribbons", "ribbons", "fields", "animals", "earned", "skills", "teas", "parties", "wants", "clear_rounds", "horse_hearts", "home_pieces", "dishes", "garden_pieces", "nature", "museum", "rocks", "shells"]
var PROJECTS: Array = []
var FURNITURE := {}         # the furniture catalogue, and how the farmhouse starts out
var GARDEN := {}            # the garden catalogue
var WILD := {}              # the wild things, buried finds and the museum (data/creatures.json)
var PLACES := {}            # Shell Cove and the old mine (data/places.json)
var CREATURES := {}         # just the creatures and finds, by id
var HORSE := {}             # the riding horse: price, coats, treats and the jumping course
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
	COOKBOOK = _read("recipes.json")
	RECIPES = COOKBOOK.get("recipes", [])
	for r in RECIPES:
		for k in ["id", "name", "desc", "fun", "look"]:
			if not r.has(k):
				data_errors.append("recipes.json: \"%s\" is missing \"%s\"" % [r.get("name", "?"), k])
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
	for key in ["swings", "minutes", "wood_min", "wood_max", "regrow_days", "firewood_price"]:
		if not BUILDS.get("chop", {}).has(key):
			data_errors.append("builds.json: \"chop\" is missing \"%s\"" % key)
	LETTERS = _read("letters.json", ["thanks_chance"])
	TUTORIAL = _read("tutorial.json")
	var fj: Dictionary = _read("fish.json", ["fish", "rewards"])
	FISHES = fj.get("fish", {})
	FISH_REWARDS = fj.get("rewards", [])
	for k in FISHES:
		if not k in FISH:
			data_errors.append("fish.json: \"%s\" needs an entry in items.json with \"fish\": true" % k)
	VISITS = _read("visits.json", ["come", "stay"])
	BDAYS = _read("birthdays.json", ["open", "close"])
	NEIGHBOURS = _read("neighbours.json", ["walk", "open", "close", "farms", "letter"])
	TOWN = _read("town.json", ["walk", "open", "close", "from", "to", "want_pay"])
	for k in TOWN["shops"]:
		for it in TOWN["shops"][k]["buys"]:
			if not ITEMS.has(it):
				data_errors.append("town.json: \"%s\" buys \"%s\", which isn't in items.json" % [k, it])
	FURNITURE = _read("furniture.json")
	GARDEN = _read("garden.json")
	PLACES = _read("places.json", ["cove", "mine"])
	WILD = _read("creatures.json", ["weight", "hours", "size", "scale"])
	CREATURES = WILD.get("creatures", {})
	_need("creatures.json", CREATURES, ["name", "group", "weight", "price", "hint", "note"])
	for k in CREATURES:
		if k in ITEMS:
			data_errors.append("creatures.json: \"%s\" is already an item in items.json" % k)
	HORSE = _read("horse.json", ["price", "brush_bond", "pet_bond", "ride_bond", "gold", "silver", "fault", "pay"])
	for it in HORSE["treats"]:
		if not ITEMS.has(it):
			data_errors.append("horse.json: treat \"%s\" isn't in items.json" % it)
	GLASS = _read("glasshouse.json", ["pots", "refund", "price", "first", "every", "n", "fun", "minutes"])
	for k in GLASS["plants"]:
		if not ITEMS.has(k):
			data_errors.append("glasshouse.json: \"%s\" has no sell price in items.json" % k)
	FEST = _read("festival.json", ["day", "open", "close", "lanterns", "lantern_fun", "minutes", "price", "goes", "tickets", "fun"])
	for pz in FEST["prizes"]:
		if pz.get("piece", false) and furniture(pz["id"]).is_empty():
			data_errors.append("festival.json: prize \"%s\" isn't in furniture.json or garden.json" % pz["id"])
	LOFT = _read("upstairs.json", ["price", "minutes", "fun", "known", "money", "x", "z"])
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
var cooked := {}              # the cookbook: recipe id -> how many times you've made it
var recipes_told: Array = []  # recipes you've been told you know
var lunch: Array = []         # packed meals you're carrying (recipe ids)
var meal := {}                # what your last good meal is doing for you: {perk, left (minutes)}
var served := ""              # today's dish, on the kitchen table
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
var event_log := {}           # today's celebration: how far you've got (see event_state)
var help_log := {}            # helping the neighbours: farm -> {day, done, won, times}
var horse := {}               # your riding horse, empty until you bring one home (see _load_horse)
var home: Array = []          # the furniture that's out: {id, c, x, z, t} or, on a wall, {id, c, w, x, z}
var attic: Array = []         # furniture put away: {id, c}
var garden: Array = []        # what stands in the garden: {id, c, x, z, t}
var shed: Array = []          # garden things put away: {id, c}
var enjoyed := {}             # piece of furniture -> the day it last cheered you up
var town_log := {}            # today in the village: {day, sold: {shop: n}, ate, wish, quiz, song, fire}
var style := {}               # how the farmhouse is done up: {paper, rug, quilt}
var styles: Array = []        # "paper/seaside" and so on: what you've bought
var keepsakes := []           # hats won at the seasonal celebrations
var fair_entered := 0         # the day you last entered a fair basket
var goals_done: Array = []    # ids of valley goals already rewarded
var gifted := {}              # villager id -> day you last gave them a gift
const FRIEND_CHAT := 3
const FRIEND_GIFT := 8
const FRIEND_NAMES := ["Stranger", "Acquaintance", "Friendly", "Good friend", "Close friend"]
var weather := "sun"
var rained := false        # it rained yesterday: a rainbow this morning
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
var vol_music := 65
var fullscreen := false
var vsync := true
var fps := 0                   # the most frames a second (0: as many as the screen shows)
var steady := true             # on handhelds: a softer picture sooner than a jerky one
## Minutes between autosaves (0 = off).
var third_person := false      # on foot: follow the farmer instead of looking through their eyes
var look_sens := 1.0          # mouse look speed multiplier
var autosave_min := 5

## True while the player is using a controller (switches back on any key, click or
## mouse movement). Text on screen names controller buttons instead of keys then.
var pad := false

## The controller button for a keyboard key, in Xbox-style names (A is the bottom
## face button). Returns the key itself when playing with keyboard and mouse.
const PAD_NAMES := {"Shift": "Click the left stick", "R": "D-pad down", "E": "X", "Space": "A", "Q": "Y", "K": "Select", "Esc": "Start", "Tab": "LT", "Enter": "A", "H": "D-pad up", "X": "D-pad up", "F": "D-pad left", "G": "D-pad right"}
## The clock that things sway and bob to. When a lesson is being filmed it follows the film.
var film_ms := -1.0
func ticks() -> int:
	return Time.get_ticks_msec() if film_ms < 0.0 else int(film_ms)

func k(key: String) -> String:
	return PAD_NAMES.get(key, key) if pad else key
var xp := 0.0
var skills: Array = []

signal leveled(lv: int)
signal did(kind: String, n: int)      # something the tour may be waiting for


func has_skill(id: String) -> bool:
	return id in skills

static func xp_for(lv: int) -> float:
	return 50.0 * (lv - 1) * lv / 2.0

func level() -> int:
	var lv := 1
	while xp >= xp_for(lv + 1):
		lv += 1
	return lv

## One point at level 1, then two more every level, and two extra at every fifth.
func skill_points() -> int:
	return 1 + 2 * (level() - 1) + 2 * (level() / 5) - skills.size()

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
	xp += v * (1.2 if has_perk("bright") else 1.0)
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
	did.emit("skill", 1)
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
	return (1.25 if has_skill("bountiful") else 1.0) * (1.2 if has_perk("green") else 1.0)

const SETTINGS_PATH := "user://settings.cfg"
const GFX_NAMES := ["Low", "Medium", "High", "Ultra"]

func load_settings() -> void:
	var cf := ConfigFile.new()
	# Phones start on Medium graphics, computers on Ultra; either can be changed in Settings.
	gfx = 1 if OS.has_feature("mobile") or "--phone" in OS.get_cmdline_user_args() else 3
	fps = 60 if Lean.wanted() else 0
	if cf.load(SETTINGS_PATH) == OK:
		fps = clampi(int(cf.get_value("graphics", "fps", fps)), 0, 240)
		steady = bool(cf.get_value("graphics", "steady", true))
		gfx = clampi(int(cf.get_value("graphics", "quality_v2", gfx)), 0, 3)
		fullscreen = bool(cf.get_value("graphics", "fullscreen", false))
		vsync = bool(cf.get_value("graphics", "vsync", true))
		third_person = bool(cf.get_value("game", "third_person", false))
		autosave_min = int(cf.get_value("game", "autosave_minutes", 5))
		vol_master = clampi(int(cf.get_value("audio", "master", 80)), 0, 100)
		vol_amb = clampi(int(cf.get_value("audio", "ambience", 70)), 0, 100)
		vol_sfx = clampi(int(cf.get_value("audio", "effects", 80)), 0, 100)
		vol_music = clampi(int(cf.get_value("audio", "music", 65)), 0, 100)

func save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("graphics", "quality_v2", gfx)
	cf.set_value("graphics", "fullscreen", fullscreen)
	cf.set_value("graphics", "vsync", vsync)
	cf.set_value("graphics", "fps", fps)
	cf.set_value("graphics", "steady", steady)
	cf.set_value("game", "third_person", third_person)
	cf.set_value("game", "autosave_minutes", autosave_min)
	cf.set_value("audio", "master", vol_master)
	cf.set_value("audio", "ambience", vol_amb)
	cf.set_value("audio", "effects", vol_sfx)
	cf.set_value("audio", "music", vol_music)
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

## Change one thing about how the farmer looks (see wardrobe.gd).
func set_look(k: String, v: String) -> void:
	Wardrobe.now[k] = v
	look_changed.emit()

func new_game() -> void:
	Wardrobe.now = Wardrobe.START.duplicate()
	look_changed.emit()
	money = float(econ("start_money"))
	day = 1
	time = DAY_START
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
	_load_glass({})
	_load_fest({})
	_load_loft({})
	paint = "e9dcc0"
	friend = 0
	talked_day = 0
	pantry_day = 0
	_load_cookbook({})
	hens_day = 0
	cows_day = 0
	weather = "sun"
	rained = false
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
	visit = {}
	next_visit = int(VISITS.get("first_day", 3))
	invited = ""
	my_bday = 0
	my_party = 0
	party = {}
	favs = []
	fair_entered = 0
	event_log = {}
	help_log = {}
	horse = {}
	_load_home({})
	_load_garden({})
	town_log = {}
	_load_places({})
	style = {"paper": "", "rug": "", "quilt": ""}
	styles = []
	fish_log = {}
	_load_wild({})
	tour = {}
	keepsakes = []
	goals_done = []
	forage = []
	spawn_forage()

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
	return fun

func comfort() -> int:
	return (2 if loft_done else 0) + decor.size() * (2 if has_skill("cozy_home") else 1) + (2 if built.get("stove", false) else 0) + mini(home_extra() / int(FURNITURE["per_comfort"]), int(FURNITURE["max_comfort"])) + mini(garden.size() / int(GARDEN["per_comfort"]), int(GARDEN["max_comfort"]))

func mood_label() -> String:
	var m := mood()
	if m > 78:
		return "Joyful"
	if m > 50:
		return "Content"
	return "Bored" if m > 22 else "Gloomy"

func price_bonus() -> float:
	var b := 1.0 + friend / 1000.0 + rep_tier() * float(ORDERS_CFG.get("price_bonus_per_tier", 0.0))
	if mood() > 78:
		b *= 1.1
	if has_skill("silver_tongue"):
		b *= 1.08
	if has_perk("charm"):
		b *= 1.06
	return b

func price(item: String) -> float:
	var p := float(ITEMS[item]["price"]) * float(mult.get(item, 1.0)) * price_bonus()
	if has_skill("master_grower") and CROPS.has(item):
		p *= 1.15
	if has_skill("fishmonger") and item in FISHES:
		p *= 1.3
	if has_skill("wild_basket") and (FORAGE.has(item) or item == "honey"):
		p *= 1.4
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
		sound.emit("nope")
		return false
	money -= amount
	sound.emit("buy")
	return true

# ---------------- fun ----------------
func tick_needs(minutes: float) -> void:
	if not meal.is_empty():
		meal["left"] = float(meal["left"]) - minutes
		if float(meal["left"]) <= 0.0:
			meal = {}
	var fun_rate := 0.035 * maxf(0.25, 1.0 - 0.07 * comfort())
	if has_skill("loyal_companion"):
		fun_rate *= 0.7
	if has_perk("cosy"):
		fun_rate *= 0.5
	fun = clampf(fun - fun_rate * minutes, 0, 100)

## Time spent working. A hearty meal inside you gets it done sooner.
func work(minutes: float) -> void:
	pass_time(minutes * (0.67 if has_perk("steady") else 1.0))

func pass_time(minutes: float) -> void:
	time += minutes
	tick_needs(minutes)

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
	did.emit("sell", 1)
	say("Sold %d %s for %s" % [n, ITEMS[item]["name"].to_lower(), money_text(v)])
	sound.emit("coin")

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
		did.emit("sell", 1)
		say("Sold everything for %s" % money_text(total))
		sound.emit("coin")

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

func animal_price(kind: String) -> float:
	return roundf(float(animal(kind, "price")) * (0.85 if has_skill("fair_trader") else 1.0))

func buy_chicken() -> void:
	if chickens >= int(animal("hen", "max")):
		say("The coop is full.")
		return
	if spend(animal_price("hen")):
		chickens += 1
		say("A new hen joins the flock!")
		world_changed.emit()

func buy_cow() -> void:
	if cows >= int(animal("cow", "max")):
		say("The barn is full.")
		return
	if spend(animal_price("cow")):
		cows += 1
		say("A new cow moves into the barn!")
		world_changed.emit()

func buy_pig() -> void:
	if pigs >= int(animal("pig", "max")):
		say("The pig sty is full.")
		return
	if spend(animal_price("pig")):
		pigs += 1
		say("A new pig trots into the sty, snuffling happily!")
		world_changed.emit()

func buy_sheep() -> void:
	if sheep >= int(animal("sheep", "max")):
		say("The sheep meadow is full.")
		return
	if spend(animal_price("sheep")):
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
	sound.emit("pickup")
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
	work(30)
	gain_xp(n * 4.0)
	say("Sheared %d bags of wool" % n)
	sound.emit("shears")

func scratch_pigs() -> void:
	if pigs_day == day:
		say("The pigs already had their back scratches today.")
		return
	pigs_day = day
	var fv := 20 if has_skill("gentle_hands") else 10
	pass_time(15)
	if has_skill("happy_herd"):
		fv += 6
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
	if has_skill("happy_herd"):
		fv += 6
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
func recipe(id: String) -> Dictionary:
	for r in RECIPES:
		if r["id"] == id:
			return r
	return {}

## Do you know this recipe yet? They come from friends, from practice and with the seasons.
func knows(r: Dictionary) -> bool:
	if not r.has("learn") or int(cooked.get(r["id"], 0)) > 0 or r["id"] in recipes_told:
		return true
	var l: Dictionary = r["learn"]
	if l.has("friend"):
		return (friend if l["friend"] == "rosa" else int(vfriend.get(l["friend"], 0))) >= int(l["at"])
	if l.has("season"):
		return season() == int(l["season"]) or day > 28
	if l.has("level"):
		return level() >= int(l["level"])
	if l.has("fish_kinds"):
		return fish_log.size() >= int(l["fish_kinds"])
	if l.has("kinds"):
		return cooked.size() >= int(l["kinds"])
	if l.has("picked"):
		return int(picked.get(l["picked"], 0)) > 0
	for k in ["harvested", "foraged"]:
		if l.has(k):
			return int(stats.get(k, 0)) >= int(l[k])
	return false

## Recipes you've just learned, told once.
func new_recipes() -> Array:
	var out := []
	for r in RECIPES:
		if r.has("learn") and not r["id"] in recipes_told and knows(r):
			recipes_told.append(r["id"])
			out.append(r["name"])
	return out

func _load_cookbook(d: Dictionary) -> void:
	cooked = {}
	recipes_told = []
	lunch = []
	meal = {}
	served = ""
	if d.get("cooked") is Dictionary:
		for k in d["cooked"]:
			if not recipe(str(k)).is_empty():
				cooked[str(k)] = maxi(1, int(d["cooked"][k]))
	for q in [["recipes_told", recipes_told, 999], ["lunch", lunch, int(COOKBOOK.get("lunchbox", 3))]]:
		if d.get(q[0]) is Array:
			for k in d[q[0]]:
				if not recipe(str(k)).is_empty() and q[1].size() < int(q[2]):
					q[1].append(str(k))
	if d.get("meal") is Dictionary and COOKBOOK.get("perks", {}).has(str(d["meal"].get("perk", ""))):
		meal = {"perk": str(d["meal"]["perk"]), "left": maxf(0.0, float(d["meal"].get("left", 0.0)))}
	if not recipe(str(d.get("served", ""))).is_empty():
		served = str(d["served"])

func has_perk(id: String) -> bool:
	return meal.get("perk", "") == id

func can_cook(r: Dictionary) -> bool:
	if r.has("cost"):
		return money >= float(r["cost"])
	if not knows(r):
		return false
	var need: Dictionary = r["need"]
	for k in need:
		if k == "fish":
			if fish_count() < int(need[k]):
				return false
		elif int(inv.get(k, 0)) < int(need[k]):
			return false
	return true

## Cooks something, to eat now or to pack in the lunchbox for later.
func cook(r: Dictionary, pack: bool = false) -> void:
	if not can_cook(r):
		say("You're missing ingredients.")
		return
	if pack and lunch.size() >= int(COOKBOOK["lunchbox"]):
		say("Your lunchbox is full.")
		sound.emit("nope")
		return
	if r.has("cost"):
		money -= float(r["cost"])
	else:
		var need: Dictionary = r["need"]
		for k in need:
			if k == "fish":
				var left := int(need[k])
				var cheap := FISH.duplicate()   # keep the special ones
				cheap.sort_custom(func(a, b): return float(ITEMS[a]["price"]) < float(ITEMS[b]["price"]))
				for f in cheap:
					while left > 0 and int(inv[f]) > 0:
						inv[f] -= 1
						left -= 1
			else:
				inv[k] -= int(need[k])
	pass_time(30)
	var first := not r.has("cost") and not cooked.has(r["id"])
	if pack:
		lunch.append(r["id"])
		say("%s, packed in your lunchbox. Press %s whenever you fancy it." % [r["name"], self.k("F")])
	else:
		served = r["id"]
		_eat(r)
	gain_xp(6)
	if not r.has("cost"):
		cooked[r["id"]] = int(cooked.get(r["id"], 0)) + 1
		if first:
			gain_xp(12)
			for q in COOKBOOK["rewards"]:
				if cooked.size() == int(q[0]):
					money += float(q[1])
					say("%d dishes in your cookbook! The village cookery circle sends %s." % [cooked.size(), money_text(float(q[1]))])
			for n in new_recipes():
				say("New in your cookbook: %s." % n)
	sound.emit("cook")
	world_changed.emit()

func meal_fun(r: Dictionary) -> int:
	return int(float(r["fun"]) * (1.5 if has_skill("hearty_cook") and not r.has("cost") else 1.0))

## How many hours a meal's good effect lasts.
func meal_hours(r: Dictionary) -> int:
	return int(roundf(float(r["hours"]) * (1.5 if has_skill("slow_cooker") else 1.0)))

func _eat(r: Dictionary) -> void:
	fun = minf(100, fun + meal_fun(r))
	did.emit("eat", 1)
	var more := ""
	if r.has("perk"):
		meal = {"perk": r["perk"], "left": meal_hours(r) * 60.0}
		more = "  ·  %s for %d hours" % [COOKBOOK["perks"][r["perk"]]["name"], meal_hours(r)]
	say("Mmm, %s. Fun +%d%s" % [r["name"].to_lower(), meal_fun(r), more])

## Eats the first thing in the lunchbox, wherever you are.
func eat_lunch() -> bool:
	if lunch.is_empty():
		say("Your lunchbox is empty. Cook something at home and pack it for later.")
		return false
	if time + 10.0 >= PASS_OUT:
		say("It's late. Time for bed.")
		return false
	var r := recipe(lunch.pop_front())
	pass_time(10)
	_eat(r)
	sound.emit("eat")
	return true

func pantry_snack() -> void:
	if pantry_day == day:
		say("The pantry is bare until tomorrow.")
		return
	pantry_day = day
	did.emit("eat", 1)
	pass_time(10)
	fun = minf(100, fun + 6)
	say("Bread and jam from the pantry. Fun +6")
	sound.emit("eat")

func nap() -> void:
	if time + 120.0 >= PASS_OUT:
		say("It's too late for a nap. Time for a proper night's sleep.")
		return
	pass_time(120)
	fun = minf(100, fun + nap_fun())
	say("A cozy nap. Fun +%d" % nap_fun())
	sound.emit("sleep")

func nap_fun() -> int:
	return 24 if has_skill("power_nap") else 12

func read_book() -> void:
	if time + 60.0 >= PASS_OUT:
		say("It's too late to read. Time for bed.")
		return
	pass_time(60)
	fun = minf(100, fun + 25)
	say("You read a few chapters by the window. Fun +25")
	sound.emit("paper")

# ---------------- animals ----------------
func collect_eggs() -> void:
	if eggs_wait <= 0:
		say("No eggs yet. Hens lay overnight when they're fed.")
		return
	inv["egg"] += eggs_wait
	gain_xp(eggs_wait * 2.0)
	did.emit("eggs", 1)
	say("Collected %d eggs" % eggs_wait)
	sound.emit("pickup")
	eggs_wait = 0

func collect_milk() -> void:
	if milk_wait <= 0:
		say("No milk yet. Cows give milk each morning when fed.")
		return
	inv["milk"] += milk_wait
	gain_xp(milk_wait * 3.0)
	say("Collected %d bottles of milk" % milk_wait)
	sound.emit("pickup")
	milk_wait = 0

func pet_hens() -> void:
	if hens_day == day:
		say("The hens already had their cuddles today.")
		return
	hens_day = day
	var fv := 16 if has_skill("gentle_hands") else 8
	pass_time(15)
	if has_skill("happy_herd"):
		fv += 6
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
	if has_skill("happy_herd"):
		fv += 6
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
	for k in GLASS["plants"]:
		if int(picked.get(k, 0)) > 0 and pots.any(func(p): return p.get("k", "") == k):
			pool.append(k)
	pool.append_array(["perch", "trout"])
	if int(stats.get("fish", 0)) >= 5:
		pool.append("catfish")
		pool.append("sunfish" if season() <= 1 else "pike")
	return pool

## What bites here and now, and how likely each is. deep: out in the middle, where only the
## boat goes. ripples: cast into a shoal, where the rare ones gather.
func fish_chances(deep: bool = false, ripples: bool = false, sea: bool = false) -> Dictionary:
	var out := {}
	var h := fposmod(time / 60.0, 24.0)
	for k in FISHES:
		var f: Dictionary = FISHES[k]
		if f.get("sea", false) != sea or not (season() in f["seasons"]) or (f.get("deep", false) and not deep):
			continue
		if f.has("weather") and not (weather in f["weather"]):
			continue
		var w := float(f["weight"])
		if f.has("hours"):
			var a := float(f["hours"][0])
			var b := float(f["hours"][1])
			if not (h >= a and h < b if a < b else h >= a or h < b):
				if k != "catfish":
					continue
				w *= 0.35
		if deep and k in ["minnow", "stickleback", "sardine"]:
			continue
		var rare: bool = f.get("rare", false)
		if rare and ripples:
			w *= 2.5
		if rare and has_skill("ripple_reader"):
			w *= 2.0
		if has_skill("angler") and (rare or k == "catfish"):
			w *= 1.6
		if rare and has_perk("lucky"):
			w *= 1.8
		out[k] = w
	return out

func roll_fish(deep: bool = false, ripples: bool = false, sea: bool = false) -> String:
	var c := fish_chances(deep, ripples, sea)
	var total := 0.0
	for k in c:
		total += c[k]
	var r := randf() * total
	for k in c:
		r -= c[k]
		if r <= 0.0:
			return k
	return "sardine" if sea else "perch"

## Lands a fish: into the storage and the fish book. Returns {k, cm, new, best, n}.
func land_fish(k: String) -> Dictionary:
	var f: Dictionary = FISHES[k]
	var lo := float(f["size"][0])
	var cm := lo + (float(f["size"][1]) - lo) * pow(randf(), 1.5)
	cm = snappedf(cm, 1.0)
	var was: Dictionary = fish_log.get(k, {"n": 0, "best": 0.0})
	var n := 2 if has_skill("light_tackle") and randf() < 0.25 else 1
	var res := {"k": k, "cm": cm, "new": int(was["n"]) == 0, "best": int(was["n"]) > 0 and cm > float(was["best"]), "n": n}
	fish_log[k] = {"n": int(was["n"]) + n, "best": maxf(cm, float(was["best"]))}
	did.emit("fish", 1)
	inv[k] = int(inv.get(k, 0)) + n
	stats["fish"] = int(stats["fish"]) + n
	var rare: bool = f.get("rare", false)
	var wild := 2.0 if has_skill("wild_at_heart") else 1.0
	gain_xp((40.0 if k in ["golden_carp", "moonfish"] else (18.0 if rare else 8.0)) * wild)
	fun = minf(100, fun + (20.0 if k in ["golden_carp", "moonfish"] else (12.0 if rare else 6.0)) * wild)
	if res["new"]:
		for r in FISH_REWARDS:
			if fish_log.size() == int(r[0]):
				money += float(r[1])
				stats["earned"] = float(stats["earned"]) + float(r[1])
				say("%d kinds in your fish book! The valley anglers' club sends %s." % [fish_log.size(), money_text(float(r[1]))])
				sound.emit("built")
	return res

func _order_qty(it: String) -> int:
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
		"lemon", "fig", "banana":
			return 4 + randi() % 5
		"pineapple", "vanilla", "dragonfruit":
			return 1 + randi() % 3
		"perch", "trout", "rudd", "bream":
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
	var reward := roundf(float(o["reward"]) * (1.15 if has_skill("good_name") else 1.0))
	money += reward
	sound.emit("coin")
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
	did.emit("sleep", 1)
	var rep := []
	var old_season := season()
	var winter_coming := season(day + 1) == 3 and old_season != 3
	var grown := 0
	for f in FIELDS:
		var glass: bool = f.get("greenhouse", false)
		for c in cells[f["id"]]:
			if int(c["s"]) == 2 and not c["d"]:
				var was_ripe := is_ripe(c)
				c["g"] = float(c["g"]) + growth_per_night(bool(c["w"]), fert_of(c)) * (1.35 if glass and glass_has("warm") else 1.0)
				if not was_ripe:
					grown += 1
				if winter_coming and not glass:
					c["d"] = true
			c["w"] = false
	day += 1
	if passed_out:
		time = 480.0
		fun = maxf(0, fun - 10)
		rep.append("You dozed off outside and woke up stiff at 8am.")
	else:
		time = DAY_START
		fun = minf(100, fun + 10 + 4 * comfort() + (10 if has_skill("early_riser") else 0))
	meal = {}
	served = ""
	var se := season()
	if se != old_season:
		rep.append("%s has arrived!" % SEASONS[se])
		if se == 3:
			rep.append("Frost has withered the remaining crops. Plow the fields again in spring." + (" The greenhouse kept its beds safe." if built.get("greenhouse", false) else ""))
	rained = weather == "rain"
	var r := randf()
	if se == 3:
		weather = "snow" if r < 0.45 else ("cloud" if r < 0.7 else "sun")
	else:
		var rain_p: float = float(econ("rain_chance")[SEASON_KEYS[se]])
		weather = "rain" if r < rain_p else ("cloud" if r < rain_p + 0.25 else "sun")
	town_log = {}
	event_log = {}
	if my_bday > 0 and (day - 1) % 28 + 1 == my_bday and (my_party == 0 or day - my_party >= 21):
		my_party = day
	party = {}
	if birthday() != "" and weather == "rain":
		weather = "cloud"   # nobody's cake gets soggy
	if is_event_day() or is_fest_day():
		weather = "snow" if se == 3 else "sun"   # nobody's celebration gets rained off
	if weather == "rain":
		for f in FIELDS:
			if f.get("greenhouse", false):
				continue
			for c in cells[f["id"]]:
				if int(c["s"]) == 2:
					c["w"] = true
		rep.append("Rain is falling. Your crops are watered for today.")
	elif has_skill("morning_dew"):
		for f in FIELDS:
			for c in cells[f["id"]]:
				if int(c["s"]) == 2 and randf() < 0.25:
					c["w"] = true
	_new_day_glass(rep)
	var learned := new_recipes()
	if not learned.is_empty():
		rep.append("New in your cookbook: %s." % ", ".join(learned))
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
	_new_day_visit(rep)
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
	sound.emit("built")
	world_changed.emit()

## A tree in the woodlot comes down: returns the lumber it gave.
func fell_tree(i: int) -> int:
	if i < 0 or i >= trees.size() or float(trees[i]) < 1.0:
		return 0
	trees[i] = 0.0
	var n := randi_range(int(chop_cfg("wood_min")), int(chop_cfg("wood_max"))) + (2 if has_skill("sharp_axe") else 0)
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
	sound.emit("coin")
	world_changed.emit()

func collect_honey() -> void:
	if honey_wait <= 0:
		say("The bees are still busy. Come back tomorrow.")
		return
	inv["honey"] = int(inv["honey"]) + honey_wait
	say("You collected %d jars of honey." % honey_wait)
	sound.emit("pickup")
	gain_xp(honey_wait * 1.5)
	honey_wait = 0
	world_changed.emit()

func collect_compost() -> void:
	if compost_wait <= 0:
		say("The compost needs another night.")
		return
	ferts["basic"] = int(ferts.get("basic", 0)) + compost_wait
	say("You shovelled out %d bags of compost (basic fertilizer)." % compost_wait)
	sound.emit("fert")
	compost_wait = 0
	world_changed.emit()

func picnic() -> void:
	if picnic_day == day:
		say("You've had your picnic today. Come back tomorrow.")
		return
	picnic_day = day
	pass_time(40)
	fun = minf(100, fun + 20)
	say("Bread, cheese and a view of the pond. Fun +20")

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
		fun = minf(100, fun + 10)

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
	var wild := 2.0 if has_skill("wild_at_heart") else 1.0
	gain_xp(3 * wild)
	fun = minf(100, fun + 2 * wild)
	sound.emit("pickup")
	if k == "branch":
		wood += 2
		say("You picked up a fallen branch: +2 lumber.")
	else:
		var n := 2 + randi() % 3 + (1 if has_skill("green_thumb") else 0) + (2 if has_skill("keen_eye") else 0)
		inv[k] = int(inv[k]) + n
		say("You foraged %d %s." % [n, String(ITEMS[k]["name"]).to_lower()])
	world_changed.emit()

## A friendly word with a villager visiting the market: once a day each, Fun +5.
func chat_villager(id: String) -> String:
	var c: Dictionary = CUSTOMERS[id]
	var lines: Array = c.get("chat", ["Lovely day for it."])
	var line: String = lines[(day + id.length()) % lines.size()]
	if int(chatted.get(id, 0)) != day:
		chatted[id] = day
		pass_time(10)
		fun = minf(100, fun + 5)
		befriend(id, FRIEND_CHAT)
		say("A good natter with %s.  Fun +5, friendship +%d" % [c["name"], FRIEND_CHAT])
	else:
		say("%s: “%s”" % [c["name"], line])
	return line

# ---------------- save / load ----------------
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(SAVE_PATH + ".bak")

## Real-world time of the last successful save (for the menu).
var last_saved := ""

func save_game() -> bool:
	var d := {
		"money": money, "day": day, "time": time, "fun": fun,
		"inv": inv, "seeds": seeds, "ferts": ferts, "sel_fert": sel_fert, "feed": feed, "fuel": fuel, "hopper": hopper,
		"hop_cap": hop_cap, "imps": imps, "chickens": chickens, "cows": cows, "pigs": pigs, "sheep": sheep, "truffle_wait": truffle_wait, "wool_grow": wool_grow, "pigs_day": pigs_day, "sheep_day": sheep_day, "eggs_wait": eggs_wait,
		"milk_wait": milk_wait, "decor": decor, "paint": paint, "look": Wardrobe.now, "friend": friend, "talked_day": talked_day,
		"pantry_day": pantry_day, "cooked": cooked, "recipes_told": recipes_told, "lunch": lunch, "meal": meal, "served": served, "hens_day": hens_day, "cows_day": cows_day, "orders": orders, "reputation": reputation,
		"wood": wood, "trees": trees, "built": built, "honey_wait": honey_wait, "compost_wait": compost_wait, "picnic_day": picnic_day, "pots": pots, "glass_extras": glass_extras, "picked": picked, "tickets": tickets, "fest_log": fest_today(), "fest_best": fest_best, "loft": {"done": loft_done, "paper": loft_paper, "out": upstairs, "sky": sky, "night": sky_day}, "forage": forage, "chatted": chatted,
		"mail": mail, "mail_sent": mail_sent, "thanks_due": thanks_due, "next_chatter": next_chatter,
		"vfriend": vfriend, "gifted": gifted, "fair_entered": fair_entered, "event_log": event_log, "help_log": help_log, "town_log": town_log, "horse": horse, "home": home, "attic": attic, "garden": garden, "shed": shed, "enjoyed": enjoyed, "style": style, "styles": styles, "fish_log": fish_log, "nature": nature, "satchel": satchel, "museum": museum, "wings_done": wings_done, "digs": digs, "dig_day": dig_day, "cove": cove, "mining": mining, "tour": tour, "visit": visit, "next_visit": next_visit, "invited": invited, "my_bday": my_bday, "my_party": my_party, "party": party, "favs": favs, "keepsakes": keepsakes, "goals_done": goals_done,
		"weather": weather, "rained": rained, "mult": mult, "owned": owned, "cells": cells, "stats": stats,
		"sel_seed": sel_seed, "gifts_given": gifts_given, "xp": xp, "skills": skills,
		"player_pos": [player_pos.x, player_pos.z], "tractor_pos": [tractor_pos.x, tractor_pos.z],
		"tractor_heading": tractor_heading, "sheep_shorn_day": sheep_shorn_day,
	}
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
	_load_garden(d)
	paint = str(d.get("paint", paint))
	Wardrobe.now = Wardrobe.tidy(d.get("look"))
	look_changed.emit()
	friend = int(d.get("friend", 0))
	talked_day = int(d.get("talked_day", 0))
	pantry_day = int(d.get("pantry_day", 0))
	_load_cookbook(d)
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
	_load_glass(d)
	_load_fest(d)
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
	keepsakes = []
	for k in Wardrobe.WON:
		if d.get("keepsakes") is Array and k in d["keepsakes"]:
			keepsakes.append(k)
	next_visit = int(d.get("next_visit", day + 1))
	my_bday = int(d.get("my_bday", 0))
	if my_bday != 0 and not (my_bday in free_days()) and not (my_bday <= 28 and is_fest_day(my_bday)):
		my_bday = 0
	my_party = int(d.get("my_party", 0))
	party = {}
	if d.get("party") is Dictionary and int(d["party"].get("day", 0)) == day:
		party = {"day": day, "sung": bool(d["party"].get("sung", false)), "gifts": int(d["party"].get("gifts", 0))}
	favs = []
	for id in BDAYS["people"]:
		if d.get("favs") is Array and id in d["favs"]:
			favs.append(id)
	invited = str(d.get("invited", ""))
	if not VISITS["people"].has(invited):
		invited = ""
	visit = {}
	var vs: Variant = d.get("visit")
	if vs is Dictionary and VISITS["people"].has(vs.get("id")) and VISITS["places"].has(vs.get("wish")):
		visit = {"id": str(vs["id"]), "wish": str(vs["wish"]), "day": int(vs.get("day", 0)), "at": float(vs.get("at", 600.0)), "until": float(vs.get("until", 800.0))}
		for k in ["met", "shown", "tea", "gone"]:
			visit[k] = bool(vs.get(k, false))
	tour = d["tour"] if d.get("tour") is Dictionary else {}
	fish_log = {}
	if d.get("fish_log") is Dictionary:
		for k in d["fish_log"]:
			var fl: Variant = d["fish_log"][k]
			if FISHES.has(k) and fl is Dictionary:
				fish_log[k] = {"n": int(fl.get("n", 1)), "best": float(fl.get("best", 0.0))}
	help_log = {}
	for f in NEIGHBOURS.get("farms", []):
		var h: Variant = (d["help_log"] as Dictionary).get(f["key"]) if d.get("help_log") is Dictionary else null
		if h is Dictionary and h.get("done") is Array and h["done"].size() == int(f["count"]):
			help_log[f["key"]] = {"day": int(h.get("day", 0)), "done": h["done"].map(func(v): return int(v)), "won": bool(h.get("won", false)), "times": int(h.get("times", 0))}
	_load_town(d)
	_load_wild(d)
	event_log = {}
	var el: Variant = d.get("event_log")
	if el is Dictionary and int(el.get("day", 0)) == day and is_event_day() and el.get("done") is Array:
		event_state()
		for i in range(mini(el["done"].size(), event_log["done"].size())):
			event_log["done"][i] = int(el["done"][i])
		event_log["treats"] = el["treats"] if el.get("treats") is Array else []
		event_log["gift"] = bool(el.get("gift", false))
		event_log["won"] = bool(el.get("won", false))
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
	rained = bool(d.get("rained", false))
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
	return true

# ---------------- villager friendships ----------------
func befriend(id: String, pts: int) -> int:
	if has_skill("good_neighbour"):
		pts = ceili(pts * 1.5)
	if id == "rosa":
		friend = mini(100, friend + pts)
	else:
		vfriend[id] = mini(100, int(vfriend.get(id, 0)) + pts)
	return pts

## Friendship points with anyone, Rosa too.
func friendship(id: String) -> int:
	return friend if id == "rosa" else int(vfriend.get(id, 0))

func friend_level(id: String) -> int:
	var p := int(vfriend.get(id, 0))
	return 0 if p < 5 else (1 if p < 30 else (2 if p < 50 else (3 if p < 70 else 4)))

func friend_name(id: String) -> String:
	return FRIEND_NAMES[friend_level(id)]

## Things in your storage this villager would love: the goods they order.
func gift_options(id: String) -> Array:
	var out := []
	var best := fav_of(id)
	if best != "" and int(inv.get(best, 0)) > 0:
		out.append(best)
	for it in CUSTOMERS.get(id, {}).get("likes", []):
		if int(inv.get(it, 0)) > 0 and it != best:
			out.append(it)
	return out

## The one present they love best of all.
func fav_of(id: String) -> String:
	return String(BDAYS["people"].get(id, {}).get("fav", ""))

## What a present is worth to them today, before any skills: favourites count double, and so do birthdays.
func gift_worth(id: String, item: String) -> int:
	return FRIEND_GIFT * (2 if item == fav_of(id) else 1) * (2 if birthday() == id else 1)

# ---------------- birthdays ----------------
## Whose birthday it is on day d: a neighbour's id, "you", or "".
func birthday(d: int = -1) -> String:
	if d < 0:
		d = day
	if d == my_party or (d > day and my_bday > 0 and (d - 1) % 28 + 1 == my_bday and (my_party == 0 or d - my_party >= 21)):
		return "you"
	for id in BDAYS["people"]:
		if bday_at(id) == (d - 1) % 28 + 1:
			return id
	return ""

## Their birthday as a day of the year, 1 to 28.
func bday_at(id: String) -> int:
	var p: Dictionary = BDAYS["people"][id]
	return int(p["season"]) * 7 + int(p["day"])

func bday_text(at: int) -> String:
	return "%s %d" % [SEASONS[int((at - 1) / 7.0)], (at - 1) % 7 + 1]

## Days of the year with nothing on, any of which could be your birthday.
func free_days() -> Array:
	var out := []
	var taken: Array = BDAYS["people"].keys().map(func(id): return bday_at(id))
	for at in range(1, 29):
		if not is_event_day(at) and not is_fest_day(at) and not is_fair_day(at) and not at in taken:
			out.append(at)
	return out

## Moves your birthday on or back to the next free day.
func turn_bday(step: int) -> void:
	var f := free_days()
	var i := f.find(my_bday)
	my_bday = f[posmod(i + step, f.size())] if i >= 0 else f[posmod(f.bsearch((day - 1) % 28 + 2), f.size())]

func party_on() -> bool:
	return birthday() != "" and time >= float(BDAYS["open"]) * 60.0 and time < float(BDAYS["close"]) * 60.0

func party_state() -> Dictionary:
	if int(party.get("day", 0)) != day:
		party = {"day": day, "sung": false, "gifts": 0}
	return party

## Whose party it is, for a label: "Mabel's" or "Your".
func party_whose() -> String:
	return "Your" if birthday() == "you" else first_name(birthday()) + "'s"

func _new_day_birthday(rep: Array) -> void:
	var soon := birthday(day + 2)
	if BDAYS["people"].has(soon):
		post_letter("bday_" + soon, BDAYS["people"][soon]["letter"])
	var who := birthday()
	var hrs := "%s to %s" % [clock_text(float(BDAYS["open"]) * 60.0), clock_text(float(BDAYS["close"]) * 60.0)]
	if who == "you":
		rep.append("Happy birthday! There's a party for you on the green by the market, %s." % hrs)
		for id in BDAYS["people"]:
			if id == "rosa" or friend_level(id) >= 1:
				var c: Dictionary = BDAYS["people"][id]["card"].duplicate()
				c["from"] = id
				post_letter("card_" + id, c)
	elif who != "":
		rep.append("It's %s's birthday! There's a party on the green by the market, %s." % [CUSTOMERS[who]["name"], hrs])

## The song is sung and the candles are out: cake for everybody.
func party_cake() -> bool:
	if not party_on() or party_state()["sung"]:
		return false
	party["sung"] = true
	var who := birthday()
	fun = minf(100, fun + float(BDAYS["fun"]) * (2.0 if who == "you" else 1.0))
	for id in BDAYS["people"]:
		befriend(id, int(BDAYS["friend"]) if id == who else int(BDAYS["guests"]))
	stats["parties"] = int(stats.get("parties", 0)) + 1
	gain_xp(10)
	say("%s  Fun +%d" % ["A big slice of your own birthday cake!" if who == "you" else "Cake with %s and friends." % first_name(who), int(BDAYS["fun"]) * (2 if who == "you" else 1)])
	if not "party" in keepsakes:
		keepsakes.append("party")
		say("You get to keep the party hat! Try it on at the mirror at home.")
	pass_time(float(BDAYS["minutes"]))
	return true

func can_gift(id: String) -> bool:
	return int(gifted.get(id, 0)) != day

func give_gift(id: String, item: String) -> String:
	if not can_gift(id):
		say("You've already given %s a gift today." % CUSTOMERS[id]["name"])
		return ""
	if not (item in gift_options(id)):
		return ""
	inv[item] = int(inv[item]) - 1
	gifted[id] = day
	var best: bool = item == fav_of(id)
	var bash: bool = birthday() == id
	var pts := befriend(id, gift_worth(id, item))
	fun = minf(100, fun + 3)
	if bash:
		party_state()["gifts"] = int(party["gifts"]) + 1
	var lines := ["Oh, %s! You remembered.", "For me? I do love %s.", "You shouldn't have. I adore %s!"]
	var nm := String(ITEMS[item]["name"]).to_lower()
	var line: String = lines[(day + id.length()) % lines.size()] % nm
	if best:
		line = String(BDAYS["people"][id]["thanks"])
		if not id in favs:
			favs.append(id)
			say("You found %s's favourite present!" % first_name(id))
	elif bash:
		line = "A birthday present! And %s, too. You're very kind." % nm
	say("%s loved the %s.  Friendship +%d" % [CUSTOMERS[id]["name"], nm, pts])
	sound.emit("friend")
	stats["gifts"] = int(stats.get("gifts", 0)) + 1
	return line

# ---------------- valley goals ----------------
func goal_value(kind: String) -> float:
	match kind:
		"harvested", "orders", "fish", "wood", "foraged", "teas", "parties", "wants", "clear_rounds", "shells":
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
		"nature":
			return float(nature.size())
		"museum":
			return float(museum.size())
		"rocks":
			return float(mining["total"])
		"garden_pieces":
			return float(garden.size())
		"home_pieces":
			return float(home_extra())
		"dishes":
			return float(cooked.size())
		"horse_hearts":
			return float(horse_hearts())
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

# ---------------- wild things, buried finds and the museum ----------------
var nature := {}            # everything you've caught, sketched or dug up, and how often
var satchel := {}           # what you're still carrying: bugs, sketches and finds
var museum: Array = []      # what's on show (fish too)
var wings_done: Array = []  # the museum's finished wings
var digs: Array = []        # where the ground twinkles today: [x, z]
var dig_day := 0

func _load_wild(d: Dictionary) -> void:
	_load_places(d)
	nature = {}
	satchel = {}
	for t in [["nature", nature], ["satchel", satchel]]:
		if d.get(t[0]) is Dictionary:
			for k in d[t[0]]:
				if CREATURES.has(k) and int(d[t[0]][k]) > 0:
					t[1][k] = int(d[t[0]][k])
	museum = []
	if d.get("museum") is Array:
		for k in d["museum"]:
			if (CREATURES.has(k) or FISHES.has(k)) and not k in museum:
				museum.append(str(k))
	wings_done = d["wings_done"].filter(func(w): return WILD["wings"].has(w)) if d.get("wings_done") is Array else []
	digs = []
	dig_day = int(d.get("dig_day", 0))
	if d.get("digs") is Array:
		for q in d["digs"]:
			if q is Array and q.size() == 2:
				digs.append([float(q[0]), float(q[1])])

## Is this one about just now: the season, the weather and the time of day?
func wild_about(k: String) -> bool:
	var c: Dictionary = CREATURES[k]
	if not c.has("seasons"):
		return true
	if not season() in c["seasons"] or c.has("weather") and not weather in c["weather"]:
		return false
	var a := float(c["hours"][0])
	var b := float(c["hours"][1])
	return b - a >= 24.0 or fposmod(time / 60.0 - a, 24.0) < fposmod(b - a, 24.0)

## What might turn up, and how likely each is. The ones you've never met are a little keener.
func wild_chances(group: String) -> Dictionary:
	var out := {}
	for k in CREATURES:
		if CREATURES[k]["group"] == group and wild_about(k):
			var w := float(CREATURES[k]["weight"]) * (1.0 if nature.has(k) else 1.6)
			if CREATURES[k].get("rare", false) and has_perk("lucky"):
				w *= 1.8
			out[k] = w
	return out

func pick_wild(chances: Dictionary) -> String:
	var all := 0.0
	for k in chances:
		all += float(chances[k])
	var r := randf() * all
	for k in chances:
		r -= float(chances[k])
		if r <= 0.0:
			return k
	return "" if chances.is_empty() else String(chances.keys()[-1])

func an(words: String) -> String:
	return ("an " if words[0].to_lower() in "aeiou" else "a ") + words.to_lower()

## Into the satchel it goes: a bug from the net, a page from the sketchbook or a find.
func keep_wild(k: String) -> void:
	var c: Dictionary = CREATURES[k]
	var fresh := not nature.has(k)
	nature[k] = int(nature.get(k, 0)) + 1
	satchel[k] = int(satchel.get(k, 0)) + 1
	var wild := 2.0 if has_skill("wild_at_heart") else 1.0
	gain_xp((24.0 if c.get("rare", false) else (14.0 if fresh else 6.0)) * wild)
	fun = minf(100, fun + (14.0 if c.get("rare", false) else 6.0) * wild)
	var what: String = {"bugs": "You caught %s!", "animals": "You sketched %s!", "finds": "You dug up %s!", "shells": "You picked up %s!", "gems": "%s! It was in there all along."}[c["group"]]
	did.emit({"bugs": "bug", "animals": "sketch", "finds": "dig", "shells": "shell", "gems": "gem"}[c["group"]], 1)
	var named := an(String(c["name"])) if c["group"] != "shells" or k != "sea_glass" else "a piece of sea glass"
	if c["group"] == "gems":
		named = named[0].to_upper() + named.substr(1)
	say(what % named + ("  New in your nature book. %s" % ("The museum would love it!" if not k in museum else "") if fresh else ""))

## Fresh twinkling spots each day, clear of today's forage.
func spawn_digs() -> void:
	dig_day = day
	digs = []
	var spots := forage_spots.duplicate()
	spots.shuffle()
	for p in spots:
		if digs.size() >= int(WILD["digs"]):
			return
		if forage.all(func(f): return Vector2(f["x"], f["z"]).distance_to(p) > 3.0):
			digs.append([p.x, p.y])

## Digs up one of today's spots. Returns what it was, or "" if it's gone.
func dig_up(i: int) -> String:
	if i < 0 or i >= digs.size():
		return ""
	digs.remove_at(i)
	var k := pick_wild(wild_chances("finds"))
	keep_wild(k)
	return k

# ---------------- Shell Cove and the old mine (cove.gd, mine.gd) ----------------
var cove := {}              # {day, left: [[where, shell], ...]}: what the tide brought today
var mining := {"day": 0, "salt": 0, "broken": [[], [], []], "total": 0, "pick": 0}

func _load_places(d: Dictionary) -> void:
	cove = {}
	mining = {"day": 0, "salt": 0, "broken": [[], [], []], "total": 0, "pick": 0}
	var c: Variant = d.get("cove")
	if c is Dictionary and c.get("left") is Array:
		cove = {"day": int(str(c.get("day", 0))), "left": []}
		for q in c["left"]:
			if q is Array and q.size() == 2 and (q[0] is int or q[0] is float) and CREATURES.has(str(q[1])) and CREATURES[str(q[1])]["group"] == "shells":
				cove["left"].append([int(q[0]), str(q[1])])
	var o: Variant = d.get("mining")
	if o is Dictionary:
		for k in ["day", "salt", "total"]:
			mining[k] = maxi(0, int(str(o.get(k, 0))))
		mining["pick"] = clampi(int(str(o.get("pick", 0))), 0, PLACES["mine"]["picks"].size() - 1)
		if o.get("broken") is Array:
			for l in range(mini(3, o["broken"].size())):
				if o["broken"][l] is Array:
					mining["broken"][l] = o["broken"][l].filter(func(v): return v is int or v is float).map(func(v): return int(v))

## The tide goes out once a day and leaves shells in some of `places` spots along the sand.
func shells_today(places: int) -> Array:
	if int(cove.get("day", 0)) != day:
		var wet: bool = rained or weather == "rain"
		var spots := range(places)
		spots.shuffle()
		cove = {"day": day, "left": []}
		var odds := wild_chances("shells")
		if wet:
			for k in ["cowrie", "conch", "nautilus"]:
				odds[k] = float(odds[k]) * 2.0
		for i in spots.slice(0, int(PLACES["cove"]["shells"]) + (int(PLACES["cove"]["after_rain"]) if wet else 0)):
			cove["left"].append([int(i), pick_wild(odds)])
	return cove["left"]

func take_shell(where: int) -> String:
	for q in cove.get("left", []):
		if int(q[0]) == where:
			cove["left"].erase(q)
			stats["shells"] = int(stats.get("shells", 0)) + 1
			keep_wild(q[1])
			return q[1]
	return ""

## Starts the mine afresh each morning.
func mine_today() -> Dictionary:
	if int(mining["day"]) != day:
		mining["day"] = day
		mining["salt"] = randi() % 100000
		mining["broken"] = [[], [], []]
	return mining

func mine_open(level: int) -> bool:
	return int(mining["total"]) >= int(PLACES["mine"]["levels"][level]["needs"])

func rocks_left(level: int) -> int:
	return int(PLACES["mine"]["levels"][level]["rocks"]) - mine_today()["broken"][level].size()

## What's in a rock today: {gem} or {ore}. It was settled in the night, so you can see it coming.
func rock(level: int, i: int) -> Dictionary:
	var l: Dictionary = PLACES["mine"]["levels"][level]
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d/%d/%d" % [int(mine_today()["salt"]), level, i])
	r.randf()
	var what := "gem" if r.randf() < float(l["gem"]) else "ore"
	var odds := {}
	if what == "ore":
		odds = l["ores"]
	else:
		for k in wing_ids("gems"):
			if level in CREATURES[k]["levels"]:
				odds[k] = float(CREATURES[k]["weight"])
	var all := 0.0
	for k in odds:
		all += float(odds[k])
	var at := r.randf() * all
	for k in odds:
		at -= float(odds[k])
		if at <= 0.0:
			return {what: k}
	return {what: odds.keys()[0]}

func pickaxe() -> Dictionary:
	return PLACES["mine"]["picks"][int(mining["pick"])]

## The last swing: it's in the bag. Returns what you got and how many, or {} if it's gone already.
func break_rock(level: int, i: int) -> Dictionary:
	var gone: Array = mine_today()["broken"][level]
	if i in gone:
		return {}
	var got := rock(level, i)
	gone.append(i)
	mining["total"] = int(mining["total"]) + 1
	did.emit("rock", 1)
	if got.has("gem"):
		keep_wild(got["gem"])
		return {"k": got["gem"], "n": 1, "gem": true}
	var n := 1 + (1 if randf() < 0.4 else 0) + (1 if has_perk("lucky") and randf() < 0.5 else 0)
	var k: String = got["ore"]
	inv[k] = int(inv.get(k, 0)) + n
	gain_xp(3.0 + 3.0 * level)
	say("%s%s." % [String(ITEMS[k]["name"]), " ×%d" % n if n > 1 else ""])
	return {"k": k, "n": n, "gem": false}

func buy_pick() -> bool:
	var picks: Array = PLACES["mine"]["picks"]
	var at := int(mining["pick"]) + 1
	if at >= picks.size() or not spend(float(picks[at]["price"])):
		return false
	mining["pick"] = at
	say("The %s is yours! %s" % [String(picks[at]["name"]).to_lower(), picks[at]["desc"]])
	sound.emit("built")
	return true

func wing_of(k: String) -> String:
	return "fish" if FISHES.has(k) else String(CREATURES[k]["group"])

func wing_ids(wing: String) -> Array:
	return FISHES.keys() if wing == "fish" else CREATURES.keys().filter(func(k): return CREATURES[k]["group"] == wing)

func wild_name(k: String) -> String:
	return String(ITEMS[k]["name"]) if FISHES.has(k) else String(CREATURES[k]["name"])

func exhibits() -> int:
	return CREATURES.size() + FISHES.size()

## What you have on you that the museum hasn't.
func museum_wants() -> Array:
	return CREATURES.keys().filter(func(k): return not k in museum and int(satchel.get(k, 0)) > 0) + FISHES.keys().filter(func(k): return not k in museum and int(inv.get(k, 0)) > 0)

func donate(k: String) -> bool:
	if not k in museum_wants():
		return false
	if FISHES.has(k):
		inv[k] = int(inv[k]) - 1
	else:
		satchel[k] = int(satchel[k]) - 1
		if satchel[k] <= 0:
			satchel.erase(k)
	museum.append(k)
	var pay := float(WILD["thanks"])
	gain_xp(12)
	did.emit("donate", 1)
	var w := wing_of(k)
	var words := "%s is in the museum. Linden gives you %s." % [wild_name(k), money_text(pay)]
	for q in WILD["rewards"]:
		if museum.size() == int(q[0]):
			pay += float(q[1])
			words = "%d exhibits in the museum! The village thanks you with %s." % [museum.size(), money_text(float(q[1]))]
	if not w in wings_done and wing_ids(w).all(func(x): return x in museum):
		wings_done.append(w)
		pay += float(WILD["wing_pay"])
		var piece: String = WILD["wings"][w]["piece"]
		shed.append({"id": piece, "c": 0})
		gain_xp(80)
		words = "%s is complete! Linden sends you %s and %s for your garden. It's in the shed." % [WILD["wings"][w]["name"], money_text(float(WILD["wing_pay"])), an(String(furniture(piece)["name"]))]
		sound.emit("built")
	money += pay
	stats["earned"] = float(stats.get("earned", 0.0)) + pay
	say(words)
	world_changed.emit()
	return true

## How many of these you could sell and still have one for the museum.
func spares(k: String) -> int:
	return maxi(0, int(satchel.get(k, 0)) - (0 if k in museum else 1))

func sell_spares(k: String, rate: float = 1.0) -> void:
	var n := spares(k)
	if n <= 0:
		return
	satchel[k] = int(satchel[k]) - n
	if satchel[k] <= 0:
		satchel.erase(k)
	var pay := roundf(n * float(CREATURES[k]["price"]) * rate)
	money += pay
	stats["earned"] = float(stats.get("earned", 0.0)) + pay
	sound.emit("coin")
	world_changed.emit()

# ---------------- seasonal fair ----------------
func is_fair_day(d: int = -1) -> bool:
	if d < 0:
		d = day
	return not FAIRS.is_empty() and (d - 1) % 7 + 1 == int(FAIRS["day_of_season"])

func fair_open() -> bool:
	return is_fair_day() and time >= float(FAIRS["open"]) * 60.0 and time < float(FAIRS["close"]) * 60.0

func fair(d: int = -1) -> Dictionary:
	return FAIRS["fairs"][season(d)]

# ---------------- the neighbours' farms ----------------
func neighbour(key: String) -> Dictionary:
	for f in NEIGHBOURS["farms"]:
		if f["key"] == key:
			return f
	return {}

## Today's job there: some change with the seasons.
func help_job(key: String) -> Dictionary:
	var jobs: Array = neighbour(key)["job"]
	return jobs[season() % jobs.size()]

## How far you've got with it; starts afresh every day.
func help_state(key: String) -> Dictionary:
	if not help_log.has(key) or int(help_log[key]["day"]) != day:
		var done := []
		done.resize(int(neighbour(key)["count"]))
		done.fill(0)
		help_log[key] = {"day": day, "done": done, "won": false, "times": int(help_log.get(key, {}).get("times", 0))}
	return help_log[key]

func help_count(key: String) -> int:
	return help_state(key)["done"].count(1)

func help_do(key: String, i: int) -> bool:
	var st := help_state(key)
	if st["won"] or int(st["done"][i]) == 1:
		return false
	st["done"][i] = 1
	work(4)
	gain_xp(2)
	var f := neighbour(key)
	say("%s  %d of %d" % [help_job(key)["each"], help_count(key), int(f["count"])])
	if help_count(key) < int(f["count"]):
		return true
	st["won"] = true
	st["times"] = int(st["times"]) + 1
	var pay: float = roundf(float(f["pay"]) * (1.25 if has_skill("good_neighbour") else 1.0))
	money += pay
	stats["earned"] = float(stats["earned"]) + pay
	fun = minf(100, fun + 15)
	befriend(String(f["host"]), int(f["friend"]))
	gain_xp(12)
	var got := []
	for k in f["goods"]:
		inv[k] = int(inv.get(k, 0)) + int(f["goods"][k])
		got.append("%d %s" % [int(f["goods"][k]), String(ITEMS[k]["name"]).to_lower()])
	sound.emit("built")
	say("%s +%s and %s to take home." % [f["done"], money_text(pay), " and ".join(got)])
	if not f["outfit"] in keepsakes:
		keepsakes.append(f["outfit"])
		say("And a present: %s! Try it on at the mirror at home." % f["present"])
	return true

# ---------------- your horse (horse.gd) ----------------
func _load_horse(h: Variant) -> void:
	horse = {}
	if not h is Dictionary or not h.has("coat"):
		return
	horse = {
		"name": str(h.get("name", HORSE["names"][0])).left(16), "coat": clampi(int(h["coat"]), 0, HORSE["coats"].size() - 1),
		"cloth": clampi(int(h.get("cloth", 0)), 0, HORSE["cloths"].size() - 1), "mane": clampi(int(h.get("mane", 0)), 0, HORSE["manes"].size() - 1),
		"bond": clampi(int(h.get("bond", 0)), 0, 100), "brushed": int(h.get("brushed", 0)), "fed": int(h.get("fed", 0)), "petted": int(h.get("petted", 0)),
		"ridden": int(h.get("ridden", 0)), "won": int(h.get("won", 0)), "best": maxf(0.0, float(h.get("best", 0.0))),
	}

# ---------------- the farmhouse furniture ----------------
func furniture(id: String) -> Dictionary:
	for f in FURNITURE["pieces"] + GARDEN["pieces"]:
		if f["id"] == id:
			return f
	return {}

func _piece(v: Variant, out: bool, outdoors: bool = false) -> Dictionary:
	if not v is Dictionary:
		return {}
	var d := furniture(str(v.get("id", "")))
	if d.is_empty() or (d in GARDEN["pieces"]) != outdoors:
		return {}
	var it := {"id": d["id"], "c": clampi(int(v.get("c", 0)), 0, maxi(0, d["cols"].size() - 1))}
	if out:
		var lim := Vector2(97, 97) if outdoors else Vector2(5.6, 4.2)
		it.merge({"x": clampf(float(v.get("x", 0.0)), -lim.x, lim.x), "z": clampf(float(v.get("z", 0.0)), -lim.y, lim.y), "t": posmod(int(v.get("t", 0)), 8), "w": clampi(int(v.get("w", 0)), 0, 3)})
	return it

## The room as saved, or as it was when you moved in.
func _load_home(d: Dictionary) -> void:
	home = []
	attic = []
	enjoyed = {}
	var start := []
	for s in FURNITURE["start"]:
		var wall: bool = furniture(s[0])["kind"] == "wall"
		start.append({"id": s[0], "x": s[1], "z": s[2], "t": 0 if wall else s[3], "w": s[3] if wall else 0, "c": s[4]})
	for v in (d["home"] if d.get("home") is Array else start):
		var it := _piece(v, true)
		if not it.is_empty() and home.size() < int(FURNITURE["full"]):
			home.append(it)
	if d.get("attic") is Array:
		for v in d["attic"]:
			var it := _piece(v, false)
			if not it.is_empty():
				attic.append(it)
	if d.get("enjoyed") is Dictionary:
		for k in d["enjoyed"]:
			enjoyed[str(k)] = int(d["enjoyed"][k])
	# the bed, the mirror and the easel are always there
	for s in start:
		if furniture(s["id"]).get("keep", false) and not home.any(func(x): return x["id"] == s["id"]):
			home.append(_piece(s, true))

## The garden as saved. The bench and birdbath from before you could move things come along.
func _load_garden(d: Dictionary) -> void:
	garden = []
	shed = []
	if d.get("garden") is Array:
		for v in d["garden"]:
			var it := _piece(v, true, true)
			if not it.is_empty() and garden.size() < int(GARDEN["full"]):
				garden.append(it)
	else:
		for q in [["bench", "gbench", 9.0, -22.5], ["birdbath", "sbath", -7.0, -23.2]]:
			if decor.get(q[0], false):
				garden.append({"id": q[1], "c": 0, "x": q[2], "z": q[3], "t": 0, "w": 0})
	if d.get("shed") is Array:
		for v in d["shed"]:
			var it := _piece(v, false, true)
			if not it.is_empty():
				shed.append(it)

## How many more pieces are out than you moved in with.
func home_extra() -> int:
	return maxi(0, home.size() - FURNITURE["start"].size()) + (maxi(0, upstairs.size() - LOFT["start"].size()) if loft_done else 0)

## Orders a piece: it goes to the attic, ready to be carried down.
func buy_furniture(id: String) -> bool:
	var outdoors: bool = furniture(id) in GARDEN["pieces"]
	var put := shed if outdoors else attic
	if float(furniture(id)["price"]) <= 0.0:
		return false              # won, or came with the house: never for sale
	if put.size() >= 60:
		say("The %s is full to the rafters." % ("shed" if outdoors else "attic"))
		return false
	if not spend(float(furniture(id)["price"])):
		return false
	put.append({"id": id, "c": 0})
	gain_xp(6)
	world_changed.emit()
	return true

## Using a piece at home. It only lifts your spirits once a day.
func enjoy(id: String) -> void:
	var u: Dictionary = furniture(id)["use"]
	var mins := float(u.get("minutes", 0))
	if time + mins >= PASS_OUT:
		say("It's late. Time for bed.")
		return
	if int(enjoyed.get(id, 0)) == day:
		say(u["again"])
		return
	enjoyed[id] = day
	pass_time(mins)
	var bits: Array[String] = []
	if u.has("fun"):
		fun = minf(100, fun + float(u["fun"]))
		bits.append("Fun +%d" % int(u["fun"]))
	say("%s %s" % [u["say"], ", ".join(bits)])

## A coin down the well. Mostly you just feel lucky. Now and then something comes of it.
func wish() -> void:
	if int(enjoyed.get("well", 0)) == day:
		say("One wish a day. It says so on the bucket.")
		return
	if not spend(float(GARDEN["wish_price"])):
		return
	enjoyed["well"] = day
	fun = minf(100, fun + 10)
	var r := randf()
	if r < 0.12:
		money += 60.0
		say("Plop! The bucket comes up with an old purse in it: %s!  Fun +10" % money_text(60))
	elif r < 0.4:
		var crops := unlocked_crops()
		var k: String = crops[randi() % crops.size()]
		seeds[k] = int(seeds[k]) + 5
		say("Plop! There's a little packet in the bucket: 5 %s seeds.  Fun +10" % String(CROPS[k]["name"]).to_lower())
	elif r < 0.55:
		fun = minf(100, fun + 10)
		say("Plop! A warm breeze comes up from the well.  Fun +20")
	else:
		say("Plop! You're not telling anyone what you wished for.  Fun +10")
	gain_xp(3)

func buy_horse(coat: int, called: String) -> bool:
	if not horse.is_empty() or not spend(float(HORSE["price"])):
		return false
	_load_horse({"coat": coat, "name": called})
	gain_xp(40)
	fun = minf(100, fun + 15)
	say("Welcome home, %s!  Fun +15" % horse["name"])
	sound.emit("neigh")
	world_changed.emit()
	return true

## Full hearts, 0 to 5.
func horse_hearts() -> int:
	return int(horse.get("bond", 0)) / 20

func _bond(n: int) -> void:
	var was := horse_hearts()
	horse["bond"] = mini(100, int(horse["bond"]) + n)
	if horse_hearts() > was:
		say("%s and you: %s. Your horse is a little quicker now!" % [horse["name"], String(HORSE["ranks"][horse_hearts()]).to_lower()])
		sound.emit("friend")

## A good brush, once a day.
func brush_horse() -> void:
	if horse.is_empty() or int(horse["brushed"]) == day:
		return
	horse["brushed"] = day
	pass_time(10)
	fun = minf(100, fun + 10)
	gain_xp(5)
	say("%s's coat shines like a conker.  Fun +10" % horse["name"])
	sound.emit("snort")
	_bond(int(HORSE["brush_bond"]))
	world_changed.emit()

## Something nice from your storage, once a day.
func treat_horse(item: String) -> void:
	if horse.is_empty() or int(horse["fed"]) == day or int(inv.get(item, 0)) < 1 or not HORSE["treats"].has(item):
		return
	inv[item] -= 1
	horse["fed"] = day
	say("Crunch! %s nuzzles your pocket for more." % horse["name"])
	sound.emit("eat")
	_bond(int(HORSE["treats"][item]))

## True the first time each day, when it counts towards your bond.
func horse_once(what: String) -> bool:
	if horse.is_empty() or int(horse[what]) == day:
		return false
	horse[what] = day
	_bond(int(HORSE["pet_bond" if what == "petted" else "ride_bond"]))
	return true

## The end of a round over the jumps. Returns what to say.
func horse_round(secs: float, knocked: int) -> String:
	var c: Dictionary = HORSE["course"]
	var total := secs + knocked * float(c["fault"])
	var best := float(horse["best"])
	var record := best <= 0.0 or total < best
	if record:
		horse["best"] = snappedf(total, 0.1)
	var rosette := horse_rosette(total)
	var out := "%.1f seconds%s%s" % [total, (", with %d pole%s down" % [knocked, "" if knocked == 1 else "s"]) if knocked > 0 else ", a clear round", ". Your best yet!" if record else "."]
	if rosette != "":
		out += "  %s rosette!" % rosette
	fun = minf(100, fun + 12)
	if knocked == 0:
		stats["clear_rounds"] = int(stats.get("clear_rounds", 0)) + 1
		if int(horse["won"]) != day:
			horse["won"] = day
			money += float(c["pay"])
			gain_xp(20)
			out += "  +%s" % money_text(float(c["pay"]))
			_bond(int(HORSE["ride_bond"]))
	return out

func horse_rosette(secs: float) -> String:
	if secs <= 0.0:
		return ""
	return "Gold" if secs <= float(HORSE["course"]["gold"]) else ("Silver" if secs <= float(HORSE["course"]["silver"]) else "Bronze")

# ---------------- the village (town.gd, shop.gd) ----------------
func _load_town(d: Dictionary) -> void:
	_load_horse(d.get("horse"))
	_load_home(d)
	town_log = {}
	var t: Variant = d.get("town_log")
	if t is Dictionary and int(t.get("day", 0)) == day:
		var mine := town_today()
		for k in ["wish", "quiz", "song", "fire"]:
			mine[k] = bool(t.get(k, false))
		if t.get("ate") is Array:
			mine["ate"] = t["ate"].map(func(v): return str(v))
		if t.get("sold") is Dictionary:
			for k in TOWN["shops"]:
				if int(t["sold"].get(k, 0)) > 0:
					mine["sold"][k] = int(t["sold"][k])
	styles = []
	if d.get("styles") is Array:
		for s in d["styles"]:
			var bits := str(s).split("/")
			if bits.size() == 2 and TOWN["styles"].has(bits[0]) and not str(s) in styles and not style_def(bits[0], bits[1]).is_empty():
				styles.append(str(s))
	style = {"paper": "", "rug": "", "quilt": ""}
	if d.get("style") is Dictionary:
		for k in style:
			var id := str(d["style"].get(k, ""))
			if "%s/%s" % [k, id] in styles:
				style[k] = id
	_load_loft(d)

## What you've done in the village; starts afresh every day.
func town_today() -> Dictionary:
	if int(town_log.get("day", 0)) != day:
		town_log = {"day": day, "sold": {}, "ate": [], "wish": false, "quiz": false, "song": false, "fire": false}
	return town_log

## The one thing a shop would like from the farm today: {item, n, pay}.
func shop_want(key: String) -> Dictionary:
	var pool: Array = []
	for it in TOWN["shops"][key]["buys"]:
		if CROPS.has(it) and not (crop_unlocked(it) and in_season(it)):
			continue
		if FORAGE.has(it) and not (season() in FORAGE[it]):
			continue
		pool.append(it)
	if pool.is_empty():
		pool = TOWN["shops"][key]["buys"]
	var item: String = pool[absi(hash("%s%d" % [key, day])) % pool.size()]
	var pay := price(item) * float(TOWN["want_pay"])
	return {"item": item, "n": clampi(roundi(float(TOWN["want_worth"]) / float(ITEMS[item]["price"])), 2, 20), "pay": pay}

func shop_left(key: String) -> int:
	return maxi(0, int(shop_want(key)["n"]) - int(town_today()["sold"].get(key, 0)))

func shop_sell(key: String) -> int:
	var w := shop_want(key)
	var item: String = w["item"]
	var n := mini(shop_left(key), int(inv[item]))
	if n <= 0:
		return 0
	var v := roundf(float(w["pay"]) * n)
	inv[item] = int(inv[item]) - n
	money += v
	stats["earned"] = float(stats["earned"]) + v
	gain_xp(v / 25.0)
	did.emit("sell", 1)
	town_today()["sold"][key] = int(town_today()["sold"].get(key, 0)) + n
	var who: String = TOWN["shops"][key]["host"]
	say("%s takes %d %s for %s" % [first_name(who), n, String(ITEMS[item]["name"]).to_lower(), money_text(v)])
	if shop_left(key) == 0:
		stats["wants"] = int(stats.get("wants", 0)) + 1
		befriend(who, int(TOWN["want_friend"]))
		say("That's everything they needed! Friendship +%d" % int(TOWN["want_friend"]))
	sound.emit("coin")
	return n

func treat_price(t: Dictionary) -> float:
	return 0.0 if t.get("first_free", false) and not stats.get("cider", false) else float(t["price"])

func had_treat(t: Dictionary) -> bool:
	return t["name"] in town_today()["ate"]

## Something to eat or drink there and then. Each is sold once a day.
func buy_treat(t: Dictionary) -> bool:
	if had_treat(t):
		return false
	if not spend(treat_price(t)):
		return false
	if t.get("first_free", false):
		stats["cider"] = true
	town_today()["ate"].append(t["name"])
	pass_time(float(t["minutes"]))
	fun = minf(100, fun + float(t["fun"]))
	did.emit("eat", 1)
	say("%s. %s" % [t["name"], treat_text(t)])
	sound.emit("eat")
	return true

func treat_text(t: Dictionary) -> String:
	return "Fun +%d" % int(t["fun"])

func soup() -> Dictionary:
	var s: Dictionary = TOWN["soup"].duplicate()
	s["desc"] = String(s["kinds"][season()]) + ", in a bowl you could swim in."
	return s

## A dollar in the fountain, once a day.
func make_wish() -> bool:
	if town_today()["wish"] or not spend(1):
		return false
	town_today()["wish"] = true
	var all: Array = TOWN["wishes"]
	var w: Dictionary = all[absi(hash("wish%d" % day)) % all.size()]
	fun = minf(100, fun + float(w["fun"]))
	money += float(w.get("money", 0))
	if w.has("seeds"):
		var k := _gift_crop("strawberry")
		seeds[k] = int(seeds.get(k, 0)) + int(w["seeds"])
		say("%s %d %s seeds!" % [w["text"], int(w["seeds"]), String(CROPS[k]["name"]).to_lower()])
	else:
		say("%s  Fun +%d%s" % [w["text"], int(w["fun"]), ", %s" % money_text(float(w["money"])) if w.has("money") else ""])
	return true

## Today's question, with its answers in today's order.
func quiz() -> Dictionary:
	var all: Array = TOWN["quiz"]
	var q: Dictionary = all[(day * 5 + 3) % all.size()]
	var mixed: Array = q["answers"].duplicate()
	var r := RandomNumberGenerator.new()
	r.seed = day * 104729
	for i in range(mixed.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var keep: Variant = mixed[i]
		mixed[i] = mixed[j]
		mixed[j] = keep
	return {"ask": q["ask"], "answers": mixed, "right": q["answers"][0], "say": q["say"]}

func answer_quiz(a: String) -> bool:
	if town_today()["quiz"]:
		return false
	town_today()["quiz"] = true
	var q := quiz()
	var good: bool = a == q["right"]
	pass_time(5)
	fun = minf(100, fun + (10 if good else int(TOWN["quiz_wrong"])))
	if good:
		money += float(TOWN["quiz_pay"])
		befriend("school", 2)
		gain_xp(5)
		sound.emit("friend")
		say("Quite right! The prize is %s, and friendship +2." % money_text(float(TOWN["quiz_pay"])))
	else:
		sound.emit("nope")
		say("Not quite, but a good try. Fun +%d" % int(TOWN["quiz_wrong"]))
	return good

func song_time() -> bool:
	return time >= float(TOWN["song"]["from"]) * 60.0 and time < float(TOWN["song"]["to"]) * 60.0

## Joining in the evening's singing. with: whoever is there.
func sing_along(with: Array) -> bool:
	if town_today()["song"] or not song_time():
		return false
	town_today()["song"] = true
	var s: Dictionary = TOWN["song"]
	pass_time(float(s["minutes"]))
	fun = minf(100, fun + float(s["fun"]))
	for id in with:
		befriend(id, int(s["friend"]))
	stats["songs"] = int(stats.get("songs", 0)) + 1
	say("What a chorus! Fun +%d, and friendship +%d with everyone here." % [int(s["fun"]), int(s["friend"])])
	return true

func warm_up() -> void:
	if town_today()["fire"]:
		say("You're warm right through already.")
		return
	town_today()["fire"] = true
	pass_time(float(TOWN["fire"]["minutes"]))
	fun = minf(100, fun + float(TOWN["fire"]["fun"]))
	say("Toasty. Fun +%d" % int(TOWN["fire"]["fun"]))

func style_def(kind: String, id: String) -> Dictionary:
	for s in TOWN["styles"][kind]:
		if s["id"] == id:
			return s
	return {}

## What's up at home now ("" is what came with the house).
func style_now(kind: String) -> Dictionary:
	var s := style_def(kind, String(style.get(kind, "")))
	return s if not s.is_empty() else TOWN["styles"][kind][0]

func owns_style(kind: String, id: String) -> bool:
	return id == TOWN["styles"][kind][0]["id"] or "%s/%s" % [kind, id] in styles

## Buys it if need be, and puts it up.
func use_style(kind: String, id: String) -> bool:
	var s := style_def(kind, id)
	if s.is_empty():
		return false
	if not owns_style(kind, id):
		if not spend(float(s["price"])):
			return false
		styles.append("%s/%s" % [kind, id])
		fun = minf(100, fun + 8)
		sound.emit("coin")
		say("%s: it'll be up by the time you're home. Fun +8" % s["name"])
	else:
		say("%s it is." % s["name"])
	style[kind] = "" if id == TOWN["styles"][kind][0]["id"] else id
	world_changed.emit()
	return true

# ---------------- neighbours who drop in (visits.gd) ----------------
func visitor() -> String:
	return String(visit["id"]) if int(visit.get("day", 0)) == day else ""

func first_name(id: String) -> String:
	var n := String(CUSTOMERS[id]["name"]).trim_prefix("Chef ")
	return n if n.begins_with("Mr. ") else n.get_slice(" ", 0)

func visit_place() -> Dictionary:
	return VISITS["places"][visit["wish"]]

## The places on the farm they'd like to see that you have.
func visit_wishes(id: String) -> Array:
	return VISITS["people"][id]["wishes"].filter(func(w):
		var need := String(VISITS["places"][w]["needs"])
		if need in ["chickens", "cows", "sheep", "pigs"]:
			return int(get(need)) > 0
		return need == "" or built.get(need, false))

## Nobody calls on a fair or festival day: they're all at the market.
func can_invite(id: String) -> bool:
	return invited == "" and friend_level(id) >= 2 and VISITS["people"].has(id) and not is_event_day(day + 1) and not is_fest_day(day + 1) and not is_fair_day(day + 1) and birthday(day + 1) == ""

func invite(id: String) -> String:
	if not can_invite(id):
		return ""
	invited = id
	say("%s will come round tomorrow." % first_name(id))
	return "Tomorrow? I'd be delighted!"

func _new_day_visit(rep: Array) -> void:
	if not visit.is_empty() and not visit["met"]:
		var w := String(visit["id"])
		var p: Dictionary = VISITS["people"][w]
		post_letter("missed", {"from": w, "title": "Sorry I missed you", "body": p["missed"], "gift": p["gifts"][int(visit["day"]) % p["gifts"].size()]})
		rep.append("%s called yesterday while you were out, and left something in the mailbox." % first_name(w))
	visit = {}
	var who := invited
	invited = ""
	if is_event_day() or is_fest_day() or is_fair_day() or birthday() != "":
		return
	if who == "":
		if day < next_visit or tour.get("on", false):
			return
		if int(stats.get("visits", 0)) == 0:
			who = "bakery"
		else:
			# the better they know you, the more often they come, but nobody twice running
			var ids: Array = VISITS["people"].keys().filter(func(i): return i != stats.get("last_visitor", ""))
			var sum := 0
			for id in ids:
				sum += 40 + int(vfriend.get(id, 0))
			var r := randi() % sum
			for id in ids:
				r -= 40 + int(vfriend.get(id, 0))
				if r < 0:
					who = id
					break
	stats["last_visitor"] = who
	var hrs: Array = VISITS["come"]
	var at: float = roundf(randf_range(float(hrs[0]), float(hrs[1])) * 4.0) * 15.0
	visit = {"day": day, "id": who, "at": at, "until": at + float(VISITS["stay"]), "wish": visit_wishes(who).pick_random(), "met": false, "shown": false, "tea": false, "gone": false}
	next_visit = day + randi_range(int(VISITS["every"][0]), int(VISITS["every"][1]))
	rep.append("%s is dropping in today, around %s." % [CUSTOMERS[who]["name"], clock_text(at)])

## You open the gate to them: there's something in the basket for you.
func visit_greet() -> String:
	var p: Dictionary = VISITS["people"][visit["id"]]
	if not visit["met"]:
		visit["met"] = true
		visit["until"] = maxf(float(visit["until"]), time + 150.0)
		stats["visits"] = int(stats.get("visits", 0)) + 1
		var got := _take_gift(p["gifts"][int(visit["day"]) % p["gifts"].size()])
		sound.emit("friend")
		say("%s brought you a present: %s." % [first_name(visit["id"]), got])
	return String(p["hello"])

func visit_shown() -> void:
	if visit["shown"]:
		return
	visit["shown"] = true
	visit["until"] = maxf(float(visit["until"]), time + 90.0)
	befriend(visit["id"], int(VISITS["friend_shown"]))
	fun = minf(100, fun + float(VISITS["fun_shown"]))
	gain_xp(12)
	say("%s loved %s.  Fun +%d, friendship +%d" % [first_name(visit["id"]), visit_place()["what"], int(VISITS["fun_shown"]), int(VISITS["friend_shown"])])

func visit_tea() -> bool:
	if visit["tea"]:
		return false
	visit["tea"] = true
	var t: Dictionary = VISITS["tea"]
	pass_time(float(t["minutes"]))
	fun = minf(100, fun + float(t["fun"]))
	befriend(visit["id"], int(VISITS["friend_tea"]))
	stats["teas"] = int(stats.get("teas", 0)) + 1
	gain_xp(8)
	return true

# ---------------- each season's own celebration ----------------
## Halfway through every season: an egg hunt, fireworks, pumpkins or snowmen
## (data/festivals.json has the words, festive.gd builds the things).
func is_event_day(d: int = -1) -> bool:
	if d < 0:
		d = day
	return FAIRS.get("events", []).size() == 4 and (d - 1) % 7 + 1 == int(FAIRS.get("event_day", 0))

func event(d: int = -1) -> Dictionary:
	return FAIRS["events"][season(d)]

func event_open() -> bool:
	return is_event_day() and time >= float(event()["open"]) * 60.0 and time < float(event()["close"]) * 60.0

## Is this one ("eggs", "fireworks", "pumpkins" or "snow") going on now?
func event_on(key: String) -> bool:
	return event_open() and event()["key"] == key

## Today's progress; starts afresh on every event day.
func event_state() -> Dictionary:
	if int(event_log.get("day", 0)) != day:
		var done := []
		done.resize(int(event()["count"]))
		done.fill(0)
		event_log = {"day": day, "done": done, "treats": [], "gift": false, "won": false}
	return event_log

## A snowman takes three snowballs; everything else is done in one go.
func event_steps() -> int:
	return 3 if event()["key"] == "snow" else 1

func event_count() -> int:
	return event_state()["done"].filter(func(v): return int(v) >= event_steps()).size()

## Which of the hiding places are used this year.
func egg_places() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = day * 7919
	var all := range(event()["hints"].size())
	while all.size() > int(event()["count"]):
		all.remove_at(r.randi() % all.size())
	return all

## Does number i of today's things. v: how it was done (the face on a pumpkin).
func event_do(i: int, v: int = 1) -> bool:
	if not event_open():
		return false
	var st := event_state()
	var e := event()
	if i < 0 or i >= st["done"].size() or int(st["done"][i]) >= event_steps():
		return false
	if e["key"] == "snow":
		v = int(st["done"][i]) + 1
		pass_time(5)
	st["done"][i] = v
	fun = minf(100, fun + 3)
	gain_xp(3)
	var n := event_count()
	var of := "%d of %d" % [n, int(e["count"])]
	match e["key"]:
		"eggs":
			sound.emit("pickup")
			say("You found a painted egg! Inside: %s.  %s" % [_egg_treat(), of])
		"fireworks":
			say("Fssss... stand back!  %s lit" % of)
		"pumpkins":
			sound.emit("carve")
			say("What a face!  %s carved" % of)
		"snow":
			sound.emit("roll")
			say(["A good big snowball to start with.", "A round tummy goes on top.", "And a head! This one looks pleased to meet you.  %s" % of][v - 1])
	if n >= int(e["count"]) and not st["won"]:
		st["won"] = true
		money += float(e["prize"])
		stats["earned"] = float(stats["earned"]) + float(e["prize"])
		fun = minf(100, fun + 15)
		gain_xp(40)
		sound.emit("built")
		if e["hat"] in keepsakes:
			say("%s +%s" % [e["done"], money_text(float(e["prize"]))])
		else:
			keepsakes.append(e["hat"])
			say("%s +%s and a keepsake: %s! Try them on at the mirror at home." % [e["done"], money_text(float(e["prize"])), String(e["keepsake"]).to_lower()] if e["hat"] in ["bunny", "muffs"] else "%s +%s and a keepsake: a %s! Try it on at the mirror at home." % [e["done"], money_text(float(e["prize"])), String(e["keepsake"]).to_lower()])
	return true

## Something small to find: coins, or seeds that will grow now.
func _egg_treat() -> String:
	var ks := unlocked_crops().filter(func(c): return in_season(c))
	if randf() < 0.5 and not ks.is_empty():
		var k: String = ks.pick_random()
		seeds[k] = int(seeds.get(k, 0)) + 3
		return "3 %s seeds" % k
	var c := 5.0 * (1 + randi() % 4)
	money += c
	return money_text(c)

## Trick or treat: one sweet from everybody on Pumpkin Night.
func treat(id: String) -> void:
	if not event_on("pumpkins") or id in event_state()["treats"]:
		return
	event_state()["treats"].append(id)
	fun = minf(100, fun + 5)
	befriend(id, 1)
	sound.emit("pickup")
	say("Trick or treat! %s gives you %s. Fun +5" % [CUSTOMERS[id]["name"], ["a toffee apple", "a sugar mouse", "a twist of fudge", "a gingerbread bat", "a bag of humbugs"][event_state()["treats"].size() % 5]])

## The present with your name on it, or a rug on the bank: once each event.
func event_gift() -> bool:
	if not event_open() or event_state()["gift"]:
		return false
	event_state()["gift"] = true
	if event()["key"] == "snow":
		money += 100.0
		ferts["basic"] = int(ferts.get("basic", 0)) + 5
		fun = minf(100, fun + 15)
		sound.emit("bells")
		say("To our farmer, with love from the whole valley: %s, 5 bags of fertilizer and a card everyone signed. Fun +15" % money_text(100.0))
	else:
		fun = minf(100, fun + 20)
		say("You lie back on the rug and watch the sky. Fun +20")
	return true

## Every kind of good in storage goes into the basket, one of each.
func fair_basket() -> Array:
	var out := []
	for k in ITEMS:
		if int(inv.get(k, 0)) > 0 and not (k in FISH and out.filter(func(o): return o in FISH).size() >= 6):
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
	sound.emit("built")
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
	return str(c.get("name", TOWN["museum"]["who"] if l["from"] == TOWN["museum"]["host"] else l["from"]))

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
	sound.emit("paper" if l["read"] else "letter")
	l["read"] = true
	if l["taken"]:
		return
	l["taken"] = true
	var gt := _take_gift(l["gift"])
	if gt != "":
		say("Tucked inside the letter: %s." % gt)

## Money, seeds or goods for you. Returns what it was, in words.
func _take_gift(g: Dictionary) -> String:
	var gt := gift_text(g)
	if g.has("money"):
		money += float(g["money"])
	elif g.has("seeds"):
		var k := _gift_crop(str(g["seeds"]))
		seeds[k] = int(seeds.get(k, 0)) + int(g.get("n", 1))
	elif g.has("item") and ITEMS.has(str(g["item"])):
		inv[str(g["item"])] = int(inv.get(str(g["item"]), 0)) + int(g.get("n", 1))
	return gt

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
	# a new farm's first morning has no post, so its first festival is announced the day before
	var near: int = 1 if day == 2 and is_fest_day(3) else 2
	if is_fest_day(day + near):
		var vl: Dictionary = FEST["letter"].duplicate()
		for k in ["title", "body"]:
			vl[k] = String(vl[k]).replace("{fest}", fest(day + near)["name"]).replace("{line}", fest(day + near)["line"])
			if near == 1:
				vl[k] = String(vl[k]).replace("The day after tomorrow", "Tomorrow")
		post_letter("fest%d" % (day + near), vl)
	if is_fest_day():
		rep.append("Today is the %s in the village square, %s to %s. Take the signpost down the lane!" % [fest()["name"], clock_text(float(FEST["open"]) * 60.0), clock_text(float(FEST["close"]) * 60.0)])
	if is_event_day(day + 2):
		post_letter("event%d" % (day + 2), event(day + 2)["letter"])
	if is_event_day():
		rep.append("Today is the %s! It starts at %s." % [event()["name"], clock_text(float(event()["open"]) * 60.0)] if event()["key"] == "eggs" else "Today is %s! It starts at %s." % [event()["name"], clock_text(float(event()["open"]) * 60.0)])
	_new_day_birthday(rep)
	if day >= 3 and not ("neighbours" in mail_sent) and NEIGHBOURS.has("letter"):
		mail_sent.append("neighbours")
		post_letter("neighbours", NEIGHBOURS["letter"])
	if day >= 2 and not ("village" in mail_sent) and TOWN.has("letter"):
		mail_sent.append("village")
		post_letter("village", TOWN["letter"])
	if day >= 4 and not ("horse" in mail_sent) and horse.is_empty() and HORSE.has("letter"):
		mail_sent.append("horse")
		post_letter("horse", HORSE["letter"])
	if day >= 3 and not ("museum" in mail_sent):
		mail_sent.append("museum")
		post_letter("museum", TOWN["museum"]["letter"])
	for q in [["cove", 4], ["mine", 5]]:
		if day >= int(q[1]) and not (q[0] in mail_sent):
			mail_sent.append(q[0])
			post_letter(q[0], PLACES[q[0]]["letter"])
			break       # one at a time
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

# ---------------- the room upstairs (loft.gd) ----------------
var LOFT := {}
var loft_done := false          # you've done it up
var loft_paper := ""            # its wallpaper ("" is the one it comes with)
var upstairs: Array = []        # the furniture up there, like home
var sky: Array = []             # the star pictures you know
var sky_day := 0                # the last night you found one

func _load_loft(d: Dictionary) -> void:
	var l: Dictionary = d["loft"] if d.get("loft") is Dictionary else {}
	loft_done = bool(l.get("done", false))
	loft_paper = str(l.get("paper", ""))
	if loft_paper != "" and not owns_style("paper", loft_paper):
		loft_paper = ""
	upstairs = []
	sky = []
	sky_day = int(l.get("night", 0))
	if loft_done and l.get("out") is Array:
		for v in l["out"]:
			var it := _piece(v, true)
			if not it.is_empty() and not furniture(it["id"]).get("keep", false) and upstairs.size() < int(LOFT["full"]):
				upstairs.append(it)
	if l.get("sky") is Array:
		for p in LOFT["stars"]:
			if p["id"] in l["sky"]:
				sky.append(p["id"])

func can_do_loft() -> bool:
	return not loft_done and money >= float(LOFT["price"]) and wood >= int(LOFT["wood"])

func do_loft() -> bool:
	if not can_do_loft() or not spend(float(LOFT["price"])):
		return false
	wood -= int(LOFT["wood"])
	loft_done = true
	upstairs = []
	for s in LOFT["start"]:
		upstairs.append({"id": s[0], "c": int(s[4]), "x": float(s[1]), "z": float(s[2]), "t": int(s[3]), "w": 0})
	stats["built"] = int(stats.get("built", 0)) + 1
	fun = minf(100.0, fun + 20.0)
	gain_xp(25)
	say("What a room! A bed under the stars, and it's all yours. Fun +20")
	sound.emit("level")
	world_changed.emit()
	return true

## The paper up there now, and the next one you own.
func loft_style() -> Dictionary:
	var s := style_def("paper", loft_paper) if loft_paper != "" else {}
	return s if not s.is_empty() else LOFT["paper"]

func next_loft_paper() -> void:
	var mine := [""]
	for s in TOWN["styles"]["paper"]:
		if owns_style("paper", s["id"]):
			mine.append(s["id"])
	loft_paper = mine[(mine.find(loft_paper) + 1) % mine.size()]
	world_changed.emit()

## Why you can't look at the stars just now ("" when you can).
func sky_trouble() -> String:
	if time < float(LOFT["telescope"]["from"]) * 60.0:
		return "It's still light out. The stars come out after %s." % clock_text(float(LOFT["telescope"]["from"]) * 60.0)
	if weather in ["rain", "snow"]:
		return "Nothing but clouds up there tonight. Try another night."
	return ""

## Tonight's star picture: one of this season's that you don't know yet, or {}.
func sky_tonight() -> Dictionary:
	if sky_day == day:
		return {}
	for p in LOFT["stars"]:
		if int(p["season"]) == season() and not p["id"] in sky:
			return p
	return {}

## You name what you see. A wrong guess costs nothing: look again.
func sky_guess(p: Dictionary, word: String) -> bool:
	if p.is_empty() or p["id"] in sky:
		return false
	if word != p["name"]:
		say("Hmm, no. Tilt your head and look again.")
		sound.emit("nope")
		return false
	sky.append(p["id"])
	sky_day = day
	var t: Dictionary = LOFT["telescope"]
	pass_time(float(t["minutes"]))
	fun = minf(100.0, fun + float(t["fun"]))
	gain_xp(12)
	sound.emit("level")
	say("%s! You write it in your star book. Fun +%d" % [p["name"], int(t["fun"])])
	for z in LOFT["prizes"]:
		if int(z["n"]) == sky.size():
			money += float(z["money"])
			if z.has("piece"):
				attic.append({"id": z["piece"], "c": 0})
			say(z["say"])
	world_changed.emit()
	return true

## Nothing new tonight, but it's still a lovely sky.
func sky_gaze() -> void:
	if int(enjoyed.get("telescope", 0)) == day or sky_day == day:
		say("Still twinkling.")
		return
	enjoyed["telescope"] = day
	pass_time(float(LOFT["telescope"]["minutes"]))
	fun = minf(100.0, fun + float(LOFT["telescope"]["known"]))
	say("You say hello to all your favourites. Fun +%d" % int(LOFT["telescope"]["known"]))

# ---------------- the greenhouse: fruit all year round ----------------
var GLASS := {}
var pots: Array = []            # ten big pots: {} or {"k": plant, "g": nights grown, "ready": fruit on it}
var glass_extras: Array = []    # the comforts you've added
var picked := {}                # how much of each greenhouse fruit you've ever picked

func _load_glass(d: Dictionary) -> void:
	pots = []
	glass_extras = []
	picked = {}
	var had: Array = d["pots"] if d.get("pots") is Array else []
	for i in range(int(GLASS["pots"])):
		var p: Variant = had[i] if i < had.size() else {}
		if p is Dictionary and GLASS["plants"].has(str(p.get("k", ""))):
			pots.append({"k": str(p["k"]), "g": maxi(0, int(p.get("g", 0))), "ready": bool(p.get("ready", false))})
		else:
			pots.append({})
	for x in GLASS["extras"]:
		if d.get("glass_extras") is Array and x["id"] in d["glass_extras"]:
			glass_extras.append(x["id"])
	if d.get("picked") is Dictionary:
		for k in d["picked"]:
			if GLASS["plants"].has(k):
				picked[k] = int(d["picked"][k])

func glass_has(id: String) -> bool:
	return built.get("greenhouse", false) and id in glass_extras

func glass_extra(id: String) -> Dictionary:
	for x in GLASS["extras"]:
		if x["id"] == id:
			return x
	return {}

func empty_pot() -> int:
	for i in range(pots.size()):
		if pots[i].is_empty():
			return i
	return -1

## Nights until pot i has fruit to pick (0 = now).
func pot_wait(i: int) -> int:
	var p: Dictionary = pots[i]
	if p.is_empty() or p["ready"]:
		return 0
	var d: Dictionary = GLASS["plants"][p["k"]]
	return maxi(1, int(d["first"]) - (1 if glass_has("warm") else 0) - int(p["g"]))

func pot_fruit(k: String) -> int:
	return int(GLASS["plants"][k]["n"]) + (1 if glass_has("wings") else 0)

## Plants a sapling in pot i, or in the first empty pot.
func plant_pot(k: String, i: int = -1) -> bool:
	if i < 0 or i >= pots.size() or not pots[i].is_empty():
		i = empty_pot()
	if i < 0:
		say("All ten pots are full. Dig one up to make room.")
		return false
	if not spend(float(GLASS["plants"][k]["price"])):
		return false
	pots[i] = {"k": k, "g": 0, "ready": false}
	gain_xp(8)
	sound.emit("seeds")
	say("%s planted. First fruit in %d nights." % [GLASS["plants"][k]["name"], pot_wait(i)])
	world_changed.emit()
	return true

func pick_pot(i: int) -> bool:
	if i < 0 or i >= pots.size() or pots[i].is_empty() or not pots[i]["ready"]:
		return false
	var k: String = pots[i]["k"]
	var d: Dictionary = GLASS["plants"][k]
	var n := pot_fruit(k)
	inv[k] = int(inv[k]) + n
	picked[k] = int(picked.get(k, 0)) + n
	pots[i]["ready"] = false
	pots[i]["g"] = int(d["first"]) - int(d["every"])
	gain_xp(6)
	fun = minf(100, fun + 2)
	sound.emit("harvest")
	say("+%d %s" % [n, String(ITEMS[k]["name"]).to_lower()])
	if not new_recipes().is_empty():
		say("A new recipe for your cookbook!")
	world_changed.emit()
	return true

func dig_pot(i: int) -> void:
	if i < 0 or i >= pots.size() or pots[i].is_empty():
		return
	pick_pot(i)
	var d: Dictionary = GLASS["plants"][pots[i]["k"]]
	var back := float(d["price"]) * float(GLASS["refund"])
	money += back
	pots[i] = {}
	sound.emit("coin")
	say("Rosa found the %s a good home. +%s" % [String(d["name"]).to_lower(), money_text(back)])
	world_changed.emit()

func buy_glass_extra(id: String) -> bool:
	if id in glass_extras or not spend(float(glass_extra(id)["price"])):
		return false
	glass_extras.append(id)
	gain_xp(20)
	sound.emit("built")
	say("%s: all set up in the greenhouse!" % glass_extra(id)["name"])
	_mist()
	world_changed.emit()
	return true

func _mist() -> void:
	if glass_has("mist"):
		for c in cells["G"]:
			if int(c["s"]) == 2:
				c["w"] = true

func _new_day_glass(rep: Array) -> void:
	if not built.get("greenhouse", false):
		return
	_mist()
	var ripe := 0
	for i in range(pots.size()):
		var p: Dictionary = pots[i]
		if p.is_empty() or p["ready"]:
			ripe += int(not p.is_empty())
			continue
		p["g"] = int(p["g"]) + 1
		if int(p["g"]) >= int(GLASS["plants"][p["k"]]["first"]) - (1 if glass_has("warm") else 0):
			p["ready"] = true
			ripe += 1
	if ripe > 0:
		rep.append("There's fruit to pick in the greenhouse, in %d of your pots." % ripe if ripe > 1 else "There's fruit to pick in the greenhouse.")

# ---------------- the village festival ----------------
var FEST := {}
var tickets := 0                # won at the games, for the prize stall
var fest_log := {}              # today's: {"day", "lantern", "danced"}
var fest_best := {}             # the most tickets you've won in one go at each game

func is_fest_day(d: int = -1) -> bool:
	if d < 0:
		d = day
	return (d - 1) % 7 + 1 == int(FEST["day"])

func fest(d: int = -1) -> Dictionary:
	return FEST["seasons"][season(d)]

## On your own birthday the party comes first.
func fest_open() -> bool:
	return is_fest_day() and time >= float(FEST["open"]) * 60.0 and time < float(FEST["close"]) * 60.0 and not party_on()

func fest_today() -> Dictionary:
	if int(fest_log.get("day", 0)) != day:
		fest_log = {"day": day, "lantern": false, "danced": false}
	return fest_log

func _load_fest(d: Dictionary) -> void:
	tickets = maxi(0, int(d.get("tickets", 0)))
	fest_best = {}
	fest_log = {}
	if d.get("fest_best") is Dictionary:
		for k in d["fest_best"]:
			if FEST["games"].has(k):
				fest_best[k] = int(d["fest_best"][k])
	if d.get("fest_log") is Dictionary and int(d["fest_log"].get("day", 0)) == day:
		fest_log = {"day": day, "lantern": bool(d["fest_log"].get("lantern", false)), "danced": bool(d["fest_log"].get("danced", false))}

## Pays for a go at a game.
func fest_pay(game: String) -> bool:
	var cost := float(FEST["games"][game]["price"])
	return fest_open() and (cost <= 0.0 or spend(cost))

## The go is over: tickets, a bit of fun and a few minutes gone.
func fest_won(game: String, n: int) -> void:
	tickets += n
	stats["tickets"] = int(stats.get("tickets", 0)) + n
	var best := n > int(fest_best.get(game, 0))
	if best:
		fest_best[game] = n
	pass_time(float(FEST["minutes"]))
	var f := 4 + mini(n, 8)
	if game == "dance":
		f += 0 if fest_today()["danced"] else 10
		fest_today()["danced"] = true
	fun = minf(100, fun + f)
	gain_xp(4 + n)
	sound.emit("bells" if n >= 6 else ("coin" if n > 0 else "pickup"))
	say("%s  Fun +%d" % ["No tickets this time. Another go?" if n == 0 else ("%d ticket%s%s" % [n, "" if n == 1 else "s", ", your best yet!" if best and n > 1 else "!"]), f])

func prize_name(p: Dictionary) -> String:
	return String(furniture(p["id"])["name"]) if p.get("piece", false) else String(p["name"])

func buy_prize(p: Dictionary) -> bool:
	if tickets < int(p["tickets"]):
		return false
	var got := ""
	match String(p["id"]):
		"seeds":
			var ks := unlocked_crops().filter(func(c): return in_season(c))
			var k: String = ks.pick_random() if not ks.is_empty() else "wheat"
			seeds[k] = int(seeds.get(k, 0)) + 15
			got = "15 %s seeds!" % String(CROPS[k]["name"]).to_lower()
		"hamper":
			for q in [["honey", 1], ["strawberry", 6], ["lemon", 3], ["egg", 12]]:
				inv[q[0]] = int(inv[q[0]]) + int(q[1])
			got = "A hamper for your storage: honey, strawberries, lemons and a dozen eggs."
		_:
			var out: bool = furniture(p["id"]) in GARDEN["pieces"]
			var put := shed if out else attic
			if put.size() >= 60:
				say("The %s is full to the rafters." % ("shed" if out else "attic"))
				return false
			put.append({"id": p["id"], "c": 0})
			got = "%s! It's waiting in the %s." % [prize_name(p), "garden shed: press %s to set it out" % k("G") if out else "attic at home"]
	tickets -= int(p["tickets"])
	sound.emit("built")
	say(got)
	world_changed.emit()
	return true

## Up it goes, with a wish inside: once a festival.
func send_lantern() -> bool:
	if not fest_open() or time < float(FEST["lanterns"]) * 60.0 or fest_today()["lantern"]:
		return false
	fest_today()["lantern"] = true
	fun = minf(100, fun + float(FEST["lantern_fun"]))
	gain_xp(10)
	say("You let go, and up it floats to join the others. Fun +%d" % int(FEST["lantern_fun"]))
	return true
