extends "res://__smoke/smoke_base.gd"

var _yard: YardCard
var _scroll: ScrollContainer


func _ready() -> void:
	GameData.new_game()
	while GameData.roster.size() < 36:
		var pet: Dictionary = GameData.make_wild(5, GameData.roster.size() % 3)
		pet["uid"] = GameData.next_uid
		GameData.next_uid += 1
		GameData.roster.append(pet)
	Settings.set_graphics_3d(false)
	var main = await spawn_main()
	main.call("_show_tab_internal", "home", false, false)
	await frames(4)
	var home: ScreenBase = main.get_screen("home")
	_yard = home.get_node("Content/YardCard") as YardCard
	_scroll = main.get_node("SafeArea/ShellVBox/ContentScroll") as ScrollContainer
	await _show_yard()
	var actors: Array[YardActor] = _yard.get("_actors")
	check(actors.size() == 5, "five actors on wide Home")
	if actors.size() < 4:
		finish()
		return
	var first: YardActor = actors[0]
	check(first.uid == int(GameData.team[0]), "first actor is the team lead")
	check(first.model is TubbyRig, "2D uses the normal rig")
	await _check_gestures(first)
	await _check_hero(home, main)
	await _show_yard()
	for phase in HomeLife.PHASES:
		GameData.day_phase = phase
		check(_yard.get("_phase") == phase, "yard tracks phase: " + phase)

	var uid: int = actors.back().uid
	var old_model: Node = first.model
	GameData.rename(first.uid, "Шуршик")
	GameData.release(uid)
	await frames(3)
	var remaining: Dictionary = _yard.get("_actors_by_uid")
	check(not remaining.has(uid), "released non-team pet leaves the yard")
	check(first.model == old_model and first.display_name == "Шуршик", "rename keeps actor and mesh")

	Settings.set_graphics_3d(true)
	await frames(4)
	var vp: SubViewport = _yard.get_node_or_null("YardViewport") as SubViewport
	check(first.model is Tubby3D and vp != null, "live switch uses 3D characters in one viewport")
	if vp == null:
		finish()
		return
	check(find_all(_yard, "SubViewport").size() == 1, "all 3D actors share one SubViewport")
	check(vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "visible viewport renders")
	home.on_app_paused()
	var t: float = _yard.get("_clock")
	await frames(4)
	check(t == _yard.get("_clock"), "app pause freezes yard clock")
	check(vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "app pause disables rendering")
	home.on_app_resumed()
	await frames(4)
	check(t != _yard.get("_clock"), "app resume advances yard clock")
	main._show_tab("summon")
	await frames(4)
	var frozen: bool = vp.render_target_update_mode == SubViewport.UPDATE_DISABLED
	check(not first.model.can_process() and frozen,
		"yard stops on another tab")
	main._show_tab("home")
	await frames(4)
	var bar: VScrollBar = _scroll.get_v_scroll_bar()
	_scroll.scroll_vertical = int(bar.max_value - bar.page)
	await frames(4)
	check(not _yard.is_processing() and vp.render_target_update_mode == SubViewport.UPDATE_DISABLED,
		"scrolling past the yard disables rendering")
	await _show_yard()
	check(_yard.is_processing(), "scrolling back to yard resumes it")
	finish()


func _show_yard() -> void:
	_scroll.scroll_vertical = 0
	await frames(4)
	_scroll.scroll_vertical = roundi(_yard.global_position.y - _scroll.global_position.y) - 60
	await frames(4)


func _check_gestures(first: YardActor) -> void:
	var meadow: Control = _yard.get_node("Column/Meadow") as Control
	var point: Vector2 = meadow.global_position + first.feet - Vector2(0, 32)
	var exp_before: int = GameData.currency("exp")
	var scroll_before: int = _scroll.scroll_vertical
	await _gesture(point, Vector2(0, -145), 10)
	check(_scroll.scroll_vertical > scroll_before, "drag over actor scrolls (%d -> %d)" % [
		scroll_before, _scroll.scroll_vertical,
	])
	check(GameData.currency("exp") == exp_before, "drag does not pet the actor")
	await _show_yard()
	point = meadow.global_position + first.feet - Vector2(0, 32)
	await _gesture(point, Vector2.ZERO, 0)
	check(GameData.currency("exp") > exp_before and first.feedback.visible,
		"tap grants exp to wallet and spawns hearts")
	exp_before = GameData.currency("exp")
	await _gesture(point, Vector2.ZERO, 0)
	check(GameData.currency("exp") == exp_before, "same-day tap only celebrates")


func _check_hero(home: ScreenBase, main: Node) -> void:
	_scroll.scroll_vertical = 0
	await frames(4)
	var hero: HeroPanel = home.get_node("Content/HeroPanel") as HeroPanel
	var uid: int = int(hero.get("_uid"))
	var pet: Dictionary = GameData.get_by_uid(uid)
	pet.erase("pet_day")
	var exp_before: int = GameData.currency("exp")
	var point: Vector2 = hero.get_showcase_center()
	await _gesture(point, Vector2.ZERO, 0)
	check(GameData.currency("exp") > exp_before, "hero model also pets on touch")
	var index: int = int(main.get("hero_idx"))
	await _gesture(point, Vector2(110, 0), 7)
	check(int(main.get("hero_idx")) != index, "hero model still browses on horizontal swipe")


func _gesture(point: Vector2, offset: Vector2, steps: int) -> void:
	var xf: Transform2D = get_viewport().get_screen_transform()
	var down := InputEventScreenTouch.new()
	down.pressed = true
	down.position = xf * point
	Input.parse_input_event(down)
	await frames(1)
	var prev: Vector2 = down.position
	for i in range(1, steps + 1):
		var drag := InputEventScreenDrag.new()
		drag.position = xf * (point + offset * float(i) / float(steps))
		drag.relative = drag.position - prev
		prev = drag.position
		Input.parse_input_event(drag)
		await frames(1)
	var up := InputEventScreenTouch.new()
	up.position = xf * (point + offset)
	Input.parse_input_event(up)
	await frames(2)
