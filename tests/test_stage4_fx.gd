extends "res://tests/test_case.gd"
## Stage 4 Agent E unit tests:
## - Floating numbers: non-overlapping stacking, live anchor Callable tracking, Russian labels
## - Trauma shake: 0..1 clamp, quadratic noise offset, decay ~1.5/s, Settings.shake_scale()
## - Mega-passive cut-in: strict FIFO queue with no overlap, mouse_filter IGNORE everywhere
## - Particle presets: all 10 elements have cached soft textures, color_ramp->alpha 0,
##   scale_amount_curve, GraphicsQuality.particle_count(), and CPUParticles2D pool reuse
## - HP plates: smooth 0.35 s decrease, 0.4 s delayed ghost catch-up, >50/>25/<=25 thresholds,
##   <25 % pulse, heal green flash + smooth rise
## - Custard currency: 0.5 s count-up + UiFx.fly_custard arc & landing count-up

const HP_PLATE_SCENE: PackedScene = preload("res://ui/battle/hp_plate.tscn")
const TOP_BAR_SCENE: PackedScene = preload("res://ui/top_bar.tscn")


func test_number_stacking_and_live_anchor() -> void:
	var fxm := FXManager.new()
	fxm.size = Vector2(1280.0, 820.0)
	add_child(fxm)
	await get_tree().process_frame

	var anchor_state: Dictionary = {"pos": Vector2(420.0, 360.0)}
	var anchor_fn := func() -> Vector2: return anchor_state["pos"] as Vector2

	var samples: Array = [
		["-42", "damage", false],
		["-118", "crit", true],
		["+35", "heal", false],
		["", "miss", false],
		["-84", "effective", true],
		["-16", "weak", false],
		["Ожог", "status", false],
	]
	for item: Array in samples:
		fxm.pop_number(anchor_fn, str(item[0]), str(item[1]), bool(item[2]))

	var active: Array[FloatingNumber] = fxm.get_active_numbers()
	eq(active.size(), samples.size(), "all 7 floating numbers active")

	# Verify Russian labels on crit / miss / effective / weak
	var caps_and_texts: Array[String] = []
	for n: FloatingNumber in active:
		caps_and_texts.append(n.get_caption_text() + "|" + n.get_main_text())
	var joined: String = " ; ".join(caps_and_texts)
	ok(joined.find("Крит!") != -1, "crit shows «Крит!» label (%s)" % joined)
	ok(joined.find("Эффективно!") != -1, "effective shows «Эффективно!» label (%s)" % joined)
	ok(joined.find("Слабо…") != -1, "weak shows «Слабо…» label (%s)" % joined)
	ok(joined.find("Промах") != -1, "miss shows «Промах» label (%s)" % joined)

	# Verify scale hierarchy: crit > effective > damage > weak, all >= 20 px at 1280x820
	var by_kind: Dictionary = {}
	for n: FloatingNumber in active:
		by_kind[n.kind] = n.base_scale
	ok(
		float(by_kind["crit"]) > float(by_kind["effective"])
		and float(by_kind["effective"]) > float(by_kind["damage"])
		and float(by_kind["damage"]) > float(by_kind["weak"]),
		"scale hierarchy crit > effective > damage > weak (%s)" % str(by_kind)
	)
	for min_k: String in ["weak", "heal", "miss", "status"]:
		var px: float = float(by_kind[min_k]) * float(UiTokens.FS_BODY)
		ok(px >= 20.0, "%s effective size >= 20 px (got %.1f)" % [min_k, px])

	# Verify ZERO pairwise overlap immediately and after stepping
	_assert_no_overlap(active, "initial spawn")
	for _step_i in range(6):
		fxm._process(0.05)
	_assert_no_overlap(active, "after 0.30 s rise")

	# Verify live anchor following when the camera moves
	var before_x: float = active[0].position.x
	anchor_state["pos"] = Vector2(620.0, 360.0)
	fxm._process(0.016)
	var dx: float = active[0].position.x - before_x
	near(dx, 200.0, 2.0, "floating number follows moving anchor Callable")

	# Let numbers finish and verify pool reuse
	var pool_before: int = fxm.get_child_count()
	for _done_i in range(25):
		fxm._process(0.05)
	eq(fxm.get_active_numbers().size(), 0, "numbers deactivate after lifetime")
	fxm.pop_number(anchor_fn, "-50", "damage", false)
	eq(fxm.get_child_count(), pool_before, "floating number pool reuses existing nodes")

	fxm.queue_free()
	await get_tree().process_frame


func test_trauma_decay_and_shake_scale() -> void:
	var saved_reduce: bool = Settings.reduce_shake
	var fxm := FXManager.new()
	var wrapper := Control.new()
	wrapper.position = Vector2(100.0, 50.0)
	add_child(wrapper)
	add_child(fxm)
	await get_tree().process_frame

	fxm.set_shake_target(wrapper)
	Settings.reduce_shake = false
	fxm.add_trauma(0.7)
	fxm.add_trauma(0.7)
	near(fxm.get_trauma(), 1.0, 0.001, "trauma clamps to 1.0")

	var peak_full: float = 0.0
	for _i in range(12):
		fxm._process(0.02)
		peak_full = maxf(peak_full, (wrapper.position - Vector2(100.0, 50.0)).length())
	ok(peak_full > 1.0, "full shake moves wrapper (peak=%.2f)" % peak_full)

	# Decay rate ~1.5/s: after 0.24 s from 1.0, trauma should be ~0.64
	near(fxm.get_trauma(), 1.0 - 1.5 * 0.24, 0.03, "trauma decays at ~1.5/s")

	# Drain completely and verify exact base position restored
	for _j in range(40):
		fxm._process(0.05)
	near(fxm.get_trauma(), 0.0, 0.0001, "trauma decays to 0")
	near(wrapper.position.x, 100.0, 0.01, "wrapper X restored after trauma decay")
	near(wrapper.position.y, 50.0, 0.01, "wrapper Y restored after trauma decay")

	# Compare full vs reduced shake_scale on identical time step
	Settings.reduce_shake = true
	fxm.add_trauma(1.0)
	var peak_reduced: float = 0.0
	for _k in range(12):
		fxm._process(0.02)
		peak_reduced = maxf(peak_reduced, (wrapper.position - Vector2(100.0, 50.0)).length())
	ok(
		peak_reduced < peak_full * 0.65,
		"reduce_shake scales down offset (%.2f < %.2f)" % [peak_reduced, peak_full]
	)

	Settings.reduce_shake = saved_reduce
	fxm.queue_free()
	wrapper.queue_free()
	await get_tree().process_frame


func test_mega_cutin_queue_order() -> void:
	var fxm := FXManager.new()
	fxm.size = Vector2(1280.0, 820.0)
	add_child(fxm)
	await get_tree().process_frame

	var log: Array[String] = []
	var p1: Dictionary = GameData.make_supreme_demo("0_8_4")
	var p2: Dictionary = founder(1)

	var runner1 := func() -> void:
		await fxm.play_mega_cutin("pl", p1, "Пассивка Первая", Color("#f59e0b"))
		log.append("first_done")
	var runner2 := func() -> void:
		await fxm.play_mega_cutin("en", p2, "Пассивка Вторая", Color("#3b82f6"))
		log.append("second_done")

	runner1.call()
	runner2.call()
	await get_tree().process_frame

	var cutin: MegaCutin = fxm.get_mega_cutin()
	ok(cutin != null and cutin.is_active(), "first mega cut-in is active")
	if cutin != null:
		eq(cutin.get_title(), "Пассивка Первая", "first queued cut-in plays first")
		eq(cutin.get_from_side(), "pl", "first cut-in comes from pl")
		_assert_all_mouse_ignore(cutin)

	# Drive cut-in 1 to completion (1.20 s)
	for _a in range(14):
		cutin._process(0.10)
	await get_tree().process_frame
	eq(log.size(), 1, "only first cut-in completed after 1.4 s")
	if log.size() == 1:
		eq(log[0], "first_done", "first ticket completed first")
	ok(cutin.is_active(), "second cut-in started after first finished")
	eq(cutin.get_title(), "Пассивка Вторая", "second queued cut-in now playing")
	eq(cutin.get_from_side(), "en", "second cut-in comes from en")

	# Drive cut-in 2 to completion
	for _b in range(14):
		cutin._process(0.10)
	await get_tree().process_frame
	eq(log.size(), 2, "both cut-ins completed in order")
	if log.size() == 2:
		eq(log[1], "second_done", "second ticket completed second")
	ok(not cutin.is_active(), "cut-in inactive after queue drains")

	fxm.queue_free()
	await get_tree().process_frame


func test_element_presets_and_pool_reuse() -> void:
	var saved_q: String = Settings.quality
	var fxm := FXManager.new()
	add_child(fxm)
	await get_tree().process_frame

	var seen_tex: Dictionary = {}
	Platform.force_phone(false)
	Settings.quality = "high"

	for el in range(10):
		var preset: Dictionary = ParticlePresets.get_preset(el)
		fxm.burst_element(Vector2(100.0 + float(el) * 40.0, 200.0), el)
		var p: CPUParticles2D = fxm.get_child(fxm.get_child_count() - 1) as CPUParticles2D
		ok(p != null, "burst_element(%d) spawns/reuses CPUParticles2D" % el)
		if p != null:
			ok(p.texture != null, "element %d has procedural texture" % el)
			if p.texture != null:
				seen_tex[p.texture.get_instance_id()] = true
			ok(p.color_ramp != null, "element %d has color_ramp" % el)
			if p.color_ramp != null:
				var end_col: Color = p.color_ramp.sample(1.0)
				near(end_col.a, 0.0, 0.05, "element %d color_ramp fades to transparent" % el)
			ok(p.scale_amount_curve != null, "element %d has scale_amount_curve" % el)
			var want_amt: int = GraphicsQuality.particle_count(int(preset["amount"]))
			eq(p.amount, want_amt, "element %d respects GraphicsQuality.particle_count" % el)

	eq(seen_tex.size(), 10, "all 10 elements use distinct procedural textures")

	var pool_after_ten: int = fxm.get_particle_pool_size()
	eq(pool_after_ten, 10, "pool holds 10 nodes after 10 simultaneous bursts")

	# Step past longest lifetime so all 10 return to pool
	for _t in range(24):
		fxm._process(0.05)
	eq(fxm.get_active_particle_count(), 0, "all particle nodes idle after lifetime")

	# Emit 10 more bursts — pool size MUST NOT grow!
	for el2 in range(10):
		fxm.burst_element(Vector2(300.0, 300.0), el2)
	eq(
		fxm.get_particle_pool_size(),
		pool_after_ten,
		"particle pool reuses idle nodes without allocating new ones"
	)

	# Phone mode halves element particle counts
	Platform.force_phone(true)
	fxm.burst_element(Vector2(200.0, 200.0), 0, 30)
	var ph_p: CPUParticles2D = fxm.get_child(fxm.get_child_count() - 1) as CPUParticles2D
	eq(ph_p.amount, GraphicsQuality.particle_count(30), "phone burst_element count scaled")

	Platform.clear_force()
	Settings.quality = saved_q
	fxm.queue_free()
	await get_tree().process_frame


func test_hp_plate_ghost_thresholds_and_heal() -> void:
	var plate: HpPlate = HP_PLATE_SCENE.instantiate() as HpPlate
	add_child(plate)
	await get_tree().process_frame

	var p: Dictionary = founder(0)
	var f: Dictionary = {"p": p, "max": 100, "hp": 100, "status": "", "status_turns": 0}
	var team: Array = [f]
	plate.update_fighter(f, 100, team, 0)
	eq(plate.hp_bar.theme_type_variation, &"HpBarHigh", "> 50% is green HpBarHigh")
	near(plate.get_display_hp(), 100.0, 0.1, "initial HP snaps to 100")
	near(plate.get_ghost_hp(), 100.0, 0.1, "initial ghost snaps to 100")
	ok(not plate.is_low_hp_pulsing(), "no low-HP pulse at 100%")

	# Drop to 40% (> 25% -> yellow HpBarMid) and check smooth bar + delayed ghost
	f["hp"] = 40
	plate.update_fighter(f, 40, team, 0)
	await get_tree().create_timer(0.18).timeout
	ok(
		plate.get_display_hp() < 95.0 and plate.get_display_hp() > 40.5,
		"HP bar decreases smoothly over 0.35 s (got %.1f)" % plate.get_display_hp()
	)
	near(plate.get_ghost_hp(), 100.0, 0.5, "ghost bar holds before 0.4 s delay")

	await get_tree().create_timer(0.70).timeout
	near(plate.get_display_hp(), 40.0, 0.5, "HP bar reaches 40")
	near(plate.get_ghost_hp(), 40.0, 1.0, "ghost bar catches up to 40")
	eq(plate.hp_bar.theme_type_variation, &"HpBarMid", "40% (> 25%) is yellow HpBarMid")

	# Drop to 20% (< 25% -> red HpBarLow + pulse)
	f["hp"] = 20
	plate.update_fighter(f, 20, team, 0)
	ok(plate.is_low_hp_pulsing(), "low-HP pulse active below 25%")
	await get_tree().create_timer(0.42).timeout
	eq(plate.hp_bar.theme_type_variation, &"HpBarLow", "20% (< 25%) is red HpBarLow")

	# Heal to 75% -> smooth rise + green flash + pulse stops
	f["hp"] = 75
	plate.update_fighter(f, 75, team, 0)
	ok(plate.get_heal_flash() > 0.5, "heal triggers green flash")
	ok(not plate.is_low_hp_pulsing(), "pulse stops after healing above 25%")
	await get_tree().create_timer(0.45).timeout
	near(plate.get_display_hp(), 75.0, 0.5, "HP bar smoothly rises to 75")
	eq(plate.hp_bar.theme_type_variation, &"HpBarHigh", "75% returns to HpBarHigh")

	plate.queue_free()
	await get_tree().process_frame


func test_custard_count_up_and_flight() -> void:
	var bar: TopBar = TOP_BAR_SCENE.instantiate() as TopBar
	add_child(bar)
	await get_tree().process_frame

	bar.set_custard(100, false)
	eq(bar.get_displayed_custard(), 100, "snap sets displayed custard to 100")

	# Direct count-up without flight over 0.5 s
	bar.set_custard(200, true)
	await get_tree().create_timer(0.15).timeout
	var mid_val: int = bar.get_displayed_custard()
	ok(mid_val > 100 and mid_val < 200, "TopBar counts smoothly at 0.15 s (got %d)" % mid_val)
	await get_tree().create_timer(0.45).timeout
	eq(bar.get_displayed_custard(), 200, "TopBar reaches 200 after 0.5 s")

	# Flight via UiFx.fly_custard
	GameData.custard = 260
	bar.hold_custard_at(200)
	UiFx.fly_custard(Vector2(500.0, 500.0), 60)
	ok(UiFx.get_active_cup_count() >= 4, "fly_custard spawns flying cups")
	await get_tree().create_timer(1.25).timeout
	eq(UiFx.get_active_cup_count(), 0, "all flying cups landed")
	eq(bar.get_displayed_custard(), 260, "TopBar counted up to 260 after cups landed")

	UiFx.cancel_custard_flights()
	bar.queue_free()
	await get_tree().process_frame


func _assert_no_overlap(nums: Array[FloatingNumber], tag: String) -> void:
	for i in range(nums.size()):
		var ri: Rect2 = nums[i].get_visual_rect()
		for j in range(i + 1, nums.size()):
			var rj: Rect2 = nums[j].get_visual_rect()
			ok(
				not ri.intersects(rj),
				"%s: number %d (%s) does not overlap %d (%s)" % [tag, i, ri, j, rj]
			)


func _assert_all_mouse_ignore(node: Node) -> void:
	if node is Control:
		eq(
			(node as Control).mouse_filter,
			Control.MOUSE_FILTER_IGNORE,
			"%s has MOUSE_FILTER_IGNORE" % node.name
		)
	for child in node.get_children():
		_assert_all_mouse_ignore(child)
