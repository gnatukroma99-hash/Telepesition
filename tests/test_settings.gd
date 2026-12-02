extends "res://tests/test_case.gd"
## Settings autoload: defaults, persistence round-trip, change signals, helpers, audio mute.

const TEST_PATH: String = "user://tests_settings.cfg"

var _changed: Array = []


func _on_changed(key: String) -> void:
	_changed.append(key)


func _cfg_value(path: String, key: String) -> Variant:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return null
	for section in cfg.get_sections():
		if cfg.has_section_key(section, key):
			return cfg.get_value(section, key)
	return null


func _fresh() -> Node:
	return load("res://scripts/settings.gd").new()


func _snapshot_settings() -> Dictionary:
	return {
		"settings_path": Settings.settings_path,
		"graphics_3d": Settings.graphics_3d,
		"quality": Settings.quality,
		"battle_speed": Settings.battle_speed,
		"sound": Settings.sound,
		"music": Settings.music,
		"fullscreen": Settings.fullscreen,
		"vibration": Settings.vibration,
		"reduce_shake": Settings.reduce_shake,
		"battery_saver": Settings.battery_saver,
	}


func _restore_settings(snap: Dictionary) -> void:
	Settings.settings_path = str(snap["settings_path"])
	Settings.graphics_3d = bool(snap["graphics_3d"])
	Settings.quality = str(snap["quality"])
	Settings.battle_speed = int(snap["battle_speed"])
	Settings.sound = bool(snap["sound"])
	Settings.music = bool(snap["music"])
	Settings.fullscreen = bool(snap["fullscreen"])
	Settings.vibration = bool(snap["vibration"])
	Settings.reduce_shake = bool(snap["reduce_shake"])
	Settings.battery_saver = bool(snap["battery_saver"])
	Settings.apply_audio()
	Settings.apply_fps()


func test_default_is_3d() -> void:
	var s: Node = _fresh()
	s.settings_path = "user://tests_missing_settings.cfg"
	s.load_settings()
	eq(s.graphics_3d, true, "a fresh install starts in 3D")
	s.free()


func test_stage2_defaults() -> void:
	var s: Node = _fresh()
	s.settings_path = "user://tests_missing_settings.cfg"
	s.load_settings()
	eq(s.battle_speed, 1, "default battle_speed is 1")
	eq(s.sound, true, "default sound is true")
	eq(s.music, true, "default music is true")
	eq(s.fullscreen, false, "default fullscreen is false")
	eq(s.vibration, true, "default vibration is true")
	eq(s.reduce_shake, false, "default reduce_shake is false")
	eq(s.get_value("reduce_shake", true), false, "get_value reads typed reduce_shake")
	near(s.shake_scale(), 1.0, 0.001, "shake_scale is 1.0 when reduce_shake is false")
	s.free()


func test_graphics_setting_saves_loads_and_signals() -> void:
	var snap: Dictionary = _snapshot_settings()
	Settings.settings_path = TEST_PATH
	_changed.clear()
	Settings.changed.connect(_on_changed)
	Settings.set_graphics_3d(false)
	eq(Settings.graphics_3d, false, "switched to 2D")
	ok("graphics_3d" in _changed, "changed signal names the key (%s)" % str(_changed))
	eq(_cfg_value(TEST_PATH, "graphics_3d"), false, "saved to the settings file")
	var s: Node = _fresh()
	s.settings_path = TEST_PATH
	s.load_settings()
	eq(s.graphics_3d, false, "a restart keeps 2D")
	s.free()
	Settings.changed.disconnect(_on_changed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	_restore_settings(snap)


func test_stage2_keys_persist_and_signal() -> void:
	var snap: Dictionary = _snapshot_settings()
	Settings.settings_path = TEST_PATH
	_changed.clear()
	Settings.changed.connect(_on_changed)

	Settings.set_battle_speed(2)
	Settings.set_battle_speed(9)
	Settings.set_sound(false)
	Settings.set_music(false)
	Settings.set_fullscreen(true)
	Settings.set_vibration(false)
	Settings.set_reduce_shake(true)

	eq(Settings.battle_speed, 2, "battle_speed set to 2 and rejects invalid 9")
	eq(Settings.sound, false, "sound set to false")
	eq(Settings.music, false, "music set to false")
	eq(Settings.fullscreen, true, "fullscreen set to true")
	eq(Settings.vibration, false, "vibration set to false")
	eq(Settings.reduce_shake, true, "reduce_shake set to true")
	eq(bool(Settings.get_value("reduce_shake", false)), true, "get_value('reduce_shake') is true")
	ok(Settings.shake_scale() < 1.0, "shake_scale reduced when reduce_shake is true")

	for k: String in ["battle_speed", "sound", "music", "fullscreen", "vibration", "reduce_shake"]:
		ok(k in _changed, "changed signal emitted for %s" % k)

	var music_idx: int = AudioServer.get_bus_index("Music")
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	ok(music_idx >= 0, "Music audio bus exists")
	ok(sfx_idx >= 0, "SFX audio bus exists")
	if music_idx >= 0:
		eq(AudioServer.is_bus_mute(music_idx), true, "Music bus muted when music=false")
	if sfx_idx >= 0:
		eq(AudioServer.is_bus_mute(sfx_idx), true, "SFX bus muted when sound=false")

	var s: Node = _fresh()
	s.settings_path = TEST_PATH
	s.load_settings()
	eq(s.battle_speed, 2, "battle_speed persists across reload")
	eq(s.sound, false, "sound persists across reload")
	eq(s.music, false, "music persists across reload")
	eq(s.fullscreen, true, "fullscreen persists across reload")
	eq(s.vibration, false, "vibration persists across reload")
	eq(s.reduce_shake, true, "reduce_shake persists across reload")
	s.free()

	Settings.set_value("reduce_shake", false)
	eq(Settings.reduce_shake, false, "set_value updates typed reduce_shake")
	Settings.vibrate(20)

	Settings.changed.disconnect(_on_changed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	_restore_settings(snap)


func test_battery_saver_and_target_fps() -> void:
	var snap: Dictionary = _snapshot_settings()
	Settings.settings_path = TEST_PATH
	_changed.clear()
	Settings.changed.connect(_on_changed)

	var fresh0: Node = _fresh()
	fresh0.settings_path = "user://tests_missing_settings.cfg"
	fresh0.load_settings()
	eq(fresh0.battery_saver, false, "default battery_saver is false")
	eq(fresh0.target_fps(), 60, "default target_fps is 60")
	fresh0.free()

	Settings.set_battery_saver(true)
	eq(Settings.battery_saver, true, "battery_saver enabled")
	eq(Settings.target_fps(), 30, "battery_saver target_fps is 30")
	ok("battery_saver" in _changed, "changed signal emitted for battery_saver")
	eq(bool(Settings.get_value("battery_saver", false)), true, "get_value reads battery_saver")
	eq(_cfg_value(TEST_PATH, "battery_saver"), true, "battery_saver written to settings file")
	if DisplayServer.get_name() == "headless":
		eq(Engine.max_fps, 0, "headless run keeps Engine.max_fps uncapped (0)")

	var fresh1: Node = _fresh()
	fresh1.settings_path = TEST_PATH
	fresh1.load_settings()
	eq(fresh1.battery_saver, true, "battery_saver persists across reload")
	eq(fresh1.target_fps(), 30, "reloaded target_fps is 30")
	fresh1.free()

	Settings.set_value("battery_saver", false)
	eq(Settings.battery_saver, false, "set_value turns battery_saver off")
	eq(Settings.target_fps(), 60, "target_fps back to 60")

	Settings.changed.disconnect(_on_changed)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	_restore_settings(snap)


func test_default_quality_follows_platform() -> void:
	Platform.force_phone(true)
	eq(Settings.default_quality(), "medium", "phone defaults to medium quality")
	Platform.force_phone(false)
	eq(Settings.default_quality(), "high", "desktop defaults to high quality")
	Platform.clear_force()
