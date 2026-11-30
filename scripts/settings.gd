extends Node
## Persistent user settings backed by ConfigFile.

signal changed(key: String)

const SECTION: String = "settings"
const QUALITY_LEVELS: Array[String] = ["low", "medium", "high", "ultra"]
const DEFAULTS: Dictionary = {
	"graphics_3d": true,
}

var settings_path: String = "user://settings.cfg"
var graphics_3d: bool = true
## 3D graphics mode: "low" | "medium" | "high" | "ultra" (presets in GraphicsQuality).
var quality: String = "high"

var _cfg: ConfigFile = ConfigFile.new()


func _ready() -> void:
	load_settings()


## Phones start on "medium", computers on "high".
func default_quality() -> String:
	return "medium" if OS.has_feature("mobile") else "high"


func load_settings() -> void:
	_cfg = ConfigFile.new()
	if FileAccess.file_exists(settings_path):
		var err: Error = _cfg.load(settings_path)
		if err != OK:
			_cfg = ConfigFile.new()
	graphics_3d = bool(_cfg.get_value(SECTION, "graphics_3d", DEFAULTS["graphics_3d"]))
	var q: String = str(_cfg.get_value(SECTION, "quality", default_quality()))
	quality = q if q in QUALITY_LEVELS else default_quality()


func save_settings() -> void:
	_cfg.set_value(SECTION, "graphics_3d", graphics_3d)
	_cfg.set_value(SECTION, "quality", quality)
	var err: Error = _cfg.save(settings_path)
	if err != OK:
		push_error("Settings: failed to save %s (err=%d)" % [settings_path, err])


func get_value(key: String, default_val: Variant = null) -> Variant:
	if key == "graphics_3d":
		return graphics_3d
	if key == "quality":
		return quality
	var fallback: Variant = DEFAULTS.get(key, default_val)
	return _cfg.get_value(SECTION, key, fallback)


func set_value(key: String, value: Variant) -> void:
	if key == "graphics_3d":
		set_graphics_3d(bool(value))
		return
	if key == "quality":
		set_quality(str(value))
		return
	_cfg.set_value(SECTION, key, value)
	save_settings()
	changed.emit(key)


func set_graphics_3d(on: bool) -> void:
	graphics_3d = on
	save_settings()
	changed.emit("graphics_3d")


func set_quality(q: String) -> void:
	if not q in QUALITY_LEVELS or q == quality:
		return
	quality = q
	save_settings()
	changed.emit("quality")
