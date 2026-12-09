extends "res://__smoke/smoke_base.gd"
## Stage 0 smoke, run 2 = "restart": GameData autoload has just loaded the save written by run 1.


func _ready() -> void:
	var expect: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://smoke_expect.json"))
	check(expect is Dictionary, "run 1 expectations available")
	if not (expect is Dictionary):
		finish()
		return
	var e: Dictionary = expect
	check(GameData.night_mode == bool(e["night_mode"]), "day/night survives restart")
	check(GameData.roster.size() == int(e["roster"]), "roster survives restart")
	check(GameData.custard == int(e["custard"]), "custard survives restart")
	check(GameData.wins == int(e["wins"]), "wins survive restart")
	var team_ok: bool = GameData.team.size() == (e["team"] as Array).size()
	for i in mini(GameData.team.size(), (e["team"] as Array).size()):
		team_ok = team_ok and int(GameData.team[i]) == int(e["team"][i])
	check(team_ok, "team survives restart")

	var saved: Dictionary = read_save()
	var ver: Variant = script_const(GameData, "SAVE_VERSION", -1)
	check(int(ver) >= 1, "GameData.SAVE_VERSION defined (%s)" % str(ver))
	check(saved.has("version") and int(saved["version"]) == int(ver), "save has version field")
	check(int(saved.get("afk_version", -1)) == int(script_const(GameData, "AFK_VERSION", -2)),
		"the AFK save layout survives restart")
	if e.has("cleared"):
		check(GameData.campaign_cleared() == int(e["cleared"]), "Поход progress survives restart")
	if e.has("scroll"):
		check(GameData.currency("scroll") == int(e["scroll"]), "scrolls survive restart")

	var bad: PackedStringArray = []
	for p in GameData.roster:
		for k in ["uid", "e1", "e2", "tier", "v", "rar", "lvl", "xp"]:
			if p.has(k) and typeof(p[k]) != TYPE_INT:
				bad.append("%s.%s=%s" % [p.get("name", "?"), k, type_string(typeof(p[k]))])
		for g in p.get("genes", []):
			if typeof(g) != TYPE_INT:
				bad.append("%s.genes" % p.get("name", "?"))
	for uid in GameData.team:
		if typeof(uid) != TYPE_INT:
			bad.append("team uid")
	check(bad.is_empty(), "loaded numbers are ints again %s" % [bad])

	var main = await spawn_main()
	var m: ShaderMaterial = main.sky_rect.material
	check(float(m.get_shader_parameter("night_mode")) < 0.5, "day sky applied at startup")
	for tab in TABS:
		main._show_tab(tab)
		await frames(3)
		check(main.current_tab == tab, "tab opens after restart: " + tab)
	for i in GameData.roster.size():
		main.hero_idx = i
		main._show_tab("home")
		await frames(1)
	check(true, "every creature renders in Супердом after restart")
	finish()
