extends "res://__smoke/smoke_base.gd"
## AFK-3 shell visual shots (N):
## - Valley + bars (day & night) across 1280x820, phone 1600x720, compact 853, 2560x1440
## - Another screen (home) + bars (day & night)
## - Shell modals: settings, quit («Выйти?»), daily gift, achievement toast, splash.

var out_dir: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)

	var main = await spawn_main()
	# Seed enough currencies & a full roster entry so bars, power, and dots are rich.
	GameData.grant({"custard": 3180, "exp": 12400, "scroll": 12, "crystal": 450})
	main.top_bar.refresh_all(false)
	main.nav_bar.refresh_badges()
	await wait(0.35)

	# 1) Normal 1280x820: Valley (day, night), Home (day, night), Modals (day, night)
	await _set_view(Vector2i(1280, 820), false, 1.0, false, false, Vector4i.ZERO)
	await _snap_tab(main, "valley", "afk3_shell_valley_1280_day")
	await _snap_tab(main, "home", "afk3_shell_home_1280_day")

	main.open_settings()
	await frames(4)
	await _shot("afk3_shell_settings_1280_day")
	main.settings_panel.close_panel()
	await frames(3)

	main.open_quit_dialog()
	await frames(4)
	await _shot("afk3_shell_quit_1280_day")
	main.quit_dialog.close_dialog()
	await frames(3)

	await _snap_daily_gift(main, "afk3_shell_gift_1280_day")
	await _snap_toast(main, "afk3_shell_toast_1280_day")

	await _set_view(Vector2i(1280, 820), false, 1.0, true, false, Vector4i.ZERO)
	await _snap_tab(main, "valley", "afk3_shell_valley_1280_night")
	await _snap_tab(main, "home", "afk3_shell_home_1280_night")

	main.open_settings()
	await frames(4)
	await _shot("afk3_shell_settings_1280_night")
	main.settings_panel.close_panel()
	await frames(3)

	main.open_quit_dialog()
	await frames(4)
	await _shot("afk3_shell_quit_1280_night")
	main.quit_dialog.close_dialog()
	await frames(3)

	await _snap_daily_gift(main, "afk3_shell_gift_1280_night")
	await _snap_toast(main, "afk3_shell_toast_1280_night")

	# 2) Phone 1600x720 @ 1.5x compact + safe area
	await _set_view(Vector2i(1600, 720), true, 1.5, false, true, Vector4i(72, 0, 72, 0))
	await _snap_tab(main, "valley", "afk3_shell_valley_phone_day")
	await _snap_tab(main, "home", "afk3_shell_home_phone_day")
	main.open_settings()
	await frames(4)
	await _shot("afk3_shell_settings_phone_day")
	main.settings_panel.close_panel()
	await frames(3)

	await _set_view(Vector2i(1600, 720), true, 1.5, true, true, Vector4i(72, 0, 72, 0))
	await _snap_tab(main, "valley", "afk3_shell_valley_phone_night")

	# 3) Compact 853 (1280x820 @ 1.5x -> logical 853x547)
	await _set_view(Vector2i(1280, 820), true, 1.5, false, false, Vector4i.ZERO)
	await _snap_tab(main, "valley", "afk3_shell_valley_compact853_day")
	await _set_view(Vector2i(1280, 820), true, 1.5, true, false, Vector4i.ZERO)
	await _snap_tab(main, "valley", "afk3_shell_valley_compact853_night")

	# 4) 2560x1440 (4K/QHD wide desktop)
	await _set_view(Vector2i(2560, 1440), false, 1.0, false, false, Vector4i.ZERO)
	await _snap_tab(main, "valley", "afk3_shell_valley_2560_day")
	await _set_view(Vector2i(2560, 1440), false, 1.0, true, false, Vector4i.ZERO)
	await _snap_tab(main, "valley", "afk3_shell_valley_2560_night")

	# 5) Splash screen (1280x820)
	await _set_view(Vector2i(1280, 820), false, 1.0, true, false, Vector4i.ZERO)
	main.show_splash()
	await wait(1.3)
	if is_instance_valid(main.splash):
		main.splash.set_app_paused(true)
	await frames(3)
	await _shot("afk3_shell_splash_1280")
	if is_instance_valid(main.splash):
		main.splash.set_app_paused(false)
		main.splash.dismiss()

	Platform.clear_force()
	UiWindow.clear_override()
	finish()


func _set_view(
	win_size: Vector2i,
	compact: bool,
	scale_val: float,
	is_night: bool,
	phone: bool,
	safe: Vector4i,
) -> void:
	Platform.force_phone(phone)
	GameData.night_mode = is_night
	DisplayServer.window_set_size(win_size)
	UiWindow.set_override(compact, scale_val)
	if safe != Vector4i.ZERO:
		UiWindow.set_safe_area_override(safe)
	else:
		UiWindow.clear_safe_area_override()
	await frames(5)


func _snap_tab(main, tab: String, shot_name: String) -> void:
	main._show_tab(tab)
	await wait(0.35)
	await frames(4)
	await _shot(shot_name)


func _snap_daily_gift(main, shot_name: String) -> void:
	GameData.goals_state.daily.gift_claimed_day = ""
	main.daily_gift_dialog.open_dialog()
	await frames(4)
	await _shot(shot_name)
	main.daily_gift_dialog.hide()
	await frames(2)


func _snap_toast(main, shot_name: String) -> void:
	main._show_tab("valley")
	await frames(3)
	var first_id: String = str(Achievements.LIST[0]["id"])
	main.achievement_toast.enqueue(first_id)
	await wait(0.45)
	await frames(3)
	await _shot(shot_name)
	main.achievement_toast.clear()
	await frames(2)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
