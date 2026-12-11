extends SceneTree
## Economy simulator: plays the farm many times with different strategies and prints the results.
## Every number comes from the data/*.json files, so edit a price there and run this again.
##
## Run from the project folder:
##   godot --headless --path . --script res://tools/economy_sim.gd
## Options (after a "--"):  --runs=300  --days=28  --seed=1
##   e.g. godot --headless --path . --script res://tools/economy_sim.gd -- --runs=500 --days=56
##
## What it models (mirrors scripts/g.gd): 7-day seasons, crops grow 1 day per night when
## watered plus fertilizer boost, winter frost kills crops, daily random market prices
## (+-14% walk, 80-125%), XP from sales and harvests, Seeds & Soil skills unlocked in order,
## animals fed with bought feed (sheep graze free outside winter).
## Not modelled: energy/time limits, fuel, Rosa's orders, fishing, cooking, mood price bonus.

var G: Node
var runs := 300
var days := 28
var seed_v := 1
var rng := RandomNumberGenerator.new()

func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
		elif a.begins_with("--days="):
			days = int(a.substr(7))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
	G = load("res://scripts/g.gd").new()
	if not G.data_errors.is_empty():
		print("Data problems:\n  " + "\n  ".join(G.data_errors))
		if G.data_fatal:
			G.free()
			quit(1)
			return
	rng.seed = seed_v
	_crop_table()
	_animal_table()
	_strategies()
	G.free()
	quit()

# ------------------------------------------------------------------ helpers
func _season(d: int) -> int:
	return int((d - 1) / 7) % 4

func _nights(crop: String, fert: String) -> int:
	var grow := 1.0 + (float(G.FERTS[fert]["grow"]) if fert != "" else 0.0)
	return int(ceil(float(G.CROPS[crop]["days"]) / grow))

func _harvest_n(crop: String, fert: String) -> int:
	return int(G.CROPS[crop]["yield"]) + (int(G.FERTS[fert]["bonus"]) if fert != "" else 0)

## Profit per plot per day of growing, at the list price.
func _profit_day(crop: String, fert: String) -> float:
	var cost := float(G.CROPS[crop]["seed"]) + (float(G.FERTS[fert]["price"]) if fert != "" else 0.0)
	var value := _harvest_n(crop, fert) * float(G.ITEMS[crop]["price"])
	return (value - cost) / _nights(crop, fert)

func _pad(s: String, n: int) -> String:
	return s + " ".repeat(maxi(0, n - s.length()))

func _rpad(s: String, n: int) -> String:
	return " ".repeat(maxi(0, n - s.length())) + s

func _money(v: float) -> String:
	return "$" + str(int(round(v)))

# ------------------------------------------------------------------ tables
func _crop_table() -> void:
	print("\n=== CROPS: profit per plot per day (list price, watered) ===")
	var head := _pad("crop", 13) + _pad("seasons", 22) + _rpad("days", 5) + _rpad("no fert", 9)
	for f in G.FERT_ORDER:
		head += _rpad(String(f), 11)
	print(head)
	var names := ["Spr", "Sum", "Aut", "Win"]
	var rows := []
	for c in G.CROP_ORDER:
		var se := []
		for s in G.CROPS[c]["seasons"]:
			se.append(names[s])
		var base := _profit_day(c, "")
		var line := _pad(String(c), 13) + _pad(", ".join(se), 22) + _rpad(str(G.CROPS[c]["days"]), 5) + _rpad(_money(base), 9)
		for f in G.FERT_ORDER:
			var v := _profit_day(c, f)
			line += _rpad(_money(v) + ("+" if v > base + 0.01 else (" " if absf(v - base) < 0.01 else "-")), 11)
		# crops only plantable in autumn must ripen within 6 nights, before the frost
		if G.CROPS[c]["seasons"] == [2]:
			var ok_f := []
			if _nights(c, "") > 6:
				for f in G.FERT_ORDER:
					if _nights(c, f) <= 6:
						ok_f.append(f)
				line += "   << dies to frost unless fertilized" if not ok_f.is_empty() else "   << can never ripen before frost!"
		rows.append([base, line])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows:
		print(r[1])
	print("(+ = fertilizer pays for itself on that crop, - = it loses money)")

func _animal_table() -> void:
	print("\n=== ANIMALS: daily value and payback (list price, bought feed) ===")
	print(_pad("animal", 11) + _rpad("cost", 7) + _rpad("makes/day", 11) + _rpad("feed/day", 10) + _rpad("net/day", 9) + _rpad("payback", 10))
	var fp := float(G.econ("feed_price"))
	for k in G.ANIMALS:
		var a: Dictionary = G.ANIMALS[k]
		var make := float(a["per_day"]) * float(G.ITEMS[a["product"]]["price"])
		var feed := float(a["feed"]) * fp
		if a.get("grazes", false):
			feed *= 0.25  # only eats bought feed in winter (1 season in 4)
		var net := make - feed
		var pay := ("%d days" % int(ceil(float(a["price"]) / net))) if net > 0 else "never"
		print(_pad(String(a["name"]), 11) + _rpad(_money(a["price"]), 7) + _rpad(_money(make), 11) + _rpad(_money(feed), 10) + _rpad(_money(net), 9) + _rpad(pay, 10))

# ------------------------------------------------------------------ simulation
func _strategies() -> void:
	var list := [
		["Wheat only", {"best": false, "animals": false, "expand": false}],
		["Best crop each season", {"best": true, "animals": false, "expand": false}],
		["Best crop + animals", {"best": true, "animals": true, "expand": false}],
		["Best crop + buy fields", {"best": true, "animals": false, "expand": true}],
		["Everything", {"best": true, "animals": true, "expand": true}],
	]
	print("\n=== STRATEGIES: %d runs of %d days each (start money %s) ===" % [runs, days, _money(G.econ("start_money"))])
	print(_pad("strategy", 25) + _rpad("avg money", 11) + _rpad("worst", 9) + _rpad("best", 9) + _rpad("level", 7) + _rpad("East field by", 15))
	for s in list:
		var money := []
		var lvls := 0.0
		var east_days := []
		for r in range(runs):
			var res := _run(s[1])
			money.append(res["money"])
			lvls += res["level"]
			if res["east_day"] > 0:
				east_days.append(res["east_day"])
		money.sort()
		var avg := 0.0
		for m in money:
			avg += m
		avg /= runs
		var east := "-"
		if not east_days.is_empty():
			east_days.sort()
			east = "day %d" % east_days[east_days.size() / 2]
			if east_days.size() < runs:
				east += " (%d%%)" % int(100.0 * east_days.size() / runs)
		print(_pad(s[0], 25) + _rpad(_money(avg), 11) + _rpad(_money(money[0]), 9) + _rpad(_money(money[-1]), 9) + _rpad("%.1f" % (lvls / runs), 7) + _rpad(east, 15))
	print("\"money\" = cash at the end plus what owned animals and fields cost (assets at purchase price).")
	print("\"East field by\" = median day you could afford it (with % of runs that managed it).")

func _run(opt: Dictionary) -> Dictionary:
	var money := float(G.econ("start_money"))
	var xp := 0.0
	var skills := []
	var mult := {}
	for k in G.ITEMS:
		mult[k] = 1.0
	var owned := ["A"]
	var plots := []  # each: {crop, fert, g}
	for f in G.FIELDS:
		if f["id"] == "A":
			for i in range(int(f["cw"]) * int(f["ch"])):
				plots.append({"crop": "", "fert": "", "g": 0.0})
	var animals := {}
	for k in G.ANIMALS:
		animals[k] = 0
	var wool := 0.0
	var assets := 0.0
	var east_day := -1
	var east_price := 0.0
	for f in G.FIELDS:
		if f["id"] == "B":
			east_price = float(f["price"])
	var seeds_tree := []
	for k in G.SKILLS:
		if G.SKILLS[k]["branch"] == "seeds":
			seeds_tree.append(k)
	for d in range(1, days + 1):
		var se := _season(d)
		var price := func(item: String) -> float: return float(G.ITEMS[item]["price"]) * float(mult[item])
		# --- morning: harvest and sell ---
		for p in plots:
			if p["crop"] != "" and p["g"] >= float(G.CROPS[p["crop"]]["days"]):
				var n := int(round(_harvest_n(p["crop"], p["fert"])))
				var v: float = n * price.call(p["crop"])
				money += v
				xp += v / 25.0 + n * 0.15
				p["crop"] = ""
				p["fert"] = ""
				p["g"] = 0.0
		# animal products made overnight
		for k in animals:
			var a: Dictionary = G.ANIMALS[k]
			var n: int = animals[k]
			if n == 0:
				continue
			var made := 0.0
			if k == "sheep":
				var w0 := int(floor(wool))
				wool += n * float(a["per_day"])
				made = int(floor(wool)) - w0
			else:
				for i in range(n):
					if rng.randf() < float(a["per_day"]):
						made += 1
			var v: float = made * price.call(a["product"])
			money += v
			xp += v / 25.0
		# --- learn skills (Seeds & Soil, in order) ---
		var lv := 1
		while xp >= G.xp_for(lv + 1):
			lv += 1
		var pts := 1 + 2 * (lv - 1) - skills.size()
		for k in seeds_tree:
			if pts <= 0:
				break
			var sk: Dictionary = G.SKILLS[k]
			if k in skills or lv < int(sk["lvl"]) or (sk["req"] != "" and not (sk["req"] in skills)):
				continue
			skills.append(k)
			pts -= 1
		# --- buy land and animals ---
		if east_day < 0 and money >= east_price:
			east_day = d
		if opt["expand"]:
			for f in G.FIELDS:
				if not (f["id"] in owned) and money >= float(f["price"]) + 400.0:
					money -= float(f["price"])
					assets += float(f["price"])
					owned.append(f["id"])
					for i in range(int(f["cw"]) * int(f["ch"])):
						plots.append({"crop": "", "fert": "", "g": 0.0})
		if opt["animals"]:
			for k in ["hen", "sheep", "pig", "cow"]:
				var a: Dictionary = G.ANIMALS[k]
				if animals[k] < int(a["max"]) and money >= float(a["price"]) + 400.0:
					money -= float(a["price"])
					assets += float(a["price"])
					animals[k] += 1
		# --- plant empty plots ---
		var pick := _choose(opt, skills, d)
		if pick[0] != "":
			var cost := float(G.CROPS[pick[0]]["seed"]) + (float(G.FERTS[pick[1]]["price"]) if pick[1] != "" else 0.0)
			for p in plots:
				if p["crop"] == "" and money >= cost:
					money -= cost
					p["crop"] = pick[0]
					p["fert"] = pick[1]
		# --- night: feed animals, crops grow, frost, prices move ---
		var fp := float(G.econ("feed_price"))
		var next_se := _season(d + 1)
		for k in animals:
			var a: Dictionary = G.ANIMALS[k]
			if a.get("grazes", false) and se != 3 and next_se != 3:
				continue
			money -= animals[k] * int(a["feed"]) * fp
		for p in plots:
			if p["crop"] != "":
				p["g"] += 1.0 + (float(G.FERTS[p["fert"]]["grow"]) if p["fert"] != "" else 0.0)
				if next_se == 3 and se != 3:
					p["crop"] = ""
					p["fert"] = ""
					p["g"] = 0.0
		for k in mult:
			mult[k] = clampf(mult[k] + rng.randf_range(-0.14, 0.14), 0.8, 1.25)
	var lvf := 1
	while xp >= G.xp_for(lvf + 1):
		lvf += 1
	return {"money": money + assets, "level": lvf, "east_day": east_day}

## Picks the crop (and fertilizer) to plant today. Must ripen before winter frost.
func _choose(opt: Dictionary, skills: Array, d: int) -> Array:
	var se := _season(d)
	var nights_left := 999
	if se == 2:
		# frost kills crops on the last night of autumn, so they must be ripe by that morning
		nights_left = 6 - ((d - 1) % 7)
	var best := ["", ""]
	var best_v := -1e9
	var crops: Array = G.CROP_ORDER if opt["best"] else ["wheat"]
	for c in crops:
		var sk: String = G.CROPS[c].get("skill", "")
		if sk != "" and not (sk in skills):
			continue
		if not (se in G.CROPS[c]["seasons"]):
			continue
		var ferts: Array = [""]
		if opt["best"]:
			for f in G.FERT_ORDER:
				var fs: String = G.FERTS[f]["skill"]
				if fs == "" or fs in skills:
					ferts.append(f)
		for f in ferts:
			if _nights(c, f) > nights_left:
				continue
			var v := _profit_day(c, f)
			if v > best_v:
				best_v = v
				best = [c, f]
	return best
