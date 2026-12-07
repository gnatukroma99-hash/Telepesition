extends "res://tests/test_case.gd"

const MAIN: PackedScene = preload("res://scenes/Main.tscn")

var _graphics: bool


func test_child_is_quiet_and_explicit_autostart() -> void:
	var main: Control = await _main()
	ok(not is_instance_valid(main.splash), "a child Main never autostarts splash")
	ok(not is_instance_valid(main.coach), "a child Main never autostarts coach")
	GameData.reset_progress()
	await _wait(0.1)
	ok(not is_instance_valid(main.coach), "reset on quiet child Main stays quiet")
	_drop(main)
	main = await _main(0)
	ok(not is_instance_valid(main.splash), "explicit zero disables intro")
	_drop(main)
	main = await _main(1)
	ok(is_instance_valid(main.splash), "explicit one starts splash")
	ok(not is_instance_valid(main.coach), "coach waits for splash exit")
	_drop(main)


func test_splash_letters_season_hint_and_guard() -> void:
	Season.month_override = 12
	var main: Control = await _main()
	main.show_splash()
	var splash: SplashScreen = main.splash
	eq(splash.letters.size(), SplashScreen.TITLE.length(), "every title letter is animated")
	var text: String = ""
	for letter: Label in splash.letters:
		text += letter.text
	eq(text, "Телепузтопия", "title spelling")
	eq(splash.season_label.text, "Зимние чудеса", "December line")
	eq(splash.hint.text, "Нажми любую клавишу", "desktop hint")
	eq(splash.sky.material.get_shader_parameter("night_mode"), 1.0, "splash is always night")
	eq(splash.sky.material.get_shader_parameter("snow"), 1.0, "December snow")
	splash.dismiss()
	ok(not splash.closing, "first quarter-second ignores dismissal")
	await _wait(1.45)
	ok(splash.landed and splash.hint.modulate.a > 0.0, "landed title reveals hint")
	for letter: Label in splash.letters:
		near(letter.position.y, 0.0, 0.01, "all letters landed")
	main.back_pressed()
	ok(splash.closing, "Android back dismisses splash")
	await _wait(0.45)
	ok(not is_instance_valid(splash), "splash is freed after exit")
	ok(main.get_node_or_null("SplashLayer") == null, "splash canvas freed too")
	ok(is_instance_valid(main.coach), "new game starts coach after exit")
	_drop(main)


func test_splash_every_input_and_old_save() -> void:
	GameData.skip_tutorial()
	GameData.life_state.last_seen = 0
	var main: Control = await _main()
	for kind: String in ["key", "mouse", "touch", "joy", "escape"]:
		main.show_splash()
		await _wait(0.28)
		var splash: SplashScreen = main.splash
		var event: InputEvent = _event(kind)
		_send(event)
		ok(splash.closing, kind + " dismisses")
		var release: InputEvent = event.duplicate()
		release.pressed = false
		_send(release)
		await _wait(0.42)
		ok(not is_instance_valid(main.splash), kind + " frees splash")
		ok(not is_instance_valid(main.coach), "old completed save gets no coach")
		eq(main.current_tab, "home", "dismissal cannot activate underlying navigation")
		ok(not main.quit_dialog.visible, "Esc does not open quit behind splash")
	Platform.force_phone(true)
	main.show_splash()
	eq(main.splash.hint.text, "Коснись экрана", "phone hint")
	Platform.clear_force()
	_drop(main)


func test_splash_modal_gifts_and_toast_pause() -> void:
	var main: Control = await _main()
	main.show_splash()
	eq(main.gamepad_nav.modal(), main.splash, "splash participates in modal ordering")
	main.achievement_toast.enqueue("first_win")
	await _wait(0.05)
	ok(main.achievement_toast._paused, "toast is paused behind splash")
	GameData.life_state.pending_custard = 25
	main._show_offline_reward()
	ok(not main.offline_dialog.visible, "offline reward waits")
	main._daily_pending = true
	main._show_daily_gift()
	ok(not main.daily_gift_dialog.visible, "daily gift waits")
	await _wait(0.28)
	main.splash.dismiss()
	await _wait(0.45)
	ok(main.offline_dialog.visible, "offline reward opens after exit")
	ok(not main.achievement_toast._paused, "toast resumes after exit")
	ok(not main.coach.is_showing(), "coach waits for reward modal")
	main.offline_dialog.hide()
	GameData.life_state.pending_custard = 0
	main._daily_pending = false
	await _wait(0.3)
	ok(main.coach.is_showing(), "coach returns after modal closes")
	eq(main.gamepad_nav.modal(), null, "coach never counts as modal")
	_drop(main)


func test_pause_resume_does_not_repeat_splash() -> void:
	var main: Control = await _main(1)
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	var age: float = main.splash._age
	await _wait(0.3)
	near(main.splash._age, age, 0.001, "splash animation guard pauses with application")
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	ok(main.achievement_toast._paused, "resume keeps toast paused under splash")
	await _wait(0.3)
	main.splash.dismiss()
	await _wait(0.45)
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	ok(not main.coach.is_showing(), "app pause hides coach")
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	await _wait(0.25)
	ok(not is_instance_valid(main.splash), "resume never repeats splash")
	ok(main.coach.is_showing(), "coach resumes")
	_drop(main)


func test_coach_routes_team_completion_skip_and_persistence() -> void:
	var main: Control = await _main()
	main.start_coach()
	await _wait(0.25)
	var coach: CoachOverlay = main.coach
	eq(coach.target, CoachTarget.find(get_tree(), "team"), "first step points at team")
	coach.next_button.pressed.emit()
	await _wait(0.25)
	eq(GameData.tutorial_step, 1, "Next completes team")
	eq(coach.target_id, "tab_arena", "other tab routes to navigation")
	main.request_tab("arena")
	await _wait(0.3)
	eq(coach.target, CoachTarget.find(get_tree(), "fight"), "correct tab routes to fight")
	coach.skip_button.pressed.emit()
	await _wait(0.2)
	eq(GameData.tutorial_step, TutorialSteps.DONE, "skip completes tutorial")
	ok(not coach.is_showing(), "skip hides overlay")
	GameData.load_game()
	eq(GameData.tutorial_step, TutorialSteps.DONE, "skipped progress reloads")
	GameData.restart_tutorial()
	main.request_tab("home")
	await _wait(0.3)
	GameData.team_move(int(GameData.team[0]), 1)
	await _wait(0.25)
	eq(GameData.tutorial_step, 1, "real team change completes first step")
	GameData.load_game()
	eq(GameData.tutorial_step, 1, "intermediate step reloads")
	_drop(main)


func test_real_battle_only_and_result_suppression() -> void:
	var main: Control = await _main()
	GameData.set_tutorial_step(1)
	main.start_coach()
	main._start_practice("0_8_4")
	await _wait(0.3)
	eq(GameData.tutorial_step, 1, "practice does not complete battle step")
	ok(not main.coach.is_showing(), "practice hides coach")
	main._clear_content()
	main._start_trial(0)
	await _wait(0.3)
	eq(GameData.tutorial_step, 2, "real trial starts next step")
	ok(not main.coach.is_showing(), "real battle hides coach")
	main._clear_content()
	var arena: ScreenBase = main.get_screen("arena")
	arena.show_result_preview(true, {}, false)
	await _wait(0.3)
	ok(not main.coach.is_showing(), "result alone hides coach")
	arena.show_prep()
	await _wait(0.3)
	ok(main.coach.is_showing(), "close result restores guidance")
	_drop(main)


func test_breeding_reveal_then_legend_goal() -> void:
	var main: Control = await _main()
	GameData.set_tutorial_step(2)
	main.start_coach()
	main.request_tab("lab")
	await _wait(0.3)
	var lab: ScreenBase = main.get_screen("lab")
	lab._breed_btn.pressed.emit()
	await _wait(0.3)
	eq(GameData.tutorial_step, 3, "breeding advances the saved step")
	var reveal: RevealOverlay = lab.get_reveal_overlay()
	ok(reveal.visible and not main.coach.is_showing(), "reveal plays before next coach")
	reveal.skip_to_result()
	reveal.close()
	await _wait(0.3)
	eq(main.coach.target_id, "tab_supremes", "goal routes to legends tab")
	main.request_tab("supremes")
	await _wait(0.3)
	ok(main.coach.target is LegendCard, "goal points at first card, not entire grid")
	var legends: ScreenBase = main.get_screen("supremes")
	legends.open_detail("0_8_4")
	await _wait(0.3)
	eq(GameData.tutorial_step, TutorialSteps.DONE, "opening recipe completes goal")
	legends.close_detail()
	GameData.set_tutorial_step(3)
	await _wait(0.25)
	main.coach.next_button.pressed.emit()
	eq(GameData.tutorial_step, TutorialSteps.DONE, "Understood also completes goal")
	_drop(main)


func test_settings_restart_reset_and_modal_suppression() -> void:
	GameData.skip_tutorial()
	GameData.life_state.last_seen = 0
	var main: Control = await _main()
	main.open_settings()
	main.settings_panel.tutorial_button.pressed.emit()
	await _wait(0.3)
	ok(not main.settings_panel.visible, "restart closes settings")
	eq(GameData.tutorial_step, 0, "restart begins at step one")
	ok(main.coach.is_showing(), "settings can start a coach in child Main")
	main.open_settings()
	await _wait(0.2)
	ok(not main.coach.is_showing(), "settings hides coach")
	main.settings_panel.close_panel()
	GameData.skip_tutorial()
	GameData.reset_progress()
	await _wait(0.3)
	eq(GameData.tutorial_step, 0, "reset does not mistake fresh team for a team change")
	ok(main.coach.is_showing(), "reset starts tutorial")
	_drop(main)


func test_coach_gamepad_target_and_bubble_navigation() -> void:
	var main: Control = await _main()
	GameData.set_tutorial_step(1)
	main.request_tab("arena")
	main.start_coach()
	await _wait(0.3)
	_joy(JOY_BUTTON_DPAD_LEFT)
	await _wait(0.1)
	var coach: CoachOverlay = main.coach
	eq(get_viewport().gui_get_focus_owner(), coach.target, "gamepad first focuses target")
	_joy(JOY_BUTTON_DPAD_UP)
	await _wait(0.1)
	eq(get_viewport().gui_get_focus_owner(), coach.skip_button, "D-pad reaches bubble button")
	_joy(JOY_BUTTON_DPAD_DOWN)
	await _wait(0.1)
	eq(get_viewport().gui_get_focus_owner(), coach.target, "D-pad returns to target")
	_joy(JOY_BUTTON_DPAD_UP)
	await _wait(0.1)
	_joy(JOY_BUTTON_A)
	await _wait(0.2)
	eq(GameData.tutorial_step, TutorialSteps.DONE, "gamepad activates skip")
	GameData.restart_tutorial()
	main.request_tab("home")
	await _wait(0.3)
	eq(get_viewport().gui_get_focus_owner(), coach.next_button, "nonbutton team focuses Next")
	_joy(JOY_BUTTON_DPAD_DOWN)
	await _wait(0.1)
	eq(get_viewport().gui_get_focus_owner(), coach.skip_button, "both bubble actions reachable")
	_drop(main)


func test_coach_missing_target_and_safe_layout() -> void:
	var main: Control = await _main()
	main.start_coach()
	await _wait(0.3)
	var team: Control = main.coach.target
	team.hide()
	await _wait(0.3)
	ok(not main.coach.is_showing(), "missing target hides guidance")
	team.show()
	await _wait(0.3)
	ok(main.coach.is_showing(), "visible target returns")
	for compact: bool in [false, true]:
		UiWindow.set_override(compact, 1.0)
		for step: int in TutorialSteps.count():
			GameData.set_tutorial_step(step)
			main._show_tab(str(TutorialSteps.step(step)["tab"]))
			await _wait(0.3)
			var coach: CoachOverlay = main.coach
			ok(coach.is_showing(), "coach step %d is visible" % step)
			ok(not coach.bubble.get_global_rect().intersects(coach.hole_rect),
				"bubble leaves target uncovered %d compact %s" % [step, compact])
			ok(coach._safe_rect().encloses(coach.bubble.get_global_rect()),
				"bubble inside safe area %d compact %s" % [step, compact])
			ok(get_viewport().get_visible_rect().encloses(coach.finger.get_global_rect()),
				"finger inside viewport %d compact %s" % [step, compact])
			ok(coach.skip_button.size.y >= (56.0 if compact else 48.0), "touch height")
	UiWindow.clear_override()
	_drop(main)


func _main(autostart: int = -1) -> Control:
	await get_tree().process_frame
	_graphics = Settings.graphics_3d
	Settings.graphics_3d = false
	var main: Control = MAIN.instantiate()
	main.intro_autostart = autostart
	add_child(main)
	await _wait(0.05)
	return main


func _drop(main: Control) -> void:
	main.queue_free()
	Settings.graphics_3d = _graphics


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _event(kind: String) -> InputEvent:
	var event: InputEvent
	match kind:
		"mouse":
			var mouse: InputEventMouseButton = InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.pressed = true
			event = mouse
		"touch":
			var touch: InputEventScreenTouch = InputEventScreenTouch.new()
			touch.pressed = true
			event = touch
		"joy":
			var joy: InputEventJoypadButton = InputEventJoypadButton.new()
			joy.button_index = JOY_BUTTON_RIGHT_SHOULDER
			joy.pressed = true
			event = joy
		_:
			var key: InputEventKey = InputEventKey.new()
			key.keycode = KEY_ESCAPE if kind == "escape" else KEY_SPACE
			key.pressed = true
			event = key
	return event


func _joy(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		_send(event)


func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()
