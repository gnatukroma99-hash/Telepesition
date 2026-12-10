extends "res://__smoke/smoke_base.gd"
## AFK-1 Campaign smoke: new game -> fight 1-1 in auto at x2 -> result -> «Дальше» -> 1-2 ->
## return to map -> claim the chest.


func _ready() -> void:
	Settings.set_graphics_3d(false)
	var saved_spd: int = Settings.battle_speed
	GameData.new_game()
	# Level the starting team slightly so stage 1-1 and 1-2 win deterministically and fast in auto.
	for uid_v in GameData.team:
		GameData.level_up(int(uid_v), 4)
	GameData.afk.auto_battle = true
	Settings.set_battle_speed(2)

	var main = await spawn_main()
	main._show_tab("campaign")
	await frames(4)
	var arena_scr = main.get_screen("campaign")
	check(arena_scr != null, "arena screen found")
	check(arena_scr.campaign_map.visible, "campaign map visible on Поход tab")
	check(CoachTarget.find(get_tree(), "fight") != null, "CoachTarget 'fight' visible")
	check(CoachTarget.find(get_tree(), "chest") != null, "CoachTarget 'chest' visible")

	# 1) Start stage 1-1 via the real «В бой» button
	arena_scr.campaign_map.stage_card._fight_btn.pressed.emit()
	await frames(3)
	var arena: BattleArena = arena_scr.arena
	check(arena != null and arena.is_active(), "stage 1-1 battle started")
	check(arena.is_auto_enabled(), "auto battle is ON")
	check(arena.effective_battle_speed() == 2, "battle speed is x2")

	# Wait for auto battle to finish 1-1 completely by itself (no manual skill calls!)
	var t0: int = Time.get_ticks_msec()
	while not is_instance_valid(arena_scr.result_panel) and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
	check(is_instance_valid(arena_scr.result_panel), "1-1 finished in auto -> BattleResult shown")
	check(GameData.campaign_cleared() == 1, "stage 1-1 cleared (got %d)" % GameData.campaign_cleared())

	# 2) Press «Дальше · 1-2» to launch stage 1-2 right away
	var res_card: BattleResult = arena_scr.result_panel as BattleResult
	check(res_card != null and res_card._next_btn.visible, "«Дальше» button visible on win")
	check(res_card._next_btn.text.find("1-2") != -1, "«Дальше» shows 1-2")
	res_card._next_btn.pressed.emit()
	await frames(3)
	var arena2: BattleArena = arena_scr.arena
	check(arena2 != null and arena2.is_active(), "stage 1-2 battle started from «Дальше»")
	check(arena2.stage_index == 1, "stage 1-2 has stage_index == 1")
	check(arena2.is_auto_enabled() and arena2.effective_battle_speed() == 2, "auto & x2 preserved")

	# Wait for auto battle 1-2 to finish
	t0 = Time.get_ticks_msec()
	while not is_instance_valid(arena_scr.result_panel) and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
	check(is_instance_valid(arena_scr.result_panel), "1-2 finished in auto -> BattleResult shown")
	check(GameData.campaign_cleared() == 2, "stage 1-2 cleared (got %d)" % GameData.campaign_cleared())

	# 3) Back to map & claim the idle chest
	var res2: BattleResult = arena_scr.result_panel as BattleResult
	res2._map_btn.pressed.emit()
	await frames(4)
	check(arena_scr.campaign_map.visible, "returned to campaign map")
	arena_scr.campaign_map.chest_button.pressed.emit()
	await frames(3)
	var dlg: ChestDialog = arena_scr.chest_dialog
	check(dlg.visible, "chest dialog opened from chest button")
	var cust_before: int = GameData.currency("custard")
	var exp_before: int = GameData.currency("exp")
	dlg._claim_btn.pressed.emit()
	await frames(3)
	check(GameData.currency("custard") > cust_before, "chest claim added custard")
	check(GameData.currency("exp") > exp_before, "chest claim added exp")
	check(dlg.handle_back(), "back closes chest dialog")
	check(not dlg.visible, "chest dialog closed")

	Settings.set_battle_speed(saved_spd)
	finish()
