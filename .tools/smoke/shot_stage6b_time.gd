extends "res://__smoke/smoke_base.gd"

var _out_dir: String
var _now: int = 50_000
var _layout: String


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	if _out_dir.is_empty():
		check(false, "pass --shots=<directory>")
		finish()
		return
	var life: HomeLifeState = GameData.life_state
	var real_unix: Callable = life.read_unix
	var real_hour: Callable = life.read_hour
	var original_mode: String = Settings.time_mode
	var original_graphics: bool = Settings.graphics_3d
	var real_chest: Callable = GameData.afk.read_unix
	life.read_unix = func() -> int: return _now
	life.read_hour = func() -> int: return 19
	GameData.afk.read_unix = func() -> int: return _now
	Settings.set_graphics_3d(false)
	Settings.set_value("time_mode", "auto")
	GameData.new_game()
	var main: Control = await spawn_main()
	for compact: bool in [false, true]:
		_layout = "compact" if compact else "normal"
		Platform.force_phone(compact)
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if compact else Vector4i.ZERO)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		await frames(6)
		await _capture_set(main)
	UiWindow.clear_override()
	Platform.clear_force()
	life.read_unix = real_unix
	life.read_hour = real_hour
	GameData.afk.read_unix = real_chest
	Settings.set_value("time_mode", original_mode)
	Settings.set_graphics_3d(original_graphics)
	GameData.save_game()
	finish()


func _capture_set(main: Control) -> void:
	Settings.set_value("time_mode", "auto")
	await _shot("home_auto_evening")
	if not UiWindow.compact:
		main.get_node("SafeArea").hide()
		await _shot("evening_sky_detail")
		main.get_node("SafeArea").show()
	main.open_settings()
	await _shot("settings")
	main.settings_panel.close_panel()
	for mode: String in ["day", "night"]:
		main.top_bar.night_btn.pressed.emit()
		check(Settings.time_mode == mode, "toolbar switches to " + mode)
		await _shot("home_" + mode)
		main.notification(NOTIFICATION_APPLICATION_PAUSED)
		_now += 8 * 3600
		main.notification(NOTIFICATION_APPLICATION_RESUMED)
		check(main.chest_dialog.visible, "the idle chest shown in " + mode)
		await _shot("dialog_" + mode)
		GameData.claim_chest()
		main.chest_dialog.handle_back()
		await wait(1.0)


func _shot(name_part: String) -> void:
	await frames(5)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join("stage6b_time_%s_%s.png" % [_layout, name_part])
	var image: Image = get_viewport().get_texture().get_image()
	check(image.save_png(path) == OK, path.get_file())
