extends "res://tests/test_case.gd"

const MAIN: PackedScene = preload("res://scenes/Main.tscn")


func test_actions_and_trigger_repeat() -> void:
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	GamepadNav.register_actions()
	for action in GamepadNav.BUTTON_ACTIONS:
		var count: int = 0
		for event in InputMap.action_get_events(action):
			if event is InputEventJoypadButton:
				count += 1
				eq(event.button_index, GamepadNav.BUTTON_ACTIONS[action], str(action))
				eq(event.device, -1, "all controller devices are mapped")
		eq(count, 1, "%s registered exactly once" % action)
	main._show_tab("home")
	await _frames()
	var start_idx: int = main.hero_idx
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.70)
	await _frames()
	var next_idx: int = main.hero_idx
	ok(start_idx != next_idx, "RT browses right")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.82)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.92)
	await _frames()
	eq(main.hero_idx, next_idx, "a held RT does not browse repeatedly")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.82)
	await _frames()
	eq(main.hero_idx, start_idx, "LT browses left")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	main.free()


func test_tabs_and_pointer_focus() -> void:
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	ok(_owner() == null, "initial pointer UI is unfocused")
	_press(JOY_BUTTON_RIGHT_SHOULDER)
	for pair: Array in [["home", JOY_BUTTON_RIGHT_SHOULDER], ["campaign", JOY_BUTTON_RIGHT_SHOULDER],
		["summon", JOY_BUTTON_RIGHT_SHOULDER], ["goals", JOY_BUTTON_RIGHT_SHOULDER],
		["valley", JOY_BUTTON_LEFT_SHOULDER]]:
		await _frames()
		eq(main.current_tab, pair[0], "bumper selects adjacent tab")
		_focus_inside(main.get_screen(pair[0]), "tab %s" % pair[0])
		_press(pair[1])
	await _frames()
	eq(main.current_tab, "goals", "LB moves backward and wraps")
	eq(Settings.last_joypad_device, 0, "controller device recorded")
	var before: Control = _owner()
	_press(JOY_BUTTON_DPAD_DOWN)
	await _frames()
	ok(_owner() != null and _owner() != before, "built-in D-pad moves focus")
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(1, 1)
	touch.pressed = true
	_send(touch)
	touch = touch.duplicate()
	touch.pressed = false
	_send(touch)
	await _frames()
	ok(_owner() == null, "touch releases controller focus")
	_key(KEY_TAB)
	await _frames()
	ok(_owner() != null, "keyboard Tab restores focus")
	var pointer := InputEventMouseMotion.new()
	pointer.position = Vector2(5, 5)
	pointer.relative = Vector2(4, 4)
	_send(pointer)
	await _frames()
	ok(_owner() == null, "mouse motion releases controller focus")
	eq(Settings.last_joypad_device, -1, "pointer disables desktop rumble")
	main.free()


func test_shell_and_home_modals() -> void:
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	_press(JOY_BUTTON_START)
	await _frames()
	_focus_inside(main.settings_panel, "Start opens settings")
	main.settings_panel.open_reset_confirm()
	await _frames()
	var confirm: Control = main.settings_panel.find_child("ResetConfirmOverlay", true, false)
	_focus_inside(confirm, "nested reset confirmation")
	await _back()
	ok(main.settings_panel.visible and not confirm.visible, "B closes only the nested layer")
	_focus_inside(main.settings_panel, "settings refocused")
	_press(JOY_BUTTON_START)
	await _frames()
	ok(not main.settings_panel.visible, "Start closes settings")
	await _back()
	_focus_inside(main.quit_dialog, "quit dialog")
	await _back()
	ok(not main.quit_dialog.visible, "B closes quit dialog")
	main._show_tab("home")
	await _frames()
	var home: ScreenBase = main.get_screen("home")
	var pet: Dictionary = GameData.roster[0]
	home.call("open_rename_dialog", int(pet["uid"]))
	await _frames()
	_focus_inside(home.get_node("ModalLayer/RenameDialog"), "rename dialog")
	await _back()
	home.call("open_mutate_dialog", int(pet["uid"]))
	await _frames()
	_focus_inside(home.get_node("ModalLayer/MutateDialog"), "mutate dialog")
	await _back()
	var extra: Dictionary = founder(0)
	GameData.roster.append(extra)
	home.call("open_release_dialog", extra)
	await _frames()
	var release: ConfirmationDialog = home.get_node("ReleaseDialog")
	eq(release.gui_get_focus_owner(), release.get_cancel_button(), "safe release default")
	await _back()
	ok(not release.visible and main.current_tab == "home", "B only closes the native release window")
	_focus_inside(home, "home refocused")
	main.free()


func test_pointer_click_survives_focus_release() -> void:
	var main = MAIN.instantiate()
	var original: bool = Settings.vibration
	add_child(main)
	await _frames()
	_press(JOY_BUTTON_START)
	await _frames()
	var toggle: CheckButton = main.settings_panel._vibration_chk
	var point: Vector2 = get_viewport().get_screen_transform() * toggle.get_global_rect().get_center()
	_mouse(point, true)
	await _frames()
	ok(toggle.get_theme_stylebox(&"focus") is StyleBoxEmpty, "held click has no visible ring")
	_mouse(point, false)
	await _frames()
	ok(_owner() == null, "focus is released after the click completes")
	eq(Settings.vibration, not original, "releasing mouse activates the toggle")
	Settings.set_vibration(original)
	main.free()


func test_lab_legends_and_result_modals() -> void:
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	_press(JOY_BUTTON_LEFT_SHOULDER)
	await _frames()
	_press(JOY_BUTTON_LEFT_SHOULDER)
	await _frames()
	eq(main.current_tab, "summon", "LB twice: Долина -> Задания -> Призыв")
	var lab: ScreenBase = main.get_screen("summon")
	var rates: SummonRatesDialog = lab.call("get_rates_dialog")
	rates.open_rates("normal")
	await _frames()
	_focus_inside(rates, "summon rates dialog")
	_press(JOY_BUTTON_START)
	await _frames()
	_focus_inside(main.settings_panel, "settings above the rates dialog")
	await _back()
	_focus_inside(rates, "rates dialog after settings closes")
	await _back()
	_focus_inside(lab, "summon screen refocused")
	var results: SummonResults = lab.call("get_results_overlay")
	var pets: Array[Dictionary] = GameData.summon("normal", 10)
	results.show_results(pets, "normal", true)
	await _frames()
	_focus_inside(results, "x10 results take the focus")
	await _back()
	ok(not results.is_open(), "B closes the x10 results")
	_focus_inside(lab, "summon screen refocused after the results")
	lab.call("show_reveal", GameData.roster[0], false)
	await _frames()
	var reveal: RevealOverlay = lab.call("get_reveal_overlay")
	eq(main.gamepad_nav.modal(), reveal, "reveal is the topmost layer")
	_focus_inside(reveal, "reveal animation offers a focused skip button")
	_press(JOY_BUTTON_A)
	await _frames()
	eq(reveal.get_phase(), RevealOverlay.Phase.FINAL, "A skips reveal animation")
	_focus_inside(reveal, "A skips to the reveal result and focuses an action")
	await _back()
	ok(not reveal.visible, "B closes reveal result")
	main._show_tab("supremes")
	var legends: ScreenBase = main.get_screen("supremes")
	legends.call("open_detail", "0_8_4")
	await _frames()
	_focus_inside(main.gamepad_nav.modal(), "legend detail")
	await _back()
	_focus_inside(legends, "legends refocused")
	main._show_tab("campaign")
	var screen: ScreenBase = main.get_screen("campaign")
	var result: BattleResult = screen.call("show_result_preview", true, {}, true)
	await _frames()
	_focus_inside(result, "battle result")
	await _back()
	_focus_inside(screen, "arena prep refocused")
	main.free()


func test_battle_shortcuts_and_turn_focus() -> void:
	var main = MAIN.instantiate()
	add_child(main)
	await _frames()
	_press(JOY_BUTTON_DPAD_DOWN)
	var graphics: bool = Settings.graphics_3d
	Settings.graphics_3d = false
	main._start_practice("0_8_4")
	await _frames()
	var arena: BattleArena = main.arena
	_focus_inside(arena.moves_box, "first turn starts focused on a skill")
	var player: Dictionary = arena.pl_team[arena.pi]
	ok(BattleRules.ult_ready(player), "fixture starts with a charged ult")
	_press(JOY_BUTTON_START)
	await _frames()
	_press(JOY_BUTTON_Y)
	await _frames()
	ok(BattleRules.ult_ready(player), "settings shields battle from Y")
	_press(JOY_BUTTON_START)
	await _frames()
	_press(JOY_BUTTON_Y)
	await _frames()
	ok(arena.busy, "Y starts ult action")
	var in_cutscene: bool = arena._in_cutscene
	_press(JOY_BUTTON_X)
	ok(arena._cutscene_skipped or arena._fast_forward or (in_cutscene and not arena._in_cutscene),
		"X skips cutscene or fast-forwards")
	# The ult turn takes ~6 s here; a loaded machine can need longer (the wait ends with the turn).
	var t0: int = Time.get_ticks_msec()
	while arena.busy and Time.get_ticks_msec() < t0 + 20000:
		await get_tree().process_frame
	await _frames()
	if not arena.over:
		var owner: Control = _owner()
		var why: String = "busy %s after %d ms, focus %s" % [
			arena.busy, Time.get_ticks_msec() - t0, "none" if owner == null else str(owner.get_path())
		]
		_focus_inside(arena.moves_box, "next turn refocuses a skill (%s)" % why)
	main.free()
	Settings.graphics_3d = graphics


func test_vibration_decision() -> void:
	var original: bool = Settings.vibration
	Settings.vibration = true
	Settings.last_joypad_device = -1
	eq(Settings.vibration_pulse(20, true, []), {"kind": "handheld"}, "mobile uses handheld")
	eq(Settings.vibration_pulse(20, false, [0]), {}, "pointer suppresses rumble")
	Settings.last_joypad_device = 0
	eq(Settings.vibration_pulse(20, false, [1]), {}, "last device must still be connected")
	var light: Dictionary = Settings.vibration_pulse(20, false, [0])
	var heavy: Dictionary = Settings.vibration_pulse(40, false, [0])
	eq(light["device"], 0, "pulses use the active device")
	near(light["seconds"], 0.020, 0.001, "20 ms light pulse")
	near(heavy["seconds"], 0.040, 0.001, "40 ms stronger pulse")
	ok(light["strong"] < heavy["strong"] and light["weak"] < heavy["weak"], "stronger crit pulse")
	Settings.vibration = false
	eq(Settings.vibration_pulse(40, true, [0]), {}, "toggle stops handheld")
	eq(Settings.vibration_pulse(40, false, [0]), {}, "toggle stops gamepad rumble")
	Settings.vibration = original
	Settings.last_joypad_device = -1


func _owner() -> Control:
	return get_viewport().gui_get_focus_owner()


func _focus_inside(layer: Node, label: String) -> void:
	var control: Control = _owner()
	ok(layer != null and control != null and layer.is_ancestor_of(control), "%s has focus" % label)


func _frames() -> void:
	for i in range(3):
		await get_tree().process_frame


func _back() -> void:
	_press(JOY_BUTTON_B)
	await _frames()


func _press(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		_send(event)


func _axis(axis: JoyAxis, strength: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = strength
	_send(event)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		_send(event)


func _mouse(point: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
