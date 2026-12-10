extends "res://__smoke/smoke_base.gd"
## Stage 7 (Agent U) smoke:
## - Back button on every screen overlay (Home, Summon, Legends; two-step Reveal; x10 results)
## - Touch drag vs tap on Home grid and Legends grid (drag scrolls & never presses; tap presses)
## - Reveal particle scaling (phone = half PC), save-before-reveal, and app pause/resume during reveal
## - RenameDialog virtual keyboard lift on phones + Enter submits
## - Safe-area bounds check (96,0,96,0) on every U overlay in compact mode


func _ready() -> void:
	var main = await spawn_main()
	_ensure_enough_pets(24)
	GameData.custard = 800
	await frames(4)

	await _test_back_overlays(main)
	await _test_reveal_particles_save_pause(main)
	await _test_touch_scroll_and_tap(main)
	await _test_rename_keyboard_phone(main)
	await _test_safe_area_overlays(main)

	Platform.clear_force()
	UiWindow.safe_margins = Vector4i.ZERO
	UiWindow.safe_margins_changed.emit(UiWindow.safe_margins)
	UiWindow.clear_override()
	finish()


func _ensure_enough_pets(target_count: int) -> void:
	var guard: int = 0
	while GameData.roster.size() < target_count and guard < 40:
		guard += 1
		var p: Dictionary = GameData.make_wild(5 + (guard % 15), guard % 3)
		p["uid"] = GameData.next_uid
		GameData.next_uid += 1
		GameData.roster.append(p)
	GameData.roster_changed.emit()


func _test_back_overlays(main) -> void:
	# 1) Home overlays: Rename, Mutate, Release, SortFilterBar compact popup
	main._show_tab("home")
	await frames(4)
	var home_scr: ScreenBase = main.get_screen("home")
	var uid_first: int = int(GameData.roster[0]["uid"])
	var uid_free: int = -1
	for p_v in GameData.roster:
		var p: Dictionary = p_v
		if GameData.can_release(int(p["uid"])):
			uid_free = int(p["uid"])
			break

	home_scr.call("open_rename_dialog", uid_first)
	await frames(2)
	var ren_dlg: RenameDialog = home_scr.get_node("ModalLayer/RenameDialog") as RenameDialog
	check(ren_dlg.visible, "Home: RenameDialog opened")
	check(bool(main._handle_back()), "Home: back consumed by RenameDialog")
	check(not ren_dlg.visible, "Home: RenameDialog closed on back")

	home_scr.call("open_mutate_dialog", uid_first)
	await frames(2)
	var mut_dlg: MutateDialog = home_scr.get_node("ModalLayer/MutateDialog") as MutateDialog
	check(mut_dlg.visible, "Home: MutateDialog opened")
	check(bool(main._handle_back()), "Home: back consumed by MutateDialog")
	check(not mut_dlg.visible, "Home: MutateDialog closed on back")

	if uid_free >= 0:
		var roster_before: int = GameData.roster.size()
		home_scr.call("open_release_dialog", GameData.get_by_uid(uid_free))
		await frames(2)
		var rel_dlg: ConfirmationDialog = home_scr.get_node("ReleaseDialog") as ConfirmationDialog
		check(rel_dlg.visible, "Home: ReleaseDialog opened")
		check(bool(main._handle_back()), "Home: back consumed by ReleaseDialog")
		check(not rel_dlg.visible, "Home: ReleaseDialog closed on back")
		check(GameData.roster.size() == roster_before, "Home: ReleaseDialog back did not release")

	UiWindow.set_override(true, 1.0)
	await frames(3)
	var sfb: SortFilterBar = home_scr.get_node("Content/RosterSection/SortFilterBar") as SortFilterBar
	sfb.open_popup()
	await frames(2)
	check(sfb.is_popup_open(), "Home: SortFilterBar compact popup opened")
	check(bool(main._handle_back()), "Home: back consumed by SortFilterBar popup")
	check(not sfb.is_popup_open(), "Home: SortFilterBar popup closed on back")

	# 2) Summon overlays: the rates dialog, the x10 results (1st back shows all, 2nd closes), Reveal
	main._show_tab("summon")
	await frames(4)
	var lab_scr: ScreenBase = main.get_screen("summon")
	lab_scr.call("select_banner", "normal")
	var rates: SummonRatesDialog = lab_scr.call("get_rates_dialog")
	rates.open_rates("normal")
	await frames(3)
	check(rates.is_open(), "Summon: rates dialog opened")
	check(bool(main._handle_back()), "Summon: back consumed by the rates dialog")
	check(not rates.is_open(), "Summon: rates dialog closed on back")
	GameData.grant({"scroll": 10})
	var results: SummonResults = lab_scr.call("get_results_overlay")
	results.show_results(GameData.summon("normal", 10), "normal", false)
	await frames(3)
	check(results.is_open() and results.is_revealing(), "Summon: x10 results opened in animation")
	check(bool(main._handle_back()), "Summon: 1st back during the x10 reveal consumed")
	await frames(2)
	check(results.is_open() and not results.is_revealing(), "Summon: 1st back shows every card")
	check(bool(main._handle_back()), "Summon: 2nd back consumed")
	await frames(2)
	check(not results.is_open(), "Summon: 2nd back closes the x10 results")
	UiWindow.clear_override()
	await frames(3)

	var child: Dictionary = GameData.roster[0]
	lab_scr.call("show_reveal", child, false)
	await frames(3)
	var rev: RevealOverlay = lab_scr.call("get_reveal_overlay") as RevealOverlay
	check(rev != null and rev.is_open(), "Lab: RevealOverlay opened in animation")
	check(rev.get_phase() != RevealOverlay.Phase.FINAL, "Lab: Reveal starts before FINAL phase")
	check(bool(main._handle_back()), "Lab: 1st back during Reveal consumed")
	await frames(2)
	check(rev.is_open() and rev.get_phase() == RevealOverlay.Phase.FINAL, "Lab: 1st back skips Reveal to FINAL")
	check(bool(main._handle_back()), "Lab: 2nd back on FINAL consumed")
	await frames(2)
	check(not rev.is_open(), "Lab: 2nd back closes RevealOverlay")

	# 3) Legends overlay: LegendDetail -> grid
	main._show_tab("supremes")
	await frames(4)
	var leg_scr: ScreenBase = main.get_screen("supremes")
	var first_key: String = str(GameData.SUPREME_LEGENDS.keys()[0])
	leg_scr.call("open_detail", first_key)
	await frames(3)
	check(bool(leg_scr.call("is_detail_open")), "Legends: LegendDetail opened")
	check(bool(main._handle_back()), "Legends: back consumed by LegendDetail")
	await frames(2)
	check(not bool(leg_scr.call("is_detail_open")), "Legends: LegendDetail closed on back")


func _test_reveal_particles_save_pause(main) -> void:
	main._show_tab("summon")
	await frames(4)
	var lab_scr: ScreenBase = main.get_screen("summon")
	var rev: RevealOverlay = lab_scr.call("get_reveal_overlay") as RevealOverlay

	# Particle count: phone = half of PC at same quality
	Settings.set_quality("high")
	var child_r4: Dictionary = GameData.roster[0].duplicate(true)
	child_r4["rar"] = 4
	Platform.force_phone(false)
	lab_scr.call("show_reveal", child_r4, false)
	await frames(2)
	rev.set_shot_phase("glow")
	var pc_particles: int = rev.active_particle_count()
	Platform.force_phone(true)
	rev.set_shot_phase("glow")
	var phone_particles: int = rev.active_particle_count()
	Platform.clear_force()
	rev.close()
	await frames(2)
	check(
		pc_particles > 0 and phone_particles == maxi(1, roundi(float(pc_particles) * 0.5)),
		"Reveal particles halved on phone (pc=%d, phone=%d)" % [pc_particles, phone_particles]
	)

	# Save BEFORE reveal starts + pause/resume during reveal
	GameData.grant({"scroll": 1})
	lab_scr.call("select_banner", "normal")
	var uid_before_max: int = GameData.next_uid
	var x1: SummonActionButton = lab_scr.call("get_summon_button", 1)
	x1.pressed.emit()
	await frames(2)
	check(rev.is_open(), "A summon opened RevealOverlay")
	var saved: Dictionary = read_save()
	var saved_roster: Array = saved.get("roster", [])
	var found_in_save: bool = false
	for u_v in saved_roster:
		var u: Dictionary = u_v
		if int(u.get("uid", -1)) == uid_before_max:
			found_in_save = true
			break
	check(found_in_save, "The summoned pet is saved to disk BEFORE the reveal finishes")

	# Pause reveal -> 20 frames -> phase and elapsed stay frozen
	lab_scr.on_app_paused()
	lab_scr.on_app_paused()  # idempotent
	check(rev.is_app_paused(), "Reveal paused via LabScreen.on_app_paused")
	var frozen_phase: int = rev.get_phase()
	var frozen_elapsed: float = float(rev.get("_seq_elapsed"))
	await frames(20)
	check(
		rev.get_phase() == frozen_phase and is_equal_approx(float(rev.get("_seq_elapsed")), frozen_elapsed),
		"Reveal stays completely frozen while paused"
	)

	# Resume reveal -> 2 frames skip, then continues
	lab_scr.on_app_resumed()
	lab_scr.on_app_resumed()  # idempotent
	check(not rev.is_app_paused(), "Reveal resumed via LabScreen.on_app_resumed")
	await frames(12)
	check(
		float(rev.get("_seq_elapsed")) > frozen_elapsed,
		"Reveal advances cleanly after resume"
	)
	rev.close()
	await frames(2)


func _test_touch_scroll_and_tap(main) -> void:
	# 1) Home grid: drag on CreatureCard scrolls main._scroll & does NOT select; tap selects
	main._show_tab("home")
	await frames(5)
	var home_scr: ScreenBase = main.get_screen("home")
	var main_scroll: ScrollContainer = main.get_node("SafeArea/ShellVBox/ContentScroll") as ScrollContainer
	main_scroll.scroll_vertical = 0
	await frames(3)

	var grid: GridContainer = home_scr.get_node("Content/RosterSection/RosterGrid") as GridContainer
	# Scroll just enough so RosterGrid cards are visible inside viewport
	var first_card_pos_y: float = grid.global_position.y
	var vp_h: float = get_viewport().get_visible_rect().size.y
	if first_card_pos_y > vp_h - 140.0:
		main_scroll.scroll_vertical = int(first_card_pos_y - vp_h * 0.45)
		await frames(3)

	var sel_before: int = int(home_scr.get("_selected_uid"))
	var view: Rect2 = _tap_view(main, main_scroll)
	var target_card: CreatureCard = _find_visible_unselected_card(grid, view, sel_before)
	check(target_card != null, "Home: found visible unselected CreatureCard")
	if target_card != null:
		var start_pos: Vector2 = _tap_spot(target_card, view)
		var scroll_before: int = main_scroll.scroll_vertical
		await _touch_drag(start_pos, start_pos + Vector2(0.0, -180.0), 12)
		await frames(3)
		check(
			main_scroll.scroll_vertical > scroll_before,
			"Home: finger drag starting on CreatureCard scrolls list (%d -> %d)" % [scroll_before, main_scroll.scroll_vertical]
		)
		check(
			int(home_scr.get("_selected_uid")) == sel_before,
			"Home: finger drag on CreatureCard does NOT press card"
		)

		var tap_card: CreatureCard = _find_visible_unselected_card(grid, view, sel_before)
		if tap_card != null:
			var tap_uid: int = tap_card.uid
			await _touch_tap(_tap_spot(tap_card, view))
			await frames(3)
			check(
				int(home_scr.get("_selected_uid")) == tap_uid,
				"Home: finger tap on CreatureCard selects creature"
			)

	# 2) Legends grid (phone compact so 2-col grid overflows vertically):
	#    drag on LegendCard scrolls & does NOT open detail; tap opens detail
	UiWindow.set_override(true, 1.5)
	main._show_tab("supremes")
	await frames(5)
	var leg_scr: ScreenBase = main.get_screen("supremes")
	main_scroll.scroll_vertical = 0
	await frames(3)
	var leg_grid: GridContainer = leg_scr.get_node("Content/LegendsGrid") as GridContainer
	var leg_view: Rect2 = _tap_view(main, main_scroll)
	var leg_card: LegendCard = _find_visible_legend_card(leg_grid, leg_view)
	check(leg_card != null, "Legends: found visible LegendCard")
	if leg_card != null:
		var start_pos: Vector2 = _tap_spot(leg_card, leg_view)
		var scroll_before: int = main_scroll.scroll_vertical
		await _touch_drag(start_pos, start_pos + Vector2(0.0, -180.0), 12)
		await frames(3)
		check(
			main_scroll.scroll_vertical > scroll_before,
			"Legends: finger drag starting on LegendCard scrolls list (%d -> %d)" % [scroll_before, main_scroll.scroll_vertical]
		)
		check(
			not bool(leg_scr.call("is_detail_open")),
			"Legends: finger drag on LegendCard does NOT open detail"
		)

		var tap_leg: LegendCard = _find_visible_legend_card(leg_grid, leg_view)
		check(tap_leg != null, "Legends: a LegendCard is tappable after the drag")
		if tap_leg != null:
			# A toast for an achievement this smoke unlocked (a full check's richer save) can cover
			# the top of the list and take the tap.
			main.achievement_toast.clear()
			await frames(2)
			await _touch_tap(_tap_spot(tap_leg, leg_view))
			await frames(3)
			check(
				bool(leg_scr.call("is_detail_open")),
				"Legends: finger tap on LegendCard opens detail"
			)
			main._handle_back()
			await frames(2)
	UiWindow.clear_override()
	await frames(3)


func _test_rename_keyboard_phone(main) -> void:
	main._show_tab("home")
	await frames(4)
	var home_scr: ScreenBase = main.get_screen("home")
	var ren_dlg: RenameDialog = home_scr.get_node("ModalLayer/RenameDialog") as RenameDialog
	var target: Dictionary = GameData.roster[0]
	var uid: int = int(target["uid"])
	var orig_nick: String = str(target.get("nick", ""))

	Platform.force_phone(true)
	home_scr.call("open_rename_dialog", uid)
	await frames(3)
	var input_edit: LineEdit = ren_dlg.get("_input") as LineEdit
	var save_btn: Button = ren_dlg.get("_save_btn") as Button
	var y_before: float = save_btn.get_global_rect().end.y

	var kb_h: int = 340
	ren_dlg.set_virtual_keyboard_height_override(kb_h)
	await frames(4)
	var vp_h: float = get_viewport().get_visible_rect().size.y
	var kb_top: float = vp_h - float(kb_h) / maxf(UiWindow.ui_scale, 1.0)
	var save_end_y: float = save_btn.get_global_rect().end.y
	var input_end_y: float = input_edit.get_global_rect().end.y
	check(
		save_end_y < y_before and save_end_y <= kb_top + 1.0 and input_end_y <= kb_top + 1.0,
		"RenameDialog lifts field & OK above virtual keyboard (save_y=%.0f, kb_top=%.0f)" % [save_end_y, kb_top]
	)

	input_edit.text = "Тестовик"
	input_edit.text_submitted.emit(input_edit.text)
	await frames(2)
	check(not ren_dlg.visible, "RenameDialog closes on Enter submit")
	check(
		str(GameData.get_by_uid(uid).get("nick", "")) == "Тестовик",
		"RenameDialog saves nickname on Enter submit"
	)
	GameData.rename(uid, orig_nick)
	ren_dlg.set_virtual_keyboard_height_override(-1)
	Platform.clear_force()


func _test_safe_area_overlays(main) -> void:
	UiWindow.set_override(true, 1.5)
	var safe := Vector4i(96, 0, 96, 0)
	UiWindow.safe_margins = safe
	UiWindow.safe_margins_changed.emit(safe)
	await frames(4)
	var vp_w: float = get_viewport().get_visible_rect().size.x

	# Home: MutateDialog, RenameDialog, SortFilterBar popup
	main._show_tab("home")
	await frames(3)
	var home_scr: ScreenBase = main.get_screen("home")
	var uid0: int = int(GameData.roster[0]["uid"])

	home_scr.call("open_mutate_dialog", uid0)
	await frames(3)
	var mut_card: Control = home_scr.get_node("ModalLayer/MutateDialog").get("_card") as Control
	_check_inside_safe("MutateDialog", mut_card, safe, vp_w)
	main._handle_back()
	await frames(2)

	home_scr.call("open_rename_dialog", uid0)
	await frames(3)
	var ren_card: Control = home_scr.get_node("ModalLayer/RenameDialog").get("_card") as Control
	_check_inside_safe("RenameDialog", ren_card, safe, vp_w)
	main._handle_back()
	await frames(2)

	var sfb: SortFilterBar = home_scr.get_node("Content/RosterSection/SortFilterBar") as SortFilterBar
	sfb.open_popup()
	await frames(3)
	var pop_card: Control = sfb.get("_popup_card") as Control
	_check_inside_safe("SortFilterBar popup", pop_card, safe, vp_w)
	main._handle_back()
	await frames(2)

	# Summon: the x10 results + RevealOverlay final card
	main._show_tab("summon")
	await frames(3)
	var lab_scr: ScreenBase = main.get_screen("summon")
	GameData.grant({"scroll": 10})
	var results: SummonResults = lab_scr.call("get_results_overlay")
	results.show_results(GameData.summon("normal", 10), "normal", true)
	await frames(4)
	for card: Control in results.get_cards():
		_check_inside_safe("x10 result card", card, safe, vp_w)
	main._handle_back()
	await frames(2)

	lab_scr.call("show_reveal", GameData.roster[0], true)
	await frames(4)
	var rev: RevealOverlay = lab_scr.call("get_reveal_overlay") as RevealOverlay
	var rev_card: Control = rev.get_node("StageRoot/ResultCenter/RevealCard") as Control
	_check_inside_safe("RevealOverlay card", rev_card, safe, vp_w)
	main._handle_back()
	await frames(2)

	# Legends: LegendDetail
	main._show_tab("supremes")
	await frames(3)
	var leg_scr: ScreenBase = main.get_screen("supremes")
	leg_scr.call("open_detail", str(GameData.SUPREME_LEGENDS.keys()[0]))
	await frames(4)
	var det_card: Control = leg_scr.get_node("DetailLayer/LegendDetail").get("_card") as Control
	_check_inside_safe("LegendDetail", det_card, safe, vp_w)
	main._handle_back()
	await frames(2)


func _check_inside_safe(label: String, ctrl: Control, safe: Vector4i, vp_w: float) -> void:
	if not is_instance_valid(ctrl):
		check(false, "%s control exists for safe-area check" % label)
		return
	var r: Rect2 = ctrl.get_global_rect()
	var ok_l: bool = r.position.x >= float(safe.x) - 1.5
	var ok_r: bool = r.end.x <= vp_w - float(safe.z) + 1.5
	check(
		ok_l and ok_r,
		"%s inside safe area [%.0f..%.0f] (got %.0f..%.0f)" % [label, float(safe.x), vp_w - float(safe.z), r.position.x, r.end.x]
	)


## Where a finger really lands on the content: the scroll's rect above the NavBar (in compact mode
## the content scrolls under the bar, so a card's centre can sit under it).
func _tap_view(main, scroll: ScrollContainer) -> Rect2:
	var sr: Rect2 = scroll.get_global_rect()
	var nav: Control = main.nav_bar as Control
	if nav != null and nav.is_visible_in_tree():
		sr.size.y = minf(sr.size.y, nav.get_global_rect().position.y - sr.position.y)
	return sr


## The centre of the part of `ctrl` a finger can tap (inside `view`).
func _tap_spot(ctrl: Control, view: Rect2) -> Vector2:
	return ctrl.get_global_rect().intersection(view).get_center()


func _find_visible_unselected_card(
	grid: GridContainer, view: Rect2, exclude_uid: int
) -> CreatureCard:
	for c in grid.get_children():
		if c is CreatureCard:
			var card: CreatureCard = c as CreatureCard
			if not card.visible or card.disabled or card.uid < 0 or card.uid == exclude_uid:
				continue
			if card.get_global_rect().intersection(view).size.y >= 60.0:
				return card
	return null


## The LegendCard with the most of it in view (its middle is the safest place for a finger).
func _find_visible_legend_card(grid: GridContainer, view: Rect2) -> LegendCard:
	var best: LegendCard = null
	var best_h: float = 80.0
	for c in grid.get_children():
		if c is LegendCard and (c as LegendCard).visible:
			var h: float = (c as LegendCard).get_global_rect().intersection(view).size.y
			if h >= best_h:
				best = c as LegendCard
				best_h = h
	return best


func _to_screen(vp_pos: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * vp_pos


func _touch_drag(from_pos: Vector2, to_pos: Vector2, steps: int) -> void:
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = _to_screen(from_pos)
	Input.parse_input_event(down)
	await frames(1)
	var prev: Vector2 = _to_screen(from_pos)
	for i in range(1, steps + 1):
		var cur: Vector2 = _to_screen(from_pos.lerp(to_pos, float(i) / float(steps)))
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = cur
		drag.relative = cur - prev
		Input.parse_input_event(drag)
		prev = cur
		await frames(1)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = _to_screen(to_pos)
	Input.parse_input_event(up)
	await frames(1)


func _touch_tap(pos: Vector2) -> void:
	var scr_pos: Vector2 = _to_screen(pos)
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = scr_pos
	Input.parse_input_event(down)
	await frames(2)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = scr_pos
	Input.parse_input_event(up)
	await frames(1)
