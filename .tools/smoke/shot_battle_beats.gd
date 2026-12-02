extends "res://__smoke/smoke_base.gd"
## Stage 4 battle beats visual check (real renderer):
## Phase 1 (3D): day/night overview (edge reserves + platforms), physical beat sequence
## (wind-up, dash, impact, hit reaction, return), magic projectiles (leaf, shadow, star, water),
## KO + enter swap, and level-up happy jump while fighter is still on screen.

var out_dir: String = ""
var main


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_graphics_3d(true)
	Settings.set_battle_speed(1)
	GameData.night_mode = false
	main = await spawn_main()
	main._apply_sky()
	main._show_tab("arena")
	await frames(3)
	var arena_scr: Node = main.get_screen("arena")
	if arena_scr != null and arena_scr.has_method("start_normal_battle"):
		arena_scr.call("start_normal_battle")
	await wait(1.8)
	var arena: BattleArena = main.arena as BattleArena
	if arena == null:
		check(false, "arena opened for shot_battle_beats")
		finish()
		return
	await shot("beats_3d_overview_day")
	main._toggle_night()
	await wait(0.8)
	await shot("beats_3d_overview_night")
	main._toggle_night()
	await wait(0.6)

	# 1) Physical attack beats: wind-up -> dash -> impact -> hit reaction -> return
	var st: BattleStage3D = arena.stage_3d
	if st != null:
		var hoof: Dictionary = _find_skill("hoof")
		st.play_attack("pl", hoof, "hit", true, true)
		await wait(0.08)
		await shot("beats_3d_windup")
		await wait(0.65)

		st.play_attack("pl", hoof, "hit", true, true)
		await wait(0.16)
		await shot("beats_3d_dash")
		await wait(0.65)

		st.play_attack("pl", hoof, "hit", true, true)
		await wait(0.21)
		await shot("beats_3d_impact")
		await wait(0.12)
		await shot("beats_3d_hit_react")
		await wait(0.14)
		await shot("beats_3d_return")
		await wait(0.55)

		# 2) Magic projectiles/beams across elements
		for sk_id: String in ["leaf_hit", "shadow_hit", "star_hit", "light_hit"]:
			st.play_attack("pl", _find_skill(sk_id), "hit", false, false)
			await wait(0.36)
			await shot("beats_3d_magic_" + sk_id)
			await wait(0.75)

		# 3) KO + next fighter enter
		st.play_ko("en")
		await wait(0.48)
		await shot("beats_3d_ko")
		await wait(0.55)
		st.set_active("en", 1)
		await wait(0.24)
		await shot("beats_3d_enter")
		await wait(0.75)

	# 4) 3D numbers following the moving camera
	if st != null:
		var cam: BattleCamera3D = st.camera_3d()
		cam.play_impact_shot("en", true, 1.0)
		await wait(0.16)
		arena._presenter.pop_num("en", "-42!", "crit", true)
		await frames(2)
		await shot("beats_3d_num_cam1")
		cam.play_overview(0.28)
		await wait(0.32)
		await shot("beats_3d_num_cam2")
		await wait(0.65)

	# 5) Victory + level-up happy jump while fighter is still on screen
	await _level_up_shot()

	# 6) Real-battle Mega-Passive cut-in (Supreme Legend art + slanted stripe)
	await _mega_cutin_shot()

	# 7) 2D mode beat sequences (wind-up, dash, impact, return, magic, KO, enter, status)
	await _shots_2d()
	Settings.set_graphics_3d(true)
	finish()


func _mega_cutin_shot() -> void:
	main._start_practice("0_8_4")
	await wait(1.5)
	var arena: BattleArena = main.arena as BattleArena
	if arena == null:
		return
	var mega_ev: Dictionary = {
		"type": "mega", "id": "m_immortal", "actor": "en", "target": "pl",
		"text": "Бессмертный Кошмар!",
	}
	arena._presenter._present_mega(mega_ev, _find_skill("hoof"))
	await wait(0.48)
	await shot("beats_mega_cutin_3d")
	await wait(1.0)


func _shots_2d() -> void:
	Settings.set_graphics_3d(false)
	var pl_units: Array = GameData.team_units()
	var en_units: Array = [
		GameData.make_founder_instance(GameData.FOUNDERS[9]),
		GameData.make_founder_instance(GameData.FOUNDERS[8]),
	]
	main._clear_content()
	main.current_tab = "arena"
	main._launch_arena_battle(pl_units, en_units, true, -1)
	await wait(0.4)
	var arena: BattleArena = main.arena as BattleArena
	if arena == null or not is_instance_valid(arena.pl_rig) or not is_instance_valid(arena.en_rig):
		return

	# 2D physical beats: wind-up -> dash -> impact (white flash + element burst + number) -> return
	arena.pl_rig.play_attack(true)
	await wait(0.09)
	await shot("beats_2d_windup")
	await wait(0.08)
	await shot("beats_2d_dash")
	await wait(0.04)
	arena.en_rig.play_hit(-1.0)
	arena._presenter.burst_2d_element("en", 0)
	arena._presenter.pop_num("en", "-34!", "crit", true)
	await wait(0.03)
	await shot("beats_2d_impact")
	await wait(0.11)
	arena.pl_rig.finish_attack()
	await wait(0.10)
	await shot("beats_2d_return")
	await wait(0.45)

	# 2D magic projectile (outlined element orb)
	arena._presenter._launch_magic_2d("pl", "en", "water_hit", 1, false)
	await wait(0.10)
	await shot("beats_2d_magic_proj")
	await wait(0.35)

	# 2D status looks (burn on player, freeze on enemy)
	arena.pl_team[0]["status"] = "burn"
	arena.en_team[0]["status"] = "freeze"
	arena._refresh_stage()
	await wait(0.25)
	await shot("beats_2d_status")
	arena.pl_team[0]["status"] = ""
	arena.en_team[0]["status"] = ""
	arena._refresh_stage()

	# 2D KO + enter from outer side
	arena.en_rig.play_ko()
	await wait(0.38)
	await shot("beats_2d_ko")
	await wait(0.55)
	arena.ei = 1
	arena._refresh_stage()
	arena.en_rig.play_enter(1.0)
	await wait(0.14)
	await shot("beats_2d_enter")
	await wait(0.35)


func _level_up_shot() -> void:
	var pl_units: Array = GameData.team_units()
	if not pl_units.is_empty():
		var hero: Dictionary = pl_units[0]
		hero["xp"] = GameData.xp_to_next(int(hero["lvl"])) - 1
	var en_u: Dictionary = GameData.make_founder_instance(GameData.FOUNDERS[9])
	en_u["lvl"] = 12
	main._clear_content()
	main.current_tab = "arena"
	main._launch_arena_battle(pl_units, [en_u], false, -1)
	await wait(1.5)
	var arena: BattleArena = main.arena as BattleArena
	if arena == null:
		return
	arena.en_team[0]["hp"] = 1
	arena.en_team[0]["sp"] = 1
	arena.en_team[0]["skills"] = [_find_skill("hoof")]
	var sure_idx: int = 0
	var skills: Array = arena.pl_team[0]["skills"]
	for i in skills.size():
		if str((skills[i] as Dictionary).get("id", "")) == "hoof":
			sure_idx = i
			break
	arena._on_player_skill(sure_idx)
	var t0: int = Time.get_ticks_msec()
	while not arena._celebrating and not arena.over and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	await wait(0.28)
	await shot("beats_3d_levelup")
	while not arena.over and Time.get_ticks_msec() - t0 < 10000:
		await get_tree().process_frame


func _find_skill(sk_id: String) -> Dictionary:
	for s_v in GameData.SKILLS:
		var s: Dictionary = s_v
		if str(s["id"]) == sk_id:
			return s
	return GameData.SKILLS[0]


func shot(shot_name: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
