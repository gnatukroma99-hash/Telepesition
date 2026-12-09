class_name BattleHudBtn
extends Button
## Ornate pill/round toggle button for the battle HUD («Авто» and «×1/×2/×3», R10_boy style).
## Drawn via _draw() + LabelSettings; >= 56 px touch height on compact/phone.

const FONT_BOLD: Font = preload("res://assets/fonts/Nunito-ExtraBold.ttf")

var _active: bool = false
var _tone: String = "gold"
var _compact: bool = false
var _icon_tex: Texture2D = null
var _label_text: String = ""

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
	var pad := MarginContainer.new()
	pad.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 12)
	pad.add_theme_constant_override("margin_top", 4)
	pad.add_theme_constant_override("margin_bottom", 4)
	add_child(pad)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 5)
	pad.add_child(row)

	_icon_rect = TextureRect.new()
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_icon_rect)

	_lbl = Label.new()
	_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_lbl)


func _apply_visuals() -> void:
	var h: float = float(UiTokens.TOUCH_MIN_COMPACT if _compact else 50)
	var min_w: float = (84.0 if _tone == "green" else 68.0)
	if not _compact:
		min_w += 10.0
	custom_minimum_size = Vector2(min_w, h)
	if is_instance_valid(_icon_rect):
		var px: float = 20.0 if _compact else 22.0
		_icon_rect.custom_minimum_size = Vector2(px, px)
		_icon_rect.texture = _icon_tex
		_icon_rect.visible = _icon_tex != null
	if is_instance_valid(_lbl):
		_lbl.text = _label_text
		var ls := LabelSettings.new()
		ls.font = FONT_BOLD
		ls.font_size = 16 if _compact else 18
		ls.font_color = Color("#fffbeb") if _active else Color("#d8d0e8")
		ls.outline_size = 4
		ls.outline_color = Color("#1e1030")
		_lbl.label_settings = ls


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if rect.size.x < 16.0 or rect.size.y < 16.0:
		return
	var rad: int = int(minf(rect.size.y * 0.5, 18.0))

	# Outer glow when active
	if _active:
		var glow_sb := StyleBoxFlat.new()
		glow_sb.bg_color = (
			Color(0.25, 0.90, 0.55, 0.28) if _tone == "green"
			else Color(1.0, 0.82, 0.25, 0.28)
		)
		glow_sb.set_corner_radius_all(rad + 3)
		draw_style_box(glow_sb, rect.grow(2.0))

	var bg_col: Color
	var rim_col: Color
	if _active and _tone == "green":
		bg_col = Color("#1d7a4a")
		rim_col = Color("#6ee7b7")
	elif _active:
		bg_col = Color("#a86a17")
		rim_col = Color("#ffd23f")
	else:
		bg_col = Color(0.18, 0.13, 0.30, 0.88)
		rim_col = Color("#8769cc")

	var body := rect.grow(-1.0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = rim_col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(rad)
	draw_style_box(sb, body)

	# Top gloss highlight
	var hi := Rect2(
		body.position.x + 4.0, body.position.y + 3.0,
		maxf(8.0, body.size.x - 8.0), body.size.y * 0.38
	)
	var hi_sb := StyleBoxFlat.new()
	hi_sb.bg_color = Color(1.0, 1.0, 1.0, 0.22 if _active else 0.10)
	hi_sb.set_corner_radius_all(maxi(4, rad - 4))
	draw_style_box(hi_sb, hi)
