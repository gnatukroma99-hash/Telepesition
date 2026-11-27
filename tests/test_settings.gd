extends "res://tests/test_case.gd"
## Settings autoload: graphics mode default, saving, loading, change signal (own settings file).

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


func test_default_is_3d() -> void:
	var s: Node = _fresh()
	s.settings_path = "user://tests_missing_settings.cfg"
	s.load_settings()
	eq(s.graphics_3d, true, "a fresh install starts in 3D")
	s.free()


func test_graphics_setting_saves_loads_and_signals() -> void:
	var real_path: String = Settings.settings_path
	var real_mode: bool = Settings.graphics_3d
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
	Settings.settings_path = real_path
	Settings.graphics_3d = real_mode
