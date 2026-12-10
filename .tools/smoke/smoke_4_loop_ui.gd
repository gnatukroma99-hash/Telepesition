extends "res://__smoke/smoke_base.gd"
## Loop UI smoke (AFK): team block, release with confirmation, a summon, a Поход battle and its
## result, empty team. Drives the real buttons.


func _ready() -> void:
	Engine.time_scale = 6.0
	# A check run shares user:// between steps: start from the AFK start, not a save left by smoke_2/3.
	GameData.new_game()
	GameData.summon("normal", 1)
	var main = await spawn_main()
	await _test_team_buttons(main)
	await _test_release(main)
	await _test_summon(main)
	await _test_campaign_results(main)
	await _test_empty_team(main)
	finish()


func _idx_of(pred: Callable) -> int:
	for i in GameData.roster.size():
		if pred.call(GameData.roster[i]):
			return i
	return -1


func _show_hero(main, idx: int) -> void:
	main._show_tab("home")
	await frames(2)
	var home_scr: ScreenBase = main.get_screen("home")
	var known: bool = idx >= 0 and idx < GameData.roster.size()
	if known and home_scr != null and home_scr.has_method("select_uid"):
		home_scr.call("select_uid", int(GameData.roster[idx]["uid"]))
	else:
		main.hero_idx = idx
	await frames(3)


func _press(btn: Button) -> void:
	btn.pressed.emit()
	await frames(3)


func _test_team_buttons(main) -> void:
	var out_i: int = _idx_of(func(p): return not GameData.is_in_team(int(p["uid"])))
	await _show_hero(main, out_i)
	var add_full: Array[Button] = find_buttons(main, "В команду")
	var full_txt: Array[Button] = find_buttons(main, "Команда заполнена")
	if full_txt.is_empty():
		full_txt = find_buttons(main, "Команда полная")
	var blocked: bool = not full_txt.is_empty() or (not add_full.is_empty() and add_full[0].disabled)
	check(blocked, "«В команду» blocked when the team is full")
	var in_i: int = _idx_of(func(p): return GameData.is_in_team(int(p["uid"])))
	var member: int = int(GameData.roster[in_i]["uid"])
	await _show_hero(main, in_i)
	var rm: Array[Button] = find_buttons(main, "Убрать из команды")
	check(not rm.is_empty(), "«Убрать из команды» on a team member")
	if not rm.is_empty():
		await _press(rm[0])
		check(not GameData.is_in_team(member), "removed from the team")
	await _show_hero(main, out_i)
	var add: Array[Button] = find_buttons(main, "В команду")
	check(not add.is_empty() and not add[0].disabled, "«В команду» enabled with a free slot")
	if not add.is_empty():
		await _press(add[0])
		check(GameData.is_in_team(int(GameData.roster[out_i]["uid"])), "added to the team")
	var order0: Array = GameData.team.duplicate()
	var later: Array[Button] = []
	for b in find_buttons(main, "Позже"):
		if not b.disabled:
			later.append(b)
	check(not later.is_empty(), "«Позже» buttons in the team block")
	if not later.is_empty():
		await _press(later[0])
		check(GameData.team != order0, "team order changed")
	if not GameData.is_in_team(member):
		GameData.team_add(member)


func _test_release(main) -> void:
	var in_i: int = _idx_of(func(p): return GameData.is_in_team(int(p["uid"])))
	await _show_hero(main, in_i)
	var rel_team: Array[Button] = find_buttons(main, "Отпустить")
	check(rel_team.is_empty() or rel_team[0].disabled, "team member can't be released")
	var out_i: int = _idx_of(func(p): return not GameData.is_in_team(int(p["uid"])))
	var uid: int = int(GameData.roster[out_i]["uid"])
	await _show_hero(main, out_i)
	var rel: Array[Button] = find_buttons(main, "Отпустить")
	check(not rel.is_empty() and not rel[0].disabled, "«Отпустить» enabled for an outsider")
	if rel.is_empty():
		return
	var n: int = GameData.roster.size()
	var c0: int = GameData.currency("crystal")
	await _press(rel[0])
	var dlg: ConfirmationDialog = null
	for d in find_all(get_tree().root, "ConfirmationDialog"):
		if (d as ConfirmationDialog).visible:
			dlg = d
	check(dlg != null, "confirmation dialog shown")
	check(GameData.roster.size() == n, "nothing released before confirming")
	if dlg == null:
		return
	check(dlg.get_ok_button().text.find("Отпустить") != -1, "OK button «Отпустить»")
	dlg.confirmed.emit()
	await frames(3)
	check(GameData.roster.size() == n - 1, "released after confirming")
	check(GameData.get_by_uid(uid).is_empty(), "uid gone")
	check(GameData.currency("crystal") > c0, "refund paid (crystals for a level-1 pet)")
	await wait(1.3)
	check(main.top_bar.get_displayed_custard() == GameData.custard, "HUD settles on the balance")


func _test_summon(main) -> void:
	main._show_tab("summon")
	await frames(3)
	var texts: String = " | ".join(ui_texts(main))
	check(texts.find("не позже") != -1, "the summon screen shows the guarantee counter")
	var lab_scr: ScreenBase = main.get_screen("summon")
	lab_scr.call("select_banner", "normal")
	var x1: Button = lab_scr.call("get_summon_button", 1)
	check(x1 != null and x1.is_visible_in_tree() and not x1.disabled,
		"«Призыв ×1» is ready with scrolls")
	if x1 == null:
		return
	var n: int = GameData.roster.size()
	await _press(x1)
	await wait(0.3)
	check(GameData.roster.size() == n + 1, "a summon adds a pet")
	var reveal: RevealOverlay = lab_scr.call("get_reveal_overlay")
	check(reveal != null and reveal.is_open(), "the new pet is revealed")
	if reveal != null:
		reveal.skip_to_result()
		reveal.close()
	await frames(2)


func _test_campaign_results(main) -> void:
	main._show_tab("campaign")
	await frames(3)
	check(main.arena == null, "the Поход opens on the map (no auto-start)")
	var fight_btns: Array[Button] = find_buttons(main, "В бой")
	check(not fight_btns.is_empty() and not fight_btns[0].disabled, "«В бой» enabled on the map")
	if fight_btns.is_empty():
		return
	for p: Dictionary in GameData.team_units():
		p["lvl"] = 30
	var cleared: int = GameData.campaign_cleared()
	await _press(fight_btns[0])
	check(main.arena != null, "«В бой» starts a battle")
	if main.arena == null:
		return
	check(main.arena.en_team.size() == CampaignRules.ENEMY_COUNT, "three Поход enemies")
	var res: Dictionary = await autoplay(main.arena)
	check(int(res["emits"]) == 1, "battle finished once")
	var lr: Dictionary = main.arena.last_result
	check(lr.has("reward") and lr.has("first_clear"), "last_result is a Поход result")
	check(GameData.campaign_cleared() == cleared + 1, "the win clears the stage")
	check(not find_buttons(main, "Дальше").is_empty(), "«Дальше» after a win")
	var to_map: Array[Button] = find_buttons(main, "На карту")
	check(not to_map.is_empty(), "«На карту» after the battle")
	if not to_map.is_empty():
		await _press(to_map[0])
		await frames(3)
		var next_lbl: String = CampaignRules.label(GameData.campaign_next())
		check(not find_buttons(main, "В бой · " + next_lbl).is_empty(), "the map offers the next stage")

func _test_empty_team(main) -> void:
	var saved: Array = GameData.team.duplicate()
	GameData.team.clear()
	GameData.team_changed.emit()
	main._show_tab("campaign")
	await frames(3)
	check(" | ".join(ui_texts(main)).find("Команда пуста") != -1, "empty team message")
	var fight_btns: Array[Button] = find_buttons(main, "В бой")
	check(not fight_btns.is_empty() and fight_btns[0].disabled, "«В бой» disabled on empty team")
	var home: Array[Button] = find_buttons(main, "Команда")
	check(not home.is_empty(), "«Команда» from the Поход with an empty team")
	if not home.is_empty():
		await _press(home[0])
		check(main.current_tab == "home", "back to Супердом")
	GameData.team = saved
	GameData.team_changed.emit()
