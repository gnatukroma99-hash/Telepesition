class_name SummonActionButton
extends Button
## Painted R16 winged gold gacha summon button (`btn_gold_big`) with bold title
## («Призыв ×1» / «Призыв ×10») and a self-aligned dark inset CurrencyRow price pill.

const FONT_EXTRABOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")
const TITLE_OUTLINE: Color = Color("#3b1c08")

var _title_lbl: Label
var _price_row: CurrencyRow
var _vbox: VBoxContainer
var _margin: MarginContainer
var _accent_star: bool = false
var _compact: bool = false
var _title_text: String = ""
var _cost: Dictionary = {}
var _title_settings: LabelSettings

var _sb_kit: StyleBoxTexture
var _sb_focus: StyleBoxFlat = StyleBoxFlat.new()


func _ready() -> void:
	text = ""
	flat = true
	theme_type_variation = &"PrimaryButton"
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_init_styles()
	_build_children()
	_apply_compact()
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)


func setup(title: String, cost: Dictionary, is_star: bool) -> void:
	_title_text = title
	_cost = cost.duplicate()
	_accent_star = is_star
	if is_node_ready():
		_title_lbl.text = _title_text
		_price_row.set_price(_cost)
		queue_redraw()


func set_price(cost: Dictionary) -> void:
	_cost = cost.duplicate()
	if is_instance_valid(_price_row):
		_price_row.set_price(_cost)
	queue_redraw()


func set_compact(on: bool) -> void:
	_compact = on
	if is_node_ready():
		_apply_compact()


func get_title_text() -> String:
	return _title_lbl.text if is_instance_valid(_title_lbl) else _title_text


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED or what == NOTIFICATION_RESIZED:
		queue_redraw()


func _init_styles() -> void:
	_sb_kit = UiKit.box("btn_gold_big", 0.34, 0.0)
	_sb_focus.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_sb_focus.border_color = Color("#67e8f9")
	_sb_focus.set_border_width_all(3)
	_sb_focus.set_corner_radius_all(18)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	if r.size.x <= 8.0 or r.size.y <= 8.0:
		return
	var hovered: bool = is_hovered() and not disabled
	var pressed_now: bool = button_pressed and not disabled
	var y_off: float = 2.0 if pressed_now else 0.0
	var body := Rect2(r.position + Vector2(0.0, y_off), r.size - Vector2(0.0, 2.0))

	if _sb_kit != null:
		var tint: Color = Color.WHITE
		if disabled:
			tint = Color(0.56, 0.54, 0.62, 0.88)
		elif _accent_star:
			tint = Color(0.96, 0.78, 1.12, 1.0)
		if hovered:
			tint = tint.lightened(0.12)
		elif pressed_now:
			tint = tint.darkened(0.10)
		_sb_kit.modulate_color = tint
		draw_style_box(_sb_kit, body)

	if has_focus():
		draw_style_box(_sb_focus, r.grow(-1.0))


func _build_children() -> void:
	_margin = MarginContainer.new()
	_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_margin)

	_vbox = VBoxContainer.new()
	_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_vbox.add_theme_constant_override("separation", 2)
	_margin.add_child(_vbox)

	_title_settings = LabelSettings.new()
	_title_settings.font = FONT_EXTRABOLD
	_title_settings.font_size = 19
	_title_settings.font_color = Color("#fffdf5")
	_title_settings.outline_size = 5
	_title_settings.outline_color = TITLE_OUTLINE

	_title_lbl = Label.new()
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_title_lbl.label_settings = _title_settings
	_vbox.add_child(_title_lbl)

	var pill := _PricePill.new()
	pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vbox.add_child(pill)

	_price_row = CurrencyRow.new()
	_price_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_price_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var night_th: Theme = UiWindow.get_theme_for_mode(true)
	if night_th != null:
		_price_row.theme = night_th
	pill.add_child(_price_row)
	if not _title_text.is_empty():
		_title_lbl.text = _title_text
	if not _cost.is_empty():
		_price_row.set_price(_cost)


func _apply_compact() -> void:
	var pad_x: int = 38 if _compact else 46
	var pad_y: int = 10 if _compact else 13
	_margin.add_theme_constant_override("margin_left", pad_x)
	_margin.add_theme_constant_override("margin_right", pad_x)
	_margin.add_theme_constant_override("margin_top", pad_y)
	_margin.add_theme_constant_override("margin_bottom", pad_y)
	_title_settings.font_size = 17 if _compact else 19
	_price_row.set_icon_px(17.0 if _compact else 19.0)
	var min_h: float = 74.0 if _compact else 84.0
	var min_w: float = 224.0 if _compact else 264.0
	custom_minimum_size = Vector2(min_w, min_h)


class _PricePill extends MarginContainer:
	var _sb: StyleBoxFlat = StyleBoxFlat.new()

	func _init() -> void:
		_sb.bg_color = Color(0.11, 0.06, 0.22, 0.84)
		_sb.set_corner_radius_all(10)
		add_theme_constant_override("margin_left", 10)
		add_theme_constant_override("margin_right", 10)
		add_theme_constant_override("margin_top", 2)
		add_theme_constant_override("margin_bottom", 2)

	func _draw() -> void:
		draw_style_box(_sb, Rect2(Vector2.ZERO, size))
