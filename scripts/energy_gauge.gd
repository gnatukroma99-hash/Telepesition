class_name EnergyGauge
extends HBoxContainer
## Compact energy gauge shown on an enemy Supreme Legend's HP plate.

var label: Label = null
var bar: ProgressBar = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	visible = false

	label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", Color("#c4b5fd"))
	add_child(label)

	bar = ProgressBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.custom_minimum_size = Vector2(140.0, 8.0)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _box(Color(0.06, 0.03, 0.13, 0.9)))
	bar.add_theme_stylebox_override("fill", _box(Color("#f59e0b")))
	add_child(bar)


func update_energy(cur: int, mx: int, ult: Dictionary) -> void:
	visible = not ult.is_empty()
	if ult.is_empty():
		return
	var is_ready: bool = cur >= mx
	bar.max_value = float(mx)
	bar.value = float(cur)
	var col: Color = Color("#ffd23f") if is_ready else Color(str(ult.get("col", "#a855f7")))
	bar.add_theme_stylebox_override("fill", _box(col))
	label.text = "Ульта готова!" if is_ready else "Ульта: %d%%" % int(round(100.0 * cur / mx))
	label.add_theme_color_override(
		"font_color", Color("#ffd23f") if is_ready else Color("#c4b5fd")
	)


func _box(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(4)
	return sb
