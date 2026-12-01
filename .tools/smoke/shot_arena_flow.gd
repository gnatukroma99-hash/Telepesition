extends "res://__smoke/smoke_base.gd"
## Stage 3 Arena flow screenshots (A):
## prep (night/day/compact, trial selected, empty team), trials panel (night/compact),
## surrender dialog, result win mid-count + final with level-up, loss, practice.

var out_dir: String = ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	var main = await spawn_main()
	var arena_scr: ScreenBase = main.get_screen("arena")

	# 1) Prep: night, day, compact
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	main._show_tab("arena")
	await wait(0.55)
	await frames(6)
	await _shot("aflow_prep_night")

	await _set_view(Vector2i(1280, 820), false, 1.0, false)
	await frames(4)
	await _shot("aflow_prep_day")

	await _set_view(Vector2i(1280, 820), true, 1.5, true)
	await frames(5)
	await _shot("aflow_prep_compact")

	# 2) Prep with Trial 1 selected (normal + compact)
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	arena_scr.select_trial_for_prep(0)
	await wait(0.45)
	await frames(5)
	await _shot("aflow_prep_trial")

	await _set_view(Vector2i(1280, 820), true, 1.5, true)
	await frames(5)
	await _shot("aflow_prep_trial_compact")
	await _set_view(Vector2i(1280, 820), false, 1.0, true)

	# 3) Prep with empty team
	var saved_team: Array = GameData.team.duplicate()
	arena_scr.selected_trial_idx = -1
	GameData.team.clear()
	GameData.team_changed.emit()
	arena_scr.show_prep()
	await wait(0.35)
	await frames(4)
	await _shot("aflow_prep_empty")
	GameData.team = saved_team
	GameData.team_changed.emit()

	# 4) Trials panel (show all 3 states: done, open, locked)
	var saved_trials: Array = GameData.trials_done.duplicate()
	GameData.trials_done = [0]
	arena_scr.show_prep()
	await frames(3)
	arena_scr.open_trials()
	await frames(5)
	await _shot("aflow_trials_night")

	await _set_view(Vector2i(1280, 820), true, 1.5, true)
	await frames(5)
	await _shot("aflow_trials_compact")
	arena_scr.handle_back()
	GameData.trials_done = saved_trials

	# 5) Surrender dialog over active battle
	await _set_view(Vector2i(1280, 820), false, 1.0, true)
	arena_scr.start_normal_battle()
	await wait(0.45)
	await frames(4)
	arena_scr.ask_surrender("home")
	await frames(4)
	await _shot("aflow_surrender_night")
	arena_scr.handle_back()
	await frames(2)

	# 6) Result: Win mid-count + Win final with level-up & first trial clear
	var win_res: Dictionary = _build_result_data(true, 465, 95, true)
	var card: BattleResult = arena_scr.show_result_preview(true, win_res, false)
	await wait(0.24)
	await frames(2)
	await _shot("aflow_result_win_mid")
	await wait(1.1)
	card.finish_animations()
	await frames(3)
	await _shot("aflow_result_win_final")

	# 7) Result: Loss
	var loss_res: Dictionary = _build_result_data(false, 14, 18, false)
	var loss_card: BattleResult = arena_scr.show_result_preview(false, loss_res, false)
	loss_card.finish_animations()
	await frames(4)
	await _shot("aflow_result_loss")

	# 8) Result: Practice
	arena_scr.show_result_preview(true, {}, true)
	await frames(4)
	await _shot("aflow_result_practice")

	UiWindow.clear_override()
	finish()


func _build_result_data(won: bool, custard: int, xp_gain: int, with_level_up: bool) -> Dictionary:
	var fighters: Array = []
	var units: Array = GameData.team_units()
	for i in range(units.size()):
		var p: Dictionary = units[i]
		var lvl0: int = clampi(int(p.get("lvl", 5)), 1, GameData.MAX_LVL - 2)
		var need0: int = maxi(1, GameData.xp_to_next(lvl0))
		var xp0: int = int(floor(float(need0) * (0.65 if (with_level_up and i == 0) else 0.25)))
		var lvl1: int = lvl0 + (1 if (with_level_up and i == 0) else 0)
		var need1: int = maxi(1, GameData.xp_to_next(lvl1))
		var xp1: int = (
			int(floor(float(need1) * 0.42)) if lvl1 > lvl0
			else mini(need0 - 2, xp0 + xp_gain)
		)
		fighters.append({
			"uid": int(p["uid"]),
			"name": GameData.display_name(p),
			"xp_gain": xp_gain,
			"lvl_from": lvl0,
			"xp_from": xp0,
			"lvl_to": lvl1,
			"xp_to": xp1,
		})
	return {
		"won": won,
		"custard": custard,
		"xp": xp_gain,
		"level_ups": [],
		"fighters": fighters,
		"trial_index": 0 if with_level_up else -1,
		"trial_passed": won and with_level_up,
		"first_clear": won and with_level_up,
	}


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
