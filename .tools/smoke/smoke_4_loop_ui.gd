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
	main.hero_idx = idx
	main._show_tab("home")
	await frames(3)


func _press(btn: Button) -> void:
	btn.pressed.emit()
	await frames(3)


func _test_team_buttons(main) -> void:
	var out_i: int = _idx_of(func(p): return not GameData.is_in_team(int(p["uid"])))
	await _show_hero(main, out_i)
	var add_full: Array[Button] = find_buttons(main, "В команду")
	var full_txt: Array[Button] = find_buttons(main, "Команда полная")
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
	check(main.custard_lbl.text.find(str(GameData.custard)) != -1, "HUD shows the refund")


func _test_lab(main) -> void:
	main._show_tab("lab")
	await frames(3)
	var texts: String = " | ".join(ui_texts(main))
	check(texts.find("%") != -1, "lab preview shows chances in %")
	check(texts.find("До гарантированной Легендарной") != -1, "lab shows the pity counter")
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
	check(main.arena != null, "arena starts a battle")
	if main.arena == null:
		return
	var res: Dictionary = await autoplay(main.arena)
	check(int(res["emits"]) == 1, "battle finished once")
	var lr: Dictionary = main.arena.last_result
	check(lr.has("custard") and lr.has("xp") and lr.has("level_ups"), "last_result filled")
	var again: Array[Button] = find_buttons(main, "Ещё бой")
	check(not again.is_empty(), "«Ещё бой» after the battle")
	check(not find_buttons(main, "В Супердом").is_empty(), "«В Супердом» after the battle")
	check(" | ".join(ui_texts(main)).find("опыт") != -1, "result shows XP")
	if not again.is_empty():
		var old_arena = main.arena
		await _press(again[0])
		var fresh: bool = main.arena != null and (main.arena != old_arena or not main.arena.over)
		check(fresh, "«Ещё бой» starts a new battle")


func _test_trials(main) -> void:
	main._show_tab("supremes")
	await frames(3)
	var starts: Array[Button] = find_buttons(main, "Начать испытание")
	check(starts.size() == 5, "five trial buttons (%d)" % starts.size())
	if starts.size() != 5:
		return
	check(not starts[0].disabled, "trial 1 available")
	check(starts[1].disabled, "trial 2 locked")
	check(" | ".join(ui_texts(main)).find("Рекомендуемый уровень") != -1, "recommended level shown")
	await _press(starts[0])
	check(main.current_tab == "arena" and main.arena != null, "trial opens the arena")
	if main.arena != null:
		check(int(main.arena.trial_index) == 0, "arena knows it is trial 1")
	var uids: Array = []
	for p in GameData.team_units():
		uids.append(int(p["uid"]))
	GameData.apply_battle_result(true, uids, [20, 20, 20], 0)
	main._show_tab("supremes")
	await frames(3)
	check(" | ".join(ui_texts(main)).find("Пройдено") != -1, "cleared trial marked «Пройдено»")
	starts = find_buttons(main, "Начать испытание")
	check(starts.size() == 5 and not starts[1].disabled, "trial 2 unlocked")


func _test_empty_team(main) -> void:
	var saved: Array = GameData.team.duplicate()
	GameData.team.clear()
	main._show_tab("arena")
	await frames(3)
	check(" | ".join(ui_texts(main)).find("Команда пуста") != -1, "empty team message")
	var home: Array[Button] = find_buttons(main, "В Супердом")
	check(not home.is_empty(), "«В Супердом» from the empty arena")
	if not home.is_empty():
		await _press(home[0])
		check(main.current_tab == "home", "back to Супердом")
	GameData.team = saved
