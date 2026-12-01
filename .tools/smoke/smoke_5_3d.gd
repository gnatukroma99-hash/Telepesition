extends "res://__smoke/smoke_base.gd"
## 3D-1 screens: CreatureView in Супердом / Лаборатория / Высш. леги, live 3D <-> 2D toggle.


func _views(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	for n in find_all(root, "SubViewportContainer"):
		if n.has_method("show_creature") and (n as Control).is_visible_in_tree():
			out.append(n)
	return out


func _check_screens(main, want_3d: bool) -> void:
	var tag: String = "3D" if want_3d else "2D"
	for tab in ["home", "lab", "supremes"]:
		main._show_tab(tab)
		await frames(4)
		var opened_detail: bool = false
		var scr: ScreenBase = main.get_screen(tab)
		var can_open_detail: bool = (
			tab == "supremes"
			and _views(main).is_empty()
			and scr != null
			and scr.has_method("open_detail")
		)
		if can_open_detail:
			var keys: Array = GameData.SUPREME_LEGENDS.keys()
			if not keys.is_empty():
				scr.call("open_detail", str(keys[0]))
				opened_detail = true
				await frames(4)
		var views: Array[Node] = _views(main)
		check(not views.is_empty(), "%s: creature view on %s" % [tag, tab])
		var ok_kind: bool = true
		for v in views:
			var c = v.creature()
			ok_kind = ok_kind and c != null and ((c is Node3D) if want_3d else (c is Node2D))
		check(ok_kind, "%s: every view on %s shows a %s creature" % [tag, tab, tag])
		if tab == "home" and not views.is_empty():
			views[0].look_at_screen_point(Vector2(100, 100))
			views[0].play("happy")
		if tab == "lab" and want_3d and views.size() >= 2:
			var l = views[0].creature()
			var r = views[1].creature()
			var lz: float = (l as Node3D).global_transform.basis.z.x
			var rz: float = (r as Node3D).global_transform.basis.z.x
			check(signf(lz) != signf(rz), "lab parents turned towards each other")
		if opened_detail and scr != null:
			scr.handle_back()
			await frames(2)


func _toggle(main) -> void:
	var want_2d: bool = Settings.graphics_3d
	if main.has_method("open_settings") and main.get("settings_panel") != null:
		main.open_settings()
		await frames(2)
		var target_txt: String = "Плоские" if want_2d else "Объёмные"
		var btns: Array[Button] = find_buttons(main.settings_panel, target_txt)
		check(not btns.is_empty(), "graphics toggle «%s» in settings" % target_txt)
		if not btns.is_empty():
			btns[0].pressed.emit()
			await frames(4)
		main.settings_panel.close_panel()
		await frames(2)
		return
	var b: Array[Button] = find_buttons(main, "3D")
	if b.is_empty():
		b = find_buttons(main, "2D")
	check(not b.is_empty(), "graphics toggle in the top bar")
	if not b.is_empty():
		b[0].pressed.emit()
		await frames(4)


func _ready() -> void:
	var main = await spawn_main()
	check(Settings.graphics_3d, "fresh settings start in 3D")
	await _check_screens(main, true)
	await _toggle(main)
	check(not Settings.graphics_3d, "toggle switches to 2D")
	await _check_screens(main, false)
	await _toggle(main)
	check(Settings.graphics_3d, "toggle switches back to 3D")
	await _check_screens(main, true)
	finish()
