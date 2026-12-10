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
		eq(main.current_tab, "valley", "dismissal cannot activate underlying navigation")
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
	main._chest_pending = true
	main._show_return_rewards()
	ok(not main.chest_dialog.visible, "the return chest waits")
	main._daily_pending = true
	main._show_daily_gift()
	ok(not main.daily_gift_dialog.visible, "daily gift waits")
	await _wait(0.28)
	main.splash.dismiss()
	await _wait(0.45)
	ok(main.chest_dialog.visible, "the return chest opens after exit")
	ok(not main.achievement_toast._paused, "toast resumes after exit")
	ok(not main.coach.is_showing(), "coach waits for reward modal")
	main.chest_dialog.hide()
	main._chest_pending = false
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


func test_coach_routes_skip_and_persistence() -> void:
	var main: Control = await _main()
	main.start_coach()
	await _wait(0.25)
	var coach: CoachOverlay = main.coach
	eq(GameData.tutorial_step, 0, "a new game starts at the battle step")
	eq(coach.target_id, "tab_campaign", "home routes to the Поход tab")
	main.request_tab("campaign")
	await _wait(0.3)
	ok(coach.target != null and coach.target == _target("fight"), "the Поход tab routes to «В бой»")
	coach.skip_button.pressed.emit()
	await _wait(0.2)
	eq(GameData.tutorial_step, TutorialSteps.DONE, "skip completes tutorial")
	ok(not coach.is_showing(), "skip hides overlay")
	GameData.load_game()
	eq(GameData.tutorial_step, TutorialSteps.DONE, "skipped progress reloads")
	GameData.restart_tutorial()
	eq(GameData.tutorial_step, 0, "restart begins at the first step")
	GameData.set_tutorial_step(2)
	GameData.load_game()
	eq(GameData.tutorial_step, 2, "intermediate step reloads")
	_drop(main)


func test_real_battle_only_and_map_guidance() -> void:
	var main: Control = await _main()
	main.start_coach()
	main._start_practice("0_8_4")
	await _wait(0.3)
	eq(GameData.tutorial_step, 0, "practice does not complete the battle step")
	ok(not main.coach.is_showing(), "practice hides coach")
	main._clear_content()
	main.request_tab("campaign")
	main.get_screen("campaign").show_prep()
	await _wait(0.3)
	ok(_press("fight"), "«В бой» is tagged")
	await _wait(0.4)
	eq(GameData.tutorial_step, 1, "a real Поход battle starts the chest step")
	ok(not main.coach.is_showing(), "a real battle hides coach")
	main._clear_content()
	main.get_screen("campaign").show_prep()
	await _wait(0.3)
	ok(main.coach.is_showing(), "the map restores guidance")
	ok(main.coach.target != null and main.coach.target == _target("chest"), "chest step target")
	_drop(main)


func test_chest_summon_level_goal() -> void:
	var main: Control = await _main()
	GameData.set_tutorial_step(1)
	main.start_coach()
	main.request_tab("campaign")
	await _wait(0.3)
	GameData.claim_chest()
	await _wait(0.3)
	eq(GameData.tutorial_step, 2, "claiming the chest completes the chest step")
	eq(main.coach.target_id, "tab_summon", "the summon step routes to the summon tab")
	main.request_tab("summon")
	await _wait(0.3)
	ok(main.coach.target != null and main.coach.target == _target("summon"), "x10 target")
	ok(_press("summon"), "the x10 summon is tagged")
	await _wait(0.4)
	eq(GameData.tutorial_step, 3, "a summon completes the summon step")
	ok(not main.coach.is_showing(), "the results play before the next coach")
	await _close_modals(main)
	main.request_tab("home")
	await _wait(0.3)
	ok(main.coach.target != null and main.coach.target == _target("level_up"), "level target")
	ok(_press("level_up"), "«Улучшить» is tagged")
	await _wait(0.3)
	eq(GameData.tutorial_step, 4, "a level up completes the level step")
	main.request_tab("supremes")
	await _wait(0.3)
	ok(main.coach.target is LegendCard, "goal points at the first card, not the whole grid")
	var legends: ScreenBase = main.get_screen("supremes")
	legends.open_detail("0_8_4")
	await _wait(0.3)
	eq(GameData.tutorial_step, TutorialSteps.DONE, "opening a legend completes the goal")
	legends.close_detail()
	GameData.set_tutorial_step(4)
	await _wait(0.25)
	main.coach.next_button.pressed.emit()
	eq(GameData.tutorial_step, TutorialSteps.DONE, "«Понятно» also completes the goal")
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
	eq(GameData.tutorial_step, 0, "reset starts the tutorial from the first step")
	ok(main.coach.is_showing(), "reset starts tutorial")
	_drop(main)


func test_coach_gamepad_target_and_bubble_navigation() -> void:
	var main: Control = await _main()
	main.request_tab("campaign")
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
	_drop(main)


func test_coach_missing_target_and_safe_layout() -> void:
	var main: Control = await _main()
	main.start_coach()
	await _wait(0.3)
	var first: Control = main.coach.target
	first.hide()
	await _wait(0.3)
	ok(not main.coach.is_showing(), "missing target hides guidance")
	first.show()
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


func _target(id: String) -> Control:
	return CoachTarget.find(get_tree(), id)


func _press(id: String) -> bool:
	var c: Control = _target(id)
	if not (c is BaseButton) or (c as BaseButton).disabled:
		return false
	(c as BaseButton).pressed.emit()
	return true


## Closes the reveal / results overlays like the Android back button would.
func _close_modals(main: Control) -> void:
	for _i in 4:
		if main.gamepad_nav.modal() == null:
			return
		main.back_pressed()
		await _wait(0.25)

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
