extends "res://tests/test_case.gd"

const MAIN: PackedScene = preload("res://scenes/Main.tscn")
const SETTINGS_SCRIPT: GDScript = preload("res://scripts/settings.gd")
const SETTINGS_PATH: String = "user://stage6b_time_settings.cfg"

var _hour: int = 12
var _now: int = 50_000
var _today: String = "2026-12-04"


func test_mode_cycle_and_settings_round_trip() -> void:
	var settings: Node = SETTINGS_SCRIPT.new()
	settings.settings_path = SETTINGS_PATH
	var old_cfg := ConfigFile.new()
	old_cfg.set_value("settings", "home_sort", "level")
	old_cfg.save(SETTINGS_PATH)
	settings.load_settings()
	eq(settings.get_value("time_mode"), "auto", "existing players default to auto")
	settings.set_value("time_mode", "day")
	settings.set_value("time_mode", "invalid")
	settings.load_settings()
	eq(settings.get_value("time_mode"), "day", "valid setting survives reload")
	eq(settings.get_value("home_sort"), "level", "unrelated setting preserved")
	settings.free()
	DirAccess.remove_absolute(SETTINGS_PATH)


func test_auto_updates_shell_and_evening_is_dark() -> void:
	var mode_before: String = Settings.time_mode
	var settings_path_before: String = Settings.settings_path
	Settings.settings_path = SETTINGS_PATH
	Settings.time_mode = "auto"
	var old_hour: Callable = GameData.life_state.read_hour
	GameData.life_state.read_hour = func() -> int: return _hour
	_hour = 17
	var phases: Array[String] = []
	var lights: Array[bool] = []
	var on_phase := func(phase: String) -> void: phases.append(phase)
	var on_light := func(dark: bool) -> void: lights.append(dark)
	GameData.day_phase_changed.connect(on_phase)
	GameData.night_mode_changed.connect(on_light)
	var main: Control = MAIN.instantiate()
	add_child(main)
	await get_tree().process_frame
	var mat: ShaderMaterial = main.sky_rect.material
	eq(GameData.day_phase, "day", "clock source applies before Home builds")
	ok(not GameData.night_mode and not bool(mat.get_shader_parameter("evening")), "day sky")
	phases.clear()
	lights.clear()
	_hour = 18
	main._day_clock.timeout.emit()
	eq(GameData.day_phase, "evening", "minute tick follows fake local hour")
	ok(GameData.night_mode and bool(mat.get_shader_parameter("evening")), "sunset uses dark theme")
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_hour = 22
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	eq(GameData.day_phase, "night", "resume follows fake local hour immediately")
	ok(GameData.night_mode and not bool(mat.get_shader_parameter("evening")), "unchanged night sky")
	eq(phases, ["evening", "night"], "both phases emit")
	eq(lights, [true], "evening to night does not re-emit unchanged theme")
	var icons: Array[Texture2D] = [main.top_bar.night_btn.icon]
	for mode: String in ["day", "night", "auto"]:
		main.top_bar.night_btn.pressed.emit()
		eq(Settings.time_mode, mode, "toolbar cycles modes in order")
		if mode != "auto":
			icons.append(main.top_bar.night_btn.icon)
	ok(icons[0] != icons[1] and icons[0] != icons[2] and icons[1] != icons[2], "three distinct icons")
	main.free()
	GameData.day_phase_changed.disconnect(on_phase)
	GameData.night_mode_changed.disconnect(on_light)
	GameData.life_state.read_hour = old_hour
	Settings.time_mode = mode_before
	Settings.settings_path = settings_path_before
	DirAccess.remove_absolute(SETTINGS_PATH)


func test_offline_minimum_cap_rollback_and_first_launch() -> void:
	var life := HomeLifeState.new()
	life.read_unix = func() -> int: return _now
	_now = 50_000
	var units: Array = [{"lvl": 8}, {"lvl": 16}]
	life.record_return(units)
	eq(life.pending_custard, 0, "first launch grants nothing even with a large Unix timestamp")
	_now += 599
	life.record_return(units)
	eq(life.pending_custard, 0, "under 10 minutes gives nothing")
	_now += 600
	life.record_return(units)
	eq(life.take_pending_custard(), 1, "minimum gives one cup for a level 12 average")
	_now += 20 * 3600
	life.record_return(units)
	_now += 3600
	life.record_return(units)
	eq(life.take_pending_custard(), 80, "twenty hours capped at eight")
	_now -= 10_000
	life.record_return(units)
	eq(life.pending_custard, 0, "negative elapsed time grants nothing")
	eq(life.last_seen, _now, "rollback reanchors the timestamp")
	_now += 3600
	life.record_return(units)
	eq(life.take_pending_custard(), 10, "accrual resumes from the new clock")
	eq(life.take_pending_custard(), 0, "a reward is consumable only once")


func test_return_defers_during_battle_and_reveal() -> void:
	var main: Control = MAIN.instantiate()
	add_child(main)
	await get_tree().process_frame
	ok(not main.offline_dialog.visible, "first launch leaves Home clear")
	var life: HomeLifeState = GameData.life_state
	var old_clock: Callable = life.read_unix
	life.read_unix = func() -> int: return _now
	_now = 50_000
	var units: Array = GameData.team_units()
	main._launch_arena_battle(units, GameData.generate_enemies(units))
	ok(main.arena.is_active(), "battle has started")
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now += 3600
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	eq(life.pending_custard, 10, "resume records an hour away")
	ok(not main.offline_dialog.visible, "no modal over a running battle")
	main.get_screen("arena").call("clear_arena")
	main._show_tab("lab")
	var lab: ScreenBase = main.get_screen("lab")
	lab.call("show_reveal", GameData.roster[0], false)
	var reveal: RevealOverlay = lab.call("get_reveal_overlay")
	main._show_offline_reward()
	ok(reveal.is_open() and not main.offline_dialog.visible, "no modal over a reveal")
	reveal.close()
	main._return_retry.timeout.emit()
	ok(main.offline_dialog.visible, "deferred reward opens once no overlay is active")
	main.offline_dialog.claim_button.pressed.emit()
	main.free()
	UiFx.cancel_custard_flights()
	life.read_unix = old_clock


func test_pet_level_up_max_and_save_round_trip() -> void:
	var life: HomeLifeState = GameData.life_state
	var old_unix: Callable = life.read_unix
	var old_day: Callable = life.read_day
	_now = 50_000
	_today = "2026-12-04"
	life.read_unix = func() -> int: return _now
	life.read_day = func() -> String: return _today
	var p: Dictionary = GameData.roster[0]
	var uid: int = p["uid"]
	var next_xp: int = GameData.xp_to_next(int(p["lvl"]))
	p["xp"] = next_xp - 1
	var levels: Array[int] = []
	var on_level := func(got_uid: int, lvl: int) -> void:
		if got_uid == uid:
			levels.append(lvl)
	GameData.creature_leveled_up.connect(on_level)
	life.pending_custard = 10
	eq(GameData.pet(uid), HomeLife.pet_xp(next_xp), "first pet grants configured XP")
	eq(levels, [13], "petting goes through the usual level up signal")
	eq(GameData.pet(uid), 0, "no repeat XP that day")
	GameData.load_game()
	eq(life.last_seen, _now, "persisted Unix seconds are restored")
	eq(life.pending_custard, 10, "unclaimed currency survives restart")
	p = GameData.get_by_uid(uid)
	eq(p.get("pet_day"), _today, "pet day survives restart")
	eq(GameData.pet(uid), 0, "same day after loading still gives no XP")
	_today = "2026-12-03"
	eq(GameData.pet(uid), 0, "moving the calendar backwards gives no XP")
	_today = "2026-12-05"
	ok(GameData.pet(uid) > 0, "new local day grants XP again")
	p["lvl"] = GameData.MAX_LVL
	_today = "2026-12-06"
	eq(GameData.pet(uid), 0, "max level grants nothing")
	eq(GameData.pet(-1), 0, "unknown creature grants nothing")
	GameData.creature_leveled_up.disconnect(on_level)
	life.read_unix = old_unix
	life.read_day = old_day
