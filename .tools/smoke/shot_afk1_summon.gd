extends "res://__smoke/smoke_base.gd"
## AFK-1 Summon visual review shots (.tools/shots/afk1_summon_*.png):
## - Summon screen (normal + star banners, day/night, desktop 1280x820 + compact + phone 1600x720)
## - Rates modal, x10 results (with Legendary/Supreme glow), x1 reveal, and legend detail.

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
	for a: Dictionary in Achievements.LIST:
		var aid: String = str(a["id"])
		if not aid in GameData.goals_state.unlocked:
			GameData.goals_state.unlocked.append(aid)
	GameData.grant({"scroll": 20, "star_scroll": 12, "crystal": 650})
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")

	_main = await spawn_main()
	_main._show_tab("summon")
	await frames(6)
	var lab: ScreenBase = _main.get_screen("summon")
	check(lab != null, "lab screen exists")
	if lab == null:
		finish()
		return

	# 1) Desktop 1280x820 Night — Normal & Star banners + Rates modal
	await _set_view(Vector2i(1280, 820), 1.0, false, false, true)
	lab.call("select_banner", "normal")
	await frames(6)
	await _shot("afk1_summon_normal_night_1280")

	lab.call("select_banner", "star")
	await frames(6)
	await _shot("afk1_summon_star_night_1280")

	var rates_btn: Button = lab.find_child("RatesBtn", true, false) as Button
	rates_btn.pressed.emit()
	await frames(5)
	await _shot("afk1_summon_rates_night_1280")
	lab.handle_back()
	await frames(3)

	# 2) Desktop 1280x820 Day — Normal banner
	await _set_view(Vector2i(1280, 820), 1.0, false, false, false)
	lab.call("select_banner", "normal")
	await frames(6)
	await _shot("afk1_summon_normal_day_1280")

	# 3) Phone 1600x720 Night (compact scale 1.5 + safe margins) — Normal & Star
	await _set_view(Vector2i(1600, 720), 1.5, true, true, true)
	lab.call("select_banner", "normal")
	await frames(6)
	var b10: SummonActionButton = lab.call("get_summon_button", 10)
	check(b10.is_visible_in_tree(), "x10 visible on phone without scrolling")
	await _shot("afk1_summon_normal_phone_1600x720")

	lab.call("select_banner", "star")
	await frames(6)
	await _shot("afk1_summon_star_phone_1600x720")

	# 4) x10 Results (crafted mix with R1..R5 so gold & pink glow are visible!)
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	var rars: Array[int] = [1, 2, 3, 4, 2, 3, 5, 1, 2, 4]
	var mix: Array[Dictionary] = []
	for r: int in rars:
		var p: Dictionary = GameData.make_summoned(r, rng)
		GameData.roster.append(p)
		mix.append(p)
	GameData.goals_state.summoned(GameData, mix)
	var res: SummonResults = lab.call("get_results_overlay") as SummonResults
	res.set_compact(true)
	res.show_results(mix, "normal", true)
	await _wait_portraits()
	await _shot("afk1_summon_x10_phone_1600x720")

	await _set_view(Vector2i(1280, 820), 1.0, false, false, true)
	res.set_compact(false)
	res.show_results(mix, "normal", true)
	await _wait_portraits()
	await _shot("afk1_summon_x10_night_1280")
	res.close()
	await frames(3)

	# 5) x1 Reveal (R4 Legendary)
	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	rev.set_compact(false)
	rev.show_summon(mix[3], "normal", 1, true, true)
	rev.set_shot_phase("final")
	await frames(8)
	await wait(0.3)
	await _shot("afk1_summon_x1_reveal_night_1280")
	rev.close()
	await frames(3)

	# 6) Strictest compact 1280x820 @ 1.5x (853x547 logical)
	await _set_view(Vector2i(1280, 820), 1.5, true, false, true)
	lab.call("select_banner", "normal")
	await frames(6)
	await _shot("afk1_summon_compact_853x547")

	# 7) Legend Detail («Где найти»)
	await _set_view(Vector2i(1280, 820), 1.0, false, false, true)
	_main._show_tab("supremes")
	await frames(6)
	var leg_scr: ScreenBase = _main.get_screen("supremes")
	leg_scr.call("open_detail", "2_6_4")
	await frames(6)
	await _shot("afk1_summon_legend_detail_1280")
	leg_scr.call("close_detail")
	await frames(3)

	get_tree().root.content_scale_factor = 1.0
	UiWindow.clear_override()
	Platform.clear_force()
	finish()


func _set_view(
	sz: Vector2i, scale_f: float, compact: bool, phone: bool, is_night: bool,
) -> void:
	Platform.force_phone(phone)
	UiWindow.set_override(compact, scale_f)
	UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if phone else Vector4i.ZERO)
	DisplayServer.window_set_size(sz)
	get_tree().root.content_scale_factor = scale_f
	Settings.set_value("time_mode", "night" if is_night else "day")
	GameData.day_phase = "night" if is_night else "day"
	GameData.night_mode = is_night
	get_tree().root.theme = _theme_night if is_night else _theme_day
	if is_instance_valid(_main) and _main.has_method("_apply_sky"):
		_main._apply_sky()
	for n in find_all(_main, "Control"):
		if n is ScreenBase:
			(n as ScreenBase).set_compact(compact)
	await frames(6)


func _wait_portraits() -> void:
	for _i in range(40):
		await frames(2)
		if Portraits.pending_count() == 0:
			break
	await frames(4)


func _shot(tag: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(tag + ".png")
	check(img.save_png(path) == OK, tag)
