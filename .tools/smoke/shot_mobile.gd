extends "res://__smoke/smoke_base.gd"
## Stage 7 mobile shell screenshots (S):
## Phone-like compact window (--phone --safe-area=96,0,96,0), every tab + settings panel +
## quit dialog, in both night and day -> .tools/shots/mobile_*.png.

var out_dir: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)

	Platform.force_phone(true)
	if UiWindow.safe_margins == Vector4i.ZERO:
		UiWindow.set_safe_area_override(Vector4i(96, 0, 96, 0))

	var main = await spawn_main()
	DisplayServer.window_set_size(Vector2i(1600, 720))
	UiWindow.set_override(true, 1.5)
	await frames(5)

	for mode_cfg: Array in [[true, "night"], [false, "day"]]:
		var is_night: bool = bool(mode_cfg[0])
		var tag: String = str(mode_cfg[1])
		GameData.night_mode = is_night
		await frames(4)

		for tab: String in TABS:
			main._show_tab(tab)
			await wait(0.45 if tab == "campaign" else 0.35)
			await frames(3)
			await _shot("mobile_%s_%s" % [tab, tag])

		main._show_tab("home")
		await wait(0.35)
		await frames(2)

		main.open_settings()
		await frames(4)
		await _shot("mobile_settings_%s" % tag)
		main.settings_panel.close_panel()
		await frames(3)

		main.open_quit_dialog()
		await frames(4)
		await _shot("mobile_quit_%s" % tag)
		main.quit_dialog.close_dialog()
		await frames(3)

	Platform.clear_force()
	UiWindow.clear_override()
	finish()


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
