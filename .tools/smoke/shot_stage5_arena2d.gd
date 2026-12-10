extends "res://__smoke/smoke_base.gd"
## Fire, water and flora in both themes, plus compact with a simulated display cutout.

const ELEMENT_KEYS: Array[String] = ["fire", "water", "leaf"]

var _out_dir: String = ""


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_out_dir = arg.substr(8)
	Settings.set_graphics_3d(false)
	DisplayServer.window_set_size(Vector2i(1280, 820))
	UiWindow.set_override(false, 1.0)
	var main = await spawn_main()
	main._show_tab("campaign")
	await wait(0.33)
	var screen: Node = main.get_screen("campaign")
	var opponents: Array[Dictionary] = []
	for i: int in range(3):
		opponents.append(_founder(i))
	# Reserves built here, not read from the roster: earlier scenes of a full check edit the shared save.
	var allies: Array[Dictionary] = [_player(), _founder(8), _founder(7)]
	for night: bool in [true, false]:
		GameData.night_mode = night
		screen.clear_arena()
		screen.launch_battle(allies, opponents, true)
		var arena: BattleArena = screen.arena
		for move: SkillButton in arena._skill_buttons:
			move.tooltip_text = ""
		var bg: ArenaBackdrop2D = arena.stage_host.get_node("ArenaBackdrop2D") as ArenaBackdrop2D
		check(
			is_instance_valid(arena.pl_rig) and is_instance_valid(arena.en_rig),
			"both 2D fighters present"
		)
		await wait(0.42)
		for i: int in range(opponents.size()):
			if i > 0:
				arena.ei = i
				await arena._presenter.play_swaps([{"side": "en", "text": "Соперник сменился."}])
				await wait(0.46)
			var mode: String = "night" if night else "day"
			var name_key: String = "%s_%s" % [mode, ELEMENT_KEYS[i]]
			check(bg.current_tint() == UiTokens.element_color(i), "opponent tint " + name_key)
			await _shot(name_key)

	Platform.force_phone(true)
	DisplayServer.window_set_size(Vector2i(1480, 720))
	UiWindow.set_override(true, 1.5)
	UiWindow.set_safe_area_override(Vector4i(64, 0, 64, 0))
	GameData.night_mode = true
	await wait(0.46)
	check(UiWindow.compact and UiWindow.ui_scale == 1.5, "compact phone at 1.5x")
	await _shot("compact_night_leaf")
	Platform.clear_force()
	UiWindow.clear_override()
	finish()


func _founder(e: int) -> Dictionary:
	var p: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[e])
	p["lvl"] = 20
	return p


func _player() -> Dictionary:
	var cfg: Dictionary = {
		"v": 0, "tier": 4, "rar": 4, "lvl": 24, "genes": [20, 18, 21, 19, 17], "muts": [],
	}
	var p: Dictionary = GameData._build_hybrid(54, 4, 9, cfg)
	p.merge({"ant": "double", "ear_type": 2, "hat": false, "tv": "aurora"}, true)
	return p


func _shot(name_key: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var file_name: String = "stage5_arena2d_%s.png" % name_key
	check(img.save_png(_out_dir.path_join(file_name)) == OK, file_name)
