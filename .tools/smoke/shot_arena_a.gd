extends "res://__smoke/smoke_base.gd"
## Agent A windowed review: 3D arena layout, HP plates next to fighters, staged per-event HP
## updates (enemy drops on player hit while player bar stays full), live 3D -> 2D -> 3D mid-turn.

var out_dir: String = ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_graphics_3d(true)
	var main = await spawn_main()
	main._show_tab("arena")
	await frames(6)
	var arena = main.arena
	check(arena != null, "arena created")
	if arena == null:
		finish()
		return
	check(arena.stage.get_child(0) is BattleStage3D, "3D: BattleStage3D is first child of stage")
	check(find_all(arena.stage, "TubbyRig").is_empty(), "3D: no TubbyRig nodes")
	var sh: float = arena.stage.size.y
	check(sh >= 340.0 and sh <= 520.0, "stage height clamped 340..520 (got %.1f)" % sh)
	var pl_x: float = (arena.pl_hp_lbl as Control).global_position.x
	var en_x: float = (arena.en_hp_lbl as Control).global_position.x
	var pl_y: float = (arena.pl_hp_lbl as Control).global_position.y
	var en_y: float = (arena.en_hp_lbl as Control).global_position.y
	check(pl_x < en_x and pl_y > en_y, "plates: player bottom-left, enemy top-right")
	await wait(0.5)
	await _shot("arena_a_3d_start")

	# Turn 1 (3D): use a priority attack so the player strikes first.
	# Verify enemy HP drops on player impact while player HP stays full until enemy answers.
	var pl_hp0: float = arena.pl_bar.value
	var en_hp0: float = arena.en_bar.value
	arena._on_player_skill(_pick_priority_skill(arena))
	await _wait_until_enemy_bar_drops(arena, en_hp0)
	check(
		arena.en_bar.value < en_hp0 and arena.pl_bar.value == pl_hp0,
		"mid-turn 3D: enemy bar dropped (%.0f->%.0f), player bar still full (%.0f)" % [
			en_hp0, arena.en_bar.value, arena.pl_bar.value
		],
	)
	await _shot("arena_a_3d_mid_turn_pl_hit")
	await _wait_idle(arena)
	await _shot("arena_a_3d_after_turn1")

	# Turn 2: toggle 3D -> 2D mid-turn right after player impact and verify display HP holds.
	if not arena.over:
		var pl_hp1: float = arena.pl_bar.value
		var en_hp1: float = arena.en_bar.value
		arena._on_player_skill(_pick_priority_skill(arena))
		await _wait_until_enemy_bar_drops(arena, en_hp1)
		var mid_en: float = arena.en_bar.value
		Settings.set_graphics_3d(false)
		await frames(2)
		check(find_all(arena.stage, "BattleStage3D").is_empty(), "2D: BattleStage3D removed")
		check(arena.pl_rig != null and arena.en_rig != null, "2D: TubbyRig nodes built")
		check(
			arena.pl_bar.value == pl_hp1 and arena.en_bar.value == mid_en,
			"mid-turn 3D->2D keeps display HP (pl %.0f, en %.0f)" % [
				arena.pl_bar.value, arena.en_bar.value
			],
		)
		await _shot("arena_a_2d_mid_turn_switched")
		await _wait_idle(arena)
		await _shot("arena_a_2d_after_turn2")

	# Toggle back to 3D
	Settings.set_graphics_3d(true)
	await frames(4)
	check(arena.stage.get_child(0) is BattleStage3D, "back to 3D: BattleStage3D is first child")
	await wait(0.3)
	await _shot("arena_a_3d_restored")

	finish()


func _pick_priority_skill(arena) -> int:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var skills: Array = pl["skills"]
	for i in skills.size():
		if int(pl["locked"]) != i and int(skills[i].get("pri", 0)) > 0:
			return i
	return pick_skill(arena)


func _wait_until_enemy_bar_drops(arena, start_val: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 5000:
		if not is_instance_valid(arena) or not bool(arena.busy) or bool(arena.over):
			break
		if arena.en_bar.value < start_val:
			break
		await get_tree().process_frame


func _wait_idle(arena) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 12000:
		if not is_instance_valid(arena) or not bool(arena.busy) or bool(arena.over):
			break
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
