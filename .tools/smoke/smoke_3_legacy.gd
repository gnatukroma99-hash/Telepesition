extends "res://__smoke/smoke_base.gd"
## Smoke run 3 (AFK): a save of the main game (no "afk_version") put into the AFK save slot starts a fresh
## AFK game; an AFK save loads back unchanged; creature normalisation still turns JSON floats into ints.


func _ready() -> void:
	var src: String = FileAccess.get_file_as_string("res://__smoke/fixtures/legacy_save_v0.json")
	var f := FileAccess.open(GameData.save_path, FileAccess.WRITE)
	f.store_string(src)
	f.close()
	GameData.load_game()

	var founders: Array = script_const(GameData, "START_FOUNDERS", [])
	check(GameData.roster.size() == founders.size(), "a main-game save starts a fresh AFK roster")
	check(GameData.campaign_cleared() == 0, "fresh Поход")
	check(GameData.currency("scroll") == int(AfkRules.START_WALLET["scroll"]), "fresh wallet")

	GameData.summon("normal", 10)
	GameData.apply_stage_result(true, {})
	GameData.save_game()
	var n: int = GameData.roster.size()
	var crystals: int = GameData.currency("crystal")
	GameData.roster.clear()
	GameData.afk = AfkState.new()
	GameData.load_game()
	check(GameData.roster.size() == n, "an AFK save reloads its roster")
	check(GameData.campaign_cleared() == 1, "an AFK save reloads the Поход")
	check(GameData.currency("crystal") == crystals, "an AFK save reloads the wallet")

	check(GameData.has_method("_migrate_save"), "GameData._migrate_save exists")
	check(GameData.has_method("_normalize_creature"), "GameData._normalize_creature exists")
	if GameData.has_method("_normalize_creature"):
		var raw: Dictionary = {"uid": 77.0, "name": "Тест", "e1": 3.0, "e2": 5.0, "rar": 1.0, "lvl": 9.0,
			"genes": [1.0, 2.0, 3.0, 4.0, 5.0]}
		var nc: Dictionary = GameData.call("_normalize_creature", raw)
		check(typeof(nc.get("rar")) == TYPE_INT and int(nc["rar"]) == 1, "_normalize_creature: rar -> int")
		check(typeof(nc.get("uid")) == TYPE_INT and int(nc["uid"]) == 77, "_normalize_creature: uid -> int")
		check(nc.has("muts") and nc.has("pass") and nc.has("tier"), "_normalize_creature fills defaults")
		check(int(nc.get("stars", 0)) == AfkRules.start_stars(1), "_normalize_creature fills stars")
		var genes_ok: bool = true
		for g in nc.get("genes", []):
			genes_ok = genes_ok and typeof(g) == TYPE_INT
		check(genes_ok, "_normalize_creature: genes -> int")

	var saved: Dictionary = read_save()
	check(int(saved.get("afk_version", -1)) == int(script_const(GameData, "AFK_VERSION", -2)),
		"the save carries afk_version")

	var main = await spawn_main()
	for tab in TABS:
		main._show_tab(tab)
		await frames(3)
		check(main.current_tab == tab, "tab opens with the AFK save: " + tab)
	finish()
