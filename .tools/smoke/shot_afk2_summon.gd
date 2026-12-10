extends "res://__smoke/smoke_base.gd"
## AFK-2 Summon ceremony visual review shots (.tools/shots/afk2_summon_*.png):
## - Capsule mid-jump (Legendary), gold card (Epic + Supreme with «Новое!»)
## - ×10 backs, ×10 half flipped, ×10 all open
## - Portal + Season banners (October Halloween, December Winter)
## - Phone 1600x720 + normal 1280x820 + compact 853, day and night.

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
	GameData.grant({"scroll": 30, "star_scroll": 12, "crystal": 750})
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

	# Craft deterministic sample pets covering R1..R5 for ceremony and x10 shots
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var rars: Array[int] = [1, 2, 3, 4, 2, 3, 5, 1, 2, 4]
	var mix: Array[Dictionary] = []
	for r: int in rars:
		var p: Dictionary = GameData.make_summoned(r, rng)
		GameData.roster.append(p)
		mix.append(p)
	GameData.goals_state.summoned(GameData, mix)

	var rev: RevealOverlay = lab.call("get_reveal_overlay") as RevealOverlay
	var res: SummonResults = lab.call("get_results_overlay") as SummonResults

	# 1) Capsule mid-jump (Legendary) + R04 Gold cards (Epic + Supreme with «Новое!»)
	await _set_view(Vector2i(1280, 820), 1.0, false, false, true)
	rev.set_compact(false)
	rev.show_summon(mix[3], "normal", 1, false, true)
	rev.set_shot_phase("jump")
	await frames(4)
	await _shot("afk2_capsule_jump_leg_1280")

	rev.show_summon(mix[2], "normal", 1, true, true)
	rev.set_shot_phase("final")
	await frames(8)
	await wait(0.25)
	await _shot("afk2_card_epic_night_1280")

	rev.show_summon(mix[6], "star", 1, true, true)
	rev.set_shot_phase("final")
	await frames(8)
	await wait(0.25)
	await _shot("afk2_card_supreme_new_1280")

	await _set_view(Vector2i(1280, 820), 1.0, false, false, false)
	await frames(4)
	await _shot("afk2_card_supreme_day_1280")
	rev.close()
	await frames(3)

	# 2) ×10 backs, half flipped, all open (desktop 1280 + phone 1600x720 + compact 853)
	await _set_view(Vector2i(1280, 820), 1.0, false, false, true)
	res.set_compact(false)
	res.show_results(mix, "normal", false)
	res.set_shot_state("backs")
	await frames(5)
	await _shot("afk2_x10_backs_1280")

	res.set_shot_state("half")
	await _wait_portraits()
	await _shot("afk2_x10_half_1280")

	res.set_shot_state("all")
	await _wait_portraits()
	await _shot("afk2_x10_all_1280")

	await _set_view(Vector2i(1600, 720), 1.5, true, true, true)
	res.set_compact(true)
	res.set_shot_state("half")
	await _wait_portraits()
	await _shot("afk2_x10_half_phone_1600x720")

	await _set_view(Vector2i(1280, 820), 1.5, true, false, true)
	UiWindow.set_safe_area_override(Vector4i(96, 0, 96, 0))
	res.set_compact(true)
	res.set_shot_state("all")
	await frames(6)
	await _shot("afk2_x10_all_compact_853")
	res.close()
	await frames(3)

	# 3) Portal + Season banners (October Halloween + December Winter, day/night + phone)
	Season.month_override = 10
	Season.day_override = 19
	await _set_view(Vector2i(1280, 820), 1.0, false, false, true)
	lab.call("select_banner", "normal")
	await _wait_portraits()
	await _shot("afk2_portal_oct_night_1280")

	await _set_view(Vector2i(1600, 720), 1.5, true, true, true)
	lab.call("select_banner", "normal")
	await frames(6)
	await _shot("afk2_portal_oct_phone_1600x720")

	Season.month_override = 12
	Season.day_override = 22
	await _set_view(Vector2i(1280, 820), 1.0, false, false, false)
	lab.call("select_banner", "normal")
	await _wait_portraits()
	await _shot("afk2_portal_dec_day_1280")

	await _set_view(Vector2i(1280, 820), 1.5, true, false, true)
	lab.call("select_banner", "normal")
	await frames(6)
	await _shot("afk2_portal_dec_compact_853")

	Season.month_override = Season.NEUTRAL_MONTH
	Season.day_override = 0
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
	check(img.save_png(_out_dir.path_join(tag + ".png")) == OK, tag)
