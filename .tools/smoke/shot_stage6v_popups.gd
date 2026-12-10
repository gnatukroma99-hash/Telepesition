extends "res://__smoke/smoke_base.gd"

var _out: String


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out = arg.substr(8)
	GameData.new_game()
	var real_hour: Callable = GameData.life_state.read_hour
	Settings.set_graphics_3d(false)
	GameData.life_state.last_seen = 0
	var main: Control = await spawn_main()
	main.achievement_toast.clear()
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(48, 0, 48, 0) if compact else Vector4i.ZERO)
		for mode: String in ["day", "evening", "night"]:
			if mode == "evening":
				GameData.life_state.read_hour = func() -> int: return 19
				Settings.set_value("time_mode", "auto")
			else:
				Settings.set_value("time_mode", mode)
			await frames(8)
			var prefix: String = "%s_%s" % ["compact" if compact else "normal", mode]
			await _popups(main, prefix)
	GameData.life_state.read_hour = real_hour
	Settings.set_value("time_mode", "auto")
	UiWindow.clear_override()
	Platform.clear_force()
	Sfx.stop_playback()
	main.queue_free()
	await frames(3)
	finish()


func _popups(main: Control, prefix: String) -> void:
	main.request_tab("home")
	var toast: AchievementToast = main.achievement_toast
	toast.clear()
	toast.enqueue("first_win")
	await frames(3)
	toast.set_paused(true)
	toast._set_reveal(1.0)
	await _shot(prefix + "_toast")
	toast.clear()
	for id: String in ["first_win", "first_summon", "flawless"]:
		toast.enqueue(id)
	await frames(3)
	toast._set_reveal(1.0)
	await _shot(prefix + "_batch")
	toast.clear()
	toast.set_paused(false)
	main.daily_gift_dialog.open_dialog()
	await frames(6)
	var claim: Button = main.daily_gift_dialog.claim_button
	check(claim.get_global_rect().end.y <= get_viewport().get_visible_rect().end.y,
		"gift action visible " + prefix)
	await _shot(prefix + "_gift")
	main.daily_gift_dialog.hide()
	main.request_tab("summon")
	var rng := RandomNumberGenerator.new()
	rng.seed = 6701
	var child: Dictionary = GameData.make_summoned(3, rng)
	GameData.roster.append(child)
	child.merge({
		"e1": 0, "e2": 1, "tier": 1, "v": 2, "rar": 3, "lvl": 11,
		"genes": [18, 18, 18, 18, 18], "muts": ["horns"],
	}, true)
	# Each shot is an independent first discovery, including mutation and colour details.
	var key: String = CollectionBook.combo_key(int(child["e1"]), int(child["e2"]))
	GameData.goals_state.book.seen.erase(CollectionBook.combo_entry(key))
	GameData.goals_state.book.tiers.erase(key)
	GameData.goals_state.book.seen.erase("v:2")
	GameData.goals_state.book.seen.erase("m:horns")
	GameData.goals_state.book.record(child, true)
	main.achievement_toast.clear()
	var lab: ScreenBase = main.get_screen("summon")
	lab.show_reveal(child, true)
	var reveal: RevealOverlay = lab.get_reveal_overlay()
	reveal.set_shot_phase("final")
	await _shot(prefix + "_reveal")
	reveal.close()


func _shot(label: String) -> void:
	await frames(5)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join("stage6v_popups_" + label + ".png")
	check(image.save_png(path) == OK, path.get_file())
