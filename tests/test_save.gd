extends "res://tests/test_case.gd"
## AFK save (user://afk_save.json, "afk_version" 1 + the "afk" block): a save without afk_version
## (the main game's) starts a fresh AFK game; an AFK save normalises its creatures (older fixtures
## with afk_version are migrated like before) and round-trips.


func _load_text(txt: String) -> void:
	var f := FileAccess.open(GameData.save_path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()
	GameData.load_game()


## A fixture as an AFK save (afk_version added) loaded into GameData; returns the fixture.
func _afk_fixture(file_name: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/" + file_name)
	)
	var d: Dictionary = parsed if parsed is Dictionary else {}
	d["afk_version"] = GameData.AFK_VERSION
	_load_text(JSON.stringify(d))
	return d


func _written() -> Dictionary:
	GameData.save_game()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameData.save_path))
	return parsed if parsed is Dictionary else {}


func test_tests_use_their_own_save() -> void:
	ok(GameData.save_path != GameData.SAVE_PATH, "tests never write the player's save")
	eq(GameData.SAVE_PATH, "user://afk_save.json", "the AFK save file")
	eq(GameData.AFK_VERSION, 1, "AFK save layout 1")
	var s: Dictionary = _written()
	eq(int(s.get("afk_version", -1)), 1, "written with afk_version")
	ok(s.get("afk") is Dictionary, "the afk block is written")


func test_main_game_saves_start_fresh() -> void:
	for fixture in ["save_v0.json", "save_v1.json", "save_v2.json"]:
		_load_text(FileAccess.get_file_as_string("res://tests/fixtures/" + fixture))
		eq(GameData.roster.size(), GameData.START_FOUNDERS.size(), "%s: fresh roster" % fixture)
		eq(GameData.campaign_cleared(), 0, "%s: fresh Поход" % fixture)
		eq(GameData.tutorial_step, 0, "%s: the tutorial starts" % fixture)


func test_afk_save_normalises_creatures() -> void:
	var old: Dictionary = _afk_fixture("save_v1.json")
	eq(GameData.roster.size(), (old["roster"] as Array).size(), "roster kept")
	eq(GameData.custard, int(old["custard"]), "custard kept")
	eq(GameData.team.size(), 2, "team of two kept")
	for u in GameData.team:
		ok(not GameData.get_by_uid(int(u)).is_empty(), "team uid exists")
	for p: Dictionary in GameData.roster:
		eq(int(p["stars"]), AfkRules.stars_of(p), "stars filled in")
		ok(int(p["lvl"]) >= 1 and int(p["lvl"]) <= GameData.MAX_LVL, "level in range")
	eq(GameData.currency("scroll"), 0, "a missing afk block is an empty wallet")


func test_old_palette_migration_still_runs() -> void:
	_afk_fixture("save_v2.json")
	var palette: Dictionary = HybridPalette.palette(0, 2, 0)
	var got: Dictionary = GameData.roster[1]
	for key in palette:
		eq(got.get(key), palette[key], "v2 hybrid recoloured: %s" % key)
	var saved: Dictionary = _written()
	_load_text(JSON.stringify(saved))
	eq(_written(), saved, "reload is idempotent")


func test_broken_team_repaired() -> void:
	var d: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/save_v1.json")
	)
	var r: Array = d["roster"]
	d["afk_version"] = GameData.AFK_VERSION
	d["team"] = [r[0]["uid"], 424242, r[1]["uid"], r[2]["uid"], r[3]["uid"]]
	_load_text(JSON.stringify(d))
	ok(not (424242 in GameData.team), "unknown team uid dropped")
	ok(GameData.team.size() <= 3, "team trimmed to 3 (%d)" % GameData.team.size())


func test_round_trip() -> void:
	GameData.grant({"exp": 9000, "custard": 9000, "crystal": 77})
	var p: Dictionary = GameData.roster[0]
	GameData.level_up(int(p["uid"]), 6)
	GameData.summon("normal", 10)
	GameData.apply_stage_result(true, {})
	GameData.custard = 1234
	var lvl: int = int(p["lvl"])
	var crystals: int = GameData.currency("crystal")
	var pity: int = int(GameData.afk.pity["normal"])
	GameData.save_game()
	GameData.custard = 1
	GameData.afk = AfkState.new()
	GameData.load_game()
	eq(GameData.custard, 1234, "custard restored")
	eq(GameData.currency("crystal"), crystals, "crystals restored")
	eq(GameData.campaign_cleared(), 1, "Поход restored")
	eq(int(GameData.afk.pity["normal"]), pity, "pity restored")
	eq(int(GameData.get_by_uid(int(p["uid"]))["lvl"]), lvl, "level restored")
