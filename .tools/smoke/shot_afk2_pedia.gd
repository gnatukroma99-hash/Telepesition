extends "res://__smoke/smoke_base.gd"
## AFK-2 Пузипедия (60 species) screenshots:
## - Early book (few found)
## - Rich book (most found, Supremes found)
## - Hybrid detail modal
## - Supreme Legend detail modal
## Across phone 1600x720, normal 1280x820, compact 853x546, day & night.

var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	GameData.new_game()
	GameData.claim_daily_gift()
	Settings.set_graphics_3d(false)
	var main: Control = await spawn_main()
	_dismiss_popups(main)
	main.call("_show_tab_internal", "goals", false, false)
	await frames(4)
	var screen: GoalsScreen = main.call("get_screen", "goals") as GoalsScreen
	screen.select_segment(1)
	await frames(5)

	# 1) Early book (only the 3 starting founders): normal day + phone night
	await _set_view(Vector2i(1280, 820), false, 1.0, Vector4i.ZERO, false, false)
	screen.book_panel.refresh()
	screen.book_panel.scroll.scroll_vertical = 0
	await _wait_portraits(screen.book_panel)
	await _shot("afk2_pedia_early_normal_day")

	await _set_view(Vector2i(1600, 720), true, 1.5, Vector4i(76, 0, 76, 0), true, true)
	screen.book_panel.scroll.scroll_vertical = 0
	await _wait_portraits(screen.book_panel)
	await _shot("afk2_pedia_early_phone_night")

	# 2) Rich book (most hybrids + 3 Supremes + mutations + colours)
	_seed_rich_book()
	if main.get("achievement_toast") != null and is_instance_valid(main.get("achievement_toast")):
		main.get("achievement_toast").call("clear")
	screen.refresh()
	await _set_view(Vector2i(1280, 820), false, 1.0, Vector4i.ZERO, false, true)
	screen.book_panel.scroll.scroll_vertical = 0
	await _wait_portraits(screen.book_panel)
	await _shot("afk2_pedia_rich_normal_night")

	await _set_view(Vector2i(1280, 820), false, 1.0, Vector4i.ZERO, false, false)
	await _wait_portraits(screen.book_panel)
	await _shot("afk2_pedia_rich_normal_day")

	await _set_view(Vector2i(1600, 720), true, 1.5, Vector4i(76, 0, 76, 0), true, true)
	screen.book_panel.scroll.scroll_vertical = 0
	await _wait_portraits(screen.book_panel)
	await _shot("afk2_pedia_rich_phone_night")

	await _set_view(Vector2i(1280, 820), true, 1.5, Vector4i.ZERO, true, true)
	screen.book_panel.scroll.scroll_vertical = 0
	await _wait_portraits(screen.book_panel)
	await _shot("afk2_pedia_rich_compact853")

	# 3) Hybrid detail modal (normal day + phone night)
	await _set_view(Vector2i(1280, 820), false, 1.0, Vector4i.ZERO, false, false)
	screen.book_panel.hybrid_cells[1].pressed.emit()
	await wait(0.35)
	await frames(6)
	await _shot("afk2_pedia_hybrid_detail_day")

	await _set_view(Vector2i(1600, 720), true, 1.5, Vector4i(76, 0, 76, 0), true, true)
	await frames(6)
	await _shot("afk2_pedia_hybrid_detail_phone")
	screen.detail.close()
	await frames(3)

	# 4) Supreme Legend detail modal (normal night + phone day + compact 853)
	await _set_view(Vector2i(1280, 820), false, 1.0, Vector4i.ZERO, false, true)
	screen.book_panel.supreme_cells[0].pressed.emit()
	await wait(0.25)
	await frames(6)
	await _shot("afk2_pedia_supreme_detail_night")

	await _set_view(Vector2i(1600, 720), true, 1.5, Vector4i(76, 0, 76, 0), true, false)
	await frames(6)
	await _shot("afk2_pedia_supreme_detail_phone_day")

	await _set_view(Vector2i(1280, 820), true, 1.5, Vector4i.ZERO, true, true)
	await frames(6)
	await _shot("afk2_pedia_supreme_detail_compact853")
	screen.detail.close()

	UiWindow.clear_override()
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	Platform.clear_force()
	main.queue_free()
	await frames(4)
	finish()


func _seed_rich_book() -> void:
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
		var sk: String = sup_keys[i]
		seen.append(CollectionBook.supreme_entry(sk))
		supremes.append(SpeciesInfo.combo_key_of("s:" + sk))
	for i in range(7):
		seen.append(CollectionBook.mutation_entry(str(GameData.MUTATIONS[i]["id"])))
	for i in range(5):
		seen.append(CollectionBook.variant_entry(i))
	GameData.goals_state.book.from_dict({
		"seen": seen, "tiers": tiers, "supremes": supremes, "claimed": 2,
	})
	# Put a matching hybrid (0_1) and Supreme (2_6_4) in roster so owned_count > 0
	var hyb: Dictionary = GameData._build_hybrid(9101, 0, 1, {
		"tier": 3, "v": 0, "rar": 3, "lvl": 12, "genes": [22, 22, 22, 22, 22], "muts": [],
	})
	var sup: Dictionary = GameData._build_supreme(9102, "2_6_4", [28, 28, 28, 28, 28], [])
	GameData.roster.append(hyb)
	GameData.roster.append(sup)
	GameData.goals_state.publish(GameData)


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


func _wait_portraits(book: GoalsBookPanel) -> void:
	await frames(6)
	for _i in range(220):
		book._bake_next_visible()
		await frames(1)
		if Portraits.pending_count() == 0 and not _any_visible_pending(book):
			break
	await wait(0.18)
	await frames(4)


func _any_visible_pending(book: GoalsBookPanel) -> bool:
	var area: Rect2 = book.scroll.get_global_rect()
	for cell in book.cells:
		if cell.needs_portrait() and area.intersects(cell.get_global_rect()):
			return true
	return false


func _shot(tag: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	check(img.save_png(_out_dir.path_join(tag + ".png")) == OK, "saved " + tag)
	print("SMOKE shot: ", tag)
