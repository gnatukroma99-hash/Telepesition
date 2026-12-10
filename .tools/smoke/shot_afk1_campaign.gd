extends "res://__smoke/smoke_base.gd"
## AFK-1 Campaign screenshots:
## - Map chapter 1 & 4 (day/night, normal + compact + phone 1600x720)
## - Battle HUD with Auto & Speed buttons (normal + phone)
## - Win result with rewards (+ chapter unlock), Loss result
## - Chest dialog & chest button.

var out_dir: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	var saved_spd: int = Settings.battle_speed
	GameData.new_game()
	for uid_v in GameData.team:
		GameData.level_up(int(uid_v), 8)
	# Give 7h 42m in chest for realistic R09/R12 fill visuals
	GameData.afk.chest_min = 462.0
	GameData.afk.chest_since = AfkState.device_unix()
	var main = await spawn_main()
	if is_instance_valid(main.daily_gift_dialog) and main.daily_gift_dialog.visible:
		main.daily_gift_dialog.hide()
	if is_instance_valid(main.chest_dialog) and main.chest_dialog.visible:
		main.chest_dialog.hide()
	var arena_scr = main.get_screen("campaign")

	# 1) Chapter 1 map: day normal, night normal, compact, phone 1600x720
	GameData.afk.cleared = 7
	main._show_tab("campaign")
	await _set_view(Vector2i(1280, 820), false, 1.0, false)
	arena_scr.show_prep()
	await wait(0.6)
	await frames(6)
	await _shot("afk1_map_ch1_day")

	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	await frames(5)
	await _shot("afk1_map_ch1_night")

	Platform.force_phone(true)
	await _set_view(Vector2i(1600, 720), true, 1.5, false)
	await wait(0.35)
	await frames(6)
	await _shot("afk1_map_ch1_phone")
	Platform.clear_force()

	# 2) Chapter 4 map (Lava caves + Supreme boss): night normal + phone compact
	GameData.afk.cleared = 72
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	arena_scr.show_prep()
	await wait(0.6)
	await frames(6)
	await _shot("afk1_map_ch4_night")

	Platform.force_phone(true)
	await _set_view(Vector2i(1600, 720), true, 1.5, true)
	await frames(6)
	await _shot("afk1_map_ch4_phone")
	Platform.clear_force()

	# 3) Chest dialog (normal day + phone night)
	await _set_view(Vector2i(1280, 820), false, 1.0, false)
	arena_scr.open_chest()
	await frames(5)
	await _shot("afk1_chest_day")

	Platform.force_phone(true)
	await _set_view(Vector2i(1600, 720), true, 1.5, true)
	await frames(5)
	await _shot("afk1_chest_phone")
	Platform.clear_force()
	arena_scr.handle_back()
	await frames(3)

	# 4) Battle HUD with Auto ON & x2 speed (normal + phone)
	Settings.set_battle_speed(2)
	GameData.afk.auto_battle = true
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	arena_scr.start_campaign_battle()
	await frames(6)
	if is_instance_valid(arena_scr.arena):
		arena_scr.arena.set_app_paused(true)
	await frames(4)
	await _shot("afk1_battle_hud_normal")

	Platform.force_phone(true)
	await _set_view(Vector2i(1600, 720), true, 1.5, true)
	await frames(6)
	await _shot("afk1_battle_hud_phone")
	Platform.clear_force()
	if is_instance_valid(arena_scr.arena):
		arena_scr.arena.set_app_paused(false)
	arena_scr.clear_arena()

	# 4b) 2D Поход battle stage with painted chapter backdrops (Ch1 day + Ch4 night)
	var saved_3d: bool = Settings.graphics_3d
	Settings.set_graphics_3d(false)
	GameData.afk.cleared = 7
	await _set_view(Vector2i(1280, 820), false, 1.0, false)
	arena_scr.start_campaign_battle()
	await frames(6)
	if is_instance_valid(arena_scr.arena):
		arena_scr.arena.set_app_paused(true)
	await frames(4)
	await _shot("afk1_battle_2d_ch1_day")
	if is_instance_valid(arena_scr.arena):
		arena_scr.arena.set_app_paused(false)
	arena_scr.clear_arena()

	GameData.afk.cleared = 72
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	arena_scr.start_campaign_battle()
	await frames(6)
	if is_instance_valid(arena_scr.arena):
		arena_scr.arena.set_app_paused(true)
	await frames(4)
	await _shot("afk1_battle_2d_ch4_night")
	if is_instance_valid(arena_scr.arena):
		arena_scr.arena.set_app_paused(false)
	arena_scr.clear_arena()
	Settings.set_graphics_3d(saved_3d)

	# 5) Win result (chapter unlock, normal + phone) & Loss result
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	var win_card: BattleResult = arena_scr.show_result_preview(true, {
		"won": true, "stage": 19, "label": "1-20", "first_clear": true,
		"reward": {"custard": 180, "exp": 210, "crystal": 40, "scroll": 1, "star_scroll": 1},
		"chapter_done": true, "next_label": "2-1",
		"stars": 3, "star_flags": [true, true, true], "en_count": 3,
	})
	await wait(0.35)
	await frames(4)
	win_card.finish_animations()
	UiFx.cancel_custard_flights()
	await frames(4)
	await _shot("afk1_result_win")

	Platform.force_phone(true)
	await _set_view(Vector2i(1600, 720), true, 1.5, true)
	await frames(5)
	await _shot("afk1_result_win_phone")
	Platform.clear_force()

	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	var loss_card: BattleResult = arena_scr.show_result_preview(false, {
		"won": false, "stage": 72, "label": "4-13", "first_clear": false,
		"reward": {}, "chapter_done": false, "next_label": "4-13",
		"stars": 0, "star_flags": [false, false, false], "en_count": 3,
	})
	await wait(0.35)
	await frames(4)
	loss_card.finish_animations()
	UiFx.cancel_custard_flights()
	await frames(4)
	await _shot("afk1_result_loss")

	Settings.set_battle_speed(saved_spd)
	UiWindow.clear_override()
	finish()


func _set_view(win_sz: Vector2i, compact: bool, scale: float, night: bool) -> void:
	GameData.night_mode = night
	DisplayServer.window_set_size(win_sz)
	UiWindow.set_override(compact, scale)
	await frames(4)


func _shot(tag: String) -> void:
	if out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(tag + ".png"))
	print("SMOKE shot: ", tag)
