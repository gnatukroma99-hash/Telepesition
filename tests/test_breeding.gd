extends "res://tests/test_case.gd"
## Breeding: cost, preview probabilities vs thousands of real breed() calls, pity, lab slots.


func test_cost_and_roster() -> void:
	var a: Dictionary = GameData.roster[0]
	var b: Dictionary = GameData.roster[1]
	var n: int = GameData.roster.size()
	without_achievement_rewards()
	GameData.custard = 100
	ok(not GameData.breed(a, b, false).is_empty(), "breeding works")
	eq(GameData.custard, 100 - GameData.BREED_COST, "costs BREED_COST")
	eq(GameData.roster.size(), n + 1, "child joins the roster")
	GameData.custard = GameData.BREED_COST + GameData.MUTAGEN_COST
	GameData.breed(a, b, true)
	eq(GameData.custard, 0, "mutagen costs MUTAGEN_COST more")
	ok(GameData.breed(a, b, false).is_empty(), "not enough custard: no child")
	eq(GameData.roster.size(), n + 2, "refused breeding adds nothing")


func _sample(a: Dictionary, b: Dictionary, mutagen: bool, n: int) -> Dictionary:
	GameData.pity_count = 0
	var pv: Dictionary = GameData.breed_preview(a, b, mutagen)
	var rar: Dictionary = {}
	var tiers: Dictionary = {}
	var in_pairs: int = 0
	for i in n:
		GameData.custard = 100000
		GameData.pity_count = 0
		var c: Dictionary = GameData.breed(a, b, mutagen)
		GameData.roster.pop_back()
		rar[int(c["rar"])] = int(rar.get(int(c["rar"]), 0)) + 1
		tiers[int(c["tier"])] = int(tiers.get(int(c["tier"]), 0)) + 1
		for pr in pv["pairs"]:
			if int(pr[0]) == int(c["e1"]) and int(pr[1]) == int(c["e2"]):
				in_pairs += 1
				break
	return {"pv": pv, "rar": rar, "tiers": tiers, "in_pairs": in_pairs}


func test_preview_matches_real_breeding() -> void:
	var n: int = 4000
	for mutagen: bool in [false, true]:
		var s: Dictionary = _sample(founder(0), founder(1), mutagen, n)
		var pv: Dictionary = s["pv"]
		var tag: String = " (mutagen)" if mutagen else ""
		near(float(pv["wild_chance"]), 0.16 if mutagen else 0.07, 0.0001, "wild chance" + tag)
		var share: float = float(s["in_pairs"]) / float(n)
		ok(share >= 1.0 - float(pv["wild_chance"]) - 0.03, "parents' elements%s %.3f" % [tag, share])
		var total: float = 0.0
		for r: int in [1, 2, 3, 4, 5]:
			var want: float = float((pv["rarity"] as Dictionary).get(r, 0.0))
			total += want
			var got: float = float((s["rar"] as Dictionary).get(r, 0)) / float(n)
			near(got, want, 0.03, "rarity %d%s" % [r, tag])
		near(total, 1.0, 0.001, "rarity chances sum to 1" + tag)
		for t in pv["tiers"]:
			var got_t: float = float((s["tiers"] as Dictionary).get(int(t), 0)) / float(n)
			near(got_t, float(pv["tiers"][t]), 0.03, "tier %d%s" % [int(t), tag])


func test_preview_supreme_recipe() -> void:
	var key: String = str(GameData.SUPREME_LEGENDS.keys()[0])
	var parts: PackedStringArray = key.split("_")
	var a: Dictionary = founder(int(parts[0]))
	var b: Dictionary = founder(int(parts[1]))
	var low: Dictionary = GameData.breed_preview(a, b, false)
	eq(str(low["supreme_key"]), key, "recipe found for the right elements")
	ok(str(low["recipe_hint"]) != "", "hint about the missing tier")
	near(float(low["supreme_chance"]), 0.0, 0.0001, "tier I-II child can't be the legend yet")
	a["tier"] = int(parts[2])
	b["tier"] = int(parts[2])
	var s: Dictionary = _sample(a, b, false, 3000)
	var chance: float = float(s["pv"]["supreme_chance"])
	ok(chance > 0.8, "tier IV parents: legend likely (%.3f)" % chance)
	var got: float = float((s["rar"] as Dictionary).get(5, 0)) / 3000.0
	near(got, chance, 0.03, "legend chance matches real breeding")


func test_pity_every_30th() -> void:
	var a: Dictionary = founder(0)
	var b: Dictionary = founder(1)
	GameData.custard = 100000
	GameData.pity_count = GameData.PITY_EVERY - 1
	var pv: Dictionary = GameData.breed_preview(a, b, false)
	eq(int(pv["pity_left"]), 1, "next breeding is guaranteed")
	var rr: Dictionary = pv["rarity"]
	near(float(rr.get(4, 0.0)) + float(rr.get(5, 0.0)), 1.0, 0.001, "preview shows the guarantee")
	var c: Dictionary = GameData.breed(a, b, false)
	ok(int(c["rar"]) >= 4, "30th breeding gives a Legendary (got %d)" % int(c["rar"]))
	eq(GameData.pity_count, 0, "pity resets")
	for i in 20:
		var before: int = GameData.pity_count
		var c2: Dictionary = GameData.breed(a, b, false)
		if int(c2["rar"]) < 4:
			eq(GameData.pity_count, before + 1, "pity counts breedings without a Legendary")
			return
	ok(false, "no ordinary child in 20 tries")


func test_lab_never_same_creature_twice() -> void:
	var u0: int = int(GameData.roster[0]["uid"])
	var u1: int = int(GameData.roster[1]["uid"])
	ok(GameData.set_lab_slot(0, u0), "slot 0 accepts")
	ok(GameData.set_lab_slot(1, u1), "slot 1 accepts another creature")
	ok(not GameData.set_lab_slot(1, u0), "slot 1 refuses the creature from slot 0")
	eq(int(GameData.lab_pair[1]), u1, "refused change keeps the slot")
	ok(not GameData.set_lab_slot(0, 999999), "unknown uid refused")
