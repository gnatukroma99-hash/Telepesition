extends "res://__smoke/smoke_base.gd"
## AFK-2 ascension visual shots:
## empty, filled, confirmation, picker, just ascended, top star, hero panel at cap;
## phone (1600x720 @ 1.5x) + normal (1280x820) + narrow compact (1280x820 @ 1.5x = 853), day/night.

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
	var target: Dictionary = _make_pet(3, 0, 9, 60, 2501)
	var mat1: Dictionary = _make_pet(2, 0, 9, 12, 2502)
	var fod1: Dictionary = _make_pet(3, 2, 5, 10, 2503)
	var mat2: Dictionary = _make_pet(1, 0, 9, 5, 2504)
	var fod2: Dictionary = _make_pet(4, 3, 7, 1, 2505)
	var top_pet: Dictionary = _make_pet(4, 1, 6, 120, 2506)
	top_pet["stars"] = AfkRules.max_stars(4)
	for p: Dictionary in [target, mat1, fod1, mat2, fod2, top_pet]:
		GameData.roster.append(p)
	var target_uid: int = int(target["uid"])
	var top_uid: int = int(top_pet["uid"])
	GameData.roster_changed.emit()

	var main: Control = await spawn_main()
	var toast: AchievementToast = main.get("achievement_toast") as AchievementToast
	await frames(5)
	toast.clear()

	main.call("_show_tab_internal", "home", false, false)
	var home: ScreenBase = main.call("get_screen", "home") as ScreenBase
	var overlay: AscendOverlay = home.get_node("ModalLayer/AscendOverlay") as AscendOverlay

	# 1. Hero panel at level cap (normal night + phone night)
	Settings.set_value("time_mode", "night")
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	home.select_uid(target_uid)
	await _shot("01_hero_cap_normal_night")

	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await _shot("02_hero_cap_phone_night")

	# 2. Ascension overlay empty (normal night, day, phone, narrow compact 853)
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	home.open_ascend_overlay(target_uid)
	await _shot("03_empty_normal_night")

	Settings.set_value("time_mode", "day")
	await _shot("04_empty_normal_day")

	Settings.set_value("time_mode", "night")
	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await _shot("05_empty_phone_night")

	_set_view(true, Vector2i(1280, 820), Vector4i.ZERO)
	await _shot("06_empty_compact853_night")

	# 3. Picker open (normal night + phone night)
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	overlay.get_material_slots()[0].slot_btn.pressed.emit()
	await _shot("07_picker_normal_night")

	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await _shot("08_picker_phone_night")
	overlay.picker.close_picker()

	# 4. Filled + confirmation (normal night + phone day)
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	overlay.best_btn.pressed.emit()
	await _shot("09_confirm_normal_night")

	overlay.confirm_dialog.close_confirm()
	await _shot("10_filled_normal_night")

	Settings.set_value("time_mode", "day")
	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	overlay.best_btn.pressed.emit()
	await _shot("11_confirm_phone_day")

	# 5. Just ascended moment (normal night)
	Settings.set_value("time_mode", "night")
	_set_view(false, Vector2i(1280, 820), Vector4i.ZERO)
	toast.clear()
	overlay.confirm_dialog.confirm_btn.pressed.emit()
	await frames(4)
	toast.clear()
	await _shot("12_just_ascended_night")

	# 6. Top star state (normal day + phone night)
	home.open_ascend_overlay(top_uid)
	Settings.set_value("time_mode", "day")
	await _shot("13_top_star_normal_day")
	Settings.set_value("time_mode", "night")
	_set_view(true, Vector2i(1600, 720), Vector4i(76, 0, 76, 0))
	await _shot("14_top_star_phone_night")
	overlay.close_overlay()

	UiFx.cancel_custard_flights()
	UiWindow.clear_override()
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	Platform.clear_force()
	main.queue_free()
	await frames(4)
	finish()


func _make_pet(rar: int, e1: int, e2: int, lvl: int, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var p: Dictionary = GameData.make_summoned(rar, rng)
	p["e1"] = mini(e1, e2)
	p["e2"] = maxi(e1, e2)
	p["lvl"] = lvl
	return p


func _set_view(compact: bool, win_sz: Vector2i, safe: Vector4i) -> void:
	Platform.force_phone(compact)
	UiWindow.set_override(compact, 1.5 if compact else 1.0)
	UiWindow.set_safe_area_override(safe)
	DisplayServer.window_set_size(win_sz)


func _shot(tag: String) -> void:
	await frames(6)
	var deadline: int = Time.get_ticks_msec() + 8000
	while Portraits.pending_count() > 0 and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	await frames(4)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join("afk2_ascend_%s.png" % tag)
	var err: Error = get_viewport().get_texture().get_image().save_png(path)
	check(err == OK, "saved " + path.get_file())
