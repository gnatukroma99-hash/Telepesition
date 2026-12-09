extends "res://tests/test_case.gd"

const HOME_SCENE: PackedScene = preload("res://screens/home.tscn")


func _pet(rar: int, e1: int, e2: int, lvl: int = 1, seed_v: int = 1) -> Dictionary:
	var p: Dictionary = GameData.make_summoned(rar, make_rng(seed_v + rar * 1000 + e1 * 10 + e2))
	if rar < 5:
		p["e1"] = mini(e1, e2)
		p["e2"] = maxi(e1, e2)
	p["lvl"] = lvl
	return p


func _add(p: Dictionary) -> int:
	GameData.roster.append(p)
	return int(p["uid"])


func test_overlay_opens_from_hero_and_follows_ascend_cost() -> void:
	var target_uid: int = _add(_pet(3, 1, 3, 10, 1))
	var mat_uid: int = _add(_pet(1, 1, 3, 5, 2))
	var fod_uid: int = _add(_pet(3, 5, 6, 1, 3))
	GameData.roster_changed.emit()

	var home: ScreenBase = HOME_SCENE.instantiate() as ScreenBase
	add_child(home)
	home.on_show()
	home.select_uid(target_uid)
	await _frames(3)

	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	ok(hero._ascend_btn.visible, "ascend entry visible below top star")
	ok(hero._ascend_btn.has_red_dot(), "red dot shown when auto_pick is available")

	hero._ascend_btn.pressed.emit()
	await _frames(2)
	var overlay: AscendOverlay = home.get_node("ModalLayer/AscendOverlay") as AscendOverlay
	ok(overlay.visible, "ascend overlay opens from hero panel")
	var cost: Dictionary = GameData.ascend_cost(target_uid)
	eq(overlay.get_material_slots().size(), int(cost["material"]), "material slot count")
	eq(overlay.get_fodder_slots().size(), int(cost["fodder"]), "fodder slot count")
	ok(overlay.ascend_btn.disabled, "ascend button disabled while slots empty")
	ok(not overlay.best_btn.disabled, "ascend best enabled when candidates exist")
	ok(mat_uid > 0 and fod_uid > 0, "valid uids")
	home.free()


func test_picker_filters_blocked_and_ascend_removes_used() -> void:
	var target_uid: int = _add(_pet(3, 1, 3, 10, 11))
	var mat_ok: int = _add(_pet(2, 1, 3, 8, 12))
	var mat_fav: int = _add(_pet(1, 1, 3, 1, 13))
	var fod_ok: int = _add(_pet(3, 4, 7, 4, 14))
	GameData.set_favorite(mat_fav, true)
	GameData.roster_changed.emit()

	var home: ScreenBase = HOME_SCENE.instantiate() as ScreenBase
	add_child(home)
	home.on_show()
	home.select_uid(target_uid)
	await _frames(3)
	home.open_ascend_overlay(target_uid)
	await _frames(2)

	var overlay: AscendOverlay = home.get_node("ModalLayer/AscendOverlay") as AscendOverlay
	overlay.get_material_slots()[0].slot_btn.pressed.emit()
	await _frames(2)
	ok(overlay.picker.visible, "picker opens on material slot tap")
	var mat_cards: Array[CreatureCard] = overlay.picker.get_visible_cards()
	var shown_uids: Array[int] = []
	for c: CreatureCard in mat_cards:
		shown_uids.append(c.uid)
	ok(mat_ok in shown_uids, "eligible material listed")
	ok(not (mat_fav in shown_uids), "favourite excluded from picker")
	for team_u: Variant in GameData.team:
		ok(not (int(team_u) in shown_uids), "team member excluded from picker")
	mat_cards[0].pressed.emit()
	await _frames(2)
	ok(not overlay.picker.visible, "picker closes after pick")
	ok(overlay.ascend_btn.disabled, "still disabled until fodder picked")

	overlay.get_fodder_slots()[0].slot_btn.pressed.emit()
	await _frames(2)
	var fod_cards: Array[CreatureCard] = overlay.picker.get_visible_cards()
	var picked_fod: bool = false
	for c: CreatureCard in fod_cards:
		if c.uid == fod_ok:
			c.pressed.emit()
			picked_fod = true
			break
	ok(picked_fod, "eligible fodder picked")
	await _frames(2)
	ok(not overlay.ascend_btn.disabled, "ascend button enabled once pick is valid")

	var stars_before: int = AfkRules.stars_of(GameData.get_by_uid(target_uid))
	overlay.ascend_btn.pressed.emit()
	await _frames(3)
	eq(AfkRules.stars_of(GameData.get_by_uid(target_uid)), stars_before + 1, "star incremented")
	ok(GameData.get_by_uid(mat_ok).is_empty(), "used material removed")
	ok(GameData.get_by_uid(fod_ok).is_empty(), "used fodder removed")
	eq(overlay.get_material_slots()[0].bound_uid, -1, "slot cleared after ascension")
	UiFx.cancel_custard_flights()
	home.free()


func test_ascend_best_confirm_and_back_order() -> void:
	var target_uid: int = _add(_pet(2, 2, 4, 15, 21))
	var mat_uid: int = _add(_pet(1, 2, 4, 6, 22))
	var fod_uid: int = _add(_pet(2, 5, 8, 5, 23))
	GameData.roster_changed.emit()

	var home: ScreenBase = HOME_SCENE.instantiate() as ScreenBase
	add_child(home)
	home.on_show()
	home.select_uid(target_uid)
	await _frames(3)
	home.open_ascend_overlay(target_uid)
	await _frames(2)

	var overlay: AscendOverlay = home.get_node("ModalLayer/AscendOverlay") as AscendOverlay
	overlay.get_material_slots()[0].slot_btn.pressed.emit()
	await _frames(2)
	ok(home.handle_back() and not overlay.picker.visible and overlay.visible,
		"back closes picker first")

	overlay.best_btn.pressed.emit()
	await _frames(2)
	ok(overlay.confirm_dialog.visible, "ascend best opens confirmation")
	ok(overlay.confirm_dialog._refund_lbl.text.find("Вернётся") != -1,
		"confirmation shows refund text")
	ok(home.handle_back() and not overlay.confirm_dialog.visible and overlay.visible,
		"back closes confirmation before overlay")

	var stars_before: int = AfkRules.stars_of(GameData.get_by_uid(target_uid))
	overlay.best_btn.pressed.emit()
	await _frames(2)
	overlay.confirm_dialog.confirm_btn.pressed.emit()
	await _frames(3)
	eq(AfkRules.stars_of(GameData.get_by_uid(target_uid)), stars_before + 1,
		"confirm ascends target")
	ok(GameData.get_by_uid(mat_uid).is_empty() and GameData.get_by_uid(fod_uid).is_empty(),
		"auto-picked pets removed")
	ok(home.handle_back() and not overlay.visible, "back closes overlay")
	UiFx.cancel_custard_flights()
	home.free()


func test_top_star_and_cap_texts_and_card_stars() -> void:
	var pet: Dictionary = _pet(2, 1, 5, 40, 31)
	var uid: int = _add(pet)
	GameData.roster_changed.emit()

	var home: ScreenBase = HOME_SCENE.instantiate() as ScreenBase
	add_child(home)
	home.on_show()
	home.select_uid(uid)
	await _frames(3)

	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	ok(hero._cap_box.visible, "cap box shown at level cap")
	eq(hero._cap_hint.text, "Вознеси, чтобы поднять предел", "cap hint mentions ascension")
	eq(hero._ascend_btn.theme_type_variation, &"PrimaryButton", "ascend entry highlighted at cap")

	var max_s: int = AfkRules.max_stars(AfkRules.rarity_of(pet))
	pet["stars"] = max_s
	pet["lvl"] = AfkRules.cap_for_stars(max_s)
	GameData.roster_changed.emit()
	await _frames(3)
	ok(not hero._ascend_btn.visible, "ascend entry hidden at top star")
	ok(hero._cap_hint.text.find("Высшая звезда") != -1, "top star cap text")

	var found_stars: int = 0
	for card: CreatureCard in home._card_pool:
		if card.visible and card.uid == uid:
			found_stars = card._stars.get_filled_count()
			break
	eq(found_stars, max_s, "roster card shows ascended star count")

	home.open_ascend_overlay(uid)
	await _frames(2)
	var overlay: AscendOverlay = home.get_node("ModalLayer/AscendOverlay") as AscendOverlay
	ok(overlay._top_banner.visible, "overlay shows top star banner")
	ok(not overlay._actions_row.visible, "overlay hides ascend buttons at top star")
	home.free()


func _frames(count: int = 2) -> void:
	for _i in count:
		await get_tree().process_frame
