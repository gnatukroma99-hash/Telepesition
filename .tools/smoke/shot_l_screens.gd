extends "res://__smoke/smoke_base.gd"
## Summon screen (lab tab) visual review shots (.tools/shots/lab_*.png):
## night/day/wide/compact, short of scrolls, and Rates modal open.

var _out_dir: String = ""
var _main
var _theme_night: Theme
var _theme_day: Theme


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	GameData.new_game()
	GameData.grant({"scroll": 12, "star_scroll": 5, "crystal": 500})
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	GameData.night_mode = true

	_main = await spawn_main()
	await _apply_theme(true)

	# 1) Standard 1280x820 Night
	await _set_viewport(Vector2i(1280, 820), 1.0, false)
	await _capture_lab_full("night_1280")

	# 2) Standard 1280x820 Day
	await _apply_theme(false)
	await _set_viewport(Vector2i(1280, 820), 1.0, false)
	await _capture_lab_full("day_1280")

	# 3) Wide 1600x900 Night
	await _apply_theme(true)
	await _set_viewport(Vector2i(1600, 900), 1.0, false)
	_main._show_tab("summon")
	var lab_scr: ScreenBase = _main.get_screen("summon")
	lab_scr.call("select_banner", "star")
	await frames(6)
	await _shot("lab_night_1600")

	# 4) Strictest Compact: 1280x820 @ 1.5x (~853x547 logical) Night
	await _apply_theme(true)
	await _set_viewport(Vector2i(1280, 820), 1.5, true)
	_main._show_tab("summon")
	lab_scr.call("select_banner", "normal")
	await frames(6)
	await _shot("lab_compact_night")
	var rates_btn: Button = lab_scr.find_child("RatesBtn", true, false) as Button
	if rates_btn != null:
		rates_btn.pressed.emit()
		await frames(5)
		await _shot("lab_rates_compact_night")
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


func _set_viewport(sz: Vector2i, scale_f: float, compact: bool) -> void:
	DisplayServer.window_set_size(sz)
	UiWindow.set_override(compact, scale_f)
	get_tree().root.content_scale_factor = scale_f
	for n in find_all(_main, "Control"):
		if n is ScreenBase:
			(n as ScreenBase).set_compact(compact)
	await frames(5)


func _capture_lab_full(tag: String) -> void:
	_main._show_tab("summon")
	var lab_scr: ScreenBase = _main.get_screen("summon")
	lab_scr.call("select_banner", "normal")
	await frames(6)
	await _shot("lab_" + tag)

	var saved_s: int = GameData.currency("scroll")
	GameData.spend({"scroll": saved_s})
	await frames(4)
	await _shot("lab_short_" + tag)
	GameData.grant({"scroll": saved_s})
	await frames(3)

	var rates_btn: Button = lab_scr.find_child("RatesBtn", true, false) as Button
	if rates_btn != null:
		rates_btn.pressed.emit()
		await frames(5)
		await _shot("lab_rates_" + tag)
		lab_scr.handle_back()
		await frames(3)


func _shot(shot_name: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	check(img.save_png(_out_dir.path_join(shot_name + ".png")) == OK, "shot " + shot_name)
