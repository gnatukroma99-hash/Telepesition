extends "res://__smoke/smoke_base.gd"
## Stage 3 G visual review & verification for «Высшие легенды» (.tools/shots/legends_*.png):
## - Grid in night / day / compact (853x547 logical), model (baked portraits) / art modes
## - Mixed ownership: owned (full colour + holo + crown) & not owned (silhouette + lock + progress)
## - LegendDetail overlay for owned (art + live 3D model), partial recipe progress, missing elements
##   (disabled recipe button + hint), night/day and compact.
## - Full UI compliance scan (emoji, font >= 16, touch >= 48/56, bounds) on grid + detail.

var _out_dir: String = ""
var _main
var _leg_scr
var _emoji_re: RegEx
var _scan_issues: Array[String] = []


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_out_dir = a.substr(8)
	_emoji_re = RegEx.create_from_string("[\\x{1F300}-\\x{1FAFF}\\x{2600}-\\x{27BF}\\x{FE0F}]")

	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	GameData.night_mode = true

	_main = await spawn_main()
	_leg_scr = _main.get_screen("supremes")
	check(_leg_scr != null, "LegendsScreen exists")
	if _leg_scr == null:
		finish()
		return

	_seed_mixed_roster()
	_main._show_tab("supremes")
	await wait(0.35)
	await frames(5)

	await _verify_runtime_behaviour()

	# 1) Normal 1280x820 Night
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	_leg_scr.set_art_mode(false)
	await _wait_portraits()
	_scan_legends("night/normal/grid_model", false)
	await _shot("legends_grid_model_night_1280")

	_leg_scr.set_art_mode(true)
	await frames(4)
	_scan_legends("night/normal/grid_art", false)
	await _shot("legends_grid_art_night_1280")

	# Detail: owned in art mode (holo) & model mode (live 3D CreatureView)
	_leg_scr.open_detail("8_9_4")
	await frames(5)
	_scan_legends("night/normal/detail_owned_art", false)
	await _shot("legends_detail_owned_art_night_1280")

	_leg_scr.set_art_mode(false)
	await wait(0.55)
	await frames(4)
	_scan_legends("night/normal/detail_owned_model", false)
	await _shot("legends_detail_owned_model_night_1280")

	# Detail: locked with partial progress (tier II, recipe button enabled)
	_leg_scr.set_art_mode(true)
	_leg_scr.open_detail("0_8_4")
	await frames(5)
	_scan_legends("night/normal/detail_partial", false)
	await _shot("legends_detail_locked_partial_night_1280")
	_leg_scr.close_detail()
	await frames(2)

	# 2) Normal 1280x820 Day
	await _set_view(Vector2i(1280, 820), false, 1.0, false)
	_leg_scr.set_art_mode(true)
	await frames(4)
	_scan_legends("day/normal/grid_art", false)
	await _shot("legends_grid_art_day_1280")

	_leg_scr.set_art_mode(false)
	await _wait_portraits()
	_scan_legends("day/normal/grid_model", false)
	await _shot("legends_grid_model_day_1280")

	# Detail: locked with missing elements (recipe button disabled with hint) in Day
	_leg_scr.set_art_mode(true)
	_leg_scr.open_detail("4_7_4")
	await frames(5)
	_scan_legends("day/normal/detail_missing", false)
	await _shot("legends_detail_locked_missing_day_1280")
	_leg_scr.close_detail()
	await frames(2)

	# 3) Compact 1280x820 @ scale 1.5 (~853x547 logical) Night
	await _set_view(Vector2i(1280, 820), true, 1.5, true)
	_leg_scr.set_art_mode(true)
	await frames(4)
	_scan_legends("night/compact/grid_art", true)
	await _shot("legends_grid_art_compact_853x547")

	_leg_scr.set_art_mode(false)
	await _wait_portraits()
	_scan_legends("night/compact/grid_model", true)
	await _shot("legends_grid_model_compact_853x547")

	_leg_scr.set_art_mode(true)
	_leg_scr.open_detail("0_3_4")
	await frames(5)
	_scan_legends("night/compact/detail_owned", true)
	await _shot("legends_detail_owned_compact_853x547")

	_leg_scr.open_detail("0_8_4")
	await frames(5)
	_scan_legends("night/compact/detail_locked", true)
	await _shot("legends_detail_locked_compact_853x547")
	_leg_scr.close_detail()

	for msg: String in _scan_issues.slice(0, 30):
		print("SMOKE info: [G-scan] " + msg)
	check(_scan_issues.is_empty(), "LegendsScreen + LegendDetail 0 UI scan issues (%d)" % _scan_issues.size())

	UiWindow.clear_override()
	GameData.night_mode = true
	await frames(2)
	finish()


func _make_custom(uid: int, e1: int, e2: int, tier: int, rar: int, lvl: int) -> Dictionary:
	var c: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[e1])
	c["uid"] = uid
	c["e1"] = e1
	c["e2"] = e2
	c["tier"] = tier
	c["rar"] = rar
	c["lvl"] = lvl
	return c


func _seed_mixed_roster() -> void:
	# Craft a clean roster showing every legend state:
	# - 8_9_4 (Astral-Winky) & 0_3_4 (Solar-Po): OWNED
	# - 0_8_4 (Inferno-Po): not owned, tier II hybrid + elements 0 & 8 -> recipe enabled
	# - 2_6_4 (Cave-Dipsy): not owned, tier III hybrid + element 6 -> recipe enabled
	# - 4_7_4 (Cryo-Walten): not owned, NO element 4 or 7 -> "Нет нужных стихий", recipe disabled
	GameData.roster.clear()
	GameData.team.clear()
	GameData.next_uid = 10

	var owned_a: Dictionary = GameData.make_supreme_demo("8_9_4")
	owned_a["uid"] = 1
	var owned_b: Dictionary = GameData.make_supreme_demo("0_3_4")
	owned_b["uid"] = 2

	var hyb_inferno: Dictionary = _make_custom(3, 0, 8, 2, 3, 25)
	var hyb_cave: Dictionary = _make_custom(4, 2, 6, 3, 3, 30)
	var helper_earth: Dictionary = _make_custom(5, 6, 6, 0, 1, 14)

	GameData.roster = [owned_a, owned_b, hyb_inferno, hyb_cave, helper_earth]
	GameData.team = [1, 2, 3]
	GameData.roster_changed.emit()
	GameData.team_changed.emit()


func _verify_runtime_behaviour() -> void:
	var grid_views: Array[Node] = find_all(_leg_scr.get_node("Content"), "SubViewportContainer")
	check(grid_views.is_empty(), "0 CreatureViews inside the Legends grid")

	var got_recipe: Array[String] = []
	var got_practice: Array[String] = []
	var on_rec := func(k: String) -> void: got_recipe.append(k)
	var on_prac := func(k: String) -> void: got_practice.append(k)
	_leg_scr.recipe_requested.connect(on_rec)
	_leg_scr.practice_requested.connect(on_prac)

	# Open locked legend with missing elements -> recipe button must be disabled
	_leg_scr.open_detail("4_7_4")
	await frames(3)
	check(_leg_scr.is_detail_open(), "open_detail opens overlay")
	var rec_btns: Array[Button] = find_buttons(_leg_scr, "Подставить рецепт")
	check(not rec_btns.is_empty() and rec_btns[0].disabled, "recipe button disabled when parents=[]")
	check(_leg_scr.handle_back(), "handle_back closes open LegendDetail")
	check(not _leg_scr.is_detail_open(), "LegendDetail is closed after handle_back")
	check(not _leg_scr.handle_back(), "handle_back returns false when already closed")

	# Open legend with available parents -> recipe button enabled, emits recipe_requested -> routes to lab
	_leg_scr.open_detail("0_8_4")
	await frames(3)
	rec_btns = find_buttons(_leg_scr, "Подставить рецепт")
	check(not rec_btns.is_empty() and not rec_btns[0].disabled, "recipe button enabled when parents exist")
	if not rec_btns.is_empty():
		rec_btns[0].pressed.emit()
		await wait(0.30)
		await frames(3)
	check(got_recipe.size() == 1 and got_recipe[0] == "0_8_4", "recipe_requested emitted for 0_8_4")
	check(not _leg_scr.is_detail_open(), "detail closes after pressing recipe button")
	check(_main.current_tab == "lab", "recipe_requested switches to lab tab")

	# Return to supremes and verify practice_requested
	_main._show_tab("supremes")
	await wait(0.30)
	await frames(3)
	_leg_scr.open_detail("8_9_4")
	await frames(3)
	var prac_btns: Array[Button] = find_buttons(_leg_scr, "Тренировочный бой")
	check(not prac_btns.is_empty(), "practice button exists in LegendDetail")
	if not prac_btns.is_empty():
		prac_btns[0].pressed.emit()
		await wait(0.30)
		await frames(3)
	check(got_practice.size() == 1 and got_practice[0] == "8_9_4", "practice_requested emitted for 8_9_4")

	# Return to supremes cleanly
	_main._show_tab("supremes")
	await wait(0.35)
	await frames(3)

	# Verify only ONE CreatureView even after opening multiple legends in model mode
	_leg_scr.set_art_mode(false)
	_leg_scr.open_detail("8_9_4")
	await frames(3)
	_leg_scr.open_detail("0_8_4")
	await frames(3)
	var all_views: Array[Node] = find_all(_leg_scr, "SubViewportContainer")
	check(all_views.size() == 1, "at most 1 CreatureView in LegendsScreen (got %d)" % all_views.size())
	_leg_scr.close_detail()
	await frames(2)

	_leg_scr.recipe_requested.disconnect(on_rec)
	_leg_scr.practice_requested.disconnect(on_prac)


func _scan_legends(ctx: String, is_compact: bool) -> void:
	var vp_rect: Rect2 = _main.get_viewport_rect()
	var min_btn: float = float(UiTokens.TOUCH_MIN_COMPACT if is_compact else UiTokens.TOUCH_MIN)
	var detail_node: Control = _leg_scr.get_node("DetailLayer/LegendDetail") as Control
	var root_to_scan: Node = detail_node if detail_node.visible else _leg_scr.get_node("Content")
	var check_y: bool = detail_node.visible
	for n in find_all(root_to_scan, "Control"):
		var c: Control = n
		if not c.is_visible_in_tree():
			continue
		var path_s: String = "%s %s(%s)" % [ctx, c.name, c.get_class()]
		var texts: PackedStringArray = []
		if c is Label:
			texts.append((c as Label).text)
		elif c is Button:
			texts.append((c as Button).text)
		if not c.tooltip_text.is_empty():
			texts.append(c.tooltip_text)
		for t: String in texts:
			if _emoji_re.search(t) != null:
				_scan_issues.append("emoji in %s: %s" % [path_s, t.substr(0, 48)])
		if (c is Label or c is Button) and c.theme_type_variation != &"BadgeLabel":
			var txt: String = (c as Label).text if c is Label else (c as Button).text
			if not txt.strip_edges().is_empty():
				var fsz: int = c.get_theme_font_size("font_size")
				if fsz < UiTokens.FS_BODY:
					_scan_issues.append("font_size=%d < 16 on %s" % [fsz, path_s])
		if c is BaseButton:
			var r: Rect2 = c.get_global_rect()
			if r.size.x < min_btn - 0.5 or r.size.y < min_btn - 0.5:
				_scan_issues.append(
					"button too small (%.0fx%.0f < %.0f) on %s"
					% [r.size.x, r.size.y, min_btn, path_s]
				)
		var gr: Rect2 = c.get_global_rect()
		if gr.size.x > 0.0 and gr.size.y > 0.0:
			if gr.position.x < -2.0 or gr.end.x > vp_rect.size.x + 2.0:
				_scan_issues.append(
					"outside X [%.0f..%.0f] vs %.0f on %s"
					% [gr.position.x, gr.end.x, vp_rect.size.x, path_s]
				)
			if check_y and not _in_detail_scroll(c):
				if gr.position.y < -2.0 or gr.end.y > vp_rect.size.y + 2.0:
					_scan_issues.append(
						"outside Y [%.0f..%.0f] vs %.0f on %s"
						% [gr.position.y, gr.end.y, vp_rect.size.y, path_s]
					)


func _in_detail_scroll(node: Node) -> bool:
	var cur: Node = node.get_parent()
	while cur != null:
		if cur is ScrollContainer:
			return true
		if cur is CanvasLayer:
			return false
		cur = cur.get_parent()
	return false


func _set_view(sz: Vector2i, compact: bool, scale: float, night: bool) -> void:
	GameData.night_mode = night
	UiWindow.apply_theme(night)
	if is_instance_valid(_main) and _main.has_method("_apply_sky"):
		_main._apply_sky()
	DisplayServer.window_set_size(sz)
	UiWindow.set_override(compact, scale)
	await frames(6)


func _wait_portraits() -> void:
	var limit: int = 120
	while Portraits.pending_count() > 0 and limit > 0:
		await frames(2)
		limit -= 1
	await wait(0.25)
	await frames(3)


func _shot(tag: String) -> void:
	if _out_dir == "":
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var path: String = _out_dir.path_join(tag + ".png")
	img.save_png(path)
	print("SMOKE info: saved ", path)
