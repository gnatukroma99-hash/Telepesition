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


func test_away_time_first_launch_and_rollback() -> void:
	var life := HomeLifeState.new()
	life.read_unix = func() -> int: return _now
	_now = 50_000
	life.record_return()
	eq(life.away_sec, 0, "first launch is not a return even with a large Unix timestamp")
	_now += 599
	life.record_return()
	eq(life.away_sec, 599, "away time is measured from the previous visit")
	_now += 20 * 3600
	life.record_return()
	eq(life.away_sec, 20 * 3600, "long absences are measured in full (the chest caps itself)")
	_now -= 10_000
	life.record_return()
	eq(life.away_sec, 0, "a clock moved back counts as no time away")
	eq(life.last_seen, _now, "rollback reanchors the timestamp")


func test_return_chest_waits_for_battle_and_reveal() -> void:
	var main: Control = MAIN.instantiate()
	add_child(main)
	await get_tree().process_frame
	ok(not main.chest_dialog.visible, "first launch leaves Home clear")
	var life: HomeLifeState = GameData.life_state
	var old_clock: Callable = life.read_unix
	var old_chest_clock: Callable = GameData.afk.read_unix
	life.read_unix = func() -> int: return _now
	GameData.afk.read_unix = func() -> int: return _now
	_now = 50_000
	GameData.afk.chest_since = _now
	var units: Array = GameData.team_units()
	main._launch_arena_battle(units, GameData.campaign_enemies())
	ok(main.arena.is_active(), "battle has started")
	main.notification(NOTIFICATION_APPLICATION_PAUSED)
	_now += 3600
	main.notification(NOTIFICATION_APPLICATION_RESUMED)
	eq(life.away_sec, 3600, "resume records an hour away")
	ok(not main.chest_dialog.visible, "no modal over a running battle")
	main.get_screen("campaign").call("clear_arena")
	main._show_tab("summon")
	var lab: ScreenBase = main.get_screen("summon")
	lab.call("show_reveal", GameData.roster[0], false)
	var reveal: RevealOverlay = lab.call("get_reveal_overlay")
	main._show_return_rewards()
	ok(reveal.is_open() and not main.chest_dialog.visible, "no modal over a reveal")
	reveal.close()
	main._return_retry.timeout.emit()
	ok(main.chest_dialog.visible, "the chest opens once no overlay is active")
	main.chest_dialog.handle_back()
	ok(not main.chest_dialog.visible, "back closes the chest")
	main.free()
	UiFx.cancel_custard_flights()
	life.read_unix = old_clock
	GameData.afk.read_unix = old_chest_clock

func test_pet_exp_and_save_round_trip() -> void:
	var life: HomeLifeState = GameData.life_state
	var old_unix: Callable = life.read_unix
	var old_day: Callable = life.read_day
	_now = 50_000
	_today = "2026-12-04"
	life.read_unix = func() -> int: return _now
	life.read_day = func() -> String: return _today
	var p: Dictionary = GameData.roster[0]
	var uid: int = p["uid"]
	var exp0: int = GameData.currency("exp")
	var want: int = HomeLife.pet_xp(AfkRules.exp_cost(int(p["lvl"])))
	eq(GameData.pet(uid), want, "first pet of the day gives exp")
	eq(GameData.currency("exp"), exp0 + want, "the exp goes to the wallet")
	eq(int(p["lvl"]), 1, "petting does not level the pet by itself")
	eq(GameData.pet(uid), 0, "no repeat exp that day")
	GameData.load_game()
	eq(life.last_seen, _now, "persisted Unix seconds are restored")
	p = GameData.get_by_uid(uid)
	eq(p.get("pet_day"), _today, "pet day survives restart")
	eq(GameData.pet(uid), 0, "same day after loading still gives nothing")
	_today = "2026-12-03"
	eq(GameData.pet(uid), 0, "moving the calendar backwards gives nothing")
	_today = "2026-12-05"
	ok(GameData.pet(uid) > 0, "new local day gives exp again")
	p["lvl"] = GameData.MAX_LVL
	_today = "2026-12-06"
	ok(GameData.pet(uid) > 0, "a pet at the cap still gives exp to the wallet")
	eq(GameData.pet(-1), 0, "unknown creature gives nothing")
	life.read_unix = old_unix
	life.read_day = old_day