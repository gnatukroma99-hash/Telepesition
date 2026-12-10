extends "res://__smoke/smoke_base.gd"
## Real AFK summon and Поход BattleArena turns feed goals; reload keeps goals without double pay.


func _ready() -> void:
	await _check_goals_tests()
	GameData.new_game()
	GameData.refresh_day()
	GameData.claim_daily_gift()
	var pulled: Array[Dictionary] = GameData.summon("normal", 1)
	check(pulled.size() == 1, "real summon succeeds")
	check("first_summon" in GameData.unlocked_achievements(), "real summon unlocks achievement")
	GameData.goals_state.daily.quests = [_quest("battle"), _quest("summon"), _quest("pet")]
	Settings.set_graphics_3d(false)
	Settings.set_battle_speed(2)
	var main: Control = await spawn_main()
	main._show_tab("campaign")
	await frames(4)
	var fighter: Dictionary = GameData.roster[0]
	fighter["lvl"] = 40
	GameData.team = [int(fighter["uid"])]
	var fight: Array[Button] = find_buttons(main, "В бой")
	check(not fight.is_empty(), "real arena start button")
	if fight.is_empty():
		finish()
		return
	fight[0].pressed.emit()
	await frames(3)
	var arena: BattleArena = main.arena
	for enemy: Dictionary in arena.en_team:
		enemy["hp"] = 1
	var res: Dictionary = await autoplay(arena)
	check(not bool(res["timed_out"]) and bool(res["won"]), "real battle completes with victory")
	check(int(arena.last_result.get("stars", 0)) >= 2, "real tally produces battle stars")
	check(arena._tally.turns > 0, "actual resolve_turn calls recorded")
	var quests: Array[Dictionary] = GameData.daily_quests()
	check(int(quests[0]["progress"]) == 1, "real battle progresses battle quest")
	var snapshot: Dictionary = GameData.goals_state.to_dict()
	var money: int = GameData.custard
	var crys: int = GameData.currency("crystal")
	GameData.save_game()
	main.queue_free()
	await wait(1.0)
	GameData.goals_state = GoalsState.new()
	GameData.load_game()
	check(GameData.goals_state.to_dict() == snapshot, "all goals survive a fresh state and reload")
	check(GameData.custard == money, "restart does not credit custard twice")
	check(GameData.currency("crystal") == crys, "restart does not credit crystals twice")
	GameData.refresh_day()
	check(GameData.custard == money, "refresh after reload does not repeat achievements")
	finish()


func _check_goals_tests() -> void:
	await frames(1)
	var suite: Node = load("res://tests/test_stage6v_goals.gd").new()
	add_child(suite)
	for method: Dictionary in suite.get_method_list():
		var test_name: String = str(method["name"])
		if not test_name.begins_with("test_"):
			continue
		seed(hash("test_stage6v_goals.gd" + test_name))
		GameData.new_game()
		suite.fails.clear()
		await suite.call(test_name)
		check(suite.fails.is_empty(), test_name + ": " + str(suite.fails))
	suite.queue_free()
	await frames(2)


func _quest(kind: String) -> Dictionary:
	return {
		"kind": kind, "el": -1, "goal": int(DailyQuests.POOL[kind]["goal"]),
		"progress": 0, "claimed": false,
	}
