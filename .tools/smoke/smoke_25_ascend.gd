extends "res://__smoke/smoke_base.gd"
## AFK-2 ascension smoke (real buttons): fill by picker, ascend, ascend best + confirm, back.


func _ready() -> void:
	await _run_unit_suite()
	GameData.new_game()
	var target: Dictionary = _make_pet(2, 1, 3, 20, 101)
	var mat1: Dictionary = _make_pet(1, 1, 3, 5, 102)
	var fod1: Dictionary = _make_pet(2, 4, 6, 4, 103)
	var mat2: Dictionary = _make_pet(1, 1, 3, 3, 104)
	var fod2: Dictionary = _make_pet(3, 7, 8, 2, 105)
	for p: Dictionary in [target, mat1, fod1, mat2, fod2]:
		GameData.roster.append(p)
	var target_uid: int = int(target["uid"])
	GameData.roster_changed.emit()

	var main: Control = await spawn_main()
	main.call("_show_tab_internal", "home", false, false)
	await frames(4)
	var home: ScreenBase = main.call("get_screen", "home") as ScreenBase
	home.select_uid(target_uid)
	await frames(3)

	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	check(hero._ascend_btn.visible and hero._ascend_btn.has_red_dot(),
		"hero panel shows ascend entry with red dot")
	hero._ascend_btn.pressed.emit()
	await frames(3)

	var overlay: AscendOverlay = home.get_node("ModalLayer/AscendOverlay") as AscendOverlay
	check(overlay.visible, "ascend overlay opened via hero button")
	check(overlay.ascend_btn.disabled, "ascend disabled when slots empty")

	# 1. Fill Material via picker
	overlay.get_material_slots()[0].slot_btn.pressed.emit()
	await frames(3)
	check(overlay.picker.visible, "material picker opened")
	var mat_cards: Array[CreatureCard] = overlay.picker.get_visible_cards()
	check(not mat_cards.is_empty(), "material candidates present")
	mat_cards[0].pressed.emit()
	await frames(3)
	check(not overlay.picker.visible and overlay.get_material_slots()[0].bound_uid >= 0,
		"material picked into slot")

	# 2. Fill Fodder via picker
	overlay.get_fodder_slots()[0].slot_btn.pressed.emit()
	await frames(3)
	check(overlay.picker.visible, "fodder picker opened")
	var fod_cards: Array[CreatureCard] = overlay.picker.get_visible_cards()
	var picked: bool = false
	for card: CreatureCard in fod_cards:
		if not card.disabled:
			card.pressed.emit()
			picked = true
			break
	check(picked, "enabled fodder picked into slot")
	await frames(3)
	check(not overlay.ascend_btn.disabled, "ascend button enabled after filling slots")

	# 3. Manual ascend (2* -> 3*)
	var stars_before: int = AfkRules.stars_of(GameData.get_by_uid(target_uid))
	overlay.ascend_btn.pressed.emit()
	await frames(4)
	check(AfkRules.stars_of(GameData.get_by_uid(target_uid)) == stars_before + 1,
		"manual ascend gained 1 star")
	check(overlay.get_material_slots()[0].bound_uid == -1, "material slot cleared after ascend")

	# 4. Ascend best + confirmation (3* -> 4*)
	check(not overlay.best_btn.disabled, "ascend best enabled for next star")
	overlay.best_btn.pressed.emit()
	await frames(3)
	check(overlay.confirm_dialog.visible, "ascend best opened confirmation")
	main.call("back_pressed")
	await frames(2)
	check(not overlay.confirm_dialog.visible and overlay.visible,
		"back closed confirmation without closing overlay")
	overlay.best_btn.pressed.emit()
	await frames(3)
	overlay.confirm_dialog.confirm_btn.pressed.emit()
	await frames(4)
	check(AfkRules.stars_of(GameData.get_by_uid(target_uid)) == stars_before + 2,
		"ascend best + confirm gained 2nd star")

	# 5. Back closes overlay cleanly
	main.call("back_pressed")
	await frames(3)
	check(not overlay.visible, "back closed ascension overlay")

	UiFx.cancel_custard_flights()
	main.queue_free()
	await frames(4)
	finish()


func _make_pet(rar: int, e1: int, e2: int, lvl: int, seed_v: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var p: Dictionary = GameData.make_summoned(rar, rng)
	p["e1"] = mini(e1, e2)
	p["e2"] = maxi(e1, e2)
	p["lvl"] = lvl
	return p


func _run_unit_suite() -> void:
	var suite: Node = load("res://tests/test_afk2_ascend_ui.gd").new()
	add_child(suite)
	for method: Dictionary in suite.get_method_list():
		var m_name: String = str(method["name"])
		if not m_name.begins_with("test_"):
			continue
		GameData.new_game()
		suite.get("fails").clear()
		await suite.call(m_name)
		var errs: PackedStringArray = suite.get("fails")
		check(errs.is_empty(), m_name + ": " + "; ".join(errs))
	suite.free()
