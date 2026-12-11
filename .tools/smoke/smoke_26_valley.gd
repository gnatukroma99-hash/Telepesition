extends "res://__smoke/smoke_base.gd"
## AFK-3 Valley smoke: real touch taps on each building, back to Valley, chest tap,
## finger drag panning on 1600x720 phone (no building pressed), and 10-walker perf check.


func _ready() -> void:
	GameData.new_game()
	GameData.set_tutorial_step(TutorialSteps.DONE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2600
	for _i in range(9):
		GameData.roster.append(GameData.make_summoned(3, rng))
	var main = await spawn_main()
	main._chest_pending = false
	main._daily_pending = false
	main.chest_dialog.hide()
	main.daily_gift_dialog.hide()
	await frames(4)

	check(main.current_tab == "valley", "starts in Valley")
	var valley: ValleyScreen = main.get_screen("valley") as ValleyScreen
	check(valley != null, "ValleyScreen exists")
	if valley == null:
		finish()
		return
	check(valley.get_walker_count() == 10, "10 pets walking in Valley")

	# 1) Real touch tap on every building -> opens its screen -> back returns to Valley
	for b: Dictionary in ValleyRules.entries():
		var id: String = str(b["id"])
		var tab: String = str(b["tab"])
		var rib: Control = valley._ribbons[id] as Control
		var tap_pos: Vector2 = rib.get_global_rect().get_center()
		await _touch_tap(tap_pos)
		await frames(5)
		check(main.current_tab == tab, "touch tap on %s opens %s" % [id, tab])
		main.back_pressed()
		await frames(5)
		check(main.current_tab == "valley", "back from %s returns to Valley" % tab)

	# 2) Touch tap on Valley chest opens ChestDialog
	var chest_pos: Vector2 = valley.get_chest_button().get_global_rect().get_center()
	await _touch_tap(chest_pos)
	await frames(4)
	check(main.chest_dialog.visible, "touch tap on Valley chest opens ChestDialog")
	main.chest_dialog.handle_back()
	await frames(3)

	# 3) Finger drag on phone 1600x720 pans plate and NEVER presses a building
	Platform.force_phone(true)
	UiWindow.set_override(true, 1.5)
	DisplayServer.window_set_size(Vector2i(1600, 720))
	await frames(6)
	var pan_before: Vector2 = valley.get_pan()
	var ctr: Vector2 = valley.get_global_rect().get_center()
	await _touch_drag(ctr, ctr + Vector2(110.0, 110.0), 8)
	await frames(4)
	check(main.current_tab == "valley", "finger drag stays in Valley")
	check(not valley.get_pan().is_equal_approx(pan_before), "finger drag changed Valley pan")

	# 4) Measure Valley frame time with 10 walking pets
	var t0: int = Time.get_ticks_usec()
	for _f in range(30):
		await get_tree().process_frame
	var avg_ms: float = float(Time.get_ticks_usec() - t0) / 30000.0
	print("SMOKE info: valley 10-walker headless avg frame = %.2f ms" % avg_ms)

	UiWindow.clear_override()
	Platform.clear_force()
	main.queue_free()
	await frames(2)
	finish()


func _to_screen(vp_pos: Vector2) -> Vector2:
	return get_viewport().get_screen_transform() * vp_pos


func _touch_tap(vp_pos: Vector2) -> void:
	var p: Vector2 = _to_screen(vp_pos)
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = p
	Input.parse_input_event(down)
	await frames(2)
	var up := InputEventScreenTouch.new()
	up.index = 0
	up.pressed = false
	up.position = p
	Input.parse_input_event(up)
	await frames(1)


func _touch_drag(from_vp: Vector2, to_vp: Vector2, steps: int) -> void:
	var p0: Vector2 = _to_screen(from_vp)
	var down := InputEventScreenTouch.new()
	down.index = 0
	down.pressed = true
	down.position = p0
	Input.parse_input_event(down)
	await frames(1)
	var prev: Vector2 = p0
	for i in range(1, steps + 1):
		var cur: Vector2 = _to_screen(from_vp.lerp(to_vp, float(i) / float(steps)))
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
	up.position = _to_screen(to_vp)
	Input.parse_input_event(up)
	await frames(1)
