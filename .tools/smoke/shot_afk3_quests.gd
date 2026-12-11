extends "res://__smoke/smoke_base.gd"
## AFK-3 Доска заданий (R15) visual shots:
## quests board + achievements board, day + night, 1280x820 + 1600x720 phone + 853 compact + 2560.

var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	if _out_dir.is_empty():
		check(false, "shot directory required")
		finish()
		return

	GameData.new_game()
	GameData.refresh_day()
	Settings.set_graphics_3d(false)
	var q0: Dictionary = GameData.goals_state.daily.quests[0]
	q0["progress"] = int(q0["goal"])
	var q1: Dictionary = GameData.goals_state.daily.quests[1]
	q1["progress"] = maxi(1, int(q1["goal"]) - 1)
	GameData.goals_state.publish(GameData)

	var main: Control = await spawn_main()
	var toast: AchievementToast = main.get("achievement_toast") as AchievementToast
	await frames(5)
	toast.clear()

	main.call("_show_tab_internal", "goals", false, false)
	var goals: GoalsScreen = main.call("get_screen", "goals") as GoalsScreen
	goals.select_segment(0)

	# 1. Quests board: normal day, normal night, phone 1600x720, compact 853, 2560x1440
	Settings.set_value("time_mode", "day")
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	await _shot("01_board_normal_day")

	Settings.set_value("time_mode", "night")
	await _shot("02_board_normal_night")

	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await _shot("03_board_phone_night")

	Settings.set_value("time_mode", "day")
	await _shot("04_board_phone_day")

	Settings.set_value("time_mode", "night")
	_set_view(true, Vector2i(1280, 820), Vector4i.ZERO)
	await _shot("05_board_compact853")

	_set_view(false, Vector2i(2560, 1440), Vector4i.ZERO)
	await _shot("06_board_2560x1440_night")

	# 2. Achievements board: normal day + phone night
	goals.select_segment(2)
	Settings.set_value("time_mode", "day")
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	await _shot("07_achievements_normal_day")

	Settings.set_value("time_mode", "night")
	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await _shot("08_achievements_phone_night")

	UiFx.cancel_custard_flights()
	UiWindow.clear_override()
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	Platform.clear_force()
	main.queue_free()
	await frames(4)
	finish()


func _set_view(compact: bool, win_sz: Vector2i, safe: Vector4i) -> void:
	Platform.force_phone(compact)
	UiWindow.set_override(compact, 1.5 if compact else 1.0)
	UiWindow.set_safe_area_override(safe)
	DisplayServer.window_set_size(win_sz)


func _shot(tag: String) -> void:
	await frames(8)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join("afk3_quests_%s.png" % tag)
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	check(err == OK, "saved " + path.get_file())
