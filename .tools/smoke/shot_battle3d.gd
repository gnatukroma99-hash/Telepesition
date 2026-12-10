extends "res://__smoke/smoke_base.gd"
## 3D-2 art review (real renderer): the arena battle on the 3D stage — intro and overview, melee and
## magic attacks frame by frame, KO + swap, night, victory, enemy element tints, legends, 2D fallback.

var out_dir: String = ""
var main


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_graphics_3d(true)
	GameData.night_mode = false
	GameData.afk.auto_battle = false
	main = await spawn_main()
	main._apply_sky()
	main._show_tab("campaign")
	await frames(3)
	if main.arena == null:
		var arena_scr: Node = main.get_screen("campaign")
		if arena_scr != null and arena_scr.has_method("start_campaign_battle"):
			arena_scr.start_campaign_battle()
	await wait(0.5)
	await shot("b3d_intro")
	await wait(1.8)
	await shot("b3d_overview")
	var arena = main.arena
	if arena == null:
		check(false, "arena opened")
		finish()
		return
	await _exchange(arena, "p", "b3d_melee", [0.12, 0.26, 0.4, 0.75])
	await _exchange(arena, "m", "b3d_magic", [0.2, 0.42, 0.62, 0.9])
	await _ko_and_swap(arena)
	main._toggle_night()
	await wait(0.9)
	await shot("b3d_night")
	main._toggle_night()
	await wait(0.6)
	await _victory(arena)
	await _tints()
	await _legends()
	main._toggle_graphics()
	await wait(0.6)
	await shot("b3d_fallback_2d")
	main._toggle_graphics()
	await wait(0.3)
	finish()


func _skill_index(arena, kind: String) -> int:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var skills: Array = pl["skills"]
	for i in skills.size():
		if str(skills[i]["k"]) == kind and int(pl["locked"]) != i:
			return i
	return pick_skill(arena)


func _idle(arena) -> void:
	var t0: int = Time.get_ticks_msec()
	while bool(arena.busy) and Time.get_ticks_msec() - t0 < 20000:
		await get_tree().process_frame


func _exchange(arena, kind: String, prefix: String, times: Array) -> void:
	await _idle(arena)
	if bool(arena.over):
		return
	arena._on_player_skill(_skill_index(arena, kind))
	var t: float = 0.0
	for i in times.size():
		var at: float = times[i]
		await wait(at - t)
		t = at
		await shot("%s_%d" % [prefix, i + 1])
	await _idle(arena)


func _ko_and_swap(arena) -> void:
	await _idle(arena)
	if bool(arena.over):
		return
	arena.en_team[arena.ei]["hp"] = 1
	arena._on_player_skill(_skill_index(arena, "p"))
	await wait(0.9)
	await shot("b3d_ko_1")
	await wait(0.6)
	await shot("b3d_ko_2")
	await wait(0.8)
	await shot("b3d_swap")
	await _idle(arena)


func _victory(arena) -> void:
	var guard: int = 0
	while not bool(arena.over) and guard < 12:
		guard += 1
		await _idle(arena)
		if bool(arena.over):
			break
		for f in arena.en_team:
			f["hp"] = mini(int(f["hp"]), 1)
		for f in arena.pl_team:
			f["hp"] = int(f["max"])
		arena._on_player_skill(_skill_index(arena, "p"))
		await wait(0.2)
	await wait(0.6)
	await shot("b3d_victory_1")
	await wait(0.8)
	await shot("b3d_victory_2")


func _tints() -> void:
	for e: int in [0, 1, 8, 9]:
		var enemies: Array = []
		for f in GameData.FOUNDERS:
			if int(f["e"]) == e:
				enemies.append(GameData.make_founder_instance(f))
		main._clear_content()
		main.current_tab = "campaign"
		main._launch_arena_battle(GameData.team_units(), enemies, true, -1)
		await wait(2.4)
		await shot("b3d_tint_" + str(GameData.ELEMENTS[e]["id"]))


func _legends() -> void:
	var keys: Array = GameData.SUPREME_LEGENDS.keys()
	main._start_practice(str(keys[0]))
	await wait(2.4)
	await shot("b3d_legends")
	var arena = main.arena
	if arena != null and not bool(arena.over):
		arena._on_player_skill(_skill_index(arena, "m"))
		await wait(0.45)
		await shot("b3d_legends_attack")
		await _idle(arena)


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
