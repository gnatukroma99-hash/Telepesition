extends "res://tests/test_case.gd"
## Save version 2: migration of real old saves (v0 = original code, v1 = stage 0) and a round trip.


func _load_text(txt: String) -> void:
	var f := FileAccess.open(GameData.save_path, FileAccess.WRITE)
	f.store_string(txt)
	f.close()
	GameData.load_game()


func _fixture(file_name: String) -> Dictionary:
	var txt: String = FileAccess.get_file_as_string("res://tests/fixtures/" + file_name)
	_load_text(txt)
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}


func _written() -> Dictionary:
	GameData.save_game()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GameData.save_path))
	return parsed if parsed is Dictionary else {}


func test_tests_use_their_own_save() -> void:
	ok(GameData.save_path != GameData.SAVE_PATH, "tests never write the player's save")
	eq(GameData.SAVE_VERSION, 2, "save version 2")


func test_migrate_v0() -> void:
	var old: Dictionary = _fixture("save_v0.json")
	eq(GameData.roster.size(), (old["roster"] as Array).size(), "roster kept")
	eq(GameData.custard, int(old["custard"]), "custard kept")
	eq(GameData.night_mode, bool(old["night_mode"]), "night mode kept")
	eq(GameData.trials_done, [], "no trials yet")
	eq(GameData.pity_count, 0, "pity starts at 0")
	var s: Dictionary = _written()
	eq(int(s.get("version", -1)), 2, "rewritten as version 2")
	ok(s.has("trials_done") and s.has("pity_count"), "new fields saved")


func test_migrate_v1() -> void:
	var old: Dictionary = _fixture("save_v1.json")
	eq(GameData.roster.size(), 12, "12 creatures")
	eq(GameData.custard, 742, "custard kept")
	eq(GameData.night_mode, false, "day mode kept")
	eq(GameData.team.size(), 2, "team of two kept")
	for u in GameData.team:
		ok(not GameData.get_by_uid(int(u)).is_empty(), "team uid exists")
	ok(int(GameData.lab_pair[0]) != int(GameData.lab_pair[1]), "lab pair distinct")
	eq(GameData.wins, int(old.get("wins", 0)), "wins kept")
	eq(int(GameData.roster[0]["xp"]), 50, "xp kept")


func test_broken_team_and_lab_repaired() -> void:
	var d: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string("res://tests/fixtures/save_v1.json")
	)
	var r: Array = d["roster"]
	d["team"] = [r[0]["uid"], 424242, r[1]["uid"], r[2]["uid"], r[3]["uid"]]
	d["lab_pair"] = [r[0]["uid"], r[0]["uid"]]
	_load_text(JSON.stringify(d))
	ok(not (424242 in GameData.team), "unknown team uid dropped")
	ok(GameData.team.size() <= 3, "team trimmed to 3 (%d)" % GameData.team.size())
	ok(int(GameData.lab_pair[0]) != int(GameData.lab_pair[1]), "lab pair made distinct")


func test_round_trip_v2() -> void:
	var p: Dictionary = GameData.roster[0]
	GameData.add_xp(p, 400)
	GameData.trials_done = [0, 1]
	GameData.pity_count = 7
	GameData.custard = 1234
	var lvl: int = int(p["lvl"])
	var xp: int = int(p["xp"])
	GameData.save_game()
	GameData.custard = 1
	GameData.trials_done = []
	GameData.pity_count = 0
	GameData.load_game()
	eq(GameData.custard, 1234, "custard restored")
	eq(GameData.trials_done, [0, 1], "trials restored")
	eq(GameData.pity_count, 7, "pity restored")
	var q: Dictionary = GameData.get_by_uid(int(p["uid"]))
	eq(int(q["lvl"]), lvl, "level restored")
	eq(int(q["xp"]), xp, "xp restored")
