extends "res://__smoke/smoke_base.gd"
## Stage 2 UI screenshots (W-B):
## Every tab x {1280x820, 1600x900, 1800x760, compact 1600x720 scale 1.5} x night,
## plus day for 1280x820, settings panel open, a tooltip, and reset confirm dialog.

var out_dir: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	var main = await spawn_main()

	# 1) 1280x820 night (all tabs)
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	for tab: String in TABS:
		await _snap_tab(main, tab, "ui_%s_1280x820_night" % tab)

	# 2) Settings panel, tooltip, confirm dialog (1280x820 night)
	main._show_tab("home")
	await wait(0.35)
	main.open_settings()
	await frames(4)
	await _shot("ui_settings_night")

	main.settings_panel.open_reset_confirm()
	await frames(4)
	await _shot("ui_confirm_night")
	main.settings_panel.close_panel()
	await frames(3)

	UiFx.show_tooltip(main.top_bar.custard_chip)
	await frames(4)
	await _shot("ui_tooltip_night")
	UiFx.hide_tooltip()
	await frames(2)

	# 3) 1280x820 day (all tabs + settings)
	await _set_view(Vector2i(1280, 820), false, 1.0, false)
	for tab: String in TABS:
		await _snap_tab(main, tab, "ui_%s_1280x820_day" % tab)
	main._show_tab("home")
	await wait(0.3)
	main.open_settings()
	await frames(4)
	await _shot("ui_settings_day")
	main.settings_panel.close_panel()
	await frames(2)

	# 4) 1600x900 night (all tabs)
	await _set_view(Vector2i(1600, 900), false, 1.0, true)
	for tab: String in TABS:
		await _snap_tab(main, tab, "ui_%s_1600x900_night" % tab)

	# 5) 1800x760 night (all tabs)
	await _set_view(Vector2i(1800, 760), false, 1.0, true)
	for tab: String in TABS:
		await _snap_tab(main, tab, "ui_%s_1800x760_night" % tab)

	# 6) compact 1600x720 --ui-scale=1.5 night (all tabs + settings)
	await _set_view(Vector2i(1600, 720), true, 1.5, true)
	for tab: String in TABS:
		await _snap_tab(main, tab, "ui_%s_compact_1600x720_night" % tab)
	main._show_tab("home")
	await wait(0.3)
	main.open_settings()
	await frames(4)
	await _shot("ui_settings_compact")
	main.settings_panel.close_panel()

	UiWindow.clear_override()
	finish()


func _set_view(win_size: Vector2i, compact: bool, scale_val: float, is_night: bool) -> void:
	GameData.night_mode = is_night
	DisplayServer.window_set_size(win_size)
	UiWindow.set_override(compact, scale_val)
	await frames(4)


func _snap_tab(main, tab: String, shot_name: String) -> void:
	main._show_tab(tab)
	await wait(0.45 if tab == "campaign" else 0.35)
	await frames(3)
	await _shot(shot_name)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
