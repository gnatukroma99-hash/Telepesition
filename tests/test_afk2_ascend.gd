extends "res://tests/test_case.gd"
## AFK-2 shared rules: ascension (AscendRules + GameData.ascend*), the 60-species Pedia, the star
## achievements and the season countdown.


## A pet of rarity 1..4 with a chosen element pair, or a Supreme (rar 5: its own pair).
func _pet(rar: int, e1: int, e2: int, lvl: int = 1, seed_v: int = 1) -> Dictionary:
	var p: Dictionary = GameData.make_summoned(rar, make_rng(seed_v + rar * 1000 + e1 * 10 + e2))
	if rar < 5:
		p["e1"] = mini(e1, e2)
		p["e2"] = maxi(e1, e2)
	p["lvl"] = lvl
	return p


func _add(p: Dictionary) -> int:
	GameData.roster.append(p)
	return int(p["uid"])


func test_costs_follow_the_star_table() -> void:
	var common: Dictionary = _pet(1, 1, 3)
	eq(AscendRules.next_cost(common), {"material": 1, "fodder": 1}, "1* -> 2* costs 1 + 1")
	var legend: Dictionary = _pet(4, 1, 3)
	eq(AfkRules.stars_of(legend), 4, "a Legendary starts at 4*")
	eq(AscendRules.next_cost(legend), {"material": 1, "fodder": 1}, "4* -> 5* costs 1 + 1")
	legend["stars"] = 6
	eq(AscendRules.next_cost(legend), {"material": 1, "fodder": 1}, "6* -> 7* costs 1 + 1")
	legend["stars"] = 7
	eq(AscendRules.next_cost(legend), {}, "7* is the top")
	common["stars"] = 4
	ok(not AscendRules.can_gain_star(common), "a Common stops at 4* (start + 3)")
	var prev: Dictionary = AscendRules.preview(_pet(4, 2, 5))
	eq([prev["stars"], prev["cap_before"], prev["cap"], prev["bonus_pct"]], [5, 80, 120, 12],
		"preview of the next star")


func test_material_and_fodder_rules() -> void:
	var target: Dictionary = _pet(3, 1, 3)
	ok(AscendRules.is_material(target, _pet(1, 3, 1, 1, 2)), "same pair, lower rarity = material")
	ok(not AscendRules.is_material(target, _pet(4, 1, 3, 1, 3)), "a higher rarity is no material")
	ok(not AscendRules.is_material(target, _pet(3, 1, 4, 1, 4)), "another pair is no material")
	ok(not AscendRules.is_material(target, target), "a pet never feeds itself")
	ok(AscendRules.is_fodder(target, _pet(3, 5, 6, 1, 5)), "same rarity = fodder")
	ok(AscendRules.is_fodder(target, _pet(4, 5, 6, 1, 6)), "higher rarity = fodder")
	ok(not AscendRules.is_fodder(target, _pet(2, 5, 6, 1, 7)), "lower rarity is no fodder")
	var sup: Dictionary = _pet(5, 0, 0)
	var pair_mate: Dictionary = _pet(2, int(sup["e1"]), int(sup["e2"]), 1, 8)
	ok(AscendRules.is_material(sup, pair_mate), "any pet of its pair feeds a Supreme")
	ok(not AscendRules.is_material(pair_mate, sup), "a Supreme never feeds a hybrid")
	ok(not AscendRules.is_fodder(_pet(4, 1, 2, 1, 9), sup), "a Supreme is never fodder")
	eq(AscendRules.fodder_min_rarity(sup), 4, "a Supreme eats Legendary fodder")
	ok(not AscendRules.is_fodder(sup, _pet(3, 1, 2, 1, 10)), "an Epic does not feed a Supreme")


func test_auto_pick_is_cheapest_and_skips_blocked() -> void:
	var target: Dictionary = _pet(3, 1, 3, 10)
	var mat_cheap: Dictionary = _pet(1, 1, 3, 1, 21)
	var mat_dear: Dictionary = _pet(2, 1, 3, 30, 22)
	var feed_cheap: Dictionary = _pet(3, 4, 5, 1, 23)
	var feed_dear: Dictionary = _pet(4, 4, 6, 1, 24)
	var roster: Array = [target, mat_dear, feed_dear, mat_cheap, feed_cheap]
	var pick: Dictionary = AscendRules.auto_pick(target, roster, [])
	eq(pick, {"material": [int(mat_cheap["uid"])], "fodder": [int(feed_cheap["uid"])]},
		"the cheapest material and fodder")
	pick = AscendRules.auto_pick(target, roster, [int(mat_cheap["uid"]), int(feed_cheap["uid"])])
	eq(pick, {"material": [int(mat_dear["uid"])], "fodder": [int(feed_dear["uid"])]},
		"blocked pets are skipped")
	eq(AscendRules.auto_pick(target, [target, mat_cheap], []), {}, "no fodder = no pick")
	# One pet that is both material and fodder is used once.
	var both: Dictionary = _pet(3, 1, 3, 1, 25)
	eq(AscendRules.auto_pick(target, [target, both], []), {}, "a pet is not used twice")


func test_valid_pick_checks_everything() -> void:
	var target: Dictionary = _pet(3, 1, 3)
	var mat: Dictionary = _pet(1, 1, 3, 1, 31)
	var feed: Dictionary = _pet(3, 7, 8, 1, 32)
	var roster: Array = [target, mat, feed]
	var m: Array = [int(mat["uid"])]
	var f: Array = [int(feed["uid"])]
	ok(AscendRules.is_valid_pick(target, m, f, roster, []), "a right pick is valid")
	ok(not AscendRules.is_valid_pick(target, m, [], roster, []), "missing fodder")
	ok(not AscendRules.is_valid_pick(target, m, m, roster, []), "the same pet twice")
	ok(not AscendRules.is_valid_pick(target, f, m, roster, []), "material and fodder swapped")
	ok(not AscendRules.is_valid_pick(target, m, f, roster, f), "a blocked pet")
	ok(not AscendRules.is_valid_pick(target, m, [99999], roster, []), "a pet not in the roster")


func test_gamedata_ascend_uses_the_pick_and_refunds_levels() -> void:
	without_achievement_rewards()
	var uid: int = _add(_pet(3, 1, 3, 5))
	var mat_uid: int = _add(_pet(1, 1, 3, 12, 41))
	var feed_uid: int = _add(_pet(3, 6, 7, 1, 42))
	var ascended: Array = []
	GameData.creature_ascended.connect(func(u: int, s: int) -> void: ascended.append([u, s]))
	var rosters: Array = [0]
	GameData.roster_changed.connect(func() -> void: rosters[0] += 1)
	var exp0: int = GameData.currency("exp")
	var res: Dictionary = GameData.ascend(uid, [mat_uid], [feed_uid])
	eq(int(res.get("stars", 0)), 4, "3* -> 4*")
	eq([int(res["cap_before"]), int(res["cap"])], [60, 80], "the level cap rises")
	eq(AfkRules.stars_of(GameData.get_by_uid(uid)), 4, "the star is saved on the pet")
	ok(GameData.get_by_uid(mat_uid).is_empty() and GameData.get_by_uid(feed_uid).is_empty(),
		"material and fodder are gone")
	var back: int = int(AfkRules.cost_range(1, 12)["exp"])
	eq(GameData.currency("exp") - exp0, back, "the material's levels come back")
	eq(ascended, [[uid, 4]], "creature_ascended once")
	eq(rosters[0], 1, "roster_changed once")
	eq(GameData.ascend(uid, [mat_uid], [feed_uid]), {}, "a used pick is refused")
	eq(int(GameData.goals_state.counters.get("ascends", 0)), 1, "the ascends counter")
	eq(int(GameData.achievement_stats()["max_stars"]), 4, "max_stars stat")


func test_ascend_best_spares_favourites_and_the_team() -> void:
	# A Rare target: the Rare founders in the team would be fodder if they were not protected.
	var uid: int = _add(_pet(2, 1, 3))
	var fav_mat: int = _add(_pet(1, 1, 3, 1, 51))
	var feed_uid: int = _add(_pet(3, 6, 7, 1, 52))
	GameData.set_favorite(fav_mat, true)
	eq(GameData.ascend_best(uid), {}, "the favourite material is never used")
	ok(not GameData.get_by_uid(fav_mat).is_empty(), "the favourite stays")
	GameData.set_favorite(fav_mat, false)
	var team_feed: int = int(GameData.team[0])
	ok(not team_feed in GameData.ascend_candidates(uid)["fodder"].map(
		func(p: Dictionary) -> int: return int(p["uid"])), "team members are not offered")
	var res: Dictionary = GameData.ascend_best(uid)
	eq(int(res.get("stars", 0)), 3, "ascend_best works once the material is free")
	ok(GameData.get_by_uid(feed_uid).is_empty(), "it used the free fodder")
	eq(GameData.team.size(), GameData.TEAM_SIZE, "the team is intact")


func test_pedia_has_60_species() -> void:
	var all: Array[String] = CollectionBook.all_entries()
	eq(all.size(), CollectionBook.TOTAL, "all_entries = TOTAL")
	eq(CollectionBook.TOTAL, 77, "60 species + 10 mutations + 7 colours")
	eq(CollectionBook.supreme_keys(), ["2_6_4", "0_3_4", "4_7_4", "0_8_4", "8_9_4"],
		"the Supremes in the Поход order")
	var species: int = all.filter(func(e: String) -> bool:
		return e.begins_with("c:") or e.begins_with("s:")).size()
	eq(species, CollectionBook.SPECIES_COUNT, "60 species")
	var book := GoalsBook.new()
	var sup: Dictionary = _pet(5, 0, 0)
	var sup_key: String = CollectionBook.combo_key(int(sup["e1"]), int(sup["e2"]))
	book.begin_reveal()
	book.record(sup, true)
	ok(book.seen.has("s:" + sup_key + "_4"), "a Supreme opens its own species")
	ok(not book.seen.has("c:" + sup_key), "a Supreme does not open the hybrid of its pair")
	eq(bool(book.discovery_of(int(sup["uid"])).get("combo", false)), true, "«Новое!» on a Supreme")
	var hybrid: Dictionary = _pet(2, int(sup["e1"]), int(sup["e2"]), 1, 61)
	book.begin_reveal()
	book.record(hybrid, true)
	eq(bool(book.discovery_of(int(hybrid["uid"])).get("combo", false)), true,
		"the hybrid of that pair is a new species")
	var restored := GoalsBook.new()
	restored.from_dict(book.to_dict())
	ok(bool(restored.supremes.get(sup_key, false)), "the Supreme survives a save")


func test_achievements_cover_stars_and_the_new_pedia() -> void:
	eq(Achievements.LIST.size(), 39, "39 achievements")
	var ids: Array = []
	for a: Dictionary in Achievements.LIST:
		ok(not str(a["id"]) in ids, "unique id " + str(a["id"]))
		ids.append(str(a["id"]))
		ok(str(a["stat"]) in Achievements.STAT_KEYS, "known stat for " + str(a["id"]))
	eq(int(Achievements.by_id("book_full")["goal"]), CollectionBook.TOTAL, "book_full = TOTAL")
	eq(int(Achievements.by_id("book_half")["goal"]), ceili(CollectionBook.TOTAL / 2.0),
		"book_half = half")
	for id in ["first_ascend", "stars_6", "stars_7", "ascends_25"]:
		ok(id in ids, "achievement " + id)


func test_season_days_left() -> void:
	Season.month_override = 12
	Season.day_override = 9
	eq(Season.days_left(), 23, "December 9: 23 days left")
	Season.month_override = 2
	Season.day_override = 28
	ok(Season.days_left() in [1, 2], "the end of February")
	Season.day_override = 0
	Season.month_override = Season.NEUTRAL_MONTH
	eq(Season.days_in_month(2, 2028), 29, "a leap year")
