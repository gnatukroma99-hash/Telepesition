extends "res://__smoke/smoke_base.gd"
## Agent L visual review shots (.tools/shots/lscr_*.png):
## - Lab (enough custard & short of custard)
## - Arena mid-battle 3D with a legend (ult ready)
## - Battle result (win & loss)
## - Legends (model & art)
## Sizes: 1280x820 night + day, 1600x900 night, compact 1600x720 + set_compact(true) + scale 1.5.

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
	await _capture_suite("night_1280", true)

	# 2) Standard 1280x820 Day
	await _apply_theme(false)
	await _set_viewport(Vector2i(1280, 820), 1.0, false)
	await _capture_suite("day_1280", false)

	# 3) Wide 1600x900 Night
	await _apply_theme(true)
	await _set_viewport(Vector2i(1600, 900), 1.0, false)
	await _capture_wide_suite("night_1600")

	# 4) Compact 1600x720 + set_compact(true) + content_scale_factor 1.5 Night
	await _apply_theme(true)
	await _set_viewport(Vector2i(1600, 720), 1.5, true)
	await _capture_compact_suite("compact_1600x720")

	# Restore clean defaults
	get_tree().root.content_scale_factor = 1.0
	finish()


func _apply_theme(is_night: bool) -> void:
	GameData.night_mode = is_night
	get_tree().root.theme = _theme_night if is_night else _theme_day
	if is_instance_valid(_main) and _main.has_method("_apply_sky"):
		_main._apply_sky()
	await frames(3)


func _set_viewport(sz: Vector2i, scale: float, compact: bool) -> void:
	DisplayServer.window_set_size(sz)
	get_tree().root.content_scale_factor = scale
	for n in find_all(_main, "Control"):
		if n is ScreenBase:
			(n as ScreenBase).set_compact(compact)
	await frames(5)


func _capture_suite(tag: String, include_extra: bool) -> void:
	# Lab: enough custard
	var saved_c: int = GameData.custard
	GameData.custard = 600
	_main._show_tab("lab")
	await frames(6)
	await wait(0.35)
	await _shot("lscr_lab_ok_" + tag)

	# Lab: short of custard
	GameData.custard = 8
	await frames(4)
	await _shot("lscr_lab_short_" + tag)
	GameData.custard = saved_c

	# Arena mid-battle 3D with a legend (ult ready)
	_main._start_practice("0_8_4")
	await frames(6)
	await wait(0.6)
	await _shot("lscr_arena_ult_" + tag)

	# Battle result: win & loss
	if include_extra:
		await _capture_results(tag)
	else:
		await _capture_win_result(tag)

	# Legends: model & art
	_main._show_tab("supremes")
	await frames(6)
	var leg_scr = _find_screen("supremes")
	if leg_scr != null and leg_scr.has_method("set_art_mode"):
		leg_scr.set_art_mode(false)
	await frames(5)
	await wait(0.45)
	await _shot("lscr_legends_model_" + tag)
	_scroll_to(620)
	await frames(4)
	await _shot("lscr_legends_cards_model_" + tag)

	if leg_scr != null and leg_scr.has_method("set_art_mode"):
		leg_scr.set_art_mode(true)
	await frames(4)
	await _shot("lscr_legends_cards_art_" + tag)
	_scroll_to(0)
	await frames(3)
	await _shot("lscr_legends_art_" + tag)
	if leg_scr != null and leg_scr.has_method("set_art_mode"):
		leg_scr.set_art_mode(false)


func _capture_wide_suite(tag: String) -> void:
	GameData.custard = 600
	_main._show_tab("lab")
	await frames(6)
	await wait(0.3)
	await _shot("lscr_lab_ok_" + tag)

	_main._start_practice("8_9_4")
	await frames(6)
	await wait(0.6)
	await _shot("lscr_arena_ult_" + tag)

	_main._show_tab("supremes")
	await frames(6)
	_scroll_to(620)
	await frames(4)
	await wait(0.35)
	await _shot("lscr_legends_cards_" + tag)
	_scroll_to(0)


func _capture_compact_suite(tag: String) -> void:
	GameData.custard = 600
	_main._show_tab("lab")
	await frames(6)
	await wait(0.3)
	await _shot("lscr_lab_ok_" + tag)

	_main._start_practice("0_8_4")
	await frames(6)
	await wait(0.6)
	var arena = _main.arena
	if arena != null:
		var vp_h: float = get_viewport().get_visible_rect().size.y
		var a_rect: Rect2 = (arena as Control).get_global_rect()
		var nav_est: float = 56.0
		check(
			a_rect.end.y <= vp_h - nav_est + 24.0,
			"compact arena fits without scrolling (bottom %.0f vs vp %.0f)" % [a_rect.end.y, vp_h]
		)
	await _shot("lscr_arena_ult_" + tag)

	_main._show_tab("supremes")
	await frames(6)
	await wait(0.35)
	await _shot("lscr_legends_" + tag)


func _capture_results(tag: String) -> void:
	await _capture_win_result(tag)
	# Loss result
	var arena_scr = _find_screen("arena")
	if arena_scr != null and _main.arena != null:
		_main.arena.is_practice = false
		_main.arena.last_result = {
			"custard": 12,
			"xp": 18,
			"trial_index": 0,
			"trial_passed": false,
			"first_clear": false,
			"level_ups": [],
		}
		arena_scr._show_battle_result(false)
		_scroll_to(0)
		await frames(4)
		await _shot("lscr_result_loss_" + tag)


func _capture_win_result(tag: String) -> void:
	var arena_scr = _find_screen("arena")
	if arena_scr != null and _main.arena != null:
		var first_uid: int = int(GameData.roster[0]["uid"])
		_main.arena.is_practice = false
		_main.arena.last_result = {
			"custard": 400,
			"xp": 85,
			"trial_index": 0,
			"trial_passed": true,
			"first_clear": true,
			"level_ups": [{"uid": first_uid, "to": 6}],
		}
		arena_scr._show_battle_result(true)
		_scroll_to(0)
		await frames(4)
		await _shot("lscr_result_win_" + tag)


func _find_screen(sid: String) -> ScreenBase:
	for n in find_all(_main, "Control"):
		if n is ScreenBase and (n as ScreenBase).screen_id == sid:
			return n as ScreenBase
	return null


func _scroll_to(y: int) -> void:
	var scrolls: Array[Node] = find_all(_main, "ScrollContainer")
	if not scrolls.is_empty():
		(scrolls[0] as ScrollContainer).scroll_vertical = y


func _shot(shot_name: String) -> void:
	if _out_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
