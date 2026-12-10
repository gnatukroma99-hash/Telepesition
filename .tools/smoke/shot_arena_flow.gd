extends "res://__smoke/smoke_base.gd"
## Arena flow screenshots (AFK-1):
## Поход map (night/day/compact, empty team), chest dialog (night/compact),
## surrender dialog, AFK result win mid-count + final with chapter unlock, loss, practice.

var out_dir: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	GameData.afk.auto_battle = false
	var main = await spawn_main()
	if is_instance_valid(main.daily_gift_dialog) and main.daily_gift_dialog.visible:
		main.daily_gift_dialog.hide()
	var arena_scr: ScreenBase = main.get_screen("campaign")

	# 1) Map: night, day, compact
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	main._show_tab("campaign")
	await wait(0.55)
	await frames(6)
	await _shot("aflow_prep_night")

	await _set_view(Vector2i(1280, 820), false, 1.0, false)
	await frames(4)
	await _shot("aflow_prep_day")

	await _set_view(Vector2i(1280, 820), true, 1.5, true)
	await frames(5)
	await _shot("aflow_prep_compact")

	# 2) Map with empty team
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	var saved_team: Array = GameData.team.duplicate()
	GameData.team.clear()
	GameData.team_changed.emit()
	arena_scr.show_prep()
	await wait(0.35)
	await frames(4)
	await _shot("aflow_prep_empty")
	GameData.team = saved_team
	GameData.team_changed.emit()

	# 3) Chest dialog (normal + compact)
	arena_scr.show_prep()
	await frames(3)
	arena_scr.open_chest()
	await frames(5)
	await _shot("aflow_chest_night")

	await _set_view(Vector2i(1280, 820), true, 1.5, true)
	await frames(5)
	await _shot("aflow_chest_compact")
	arena_scr.handle_back()

	# 4) Surrender dialog over active battle
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	arena_scr.start_campaign_battle()
	await wait(0.45)
	await frames(4)
	arena_scr.ask_surrender("home")
	await frames(4)
	await _shot("aflow_surrender_night")
	arena_scr.handle_back()
	await frames(2)

	# 5) Result: Win mid-count + Win final with chapter unlock
	var win_res: Dictionary = {
		"won": true, "stage": 19, "label": "1-20", "first_clear": true,
		"reward": {"custard": 180, "exp": 210, "crystal": 40, "scroll": 1, "star_scroll": 1},
		"chapter_done": true, "next_label": "2-1",
		"stars": 3, "star_flags": [true, true, true], "en_count": 3,
	}
	var card: BattleResult = arena_scr.show_result_preview(true, win_res, false)
	await wait(0.24)
	await frames(2)
	await _shot("aflow_result_win_mid")
	await wait(0.7)
	card.finish_animations()
	UiFx.cancel_custard_flights()
	await frames(3)
	await _shot("aflow_result_win_final")

	# 6) Result: Loss
	var loss_res: Dictionary = {
		"won": false, "stage": 20, "label": "2-1", "first_clear": false,
		"reward": {}, "chapter_done": false, "next_label": "2-1",
		"stars": 0, "star_flags": [false, false, false], "en_count": 3,
	}
	var loss_card: BattleResult = arena_scr.show_result_preview(false, loss_res, false)
	loss_card.finish_animations()
	await frames(4)
	await _shot("aflow_result_loss")

	# 7) Result: Practice
	arena_scr.show_result_preview(true, {}, true)
	await frames(4)
	await _shot("aflow_result_practice")

	UiWindow.clear_override()
	finish()


func _set_view(win_size: Vector2i, compact: bool, scale_val: float, is_night: bool) -> void:
	GameData.night_mode = is_night
	DisplayServer.window_set_size(win_size)
	UiWindow.set_override(compact, scale_val)
	await frames(4)


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
