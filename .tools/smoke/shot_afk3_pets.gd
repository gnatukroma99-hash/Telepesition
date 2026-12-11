extends "res://__smoke/smoke_base.gd"
## AFK-3 Питомцы (R06) + Карточка питомца (R07) visual shots:
## new game + rich roster, day + night, 1280x820 + 1600x720 phone + 853 compact + 2560x1440.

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
	var main: Control = await spawn_main()
	var toast: AchievementToast = main.get("achievement_toast") as AchievementToast
	await frames(5)
	toast.clear()

	# 1. New game (3 founders), normal day
	Settings.set_value("time_mode", "day")
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	main.call("_show_tab_internal", "home", false, false)
	var home: ScreenBase = main.call("get_screen", "home") as ScreenBase
	var scroller: ScrollContainer = main.get("_scroll") as ScrollContainer
	await _shot("01_newgame_card_day")

	# 2. Rich roster across all 5 rarities + stars + nick + favourite
	_seed_rich_roster()
	home.select_uid(int(GameData.roster[0]["uid"]))
	await frames(4)
	toast.clear()

	# R07 pet card: normal night, normal day, phone 1600x720, compact 853, 2560x1440
	Settings.set_value("time_mode", "night")
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	if scroller != null:
		scroller.scroll_vertical = 0
	await _shot("02_card_rich_normal_night")

	Settings.set_value("time_mode", "day")
	await _shot("03_card_rich_normal_day")

	Settings.set_value("time_mode", "night")
	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	if scroller != null:
		scroller.scroll_vertical = 0
	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	var nav: NavBar = main.get("nav_bar") as NavBar
	await frames(4)
	check(
		hero._level_up_btn.get_global_rect().end.y <= nav.get_global_rect().position.y,
		"phone primary level-up button stays above nav",
	)
	await _shot("04_card_rich_phone_night")

	_set_view(true, Vector2i(1280, 820), Vector4i.ZERO)
	if scroller != null:
		scroller.scroll_vertical = 0
	await _shot("05_card_rich_compact853")

	# R06 roster grid (scrolled to show Team + R06 rarity-framed cards)
	Settings.set_value("time_mode", "day")
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	await frames(4)
	_scroll_to(scroller, home._roster_grid)
	await _shot("06_grid_rich_normal_day")

	Settings.set_value("time_mode", "night")
	await _shot("07_grid_rich_normal_night")

	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await frames(4)
	_scroll_to(scroller, home._roster_grid)
	await _shot("08_grid_rich_phone_night")

	_set_view(false, Vector2i(2560, 1440), Vector4i.ZERO)
	if scroller != null:
		scroller.scroll_vertical = 0
	await _shot("09_full_2560x1440_night")

	UiFx.cancel_custard_flights()
	UiWindow.clear_override()
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	Platform.clear_force()
	main.queue_free()
	await frames(4)
	finish()


func _seed_rich_roster() -> void:
	GameData.grant({"custard": 12400, "exp": 18200, "crystal": 650})
	var rng := RandomNumberGenerator.new()
	rng.seed = 3601
	var rars: Array[int] = [5, 4, 4, 3, 3, 3, 2, 2, 2, 1, 1, 1]
	for i: int in range(rars.size()):
		var rar: int = rars[i]
		var p: Dictionary = GameData.make_summoned(rar, rng)
		p["lvl"] = clampi(18 + i * 3, 1, GameData.level_cap(p))
		if i == 0:
			p["nick"] = "Лунный персик"
			p["fav"] = true
			p["stars"] = AfkRules.max_stars(rar)
		elif i == 1:
			p["stars"] = AfkRules.start_stars(rar) + 1
			p["fav"] = true
		GameData.roster.append(p)
	GameData.roster_changed.emit()


func _scroll_to(scroller: ScrollContainer, target: Control) -> void:
	if scroller == null or not is_instance_valid(target):
		return
	scroller.scroll_vertical = 0
	await frames(2)
	scroller.scroll_vertical = maxi(
		0, roundi(target.global_position.y - scroller.global_position.y) - 96
	)


func _set_view(compact: bool, win_sz: Vector2i, safe: Vector4i) -> void:
	Platform.force_phone(compact)
	UiWindow.set_override(compact, 1.5 if compact else 1.0)
	UiWindow.set_safe_area_override(safe)
	DisplayServer.window_set_size(win_sz)


func _shot(tag: String) -> void:
	await frames(6)
	var deadline: int = Time.get_ticks_msec() + 10000
	while Portraits.pending_count() > 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await frames(4)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join("afk3_pets_%s.png" % tag)
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	check(err == OK, "saved " + path.get_file())
