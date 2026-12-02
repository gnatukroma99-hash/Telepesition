extends "res://tests/test_case.gd"
## Stage 7 shell unit tests: QuitDialog, iOS exit policy, UiWindow safe-area override.

const MAIN_SCRIPT: GDScript = preload("res://scripts/main.gd")
const QUIT_SCENE: PackedScene = preload("res://ui/quit_dialog.tscn")


func test_can_quit_app_policy() -> void:
	eq(MAIN_SCRIPT.can_quit_app("Android"), true, "Android allows quit confirmation")
	eq(MAIN_SCRIPT.can_quit_app("Windows"), true, "Windows allows quit confirmation")
	eq(MAIN_SCRIPT.can_quit_app("Linux"), true, "Linux allows quit confirmation")
	eq(MAIN_SCRIPT.can_quit_app("iOS"), false, "iOS/Xogot never opens app exit dialog")


func test_quit_dialog_behavior_and_focus() -> void:
	var dlg: QuitDialog = QUIT_SCENE.instantiate() as QuitDialog
	ok(dlg != null, "quit_dialog.tscn instantiates as QuitDialog")
	add_child(dlg)
	await get_tree().process_frame

	eq(dlg.visible, false, "QuitDialog hidden initially")
	eq(dlg.handle_back(), false, "handle_back returns false when hidden")

	var cancel_hits: Array[int] = [0]
	var quit_hits: Array[int] = [0]
	dlg.canceled.connect(func() -> void: cancel_hits[0] += 1)
	dlg.quit_confirmed.connect(func() -> void: quit_hits[0] += 1)

	dlg.open_dialog()
	await get_tree().process_frame
	eq(dlg.visible, true, "open_dialog shows QuitDialog")
	var stay_btn: Button = dlg.get_stay_button()
	var quit_btn: Button = dlg.get_quit_button()
	eq(stay_btn.text, "Остаться", "stay button wording")
	eq(quit_btn.text, "Выйти", "quit button wording")
	ok(stay_btn.has_focus(), "safe default «Остаться» has focus on open")

	eq(dlg.handle_back(), true, "handle_back consumes back when open")
	eq(dlg.visible, false, "handle_back closes QuitDialog")
	eq(cancel_hits[0], 1, "handle_back emits canceled")
	eq(quit_hits[0], 0, "handle_back does not emit quit_confirmed")

	dlg.open_dialog()
	quit_btn.pressed.emit()
	eq(dlg.visible, false, "pressing «Выйти» closes QuitDialog")
	eq(quit_hits[0], 1, "pressing «Выйти» emits quit_confirmed once")

	dlg.set_compact(true)
	ok(
		stay_btn.custom_minimum_size.y >= float(UiTokens.TOUCH_MIN_COMPACT),
		"compact stay button >= 56 px"
	)
	ok(
		quit_btn.custom_minimum_size.y >= float(UiTokens.TOUCH_MIN_COMPACT),
		"compact quit button >= 56 px"
	)
	dlg.set_safe_margins(Vector4i(96, 12, 96, 16))
	var pad: MarginContainer = dlg.get_node("SafePad") as MarginContainer
	eq(pad.get_theme_constant("margin_left"), 96, "QuitDialog applies left safe margin")
	eq(pad.get_theme_constant("margin_right"), 96, "QuitDialog applies right safe margin")
	eq(pad.get_theme_constant("margin_top"), 12, "QuitDialog applies top safe margin")
	eq(pad.get_theme_constant("margin_bottom"), 16, "QuitDialog applies bottom safe margin")

	dlg.queue_free()


func test_ui_window_safe_area_override_signal_only_on_change() -> void:
	var emitted: Array[Vector4i] = []
	var on_change := func(m: Vector4i) -> void: emitted.append(m)
	UiWindow.safe_margins_changed.connect(on_change)

	UiWindow.set_safe_area_override(Vector4i(96, 0, 48, 24))
	eq(UiWindow.safe_margins, Vector4i(96, 0, 48, 24), "override keeps asymmetric margins as given")
	eq(emitted.size(), 1, "safe_margins_changed emitted once on change")

	UiWindow.set_safe_area_override(Vector4i(96, 0, 48, 24))
	eq(emitted.size(), 1, "unchanged margins do not re-emit signal")

	UiWindow.clear_safe_area_override()
	eq(UiWindow.safe_margins, Vector4i.ZERO, "clear_safe_area_override resets margins")
	UiWindow.safe_margins_changed.disconnect(on_change)
