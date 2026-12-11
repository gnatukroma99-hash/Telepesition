extends "res://__smoke/smoke_base.gd"
## AFK-3 Campaign, Battle (R10), Victory/Defeat (R11), Chest (R12) & Пузипедия screenshots:
## grouped by layout profile (normal 1280x820 -> phone 1600x720 -> compact 853x546 -> 2560x1440)
## to minimize theme rebuilds; covers day & night across every P screen.

var _out_dir: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	var saved_spd: int = Settings.battle_speed
	var saved_3d: bool = Settings.graphics_3d
	GameData.new_game()
	GameData.claim_daily_gift()
	for uid_v in GameData.team:
		GameData.level_up(int(uid_v), 10)
	GameData.afk.chest_min = 462.0
	GameData.afk.chest_since = AfkState.device_unix()
	_seed_pedia()
	var main: Control = await spawn_main()
	_dismiss_popups(main)
	var arena_scr: ScreenBase = main.call("get_screen", "campaign") as ScreenBase
	var goals_scr: GoalsScreen = main.call("get_screen", "goals") as GoalsScreen

	# === Group 1: Normal desktop 1280x820 (day & night) ===
	await _set_view(Vector2i(1280, 820), false, 1.0, Vector4i.ZERO, false, false)
	main.call("_show_tab_internal", "campaign", false, false)
	GameData.afk.cleared = 7
	arena_scr.show_prep()
	await _wait_portraits_idle()
	await _shot("afk3_map_ch1_day")

	# Chest R12 (normal day)
	arena_scr.open_chest()
	await frames(6)
	await _shot("afk3_chest_day")
	arena_scr.handle_back()

	# Battle R10 2D (normal day): pre-warm 2D team portraits so pause doesn't freeze fade-in
	Settings.set_graphics_3d(false)
	for u in GameData.team_units():
		Portraits.get_portrait(u as Dictionary, 96)
	await _wait_portraits_idle()
	Settings.set_battle_speed(2)
	GameData.afk.auto_battle = true
	arena_scr.start_campaign_battle()
	await frames(6)
	_freeze_mid_battle(arena_scr.arena)
	await frames(4)
	await _shot("afk3_battle_2d_day")
	_unfreeze_and_clear(arena_scr)

	# Switch to night (same normal 1280x820)
	GameData.night_mode = true
	await frames(6)
	GameData.afk.cleared = 79
	arena_scr.show_prep()
	await _wait_portraits_idle()
	await _shot("afk3_map_boss_normal_night")

	# Victory R11 (normal night)
	var win_card: BattleResult = arena_scr.show_result_preview(true, _win_data())
	await _wait_portraits_idle()
	win_card.finish_animations()
	UiFx.cancel_custard_flights()
	await frames(5)
	await _shot("afk3_victory_normal_night")

	# Defeat R11 (normal night)
	var loss_card: BattleResult = arena_scr.show_result_preview(false, _loss_data())
	await _wait_portraits_idle()
	loss_card.finish_animations()
	UiFx.cancel_custard_flights()
	await frames(5)
	await _shot("afk3_defeat_normal_night")

	# Пузипедия (normal night) + Supreme detail
	main.call("_show_tab_internal", "goals", false, false)
	goals_scr.select_segment(1)
	if main.get("achievement_toast") != null and is_instance_valid(main.get("achievement_toast")):
		main.get("achievement_toast").call("clear")
	goals_scr.book_panel.scroll.scroll_vertical = 0
	await _wait_pedia_portraits(goals_scr.book_panel)
	await _shot("afk3_pedia_night")
	goals_scr.book_panel.supreme_cells[0].pressed.emit()
	await frames(6)
	await _shot("afk3_pedia_detail_night")
	goals_scr.detail.close()

	# === Group 2: Phone 1600x720 (compact 1.5x, night & day) ===
	main.call("_show_tab_internal", "campaign", false, false)
	await _set_view(Vector2i(1600, 720), true, 1.5, Vector4i(48, 0, 48, 0), true, true)
	GameData.afk.cleared = 7
	arena_scr.show_prep()
	await _wait_portraits_idle()
	await _shot("afk3_map_ch1_phone_night")

	arena_scr.open_chest()
	await frames(6)
	await _shot("afk3_chest_phone_night")
	arena_scr.handle_back()

	arena_scr.start_campaign_battle()
	await frames(6)
	_freeze_mid_battle(arena_scr.arena)
	await _wait_portraits_idle()
	await _shot("afk3_battle_2d_phone_night")
	_unfreeze_and_clear(arena_scr)

	GameData.night_mode = false
	await frames(6)
	var win_ph: BattleResult = arena_scr.show_result_preview(true, _win_data())
	await _wait_portraits_idle()
	win_ph.finish_animations()
	UiFx.cancel_custard_flights()
	await frames(5)
	await _shot("afk3_victory_phone_day")

	# === Group 3: Narrow compact 853x546 (1280x820 @ 1.5x) ===
	GameData.afk.cleared = 79
	await _set_view(Vector2i(1280, 820), true, 1.5, Vector4i.ZERO, true, false)
	arena_scr.show_prep()
	await _wait_portraits_idle()
	await _shot("afk3_map_boss_compact853_day")

	GameData.night_mode = true
	await frames(5)
	arena_scr.open_chest()
	await frames(6)
	await _shot("afk3_chest_compact853")
	arena_scr.handle_back()

	# === Group 4: High-res 2560x1440 (normal 1.0x) ===
	await _set_view(Vector2i(2560, 1440), false, 1.0, Vector4i.ZERO, false, false)
	arena_scr.show_prep()
	await _wait_portraits_idle()
	await _shot("afk3_map_boss_2560_day")

	Settings.set_battle_speed(saved_spd)
	Settings.set_graphics_3d(saved_3d)
	UiWindow.clear_override()
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	Platform.clear_force()
	main.queue_free()
	await frames(4)
	finish()


func _freeze_mid_battle(a: BattleArena) -> void:
	if not is_instance_valid(a):
		return
	a.pl_team[0]["hp"] = maxi(1, int(a.pl_team[0]["max"]) * 3 / 4)
	a.en_team[0]["hp"] = maxi(1, int(a.en_team[0]["max"]) / 2)
	a._refresh_stage()
	a.set_app_paused(true)


func _unfreeze_and_clear(scr: ScreenBase) -> void:
	if is_instance_valid(scr.arena):
		scr.arena.set_app_paused(false)
	scr.clear_arena()


func _win_data() -> Dictionary:
	return {
		"won": true, "stage": 19, "label": "1-20", "first_clear": true,
		"reward": {"custard": 180, "exp": 210, "crystal": 40, "scroll": 1, "star_scroll": 1},
		"chapter_done": true, "next_label": "2-1",
		"stars": 3, "star_flags": [true, true, true], "en_count": 3,
	}


func _loss_data() -> Dictionary:
	return {
		"won": false, "stage": 79, "label": "4-20", "first_clear": false,
		"reward": {}, "chapter_done": false, "next_label": "4-20",
		"stars": 0, "star_flags": [false, false, false], "en_count": 3,
	}


func _seed_pedia() -> void:
	var seen: Array[String] = []
	var tiers: Dictionary = {}
	var supremes: Array[String] = []
	for key: String in CollectionBook.combo_keys():
		var e: Array[int] = CollectionBook.combo_elements(key)
		if e[0] == e[1] or (e[0] + e[1]) % 3 != 2:
			seen.append(CollectionBook.combo_entry(key))
			tiers[key] = 0 if e[0] == e[1] else ((e[0] + e[1]) % 4 + 1)
	var sup_keys: Array[String] = CollectionBook.supreme_keys()
	for i in range(3):
		seen.append(CollectionBook.supreme_entry(sup_keys[i]))
		supremes.append(SpeciesInfo.combo_key_of("s:" + sup_keys[i]))
	for i in range(6):
		seen.append(CollectionBook.mutation_entry(str(GameData.MUTATIONS[i]["id"])))
	for i in range(5):
		seen.append(CollectionBook.variant_entry(i))
	GameData.goals_state.book.from_dict({
		"seen": seen, "tiers": tiers, "supremes": supremes, "claimed": 2,
	})
	var sup: Dictionary = GameData._build_supreme(9301, "2_6_4", [28, 28, 28, 28, 28], [])
	GameData.roster.append(sup)
	GameData.goals_state.publish(GameData)


func _wait_portraits_idle() -> void:
	await frames(6)
	for _i in range(120):
		if Portraits.pending_count() == 0:
			break
		await frames(1)
	await wait(0.15)
	await frames(4)


func _wait_pedia_portraits(book: GoalsBookPanel) -> void:
	await frames(6)
	for _i in range(180):
		book._bake_next_visible()
		await frames(1)
		if Portraits.pending_count() == 0:
			var pending: bool = false
			var area: Rect2 = book.scroll.get_global_rect()
			for cell in book.cells:
				if cell.needs_portrait() and area.intersects(cell.get_global_rect()):
					pending = true
					break
			if not pending:
				break
	await wait(0.15)
	await frames(4)


func _dismiss_popups(main: Control) -> void:
	if is_instance_valid(main.daily_gift_dialog) and main.daily_gift_dialog.visible:
		main.daily_gift_dialog.hide()
	if main.get("chest_dialog") != null and is_instance_valid(main.get("chest_dialog")):
		(main.get("chest_dialog") as Control).hide()


func _set_view(
	win_sz: Vector2i, compact: bool, scale: float, safe: Vector4i, phone: bool, night: bool
) -> void:
	Platform.force_phone(phone)
	GameData.night_mode = night
	DisplayServer.window_set_size(win_sz)
	UiWindow.set_override(compact, scale)
	UiWindow.set_safe_area_override(safe)
	await frames(6)


func _shot(tag: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	check(img.save_png(_out_dir.path_join(tag + ".png")) == OK, "saved " + tag)
	print("SMOKE shot: ", tag)
