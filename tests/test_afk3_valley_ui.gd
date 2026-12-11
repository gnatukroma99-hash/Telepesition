extends "res://tests/test_case.gd"
## AFK-3 Valley UI tests: entries open their screens, Arena has no entry (wobbles),
## drag vs tap, pan bounds, chest opens chest, dots follow valley_badges, walkers count
## min(10, roster), and plate switching per variant (day / night / winter).

const MAIN: PackedScene = preload("res://scenes/Main.tscn")


func _frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _spawn_main():
	GameData.new_game()
	GameData.set_tutorial_step(TutorialSteps.DONE)
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	main._chest_pending = false
	main._daily_pending = false
	main.chest_dialog.hide()
	main.daily_gift_dialog.hide()
	return main


func test_entries_arena_chest_and_temple_back() -> void:
	var main = await _spawn_main()
	var valley: ValleyScreen = main.get_screen("valley") as ValleyScreen
	ok(valley != null, "ValleyScreen exists")
	eq(valley.get_entry("arena"), null, "Arena has no entry button yet")

	for b: Dictionary in ValleyRules.entries():
		var id: String = str(b["id"])
		var tab: String = str(b["tab"])
		main._show_tab("valley")
		await _frames(2)
		var entry: BaseButton = valley.get_entry(id) as BaseButton
		ok(entry != null, "entry exists for " + id)
		entry.pressed.emit()
		await _frames(3)
		eq(main.current_tab, tab, "%s opens tab %s" % [id, tab])

	# Temple «Назад» button returns to Valley
	main._show_tab("supremes")
	await _frames(3)
	var legends: ScreenBase = main.get_screen("supremes")
	var back_btn: Button = legends.find_child("BackBtn", true, false) as Button
	ok(back_btn != null and back_btn.visible, "Temple has visible Back button")
	back_btn.pressed.emit()
	await _frames(3)
	eq(main.current_tab, "valley", "Temple Back button returns to Valley")

	# Chest button opens ChestDialog
	(valley.get_chest_button() as BaseButton).pressed.emit()
	await _frames(3)
	ok(main.chest_dialog.visible, "Valley chest opens ChestDialog")
	main.chest_dialog.handle_back()

	# Tapping Arena area wobbles without navigating
	var plate: Rect2 = valley.plate_rect()
	var ar: Rect2 = ValleyRules.building("arena")["rect"] as Rect2
	var arena_pt: Vector2 = plate.position + ar.get_center() * plate.size
	ok(valley._try_tap_arena(arena_pt), "tapping Arena triggers wobble")
	ok(valley._fx_layer.get_arena_wobble() > 0.5, "Arena wobble active")
	eq(main.current_tab, "valley", "Arena tap stays in Valley")

	main.free()
	await _frames(2)


func test_pan_bounds_and_drag_vs_tap() -> void:
	var main = await _spawn_main()
	var valley: ValleyScreen = main.get_screen("valley") as ValleyScreen

	valley.set_pan(Vector2(5.0, -5.0))
	eq(valley.get_pan(), Vector2(1.0, -1.0), "pan clamped to [-1..1]")
	valley.set_pan(Vector2(-3.0, 2.5))
	eq(valley.get_pan(), Vector2(-1.0, 1.0), "pan clamped both directions")
	valley.set_pan(Vector2.ZERO)

	# Simulate a finger drag starting over Супердом -> must NOT open home tab
	var home_entry: Control = valley.get_entry("home")
	var start_scr: Vector2 = home_entry.get_global_rect().get_center()
	valley._handle_pointer_button(true, 0, start_scr, true)
	valley._handle_pointer_drag(0, start_scr + Vector2(-60.0, -50.0))
	valley._handle_pointer_button(false, 0, start_scr + Vector2(-60.0, -50.0), true)
	await _frames(3)
	eq(main.current_tab, "valley", "drag never presses a building")

	main.free()
	await _frames(2)


func test_badges_walkers_and_plate_variants() -> void:
	var old_m: int = Season.month_override
	var main = await _spawn_main()
	var valley: ValleyScreen = main.get_screen("valley") as ValleyScreen

	# Walkers count = min(10, roster.size())
	eq(valley.get_walker_count(), 3, "new game has 3 walking founders")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for _i in range(12):
		GameData.roster.append(GameData.make_summoned(2, rng))
	GameData.roster_changed.emit()
	await _frames(2)
	eq(valley.get_walker_count(), ValleyRules.WALKER_CAP, "walkers capped at 10")
	for uv: Vector2 in valley.get_walkers().walker_uvs():
		ok(uv.y >= 0.38 and uv.y <= 0.96, "walker on cobblestone paths (y=%.2f)" % uv.y)

	# Dots follow GameData.valley_badges()
	var badges: Dictionary = GameData.valley_badges()
	for id: String in valley._ribbons:
		var rib: ValleyRibbon = valley._ribbons[id] as ValleyRibbon
		eq(rib.has_badge(), bool(badges.get(id, false)), "ribbon dot matches badge: " + id)
	eq(valley._chest_dot.visible, bool(badges.get("chest", false)), "chest dot matches badge")

	# Plate per variant (day / winter / night)
	var bd: ValleyBackdrop = valley.get_backdrop() as ValleyBackdrop
	Season.month_override = 6
	GameData.night_mode = false
	valley.refresh()
	eq(bd._plate_path, ValleyRules.PLATES["day"], "June day uses day plate")

	Season.month_override = 12
	GameData.night_mode = false
	valley.refresh()
	eq(bd._plate_path, ValleyRules.PLATES["winter"], "December day uses winter plate")

	GameData.night_mode = true
	valley.refresh()
	eq(bd._plate_path, ValleyRules.PLATES["night"], "Night wins over winter")

	Season.month_override = old_m
	GameData.night_mode = true
	main.free()
	await _frames(2)
