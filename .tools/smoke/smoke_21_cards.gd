extends "res://__smoke/smoke_base.gd"

const CASE: GDScript = preload("res://tests/test_stage6g_cards.gd")


func _ready() -> void:
	GameData.new_game()
	GameData.skip_tutorial()
	GameData.life_state.last_seen = 0
	GameData.refresh_day()
	GameData.claim_daily_gift()
	CASE.seed_fixture()
	var main: Control = await spawn_main()
	# The game opens in the Valley (AFK-3): the hero card lives on «Питомцы».
	main._show_tab("home")
	await frames(3)
	var home: ScreenBase = main.get_screen("home")
	var uid: int = 624
	home.select_uid(uid)
	await frames(3)
	var hero: HeroPanel = home.get_node("Content/HeroPanel")
	hero._favorite_btn.button_pressed = true
	await frames(3)
	check(GameData.is_favorite(uid), "home heart saves favorite")
	check(home._selected_uid == uid, "selection survives sorting")
	check(int(home._visible_roster[0]["uid"]) == uid, "favorite becomes first in grid")
	check(hero._release_btn.disabled and GameData.release(uid).is_empty(),
		"favorite release refused")
	home.open_rename_dialog(uid)
	home._rename_dialog._input.text = "Лунный персик"
	home._rename_dialog._save_btn.pressed.emit()
	await frames(3)
	check(hero._name_lbl.text == "Лунный персик" and hero._breed_lbl.visible, "nick plus breed")
	var dialog: PostcardDialog = home.get_node("ModalLayer/PostcardDialog")
	if not Portraits.is_supported():
		dialog.renderer.free()
		dialog.renderer = CASE.SampleRender.new()
		dialog.add_child(dialog.renderer)
		print("SMOKE info: headless substitutes readback only; real GPU checked in cards shots")
	hero._postcard_btn.pressed.emit()
	hero._postcard_btn.pressed.emit()
	check(dialog.renderer.render_count == 1, "double save starts once")
	await frames(8)
	check(dialog.state == PostcardDialog.State.SAVED, "save reaches preview")
	var path: String = str(dialog.result.get("path", ""))
	check(path.begins_with("user://cards/") and FileAccess.file_exists(path), "card file exists")
	var image: Image = Image.load_from_file(path)
	check(image != null and image.get_size() == CardExport.SIZE, "PNG loads at 720x1008")
	check(dialog.renderer.viewport == null, "offscreen render released")
	check(main.gamepad_nav.modal() == dialog, "postcard is modal")
	check(home.handle_back() and not dialog.visible, "home back closes postcard")
	var fresh: Node = load("res://scripts/game_data.gd").new()
	fresh.save_path = GameData.save_path
	fresh.load_game()
	check(not fresh.roster.is_empty(), "restart loads")
	check(fresh.is_favorite(uid), "heart survives restart")
	check(fresh.display_name(fresh.get_by_uid(uid)) == "Лунный персик", "nick survives restart")
	fresh.free()
	main.queue_free()
	await frames(4)
	finish()
