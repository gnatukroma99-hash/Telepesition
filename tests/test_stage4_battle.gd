extends "res://tests/test_case.gd"
## Stage 4 battle tests: beat timing constants, hitstop 70/120 ms scaling with Engine.time_scale,
## magic skill coverage for all 10 elements, VBox-decoupled shake wrapper, reserve platforms,
## KO -> enter transition, and level-up happy celebration while still on screen.


func _stage() -> BattleStage3D:
	var st := BattleStage3D.new()
	add_child(st)
	st.position = Vector2(20, 120)
	st.size = Vector2(1240, 420)
	return st


func _teams(st: BattleStage3D) -> void:
	var pl: Array = [founder(0), founder(1), founder(2)]
	var en: Array = [founder(9), founder(8), founder(7)]
	st.setup_battle(pl, en, 0, 0)


func _wait_wall(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout


func test_beat_constants_and_hitstop_70_120() -> void:
	ok(is_equal_approx(BattleChoreo3D.WINDUP_DUR, 0.12), "wind-up is 0.12 s")
	ok(is_equal_approx(BattleChoreo3D.DASH_DUR, 0.08), "dash is 0.08 s")
	ok(is_equal_approx(BattleChoreo3D.RETURN_DUR, 0.25), "return is 0.25 s")
	ok(is_equal_approx(BattleChoreo3D.HIT_FLASH_DUR, 0.08), "hit flash is 0.08 s")
	ok(is_equal_approx(BattleChoreo3D.HIT_KNOCKBACK_DUR, 0.06), "hit knockback is 0.06 s")
	ok(is_equal_approx(BattleChoreo3D.HIT_RECOVER_DUR, 0.20), "hit recover is 0.20 s")
	ok(is_equal_approx(BattleChoreo3D.hitstop_duration(false), 0.070), "normal hitstop is 70 ms")
	ok(is_equal_approx(BattleChoreo3D.hitstop_duration(true), 0.120), "crit hitstop is 120 ms")

	Engine.time_scale = 1.0
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait_wall(0.08)

	var d_norm: float = st.play_attack("pl", skill("hoof"), "hit", false, false)
	await _wait_wall(d_norm + 0.14)
	ok(
		absf(st.last_hitstop_dur() - 0.070) < 0.008,
		"3D normal hitstop recorded ~70 ms (got %.4f)" % st.last_hitstop_dur()
	)
	await _wait_wall(st.impact_recover_time() + 0.12)
	ok(is_equal_approx(Engine.time_scale, 1.0), "time_scale restored after normal hit")

	var d_crit: float = st.play_attack("pl", skill("hoof"), "hit", true, true)
	await _wait_wall(d_crit + 0.18)
	ok(
		absf(st.last_hitstop_dur() - 0.120) < 0.008,
		"3D crit hitstop recorded ~120 ms (got %.4f)" % st.last_hitstop_dur()
	)
	await _wait_wall(st.impact_recover_time() + 0.12)
	ok(is_equal_approx(Engine.time_scale, 1.0), "time_scale restored after crit hit")
	st.queue_free()


func test_hitstop_and_beats_scale_with_time_scale() -> void:
	Engine.time_scale = 1.0
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait_wall(0.08)

	var t0: int = Time.get_ticks_msec()
	var d1: float = st.play_attack("pl", skill("hoof"), "hit", true, true)
	await get_tree().create_timer(d1 + st.impact_recover_time()).timeout
	var wall_1x: int = Time.get_ticks_msec() - t0
	var hs_1x: float = st.last_hitstop_dur()
	await _wait_wall(0.15)

	Engine.time_scale = 2.0
	var t1: int = Time.get_ticks_msec()
	var d2: float = st.play_attack("pl", skill("hoof"), "hit", true, true)
	await get_tree().create_timer(d2 + st.impact_recover_time()).timeout
	var wall_2x: int = Time.get_ticks_msec() - t1
	var hs_2x: float = st.last_hitstop_dur()
	await _wait_wall(0.12)

	ok(
		hs_2x < hs_1x * 0.65 and absf(hs_2x - 0.060) < 0.008,
		"crit hitstop scales with Engine.time_scale=2.0 (%.4f -> %.4f)" % [hs_1x, hs_2x]
	)
	ok(
		wall_2x < int(float(wall_1x) * 0.78),
		"beat wall duration scales with time_scale=2.0 (%d ms vs %d ms)" % [wall_2x, wall_1x]
	)
	ok(
		is_equal_approx(Engine.time_scale, 2.0),
		"hitstop restores saved Engine.time_scale=2.0 (got %.2f)" % Engine.time_scale
	)
	Engine.time_scale = 1.0
	st.queue_free()


func test_magic_skills_cover_every_element() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait_wall(0.06)
	var vfx: BattleVFX3D = st.vfx_3d()
	ok(vfx != null, "BattleStage3D has BattleVFX3D")
	for e in range(GameData.ELEMENTS.size()):
		var sk: Dictionary = {"id": "custom_magic_%d" % e, "n": "Магия", "e": e, "k": "m", "pw": 80}
		for s_v in GameData.SKILLS:
			var s_d: Dictionary = s_v
			if int(s_d.get("e", -1)) == e and str(s_d.get("k", "")) == "m":
				sk = s_d
				break
		var d: float = st.play_attack("pl", sk, "hit", false, false)
		ok(d > 0.1 and d < 1.2, "element %d magic (%s) duration %.2f s" % [e, str(sk["id"]), d])
		if vfx != null:
			vfx.skill_effect(
				str(sk["id"]), e, Vector3(-1.5, 0.7, 0.6), Vector3(1.5, 0.7, -0.6), 0.28
			)
			vfx.impact(Vector3(1.5, 0.7, -0.6), e, 1)
			ok(vfx.active_count() > 0, "element %d spawns active VFX" % e)
	st.queue_free()
	Engine.time_scale = 1.0


func test_shake_wrapper_decoupled_from_vbox() -> void:
	var fx := FXManager.new()
	add_child(fx)
	var arena := BattleArena.new()
	arena.size = Vector2(1240, 720)
	add_child(arena)
	arena.init_arena(fx)
	await get_tree().process_frame
	await get_tree().process_frame

	ok(is_instance_valid(arena.stage_host), "arena has stage_host container child")
	ok(is_instance_valid(arena.stage), "arena has stage wrapper")
	ok(arena.stage_host.get_parent() == arena, "stage_host is child of BattleArena VBox")
	ok(arena.stage.get_parent() == arena.stage_host, "stage wrapper is child of stage_host")
	ok(
		not (arena.stage.get_parent() is Container),
		"stage wrapper parent is plain Control (NOT a Container)"
	)
	var offset := Vector2(11.0, -7.0)
	arena.stage.position = offset
	arena.queue_sort()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(
		arena.stage.position.is_equal_approx(offset),
		"VBox layout does not overwrite stage shake offset (got %s)" % arena.stage.position
	)
	arena.queue_free()
	fx.queue_free()


func test_edge_reserves_smaller_than_active_and_platforms_consistent() -> void:
	var st: BattleStage3D = _stage()
	await get_tree().process_frame
	_teams(st)
	await _wait_wall(0.08)

	for side: String in ["pl", "en"]:
		var act_r: Rect2 = st.overview_fighter_rect(side)
		ok(act_r.size.y > 20.0, "%s active rect valid (h=%.1f)" % [side, act_r.size.y])
		for idx: int in [1, 2]:
			var res_r: Rect2 = st._overview_slot_rect(side, idx)
			var ratio: float = res_r.size.y / maxf(1.0, act_r.size.y)
			ok(
				ratio <= 0.82,
				"%s reserve %d clearly smaller than active (ratio=%.2f <= 0.82)" % [side, idx, ratio]
			)
			var pad: Node = st.world_3d().find_child("platform_%s_%d" % [side, idx], true, false)
			if pad is Node3D:
				var p3: Node3D = pad as Node3D
				var want: Vector3 = BattleStage3D.SLOTS[side][idx]
				var dist_xz: float = Vector2(p3.position.x, p3.position.z).distance_to(
					Vector2(want.x, want.z)
				)
				ok(
					dist_xz < 0.02 and is_equal_approx(p3.position.y, BattleStage3D.PLATFORM_TOP),
					"platform_%s_%d matches slot (dist=%.3f, y=%.2f)" % [side, idx, dist_xz, p3.position.y]
				)
	st.queue_free()


func test_ko_enter_and_level_up_happy_on_screen() -> void:
	Engine.time_scale = 1.0
	var saved_auto: bool = GameData.afk.auto_battle
	GameData.afk.auto_battle = false
	var fx := FXManager.new()
	add_child(fx)
	var arena := BattleArena.new()
	arena.size = Vector2(1240, 720)
	add_child(arena)
	arena.init_arena(fx)
	await get_tree().process_frame

	var pl_units: Array = GameData.team_units()
	pl_units[0]["lvl"] = 20
	var en_unit: Dictionary = founder(9)
	en_unit["lvl"] = 1
	arena.start_battle(pl_units, [en_unit], false, 0)
	arena.en_team[0]["hp"] = 1
	arena.en_team[0]["skills"] = [skill("hoof")]
	await get_tree().process_frame

	var done_info: Dictionary = {"count": 0, "won": false}
	arena.battle_finished.connect(func(w: bool, _rw: int) -> void:
		done_info["count"] = int(done_info["count"]) + 1
		done_info["won"] = w
	)
	var sure_idx: int = 0
	var skills: Array = arena.pl_team[0]["skills"]
	for i in skills.size():
		if str((skills[i] as Dictionary).get("id", "")) == "hoof":
			sure_idx = i
			break
	arena._on_player_skill(sure_idx)

	var saw_celeb_on_screen: bool = false
	var t0: int = Time.get_ticks_msec()
	while not arena.over and Time.get_ticks_msec() - t0 < 8000:
		if arena._celebrating and arena.visible and not arena.over:
			saw_celeb_on_screen = true
		await get_tree().process_frame
	ok(saw_celeb_on_screen, "victory celebration plays while arena/fighter is still on screen")
	ok(arena.over, "battle finished cleanly after celebration")
	eq(int(done_info["count"]), 1, "battle_finished emitted once")
	ok(bool(done_info["won"]), "player won the battle")
	ok(bool(arena.last_result.get("first_clear", false)), "campaign win records first_clear")
	ok(
		not (arena.last_result.get("reward", {}) as Dictionary).is_empty(),
		"campaign win grants reward"
	)
	ok(is_equal_approx(Engine.time_scale, 1.0), "time_scale restored after celebration")

	GameData.afk.auto_battle = saved_auto
	arena.queue_free()
	fx.queue_free()


func test_2d_beats_hitstop_gaze_status_and_ko_enter() -> void:
	var saved_3d: bool = Settings.graphics_3d
	Engine.time_scale = 1.0
	Settings.set_graphics_3d(false)
	var fx := FXManager.new()
	add_child(fx)
	var arena := BattleArena.new()
	arena.size = Vector2(1240, 720)
	add_child(arena)
	arena.init_arena(fx)
	await get_tree().process_frame
	arena.start_battle([founder(0), founder(1)], [founder(9), founder(8)], true, -1)
	await get_tree().process_frame
	await get_tree().process_frame

	ok(is_instance_valid(arena.pl_rig) and is_instance_valid(arena.en_rig), "2D rigs created")
	ok(arena._presenter != null, "arena has BattlePresenter")
	arena.pl_team[0]["status"] = "burn"
	arena.en_team[0]["status"] = "freeze"
	arena._refresh_stage()
	await get_tree().process_frame
	arena.pl_team[0]["status"] = ""
	arena.en_team[0]["status"] = ""
	arena._refresh_stage()

	# Normal 2D physical hit -> 70 ms hitstop, trauma added, floating number + element burst
	arena._disp_hp = {"pl": int(arena.pl_team[0]["hp"]), "en": int(arena.en_team[0]["hp"])}
	arena._disp_energy = {"pl": 0, "en": 0}
	arena._presenting = true
	var ev_norm: Dictionary = {
		"type": "hit", "actor": "pl", "target": "en", "dmg": 14,
		"crit": false, "mult": 1.0, "skill_e": 0, "text": "Удар!",
	}
	var ok_norm: bool = await arena._presenter._present_hit(ev_norm, skill("fire_hit"))
	ok(ok_norm, "2D normal hit completes cleanly")
	ok(
		absf(arena._presenter.last_2d_hitstop_dur - 0.070) < 0.008,
		"2D normal hitstop is 70 ms (got %.4f)" % arena._presenter.last_2d_hitstop_dur
	)
	ok(fx.get_active_numbers().size() > 0, "2D hit spawned camera-anchored FloatingNumber")

	# Crit 2D magic hit -> 120 ms hitstop + crit caption + trauma
	var ev_crit: Dictionary = {
		"type": "hit", "actor": "pl", "target": "en", "dmg": 32,
		"crit": true, "mult": 2.0, "skill_e": 3, "text": "Крит!",
	}
	var ok_crit: bool = await arena._presenter._present_hit(ev_crit, skill("bolt_hit"))
	ok(ok_crit, "2D crit magic hit completes cleanly")
	ok(
		absf(arena._presenter.last_2d_hitstop_dur - 0.120) < 0.008,
		"2D crit hitstop is 120 ms (got %.4f)" % arena._presenter.last_2d_hitstop_dur
	)
	var saw_crit_cap: bool = false
	for fn: FloatingNumber in fx.get_active_numbers():
		if fn.get_caption_text() == "Крит!":
			saw_crit_cap = true
	ok(saw_crit_cap, "crit FloatingNumber shows 'Крит!' caption")

	# KO followed by swap -> next 2D fighter enters via play_enter
	arena.en_team[0]["hp"] = 0
	var ko_ok: bool = await arena._presenter.play_kos()
	ok(ko_ok, "2D play_kos completes cleanly")
	arena.ei = 1
	var sw_ok: bool = await arena._presenter.play_swaps(
		[{"side": "en", "text": "Выходит запасной!"}]
	)
	ok(sw_ok, "2D play_swaps completes cleanly with play_enter")
	eq(arena.en_rig.data, arena.en_team[1]["p"], "2D enemy rig switched to next fighter")

	arena.queue_free()
	fx.queue_free()
	Settings.set_graphics_3d(saved_3d)


func test_numbers_anchored_trauma_and_mega_cutin_awaited() -> void:
	var saved_3d: bool = Settings.graphics_3d
	Engine.time_scale = 1.0
	Settings.set_graphics_3d(true)
	var fx := FXManager.new()
	add_child(fx)
	var arena := BattleArena.new()
	arena.size = Vector2(1240, 720)
	add_child(arena)
	arena.init_arena(fx)
	await get_tree().process_frame
	arena.start_battle(
		[GameData.make_supreme_demo("8_9_4")],
		[GameData.make_supreme_demo("0_8_4")],
		true, -1
	)
	await get_tree().process_frame
	await get_tree().process_frame

	# 1) FloatingNumber tracks moving 3D camera via live anchor Callable
	arena._presenter.pop_num("en", "-25", "effective", true)
	await get_tree().process_frame
	var nums: Array[FloatingNumber] = fx.get_active_numbers()
	ok(nums.size() == 1, "pop_num spawned 1 FloatingNumber (got %d)" % nums.size())
	if nums.size() == 1:
		var fn: FloatingNumber = nums[0]
		eq(fn.get_caption_text(), "Эффективно!", "effective hit caption is 'Эффективно!'")
		var pt0: Vector2 = fn.last_anchor
		var cam: BattleCamera3D = arena.stage_3d.camera_3d()
		cam.snap_to(Vector3(2.2, 2.1, 4.4), Vector3(0.5, 0.7, -0.5), 34.0, "impact")
		await get_tree().process_frame
		await get_tree().process_frame
		var pt1: Vector2 = fn.last_anchor
		ok(
			pt0.distance_to(pt1) > 15.0,
			"FloatingNumber anchor follows moving 3D camera (moved %.1f px)" % pt0.distance_to(pt1)
		)

	# 2) Trauma shakes arena.stage (plain wrapper) and decays back to zero
	var saved_reduce: bool = Settings.reduce_shake
	Settings.set_reduce_shake(false)
	arena._presenter.add_hit_trauma("en", 120, true, true)
	ok(fx.get_trauma() > 0.15, "add_hit_trauma sets FXManager trauma (%.2f)" % fx.get_trauma())
	await get_tree().process_frame
	await get_tree().process_frame
	ok(
		fx.get_shake_offset().length() > 0.05,
		"trauma shakes stage wrapper (offset=%s)" % fx.get_shake_offset()
	)
	Settings.set_reduce_shake(saved_reduce)

	# 3) Mega cut-in is awaited by BattlePresenter before returning
	var t0: int = Time.get_ticks_msec()
	var mega_ev: Dictionary = {
		"type": "mega", "id": "m_immortal", "actor": "pl", "target": "en",
		"text": "Бессмертный Кошмар!",
	}
	var mega_ok: bool = await arena._presenter._present_mega(mega_ev, skill("hoof"))
	var mega_ms: int = Time.get_ticks_msec() - t0
	ok(mega_ok, "_present_mega completes cleanly")
	ok(
		mega_ms >= 900,
		"battle awaits FXManager.play_mega_cutin before continuing (%d ms)" % mega_ms
	)

	arena.abort_battle()
	arena.queue_free()
	fx.queue_free()
	Settings.set_graphics_3d(saved_3d)
