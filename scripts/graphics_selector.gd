class_name GraphicsSelector
extends OptionButton
## 3D graphics quality selector synced live with Settings.quality / Settings.graphics_3d.

var _compact: bool = false


func _ready() -> void:
	_apply_min_size()
	clear()
	for q: String in Settings.QUALITY_LEVELS:
		add_item("Графика: " + GraphicsQuality.display_name(q))
	if not item_selected.is_connected(_on_item_selected):
		item_selected.connect(_on_item_selected)
	if not Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.connect(_on_settings_changed)
	sync_from_settings()


func _exit_tree() -> void:
	if Settings.changed.is_connected(_on_settings_changed):
		Settings.changed.disconnect(_on_settings_changed)


func set_compact(on: bool) -> void:
	_compact = on
	_apply_min_size()


func sync_from_settings() -> void:
	var idx: int = Settings.QUALITY_LEVELS.find(Settings.quality)
	if idx >= 0 and selected != idx:
		select(idx)
	visible = Settings.graphics_3d
	disabled = not Settings.graphics_3d


func _apply_min_size() -> void:
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else UiTokens.TOUCH_MIN)
	custom_minimum_size = Vector2(204.0, h)


func _on_item_selected(idx: int) -> void:
	if idx >= 0 and idx < Settings.QUALITY_LEVELS.size():
		Settings.set_quality(Settings.QUALITY_LEVELS[idx])


func _on_settings_changed(key: String) -> void:
	if key == "quality" or key == "graphics_3d":
		sync_from_settings()
