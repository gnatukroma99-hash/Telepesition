extends "res://__smoke/smoke_base.gd"
## Agent A windowed review: 3D arena layout, HP plates next to fighters, staged per-event HP
## updates (enemy drops on player hit while player bar stays full), live 3D -> 2D -> 3D mid-turn.

var out_dir: String = ""


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_graphics_3d(true)
	GameData.afk.auto_battle = false
	var main = await spawn_main()
	main._show_tab("campaign")
	await frames(3)
	if main.arena == null:
		var arena_scr: Node = main.get_screen("campaign")
		if arena_scr != null and arena_scr.has_method("start_campaign_battle"):
			arena_scr.start_campaign_battle()
	await frames(6)
	var arena = main.arena
	check(arena != null, "arena created")
	if arena == null:
		finish()
		return
	check(arena.stage.get_child(0) is BattleStage3D, "3D: BattleStage3D is first child of stage")
	check(find_all(arena.stage, "TubbyRig").is_empty(), "3D: no TubbyRig nodes")
	var sh: float = arena.stage.size.y
	check(sh >= 340.0 and sh <= 540.0, "stage height clamped 340..540 (got %.1f)" % sh)
	var st_r: Rect2 = arena.stage.get_global_rect()
	var pl_pr: Rect2 = arena.pl_plate.get_global_rect()
	var en_pr: Rect2 = arena.en_plate.get_global_rect()
	var pl_fr_l: Rect2 = arena.fighter_stage_rect("pl")
	var en_fr_l: Rect2 = arena.fighter_stage_rect("en")
	var pl_fr := Rect2(st_r.position + pl_fr_l.position, pl_fr_l.size)
	var en_fr := Rect2(st_r.position + en_fr_l.position, en_fr_l.size)
	check(
		en_pr.get_center().y < st_r.get_center().y and en_pr.end.x <= en_fr.position.x + 2.0,
		"plates: enemy plate left of enemy in upper half"
	)
	check(
		pl_pr.get_center().y > st_r.get_center().y and pl_pr.position.x >= pl_fr.end.x - 2.0,
		"plates: player plate right of player in lower half"
	)
	await wait(0.5)
	await _shot("arena_a_3d_start")

	# Prepare deterministic fighters so player strikes first with 100% accuracy and neither
	# side is KO'd or recoiled on Turn 1 or Turn 2 (proves staged HP & mid-turn 3D->2D sync).
	var sk_idx: int = _prepare_deterministic_duel(arena)
	# Stage 4: HP bars glide for 0.35 s (+ ghost bar); let them settle before reading them.
	await wait(0.6)

	# Turn 1 (3D): player strikes first -> enemy HP bar drops while player bar stays full.
	var pl_hp0: float = arena.pl_bar.value
	var en_hp0: float = arena.en_bar.value
	arena._on_player_skill(sk_idx)
	await _wait_until_enemy_bar_drops(arena, en_hp0)
	check(
		arena.en_bar.value < en_hp0 and arena.pl_bar.value == pl_hp0,
		"mid-turn 3D: enemy bar dropped (%.0f->%.0f), player bar still full (%.0f vs %.0f)" % [
			en_hp0, arena.en_bar.value, arena.pl_bar.value, pl_hp0
		]
	)
	await _shot("arena_a_3d_mid_turn_pl_hit")
	await _wait_idle(arena)
	check(
		arena.pl_bar.value < pl_hp0,
		"after turn 1: enemy answer dropped player bar (%.0f->%.0f)" % [pl_hp0, arena.pl_bar.value]
	)
	await _shot("arena_a_3d_after_turn1")

	# Turn 2: toggle 3D -> 2D mid-turn right after player impact and verify display HP holds.
	if not arena.over:
		sk_idx = _prepare_deterministic_duel(arena)
		await wait(0.6)
		var pl_hp1: float = arena.pl_bar.value
		var en_hp1: float = arena.en_bar.value
		arena._on_player_skill(sk_idx)
		await _wait_until_enemy_bar_drops(arena, en_hp1)
		var mid_pl: float = arena.pl_bar.value
		var mid_en: float = arena.en_bar.value
		check(
			mid_en < en_hp1 and mid_pl == pl_hp1,
			"turn 2 pre-switch: enemy dropped (%.0f->%.0f), player full (%.0f)" % [
				en_hp1, mid_en, mid_pl
			]
		)
		Settings.set_graphics_3d(false)
		check(find_all(arena.stage, "BattleStage3D").is_empty(), "2D: BattleStage3D removed")
		check(arena.pl_rig != null and arena.en_rig != null, "2D: TubbyRig nodes built")
		check(
			arena.pl_bar.value == mid_pl and arena.en_bar.value == mid_en,
			"mid-turn 3D->2D keeps display HP (pl %.0f==%.0f, en %.0f==%.0f)" % [
				arena.pl_bar.value, mid_pl, arena.en_bar.value, mid_en
			]
		)
		await frames(1)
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


func _prepare_deterministic_duel(arena) -> int:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var en: Dictionary = arena.en_team[arena.ei]
	pl["max"] = 200
	pl["hp"] = 200
	pl["status"] = ""
	pl["status_turns"] = 0
	pl["locked"] = -1
	pl["st"][4] = 999
	pl["p"]["pass"] = {"st": [], "u": [], "m": ""}
	en["max"] = 200
	en["hp"] = 200
	en["status"] = ""
	en["status_turns"] = 0
	en["locked"] = -1
	en["st"][4] = 10
	en["p"]["pass"] = {"st": [], "u": [], "m": ""}
	# Force clean 100%-acc attacking skills on enemy so it reliably answers after player hits.
	en["skills"] = [{"id": "hoof", "n": "Удар копытцем", "e": -1, "k": "p", "pw": 45, "acc": 100}]
	var sk_idx: int = _pick_priority_skill(arena)
	var pl_sk: Dictionary = (pl["skills"][sk_idx] as Dictionary).duplicate()
	pl_sk["k"] = "p"
	pl_sk["pw"] = 50
	pl_sk["acc"] = 100
	pl_sk["pri"] = 2
	pl_sk.erase("st")
	pl["skills"][sk_idx] = pl_sk
	arena._refresh_stage()
	arena._refresh_moves()
	return sk_idx


func _pick_priority_skill(arena) -> int:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var skills: Array = pl["skills"]
	for i in skills.size():
		if int(pl["locked"]) != i and int(skills[i].get("pri", 0)) > 0:
			return i
	return pick_skill(arena)


func _wait_until_enemy_bar_drops(arena, start_val: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 15000:
		if not is_instance_valid(arena) or not bool(arena.busy) or bool(arena.over):
			break
		if arena.en_bar.value < start_val:
			break
		await get_tree().process_frame


func _wait_idle(arena) -> void:
	var t0: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 20000:
		if not is_instance_valid(arena) or not bool(arena.busy) or bool(arena.over):
			break
		await get_tree().process_frame


func _shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
