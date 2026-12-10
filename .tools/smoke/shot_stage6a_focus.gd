extends "res://__smoke/smoke_base.gd"

var _out_dir: String
var _tag: String


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	GameData.new_game()
	var legend: Dictionary = GameData.make_supreme_demo("0_8_4")
	legend["uid"] = GameData.next_uid
	GameData.next_uid += 1
	GameData.roster.append(legend)
	Settings.set_graphics_3d(false)
	var main = await spawn_main()
	for compact: bool in [false, true]:
		Platform.force_phone(compact)
		UiWindow.set_override(compact, 1.5 if compact else 1.0)
		UiWindow.set_safe_area_override(Vector4i(76, 0, 76, 0) if compact else Vector4i.ZERO)
		DisplayServer.window_set_size(Vector2i(1600, 720) if compact else Vector2i(1280, 820))
		await frames(6)
		for night: bool in [true, false]:
			_tag = ("compact" if compact else "normal") + ("_night" if night else "_day")
			GameData.night_mode = night
			await _capture_set(main)
	UiWindow.clear_override()
	Platform.clear_force()
	finish()


func _capture_set(main) -> void:
	_send_button(JOY_BUTTON_LEFT_SHOULDER)
	main._show_tab("home")
	await _settle(main)
	await _shot("home", main.get_screen("home"))
	main.nav_bar.get_button("home").grab_focus()
	await _shot("nav", main.nav_bar)
	var home: ScreenBase = main.get_screen("home")
	var chips: Array[Node] = find_all(home, "Button")
	for node in chips:
		var chip: Button = node as Button
		if chip.theme_type_variation == &"ChipButton" and chip.is_visible_in_tree():
			chip.grab_focus()
			await _shot("chip", home)
			break
	main._show_tab("summon")
	await _settle(main)
	var lab: ScreenBase = main.get_screen("summon")
	await _shot("summon", lab)
	lab.call("show_reveal", GameData.roster[0], false)
	await frames(3)
	var reveal: RevealOverlay = lab.call("get_reveal_overlay")
	await _shot("reveal_skip", reveal)
	reveal.close()
	main._show_tab("campaign")
	await _settle(main)
	await _shot("arena_prep", main.get_screen("campaign"))
	main._start_practice("0_8_4")
	await frames(8)
	await _shot("battle_skills", main.arena.moves_box)
	main._show_tab("supremes")
	await _settle(main)
	var legends: ScreenBase = main.get_screen("supremes")
	for node in find_all(legends, "Button"):
		if node is LegendCard:
			(node as LegendCard).grab_focus()
			break
	await _shot("legends", legends, true)
	_send_button(JOY_BUTTON_START)
	await frames(5)
	var toggles: Array[Node] = find_all(main.settings_panel, "CheckButton")
	if toggles.size() >= 4:
		var vibration: CheckButton
		for node in toggles:
			if (node as CheckButton).tooltip_text.begins_with("Вибрация"):
				vibration = node as CheckButton
		if vibration != null:
			vibration.grab_focus()
	await _shot("settings", main.settings_panel)
	_send_button(JOY_BUTTON_START)
	main.open_quit_dialog()
	await frames(5)
	await _shot("quit", main.quit_dialog)
	main.quit_dialog.close_dialog()


func _settle(main) -> void:
	while main.is_transitioning():
		await get_tree().process_frame
	await frames(3)


func _shot(name_part: String, scope: Node, card: bool = false) -> void:
	await RenderingServer.frame_post_draw
	var focus: Control = get_viewport().gui_get_focus_owner()
	check(focus != null and scope.is_ancestor_of(focus), "%s %s focus owner" % [_tag, name_part])
	if card:
		check(focus is LegendCard, "%s legend card has focus" % _tag)
	var path: String = _out_dir.path_join("stage6a_focus_%s_%s.png" % [_tag, name_part])
	var image: Image = get_viewport().get_texture().get_image()
	check(image.save_png(path) == OK, path.get_file())


func _send_button(button: JoyButton) -> void:
	for down in [true, false]:
		var event := InputEventJoypadButton.new()
		event.device = 0
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
