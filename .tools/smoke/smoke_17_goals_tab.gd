extends "res://__smoke/smoke_base.gd"

const FIXTURE: GDScript = preload("res://tests/test_stage6v_goals_ui.gd")


func _ready() -> void:
	await _ui_suite()
	GameData.new_game()
	FIXTURE.seed_fixture(true)
	var main: Control = await spawn_main()
	main.call("_show_tab_internal", "goals", false, false)
	await frames(5)
	var screen: GoalsScreen = main.call("get_screen", "goals")
	check(screen.segment == 0, "goals opens on quests")
	check(screen.quests_panel.cards.size() == 3, "three quest cards")
	var expected: Dictionary = GameData.daily_quests()[1]["reward"] as Dictionary
	var before: Dictionary = {}
	for id: String in AfkRules.CURRENCIES:
		before[id] = GameData.currency(id)
	screen.quests_panel.cards[1].claim_button.pressed.emit()
	main.call("_show_tab_internal", "summon", false, false)
	await frames(3)
	for id: String in AfkRules.CURRENCIES:
		check(
			GameData.currency(id) == int(before[id]) + int(expected.get(id, 0)),
			"claim %s survives tab switch" % id,
		)
	main.call("_show_tab_internal", "goals", false, false)
	await frames(3)
	check(not screen.quests_panel.cards[1].claim_button.visible, "claimed state persisted")
	screen.select_segment(1)
	await frames(5)
	check(screen.book_panel.cells.size() == 60, "pedia has 60 species cells")
	check(screen.book_panel.supreme_cells.size() == 5, "pedia has 5 supreme cells")
	var milestones: int = GameData.milestones_claimed()
	screen.book_panel.claim_button.pressed.emit()
	await frames(3)
	check(GameData.milestones_claimed() == milestones + 1, "collection milestone claimed")
	screen.book_panel.cells[1].pressed.emit()
	await frames(3)
	check(screen.detail.visible, "pair detail opens")
	main.call("back_pressed")
	await frames(3)
	check(not screen.detail.visible and screen.segment == 1, "back closes one level")
	main.call("back_pressed")
	await frames(3)
	check(screen.segment == 0, "back from book returns to quests")
	_joy(JOY_BUTTON_RIGHT_SHOULDER)
	await frames(5)
	check(str(main.get("current_tab")) == "valley", "right bumper wraps to valley")
	_joy(JOY_BUTTON_LEFT_SHOULDER)
	await frames(5)
	var focus: Control = get_viewport().gui_get_focus_owner()
	check(focus != null and screen.is_ancestor_of(focus), "gamepad focus inside goals")
	screen.select_segment(2)
	await frames(3)
	check(screen.achievements_panel.cards.size() == Achievements.LIST.size(), "all achievements")
	main.call("_show_tab_internal", "home", false, false)
	main.call("_show_tab_internal", "goals", false, false)
	check(screen.segment == 2, "segment remembered")
	await _compact(main, screen)
	await _performance(main, screen)
	UiFx.cancel_custard_flights()
	UiWindow.clear_override()
	Platform.clear_force()
	main.queue_free()
	await frames(5)
	finish()


func _ui_suite() -> void:
	var suite: Node = FIXTURE.new()
	add_child(suite)
	for method: Dictionary in suite.get_method_list():
		var method_name: String = str(method["name"])
		if not method_name.begins_with("test_"):
			continue
		GameData.new_game()
		suite.get("fails").clear()
		await suite.call(method_name)
		var errors: PackedStringArray = suite.get("fails")
		check(errors.is_empty(), method_name + ": " + "; ".join(errors))
	suite.free()


func _compact(main: Control, screen: GoalsScreen) -> void:
	Platform.force_phone(true)
	UiWindow.set_override(true, 1.5)
	get_tree().root.size = Vector2i(1280, 820)
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	screen.select_segment(0)
	await frames(8)
	check(screen.get_global_rect().end.x <= get_viewport().get_visible_rect().end.x,
		"narrow compact goals fits horizontally")
	# Same logical landscape area as the 1600x720 shot with 76 px safe sides.
	get_tree().root.size = Vector2i(1600, 720)
	UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0))
	screen.select_segment(0)
	await frames(8)
	var nav: NavBar = main.get("nav_bar")
	var nav_y: float = nav.get_global_rect().position.y
	for button in screen._buttons:
		check(button.size.y >= 56, "segment touch height: " + button.text)
		check(button.get_global_rect().end.y <= nav_y, "segment above navigation")
	var card: GoalQuestCard = screen.quests_panel.cards[0]
	var quest: Dictionary = GameData.goals_state.daily.quests[0]
	quest["progress"] = int(quest["goal"])
	GameData.goals_changed.emit()
	await frames(5)
	check(card.claim_button.size.y >= 56, "compact claim touch height")
	check(card.claim_button.get_global_rect().end.y <= nav_y, "quest claim above navigation")
	check(screen.quests_panel.gift_button.get_global_rect().end.y <= nav_y,
		"daily gift claim above navigation")
	screen.select_segment(1)
	await frames(5)
	check(screen.book_panel.claim_button.size.y >= 56, "milestone touch height")
	check(screen.book_panel.claim_button.get_global_rect().end.y <= nav_y,
		"milestone claim pinned above navigation")
	var horizontal: HScrollBar = screen.book_panel.scroll.get_h_scroll_bar()
	check(horizontal.max_value <= horizontal.page + 1.0,
		"phone table fits without unnecessary horizontal scrolling")
	await _touch_book(screen)


func _touch_book(screen: GoalsScreen) -> void:
	var scroll: ScrollContainer = screen.book_panel.scroll
	scroll.scroll_vertical = 0
	await frames(3)
	var transform: Transform2D = get_viewport().get_screen_transform()
	var start: Vector2 = screen.book_panel.cells[0].get_global_rect().get_center()
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = transform * start
	Input.parse_input_event(down)
	await frames(1)
	var previous: Vector2 = down.position
	for i in range(1, 13):
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = transform * (start + Vector2(0, -10 * i))
		drag.relative = drag.position - previous
		previous = drag.position
		Input.parse_input_event(drag)
		await frames(1)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = previous
	Input.parse_input_event(up)
	await frames(4)
	if scroll.scroll_vertical == 0:
		var ancestor: Node = screen.book_panel.cells[0]
		while ancestor != screen and ancestor != null:
			if ancestor is Control:
				var control: Control = ancestor
				print("SMOKE info: drag ancestor ", control.name, " filter=", control.mouse_filter,
					" rect=", control.get_global_rect())
			ancestor = ancestor.get_parent()
	check(scroll.scroll_vertical > 0, "finger drag from a book cell scrolls the table")
	check(not screen.detail.visible, "drag does not open pair details")


func _performance(main: Control, screen: GoalsScreen) -> void:
	Platform.force_phone(false)
	UiWindow.set_override(false, 1.0)
	UiWindow.set_safe_area_override(Vector4i.ZERO)
	get_tree().root.size = Vector2i(1280, 820)
	while GameData.roster.size() < 50:
		var p: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[0])
		GameData.roster.append(p)
	GameData.save_game()
	GameData.roster_changed.emit()
	screen.select_segment(1)
	await frames(20)
	var cap: int = Engine.max_fps
	Engine.max_fps = 0
	await frames(5)
	var start: int = Time.get_ticks_usec()
	await frames(120)
	var mean: float = float(Time.get_ticks_usec() - start) / 120000.0
	Engine.max_fps = cap
	print("SMOKE info: goals book / 50 pets / headless mean frame %.3f ms" % mean)
	check(mean < 16.67, "open book below frame budget")
	main.call("_show_tab_internal", "summon", false, false)
	await frames(4)
	check(screen.book_panel._lazy.is_stopped(), "hidden tab stops portrait timer")
	check(screen.quests_panel._clock.is_stopped(), "hidden quests stop countdown timer")


func _joy(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
