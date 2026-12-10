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
	check(main.coach.target_id == "tab_campaign", "step 1 points at the Поход tab")
	main.nav_bar.get_button("campaign").pressed.emit()
	await wait(0.3)
	for pet: Dictionary in GameData.team_units():
		pet["lvl"] = 30
	var fight: Button = CoachTarget.find(get_tree(), "fight") as Button
	check(fight != null and main.coach.target == fight, "the coach points at «В бой»")
	if fight != null:
		fight.pressed.emit()
	Engine.time_scale = 4.0
	var battle: BattleArena = main.arena
	var outcome: Dictionary = await autoplay(battle)
	Engine.time_scale = 1.0
	check(not bool(outcome["timed_out"]), "tutorial battle ends")
	check(GameData.tutorial_step == 1, "a real Поход battle advances to the chest step")
	check(GameData.campaign_cleared() == 1, "the first stage is cleared")
	await _close_modals(main)
	main.get_screen("campaign").show_prep()
	await wait(0.4)
	check(main.coach.is_showing() and main.coach.target_id == "chest", "the coach points at the chest")
	var chest: Button = CoachTarget.find(get_tree(), "chest") as Button
	if chest != null:
		chest.pressed.emit()
	await wait(0.3)
	var claim: Array[Button] = find_buttons(main, "Забрать")
	check(not claim.is_empty(), "the chest dialog offers «Забрать»")
	if not claim.is_empty():
		claim[0].pressed.emit()
	await wait(0.3)
	check(GameData.tutorial_step == 2, "claiming the chest advances to the summon step")
	await _close_modals(main)
	main.nav_bar.get_button("summon").pressed.emit()
	await wait(0.4)
	var x10: Button = CoachTarget.find(get_tree(), "summon") as Button
	check(x10 != null and main.coach.target == x10, "the coach points at the x10 summon")
	if x10 != null:
		x10.pressed.emit()
	await wait(0.4)
	check(GameData.tutorial_step == 3, "a summon advances to the level step")
	check(not main.coach.is_showing(), "the results play before the next coach")
	await _close_modals(main)
	main.nav_bar.get_button("home").pressed.emit()
	await wait(0.4)
	var level: Button = CoachTarget.find(get_tree(), "level_up") as Button
	check(level != null and main.coach.target == level, "the coach points at «Улучшить»")
	if level != null:
		level.pressed.emit()
	await wait(0.3)
	check(GameData.tutorial_step == 4, "a level up advances to the goal step")
	check(main.coach.target_id == "tab_valley", "the temple step points at «Долина»")
	main.nav_bar.get_button("valley").pressed.emit()
	await wait(0.4)
	var temple: Button = CoachTarget.find(get_tree(), "valley_supremes") as Button
	check(temple != null and main.coach.target == temple, "then at the Valley's temple")
	if temple != null:
		temple.pressed.emit()
	await wait(0.4)
	check(main.current_tab == "supremes", "the temple opens the legends")
	main.coach.next_button.pressed.emit()
	check(GameData.tutorial_step == TutorialSteps.DONE, "all five steps done")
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


## Closes the top modals (result card, chest, summon results) like the Android back button.
func _close_modals(main: Control) -> void:
	for _i in 4:
		if main.gamepad_nav.modal() == null and not _result_open(main):
			return
		main.back_pressed()
		await wait(0.3)


func _result_open(main: Control) -> bool:
	for n in find_all(main, "PanelContainer"):
		if n is BattleResult and (n as Control).is_visible_in_tree():
			return true
	return false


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
