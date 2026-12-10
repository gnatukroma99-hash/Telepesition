extends "res://__smoke/smoke_base.gd"
## RevealOverlay visual review shots (.tools/shots/reveal_*.png) + functional checks:
## wobble, glow (R2 and R5), final card (normal and Supreme Legend), day + compact,
## plus skip / «Рассмотреть» / «Ещё раз» (only when affordable) / «Готово» / Esc.

var _out_dir: String = ""
var _main
var _theme_night: Theme
var _theme_day: Theme


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	_theme_night = load("res://ui/theme.tres") as Theme
	_theme_day = load("res://ui/theme_light.tres") as Theme
	GameData.new_game()
	GameData.grant({"scroll": 5})
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	Settings.set_reduce_shake(false)
	GameData.night_mode = true

	_main = await spawn_main()
	await _apply_theme(true)
	await _set_viewport(Vector2i(1280, 820), 1.0, false)

	_main._show_tab("summon")
	await frames(6)
	var lab_scr: ScreenBase = _main.get_screen("summon")
	check(lab_scr != null, "lab screen exists")
	if lab_scr == null:
		finish()
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var normal_pet: Dictionary = GameData.make_summoned(2, rng)
	GameData.roster.append(normal_pet)
	var legend_pet: Dictionary = GameData.make_summoned(5, rng)
	GameData.roster.append(legend_pet)
	GameData.goals_state.summoned(GameData, [normal_pet, legend_pet])

	# 1) Wobble + Glow + Final (Rarity 2)
	var rev: RevealOverlay = lab_scr.call("get_reveal_overlay") as RevealOverlay
	check(rev != null, "reveal overlay exists")
	if rev != null:
		rev.show_summon(normal_pet, "normal", 1, false, true)
		await frames(3)
		check(rev.is_open(), "reveal overlay opened")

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

		await _apply_theme(false)
		await frames(4)
		await _shot("reveal_final_normal_day")
		await _apply_theme(true)

		# 2) Glow + Final for Supreme Legend (Rarity 5, holo art)
		rev.show_summon(legend_pet, "star", 1, false, true)
		await frames(3)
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

		check(lab_scr.handle_back(), "Esc closes reveal overlay")
		check(not rev.is_open(), "reveal overlay closed after Esc")

		# 3) Verify skip, «Ещё раз» affordability, and «Рассмотреть»
		var viewed_uids: Array[int] = []
		lab_scr.connect("view_creature_requested", func(u: int) -> void:
			viewed_uids.append(u)
		)
		rev.show_summon(normal_pet, "normal", 1, false, true)
		await wait(0.12)
		rev.skip_to_result()
		await frames(3)
		check(rev.get_phase() == RevealOverlay.Phase.FINAL, "skip reaches FINAL")

		var again_btns: Array[Button] = find_buttons(rev, "Ещё раз")
		check(not again_btns.is_empty(), "«Ещё раз» visible when scrolls > 0")

		var saved_scrolls: int = GameData.currency("scroll")
		GameData.spend({"scroll": saved_scrolls})
		await frames(2)
		check(find_buttons(rev, "Ещё раз").is_empty(), "«Ещё раз» hidden when scrolls = 0")
		GameData.grant({"scroll": saved_scrolls})
		await frames(2)

		var view_btns: Array[Button] = find_buttons(rev, "Рассмотреть")
		check(not view_btns.is_empty(), "Рассмотреть button present")
		if not view_btns.is_empty():
			view_btns[0].pressed.emit()
			await frames(2)
			check(
				viewed_uids.size() == 1 and viewed_uids[0] == int(normal_pet["uid"]),
				"view_creature_requested emitted with pet uid"
			)

	get_tree().root.content_scale_factor = 1.0
	UiWindow.clear_override()
	finish()


func _apply_theme(is_night: bool) -> void:
	GameData.night_mode = is_night
	get_tree().root.theme = _theme_night if is_night else _theme_day
	if is_instance_valid(_main) and _main.has_method("_apply_sky"):
		_main._apply_sky()
	await frames(3)


func _set_viewport(sz: Vector2i, scale_f: float, compact: bool) -> void:
	DisplayServer.window_set_size(sz)
	UiWindow.set_override(compact, scale_f)
	get_tree().root.content_scale_factor = scale_f
	for n in find_all(_main, "Control"):
		if n is ScreenBase:
			(n as ScreenBase).set_compact(compact)
	await frames(5)


func _shot(shot_name: String) -> void:
	if _out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	check(img.save_png(_out_dir.path_join(shot_name + ".png")) == OK, "shot " + shot_name)
