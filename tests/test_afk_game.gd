extends "res://tests/test_case.gd"
## AFK-1 GameData: the new game, the wallet, levels for resources, the summon, the Поход, the
## chest, release refunds, the save block and the AFK goals (quests, gift, achievements).


func test_new_game() -> void:
	eq(GameData.roster.size(), 3, "three founders")
	eq(GameData.team.size(), 3, "all three in the team")
	for p: Dictionary in GameData.roster:
		eq(int(p["lvl"]), 1, "level 1")
		eq(int(p["stars"]), AfkRules.start_stars(int(p["rar"])), "start stars")
		ok(int(p["e1"]) in GameData.START_FOUNDERS, "a starting founder")
	eq(GameData.currency("scroll"), int(AfkRules.START_WALLET["scroll"]), "starting scrolls")
	eq(GameData.custard, int(AfkRules.START_WALLET["custard"]), "starting custard")
	eq(GameData.campaign_cleared(), 0, "nothing cleared")
	ok(int(GameData.chest_pending()["exp"]) > 0, "the chest has an hour of loot")
	eq(GameData.tutorial_step, 0, "the tutorial starts")


func test_wallet() -> void:
	var seen: Array = []
	var cb: Callable = func(id: String, v: int) -> void: seen.append([id, v])
	GameData.currency_changed.connect(cb)
	var got: Dictionary = GameData.grant({"crystal": 7, "loot_min": 10})
	ok(int(got["crystal"]) == 7 and int(got["exp"]) > 0, "grant resolves loot minutes")
	ok(not GameData.spend({"crystal": 999999}), "cannot overspend")
	ok(GameData.spend({"crystal": 7}), "spend")
	GameData.currency_changed.disconnect(cb)
	ok(seen.size() >= 3, "currency_changed fired")
	GameData.grant({"crystal": 600})
	var scrolls: int = GameData.currency("scroll")
	ok(GameData.buy_scrolls(2), "300 crystals per scroll")
	eq(GameData.currency("scroll"), scrolls + 2, "scrolls bought")
	ok(not GameData.buy_scrolls(50), "not enough crystals")


func test_level_up() -> void:
	var p: Dictionary = GameData.roster[0]
	var uid: int = int(p["uid"])
	GameData.grant({"exp": 100000, "custard": 100000})
	var exp0: int = GameData.currency("exp")
	var cost: Dictionary = GameData.level_up_cost(p, 3)
	eq(int(cost["levels"]), 3, "three levels priced")
	eq(GameData.level_up(uid, 3), 3, "three levels")
	eq(int(p["lvl"]), 4, "now level 4")
	eq(GameData.currency("exp"), exp0 - int(cost["exp"]), "exp spent")
	eq(GameData.level_up(uid, 500), GameData.level_cap(p) - 4, "stops at the cap")
	eq(int(p["lvl"]), GameData.level_cap(p), "at the cap")
	eq(GameData.level_up(uid, 1), 0, "nothing past the cap")
	eq(int(GameData.level_up_cost(p, 1)["levels"]), 0, "no price at the cap")
	var poor: Dictionary = GameData.roster[1]
	GameData.spend({"exp": GameData.currency("exp")})
	eq(GameData.level_up(int(poor["uid"]), 1), 0, "no exp, no level")
	ok(GameData.power(p) > GameData.power(poor), "power grows with the level")


func test_summon() -> void:
	var before: int = GameData.roster.size()
	var pets: Array[Dictionary] = GameData.summon("normal", 10)
	eq(pets.size(), 10, "ten pets")
	eq(GameData.roster.size(), before + 10, "in the roster")
	eq(GameData.currency("scroll"), int(AfkRules.START_WALLET["scroll"]) - 10, "ten scrolls spent")
	var best: int = 0
	var uids: Dictionary = {}
	for p in pets:
		best = maxi(best, AfkRules.rarity_of(p))
		eq(int(p["lvl"]), 1, "summoned at level 1")
		eq(int(p["stars"]), AfkRules.start_stars(AfkRules.rarity_of(p)), "start stars")
		ok(not uids.has(int(p["uid"])) and int(p["uid"]) > 0, "unique uid")
		uids[int(p["uid"])] = true
		if not bool(p["supreme"]):
			eq(int(p["tier"]), int(p["rar"]), "tier = rarity")
	ok(best >= 3, "an Epic in a x10")
	eq(GameData.afk.summons, 10, "counted")
	eq(GameData.summon("normal", 10), [], "no scrolls left")
	eq(GameData.summon("normal", 3), [], "only x1 or x10")
	GameData.afk.pity["normal"] = 29
	GameData.grant({"scroll": 1})
	var leg: Array[Dictionary] = GameData.summon("normal", 1)
	ok(AfkRules.rarity_of(leg[0]) >= 4, "the guarantee")
	eq(GameData.pity_left("normal"), 30, "counter reset")


func test_campaign_battle() -> void:
	var a: Array = GameData.campaign_enemies()
	var b: Array = GameData.campaign_enemies()
	eq(a.size(), 3, "three enemies")
	for i in 3:
		eq(a[i]["name"], b[i]["name"], "same enemies on a retry")
		eq(a[i]["genes"], b[i]["genes"], "same genes")
		ok(int(a[i]["uid"]) < 0, "enemies are not roster pets")
	var crystals: int = GameData.currency("crystal")
	var lost: Dictionary = GameData.apply_stage_result(false, {})
	ok(not bool(lost["first_clear"]), "a loss clears nothing")
	eq(GameData.campaign_cleared(), 0, "still stage 1-1")
	eq(GameData.currency("crystal"), crystals, "a loss gives nothing")
	var won: Dictionary = GameData.apply_stage_result(true, {})
	ok(bool(won["first_clear"]), "first clear")
	eq(str(won["label"]), "1-1", "stage label")
	eq(str(won["next_label"]), "1-2", "next stage")
	eq(GameData.campaign_cleared(), 1, "advanced")
	ok(int(won["reward"].get("crystal", 0)) > 0, "crystals for the first clear")
	ok("first_win" in GameData.unlocked_achievements(), "first win achievement")
	var boss: Array = GameData.campaign_enemies(79)
	ok(bool(boss[2]["supreme"]) and bool(boss[2]["boss"]), "chapter 4 ends with a Supreme boss")


func test_chest_and_fast() -> void:
	var exp0: int = GameData.currency("exp")
	var got: Dictionary = GameData.claim_chest()
	ok(int(got.get("exp", 0)) > 0, "the start chest")
	eq(GameData.currency("exp"), exp0 + int(got["exp"]), "into the wallet")
	eq(GameData.claim_chest(), {}, "empty right after")
	var fast: Dictionary = GameData.fast_loot()
	ok(int(fast.get("exp", 0)) > 0, "free fast loot")
	eq(int(GameData.fast_loot_info()["cost"]), AfkRules.FAST_PAID_COSTS[0], "next one costs")


func test_release_refund() -> void:
	GameData.grant({"exp": 50000, "custard": 50000})
	var pets: Array[Dictionary] = GameData.summon("normal", 1)
	var uid: int = int(pets[0]["uid"])
	GameData.level_up(uid, 10)
	var refund: Dictionary = GameData.release_refund(GameData.get_by_uid(uid))
	var exp0: int = GameData.currency("exp")
	var got: Dictionary = GameData.release(uid)
	eq(got, refund, "release returns the refund")
	eq(GameData.currency("exp"), exp0 + int(refund["exp"]), "all exp back")
	eq(GameData.release(int(GameData.team[0])), {}, "team pets stay")


func test_save_roundtrip() -> void:
	GameData.summon("normal", 10)
	GameData.apply_stage_result(true, {})
	GameData.grant({"crystal": 123})
	GameData.save_game()
	var crystals: int = GameData.currency("crystal")
	var n: int = GameData.roster.size()
	GameData.afk = AfkState.new()
	GameData.roster.clear()
	GameData.load_game()
	eq(GameData.currency("crystal"), crystals, "wallet loaded")
	eq(GameData.campaign_cleared(), 1, "progress loaded")
	eq(GameData.roster.size(), n, "roster loaded")
	eq(GameData.afk.summons, 10, "summons loaded")
	for p: Dictionary in GameData.roster:
		ok(p.has("stars"), "stars kept")


func test_old_save_starts_fresh() -> void:
	var f := FileAccess.open(GameData.save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 3, "custard": 5, "roster": [founder(1)], "team": []}))
	f.close()
	GameData.load_game()
	eq(GameData.roster.size(), 3, "a save without afk_version is not loaded")
	eq(GameData.custard, int(AfkRules.START_WALLET["custard"]), "fresh wallet")


func test_quests_and_gift() -> void:
	GameData.refresh_day()
	var quests: Array[Dictionary] = GameData.daily_quests()
	eq(quests.size(), DailyQuests.PER_DAY, "three quests")
	for q in quests:
		ok(q["reward"] is Dictionary and not (q["reward"] as Dictionary).is_empty(), "a reward")
		ok(not (q["reward"] as Dictionary).has("loot_min"), "resolved for display")
		ok(str(q["text"]) != "", "a text")
	var gift: Dictionary = GameData.daily_gift()
	eq(int(gift["day"]), 1, "day 1 gift")
	var c0: int = GameData.currency("crystal")
	var got: Dictionary = GameData.claim_daily_gift()
	ok(int(got.get("crystal", 0)) > 0, "day 1 gives crystals")
	ok(GameData.currency("crystal") >= c0 + int(got["crystal"]), "credited")
	eq(GameData.claim_daily_gift(), {}, "only once a day")


func test_quest_events() -> void:
	var quests: Array[Dictionary] = [
		{"kind": "battle", "goal": 3, "progress": 0}, {"kind": "summon", "goal": 2, "progress": 0},
		{"kind": "chest", "goal": 1, "progress": 0},
	]
	DailyQuests.add_event(quests, "battle", {"won": false})
	eq(int(quests[0]["progress"]), 1, "a lost battle counts")
	DailyQuests.add_event(quests, "summon", {"count": 10})
	eq(int(quests[1]["progress"]), 2, "a x10 completes the summon quest")
	DailyQuests.add_event(quests, "chest", {})
	eq(int(quests[2]["progress"]), 1, "chest")
	for kind in DailyQuests.KINDS:
		ok(DailyQuests.text({"kind": kind, "goal": 2, "el": 0}) != "", "text for %s" % kind)


func test_amount_format() -> void:
	eq(CurrencyRow.format_amount(1250), "1 250", "thousands separated")
	eq(CurrencyRow.format_amount(950), "950", "small numbers as is")
	eq(CurrencyRow.format_amount(-1250), "-1 250", "negative")
	eq(CurrencyRow.format_amount(14480, true), "14,5 тыс.", "short thousands")
	eq(CurrencyRow.format_amount(12000, true), "12 тыс.", "no trailing zero")
	eq(CurrencyRow.format_amount(9999, true), "9 999", "short starts at 10 000")
	eq(CurrencyRow.format_amount(2_500_000, true), "2,5 млн", "short millions")


func test_achievement_rewards() -> void:
	for a: Dictionary in Achievements.LIST:
		ok(str(a["stat"]) in Achievements.STAT_KEYS, "known stat %s" % a["id"])
		ok(not Achievements.reward(str(a["id"])).is_empty(), "reward for %s" % a["id"])
		ok(UiIcons.get_icon(str(a["icon"])) != null or str(a["icon"]) == "scroll", "icon")
	var stats: Dictionary = GameData.achievement_stats()
	for key in Achievements.STAT_KEYS:
		ok(stats.has(key), "stat %s filled" % key)
