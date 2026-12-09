extends "res://__smoke/smoke_base.gd"

var _out: String


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out = arg.substr(8)
	GameData.new_game()
	Settings.set_graphics_3d(false)
	var main: Control = await spawn_main()
	get_viewport().gui_disable_input = true
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(48, 0, 48, 0) if compact else Vector4i.ZERO)
		await frames(8)
		var size_tag: String = "compact" if compact else "normal"
		Season.month_override = 12
		Settings.set_value("time_mode", "day")
		main.show_splash()
		await wait(0.42)
		main.splash.set_app_paused(true)
		await _shot(size_tag + "_splash_drop")
		main.splash.set_app_paused(false)
		await wait(2.05)
		main.splash.set_app_paused(true)
		await _shot(size_tag + "_splash_final")
		main.splash.set_app_paused(false)
		main.splash.dismiss()
		await wait(0.5)
		Season.month_override = Season.NEUTRAL_MONTH
		for mode: String in ["day", "night"]:
			Settings.set_value("time_mode", mode)
			for step: int in TutorialSteps.count():
				GameData.set_tutorial_step(step)
				main._show_tab(str(TutorialSteps.step(step)["tab"]))
				main.start_coach()
				main.achievement_toast.clear()
				while main.is_transitioning():
					await get_tree().process_frame
				await wait(0.22)
				var coach: CoachOverlay = main.coach
				# The coach re-resolves its target every 0.2 s; a tab built on the first visit
				# (the legends grid) can need a few more ticks before the hole has an area.
				var extra: int = 0
				while not coach.is_showing() and extra < 30:
					await wait(0.05)
					extra += 1
				if extra > 0:
					print("SMOKE info: coach %d (%s %s) shown after +%.2f s"
						% [step, size_tag, mode, 0.05 * extra])
				check(coach.is_showing(), "coach visible " + str(step))
				check(not coach.bubble.get_global_rect().intersects(coach.hole_rect),
					"target uncovered " + size_tag + " " + str(step))
				check(coach._safe_rect().encloses(coach.bubble.get_global_rect()),
					"safe bubble " + size_tag + " " + str(step))
				await _shot("%s_%s_step%d" % [size_tag, mode, step + 1])
	GameData.skip_tutorial()
	get_viewport().gui_disable_input = false
	main.queue_free()
	UiWindow.clear_override()
	Platform.clear_force()
	await frames(3)
	finish()


func _shot(tag: String) -> void:
	await frames(3)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _out.path_join("stage6g_intro_" + tag + ".png")
	check(image.save_png(path) == OK, path.get_file())
