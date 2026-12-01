class_name EnergyGauge
extends HBoxContainer
## Compact energy gauge shown on an enemy Supreme Legend's HP plate.

var icon: TextureRect = null
var label: Label = null
var bar: ProgressBar = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", UiTokens.SP_1)
	visible = false

	icon = TextureRect.new()
	icon.texture = UiIcons.get_icon("ult")
	icon.custom_minimum_size = Vector2(20.0, 20.0)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon)

	label = Label.new()
	label.theme_type_variation = &"OutlinedLabel"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)

	bar = ProgressBar.new()
	bar.theme_type_variation = &"EnergyBar"
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(130.0, 14.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	add_child(bar)


func update_energy(cur: int, mx: int, ult: Dictionary) -> void:
	visible = not ult.is_empty()
	if ult.is_empty():
		return
	var is_ready: bool = cur >= mx
	bar.max_value = float(mx)
	bar.value = float(cur)
	var pct: int = int(round(100.0 * float(cur) / float(maxi(1, mx))))
	label.text = "Ульта готова!" if is_ready else "Ульта: %d%%" % pct
	label.theme_type_variation = &"GoldLabel" if is_ready else &"OutlinedLabel"


func set_compact(on: bool) -> void:
	if bar != null:
		bar.custom_minimum_size = Vector2(96.0, 12.0) if on else Vector2(130.0, 14.0)
