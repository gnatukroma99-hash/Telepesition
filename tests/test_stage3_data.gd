extends "res://tests/test_case.gd"
## Stage 3 data API tests: rename, mutate preview & locks (AFK: paid in crystals), sorted_roster,
## BattleRules display_name and Settings home_sort / home_filter persistence.

const TEST_SETTINGS_PATH: String = "user://tests_stage3_settings.cfg"

var _roster_hits: int = 0
var _settings_keys: Array = []


func _set_crystals(n: int) -> void:
	GameData.afk.wallet["crystal"] = n


func _on_roster_changed() -> void:
	_roster_hits += 1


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
		var d: Dictionary = JSON.parse_string(
			FileAccess.get_file_as_string("res://tests/fixtures/" + fname)
		)
		d["afk_version"] = GameData.AFK_VERSION
		var f: FileAccess = FileAccess.open(GameData.save_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(d))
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
	_set_crystals(GameData.MUTATE_COST)
	var pv0: Dictionary = GameData.mutate_preview(p)
	eq(int(pv0["cost"]), GameData.MUTATE_COST, "cost is MUTATE_COST")
	eq(bool(pv0["can_afford"]), true, "can afford with exact crystals")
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

	_set_crystals(GameData.MUTATE_COST - 1)
	eq(bool(GameData.mutate_preview(p)["can_afford"]), false, "cannot afford below cost")


func test_mutate_existing_add_lock_distinct_and_cost() -> void:
	var p: Dictionary = GameData.roster[0]
	p["muts"] = []
	_set_crystals(GameData.MUTATE_COST - 1)
	eq(GameData.mutate_existing(p), "", "refuses when short of crystals")
	eq((p["muts"] as Array).size(), 0, "muts unchanged when short")
	eq(GameData.currency("crystal"), GameData.MUTATE_COST - 1, "crystals unchanged when short")

	_set_crystals(GameData.MUTATE_COST * 200)
	var c0: int = GameData.currency("crystal")
	var n1: String = GameData.mutate_existing(p)
	ok(n1 != "", "0 -> 1 returns name")
	eq((p["muts"] as Array).size(), 1, "added first mutation")
	eq(GameData.currency("crystal"), c0 - GameData.MUTATE_COST, "spent MUTATE_COST crystals")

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
