extends Node
## Window management, fullscreen (F11 + Settings), safe-area margins, and small-screen scaling.

signal compact_changed(on: bool)
signal safe_margins_changed(margins: Vector4i)

const MIN_WINDOW_SIZE: Vector2i = Vector2i(1024, 640)
const SMALL_DIAGONAL_INCHES: float = 7.0
const SCALE_SMALL_MIN: float = 1.3
const SCALE_SMALL_MAX: float = 1.5
const SAFE_AREA_POLL_SEC: float = 1.0
const NIGHT_THEME_PATH: String = "res://ui/theme.tres"
const DAY_THEME_PATH: String = "res://ui/theme_light.tres"

var compact: bool = false
var ui_scale: float = 1.0
var safe_margins: Vector4i = Vector4i.ZERO

var _cli_compact: bool = false
var _cli_scale: float = 0.0
var _cli_safe_area: Vector4i = Vector4i(-1, -1, -1, -1)
var _override_compact: Variant = null
var _override_scale: float = 0.0
var _override_safe_area: Vector4i = Vector4i(-1, -1, -1, -1)
var _safe_poll_accum: float = 0.0
var _night_theme: Theme
var _day_theme: Theme
var _kit_applied_compact: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_user_args()
	set_process(not _is_headless() and OS.has_feature("mobile"))
	if not _is_headless() and not OS.has_feature("mobile"):
		DisplayServer.window_set_min_size(MIN_WINDOW_SIZE)
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	if not GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.connect(_on_night_mode_changed)
	var root: Window = get_tree().root
	if root != null and not root.size_changed.is_connected(_on_viewport_resized):
		root.size_changed.connect(_on_viewport_resized)
	_apply_fullscreen(Settings.fullscreen)
	recompute()
	_sync_kit_themes()
	apply_theme(GameData.night_mode)


func _process(delta: float) -> void:
	_safe_poll_accum += delta
	if _safe_poll_accum < SAFE_AREA_POLL_SEC:
		return
	_safe_poll_accum = 0.0
	_update_safe_margins()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		_update_safe_margins()


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)
	if GameData.night_mode_changed.is_connected(_on_night_mode_changed):
		GameData.night_mode_changed.disconnect(_on_night_mode_changed)
	var tree: SceneTree = get_tree()
	if tree != null and tree.root != null:
		if tree.root.size_changed.is_connected(_on_viewport_resized):
			tree.root.size_changed.disconnect(_on_viewport_resized)


func get_theme_for_mode(is_night: bool) -> Theme:
	_sync_kit_themes()
	return _night_theme if is_night else _day_theme


func _sync_kit_themes() -> void:
	var want_compact: int = 1 if (compact or Platform.is_phone()) else 0
	if _night_theme == null and ResourceLoader.exists(NIGHT_THEME_PATH):
		_night_theme = load(NIGHT_THEME_PATH) as Theme
	if _day_theme == null and ResourceLoader.exists(DAY_THEME_PATH):
		_day_theme = load(DAY_THEME_PATH) as Theme
	if _kit_applied_compact == want_compact:
		return
	_kit_applied_compact = want_compact
	var use_compact: bool = want_compact == 1
	if _night_theme != null:
		ThemeKit.apply(_night_theme, true, use_compact)
	if _day_theme != null:
		ThemeKit.apply(_day_theme, false, use_compact)


func apply_theme(is_night: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree == null or tree.root == null:
		return
	var th: Theme = get_theme_for_mode(is_night)
	if th != null:
		tree.root.theme = th


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen") and not OS.has_feature("mobile"):
		Settings.set_fullscreen(not Settings.fullscreen)
		get_viewport().set_input_as_handled()


func set_override(compact_override: Variant = null, scale_override: float = 0.0) -> void:
	_override_compact = compact_override
	_override_scale = scale_override
	recompute()


func clear_override() -> void:
	_override_compact = null
	_override_scale = 0.0
	_override_safe_area = Vector4i(-1, -1, -1, -1)
	recompute()


## Test / preview hook: override safe_margins directly (viewport px, used as given).
func set_safe_area_override(margins: Vector4i) -> void:
	_override_safe_area = margins
	_update_safe_margins()


func clear_safe_area_override() -> void:
	_override_safe_area = Vector4i(-1, -1, -1, -1)
	_update_safe_margins()


func refresh_safe_margins() -> void:
	_update_safe_margins()


func recompute() -> void:
	var is_mobile: bool = OS.has_feature("mobile")
	var screen_size: Vector2i = Vector2i.ZERO
	var dpi: int = 0
	if not _is_headless():
		var scr: int = DisplayServer.window_get_current_screen()
		screen_size = DisplayServer.screen_get_size(scr)
		dpi = DisplayServer.screen_get_dpi(scr)

	var force_compact: bool = _cli_compact
	if _override_compact is bool:
		force_compact = bool(_override_compact)
	var force_scale: float = _override_scale if _override_scale > 0.0 else _cli_scale

	var prof: Dictionary = compute_layout_profile(
		screen_size, dpi, is_mobile, force_compact, force_scale
	)
	var new_compact: bool = bool(prof["compact"])
	if _override_compact is bool:
		new_compact = bool(_override_compact)
	var new_scale: float = float(prof["scale"])

	ui_scale = new_scale
	var root: Window = get_tree().root
	if root != null and not is_equal_approx(root.content_scale_factor, ui_scale):
		root.content_scale_factor = ui_scale

	if new_compact != compact:
		compact = new_compact
		_sync_kit_themes()
		apply_theme(GameData.night_mode)
		compact_changed.emit(compact)
	else:
		_sync_kit_themes()

	_update_safe_margins()


static func screen_diagonal_inches(screen_size: Vector2i, dpi: int) -> float:
	if dpi <= 0 or screen_size.x <= 0 or screen_size.y <= 0:
		return 0.0
	return Vector2(float(screen_size.x), float(screen_size.y)).length() / float(dpi)


static func compute_layout_profile(
	screen_size: Vector2i,
	dpi: int,
	is_mobile: bool,
	force_compact: bool = false,
	force_scale: float = 0.0
) -> Dictionary:
	var diag: float = screen_diagonal_inches(screen_size, dpi)
	var is_small: bool = diag > 0.0 and diag < SMALL_DIAGONAL_INCHES
	var want_compact: bool = force_compact or is_small
	var scale_val: float = 1.0
	if force_scale > 0.0:
		scale_val = clampf(force_scale, 0.5, 2.5)
	elif is_small:
		var t: float = clampf((diag - 4.5) / (SMALL_DIAGONAL_INCHES - 4.5), 0.0, 1.0)
		scale_val = clampf(
			lerpf(SCALE_SMALL_MAX, SCALE_SMALL_MIN, t), SCALE_SMALL_MIN, SCALE_SMALL_MAX
		)
	elif is_mobile and diag <= 0.0:
		want_compact = true
		scale_val = 1.35
	return {
		"compact": want_compact,
		"scale": scale_val,
		"diagonal": diag,
	}


static func symmetrize_horizontal(margins: Vector4i) -> Vector4i:
	var side: int = maxi(margins.x, margins.z)
	return Vector4i(side, margins.y, side, margins.w)


static func compute_safe_margins(
	safe_area: Rect2i,
	window_pos: Vector2i,
	window_size: Vector2i,
	viewport_size: Vector2,
	symmetric_x: bool = false
) -> Vector4i:
	if (
		window_size.x <= 0 or window_size.y <= 0
		or safe_area.size.x <= 0 or safe_area.size.y <= 0
		or viewport_size.x <= 0.0 or viewport_size.y <= 0.0
	):
		return Vector4i.ZERO
	var raw_l: int = maxi(0, safe_area.position.x - window_pos.x)
	var raw_t: int = maxi(0, safe_area.position.y - window_pos.y)
	var raw_r: int = maxi(
		0, (window_pos.x + window_size.x) - (safe_area.position.x + safe_area.size.x)
	)
	var raw_b: int = maxi(
		0, (window_pos.y + window_size.y) - (safe_area.position.y + safe_area.size.y)
	)
	var sx: float = viewport_size.x / float(window_size.x)
	var sy: float = viewport_size.y / float(window_size.y)
	var max_x: int = int(floor(viewport_size.x * 0.25))
	var max_y: int = int(floor(viewport_size.y * 0.25))
	var out := Vector4i(
		mini(int(ceil(float(raw_l) * sx)), max_x),
		mini(int(ceil(float(raw_t) * sy)), max_y),
		mini(int(ceil(float(raw_r) * sx)), max_x),
		mini(int(ceil(float(raw_b) * sy)), max_y)
	)
	return symmetrize_horizontal(out) if symmetric_x else out


func _parse_user_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--ui-compact":
			_cli_compact = true
		elif arg.begins_with("--ui-scale="):
			var raw: String = arg.substr(11)
			if raw.is_valid_float():
				_cli_scale = float(raw)
		elif arg.begins_with("--safe-area="):
			_cli_safe_area = parse_safe_area_arg(arg.substr(12))


## "--safe-area=L,T,R,B" (viewport px) simulates a camera cutout / system bars on a computer.
## Returns Vector4i(-1, ...) when the text is not four non-negative integers.
static func parse_safe_area_arg(raw: String) -> Vector4i:
	var parts: PackedStringArray = raw.split(",")
	if parts.size() != 4:
		return Vector4i(-1, -1, -1, -1)
	var vals: Array[int] = []
	for part: String in parts:
		var p: String = part.strip_edges()
		if not p.is_valid_int() or int(p) < 0:
			return Vector4i(-1, -1, -1, -1)
		vals.append(int(p))
	return Vector4i(vals[0], vals[1], vals[2], vals[3])


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _on_settings_changed(key: String) -> void:
	if key == "fullscreen":
		_apply_fullscreen(Settings.fullscreen)


func _on_night_mode_changed(is_night: bool) -> void:
	apply_theme(is_night)


func _on_viewport_resized() -> void:
	_update_safe_margins()


func _apply_fullscreen(on: bool) -> void:
	if _is_headless() or OS.has_feature("mobile"):
		return
	var target: DisplayServer.WindowMode = (
		DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED
	)
	if DisplayServer.window_get_mode() != target:
		DisplayServer.window_set_mode(target)


func _update_safe_margins() -> void:
	var new_margins: Vector4i = Vector4i.ZERO
	if _override_safe_area.x >= 0:
		new_margins = _override_safe_area
	elif _cli_safe_area.x >= 0:
		new_margins = _cli_safe_area
	elif not _is_headless() and OS.has_feature("mobile"):
		var root: Window = get_tree().root
		if root != null:
			var safe_area: Rect2i = DisplayServer.get_display_safe_area()
			var win_pos: Vector2i = DisplayServer.window_get_position()
			var win_sz: Vector2i = DisplayServer.window_get_size()
			var vp_sz: Vector2 = root.get_visible_rect().size
			new_margins = compute_safe_margins(safe_area, win_pos, win_sz, vp_sz, true)
	if new_margins != safe_margins:
		safe_margins = new_margins
		safe_margins_changed.emit(safe_margins)
