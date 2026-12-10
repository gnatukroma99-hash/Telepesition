extends "res://__smoke/smoke_base.gd"

var _today: String = "2041-03-01"


func _ready() -> void:
	await frames(1)
	await _popup_tests()
	Settings.set_graphics_3d(false)
	GameData.new_game()
	GameData.afk.auto_battle = false
	var old_day: Callable = GameData.goals_state.read_day
	GameData.goals_state.read_day = func() -> String: return _today
	GameData.life_state.last_seen = 0
	var main: Control = await spawn_main()
	check(not main.daily_gift_dialog.visible, "first launch has no gift modal")
	main.achievement_toast.clear()
	var units: Array = GameData.team_units()
	for p: Dictionary in units:
		p["lvl"] = 60
	var enemy: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[1])
	enemy["lvl"] = 1
	var awarded: Array[String] = []
	var on_award := func(id: String) -> void: awarded.append(id)
	GameData.achievement_unlocked.connect(on_award)
	main._launch_arena_battle(units, [enemy], false, 0)
	var battle: BattleArena = main.arena
	Engine.time_scale = 4.0
	var outcome: Dictionary = await autoplay(battle)
	Engine.time_scale = 1.0
	check(bool(outcome["won"]) and not bool(outcome["timed_out"]), "real campaign battle won")
	check("first_win" in awarded, "real victory unlocked achievement")
	var card: BattleResult = main.get_screen("campaign").result_panel
	check(is_instance_valid(card), "real battle opens result card")
	if is_instance_valid(card):
		card.finish_animations()
		check(card._stars_box.visible, "result shows stars")
		check(card._star_flags[0], "win star is earned")
		check(card._next_btn.visible, "campaign win shows next stage button")
	main.get_screen("campaign").show_prep()
	check(GameData.campaign_cleared() == 1, "campaign stage cleared persisted")
	main.get_screen("campaign").open_chest()
	var chest_dlg: ChestDialog = main.get_screen("campaign").chest_dialog
	check(chest_dlg.visible, "chest dialog opens from arena")
	chest_dlg.handle_back()
	main.achievement_toast.clear()
	GameData.achievement_unlocked.emit("first_win")
	await frames(2)
	check(main.achievement_toast._card.visible, "achievement signal opens toast")
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	check(not main.achievement_toast._tween.is_running(), "toast pauses with app")
	_today = "2041-03-02"
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(main.daily_gift_dialog.visible, "new day on resume offers gift")
	var gift: Dictionary = GameData.daily_gift()
	var gift_id: String = "custard"
	for id: String in AfkRules.CURRENCIES:
		if int(gift.get(id, 0)) > 0:
			gift_id = id
			break
	var before: int = GameData.currency(gift_id)
	var amount: int = int(gift.get(gift_id, 0))
	main.daily_gift_dialog.claim_button.pressed.emit()
	main.daily_gift_dialog.claim_button.pressed.emit()
	check(GameData.currency(gift_id) == before + amount, "gift credits once")
	check(not GameData.daily_gift_ready(), "gift is claimed")
	check(main.achievement_toast._tween.is_running(), "toast resumes")
	GameData.achievement_unlocked.disconnect(on_award)
	GameData.goals_state.read_day = old_day
	GameData.save_game()
	main.queue_free()
	await frames(3)
	finish()


func _popup_tests() -> void:
	var suite: Node = load("res://tests/test_stage6v_popups.gd").new()
	add_child(suite)
	for method: Dictionary in suite.get_method_list():
		var test_name: String = str(method["name"])
		if not test_name.begins_with("test_"):
			continue
		GameData.new_game()
		seed(hash(test_name))
		suite.fails.clear()
		await suite.call(test_name)
		check(suite.fails.is_empty(), test_name + " " + " | ".join(suite.fails))
	suite.queue_free()
	await frames(2)
