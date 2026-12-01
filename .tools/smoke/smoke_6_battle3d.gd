extends "res://__smoke/smoke_base.gd"
## 3D-2: battles on the 3D stage, live 3D<->2D switch between turns and mid-turn, HP plates next to
## their fighters, damage numbers over the hit fighter, legends practice, time scale restored.

var main
var emits: int = 0
var seen: Dictionary = {}
var numbers: Array = []
var record_3d: bool = false


func _ready() -> void:
	Settings.set_graphics_3d(true)
	main = await spawn_main()
	main._show_tab("arena")
	await frames(3)
	var arena = main.arena
	check(arena != null, "arena opened")
	if arena == null:
		finish()
		return
	arena.battle_finished.connect(func(_w: bool, _r: int) -> void: emits += 1)
	check(_stage3d(arena) != null, "3D mode: the battle stage is a BattleStage3D")
	check(_rigs(arena).is_empty(), "3D mode: no 2D rigs in the arena")
	var st_h: float = (arena.stage as Control).size.y
	check(st_h >= 339.0 and st_h <= 521.0, "stage height 340..520 px (got %.0f)" % st_h)
	await wait(0.3)
	_check_plates(arena, "3D")
	record_3d = true
	await _turns(arena, 3)
	record_3d = false
	main._toggle_graphics()
	await frames(3)
	check(not Settings.graphics_3d, "toggle switched to 2D")
	check(main.arena == arena, "toggle keeps the running battle (no restart)")
	check(_stage3d(arena) == null, "2D mode: 3D stage removed")
	check(not _rigs(arena).is_empty() or bool(arena.over), "2D mode: rigs shown")
	_check_plates(arena, "2D")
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
	await _practice_legend()
	finish()


func _test_speed_fast_forward_and_restore() -> void:
	var saved_spd: int = Settings.battle_speed
	Settings.set_battle_speed(2)
	main._show_tab("home")
	await frames(2)
	main._show_tab("arena")
	await frames(3)
	var arena: BattleArena = main.arena as BattleArena
	check(arena != null and not arena.over, "speed test: fresh arena opened")
	if arena == null or arena.over:
		Settings.set_battle_speed(saved_spd)
		return
	var arena_scr: ScreenBase = arena.get_parent().get_parent() as ScreenBase
	if arena_scr != null:
		check(arena_scr.handle_back(), "arena handle_back() consumes Esc during active battle")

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
		var id: int = lbl.get_instance_id()
		if seen.has(id):
			continue
		seen[id] = true
		if record_3d and lbl.text.begins_with("-"):
			numbers.append([lbl.text, lbl.get_global_rect().get_center(), _stage_rect(arena)])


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


func _check_plates(arena, mode: String) -> void:
	var r: Rect2 = _stage_rect(arena)
	var pc: Vector2 = (arena.pl_hp_lbl as Label).get_global_rect().get_center()
	var ec: Vector2 = (arena.en_hp_lbl as Label).get_global_rect().get_center()
	var mid: Vector2 = r.get_center()
	check(pc.x < mid.x and pc.y > mid.y, "%s: player plate bottom-left (%s, stage %s)" % [mode, pc, r])
	check(ec.x > mid.x and ec.y < mid.y, "%s: enemy plate top-right (%s, stage %s)" % [mode, ec, r])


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
