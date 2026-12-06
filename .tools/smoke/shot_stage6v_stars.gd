extends "res://__smoke/smoke_base.gd"

var _out: String


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out = arg.substr(8)
	GameData.new_game()
	Settings.set_graphics_3d(false)
	GameData.life_state.last_seen = 0
	for i in 3:
		GameData.apply_battle_result(true, [], [1], i, {
			"turns": 2 if i == 0 else 8, "pl_lost": 0 if i < 2 else 1, "en_count": 1,
		})
	GameData.refresh_day()
	GameData.claim_daily_gift()
	var main: Control = await spawn_main()
	main.achievement_toast.clear()
	main.request_tab("arena")
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(48, 0, 48, 0) if compact else Vector4i.ZERO)
		for mode: String in ["day", "night"]:
			Settings.set_value("time_mode", mode)
			await frames(8)
			var prefix: String = "%s_%s" % ["compact" if compact else "normal", mode]
			await _results(main, prefix)
	UiWindow.clear_override()
	Platform.clear_force()
	Sfx.stop_playback()
	main.queue_free()
	await frames(3)
	finish()


func _results(main: Control, prefix: String) -> void:
	check(not main.daily_gift_dialog.visible, "stars preview is unobscured " + prefix)
	var screen: ScreenBase = main.get_screen("arena")
	for stars in range(1, 4):
		var fighters: Array = []
		for p: Dictionary in GameData.team_units():
			fighters.append({
				"uid": p["uid"], "name": GameData.display_name(p), "xp_gain": 45,
				"lvl_from": 12, "lvl_to": 13, "xp_from": 80, "xp_to": 12,
			})
		var result: Dictionary = {
			"custard": 465 if stars == 3 else 65, "fighters": fighters,
			"stars": stars, "star_flags": [true, stars >= 2, stars == 3],
			"en_count": 1 if stars == 3 else 3,
			"trial_index": 0 if stars == 3 else -1, "trial_passed": stars == 3,
			"first_clear": stars == 3, "best_stars": 3 if stars == 3 else -1,
			"new_best": stars == 3,
		}
		var card: BattleResult = screen.show_result_preview(true, result)
		card.finish_animations()
		await frames(7)
		var button: Button = card.get_node("VBox/ButtonsRow/AgainBtn")
		check(button.get_global_rect().end.y <= main.nav_bar.get_global_rect().position.y,
			"primary action visible " + prefix)
		await _shot(prefix + "_result%d" % stars)
	screen.show_prep()
	screen.open_trials()
	await _shot(prefix + "_ladder")
	screen.trials_panel.close_panel()


func _shot(label: String) -> void:
	for frame in 120:
		if Portraits.pending_count() == 0:
			break
		await frames(1)
	await wait(0.25)
	await frames(5)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join("stage6v_stars_" + label + ".png")
	check(image.save_png(path) == OK, path.get_file())
