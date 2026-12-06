extends "res://__smoke/smoke_base.gd"

const FIXTURE: GDScript = preload("res://tests/test_stage6v_goals_ui.gd")
const NAMES: Array[String] = ["quests", "book", "achievements"]

var _out_dir: String = ""
var _layout: String = ""
var _mode: String = ""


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
	FIXTURE.seed_fixture(true)
	while GameData.roster.size() < 50:
		GameData.roster.append(GameData.make_founder_instance(GameData.FOUNDERS[0]))
	var main: Control = await spawn_main()
	main.call("_show_tab_internal", "goals", false, false)
	var screen: GoalsScreen = main.call("get_screen", "goals")
	for compact: bool in [false, true]:
		_layout = "compact" if compact else "normal"
		Platform.force_phone(compact)
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if compact else Vector4i.ZERO)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		await frames(8)
		for mode: String in ["day", "night"]:
			_mode = mode
			Settings.set_value("time_mode", mode)
			FIXTURE.seed_fixture(true)
			for segment in 3:
				screen.select_segment(segment)
				if segment == 1:
					screen.book_panel.scroll.scroll_vertical = 0
					await _portraits_settled(screen.book_panel)
				await _shot(NAMES[segment])
				if segment == 1 and not compact and mode == "night":
					await _desktop_cost()
			if mode == "night":
				screen.select_segment(1)
				screen.book_panel.scroll.scroll_vertical = 9999
				await _portraits_settled(screen.book_panel)
				await _shot("book_details")
			FIXTURE.seed_fixture(false, true)
			screen.select_segment(1)
			screen.book_panel.scroll.scroll_vertical = 0
			await _portraits_settled(screen.book_panel)
			await _shot("book_empty")
	await _extra_views(screen)
	UiWindow.clear_override()
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	Platform.clear_force()
	main.queue_free()
	await frames(5)
	finish()


func _extra_views(screen: GoalsScreen) -> void:
	FIXTURE.seed_fixture(true)
	var clock: Callable = GameData.life_state.read_hour
	GameData.life_state.read_hour = func() -> int: return 19
	Settings.set_value("time_mode", "auto")
	_mode = "evening"
	screen.select_segment(0)
	await _shot("quests")
	GameData.life_state.read_hour = clock
	Settings.set_value("time_mode", "night")
	_mode = "night"
	_layout = "normal"
	Platform.force_phone(false)
	UiWindow.set_override(false, 1.0)
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	DisplayServer.window_set_size(Vector2i(1280, 820))
	Settings.set_graphics_3d(true)
	screen.select_segment(1)
	screen.book_panel.scroll.scroll_vertical = 0
	await _portraits_settled(screen.book_panel)
	await _shot("book_3d")
	await _desktop_cost()


func _portraits_settled(book: GoalsBookPanel) -> void:
	await frames(8)
	var deadline: int = Time.get_ticks_msec() + 20000
	while Time.get_ticks_msec() < deadline:
		if book._lazy.is_stopped() and Portraits.pending_count() == 0:
			break
		await get_tree().process_frame
	await wait(0.2)
	check(book._lazy.is_stopped(), "visible portraits settled")


func _desktop_cost() -> void:
	var cap: int = Engine.max_fps
	var vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	await frames(8)
	var start: int = Time.get_ticks_usec()
	await frames(120)
	var mean: float = float(Time.get_ticks_usec() - start) / 120000.0
	Engine.max_fps = cap
	DisplayServer.window_set_vsync_mode(vsync)
	print("SMOKE info: desktop GL book (%s), 50 pets: frame %.3f ms; portrait bake %.3f ms" % [
		"3D" if Settings.graphics_3d else "2D", mean, Portraits.avg_bake_ms(),
	])
	check(mean < 16.67, "desktop book below 60 FPS budget")


func _shot(part: String) -> void:
	await frames(8)
	await RenderingServer.frame_post_draw
	var path: String = _out_dir.path_join("stage6v_goals_%s_%s_%s.png" % [_layout, _mode, part])
	var image: Image = get_viewport().get_texture().get_image()
	check(image.save_png(path) == OK, path.get_file())
