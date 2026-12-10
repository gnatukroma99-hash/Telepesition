extends "res://__smoke/smoke_base.gd"
## 3D-2: battles on the 3D stage, live 3D<->2D switch between turns and mid-turn, HP plates next to
## their fighters, damage numbers over the hit fighter, legends practice, time scale restored.

var main
var emits: int = 0
var seen: Dictionary = {}
var numbers: Array = []
var record_3d: bool = false


func _ready() -> void:
	# A check run shares user:// between steps: start from the AFK start (1-1, level-1 founders);
	# the level-30 team smoke_4 leaves wins before the compact check and hides the arena.
	GameData.new_game()
	Settings.set_graphics_3d(true)
	var saved_auto: bool = GameData.afk.auto_battle
	GameData.afk.auto_battle = false
	main = await spawn_main()
	var arena: BattleArena = await _open_arena_battle()
	check(arena != null, "arena opened")
	if arena == null:
		finish()
		return
	arena.battle_finished.connect(func(_w: bool, _r: int) -> void: emits += 1)
	check(_stage3d(arena) != null, "3D mode: the battle stage is a BattleStage3D")
	check(_rigs(arena).is_empty(), "3D mode: no 2D rigs in the arena")
	var st_h: float = (arena.stage as Control).size.y
	check(st_h >= 339.0 and st_h <= 541.0, "stage height 340..540 px (got %.0f)" % st_h)
	await wait(0.3)
	_check_plates(arena, "3D/normal")
	await _test_battle_ui_features(arena)
	record_3d = true
	await _turns(arena, 3)
	record_3d = false
	main._toggle_graphics()
	await frames(3)
	check(not Settings.graphics_3d, "toggle switched to 2D")
	check(main.arena == arena, "toggle keeps the running battle (no restart)")
	check(_stage3d(arena) == null, "2D mode: 3D stage removed")
	check(not _rigs(arena).is_empty() or bool(arena.over), "2D mode: rigs shown")
	_check_plates(arena, "2D/normal")
	await _test_compact_layout(arena)
	await _turns(arena, 1)
	if not bool(arena.over):
		arena._on_player_skill(pick_skill(arena))
	await wait(0.2)
	main._toggle_graphics()
	await frames(3)
	check(Settings.graphics_3d, "toggle switched back to 3D")
	check(_stage3d(arena) != null, "back to 3D mid-turn: stage rebuilt")
	var t0: int = Time.get_ticks_msec()
	while bool(arena.busy) and not bool(arena.over) and Time.get_ticks_msec() - t0 < 15000:
		await get_tree().process_frame
	check(not bool(arena.busy) or bool(arena.over), "turn finishes after a mid-turn switch (no hang)")
	record_3d = true
	var res: Dictionary = await autoplay(arena)
	record_3d = false
	check(not bool(res.get("timed_out", true)), "3D battle reaches the end")
	check(emits == 1, "battle_finished exactly once despite the switches (got %d)" % emits)
	check(Engine.time_scale == 1.0, "time scale back to 1 after the battle")
	_check_numbers(arena)
	await _test_speed_fast_forward_and_restore()
	await _test_surrender()
	await _practice_legend()
	GameData.afk.auto_battle = saved_auto
	UiWindow.clear_override()
	finish()


func _test_speed_fast_forward_and_restore() -> void:
	var saved_spd: int = Settings.battle_speed
	Settings.set_battle_speed(2)
	main._show_tab("home")
	await frames(2)
	var arena: BattleArena = await _open_arena_battle()
	check(arena != null and not arena.over, "speed test: fresh arena opened")
	if arena == null or arena.over:
		Settings.set_battle_speed(saved_spd)
		return
	var arena_scr: ScreenBase = arena.get_parent().get_parent() as ScreenBase
	if arena_scr != null:
		check(arena_scr.handle_back(), "arena handle_back() consumes Esc during active battle")
		# Dismiss surrender dialog if Agent A's ArenaScreen opened it
		arena_scr.handle_back()
		await frames(1)

	# Start a turn via hotkey InputMap action battle_skill_1
	var ev_sk := InputEventAction.new()
	ev_sk.action = &"battle_skill_1"
	ev_sk.pressed = true
	arena._input(ev_sk)
	check(arena.busy, "battle_skill_1 action starts a turn")
	check(
		is_equal_approx(Engine.time_scale, 2.0),
		"battle_speed=2 sets Engine.time_scale=2.0 while presenting (got %.2f)" % Engine.time_scale
	)

	# Trigger Space fast-forward (x2.5 on top -> 5.0)
	var ev_ff := InputEventAction.new()
	ev_ff.action = &"battle_fast"
	ev_ff.pressed = true
	arena._input(ev_ff)
	check(arena.is_fast_forwarded(), "battle_fast enables turn fast-forward")
	check(
		is_equal_approx(Engine.time_scale, 5.0),
		"fast-forward applies x2.5 on top of battle_speed=2 -> 5.0 (got %.2f)" % Engine.time_scale
	)

	# Wait for turn to finish -> both fast-forward and time_scale restore to 1.0
	var t0: int = Time.get_ticks_msec()
	while arena.busy and not arena.over and Time.get_ticks_msec() - t0 < 12000:
		await get_tree().process_frame
	check(not arena.is_fast_forwarded(), "fast-forward resets at next player turn")
	check(
		is_equal_approx(Engine.time_scale, 1.0),
		"Engine.time_scale restored to 1.0 after turn (got %.2f)" % Engine.time_scale
	)

	# Leave arena mid-turn while fast-forwarded -> must restore Engine.time_scale to 1.0
	if not arena.over:
		arena._on_player_skill(pick_skill(arena))
		arena._input(ev_ff)
		check(Engine.time_scale > 1.5, "mid-turn time_scale elevated before hiding arena")
		main._show_tab("home")
		await frames(3)
		check(
			is_equal_approx(Engine.time_scale, 1.0),
			"Engine.time_scale restored to 1.0 when leaving arena mid-turn (got %.2f)"
			% Engine.time_scale
		)

	Settings.set_battle_speed(saved_spd)


func _turns(arena, n: int) -> void:
	for i in n:
		var t0: int = Time.get_ticks_msec()
		while bool(arena.busy) and Time.get_ticks_msec() - t0 < 15000:
			_scan_numbers(arena)
			await get_tree().process_frame
		if bool(arena.over):
			return
		arena._on_player_skill(pick_skill(arena))
		await get_tree().process_frame
		t0 = Time.get_ticks_msec()
		while bool(arena.busy) and Time.get_ticks_msec() - t0 < 15000:
			_scan_numbers(arena)
			await get_tree().process_frame


func _scan_numbers(arena) -> void:
	for n in find_all(main.fx, "Label"):
		var lbl: Label = n
		if not lbl.is_visible_in_tree():
			continue
		if record_3d and lbl.text.begins_with("-"):
			var c: Vector2 = lbl.get_global_rect().get_center()
			var key: String = "%d|%s|%d" % [lbl.get_instance_id(), lbl.text, int(c.x / 100.0)]
			if seen.has(key):
				continue
			seen[key] = true
			numbers.append([lbl.text, c, _stage_rect(arena)])


func _check_numbers(_arena) -> void:
	var left: int = 0
	var right: int = 0
	var outside: int = 0
	for rec_v in numbers:
		var rec: Array = rec_v
		var c: Vector2 = rec[1]
		var r: Rect2 = rec[2]
		if not r.grow(60.0).has_point(c):
			outside += 1
		if c.x < r.get_center().x:
			left += 1
		else:
			right += 1
	print("SMOKE info: damage numbers in 3D left=%d right=%d outside=%d" % [left, right, outside])
	check(numbers.size() > 0, "damage numbers shown in 3D mode")
	check(right > 0, "numbers over the enemy (right half) when the player hits")
	check(left > 0, "numbers over the player (left half) when the enemy hits")
	check(outside == 0, "every damage number is over the battle stage")


func _check_plates(arena: BattleArena, mode: String) -> void:
	var r: Rect2 = _stage_rect(arena)
	var mid: Vector2 = r.get_center()
	var pl_pr: Rect2 = arena.pl_plate.get_global_rect()
	var en_pr: Rect2 = arena.en_plate.get_global_rect()
	var pl_fr_local: Rect2 = arena.fighter_stage_rect("pl")
	var en_fr_local: Rect2 = arena.fighter_stage_rect("en")
	var pl_fr := Rect2(r.position + pl_fr_local.position, pl_fr_local.size)
	var en_fr := Rect2(r.position + en_fr_local.position, en_fr_local.size)
	check(
		en_pr.get_center().y < mid.y and en_pr.end.x <= en_fr.position.x + 2.0,
		"%s: enemy plate left of enemy in upper half (plate=%s, fighter=%s)" % [mode, en_pr, en_fr]
	)
	check(
		pl_pr.get_center().y > mid.y and pl_pr.position.x >= pl_fr.end.x - 2.0,
		"%s: player plate right of player in lower half (plate=%s, fighter=%s)" % [mode, pl_pr, pl_fr]
	)
	check(
		not en_pr.intersects(en_fr),
		"%s: enemy plate does not overlap enemy fighter (%s vs %s)" % [mode, en_pr, en_fr]
	)
	check(
		not pl_pr.intersects(pl_fr),
		"%s: player plate does not overlap player fighter (%s vs %s)" % [mode, pl_pr, pl_fr]
	)
	check(
		r.grow(2.0).encloses(en_pr) and r.grow(2.0).encloses(pl_pr),
		"%s: both HP plates stay inside stage bounds" % mode
	)


func _test_battle_ui_features(arena: BattleArena) -> void:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var en: Dictionary = arena.en_team[arena.ei]
	var saved_en_st: String = str(en["status"])
	var saved_en_turns: int = int(en["status_turns"])
	var saved_en_e1: int = int(en["p"]["e1"])
	var saved_en_e2: int = int(en["p"]["e2"])
	var saved_pl_skills: Array = (pl["skills"] as Array).duplicate(true)
	var saved_locked: int = int(pl["locked"])

	# Status + remaining turns shown on HpPlate
	en["status"] = "burn"
	en["status_turns"] = 3
	arena._refresh_stage()
	check(arena.en_plate.status_box.visible, "status badge visible when fighter has status")
	check(
		arena.en_plate.status_turns_lbl.text == "3",
		"status turns badge shows remaining turns (got '%s')" % arena.en_plate.status_turns_lbl.text
	)

	# x2 tag vs weak enemy (fire skill 0 vs leaf enemy 2) + x0.5 vs water (1) + locked skill
	en["p"]["e1"] = 2
	en["p"]["e2"] = 2
	pl["skills"] = [
		{"id": "t_fire", "n": "Огненный шар", "e": 0, "k": "m", "pw": 65, "acc": 95},
		{"id": "t_water", "n": "Водная струя", "e": 1, "k": "m", "pw": 55, "acc": 100},
		{"id": "t_heal", "n": "Исцеление", "e": 2, "k": "s", "pw": 0, "acc": 100, "heal": 0.35},
		{"id": "t_lock", "n": "Замок", "e": 3, "k": "p", "pw": 80, "acc": 90},
	]
	pl["locked"] = 3
	arena._refresh_moves()
	await frames(2)
	var btn0: SkillButton = arena.moves_box.get_child(0) as SkillButton
	var btn1: SkillButton = arena.moves_box.get_child(1) as SkillButton
	var btn3: SkillButton = arena.moves_box.get_child(3) as SkillButton
	check(
		btn0.eff_tag.visible and btn0.eff_tag.text == "×2",
		"skill button shows ×2 tag vs weak enemy (got '%s')" % btn0.eff_tag.text
	)
	check(
		btn1.eff_tag.visible and btn1.eff_tag.text == "×0.5",
		"skill button shows ×0.5 tag vs resistant enemy (got '%s')" % btn1.eff_tag.text
	)
	check(
		btn3.is_locked and btn3.disabled and not btn3.eff_tag.visible,
		"locked skill button is disabled, marked locked, and hides effectiveness tag"
	)

	# Turn indicator starts on player's turn
	check(
		arena.turn_indicator.visible and arena.turn_indicator.turn_lbl.text == "Твой ход",
		"turn indicator shows 'Твой ход' while awaiting input"
	)

	# BattleLog: <= 4 lines with newest last
	for i in range(6):
		arena.battle_log.push_line("Событие %d" % (i + 1), "normal", true)
	check(
		arena.battle_log.line_count() <= 4,
		"battle log keeps <= 4 lines (got %d)" % arena.battle_log.line_count()
	)
	check(
		arena.log_lbl.text == "Событие 6",
		"log_lbl points to newest last line (got '%s')" % arena.log_lbl.text
	)

	# Restore fighter state
	en["status"] = saved_en_st
	en["status_turns"] = saved_en_turns
	en["p"]["e1"] = saved_en_e1
	en["p"]["e2"] = saved_en_e2
	pl["skills"] = saved_pl_skills
	pl["locked"] = saved_locked
	arena._refresh_stage()
	arena._refresh_moves()
	await frames(2)


func _test_compact_layout(arena: BattleArena) -> void:
	# A finished battle is hidden under its result and keeps its old layout: measure a live one.
	check(not bool(arena.over), "the battle is still running for the compact layout check")
	UiWindow.set_override(true, 1.5)
	await frames(4)
	var vp_h: float = main.get_viewport_rect().size.y
	var st_h: float = arena.stage.size.y
	check(
		st_h >= vp_h * 0.445,
		"compact 2D stage >= 45%% of logical height (%.0f / %.0f = %.1f%%)"
		% [st_h, vp_h, 100.0 * st_h / maxf(1.0, vp_h)]
	)
	_check_plates(arena, "2D/compact")
	var arena_bot: float = arena.get_global_rect().end.y
	check(
		arena_bot <= vp_h + 2.0,
		"compact battle fits logical viewport without scroll (end.y=%.0f vs %.0f)"
		% [arena_bot, vp_h]
	)
	# Also verify 3D compact plates
	main._toggle_graphics()
	await frames(4)
	_check_plates(arena, "3D/compact")
	main._toggle_graphics()
	await frames(3)
	UiWindow.set_override(false, 1.0)
	await frames(4)


func _test_surrender() -> void:
	main._show_tab("home")
	await frames(2)
	var arena: BattleArena = await _open_arena_battle()
	check(arena != null and arena.is_active(), "surrender test: fresh arena is_active()")
	if arena == null:
		return
	var counts: Dictionary = {"surr": 0, "fin": 0}
	arena.battle_surrendered.connect(func() -> void: counts["surr"] = int(counts["surr"]) + 1)
	arena.battle_finished.connect(
		func(_w: bool, _r: int) -> void: counts["fin"] = int(counts["fin"]) + 1
	)
	var c0: int = GameData.custard
	var w0: int = GameData.wins
	# Trigger a turn + fast-forward so coroutines and elevated time_scale are active
	arena._on_player_skill(pick_skill(arena))
	var ev_ff := InputEventAction.new()
	ev_ff.action = &"battle_fast"
	ev_ff.pressed = true
	arena._input(ev_ff)
	await frames(2)
	arena.surrender()
	await frames(5)
	check(
		int(counts["surr"]) == 1,
		"surrender emits battle_surrendered once (got %d)" % int(counts["surr"])
	)
	check(
		int(counts["fin"]) == 0,
		"surrender does not emit battle_finished (got %d)" % int(counts["fin"])
	)
	check(not arena.is_active() and arena.over, "surrender ends battle cleanly")
	check(
		is_equal_approx(Engine.time_scale, 1.0),
		"surrender restores Engine.time_scale to 1.0 (got %.2f)" % Engine.time_scale
	)
	check(
		GameData.custard == c0 and GameData.wins == w0,
		"surrender grants no rewards and changes no wins"
	)


func _practice_legend() -> void:
	var key: String = str(GameData.SUPREME_LEGENDS.keys()[0])
	main._start_practice(key)
	await frames(3)
	var arena = main.arena
	check(arena != null and _stage3d(arena) != null, "legend practice runs on the 3D stage")
	if arena == null:
		return
	var res: Dictionary = await autoplay(arena)
	check(not bool(res.get("timed_out", true)), "legend practice reaches the end")
	check(int(res["emits"]) == 1, "practice battle_finished once")
	check(Engine.time_scale == 1.0, "time scale back to 1 after practice")


func _open_arena_battle() -> BattleArena:
	main._show_tab("campaign")
	await frames(3)
	if main.arena == null:
		var scr: Node = main.get_screen("campaign")
		if scr != null and scr.has_method("start_campaign_battle"):
			scr.start_campaign_battle()
			await frames(3)
	return main.arena as BattleArena


func _stage_rect(arena) -> Rect2:
	return (arena.stage as Control).get_global_rect()


func _stage3d(arena) -> Node:
	for n in find_all(arena.stage, "SubViewportContainer"):
		if n is BattleStage3D and not n.is_queued_for_deletion():
			return n
	return null


func _rigs(arena) -> Array:
	var out: Array = []
	for n in find_all(arena, "Node2D"):
		if n is TubbyRig and not n.is_queued_for_deletion():
			out.append(n)
	return out
