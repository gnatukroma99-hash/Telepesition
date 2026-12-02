extends "res://__smoke/smoke_base.gd"
## Agent A windowed review (stage 3D-3): top-bar graphics selector, legend cards with ult info,
## practice battle ult button (portrait + radial gauge + pulse), ult cutscene + hit numbers,
## cutscene skip (tap/Space), enemy energy gauge, 2D fallback & quality selector hide in 2D.

var out_dir: String = ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	var main = await spawn_main()

	# 1) Top-bar graphics selector & live update without screen rebuild.
	var qbtn: OptionButton = main.quality_btn
	check(qbtn != null and qbtn.visible and not qbtn.disabled, "3D: graphics selector visible")
	check(qbtn.item_count == 4, "graphics selector has 4 presets (got %d)" % qbtn.item_count)
	check(qbtn.text.find("Высокая") != -1, "graphics selector shows Высокая: " + qbtn.text)
	var hv0 = main.hero_view
	qbtn.item_selected.emit(3)
	await frames(2)
	check(Settings.quality == "ultra", "selecting Ультра updates Settings.quality")
	check(main.hero_view == hv0, "quality change does not re-render current screen")
	Settings.set_quality("high")
	await frames(2)
	check(qbtn.text.find("Высокая") != -1, "selector syncs back on Settings.changed")

	# 2) Legend detail shows Ult name + description (Stage 3 LegendsScreen moved ult info to detail).
	main._show_tab("supremes")
	await frames(5)
	var leg_scr: Node = main.get_screen("supremes")
	if leg_scr != null and leg_scr.has_method("open_detail"):
		leg_scr.open_detail("8_9_4")
		await frames(3)
		var sup_txt: String = " | ".join(ui_texts(main))
		check(sup_txt.find("Галактическое Затмение") != -1, "legend detail shows ult info")
		await _shot("arena_ult_supremes")
		leg_scr.open_detail("0_8_4")
		await frames(3)
		var po_txt: String = " | ".join(ui_texts(main))
		check(po_txt.find("Кошмарный Карнавал") != -1, "legend detail shows Inferno-Po ult")
		leg_scr.handle_back()
		await frames(2)
	else:
		var sup_txt: String = " | ".join(ui_texts(main))
		check(sup_txt.find("Ульта: Галактическое Затмение") != -1, "legend card shows ult info")
		check(sup_txt.find("Кошмарный Карнавал") != -1, "legend card shows Inferno-Po ult")
		await _shot("arena_ult_supremes")

	# 3) Practice battle with Inferno-Po (3-hit ult) -> ult button ready + enemy gauge.
	main._start_practice("0_8_4")
	await frames(6)
	var arena = main.arena
	check(arena != null, "practice arena opened")
	if arena == null:
		finish()
		return
	check(arena.ult_btn != null and arena.ult_btn.visible, "ult button visible for legend")
	check(not arena.ult_btn.disabled and arena.ult_btn.ready_state, "practice ult starts ready")
	check(arena.ult_btn.ult_title == "Кошмарный Карнавал", "ult button text matches ult name")
	check(
		arena.en_energy_bar != null and arena.en_energy_bar.is_visible_in_tree(),
		"enemy legend energy gauge visible"
	)
	await wait(0.45)
	await _shot("arena_ult_ready")

	# 4) Press ult button -> capture cutscene frame and post-ult frame.
	var en_hp0: float = arena.en_bar.value
	arena.ult_btn.pressed.emit()
	await wait(0.55)
	await _shot("arena_ult_cutscene")
	await _wait_idle(arena, 18000)
	check(
		arena.en_bar.value < en_hp0 or arena.ei > 0 or arena.over,
		"ult dealt damage to enemy (hp %.0f -> %.0f, ei=%d)" % [en_hp0, arena.en_bar.value, arena.ei]
	)
	await _shot("arena_ult_after")

	# 5) Test skip via Space during a second ult (if battle still active).
	if not arena.over:
		arena.pl_team[arena.pi]["energy"] = BattleRules.ENERGY_MAX
		arena._refresh_stage()
		arena._refresh_moves()
		await frames(2)
		var t_skip0: int = Time.get_ticks_msec()
		arena._on_player_skill(BattleRules.ULT_ACTION)
		await wait(0.25)
		var ke := InputEventKey.new()
		ke.keycode = KEY_SPACE
		ke.pressed = true
		arena._input(ke)
		await _wait_idle(arena, 9000)
		var skip_ms: int = Time.get_ticks_msec() - t_skip0
		check(not arena.busy or arena.over, "cutscene skip completes turn promptly (%dms)" % skip_ms)
		await _shot("arena_ult_skipped")

	# 6) 2D mode hides graphics selector and falls back cleanly.
	Settings.set_graphics_3d(false)
	await frames(3)
	check(not qbtn.visible and qbtn.disabled, "2D: graphics selector hidden and disabled")
	if not arena.over:
		arena.pl_team[arena.pi]["energy"] = BattleRules.ENERGY_MAX
		arena._refresh_stage()
		arena._refresh_moves()
		arena._on_player_skill(BattleRules.ULT_ACTION)
		await wait(0.35)
		await _shot("arena_ult_2d")
		await _wait_idle(arena, 8000)
	Settings.set_graphics_3d(true)
	await frames(3)
	check(qbtn.visible and not qbtn.disabled, "3D restored: graphics selector visible again")
	finish()


func _wait_idle(arena, timeout_ms: int = 12000) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < timeout_ms:
		if not is_instance_valid(arena) or not bool(arena.busy) or bool(arena.over):
			break
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	if out_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
