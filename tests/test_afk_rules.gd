extends "res://tests/test_case.gd"
## AFK-1 shared rules: AfkRules (stars, caps, level costs, chest rates, fast loot, rewards),
## CampaignRules (stages, levels, bosses, enemy specs, first-clear rewards), SummonRules (rates,
## guarantees, pairs) and AfkState (wallet, chest clock, fast loot, save block).

var _now: int = 1_800_000_000
var _day: String = "2026-12-08"


func _clock() -> int:
	return _now


func _today() -> String:
	return _day


func _state() -> AfkState:
	var s := AfkState.new()
	s.read_unix = _clock
	s.read_day = _today
	return s


func test_stars_and_caps() -> void:
	eq(AfkRules.start_stars(1), 1, "Обычная starts at 1 star")
	eq(AfkRules.start_stars(5), 5, "Высш. лега starts at 5 stars")
	eq(AfkRules.max_stars(1), 4, "start + 3")
	eq(AfkRules.max_stars(5), 7, "never above 7")
	eq(AfkRules.level_cap({"rar": 1}), 20, "1 star caps at 20")
	eq(AfkRules.level_cap({"rar": 3}), 60, "3 stars cap at 60")
	eq(AfkRules.level_cap({"rar": 2, "supreme": true}), 120, "a Supreme is rarity 5: cap 120")
	eq(AfkRules.level_cap({"rar": 4, "stars": 7}), 200, "7 stars cap at 200")
	eq(AfkRules.stars_of({"rar": 2, "stars": 9}), 5, "stars clamp to start + 3")
	eq(AfkRules.stars_of({"rar": 3, "stars": 1}), 3, "stars never below the start")
	near(AfkRules.star_mult({"rar": 2}), 1.0, 0.0001, "no bonus at the start")
	near(AfkRules.star_mult({"rar": 2, "stars": 4}), 1.24, 0.0001, "+12 % per star above the start")


func test_level_costs() -> void:
	var prev_exp: int = 0
	var prev_cus: int = 0
	for lvl in range(1, AfkRules.MAX_LVL):
		ok(AfkRules.exp_cost(lvl) > prev_exp, "exp cost grows at %d" % lvl)
		ok(AfkRules.custard_cost(lvl) > prev_cus, "custard cost grows at %d" % lvl)
		prev_exp = AfkRules.exp_cost(lvl)
		prev_cus = AfkRules.custard_cost(lvl)
	var r: Dictionary = AfkRules.cost_range(5, 8)
	eq(int(r["exp"]), AfkRules.exp_cost(5) + AfkRules.exp_cost(6) + AfkRules.exp_cost(7), "sum exp")
	eq(AfkRules.cost_range(8, 8), {"exp": 0, "custard": 0}, "nothing for no levels")
	var refund: Dictionary = AfkRules.release_refund({"lvl": 8, "rar": 3})
	eq(int(refund["exp"]), int(AfkRules.cost_range(1, 8)["exp"]), "release returns all exp")
	eq(int(refund["crystal"]), AfkRules.RELEASE_CRYSTALS[2], "plus crystals by rarity")


func test_chest_rates_and_rewards() -> void:
	var r0: Dictionary = AfkRules.loot_per_min(0)
	var r60: Dictionary = AfkRules.loot_per_min(60)
	ok(float(r60["exp"]) > float(r0["exp"]), "exp rate grows with progress")
	ok(float(r60["custard"]) > float(r0["custard"]), "custard rate grows with progress")
	near(float(r0["scroll"]) * 360.0, 1.0, 0.0001, "one scroll per 6 hours early")
	var later: Dictionary = AfkRules.rates_per_hour(AfkRules.CHEST_SCROLL_FAST_AT)
	eq(int(later["scroll_minutes"]), 240, "faster scrolls later")
	var l: Dictionary = AfkRules.loot(10, 60.0)
	eq(int(l["exp"]), floori(float(AfkRules.loot_per_min(10)["exp"]) * 60.0), "loot = rate x minutes")
	var got: Dictionary = AfkRules.resolve({"loot_min": 30, "crystal": 20, "day": 3, "scroll": 0}, 10)
	eq(int(got["exp"]), int(AfkRules.loot(10, 30.0)["exp"]), "loot_min becomes exp")
	eq(int(got["crystal"]), 20, "crystals kept")
	ok(not got.has("day") and not got.has("scroll"), "unknown keys and zeros dropped")
	eq(AfkRules.fast_cost(0), 0, "first fast loot is free")
	eq(AfkRules.fast_cost(1), 50, "second costs 50")
	eq(AfkRules.fast_cost(2), 100, "third costs 100")
	eq(AfkRules.fast_cost(3), -1, "no fourth")


func test_campaign_layout() -> void:
	eq(CampaignRules.TOTAL, 240, "12 x 20 stages")
	eq(CampaignRules.label(0), "1-1", "first stage")
	eq(CampaignRules.label(51), "3-12", "chapter 3, stage 12")
	eq(CampaignRules.label(239), "12-20", "last stage")
	eq(CampaignRules.boss_kind(9), "guard", "stage 10 has a guard")
	eq(CampaignRules.boss_kind(19), "final", "chapter 1 final is a hybrid")
	eq(CampaignRules.boss_kind(79), "supreme", "chapter 4 final is a Supreme")
	eq(CampaignRules.boss_kind(5), "", "a normal stage")
	var sup_chapters: Array[int] = []
	for c in range(1, CampaignRules.CHAPTERS + 1):
		if str(CampaignRules.chapter_info(c)["sup"]) != "":
			sup_chapters.append(c)
			ok(GameData.SUPREME_LEGENDS.has(str(CampaignRules.chapter_info(c)["sup"])), "real key")
	eq(sup_chapters, [4, 6, 8, 10, 12], "Supremes guard chapters 4/6/8/10/12")
	eq(CampaignRules.stage_level(0), 1, "starts at level 1")
	eq(CampaignRules.stage_level(239), 200, "ends at level 200")
	for s in range(1, CampaignRules.TOTAL):
		ok(CampaignRules.stage_level(s) >= CampaignRules.stage_level(s - 1), "no drop at %d" % s)
		ok(CampaignRules.stage_level(s) - CampaignRules.stage_level(s - 1) <= 2, "smooth at %d" % s)
	ok(CampaignRules.speed_unlocked(2, 0) and not CampaignRules.speed_unlocked(3, 39), "x3 later")
	ok(CampaignRules.speed_unlocked(3, CampaignRules.SPEED3_AT), "x3 after chapter 2")


func test_enemy_specs() -> void:
	for s in [0, 9, 19, 57, 79, 239]:
		var a: Array[Dictionary] = CampaignRules.enemy_specs(s)
		var b: Array[Dictionary] = CampaignRules.enemy_specs(s)
		eq(a, b, "stage %d is deterministic" % s)
		eq(a.size(), CampaignRules.ENEMY_COUNT, "three enemies")
		var pool: Array = CampaignRules.chapter_info(CampaignRules.chapter_of(s))["els"]
		for spec in a:
			if str(spec["sup"]) == "":
				ok(int(spec["e1"]) in pool and int(spec["e2"]) in pool, "chapter elements")
			ok(int(spec["e1"]) <= int(spec["e2"]), "pair ordered")
	var guard: Array[Dictionary] = CampaignRules.enemy_specs(9)
	ok(bool(guard[2]["boss"]) and not bool(guard[0]["boss"]), "the boss comes last")
	ok(int(guard[2]["tier"]) > int(guard[1]["tier"]), "the boss is a tier higher")
	var sup: Array[Dictionary] = CampaignRules.enemy_specs(79)
	eq(str(sup[2]["sup"]), "2_6_4", "chapter 4 boss is the Flora+Earth Supreme")
	eq(int(sup[2]["rar"]), 5, "Supreme rarity")
	for s in [9, 19, 79, 119, 239]:
		var specs: Array[Dictionary] = CampaignRules.enemy_specs(s)
		var kind: String = CampaignRules.boss_kind(s)
		var base: float = float(specs[1]["lvl"]) * CampaignRules.TIER_MULT[int(specs[1]["tier"])]
		var idx: int = 5 if kind == "supreme" else int(specs[2]["tier"])
		var boss: float = float(specs[2]["lvl"]) * CampaignRules.TIER_MULT[idx]
		var want: float = 1.0 + float(CampaignRules.BOSS_POWER[kind])
		near(boss / base, want, 0.05 if s < 200 else 0.2, "boss power at %s" % CampaignRules.label(s))


func test_first_clear_rewards() -> void:
	var normal: Dictionary = CampaignRules.first_clear_reward(0)
	ok(int(normal["crystal"]) > 0 and int(normal["loot_min"]) > 0, "crystals and loot")
	ok(not normal.has("scroll"), "no scroll on stage 1")
	ok(not CampaignRules.first_clear_reward(4).has("scroll"), "no scroll on stage 5")
	ok(CampaignRules.first_clear_reward(9).has("scroll"), "a scroll for the guard (stage 10)")
	var final: Dictionary = CampaignRules.first_clear_reward(19)
	ok(final.has("star_scroll") and final.has("scroll"), "chapter end: star scroll + scroll")
	ok(int(final["crystal"]) > int(normal["crystal"]), "the final pays more")


func test_summon_rolls() -> void:
	eq(SummonRules.cost("normal", 10), {"scroll": 10}, "x10 costs 10 scrolls")
	eq(SummonRules.cost("star", 1), {"star_scroll": 1}, "star summon costs a star scroll")
	eq(SummonRules.cost("normal", 3), {}, "only x1 and x10")
	eq(SummonRules.pity_left("normal", 0), 30, "30 to the guarantee")
	eq(SummonRules.pity_left("normal", 29), 1, "the next one is guaranteed")
	var rng: RandomNumberGenerator = make_rng(7)
	for i in 300:
		var res: Dictionary = SummonRules.roll("normal", 10, 0, rng)
		var best: int = 0
		for r in res["rars"]:
			best = maxi(best, int(r))
		ok(best >= SummonRules.TEN_MIN_RARITY, "x10 has an Epic (%d)" % i)
	var forced: Dictionary = SummonRules.roll("normal", 1, 29, rng)
	ok(int(forced["rars"][0]) >= 4, "the 30th summon is Legendary or better")
	eq(int(forced["pity"]), 0, "the guarantee resets the counter")
	var star: Dictionary = SummonRules.roll("star", 10, 49, rng)
	eq(int(star["rars"][0]), 5, "star pity gives a Supreme")
	for r in star["rars"]:
		ok(int(r) >= 3, "star summons are Epic or better")


func test_summon_rates() -> void:
	var rng: RandomNumberGenerator = make_rng(11)
	var counts: Array[int] = [0, 0, 0, 0, 0]
	var n: int = 20000
	for _i in n:
		counts[SummonRules.pick_rarity("normal", rng) - 1] += 1
	var rates: Array = SummonRules.RATES["normal"]
	for r in 5:
		var pct: float = 100.0 * float(counts[r]) / float(n)
		near(pct, float(rates[r]), maxf(0.35, float(rates[r]) * 0.08), "rarity %d rate" % (r + 1))
	for _i in 400:
		var pair: Array[int] = SummonRules.pick_pair(4, rng)
		ok(not GameData.SUPREME_LEGENDS.has("%d_%d_4" % [pair[0], pair[1]]), "no Supreme pair")
		ok(pair[0] <= pair[1], "ordered pair")
	var g: Array[int] = SummonRules.genes(3, rng)
	for v in g:
		ok(v >= 21 and v <= 30, "Epic genes in range")


func test_state_chest_clock() -> void:
	var s: AfkState = _state()
	s.start_new()
	near(s.chest_minutes(), float(AfkRules.START_CHEST_MIN), 0.001, "a new game has an hour")
	_now += 3600
	near(s.chest_minutes(), 120.0, 0.001, "an hour later: two hours")
	var pend: Dictionary = s.chest_pending()
	eq(int(pend["exp"]), floori(float(AfkRules.loot_per_min(0)["exp"]) * 120.0), "exp waits")
	_now -= 7200
	near(s.chest_minutes(), 60.0, 0.001, "clock back: the running part counts 0, nothing lost")
	_now += 30 * 24 * 3600
	near(s.chest_minutes(), float(AfkRules.CHEST_CAP_MIN), 0.001, "a month later: 12 hours")
	ok(bool(s.chest_pending()["full"]), "full")
	var got: Dictionary = s.claim_chest()
	ok(int(got["exp"]) > 0 and int(got["custard"]) > 0, "claimed loot")
	eq(int(got.get("scroll", 0)), 2, "12 hours bring 2 scrolls")
	near(s.chest_minutes(), 0.0, 0.001, "empty after claiming")
	eq(s.claim_chest(), {}, "nothing right after")


func test_state_bank_on_clear() -> void:
	var s: AfkState = _state()
	s.start_new()
	s.claim_chest()
	_now += 600
	s.clear_stage()
	eq(s.cleared, 1, "one stage cleared")
	near(s.chest_minutes(), 10.0, 0.001, "banked minutes stay")
	var old_exp: float = float(AfkRules.loot_per_min(0)["exp"]) * 10.0
	_now += 600
	var new_exp: float = float(AfkRules.loot_per_min(1)["exp"]) * 10.0
	near(float(s.chest_pending()["exp"]), old_exp + new_exp, 1.01, "old rate before, new after")


func test_state_fast_loot() -> void:
	var s: AfkState = _state()
	s.start_new()
	s.add("crystal", 200 - s.currency("crystal"))
	var info: Dictionary = s.fast_info()
	eq(int(info["free_left"]), 1, "one free")
	ok(not s.use_fast().is_empty(), "free fast loot")
	eq(s.currency("crystal"), 200, "free costs nothing")
	ok(not s.use_fast().is_empty(), "paid fast loot")
	eq(s.currency("crystal"), 150, "50 crystals")
	ok(not s.use_fast().is_empty(), "third")
	eq(s.currency("crystal"), 50, "100 crystals")
	eq(s.use_fast(), {}, "no fourth today")
	_day = "2026-12-09"
	eq(int(s.fast_info()["free_left"]), 1, "a new day: free again")
	_day = "2026-12-08"


func test_state_save_block() -> void:
	var s: AfkState = _state()
	s.start_new()
	s.add("scroll", 5)
	s.cleared = 37
	s.pity["normal"] = 12
	s.summons = 44
	s.auto_battle = false
	var t: AfkState = _state()
	t.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())))
	eq(t.currency("scroll"), s.currency("scroll"), "wallet survives")
	eq(t.cleared, 37, "progress survives")
	eq(int(t.pity["normal"]), 12, "pity survives")
	eq(t.summons, 44, "summon count survives")
	ok(not t.auto_battle, "auto toggle survives")
	near(t.chest_minutes(), s.chest_minutes(), 0.01, "chest survives")
	var bad: AfkState = _state()
	bad.from_dict({"wallet": "x", "cleared": 9999, "pity": {"normal": 500}, "chest_since": -5})
	eq(bad.cleared, CampaignRules.TOTAL, "cleared clamps")
	eq(int(bad.pity["normal"]), 29, "pity clamps below the guarantee")
	eq(bad.currency("crystal"), 0, "a broken wallet is empty")
	near(bad.chest_minutes(), 0.0, 0.001, "a broken clock starts now")
