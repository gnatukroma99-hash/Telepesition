extends "res://__smoke/smoke_base.gd"
## Agent L Lab visual review shots (.tools/shots/lab_*.png):
## - Lab (night/day/wide/compact, mutagen on/off, short of custard, CreaturePicker open)

var _out_dir: String = ""
var _main
var _theme_night: Theme
var _theme_day: Theme


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	GameData.night_mode = true

	_main = await spawn_main()
	await _apply_theme(true)

	# 1) Standard 1280x820 Night
	await _set_viewport(Vector2i(1280, 820), 1.0, false)
	await _capture_lab_full("night_1280", true)

	# 2) Standard 1280x820 Day
	await _apply_theme(false)
	await _set_viewport(Vector2i(1280, 820), 1.0, false)
	await _capture_lab_full("day_1280", false)

	# 3) Wide 1600x900 Night
	await _apply_theme(true)
	await _set_viewport(Vector2i(1600, 900), 1.0, false)
	GameData.custard = 600
	_main._show_tab("lab")
	var lab_scr: ScreenBase = _main.get_screen("lab")
	if lab_scr != null and lab_scr.has_method("set_mutagen"):
		lab_scr.call("set_mutagen", true)
	await frames(6)
	await wait(0.35)
	await _shot("lab_night_1600")

	# 4) Strictest Compact: 1280x820 @ 1.5x (~853x547 logical) Night
	await _apply_theme(true)
	await _set_viewport(Vector2i(1280, 820), 1.5, true)
	GameData.custard = 600
	_main._show_tab("lab")
	await frames(6)
	await wait(0.35)
	await _shot("lab_compact_night")
	if lab_scr != null and lab_scr.has_method("open_picker"):
		lab_scr.call("open_picker", 0)
		await frames(16)
		await wait(0.3)
		await _shot("lab_picker_compact_night")
		lab_scr.handle_back()
		await frames(3)

	get_tree().root.content_scale_factor = 1.0
	UiWindow.clear_override()
	finish()


func _apply_theme(is_night: bool) -> void:
	GameData.night_mode = is_night
	get_tree().root.theme = _theme_night if is_night else _theme_day
	if is_instance_valid(_main) and _main.has_method("_apply_sky"):
		_main._apply_sky()
	await frames(3)


func _set_viewport(sz: Vector2i, scale: float, compact: bool) -> void:
	DisplayServer.window_set_size(sz)
	UiWindow.set_override(compact, scale)
	get_tree().root.content_scale_factor = scale
	for n in find_all(_main, "Control"):
		if n is ScreenBase:
			(n as ScreenBase).set_compact(compact)
	await frames(5)


func _capture_lab_full(tag: String, include_mutagen_off: bool) -> void:
	var saved_c: int = GameData.custard
	GameData.custard = 600
	_main._show_tab("lab")
	var lab_scr: ScreenBase = _main.get_screen("lab")
	if lab_scr != null and lab_scr.has_method("set_mutagen"):
		lab_scr.call("set_mutagen", true)
	await frames(8)
	await wait(0.35)
	await _shot("lab_" + tag)

	if include_mutagen_off and lab_scr != null and lab_scr.has_method("set_mutagen"):
		lab_scr.call("set_mutagen", false)
		await frames(4)
		await _shot("lab_mutagen_off_" + tag)
		lab_scr.call("set_mutagen", true)
		await frames(3)

	GameData.custard = 8
	await frames(4)
	await _shot("lab_short_" + tag)
	GameData.custard = saved_c
	await frames(3)

	if lab_scr != null and lab_scr.has_method("open_picker"):
		lab_scr.call("open_picker", 0)
		await frames(18)
		await wait(0.35)
		await _shot("lab_picker_" + tag)
		lab_scr.handle_back()
		await frames(3)


func _shot(shot_name: String) -> void:
	if _out_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
