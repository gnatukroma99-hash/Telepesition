extends "res://__smoke/smoke_base.gd"
## Summon screen (lab tab) across day/evening/night, normal & star banners, desktop & phone.

var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	if _out_dir.is_empty():
		check(false, "shot output directory required")
		finish()
		return
	GameData.new_game()
	GameData.grant({"scroll": 10, "star_scroll": 10, "crystal": 350})
	Settings.set_graphics_3d(false)
	var main: Control = await spawn_main()
	main._show_tab("summon")
	await frames(6)
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if compact else Vector4i.ZERO)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		await frames(6)
		for phase: String in ["day", "evening", "night"]:
			Settings.set_value("time_mode", phase)
			GameData.day_phase = phase
			for banner: String in ["normal", "star"]:
				var lab: ScreenBase = main.get_screen("summon")
				lab.call("select_banner", banner)
				await frames(6)
				var b10: SummonActionButton = lab.call("get_summon_button", 10)
				check(b10.size.y >= 56.0, "summon button at least 56 px tall")
				check(b10.is_visible_in_tree(), "primary summon button stays visible")
				await _shot("%s_%s_%s" % [
					"compact" if compact else "normal", phase, banner,
				])
	main.queue_free()
	await frames(3)
	UiWindow.clear_override()
	Platform.clear_force()
	finish()


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join("stage6v_lab_" + tag + ".png")
	check(image.save_png(path) == OK, path.get_file())
