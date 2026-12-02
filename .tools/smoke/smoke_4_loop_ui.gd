extends "res://__smoke/smoke_base.gd"
## Stage 1 UI smoke: team block, release with confirmation, lab preview, arena results, trials ladder,
## empty team. Drives the real buttons by their contract texts.


func _ready() -> void:
	Engine.time_scale = 6.0
	var main = await spawn_main()
	await _test_team_buttons(main)
	await _test_release(main)
	await _test_lab(main)
	await _test_arena_results(main)
	await _test_trials(main)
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
	if idx >= 0 and idx < GameData.roster.size() and home_scr != null and home_scr.has_method("select_uid"):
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
	var c0: int = GameData.custard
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
	check(GameData.custard > c0, "refund paid")
	# Stage 4: the refund flies to the counter as custard cups and counts up over 0.5 s.
	await wait(1.3)
	check(main.custard_lbl.text.find(str(GameData.custard)) != -1, "HUD shows the refund")


func _test_lab(main) -> void:
	main._show_tab("lab")
	await frames(3)
	var texts: String = " | ".join(ui_texts(main))
	check(texts.find("%") != -1, "lab preview shows chances in %")
	var has_pity: bool = (
		texts.find("Гарантия Легендарной") != -1
		or texts.find("До гарантированной Легендарной") != -1
	)
	check(has_pity, "lab shows the pity counter")
	var lab_scr: ScreenBase = main.get_screen("lab")
	if lab_scr != null and lab_scr.has_method("open_picker"):
		lab_scr.call("open_picker", 1)
		await frames(3)
		var picker_texts: String = " | ".join(ui_texts(main))
		check(picker_texts.find("Выбор") != -1 or not find_all(lab_scr, "CreatureCard").is_empty(), "lab picker opens")
		lab_scr.handle_back()
		await frames(2)
		check(int(GameData.lab_pair[0]) != int(GameData.lab_pair[1]), "lab slots never hold the same creature")
	else:
		var swaps: Array[Button] = find_buttons(main, "Сменить")
		check(not swaps.is_empty(), "slot change buttons")
		var same: int = 0
		for i in GameData.roster.size() + 2:
			swaps = find_buttons(main, "Сменить")
			if swaps.is_empty():
				break
			await _press(swaps[swaps.size() - 1])
			if int(GameData.lab_pair[0]) == int(GameData.lab_pair[1]):
				same += 1
		check(same == 0, "lab slots never hold the same creature")


func _test_arena_results(main) -> void:
	main._show_tab("arena")
	await frames(3)
	check(main.arena == null, "arena opens on prep screen (no auto-start)")
	var prep_texts: String = " | ".join(ui_texts(main))
	check(prep_texts.find("Твоя команда") != -1, "prep shows «Твоя команда»")
	check(prep_texts.find("Соперники") != -1, "prep shows «Соперники»")
	var fight_btns: Array[Button] = find_buttons(main, "В бой")
	check(not fight_btns.is_empty() and not fight_btns[0].disabled, "«В бой» enabled on prep")
	if fight_btns.is_empty():
		return
	var arena_scr: ScreenBase = main.get_screen("arena")
	var prep_en: Array = arena_scr.prep_enemies.duplicate(false)
	await _press(fight_btns[0])
	check(main.arena != null, "«В бой» starts a battle")
	if main.arena == null:
		return
	check(main.arena.en_team.size() == prep_en.size(), "battle uses the shown prep enemies")
	var res: Dictionary = await autoplay(main.arena)
	check(int(res["emits"]) == 1, "battle finished once")
	var lr: Dictionary = main.arena.last_result
	check(
		lr.has("custard") and lr.has("xp") and lr.has("level_ups") and lr.has("fighters"),
		"last_result filled with fighters"
	)
	var again: Array[Button] = find_buttons(main, "Ещё бой")
	check(not again.is_empty(), "«Ещё бой» after the battle")
	check(not find_buttons(main, "В Супердом").is_empty(), "«В Супердом» after the battle")
	check(" | ".join(ui_texts(main)).find("опыт") != -1, "result shows XP")
	if not again.is_empty():
		await _press(again[0])
		var back_to_prep: bool = main.arena == null and not find_buttons(main, "В бой").is_empty()
		check(back_to_prep, "«Ещё бой» returns to prep with new enemies")


func _test_trials(main) -> void:
	main._show_tab("arena")
	await frames(3)
	var trials_btns: Array[Button] = find_buttons(main, "Испытания")
	check(not trials_btns.is_empty(), "«Испытания» button present on arena prep")
	if trials_btns.is_empty():
		return
	await _press(trials_btns[0])
	var arena_scr: ScreenBase = main.get_screen("arena")
	var tp: Control = arena_scr.trials_panel
	check(tp != null and tp.visible, "TrialsPanel opens")
	var row_btns: Array[Button] = []
	for n in find_all(tp, "Button"):
		var b: Button = n
		if b.name == "StartBtn":
			row_btns.append(b)
	check(row_btns.size() == 5, "five trial buttons in TrialsPanel (%d)" % row_btns.size())
	if row_btns.size() != 5:
		return
	check(not row_btns[0].disabled, "trial 1 available")
	check(row_btns[1].disabled, "trial 2 locked")
	check(" | ".join(ui_texts(tp)).find("уров") != -1, "recommended level shown")
	await _press(row_btns[0])
	check(not tp.visible, "TrialsPanel closes after selecting a trial")
	check(" | ".join(ui_texts(main)).find("Испытание 1") != -1, "prep header shows «Испытание 1»")
	var fight_btns: Array[Button] = find_buttons(main, "В бой")
	check(not fight_btns.is_empty(), "«В бой» ready for trial 1")
	if not fight_btns.is_empty():
		await _press(fight_btns[0])
		check(main.current_tab == "arena" and main.arena != null, "trial battle starts from prep")
		if main.arena != null:
			check(int(main.arena.trial_index) == 0, "arena knows it is trial 1")
	var uids: Array = []
	for p in GameData.team_units():
		uids.append(int(p["uid"]))
	GameData.apply_battle_result(true, uids, [20, 20, 20], 0)
	arena_scr.show_prep()
	await frames(2)
	arena_scr.open_trials()
	await frames(2)
	check(" | ".join(ui_texts(tp)).find("Пройдено") != -1, "cleared trial marked «Пройдено»")
	row_btns.clear()
	for n in find_all(tp, "Button"):
		var b: Button = n
		if b.name == "StartBtn":
			row_btns.append(b)
	check(row_btns.size() == 5 and not row_btns[1].disabled, "trial 2 unlocked")
	tp.close_panel()
	await frames(2)


func _test_empty_team(main) -> void:
	var saved: Array = GameData.team.duplicate()
	GameData.team.clear()
	GameData.team_changed.emit()
	main._show_tab("arena")
	await frames(3)
	check(" | ".join(ui_texts(main)).find("Команда пуста") != -1, "empty team message")
	var fight_btns: Array[Button] = find_buttons(main, "В бой")
	check(not fight_btns.is_empty() and fight_btns[0].disabled, "«В бой» disabled on empty team")
	var home: Array[Button] = find_buttons(main, "В Супердом")
	check(not home.is_empty(), "«В Супердом» from the empty arena")
	if not home.is_empty():
		await _press(home[0])
		check(main.current_tab == "home", "back to Супердом")
	GameData.team = saved
	GameData.team_changed.emit()
