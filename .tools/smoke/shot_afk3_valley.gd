extends "res://__smoke/smoke_base.gd"
## AFK-3 Valley + Temple + Summon visual review shots (.tools/shots/afk3_valley_*.png):
## - Valley in day / evening / night / winter with 10 walking pets on cobblestone paths
## - Phone 1600x720 (default + panned), desktop 1280x820, compact 853, wide 2560x1440
## - Frame-time benchmark with 10 walking pets on phone-like setting
## - Temple «Храм Высших лег» and Summon portal in the R16 UI kit look.

var _out_dir: String = ""
var _main


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)

	GameData.new_game()
	GameData.set_tutorial_step(TutorialSteps.DONE)
	for a: Dictionary in Achievements.LIST:
		var aid: String = str(a["id"])
		if not aid in GameData.goals_state.unlocked:
			GameData.goals_state.unlocked.append(aid)
	GameData.grant({"scroll": 20, "star_scroll": 10, "crystal": 650})
	var rng := RandomNumberGenerator.new()
	rng.seed = 3030
	for r: int in [2, 3, 4, 2, 3, 4, 5]:
		GameData.roster.append(GameData.make_summoned(r, rng))
	Settings.set_graphics_3d(true)
	Settings.set_quality("medium")

	_main = await spawn_main()
	_main._chest_pending = false
	_main._daily_pending = false
	_main.chest_dialog.hide()
	_main.daily_gift_dialog.hide()
	_main._show_tab("valley")
	await frames(6)

	var valley: ValleyScreen = _main.get_screen("valley") as ValleyScreen
	check(valley != null, "ValleyScreen exists")
	if valley == null:
		finish()
		return
	check(valley.get_walker_count() == 10, "10 pets walking in Valley")

	# 1) Desktop 1280x820 — Day, Evening, Night, Winter
	Season.month_override = 6
	await _set_view(Vector2i(1280, 820), 1.0, false, false, "day")
	valley.set_pan(Vector2.ZERO)
	await _wait_portraits()
	await _shot("afk3_valley_day_1280")

	await _set_view(Vector2i(1280, 820), 1.0, false, false, "evening")
	await frames(5)
	await _shot("afk3_valley_evening_1280")

	await _set_view(Vector2i(1280, 820), 1.0, false, false, "night")
	await frames(5)
	await _shot("afk3_valley_night_1280")

	Season.month_override = 12
	await _set_view(Vector2i(1280, 820), 1.0, false, false, "day")
	await frames(5)
	await _shot("afk3_valley_winter_1280")
	Season.month_override = 6
	# 2) Phone 1600x720 (default pan + panned top + frame-time benchmark with 10 pets)
	await _set_view(Vector2i(1600, 720), 1.5, true, true, "day")
	valley.refresh()
	valley.set_pan(ValleyRules.DEFAULT_PAN)
	await frames(6)
	await _shot("afk3_valley_phone_1600x720")

	valley.set_pan(Vector2(0.0, -0.95))
	await frames(5)
	await _shot("afk3_valley_phone_panned_1600x720")

	var avg_ms: float = await _measure_valley_ms()
	print("SMOKE info: valley 10-walker phone avg frame = %.2f ms" % avg_ms)
	check(avg_ms < 25.0, "Valley holds smooth frame time with 10 pets (%.2f ms)" % avg_ms)

	# 3) Compact 853x546 & Wide 2560x1440
	await _set_view(Vector2i(1280, 820), 1.5, true, false, "day")
	valley.set_pan(Vector2.ZERO)
	await frames(6)
	await _shot("afk3_valley_compact_853")

	await _set_view(Vector2i(2560, 1440), 1.0, false, false, "day")
	valley.set_pan(Vector2.ZERO)
	await frames(6)
	await _shot("afk3_valley_2560x1440")

	# 4) Temple «Храм Высших лег» in R16 kit look
	await _set_view(Vector2i(1280, 820), 1.0, false, false, "night")
	_main._show_tab("supremes")
	await _wait_portraits()
	await _shot("afk3_temple_night_1280")

	await _set_view(Vector2i(1280, 820), 1.0, false, false, "day")
	await frames(5)
	await _shot("afk3_temple_day_1280")

	# 5) Summon portal in R16 kit look (normal + phone)
	await _set_view(Vector2i(1280, 820), 1.0, false, false, "night")
	_main._show_tab("summon")
	await _wait_portraits()
	await _shot("afk3_summon_kit_1280")

	await _set_view(Vector2i(1600, 720), 1.5, true, true, "night")
	await frames(6)
	await _shot("afk3_summon_kit_phone_1600x720")

	Season.month_override = Season.NEUTRAL_MONTH
	get_tree().root.content_scale_factor = 1.0
	UiWindow.clear_override()
	Platform.clear_force()
	finish()


func _measure_valley_ms() -> float:
	var old_vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	await frames(5)
	var t0: int = Time.get_ticks_usec()
	for _i in range(60):
		await get_tree().process_frame
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 60000.0
	DisplayServer.window_set_vsync_mode(old_vsync)
	return avg_ms


func _set_view(
	sz: Vector2i, scale_f: float, compact: bool, phone: bool, phase: String,
) -> void:
	var is_night: bool = phase == "night"
	Platform.force_phone(phone)
	UiWindow.set_override(compact, scale_f)
	UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if phone else Vector4i.ZERO)
	DisplayServer.window_set_size(sz)
	get_tree().root.content_scale_factor = scale_f
	Settings.set_value("time_mode", phase)
	GameData.day_phase = phase
	GameData.night_mode = is_night
	var th: Theme = UiWindow.get_theme_for_mode(is_night)
	if th != null:
		get_tree().root.theme = th
	if is_instance_valid(_main) and _main.has_method("_apply_sky"):
		_main._apply_sky()
	for n in find_all(_main, "Control"):
		if n is ScreenBase:
			(n as ScreenBase).set_compact(compact)
	await frames(6)


func _wait_portraits() -> void:
	for _i in range(45):
		await frames(2)
		if Portraits.pending_count() == 0:
			break
	await frames(4)


func _shot(tag: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	check(img.save_png(_out_dir.path_join(tag + ".png")) == OK, tag)
