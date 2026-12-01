extends "res://__smoke/smoke_base.gd"
## Agent L RevealOverlay visual review shots (.tools/shots/reveal_*.png) + functional checks:
## - wobble, glow (rarity 2 and rarity 5), final card (normal child and Supreme Legend),
##   day + compact, plus skip/team/view/again/Esc verification.

var _out_dir: String = ""
var _main
var _theme_night: Theme
var _theme_day: Theme


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	Settings.set_reduce_shake(false)
	GameData.night_mode = true

	_main = await spawn_main()
	await _apply_theme(true)
	await _set_viewport(Vector2i(1280, 820), 1.0, false)

	GameData.custard = 600
	_main._show_tab("lab")
	await frames(6)
	var lab_scr: ScreenBase = _main.get_screen("lab")
	check(lab_scr != null, "lab screen exists")
	if lab_scr == null:
		finish()
		return

	var normal_child: Dictionary = _make_normal_child()
	var legend_child: Dictionary = _make_legend_child()

	# 1) Converge + Wobble + Glow (Rarity 2)
	lab_scr.call("show_reveal", normal_child, false)
	await frames(3)
	var rev: RevealOverlay = lab_scr.call("get_reveal_overlay") as RevealOverlay
	check(rev != null and rev.is_open(), "reveal overlay opened")
	if rev != null:
		rev.set_shot_phase("converge")
		await frames(10)
		await _shot("reveal_converge_r2_night")

		rev.set_shot_phase("wobble")
		await frames(3)
		await _shot("reveal_wobble_r2_night")

		rev.set_shot_phase("glow")
		await frames(3)
		await _shot("reveal_glow_r2_night")

		rev.set_shot_phase("final")
		await frames(8)
		await wait(0.3)
		await _shot("reveal_final_normal_night")

		# Day check on final card
		await _apply_theme(false)
		await frames(4)
		await _shot("reveal_final_normal_day")
		await _apply_theme(true)

	# 2) Glow + Final card for Supreme Legend (Rarity 5, holo art, team full)
	lab_scr.call("show_reveal", legend_child, false)
	await frames(3)
	if rev != null:
		rev.set_shot_phase("glow")
		await frames(3)
		await _shot("reveal_glow_r5_night")

		rev.set_shot_phase("final")
		await frames(8)
		await wait(0.3)
		await _shot("reveal_final_legend_night")

		# Strictest compact (853x547 logical)
		await _set_viewport(Vector2i(1280, 820), 1.5, true)
		await frames(6)
		await _shot("reveal_final_compact_night")
		await _set_viewport(Vector2i(1280, 820), 1.0, false)

		# Verify functional hooks: Esc closes overlay
		check(lab_scr.handle_back(), "Esc closes reveal overlay")
		check(not rev.is_open(), "reveal overlay closed after Esc")

	# 3) Verify skip, «В команду», «Ещё раз» shortfall, and «Посмотреть»
	var viewed_uids: Array[int] = []
	lab_scr.connect("view_creature_requested", func(u: int) -> void:
		viewed_uids.append(u)
	)
	lab_scr.call("show_reveal", normal_child, false)
	await wait(0.15)
	if rev != null:
		# Measure active reveal frame time (zero per-frame allocs, capped particles)
		var t0: int = Time.get_ticks_usec()
		for _i in range(20):
			await get_tree().process_frame
		var avg_ms: float = float(Time.get_ticks_usec() - t0) / 20000.0
		print("SMOKE info: reveal active avg frame time = %.2f ms" % avg_ms)

		rev.skip_to_result()
		await frames(3)

		# Team full -> disabled with «Команда заполнена»
		var full_btns: Array[Button] = find_buttons(rev, "Команда заполнена")
		check(
			not full_btns.is_empty() and full_btns[0].disabled,
			"«Команда заполнена» disabled when team is full"
		)

		# Free one team slot -> «В команду» enabled and adds child to team
		var saved_team: Array = GameData.team.duplicate()
		if GameData.team.size() >= GameData.TEAM_SIZE:
			GameData.team_remove(int(GameData.team[GameData.team.size() - 1]))
			await frames(2)
		var add_btns: Array[Button] = find_buttons(rev, "В команду")
		check(not add_btns.is_empty() and not add_btns[0].disabled, "«В команду» enabled when slot free")
		if not add_btns.is_empty():
			add_btns[0].pressed.emit()
			await frames(2)
			check(GameData.is_in_team(int(normal_child["uid"])), "«В команду» adds child via team_add")
		GameData.team = saved_team
		GameData.team_changed.emit()

		# Short of custard -> «Ещё раз» disabled with shortfall
		var saved_c: int = GameData.custard
		GameData.custard = 5
		await frames(2)
		var short_btns: Array[Button] = find_buttons(rev, "Не хватает")
		check(
			not short_btns.is_empty() and short_btns[0].disabled,
			"«Ещё раз» disabled with shortfall when custard short"
		)
		GameData.custard = saved_c
		await frames(2)

		var view_btns: Array[Button] = find_buttons(rev, "Посмотреть")
		check(not view_btns.is_empty(), "Посмотреть button present")
		if not view_btns.is_empty():
			view_btns[0].pressed.emit()
			await frames(2)
			check(
				viewed_uids.size() == 1 and viewed_uids[0] == int(normal_child["uid"]),
				"view_creature_requested emitted with child uid"
			)

	get_tree().root.content_scale_factor = 1.0
	UiWindow.clear_override()
	finish()


func _make_normal_child() -> Dictionary:
	var c: Dictionary = GameData.breed(GameData.roster[0], GameData.roster[1], true)
	if c.is_empty():
		c = GameData.roster[0].duplicate(true)
	c["rar"] = 2
	c["supreme"] = false
	if (c.get("muts", []) as Array).is_empty():
		c["muts"] = ["horns", "wings_bat"]
	return c


func _make_legend_child() -> Dictionary:
	var demo: Dictionary = GameData.make_supreme_demo("8_9_4")
	if not demo.is_empty():
		demo["uid"] = 9999
		return demo
	var p: Dictionary = GameData.roster[GameData.roster.size() - 1].duplicate(true)
	p["rar"] = 5
	p["supreme"] = true
	p["art"] = "res://assets/art/astral_winky.jpg"
	return p


func _apply_theme(is_night: bool) -> void:
	GameData.night_mode = is_night
	get_tree().root.theme = _theme_night if is_night else _theme_day
	if is_instance_valid(_main) and _main.has_method("_apply_sky"):
		_main._apply_sky()
	await frames(3)


func _set_viewport(sz: Vector2i, scale: float, compact: bool) -> void:
	DisplayServer.window_set_size(sz)
	UiWindow.set_override(compact, scale)
	get_tree().root.content_scale_factor = scale
	for n in find_all(_main, "Control"):
		if n is ScreenBase:
			(n as ScreenBase).set_compact(compact)
	await frames(5)


func _shot(shot_name: String) -> void:
	if _out_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(_out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
