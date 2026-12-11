class_name BattleHudBtn
extends Button
## Gold medallion toggle button for the battle HUD («Авто» and «×1/×2/×3», R10_boy + R16 kit).
## Uses UiKit medal_empty as the painted round gold frame; >= 56 px touch target on compact/phone.

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _active: bool = false
var _tone: String = "gold"
var _compact: bool = false
var _icon_tex: Texture2D = null
var _label_text: String = ""

var _medal_rect: TextureRect
var _icon_rect: TextureRect
var _lbl: Label


func _ready() -> void:
	theme_type_variation = &"GhostButton"
	text = ""
	focus_mode = Control.FOCUS_ALL
	_build_children()
	_apply_visuals()


func configure(icon_tex: Texture2D, label_text: String, tone: String = "gold") -> void:
	_icon_tex = icon_tex
	_label_text = label_text
	_tone = tone
	if is_node_ready():
		_apply_visuals()
		queue_redraw()


func set_active(on: bool) -> void:
	if _active == on:
		return
	_active = on
	if is_node_ready():
		_apply_visuals()
		queue_redraw()


func set_label(label_text: String) -> void:
	_label_text = label_text
	if is_instance_valid(_lbl):
		_lbl.text = _label_text


func set_compact(on: bool) -> void:
	if _compact == on:
		return
	_compact = on
	if is_node_ready():
		_apply_visuals()
		queue_redraw()


func _build_children() -> void:
	_medal_rect = TextureRect.new()
	_medal_rect.texture = UiKit.tex("medal_empty")
	_medal_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_medal_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_medal_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_medal_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_medal_rect)

	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", -2)
	add_child(col)

	_icon_rect = TextureRect.new()
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_icon_rect)

	_lbl = Label.new()
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_lbl)


func _apply_visuals() -> void:
	var sz: float = 58.0 if _compact else 64.0
	custom_minimum_size = Vector2(sz, sz)
	if is_instance_valid(_medal_rect):
		if _active and _tone == "green":
			_medal_rect.modulate = Color(0.86, 1.0, 0.90, 1.0)
		elif _active:
			_medal_rect.modulate = Color(1.06, 1.02, 0.90, 1.0)
		else:
			_medal_rect.modulate = Color(0.74, 0.72, 0.84, 0.92)
	if is_instance_valid(_icon_rect):
		var px: float = 20.0 if _compact else 22.0
		_icon_rect.custom_minimum_size = Vector2(px, px)
		_icon_rect.texture = _icon_tex
		_icon_rect.visible = _icon_tex != null
		_icon_rect.modulate = Color.WHITE if _active else Color(0.82, 0.80, 0.90, 0.9)
	if is_instance_valid(_lbl):
		_lbl.text = _label_text
		var ls := LabelSettings.new()
		ls.font = FONT_BOLD
		ls.font_size = 16
		ls.font_color = Color("#fffbeb") if _active else Color("#d8d0e8")
		ls.outline_size = 5
		ls.outline_color = Color("#1e1030")
		_lbl.label_settings = ls


func _draw() -> void:
	var c: Vector2 = size * 0.5
	var r: float = minf(size.x, size.y) * 0.5
	if r < 10.0:
		return
	if _active:
		var glow: Color = (
			Color(0.28, 0.94, 0.56, 0.34) if _tone == "green"
			else Color(1.0, 0.84, 0.28, 0.36)
		)
		draw_circle(c, r + 3.0, glow)
		draw_arc(c, r + 1.0, 0.0, TAU, 36, Color(glow.r, glow.g, glow.b, 0.75), 2.4, true)
