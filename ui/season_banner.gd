class_name SeasonBanner
extends PanelContainer
## Normal: title and hint by the preview. Compact: one line, full hint in the tooltip.

var season: String = ""
var title_label: Label
var hint_label: Label
var _icon: TextureRect
var _words: BoxContainer
var _sep: Label
var _compact: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(28.0, 28.0)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon)
	_words = BoxContainer.new()
	_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_words)
	title_label = Label.new()
	title_label.theme_type_variation = &"ChipLabel"
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(title_label)
	_sep = Label.new()
	_sep.theme_type_variation = &"DimLabel"
	_sep.text = "·"
	_sep.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(_sep)
	hint_label = Label.new()
	hint_label.theme_type_variation = &"DimLabel"
	hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.add_child(hint_label)
	_apply_layout()
	refresh()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_layout()


func refresh() -> void:
	season = Season.current()
	visible = not season.is_empty()
	if not is_node_ready():
		return
	title_label.text = Season.title(season)
	hint_label.text = Season.hint(season)
	tooltip_text = "%s\n%s" % [title_label.text, hint_label.text] if visible else ""
	_icon.texture = UiIcons.get_icon("pumpkin" if season == Season.HALLOWEEN else "el_ice")
	_apply_layout()


func _apply_layout() -> void:
	theme_type_variation = &"ChipPanel" if _compact else &"InnerPanel"
	_icon.custom_minimum_size = Vector2.ONE * (20.0 if _compact else 28.0)
	_words.vertical = not _compact
	_words.add_theme_constant_override("separation", 6 if _compact else 2)
	title_label.size_flags_horizontal = (
		Control.SIZE_SHRINK_BEGIN if _compact else Control.SIZE_EXPAND_FILL
	)
	title_label.text_overrun_behavior = (
		TextServer.OVERRUN_NO_TRIMMING if _compact else TextServer.OVERRUN_TRIM_ELLIPSIS
	)
	_sep.visible = _compact
	hint_label.visible = true
	hint_label.autowrap_mode = (
		TextServer.AUTOWRAP_OFF if _compact else TextServer.AUTOWRAP_WORD_SMART
	)
	hint_label.text_overrun_behavior = (
		TextServer.OVERRUN_TRIM_ELLIPSIS if _compact else TextServer.OVERRUN_NO_TRIMMING
	)
