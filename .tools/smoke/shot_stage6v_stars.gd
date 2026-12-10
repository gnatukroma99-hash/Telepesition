extends "res://__smoke/smoke_base.gd"
## Battle stars result + chest dialog screenshots (normal + compact phone, day + night).

var _out: String


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out = arg.substr(8)
	GameData.new_game()
	Settings.set_graphics_3d(false)
	GameData.life_state.last_seen = 0
	GameData.refresh_day()
	GameData.claim_daily_gift()
	var main: Control = await spawn_main()
	main.achievement_toast.clear()
	main.request_tab("campaign")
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
	var screen: ScreenBase = main.get_screen("campaign")
	for stars in range(1, 4):
		var result: Dictionary = {
			"won": true, "stage": 19 if stars == 3 else 4,
			"label": "1-20" if stars == 3 else "1-5",
			"reward": {"custard": 180 if stars == 3 else 45, "exp": 200, "crystal": 40 if stars == 3 else 5},
			"chapter_done": stars == 3, "next_label": "2-1" if stars == 3 else "1-6",
			"stars": stars, "star_flags": [true, stars >= 2, stars == 3],
			"en_count": 3, "first_clear": true,
		}
		var card: BattleResult = screen.show_result_preview(true, result)
		card.finish_animations()
		UiFx.cancel_custard_flights()
		await frames(7)
		var button: Button = card._next_btn
		check(button.get_global_rect().end.y <= main.nav_bar.get_global_rect().position.y,
			"primary action visible " + prefix)
		await _shot(prefix + "_result%d" % stars)
	screen.show_prep()
	screen.open_chest()
	await _shot(prefix + "_chest")
	screen.chest_dialog.handle_back()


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
	check(image.save_png(path) == OK, "saved " + path)
