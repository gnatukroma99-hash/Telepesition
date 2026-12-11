extends "res://__smoke/smoke_base.gd"

var _yard: YardCard
var _scroll: ScrollContainer
var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	GameData.new_game()
	_showcase_roster()
	Settings.set_fullscreen(false)
	Settings.set_quality("medium")
	get_window().size = Vector2i(1280, 820)
	var main = await spawn_main()
	# The game opens in the Valley (AFK-3): the yard lives on «Питомцы».
	main._show_tab("home")
	await frames(4)
	var home: ScreenBase = main.get_screen("home")
	_yard = home.get_node("Content/YardCard") as YardCard
	_scroll = main.get_node("SafeArea/ShellVBox/ContentScroll") as ScrollContainer
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		await _scroll_to_yard()
		for use_3d: bool in [false, true]:
			Settings.set_graphics_3d(use_3d)
			await frames(4)
			for phase: String in HomeLife.PHASES:
				await _capture(compact, use_3d, phase)
	Platform.clear_force()
	UiWindow.set_override(false, 1.0)
	await _benchmark()
	finish()


func _showcase_roster() -> void:
	GameData.roster.clear()
	GameData.team.clear()
	for i: int in [2, 4, 0, 1, 9]:
		var p: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[i])
		GameData.roster.append(p)
		if GameData.team.size() < 3:
			GameData.team.append(int(p["uid"]))
	GameData.save_game()


func _scroll_to_yard() -> void:
	_scroll.scroll_vertical = 0
	await frames(4)
	_scroll.scroll_vertical = roundi(_yard.global_position.y - _scroll.global_position.y) - 45
	await frames(5)


func _capture(compact: bool, use_3d: bool, phase: String) -> void:
	GameData.day_phase = phase
	var actors: Array[YardActor] = _yard.get("_actors")
	check(actors.size() == (3 if compact else 5), "actor count for capture")
	if actors.size() < 3:
		return
	_yard._cancel_meeting()
	_yard.set("_meet_again", 30.0)
	for i in actors.size():
		var actor: YardActor = actors[i]
		actor.x = lerpf(actor.left, actor.right, 0.5)
		actor.facing = 1.0 if i % 2 == 0 else -1.0
		actor.feedback.clear()
		var state: YardActor.State = YardActor.State.IDLE
		if phase == "night" and i != 1:
			state = YardActor.State.SLEEP
		elif phase == "evening" or i >= 3:
			state = YardActor.State.SIT
		actor.enter(state, 30.0)
		_yard._place(actor)
		_yard._apply_actor_state(actor)
		if use_3d:
			_yard._position_shadow(i, actor.feet)
	await wait(0.40)
	if phase == "day":
		_yard._begin_meeting(actors[0], actors[1])
		_yard.step_life(2.0)
		await wait(0.25)
	elif phase == "evening":
		GameData.get_by_uid(actors[1].uid).erase("pet_day")
		_yard.pet_actor(actors[1].uid)
		await wait(0.27)
	else:
		actors[1].begin_walk(actors[1].right)
		_yard._apply_actor_state(actors[1])
		await wait(0.25)
	await RenderingServer.frame_post_draw
	var shot: Image = get_viewport().get_texture().get_image()
	var file: String = "stage6b_yard_%s_%s_%s.png" % [
		"compact" if compact else "normal", "3d" if use_3d else "2d", phase,
	]
	check(shot.save_png(_out_dir.path_join(file)) == OK, "saved " + file)


func _benchmark() -> void:
	while GameData.roster.size() < 50:
		var pet: Dictionary = GameData.make_wild(15, GameData.roster.size() % 4)
		pet["uid"] = GameData.next_uid
		GameData.next_uid += 1
		GameData.roster.append(pet)
	GameData.roster_changed.emit()
	await _scroll_to_yard()
	await wait(0.8)
	var cap: int = Engine.max_fps
	var vsync: DisplayServer.VSyncMode = DisplayServer.window_get_vsync_mode()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for use_3d: bool in [false, true]:
		Settings.set_graphics_3d(use_3d)
		await frames(12)
		var live: float = await _frame_time(120)
		_yard.set_app_paused(true)
		await frames(8)
		var frozen: float = await _frame_time(120)
		_yard.set_app_paused(false)
		print("SMOKE info: 50 pets, windowed %s, yard live %.2f ms vs frozen %.2f ms" % [
			"3D" if use_3d else "2D", live, frozen,
		])
	DisplayServer.window_set_vsync_mode(vsync)
	Engine.max_fps = cap


func _frame_time(sample: int) -> float:
	var start: int = Time.get_ticks_usec()
	await frames(sample)
	return float(Time.get_ticks_usec() - start) / float(sample) / 1000.0
