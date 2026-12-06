extends "res://__smoke/smoke_base.gd"
## Real breeding and BattleArena turns feed goals; reload and the old reader keep the save usable.


func _ready() -> void:
	await _check_goals_tests()
	GameData.new_game()
	GameData.refresh_day()
	GameData.claim_daily_gift()
	GameData.claim_milestone()
	var before_doses: int = GameData.mutagen_doses
	var child: Dictionary = GameData.breed(GameData.roster[0], GameData.roster[1], true)
	check(not child.is_empty(), "real breed succeeds")
	check(GameData.mutagen_doses == before_doses - 1, "real breed consumes a free dose")
	check(not GameData.discovery_of(int(child["uid"])).is_empty(), "real breed gives a discovery")
	check("first_hybrid" in GameData.unlocked_achievements(), "real breed unlocks achievement")
	GameData.goals_state.daily.quests = [_quest("win"), _quest("stars"), _quest("crit")]
	Settings.set_graphics_3d(false)
	Settings.set_battle_speed(2)
	var main: Control = await spawn_main()
	main._show_tab("arena")
	await frames(4)
	var screen: ScreenBase = main.get_screen("arena")
	var fighter: Dictionary = GameData.roster[0]
	fighter["lvl"] = GameData.MAX_LVL
	GameData.team = [int(fighter["uid"])]
	var enemies: Array = []
	for index in 3:
		enemies.append(GameData.make_wild(1, 0))
	screen.prep_enemies = enemies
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
	check(int(quests[0]["progress"]) == 1, "real battle progresses win quest")
	check(
		int(quests[1]["progress"]) == int(arena.last_result["stars"]),
		"real battle stars progress daily quest"
	)
	check(int(GameData.achievement_stats()["solo_wins"]) == 1, "solo victory counted")
	var snapshot: Dictionary = GameData.goals_state.to_dict()
	var money: int = GameData.custard
	GameData.save_game()
	main.queue_free()
	await wait(3.0)
	GameData.goals_state = GoalsState.new()
	GameData.load_game()
	check(GameData.goals_state.to_dict() == snapshot, "all goals survive a fresh state and reload")
	check(GameData.custard == money, "restart does not credit rewards twice")
	GameData.refresh_day()
	check(GameData.custard == money, "refresh after reload does not repeat achievements")
	var old_reader: Node = load("res://__smoke/fixtures/old_game_data.gd").new()
	old_reader.load_game()
	check(old_reader.roster.size() == GameData.roster.size(), "old build reads new save roster")
	check(old_reader.custard == GameData.custard, "old build ignores goals and keeps currency")
	old_reader.free()
	finish()


func _check_goals_tests() -> void:
	# Keep the data checks independently runnable while other agents edit their test suites.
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
