extends "res://tests/test_case.gd"
## Stage 7 battle & FX unit tests:
## - GraphicsQuality.particle_scale() / particle_count() on PC vs phone across all qualities
## - BattleVFX3D burst & status-loop particle scaling + live quality refresh
## - FXManager 2D burst particle scaling
## - UltCutin custom-drawn streaks/sparks scaling
## - SkillButton / UltButton keyboard hints hidden on phones (Platform.is_phone())

const LEVELS: Array[String] = ["low", "medium", "high", "ultra"]
const SKILL_BTN_SCENE: PackedScene = preload("res://ui/battle/skill_button.tscn")


func test_particle_scale_and_count_all_qualities() -> void:
	var saved_q: String = Settings.quality
	for q: String in LEVELS:
		Settings.quality = q
		Platform.force_phone(false)
		var pc_sc: float = GraphicsQuality.particle_scale()
		near(pc_sc, GraphicsQuality.vfx_density(), 0.0001, "PC scale == vfx_density (%s)" % q)

		Platform.force_phone(true)
		var ph_sc: float = GraphicsQuality.particle_scale()
		near(ph_sc, pc_sc * 0.5, 0.0001, "phone scale == half PC (%s)" % q)

		for base: int in [1, 2, 10, 20, 40]:
			Platform.force_phone(false)
			var pc_n: int = GraphicsQuality.particle_count(base)
			Platform.force_phone(true)
			var ph_n: int = GraphicsQuality.particle_count(base)
			ok(pc_n >= 1 and ph_n >= 1, "min 1 particle (base=%d, q=%s)" % [base, q])
			ok(ph_n <= pc_n, "phone <= PC (base=%d, q=%s)" % [base, q])
			if base >= 20:
				var want_ph: int = maxi(1, roundi(float(base) * pc_sc * 0.5))
				eq(ph_n, want_ph, "phone exact half count (base=%d, q=%s)" % [base, q])
	Platform.clear_force()
	Settings.quality = saved_q


func test_battle_vfx_3d_pool_and_loops_scale_on_phone() -> void:
	var saved_q: String = Settings.quality
	var vfx := BattleVFX3D.new()
	add_child(vfx)
	for q: String in LEVELS:
		Settings.set_quality(q)
		Platform.force_phone(false)
		var pc_amt: int = _emit_and_read_amount(vfx, 24)
		Platform.force_phone(true)
		var ph_amt: int = _emit_and_read_amount(vfx, 24)
		eq(pc_amt, GraphicsQuality.particle_count(24) * 2 if q == "" else _pc_want(24, q),
			"BattleVFX3D PC burst (%s)" % q)
		eq(ph_amt, GraphicsQuality.particle_count(24), "BattleVFX3D phone burst (%s)" % q)
		ok(ph_amt < pc_amt, "BattleVFX3D phone < PC (%s)" % q)

	# Status loops scale on build AND refresh live on Settings.changed("quality").
	var anchor := Node3D.new()
	add_child(anchor)
	Settings.set_quality("high")
	Platform.force_phone(true)
	var loop_h: Node3D = vfx.status_loop(anchor, "burn")
	var loop_parts: Array[CPUParticles3D] = _child_particles_3d(loop_h)
	eq(loop_parts.size(), 2, "burn loop has 2 particle emitters")
	eq(loop_parts[0].amount, GraphicsQuality.particle_count(14), "burn flames halved on phone")
	eq(loop_parts[1].amount, GraphicsQuality.particle_count(10), "burn sparks halved on phone")

	Settings.set_quality("low")
	eq(
		loop_parts[0].amount,
		GraphicsQuality.particle_count(14),
		"burn flames refresh live on quality change"
	)
	eq(
		loop_parts[1].amount,
		GraphicsQuality.particle_count(10),
		"burn sparks refresh live on quality change"
	)

	vfx.stop_loop(loop_h)
	anchor.queue_free()
	vfx.queue_free()
	await get_tree().process_frame
	Platform.clear_force()
	Settings.quality = saved_q


func test_fx_manager_burst_scales_on_phone() -> void:
	var saved_q: String = Settings.quality
	var fxm := FXManager.new()
	add_child(fxm)
	for q: String in LEVELS:
		Settings.quality = q
		Platform.force_phone(false)
		fxm.burst(Vector2.ZERO, Color.WHITE, 26, 200.0)
		var pc_p: CPUParticles2D = fxm.get_child(fxm.get_child_count() - 1) as CPUParticles2D
		var pc_amt: int = pc_p.amount
		pc_p.queue_free()

		Platform.force_phone(true)
		fxm.burst(Vector2.ZERO, Color.WHITE, 26, 200.0)
		var ph_p: CPUParticles2D = fxm.get_child(fxm.get_child_count() - 1) as CPUParticles2D
		var ph_amt: int = ph_p.amount
		ph_p.queue_free()

		eq(pc_amt, _pc_want(26, q), "FXManager PC burst (%s)" % q)
		eq(ph_amt, GraphicsQuality.particle_count(26), "FXManager phone burst (%s)" % q)
		ok(ph_amt < pc_amt and ph_amt >= 1, "FXManager phone < PC (%s)" % q)
	fxm.queue_free()
	await get_tree().process_frame
	Platform.clear_force()
	Settings.quality = saved_q


func test_ult_cutin_streaks_and_sparks_scale_on_phone() -> void:
	var saved_q: String = Settings.quality
	var cutin := UltCutin.new()
	add_child(cutin)
	var ult: Dictionary = GameData.ULTS.get("8_9_4", {"n": "Галактическое Затмение"})
	for q: String in LEVELS:
		Settings.quality = q
		Platform.force_phone(false)
		cutin.play(ult, "8_9_4", "pl", 1.0)
		var pc_st: int = cutin._streaks.size()
		var pc_sp: int = cutin._sparks.size()

		Platform.force_phone(true)
		cutin.play(ult, "8_9_4", "pl", 1.0)
		var ph_st: int = cutin._streaks.size()
		var ph_sp: int = cutin._sparks.size()

		eq(pc_st, _pc_want(26, q), "UltCutin PC streaks (%s)" % q)
		eq(ph_st, GraphicsQuality.particle_count(26), "UltCutin phone streaks (%s)" % q)
		eq(pc_sp, _pc_want(14, q), "UltCutin PC sparks (%s)" % q)
		eq(ph_sp, GraphicsQuality.particle_count(14), "UltCutin phone sparks (%s)" % q)
		ok(ph_st < pc_st and ph_sp < pc_sp, "UltCutin phone < PC (%s)" % q)
	cutin.stop()
	cutin.queue_free()
	await get_tree().process_frame
	Platform.clear_force()
	Settings.quality = saved_q


func test_key_hints_respect_platform_is_phone() -> void:
	var pl: Dictionary = BattleRules.make_fighter(founder(0), false)
	var en: Dictionary = BattleRules.make_fighter(founder(1), false)
	var sk: Dictionary = (pl["skills"] as Array)[0]

	var sbtn: SkillButton = SKILL_BTN_SCENE.instantiate() as SkillButton
	add_child(sbtn)
	sbtn.set_compact(false)
	Platform.force_phone(false)
	sbtn.bind_skill(sk, 0, pl, en, {"locked": false, "busy": false})
	ok(sbtn.key_badge.visible, "PC SkillButton shows key badge")
	ok(sbtn.tooltip_text.find("Клавиша: 1") != -1, "PC SkillButton tooltip mentions hotkey")

	Platform.force_phone(true)
	sbtn.bind_skill(sk, 0, pl, en, {"locked": false, "busy": false})
	ok(not sbtn.key_badge.visible, "phone SkillButton hides key badge")
	ok(sbtn.tooltip_text.find("Клавиша") == -1, "phone SkillButton tooltip hides hotkey")

	var ubtn := UltButton.new()
	add_child(ubtn)
	ubtn.set_compact(false)
	Platform.force_phone(false)
	ubtn.update_state("", "Тест", 1.0, true, Color.GOLD)
	ok(ubtn._badge_lbl.visible and ubtn._badge_lbl.text == "Q", "PC UltButton shows Q badge")

	Platform.force_phone(true)
	ubtn.update_state("", "Тест", 1.0, true, Color.GOLD)
	ok(not ubtn._badge_lbl.visible, "phone UltButton hides Q badge")

	sbtn.queue_free()
	ubtn.queue_free()
	await get_tree().process_frame
	Platform.clear_force()


func _pc_want(base: int, q: String) -> int:
	var prev_q: String = Settings.quality
	Settings.quality = q
	Platform.force_phone(false)
	var val: int = GraphicsQuality.particle_count(base)
	Platform.force_phone(true)
	Settings.quality = prev_q
	return val


func _emit_and_read_amount(vfx: BattleVFX3D, base_amt: int) -> int:
	# Clear active slots so budget never caps this single burst.
	vfx.fx.step(10.0)
	vfx.fx.emit_burst(
		Vector3.ZERO, "star", Color.WHITE, Color.GOLD, Vector3(float(base_amt), 0.5, 0.9),
		Vector4(0.2, 0.3, 1.0, 2.0), Vector3.UP, Vector3.ZERO,
		Vector4(90.0, 0.2, 0.0, 0.0), BattleVFX3D.F_ADD
	)
	var live: int = vfx.fx.live_particles()
	vfx.fx.step(10.0)
	return live


func _child_particles_3d(node: Node) -> Array[CPUParticles3D]:
	var out: Array[CPUParticles3D] = []
	for ch: Node in node.get_children():
		if ch is CPUParticles3D:
			out.append(ch as CPUParticles3D)
	return out
