extends "res://__smoke/smoke_base.gd"
## Stage 3D-3 ultimates smoke (headless):
## 1) Practice battle with a legend (100 energy) -> trigger ult via arena's real UltButton ->
##    cutscene_active() is true -> switch Settings.quality low/medium/high/ultra live during the
##    cutscene -> skip_cutscene() -> battle continues, ult damage applied, energy reset.
## 2) Trial boss battle ("boss": true starts at 0 energy) -> enemy AI uses its ult once ready.

const QUALITY_LEVELS: Array[String] = ["low", "medium", "high", "ultra"]

var main


func _ready() -> void:
	Settings.set_graphics_3d(true)
	var saved_q: String = Settings.quality
	main = await spawn_main()
	await _test_practice_ult_skip_and_quality()
	await _test_trial_boss_ai_ult()
	Settings.set_quality(saved_q)
	finish()


func _test_practice_ult_skip_and_quality() -> void:
	main._start_practice("8_9_4")
	await frames(4)
	var arena = main.arena
	check(arena != null, "practice arena opened")
	if arena == null:
		return
	var stage: BattleStage3D = _stage3d(arena)
	check(stage != null, "practice runs on BattleStage3D")
	if stage == null:
		return
	check(
		stage.active_fighter("pl") is Legend3D,
		"practice player fighter is Legend3D"
	)
	var pl: Dictionary = arena.pl_team[arena.pi]
	var en: Dictionary = arena.en_team[arena.ei]
	var en_hp_before: int = int(en["hp"])
	check(
		int(pl.get("energy", 0)) == BattleRules.ENERGY_MAX,
		"practice legend starts at 100 energy (got %d)" % int(pl.get("energy", 0))
	)
	var ubtn: UltButton = arena.ult_btn
	check(ubtn != null and ubtn.visible, "arena ult button is visible")
	check(ubtn != null and not ubtn.disabled, "arena ult button is enabled at 100 energy")
	check(ubtn != null and ubtn.ready_state, "arena ult button reports ready_state")
	if ubtn == null:
		return

	# Trigger the ultimate through the arena's real UltButton signal path.
	ubtn.pressed.emit()
	var saw_cutscene: bool = await _wait_for_cutscene(stage, 3.0)
	check(saw_cutscene and stage.cutscene_active(), "cutscene_active() is true after ult trigger")
	check(
		not arena.pl_plate.visible and not arena.en_plate.visible,
		"HP plates hidden during ult cutscene"
	)

	# Live-switch all 4 graphics quality presets during the active cutscene.
	for q: String in QUALITY_LEVELS:
		Settings.set_quality(q)
		await frames(2)
		check(Settings.quality == q, "Settings.quality switched live to %s during cutscene" % q)
	check(stage.cutscene_active(), "cutscene remains active after live quality switches")

	# Skip the cutscene and let the turn complete (skipping enemy's practice ult too if it fires).
	stage.skip_cutscene()
	check(not stage.cutscene_active(), "skip_cutscene() ends the active cutscene")
	var turn_ok: bool = await _wait_turn_done(arena, stage, 15.0, true)
	check(turn_ok, "turn finishes cleanly after skip_cutscene (no hang)")
	check(
		arena.pl_plate.visible and arena.en_plate.visible,
		"HP plates restored after ult cutscene ends"
	)
	check(Engine.time_scale == 1.0, "Engine.time_scale restored to 1.0 after skip")

	var en_hp_after: int = int(en["hp"])
	check(
		en_hp_after < en_hp_before,
		"ult damage applied to enemy (%d -> %d)" % [en_hp_before, en_hp_after]
	)
	var pl_energy_after: int = int(pl.get("energy", -1))
	check(
		pl_energy_after <= BattleRules.ENERGY_PER_HIT_TAKEN and pl_energy_after >= 0,
		"player legend energy reset after ult (got %d)" % pl_energy_after
	)

	# Confirm the battle continues smoothly on the next turn.
	if not bool(arena.over):
		arena._on_player_skill(pick_skill(arena))
		await frames(2)
		var next_ok: bool = await _wait_turn_done(arena, stage, 15.0, true)
		check(next_ok, "battle continues cleanly after skipped ult")
		check(Engine.time_scale == 1.0, "time_scale still 1.0 after follow-up turn")


func _test_trial_boss_ai_ult() -> void:
	# Bring the player's ordinary starting team to boss level so both sides survive >= 4 turns.
	var saved_auto: bool = GameData.afk.auto_battle
	GameData.afk.auto_battle = false
	var units: Array = GameData.team_units()
	for u in units:
		u["lvl"] = 55
	# Chapter 4 final stage (index 79, 4-20) has a Supreme Legend boss as enemy[2].
	var ch4_enemies: Array = GameData.campaign_enemies(79)
	var boss_unit: Dictionary = ch4_enemies[ch4_enemies.size() - 1]
	main._launch_arena_battle(units, [boss_unit], false, 79)
	await frames(4)
	var arena = main.arena
	check(arena != null, "chapter 4 boss arena opened")
	if arena == null:
		GameData.afk.auto_battle = saved_auto
		return
	var stage: BattleStage3D = _stage3d(arena)
	check(stage != null, "chapter 4 boss runs on BattleStage3D")
	if stage == null:
		GameData.afk.auto_battle = saved_auto
		return
	var boss: Dictionary = arena.en_team[arena.ei]
	check(bool(boss["p"].get("boss", false)), "chapter 4 boss is marked boss=true")
	check(
		int(boss.get("energy", -1)) == 0,
		"boss starts at 0 energy (got %d)" % int(boss.get("energy", -1))
	)
	check(not BattleRules.ult_ready(boss), "boss ult not ready at battle start")

	var boss_reached_ready: bool = false
	var boss_used_ult: bool = false
	var boss_energy_reset: bool = false
	var max_turns: int = 12
	for _t in range(max_turns):
		if bool(arena.over) or boss_used_ult:
			break
		# Keep both sides alive until the boss reaches 100 energy so RNG crits never flake the test.
		var cur_pl: Dictionary = arena.pl_team[arena.pi]
		if int(cur_pl["hp"]) < int(cur_pl["max"]) / 2:
			cur_pl["hp"] = int(cur_pl["max"])
		if int(boss["hp"]) < int(boss["max"]) / 2:
			boss["hp"] = int(boss["max"])
		var e_before: int = int(boss.get("energy", 0))
		if e_before >= BattleRules.ENERGY_MAX:
			boss_reached_ready = true
		var skill_idx: int = _pick_gentle_skill(arena)
		arena._on_player_skill(skill_idx)
		var t0: int = Time.get_ticks_msec()
		while bool(arena.busy) and not bool(arena.over) and Time.get_ticks_msec() - t0 < 15000:
			if stage.cutscene_active():
				boss_used_ult = true
				await frames(2)
				stage.skip_cutscene()
			await get_tree().process_frame
		if boss_used_ult:
			var e_after: int = int(boss.get("energy", -1))
			boss_energy_reset = e_after < BattleRules.ENERGY_MAX
			print(
				"SMOKE info: trial boss used ult (energy %d -> %d)"
				% [e_before, e_after]
			)
	check(boss_reached_ready, "trial boss accumulated 100 energy during battle")
	check(boss_used_ult, "trial boss AI triggered its ult cutscene once ready")
	check(boss_energy_reset, "trial boss energy reset after using ult")
	check(Engine.time_scale == 1.0, "time_scale restored to 1.0 after boss ult")
	GameData.afk.auto_battle = saved_auto


func _pick_gentle_skill(arena) -> int:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var skills: Array = pl["skills"]
	var locked: int = int(pl.get("locked", -1))
	# Prefer a low-power neutral hit ("hoof") so we feed +15 energy without KO'ing or stunning boss.
	for i in range(skills.size()):
		if i != locked and str((skills[i] as Dictionary).get("id", "")) == "hoof":
			return i
	return pick_skill(arena)


func _wait_for_cutscene(stage: BattleStage3D, timeout_s: float) -> bool:
	var t0: int = Time.get_ticks_msec()
	var limit_ms: int = int(timeout_s * 1000.0)
	while Time.get_ticks_msec() - t0 < limit_ms:
		if stage.cutscene_active():
			return true
		await get_tree().process_frame
	return stage.cutscene_active()


func _wait_turn_done(arena, stage: BattleStage3D, timeout_s: float, skip_any: bool) -> bool:
	var t0: int = Time.get_ticks_msec()
	var limit_ms: int = int(timeout_s * 1000.0)
	while bool(arena.busy) and not bool(arena.over) and Time.get_ticks_msec() - t0 < limit_ms:
		if skip_any and stage.cutscene_active():
			await frames(2)
			stage.skip_cutscene()
		await get_tree().process_frame
	return not bool(arena.busy) or bool(arena.over)


func _stage3d(arena) -> BattleStage3D:
	for n in find_all(arena.stage, "SubViewportContainer"):
		if n is BattleStage3D and not n.is_queued_for_deletion():
			return n as BattleStage3D
	return null
