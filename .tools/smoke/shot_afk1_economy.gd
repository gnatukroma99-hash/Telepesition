extends "res://__smoke/smoke_base.gd"
## AFK-1 economy visual shots:
## - TopBar + Home pet detail (normal, compact/phone 1600x720, at-cap state)
## - Goals tab (quests, achievements, Pedia)
## - Daily gift dialog & achievement toast (burst)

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
	Settings.set_graphics_3d(false)
	Settings.set_value("time_mode", "night")
	GameData.grant({"custard": 12480, "exp": 15200, "scroll": 14, "star_scroll": 2, "crystal": 840})
	var rng := RandomNumberGenerator.new()
	rng.seed = 2401
	for rar: int in [2, 3, 4]:
		GameData.roster.append(GameData.make_summoned(rar, rng))
	GameData.roster[0]["lvl"] = 12
	GameData.roster_changed.emit()

	var main: Control = await spawn_main()
	var toast: AchievementToast = main.get("achievement_toast") as AchievementToast
	await frames(6)
	toast.clear()

	# 1. Normal desktop (1280x820): TopBar + Pet detail + Team power
	_set_viewport(false, Vector2i(1280, 820), Vector4i.ZERO)
	main.call("_show_tab_internal", "home", false, false)
	var home: ScreenBase = main.call("get_screen", "home") as ScreenBase
	home.select_uid(int(GameData.roster[0]["uid"]))
	await _shot("01_home_normal_night")

	# 2. Normal day: Pet at level cap
	Settings.set_value("time_mode", "day")
	var cap_pet: Dictionary = GameData.roster[1]
	cap_pet["lvl"] = GameData.level_cap(cap_pet)
	home.select_uid(int(cap_pet["uid"]))
	home.refresh()
	toast.clear()
	await _shot("02_home_cap_day")

	# 3. Compact phone (1600x720 @ 1.5x, safe margins 76): TopBar + primary LevelUp visible
	Settings.set_value("time_mode", "night")
	home.select_uid(int(GameData.roster[0]["uid"]))
	_set_viewport(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await _shot("03_home_phone_compact")

	# 4. Goals tab: Quests, Achievements, Pedia (desktop + phone quests)
	var q0: Dictionary = GameData.goals_state.daily.quests[0]
	q0["progress"] = int(q0["goal"])
	GameData.goals_state.publish(GameData)
	await frames(2)
	toast.clear()
	main.call("_show_tab_internal", "goals", false, false)
	var goals: GoalsScreen = main.call("get_screen", "goals") as GoalsScreen
	goals.select_segment(0)
	await _shot("04_goals_quests_phone")

	_set_viewport(false, Vector2i(1280, 820), Vector4i.ZERO)
	goals.select_segment(0)
	await _shot("05_goals_quests_normal")

	goals.select_segment(2)
	await _shot("06_goals_achievements")

	goals.select_segment(1)
	await frames(10)
	await _shot("07_goals_pedia")

	# 5. Daily gift dialog (desktop & phone)
	var gift_dlg: DailyGiftDialog = main.get("daily_gift_dialog") as DailyGiftDialog
	gift_dlg.open_dialog()
	await _shot("08_daily_gift_normal")
	_set_viewport(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	gift_dlg.refresh()
	await _shot("09_daily_gift_phone")
	gift_dlg.hide()

	# 6. Achievement toast (burst with summed multi-currency rewards)
	_set_viewport(false, Vector2i(1280, 820), Vector4i.ZERO)
	main.call("_show_tab_internal", "home", false, false)
	toast.clear()
	toast.enqueue("chapter_1")
	toast.enqueue("chapter_2")
	toast.enqueue("first_win")
	await frames(4)
	toast.set_paused(true)
	toast._set_reveal(1.0)
	await _shot("10_achievement_toast")
	toast.clear()

	# 7. MutateDialog (crystal cost) & TeamCard power view
	home.open_mutate_dialog(int(GameData.roster[0]["uid"]))
	await _shot("11_mutate_dialog")
	home.handle_back()
	var scroller: ScrollContainer = main.get("_scroll") as ScrollContainer
	if scroller != null:
		scroller.scroll_vertical = 520
	await _shot("12_home_team_power")

	UiFx.cancel_custard_flights()
	UiWindow.clear_override()
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	Platform.clear_force()
	main.queue_free()
	await frames(4)
	finish()


func _set_viewport(compact: bool, win_sz: Vector2i, safe: Vector4i) -> void:
	Platform.force_phone(compact)
	UiWindow.set_override(compact, 1.5 if compact else 1.0)
	UiWindow.set_safe_area_override(safe)
	DisplayServer.window_set_size(win_sz)


func _shot(tag: String) -> void:
	await frames(8)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join("afk1_economy_%s.png" % tag)
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	check(err == OK, "saved " + path.get_file())
