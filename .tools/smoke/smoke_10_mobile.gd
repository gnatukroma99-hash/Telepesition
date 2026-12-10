extends "res://__smoke/smoke_base.gd"
## Stage 7 shell & mobile smoke (S):
## - Back stack via back_pressed(), Esc InputEventKey, NOTIFICATION_WM_GO_BACK_REQUEST and joypad B
## - Per-frame double-back guard
## - Quit dialog («Выйти?», focus on «Остаться», Back closes, «Выйти» saves + calls quit_handler once)
## - APPLICATION_PAUSED / APPLICATION_RESUMED / WM_CLOSE_REQUEST (save + notify all screens + idempotent)
## - Battery saver target_fps 30/60 + persistence
## - Safe area margins reaching shell (TopBar, NavBar, SettingsPanel, QuitDialog, UiFx tooltip)
## - Platform.force_phone() settings rows & default_quality


class PauseSpyScreen:
	extends ScreenBase
	var pause_count: int = 0
	var resume_count: int = 0

	func on_app_paused() -> void:
		pause_count += 1

	func on_app_resumed() -> void:
		resume_count += 1


func _ready() -> void:
	var main = await spawn_main()
	await _test_back_chain(main, "back_pressed")
	await _test_back_chain(main, "esc_key")
	await _test_back_chain(main, "go_back_notification")
	await _test_back_chain(main, "joypad_b")
	await _to_pointer_mode()
	await _test_same_frame_double_back(main)
	await _test_quit_confirm(main)
	await _test_pause_resume_and_close(main)
	await _test_battery_saver(main)
	await _test_safe_area_and_phone_rows(main)

	Platform.clear_force()
	UiWindow.clear_override()
	main.queue_free()
	await wait(1.0)
	var orphans: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans > 0:
		Node.print_orphan_nodes()
	check(orphans == 0, "no orphan nodes after smoke_10_mobile (%d)" % orphans)
	finish()


func _send_back(main, mode: String) -> void:
	match mode:
		"back_pressed":
			main.back_pressed()
		"esc_key":
			var ev := InputEventKey.new()
			ev.keycode = KEY_ESCAPE
			ev.physical_keycode = KEY_ESCAPE
			ev.pressed = true
			Input.parse_input_event(ev)
		"go_back_notification":
			get_tree().root.propagate_notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		"joypad_b":
			for down: bool in [true, false]:
				var jb := InputEventJoypadButton.new()
				jb.device = 0
				jb.button_index = JOY_BUTTON_B
				jb.pressed = down
				Input.parse_input_event(jb)


## Any mouse event leaves the controller mode (GamepadNav releases the focus ring).
func _to_pointer_mode() -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = Vector2(4.0, 4.0)
	Input.parse_input_event(ev)
	await frames(2)


func _test_back_chain(main, mode: String) -> void:
	main._show_tab_internal("valley", false, false)
	main._tab_history.clear()
	await frames(2)
	main._show_tab("summon")
	await wait(0.25)
	main._show_tab("campaign")
	await wait(0.25)
	main.open_settings()
	await frames(2)
	UiFx.show_tooltip(main.top_bar.custard_chip)
	await frames(2)

	check(UiFx.is_tooltip_visible(), "%s: tooltip open" % mode)
	check(main.settings_panel.visible, "%s: settings open" % mode)
	check(main.current_tab == "campaign", "%s: on arena prep" % mode)

	_send_back(main, mode)
	await frames(2)
	check(not UiFx.is_tooltip_visible(), "%s: back #1 hides tooltip" % mode)
	check(main.settings_panel.visible, "%s: settings still open after tooltip hide" % mode)

	_send_back(main, mode)
	await frames(2)
	check(not main.settings_panel.visible, "%s: back #2 closes settings" % mode)
	check(main.current_tab == "campaign", "%s: still on arena after closing settings" % mode)

	_send_back(main, mode)
	await wait(0.25)
	check(main.current_tab == "summon", "%s: back #3 Arena(prep) -> Lab" % mode)

	_send_back(main, mode)
	await wait(0.25)
	check(main.current_tab == "valley", "%s: back #4 Lab -> Valley" % mode)
	check(not main.quit_dialog.visible, "%s: quit dialog not open yet" % mode)

	_send_back(main, mode)
	await frames(2)
	check(main.quit_dialog.visible, "%s: back #5 in the Valley opens quit dialog" % mode)
	if mode == "joypad_b":
		check(
			main.quit_dialog.get_stay_button().has_focus(),
			"%s: «Остаться» has default focus" % mode
		)
	else:
		# Stage 6А: touch and mouse never show a focus ring, so the dialog opens unfocused;
		# «Выйти» must never hold the focus (a stray Enter cannot quit).
		check(
			not main.quit_dialog.get_quit_button().has_focus(),
			"%s: «Выйти» has no focus" % mode
		)

	_send_back(main, mode)
	await frames(2)
	check(not main.quit_dialog.visible, "%s: back #6 closes quit dialog" % mode)
	check(main.current_tab == "valley", "%s: game still running in the Valley" % mode)


func _test_same_frame_double_back(main) -> void:
	main._show_tab_internal("valley", false, false)
	main._tab_history.clear()
	await frames(2)
	main._show_tab("summon")
	await wait(0.25)
	main.open_settings()
	await frames(2)

	main.back_pressed()
	main.back_pressed()
	await frames(2)
	check(not main.settings_panel.visible, "double-back in one frame closes settings")
	check(main.current_tab == "summon", "double-back in one frame does NOT also leave Lab")

	main._show_tab_internal("valley", false, false)
	await frames(2)


func _test_quit_confirm(main) -> void:
	var quit_calls: Array[int] = [0]
	main.quit_handler = func() -> void: quit_calls[0] += 1

	var old_custard: int = GameData.custard
	GameData.custard = old_custard + 7
	main.open_quit_dialog()
	await frames(2)
	check(main.quit_dialog.visible, "quit dialog opened for confirm test")

	main.quit_dialog.get_quit_button().pressed.emit()
	await frames(2)
	check(not main.quit_dialog.visible, "quit dialog closed after «Выйти»")
	check(quit_calls[0] == 1, "«Выйти» calls quit_handler once (got %d)" % quit_calls[0])
	var saved: Dictionary = read_save()
	check(
		int(saved.get("custard", -1)) == old_custard + 7,
		"«Выйти» saves GameData before quitting"
	)
	check(
		FileAccess.file_exists(Settings.settings_path),
		"«Выйти» writes Settings file before quitting"
	)

	GameData.custard = old_custard
	GameData.save_game()
	main.quit_handler = Callable()


func _test_pause_resume_and_close(main) -> void:
	var spy := PauseSpyScreen.new()
	spy.name = "PauseSpy"
	spy.visible = false
	spy.process_mode = Node.PROCESS_MODE_DISABLED
	main.add_child(spy)
	main._screens["_spy"] = spy

	# Resume without prior pause = harmless
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(2)
	check(spy.resume_count == 0, "resume without prior pause is harmless")

	# Pause: hides tooltip, saves GameData + Settings, notifies every screen
	UiFx.show_tooltip(main.top_bar.custard_chip)
	await frames(2)
	check(UiFx.is_tooltip_visible(), "tooltip visible before APPLICATION_PAUSED")
	var old_custard: int = GameData.custard
	GameData.custard = old_custard + 11
	var save_abs: String = ProjectSettings.globalize_path(GameData.save_path)
	if FileAccess.file_exists(GameData.save_path):
		DirAccess.remove_absolute(save_abs)
	check(not FileAccess.file_exists(GameData.save_path), "save file cleared before pause test")

	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(2)
	check(not UiFx.is_tooltip_visible(), "APPLICATION_PAUSED hides tooltip")
	check(FileAccess.file_exists(GameData.save_path), "APPLICATION_PAUSED writes save file")
	var saved: Dictionary = read_save()
	check(
		int(saved.get("custard", -1)) == old_custard + 11,
		"APPLICATION_PAUSED persists latest GameData"
	)
	check(spy.pause_count == 1, "APPLICATION_PAUSED notifies inactive screens (count=1)")

	# Second pause while already paused = harmless (does not double-pause screens)
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await frames(2)
	check(spy.pause_count == 1, "double APPLICATION_PAUSED does not double-notify screens")

	# Resume notifies screens once
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(2)
	check(spy.resume_count == 1, "APPLICATION_RESUMED notifies screens once")

	# Second resume = harmless
	get_tree().root.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await frames(2)
	check(spy.resume_count == 1, "double APPLICATION_RESUMED does not double-notify screens")

	# WM_CLOSE_REQUEST saves progress
	GameData.custard = old_custard + 13
	main.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await frames(1)
	var saved_close: Dictionary = read_save()
	check(
		int(saved_close.get("custard", -1)) == old_custard + 13,
		"WM_CLOSE_REQUEST saves GameData"
	)

	GameData.custard = old_custard
	GameData.save_game()
	main._screens.erase("_spy")
	spy.queue_free()
	await frames(1)


func _test_battery_saver(_main) -> void:
	var old_bs: bool = Settings.battery_saver
	Settings.set_battery_saver(true)
	check(Settings.target_fps() == 30, "battery_saver=true -> target_fps 30")
	var fresh1: Node = load("res://scripts/settings.gd").new()
	fresh1.settings_path = Settings.settings_path
	fresh1.load_settings()
	check(fresh1.battery_saver and fresh1.target_fps() == 30, "battery_saver=true persisted")
	fresh1.free()

	Settings.set_battery_saver(false)
	check(Settings.target_fps() == 60, "battery_saver=false -> target_fps 60")
	var fresh2: Node = load("res://scripts/settings.gd").new()
	fresh2.settings_path = Settings.settings_path
	fresh2.load_settings()
	check(not fresh2.battery_saver and fresh2.target_fps() == 60, "battery_saver=false persisted")
	fresh2.free()

	Settings.set_battery_saver(old_bs)


func _test_safe_area_and_phone_rows(main) -> void:
	var margins := Vector4i(96, 12, 96, 16)
	UiWindow.set_safe_area_override(margins)
	await frames(3)

	check(
		main._content_pad.mouse_filter == Control.MOUSE_FILTER_PASS
		and main.content_box.mouse_filter == Control.MOUSE_FILTER_PASS,
		"Main ContentPad and ContentStage let touch drags pass to ContentScroll"
	)

	var vp_sz: Vector2 = main.get_viewport_rect().size
	var top_r: Rect2 = main.top_bar.get_global_rect()
	var nav_r: Rect2 = main.nav_bar.get_global_rect()
	check(
		top_r.position.x >= float(margins.x) - 1.0
		and top_r.end.x <= vp_sz.x - float(margins.z) + 1.0
		and top_r.position.y >= float(margins.y) - 1.0,
		"TopBar stays inside safe margins (rect=%s, vp=%s)" % [top_r, vp_sz]
	)
	check(
		nav_r.position.x >= float(margins.x) - 1.0
		and nav_r.end.x <= vp_sz.x - float(margins.z) + 1.0
		and nav_r.end.y <= vp_sz.y - float(margins.w) + 1.0,
		"NavBar stays inside safe margins (rect=%s, vp=%s)" % [nav_r, vp_sz]
	)

	# Phone settings rows (vibration visible, fullscreen hidden) + safe area on SettingsPanel
	Platform.force_phone(true)
	check(Settings.default_quality() == "medium", "phone default_quality is medium")
	main.open_settings()
	await frames(3)
	check(main.settings_panel._vibration_row.visible, "phone shows vibration setting row")
	check(not main.settings_panel._fullscreen_row.visible, "phone hides fullscreen setting row")
	var set_card_r: Rect2 = main.settings_panel._card.get_global_rect()
	check(
		set_card_r.position.x >= float(margins.x) - 1.0
		and set_card_r.end.x <= vp_sz.x - float(margins.z) + 1.0,
		"SettingsPanel card stays inside safe margins (rect=%s)" % set_card_r
	)
	main.settings_panel.close_panel()

	Platform.force_phone(false)
	check(Settings.default_quality() == "high", "PC default_quality is high")
	main.open_settings()
	await frames(2)
	# Stage 6А: the vibration toggle also drives the gamepad rumble, so the PC shows it too.
	check(main.settings_panel._vibration_row.visible, "PC shows vibration setting row")
	check(main.settings_panel._fullscreen_row.visible, "PC shows fullscreen setting row")
	main.settings_panel.close_panel()
	Platform.clear_force()

	# QuitDialog card stays inside safe margins
	main.open_quit_dialog()
	await frames(3)
	var quit_card_r: Rect2 = main.quit_dialog.get_card().get_global_rect()
	check(
		quit_card_r.position.x >= float(margins.x) - 1.0
		and quit_card_r.end.x <= vp_sz.x - float(margins.z) + 1.0,
		"QuitDialog card stays inside safe margins (rect=%s)" % quit_card_r
	)
	main.quit_dialog.close_dialog()

	# UiFx tooltip stays inside safe margins
	UiFx.show_tooltip(main.top_bar.custard_chip)
	await frames(3)
	var tip_r: Rect2 = UiFx._tip_panel.get_global_rect()
	check(
		tip_r.position.x >= float(margins.x) - 1.0
		and tip_r.end.x <= vp_sz.x - float(margins.z) + 1.0
		and tip_r.position.y >= float(margins.y) - 1.0
		and tip_r.end.y <= vp_sz.y - float(margins.w) + 1.0,
		"UiFx tooltip stays inside safe margins (rect=%s)" % tip_r
	)
	UiFx.hide_tooltip()
	UiWindow.clear_safe_area_override()
	await frames(2)
