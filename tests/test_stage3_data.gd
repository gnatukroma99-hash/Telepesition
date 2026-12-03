extends "res://tests/test_case.gd"
## Stage 3 data API tests: rename, mutate preview & locks, sorted_roster,
## pair_chances, legend_progress, recipe_parents (exactness + 200-roster perf),
## apply_recipe_to_lab, apply_battle_result fighters, BattleRules display_name,
## lab_pair_changed signal, and Settings home_sort / home_filter persistence.

const TEST_SETTINGS_PATH: String = "user://tests_stage3_settings.cfg"

var _roster_hits: int = 0
var _lab_hits: int = 0
var _settings_keys: Array = []


func _on_roster_changed() -> void:
	_roster_hits += 1


func _on_lab_changed() -> void:
	_lab_hits += 1


func _on_settings_changed(key: String) -> void:
	_settings_keys.append(key)


func _make_custom(
	uid: int, e1: int, e2: int, tier: int, rar: int, lvl: int, supreme: bool = false
) -> Dictionary:
	var c: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[e1])
	c["uid"] = uid
	c["e1"] = e1
	c["e2"] = e2
	c["tier"] = tier
	c["rar"] = rar
	c["lvl"] = lvl
	c["supreme"] = supreme
	return c


func _brute_recipe_parents(key: String, mutagen: bool) -> Array:
	var prog: Dictionary = GameData.legend_progress(key)
	if int(prog["e_lo"]) < 0 or GameData.roster.size() < 2:
		return []
	if not bool(prog["has_lo"]) or not bool(prog["has_hi"]):
		return []
	var pair_key: String = "%d_%d" % [int(prog["e_lo"]), int(prog["e_hi"])]
	var need_tier: int = int(prog["need_tier"])
	var best: Array = []
	for i in GameData.roster.size():
		var a: Dictionary = GameData.roster[i]
		for j in GameData.roster.size():
			if i == j:
				continue
			var b: Dictionary = GameData.roster[j]
			var p_pair: float = float(GameData._pair_dist(a, b, mutagen).get(pair_key, 0.0))
			var p_tier: float = float(GameData._tier_dist(a, b, mutagen).get(need_tier, 0.0))
			var cand: Array = [
				p_pair * p_tier, p_pair,
				int(a["tier"]) + int(b["tier"]),
				int(a["lvl"]) + int(b["lvl"]),
				int(a["uid"]), int(b["uid"]),
			]
			if GameData._is_better_recipe_candidate(cand, best):
				best = cand
	return [] if best.is_empty() else [int(best[4]), int(best[5])]


func test_rename_sanitise_limit_reset_and_persistence() -> void:
	eq(GameData.NICK_MAX, 16, "NICK_MAX is 16")
	var p: Dictionary = GameData.roster[0]
	var uid: int = int(p["uid"])
	var orig: String = str(p["name"])
	_roster_hits = 0
	GameData.roster_changed.connect(_on_roster_changed)

	ok(not GameData.rename(999999, "Пузик"), "unknown uid returns false")
	eq(_roster_hits, 0, "unknown uid does not emit roster_changed")

	ok(GameData.rename(uid, "  Вася\t  Кот-1'.,!@#_😊  "), "valid rename succeeds")
	eq(str(p["nick"]), "Вася Кот-1'.,", "sanitises symbols and collapses whitespace")
	eq(GameData.display_name(p), "Вася Кот-1'.,", "display_name uses nick")
	eq(_roster_hits, 1, "rename emits roster_changed")

	ok(GameData.rename(uid, "   123456789012345 999"), "long nick cut to NICK_MAX")
	ok(str(p["nick"]).length() <= GameData.NICK_MAX, "nick length <= NICK_MAX")
	eq(str(p["nick"]), "123456789012345", "trailing space after cut stripped")

	ok(GameData.rename(uid, "АБВГДЕЁЖЗИЙКЛМНОПРСТ"), "Cyrillic cut cleanly")
	eq(str(p["nick"]).length(), GameData.NICK_MAX, "exact NICK_MAX length")

	GameData.save_game()
	GameData.load_game()
	var loaded: Dictionary = GameData.get_by_uid(uid)
	eq(str(loaded["nick"]).length(), GameData.NICK_MAX, "nick persists across reload")

	ok(GameData.rename(uid, orig), "renaming to original name succeeds")
	eq(str(loaded["nick"]), "", "equal to creature name resets nick to empty")
	eq(GameData.display_name(loaded), orig, "display_name falls back to name")

	ok(GameData.rename(uid, "   !!!@@@   "), "only disallowed symbols resets nick")
	eq(str(loaded["nick"]), "", "symbols-only becomes empty nick")

	GameData.roster_changed.disconnect(_on_roster_changed)


func test_rename_old_saves_load_unchanged() -> void:
	# Stage 3 added nicks without a version bump; stage 5 bumped it to 3 (hybrid colour migration).
	eq(GameData.SAVE_VERSION, 3, "SAVE_VERSION is 3 (stage 5 recolour migration)")
	for fname: String in ["save_v0.json", "save_v1.json"]:
		var txt: String = FileAccess.get_file_as_string("res://tests/fixtures/" + fname)
		var f: FileAccess = FileAccess.open(GameData.save_path, FileAccess.WRITE)
		f.store_string(txt)
		f.close()
		GameData.load_game()
		ok(GameData.roster.size() > 0, "%s loads roster" % fname)
		for p_v in GameData.roster:
			var p: Dictionary = p_v
			eq(str(p.get("nick", "MISSING")), "", "%s creature has empty nick" % fname)
			eq(GameData.display_name(p), str(p["name"]), "%s display_name == name" % fname)


func test_battle_rules_uses_display_name() -> void:
	var a_p: Dictionary = GameData.roster[0]
	var d_p: Dictionary = GameData.roster[1]
	GameData.rename(int(a_p["uid"]), "Огонёк")
	GameData.rename(int(d_p["uid"]), "Капелька")
	var a: Dictionary = BattleRules.make_fighter(a_p)
	var d: Dictionary = BattleRules.make_fighter(d_p)
	var evs: Array = BattleRules.resolve_skill(a, d, skill("hoof"), make_rng(1))
	ok(not evs.is_empty(), "resolve_skill produced events")
	ok(str(evs[0]["text"]).find("Огонёк") != -1, "attack log uses display_name")
	d["status"] = "burn"
	d["status_turns"] = 2
	var eot: Array = BattleRules.end_of_turn(d, a, make_rng(2))
	ok(not eot.is_empty(), "end_of_turn produced dot event")
	ok(str(eot[0]["text"]).find("Капелька") != -1, "dot log uses display_name")
	var pl_team: Array = [a, d]
	var en_team: Array = [BattleRules.make_fighter(GameData.roster[2])]
	a["hp"] = 0
	var f_res: Dictionary = BattleRules.check_faints(pl_team, en_team, 0, 0)
	var sw: Array = f_res["events"]
	ok(not sw.is_empty(), "swap event emitted")
	ok(str(sw[0]["text"]).find("Капелька") != -1, "swap log uses display_name")


func test_mutate_preview_modes_and_affordability() -> void:
	var p: Dictionary = GameData.roster[0]
	p["muts"] = []
	GameData.custard = GameData.MUTATE_COST
	var pv0: Dictionary = GameData.mutate_preview(p)
	eq(int(pv0["cost"]), GameData.MUTATE_COST, "cost is MUTATE_COST")
	eq(bool(pv0["can_afford"]), true, "can afford with exact custard")
	eq(str(pv0["mode"]), "add", "0 muts -> add mode")
	eq(str(pv0["keep"]), "", "add mode keep is empty")
	eq(pv0["replace"], [], "add mode replace is empty")

	p["muts"] = ["horns"]
	var pv1: Dictionary = GameData.mutate_preview(p, 0)
	eq(str(pv1["mode"]), "add", "1 mut -> still add mode even with lock_idx")
	eq(str(pv1["keep"]), "", "1 mut keep is empty")
	eq(pv1["replace"], [], "1 mut replace is empty")

	p["muts"] = ["horns", "claws"]
	var pv2: Dictionary = GameData.mutate_preview(p, -1)
	eq(str(pv2["mode"]), "reroll_both", "2 muts no lock -> reroll_both")
	eq(str(pv2["keep"]), "", "reroll_both keep is empty")
	eq(pv2["replace"], ["horns", "claws"], "reroll_both replaces both")

	var pv_l0: Dictionary = GameData.mutate_preview(p, 0)
	eq(str(pv_l0["mode"]), "reroll_one", "lock 0 -> reroll_one")
	eq(str(pv_l0["keep"]), "horns", "lock 0 keeps muts[0]")
	eq(pv_l0["replace"], ["claws"], "lock 0 replaces muts[1]")

	var pv_l1: Dictionary = GameData.mutate_preview(p, 1)
	eq(str(pv_l1["mode"]), "reroll_one", "lock 1 -> reroll_one")
	eq(str(pv_l1["keep"]), "claws", "lock 1 keeps muts[1]")
	eq(pv_l1["replace"], ["horns"], "lock 1 replaces muts[0]")

	GameData.custard = GameData.MUTATE_COST - 1
	eq(bool(GameData.mutate_preview(p)["can_afford"]), false, "cannot afford below cost")


func test_mutate_existing_add_lock_distinct_and_cost() -> void:
	var p: Dictionary = GameData.roster[0]
	p["muts"] = []
	GameData.custard = GameData.MUTATE_COST - 1
	eq(GameData.mutate_existing(p), "", "refuses when short of custard")
	eq((p["muts"] as Array).size(), 0, "muts unchanged when short")
	eq(GameData.custard, GameData.MUTATE_COST - 1, "custard unchanged when short")

	GameData.custard = GameData.MUTATE_COST * 200
	var c0: int = GameData.custard
	var n1: String = GameData.mutate_existing(p)
	ok(n1 != "", "0 -> 1 returns name")
	eq((p["muts"] as Array).size(), 1, "added first mutation")
	eq(GameData.custard, c0 - GameData.MUTATE_COST, "spent MUTATE_COST")

	var n2: String = GameData.mutate_existing(p)
	ok(n2 != "", "1 -> 2 returns name")
	eq((p["muts"] as Array).size(), 2, "added second mutation")
	ok(str(p["muts"][0]) != str(p["muts"][1]), "two added mutations are distinct")

	for _i in 40:
		var old0: String = str(p["muts"][0])
		var old1: String = str(p["muts"][1])
		var nm: String = GameData.mutate_existing(p, -1)
		var muts: Array = p["muts"]
		eq(muts.size(), 2, "reroll_both always produces 2 mutations")
		ok(str(muts[0]) != str(muts[1]), "reroll_both mutations are distinct")
		ok(str(muts[0]) != old0 and str(muts[0]) != old1, "reroll_both m0 is new")
		ok(str(muts[1]) != old0 and str(muts[1]) != old1, "reroll_both m1 is new")
		eq(nm, str(GameData.get_mut(str(muts[0]))["n"]), "returns name of first new mut")

	for lock_idx: int in [0, 1]:
		for _i in 25:
			var old0: String = str(p["muts"][0])
			var old1: String = str(p["muts"][1])
			var keep_id: String = old0 if lock_idx == 0 else old1
			var nm: String = GameData.mutate_existing(p, lock_idx)
			var muts: Array = p["muts"]
			eq(muts.size(), 2, "reroll_one keeps 2 mutations")
			eq(str(muts[lock_idx]), keep_id, "locked mutation preserved at lock_idx")
			var new_id: String = str(muts[1 - lock_idx])
			ok(new_id != old0 and new_id != old1, "new mutation differs from both old")
			eq(nm, str(GameData.get_mut(new_id)["n"]), "returns name of the new mutation")


func test_sorted_roster_orders_and_filter() -> void:
	eq(GameData.SORT_KEYS, ["rarity", "level", "new"], "SORT_KEYS matches contract")
	GameData.roster = [
		_make_custom(10, 0, 1, 1, 2, 10),
		_make_custom(2, 0, 2, 2, 4, 15),
		_make_custom(5, 3, 4, 2, 4, 15),
		_make_custom(8, 1, 5, 3, 4, 12),
		_make_custom(1, 0, 6, 2, 4, 20),
		_make_custom(7, 2, 0, 0, 2, 20),
	]
	var by_rar: Array = GameData.sorted_roster("rarity")
	var rar_uids: Array = by_rar.map(func(x: Dictionary) -> int: return int(x["uid"]))
	eq(rar_uids, [8, 1, 2, 5, 10, 7], "rarity: rar desc, tier desc, lvl desc, uid asc")

	var by_lvl: Array = GameData.sorted_roster("level")
	var lvl_uids: Array = by_lvl.map(func(x: Dictionary) -> int: return int(x["uid"]))
	eq(lvl_uids, [1, 7, 2, 5, 8, 10], "level: lvl desc, rar desc, uid asc")

	var by_new: Array = GameData.sorted_roster("new")
	var new_uids: Array = by_new.map(func(x: Dictionary) -> int: return int(x["uid"]))
	eq(new_uids, [10, 8, 7, 5, 2, 1], "new: uid desc")

	var fire_only: Array = GameData.sorted_roster("new", 0)
	var fire_uids: Array = fire_only.map(func(x: Dictionary) -> int: return int(x["uid"]))
	eq(fire_uids, [10, 7, 2, 1], "el_filter=0 matches e1==0 or e2==0")

	var ref_check: Dictionary = fire_only[0]
	ref_check["lvl"] = 42
	eq(int(GameData.get_by_uid(10)["lvl"]), 42, "sorted_roster returns references into roster")


func test_breed_preview_pair_chances_and_existing_fields() -> void:
	var a: Dictionary = _make_custom(1, 0, 8, 3, 3, 25)
	var b: Dictionary = _make_custom(2, 8, 9, 3, 3, 25)
	for mutagen: bool in [false, true]:
		var pv: Dictionary = GameData.breed_preview(a, b, mutagen)
		for k: String in [
			"pairs", "pair_chances", "wild_chance", "tiers", "rarity",
			"supreme_key", "supreme_chance", "recipe_hint", "pity_left",
		]:
			ok(pv.has(k), "preview has key %s" % k)
		var pc: Dictionary = pv["pair_chances"]
		var total: float = 0.0
		for pk in pc:
			var parts: PackedStringArray = str(pk).split("_")
			eq(parts.size(), 2, "pair_chances key format lo_hi")
			ok(int(parts[0]) <= int(parts[1]), "pair_chances key ordered lo <= hi")
			var val: float = float(pc[pk])
			ok(val >= 0.0, "pair_chances value non-negative")
			total += val
		near(total, 1.0, 0.0001, "pair_chances sum to 1.0 (mutagen=%s)" % str(mutagen))
		eq(pc, GameData._pair_dist(a, b, mutagen), "pair_chances matches _pair_dist")
		eq(pv["tiers"], GameData._tier_dist(a, b, mutagen), "tiers matches _tier_dist")


func test_legend_progress() -> void:
	var key: String = "0_8_4"
	GameData.roster = [
		_make_custom(1, 0, 0, 0, 2, 12),
		_make_custom(2, 1, 2, 1, 2, 12),
	]
	var p0: Dictionary = GameData.legend_progress(key)
	eq(str(p0["key"]), key, "key echoed")
	eq(int(p0["e_lo"]), 0, "e_lo")
	eq(int(p0["e_hi"]), 8, "e_hi")
	eq(int(p0["need_tier"]), 4, "need_tier")
	eq(bool(p0["owned"]), false, "not owned yet")
	eq(int(p0["best_tier"]), -1, "no {0,8} pair -> best_tier -1")
	eq(int(p0["best_uid"]), -1, "no {0,8} pair -> best_uid -1")
	eq(bool(p0["has_lo"]), true, "has element 0")
	eq(bool(p0["has_hi"]), false, "lacks element 8")

	GameData.roster.append(_make_custom(3, 8, 0, 2, 3, 20))
	GameData.roster.append(_make_custom(4, 0, 8, 3, 3, 18))
	var p1: Dictionary = GameData.legend_progress(key)
	eq(bool(p1["has_hi"]), true, "now has element 8")
	eq(int(p1["best_tier"]), 3, "best_tier picks max tier")
	eq(int(p1["best_uid"]), 4, "best_uid points to best creature")
	eq(bool(p1["owned"]), false, "tier 3 non-supreme is not owned")

	GameData.roster.append(_make_custom(5, 0, 8, 4, 5, 45, true))
	var p2: Dictionary = GameData.legend_progress(key)
	eq(bool(p2["owned"]), true, "supreme in roster sets owned=true")
	eq(int(p2["best_tier"]), 4, "best_tier reaches 4")
	eq(int(p2["best_uid"]), 5, "best_uid updated to tier 4")

	var bad: Dictionary = GameData.legend_progress("99_99_4")
	eq(int(bad["e_lo"]), -1, "unknown key returns safe default")
	eq(bool(bad["owned"]), false, "unknown key owned=false")


func test_recipe_parents_crafted_and_exactness() -> void:
	var key: String = "0_8_4"
	# Lacks element 8 -> []
	GameData.roster = [
		_make_custom(1, 0, 0, 4, 4, 50),
		_make_custom(2, 1, 2, 4, 4, 50),
	]
	eq(GameData.recipe_parents(key), [], "missing e_hi returns []")

	# Single creature has both elements -> [] because need 2 distinct creatures
	GameData.roster = [_make_custom(1, 0, 8, 4, 4, 50)]
	eq(GameData.recipe_parents(key), [], "1-creature roster returns []")

	# Asymmetry test: pure (0,0) in slot A + mixed (8,2) in slot B beats reversed order
	GameData.roster = [
		_make_custom(10, 8, 2, 3, 3, 25),
		_make_custom(20, 0, 0, 3, 3, 25),
	]
	var asym: Array = GameData.recipe_parents(key, true)
	eq(asym, [20, 10], "prefers slot order maximising P(pair) under wild-element asymmetry")
	var pv: Dictionary = GameData.breed_preview(
		GameData.get_by_uid(int(asym[0])), GameData.get_by_uid(int(asym[1])), true
	)
	ok(float(pv["supreme_chance"]) > 0.0, "tier-3 pair has supreme_chance > 0")

	# Exactness vs O(N^2) brute force on a mixed 30-creature roster
	GameData.roster = []
	var rng: RandomNumberGenerator = make_rng(12345)
	for i in range(1, 31):
		var e1: int = [0, 8, rng.randi_range(0, 9)][rng.randi_range(0, 2)]
		var e2: int = [0, 8, rng.randi_range(0, 9)][rng.randi_range(0, 2)]
		var t: int = rng.randi_range(0, 4)
		var lv: int = rng.randi_range(10, 50)
		GameData.roster.append(_make_custom(i, e1, e2, t, 3, lv))
	for mutagen: bool in [true, false]:
		var got: Array = GameData.recipe_parents(key, mutagen)
		var want: Array = _brute_recipe_parents(key, mutagen)
		eq(got, want, "recipe_parents matches exact brute force (mutagen=%s)" % str(mutagen))
		eq(got.size(), 2, "returns two parents")
		ok(int(got[0]) != int(got[1]), "parents are distinct")
		var pa: Dictionary = GameData.get_by_uid(int(got[0]))
		var pb: Dictionary = GameData.get_by_uid(int(got[1]))
		var pv2: Dictionary = GameData.breed_preview(pa, pb, mutagen)
		ok(float(pv2["supreme_chance"]) > 0.0, "chosen high-tier pair has supreme_chance > 0")


func test_recipe_parents_performance_200() -> void:
	GameData.roster = []
	var rng: RandomNumberGenerator = make_rng(98765)
	for i in range(1, 201):
		var e1: int = rng.randi_range(0, 9)
		var e2: int = rng.randi_range(0, 9)
		var t: int = rng.randi_range(0, 4)
		var lv: int = rng.randi_range(1, 60)
		GameData.roster.append(_make_custom(i, e1, e2, t, rng.randi_range(1, 4), lv))
	var res: Array = []
	var runs_ms: Array = []
	var min_ms: float = 999999.0
	for _r in range(3):
		var t0: int = Time.get_ticks_usec()
		res = GameData.recipe_parents("8_9_4", true)
		var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		runs_ms.append(snappedf(elapsed_ms, 0.01))
		if elapsed_ms < min_ms:
			min_ms = elapsed_ms
	info("recipe_parents(200 creatures): min=%.2f ms, runs=%s -> %s" % [
		min_ms, str(runs_ms), str(res)
	])
	eq(res.size(), 2, "200-creature roster finds a pair")
	ok(int(res[0]) != int(res[1]), "200-creature pair distinct")
	ok(min_ms <= 20.0, "recipe_parents <= 20 ms on 200 creatures (min %.2f ms)" % min_ms)


func test_apply_recipe_and_lab_pair_changed_signal() -> void:
	_lab_hits = 0
	GameData.lab_pair_changed.connect(_on_lab_changed)

	var u0: int = int(GameData.roster[0]["uid"])
	var u1: int = int(GameData.roster[1]["uid"])
	var u2: int = int(GameData.roster[2]["uid"])
	ok(GameData.set_lab_slot(0, u0), "set_lab_slot 0 works")
	ok(GameData.set_lab_slot(1, u1), "set_lab_slot 1 works")
	eq(_lab_hits, 2, "set_lab_slot emits lab_pair_changed")
	ok(not GameData.set_lab_slot(1, u0), "duplicate lab slot rejected")
	eq(_lab_hits, 2, "rejected set_lab_slot does not emit")

	_lab_hits = 0
	ok(GameData.apply_recipe_to_lab("0_8_4"), "apply_recipe_to_lab succeeds")
	eq(_lab_hits, 1, "apply_recipe_to_lab emits lab_pair_changed")
	eq(GameData.lab_pair, GameData.recipe_parents("0_8_4"), "lab_pair updated to recipe_parents")

	var saved_pair: Array = GameData.lab_pair.duplicate()
	_lab_hits = 0
	ok(not GameData.apply_recipe_to_lab("invalid_key"), "invalid recipe returns false")
	eq(_lab_hits, 0, "failed apply_recipe_to_lab does not emit")
	eq(GameData.lab_pair, saved_pair, "lab_pair untouched on failure")

	_lab_hits = 0
	GameData.load_game()
	eq(_lab_hits, 1, "load_game emits lab_pair_changed")

	_lab_hits = 0
	GameData.new_game()
	eq(_lab_hits, 1, "new_game emits lab_pair_changed")

	_lab_hits = 0
	GameData.reset_progress()
	eq(_lab_hits, 1, "reset_progress emits lab_pair_changed")

	# Releasing a creature in lab_pair updates lab_pair and emits
	GameData.set_lab_slot(0, u2)
	_lab_hits = 0
	GameData.team.clear()
	GameData.release(u2)
	eq(_lab_hits, 1, "releasing lab parent emits lab_pair_changed")

	GameData.lab_pair_changed.disconnect(_on_lab_changed)


func test_apply_battle_result_fighters_agree_with_add_xp() -> void:
	var u0: int = int(GameData.team[0])
	var u1: int = int(GameData.team[1])
	var u2: int = int(GameData.team[2])
	var p0: Dictionary = GameData.get_by_uid(u0)
	var p1: Dictionary = GameData.get_by_uid(u1)
	var p2: Dictionary = GameData.get_by_uid(u2)
	GameData.rename(u0, "Звёздочка")
	p0["lvl"] = 12
	p0["xp"] = 280
	p1["lvl"] = 12
	p1["xp"] = 0
	p2["lvl"] = GameData.MAX_LVL
	p2["xp"] = 0

	var copies: Array = [p0.duplicate(true), p1.duplicate(true), p2.duplicate(true)]
	var res: Dictionary = GameData.apply_battle_result(true, [u0, u1, u2], [15, 15, 15], -1)
	ok(res.has("fighters"), "result includes fighters")
	var fighters: Array = res["fighters"]
	eq(fighters.size(), 3, "three fighters returned in team order")
	var xp_gain: int = int(res["xp"])
	for i in 3:
		var f: Dictionary = fighters[i]
		var copy: Dictionary = copies[i]
		var expected_uid: int = [u0, u1, u2][i]
		eq(int(f["uid"]), expected_uid, "fighter %d uid matches team order" % i)
		eq(str(f["name"]), GameData.display_name(copy), "fighter %d name uses display_name" % i)
		eq(int(f["xp_gain"]), xp_gain, "fighter %d xp_gain matches result xp" % i)
		eq(int(f["lvl_from"]), int(copy["lvl"]), "fighter %d lvl_from" % i)
		eq(int(f["xp_from"]), int(copy["xp"]), "fighter %d xp_from" % i)
		GameData.add_xp(copy, xp_gain)
		eq(int(f["lvl_to"]), int(copy["lvl"]), "fighter %d lvl_to agrees with add_xp" % i)
		eq(int(f["xp_to"]), int(copy["xp"]), "fighter %d xp_to agrees with add_xp" % i)
	eq(str(fighters[0]["name"]), "Звёздочка", "nicknamed fighter uses nick")


func test_settings_home_sort_and_filter_persistence() -> void:
	var s_cls: GDScript = load("res://scripts/settings.gd")
	var s1: Node = s_cls.new()
	s1.settings_path = "user://tests_stage3_missing.cfg"
	s1.load_settings()
	var def_sort: Variant = s1.get_value("home_sort")
	var def_filter: Variant = s1.get_value("home_filter")
	eq(typeof(def_sort), TYPE_STRING, "default home_sort is String")
	eq(typeof(def_filter), TYPE_INT, "default home_filter is int")
	eq(def_sort, "new", "default home_sort is 'new'")
	eq(def_filter, -1, "default home_filter is -1")
	s1.free()

	var s2: Node = s_cls.new()
	s2.settings_path = TEST_SETTINGS_PATH
	s2.load_settings()
	_settings_keys.clear()
	s2.changed.connect(_on_settings_changed)
	s2.set_value("home_sort", "level")
	s2.set_value("home_filter", 3)
	s2.set_value("home_sort", "bogus")
	s2.set_value("home_filter", 99)
	eq(s2.get_value("home_sort"), "level", "valid home_sort kept, invalid ignored")
	eq(s2.get_value("home_filter"), 3, "valid home_filter kept, invalid ignored")
	ok("home_sort" in _settings_keys, "home_sort emits changed")
	ok("home_filter" in _settings_keys, "home_filter emits changed")
	s2.free()

	var s3: Node = s_cls.new()
	s3.settings_path = TEST_SETTINGS_PATH
	s3.load_settings()
	var loaded_sort: Variant = s3.get_value("home_sort")
	var loaded_filter: Variant = s3.get_value("home_filter")
	eq(typeof(loaded_sort), TYPE_STRING, "reloaded home_sort is String")
	eq(typeof(loaded_filter), TYPE_INT, "reloaded home_filter is int")
	eq(loaded_sort, "level", "home_sort persists across reload")
	eq(loaded_filter, 3, "home_filter persists across reload")
	s3.free()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SETTINGS_PATH))
