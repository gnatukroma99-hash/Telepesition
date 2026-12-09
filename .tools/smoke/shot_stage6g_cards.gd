extends "res://__smoke/smoke_base.gd"

const CASE: GDScript = preload("res://tests/test_stage6g_cards.gd")

var _out: String


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out = arg.substr(8)
	GameData.new_game()
	GameData.skip_tutorial()
	GameData.life_state.last_seen = 0
	GameData.refresh_day()
	GameData.claim_daily_gift()
	Settings.set_graphics_3d(true)
	Settings.set_value("home_filter", -1)
	Settings.set_value("home_sort", "rarity")
	CASE.seed_fixture()
	var main: Control = await spawn_main()
	main.achievement_toast.clear()
	var home: ScreenBase = main.get_screen("home")
	home.select_uid(622)
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		for mode: String in ["day", "night"]:
			Settings.set_value("time_mode", mode)
			await frames(8)
			var prefix: String = ("compact_" if compact else "normal_") + mode
			main._scroll.scroll_vertical = 0
			GameData.set_favorite(622, false)
			await _shot(prefix + "_heart_off")
			GameData.set_favorite(622, true)
			await _shot(prefix + "_heart_on")
			var lvl_btn: Button = home._hero_panel._level_up_btn
			check(lvl_btn.get_global_rect().end.y <= main.nav_bar.get_global_rect().position.y,
				"primary level-up action above fold " + prefix)
			main._scroll.ensure_control_visible(home._roster_grid)
			if compact:
				await frames(2)
				main._scroll.scroll_vertical += roundi(
					home._roster_grid.global_position.y - main._scroll.global_position.y
				) - 8
			await _shot(prefix + "_grid")
			main._scroll.scroll_vertical = 0
	await _postcards(home)
	UiWindow.clear_override()
	Platform.clear_force()
	main.queue_free()
	await frames(4)
	finish()


func _postcards(home: ScreenBase) -> void:
	var dialog: PostcardDialog = home.get_node("ModalLayer/PostcardDialog")
	for i in GameData.roster.size():
		var pet: Dictionary = GameData.roster[i]
		home.show_art_mode = bool(pet.get("supreme", false))
		home.open_postcard_dialog(int(pet["uid"]))
		home.open_postcard_dialog(int(pet["uid"]))
		for frame in 180:
			if dialog.state != PostcardDialog.State.RENDERING:
				break
			await frames(1)
		check(dialog.state == PostcardDialog.State.SAVED, "real GPU card %d saved" % i)
		check(dialog.renderer.render_count == i + 1, "one render per double press")
		check(dialog.renderer.viewport == null, "GPU viewport released")
		if dialog.state == PostcardDialog.State.SAVED:
			var image: Image = Image.load_from_file(str(dialog.result["path"]))
			check(image.get_size() == CardExport.SIZE, "real PNG 720x1008")
			check(_pixel_variety(image) > 100, "real PNG has rich pixel variety")
			var label: String = "supreme" if i == 5 else "rarity_%d" % (i + 1)
			check(image.save_png(_out.path_join("stage6g_postcard_" + label + ".png")) == OK,
				"finished postcard copied to shots " + label)
			if i == 1:
				await _shot("compact_night_saved")
			if i == 5:
				UiWindow.set_override(false, 1.0)
				DisplayServer.window_set_size(Vector2i(1280, 820))
				await _shot("normal_night_saved")
		check(home.handle_back(), "back closes saved postcard")
		await frames(3)


func _pixel_variety(image: Image) -> int:
	var colors: Dictionary = {}
	for y in range(180, 550, 7):
		for x in range(80, 640, 7):
			colors[image.get_pixel(x, y).to_rgba32()] = true
	return colors.size()


func _shot(label: String) -> void:
	for frame in 180:
		if Portraits.pending_count() == 0:
			break
		await frames(1)
	await wait(0.25)
	await frames(5)
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	check(image.save_png(_out.path_join("stage6g_cards_" + label + ".png")) == OK, label)
