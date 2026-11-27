extends "res://__smoke/smoke_base.gd"
## Stage 0 smoke, run 3: an old (version-less) save written by the ORIGINAL code must migrate.


func _ready() -> void:
	var src: String = FileAccess.get_file_as_string("res://__smoke/fixtures/legacy_save_v0.json")
	var legacy: Dictionary = JSON.parse_string(src)
	var f := FileAccess.open("user://tubbytopia_save.json", FileAccess.WRITE)
	f.store_string(src)
	f.close()
	GameData.load_game()

	check(GameData.roster.size() == (legacy["roster"] as Array).size(), "legacy roster kept")
	check(GameData.custard == int(legacy["custard"]), "legacy custard kept")
	check(GameData.night_mode == bool(legacy["night_mode"]), "legacy night_mode kept")
	check(GameData.team.size() == (legacy["team"] as Array).size(), "legacy team kept")
	var all_int: bool = true
	for p in GameData.roster:
		all_int = all_int and typeof(p["rar"]) == TYPE_INT and typeof(p["uid"]) == TYPE_INT
	check(all_int, "legacy numbers normalised to int")

	check(GameData.has_method("_migrate_save"), "GameData._migrate_save exists")
	check(GameData.has_method("_normalize_creature"), "GameData._normalize_creature exists")
	if GameData.has_method("_normalize_creature"):
		var raw: Dictionary = {"uid": 77.0, "name": "Тест", "e1": 3.0, "e2": 5.0, "rar": 1.0, "lvl": 9.0,
			"genes": [1.0, 2.0, 3.0, 4.0, 5.0]}
		var n: Dictionary = GameData.call("_normalize_creature", raw)
		check(typeof(n.get("rar")) == TYPE_INT and int(n["rar"]) == 1, "_normalize_creature: rar -> int")
		check(typeof(n.get("uid")) == TYPE_INT and int(n["uid"]) == 77, "_normalize_creature: uid -> int")
		check(n.has("muts") and n.has("pass") and n.has("tier"), "_normalize_creature fills defaults")
		var genes_ok: bool = true
		for g in n.get("genes", []):
			genes_ok = genes_ok and typeof(g) == TYPE_INT
		check(genes_ok, "_normalize_creature: genes -> int")

	GameData.save_game()
	var saved: Dictionary = read_save()
	check(int(saved.get("version", -1)) == int(script_const(GameData, "SAVE_VERSION", -2)), "migrated save rewritten with version")

	var main = await spawn_main()
	for tab in TABS:
		main._show_tab(tab)
		await frames(3)
		check(main.current_tab == tab, "tab opens with migrated save: " + tab)
	finish()
