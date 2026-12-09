extends Node
## Persistent user settings backed by ConfigFile.

signal changed(key: String)

const SECTION: String = "settings"
const QUALITY_LEVELS: Array[String] = ["low", "medium", "high", "ultra"]
const BATTLE_SPEEDS: Array[int] = [1, 2, 3]
const HOME_SORTS: Array[String] = ["rarity", "level", "new"]
const TIME_MODES: Array[String] = ["auto", "day", "night"]
const HOME_FILTER_MAX: int = 9
const REDUCE_SHAKE_SCALE: float = 0.35
const FPS_NORMAL: int = 60
const FPS_BATTERY_SAVER: int = 30
const DEFAULTS: Dictionary = {
	"graphics_3d": true,
	"battle_speed": 1,
	"sound": true,
	"music": true,
	"fullscreen": false,
	"vibration": true,
	"reduce_shake": false,
	"battery_saver": false,
	"home_sort": "new",
	"home_filter": -1,
	"time_mode": "auto",
}

var settings_path: String = "user://settings.cfg"
var graphics_3d: bool = true
## 3D graphics mode: "low" | "medium" | "high" | "ultra" (presets in GraphicsQuality).
var quality: String = "high"
var battle_speed: int = 1
var sound: bool = true
var music: bool = true
var fullscreen: bool = false
var vibration: bool = true
var reduce_shake: bool = false
var battery_saver: bool = false
var home_sort: String = "new"
var home_filter: int = -1
var time_mode: String = "auto"
var last_joypad_device: int = -1

var _cfg: ConfigFile = ConfigFile.new()


func _ready() -> void:
	load_settings()


## Phones start on "medium", computers on "high".
func default_quality() -> String:
	return "medium" if Platform.is_phone() else "high"


func load_settings() -> void:
	_cfg = ConfigFile.new()
	if FileAccess.file_exists(settings_path):
		var err: Error = _cfg.load(settings_path)
		if err != OK:
			_cfg = ConfigFile.new()
	graphics_3d = bool(_cfg.get_value(SECTION, "graphics_3d", DEFAULTS["graphics_3d"]))
	var q: String = str(_cfg.get_value(SECTION, "quality", default_quality()))
	quality = q if q in QUALITY_LEVELS else default_quality()
	var spd: int = int(_cfg.get_value(SECTION, "battle_speed", DEFAULTS["battle_speed"]))
	battle_speed = spd if spd in BATTLE_SPEEDS else int(DEFAULTS["battle_speed"])
	sound = bool(_cfg.get_value(SECTION, "sound", DEFAULTS["sound"]))
	music = bool(_cfg.get_value(SECTION, "music", DEFAULTS["music"]))
	fullscreen = bool(_cfg.get_value(SECTION, "fullscreen", DEFAULTS["fullscreen"]))
	vibration = bool(_cfg.get_value(SECTION, "vibration", DEFAULTS["vibration"]))
	reduce_shake = bool(_cfg.get_value(SECTION, "reduce_shake", DEFAULTS["reduce_shake"]))
	battery_saver = bool(_cfg.get_value(SECTION, "battery_saver", DEFAULTS["battery_saver"]))
	var hs: String = str(_cfg.get_value(SECTION, "home_sort", DEFAULTS["home_sort"]))
	home_sort = hs if hs in HOME_SORTS else str(DEFAULTS["home_sort"])
	var hf: int = int(_cfg.get_value(SECTION, "home_filter", DEFAULTS["home_filter"]))
	home_filter = hf if hf >= -1 and hf <= HOME_FILTER_MAX else int(DEFAULTS["home_filter"])
	var tm: String = str(_cfg.get_value(SECTION, "time_mode", DEFAULTS["time_mode"]))
	time_mode = tm if tm in TIME_MODES else str(DEFAULTS["time_mode"])
	if is_inside_tree():
		apply_audio()
		apply_fps()


func save_settings() -> void:
	_cfg.set_value(SECTION, "graphics_3d", graphics_3d)
	_cfg.set_value(SECTION, "quality", quality)
	_cfg.set_value(SECTION, "battle_speed", battle_speed)
	_cfg.set_value(SECTION, "sound", sound)
	_cfg.set_value(SECTION, "music", music)
	_cfg.set_value(SECTION, "fullscreen", fullscreen)
	_cfg.set_value(SECTION, "vibration", vibration)
	_cfg.set_value(SECTION, "reduce_shake", reduce_shake)
	_cfg.set_value(SECTION, "battery_saver", battery_saver)
	_cfg.set_value(SECTION, "home_sort", home_sort)
	_cfg.set_value(SECTION, "home_filter", home_filter)
	_cfg.set_value(SECTION, "time_mode", time_mode)
	var err: Error = _cfg.save(settings_path)
	if err != OK:
		push_error("Settings: failed to save %s (err=%d)" % [settings_path, err])


func get_value(key: String, default_val: Variant = null) -> Variant:
	var fallback: Variant = DEFAULTS.get(key, default_val)
	var out: Variant = _cfg.get_value(SECTION, key, fallback)
	match key:
		"graphics_3d":
			out = graphics_3d
		"quality":
			out = quality
		"battle_speed":
			out = battle_speed
		"sound":
			out = sound
		"music":
			out = music
		"fullscreen":
			out = fullscreen
		"vibration":
			out = vibration
		"reduce_shake":
			out = reduce_shake
		"battery_saver":
			out = battery_saver
		"home_sort":
			out = home_sort
		"home_filter":
			out = home_filter
		"time_mode":
			out = time_mode
	return out


func set_value(key: String, value: Variant) -> void:
	match key:
		"graphics_3d":
			set_graphics_3d(bool(value))
		"quality":
			set_quality(str(value))
		"battle_speed":
			set_battle_speed(int(value))
		"sound":
			set_sound(bool(value))
		"music":
			set_music(bool(value))
		"fullscreen":
			set_fullscreen(bool(value))
		"vibration":
			set_vibration(bool(value))
		"reduce_shake":
			set_reduce_shake(bool(value))
		"battery_saver":
			set_battery_saver(bool(value))
		"home_sort":
			_set_home_sort(str(value))
		"home_filter":
			_set_home_filter(int(value))
		"time_mode":
			_set_time_mode(str(value))
		_:
			_cfg.set_value(SECTION, key, value)
			save_settings()
			changed.emit(key)


func _set_time_mode(mode: String) -> void:
	if mode == time_mode or not mode in TIME_MODES:
		return
	time_mode = mode
	save_settings()
	changed.emit("time_mode")


func _set_home_sort(sort_key: String) -> void:
	if not sort_key in HOME_SORTS:
		return
	home_sort = sort_key
	save_settings()
	changed.emit("home_sort")


func _set_home_filter(el_filter: int) -> void:
	if el_filter < -1 or el_filter > HOME_FILTER_MAX:
		return
	home_filter = el_filter
	save_settings()
	changed.emit("home_filter")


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


func set_battle_speed(spd: int) -> void:
	if not spd in BATTLE_SPEEDS:
		return
	battle_speed = spd
	save_settings()
	changed.emit("battle_speed")


func set_sound(on: bool) -> void:
	sound = on
	if is_inside_tree():
		apply_audio()
	save_settings()
	changed.emit("sound")


func set_music(on: bool) -> void:
	music = on
	if is_inside_tree():
		apply_audio()
	save_settings()
	changed.emit("music")


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	save_settings()
	changed.emit("fullscreen")


func set_vibration(on: bool) -> void:
	vibration = on
	save_settings()
	changed.emit("vibration")


func set_reduce_shake(on: bool) -> void:
	reduce_shake = on
	save_settings()
	changed.emit("reduce_shake")


func set_battery_saver(on: bool) -> void:
	battery_saver = on
	if is_inside_tree():
		apply_fps()
	save_settings()
	changed.emit("battery_saver")


func target_fps() -> int:
	return FPS_BATTERY_SAVER if battery_saver else FPS_NORMAL


func apply_fps() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.max_fps = 0
		return
	Engine.max_fps = target_fps()


func shake_scale() -> float:
	return REDUCE_SHAKE_SCALE if reduce_shake else 1.0


func vibrate(ms: int) -> void:
	if not vibration or ms <= 0:
		return
	var mobile: bool = OS.has_feature("mobile")
	var pulse: Dictionary = vibration_pulse(ms, mobile, Input.get_connected_joypads())
	match pulse.get("kind"):
		"handheld":
			Input.vibrate_handheld(ms)
		"joypad":
			Input.start_joy_vibration(pulse["device"], pulse["weak"], pulse["strong"], pulse["seconds"])


## Make the haptic decision independently of the device APIs.
func vibration_pulse(ms: int, mobile: bool, connected: Array[int]) -> Dictionary:
	if not vibration or ms <= 0:
		return {}
	if mobile:
		return {"kind": "handheld"}
	if last_joypad_device < 0 or last_joypad_device not in connected:
		return {}
	var strength: float = clampf((float(ms) - 20.0) / 20.0, 0.0, 1.0)
	return {
		"kind": "joypad", "device": last_joypad_device, "seconds": float(ms) / 1000.0,
		"weak": lerpf(0.28, 0.48, strength), "strong": lerpf(0.10, 0.27, strength),
	}


func apply_audio() -> void:
	var music_idx: int = AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		AudioServer.set_bus_mute(music_idx, not music)
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_mute(sfx_idx, not sound)
