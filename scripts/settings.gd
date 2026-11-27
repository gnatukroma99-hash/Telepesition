extends Node
## Persistent user settings backed by ConfigFile.

signal changed(key: String)

const SECTION: String = "settings"
const DEFAULTS: Dictionary = {
	"graphics_3d": true,
}

var settings_path: String = "user://settings.cfg"
var graphics_3d: bool = true

var _cfg: ConfigFile = ConfigFile.new()


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	_cfg = ConfigFile.new()
	if FileAccess.file_exists(settings_path):
		var err: Error = _cfg.load(settings_path)
		if err != OK:
			_cfg = ConfigFile.new()
	graphics_3d = bool(_cfg.get_value(SECTION, "graphics_3d", DEFAULTS["graphics_3d"]))


func save_settings() -> void:
	_cfg.set_value(SECTION, "graphics_3d", graphics_3d)
	var err: Error = _cfg.save(settings_path)
	if err != OK:
		push_error("Settings: failed to save %s (err=%d)" % [settings_path, err])


func get_value(key: String, default_val: Variant = null) -> Variant:
	if key == "graphics_3d":
		return graphics_3d
	var fallback: Variant = DEFAULTS.get(key, default_val)
	return _cfg.get_value(SECTION, key, fallback)


func set_value(key: String, value: Variant) -> void:
	if key == "graphics_3d":
		set_graphics_3d(bool(value))
		return
	_cfg.set_value(SECTION, key, value)
	save_settings()
	changed.emit(key)


func set_graphics_3d(on: bool) -> void:
	graphics_3d = on
	save_settings()
	changed.emit("graphics_3d")
