extends "res://tests/test_case.gd"

const HOME: PackedScene = preload("res://screens/home.tscn")
const DIALOG: PackedScene = preload("res://ui/postcard/postcard_dialog.tscn")


## Only the pixel readback is substituted under the dummy renderer. Shots use the real GPU.
class SampleRender extends PostcardRender:
	func capture_image() -> Image:
		var image: Image = Image.create(720, 1008, false, Image.FORMAT_RGBA8)
		image.fill(Color("#231338"))
		image.fill_rect(Rect2i(100, 100, 520, 600), Color("#f472b6"))
		return image


static func seed_fixture() -> void:
	seed(621)
	GameData.roster.clear()
	GameData.team.clear()
	GameData.custard = 600
	for r in range(1, 6):
		var p: Dictionary = GameData.make_wild(12 + r * 5, mini(r - 1, 4))
		p["uid"] = 620 + r
		p["rar"] = r
		p["pass"] = GameData.roll_passives(r)
		p["fav"] = r == 2
		if r == 2:
			p["nick"] = "Лунный персик"
		GameData.roster.append(p)
	var legend: Dictionary = GameData.make_supreme_demo("0_8_4")
	legend["uid"] = 626
	GameData.roster.append(legend)
	GameData.next_uid = 627
	GameData.team.assign([621, 623, 626])
	GameData.lab_pair.assign([621, 622])
	GameData.roster_changed.emit()
	GameData.team_changed.emit()


func test_heart_resorts_without_changing_selection() -> void:
	var screen: ScreenBase = _home()
	var uid: int = int(GameData.roster[0]["uid"])
	screen.select_uid(uid)
	await _frames()
	var hero: HeroPanel = screen.get_node("Content/HeroPanel")
	hero._favorite_btn.button_pressed = true
	await _frames()
	ok(GameData.is_favorite(uid), "heart writes shared data")
	eq(screen._selected_uid, uid, "selected pet retained")
	eq(screen._card_pool[0].uid, uid, "favorite comes first")
	ok(screen._card_pool[0]._favorite_badge.visible, "grid heart badge")
	eq(screen._card_pool[0]._favorite_badge.mouse_filter, Control.MOUSE_FILTER_IGNORE,
		"badge does not consume card selection")
	eq(hero._favorite_btn.icon, UiIcons.get_icon("heart"), "filled heart")
	eq(hero._favorite_btn.tooltip_text, "Убрать из избранного", "on tooltip")
	ok(hero._release_btn.disabled, "release disabled")
	eq(hero._release_btn.text, "Отпустить (в избранном)", "favorite reason takes precedence")
	eq(hero._release_btn.tooltip_text, "Сними сердечко, чтобы отпустить", "release help")
	eq(GameData.release(uid), 0, "release refused")
	hero._favorite_btn.button_pressed = false
	await _frames()
	eq(hero._favorite_btn.icon, UiIcons.get_icon("heart_outline"), "outline restored")
	eq(hero._favorite_btn.tooltip_text, "В избранное", "off tooltip")
	ok(not screen._card_pool[-1]._favorite_badge.visible, "pooled badge reset")
	screen.free()


func test_nickname_and_breed_then_reset() -> void:
	var screen: ScreenBase = _home()
	var p: Dictionary = GameData.roster[0]
	var uid: int = int(p["uid"])
	screen.select_uid(uid)
	await _frames()
	var hero: HeroPanel = screen.get_node("Content/HeroPanel")
	ok(not hero._breed_lbl.visible, "no duplicate breed without nickname")
	screen.open_rename_dialog(uid)
	screen._rename_dialog._input.text = "Лунный персик"
	screen._rename_dialog._save_btn.pressed.emit()
	await _frames()
	eq(hero._name_lbl.text, "Лунный персик", "nickname is the heading")
	eq(hero._breed_lbl.text, str(p["name"]), "breed remains below")
	ok(hero._breed_lbl.visible, "breed visible after rename")
	for card: CreatureCard in screen._card_pool:
		if card.uid == uid:
			ok(card._breed_lbl.visible, "grid subtitle")
			eq(card._breed_lbl.text, str(p["name"]), "grid breed unchanged")
	GameData.rename(uid, "")
	await _frames()
	ok(not hero._breed_lbl.visible, "reset removes subtitle")
	screen.free()


func test_compact_heart_save_and_team_badge() -> void:
	var screen: ScreenBase = _home()
	var uid: int = int(GameData.team[0])
	GameData.set_favorite(uid, true)
	screen.select_uid(uid)
	screen.set_compact(true)
	await _frames()
	var hero: HeroPanel = screen.get_node("Content/HeroPanel")
	for button: Button in [hero._favorite_btn, hero._postcard_btn, hero._rename_icon_btn]:
		ok(button.custom_minimum_size.x >= 56 and button.custom_minimum_size.y >= 56,
			"compact touch size")
	eq(hero._postcard_btn.text, "", "compact save uses icon")
	eq(hero._postcard_btn.tooltip_text, "Сохранить карточку", "save tooltip")
	ok(screen._team_slots[0]._favorite_badge.visible, "team badge")
	screen.free()


func test_dialog_saves_once_focus_and_back() -> void:
	var dialog: PostcardDialog = DIALOG.instantiate()
	dialog.renderer = SampleRender.new()
	add_child(dialog)
	dialog.open_for(GameData.roster[0])
	eq(dialog.state, PostcardDialog.State.RENDERING, "rendering state is immediate")
	eq(dialog.status_label.text, "Рисуем карточку…", "rendering text")
	dialog.open_for(GameData.roster[1])
	eq(dialog.renderer.render_count, 1, "double press creates one job")
	await _frames(6)
	eq(dialog.state, PostcardDialog.State.SAVED, "saved state")
	eq(dialog.status_label.text, "Карточка сохранена", "desktop saved text")
	eq(dialog.result["gallery"], "", "desktop has no gallery copy")
	var image: Image = Image.load_from_file(str(dialog.result["path"]))
	eq(image.get_size(), CardExport.SIZE, "saved PNG loads at print size")
	ok(image.get_pixel(0, 0) != image.get_pixel(200, 200), "PNG preserves pixel variety")
	ok(dialog.done_button.has_focus(), "done focused for gamepad")
	ok(dialog.renderer.viewport == null, "viewport freed after save")
	ok(dialog.handle_back() and not dialog.visible, "back closes")
	ok(not dialog.handle_back(), "hidden dialog does not consume back")
	dialog.free()


func test_dialog_failure_and_cancellation() -> void:
	var dialog: PostcardDialog = DIALOG.instantiate()
	add_child(dialog)
	dialog.open_for(GameData.roster[0])
	ok(dialog.handle_back(), "back while drawing closes")
	await _frames(5)
	eq(dialog.state, PostcardDialog.State.IDLE, "cancel cannot publish stale result")
	ok(dialog.result.is_empty() and dialog.renderer.viewport == null, "cancel releases job")
	if not Portraits.is_supported():
		dialog.open_for(GameData.roster[0])
		await _frames(6)
		eq(dialog.state, PostcardDialog.State.FAILED, "dummy renderer fails safely")
		eq(dialog.status_label.text, "Не получилось сохранить карточку", "failure text")
		ok(not dialog.folder_button.visible, "no folder action on failure")
		ok(dialog.renderer.viewport == null, "failure releases viewport")
	dialog.free()


func test_postcard_all_frames_names_and_traits() -> void:
	seed_fixture()
	var previous_3d: bool = Settings.graphics_3d
	Settings.set_graphics_3d(false)
	for p: Dictionary in GameData.roster:
		var card := PostcardCard.new()
		add_child(card)
		card.bind(p, bool(p.get("supreme", false)))
		eq(card.size, Vector2(CardExport.SIZE), "fixed print dimensions")
		eq(card.frame_color, UiTokens.rarity_color(int(p["rar"])), "rarity frame")
		eq(card._stats, GameData.calc_stats(p), "five calculated stats")
		eq(card._stats.size(), 5, "all stats printed")
		if bool(p.get("supreme", false)):
			ok(card._frame != null and card._frame.material is ShaderMaterial, "Supreme foil")
			ok(card.art != null and card.portrait == null, "Supreme art mode")
		else:
			ok(card.portrait != null and card.art == null, "model portrait")
			ok(card.portrait.creature() is Tubby3D, "printed portrait remains 3D")
			ok(not Settings.graphics_3d, "export keeps player's graphics preference")
		for name: String in card.mutation_names():
			ok(card.mutation_label.text.contains(name), "mutation name " + name)
		for name: String in card.passive_names():
			ok(card.passive_label.text.contains(name), "passive name " + name)
		card.free()
	Settings.set_graphics_3d(previous_3d)


func test_real_render_when_available() -> void:
	if not Portraits.is_supported():
		info("postcard GPU image checks run in shot_stage6g_cards (headless has no pixels)")
		return
	var render := PostcardRender.new()
	add_child(render)
	var image: Image = await render.render(GameData.roster[0])
	ok(image != null, "real image captured")
	if image != null:
		eq(image.get_size(), CardExport.SIZE, "real print size")
		ok(image.get_pixel(60, 60) != image.get_pixel(360, 400), "real image has detail")
	render.free()


func _home() -> ScreenBase:
	Settings.set_value("home_filter", -1)
	var screen: ScreenBase = HOME.instantiate()
	add_child(screen)
	screen.on_show()
	return screen


func _frames(count: int = 3) -> void:
	for i in count:
		await get_tree().process_frame
