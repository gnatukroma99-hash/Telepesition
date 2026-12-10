extends "res://__smoke/smoke_base.gd"

var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	GameData.new_game()
	GameData.skip_tutorial()
	GameData.claim_daily_gift()
	Settings.set_fullscreen(false)
	Settings.set_graphics_3d(false)
	Season.month_override = 12
	var main: Control = await spawn_main()
	var scroll: ScrollContainer = main.get_node("SafeArea/ShellVBox/ContentScroll")
	var yard: YardCard = main.get_screen("home").get_node("Content/YardCard")
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if compact else Vector4i.ZERO)
		get_window().size = Vector2i(1600, 720) if compact else Vector2i(1280, 820)
		var size_tag: String = "compact" if compact else "normal"
		Season.month_override = 12
		main._show_tab("home")
		for phase: String in ["day", "evening", "night"]:
			if compact and phase == "evening":
				continue
			Settings.set_value("time_mode", "day" if phase == "day" else "night")
			GameData.day_phase = phase
			main._apply_sky()
			yard.set_home_active(true)
			scroll.scroll_vertical = 0
			await frames(8)
			await _shot("home_%s_%s" % [size_tag, phase])
			scroll.scroll_vertical = roundi(yard.global_position.y - scroll.global_position.y) - 30
			await wait(0.35)
			await _shot("yard_%s_%s" % [size_tag, phase])
		for month: int in [10, 12]:
			Season.month_override = month
			for phase: String in ["day", "night"]:
				Settings.set_value("time_mode", phase)
				GameData.day_phase = phase
				main._apply_sky()
				main._show_tab("home")
				main._show_tab("summon")
				await frames(8)
				var lab: ScreenBase = main.get_screen("summon")
				check(lab._season_banner.visible, "season banner shown")
				var x10: Control = lab.call("get_summon_button", 10)
				check(x10.get_global_rect().end.y <= main.nav_bar.global_position.y + 1.0,
					"the season banner keeps the x10 summon above the fold")
				await _shot("lab_%s_%s_%s" % [Season.current(), size_tag, phase])
	Portraits.clear()
	ParticlePresets.clear_caches()
	await frames(4)
	Season.month_override = Season.NEUTRAL_MONTH
	Platform.clear_force()
	UiWindow.clear_override()
	finish()


func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	check(image.save_png(_out_dir.path_join("stage6g_season_" + tag + ".png")) == OK, tag)
