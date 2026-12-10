extends "res://__smoke/smoke_base.gd"
## Stage 3 UI smoke (A): persistent screen instances, nav active state, transitions,
## settings persistence, 2-step reset confirm, F11 flag, Esc/arrow keys, compact mode,
## Поход map/chest/surrender/routing hooks, full visible-tree scans on all tabs and
## §2.5 overlay entry points (night/day, normal/compact), and 50-pet frame time.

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
	await _test_stage3_hooks_and_arena_flow(main)
	await _test_compact_primary_above_fold(main)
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

	for i in 20:
		var tab: String = TABS[i % TABS.size()]
		main._show_tab(tab)
		if i % 4 == 0:
			GameData.custard += 1
		if i % 5 == 0:
			GameData.team_move(int(GameData.team[0]), 1)
		await get_tree().process_frame
	GameData.summon("normal", 1)
	await wait(0.35)

	var same_ids: bool = true
	for tab: String in TABS:
		var scr: ScreenBase = main.get_screen(tab)
		if scr == null or scr.get_instance_id() != int(ids0.get(tab, -1)):
			same_ids = false
	check(same_ids, "all screens keep the same instance_id after 20 switches + mutations")

	main._show_tab("summon")
	await wait(0.35)
	check(not main.is_transitioning(), "transition finishes cleanly")
	var lab_scr: ScreenBase = main.get_screen("summon")
	check(
		absf(lab_scr.position.x) < 0.5 and absf(lab_scr.modulate.a - 1.0) < 0.01,
		"active screen snapped to x=0, alpha=1 after transition"
	)


func _test_nav_and_compact(main) -> void:
	for cfg: Dictionary in NavBar.TABS:
		var tab: String = str(cfg["id"])
		main._show_tab(tab)
		await frames(2)
		var btn: Button = main.nav_bar.get_button(tab)
		check(btn != null and btn.button_pressed, "nav button active for tab " + tab)
	main._show_tab("supremes")
	await frames(2)
	check(main.nav_bar.get_button("supremes") == null, "the temple has no nav button")

	UiWindow.set_override(true, 1.5)
	await frames(3)
	check(UiWindow.compact, "compact mode enabled via override")
	var nav_txt: String = " | ".join(ui_texts(main.nav_bar))
	var short_ok: bool = true
	for cfg: Dictionary in NavBar.TABS:
		short_ok = short_ok and nav_txt.find(str(cfg["short"])) != -1
	check(short_ok, "compact nav shows short labels (%s)" % nav_txt)
	UiWindow.set_override(false, 1.0)
	await frames(3)
	check(not UiWindow.compact, "compact mode disabled via override")


func _test_keys_f11_esc_browse(main) -> void:
	var fs0: bool = Settings.fullscreen
	var f11 := InputEventAction.new()
	f11.action = "toggle_fullscreen"
	f11.pressed = true
	UiWindow._input(f11)
	check(Settings.fullscreen == (not fs0), "F11 toggles Settings.fullscreen")
	UiWindow._input(f11)
	check(Settings.fullscreen == fs0, "F11 restores Settings.fullscreen")

	main._show_tab("valley")
	await frames(2)
	main._show_tab("summon")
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

	await frames(1)
	main._input(esc)
	check(not main.settings_panel.visible, "Esc #2 closes settings")
	check(main.current_tab == "summon", "stays on lab after closing settings")

	await frames(1)
	main._input(esc)
	await wait(0.25)
	check(main.current_tab == "valley", "Esc #3 returns to previous tab (the Valley)")

	await frames(1)
	main._input(esc)
	check(main.current_tab == "valley", "Esc #4 in the Valley stays there")
	if main.can_quit_app():
		check(main.quit_dialog.visible, "Esc #4 in the Valley opens quit dialog")
		await frames(1)
		main._input(esc)
		check(not main.quit_dialog.visible, "Esc #5 closes quit dialog")
	check(main.current_tab == "valley", "still in the Valley after closing quit dialog")

	main._show_tab("home")
	await frames(2)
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
				var start_custard: int = int(AfkRules.START_WALLET["custard"])
				check(
					GameData.custard == start_custard,
					"step 2 resets custard to %d" % start_custard
				)
				check(main.current_tab == "valley", "reset navigates to the Valley")
				check(not main.settings_panel.visible, "reset closes settings panel")


func _test_stage3_hooks_and_arena_flow(main) -> void:
	var home_scr: ScreenBase = main.get_screen("home")
	var lab_scr: ScreenBase = main.get_screen("summon")
	var arena_scr: ScreenBase = main.get_screen("campaign")
	var leg_scr: ScreenBase = main.get_screen("supremes")

	# §2.4 & §2.5 hook presence checks (missing hook from another owner = failed check)
	check(main.has_method("request_tab"), "hook: main.request_tab")
	check(arena_scr.has_method("can_leave"), "hook: ScreenBase.can_leave")
	check(arena_scr.has_method("show_prep"), "hook: ArenaScreen.show_prep")
	check(arena_scr.has_method("start_campaign_battle"), "hook: ArenaScreen.start_campaign_battle")
	check(arena_scr.has_method("open_chest"), "hook: ArenaScreen.open_chest")
	check(arena_scr.has_method("ask_surrender"), "hook: ArenaScreen.ask_surrender")
	check(home_scr.has_method("select_uid"), "hook: HomeScreen.select_uid")
	check(home_scr.has_method("open_mutate_dialog"), "hook: HomeScreen.open_mutate_dialog")
	check(home_scr.has_method("open_rename_dialog"), "hook: HomeScreen.open_rename_dialog")
	check(
		lab_scr.has_signal("view_creature_requested"),
		"hook: LabScreen.view_creature_requested"
	)
	check(lab_scr.has_method("get_results_overlay"), "hook: LabScreen.get_results_overlay")
	check(lab_scr.has_method("show_reveal"), "hook: LabScreen.show_reveal")
	check(leg_scr.has_method("open_detail"), "hook: LegendsScreen.open_detail")

	# Поход enemies are fixed per stage: the same team after tab switches
	main._show_tab("campaign")
	await frames(3)
	var en1: Array = GameData.campaign_enemies()
	main.request_tab("home")
	await wait(0.25)
	check(main.current_tab == "home", "request_tab leaves the Поход map freely")
	main.request_tab("campaign")
	await wait(0.25)
	var en2: Array = GameData.campaign_enemies()
	var same_enemies: bool = en1.size() == en2.size()
	for i in range(mini(en1.size(), en2.size())):
		if str(en1[i]["name"]) != str(en2[i]["name"]) or en1[i]["genes"] != en2[i]["genes"]:
			same_enemies = false
	check(same_enemies, "the next stage keeps the same enemies across tab switches")
	# Surrender flow via NavBar/request_tab and Esc during active battle
	arena_scr.start_campaign_battle()
	await frames(3)
	check(main.arena != null and main.arena.is_active(), "active battle started for surrender check")
	var c0: int = GameData.custard
	var w0: int = GameData.wins
	main.request_tab("home")
	await frames(2)
	var dlg: ConfirmationDialog = arena_scr.surrender_dialog
	check(main.current_tab == "campaign", "request_tab blocked while battle is active")
	check(dlg.visible, "surrender dialog opens on request_tab during battle")
	check(dlg.dialog_text.find("Сдаться?") != -1, "normal surrender wording shown")
	check(arena_scr.handle_back(), "Esc closes open surrender dialog")
	await frames(2)
	check(not dlg.visible and main.arena != null and main.arena.is_active(), "cancel keeps battle")

	var esc := InputEventAction.new()
	esc.action = "ui_back"
	esc.pressed = true
	main._input(esc)
	await frames(2)
	check(dlg.visible, "Esc during active battle opens surrender dialog")
	dlg.confirmed.emit()
	await frames(3)
	check(main.arena == null, "confirming Esc surrender ends battle and returns to the map")
	check(GameData.custard == c0 and GameData.wins == w0, "surrender grants no rewards/wins")

	# Practice surrender wording + navigating to target tab on confirm
	main._start_practice("2_6_4")
	await frames(3)
	main.request_tab("home")
	await frames(2)
	check(dlg.visible and dlg.dialog_text.find("тренировки") != -1, "practice surrender wording")
	dlg.confirmed.emit()
	await wait(0.25)
	check(main.current_tab == "home", "confirmed NavBar surrender navigates to requested tab")

	# §2.4 routing: Lab view_creature_requested -> Home select_uid + home tab
	if lab_scr.has_signal("view_creature_requested") and GameData.roster.size() >= 2:
		main._show_tab("summon")
		await wait(0.25)
		var target_uid: int = int(GameData.roster[GameData.roster.size() - 1]["uid"])
		lab_scr.emit_signal("view_creature_requested", target_uid)
		await wait(0.25)
		check(main.current_tab == "home", "view_creature_requested navigates to home")
		if home_scr.has_method("get_selected_uid"):
			check(
				int(home_scr.call("get_selected_uid")) == target_uid,
				"view_creature_requested selects target uid"
			)


func _check_btn_above_fold(main: Control, btn_text: String, ctx: String) -> void:
	var btns: Array[Button] = find_buttons(main, btn_text)
	check(not btns.is_empty(), "%s: button «%s» exists" % [ctx, btn_text])
	if btns.is_empty():
		return
	_check_ctrl_above_fold(main, btns[0], btn_text, ctx)


## The same check for a button found by the caller (custom-drawn buttons have no text).
func _check_ctrl_above_fold(main: Control, btn: Control, btn_text: String, ctx: String) -> void:
	check(btn != null, "%s: button «%s» exists" % [ctx, btn_text])
	if btn == null:
		return
	var vp_rect: Rect2 = main.get_viewport_rect()
	var nav_rect: Rect2 = main.nav_bar.get_global_rect()
	var r: Rect2 = btn.get_global_rect()
	var in_vp: bool = (
		btn.is_visible_in_tree()
		and r.position.x >= -1.0
		and r.end.x <= vp_rect.size.x + 1.0
		and r.position.y >= -1.0
		and r.end.y <= vp_rect.size.y + 1.0
	)
	var above_nav: bool = r.end.y <= nav_rect.position.y + 1.0
	check(
		in_vp and above_nav,
		"%s: «%s» fully above fold & above NavBar (rect=%s, vp=%s, nav_y=%.0f)"
		% [ctx, btn_text, r, vp_rect.size, nav_rect.position.y]
	)


func _test_compact_primary_above_fold(main) -> void:
	var root_win: Window = get_tree().root
	var orig_sz: Vector2i = root_win.size
	root_win.size = Vector2i(1280, 820)
	UiWindow.set_override(true, 1.5)
	await frames(4)
	var arena_scr: ScreenBase = main.get_screen("campaign")

	main._show_tab("campaign")
	await wait(0.25)
	await frames(3)
	_check_btn_above_fold(main, "В бой", "compact/campaign_map")
	arena_scr.show_prep()
	await frames(2)

	main._show_tab("summon")
	await wait(0.25)
	await frames(3)
	var x10: Control = main.get_screen("summon").call("get_summon_button", 10)
	_check_ctrl_above_fold(main, x10, "Призыв ×10", "compact/summon")

	UiWindow.set_override(false, 1.0)
	root_win.size = orig_sz
	await frames(3)


func _make_sample_result() -> Dictionary:
	return {
		"won": true, "stage": 0, "label": "1-1", "first_clear": true,
		"reward": {"custard": 120, "exp": 140, "crystal": 5}, "chapter_done": false,
		"next_label": "1-2", "stars": 3, "star_flags": [true, true, true],
	}

func _test_scans(main) -> void:
	var orig_night: bool = GameData.night_mode
	var buckets: Dictionary = {"A": [], "H": [], "L": [], "G": []}
	var home_scr: ScreenBase = main.get_screen("home")
	var lab_scr: ScreenBase = main.get_screen("summon")
	var arena_scr: ScreenBase = main.get_screen("campaign")
	var leg_scr: ScreenBase = main.get_screen("supremes")

	for mode_cfg: Array in [
		[true, false, "night/normal"],
		[false, false, "day/normal"],
		[true, true, "night/compact"],
		[false, true, "day/compact"],
	]:
		var is_night: bool = bool(mode_cfg[0])
		var is_compact: bool = bool(mode_cfg[1])
		var tag: String = str(mode_cfg[2])
		GameData.night_mode = is_night
		UiWindow.set_override(is_compact, 1.5 if is_compact else 1.0)
		await frames(3)

		# All 4 base tabs (arena shows prep)
		for tab: String in TABS:
			main._show_tab(tab)
			await wait(0.25)
			await frames(2)
			_scan_tree(main, "%s/%s" % [tag, tab], is_compact, buckets)

		# Shell SettingsPanel (incl. battery saver row) + QuitDialog
		main._show_tab("home")
		await wait(0.25)
		main.open_settings()
		await frames(3)
		var set_txt: String = " | ".join(ui_texts(main.settings_panel))
		check(
			set_txt.find("Экономия батареи") != -1,
			"settings panel shows battery saver row (%s)" % tag
		)
		check(
			set_txt.findn("fps") == -1 and set_txt.findn("кадр") == -1,
			"settings panel avoids technical FPS wording (%s)" % tag
		)
		_scan_tree(main, "%s/settings" % tag, is_compact, buckets)
		main.settings_panel.close_panel()
		await frames(2)

		main.open_quit_dialog()
		await frames(3)
		_scan_tree(main, "%s/quit_dialog" % tag, is_compact, buckets)
		check(main.quit_dialog.handle_back(), "Esc closes QuitDialog (%s)" % tag)
		await frames(2)

		# Поход overlays & states: chest, surrender, result
		main._show_tab("campaign")
		await wait(0.25)
		arena_scr.open_chest()
		await frames(3)
		_scan_tree(main, "%s/arena_chest" % tag, is_compact, buckets)
		check(arena_scr.handle_back(), "Esc closes the chest (%s)" % tag)
		await frames(2)

		arena_scr.ask_surrender("home")
		await frames(3)
		_scan_tree(main, "%s/arena_surrender" % tag, is_compact, buckets)
		check(arena_scr.handle_back(), "Esc closes SurrenderDialog (%s)" % tag)
		await frames(2)

		var res_card: BattleResult = arena_scr.show_result_preview(
			true, _make_sample_result(), false
		)
		res_card.finish_animations()
		await frames(3)
		_scan_tree(main, "%s/arena_result" % tag, is_compact, buckets)
		arena_scr.show_prep()
		await frames(2)

		# §2.5 Home overlays (H)
		main._show_tab("home")
		await wait(0.25)
		var sample_uid: int = int(GameData.roster[0]["uid"])
		if home_scr.has_method("open_mutate_dialog"):
			home_scr.call("open_mutate_dialog", sample_uid)
			await frames(3)
			_scan_tree(main, "%s/home_mutate" % tag, is_compact, buckets)
			check(home_scr.handle_back(), "Esc closes home mutate dialog (%s)" % tag)
			await frames(2)
		if home_scr.has_method("open_rename_dialog"):
			home_scr.call("open_rename_dialog", sample_uid)
			await frames(3)
			_scan_tree(main, "%s/home_rename" % tag, is_compact, buckets)
			check(home_scr.handle_back(), "Esc closes home rename dialog (%s)" % tag)
			await frames(2)

		# §2.5 Lab overlays (L)
		main._show_tab("summon")
		await wait(0.25)
		var rates: SummonRatesDialog = lab_scr.call("get_rates_dialog")
		rates.open_rates("normal")
		await frames(3)
		_scan_tree(main, "%s/summon_rates" % tag, is_compact, buckets)
		check(lab_scr.handle_back(), "Esc closes the rates (%s)" % tag)
		await frames(2)
		var results: SummonResults = lab_scr.call("get_results_overlay")
		results.show_results(GameData.summon("normal", 10), "normal", true)
		await frames(3)
		_scan_tree(main, "%s/summon_x10" % tag, is_compact, buckets)
		check(lab_scr.handle_back(), "Esc closes the x10 results (%s)" % tag)
		await frames(2)
		GameData.grant({"scroll": 10})
		if lab_scr.has_method("show_reveal"):
			lab_scr.call("show_reveal", GameData.roster[0], true)
			await frames(3)
			_scan_tree(main, "%s/lab_reveal" % tag, is_compact, buckets)
			check(lab_scr.handle_back(), "Esc closes lab reveal (%s)" % tag)
			await frames(2)

		# §2.5 Legends overlay (G)
		main._show_tab("supremes")
		await wait(0.25)
		if leg_scr.has_method("open_detail"):
			leg_scr.call("open_detail", "2_6_4")
			await frames(3)
			_scan_tree(main, "%s/legends_detail" % tag, is_compact, buckets)
			check(leg_scr.handle_back(), "Esc closes legends detail (%s)" % tag)
			await frames(2)

	GameData.night_mode = orig_night
	UiWindow.set_override(false, 1.0)
	await frames(2)

	var a_issues: Array = buckets["A"]
	var h_issues: Array = buckets["H"]
	var l_issues: Array = buckets["L"]
	var g_issues: Array = buckets["G"]
	print(
		"SMOKE info: scan issues by owner: A=%d, H=%d, L=%d, G=%d"
		% [a_issues.size(), h_issues.size(), l_issues.size(), g_issues.size()]
	)
	for key: String in ["A", "H", "L", "G"]:
		_print_issue_groups(key, buckets[key])
	check(a_issues.is_empty(), "shell + arena (A) has 0 UI scan issues (%d)" % a_issues.size())
	check(h_issues.is_empty(), "home (H) has 0 UI scan issues (%d)" % h_issues.size())
	check(l_issues.is_empty(), "lab (L) has 0 UI scan issues (%d)" % l_issues.size())
	check(g_issues.is_empty(), "legends (G) has 0 UI scan issues (%d)" % g_issues.size())


## Every kind of issue once per screen state, with a count and the first example, so a fix
## round sees all of them (a raw list is dominated by one kind).
func _print_issue_groups(key: String, issues: Array) -> void:
	var counts: Dictionary = {}
	var first: Dictionary = {}
	for msg_v in issues:
		var msg: String = str(msg_v)
		var parts: PackedStringArray = msg.split(" on ", true, 1)
		var kind: String = parts[0].get_slice(" [", 0).get_slice(" (", 0)
		var where: String = parts[1].get_slice(" ", 0) if parts.size() > 1 else ""
		var group: String = "%s on %s" % [kind, where]
		counts[group] = int(counts.get(group, 0)) + 1
		if not first.has(group):
			first[group] = msg
	for group: String in counts:
		print("SMOKE info: [%s] %dx %s | e.g. %s" % [key, int(counts[group]), group, first[group]])


func _owner_of(node: Node) -> String:
	var cur: Node = node
	while cur != null:
		if cur.name == "HomeScreen":
			return "H"
		if cur.name == "LabScreen":
			return "L"
		if cur.name == "LegendsScreen":
			return "G"
		if cur.name == "ArenaScreen":
			return "A"
		cur = cur.get_parent()
	return "A"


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
	buckets: Dictionary
) -> void:
	var main_vp_rect: Rect2 = main.get_viewport_rect()
	var min_btn: float = float(UiTokens.TOUCH_MIN_COMPACT if is_compact else UiTokens.TOUCH_MIN)
	for win_n in find_all(main, "Window"):
		var win: Window = win_n
		if not win.visible:
			continue
		var w_owner: String = _owner_of(win)
		var w_bucket: Array = buckets[w_owner]
		var w_sz: Vector2 = Vector2(win.size)
		if w_sz.x > main_vp_rect.size.x + 2.0 or w_sz.y > main_vp_rect.size.y + 2.0:
			w_bucket.append(
				"dialog %s larger than viewport (%.0fx%.0f vs %.0fx%.0f) in %s"
				% [win.name, w_sz.x, w_sz.y, main_vp_rect.size.x, main_vp_rect.size.y, ctx]
			)

	var nodes: Array[Node] = find_all(main, "Control")
	for n in nodes:
		var c: Control = n
		if not c.is_visible_in_tree():
			continue
		var owner_tag: String = _owner_of(c)
		var bucket: Array = buckets[owner_tag]
		var path_s: String = "%s %s(%s)" % [ctx, c.name, c.get_class()]
		var vp_rect: Rect2 = c.get_viewport_rect()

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
	# Wall time per frame with the frame cap lifted for the sample (Performance.TIME_PROCESS is the
	# worst frame of the previous second, not a per-frame value).
	var cap: int = Engine.max_fps
	Engine.max_fps = 0
	await frames(2)
	var sample_frames: int = 30
	var t0: int = Time.get_ticks_usec()
	for _i in sample_frames:
		await get_tree().process_frame
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / float(sample_frames) / 1000.0
	Engine.max_fps = cap
	print("SMOKE info: 50 pets on home avg frame time = %.2f ms" % avg_ms)
	check(GameData.roster.size() >= 50, "50 pets rendered on home (avg %.2f ms)" % avg_ms)
