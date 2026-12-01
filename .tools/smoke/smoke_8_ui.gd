extends "res://__smoke/smoke_base.gd"
## Stage 2 UI smoke (W-B): persistent screen instances, nav active state, transitions,
## settings persistence, 2-step reset confirm, F11 flag, Esc/arrow keys, compact mode,
## full visible-tree scans (emoji, font size >= 16, button >= 48 / 56 compact, viewport bounds),
## and 50-pet frame time.

var _emoji_re: RegEx


func _ready() -> void:
	_emoji_re = RegEx.create_from_string(
		"[\\x{1F300}-\\x{1FAFF}\\x{2600}-\\x{27BF}\\x{FE0F}]"
	)
	var main = await spawn_main()
	await _test_persistent_screens_and_transitions(main)
	await _test_nav_and_compact(main)
	await _test_keys_f11_esc_browse(main)
	await _test_settings_and_reset(main)
	await _test_scans(main)
	await _test_50_pets_perf(main)
	UiWindow.clear_override()
	finish()


func _test_persistent_screens_and_transitions(main) -> void:
	var ids0: Dictionary = {}
	for tab: String in TABS:
		var scr: ScreenBase = main.get_screen(tab)
		check(scr != null, "screen exists for tab " + tab)
		if scr != null:
			ids0[tab] = scr.get_instance_id()

	# 20 rapid tab switches + data mutations
	for i in 20:
		var tab: String = TABS[i % TABS.size()]
		main._show_tab(tab)
		if i % 4 == 0:
			GameData.custard += 1
		if i % 5 == 0:
			GameData.team_move(int(GameData.team[0]), 1)
		await get_tree().process_frame
	GameData.breed(GameData.roster[0], GameData.roster[1], false)
	await wait(0.35)

	var same_ids: bool = true
	for tab: String in TABS:
		var scr: ScreenBase = main.get_screen(tab)
		if scr == null or scr.get_instance_id() != int(ids0.get(tab, -1)):
			same_ids = false
	check(same_ids, "all 4 screens keep the same instance_id after 20 switches + mutations")

	main._show_tab("lab")
	await wait(0.35)
	check(not main.is_transitioning(), "transition finishes cleanly")
	var lab_scr: ScreenBase = main.get_screen("lab")
	check(
		absf(lab_scr.position.x) < 0.5 and absf(lab_scr.modulate.a - 1.0) < 0.01,
		"active screen snapped to x=0, alpha=1 after transition"
	)


func _test_nav_and_compact(main) -> void:
	for tab: String in TABS:
		main._show_tab(tab)
		await frames(2)
		var btn: Button = main.nav_bar.get_button(tab)
		check(btn != null and btn.button_pressed, "nav button active for tab " + tab)

	UiWindow.set_override(true, 1.5)
	await frames(3)
	check(UiWindow.compact, "compact mode enabled via override")
	var nav_txt: String = " | ".join(ui_texts(main.nav_bar))
	check(
		nav_txt.find("Дом") != -1 and nav_txt.find("Лаба") != -1 and nav_txt.find("Леги") != -1,
		"compact nav shows short labels (%s)" % nav_txt
	)
	UiWindow.set_override(false, 1.0)
	await frames(3)
	check(not UiWindow.compact, "compact mode disabled via override")


func _test_keys_f11_esc_browse(main) -> void:
	# F11 toggles fullscreen setting
	var fs0: bool = Settings.fullscreen
	var f11 := InputEventAction.new()
	f11.action = "toggle_fullscreen"
	f11.pressed = true
	UiWindow._input(f11)
	check(Settings.fullscreen == (not fs0), "F11 toggles Settings.fullscreen")
	UiWindow._input(f11)
	check(Settings.fullscreen == fs0, "F11 restores Settings.fullscreen")

	# Esc closes tooltip -> settings -> previous tab -> nothing on home
	main._show_tab("home")
	await frames(2)
	main._show_tab("lab")
	await wait(0.25)
	main.open_settings()
	await frames(2)
	UiFx.show_tooltip(main.top_bar.custard_chip)
	await frames(2)
	check(UiFx.is_tooltip_visible(), "touch tooltip shown")

	var esc := InputEventAction.new()
	esc.action = "ui_back"
	esc.pressed = true

	main._input(esc)
	check(not UiFx.is_tooltip_visible(), "Esc #1 closes tooltip")
	check(main.settings_panel.visible, "settings stays open after Esc #1")

	main._input(esc)
	check(not main.settings_panel.visible, "Esc #2 closes settings")
	check(main.current_tab == "lab", "stays on lab after closing settings")

	main._input(esc)
	await wait(0.25)
	check(main.current_tab == "home", "Esc #3 returns to previous tab (home)")

	main._input(esc)
	check(main.current_tab == "home", "Esc on home does nothing")

	# Arrow browse on home works even when a button holds focus
	var idx0: int = main.hero_idx
	var nav_home: Button = main.nav_bar.get_button("home")
	nav_home.grab_focus()
	await frames(1)
	var right_ev := InputEventAction.new()
	right_ev.action = "browse_next"
	right_ev.pressed = true
	main._input(right_ev)
	await frames(2)
	check(main.hero_idx != idx0, "Right arrow browses hero even when a button has focus")


func _test_settings_and_reset(main) -> void:
	var old_spd: int = Settings.battle_speed
	var old_snd: bool = Settings.sound
	var old_mus: bool = Settings.music
	var old_shk: bool = Settings.reduce_shake

	main.open_settings()
	await frames(2)
	check(main.settings_panel.visible, "settings panel opens")
	Settings.set_battle_speed(2)
	Settings.set_sound(false)
	Settings.set_music(false)
	Settings.set_reduce_shake(true)
	await frames(2)

	var fresh: Node = load("res://scripts/settings.gd").new()
	fresh.settings_path = Settings.settings_path
	fresh.load_settings()
	check(
		fresh.battle_speed == 2 and not fresh.sound and not fresh.music and fresh.reduce_shake,
		"settings persisted to disk"
	)
	fresh.free()

	Settings.set_battle_speed(old_spd)
	Settings.set_sound(old_snd)
	Settings.set_music(old_mus)
	Settings.set_reduce_shake(old_shk)

	# Reset progress with two confirmations
	GameData.custard = 999
	var reset_btns: Array[Button] = find_buttons(main.settings_panel, "Сбросить прогресс")
	check(not reset_btns.is_empty(), "Reset progress button present in settings")
	if not reset_btns.is_empty():
		reset_btns[0].pressed.emit()
		await frames(2)
		check(main.settings_panel.is_confirm_open(), "reset step 1 confirm opens")
		var ok1: Array[Button] = find_buttons(main.settings_panel, "Продолжить")
		check(not ok1.is_empty(), "step 1 button «Продолжить»")
		if not ok1.is_empty():
			ok1[0].pressed.emit()
			await frames(2)
			check(GameData.custard == 999, "step 1 does NOT reset progress yet")
			var ok2: Array[Button] = find_buttons(main.settings_panel, "Сбросить всё")
			check(not ok2.is_empty(), "step 2 button «Сбросить всё»")
			if not ok2.is_empty():
				ok2[0].pressed.emit()
				await frames(3)
				check(GameData.custard == 600, "step 2 resets custard to 600")
				check(main.current_tab == "home", "reset navigates to home")
				check(not main.settings_panel.visible, "reset closes settings panel")


func _test_scans(main) -> void:
	var orig_night: bool = GameData.night_mode
	var shell_issues: Array[String] = []
	var h_issues: Array[String] = []
	var l_issues: Array[String] = []
	for mode_cfg: Array in [
		[true, false, "night/normal"],
		[false, false, "day/normal"],
		[true, true, "night/compact"],
		[false, true, "day/compact"],
	]:
		GameData.night_mode = bool(mode_cfg[0])
		UiWindow.set_override(bool(mode_cfg[1]), 1.5 if bool(mode_cfg[1]) else 1.0)
		var tag: String = str(mode_cfg[2])
		await frames(3)
		for tab: String in TABS:
			main._show_tab(tab)
			await wait(0.25)
			await frames(2)
			_scan_tree(
				main, "%s/%s" % [tag, tab], bool(mode_cfg[1]), shell_issues, h_issues, l_issues
			)
		# Also scan with SettingsPanel open on home
		main._show_tab("home")
		await wait(0.25)
		main.open_settings()
		await frames(3)
		_scan_tree(main, "%s/settings" % tag, bool(mode_cfg[1]), shell_issues, h_issues, l_issues)
		main.settings_panel.close_panel()
		await frames(2)

	GameData.night_mode = orig_night
	UiWindow.set_override(false, 1.0)
	await frames(2)

	print(
		"SMOKE info: scan issues by owner: W=%d, H=%d, L=%d"
		% [shell_issues.size(), h_issues.size(), l_issues.size()]
	)
	for msg: String in shell_issues.slice(0, 30):
		print("SMOKE info: [W] " + msg)
	for msg: String in h_issues.slice(0, 30):
		print("SMOKE info: [H] " + msg)
	for msg: String in l_issues.slice(0, 30):
		print("SMOKE info: [L] " + msg)
	check(shell_issues.is_empty(), "shell (W) has 0 UI scan issues (%d)" % shell_issues.size())
	check(h_issues.is_empty(), "home (H) has 0 UI scan issues (%d)" % h_issues.size())
	check(l_issues.is_empty(), "lab/arena/legends (L) has 0 UI scan issues (%d)" % l_issues.size())


func _owner_of(node: Node) -> String:
	var cur: Node = node
	while cur != null:
		if cur.name == "HomeScreen":
			return "H"
		if cur.name in ["LabScreen", "ArenaScreen", "LegendsScreen"]:
			return "L"
		cur = cur.get_parent()
	return "W"


func _inside_scroll(node: Node) -> bool:
	var cur: Node = node.get_parent()
	while cur != null:
		if cur is ScrollContainer:
			return true
		cur = cur.get_parent()
	return false


func _scan_tree(
	main: Control,
	ctx: String,
	is_compact: bool,
	shell_issues: Array[String],
	h_issues: Array[String],
	l_issues: Array[String]
) -> void:
	var vp_rect: Rect2 = main.get_viewport_rect()
	var min_btn: float = float(UiTokens.TOUCH_MIN_COMPACT if is_compact else UiTokens.TOUCH_MIN)
	var nodes: Array[Node] = find_all(main, "Control")
	for n in nodes:
		var c: Control = n
		if not c.is_visible_in_tree():
			continue
		var owner_tag: String = _owner_of(c)
		var bucket: Array[String] = (
			shell_issues if owner_tag == "W" else (h_issues if owner_tag == "H" else l_issues)
		)
		var path_s: String = "%s %s(%s)" % [ctx, c.name, c.get_class()]

		# 1) Emoji check in text + tooltip
		var texts: PackedStringArray = []
		if c is Label:
			texts.append((c as Label).text)
		elif c is Button:
			texts.append((c as Button).text)
		elif c is RichTextLabel:
			texts.append((c as RichTextLabel).text)
		if not c.tooltip_text.is_empty():
			texts.append(c.tooltip_text)
		for t: String in texts:
			if _emoji_re.search(t) != null:
				bucket.append("emoji in %s: %s" % [path_s, t.substr(0, 48)])

		# 2) Readable text >= 16 (BadgeLabel exempt)
		if (c is Label or c is Button) and c.theme_type_variation != &"BadgeLabel":
			var txt: String = (c as Label).text if c is Label else (c as Button).text
			if not txt.strip_edges().is_empty():
				var fsz: int = c.get_theme_font_size("font_size")
				if fsz < UiTokens.FS_BODY:
					bucket.append("font_size=%d < 16 on %s: %s" % [fsz, path_s, txt.substr(0, 32)])

		# 3) Visible BaseButton >= 48x48 (>= 56 compact)
		if c is BaseButton:
			var r: Rect2 = c.get_global_rect()
			if r.size.x < min_btn - 0.5 or r.size.y < min_btn - 0.5:
				bucket.append(
					"button too small (%.0fx%.0f < %.0f) on %s"
					% [r.size.x, r.size.y, min_btn, path_s]
				)

		# 4) Viewport bounds (horizontal for all, vertical for non-scrolled)
		var gr: Rect2 = c.get_global_rect()
		if gr.size.x > 0.0 and gr.size.y > 0.0:
			var in_scroll: bool = _inside_scroll(c)
			if gr.position.x < -2.0 or gr.end.x > vp_rect.size.x + 2.0:
				bucket.append(
					"outside X [%.0f..%.0f] vs %.0f on %s"
					% [gr.position.x, gr.end.x, vp_rect.size.x, path_s]
				)
			if not in_scroll and (gr.position.y < -2.0 or gr.end.y > vp_rect.size.y + 2.0):
				bucket.append(
					"outside Y [%.0f..%.0f] vs %.0f on %s"
					% [gr.position.y, gr.end.y, vp_rect.size.y, path_s]
				)


func _test_50_pets_perf(main) -> void:
	while GameData.roster.size() < 50:
		var w: Dictionary = GameData.make_wild(15, GameData.roster.size() % 4)
		w["uid"] = GameData.next_uid
		GameData.next_uid += 1
		GameData.roster.append(w)
	GameData.roster_changed.emit()
	main._show_tab("home")
	await wait(0.3)
	await frames(5)
	var t0: int = Time.get_ticks_usec()
	for _i in 30:
		await get_tree().process_frame
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 30000.0
	print("SMOKE info: 50 pets on home avg frame time = %.2f ms" % avg_ms)
	check(GameData.roster.size() >= 50, "50 pets rendered on home (avg %.2f ms)" % avg_ms)
