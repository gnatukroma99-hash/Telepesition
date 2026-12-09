extends "res://__smoke/smoke_base.gd"
## The return flow (AFK): coming back after an hour opens the idle chest; its claim credits exactly
## once; a resume measures from the pause; Esc and Android back close only the top modal; a clock
## moved back opens nothing; the chest survives a reload.

var _now: int = 40_000


func _ready() -> void:
	var life: HomeLifeState = GameData.life_state
	var real_unix: Callable = life.read_unix
	var real_hour: Callable = life.read_hour
	var real_chest: Callable = GameData.afk.read_unix
	var original_mode: String = Settings.time_mode
	var original_graphics: bool = Settings.graphics_3d
	var fake: Callable = func() -> int: return _now
	life.read_unix = fake
	life.read_hour = func() -> int: return 19
	GameData.afk.read_unix = fake
	Settings.set_graphics_3d(false)
	Settings.set_value("time_mode", "auto")
	GameData.new_game()
	GameData.claim_chest()
	_now += 3600
	GameData.load_game()
	var main: Control = await spawn_main()
	var dialog: ChestDialog = main.chest_dialog
	check(dialog.visible, "startup after an hour opens the idle chest")
	check(GameData.day_phase == "evening", "startup follows fake local clock")
	var pending: Dictionary = GameData.chest_pending()
	check(absf(float(pending["minutes"]) - 60.0) < 0.5, "an hour of loot waits")
	var exp0: int = GameData.currency("exp")
	var claim: Array[Button] = find_buttons(dialog, "Забрать")
	check(claim.size() == 1, "the chest has one claim button")
	if claim.size() == 1:
		claim[0].pressed.emit()
		claim[0].pressed.emit()
	check(GameData.currency("exp") == exp0 + int(pending["exp"]), "claim credits exactly once")
	check(float(GameData.chest_pending()["minutes"]) < 0.5, "the chest is empty after the claim")
	dialog.handle_back()
	check(not dialog.visible, "back closes the chest")

	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now += 2 * 3600
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(dialog.visible, "a resume after two hours opens the chest again")
	check(absf(float(GameData.chest_pending()["minutes"]) - 120.0) < 0.5, "two hours of loot")
	var back := InputEventKey.new()
	back.physical_keycode = KEY_ESCAPE
	back.pressed = true
	Input.parse_input_event(back)
	Input.flush_buffered_events()
	back = back.duplicate()
	back.pressed = false
	Input.parse_input_event(back)
	Input.flush_buffered_events()
	check(not dialog.visible and not main.quit_dialog.visible, "Esc closes only the top modal")
	await frames(1)

	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now += 3600
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(dialog.visible, "another hour away opens the chest")
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not dialog.visible and not main.quit_dialog.visible,
		"Android back closes only the top modal")

	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now -= 3600
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(not dialog.visible, "a clock moved back opens nothing")
	check(int(read_save().get("last_seen", 0)) == _now, "clock rollback reanchors the saved timestamp")
	var minutes: float = float(GameData.chest_pending()["minutes"])
	GameData.load_game()
	check(absf(float(GameData.chest_pending()["minutes"]) - minutes) < 0.5,
		"the chest survives a reload")
	life.read_unix = real_unix
	life.read_hour = real_hour
	GameData.afk.read_unix = real_chest
	Settings.set_value("time_mode", original_mode)
	Settings.set_graphics_3d(original_graphics)
	GameData.save_game()
	finish()
