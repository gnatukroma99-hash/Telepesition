extends "res://__smoke/smoke_base.gd"
## Stage 3 Battle UI visual review: night/day, 1280x820, 1600x900, 1800x760, compact (853x547),
## status with turns, x2/x0.5 tags, locked skill, full log, enemy's turn, both 3D & 2D modes.

var out_dir: String = ""
var main


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			out_dir = a.substr(8)
	Settings.set_graphics_3d(true)
	Settings.set_quality("high")
	GameData.night_mode = true
	GameData.afk.auto_battle = false
	main = await spawn_main()
	DisplayServer.window_set_size(Vector2i(1280, 820))
	await frames(4)

	# 1) Rich 3D battle state (statuses with turns, x2/x0.5 tags, locked skill, full log, reserves)
	var pl_team: Array = [
		GameData.make_founder_instance(GameData.FOUNDERS[0]),
		GameData.make_founder_instance(GameData.FOUNDERS[1]),
		GameData.make_founder_instance(GameData.FOUNDERS[3]),
	]
	pl_team[0]["nick"] = "Огонёк"
	pl_team[0]["lvl"] = 14
	pl_team[1]["lvl"] = 12
	pl_team[2]["lvl"] = 11
	var en_team: Array = [
		GameData.make_founder_instance(GameData.FOUNDERS[2]),
		GameData.make_founder_instance(GameData.FOUNDERS[4]),
		GameData.make_founder_instance(GameData.FOUNDERS[5]),
	]
	en_team[0]["lvl"] = 13
	main._show_tab("campaign")
	await frames(4)
	var arena: BattleArena = main.arena as BattleArena
	if arena == null:
		main._launch_arena_battle(pl_team, en_team, false, 0)
		await frames(6)
		arena = main.arena as BattleArena
	else:
		arena.start_battle(pl_team, en_team, false, 0)
		await frames(6)
	check(arena != null, "battle UI arena launched")
	if arena == null:
		finish()
		return

	_populate_showcase_state(arena)
	await wait(0.6)
	arena._layout_plates()
	await frames(3)
	_check_no_reserve_overlap(arena, "1280x820")
	await _shot("bui_3d_night_1280")

	# 2) Day theme at 1280x820
	GameData.night_mode = false
	await frames(6)
	await _shot("bui_3d_day_1280")

	# 3) Enemy's turn indicator at 1280x820 night
	GameData.night_mode = true
	arena.turn_indicator.set_turn("enemy", false)
	arena._layout_plates()
	await frames(6)
	await _shot("bui_3d_enemy_turn")
	arena.turn_indicator.set_turn("player", true)
	arena._layout_plates()

	# 4) 1600x900 night (4-line full log) + 1800x760 wide check
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await frames(6)
	_fill_log(arena, 4)
	arena._layout_plates()
	await frames(4)
	_check_no_reserve_overlap(arena, "1600x900")
	await _shot("bui_3d_night_1600")

	DisplayServer.window_set_size(Vector2i(1800, 760))
	await frames(6)
	arena._layout_plates()
	await frames(4)
	_check_no_reserve_overlap(arena, "1800x760")
	await _shot("bui_3d_night_1800")

	# 5) 2D fallback at 1280x820 (night & day)
	DisplayServer.window_set_size(Vector2i(1280, 820))
	Settings.set_graphics_3d(false)
	await frames(6)
	_fill_log(arena, 3)
	arena._layout_plates()
	await frames(4)
	await _shot("bui_2d_night_1280")

	GameData.night_mode = false
	await frames(6)
	await _shot("bui_2d_day_1280")

	# 6) Compact mode (1280x820 x1.5 = 853x547 logical) in 2D and 3D (with UltButton + EnergyGauge)
	GameData.night_mode = true
	UiWindow.set_override(true, 1.5)
	await frames(6)
	arena._layout_plates()
	await frames(3)
	await _shot("bui_2d_compact_night")

	var arena_scr: Node = main.get_screen("campaign")
	if arena_scr != null and arena_scr.has_method("clear_arena"):
		arena_scr.clear_arena()
	await frames(2)
	Settings.set_graphics_3d(true)
	main._start_practice("0_8_4")
	await frames(6)
	arena = main.arena as BattleArena
	if arena != null:
		_populate_legend_compact_state(arena)
		await wait(2.2)
		arena._layout_plates()
		await frames(4)
		var vp_h: float = main.get_viewport_rect().size.y
		var arena_bot: float = arena.get_global_rect().end.y
		check(
			arena_bot <= vp_h + 2.0,
			"compact 3D legend battle fits viewport (%.0f <= %.0f)" % [arena_bot, vp_h]
		)
		await _shot("bui_3d_compact_night")
		GameData.night_mode = false
		await frames(6)
		await _shot("bui_3d_compact_day")

	UiWindow.clear_override()
	GameData.night_mode = true
	DisplayServer.window_set_size(Vector2i(1280, 820))
	main.queue_free()
	Portraits.clear()
	await frames(4)
	finish()


func _check_no_reserve_overlap(arena: BattleArena, tag: String) -> void:
	if arena.stage_3d == null:
		return
	var st_r: Rect2 = arena.stage.get_global_rect()
	var en_pr: Rect2 = arena.en_plate.get_global_rect()
	var res_l: Rect2 = arena.stage_3d.overview_reserves_rect("pl")
	if res_l.size.x <= 0.0:
		return
	var res_g := Rect2(st_r.position + res_l.position, res_l.size)
	check(
		not en_pr.intersects(res_g),
		"%s: enemy plate does not cover player reserves (%s vs %s)" % [tag, en_pr, res_g]
	)


func _populate_showcase_state(arena: BattleArena) -> void:
	var pl: Dictionary = arena.pl_team[0]
	var en: Dictionary = arena.en_team[0]
	# Show reserve dots: 0=active, 1=alive, 2=fainted
	arena.pl_team[2]["hp"] = 0
	arena.en_team[2]["hp"] = 0
	# Mid HP on player (amber HpBarMid), low HP on enemy (crimson HpBarLow)
	pl["hp"] = int(round(float(pl["max"]) * 0.42))
	en["hp"] = int(round(float(en["max"]) * 0.18))
	pl["status"] = "stun"
	pl["status_turns"] = 2
	en["status"] = "burn"
	en["status_turns"] = 3
	# Skills showing x2 (fire vs leaf), x0.5 (water vs leaf), heal, and locked
	pl["skills"] = [
		{"id": "s_fire", "n": "Огненный шар", "e": 0, "k": "m", "pw": 75, "acc": 95, "st": "burn", "ch": 0.25},
		{"id": "s_water", "n": "Водная струя", "e": 1, "k": "m", "pw": 55, "acc": 100},
		{"id": "s_heal", "n": "Исцеление", "e": 2, "k": "s", "pw": 0, "acc": 100, "heal": 0.35},
		{"id": "s_bolt", "n": "Громовой удар", "e": 3, "k": "p", "pw": 85, "acc": 90, "pri": 1},
	]
	pl["locked"] = 3
	arena._refresh_stage()
	arena._refresh_moves()
	_fill_log(arena, 3)


func _populate_legend_compact_state(arena: BattleArena) -> void:
	var pl: Dictionary = arena.pl_team[arena.pi]
	var en: Dictionary = arena.en_team[arena.ei]
	pl["hp"] = int(round(float(pl["max"]) * 0.72))
	en["hp"] = int(round(float(en["max"]) * 0.38))
	en["status"] = "burn"
	en["status_turns"] = 2
	en["energy"] = 60
	arena._refresh_stage()
	arena._refresh_moves()
	_fill_log(arena, 2)


func _fill_log(arena: BattleArena, count: int) -> void:
	arena.battle_log.clear_log()
	var lines: Array = [
		["Бой начался! Вперёд, Огонёк — покажи силу стихии Пламени!", "normal"],
		["Дипси применяет «Лист-лезвие» по Огоньку — 24 урона (слабый удар)", "weak"],
		["Огонёк наносит 68 урона (СУПЕР!) и поджигает цель!", "super"],
		["Огонёк наносит 94 урона (КРИТ!) — соперник еле держится!", "crit"],
	]
	var start: int = maxi(0, lines.size() - count)
	for i in range(start, lines.size()):
		var pair: Array = lines[i]
		arena.battle_log.push_line(str(pair[0]), str(pair[1]), true)


func _shot(shot_name: String) -> void:
	if out_dir.is_empty():
		return
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	print("SMOKE pass: shot ", shot_name)
