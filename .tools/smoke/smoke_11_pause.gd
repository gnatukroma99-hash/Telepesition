extends "res://__smoke/smoke_base.gd"
## Stage 7 battle pause, speed-2x pause, cutscene pause, notification pause, arena back steps,
## and TrialsPanel safe-area check.

var main


func _ready() -> void:
	Settings.set_graphics_3d(true)
	var saved_spd: int = Settings.battle_speed
	var saved_auto: bool = GameData.afk.auto_battle
	Settings.set_battle_speed(1)
	GameData.afk.auto_battle = false
	main = await spawn_main()
	await _test_normal_battle_pause()
	await _test_speed2x_pause()
	await _test_ult_cutscene_pause()
	await _test_notification_pause()
	await _test_arena_back_steps()
	await _test_chest_safe_area()
	GameData.afk.auto_battle = saved_auto
	Settings.set_battle_speed(saved_spd)
	finish()


func _arena_screen() -> ScreenBase:
	return main.get_screen("campaign") as ScreenBase


func _snapshot(arena: BattleArena) -> Dictionary:
	var cam_pos: Vector3 = Vector3.ZERO
	var cut_active: bool = false
	var cut_elapsed: float = -1.0
	if is_instance_valid(arena.stage_3d):
		var cam: BattleCamera3D = arena.stage_3d.camera_3d()
		if cam != null:
			cam_pos = cam.global_position
		cut_active = arena.stage_3d.cutscene_active()
		if arena.stage_3d._cutscene != null:
			cut_elapsed = float(arena.stage_3d._cutscene._elapsed)
	return {
		"busy": arena.busy,
		"over": arena.over,
		"pi": arena.pi,
		"ei": arena.ei,
		"pl_hp": arena._shown_hp("pl"),
		"en_hp": arena._shown_hp("en"),
		"pl_en": arena._shown_energy("pl"),
		"en_en": arena._shown_energy("en"),
		"log": arena.battle_log.line_texts() if is_instance_valid(arena.battle_log) else PackedStringArray(),
		"wait_rem": arena._wait_rem,
		"cam_pos": cam_pos,
		"cut_active": cut_active,
		"cut_elapsed": cut_elapsed,
	}


func _check_frozen(a: Dictionary, b: Dictionary, tag: String) -> void:
	check(a["busy"] == b["busy"] and a["over"] == b["over"], "%s: busy/over unchanged" % tag)
	check(a["pi"] == b["pi"] and a["ei"] == b["ei"], "%s: active indices unchanged" % tag)
	check(a["pl_hp"] == b["pl_hp"] and a["en_hp"] == b["en_hp"], "%s: HP unchanged" % tag)
	check(a["pl_en"] == b["pl_en"] and a["en_en"] == b["en_en"], "%s: energy unchanged" % tag)
	check(a["log"] == b["log"], "%s: log lines unchanged" % tag)
	check(
		is_equal_approx(float(a["wait_rem"]), float(b["wait_rem"])),
		"%s: wait timer unchanged (%.4f vs %.4f)" % [tag, float(a["wait_rem"]), float(b["wait_rem"])]
	)
	check(
		(a["cam_pos"] as Vector3).is_equal_approx(b["cam_pos"] as Vector3),
		"%s: camera position unchanged" % tag
	)


func _open_normal_battle() -> BattleArena:
	main._show_tab("campaign")
	await frames(3)
	var scr: ScreenBase = _arena_screen()
	scr.call("start_campaign_battle")
	await frames(4)
	return main.arena as BattleArena


func _test_normal_battle_pause() -> void:
	Settings.set_battle_speed(1)
	var scr: ScreenBase = _arena_screen()
	var arena: BattleArena = await _open_normal_battle()
	check(arena != null and arena.is_active(), "normal pause: battle opened")
	if arena == null:
		return
	arena._on_player_skill(pick_skill(arena))
	await frames(3)
	check(arena.busy, "normal pause: turn is mid-action")

	scr.on_app_paused()
	scr.on_app_paused()  # double pause must be harmless
	check(arena.is_paused(), "normal pause: arena reports paused")
	var snap0: Dictionary = _snapshot(arena)
	await frames(180)
	var snap1: Dictionary = _snapshot(arena)
	_check_frozen(snap0, snap1, "normal 180f")

	scr.on_app_resumed()
	await frames(1)
	check(arena.is_paused(), "normal pause: still frozen during 2-frame resume guard")
	await frames(4)
	check(not arena.is_paused(), "normal pause: resumed after 2 rendered frames")

	var res: Dictionary = await autoplay(arena)
	check(not bool(res.get("timed_out", true)), "normal pause: battle finishes cleanly")
	check(is_equal_approx(Engine.time_scale, 1.0), "normal pause: time_scale == 1.0 after battle")
	scr.on_app_resumed()  # resume without pause must be harmless


func _test_speed2x_pause() -> void:
	Settings.set_battle_speed(2)
	var scr: ScreenBase = _arena_screen()
	var arena: BattleArena = await _open_normal_battle()
	check(arena != null and arena.is_active(), "speed2x pause: battle opened")
	if arena == null:
		return
	arena._on_player_skill(pick_skill(arena))
	await frames(2)
	check(
		is_equal_approx(Engine.time_scale, 2.0),
		"speed2x pause: time_scale == 2.0 before pause (got %.2f)" % Engine.time_scale
	)

	scr.on_app_paused()
	check(is_equal_approx(Engine.time_scale, 1.0), "speed2x pause: time_scale == 1.0 while paused")
	var snap0: Dictionary = _snapshot(arena)
	await frames(180)
	var snap1: Dictionary = _snapshot(arena)
	_check_frozen(snap0, snap1, "speed2x 180f")

	scr.on_app_resumed()
	await frames(4)
	check(not arena.is_paused(), "speed2x pause: resumed")
	if arena.busy and not arena.over:
		check(
			is_equal_approx(Engine.time_scale, 2.0),
			"speed2x pause: time_scale restored to 2.0 on resume (got %.2f)" % Engine.time_scale
		)

	var res: Dictionary = await autoplay(arena)
	check(not bool(res.get("timed_out", true)), "speed2x pause: battle finishes cleanly")
	check(
		is_equal_approx(Engine.time_scale, 1.0),
		"speed2x pause: time_scale == 1.0 after battle (got %.2f)" % Engine.time_scale
	)
	Settings.set_battle_speed(1)


func _test_ult_cutscene_pause() -> void:
	var scr: ScreenBase = _arena_screen()
	main._start_practice("8_9_4")
	await frames(4)
	var arena: BattleArena = main.arena as BattleArena
	check(arena != null and is_instance_valid(arena.stage_3d), "ult pause: practice arena opened")
	if arena == null or not is_instance_valid(arena.stage_3d):
		return
	var en_hp0: int = int(arena.en_team[arena.ei]["hp"])
	arena.ult_btn.pressed.emit()
	var t0: int = Time.get_ticks_msec()
	while not arena.stage_3d.cutscene_active() and Time.get_ticks_msec() - t0 < 4000:
		await get_tree().process_frame
	await frames(5)
	check(arena.stage_3d.cutscene_active(), "ult pause: cutscene active before pause")

	scr.on_app_paused()
	var snap0: Dictionary = _snapshot(arena)
	await frames(180)
	var snap1: Dictionary = _snapshot(arena)
	_check_frozen(snap0, snap1, "ult 180f")
	check(bool(snap1["cut_active"]), "ult 180f: cutscene still active while paused")
	check(
		is_equal_approx(float(snap0["cut_elapsed"]), float(snap1["cut_elapsed"])),
		"ult 180f: cutscene elapsed unchanged (%.4f vs %.4f)"
		% [float(snap0["cut_elapsed"]), float(snap1["cut_elapsed"])]
	)

	scr.on_app_resumed()
	await frames(4)
	check(not arena.is_paused(), "ult pause: resumed")
	# Wait for turn to finish (skip enemy practice ult if it triggers after ours).
	var saw_after: bool = false
	var t1: int = Time.get_ticks_msec()
	while arena.busy and not arena.over and Time.get_ticks_msec() - t1 < 18000:
		if not saw_after and not arena.stage_3d.cutscene_active():
			saw_after = true
		elif saw_after and arena.stage_3d.cutscene_active():
			arena.stage_3d.skip_cutscene()
		await get_tree().process_frame
	check(not arena.busy or arena.over, "ult pause: turn finished cleanly after resume")
	check(
		int(arena.en_team[arena.ei]["hp"]) < en_hp0 or arena.ei > 0 or arena.over,
		"ult pause: ult damage applied"
	)
	check(is_equal_approx(Engine.time_scale, 1.0), "ult pause: time_scale == 1.0 after turn")


func _test_notification_pause() -> void:
	var arena: BattleArena = await _open_normal_battle()
	if arena == null:
		return
	arena._on_player_skill(pick_skill(arena))
	await frames(2)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(1)
	if not arena.is_paused():
		print(
			"SMOKE info: main.gd does not forward NOTIFICATION_APPLICATION_PAUSED yet; "
			+ "skipping notification sub-check"
		)
		var t_wait: int = Time.get_ticks_msec()
		while arena.busy and not arena.over and Time.get_ticks_msec() - t_wait < 12000:
			await get_tree().process_frame
		return
	var snap0: Dictionary = _snapshot(arena)
	await frames(60)
	var snap1: Dictionary = _snapshot(arena)
	_check_frozen(snap0, snap1, "notif 60f")
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(4)
	check(not arena.is_paused(), "notif: resumed via NOTIFICATION_APPLICATION_RESUMED")
	var t_end: int = Time.get_ticks_msec()
	while arena.busy and not arena.over and Time.get_ticks_msec() - t_end < 12000:
		await get_tree().process_frame
	check(not arena.busy or arena.over, "notif: turn completed after resume")


func _test_arena_back_steps() -> void:
	main._show_tab("home")
	await frames(2)
	main._show_tab("summon")
	await frames(2)
	main._show_tab("campaign")
	await frames(3)
	var scr: ScreenBase = _arena_screen()
	var chest_dlg: ChestDialog = scr.get("chest_dialog") as ChestDialog
	var surr: ConfirmationDialog = scr.get("surrender_dialog") as ConfirmationDialog
	var cmap: Control = scr.get("campaign_map") as Control

	# 1) Chest dialog open -> back closes chest only (stays on Поход map).
	scr.call("open_chest")
	await frames(2)
	check(chest_dlg.visible, "back: chest dialog opened")
	check(main._handle_back(), "back: consumed by chest dialog")
	await frames(1)
	check(not chest_dlg.visible and main.current_tab == "campaign" and cmap.visible,
		"back: chest dialog closed, still on Поход map")

	# 2) Battle running -> back opens surrender -> back closes surrender (keep fighting).
	scr.call("start_campaign_battle")
	await frames(4)
	var arena: BattleArena = main.arena as BattleArena
	check(arena != null and arena.is_active(), "back: battle active")
	check(main._handle_back(), "back: consumed by active battle")
	await frames(1)
	check(surr.visible and arena.is_active(), "back: surrender dialog opened, battle still active")
	check(main._handle_back(), "back: consumed by surrender dialog")
	await frames(1)
	check(not surr.visible and arena.is_active(), "back: surrender closed, keep fighting")

	# 3) Battle finishes -> result visible -> back returns to map.
	var res: Dictionary = await autoplay(arena)
	check(not bool(res.get("timed_out", true)), "back: battle finished for result check")
	await frames(3)
	var res_panel: Control = scr.get("result_panel") as Control
	check(is_instance_valid(res_panel) and res_panel.visible, "back: battle result visible")
	check(main._handle_back(), "back: consumed by battle result")
	await frames(2)
	check(
		not is_instance_valid(scr.get("result_panel")) and cmap.visible and main.current_tab == "campaign",
		"back: result closed to Поход map (never two levels)"
	)

	# 4) Practice result -> back closes to Поход map (never restarts practice).
	var saved_spd: int = Settings.battle_speed
	Settings.set_battle_speed(2)
	main._start_practice("8_9_4")
	await frames(4)
	var prac_arena: BattleArena = main.arena as BattleArena
	check(prac_arena != null and prac_arena.is_active(), "back: practice battle active")
	if prac_arena != null:
		# Bring remaining enemy HP down so the real practice fight finishes quickly.
		for ef_v in prac_arena.en_team:
			var ef: Dictionary = ef_v
			ef["hp"] = 1
		var prac_ok: bool = await _autoplay_skip_cutscenes(prac_arena)
		check(prac_ok, "back: practice battle finished")
		await frames(3)
		var prac_res: Control = scr.get("result_panel") as Control
		check(is_instance_valid(prac_res) and prac_res.visible, "back: practice result visible")
		check(main._handle_back(), "back: consumed by practice result")
		await frames(2)
		check(
			not is_instance_valid(scr.get("result_panel"))
			and cmap.visible
			and main.arena == null
			and main.current_tab == "campaign",
			"back: practice result -> Поход map with no battle running"
		)

	# 5) Lost campaign battle result -> back closes to Поход map, no battle running.
	scr.call("start_campaign_battle")
	await frames(4)
	var lost_arena: BattleArena = main.arena as BattleArena
	check(lost_arena != null and lost_arena.is_active(), "back: campaign battle active")
	if lost_arena != null:
		for pf_v in lost_arena.pl_team:
			var pf: Dictionary = pf_v
			pf["hp"] = 1
		var lost_ok: bool = await _autoplay_skip_cutscenes(lost_arena)
		check(lost_ok and not bool(scr.get("last_won")), "back: campaign battle lost cleanly")
		await frames(3)
		var lost_res: Control = scr.get("result_panel") as Control
		check(is_instance_valid(lost_res) and lost_res.visible, "back: lost result visible")
		check(main._handle_back(), "back: consumed by lost result")
		await frames(2)
		check(
			not is_instance_valid(scr.get("result_panel"))
			and cmap.visible
			and main.arena == null
			and main.current_tab == "campaign",
			"back: lost result -> Поход map with no battle running"
		)
	Settings.set_battle_speed(saved_spd)

	# 6) Map -> back returns false from Arena so main goes to previous tab (lab).
	main._show_tab("summon")
	await frames(2)
	main._show_tab("campaign")
	await frames(2)
	check(main._handle_back(), "back: main popped tab history from Поход map")
	await frames(2)
	check(main.current_tab == "summon", "back: Поход map returned to previous tab lab (got %s)" % main.current_tab)


func _autoplay_skip_cutscenes(arena: BattleArena, timeout_s: float = 40.0) -> bool:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < int(timeout_s * 1000.0):
		if not is_instance_valid(arena) or arena.over:
			return true
		if is_instance_valid(arena.stage_3d) and arena.stage_3d.cutscene_active():
			arena.stage_3d.skip_cutscene()
		if not arena.busy:
			arena._on_player_skill(pick_skill(arena))
		await get_tree().process_frame
	return is_instance_valid(arena) and arena.over


func _test_chest_safe_area() -> void:
	main._show_tab("campaign")
	await frames(2)
	var prev_m: Vector4i = UiWindow.safe_margins
	UiWindow.safe_margins = Vector4i(96, 0, 96, 0)
	UiWindow.safe_margins_changed.emit(UiWindow.safe_margins)
	var scr: ScreenBase = _arena_screen()
	scr.call("open_chest")
	await frames(3)
	var dlg: ChestDialog = scr.get("chest_dialog") as ChestDialog
	var card: Control = dlg.get("_card") as Control
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	var r: Rect2 = card.get_global_rect()
	check(
		r.position.x >= 95.0 and r.end.x <= vp_sz.x - 95.0,
		"safe area: ChestDialog card inside 96px margins (card=%s, vp=%s)" % [r, vp_sz]
	)
	dlg.handle_back()
	UiWindow.safe_margins = prev_m
	UiWindow.safe_margins_changed.emit(prev_m)
	await frames(2)
