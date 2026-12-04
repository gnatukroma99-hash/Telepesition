extends "res://__smoke/smoke_base.gd"

var _now: int = 40_000


func _ready() -> void:
	var life: HomeLifeState = GameData.life_state
	var real_unix: Callable = life.read_unix
	var real_hour: Callable = life.read_hour
	var original_mode: String = Settings.time_mode
	var original_graphics: bool = Settings.graphics_3d
	life.read_unix = func() -> int: return _now
	life.read_hour = func() -> int: return 19
	Settings.set_graphics_3d(false)
	Settings.set_value("time_mode", "auto")
	GameData.new_game()
	_now += 3600
	GameData.load_game()
	var main: Control = await spawn_main()
	var dialog: OfflineDialog = main.offline_dialog
	var claim: Button = dialog.claim_button
	check(dialog.visible and "Супердом накопил 10 пузи-крема" in ui_texts(dialog),
		"startup offers one hour")
	check(GameData.day_phase == "evening", "startup follows fake local clock")
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_DPAD_DOWN
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await frames(1)
	check(get_viewport().gui_get_focus_owner() == claim, "controller focuses the claim action")
	var before: int = GameData.custard
	claim.pressed.emit()
	claim.pressed.emit()
	check(not dialog.visible and GameData.custard == before + 10, "claim credits exactly once")
	check(UiFx.get_active_cup_count() > 0, "claim starts cup flight")
	check(int(read_save().get("pending_custard", -1)) == 0, "claim persisted")

	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now += 2 * 3600
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(dialog.visible and "Супердом накопил 20 пузи-крема" in ui_texts(dialog),
		"resume measures from pause")
	var back := InputEventKey.new()
	back.physical_keycode = KEY_ESCAPE
	back.pressed = true
	Input.parse_input_event(back)
	Input.flush_buffered_events()
	back = back.duplicate()
	back.pressed = false
	Input.parse_input_event(back)
	Input.flush_buffered_events()
	check(not dialog.visible and not main.quit_dialog.visible, "back key claims only the top modal")
	check(GameData.custard == before + 30, "back gives the same reward as the button")
	await frames(1)
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now += 3600
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	main.notification(NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not dialog.visible and not main.quit_dialog.visible,
		"Android back claims only the top modal")
	check(GameData.custard == before + 40, "Android back credits the offered amount")

	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now -= 3600
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	check(not dialog.visible and GameData.custard == before + 40, "clock rollback offers nothing")
	check(int(read_save().get("last_seen", 0)) == _now, "clock rollback reanchors the saved timestamp")
	GameData.load_game()
	check(GameData.custard == before + 40, "balance survives reload without duplicate reward")
	life.read_unix = real_unix
	life.read_hour = real_hour
	Settings.set_value("time_mode", original_mode)
	Settings.set_graphics_3d(original_graphics)
	GameData.save_game()
	finish()
