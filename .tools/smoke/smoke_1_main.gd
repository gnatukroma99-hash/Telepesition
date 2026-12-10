extends "res://__smoke/smoke_base.gd"
## Stage 0 smoke, run 1 (fresh user://): tabs, normal battle, practice battle, mid-battle tab switch,
## breeding through the Lab button, statuses in Russian, fx centering, day mode saved.

var tech_re := RegEx.create_from_string("(?i)godot|shader|\\brig\\b")
## Custard paid by achievements (stage 6В: they pay the moment they unlock) since the last reset.
var ach_custard: int = 0


func _ready() -> void:
	Engine.time_scale = 6.0
	GameData.afk.auto_battle = false
	GameData.achievement_unlocked.connect(
		func(id: String) -> void:
			ach_custard += int(GameData.resolve_reward(Achievements.reward(id)).get("custard", 0))
	)
	check(not GameData.roster.is_empty(), "new game has a roster")
	var main = await spawn_main()
	check(main.has_method("_apply_sky"), "main has _apply_sky()")

	for tab in TABS:
		main._show_tab(tab)
		await frames(4)
		check(main.current_tab == tab, "tab opens: " + tab)
		var tech: PackedStringArray = []
		for t in ui_texts(main):
			if tech_re.search(t) != null:
				tech.append(t)
		check(tech.is_empty(), "no tech words on tab %s %s" % [tab, tech])

	await _test_statuses(main)
	await _test_normal_battle(main)
	await _test_practice_battle(main)
	await _test_tab_switch_mid_battle(main)
	await _test_summon(main)
	await _test_fx(main)
	_test_day_mode(main)

	var expect: Dictionary = {
		"roster": GameData.roster.size(), "custard": GameData.custard, "wins": GameData.wins,
		"night_mode": GameData.night_mode, "team": GameData.team,
	}
	var f := FileAccess.open("user://smoke_expect.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(expect))
	f.close()
	# Real node leaks = orphans (nodes outside the tree that nobody frees) after all screens were rebuilt.
	main.queue_free()
	await wait(3.0)
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > 0:
		Node.print_orphan_nodes()
	check(orphans == 0, "no orphan nodes after closing Main (%d)" % orphans)
	finish()


func _start_prep_battle(main) -> void:
	main._show_tab("campaign")
	await frames(3)
	var fight_btns: Array[Button] = find_buttons(main, "В бой")
	check(not fight_btns.is_empty(), "arena prep shows «В бой» button")
	if not fight_btns.is_empty():
		fight_btns[0].pressed.emit()
		await frames(3)


func _test_statuses(main) -> void:
	await _start_prep_battle(main)
	var arena = main.arena
	check(arena != null, "battle started from prep for status test")
	if arena == null:
		return
	var names: Dictionary = {}
	for st in ["burn", "stun", "freeze", "curse"]:
		arena.pl_team[arena.pi]["status"] = st
		arena.en_team[arena.ei]["status"] = st
		arena._refresh_stage()
		var txt: String = (arena.pl_hp_lbl as Label).text + " | " + (arena.en_hp_lbl as Label).text
		names[st] = txt
		check(txt.find(st) == -1, "status '%s' shown in Russian: %s" % [st, txt])
	for st in ["burn", "stun", "freeze", "curse"]:
		arena.pl_team[arena.pi]["status"] = ""
		arena.en_team[arena.ei]["status"] = ""
	arena._refresh_stage()


func _test_normal_battle(main) -> void:
	main._show_tab("home")
	await frames(2)
	main._show_tab("campaign")
	await frames(3)
	var shown_enemies: Array = GameData.campaign_enemies()
	var fight_btns: Array[Button] = find_buttons(main, "В бой")
	check(not fight_btns.is_empty(), "normal battle: «В бой» button on map")
	if fight_btns.is_empty():
		return
	fight_btns[0].pressed.emit()
	await frames(3)
	check(main.arena != null, "normal battle launches from map")
	if main.arena == null:
		return
	check(
		main.arena.en_team.size() == shown_enemies.size(),
		"battle starts with exact shown enemy count (%d vs %d)"
		% [main.arena.en_team.size(), shown_enemies.size()]
	)
	var c0: int = GameData.custard
	var w0: int = GameData.wins
	ach_custard = 0
	var res: Dictionary = await autoplay(main.arena)
	print("SMOKE info: normal battle ", res)
	check(not bool(res.get("timed_out", true)), "normal battle reaches the end")
	check(int(res["emits"]) == 1, "battle_finished emitted exactly once (got %d)" % int(res["emits"]))
	check(not bool(res["english_status"]), "no English status ids during battle")
	check(
		GameData.custard == c0 + int(res["reward"]) + ach_custard,
		"normal battle pays its reward (+ achievements %d)" % ach_custard
	)
	check(GameData.wins == w0 + (1 if bool(res["won"]) else 0), "wins counter matches result")
	var formatted_c: String = CurrencyRow.format_amount(GameData.custard)
	var hud_txt: String = (main.custard_lbl as Label).text
	check(
		hud_txt.find(formatted_c) != -1 or hud_txt.find(str(GameData.custard)) != -1,
		"HUD custard updated after battle"
	)


func _test_practice_battle(main) -> void:
	main._show_tab("supremes")
	await frames(3)
	var sup_scr: ScreenBase = main.get_screen("supremes")
	var btns: Array[Button] = find_buttons(main, "Тренировочный бой")
	if btns.is_empty():
		btns = find_buttons(main, "Тест-бой")
	if btns.is_empty() and sup_scr != null and sup_scr.has_method("open_detail"):
		sup_scr.call("open_detail", "2_6_4")
		await frames(3)
		btns = find_buttons(main, "Тренировочный бой")
	if btns.is_empty():
		btns = find_buttons(main, "бой")
	check(not btns.is_empty(), "practice battle button exists in «Высш. леги»")
	if btns.is_empty():
		return
	var c0: int = GameData.custard
	var w0: int = GameData.wins
	btns[0].pressed.emit()
	await frames(3)
	var res: Dictionary = await autoplay(main.arena)
	print("SMOKE info: practice battle ", res)
	check(not bool(res.get("timed_out", true)), "practice battle reaches the end")
	check(int(res["emits"]) == 1, "practice battle_finished emitted once (got %d)" % int(res["emits"]))
	check(int(res["reward"]) == 0, "practice reward is 0 (got %d)" % int(res["reward"]))
	check(GameData.custard == c0, "practice battle does not pay custard (%d -> %d)" % [c0, GameData.custard])
	check(GameData.wins == w0, "practice battle does not change wins")
	var fmt_c: String = CurrencyRow.format_amount(GameData.custard)
	var hud_p: String = (main.custard_lbl as Label).text
	check(
		hud_p.find(fmt_c) != -1 or hud_p.find(str(GameData.custard)) != -1,
		"HUD custard correct after practice"
	)


func _test_tab_switch_mid_battle(main) -> void:
	# Errors from coroutines on freed nodes show up as SCRIPT ERROR lines (check.ps1 fails on them).
	main._show_tab("home")
	await frames(2)
	await _start_prep_battle(main)
	var arena = main.arena
	if arena == null:
		return
	for i in 5:
		arena._on_player_skill(pick_skill(arena))  # rapid taps: only the first may act
	await frames(2)
	main._show_tab("home")
	await wait(4.0)
	await _start_prep_battle(main)
	await frames(2)
	main._show_tab("supremes")
	await wait(2.0)
	check(main.current_tab == "supremes", "UI alive after leaving a battle mid-turn")


func _test_summon(main) -> void:
	main._show_tab("summon")
	await frames(3)
	var n0: int = GameData.roster.size()
	var s0: int = GameData.currency("scroll")
	var pulled: Array[Dictionary] = GameData.summon("normal", 1)
	await frames(3)
	check(pulled.size() == 1, "summon x1 returns 1 pet")
	check(GameData.roster.size() == n0 + 1, "summon adds a creature (%d -> %d)" % [n0, GameData.roster.size()])
	check(GameData.currency("scroll") == s0 - 1, "summon spends 1 scroll")
	var child: Dictionary = GameData.roster[GameData.roster.size() - 1]
	for k in ["uid", "name", "e1", "e2", "tier", "rar", "lvl", "pass"]:
		check(child.has(k), "summoned pet has field " + k)
	main._show_tab("home")
	await frames(3)


func _test_fx(main) -> void:
	var fx = main.fx
	var marker := Vector2(400, 300)
	var before: int = find_all(fx, "Label").size()
	fx.pop_text(marker, "-77", Color.WHITE, false)
	await frames(2)
	var labels: Array[Node] = find_all(fx, "Label")
	check(labels.size() > before, "pop_text creates/uses a label")
	if labels.size() > before:
		var lbl: Label = labels[labels.size() - 1]
		var center: Vector2 = lbl.global_position + lbl.size * 0.5
		check(absf(center.x - marker.x) < 4.0, "damage number centred on X (centre %s, target %s)" % [center, marker])
	var panels_before: Array[Node] = find_all(fx, "Control")
	fx.show_mega_seal("Проверка", Color("#f59e0b"))
	await frames(3)
	var newest: Control = null
	for n in find_all(fx, "Control"):
		if not panels_before.has(n) and (n is PanelContainer or n is Panel):
			newest = n
	check(newest != null, "mega seal panel created")
	if newest != null:
		check(newest.pivot_offset.distance_to(newest.size * 0.5) < 1.5,
			"cut-in pivot at centre (pivot %s, size %s)" % [newest.pivot_offset, newest.size])
	await wait(2.5)


func _test_day_mode(main) -> void:
	if not GameData.night_mode:
		main._toggle_night()
	var m: ShaderMaterial = main.sky_rect.material
	check(float(m.get_shader_parameter("night_mode")) > 0.5, "night sky param at night")
	main._toggle_night()
	check(not GameData.night_mode, "toggle switches to day")
	check(float(m.get_shader_parameter("night_mode")) < 0.5, "day sky param after toggle")
	var saved: Dictionary = read_save()
	check(saved.has("night_mode") and not bool(saved["night_mode"]), "day mode written to the save")
