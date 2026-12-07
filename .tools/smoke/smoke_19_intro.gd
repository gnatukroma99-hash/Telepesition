extends "res://__smoke/smoke_base.gd"

const MAIN: PackedScene = preload("res://scenes/Main.tscn")


func _ready() -> void:
	await frames(1)
	await _intro_tests()
	GameData.new_game()
	Settings.set_graphics_3d(false)
	var main: Control = MAIN.instantiate()
	main.intro_autostart = 1
	get_tree().root.add_child(main)
	await wait(0.3)
	check(is_instance_valid(main.splash), "cold launch splash")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	var key_up: InputEventKey = InputEventKey.new()
	key_up.keycode = KEY_SPACE
	key_up.pressed = false
	Input.parse_input_event(key_up)
	Input.flush_buffered_events()
	await wait(0.5)
	check(main.coach.is_showing(), "step 1 after splash")
	main.coach.next_button.pressed.emit()
	main.nav_bar.get_button("arena").pressed.emit()
	await wait(0.3)
	for pet: Dictionary in GameData.team_units():
		pet["lvl"] = 60
	var enemy: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[1])
	enemy["lvl"] = 1
	main.get_screen("arena").prep_enemies = [enemy]
	var fight: Button = CoachTarget.find(get_tree(), "fight") as Button
	fight.pressed.emit()
	Engine.time_scale = 4.0
	var battle: BattleArena = main.arena
	var outcome: Dictionary = await autoplay(battle)
	Engine.time_scale = 1.0
	check(not bool(outcome["timed_out"]), "tutorial battle ends")
	check(GameData.tutorial_step == 2, "real battle advances to breeding")
	main.back_pressed()
	main.nav_bar.get_button("lab").pressed.emit()
	await wait(0.4)
	main.get_screen("lab")._breed_btn.pressed.emit()
	await wait(0.3)
	var reveal: RevealOverlay = main.get_screen("lab").get_reveal_overlay()
	check(reveal.visible and not main.coach.is_showing(), "reveal before goal")
	reveal.skip_to_result()
	reveal.close()
	main.nav_bar.get_button("supremes").pressed.emit()
	await wait(0.4)
	main.coach.next_button.pressed.emit()
	check(GameData.tutorial_step == TutorialSteps.DONE, "all four steps done")
	var saved: Dictionary = read_save().get("tutorial", {})
	check(int(saved.get("step", -1)) == TutorialSteps.DONE, "tutorial completion saved")
	main.queue_free()
	await frames(3)
	main = MAIN.instantiate()
	main.intro_autostart = 1
	get_tree().root.add_child(main)
	await wait(0.3)
	check(is_instance_valid(main.splash), "completed save still gets splash")
	main.back_pressed()
	await wait(0.5)
	check(not is_instance_valid(main.coach), "completed save never gets coach")
	main.open_settings()
	main.settings_panel.tutorial_button.pressed.emit()
	await wait(0.3)
	check(GameData.tutorial_step == 0 and main.coach.is_showing(), "settings restarts tutorial")
	main.queue_free()
	await frames(3)
	finish()


func _intro_tests() -> void:
	var suite: Node = load("res://tests/test_stage6g_intro.gd").new()
	add_child(suite)
	for method: Dictionary in suite.get_method_list():
		var test_name: String = str(method["name"])
		if not test_name.begins_with("test_"):
			continue
		Season.month_override = Season.NEUTRAL_MONTH
		GameData.new_game()
		suite.fails.clear()
		await suite.call(test_name)
		check(suite.fails.is_empty(), test_name + " " + " | ".join(suite.fails))
	suite.queue_free()
	await frames(2)
